// THIS IS AN APHELION UI FILE
import { uniqBy } from 'es-toolkit';
import { useEffect, useMemo } from 'react';
import { sendAct } from 'tgui/events/act';

import { useServerPrefs } from '../../useServerPrefs';
import { wholePixels } from '../CharacterPreview/drawing';
import {
  isBlankSprite,
  knownSpriteCell,
  primeSpriteCells,
  spriteCell,
  useSprites,
} from '../MarkingsRoom/sprites';
import { type Anatomy, type Catalog, catalogFor } from './anatomy';
import { bodyColours, styleColours } from './colours';

/** What a picture can take up of its tile, in a line of three and in one of two. */
const ROOM = 68;
const WIDE_ROOM = 104;
/** For a character that sends no colours. */
const PLAIN = '#CCCCCC';

type Picture = {
  /** The classes of its sprite. */
  sprite: string;
  /** Whether it takes the part's colours. */
  tinted: boolean;
};

export type Pictures = {
  /** Too wide to go three to a line, as a taur's are. */
  wide: boolean;
  /** How many times its size a picture is shown at. */
  zoom: number;
  /** The body behind each, if they show on one. */
  body?: string;
  /** A style's own picture. Undefined if it has no art, and no body to show bare. */
  find: (style: string) => Picture | undefined;
};

function usePictureSheets(
  lists: { id: string; sheetClass: string }[],
  usage: 'canvas' | 'css',
) {
  const sprites = useSprites(
    lists.map(({ sheetClass }) => sheetClass),
    usage,
  );
  const missing = lists.find(
    ({ sheetClass }) => !knownSpriteCell(sheetClass),
  )?.id;

  useEffect(() => {
    if (missing) {
      sendAct('style_pictures', { preference: missing });
    }
  }, [missing]);

  return sprites;
}

/** Returns undefined if the list has only names and no pictures. */
export function useStylePictures(
  id: string,
  { choices, icons, pictures }: Catalog,
): Pictures | undefined {
  const sheetClass = pictures && pictures.sheet + pictures.size;
  // Only tiles without a body need the canvas blank-cell check below.
  const [sheet] = usePictureSheets(
    sheetClass ? [{ id, sheetClass }] : [],
    pictures?.body ? 'css' : 'canvas',
  );

  return useMemo(() => {
    if (!pictures) {
      return (
        icons && {
          wide: false,
          zoom: 2,
          find: (style) => ({
            sprite: `preferences32x32 ${icons[style]}`,
            tinted: false,
          }),
        }
      );
    }
    const classOf = (name: string | number) => `${sheetClass} ${id}-${name}`;
    const numbers = new Map(choices.map((style, index) => [style, index + 1]));
    const untinted = new Set(pictures.untinted);
    const alone = pictures.body ? undefined : sheet;
    if (alone) {
      primeSpriteCells(choices.map((_, index) => classOf(index + 1)));
    }
    const width = Number.parseInt(pictures.size, 10);
    const wide = width > 32;
    const { count, pixel } = wholePixels((wide ? WIDE_ROOM : ROOM) / width);
    return {
      wide,
      zoom: count * pixel,
      body: pictures.body ? classOf('body') : undefined,
      find: (style) => {
        const number = numbers.get(style) ?? 0;
        const sprite = classOf(number);
        const cell = alone && spriteCell(sprite);
        return cell && isBlankSprite({ ...alone, cell })
          ? undefined
          : { sprite, tinted: !untinted.has(number) };
      },
    };
  }, [icons, pictures, id, sheet?.source]);
}

export function PreloadPictures({ model }: { model: Anatomy }) {
  const server = useServerPrefs();
  const lists = [...model.editable, ...model.styles].flatMap((id) => {
    const pictures = catalogFor(server, id)?.pictures;
    return pictures ? [{ id, sheetClass: pictures.sheet + pictures.size }] : [];
  });
  usePictureSheets(
    uniqBy(lists, ({ sheetClass }) => sheetClass),
    'css',
  );
  return null;
}

/** The numbers a filter needs to turn red, green and blue into three colours. */
export function tintMatrix(colours: string[]) {
  const [first = PLAIN] = colours;
  const three = [0, 1, 2].map((index) =>
    Number.parseInt((colours[index] ?? first).slice(1), 16),
  );
  const rows = [16, 8, 0].map((shift) =>
    three.map((hex) => ((hex >> shift) & 255) / 255).concat(0, 0),
  );
  return [...rows, [0, 0, 0, 1, 0]].flat().join(' ');
}

type TintsProps = {
  model: Anatomy;
  id: string;
};

/** The filters that give a list's pictures the character's colours. The stylesheet puts them on by their names. */
export function StyleTints(props: TintsProps) {
  const { model, id } = props;
  const server = useServerPrefs();
  const tints = {
    'style-body': bodyColours(server, model.values),
    'style-part': styleColours(server, model, id),
  };
  return (
    <svg width="0" height="0" aria-hidden="true">
      {Object.entries(tints).map(([name, colours]) => (
        <filter key={name} id={name} colorInterpolationFilters="sRGB">
          <feColorMatrix values={tintMatrix(colours)} />
        </filter>
      ))}
    </svg>
  );
}

type Props = {
  pictures: Pictures;
  /** The picture of each tile, in their order. */
  found: (Picture | undefined)[];
};

/**
 * The pictures of some tiles, laid over them. Those that take the same
 * colours are in one layer with one filter: with a filter for each, the list
 * took twice as long to scroll.
 */
export function StylePictures({ pictures, found }: Props) {
  const { zoom, body } = pictures;
  const layers = {
    'is-body': found.map((picture) => picture && body),
    'is-tinted': found.map((picture) => picture?.tinted && picture.sprite),
    'is-own': found.map((picture) => !picture?.tinted && picture?.sprite),
  };
  return Object.entries(layers).map(
    ([layer, sprites]) =>
      sprites.some(Boolean) && (
        <div
          key={layer}
          className={`Visuals__pictures ${layer}`}
          aria-hidden="true"
        >
          {sprites.map((sprite, index) => (
            <i key={index} className={sprite || undefined} style={{ zoom }} />
          ))}
        </div>
      ),
  );
}
