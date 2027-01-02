// THIS IS AN APHELION UI FILE
import { Icon } from 'tgui-core/components';

import { useServerPrefs } from '../../useServerPrefs';
import { Helped } from '../Helped';
import { choiceName } from '../SettingsPages/inputs';
import { type Anatomy, catalogFor, isChoice } from './anatomy';
import { Drawer } from './Drawer';
import { Control, fieldName, helpOf } from './Field';

type Props = {
  model: Anatomy;
  section: string;
  title: string;
  ids: string[];
  open: (id: string) => void;
  close: () => void;
};

/** Settings one under the other, for the ones the bar has no room for. */
export function FieldsDrawer(props: Props) {
  const { model, section, title, ids, open, close } = props;
  const server = useServerPrefs();
  return (
    <Drawer
      section={section}
      title={title}
      help={ids.length === 1 ? helpOf(ids[0]) : undefined}
      close={close}
    >
      <div className="fly-list">
        {ids.map((id) => {
          const catalog = catalogFor(server, id);
          const value = model.values[id];
          const name = catalog?.name ?? fieldName(id);
          return isChoice(catalog) ? (
            <button
              type="button"
              key={id}
              className="Visuals__setting"
              aria-haspopup="dialog"
              onClick={() => open(id)}
            >
              <span>
                <Helped help={helpOf(id)}>{name}</Helped>
              </span>
              <strong>{choiceName(value, catalog)}</strong>
              <Icon name="chevron-right" />
            </button>
          ) : (
            <div key={id} className="Visuals__setting">
              {name !== title && (
                <span>
                  <Helped help={helpOf(id)}>{name}</Helped>
                </span>
              )}
              <Control id={id} model={model} />
            </div>
          );
        })}
      </div>
    </Drawer>
  );
}
