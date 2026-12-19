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
import { act, cleanup, render } from '@testing-library/react';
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
} from '../settings/atoms';
import { importChatSettings } from '../settings/settingsImExport';
import { useSettings } from '../settings/use-settings';
import {
  chatLoadedAtom,
  chatPagesAtom,
  chatPagesRecordAtom,
  currentPageIdAtom,
  mainPage,
} from './atom';
import { MESSAGE_SAVE_INTERVAL } from './constants';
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
  mock.restore();
  Object.assign(window, { hubStorage: undefined });
  jest.useRealTimers();
});

describe('chat startup and persistence', () => {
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
