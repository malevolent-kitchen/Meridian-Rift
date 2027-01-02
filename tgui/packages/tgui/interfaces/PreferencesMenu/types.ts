import type { BooleanLike } from 'tgui-core/react';

import type { sendAct } from '../../events/act';
import type {
  // LoadoutCategory, // @mod REMOVAL - The loadout page fetches its own file
  LoadoutList,
  typePath,
} from './CharacterPreferences/loadout/base';
import type { Gender } from './preferences/gender';

export enum Food {
  Alcohol = 'ALCOHOL',
  Breakfast = 'BREAKFAST',
  Bugs = 'BUGS',
  Bloody = 'BLOODY', // @mod ADDITION - Hemophage Food
  Cloth = 'CLOTH',
  Dairy = 'DAIRY',
  Fried = 'FRIED',
  Fruit = 'FRUIT',
  Gore = 'GORE',
  Grain = 'GRAIN',
  Gross = 'GROSS',
  Junkfood = 'JUNKFOOD',
  Meat = 'MEAT',
  Nuts = 'NUTS',
  Oranges = 'ORANGES',
  Pineapple = 'PINEAPPLE',
  Raw = 'RAW',
  Seafood = 'SEAFOOD',
  Stone = 'STONE',
  Sugar = 'SUGAR',
  Toxic = 'TOXIC',
  Vegetables = 'VEGETABLES',
  Egg = 'EGG',
}

export enum JobPriority {
  Low = 1,
  Medium = 2,
  High = 3,
}

type JobPreference = {
  job: string;
  priority: JobPriority | null;
  assigned_profile_slot: number | null;
};

export type Name = {
  can_randomize: BooleanLike;
  explanation: string;
  group: string;
  prefixes?: string[]; // @mod ADDITION - Drone Prefixes
};

export type Species = {
  name: string;
  desc: string | null; // @mod - Species page: null when nothing is on record - WAS: desc: string;
  lore: string[] | null; // @mod - Species page: null when nothing is on record - WAS: lore: string[];
  icon: string;
  // @mod ADDITION START - Species page
  /** A species_families id; unknown or missing ids fall under Unclassified. */
  family: string | null;
  /** The species on the page this one is a variant of. */
  variant_of: string | null;
  /** A template, a base for players' own species: last in its family, marked custom. */
  template: BooleanLike;
  /** Offered in setup, but can't join the station crew. */
  off_station: BooleanLike;
  /** The holiday this species can be joined as during, if it waits for one. */
  holiday: string | null;
  /** Whether that holiday is on now. */
  holiday_active: BooleanLike;
  // @mod ADDITION END

  use_skintones: BooleanLike;
  sexes: BooleanLike;

  enabled_features: string[];

  nova_stars_only: boolean; // @mod ADDITION - Nova star quirks

  perks: {
    positive: Perk[];
    negative: Perk[];
    neutral: Perk[];
  };

  diet?: {
    liked_food: Food[];
    disliked_food: Food[];
    toxic_food: Food[];
  };
};

// @mod ADDITION START - Species page
/** A family on the species page, from /datum/species_family, in page order. */
export type SpeciesFamily = {
  id: string;
  name: string;
  /** Font Awesome, or tgfont when it starts with tg-. */
  icon: string;
};
// @mod ADDITION END
// @mod ADDITION START - Drawn character preview
/** The preview mob facing each way, drawn side by side in one image. */
export type PreviewFrames = {
  /** The drawing, as a PNG data URL. */
  image: string;
  /** One frame's size in pixels; every facing is the same size. */
  width: number;
  height: number;
  /**
   * How far a frame reaches left of and below the mob's own 32px tile, in
   * pixels, for parts like wings and big ears.
   */
  x: number;
  y: number;
  /** Each facing's left edge in the image, in pixels. */
  frames: Record<'south' | 'west' | 'north' | 'east', number>;
  /**
   * Each facing's glow's left edge in the image, on the facing's canvas: what
   * glows, for the preview's lights-off view. Drawn only while the window has
   * its lights off, and only for a look with something that glows.
   */
  glow_frames?: Record<'south' | 'west' | 'north' | 'east', number>;
  /**
   * Rows a height filter moves, which the drawing leaves out: runs of the
   * tile's columns as [first frame row, rows, first source row], counting rows
   * from the frame's top. A source row of -1 leaves the run empty.
   */
  rows?: [number, number, number][];
  /**
   * The same runs for a taur, whose drawing has its limbs moved already and its
   * lower body where it was.
   */
  drawn_rows?: [number, number, number][];
  /** The mob's transform (body size) about its tile's centre, y upwards: [a, b, c, d, e, f]. */
  transform?: [number, number, number, number, number, number];
  /**
   * What moves, for a look with something animated: patches of the look at
   * each later step of its animation, cropped to the box that changes, to lay
   * over each facing in turn.
   */
  animation?: CharacterPreviewAnimation;
};

