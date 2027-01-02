// THIS IS AN APHELION UI FILE
import { omit, pick } from 'es-toolkit';

import { features } from '../../preferences/features';
import { FeatureLongTextInput } from '../../preferences/features/base';
import { randomSettingFor } from '../../randomization';
import {
  type PreferencesMenuData,
  RandomSetting,
  type ServerData,
} from '../../types';
import { SILICON } from '../sections';
import {
  DIRECTORY_SWITCH,
  ERP_SWITCH,
  PAGES,
  type PageName,
  type SettingBlock,
  type SettingRow,
  type SettingSection,
} from './rows';

/** The cyborg editor has these too, and nothing lists them, so the page asks for them by name. */
const CYBORG = [
  'cyborg_size',
  'custom_species_silicon',
  'custom_species_lore_silicon',
  'ooc_notes_silicon',
];

export type Settings = {
  values: Record<string, unknown>;
  /** What each page has. */
  pages: Record<PageName, string[]>;
  /** Null when the server has ERP off, and then there's no heart page. */
  erp: boolean | null;
};

function rowsOf(blocks: SettingBlock[]) {
  return blocks.flatMap(({ columns }) =>
    columns.flat().flatMap((section) => section.rows),
  );
}

const ROWS = new Map<string, SettingRow>([
  [ERP_SWITCH.id, ERP_SWITCH],
  [DIRECTORY_SWITCH.id, DIRECTORY_SWITCH],
]);
const PAGE_OF = new Map<string, PageName>([
  [ERP_SWITCH.id, 'heart'],
  [DIRECTORY_SWITCH.id, 'writing'],
]);
for (const [page, blocks] of Object.entries(PAGES)) {
  for (const row of rowsOf(blocks)) {
    ROWS.set(row.id, row);
    PAGE_OF.set(row.id, page as PageName);
  }
}

/** The page that has a row for this setting. */
export const pageOf = (id: string) => PAGE_OF.get(id);

const isLongText = (id: string) =>
  features[id]?.component === FeatureLongTextInput;

/** A setting's row. One without its own is called what the other lists call it. */
export const rowOf = (id: string): SettingRow =>
  ROWS.get(id) ?? {
    id,
    label: features[id]?.name ?? id.replaceAll('_', ' '),
    does: features[id]?.description,
    look: isLongText(id) ? 'long' : undefined,
  };

/** Every setting that isn't on the body, by the page it's on. */
export function settingsOf(
  data: Pick<PreferencesMenuData, 'character_preferences'>,
  server?: ServerData,
  randomizing = false,
): Settings {
  const prefs = data.character_preferences;
  const account = prefs.game_preferences;
  const erp = ERP_SWITCH.id in account ? Boolean(account[ERP_SWITCH.id]) : null;
  const settings: Settings = {
    values: {},
    pages: {
      identity: [],
      writing: [],
      voice: [],
      round: [],
      silicon: [],
      heart: [],
    },
    erp,
  };

  function add(
    values: Record<string, unknown>,
    rest: (id: string) => PageName,
  ) {
    for (const [id, value] of Object.entries(values)) {
      let page = PAGE_OF.get(id) ?? rest(id);
      if (page === 'heart' && !erp) {
        page = rest(id);
      }
      settings.values[id] = value;
      settings.pages[page].push(id);
    }
  }

  add(prefs.names, () => 'identity');
  add(prefs.vocals, () => 'voice');
  add(prefs.erp ?? {}, () => 'heart');
  add(account, () => (erp === null ? 'writing' : 'heart'));
  // A crew member's name is only random with the rest of them.
  const others = randomizing
    ? prefs.non_contextual
    : omit(prefs.non_contextual, ['random_name']);
  add(others, (id) =>
    isLongText(id) ? 'writing' : SILICON.test(id) ? 'silicon' : 'round',
  );
  if (randomizing) {
    const random_species =
      randomSettingFor('species', prefs, server) ?? RandomSetting.Disabled;
    add({ random_species }, () => 'round');
  }
  add(pick(prefs.manually_rendered_features, CYBORG), () => 'silicon');
  return settings;
}

/** The columns of a block while TTS is down. */
function columnsWithoutTts(columns: SettingSection[][]) {
  const moved = columns.flat().filter((section) => section.leftWithoutTts);
  return columns.map((sections, column) =>
    column
      ? sections.filter((section) => !moved.includes(section))
      : sections.concat(moved),
  );
}

/** The rows of a page the server sent settings for, and last whatever has no row of its own. */
export function blocksOf(page: PageName, { pages, values }: Settings) {
  const left = new Set(pages[page]);
  left.delete(ERP_SWITCH.id);
  left.delete(DIRECTORY_SWITCH.id);
  const has = ({ id, needs }: SettingRow) => {
    left.delete(id);
    return id in values || (needs !== undefined && needs in values);
  };
  const ttsIsUp = 'tts_blip_base' in values;
  const columnsOf = ({ columns }: SettingBlock) =>
    ttsIsUp ? columns : columnsWithoutTts(columns);
  const blocks = PAGES[page].map((block) => ({
    ...block,
    columns: columnsOf(block).map((sections) =>
      sections
        .map((section) => ({
          ...section,
          heading: (!ttsIsUp && section.headingWithoutTts) || section.heading,
          rows: section.rows.filter(has),
        }))
        .filter((section) => section.rows.length),
    ),
  }));

  if (left.size) {
    blocks
      .at(-1)
      ?.columns.at(-1)
      ?.push({ heading: 'More', rows: Array.from(left, rowOf) });
  }
  return blocks;
}

/** A long name with hyphens keeps its first part. */
export function firstName(name: string) {
  const first = name.trim().split(/\s+/)[0];
  return first.length > 14 ? first.split('-')[0] : first;
}

/** Every setting of these pages for a search: its name, what else it's called, and where it is. */
export function findable(
  data: PreferencesMenuData,
  server?: ServerData,
  randomizing?: boolean,
) {
  const { pages, values, erp } = settingsOf(data, server, randomizing);
  const name = firstName(String(values.real_name));
  return Object.entries(pages).flatMap(([page, ids]) =>
    ids
      .filter((id) => page !== 'heart' || erp || id === ERP_SWITCH.id)
      .map((id) => {
        const row = rowOf(id);
        return {
          id,
          name: (row.fullName ?? row.label).replace('{name}', name),
          page: page as PageName,
        };
      }),
  );
}
