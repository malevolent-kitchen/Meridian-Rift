/**
 * Browser-agnostic abstraction of key-value web storage.
 *
 * @file
 * @copyright 2020 Aleksej Komarov
 * @license MIT
 */

// APHELION EDIT ADDITION START - CHAT_SETTINGS
import { isEqual } from 'es-toolkit';

export const IMPL_UNAVAILABLE = 0;
// APHELION EDIT ADDITION END
export const IMPL_HUB_STORAGE = 1;
export const IMPL_IFRAME_INDEXED_DB = 2;

export type StorageImplementation =
  | typeof IMPL_UNAVAILABLE // APHELION EDIT ADDITION - CHAT_SETTINGS
  | typeof IMPL_HUB_STORAGE
  | typeof IMPL_IFRAME_INDEXED_DB;

type StorageBackend = {
  impl: StorageImplementation;
  get(key: string): Promise<any>;
  set(key: string, value: any): Promise<void>;
  remove(key: string): Promise<void>;
  clear(): Promise<void>;
};

export type StorageDiagnostic = {
  level: 'info' | 'warn' | 'error';
  message: string;
};

const testGeneric = (testFn: () => boolean) => (): boolean => {
  try {
    return Boolean(testFn());
  } catch {
    return false;
  }
};

const testHubStorage = testGeneric(
  () => window.hubStorage && !!window.hubStorage.getItem,
);

const STORAGE_CDN_TIMEOUT = 5000;
// APHELION EDIT CHANGE START - CHAT_SETTINGS
// ORIGINAL: const persistedStorageKeys = ['panel-settings', 'chat-state', 'chat-messages'];
const chatDataLabels = new Map([
  ['panel-settings', 'chat settings'],
  ['chat-state', 'chat tabs'],
  ['chat-messages', 'chat history'],
]);
const persistedStorageKeys = [...chatDataLabels.keys()];
// APHELION EDIT CHANGE END
// const legacyHubMigrationKeys = ['panel-settings']; // APHELION EDIT REMOVAL - CHAT_SETTINGS
// APHELION EDIT ADDITION START - CHAT_SETTINGS
/** A missing reply and an explicit read error are both different from an empty key. */
const NO_ANSWER = Symbol('no answer');
const READ_ERROR = Symbol('read error');
/** A damaged or lost save can be replaced, but must never trigger a legacy import. */
const DAMAGED = Symbol('damaged');
/** The key the panel's settings are saved under */
const SETTINGS_KEY = 'panel-settings';
/**
 * Where a copy of the panel's settings is kept in byondstorage. byond deletes week-old files from its cache folder when it starts,
 * and the iframe's store is in there, so every so often it comes back empty. byondstorage is kept outside of that folder
 */
const SETTINGS_BACKUP_KEY = 'meridian-panel-settings';
const TAB_BACKUP_KEY = 'meridian-chat-state';
const backupKeys = new Map([
  [SETTINGS_KEY, SETTINGS_BACKUP_KEY],
  ['chat-state', TAB_BACKUP_KEY],
]);
/** How long byondstorage gets to turn on */
const HUB_STORAGE_TIMEOUT = 2000;
/** How long the settings have to sit unchanged before they're backed up, so dragging a slider is one save */
const SETTINGS_BACKUP_DELAY = 1000;
// APHELION EDIT ADDITION END

class HubStorageBackend implements StorageBackend {
  public impl: StorageImplementation;

  constructor() {
    this.impl = IMPL_HUB_STORAGE;
  }

  async get(key: string): Promise<any> {
    const value = await window.hubStorage.getItem(key);
    if (typeof value === 'string') {
      return parseHubValue(value); // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: return JSON.parse(value);
    }
    return undefined;
  }

  async set(key: string, value: any): Promise<void> {
    window.hubStorage.setItem(key, JSON.stringify(value));
  }

  async remove(key: string): Promise<void> {
    window.hubStorage.removeItem(key);
  }