/** The character preview every tab shows. */
export type CharacterPreviewDrawing = PreviewFrames & {
  /** Numbers the drawing; any change to it comes as a new one. */
  id: number;
  /** The same for drawings that show the same. */
  name?: string;
  /** Numbers the character apart from its style in the list that's open. */
  look?: number;
  /** The species it was drawn as, or null for a silicon job's preview. */
  species: string | null;
  /** The character slot it was drawn for. */
  slot: number;
};

/** The character trying styles of the open list on. */
export type CharacterPreviewTried = {
  /** The look it tried them on over. */
  look: number;
  preference: string;
  looks: Record<string, PreviewFrames & { name: string }>;
};

/** The character's body again, part N of `parts` in rgb(N * 8, 255 - N * 8, 128). */
export type CharacterPreviewParts = PreviewFrames & {
  /** What the server knows it by, to not send the same one again. */
  key: string;
  /** Each by the preference that styles it, or `body` for bare skin. */
  parts: string[];
};

/** A drawing's animation; see PreviewFrames. */
export type CharacterPreviewAnimation = {
  /**
   * The patches, side by side and top aligned, as a PNG data URL; without
   * it, they are in the drawing's own image.
   */
  image?: string;
  /** Where the patches start in their image, in pixels. */
  left: number;
  /**
   * Each facing's regions that move, each on its own timeline: its box,
   * [x, y, width, height] from the frame's top left, which each of its patches
   * covers; and its steps in turn, each [patch's left edge from `left`, or -1
   * for the facing as drawn, ms shown].
   */
  facings: Partial<
    Record<
      'south' | 'west' | 'north' | 'east',
      {
        box: [number, number, number, number];
        steps: [number, number][];
      }[]
    >
  >;
};

// @mod ADDITION END
export type Perk = {
  ui_icon: string;
  name: string;
  description: string;
};

export type Department = {
  head?: string;
  color?: string;
};

export type Job = {
  description: string;
  department: string;
  // @mod ADDITION START
  nova_star?: boolean;
  alt_titles?: string[];
  // @mod ADDITION END
};

export type Quirk = {
  description: string;
  icon: string;
  name: string;
  value: number;
  customizable: boolean;
  customization_options?: string[];
  nova_stars_only: boolean; // @mod ADDITION - Nova star quirks
  erp_quirk: boolean; // @mod ADDITION - Purple ERP quirks
};

// @mod ADDITION START
export type Language = {
  /** A secret language's own; the rest are in the constant data's languages, by name. */
  description?: string;
  name: string;
  /** As description. */
  icon?: string;
  speaking: boolean;
};

/** A language's description and icon class, as the constant data has them by name. */
export type LanguageInfo = {
  description: string;
  icon: string;
};

export type Marking = {
  name: string;
  color: string;
  marking_id: string;
  emissive: boolean;
  locked: BooleanLike;
};

// Augment data types (from get_constant_data)

/** One selectable augment option which models /datum/augment_item */
export type AugmentItem = {
  path: string | null;
  name: string;
  cost: number;
  extra_info?: string;
  has_digi?: BooleanLike;
  allows_styles?: BooleanLike;
  allows_implants?: BooleanLike;
  uses_greyscale?: BooleanLike; // The limb takes the body's skin colour
  default_style?: string; // The brand style whose sprites are its own unstyled look
  species_blacklist?: Record<string, number>;
  species_whitelist?: Record<string, number>;
  ckey_whitelist?: string[];
};

/** Where a newly worn marking takes its colour from: a /datum/body_marking's color_mode, one of the MARKING_COLOR_* defines */
export type MarkingColorMode =
  | 'follows_primary'
  | 'follows_secondary'
  | 'follows_tertiary'
  | 'fixed_default'
  | 'locked';

/** What character setup knows of one marking, sent once by name: models /datum/body_marking */
export type MarkingInfo = {
  color_mode: MarkingColorMode;
  /** Markings sharing a group are alternatives: a zone wears at most one of them */
  exclusion_group: string | null;
  /** Comma-separated ids of the species it is meant for, or null for any species */
  recommended_species: string | null;
  /** Colours suggested beside the colour picker; sent only for a marking that has some */
  recommended_colors?: string[];
};

/** One preset with optional species restriction */
export type MarkingPreset = {
  name: string;
  recommended_species: string | null;
  /** The markings it puts on, in order, or null for none */
  markings: string[] | null;
  /** Whether it replaces every marking when picked, rather than only the zones it covers */
  keep_together: BooleanLike;
};

/** Models /datum/robotic_style */
export type RoboticStyle = {
  name: string;
  supported_slots: number; // Bitflag
  has_digi: BooleanLike;
};

