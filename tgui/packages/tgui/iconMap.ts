// THIS IS AN APHELION UI FILE
import { atom } from 'jotai';
import { store } from './events/store';

type IconMapState = {
  url?: string;
  status: 'idle' | 'loading' | 'ready' | 'error';
};

export const iconMapStateAtom = atom<IconMapState>({ status: 'idle' });

export const readyIconMapUrlAtom = atom((get) => {
  const { status, url } = get(iconMapStateAtom);
  return status === 'ready' ? url : undefined;
});

// icon_ref_map.dm emits a resource prefix followed by six hex digits.
const ICON_REF = /^\[0xc[0-9a-f]{6}\]$/i;
const ATTEMPT_TIMEOUT = 10_000;
const RETRY_DELAYS = [1_000, 3_000];

let active:
  | { url: string; controller: AbortController; promise: Promise<void> }
  | undefined;

function validateIconMap(value: unknown): Record<string, string> {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new Error('Invalid or empty icon reference map');
  }
  const references = Object.values(value);
  if (
    !references.length ||
    references.some((ref) => typeof ref !== 'string' || !ICON_REF.test(ref))
  ) {
    throw new Error('Invalid or empty icon reference map');
  }
  return value as Record<string, string>;
}

async function fetchMap(url: string, signal: AbortSignal, retry: boolean) {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), ATTEMPT_TIMEOUT);
  try {
    const response = await fetch(url, {
      signal: AbortSignal.any([signal, controller.signal]),
      cache: retry ? 'reload' : 'default',
    });
    if (!response.ok) {
      // The server may still be streaming the error body.
      controller.abort();
      throw new Error(`HTTP ${response.status}`);
    }
    return validateIconMap(await response.json());
  } finally {
    clearTimeout(timeout);
  }
}

function waitForRetry(delay: number, signal: AbortSignal): Promise<void> {
  return new Promise((resolve) => {
    const finish = () => {
      clearTimeout(timer);
      signal.removeEventListener('abort', finish);
      resolve();
    };
    const timer = setTimeout(finish, delay);
    signal.addEventListener('abort', finish, { once: true });
    if (signal.aborted) {
      finish();
    }
  });
}

async function runLoad(url: string, signal: AbortSignal, skipCache: boolean) {
  for (let attempt = 0; attempt <= RETRY_DELAYS.length; attempt++) {
    if (signal.aborted) {
      return;
    }
    try {
      const map = await fetchMap(url, signal, skipCache || attempt > 0);
      // An older request must never overwrite a map from a newer asset message.
      if (signal.aborted) {
        return;
      }
      Byond.iconRefMap = map;
      store.set(iconMapStateAtom, { url, status: 'ready' });
      return;
    } catch (error) {
      if (signal.aborted) {
        return;
      }
      console.error(`Icon map try ${attempt + 1} failed for ${url}:`, error);
      if (attempt === RETRY_DELAYS.length) {
        store.set(iconMapStateAtom, { url, status: 'error' });
        return;
      }
      await waitForRetry(RETRY_DELAYS[attempt], signal);
    }
  }
}

/** Resolves on success, failure or cancellation. The notice reads the outcome from the store. */
export function loadIconMap(url: string): Promise<void> {
  if (active?.url === url) {
    return active.promise;
  }
  const state = store.get(iconMapStateAtom);
  if (state.url === url && state.status === 'ready') {
    return Promise.resolve();
  }

  // Bypass a cached bad response even on the first attempt after a failure.
  const failedBefore = state.url === url && state.status === 'error';
  active?.controller.abort();
  if (state.url !== url) {
    Byond.iconRefMap = {};
  }
  const controller = new AbortController();
  store.set(iconMapStateAtom, { url, status: 'loading' });
  const promise = runLoad(url, controller.signal, failedBefore).finally(() => {
    if (active?.controller === controller) {
      active = undefined;
    }
  });
  active = { url, controller, promise };
  return promise;
}

export function retryIconMap(): void {
  const state = store.get(iconMapStateAtom);
  if (state.url && state.status === 'error') {
    void loadIconMap(state.url);
  }
}
