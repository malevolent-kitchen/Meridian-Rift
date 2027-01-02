// THIS IS AN APHELION UI FILE
import { memo } from 'react';
import { classes } from 'tgui-core/react';

import { useServerPrefs } from '../../useServerPrefs';
import { choiceName } from '../SettingsPages/inputs';
import { type Anatomy, catalogFor, type Part } from './anatomy';
import { coloursOf } from './colours';
import { isToggle } from './Field';

type WornProps = {
  part: Part;
  values: Anatomy['values'];
};

/** A worn part's name, over its style, its colours or whether it's on. */
export const WornCaption = memo(function WornCaption(props: WornProps) {
  const { part, values } = props;
  const server = useServerPrefs();
  const [field] = part.fields;
  const value = values[field];
  const colours = coloursOf(value);
  let text: string | undefined;
  if (isToggle(field)) {
    text = value ? 'On' : 'Off';
  } else if (!colours.length) {
    text = choiceName(value, catalogFor(server, field));
  }
  return (
    <span>
      <strong>{part.label}</strong>
      <small>
        {text ??
          colours.map((colour, channel) => (
            <i key={channel} style={{ backgroundColor: colour }} />
          ))}
      </small>
    </span>
  );
});

/** The name of a part to add, with a picture of one. Adult parts have none. */
export const SpareCaption = memo(function SpareCaption({
  part,
}: {
  part: Part;
}) {
  const catalog = catalogFor(useServerPrefs(), part.id);
  const pictured = catalog?.choices?.find(
    (style) => style !== 'None' && catalog.icons?.[style],
  );
  const picture = pictured
    ? ['preferences32x32', catalog?.icons?.[pictured]]
    : ['Visuals__piece', part.id];
  return (
    <>
      <span>
        <strong>{part.label}</strong>
      </span>
      {!part.optional && (
        <span className="Visuals__sample" aria-hidden="true">
          <i className={classes(picture)} />
        </span>
      )}
    </>
  );
});