  async clear(): Promise<void> {
    window.hubStorage.clear();
  }
}
// class IFrameIndexedDbBackend implements StorageBackend { // APHELION EDIT REMOVAL - CHAT_SETTINGS
// APHELION EDIT ADDITION START - CHAT_SETTINGS

function parseHubValue(value: string): unknown {
  try {
    return JSON.parse(value);
  } catch {
    return DAMAGED;
  }
}

/** Chromium answers with a NotReadableError once the file a value was in is gone. Any other error might pass */
function readReply(reply: { value?: unknown; error?: string }): unknown {
  if (reply.error === undefined) return reply.value;
  return reply.error.startsWith('NotReadableError') ? DAMAGED : READ_ERROR;
}

function hasSavedValue(value: unknown): boolean {
  return value !== undefined && value !== DAMAGED;
}

/** The last use of byondstorage. Uses go one after another, so one can't turn it off under the next */
let lastHubStorageUse: Promise<unknown> = Promise.resolve();

/** Turns byondstorage on. Returns whether it came up */
function turnOnHubStorage(): Promise<boolean> {
  const cameUp = new Promise<boolean>((resolve) => {
    const onUpdated = () => {
      clearTimeout(timeout);
      // the event comes a little before byondstorage is really there
      setTimeout(() => resolve(testHubStorage()), 1);
    };
    const timeout = setTimeout(() => {
      document.removeEventListener('byondstorageupdated', onUpdated);
      resolve(false);
    }, HUB_STORAGE_TIMEOUT);
    document.addEventListener('byondstorageupdated', onUpdated, { once: true });
  });
  Byond.winset(null, 'browser-options', '+byondstorage');
  return cameUp;
}

/** Only an absent Meridian backup permits falling back to the old shared key. */
async function readHubSettings(hub: HubStorageBackend): Promise<unknown> {
  const backup = await hub.get(SETTINGS_BACKUP_KEY);
  return backup === undefined ? hub.get(SETTINGS_KEY) : backup;
}

export class IFrameIndexedDbBackend implements StorageBackend {
  // APHELION EDIT ADDITION END
  public impl: StorageImplementation;

  private documentElement: HTMLIFrameElement;
  private iframeWindow: Window;
  /* // APHELION EDIT REMOVAL START - CHAT_SETTINGS
  private onReadTimeout: (key: string) => void;
  // keys we asked for but never heard back about. this is like, so we can differientate them from "keys that just had no value at all"
  private unreadKeys = new Set<string>();

  constructor(onReadTimeout: (key: string) => void) {
    this.impl = IMPL_IFRAME_INDEXED_DB;
    this.onReadTimeout = onReadTimeout;
  }
  */ // APHELION EDIT REMOVAL END
  // APHELION EDIT ADDITION START - CHAT_SETTINGS
  private unreadKeys = new Map<string, 'pending' | 'timeout' | 'error'>();
  private nextRequestId = 0;

  constructor() {
    this.impl = IMPL_IFRAME_INDEXED_DB;
  }
  // APHELION EDIT ADDITION END

  async ready(): Promise<boolean | null> {
    const iframe = document.createElement('iframe');
    iframe.style.display = 'none';
    iframe.allow = 'storage-access';
    iframe.src = Byond.storageCdn;

    const completePromise: Promise<boolean> = new Promise((resolve) => {
      const listener = (message: MessageEvent) => {
        if (
          message.source === iframe.contentWindow &&
          message.data === 'ready'
        ) {
          resolveReady(true);
        }
      };
      const resolveReady = (ready: boolean) => {
        clearTimeout(timeout);
        window.removeEventListener('message', listener);
        resolve(ready);
      };
      const timeout = setTimeout(
        () => resolveReady(false),
        STORAGE_CDN_TIMEOUT,
      );

      /* // APHELION EDIT REMOVAL START - CHAT_SETTINGS - An independent HEAD request can fail even when this iframe is usable.
      fetch(Byond.storageCdn, { method: 'HEAD' })
        .then((response) => {
          if (response.status !== 200) {
            resolveReady(false);
          }
        })
        .catch(() => {
          resolveReady(false);
        });
      */ // APHELION EDIT REMOVAL END

      window.addEventListener('message', listener);
    });

    this.documentElement = document.body.appendChild(iframe);
    if (!this.documentElement.contentWindow) {
      return new Promise((res) => res(false));
    }

    this.iframeWindow = this.documentElement.contentWindow;

    return completePromise;
  }

