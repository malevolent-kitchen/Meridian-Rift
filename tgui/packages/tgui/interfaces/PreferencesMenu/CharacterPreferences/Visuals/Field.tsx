// THIS IS AN APHELION UI FILE
import { useBackend } from 'tgui/backend';

import { RandomizationButton } from '../../components/RandomizationButton';
import { features } from '../../preferences/features';
import {
  CheckboxInput,
  FeatureColorInput,
  FeatureTriColorInput,
  FeatureValueInput,
} from '../../preferences/features/base';
import { randomSettingFor, useRandomizing } from '../../randomization';
import type { PreferencesMenuData } from '../../types';
import { useServerPrefs } from '../../useServerPrefs';
import type { Anatomy, Part } from './anatomy';
import { CopyButton } from './CopyButton';
import { coloursOf, isUnused } from './colours';

export const fieldName = (id: string) =>
  features[id]?.name ?? id.replaceAll('_', ' ');

/** What a preference does. Some say so over several lines. */
export const helpOf = (id: string) =>
  features[id]?.description?.replace(/\s+/g, ' ');

/** Whether a preference is only on or off. */
export const isToggle = (id: string) =>
  features[id]?.component === CheckboxInput;

const isColour = (id: string) =>
  features[id]?.component === FeatureColorInput ||
  features[id]?.component === FeatureTriColorInput;

/** What a part's preference is called beside the part's name, which its full name mostly repeats. */
export function shortName(part: Part, id: string, style: boolean) {
  if (style && id === part.id) {
    return 'Style';
  }
  if (id === part.fields.find(isColour)) {
    return features[id].component === FeatureColorInput ? 'Colour' : 'Colours';
  }
  return /_emissives?$/.test(id)
    ? 'Emissive glow'
    : fieldName(id).replace(/^Character /, '');
}

/** A preference's dice, while settings show them. */
export function Randomize({ id }: { id: string }) {
  const { act, data } = useBackend<PreferencesMenuData>();
  const server = useServerPrefs();
  const setting =
    useRandomizing() &&
    randomSettingFor(id, data.character_preferences, server);
  return (
    !!setting && (
      <RandomizationButton
        value={setting}
        setValue={(value) =>
          act('set_random_preference', { preference: id, value })
        }
      />
    )
  );
}

/** A preference's own input, as every other list of preferences has it. A colour has its code beside it, to copy, and is greyed out while it has no effect. */
export function Control({ id, model }: { id: string; model: Anatomy }) {
  const feature = features[id];
  if (!feature) {
    return <span>{fieldName(id)} unavailable</span>;
  }
  const value = model.values[id];
  const [hex] = feature.component === FeatureColorInput ? coloursOf(value) : [];
  return (
    <div className="Visuals__input" inert={isUnused(id, model.values)}>
      <Randomize id={id} />
      <FeatureValueInput
        shrink
        featureId={id}
        feature={feature}
        value={value}
      />
      {hex && <CopyButton text={hex} title={`Copy ${hex}`} label={hex} />}
    </div>
  );
}
