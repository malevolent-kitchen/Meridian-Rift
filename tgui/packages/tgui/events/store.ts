import { atom, createStore } from 'jotai';
// @mod ADDITION START - MERIDIAN_UI
import {
  type MeridianBaseThemeId,
  normalizeMeridianBaseTheme,
} from '../constants/theme';
// @mod ADDITION END
import type { Config } from './types';

export const chunkingAtom = atom<Record<string, any>>({});
export const configAtom = atom<Config>({} as Config);
export const debugLayoutAtom = atom(false);
// @mod ADDITION START - MERIDIAN_UI
export const debugThemeAtom = atom<MeridianBaseThemeId | null>(null);
export const meridianThemeAtom = atom(
  (get) => normalizeMeridianBaseTheme(get(configAtom).meridianTheme),
  (_get, set, nextTheme: MeridianBaseThemeId) => {
    const normalizedTheme = normalizeMeridianBaseTheme(nextTheme);
    // Selecting the active preference still clears the debug override and
    // sends the preference in the title bar, but need not rerender the route.
    set(configAtom, (previous) =>
      previous.meridianTheme === normalizedTheme
        ? previous
        : { ...previous, meridianTheme: normalizedTheme },
    );
  },
);
// @mod ADDITION END
export const gameDataAtom = atom<Record<string, any>>({});
export const gameStaticDataAtom = atom<Record<string, any>>({});
export const kitchenSinkAtom = atom(false);
export const sharedAtom = atom<Record<string, any>>({});
export const suspendedAtom = atom<number | false>(Date.now()); // Start as suspended
export const suspendingAtom = atom(false);

export const backendStateAtom = atom((get) => ({
  config: get(configAtom),
  data: {
    ...get(gameDataAtom),
    ...get(gameStaticDataAtom),
  },
  debug: {
    debugLayout: get(debugLayoutAtom),
    debugTheme: get(debugThemeAtom), // @mod ADDITION
    kitchenSink: get(kitchenSinkAtom),
  },
  outgoingPayloadQueues: get(chunkingAtom),
  shared: get(sharedAtom),
  staticData: get(gameStaticDataAtom),
  suspended: get(suspendedAtom),
  suspending: get(suspendingAtom),
}));

export const store = createStore();

export function resetStore() {
  // @mod ADDITION START - MERIDIAN_UI
  store.set(debugThemeAtom, null);
  store.set(kitchenSinkAtom, false);
  // @mod ADDITION END
  store.set(gameDataAtom, {});
  store.set(gameStaticDataAtom, {});
  store.set(sharedAtom, {});
}