  // async get(key: string): Promise<any> { // APHELION EDIT REMOVAL - CHAT_SETTINGS
  // APHELION EDIT ADDITION START - CHAT_SETTINGS
  /** Returns the saved value, or undefined if nothing's saved or the store didn't answer */
  async get(key: string): Promise<any> {
    // A failed migration check or unrelated read must not cost chat its retry.
    this.unreadKeys.set(key, 'pending');
    let previousId: number | undefined;
    for (let attempt = 0; attempt < 2; attempt++) {
      const requestId = ++this.nextRequestId;
      const value = await this.ask(key, requestId, previousId);
      if (value !== NO_ANSWER && value !== READ_ERROR) {
        this.unreadKeys.delete(key);
        return value;
      }
      if (value === NO_ANSWER) previousId = requestId;
      this.unreadKeys.set(key, value === NO_ANSWER ? 'timeout' : 'error');
    }
    return undefined;
  }

  /** Lets `key` be saved even though it couldn't be read */
  markRead(key: string): void {
    this.unreadKeys.delete(key);
  }

  unreadReason(key: string) {
    return this.unreadKeys.get(key);
  }

  /** Throws out the iframe that didn't load and tries a new one */
  async retryReady(): Promise<boolean | null> {
    await this.destroy();
    return this.ready();
  }

  private async ask(
    key: string,
    requestId: number,
    previousId?: number,
  ): Promise<any> {
    // APHELION EDIT ADDITION END
    const promise = new Promise((resolve) => {
      const listener = (message: MessageEvent) => {
        /* // APHELION EDIT REMOVAL START - CHAT_SETTINGS
        if (
          message.source === this.iframeWindow &&
          message.data.key &&
          message.data.key === key
        ) {
        */ // APHELION EDIT REMOVAL END
        // APHELION EDIT ADDITION START - CHAT_SETTINGS
        const reply = message.data;
        if (message.source !== this.iframeWindow || reply?.key !== key) return;
        // A slow success can still complete this read during its retry. A late
        // error cannot fail the retry. Older hosted iframes only echo the key.
        if (
          reply.requestId === undefined ||
          reply.requestId === requestId ||
          (reply.requestId === previousId && !('error' in reply))
        ) {
          // APHELION EDIT ADDITION END
          clearTimeout(timeout);
          window.removeEventListener('message', listener);
          // this.unreadKeys.delete(key); // APHELION EDIT REMOVAL - CHAT_SETTINGS
          resolve(readReply(reply)); // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: resolve(message.data.value);
        }
      };
      const timeout = setTimeout(() => {
        window.removeEventListener('message', listener);
        /* // APHELION EDIT REMOVAL START - CHAT_SETTINGS
        this.unreadKeys.add(key);
        this.onReadTimeout(key);
        */ // APHELION EDIT REMOVAL END
        resolve(NO_ANSWER); // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: resolve(undefined);
      }, STORAGE_CDN_TIMEOUT);

      window.addEventListener('message', listener);
    });

    this.iframeWindow.postMessage({ type: 'get', key, requestId }, '*'); // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: this.iframeWindow.postMessage({ type: 'get', key: key }, '*');
    return promise;
  }

  async set(key: string, value: any): Promise<void> {
    if (this.unreadKeys.has(key)) return;
    this.iframeWindow.postMessage({ type: 'set', key: key, value: value }, '*');
  }

  async remove(key: string): Promise<void> {
    this.iframeWindow.postMessage({ type: 'remove', key: key }, '*');
  }

  async clear(): Promise<void> {
    this.iframeWindow.postMessage({ type: 'clear' }, '*');
  }

  async destroy(): Promise<void> {
    document.body.removeChild(this.documentElement);
  }
}

/**
 * Web Storage Proxy object, which selects the best backend available
 * depending on the environment.
 */
