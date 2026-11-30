// THIS IS AN APHELION UI FILE
import { CheckboxInput, type FeatureToggle } from '../../base';

export const remember_chat_width: FeatureToggle = {
  name: 'Remember chat width',
  category: 'UI',
  description:
    'Keeps the divider between the map and the chat where you drag it, and puts it back there when you connect. While this is on, Auto fit viewport does not move the divider.',
  component: CheckboxInput,
};
