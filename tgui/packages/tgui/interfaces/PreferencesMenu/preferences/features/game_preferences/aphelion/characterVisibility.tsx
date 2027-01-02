// THIS IS AN APHELION UI FILE
import { CheckboxInput, type FeatureToggle } from '../../base';

function visibleOverlay(name: string, description: string): FeatureToggle {
  return { name, category: 'ERP', description, component: CheckboxInput };
}

export const show_penis_overlay = visibleOverlay(
  'Show penises',
  'Show the sprites of penises on characters. This affects only your view, and examine text still mentions them.',
);

export const show_testicles_overlay = visibleOverlay(
  'Show testicles',
  'Show the sprites of testicles on characters. This affects only your view, and examine text still mentions them.',
);

export const show_bulges_overlay = visibleOverlay(
  'Show penis clothing bulges',
  'Show the sprites of clothing bulges, and of what sticks out of clothing because of them. They go off with Show penises. This affects only your view.',
);

export const show_vagina_overlay = visibleOverlay(
  'Show vaginas',
  'Show the sprites of vaginas on characters. This affects only your view, and examine text still mentions them.',
);

export const show_breasts_overlay = visibleOverlay(
  'Show breasts',
  'Show the sprites of breasts on characters. This affects only your view, and examine text still mentions them.',
);

export const show_butt_overlay = visibleOverlay(
  'Show butts',
  'Show the sprites of butts on characters. This affects only your view, and examine text still mentions them.',
);

export const show_anus_overlay = visibleOverlay(
  'Show anuses',
  'Show the sprites of anuses on characters. This affects only your view, and examine text still mentions them.',
);
