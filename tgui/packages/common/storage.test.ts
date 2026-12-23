// THIS IS AN APHELION UI FILE
import { afterEach, describe, expect, it, jest, mock, spyOn } from 'bun:test';
import {
  IFrameIndexedDbBackend,
  IMPL_IFRAME_INDEXED_DB,
  StorageProxy,
} from './storage';

type Reply = { value?: unknown; error?: string };

function warningsFrom(proxy: StorageProxy) {
  const warnings: string[] = [];
  proxy.subscribe((diagnostic) => {
    if (diagnostic.level !== 'info') warnings.push(diagnostic.message);
  });
  return warnings;
}

/**
 * A fake storage iframe window. It answers each `get` with what `answer`
 * returns, once that's ready, and counts every get and set.
 */
function fakeIframe(answer: (key: string) => Reply | Promise<Reply>) {
  const seen = {
    gets: 0,
    writes: [] as string[],
    saved: {} as Record<string, unknown>,
  };
  const frame = {
    seen,
    postMessage: async (message: {
      type: string;
      key: string;
      value?: unknown;
    }) => {
      if (message.type === 'set') {
        seen.writes.push(message.key);
        seen.saved[message.key] = message.value;
      }
      if (message.type !== 'get') return;
      seen.gets++;
      const reply = await answer(message.key);
      window.dispatchEvent(
        new MessageEvent('message', {
          data: { key: message.key, ...reply },
          source: frame as unknown as Window,
        }),
      );
    },
  };
  return frame;
}

function backendOver(answer: (key: string) => Reply | Promise<Reply>) {
  const onReadTimeout = mock(() => {});
  const backend = new IFrameIndexedDbBackend(onReadTimeout);
  const frame = fakeIframe(answer);
  Object.assign(backend, { iframeWindow: frame });
  return { backend, seen: frame.seen, onReadTimeout };
}

/** Moves the fake clock past each read timeout until `read` settles */
async function timeOut<T>(read: Promise<T>): Promise<T> {
  let settled = false;
  read.then(() => {
    settled = true;
  });
  for (let round = 0; !settled && round < 10; round++) {
    jest.advanceTimersByTime(5000);
    for (let tick = 0; tick < 10; tick++) await Promise.resolve();
  }
  return read;
}

afterEach(() => {
  jest.useRealTimers();
});

describe('iframe storage reads', () => {
  it('accepts a ready iframe even when the server rejects HEAD', async () => {
    const byond = Byond as unknown as { storageCdn: string };
    const cdn = byond.storageCdn;
    byond.storageCdn = 'about:blank';
    const head = spyOn(globalThis, 'fetch').mockRejectedValue(
      new Error('HEAD unavailable'),
    );
    const backend = new IFrameIndexedDbBackend(() => {});
    try {
      const ready = backend.ready();
      await new Promise((resolve) => setTimeout(resolve, 0));
      const frame = document.querySelector('iframe')!;
      window.dispatchEvent(
        new MessageEvent('message', {
          source: frame.contentWindow,
          data: 'ready',
        }),
      );
      expect(await ready).toBe(true);
    } finally {
      head.mockRestore();
      byond.storageCdn = cdn;
      await backend.destroy();
    }
  });

  it('does not save over a key while its read is still waiting', async () => {
    let answer: (reply: Reply) => void = () => {};
    const { backend, seen } = backendOver(
      () =>
        new Promise((resolve) => {
          answer = resolve;
        }),
    );

    const read = backend.get('panel-settings');
    await backend.set('panel-settings', { fontSize: 9 });
    expect(seen.writes).toEqual([]);

    answer({ value: { fontSize: 16 } });
    expect(await read).toEqual({ fontSize: 16 });
    await backend.set('panel-settings', { fontSize: 9 });
    expect(seen.writes).toEqual(['panel-settings']);
  });

  it('asks again when a read fails once', async () => {
    const { backend, seen, onReadTimeout } = backendOver(() =>
      seen.gets === 1
        ? { error: 'InvalidStateError' }
        : { value: { fontSize: 16 } },
    );

    expect(await backend.get('panel-settings')).toEqual({ fontSize: 16 });
    expect(seen.gets).toBe(2);
    expect(onReadTimeout).not.toHaveBeenCalled();
    await backend.set('panel-settings', {});
    expect(seen.writes).toEqual(['panel-settings']);
  });

  it('never saves over a key the store did not answer for, and warns once', async () => {
    jest.useFakeTimers();
    const { backend, seen, onReadTimeout } = backendOver(
      () => new Promise(() => {}),
    );

    expect(await timeOut(backend.get('panel-settings'))).toBeUndefined();
    expect(seen.gets).toBe(2);
    await backend.set('panel-settings', {});
    expect(seen.writes).toEqual([]);

    // after that, a store that's down only gets one try per read
    expect(await timeOut(backend.get('chat-state'))).toBeUndefined();
    expect(seen.gets).toBe(3);
    expect(onReadTimeout).toHaveBeenCalledTimes(1);
  });
});

