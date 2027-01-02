// THIS IS AN APHELION UI FILE
/** The Character tab's sections and their icons. */
export const SECTIONS = [
  ['Visuals', 'user'],
  ['Profile', 'id-card'],
  ['Silicon', 'robot'],
  ['ERP', 'heart'],
] as const;

export type SectionName = (typeof SECTIONS)[number][0];

/** Preferences only a silicon has, which get a section of their own. */
export const SILICON =
  /^(?:ai_|preferred_ai_|borg_|cyborg_|silicon_)|_silicon$/;
