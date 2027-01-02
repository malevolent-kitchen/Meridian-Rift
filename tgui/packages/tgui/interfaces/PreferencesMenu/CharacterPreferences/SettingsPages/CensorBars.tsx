// THIS IS AN APHELION UI FILE
import { useEffect } from 'react';
import { sendAct } from 'tgui/events/act';
import { Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import type { PreviewFrames } from '../../types';
import { usePreferencesData } from '../../usePreferencesData';
import { useServerPrefs } from '../../useServerPrefs';
import { tintMatrix } from '../Visuals/StylePictures';
import { NONE } from '../Visuals/settings';
import { choiceName } from './inputs';
import { Facing } from './Portrait';
import type { RowProps } from './Row';
import { usePicked } from './useDraft';

/** Frames on the preferences sheet. The back is drawn facing north, the rest south. */
const barClass = (look: string, place: string, frame = 1) =>
  `preferences32x32 censor-${look}-${place}-${frame}`;

/** How big the picture shows a pixel of the game. */
const SCALE = 5;
/** Where the top of the character's tile goes, in pixels. */
const TOP = 16;
/** How many pixels lower a teshari is. */
const TESHARI_DROP = 3;

/** The look that takes the colour of the character's skin. */
const MOSAIC = 'mosaic';
/** Until there's a character. */
const NO_SKIN = '#808080';
const TINT = 'censor-mosaic';

const tintOf = (look: string) =>
  look === MOSAIC ? { filter: `url(#${TINT})` } : undefined;

/** The looks a character's bars can have, and the picked one on them. */
export function CensorBars(props: RowProps) {
  const { row, label, value, limits, slot, lit } = props;
  const { censored_character } = usePreferencesData();
  const [picked, pick] = usePicked(row.id, String(value), slot);
  const skin = censored_character?.skin ?? NO_SKIN;
  return (
    <div
      className={classes(['CensorBars', lit && 'SettingRow--lit'])}
      data-setting={row.id}
    >
      <svg width="0" height="0" aria-hidden="true">
        <filter id={TINT} colorInterpolationFilters="sRGB">
          <feColorMatrix values={tintMatrix([skin, '#FFFFFF', '#000000'])} />
        </filter>
      </svg>
      <CensoredCharacter look={picked} />
      <div className="CensorBars__looks" role="group" aria-label={label}>
        {limits?.choices?.map((look) => (
          <button
            key={look}
            type="button"
            aria-pressed={look === picked}
            onClick={() => pick(look)}
          >
            <span className={look === MOSAIC ? 'is-mosaic' : undefined}>
              <i className={barClass(look, 'chest')} style={tintOf(look)} />
            </span>
            {choiceName(look, limits)}
          </button>
        ))}
      </div>
    </div>
  );
}

/** Whether a part is there to hide. Nobody sees internal testicles. */
const isSeen = (part: unknown) =>
  part !== undefined && part !== NONE && part !== 'Internal';

/** The character from the front with the bars others can see, and from behind if there's one. */
function CensoredCharacter({ look }: { look: string }) {
  const data = usePreferencesData();
  const chests = useServerPrefs()?.feature_breasts as
    | { pec_shapes?: string[] }
    | undefined;
  const preview = data.character_preview;
  const id = preview?.slot === data.active_slot ? preview.id : undefined;
  const drawn = data.censored_character;
  const drawing = drawn?.id === id ? drawn : undefined;
  // Even with one drawn: a silicon's preview, or a helmet over it, can hide that the character changed.
  useEffect(() => {
    if (id !== undefined) {
      sendAct('censored_character');
    }
  }, [id]);
  if (!drawing) {
    return (
      <div className="SettingsPortrait" aria-hidden="true">
        <Icon name="user" />
      </div>
    );
  }

  const parts = data.character_preferences.secondary_features;
  const chest = parts.feature_breasts;
  const hasBack = isSeen(parts.feature_butt);
  const front: string[] = [];
  if (isSeen(parts.feature_penis) || isSeen(parts.feature_testicles)) {
    front.push('tall');
  } else if (isSeen(parts.feature_vagina)) {
    front.push('flat');
  }
  if (isSeen(chest) && !chests?.pec_shapes?.includes(String(chest))) {
    front.push('chest');
  }
  if (!front.length && !hasBack) {
    front.push('flat'); // they never have a bar, so this is an example
  }
  const isTeshari = data.character_preferences.misc.species === 'teshari';
  const figure = { drawing, look, drop: isTeshari ? TESHARI_DROP : 0 };
  return (
    <div className="SettingsPortrait" aria-hidden="true">
      <Figure {...figure} dir="south" places={front} />
      {hasBack && <Figure {...figure} dir="north" places={['behind']} />}
    </div>
  );
}

type FigureProps = {
  drawing: PreviewFrames;
  look: string;
  /** How many pixels lower their bars are. */
  drop: number;
  dir: 'south' | 'north';
  /** What its bars' icon states end with. */
  places: string[];
};

/** One facing of the character with their bars on. */
function Figure({ drawing, look, drop, dir, places }: FigureProps) {
  const frames = look === MOSAIC ? [1, 2, 3, 4] : [1];
  return (
    <div className="CensorBars__figure">
      <Facing drawing={drawing} dir={dir} scale={SCALE} top={TOP} />
      <div
        className="CensorBars__tile"
        style={{
          left: `calc(50% - ${16 * SCALE}px)`,
          top: TOP + drop * SCALE,
          scale: SCALE,
          ...tintOf(look),
        }}
      >
        <div
          className={classes([
            'CensorBars__frames',
            frames.length > 1 && 'CensorBars__frames--moving',
          ])}
        >
          {frames.map((frame) => (
            <div key={frame} className="CensorBars__frame">
              {places.map((place) => (
                <i key={place} className={barClass(look, place, frame)} />
              ))}
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
