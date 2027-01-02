// THIS IS AN APHELION UI FILE
import {
  type Feature,
  FeatureColorInput,
  FeatureTriColorInput,
} from '../../preferences/features/base';
import type { CharacterPreferencesData, ServerData } from '../../types';
import type { Anatomy } from './anatomy';
import { CopyButton } from './CopyButton';
import { coloursOf, isUnused, skinTone } from './colours';
import { BARE } from './settings';

type Swatch = {
  hex: string;
  /** The first preference with this colour, for a click to open. */
  id: string;
  parts: Set<string>;
};

/** The colours of a species' fur, scales or the like. Those with a skin tone don't show them. */
const COVERING = 'mutant_colors_color';
/** What a colour is of, without the word. */
const nameOf = (label: string) => label.replace(/ colou?rs?$/i, '');

/** Every colour on the character with the parts that have it, the most used first. */
export function paletteOf(
  prefs: CharacterPreferencesData,
  server: ServerData | undefined,
  features: Record<string, Feature<unknown>>,
  model: Pick<Anatomy, 'covering' | 'editable' | 'values'>,
) {
  const { values } = model;
  const swatches = new Map<string, Swatch>();

  function add(id: string, label: string, value: unknown) {
    for (const hex of coloursOf(value)) {
      const swatch = swatches.get(hex);
      if (swatch) {
        swatch.parts.add(label);
      } else {
        swatches.set(hex, { hex, id, parts: new Set([label]) });
      }
    }
  }

  function styleOf(part: string) {
    if (part.startsWith('facial_hair')) {
      return values.facial_style_name;
    }
    if (part === 'hair' || part === 'hair_gradient') {
      return values.hairstyle_name;
    }
    return values[part] ?? values[`feature_${part}`];
  }

  /** Whether there's nothing of it to see. Hair that's "Shaved" is short, and only a beard is gone. */
  function isBare(part: string) {
    const style = String(styleOf(part));
    return (
      BARE.includes(style) && !(style === 'Shaved' && part.startsWith('hair'))
    );
  }

  function shows(id: string) {
    const component = features[id]?.component;
    const part = id.replace(/_color$/, '');
    return (
      model.editable.has(id) &&
      !isUnused(id, values) &&
      (component === FeatureColorInput || component === FeatureTriColorInput) &&
      // The server sends the colour saved for a bare style too.
      !isBare(part)
    );
  }

  // The covering goes first, so it names a colour it shares and a click on that opens it.
  const covering = nameOf(model.covering);
  const tone = skinTone(server, values);
  if (tone) {
    add('skin_tone', covering, tone);
  } else if (shows(COVERING)) {
    add(COVERING, covering, values[COVERING]);
  }
  for (const [id, value] of Object.entries({
    ...prefs.supplemental_features,
    ...prefs.secondary_features,
  })) {
    if (id !== COVERING && shows(id)) {
      add(id, id === 'eye_color' ? 'Eyes' : nameOf(features[id].name), value);
    }
  }
  return [...swatches.values()].sort((a, b) => b.parts.size - a.parts.size);
}

type PaletteProps = {
  palette: Swatch[];
  onPalette: (id: string) => void;
};

/** The colours, each to copy or to open where it's set. */
export function VisualsPalette({ palette, onPalette }: PaletteProps) {
  const count = `${palette.length} ${palette.length === 1 ? 'COLOUR' : 'COLOURS'}`;
  return (
    <div className="panel inst VisualsPalette">
      <div className="inst-hd">
        <span>PALETTE</span>
        {palette.length > 1 ? (
          <CopyButton
            text={palette.map(({ hex }) => hex).join('\n')}
            title="Copy all colours"
            label={count}
          />
        ) : (
          <span>{count}</span>
        )}
      </div>
      <div className="inst-list">
        {palette.length === 0 && (
          <span className="inst-none">No editable colours.</span>
        )}
        {palette.map(({ hex, id, parts }) => {
          const labels = [...parts].join(', ');
          return (
            <div key={hex} className="VisualsPalette__row">
              <CopyButton
                text={hex}
                title={`Copy ${hex}`}
                label={hex}
                swatch={hex}
              />
              <button
                type="button"
                className="inst-v"
                title={labels}
                onClick={() => onPalette(id)}
              >
                {labels}
              </button>
            </div>
          );
        })}
      </div>
    </div>
  );
}
