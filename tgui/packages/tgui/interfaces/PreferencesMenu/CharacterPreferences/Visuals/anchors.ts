// THIS IS AN APHELION UI FILE

export const LAYERS = ['Head', 'Body', 'Anatomy'] as const;
export type Layer = (typeof LAYERS)[number];

/** A point of the character's own 32px tile, before the preview's height filter, zoom and transform. */
export type TilePoint = [number, number];

/** A place on the character. */
export type Place = {
  /** On the south facing. North mirrors it. */
  front: TilePoint;
  /** On the east facing. West mirrors it. */
  profile: TilePoint;
};

/** A part of the character, where it is and the preferences that make it up. */
export type Anchor = Place & {
  label: string;
  side: 'left' | 'right';
  /** Its style or its main one first, which names it too. */
  fields: string[];
  /** It's about the whole body, so no guide runs to a place on it. */
  whole?: boolean;
  /** Which of ZONES it's added at. */
  zone?: string;
  /** The preference that turns the part on. */
  toggle?: string;
  /** With no such preference, it's off in the style None. */
  optional?: boolean;
};

function accessory(
  key: string,
  label: string,
  zone: string,
  side: Anchor['side'],
  front: TilePoint,
  profile: TilePoint,
): Anchor {
  const toggle = `${key}_toggle`;
  return {
    label,
    zone,
    side,
    front,
    profile,
    toggle,
    fields: [`feature_${key}`, `${key}_color`, `${key}_emissive`, toggle],
  };
}

/** A part only adults see, by its own preferences: the ones with its name and `extra`. */
function adult(
  key: string,
  label: string,
  side: Anchor['side'],
  front: TilePoint,
  profile: TilePoint,
  extra: string[] = [],
): Anchor {
  return {
    label,
    side,
    front,
    profile,
    optional: true,
    fields: [
      `feature_${key}`,
      ...extra,
      `${key}_color`,
      `${key}_skin_tone`,
      `${key}_skin_color`,
      `${key}_emissive`,
    ],
  };
}

