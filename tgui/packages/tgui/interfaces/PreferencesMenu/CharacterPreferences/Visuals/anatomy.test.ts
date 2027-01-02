// THIS IS AN APHELION UI FILE
import { expect, it } from 'bun:test';

import { Gender } from '../../preferences/gender';
import type { CharacterPreferencesData, ServerData } from '../../types';
import {
  anatomy,
  type Catalog,
  catalogFor,
  choicesOf,
  isStyle,
  type Part,
  partFields,
  partWith,
  targetOn,
} from './anatomy';

const server = {
  species: {
    fox: {
      family: 'mammalian',
      enabled_features: ['ears_toggle', 'tail_toggle'],
    },
    human: { family: 'mammalian', use_skintones: true, enabled_features: [] },
    synth: { family: 'synthetic', enabled_features: ['feature_ipc_head'] },
  },
  feature_horns: { choices: ['None', 'Dragon'] },
  hairstyle_name: { choices: ['Bald'], icons: { Bald: 'bald' } },
  body_type: { choices: ['Use gender', 'male', 'female'] },
  skin_tone: { choices: ['light', 'dark'] },
  socks: { choices: ['Low'], supplemental_feature: 'socks_color' },
} as unknown as ServerData;

function build(fields: Record<string, unknown>, species = 'fox') {
  return anatomy(
    {
      misc: { species },
      secondary_features: fields,
      features: { hairstyle_name: 'Bald' },
      supplemental_features: { socks_color: '#ffffff' },
      clothing: { socks: 'Low' },
    } as unknown as CharacterPreferencesData,
    server,
  );
}

it("has a species' own part that's off to add, and hides stale mismatched fields everywhere", () => {
  const model = build({
    allow_mismatched_parts_toggle: 0,
    ears_toggle: 0,
    horns_toggle: 1,
    feature_horns: 'Dragon',
    horns_color: ['#ffffff'],
    wings_toggle: 0,
    pod_hair_color: '#ffffff',
  });
  expect(model.worn.Head.map((p) => p.label)).toEqual(['Hair']);
  expect(model.worn.Body).toEqual([]);
  expect(model.spare.Head.map((p) => p.label)).toEqual(['Ears']);
  expect(model.spare.Body).toEqual([]);
  // Its style isn't sent while it's off, but that's what adds it.
  expect(partWith(model, 'feature_ears')).toMatchObject({
    layer: 'Head',
    part: { id: 'feature_ears', extra: false },
    on: false,
  });
  expect(model.other).toEqual([]);
  expect(model.editable.has('horns_color')).toBe(false);
  expect(model.editable.has('pod_hair_color')).toBe(false);
  expect(model.editable.has('socks_color')).toBe(true);
});
it('only puts accessible extras into Add and moves a fitted part into its layer', () => {
  const fields = {
    allow_mismatched_parts_toggle: 1,
    horns_toggle: 0,
    tail_toggle: 1,
    feature_tail: 'Fox',
    wings_toggle: 0,
  };
  const first = build(fields);
  expect(first.spare.Head.map((p) => p.id)).toEqual(['feature_horns']);
  expect(first.spare.Body.map((p) => p.id)).toEqual(['feature_wings']);
  expect(first.worn.Body[0]).toMatchObject({ extra: false, removable: true });
  const fitted = build({ ...fields, horns_toggle: 1, feature_horns: 'Dragon' });
  expect(fitted.spare.Head).toEqual([]);
  const horns = fitted.worn.Head[1];
  expect(horns).toMatchObject({ extra: true, removable: true });
  expect(partFields(horns).visible).toEqual(['feature_horns']);
  expect(isStyle(fitted, horns.id, catalogFor(server, horns.id))).toBe(true);
});
it('keeps native control semantics, wardrobe supplements, and unknown species fields', () => {
  const model = build(
    { body_type: 'Use gender', skin_tone: 'light', future_feature: 0 },
    'human',
  );
  const skin = model.worn.Body.find(({ id }) => id === 'skin_tone');
  expect(skin?.label).toBe('Skin');
  for (const species of ['fox', 'synth']) {
    const { worn } = build({ mutant_colors_color: ['#FFFFFF'] }, species);
    expect(worn.Body[0].label).toBe('Body colours');
  }
  expect(model.other).toEqual(['future_feature']);
  expect(model.clothes).toEqual(['socks']);
  for (const id of ['body_type', 'skin_tone']) {
    expect(isStyle(model, id, catalogFor(server, id))).toBe(false);
  }
  expect(
    isStyle(model, 'hairstyle_name', catalogFor(server, 'hairstyle_name')),
  ).toBe(true);
});
it('takes a part with the style None as off, even with its switch on', () => {
  const { worn, spare } = build({
    tail_toggle: 1,
    feature_tail: 'None',
    allow_genitals_toggle: 1,
    feature_womb: 'None',
    feature_pubes: 'Natural',
  });
  expect(spare.Body.map(({ id }) => id)).toEqual(['feature_tail']);
  expect(spare.Anatomy.map(({ id }) => id)).toEqual(['feature_womb']);
  expect(worn.Anatomy).toMatchObject([
    { id: 'feature_pubes', removable: true },
  ]);
});
it('lists None first, skin tones from light to dark and only the body types a gender can use', () => {
  const list = (id: string, catalog: Partial<Catalog>, gender = Gender.Male) =>
    choicesOf(id, catalog as Catalog, gender);
  expect(list('feature_ears', { choices: ['Cat', 'None', 'Big'] })).toEqual([
    'None',
    'Cat',
    'Big',
  ]);
  expect(list('hairstyle_name', { choices: ['Afro', 'Bald', 'Bob'] })).toEqual([
    'Bald',
    'Afro',
    'Bob',
  ]);
  const tones = {
    choices: ['dark', 'light'],
    to_hex: {
      dark: { value: '#321', lightness: 0.1 },
      light: { value: '#fed', lightness: 0.9 },
    },
  };
  expect(list('skin_tone', tones)).toEqual(['light', 'dark']);
  const types = { choices: ['Use gender', 'male', 'female'] };
  expect(list('body_type', types)).toHaveLength(3);
  expect(list('body_type', types, Gender.Other)).toEqual(['male', 'female']);
});
it('lists saddlebags only for a taur that can wear them', () => {
  const catalog: Catalog = {
    choices: ['Satchel', 'Saddlebags'],
    taurs: { Saddlebags: ['Horse'] },
  };
  const list = (taur?: string) =>
    choicesOf('backpack', catalog, Gender.Male, taur);
  expect(list('Horse')).toEqual(['Satchel', 'Saddlebags']);
  expect(list('Naga')).toEqual(['Satchel']);
  expect(list()).toEqual(['Satchel']);
});

