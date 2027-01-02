// THIS IS AN APHELION UI FILE
import { useAtom } from 'jotai';
import { classes } from 'tgui-core/react';

import { pointedAtom } from '../CharacterPreview/parts';

type Props<Name extends string> = {
  label: string;
  layers: readonly Name[];
  layer: Name;
  onPick: (layer: Name) => void;
};

/** The header's tabs. A layer's lights up with the pointer on what it's about on the character, and the other way round. */
export function LayerTabs<Name extends string>(props: Props<Name>) {
  const { label, layers, layer, onPick } = props;
  const [pointed, setPointed] = useAtom(pointedAtom);
  return (
    <div
      className="AugmentsRoom__layers Visuals__layers"
      role="group"
      aria-label={label}
    >
      {layers.map((name) => (
        <button
          type="button"
          key={name}
          className={classes([
            'AugmentsRoom__layer',
            name === layer
              ? 'AugmentsRoom__layer--on'
              : name === pointed && 'is-pointed',
          ])}
          aria-pressed={name === layer}
          // The tab that's on leads nowhere.
          onMouseEnter={() => setPointed(name === layer ? '' : name)}
          onMouseLeave={() => setPointed('')}
          onClick={() => onPick(name)}
        >
          {name.toUpperCase()}
        </button>
      ))}
    </div>
  );
}