/* // APHELION EDIT REMOVAL START - CHAT_SETTINGS
class StorageProxy {
  private backendPromise: Promise<StorageBackend>;
*/ // APHELION EDIT REMOVAL END
// APHELION EDIT ADDITION START - CHAT_SETTINGS
export class StorageProxy {
  private backendPromise: Promise<StorageBackend | undefined>;
  // APHELION EDIT ADDITION END
  private diagnostics: StorageDiagnostic[] = [];
  private listener?: (diagnostic: StorageDiagnostic) => void;
  // APHELION EDIT ADDITION START - CHAT_SETTINGS
  /** A successful load or an explicit import permits saves on either backend. */
  private writable = new Set<string>();
  private loading = new Map<string, Promise<unknown>>();
  // BYOND leaves a handle behind after disabling storage. Check it only at startup.
  private readonly hubStartedOn = testHubStorage();
  private settingsBackupTimer?: ReturnType<typeof setTimeout>;
  /** Only a failed history load can offer a player-confirmed replacement. */
  private unreadHistory?: IFrameIndexedDbBackend;
  private loadedTabs?: unknown;
  private lastTabs?: unknown;
  // APHELION EDIT ADDITION END

  private log(level: StorageDiagnostic['level'], message: string) {
    const diagnostic = { level, message };
    this.diagnostics.push(diagnostic);
    this.listener?.(diagnostic);
  }

  /** Calls `listener` with every diagnostic logged so far, then with each new one as it happens. */
  subscribe(listener: (diagnostic: StorageDiagnostic) => void): void {
    this.listener = listener;
    for (const diagnostic of this.diagnostics) {
      listener(diagnostic);
    }
  }

  constructor() {
    this.backendPromise = (async () => {
      // Prefer the configured iframe storage when available. hubStorage may
      // already be enabled by another window/server, but the iframe origin is
      // the server-configured storage boundary.
      if (Byond.storageCdn) {
        /* // APHELION EDIT REMOVAL START - CHAT_SETTINGS
        const iframe = new IFrameIndexedDbBackend((key) =>
          this.log(
            'warn',
            `Timed out reading '${key}'. Using defaults for now, and not saving over what you had.`,
          ),
        );

        if ((await iframe.ready()) === true) {
        */ // APHELION EDIT REMOVAL END
        // APHELION EDIT ADDITION START - CHAT_SETTINGS
        const iframe = new IFrameIndexedDbBackend();

        if (
          (await iframe.ready()) === true ||
          (await iframe.retryReady()) === true
        ) {
          // APHELION EDIT ADDITION END
          this.log('info', `Using iframe storage (${Byond.storageCdn})`);

          /* // APHELION EDIT REMOVAL START - CHAT_SETTINGS - migrate() does this now.
          if (await iframe.get('byondstorage-migrated')) return iframe;

          const iframeHasPersistedStorage = (
            await Promise.all(
              persistedStorageKeys.map((setting) => iframe.get(setting)),
            )
          ).some((settings) => settings !== undefined);

          if (!iframeHasPersistedStorage) {
            this.log(
              'info',
              'No existing iframe data, migrating from byondstorage',
            );
            const hubStorageWasEnabled = testHubStorage();
            if (!hubStorageWasEnabled) {
              Byond.winset(null, 'browser-options', '+byondstorage');

              await new Promise<void>((resolve) => {
                document.addEventListener(
                  'byondstorageupdated',
                  () => {
                    // This event is emitted *before* byondstorage is actually
                    // created, so we have to wait a little bit before using it.
                    setTimeout(resolve, 1);
                  },
                  { once: true },
                );
              });
            }

            const hub = new HubStorageBackend();

            // Migrate safe legacy settings from byondstorage to the IFrame.
            // Chat history may contain server-specific HTML/components from
            // other codebases that shared the old byondstorage namespace.
            await Promise.all(
              legacyHubMigrationKeys.map(async (setting) => {
                try {
                  const settings = await hub.get(setting);
                  if (settings !== undefined) {
                    await iframe.set(setting, settings);
                    this.log('info', `Migrated '${setting}' from byondstorage`);
                  }
                } catch {
                  this.log(
                    'warn',
                    `Failed to migrate '${setting}' from byondstorage`,
                  );
                }
              }),
            );

            if (!hubStorageWasEnabled) {
              Byond.winset(null, 'browser-options', '-byondstorage');
            }
          }

          await iframe.set('byondstorage-migrated', true);
          */ // APHELION EDIT REMOVAL END
          await this.migrate(iframe); // APHELION EDIT ADDITION - CHAT_SETTINGS

          return iframe;
        }

        this.log(
          'warn',
          `Iframe storage failed to load from ${Byond.storageCdn}`,
        );
        iframe.destroy();
      } else {
        this.log('info', 'No storage CDN configured');
      }

      /* // APHELION EDIT REMOVAL START - CHAT_SETTINGS
      if (testHubStorage()) {
        this.log('warn', 'Falling back to hubStorage (byondstorage)');
      */ // APHELION EDIT REMOVAL END
      // APHELION EDIT ADDITION START - CHAT_SETTINGS
      if (this.hubStartedOn || (await turnOnHubStorage())) {
        this.log(Byond.storageCdn ? 'warn' : 'info', 'Using BYOND storage.');
        // APHELION EDIT ADDITION END
        return new HubStorageBackend();
      }

      /* // APHELION EDIT REMOVAL START - CHAT_SETTINGS - turnOnHubStorage() above already tried this.
      // IFrame hasn't worked out for us, we'll need to enable byondstorage
      this.log('warn', 'Enabling byondstorage as last resort');
      Byond.winset(null, 'browser-options', '+byondstorage');

      return new Promise((resolve) => {
        const listener = () => {
          document.removeEventListener('byondstorageupdated', listener);

          // This event is emitted *before* byondstorage is actually created
          // so we have to wait a little bit before we can use it
          setTimeout(() => resolve(new HubStorageBackend()), 1);
        };

        document.addEventListener('byondstorageupdated', listener);
      });
      */ // APHELION EDIT REMOVAL END
      // APHELION EDIT ADDITION START - CHAT_SETTINGS
      this.log(
        'warn',
        'Storage is unavailable. Changes will only last this session.',
      );
      // APHELION EDIT ADDITION END
    })();
  }