/** A recolourable finish's colour channel. */
export type PaintChannel = 'paint' | 'accent' | 'frame' | 'lights';

/** A recolourable finish, from the augment_paint middleware's constant data. */
export type PaintFinish = {
  id: string;
  /** The channels its art uses, in channel order, with the editor's label for each. */
  channels: { key: PaintChannel; label: string }[];
  /** Its colours before any are picked: "#rrggbb" four times, paint, accent, frame, lights. */
  default: string;
  presets: { name: string; colors: string }[];
  /** Which packed states each zone has. */
  zones: Record<string, { paint: BooleanLike; glow: BooleanLike }>;
};

/** A brand finish's try-on sprites, in the augment_brands spritesheet the window asks for: augment_brands32x32 brand-<key>-<zone>-<dir>, for the zones listed. */
export type BrandFinish = {
  key: string;
  /** The zones it has sprites for: r_arm and the rest, and r_leg_digi or l_leg_digi where digitigrade ones exist. */
  zones: string[];
};

/** The augment_paint middleware's constant data: the recolourable finishes by name, and the colour editor's swatches. */
export type AugmentPaintServerData = {
  finishes: Record<string, PaintFinish>;
  swatches: { metal: string[]; lights: string[] };
  /** The brand finishes' try-on sprites, by name; absent until the server sends them. */
  brands?: Record<string, BrandFinish>;
};

export type AugmentSlot = {
  slot: string;
  body_zone?: string;
  slot_flag?: number;
  is_bodypart: boolean;
  icon?: string;
  aug_options: AugmentItem[];
  has_implant?: boolean;
  implant_options?: AugmentItem[] | null;
};

// @mod ADDITION END
export type QuirkInfo = {
  max_positive_quirks: number;
  quirk_info: Record<string, Quirk>;
  quirk_blacklist: string[][];
  points_enabled: BooleanLike; // @mod WAS: points_enabled: boolean;
};

export type Personality = {
  name: string;
  description: string;
  pos_gameplay_description: string | null;
  neg_gameplay_description: string | null;
  neut_gameplay_description: string | null;
  path: typePath;
  groups: string[] | null;
};

export enum RandomSetting {
  AntagOnly = 1,
  Disabled = 2,
  Enabled = 3,
}

export enum JoblessRole {
  BeOverflow = 1,
  BeRandomJob = 2,
  ReturnToLobby = 3,
}

export enum GamePreferencesSelectedPage {
  Settings,
  Keybindings,
}

export const createSetPreference =
  (act: typeof sendAct, preference: string) => (value: unknown) => {
    act('set_preference', {
      preference,
      value,
    });
  };

export enum PrefsWindow {
  Character = 0,
  Game = 1,
  Keybindings = 2,
}

// @mod ADDITION START - Randomization comes as what the character changed of its defaults
/** Empty lists arrive as []. A job only humans can have can also turn the species' off. */
export type CharacterRandomization =
  | {
      randomization: Partial<Record<string, RandomSetting | 0>> | [];
      randomization_overrides?: never;
    }
  | {
      randomization?: never;
      randomization_overrides: Partial<Record<string, RandomSetting>> | [];
    };

// @mod ADDITION END
export type CharacterPreferencesData = CharacterRandomization & { // @mod WAS: export type CharacterPreferencesData = {
  clothing: Record<string, string>;
  features?: Record<string, string>; // @mod WAS: features: Record<string, string>;
  game_preferences: Record<string, unknown>;
  non_contextual: {
    random_body: RandomSetting;
    [otherKey: string]: unknown;
  };
  secondary_features: Record<string, unknown>;
  spare_colours?: Record<string, string[]>; // @mod ADDITION - The colours saved for parts that are off
  supplemental_features: Record<string, unknown>;
  manually_rendered_features: Record<string, string>;

  names: Record<string, string>;
  vocals: Record<string, string>; // @mod ADDITION
  erp: Record<string, unknown>; // @mod ADDITION

  misc: {
    gender: Gender;
    joblessrole: JoblessRole;
    species: string;
    loadout_lists: LoadoutList; // @mod WAS - Multiple loadout presets: loadout_list: LoadoutList;
    job_clothes: BooleanLike;
    loadout_index: string; // @mod ADDITION - Multiple loadout presets
    background_state: string; // @mod ADDITION - Swappable character editor backgrounds
  };

  // randomization: Record<string, RandomSetting>; // @mod REMOVAL
};

