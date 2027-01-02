// THIS IS AN APHELION UI FILE
import type { SettingRow } from './rows';

/** The settings for which sprites a player sees on characters. The lobby's NSFW notice lists them too, so they have their own file. */
export const CHARACTER_VIEW_ROWS: SettingRow[] = [
  {
    id: 'show_breasts_overlay',
    label: 'Breasts',
    does: 'Turn this off to hide breasts on your screen. Examine text still mentions them.',
    fullName: 'Show breasts',
  },
  {
    id: 'show_butt_overlay',
    label: 'Butts',
    does: 'Turn this off to hide butts on your screen. Examine text still mentions them.',
    fullName: 'Show butts',
  },
  {
    id: 'show_penis_overlay',
    label: 'Penises',
    does: 'Turn this off to hide penises on your screen. Examine text still mentions them.',
    fullName: 'Show penises',
  },
  {
    id: 'show_testicles_overlay',
    label: 'Testicles',
    does: 'Turn this off to hide testicles on your screen. Examine text still mentions them.',
    fullName: 'Show testicles',
  },
  {
    id: 'show_vagina_overlay',
    label: 'Vaginas',
    does: 'Turn this off to hide vaginas on your screen. Examine text still mentions them.',
    fullName: 'Show vaginas',
  },
  {
    id: 'show_anus_overlay',
    label: 'Anuses',
    does: 'Turn this off to hide anuses on your screen. Examine text still mentions them.',
    fullName: 'Show anuses',
  },
  {
    id: 'show_bulges_overlay',
    label: 'Penis clothing bulges',
    does: 'Turn this off to hide penis bulges in clothes on your screen.',
    fullName: 'Show penis clothing bulges',
    under: 'show_penis_overlay',
  },
];