  /* // APHELION EDIT REMOVAL START - CHAT_SETTINGS
  async getImpl(): Promise<StorageImplementation> {
    return (await this.backendPromise).impl;
  }
  */ // APHELION EDIT REMOVAL END
  // APHELION EDIT ADDITION START - CHAT_SETTINGS
  /** Serialize temporary uses so one backup cannot disable storage for another. */
  private withHubStorage<T>(
    use: (hub: HubStorageBackend) => Promise<T>,
  ): Promise<T | typeof NO_ANSWER> {
    const result = lastHubStorageUse.then(async () => {
      try {
        if (!this.hubStartedOn && !(await turnOnHubStorage())) return NO_ANSWER;
        return await use(new HubStorageBackend());
      } catch {
        return NO_ANSWER;
      } finally {
        if (!this.hubStartedOn) {
          Byond.winset(null, 'browser-options', '-byondstorage');
        }
      }
    });
    lastHubStorageUse = result;
    return result;
  }

  /** Only a completely empty, readable store can inherit the old shared key. */
  private async migrate(iframe: IFrameIndexedDbBackend): Promise<void> {
    const marker = 'byondstorage-migrated';
    if ((await iframe.get(marker)) || iframe.unreadReason(marker)) return;

    const values = await Promise.all(
      persistedStorageKeys.map((key) => iframe.get(key)),
    );
    if (persistedStorageKeys.some((key) => iframe.unreadReason(key))) return;

    if (values.every((value) => value === undefined)) {
      const settings = await this.withHubStorage(readHubSettings);
      if (settings === NO_ANSWER) return;
      if (hasSavedValue(settings)) await iframe.set(SETTINGS_KEY, settings);
    }
    await iframe.set(marker, true);
  }

