import { type Feature, FeatureNumberInput } from '../base';

export const age: Feature<number> = {
  name: 'Age (Physical)', // @mod WAS - Chronological age: name: 'Age',
  // @mod ADD START - Chronological age
  description:
    "Physical age represents how far your character has grown physically and mentally.\
    Includes 'normal' aging, such as experiences which physically age the body, and 'anti-aging' medical procedures.\
    Does not include time spent in cryo-sleep.",
  // @mod ADD END
  component: FeatureNumberInput,
};
