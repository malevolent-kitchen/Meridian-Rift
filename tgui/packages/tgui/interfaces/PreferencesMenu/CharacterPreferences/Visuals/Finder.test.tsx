// THIS IS AN APHELION UI FILE
import { afterEach, beforeEach, expect, it, mock } from 'bun:test';
import { cleanup, fireEvent, render } from '@testing-library/react';
import { gameDataAtom, store } from 'tgui/events/store';

import {
  FeatureColorInput,
  FeatureTriColorInput,
} from '../../preferences/features/base';
import { type CharacterPreferencesData, RandomSetting } from '../../types';
import { anatomy } from './anatomy';

// Webpack's require.context loads the features, which bun can't.
mock.module('../../preferences/features', () => ({
  features: {
    hairstyle_name: { name: 'Hairstyle' },
    hair_color: { name: 'Hair color', component: FeatureColorInput },
    hair_emissive: { name: 'Hair Emissive' },
    mutant_colors_color: {
      name: 'Mutant colors',
      component: FeatureTriColorInput,
    },
    allow_mismatched_parts_toggle: { name: 'Allow mismatched parts' },
    flavor_text: { name: 'Flavor text' },
    ai_core_display: { name: 'AI core display' },
    erp_status_pref: { name: 'Adult status' },
  },
}));
const { Finder } = await import('./Finder');

const prefs = {
  misc: { species: 'fox' },
  names: { real_name: 'Saffron' },
  vocals: {},
  non_contextual: { flavor_text: '', ai_core_display: 'Blue' },
  erp: { erp_status_pref: 'No' },
  manually_rendered_features: {},
  features: { hairstyle_name: 'Bald' },
  secondary_features: {
    hair_color: '#ffffff',
    hair_emissive: 0,
    mutant_colors_color: ['#ffffff'],
    allow_mismatched_parts_toggle: 0,
  },
  supplemental_features: {},
  clothing: {},
  game_preferences: {},
} as unknown as CharacterPreferencesData;

const saved = store.get(gameDataAtom);
beforeEach(() => {
  store.set(gameDataAtom, { character_preferences: prefs });
});
afterEach(() => {
  cleanup();
  store.set(gameDataAtom, saved);
});

function find() {
  const pick = mock(() => {});
  const goTo = mock(() => {});
  const view = render(
    <Finder
      model={anatomy(prefs, undefined)}
      pick={pick}
      goTo={goTo}
      close={() => {}}
    />,
  );
  const search = (value: string) => {
    fireEvent.change(view.getByLabelText('Search settings'), {
      target: { value },
    });
    return Array.from(
      view.container.querySelectorAll('.Visuals__row'),
      (row) => row.textContent,
    );
  };
  return { ...view, pick, goTo, search };
}

it("finds a part's setting by its short name and by its own", () => {
  const { search, pick, getByText } = find();
  expect(search('hair: colour')).toEqual(['Hair: colourHead']);
  expect(search('hair color')).toEqual(['Hair: colourHead']);
  fireEvent.click(getByText('Hair: colour'));
  expect(pick).toHaveBeenCalledWith('hair_color');
  expect(search('mutant')).toEqual(['Body coloursBody']);
  expect(search('glow')).toEqual(['Hair: emissive glowHead']);
});

it('looks through every page the player has, and goes to the one a setting is on', () => {
  const { search, pick, goTo, getByText } = find();
  expect(search('status')).toEqual([]);
  expect(search('AI core')).toHaveLength(1);
  fireEvent.click(getByText('AI core display'));
  expect(goTo).toHaveBeenCalledWith('ai_core_display', 'silicon');
  expect(pick).not.toHaveBeenCalled();
  cleanup();
  store.set(gameDataAtom, {
    character_preferences: {
      ...prefs,
      game_preferences: { master_erp_pref: 1 },
    },
  });
  expect(find().search('status')).toHaveLength(1);
});

it('finds Random species only while the settings show their dice', () => {
  const searchWith = (random_body: RandomSetting) => {
    cleanup();
    store.set(gameDataAtom, {
      character_preferences: {
        ...prefs,
        non_contextual: { random_body },
        randomization_overrides: {},
      },
    });
    return find().search('random species');
  };
  expect(searchWith(RandomSetting.Enabled)).toEqual(['Random speciesRound']);
  expect(searchWith(RandomSetting.Disabled)).toEqual([]);
});
