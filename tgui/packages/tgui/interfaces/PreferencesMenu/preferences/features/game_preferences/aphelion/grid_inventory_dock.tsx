// THIS IS AN APHELION UI FILE
import type { FeatureChoiced } from '../../base';
import { FeatureDropdownInput } from '../../dropdowns';

export const grid_inventory_dock: FeatureChoiced = {
  name: 'Inventory dock',
  category: 'UI',
  description:
    'Which screen edge storage panels dock along when you open them: the bottom, the left, the top right or the bottom right. Off lets every panel float where it opens.',
  component: FeatureDropdownInput,
};