  async getImpl(): Promise<StorageImplementation> {
    return (await this.backendPromise)?.impl ?? IMPL_UNAVAILABLE;
  }

  // APHELION EDIT ADDITION END
  /* // APHELION EDIT REMOVAL START - CHAT_SETTINGS - Replaced by the get() and set() below.
  async get(key: string): Promise<any> {
    const backend = await this.backendPromise;
    try {
      return await backend.get(key);
    } catch {
      // usually a save that got cut off halfway, so it isn't valid json anymore. nothing in there to rescue, and letting it throw leaves chat dead on every join
      this.log(
        'warn',
        `Your saved '${key}' was unreadable, so it's starting fresh.`,
      );
      return undefined;
    }
  }

  async set(key: string, value: any): Promise<void> {
    const backend = await this.backendPromise;
    return backend.set(key, value);
  }
  */ // APHELION EDIT REMOVAL END
  // APHELION EDIT ADDITION START - CHAT_SETTINGS
  get(key: string): Promise<any> {
    if (!persistedStorageKeys.includes(key)) return this.getStored(key);
    const pending = this.loading.get(key);
    if (pending) return pending;

    this.writable.delete(key);
    if (key === 'chat-messages') this.unreadHistory = undefined;
    const read = this.getStored(key).finally(() => this.loading.delete(key));
    this.loading.set(key, read);
    return read;
  }

  private async getStored(key: string): Promise<any> {
    const backend = await this.backendPromise;
    if (!backend) return undefined;
    try {
      const backupKey = backupKeys.get(key);
      let value: unknown;
      if (
        backupKey &&
        Byond.storageCdn &&
        backend instanceof HubStorageBackend
      ) {
        value =
          key === SETTINGS_KEY
            ? await readHubSettings(backend)
            : await backend.get(backupKey);
      } else {
        value = await backend.get(key);
      }

      if (backend instanceof IFrameIndexedDbBackend) {
        // Only a failed load affects the player. Migration probes are advisory.
        const reason = backend.unreadReason(key);
        if (reason) {
          if (key === 'chat-messages') this.unreadHistory = backend;
          this.reportReadFailure(key, reason === 'timeout');
          return undefined;
        }
        if (key === SETTINGS_KEY && hasSavedValue(value)) {
          this.backUpSettings(value, true);
        } else if (backupKey && !hasSavedValue(value)) {
          // An unavailable backup must not authorize saving defaults.
          value = await this.withHubStorage((hub) => hub.get(backupKey));
          if (value === NO_ANSWER) {
            this.log(
              'warn',
              key === SETTINGS_KEY
                ? "Couldn't check your backup. Settings won't be saved this session."
                : "Couldn't check your tab backup. Tab changes won't be saved this session.",
            );
            return undefined;
          }
          if (hasSavedValue(value)) await backend.set(key, value);
        }
      }

      if (value === DAMAGED) {
        const label = chatDataLabels.get(key);
        if (label) {
          this.log(
            'warn',
            `Your saved copy of ${label} was unreadable. Starting fresh.`,
          );
        }
        // no reason to bring it up again next time
        if (backend instanceof IFrameIndexedDbBackend)
          await backend.remove(key);
        value = undefined;
      }
      if (backupKey === TAB_BACKUP_KEY) this.loadedTabs = value;
      if (persistedStorageKeys.includes(key)) this.writable.add(key);
      return value;
    } catch {
      this.reportReadFailure(key);
      return undefined;
    }
  }

  private reportReadFailure(key: string, timedOut = false): void {
    const label = chatDataLabels.get(key);
    if (!label) return;
    const problem = timedOut
      ? `Timed out loading your ${label}.`
      : `Couldn't load your ${label}.`;
    let effect =
      'Your saved copy is protected. Changes will only last this session.';
    if (key === 'chat-messages') {
      effect = this.unreadHistory
        ? 'Saving was paused to protect your old log. See Settings > General.'
        : "New messages won't be saved this session.";
    }
    this.log('warn', `${problem} ${effect}`);
  }

