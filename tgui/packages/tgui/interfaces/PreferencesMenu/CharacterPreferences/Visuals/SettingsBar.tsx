// THIS IS AN APHELION UI FILE
import { useAtomValue } from 'jotai';
import { Icon } from 'tgui-core/components';

import { useServerPrefs } from '../../useServerPrefs';
import { pointedAtom } from '../CharacterPreview/parts';
import { Helped } from '../Helped';
import { choiceName } from '../SettingsPages/inputs';
import {
  type Anatomy,
  catalogFor,
  isChoice,
  isStyle,
  type Part,
  partFields,
} from './anatomy';
import { ANCHORS } from './anchors';
import { Control, helpOf, Randomize, shortName } from './Field';

type Props = {
  model: Anatomy;
  /** The parts of the layer that's on. */
  parts: Part[];
  selected: Part;
  open: (id: string) => void;
  openMore: () => void;
};

/** The settings of the part under the pointer, or else of the selected one, in the bar under the character. For another layer's, where a click goes. */
export function PartSettings(props: Props) {
  const { model, parts, selected, open, openMore } = props;
  const server = useServerPrefs();
  const pointed = useAtomValue(pointedAtom);
  if (pointed in ANCHORS) {
    return <span>{`Go to the ${pointed.toLowerCase()}.`}</span>;
  }
  const part = parts.find(({ id }) => id === pointed) ?? selected;
  const { visible, more } = partFields(part);
  return (
    <>
      <h3>{part.label}</h3>
      {part.toggle && <Randomize id={part.toggle} />}
      {visible.map((id) => {
        const catalog = catalogFor(server, id);
        const name = shortName(part, id, isStyle(model, id, catalog));
        const value = model.values[id];
        return isChoice(catalog) ? (
          <div key={id} className="Visuals__field is-list">
            <button
              type="button"
              aria-haspopup="dialog"
              onClick={() => open(id)}
            >
              <small>
                <Helped help={helpOf(id)}>{name}</Helped>{' '}
                <Icon name="chevron-right" />
              </small>
              <strong>{choiceName(value, catalog)}</strong>
            </button>
            <Randomize id={id} />
          </div>
        ) : (
          <div key={id} className="Visuals__field">
            <small>
              <Helped help={helpOf(id)}>{name}</Helped>
            </small>
            <Control id={id} model={model} />
          </div>
        );
      })}
      {more.length > 0 && (
        <button type="button" className="Visuals__more" onClick={openMore}>
          More <Icon name="chevron-right" />
        </button>
      )}
    </>
  );
}
