// THIS IS AN APHELION UI FILE
import { FloatingPortal } from '@floating-ui/react';
import { chunk } from 'es-toolkit';
import {
  type ComponentProps,
  useCallback,
  useEffect,
  useLayoutEffect,
  useMemo,
  useRef,
  useState,
} from 'react';
import {
  Box,
  Button,
  Floating,
  Input,
  Section,
  Stack,
} from 'tgui-core/components';
import { classes } from 'tgui-core/react';
import { createSearch } from 'tgui-core/string';

import { type TileTarget, TileTooltip } from './TileTooltip';

/** How long the pointer stays on a tile before its name shows, as with every other tooltip. */
const HOVER_DELAY = 200;
const CELL_SIZE = 48;
const CELL_GAP = 6;
const SELECTION_WIDTH = 5.4;
const SELECTION_HEIGHT = 5.2;
const COLUMNS = 4;
/** Tiles drawn together, in whole rows. The browser leaves out a block that's out of view. */
const BLOCK = 15 * COLUMNS;
/** Side of the square a zoomed icon fills inside its cell, in CSS pixels. */
const PREVIEW_SIZE = 40;

/** Part of a 32x32 sheet sprite, in sprite pixels from its top left. */
export type SpriteArea = {
  x: number;
  y: number;
  width: number;
  height: number;
};

/**
 * Where each body zone's markings sit in their 32x32 preference sprites, with a pixel to spare,
 * measured from the generated sheet. A marking reaching past its zone's area is cut off in pickers only.
 */
export const MARKING_PREVIEW_AREAS: Record<string, SpriteArea> = {
  head: { x: 6, y: 0, width: 18, height: 16 },
  chest: { x: 6, y: 9, width: 17, height: 19 },
  l_arm: { x: 13, y: 9, width: 12, height: 22 },
  r_arm: { x: 3, y: 9, width: 13, height: 17 },
  l_hand: { x: 16, y: 13, width: 10, height: 13 },
  r_hand: { x: 5, y: 13, width: 11, height: 13 },
  l_leg: { x: 10, y: 17, width: 13, height: 15 },
  r_leg: { x: 6, y: 17, width: 11, height: 15 },
};

const blockHeight = (tiles: number) =>
  Math.ceil(tiles / COLUMNS) * (CELL_SIZE + CELL_GAP) - CELL_GAP;

/** Zooms a sprite until `area` fills the preview square, over a checkerboard of two-pixel squares. */
function ZoomedSprite(props: {
  sheet: string;
  image: string | undefined;
  area: SpriteArea;
}) {
  const { sheet, image, area } = props;
  const scale = PREVIEW_SIZE / Math.max(area.width, area.height);
  const left = PREVIEW_SIZE / 2 - (area.x + area.width / 2) * scale;
  const top = PREVIEW_SIZE / 2 - (area.y + area.height / 2) * scale;
  return (
    <div
      className="ChoicedSelection__preview"
      style={{
        width: `${PREVIEW_SIZE}px`,
        height: `${PREVIEW_SIZE}px`,
        // Squares follow the sprite's pixel grid, so every pixel borders both shades.
        backgroundSize: `${4 * scale}px ${4 * scale}px`,
        backgroundPosition: `${left}px ${top}px`,
      }}
    >
      <div
        className={classes([sheet, image, 'ChoicedSelection__previewSprite'])}
        style={{ transform: `translate(${left}px, ${top}px) scale(${scale})` }}
      />
    </div>
  );
}

type ChoicedSelectionProps = {
  name: string;
  icons: Record<string, string>;
  /** The spritesheet's class. Character setup's own unless it says. */
  sheet?: string;
  options: string[];
  selected: string;
  onSelect: (value: string) => void;
  /** Zooms every icon to this part of its sprite. */
  previewArea?: SpriteArea;
};