export const ANCHORS: Record<Layer, Anchor[]> = {
  Head: [
    {
      label: 'Hair',
      side: 'left',
      front: [15.6, 4.4],
      profile: [12.6, 5.4],
      fields: [
        'hairstyle_name',
        'hair_color',
        'hair_emissive',
        'hair_gradient',
        'hair_gradient_color',
        'allow_mismatched_hair_color_toggle',
        'feature_hair_opacity_toggle',
        'feature_hair_opacity',
      ],
    },
    {
      label: 'Eyes',
      side: 'left',
      front: [14.5, 6.6],
      profile: [19, 6.6],
      fields: [
        'eye_color',
        'eye_emissives',
        'heterochromatic',
        'custom_pod_eye_color',
      ],
    },
    {
      label: 'Facial hair',
      side: 'left',
      front: [14.2, 9.6],
      profile: [19, 9.8],
      fields: [
        'facial_style_name',
        'facial_hair_color',
        'facial_hair_gradient',
        'facial_hair_gradient_color',
      ],
    },
    accessory(
      'ipc_head',
      'Head shell',
      'Crown',
      'right',
      [19.8, 5.2],
      [17.4, 4.6],
    ),
    accessory('ipc_screen', 'Screen', 'Face', 'right', [17, 7.4], [20.6, 7.4]),
    accessory('xenohead', 'Xeno head', 'Crown', 'right', [18.6, 3], [14, 3]),
    accessory('ears', 'Ears', 'Sides', 'right', [20.2, 2.6], [15.4, 2.4]),
    accessory(
      'moth_antennae',
      'Moth antennae',
      'Sides',
      'right',
      [19.4, 2.2],
      [18, 1.8],
    ),
    accessory('horns', 'Horns', 'Crown', 'right', [18.8, 3.4], [16.4, 2.8]),
    accessory('frills', 'Frills', 'Sides', 'right', [21.2, 6.6], [13.4, 6.6]),
    accessory('snout', 'Snout', 'Face', 'right', [17, 8.4], [22, 8]),
    accessory(
      'skrell_hair',
      'Skrell hair',
      'Crown',
      'left',
      [13.4, 5.4],
      [12.8, 6],
    ),
    accessory('pod_hair', 'Floral hair', 'Crown', 'left', [13.4, 3.6], [13, 4]),
    accessory(
      'ipc_antenna',
      'IPC antennae',
      'Sides',
      'left',
      [12.6, 2.4],
      [14, 2],
    ),
    accessory('caps', 'Cap', 'Crown', 'left', [13, 2.6], [13, 2.6]),
    accessory('head_acc', 'Headpiece', 'Crown', 'left', [13, 3], [13.6, 3]),
  ],
  Body: [
    {
      label: 'Build',
      whole: true,
      side: 'left',
      front: [12.6, 11.6],
      profile: [14, 11.6],
      fields: ['body_type', 'character_height', 'body_size', 'moth_extra_arms'],
    },
    {
      // Skin for a species with skin tones: see anatomy().
      label: 'Body colours',
      whole: true,
      side: 'left',
      front: [10.4, 14.6],
      profile: [14.6, 15],
      fields: [
        'skin_tone',
        'mutant_colors_color',
        'skin_tone_toggle',
        'feature_ethcolor',
        'vox_bodycolor',
        'holo_color',
        'holo_transparency',
        'holo_scanline',
      ],
    },
    {
      label: 'Body hair',
      whole: true,
      side: 'left',
      front: [11.4, 13.4],
      profile: [15, 13.4],
      fields: ['feature_pits', 'body_hair_color', 'body_hair_matches_hair'],
    },
    {
      label: 'Legs',
      side: 'left',
      front: [13.3, 24.2],
      profile: [16, 24.4],
      fields: ['digitigrade_legs', 'footstep_sound', 'naga_sole'],
    },
    accessory(
      'ipc_chassis',
      'Chassis',
      'Back',
      'left',
      [13, 14.6],
      [14.8, 14.6],
    ),
    accessory(
      'neck_acc',
      'Neckpiece',
      'Neck',
      'right',
      [17.6, 10.6],
      [17, 10.6],
    ),
    accessory('fluff', 'Fluff', 'Neck', 'right', [18, 11.8], [17.4, 11.6]),
    accessory('wings', 'Wings', 'Back', 'right', [22.4, 13], [11, 13]),
    accessory('xenodorsal', 'Dorsal', 'Back', 'right', [18.6, 11], [12, 11]),
    accessory('spines', 'Spines', 'Back', 'right', [17.4, 15.4], [12.4, 15]),
    accessory('tail', 'Tail', 'Tail', 'right', [24.6, 25.6], [6.4, 20.6]),
    accessory('taur', 'Taur body', 'Tail', 'left', [13, 22], [11, 22]),
    {
      // A cerulean's, which has a colour and no styles.
      label: 'Fish tail',
      side: 'right',
      front: [17.6, 24.2],
      profile: [14, 24.4],
      fields: ['feature_fish_tail', 'feature_fish_tail_color'],
    },
  ],
  Anatomy: [
    adult(
      'breasts',
      'Breasts',
      'left',
      [14, 13],
      [17.6, 13],
      ['breasts_size', 'breasts_lactation_toggle'],
    ),
    adult(
      'penis',
      'Penis',
      'right',
      [16, 20.4],
      [18, 20.4],
      ['penis_sheath', 'penis_length', 'penis_girth', 'penis_taur_mode_toggle'],
    ),
    adult(
      'testicles',
      'Testicles',
      'right',
      [16, 21.4],
      [17, 21.4],
      ['balls_size'],
    ),
    adult('vagina', 'Vagina', 'left', [16, 20.8], [17, 20.8]),
    adult('womb', 'Womb', 'left', [16, 18], [16, 18]),
    adult('butt', 'Butt', 'right', [18, 19.4], [13.4, 19.4], ['butt_size']),
    adult('anus', 'Anus', 'right', [16, 20], [13.8, 20]),
    adult('pubes', 'Pubic hair', 'left', [16, 19.4], [17.4, 19.4]),
  ],
};

/** The + points that parts are added at. */
export const ZONES: Record<string, Place> = {
  Crown: { front: [16, 2.4], profile: [15, 2.4] },
  Sides: { front: [20, 4.5], profile: [14.3, 5] },
  Face: { front: [15.5, 7.5], profile: [20.8, 7.8] },
  Neck: { front: [16, 10.2], profile: [16, 10.2] },
  Back: { front: [11.7, 14], profile: [12, 11] },
  Tail: { front: [19, 24], profile: [12, 23] },
};
