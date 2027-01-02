// THIS IS AN APHELION UI FILE
import { partition } from 'es-toolkit';
import { clamp } from 'tgui-core/math';

import {
  ANATOMY_BOX,
  anatomyPoint,
  roomPoint,
} from '../CharacterPreview/anatomyFit';
import type { PreviewView } from '../CharacterPreview/drawing';
import type { PartMap } from '../CharacterPreview/parts';
import type { Part } from './anatomy';
import { type Place, ZONES } from './anchors';

/** A point of the stage, in pixels from its top left. */
export type Spot = [number, number];

export type Label = {
  part: Part;
  left: boolean;
  /** The middle of the label. */
  y: number;
  /** There's no room for a style name on two lines: those labels are 58px tall. */
  tight: boolean;
  /** Where the part is on the character. */
  pin: Spot;
};

/** The labels of either side: the middles of the highest and the lowest, and the widest step between two. */
const COLUMN = { top: 168, bottom: 466, step: 104 };
/** Where a guide leaves its label. */
const GUIDE = { left: 228, right: 672 };
/** Parts that fit beside the character, each on its own side. */
const ROOMY = 7;

/** Whether a point is in the character's window, so not zoomed out of it. */
export function inView([x, y]: Spot) {
  const { left, top, width, height } = ANATOMY_BOX;
  return x >= left && x <= left + width && y >= top && y <= top + height;
}

/** Where a place on the character is, whichever way it's facing. */
function spotOf(view: PreviewView | undefined, place: Place): Spot {
  if (!view) {
    return [450, 310];
  }
  const { dir } = view;
  const [x, y] = dir === 'east' || dir === 'west' ? place.profile : place.front;
  return anatomyPoint(view, dir === 'west' || dir === 'north' ? 32 - x : x, y);
}

/** Spreads a side's labels around the middle of their pins. */
function spread(side: Label[]) {
  const steps = side.length - 1;
  const step = Math.min(
    COLUMN.step,
    (COLUMN.bottom - COLUMN.top) / Math.max(1, steps),
  );
  const middle = side.reduce((sum, { pin }) => sum + pin[1], 0) / side.length;
  const top = clamp(
    middle - (step * steps) / 2,
    COLUMN.top,
    COLUMN.bottom - step * steps,
  );
  for (const [index, label] of side.entries()) {
    label.y = Math.round(top + step * index);
    label.tight = step < 58;
  }
}

/**
 * Lays the parts' labels out on both sides of the character, in the order of
 * their pins. With many of them, or ones to add, the sides share them evenly.
 */
export function layLabels(
  parts: Part[],
  view: PreviewView | undefined,
  adding: boolean,
) {
  const labels = parts.map(
    (part): Label => ({
      part,
      left: part.side === 'left',
      y: 0,
      tight: false,
      pin: spotOf(view, part),
    }),
  );
  if (adding || parts.length > ROOMY) {
    labels.sort((a, b) => a.pin[0] - b.pin[0]);
    for (const [index, label] of labels.entries()) {
      label.left = index < labels.length / 2;
    }
  }
  labels.sort((a, b) => a.pin[1] - b.pin[1]);
  for (const side of partition(labels, ({ left }) => left)) {
    spread(side);
  }
  return labels;
}

/** The + points for parts that can be added, by the zones they go to. */
export function laySites(parts: Part[], view: PreviewView | undefined) {
  const sites = new Map<string, Spot>();
  for (const { zone } of parts) {
    const spot = zone && !sites.has(zone) && spotOf(view, ZONES[zone]);
    if (spot && inView(spot)) {
      sites.set(zone, spot);
    }
  }
  return sites;
}

/**
 * A pin moved to the nearest pixel of its part, as a tail can be on either
 * side. It stays where it's on one already, or where the map doesn't have the
 * part: a chassis is the body itself. A part this facing hides has none.
 */
export function pinOnPart(
  pin: Spot,
  view: PreviewView,
  { frames, map }: PartMap,
  isPart: (place: string) => boolean,
): Spot | undefined {
  const { width, index } = map;
  // In the index, a pixel of no part is 0.
  const wanted = [false, ...map.zones.map(isPart)];
  if (!wanted.includes(true)) {
    return pin;
  }
  let nearest: Spot | undefined;
  let least = Infinity;
  for (let at = 0; at < index.length; at++) {
    if (wanted[index[at]]) {
      const row = Math.floor(at / width);
      const spot = roomPoint(view, frames, (at % width) + 0.5, row + 0.5);
      const distance = Math.hypot(spot[0] - pin[0], spot[1] - pin[1]);
      if (distance < least) {
        least = distance;
        nearest = spot;
      }
    }
  }
  return least > view.scale / 2 ? nearest : pin;
}

/** The line from a label to a pin. */
export function guide({ left, y }: Label, [x, pinY]: Spot) {
  const sign = left ? 1 : -1;
  const start = left ? GUIDE.left : GUIDE.right;
  const end = x - sign * 11;
  const bend = clamp(Math.abs(end - start) / 3, 16, 55);
  return `M${start} ${y}H${Math.round(start + sign * bend)}L${end - sign * 28} ${pinY}H${end}`;
}
