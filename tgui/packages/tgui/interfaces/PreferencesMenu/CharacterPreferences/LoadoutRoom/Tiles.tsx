// THIS IS AN APHELION UI FILE
import { chunk } from 'es-toolkit';
import { type CSSProperties, Fragment, memo, useMemo } from 'react';
import { Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import { wholePixels } from '../CharacterPreview/drawing';
import type { typePath } from '../loadout/base';
import {
  type Chosen,
  type Group,
  type ShelfItem,
  type TileItem,
  wornClass,
} from './catalogue';
import { ItemPicture } from './ItemPicture';
import { difference } from './variants';

const COLUMNS = 6;
/** A row's height with the gap under it, as the stylesheet has it. */
const ROW = 117;
/** Intrinsic size excludes the block's bottom padding, even with border-box. */
const BLOCK_PADDING = 4;
/** Tiles drawn together. The browser leaves out a block that's out of view. */
const BLOCK = 4 * COLUMNS;

/** How far the worn view zooms in for a category, and the body's pixel in the middle of its tiles. */
const CLOSE_UPS: Record<string, [number, number, number]> = {
  Head: [5, 15.5, 7],
  Glasses: [5, 15.5, 8],
  Face: [5, 15.5, 8.6],
  Ears: [5, 15.5, 7.6],
  Neck: [5, 15.5, 11.5],
  Accessory: [5, 15.5, 14],
  Belt: [4, 15.5, 18],
  Hands: [4, 15.5, 17],
  Shoes: [5, 15.5, 24.5],
};
const WHOLE_BODY: [number, number, number] = [3, 15.5, 16];

/** The middle of a tile's picture, and of a smaller one in a tray. */
const MIDDLE = [49, 43];
const TRAY_MIDDLE = [41, 33];

/** Places the worn view in the screen's pixels. */
function closeUp(category: string, middle: number[], zoomOut = 0) {
  const [closest, x, y] = CLOSE_UPS[category] ?? WHOLE_BODY;
  const { count: zoom, pixel } = wholePixels(closest - zoomOut);
  const left = Math.round(middle[0] / pixel - x * zoom);
  const top = Math.round(middle[1] / pixel - y * zoom);
  return {
    '--screen-pixel': pixel,
    '--close-up': `translate(${left}px, ${top}px) scale(${zoom})`,
  } as CSSProperties;
}

type GroupProps = {
  group: Group;
  headed: boolean;
  /** The open stack. */
  stack?: TileItem;
  bodyClass?: string;
  chosen: Chosen;
};

export const TileGroup = memo(function TileGroup(props: GroupProps) {
  const { group, headed, stack, bodyClass, chosen } = props;
  const blocks = useMemo(() => chunk(group.items, BLOCK), [group]);
  return (
    <div className="LoadoutRoom__group">
      {headed && <h3>{group.title}</h3>}
      {blocks.map((items) => (
        <TileBlock
          key={items[0].path}
          items={items}
          stack={items.find((item) => item === stack)}
          category={group.category}
          bodyClass={bodyClass}
          chosen={items
            .flatMap((item) => item.variants ?? item)
            .filter((item) => item.path in chosen)
            .map((item) => item.path)
            .join()}
        />
      ))}
    </div>
  );
});

type BlockProps = {
  items: TileItem[];
  /** The open stack, if it's one of these. */
  stack?: TileItem;
  category: string;
  bodyClass?: string;
  /** The chosen ones' paths in one string, which stays equal from message to message. */
  chosen: string;
};

const TileBlock = memo(function TileBlock(props: BlockProps) {
  const { items, stack, category, bodyClass, chosen } = props;
  const paths: typePath[] = chosen.split(',');
  const isChosen = ({ path }: ShelfItem) => paths.includes(path);
  return (
    <div
      className="LoadoutRoom__block"
      style={{
        // Out of view, a block only has the height of its tiles.
        contentVisibility: stack && 'visible',
        containIntrinsicHeight:
          Math.ceil(items.length / COLUMNS) * ROW - BLOCK_PADDING,
        ...closeUp(category, MIDDLE),
      }}
    >
      {items.map((item) => {
        const { variants } = item;
        if (!variants) {
          return (
            <Tile
              key={item.path}
              item={item}
              bodyClass={bodyClass}
              chosen={isChosen(item)}
            />
          );
        }
        const picks = variants.filter(isChosen);
        const open = item === stack;
        return (
          <Fragment key={item.path}>
            <Tile
              item={picks[0] ?? item}
              label={picks.length > 1 ? item.name : undefined}
              open={open}
              bodyClass={bodyClass}
              chosen={!!picks.length}
            />
            {open && (
              <div
                className="LoadoutRoom__tray"
                role="group"
                aria-label={item.name}
                style={closeUp(category, TRAY_MIDDLE, 1)}
              >
                {variants.map((variant) => (
                  <Tile
                    key={variant.path}
                    item={variant}
                    label={difference(variant, item.name)}
                    bodyClass={bodyClass}
                    chosen={isChosen(variant)}
                  />
                ))}
              </div>
            )}
          </Fragment>
        );
      })}
    </div>
  );
});

type TileProps = {
  item: ShelfItem;
  label?: string;
  /** Whether the stack it stands for is open. */
  open?: boolean;
  bodyClass?: string;
  chosen: boolean;
};

const Tile = memo(function Tile(props: TileProps) {
  const { item, label = item.name, open, bodyClass, chosen } = props;
  return (
    <button
      type="button"
      className={classes([
        'LoadoutRoom__tile',
        open !== undefined && 'LoadoutRoom__stack',
      ])}
      value={item.path}
      title={item.name}
      aria-pressed={chosen}
      aria-expanded={open}
    >
      <span className="LoadoutRoom__tilePicture">
        {bodyClass && item.worn ? (
          <span className="LoadoutRoom__figure">
            <span className={bodyClass} />
            <span className={wornClass(item)} />
          </span>
        ) : (
          <ItemPicture item={item} />
        )}
      </span>
      <span className="LoadoutRoom__tileName">
        <span>{label}</span>
      </span>
      {item.information && (
        <span className="LoadoutRoom__marks">
          {item.information.map(({ icon, tooltip }) => (
            <span key={icon} title={tooltip}>
              <Icon name={icon} />
            </span>
          ))}
        </span>
      )}
    </button>
  );
});
