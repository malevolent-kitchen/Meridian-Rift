// THIS IS AN APHELION UI FILE
import { Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import { useServerPrefs } from '../../useServerPrefs';
import { type Anatomy, catalogFor } from './anatomy';
import { fieldName } from './Field';

type Props = {
  model: Anatomy;
  open: (id: string) => void;
};

/** What the character wears, across the top of the chamber. Each piece opens its styles. */
export function Wardrobe({ model, open }: Props) {
  const server = useServerPrefs();
  return (
    <div className="Visuals__wardrobe">
      {model.clothes.map((id) => {
        const catalog = catalogFor(server, id);
        const name = catalog?.name ?? fieldName(id);
        const style = String(model.values[id]);
        const sprite = catalog?.icons?.[style];
        return (
          <button
            type="button"
            key={id}
            className={id === 'jumpsuit_style' ? 'is-outer' : undefined}
            disabled={!catalog}
            title={`${name} · ${style}`}
            aria-label={name}
            onClick={() => open(id)}
          >
            {sprite ? (
              <span className={classes(['preferences32x32', sprite])} />
            ) : (
              <Icon name="shirt" />
            )}
          </button>
        );
      })}
    </div>
  );
}
