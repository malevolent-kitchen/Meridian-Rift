// THIS IS AN APHELION UI FILE
import { CheckboxInput, type FeatureToggle } from '../../base';

function visibleOverlay(name: string, description: string): FeatureToggle {
  return { name, category: 'ERP', description, component: CheckboxInput };
}

export const show_penis_overlay = visibleOverlay(
  'Show penises',
  'Show penises on characters. This affects only your view.',
);

export const show_testicles_overlay = visibleOverlay(
  'Show testicles',
  'Show testicles on characters. This affects only your view.',
);

export const show_bulges_overlay = visibleOverlay(
  'Show clothing bulges',
  'Show clothing bulges, and what sticks out of clothing because of them. This affects only your view.',
);

export const show_vagina_overlay = visibleOverlay(
  'Show vaginas',
  'Show vaginas on characters. This affects only your view.',
);

export const show_breasts_overlay = visibleOverlay(
  'Show breasts',
  'Show breasts on characters. This affects only your view.',
);

export const show_butt_overlay = visibleOverlay(
  'Show buttocks',
  'Show buttocks on characters. This affects only your view.',
);

export const show_anus_overlay = visibleOverlay(
  'Show anuses',
  'Show anuses on characters. This affects only your view.',
);

export const show_climax_overlay = visibleOverlay(
  'Show climax residue',
  'Show climax residue on characters and worn clothing. Other dirt stays visible.',
);
