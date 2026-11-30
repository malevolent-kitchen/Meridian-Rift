// THIS IS AN APHELION UI FILE
import { type FeatureNumeric, FeatureSliderInput } from '../../base';

export const chat_width: FeatureNumeric = {
  name: 'Chat width',
  category: 'UI',
  description:
    'How much of the game window the chat side takes, in percent. At 0 the map is fitted for you by Auto fit viewport. Any other value is set when you connect, and Auto fit viewport stops moving the divider. Values under 15 count as 15.',
  component: FeatureSliderInput,
};
