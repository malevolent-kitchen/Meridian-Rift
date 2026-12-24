// THIS IS AN APHELION UI FILE
import {
  afterEach,
  beforeEach,
  describe,
  expect,
  it,
  jest,
  mock,
  spyOn,
} from 'bun:test';
import { act, cleanup, fireEvent, render } from '@testing-library/react';
import { StorageProxy, storage } from 'common/storage';
import { Provider } from 'jotai';
import { roundrestart } from '../events/handlers/roundrestart';
import { store } from '../events/store';
import {
  defaultHighlights,
  defaultSettings,
  highlightsAtom,
  settingsAtom,
  settingsLoadedAtom,
  settingsVisibleAtom,
} from '../settings/atoms';
import { SettingsGeneral } from '../settings/SettingsGeneral';
import { importChatSettings } from '../settings/settingsImExport';
import { useSettings } from '../settings/use-settings';
import {
  chatLoadedAtom,
  chatPagesAtom,
  chatPagesRecordAtom,
  currentPageIdAtom,
  mainPage,
} from './atom';
import { ChatPageSettings } from './ChatPageSettings';
import { ChatTabs } from './ChatTabs';
import { MAX_PERSISTED_MESSAGES, MESSAGE_SAVE_INTERVAL } from './constants';
import { chatRenderer } from './renderer';
import { useChatPersistence } from './use-chat-persistence';

const settings = {
  ...defaultSettings,
  ...defaultHighlights,
  fontSize: 18,
  theme: 'dark',
  initialized: true,
};
const tabs = {
  version: 5,
  scrollTracking: true,
  currentPageId: 'main',
  pages: ['main', 'radio'],
  pageById: {
    main: mainPage,
    radio: { ...mainPage, id: 'radio', isMain: false, name: 'Radio' },
  },
};

function Panel() {
  useSettings();
  useChatPersistence();
  return null;
}

/** Run the real hooks and storage proxy, optionally holding back one BYOND reply. */
async function mount(data: Record<string, unknown>, pendingKey?: string) {
  const disk = new Map(
    Object.entries(data).map(([key, value]) => [key, JSON.stringify(value)]),
  );
  let release = () => {};
  Object.assign(window, {
    hubStorage: {
      getItem(key: string) {
        const saved = disk.get(key) ?? null;
        if (key !== pendingKey) return saved;
        return new Promise((resolve) => {
          release = () => resolve(saved);
        });
      },
      setItem(key: string, value: string) {
        disk.set(key, value);
      },
    },
  });
  const proxy = new StorageProxy();
  for (const method of [
    'get',
    'set',
    'allowSaving',
    'preventSaving',
  ] as const) {
    spyOn(storage, method).mockImplementation(proxy[method].bind(proxy));
  }
  await act(async () => {
    render(
      <Provider store={store}>
        <Panel />
      </Provider>,
    );
  });
  return {
    saved: (key: string) =>
      disk.has(key) ? JSON.parse(disk.get(key)!) : undefined,
    release: () => release(),
  };
}

beforeEach(() => {
  jest.useFakeTimers();
  store.set(settingsLoadedAtom, false);
  store.set(settingsAtom, defaultSettings);
  store.set(highlightsAtom, defaultHighlights);
  store.set(chatLoadedAtom, false);
  store.set(chatPagesAtom, ['main']);
  store.set(chatPagesRecordAtom, { main: mainPage });
  store.set(currentPageIdAtom, 'main');
  chatRenderer.loaded = false;
  chatRenderer.page = null;
  chatRenderer.messages = [];
  chatRenderer.queue = [];
  spyOn(console, 'log').mockImplementation(() => {});
});

afterEach(() => {
  cleanup();
  store.set(settingsVisibleAtom, false);
  mock.restore();
  Object.assign(window, { hubStorage: undefined });
  jest.useRealTimers();
});

function tabEditor() {
  const view = render(
    <Provider store={store}>
      <ChatTabs />
      <ChatPageSettings />
    </Provider>,
  );
  const click = (element: Element) =>
    act(async () => {
      fireEvent.click(element);
    });
  return {
    add: () => click(view.container.querySelector('.fa-plus')!),
    click: (label: string) => click(view.getByText(label)),
    move: (direction: 'left' | 'right') =>
      click(view.container.querySelector(`.fa-angles-${direction}`)!),
  };
}

