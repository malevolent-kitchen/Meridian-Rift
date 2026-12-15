// THIS IS AN APHELION UI FILE
import { CheckboxInput, type FeatureToggle } from '../../base';

export const water_refraction: FeatureToggle = {
  name: 'Deep water refraction',
  category: 'GAMEPLAY',
  description:
    'Makes the floor ripple beneath deep water. Turning this on can lower frame rates during floods.',
  component: CheckboxInput,
};
