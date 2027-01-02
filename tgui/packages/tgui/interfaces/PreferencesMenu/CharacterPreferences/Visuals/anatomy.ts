// THIS IS AN APHELION UI FILE
import { partition } from 'es-toolkit';
import type { BooleanLike } from 'tgui-core/react';

import type { FeatureChoicedServerData } from '../../preferences/features/base';
import { Gender } from '../../preferences/gender';
import type { CharacterPreferencesData, ServerData } from '../../types';
import { ANCHORS, type Anchor, LAYERS, type Layer } from './anchors';
import { BARE, MISMATCHED, NONE, SWITCHES } from './settings';

export type Part = Anchor & {
  id: string;
  /** Not one of the species' own. */
  extra: boolean;
  /** It can be taken off, and put on again. */
  removable: boolean;
};

export type Catalog = FeatureChoicedServerData & {
  name?: string;
  supplemental_feature?: string;
  /** The colours of skin tones, which are saved by name. */
  to_hex?: Record<string, { value: string; lightness: number }>;
  /** Where its styles' pictures are, if they're sent apart: see StylePictures.tsx. */
  pictures?: {
    sheet: string;
    /** One picture's, as its sprite classes have it: 32x32. */
    size: string;
    /** Whether there's a body to show them on. */
    body: BooleanLike;
    /** The numbers of those that keep their own colours, from 1. */
    untinted: number[];
  };
  /** The only taurs that can have a choice, for the choices not everybody can have. */
  taurs?: Record<string, string[]>;
};

/** The body's skin or colours, by its first preference. */
const COVERING = 'skin_tone';

/** Underwear from the top down, then what goes over it. */
const WARDROBE = [
  'undershirt',
  'bra',
  'underwear',
  'socks',
  'jumpsuit_style',
  'backpack',
];

export const catalogFor = (server: ServerData | undefined, id: string) =>
  server?.[id] as Catalog | undefined;

/** A setting's choices as its list has them: None and the like first, and skin tones from light to dark. */
export function choicesOf(
  id: string,
  { choices, to_hex: tones, taurs }: Catalog,
  gender: Gender,
  taur?: unknown,
) {
  if (tones) {
    return [...choices].sort((a, b) => tones[b].lightness - tones[a].lightness);
  }
  // Only these two have a body type of their own to use.
  if (
    id === 'body_type' &&
    gender !== Gender.Male &&
    gender !== Gender.Female
  ) {
    return choices.filter((it) => it === Gender.Male || it === Gender.Female);
  }
  const open = choices.filter(
    (it) => taurs?.[it]?.includes(taur as string) ?? true,
  );
  const [bare, rest] = partition(open, (it) => BARE.includes(it));
  return [...bare, ...rest];
}

/** The clothes in the order the wardrobe shows them, with any it doesn't know last. */
function wardrobeOf(clothing: Record<string, string> | undefined) {
  const place = (id: string) => {
    const index = WARDROBE.indexOf(id);
    return index < 0 ? WARDROBE.length : index;
  };
  return Object.keys(clothing ?? {}).sort((a, b) => place(a) - place(b));
}

/**
 * The character as parts to edit. Only what the server sent can be edited. A
 * part that's off is spare: one of the species' own always, and any other while
 * mismatched parts are allowed.
 */
