// THIS IS AN APHELION UI FILE
import { CheckboxInput, type FeatureToggle } from '../../base';

export const spawn_in_apartment: FeatureToggle = {
  name: 'Spawn in apartment',
  category: 'GAMEPLAY',
  description: `
    When enabled and you own an apartment, you'll be relocated there shortly
    after joining the round instead of staying at your normal spawn point.
  `,
  component: CheckboxInput,
};
