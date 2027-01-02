// THIS IS AN APHELION UI FILE
import { useAtomValue } from 'jotai';
import { gameDataAtom, store } from 'tgui/events/store';

import type { PreferencesMenuData } from './types';

/**
 * What the server last sent, for a component below a memo(). useBackend() only
 * reads it, so there it would go on showing what it read first.
 */
export const usePreferencesData = () =>
  useAtomValue(gameDataAtom, { store }) as PreferencesMenuData;
