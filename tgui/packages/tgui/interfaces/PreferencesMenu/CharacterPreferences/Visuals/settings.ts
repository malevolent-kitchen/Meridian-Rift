// THIS IS AN APHELION UI FILE

/** Whether parts of other species can be added. */
export const MISMATCHED = 'allow_mismatched_parts_toggle';

/** Whether the character has adult parts. The server sends it only while ERP is on. */
export const ADULT = 'allow_genitals_toggle';

/** The switches on the profile card, and what it calls them. */
export const SWITCHES = [
  ['allow_emissives_toggle', 'Emissives'],
  [MISMATCHED, 'Mismatched parts'],
  [ADULT, 'Adult parts'],
] as const;

/** The style that leaves a part out. */
export const NONE = 'None';

/** The styles that leave the body bare. A list starts with them. */
export const BARE = [NONE, 'Nude', 'Bald', 'Shaved'];

// What the drawer shows other than a preference: the search, the selected part's
// settings that don't fit the bar, or the settings of no part.
export const FIND = 'find';
export const MORE = 'more';
export const OTHER = 'other';