export function anatomy(
  prefs: CharacterPreferencesData,
  server: ServerData | undefined,
) {
  const values: Record<string, unknown> = {
    ...prefs.secondary_features,
    ...prefs.supplemental_features,
    ...prefs.features,
    ...prefs.clothing,
  };
  const species = server?.species[prefs.misc.species];
  const native = species?.enabled_features;
  const covering =
    species?.use_skintones || 'skin_tone' in values ? 'Skin' : 'Body colours';
  const styles = new Set<string>();
  const editable = new Set<string>();
  const worn: Record<Layer, Part[]> = { Head: [], Body: [], Anatomy: [] };
  const spare: Record<Layer, Part[]> = { Head: [], Body: [], Anatomy: [] };
  const remaining = new Set(Object.keys(values));
  const switches = SWITCHES.filter(([id]) => remaining.delete(id));
  for (const [id] of switches) {
    editable.add(id);
  }

  const clothes = wardrobeOf(prefs.clothing);
  for (const id of clothes) {
    remaining.delete(id);
    styles.add(id);
    editable.add(id);
    const color = catalogFor(server, id)?.supplemental_feature;
    if (color && remaining.delete(color)) {
      editable.add(color);
    }
  }

  for (const layer of LAYERS) {
    for (const anchor of ANCHORS[layer]) {
      const fields = anchor.fields.filter((id) => remaining.delete(id));
      if (!fields.length) {
        continue;
      }
      const [id] = anchor.fields;
      const toggle = fields.find((field) => field === anchor.toggle);
      const accessory = !!anchor.toggle || !!anchor.optional;
      // A saved colour can come without its part, which makes no part of its own.
      if (accessory && !toggle && !fields.includes(id)) {
        continue;
      }
      const extra = !!(
        toggle &&
        native &&
        !native.includes(toggle) &&
        !native.includes(id)
      );
      if (extra && !values[MISMATCHED]) {
        continue;
      }
      const removable = !!toggle || !!anchor.optional;
      const part = { ...anchor, toggle, id, fields, extra, removable };
      if (id === COVERING) {
        part.label = covering;
      }
      if (accessory) {
        styles.add(id);
      }
      const off = values[id] === NONE || (!!toggle && !values[toggle]);
      if (removable && off) {
        spare[layer].push(part);
        continue;
      }
      worn[layer].push(part);
      for (const field of fields) {
        editable.add(field);
      }
    }
  }

  // Quirk, species and later preferences that have no point on the body.
  for (const id of remaining) {
    editable.add(id);
  }
  return {
    values: { ...prefs.spare_colours, ...values },
    editable,
    worn,
    spare,
    clothes,
    switches,
    other: [...remaining],
    styles,
    covering,
  };
}

export type Anatomy = ReturnType<typeof anatomy>;

/** The part a preference belongs to, the layer that's on, and whether the character has it. */
export function partWith(model: Anatomy, id: string) {
  // The server leaves out the style of a part that's off.
  const has = (part: Part) => part.id === id || part.fields.includes(id);
  for (const layer of LAYERS) {
    const worn = model.worn[layer].find(has);
    const part = worn ?? model.spare[layer].find(has);
    if (part) {
      return { layer, part, on: part === worn };
    }
  }
}

/** Where a click on the character leads: to a part of the layer that's on, or to another layer. */
export type Target = Part | Layer;

/** What a target goes by: a part's main preference, or a layer's name. */
export const targetId = (target?: Target) =>
  typeof target === 'string' ? target : target?.id;

/**
 * Where a place on the character leads, while a layer is on. The server names
 * a place by the preference that styles it, or as the head's or body's skin.
 */
export function targetOn(
  model: Anatomy,
  layer: Layer,
  place: string,
): Target | undefined {
  if (!place) {
    return undefined;
  }
  const found = partWith(model, place);
  const worn =
    found?.on && (found.layer !== 'Anatomy' || layer === 'Anatomy')
      ? found
      : undefined;
  // Some have eyes and no colour to pick for them.
  const onHead =
    place === 'head' || ANCHORS.Head.some(({ fields }) => fields[0] === place);
  const on = worn?.layer ?? (onHead ? 'Head' : 'Body');
  if (on !== layer) {
    return on;
  }
  const skin = on === 'Body' ? partWith(model, COVERING) : undefined;
  return (worn ?? skin)?.part;
}

/** Whether a preference is picked from a list. */
export const isChoice = (catalog?: Catalog): catalog is Catalog =>
  !!catalog?.choices?.length;

/** Whether what a preference picks is a style, so something to look at. */
export const isStyle = (model: Anatomy, id: string, catalog?: Catalog) =>
  isChoice(catalog) &&
  (!!catalog.icons || !!catalog.pictures || model.styles.has(id));

/** How many of a part's preferences the bar has room for. */
const IN_BAR = 3;

/** A part's preferences as the bar lays them out: the ones shown and the rest, under More. */
export function partFields({ toggle, fields }: Part) {
  const settings = fields.filter((id) => id !== toggle);
  return { visible: settings.slice(0, IN_BAR), more: settings.slice(IN_BAR) };
}
