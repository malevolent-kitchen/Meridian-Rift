/**
 * Browser-agnostic abstraction of key-value web storage.
 *
 * @file
 * @copyright 2020 Aleksej Komarov
 * @license MIT
 */

export const IMPL_HUB_STORAGE = 1;
export const IMPL_IFRAME_INDEXED_DB = 2;

export type StorageImplementation =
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
const persistedStorageKeys = ['panel-settings', 'chat-state', 'chat-messages'];
const legacyHubMigrationKeys = ['panel-settings'];
// APHELION EDIT ADDITION START - CHAT_SETTINGS
/** What one try at a read returns if the iframe errored or didn't answer in time */
const NO_ANSWER = Symbol('no answer');
/** The key the panel's settings are saved under */
const SETTINGS_KEY = 'panel-settings';
/**
 * Where a copy of the panel's settings is kept in byondstorage. byond deletes week-old files from its cache folder when it starts,
 * and the iframe's store is in there, so every so often it comes back empty. byondstorage is kept outside of that folder
 */
const SETTINGS_BACKUP_KEY = 'meridian-panel-settings';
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
      return JSON.parse(value);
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
// APHELION EDIT ADDITION START - CHAT_SETTINGS

/** Whether byondstorage was already on when the page loaded. It has to be asked now: once it's been turned off, window.hubStorage is still there and just saves nothing */
const hubStorageStartedOn = testHubStorage();
/** The last use of byondstorage. Uses go one after another, so one can't turn it off under the next */
let lastHubStorageUse: Promise<unknown> = Promise.resolve();