describe('importing settings from byondstorage', () => {
  const byond = Byond as unknown as { storageCdn: string };
  const cdn = byond.storageCdn;
  const ready = IFrameIndexedDbBackend.prototype.ready;

  afterEach(() => {
    byond.storageCdn = cdn;
    IFrameIndexedDbBackend.prototype.ready = ready;
    Object.assign(window, { hubStorage: undefined });
  });

  /**
   * A proxy over an iframe store that answers like `answer`. byondstorage
   * holds another server's settings, left from when all servers shared it.
   */
  async function proxyOver(answer: (key: string) => Reply) {
    byond.storageCdn = 'https://cdn.invalid/iframe.html';
    Object.assign(window, {
      hubStorage: {
        getItem: (key: string) =>
          key === 'panel-settings' ? JSON.stringify({ fontSize: 9 }) : null,
        setItem: () => {},
        removeItem: () => {},
        clear: () => {},
      },
    });
    const frame = fakeIframe(answer);
    IFrameIndexedDbBackend.prototype.ready = async function (
      this: IFrameIndexedDbBackend,
    ) {
      Object.assign(this, { iframeWindow: frame });
      return true;
    };

    const proxy = new StorageProxy();
    const warnings = warningsFrom(proxy);
    // resolves once the backend is picked, and picking it runs the byondstorage import
    await proxy.getImpl();
    return { proxy, writes: frame.seen.writes, warnings };
  }

  it('does not import into a store that did not answer', async () => {
    const { writes, warnings } = await proxyOver(() => ({
      error: 'InvalidStateError',
    }));
    expect(writes).toEqual([]);
    expect(warnings).toHaveLength(1);
  });

  for (const missing of [
    'byondstorage-migrated',
    'panel-settings',
    'chat-state',
    'chat-messages',
  ]) {
    it(`skips migration when only ${missing} fails`, async () => {
      const { writes } = await proxyOver((key) =>
        key === missing ? { error: 'InvalidStateError' } : { value: undefined },
      );
      expect(writes).toEqual([]);
    });
  }

  it('imports into a store that answered it is empty', async () => {
    const { writes, warnings } = await proxyOver(() => ({ value: undefined }));
    expect(writes).toEqual(['panel-settings', 'byondstorage-migrated']);
    expect(warnings).toEqual([]);
  });

  it('saves what the player picked over settings that did not load', async () => {
    const { proxy, writes } = await proxyOver(() => ({
      error: 'InvalidStateError',
    }));
    await proxy.get('panel-settings');
    await proxy.set('panel-settings', { fontSize: 9 });
    expect(writes).toEqual([]);

    await proxy.allowSaving('panel-settings');
    await proxy.set('panel-settings', { fontSize: 9 });
    expect(writes).toEqual(['panel-settings']);
  });
});