/** The preferences icon picker, shared with editors using the same spritesheet. */
export function ChoicedSelection(props: ChoicedSelectionProps) {
  const { name, icons, options, selected, onSelect, previewArea } = props;
  const { sheet = 'preferences32x32' } = props;
  const [searchText, setSearchText] = useState('');
  const choices = useMemo(
    () => options.map((choice) => [choice, icons[choice]] as const),
    [icons, options],
  );
  const matchingChoices = useMemo(
    () =>
      searchText
        ? choices.filter(createSearch(searchText, ([choice]) => choice))
        : choices,
    [choices, searchText],
  );

  return (
    <Box
      className="ChoicedSelection"
      style={{
        height: `${CELL_SIZE * SELECTION_HEIGHT}px`,
        width: `${CELL_SIZE * SELECTION_WIDTH}px`,
      }}
    >
      <Stack fill vertical g={0}>
        <Stack.Item>
          <Section fill title={`Select ${name.toLowerCase()}`}>
            <Input
              autoFocus
              fluid
              placeholder="Search..."
              onChange={setSearchText}
            />
          </Section>
        </Stack.Item>
        <Stack.Item grow>
          <Section fill scrollable noTopPadding>
            <ChoiceGrid
              sheet={sheet}
              items={matchingChoices}
              selected={selected}
              onSelect={onSelect}
              previewArea={previewArea}
            />
          </Section>
        </Stack.Item>
      </Stack>
    </Box>
  );
}

type GridProps = Pick<
  ChoicedSelectionProps,
  'selected' | 'onSelect' | 'previewArea'
> & { sheet: string; items: (readonly [string, string | undefined])[] };

/** The tiles, with one tooltip that names whichever the pointer or the keyboard is on. */
function ChoiceGrid(props: GridProps) {
  const { sheet, items, selected, onSelect, previewArea } = props;
  const [target, setTarget] = useState<TileTarget | null>(null);
  const hover = useRef<number | undefined>(undefined);
  // The parent can give a new action with each update while the tiles stay the same.
  const choose = useRef(onSelect);
  useLayoutEffect(() => {
    choose.current = onSelect;
  }, [onSelect]);

  const point = useCallback((next: TileTarget | null, delay = 0) => {
    window.clearTimeout(hover.current);
    if (delay) {
      hover.current = window.setTimeout(() => setTarget(next), delay);
    } else {
      setTarget(next);
    }
  }, []);
  useEffect(() => () => window.clearTimeout(hover.current), []);
  // A search can take the tile away from under its name.
  useLayoutEffect(() => {
    if (target && !target.tile.isConnected) {
      setTarget(null);
    }
  }, [target, items]);

  // The tooltip moves without drawing the tiles again.
  const tiles = useMemo(
    () =>
      chunk(items, BLOCK).map((block) => (
        <div
          key={block[0][0]}
          className="ChoicedSelection__block"
          style={{ containIntrinsicHeight: blockHeight(block.length) }}
        >
          {block.map(([choice, image]) => (
            <Button
              key={choice}
              onClick={() => choose.current(choice)}
              selected={choice === selected}
              onMouseEnter={({ currentTarget }) =>
                point({ tile: currentTarget, name: choice }, HOVER_DELAY)
              }
              onMouseLeave={() => point(null)}
              aria-label={choice}
              style={{
                height: `${CELL_SIZE}px`,
                width: `${CELL_SIZE}px`,
              }}
            >
              {previewArea ? (
                <ZoomedSprite sheet={sheet} image={image} area={previewArea} />
              ) : (
                <Box
                  className={classes([sheet, image, 'centered-image'])}
                  style={{
                    transform: 'translateX(-50%) translateY(-50%) scale(0.8)',
                  }}
                />
              )}
            </Button>
          ))}
        </div>
      )),
    [sheet, items, selected, previewArea, point],
  );

  return (
    <div
      onFocus={({ target: tile }) =>
        point({ tile, name: tile.getAttribute('aria-label') ?? '' })
      }
      onBlur={() => point(null)}
    >
      {tiles}
      <FloatingPortal id="tgui-root">
        <TileTooltip target={target} placement="right" />
      </FloatingPortal>
    </div>
  );
}

/** Text-only control opening the shared, locally filtered cached-icon picker. */
export function ChoicedSelectionDropdown(
  props: ChoicedSelectionProps & {
    disabled?: boolean;
    placement?: ComponentProps<typeof Floating>['placement'];
  },
) {
  const { disabled, placement = 'left-start', ...selection } = props;
  return (
    <Floating
      stopChildPropagation
      placement={placement}
      disabled={disabled}
      content={<ChoicedSelection {...selection} />}
    >
      <Button
        fluid
        disabled={disabled}
        icon="chevron-down"
        iconPosition="right"
        aria-label={`Select ${props.name}`}
      >
        {props.selected}
      </Button>
    </Floating>
  );
}