export type PreferencesMenuData = {
  // character_preview_view: string; // @mod REMOVAL - Drawn character preview
  character_profiles: (string | null)[];

  character_preferences: CharacterPreferencesData;

  content_unlocked: BooleanLike;

  job_bans?: string[];
  job_days_left?: Record<string, number>;
  job_required_experience?: Record<
    string,
    {
      experience_type: string;
      required_playtime: number;
    }
  >;
  job_preferences: JobPreference[];

  // @mod ADDITION START
  allow_custom_sprite_editing?: BooleanLike;
  /** The setting a link in chat goes to, by its savefile key, until the page is there. */
  show_setting?: string | null;
  custom_marking_zones?: string[];
  /**
   * The character preview every tab shows, once drawn. It comes in updates of
   * its own, which the data keeps until the next.
   */
  character_preview?: CharacterPreviewDrawing;
  /** A newer drawing of the character preview is on its way. */
  character_preview_pending?: BooleanLike;
  character_preview_tried?: CharacterPreviewTried;
  character_preview_parts?: CharacterPreviewParts;
  /** The drawing those are the parts of. */
  character_preview_parts_for?: number;
  /**
   * The character from the front and behind, with nothing on and without the
   * parts players can hide, for the drawing `id`. `skin` is their chest's
   * colour.
   */
  censored_character?: PreviewFrames & { id: number; skin: string };
  /** The typing bubble the character's organs give them, for one without a pick. */
  species_bubble?: string;
  /** How much, in percent, of each language only understood the character follows, by name. */
  language_understanding?: Record<string, number>;
  /** A line in each language only understood, as the character would hear it, by name. */
  language_understanding_samples?: Record<string, string>;
  preview_options: string[];
  preview_selection: string;

  /** How far things that glow shine in the game, as the player set it. */
  emissive_bloom?: number;
  erp_pref: BooleanLike;
  erp_belly_pref: BooleanLike;

  job_alt_titles: Record<string, string>;

  markings: Record<string, Marking[]>;
  augments: Record<string, string>;
  augment_styles: Record<string, string>;
  /** Each slot's saved colours; a slot with none wears its finish's default. */
  augment_colors: Record<string, string>;
  /**
   * The skin the colour editor tints its preview with, whether it is a mutant colour (the
   * humanoid ramp), and whether the body's head and chest are drawn feminine, which a dimorphic
   * brand head or chest tries on as its own `<zone>_f` sprite.
   */
  augment_paint_skin: {
    color: string;
    humanoid: BooleanLike;
    feminine: BooleanLike;
  };
  /** The character's Allow Emissives: without it the lights don't glow. */
  augment_paint_emissive: BooleanLike;

  allow_mismatched_parts: BooleanLike;
  digi_legs: BooleanLike;
  taur_legs: BooleanLike;

  selected_languages: Language[];
  unselected_languages: Language[];
  total_language_points: number;
  quirk_points_enabled: number;
  quirks_balance: number;
  positive_quirk_count: number;
  species_restricted_jobs?: string[];
  ckey: string;
  is_donator: BooleanLike;
  is_nova_star: BooleanLike;
  nova_star_restrictions: BooleanLike;

  // @mod ADDITION END
  keybindings: Record<string, string[]>;
  overflow_role: string;
  default_quirk_balance: number;
  selected_quirks: string[];
  selected_personalities: typePath[] | null;
  max_personalities: number;
  species_disallowed_quirks: string[];

  antag_bans?: string[];
  antag_days_left?: Record<string, number>;
  selected_antags: string[];

  active_slot: number;
  name_to_use: string;

  window: PrefsWindow;
};

export type ServerData = {
  jobs: {
    departments: Record<string, Department>;
    jobs: Record<string, Job>;
    jobs_sorted: string[];
  };
  names: {
    types: Record<string, Name>;
  };
  quirks: QuirkInfo;
  personality: {
    personalities: Personality[];
    personality_incompatibilities: Record<string, string[]>;
  };
  random: {
    defaults: Partial<Record<string, RandomSetting>>; // @mod WAS: randomizable: string[];
  };
  /* // @mod REMOVAL START - The loadout page fetches its own file
  loadout: {
    loadout_tabs: LoadoutCategory[];
  };
  */ // @mod REMOVAL END
  species: Record<string, Species>;
  // @mod ADDITION START
  species_families: SpeciesFamily[];
  background_state: { choices: string[]; tiles?: Record<string, string> };
  languages?: Record<string, LanguageInfo>;
  limbs_and_markings?: {
    robotic_styles: RoboticStyle[];
    augment_items: AugmentSlot[];
    marking_choices: Record<string, string[]>;
    marking_info: Record<string, MarkingInfo>;
    marking_icons?: Record<string, Record<string, string>>;
    marking_presets: MarkingPreset[];
    max_markings: number;
  };
  augment_paint?: AugmentPaintServerData;
  /** A stock chassis of each cyborg model, by the model's name. */
  cyborg_character?: {
    chassis: Record<string, { icon: string; icon_state: string }>;
  };
  // @mod ADDITION END
  [otherKey: string]: unknown;
};