  private backUpSettings(settings: unknown, onlyFilling = false): void {
    clearTimeout(this.settingsBackupTimer);
    this.settingsBackupTimer = setTimeout(() => {
      this.backUp(SETTINGS_BACKUP_KEY, settings, onlyFilling);
    }, SETTINGS_BACKUP_DELAY);
  }

  // Migration saves the loaded tabs, then chat autosaves every ten seconds.
  private async backUpTabs(tabs: unknown): Promise<void> {
    if (isEqual(tabs, this.lastTabs)) return;
    const onlyFilling = isEqual(tabs, this.loadedTabs);
    if (!onlyFilling) this.loadedTabs = undefined;
    this.lastTabs = tabs;
    const result = await this.backUp(TAB_BACKUP_KEY, tabs, onlyFilling);
    if (result === NO_ANSWER && this.lastTabs === tabs) {
      this.lastTabs = undefined;
    }
  }

  /** A load can fill an absent backup. Only an edit can replace one. */
  private backUp(key: string, value: unknown, onlyFilling: boolean) {
    return this.withHubStorage(async (hub) => {
      const backup = await hub.get(key);
      if (onlyFilling && hasSavedValue(backup)) return;
      if (!isEqual(backup, value)) await hub.set(key, value);
    });
  }

  canReplaceChatHistory(): boolean {
    return !!this.unreadHistory;
  }

  /** Called only after the player confirms replacing the history that failed to load. */
  async replaceChatHistory(messages: unknown[]): Promise<boolean> {
    const iframe = this.unreadHistory;
    if (!iframe) return false;
    this.unreadHistory = undefined;
    const key = 'chat-messages';
    try {
      // Send one replacement without enabling periodic saves or deleting first.
      // Posting a write does not confirm that IndexedDB committed it.
      iframe.markRead(key);
      await iframe.set(key, messages);
      if (isEqual(await iframe.get(key), messages)) {
        this.writable.add(key);
        return true;
      }
    } catch {
      // An unavailable iframe can also reject the request before it is sent.
    }
    this.unreadHistory = iframe;
    return false;
  }

  preventSaving(key: string): void {
    this.writable.delete(key);
  }

  /** Apply an import after startup so a late read cannot undo it. */
  async allowSaving(...keys: string[]): Promise<void> {
    await Promise.all(this.loading.values());
    const backend = await this.backendPromise;
    for (const key of keys) {
      if (backend instanceof IFrameIndexedDbBackend) backend.markRead(key);
      if (key === 'chat-state') {
        this.loadedTabs = undefined;
        this.lastTabs = undefined;
      }
      this.writable.add(key);
    }
  }

  async set(key: string, value: any): Promise<void> {
    if (persistedStorageKeys.includes(key) && !this.writable.has(key)) return;
    const backend = await this.backendPromise;
    if (!backend) return;
    const backupKey = backupKeys.get(key);
    if (backupKey && Byond.storageCdn && backend instanceof HubStorageBackend) {
      return backend.set(backupKey, value);
    }
    await backend.set(key, value);
    if (backend instanceof IFrameIndexedDbBackend) {
      if (key === SETTINGS_KEY) this.backUpSettings(value);
      if (backupKey === TAB_BACKUP_KEY) this.backUpTabs(value);
    }
  }
  // APHELION EDIT ADDITION END

  async remove(key: string): Promise<void> {
    /* // APHELION EDIT REMOVAL START - CHAT_SETTINGS
    const backend = await this.backendPromise;
    return backend.remove(key);
    */ // APHELION EDIT REMOVAL END
    return (await this.backendPromise)?.remove(key); // APHELION EDIT ADDITION - CHAT_SETTINGS
  }

  async clear(): Promise<void> {
    /* // APHELION EDIT REMOVAL START - CHAT_SETTINGS
    const backend = await this.backendPromise;
    return backend.clear();
    */ // APHELION EDIT REMOVAL END
    return (await this.backendPromise)?.clear(); // APHELION EDIT ADDITION - CHAT_SETTINGS
  }
}

export const storage = new StorageProxy();