it('tells what a place on the character leads to, by the layer', () => {
  const model = build(
    {
      skin_tone: 'light',
      digitigrade_legs: 'Normal Legs',
      allow_mismatched_parts_toggle: 1,
      ears_toggle: 1,
      feature_ears: 'Fox',
      tail_toggle: 0,
      feature_butt: 'Pair',
    },
    'human',
  );
  const at = (layer: 'Head' | 'Body' | 'Anatomy', place: string) => {
    const target = targetOn(model, layer, place);
    return typeof target === 'string' ? `to ${target}` : target?.label;
  };
  expect(at('Head', 'feature_ears')).toBe('Ears');
  expect(at('Body', 'digitigrade_legs')).toBe('Legs');
  expect(at('Body', 'body')).toBe('Skin');
  expect(at('Head', 'head')).toBeUndefined();
  // The rest of the character is another layer's.
  expect(['head', 'feature_ears'].map((it) => at('Body', it))).toEqual([
    'to Head',
    'to Head',
  ]);
  expect(['body', 'digitigrade_legs'].map((it) => at('Head', it))).toEqual([
    'to Body',
    'to Body',
  ]);
  // Eyes without a colour to pick are still on the head.
  expect(at('Body', 'eye_color')).toBe('to Head');
  // Not in the way of the skin but on its own layer.
  expect(at('Body', 'feature_butt')).toBe('Skin');
  expect(at('Head', 'feature_butt')).toBe('to Body');
  expect(at('Anatomy', 'feature_butt')).toBe('Butt');
  // Beside the character.
  expect(at('Head', '')).toBeUndefined();
});

it("opens a cerulean's tail, which has a colour and no styles", () => {
  const model = build(
    { skin_tone: 'light', feature_fish_tail_color: '#5470a8' },
    'cerulean',
  );
  const tail = targetOn(model, 'Body', 'feature_fish_tail') as Part;
  expect(tail.label).toBe('Fish tail');
  expect(partFields(tail).visible).toEqual(['feature_fish_tail_color']);
  expect(model.other).toEqual([]);
});
