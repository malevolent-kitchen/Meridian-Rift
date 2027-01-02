// THIS IS AN APHELION UI FILE
import { useMemo, useState } from 'react';
import { useBackend } from 'tgui/backend';
import { capitalizeFirst, createSearch } from 'tgui-core/string';

import { useRandomizing } from '../../randomization';
import type { PreferencesMenuData, ServerData } from '../../types';
import { useServerPrefs } from '../../useServerPrefs';
import type { PageName } from '../SettingsPages/rows';
import { findable } from '../SettingsPages/settings';
import { type Anatomy, catalogFor, isStyle, type Part } from './anatomy';
import { LAYERS } from './anchors';
import { Drawer, DrawerSearch } from './Drawer';
import { fieldName, shortName } from './Field';

type Setting = {
  id: string;
  name: string;
  /** Where the Character tab has it. */
  place: string;
  /** The page it's on, unless it's on the body. */
  page?: PageName;
};

type Props = {
  model: Anatomy;
  pick: (id: string) => void;
  goTo: (id: string, page: PageName) => void;
  close: () => void;
};

/** A part's preference by both names, as in "Ears: style", unless one of them says it all. */
function nameIn(part: Part, id: string, short: string) {
  const name = short.toLowerCase();
  if (part.label.toLowerCase().endsWith(name)) {
    return part.label;
  }
  return short === fieldName(id) ? short : `${part.label}: ${name}`;
}

/** Every setting of the Character tab, the body's first. */
function settingsOf(
  model: Anatomy,
  data: PreferencesMenuData,
  server: ServerData | undefined,
  randomizing: boolean,
) {
  const settings: Setting[] = [];
  for (const layer of LAYERS) {
    for (const part of model.worn[layer]) {
      for (const id of part.fields) {
        const style = isStyle(model, id, catalogFor(server, id));
        const name = nameIn(part, id, shortName(part, id, style));
        settings.push({ id, name, place: layer });
      }
    }
    for (const { id, label } of model.spare[layer]) {
      settings.push({ id, name: label, place: `Add · ${layer}` });
    }
  }
  function list(place: string, ids: string[]) {
    for (const id of ids) {
      const name = catalogFor(server, id)?.name ?? fieldName(id);
      settings.push({ id, name, place });
    }
  }
  for (const id of model.clothes) {
    const colour = catalogFor(server, id)?.supplemental_feature;
    list('Clothes', colour && model.editable.has(colour) ? [id, colour] : [id]);
  }
  list('Other', [...model.switches.map(([id]) => id), ...model.other]);
  for (const { id, name, page } of findable(data, server, randomizing)) {
    const place = page === 'heart' ? 'ERP' : capitalizeFirst(page);
    settings.push({ id, name, place, page });
  }
  return settings;
}

/** Looks through every setting of the Character tab, and opens the one picked. */
export function Finder({ model, pick, goTo, close }: Props) {
  const { data } = useBackend<PreferencesMenuData>();
  const server = useServerPrefs();
  const randomizing = useRandomizing();
  const [query, setQuery] = useState('');
  const settings = useMemo(
    () => settingsOf(model, data, server, randomizing),
    [model, data, server, randomizing],
  );
  // By either name: "Hair: style" is also "Hairstyle".
  const matches = createSearch(
    query,
    ({ id, name }: Setting) => `${name}\n${fieldName(id)}`,
  );
  const found = query ? settings.filter(matches) : settings;
  return (
    <Drawer section="Character" title="Find a setting" close={close}>
      <DrawerSearch placeholder="Search settings" onSearch={setQuery} />
      <div className="Visuals__rows">
        {found.map(({ id, name, place, page }) => (
          <button
            type="button"
            key={id}
            className="Visuals__row"
            onClick={() => (page ? goTo(id, page) : pick(id))}
          >
            <span className="Visuals__name">{name}</span>
            <small>{place}</small>
          </button>
        ))}
        {!found.length && <div className="fly-none">No matching settings</div>}
      </div>
    </Drawer>
  );
}