describe('chat startup and persistence', () => {
  it('saves channel clicks while the tab editor is still open between autosaves', async () => {
    const { saved } = await mount({});
    const editor = tabEditor();
    await editor.add();
    await act(async () => {
      jest.advanceTimersByTime(MESSAGE_SAVE_INTERVAL);
    });
    const id = store.get(currentPageIdAtom);
    const filters = () => saved('chat-state').pageById[id].acceptedTypes;
    expect(filters().radio).toBe(false);

    chatRenderer.messages.push({ type: 'ooc', text: 'New message' });
    await editor.click('Radio');
    expect(filters().radio).toBe(true);
    await editor.click('OOC');
    await editor.click('Local');
    await editor.click('Radio');
    expect(store.get(settingsVisibleAtom)).toBe(true);
    expect(filters()).toMatchObject({
      radio: false,
      ooc: true,
      localchat: true,
    });
    expect(saved('chat-messages')).toEqual([]);
  });

  it('saves a new tab, mute, reordering and removal without waiting for autosave', async () => {
    const { saved } = await mount({ 'chat-state': tabs });
    const editor = tabEditor();
    await editor.add();
    const id = store.get(currentPageIdAtom);
    expect(saved('chat-state').pages).toEqual(['main', 'radio', id]);
    await editor.click('Mute');
    expect(saved('chat-state').pageById[id].hideUnreadCount).toBe(true);
    await editor.move('left');
    expect(saved('chat-state').pages).toEqual(['main', id, 'radio']);
    await editor.move('right');
    expect(saved('chat-state').pages).toEqual(['main', 'radio', id]);
    await editor.click('Remove');
    expect(saved('chat-state').pages).toEqual(['main', 'radio']);
    expect(saved('chat-state').pageById[id]).toBeUndefined();
    expect(saved('chat-state').currentPageId).toBe('main');
    expect(saved('chat-messages')).toBeUndefined();
  });

  it('keeps the previous tabs safe when history is still loading during an edit', async () => {
    const { saved, release } = await mount(
      { 'chat-state': tabs },
      'chat-messages',
    );
    const editor = tabEditor();
    await editor.add();
    await editor.click('OOC');
    expect(saved('chat-state')).toEqual(tabs);
    await act(async () => {
      release();
    });
    expect(store.get(chatPagesAtom)).toEqual(['main', 'radio']);
  });

  it('restores the panel and tabs and enables periodic saves', async () => {
    const { saved } = await mount({
      'panel-settings': settings,
      'chat-state': tabs,
    });
    expect(store.get(settingsAtom).fontSize).toBe(18);
    expect(store.get(chatPagesAtom)).toEqual(['main', 'radio']);
    await act(async () => {
      jest.advanceTimersByTime(MESSAGE_SAVE_INTERVAL);
    });
    expect(saved('chat-messages')).toEqual([]);
    expect(saved('chat-state').pages).toEqual(['main', 'radio']);
  });

  it('restores saved messages and the divider without replaying old storage warnings', async () => {
    const line = { type: 'ooc', text: 'hello' };
    await mount({
      'chat-state': tabs,
      'chat-messages': [
        { type: 'internal/storage', html: '<div>Old warning</div>' },
        line,
      ],
    });
    expect(chatRenderer.queue).toEqual([
      line,
      expect.objectContaining({ type: 'internal/reconnected' }),
    ]);
  });

  it('keeps new storage warnings out of autosaves and restart saves', async () => {
    const { saved } = await mount({ 'chat-state': tabs });
    const line = { type: 'ooc', text: 'hello', createdAt: 1 };
    const history = Array.from({ length: MAX_PERSISTED_MESSAGES }, (_, i) => ({
      ...line,
      createdAt: i,
    }));
    chatRenderer.messages.push(...history, {
      type: 'internal/storage',
      text: 'Current warning',
      createdAt: 2,
    });
    await act(async () => {
      jest.advanceTimersByTime(MESSAGE_SAVE_INTERVAL);
    });
    expect(saved('chat-messages')).toEqual(history);
    await act(async () => {
      roundrestart();
    });
    expect(saved('chat-messages')).toEqual(history);
    expect(chatRenderer.messages).toHaveLength(history.length + 1);
  });

  it('requires a separate confirmation to replace history with this session', async () => {
    await mount({ 'chat-state': tabs });
    spyOn(storage, 'canReplaceChatHistory').mockReturnValue(true);
    const replace = spyOn(storage, 'replaceChatHistory').mockResolvedValue(
      true,
    );
    chatRenderer.messages.push(
      { type: 'internal/storage', text: 'Warning' },
      { type: 'ooc', text: 'New line' },
    );
    const menu = render(
      <Provider store={store}>
        <SettingsGeneral />
      </Provider>,
    );
    const button = () => menu.getByText('Replace saved history');
    fireEvent.keyDown(button(), { key: 'Enter' });
    fireEvent.keyDown(menu.getByText('Overwrite old history?'), {
      key: 'Enter',
      repeat: true,
    });
    expect(replace).not.toHaveBeenCalled();
    fireEvent.click(button());
    expect(replace).not.toHaveBeenCalled();
    await act(async () => {
      fireEvent.click(menu.getByText('Overwrite old history?'));
    });
    expect(replace).toHaveBeenCalledTimes(1);
    expect(replace).toHaveBeenCalledWith([
      expect.objectContaining({ type: 'ooc', text: 'New line' }),
    ]);
    expect(menu.queryByText('Chat history saving resumed.')).toBeTruthy();
  });

  it('keeps defaults in memory until the player chooses settings', async () => {
    const { saved } = await mount({});
    expect(store.get(settingsAtom).initialized).toBe(true);
    expect(saved('panel-settings')).toBeUndefined();
    await act(async () => {
      await importChatSettings(JSON.stringify(settings));
    });
    expect(saved('panel-settings').fontSize).toBe(18);
  });

  it('does not save default tabs on restart while history is pending', async () => {
    const { saved, release } = await mount(
      { 'chat-state': tabs },
      'chat-messages',
    );
    expect(store.get(chatLoadedAtom)).toBe(false);
    await act(async () => {
      roundrestart();
    });
    const atRestart = saved('chat-state');
    await act(async () => {
      release();
    });
    expect(atRestart.pages).toEqual(['main', 'radio']);
    expect(store.get(chatLoadedAtom)).toBe(true);
  });

  it('restores valid tabs even when saved history is malformed', async () => {
    const { saved } = await mount({
      'chat-state': tabs,
      'chat-messages': { bad: true },
    });
    await act(async () => {
      jest.advanceTimersByTime(MESSAGE_SAVE_INTERVAL);
    });
    expect(store.get(chatPagesAtom)).toEqual(['main', 'radio']);
    expect(saved('chat-state').pages).toEqual(['main', 'radio']);
  });

  for (const rejected of [
    { ...tabs, version: tabs.version + 1 },
    { ...tabs, scrollTracking: 'invalid' },
  ]) {
    it(`preserves rejected version ${rejected.version} tabs across autosave and restart`, async () => {
      spyOn(console, 'error').mockImplementation(() => {});
      const { saved } = await mount({ 'chat-state': rejected });
      expect(store.get(chatPagesAtom)).toEqual(['main']);
      await tabEditor().click('OOC');
      expect(saved('chat-state')).toEqual(rejected);
      await act(async () => {
        jest.advanceTimersByTime(MESSAGE_SAVE_INTERVAL);
        roundrestart();
      });
      expect(saved('chat-state')).toEqual(rejected);
      expect(saved('chat-messages')).toEqual([]);
    });
  }

  it('keeps an import when a panel read finishes late', async () => {
    const { saved, release } = await mount(
      { 'panel-settings': { ...settings, fontSize: 9 } },
      'panel-settings',
    );
    await act(async () => {
      const imported = importChatSettings(JSON.stringify(settings));
      release();
      await imported;
    });
    expect(store.get(settingsAtom).fontSize).toBe(18);
    expect(saved('panel-settings').fontSize).toBe(18);
  });

  it('keeps imported tabs when a history read finishes late', async () => {
    const { saved, release } = await mount(
      { 'chat-state': tabs },
      'chat-messages',
    );
    await act(async () => {
      const imported = importChatSettings(
        JSON.stringify({ ...settings, chatPages: { main: mainPage } }),
      );
      release();
      await imported;
    });
    expect(store.get(chatPagesAtom)).toEqual(['main']);
    expect(saved('chat-state').pages).toEqual(['main']);
  });
});
