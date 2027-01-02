// THIS IS AN APHELION UI FILE
import { afterEach, expect, it, mock } from 'bun:test';
import { cleanup, fireEvent, render } from '@testing-library/react';

import {
  FeatureColorInput,
  FeatureTriColorInput,
} from '../../preferences/features/base';
import type { CharacterPreferencesData, ServerData } from '../../types';
import { anatomy } from './anatomy';
import { styleColours } from './colours';
import { paletteOf, VisualsPalette } from './Palette';

const features = {
  mutant_colors_color: {
    name: 'Mutant Colors',
    component: FeatureTriColorInput,
  },
  ears_color: { name: 'Ears Colors', component: FeatureTriColorInput },
  body_hair_color: { name: 'Body hair color', component: FeatureColorInput },
  socks_color: { name: 'Socks color', component: FeatureColorInput },
  eye_color: { name: 'Eye color', component: FeatureColorInput },
  hair_color: { name: 'Hair color', component: FeatureColorInput },
  facial_hair_color: { name: 'Beard color', component: FeatureColorInput },
};
const server = {
  species: {},
  skin_tone: { to_hex: { light: { lightness: 0.9, value: '#ffe0d1' } } },
} as unknown as ServerData;

/** The palette of a character with these parts, all of them editable. */
function palette(
  parts: Record<string, unknown>,
  { socks = 'None', covering = 'Body colours' } = {},
) {
  const prefs = {
    secondary_features: parts,
    supplemental_features: { socks_color: '#bbbbbb' },
  } as unknown as CharacterPreferencesData;
  const editable = new Set([...Object.keys(parts), 'socks_color']);
  const model = { covering, editable, values: { ...parts, socks } };
  return paletteOf(prefs, server, features, model);
}

const fox = {
  feature_ears: 'Fox',
  ears_color: ['FF8A1C', '#ff8a1c', '#f3e7d3'],
  mutant_colors_color: ['#ff8a1c', '#ff8a1c', '#353535'],
  eye_color: '#ffc93d',
  unavailable: '#abcdef',
};

afterEach(cleanup);

it('groups matching channels and opens the first editable colour', () => {
  const swatches = palette(fox);
  expect(swatches.map(({ hex }) => hex)).toEqual([
    '#FF8A1C',
    '#353535',
    '#F3E7D3',
    '#FFC93D',
  ]);
  const pick = mock(() => {});
  const view = render(<VisualsPalette palette={swatches} onPalette={pick} />);
  fireEvent.click(view.getByText('Body, Ears'));
  expect(pick).toHaveBeenLastCalledWith('mutant_colors_color');
  fireEvent.click(view.getByText('Eyes'));
  expect(pick).toHaveBeenLastCalledWith('eye_color');
});

it('leaves out colours saved for a style with nothing to see', () => {
  const hexes = (socks: string) => palette({}, { socks }).map(({ hex }) => hex);
  expect(hexes('Thigh-high')).toEqual(['#BBBBBB']);
  for (const bare of ['None', 'Nude']) {
    expect(hexes(bare)).toEqual([]);
  }
});

it('has the colour of shaved hair, which is short, but not of a shaved beard', () => {
  const swatches = palette({
    hairstyle_name: 'Shaved',
    hair_color: '#123456',
    facial_style_name: 'Shaved',
    facial_hair_color: '#654321',
  });
  expect(swatches.map(({ hex }) => hex)).toEqual(['#123456']);
});

it("leaves out body hair's own colour while it takes the hair's", () => {
  const hexes = (body_hair_matches_hair: number) =>
    palette({ body_hair_color: '#123456', body_hair_matches_hair }).map(
      ({ hex }) => hex,
    );
  expect(hexes(1)).toEqual([]);
  expect(hexes(0)).toEqual(['#123456']);
});

it("shows a part's styles in its own colours, or in the skin's if it takes those", () => {
  const colours = (part: Record<string, unknown>) => {
    const prefs = {
      misc: {},
      secondary_features: { skin_tone: 'light', feature_butt: 'Pair', ...part },
    } as unknown as CharacterPreferencesData;
    return styleColours(server, anatomy(prefs, server), 'feature_butt');
  };
  // Skin tone is only how it's shaded. The server leaves out the colours of one that takes the skin's.
  const own = colours({ butt_skin_tone: 1, butt_color: ['#123456'] });
  expect(own).toEqual(['#123456']);
  expect(colours({ butt_skin_color: 1 })).toEqual(['#FFE0D1']);
});

it('has a skin tone over the body colours it hides', () => {
  const swatches = palette(
    { skin_tone: 'light', mutant_colors_color: ['#93205f'] },
    { covering: 'Skin' },
  );
  expect(swatches.map(({ hex, id }) => [hex, id])).toEqual([
    ['#FFE0D1', 'skin_tone'],
  ]);
});
