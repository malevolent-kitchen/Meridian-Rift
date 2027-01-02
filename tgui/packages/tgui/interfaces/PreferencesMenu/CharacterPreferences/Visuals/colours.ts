// THIS IS AN APHELION UI FILE
import type { ServerData } from '../../types';
import { type Anatomy, catalogFor, partWith } from './anatomy';

/** The colours a preference holds, as CSS reads them. The server saves some without the #. */
export function coloursOf(value: unknown) {
  const colours: string[] = [];
  for (const channel of Array.isArray(value) ? value : [value]) {
    if (typeof channel === 'string' && /^#?[0-9a-f]{6}$/i.test(channel)) {
      colours.push(`#${channel.replace('#', '').toUpperCase()}`);
    }
  }
  return colours;
}

/** Whether a colour has no effect, as with body hair that takes the hair's. */
export const isUnused = (id: string, values: Anatomy['values']) =>
  id === 'body_hair_color' && !!values.body_hair_matches_hair;

/** The skin tone's colour, for a character with one. */
export const skinTone = (
  server: ServerData | undefined,
  values: Anatomy['values'],
) => catalogFor(server, 'skin_tone')?.to_hex?.[String(values.skin_tone)]?.value;

/** The body's own colours: its skin tone, or the three of its fur, scales or the like. */
export const bodyColours = (
  server: ServerData | undefined,
  values: Anatomy['values'],
) =>
  coloursOf(
    skinTone(server, values) ??
      values.mutant_colors_color ??
      values.feature_ethcolor,
  );

/** The colours a part's styles show in: its own, or the body's if it takes those. */
export function styleColours(
  server: ServerData | undefined,
  model: Anatomy,
  id: string,
) {
  const { values } = model;
  const key = (partWith(model, id)?.part.id ?? id).replace('feature_', '');
  // Hair names its colour itself.
  const colour = catalogFor(server, id)?.supplemental_feature;
  let own = values[colour ?? `${key}_color`];
  if (key === 'pits' || key === 'pubes') {
    own = values.body_hair_matches_hair
      ? values.hair_color
      : values.body_hair_color;
  }
  const colours = coloursOf(own);
  return colours.length ? colours : bodyColours(server, values);
}
