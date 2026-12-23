// THIS IS AN APHELION UI FILE
import { afterEach, describe, expect, it, jest, spyOn } from 'bun:test';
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
    removed: [] as string[],
    saved: {} as Record<string, unknown>,
  };
  const frame = {
    seen,
    postMessage: async (message: {
      type: string;
      key: string;
      requestId?: number;
      value?: unknown;
    }) => {
      if (message.type === 'set') {
        seen.writes.push(message.key);
        seen.saved[message.key] = message.value;
      }
      if (message.type === 'remove') seen.removed.push(message.key);
      if (message.type !== 'get') return;
      seen.gets++;
      const reply = await answer(message.key);
      window.dispatchEvent(
        new MessageEvent('message', {
          data: { key: message.key, requestId: message.requestId, ...reply },
          source: frame as unknown as Window,
        }),
      );
    },
  };
  return frame;
}

function backendOver(answer: (key: string) => Reply | Promise<Reply>) {
  const backend = new IFrameIndexedDbBackend();
  const frame = fakeIframe(answer);
  Object.assign(backend, { iframeWindow: frame });
  return { backend, seen: frame.seen };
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
    const backend = new IFrameIndexedDbBackend();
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
    const { backend, seen } = backendOver(() =>
      seen.gets === 1
        ? { error: 'InvalidStateError' }
        : { value: { fontSize: 16 } },
    );

    expect(await backend.get('panel-settings')).toEqual({ fontSize: 16 });
    expect(seen.gets).toBe(2);
    expect(backend.unreadReason('panel-settings')).toBeUndefined();
    await backend.set('panel-settings', {});
    expect(seen.writes).toEqual(['panel-settings']);
  });

  it('ignores a late error from a timed-out attempt while retrying', async () => {
    jest.useFakeTimers();
    const replies: Array<(reply: Reply) => void> = [];
    const { backend } = backendOver(
      () => new Promise((resolve) => replies.push(resolve)),
    );
    const read = backend.get('chat-state');
    jest.advanceTimersByTime(5000);
    for (let tick = 0; tick < 10; tick++) await Promise.resolve();
    expect(replies).toHaveLength(2);
    replies[0]({ error: 'InvalidStateError' });
    replies[1]({ value: { pages: ['main', 'radio'] } });
    expect(await read).toEqual({ pages: ['main', 'radio'] });
  });

  it('accepts a slow first success while the same read is retrying', async () => {
    jest.useFakeTimers();
    const { backend, seen } = backendOver(
      () =>
        new Promise((resolve) =>
          setTimeout(() => resolve({ value: 42 }), 6000),
        ),
    );
    const read = backend.get('chat-messages');
    jest.advanceTimersByTime(5000);
    for (let tick = 0; tick < 10; tick++) await Promise.resolve();
    jest.advanceTimersByTime(1000);
    for (let tick = 0; tick < 10; tick++) await Promise.resolve();
    jest.advanceTimersByTime(4000);
    expect(await read).toBe(42);
    expect(seen.gets).toBe(2);
  });

  it('does not accept an old probe reply as an answer to a new read', async () => {
    jest.useFakeTimers();
    const replies: Array<(reply: Reply) => void> = [];
    const { backend, seen } = backendOver(
      () => new Promise((resolve) => replies.push(resolve)),
    );
    expect(await timeOut(backend.get('chat-state'))).toBeUndefined();
    const read = backend.get('chat-state');
    replies[0]({ value: undefined });
    replies[1]({ value: undefined });
    replies[2]({ value: 'current' });
    expect(await read).toBe('current');
    expect(seen.gets).toBe(3);
  });

  it('still reads from a hosted iframe that only echoes the key', async () => {
    const backend = new IFrameIndexedDbBackend();
    const frame = {
      postMessage: ({ key }: { key: string }) =>
        window.dispatchEvent(
          new MessageEvent('message', {
            source: frame as unknown as Window,
            data: { key, value: 'legacy' },
          }),
        ),
    };
    Object.assign(backend, { iframeWindow: frame });
    expect(await backend.get('chat-state')).toBe('legacy');
  });

  it('protects each unanswered key and retries it once', async () => {
    jest.useFakeTimers();
    const { backend, seen } = backendOver(() => new Promise(() => {}));

    expect(await timeOut(backend.get('panel-settings'))).toBeUndefined();
    expect(seen.gets).toBe(2);
    await backend.set('panel-settings', {});
    expect(seen.writes).toEqual([]);

    expect(await timeOut(backend.get('chat-state'))).toBeUndefined();
    expect(seen.gets).toBe(4);
    expect(backend.unreadReason('chat-state')).toBe('timeout');
    await backend.set('chat-state', {});
    expect(seen.writes).toEqual([]);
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
  async function proxyOver(answer: (key: string) => Reply | Promise<Reply>) {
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
    return {
      proxy,
      writes: frame.seen.writes,
      removed: frame.seen.removed,
      saved: frame.seen.saved,
      warnings,
    };
  }

  it('does not import into a store that did not answer', async () => {
    const { writes, warnings } = await proxyOver(() => ({
      error: 'InvalidStateError',
    }));
    expect(writes).toEqual([]);
    expect(warnings).toEqual([]);
  });

  it('does not warn about a failed probe when the actual load succeeds', async () => {
    let historyReads = 0;
    const { proxy, writes, warnings } = await proxyOver((key) => {
      if (key !== 'chat-messages') return {};
      if (++historyReads <= 2) return { error: 'InvalidStateError' };
      return { value: [{ text: 'hello' }] };
    });
    expect(writes).toEqual([]);
    expect(await proxy.get('chat-messages')).toEqual([{ text: 'hello' }]);
    expect(warnings).toEqual([]);
  });

  for (const other of [
    'byondstorage-migrated',
    'telemetry',
    'tgui-commandbar-mode',
  ]) {
    it(`keeps the tab retry after a failed ${other} read`, async () => {
      let tries = 0;
      const { proxy, warnings } = await proxyOver((key) => {
        if (key === other) return { error: 'InvalidStateError' };
        if (key === 'byondstorage-migrated') return { value: true };
        if (++tries === 1) return { error: 'InvalidStateError' };
        return { value: { pages: ['main', 'radio'] } };
      });
      if (other !== 'byondstorage-migrated') await proxy.get(other);
      expect(await proxy.get('chat-state')).toEqual({
        pages: ['main', 'radio'],
      });
      expect(warnings).toEqual([]);
    });
  }

  for (const [failed, label] of [
    ['panel-settings', 'settings'],
    ['chat-state', 'tabs'],
    ['chat-messages', 'history'],
  ]) {
    it(`names only the failed ${label} read and keeps that key protected`, async () => {
      const { proxy, writes, warnings } = await proxyOver((key) =>
        key === failed ? { error: 'InvalidStateError' } : { value: true },
      );
      const keys = ['panel-settings', 'chat-state', 'chat-messages'];
      await Promise.all(keys.map((key) => proxy.get(key)));
      for (const key of keys) await proxy.set(key, {});
      expect(writes).toEqual(keys.filter((key) => key !== failed));
      expect(warnings).toEqual([expect.stringContaining(label)]);
    });
  }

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

  it('only offers replacement after an actual failed history load', async () => {
    const { proxy, writes } = await proxyOver((key) =>
      key === 'chat-state' ? { error: 'InvalidStateError' } : {},
    );
    expect(await proxy.replaceChatHistory([])).toBe(false);
    await proxy.get('chat-state');
    await proxy.get('chat-messages');
    expect(proxy.canReplaceChatHistory()).toBe(false);
    expect(await proxy.replaceChatHistory([])).toBe(false);
    expect(writes).toEqual([]);
  });

  it('starts a new log when the browser says the old one is gone', async () => {
    const { proxy, saved, removed, warnings } = await proxyOver((key) =>
      key === 'chat-messages'
        ? { error: 'NotReadableError: Data lost due to missing file.' }
        : { value: true },
    );
    expect(await proxy.get('chat-messages')).toBeUndefined();
    expect(warnings).toEqual([expect.stringContaining('history')]);
    expect(removed).toEqual(['chat-messages']);
    expect(proxy.canReplaceChatHistory()).toBe(false);

    const log = [{ text: 'this session' }];
    await proxy.set('chat-messages', log);
    expect(saved['chat-messages']).toEqual(log);
  });

  it('resumes history saves only after verifying the confirmed replacement', async () => {
    const key = 'chat-messages';
    const current = [{ text: 'this session' }];
    let verify: (reply: Reply) => void = () => {};
    let failed = true;
    const { proxy, writes, saved } = await proxyOver((readKey) => {
      if (readKey !== key) return { value: true };
      if (failed) return { error: 'InvalidStateError' };
      return new Promise((resolve) => {
        verify = resolve;
      });
    });
    await proxy.get(key);
    expect(proxy.canReplaceChatHistory()).toBe(true);
    await proxy.set(key, []);
    expect(writes).toEqual([]);
    failed = false;
    const attempt = proxy.replaceChatHistory(current);
    expect(await proxy.replaceChatHistory([])).toBe(false);
    await proxy.set(key, []);
    expect(saved[key]).toEqual(current);
    verify({ value: [{ text: 'old log' }] });
    expect(await attempt).toBe(false);
    await proxy.set(key, []);
    expect(writes).toEqual([key]);
    expect(proxy.canReplaceChatHistory()).toBe(true);

    const retry = proxy.replaceChatHistory(current);
    await proxy.set(key, []);
    verify({ value: structuredClone(saved[key]) });
    expect(await retry).toBe(true);
    expect(proxy.canReplaceChatHistory()).toBe(false);
    await proxy.set(key, [{ text: 'next message' }]);
    expect(writes).toEqual([key, key, key]);
    const reconnect = await proxyOver((readKey) => ({ value: saved[readKey] }));
    expect(await reconnect.proxy.get(key)).toEqual([{ text: 'next message' }]);
    expect(reconnect.warnings).toEqual([]);
  });

  it('keeps history protected if replacement verification times out', async () => {
    jest.useFakeTimers();
    const { proxy, writes, warnings } = await proxyOver((key) =>
      key === 'chat-messages' ? new Promise(() => {}) : { value: true },
    );
    await timeOut(proxy.get('chat-messages'));
    expect(warnings).toEqual([
      expect.stringContaining('Timed out loading your chat history'),
    ]);
    expect(await timeOut(proxy.replaceChatHistory([]))).toBe(false);
    await proxy.set('chat-messages', []);
    expect(writes).toEqual(['chat-messages']);
    expect(proxy.canReplaceChatHistory()).toBe(true);
  });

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