describe('the settings backup in byondstorage', () => {
  const byond = Byond as unknown as {
    storageCdn: string;
    winset: (...args: unknown[]) => void;
  };
  const cdn = byond.storageCdn;
  const winset = byond.winset;
  const ready = IFrameIndexedDbBackend.prototype.ready;
  const destroy = IFrameIndexedDbBackend.prototype.destroy;
  const BACKUP = 'meridian-panel-settings';
  const TABS = 'meridian-chat-state';

  afterEach(() => {
    byond.storageCdn = cdn;
    byond.winset = winset;
    IFrameIndexedDbBackend.prototype.ready = ready;
    IFrameIndexedDbBackend.prototype.destroy = destroy;
    Object.assign(window, { hubStorage: undefined });
  });

  /**
   * byondstorage as Dream Seeker has it: off until the page turns it on,
   * and a handle that stays behind after it is turned off, which takes
   * writes and saves none of them.
   */
  function fakeByondStorage(
    disk: Record<string, unknown>,
    comesUp: () => boolean = () => true,
  ) {
    const file = {
      on: false,
      disk: {} as Record<string, string>,
      failOnce: '',
    };
    for (const [key, value] of Object.entries(disk)) {
      file.disk[key] = JSON.stringify(value);
    }
    byond.winset = (_id, name, value) => {
      if (name !== 'browser-options') return;
      if (value === '-byondstorage') file.on = false;
      if (value !== '+byondstorage' || !comesUp()) return;
      file.on = true;
      Object.assign(window, {
        hubStorage: {
          getItem: (key: string) => {
            if (key === file.failOnce) {
              file.failOnce = '';
              throw new Error('Transient read error');
            }
            return file.disk[key] ?? null;
          },
          setItem: (key: string, saved: string) => {
            if (file.on) file.disk[key] = saved;
          },
          removeItem: () => {},
          clear: () => {},
        },
      });
      // Dream Seeker answers a moment later, not inside the winset
      Promise.resolve().then(() =>
        document.dispatchEvent(new Event('byondstorageupdated')),
      );
    };
    const saved = (key: string) =>
      key in file.disk ? JSON.parse(file.disk[key]) : undefined;
    return { file, saved };
  }

  /** Moves the fake clock along in small steps until `work` settles */
  async function pump<T>(work: Promise<T>): Promise<T> {
    let settled = false;
    const mark = () => {
      settled = true;
    };
    work.then(mark, mark);
    for (let round = 0; !settled && round < 200; round++) {
      jest.advanceTimersByTime(100);
      for (let tick = 0; tick < 20; tick++) await Promise.resolve();
    }
    if (!settled) throw new Error('never settled');
    return work;
  }

  /** Lets the wait before a backup is saved run out */
  async function afterBackupDelay(): Promise<void> {
    for (let round = 0; round < 40; round++) {
      jest.advanceTimersByTime(100);
      for (let tick = 0; tick < 20; tick++) await Promise.resolve();
    }
  }

  async function proxyOver(answer: (key: string) => Reply, ready = true) {
    jest.useFakeTimers();
    byond.storageCdn = 'https://cdn.invalid/iframe.html';
    const frame = fakeIframe(answer);
    IFrameIndexedDbBackend.prototype.destroy = async () => {};
    IFrameIndexedDbBackend.prototype.ready = async function (
      this: IFrameIndexedDbBackend,
    ) {
      Object.assign(this, { iframeWindow: frame });
      return ready;
    };
    const proxy = new StorageProxy();
    await pump(proxy.getImpl());
    return { proxy, seen: frame.seen };
  }

  /** A store that was marked migrated and holds `settings`, if any */
  const migratedWith = (settings?: unknown) => (key: string) => ({
    value:
      key === 'byondstorage-migrated'
        ? true
        : key === 'panel-settings'
          ? settings
          : undefined,
  });

  it('brings the settings back when the store comes up empty', async () => {
    const { file } = fakeByondStorage({
      [BACKUP]: { fontSize: 16 },
      'panel-settings': { fontSize: 9 },
    });
    const { proxy, seen } = await proxyOver(() => ({ value: undefined }));

    expect(await pump(proxy.get('panel-settings'))).toEqual({ fontSize: 16 });
    expect(seen.saved['panel-settings']).toEqual({ fontSize: 16 });
    expect(file.on).toBe(false);
  });

  it('recovers both settings and tabs after losing the iframe store', async () => {
    const { file } = fakeByondStorage({});
    const settings = { fontSize: 18, highlightText: 'engine' };
    const tabs = { pages: ['main', 'radio'] };
    const first = await proxyOver(migratedWith(settings));
    await pump(first.proxy.get('panel-settings'));
    await pump(first.proxy.get('chat-state'));
    await first.proxy.set('chat-state', tabs);
    await afterBackupDelay();
    expect(file.on).toBe(false);

    Object.assign(window, { hubStorage: undefined });
    const { proxy, seen } = await proxyOver(() => ({}));
    expect(await pump(proxy.get('panel-settings'))).toEqual(settings);
    expect(await pump(proxy.get('chat-state'))).toEqual(tabs);
    expect(seen.saved['chat-state']).toEqual(tabs);
  });

  it('keeps a failed tab backup read from authorizing a default save', async () => {
    const tabs = { pages: ['main', 'radio'] };
    const { file, saved } = fakeByondStorage({ [TABS]: tabs });
    const { proxy, seen } = await proxyOver(migratedWith());
    file.failOnce = TABS;
    expect(await pump(proxy.get('chat-state'))).toBeUndefined();
    await proxy.set('chat-state', { pages: ['main'] });
    await afterBackupDelay();
    expect(seen.writes).toEqual([]);
    expect(saved(TABS)).toEqual(tabs);
  });

  it('keeps Meridian tabs separate from shared tabs during a CDN outage', async () => {
    const tabs = { pages: ['main', 'radio'] };
    const shared = { pages: ['main', 'other'] };
    const { saved } = fakeByondStorage({ [TABS]: tabs, 'chat-state': shared });
    const { proxy } = await proxyOver(() => ({}), false);
    expect(await proxy.get('chat-state')).toEqual(tabs);
    await proxy.set('chat-state', { pages: ['main'] });
    expect(saved(TABS)).toEqual({ pages: ['main'] });
    expect(saved('chat-state')).toEqual(shared);
  });

  it('preserves a different tab backup until an explicit import', async () => {
    const recent = { pages: ['main', 'radio'] };
    const old = { pages: ['main'] };
    const { saved } = fakeByondStorage({ [TABS]: recent });
    const { proxy } = await proxyOver((key) => ({
      value: key === 'chat-state' ? old : true,
    }));
    const loaded = await proxy.get('chat-state');
    await proxy.set('chat-state', loaded);
    await afterBackupDelay();
    await proxy.set('chat-state', { ...old });
    await afterBackupDelay();
    expect(saved(TABS)).toEqual(recent);

    await proxy.allowSaving('chat-state');
    await proxy.set('chat-state', old);
    await afterBackupDelay();
    expect(saved(TABS)).toEqual(old);
  });

  it('keeps the final tab layout when a save is still pending', async () => {
    const { saved } = fakeByondStorage({});
    const { proxy } = await proxyOver(migratedWith());
    await pump(proxy.get('chat-state'));
    const old = { pages: ['main'] };
    const edited = { pages: ['main', 'ooc'] };
    await proxy.set('chat-state', old);
    await afterBackupDelay();
    await proxy.set('chat-state', edited);
    await proxy.set('chat-state', old);
    await afterBackupDelay();
    expect(saved(TABS)).toEqual(old);

    await proxy.set('chat-state', edited);
    await afterBackupDelay();
    expect(saved(TABS)).toEqual(edited);
  });

  it('never imports legacy preferences when reading the backup throws', async () => {
    const { file } = fakeByondStorage({
      [BACKUP]: { fontSize: 18 },
      'panel-settings': { fontSize: 9 },
    });
    file.failOnce = BACKUP;
    const { proxy, seen } = await proxyOver(() => ({}));
    expect(seen.writes).toEqual([]);
    expect(await pump(proxy.get('panel-settings'))).toEqual({ fontSize: 18 });
  });

  it('keeps both stores untouched after a failed backup read', async () => {
    const { file, saved } = fakeByondStorage({ [BACKUP]: { fontSize: 18 } });
    const { proxy, seen } = await proxyOver(migratedWith());
    file.failOnce = BACKUP;
    expect(await pump(proxy.get('panel-settings'))).toBeUndefined();
    await proxy.set('panel-settings', { fontSize: 13 });
    await afterBackupDelay();
    expect(seen.writes).toEqual([]);
    expect(saved(BACKUP)).toEqual({ fontSize: 18 });
  });

  it('uses the Meridian backup for both reads and edits during a CDN outage', async () => {
    const { saved } = fakeByondStorage({
      [BACKUP]: { fontSize: 18 },
      'panel-settings': { fontSize: 9 },
    });
    const { proxy } = await proxyOver(() => ({}), false);
    expect(await proxy.get('panel-settings')).toEqual({ fontSize: 18 });
    await proxy.set('panel-settings', { fontSize: 20 });
    expect(saved(BACKUP)).toEqual({ fontSize: 20 });
    expect(saved('panel-settings')).toEqual({ fontSize: 9 });
  });

  it('blocks fallback writes when reading the legacy key throws', async () => {
    const { file, saved } = fakeByondStorage({
      'panel-settings': { fontSize: 18 },
    });
    file.failOnce = 'panel-settings';
    const { proxy } = await proxyOver(() => ({}), false);
    expect(await proxy.get('panel-settings')).toBeUndefined();
    await proxy.set('panel-settings', { fontSize: 13 });
    expect(saved('panel-settings')).toEqual({ fontSize: 18 });
    expect(saved(BACKUP)).toBeUndefined();
  });

  it('lets chat history recover from invalid JSON without a CDN', async () => {
    const { file, saved } = fakeByondStorage({});
    file.disk['chat-messages'] = '[{"text":';
    jest.useFakeTimers();
    byond.storageCdn = '';
    const proxy = new StorageProxy();

    expect(await pump(proxy.get('chat-messages'))).toBeUndefined();
    const messages = [{ text: 'hello' }];
    await proxy.set('chat-messages', messages);
    expect(saved('chat-messages')).toEqual(messages);
    expect(warningsFrom(proxy)).toEqual([
      expect.stringContaining('unreadable'),
    ]);
  });

  it('repairs a damaged backup silently when the store is healthy', async () => {
    const { file, saved } = fakeByondStorage({});
    file.disk[BACKUP] = '{"fontSize": 16';
    const { proxy } = await proxyOver(migratedWith({ fontSize: 18 }));

    expect(await pump(proxy.get('panel-settings'))).toEqual({ fontSize: 18 });
    await afterBackupDelay();
    expect(saved(BACKUP)).toEqual({ fontSize: 18 });
    expect(warningsFrom(proxy)).toEqual([]);
  });

  it('saves again when the store is empty and the tab backup is damaged', async () => {
    const { file, saved } = fakeByondStorage({});
    file.disk[TABS] = '{"pages": ["main"';
    const { proxy, seen } = await proxyOver(migratedWith());

    expect(await pump(proxy.get('chat-state'))).toBeUndefined();
    expect(seen.writes).toEqual([]);
    const tabs = { pages: ['main', 'radio'] };
    await proxy.set('chat-state', tabs);
    await afterBackupDelay();
    expect(seen.saved['chat-state']).toEqual(tabs);
    expect(saved(TABS)).toEqual(tabs);
    expect(warningsFrom(proxy)).toEqual([
      expect.stringContaining('unreadable'),
    ]);
  });

  for (const ready of [true, false]) {
    it(`keeps shared settings separate from a damaged backup during ${ready ? 'migration' : 'a CDN outage'}`, async () => {
      const { file, saved } = fakeByondStorage({
        'panel-settings': { fontSize: 9 },
      });
      file.disk[BACKUP] = '{"fontSize": 16';
      const { proxy, seen } = await proxyOver(() => ({}), ready);
      expect(await pump(proxy.get('panel-settings'))).toBeUndefined();
      expect(seen.saved['panel-settings']).toBeUndefined();
      await proxy.set('panel-settings', { fontSize: 20 });
      await afterBackupDelay();
      expect(saved(BACKUP)).toEqual({ fontSize: 20 });
      expect(saved('panel-settings')).toEqual({ fontSize: 9 });
    });

    it(`finishes ${ready ? 'migration' : 'fallback'} when BYOND never answers`, async () => {
      fakeByondStorage({}, () => false);
      const { proxy, seen } = await proxyOver(() => ({}), ready);
      expect(await pump(proxy.get('panel-settings'))).toBeUndefined();
      await proxy.set('panel-settings', { fontSize: 13 });
      expect(seen.writes).toEqual([]);
    });
  }

  it('brings them back in a store that was already marked migrated', async () => {
    fakeByondStorage({ [BACKUP]: { fontSize: 16 } });
    const { proxy, seen } = await proxyOver(migratedWith());

    expect(await pump(proxy.get('panel-settings'))).toEqual({ fontSize: 16 });
    expect(seen.saved['panel-settings']).toEqual({ fontSize: 16 });
  });

  it('leaves the backup alone when the store did not answer', async () => {
    const { saved } = fakeByondStorage({ [BACKUP]: { fontSize: 16 } });
    const { proxy, seen } = await proxyOver(() => ({
      error: 'InvalidStateError',
    }));

    expect(await pump(proxy.get('panel-settings'))).toBeUndefined();
    await pump(proxy.set('panel-settings', { fontSize: 13 }));
    await afterBackupDelay();
    expect(seen.writes).toEqual([]);
    expect(saved(BACKUP)).toEqual({ fontSize: 16 });
  });

  it('copies loaded settings to a backup that does not have them', async () => {
    const { file, saved } = fakeByondStorage({});
    const { proxy } = await proxyOver(migratedWith({ fontSize: 16 }));

    expect(await pump(proxy.get('panel-settings'))).toEqual({ fontSize: 16 });
    await afterBackupDelay();
    expect(saved(BACKUP)).toEqual({ fontSize: 16 });
    expect(file.on).toBe(false);
  });

  it('does not replace a backup with settings it only loaded', async () => {
    const { saved } = fakeByondStorage({ [BACKUP]: { fontSize: 9 } });
    const { proxy } = await proxyOver(migratedWith({ fontSize: 16 }));

    await pump(proxy.get('panel-settings'));
    await afterBackupDelay();
    expect(saved(BACKUP)).toEqual({ fontSize: 9 });
  });

  it('backs up a save once the changes stop coming', async () => {
    const { file, saved } = fakeByondStorage({ [BACKUP]: { fontSize: 16 } });
    const { proxy } = await proxyOver(migratedWith({ fontSize: 16 }));
    await pump(proxy.get('panel-settings'));

    for (const fontSize of [17, 18, 19, 20]) {
      await proxy.set('panel-settings', { fontSize });
    }
    expect(saved(BACKUP)).toEqual({ fontSize: 16 });
    await afterBackupDelay();
    expect(saved(BACKUP)).toEqual({ fontSize: 20 });
    expect(file.on).toBe(false);
  });

  it('saves nothing when the store is empty and the backup could not be read', async () => {
    let comesUp = false;
    const { file, saved } = fakeByondStorage(
      { [BACKUP]: { fontSize: 16 } },
      () => comesUp,
    );
    // marked migrated, so the only reach for byondstorage is the restore
    const { proxy, seen } = await proxyOver(migratedWith());
    const warnings = warningsFrom(proxy);

    expect(await pump(proxy.get('panel-settings'))).toBeUndefined();
    comesUp = true;
    await proxy.set('panel-settings', { fontSize: 13 });
    await afterBackupDelay();
    // defaults in the store would be taken for the player's settings next time, and backed up
    expect(seen.writes).toEqual([]);
    expect(saved(BACKUP)).toEqual({ fontSize: 16 });
    expect(warnings).toHaveLength(1);
    expect(file.on).toBe(false);
  });

  it('does not save over settings while their read is still out', async () => {
    jest.useFakeTimers();
    byond.storageCdn = '';
    const disk: Record<string, string> = {
      'panel-settings': JSON.stringify({ fontSize: 16 }),
    };
    Object.assign(window, {
      hubStorage: {
        getItem: (key: string) => disk[key] ?? null,
        setItem: (key: string, saved: string) => {
          disk[key] = saved;
        },
        removeItem: () => {},
        clear: () => {},
      },
    });
    const proxy = new StorageProxy();

    const read = proxy.get('panel-settings');
    const early = proxy.set('panel-settings', { fontSize: 13 });
    expect(await pump(read)).toEqual({ fontSize: 16 });
    await pump(early);
    expect(JSON.parse(disk['panel-settings'])).toEqual({ fontSize: 16 });

    await pump(proxy.set('panel-settings', { fontSize: 20 }));
    expect(JSON.parse(disk['panel-settings'])).toEqual({ fontSize: 20 });
  });

  it('gives the iframe a second try before falling back', async () => {
    jest.useFakeTimers();
    fakeByondStorage({});
    byond.storageCdn = 'https://cdn.invalid/iframe.html';
    const frame = fakeIframe(() => ({ value: true }));
    let tries = 0;
    IFrameIndexedDbBackend.prototype.destroy = async () => {};
    IFrameIndexedDbBackend.prototype.ready = async function (
      this: IFrameIndexedDbBackend,
    ) {
      tries++;
      if (tries === 1) return false;
      Object.assign(this, { iframeWindow: frame });
      return true;
    };

    const proxy = new StorageProxy();
    expect(await pump(proxy.getImpl())).toBe(IMPL_IFRAME_INDEXED_DB);
    expect(tries).toBe(2);
  });
});
