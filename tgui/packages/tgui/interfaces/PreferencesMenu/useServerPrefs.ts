import { createContext, useContext } from 'react';

import type { ServerData } from './types';

export const ServerPrefs = createContext<ServerData | undefined>({
  jobs: {
    departments: {},
    jobs: {},
    jobs_sorted: [],
  },
  names: {
    types: {},
  },
  quirks: {
    max_positive_quirks: -1,
    quirk_info: {},
    quirk_blacklist: [],
    points_enabled: false,
  },
  personality: {
    personalities: [],
    personality_incompatibilities: {},
  },
  random: {
    defaults: {}, // @mod WAS: randomizable: [],
  },
  /* // @mod REMOVAL START - The loadout page fetches its own file
  loadout: {
    loadout_tabs: [],
  },
  */ // @mod REMOVAL END
  species: {},
  species_families: [], // @mod ADDITION - Species page
  // @mod ADDITION START - Background Selection
  background_state: {
    choices: [],
  },
  // @mod ADDITION END - Background Selection
});

export function useServerPrefs() {
  return useContext(ServerPrefs);
}