/** Turns byondstorage on. Returns whether it came up */
function turnOnHubStorage(): Promise<boolean> {
  if (hubStorageStartedOn) return Promise.resolve(true);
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

/** Runs `use` with byondstorage turned on, and turns it back off after. Returns NO_ANSWER if it didn't come up or `use` threw */
function withHubStorage<T>(
  use: (hub: HubStorageBackend) => Promise<T>,
): Promise<T | typeof NO_ANSWER> {
  const thisUse = lastHubStorageUse.then(async () => {
    try {
      if (!(await turnOnHubStorage())) return NO_ANSWER;
      return await use(new HubStorageBackend());
    } catch {
      return NO_ANSWER;
    } finally {
      if (!hubStorageStartedOn) {
        Byond.winset(null, 'browser-options', '-byondstorage');
      }
    }
  });
  lastHubStorageUse = thisUse;
  return thisUse;
}

/** Returns the backed up settings, or undefined if there's no backup or it's unreadable */
async function readSettingsBackup(hub: HubStorageBackend): Promise<any> {
  try {
    return await hub.get(SETTINGS_BACKUP_KEY);
  } catch {
    return undefined;
  }
}
// APHELION EDIT ADDITION END

export class IFrameIndexedDbBackend implements StorageBackend { // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: class IFrameIndexedDbBackend implements StorageBackend {
  public impl: StorageImplementation;

  private documentElement: HTMLIFrameElement;
  private iframeWindow: Window;
  private onReadTimeout: (key: string) => void;
  // keys we asked for but never heard back about. this is like, so we can differientate them from "keys that just had no value at all"
  private unreadKeys = new Set<string>();
  // APHELION EDIT ADDITION START - CHAT_SETTINGS
  /** Whether a failed read gets a second try. Turned off after a read fails twice, since the store's likely down */
  private retryReads = true;
  // APHELION EDIT ADDITION END

  constructor(onReadTimeout: (key: string) => void) {
    this.impl = IMPL_IFRAME_INDEXED_DB;
    this.onReadTimeout = onReadTimeout;
  }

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

      fetch(Byond.storageCdn, { method: 'HEAD' })
        .then((response) => {
          if (response.status !== 200) {
            resolveReady(false);
          }
        })
        .catch(() => {
          resolveReady(false);
        });

      window.addEventListener('message', listener);
    });

    this.documentElement = document.body.appendChild(iframe);
    if (!this.documentElement.contentWindow) {
      return new Promise((res) => res(false));
    }

    this.iframeWindow = this.documentElement.contentWindow;

    return completePromise;
  }

  // APHELION EDIT ADDITION START - CHAT_SETTINGS
  /** Returns the saved value, or undefined if nothing's saved or the store didn't answer */
  async get(key: string): Promise<any> {
    // the key counts as unread until we get an answer, so nothing saves over it while we wait
    this.unreadKeys.add(key);
    let value = await this.ask(key);
    // a store that was only slow usually answers the second time
    if (value === NO_ANSWER && this.retryReads) value = await this.ask(key);
    if (value === NO_ANSWER) {
      // warn only the first time a read fails both tries
      if (this.retryReads) this.onReadTimeout(key);
      this.retryReads = false;
      return undefined;
    }
    this.unreadKeys.delete(key);
    return value;
  }

  /** Lets `key` be saved even though it couldn't be read */
  markRead(key: string): void {
    this.unreadKeys.delete(key);
  }

  /** Whether we asked for `key` and the store didn't answer */
  isUnread(key: string): boolean {
    return this.unreadKeys.has(key);
  }

  /** Stops `key` from being saved, for when we couldn't find out what the player had under it */
  markUnread(key: string): void {
    this.unreadKeys.add(key);
  }

  /** Throws out the iframe that didn't load and tries a new one */
  async retryReady(): Promise<boolean | null> {
    await this.destroy();
    return this.ready();
  }

  // APHELION EDIT ADDITION END
  private async ask(key: string): Promise<any> { // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: async get(key: string): Promise<any> {
    const promise = new Promise((resolve) => {
      const listener = (message: MessageEvent) => {
        if (
          message.source === this.iframeWindow &&
          message.data.key &&
          message.data.key === key
        ) {
          clearTimeout(timeout);
          window.removeEventListener('message', listener);
          // this.unreadKeys.delete(key); // APHELION EDIT REMOVAL - CHAT_SETTINGS
          resolve('error' in message.data ? NO_ANSWER : message.data.value); // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: resolve(message.data.value);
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

    this.iframeWindow.postMessage({ type: 'get', key: key }, '*');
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
export class StorageProxy { // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: class StorageProxy {
  private backendPromise: Promise<StorageBackend>;
  private diagnostics: StorageDiagnostic[] = [];
  private listener?: (diagnostic: StorageDiagnostic) => void;
  // APHELION EDIT ADDITION START - CHAT_SETTINGS
  /** Keys with a read still out. Nothing saves over them until it's back, since all there is to save before that is the defaults */
  private beingRead = new Set<string>();
  /** Whether the settings backup can be saved over. Not before we know the settings we hold are the player's, so the defaults never replace a backup we couldn't read */
  private canBackUpSettings = false;
  /** The newest settings waiting to be backed up */
  private settingsToBackUp: unknown;
  /** Whether the waiting settings are only what we loaded. Those fill a missing backup and never replace one, since another server's copy of this code shares it */
  private onlyFillingBackup = false;
  private settingsBackupTimer?: ReturnType<typeof setTimeout>;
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
        const iframe = new IFrameIndexedDbBackend(() => // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: const iframe = new IFrameIndexedDbBackend((key) =>
          this.log(
            'warn',
            "Some of your saved chat data didn't load in time. Using defaults for now, and not saving over what you had.", // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: `Timed out reading '${key}'. Using defaults for now, and not saving over what you had.`,
          ),
        );

        if ((await iframe.ready()) === true || (await iframe.retryReady()) === true) { // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: if ((await iframe.ready()) === true) {
          this.log('info', `Using iframe storage (${Byond.storageCdn})`);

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
                  const settings = (await readSettingsBackup(hub)) ?? (await hub.get(setting)); // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: const settings = await hub.get(setting);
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

      if (testHubStorage()) {
        this.log('warn', 'Falling back to hubStorage (byondstorage)');
        return new HubStorageBackend();
      }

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
    })();
  }

  async getImpl(): Promise<StorageImplementation> {
    return (await this.backendPromise).impl;
  }

  // APHELION EDIT ADDITION START - CHAT_SETTINGS
  /** Returns what's saved under `key`. If the store has lost the panel's settings, they're brought back from the backup first */
  async get(key: string): Promise<any> {
    if (!persistedStorageKeys.includes(key)) return this.getStored(key);
    this.beingRead.add(key);
    try {
      const stored = await this.getStored(key);
      return key === SETTINGS_KEY ? await this.orBackedUpSettings(stored) : stored;
    } finally {
      this.beingRead.delete(key);
    }
  }

  /** Takes the settings the store gave us. Returns them, or the backed up ones if the store answered that it has none */
  private async orBackedUpSettings(stored: unknown): Promise<unknown> {
    const backend = await this.backendPromise;
    if (!(backend instanceof IFrameIndexedDbBackend)) return stored;
    if (stored !== undefined) {
      this.canBackUpSettings = true;
      this.backUpSettings(stored, true);
      return stored;
    }
    // the store didn't answer, so the player's settings may well still be in it
    if (backend.isUnread(SETTINGS_KEY)) return undefined;

    const backup = await withHubStorage(readSettingsBackup);
    if (backup === NO_ANSWER) {
      // we can't tell a new player from one whose store got emptied, so save nothing and look again next time
      backend.markUnread(SETTINGS_KEY);
      this.log(
        'warn',
        "Your saved settings couldn't be checked. Using defaults for now, and not saving over what you had.",
      );
      return undefined;
    }
    this.canBackUpSettings = true;
    if (backup === undefined) return undefined;

    await backend.set(SETTINGS_KEY, backup);
    this.log('info', 'Saved settings were gone, restored from byondstorage');
    return backup;
  }

  /** Copies `settings` to the backup once they've sat unchanged for a moment. With `onlyFilling`, only if there's no backup yet */
  private backUpSettings(settings: unknown, onlyFilling = false): void {
    if (!this.canBackUpSettings) return;
    this.settingsToBackUp = settings;
    this.onlyFillingBackup = onlyFilling;
    clearTimeout(this.settingsBackupTimer);
    this.settingsBackupTimer = setTimeout(() => {
      const newest = this.settingsToBackUp;
      const onlyFill = this.onlyFillingBackup;
      withHubStorage(async (hub) => {
        const backedUp = await readSettingsBackup(hub);
        if (onlyFill && backedUp !== undefined) return;
        // a save rewrites the whole byondstorage file, so skip it when nothing's new
        if (JSON.stringify(backedUp) === JSON.stringify(newest)) return;
        await hub.set(SETTINGS_BACKUP_KEY, newest);
      });
    }, SETTINGS_BACKUP_DELAY);
  }

  // APHELION EDIT ADDITION END
  private async getStored(key: string): Promise<any> { // APHELION EDIT CHANGE - CHAT_SETTINGS - ORIGINAL: async get(key: string): Promise<any> {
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

  // APHELION EDIT ADDITION START - CHAT_SETTINGS
  /** Lets `keys` be saved even if they couldn't be read, like when the player imports a settings file */
  async allowSaving(...keys: string[]): Promise<void> {
    const backend = await this.backendPromise;
    if (!(backend instanceof IFrameIndexedDbBackend)) return;
    for (const key of keys) backend.markRead(key);
    if (keys.includes(SETTINGS_KEY)) this.canBackUpSettings = true;
  }

  // APHELION EDIT ADDITION END
  async set(key: string, value: any): Promise<void> {
    if (this.beingRead.has(key)) return; // APHELION EDIT ADDITION - CHAT_SETTINGS
    const backend = await this.backendPromise;
    // return backend.set(key, value); // APHELION EDIT REMOVAL - CHAT_SETTINGS
    // APHELION EDIT ADDITION START - CHAT_SETTINGS
    await backend.set(key, value);
    if (key === SETTINGS_KEY) this.backUpSettings(value);
    // APHELION EDIT ADDITION END
  }

  async remove(key: string): Promise<void> {
    const backend = await this.backendPromise;
    return backend.remove(key);
  }

  async clear(): Promise<void> {
    const backend = await this.backendPromise;
    return backend.clear();
  }
}

export const storage = new StorageProxy();
