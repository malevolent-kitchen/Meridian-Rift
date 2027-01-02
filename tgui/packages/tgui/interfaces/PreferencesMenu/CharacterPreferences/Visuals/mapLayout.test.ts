// THIS IS AN APHELION UI FILE
import { expect, it } from 'bun:test';

import { roomPoint } from '../CharacterPreview/anatomyFit';
import type { PreviewView } from '../CharacterPreview/drawing';
import type { PartMap } from '../CharacterPreview/parts';
import type { Part } from './anatomy';
import { ANCHORS, LAYERS } from './anchors';
import { layLabels, pinOnPart, type Spot } from './mapLayout';

const view = {
  dir: 'south',
  scale: 11,
  x: 150,
  y: 20,
  shown: { preview: { x: 0, y: 0, height: 32, width: 32 } },
} as unknown as PreviewView;

for (const layer of LAYERS) {
  it(`keeps every ${layer} label apart`, () => {
    const parts = ANCHORS[layer].map(
      (anchor): Part => ({
        ...anchor,
        id: anchor.fields[0],
        extra: false,
        removable: false,
      }),
    );
    const labels = layLabels(parts, view, false);
    expect(labels).toHaveLength(parts.length);
    for (const left of [true, false]) {
      const heights = labels
        .filter((label) => label.left === left)
        .map(({ y }) => y);
      for (const [index, y] of heights.slice(1).entries()) {
        expect(y - heights[index]).toBeGreaterThanOrEqual(42);
      }
    }
  });
}

it('points at the part, whichever side it is on', () => {
  const index = new Uint8Array(32 * 32);
  index[20 * 32 + 2] = 1;
  index[20 * 32 + 4] = 1;
  index[20 * 32 + 25] = 2;
  const parts = {
    frames: view.shown.preview,
    map: { width: 32, height: 32, zones: ['feature_tail', 'body'], index },
  } as unknown as PartMap;
  const isTail = (place: string) => place === 'feature_tail';
  const [x, y] = roomPoint(view, parts.frames, 4.5, 20.5);

  expect(pinOnPart([x + 200, y], view, parts, isTail)).toEqual([x, y]);
  const near: Spot = [x + 3, y - 3];
  expect(pinOnPart(near, view, parts, isTail)).toBe(near);
  // A chassis is the body itself, so the map doesn't have it.
  expect(pinOnPart(near, view, parts, () => false)).toBe(near);
  // Behind the body from here.
  index.fill(0, 0, 21 * 32);
  expect(pinOnPart(near, view, parts, isTail)).toBeUndefined();
});
