// THIS IS AN APHELION UI FILE
import { expect, it, mock } from 'bun:test';

import { FeatureLongTextInput } from '../../preferences/features/base';
import type { PreferencesMenuData } from '../../types';
import { PAGES, type PageName } from './rows';

// The real list is gathered by the bundler.
mock.module('../../preferences/features', () => ({
  features: {
    ooc_notes_nsfw: { name: 'OOC Notes', component: FeatureLongTextInput },
  },
}));
const { blocksOf, findable, settingsOf } = await import('./settings');

const NAMES = { real_name: 'Seeks-The-Burning-Light', clown_name: '' };
const PROFILE = {
  flavor_text: '',
  ooc_notes_nsfw: '',
  random_name: 2,
  character_ad: '',
  pda_theme: '',
  tts_blip_base: 'Feminine',
};

type Extra = {
  settings?: Record<string, unknown>;
  vocals?: Record<string, unknown>;
  erp?: Record<string, unknown>;
  account?: Record<string, unknown>;
};

const dataWith = ({ settings, vocals, erp, account }: Extra) =>
  ({
    character_preferences: {
      names: NAMES,
      vocals: { voice_type: 'None', ...vocals },
      erp: erp ?? {},
      non_contextual: { ...PROFILE, ...settings },
      manually_rendered_features: { cyborg_size: 1, bodytemp: 20 },
      game_preferences: { show_in_directory: 1, ...account },
    },
  }) as unknown as PreferencesMenuData;

const drawn = (page: PageName, extra: Extra) =>
  blocksOf(page, settingsOf(dataWith(extra))).flatMap((block) =>
    block.columns.flat(),
  );
const ids = (page: PageName, extra: Extra) =>
  drawn(page, extra).flatMap(({ rows }) => rows.map((row) => row.id));
const headings = (page: PageName, extra: Extra) =>
  drawn(page, extra).map((section) => section.heading);

it('has no setting twice', () => {
  const all = Object.values(PAGES)
    .flat()
    .flatMap(({ columns }) => columns.flat())
    .flatMap(({ rows }) => rows.map((row) => row.id));
  expect(all.length).toBe(new Set(all).size);
});

it('lists what has no row under "More", and nothing the server left out', () => {
  const settings = { brand_new: 1, silicon_new: 1 };
  expect(ids('round', { settings })).toEqual(['pda_theme', 'brand_new']);
  expect(headings('round', { settings })).toEqual(['Misc settings', 'More']);
  expect(ids('silicon', { settings })).toEqual(['cyborg_size', 'silicon_new']);
  expect(ids('voice', { vocals: { new_voice: 1 } })).toContain('new_voice');
});

it('has the random name and species only while the character is randomized', () => {
  const randomIn = (randomizing: boolean) =>
    settingsOf(dataWith({}), undefined, randomizing).pages.round.filter((id) =>
      id.startsWith('random_'),
    );
  expect(randomIn(false)).toEqual([]);
  expect(randomIn(true)).toEqual(['random_name', 'random_species']);
});

it('drops the TTS settings and their heading while TTS is down', () => {
  const vocals = { voice_type: 'Text-to-speech', tts_voice: 'Random' };
  expect(headings('voice', { vocals })).toContain('Text to Speech (TTS)');
  const settings = { tts_blip_base: undefined };
  const data = dataWith({ settings });
  delete data.character_preferences.non_contextual.tts_blip_base;
  const sections = blocksOf('voice', settingsOf(data)).flatMap(({ columns }) =>
    columns.flat(),
  );
  expect(sections.map(({ heading }) => heading)).toEqual(['Voice']);
});

it('has the barks on the left only while TTS is down', () => {
  const data = dataWith({ vocals: { voice_type: 'Bark', blooper_speech: '' } });
  const barksIn = () =>
    blocksOf('voice', settingsOf(data))
      .at(-1)
      ?.columns.map((sections) =>
        sections.some(({ heading }) => heading === 'Bark'),
      );
  expect(barksIn()).toEqual([false, true]);
  delete data.character_preferences.non_contextual.tts_blip_base;
  expect(barksIn()).toEqual([true, false]);
});

it('keeps every setting reachable with ERP on, off and gone', () => {
  const erp = { flavor_text_nsfw: '' };
  const on = { erp, account: { master_erp_pref: 1, erp_enable_belly: 0 } };
  expect(ids('heart', on)).toEqual([
    'flavor_text_nsfw',
    'ooc_notes_nsfw',
    'erp_enable_belly',
    'erp_belly_button',
  ]);
  expect(ids('writing', on)).not.toContain('ooc_notes_nsfw');
  for (const account of [{ master_erp_pref: 0 }, {}]) {
    expect(ids('writing', { erp, account })).toEqual([
      'character_ad',
      'ooc_notes_nsfw',
    ]);
  }
  for (const master_erp_pref of [0, 1]) {
    const data = dataWith({ erp, account: { master_erp_pref } });
    expect(
      findable(data).find(({ id }) => id === 'show_in_directory')?.page,
    ).toBe('writing');
  }
});
