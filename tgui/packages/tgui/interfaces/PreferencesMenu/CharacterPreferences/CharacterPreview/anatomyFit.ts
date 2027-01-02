// THIS IS AN APHELION UI FILE
import type { CharacterPreviewDrawing, PreviewFrames } from '../../types';
import {
  type DrawnBounds,
  type PreviewView,
  previewExtent,
  previewFramePoint,
  previewMovedY,
  TILE,
  zoomedScale,
} from './drawing';

/** The figure's window in the room, as wide as the back wall. */
export const ANATOMY_BOX = { left: 274, top: 65, width: 352, height: 439 };

const CENTRE = 217;
const FLOOR = 422;

/** Species shorter than their tile, by how many rows lower the top of one is. */
const SHORT: Record<string, number> = { teshari: 6 };

/** A row of the character's tile in the drawing. A short species has its feet on the same one. */
function tileRow(preview: CharacterPreviewDrawing, row: number) {
  const lower = (SHORT[preview.species ?? ''] ?? 0) * (1 - row / TILE);
  return previewMovedY(
    preview,
    preview.height - preview.y - TILE + row + lower,
  );
}

/** Last row of the face, including the height adjustment, exclusive. */
export const portraitEnd = (preview: CharacterPreviewDrawing) =>
  Math.floor(tileRow(preview, 11)) + 1;

/** A point of a facing's frame in room pixels. */
export function roomPoint(
  view: PreviewView,
  frames: PreviewFrames,
  x: number,
  y: number,
): [number, number] {
  const { scale, x: left, y: top } = view;
  const [px, py] = previewFramePoint(frames, scale, left, top, x, y);
  return [Math.round(ANATOMY_BOX.left + px), Math.round(ANATOMY_BOX.top + py)];
}

/** A box round some of a facing's frame, in the window's own pixels and never past its edges. */
export function boxAround(
  { scale, x, y }: PreviewView,
  frames: PreviewFrames,
  [left, top, right, bottom]: Readonly<DrawnBounds>,
) {
  const [x0, y0] = previewFramePoint(frames, scale, x, y, left, top);
  const [x1, y1] = previewFramePoint(frames, scale, x, y, right, bottom);
  const box = {
    left: Math.round(Math.max(4, x0 - 6)),
    top: Math.round(Math.max(4, y0 - 6)),
  };
  return {
    ...box,
    width: Math.round(Math.min(ANATOMY_BOX.width - 4, x1 + 6)) - box.left,
    height: Math.round(Math.min(ANATOMY_BOX.height - 4, y1 + 6)) - box.top,
  };
}

/** A point of the character's 32px tile in room pixels, for a pin or trace. */
export function anatomyPoint(view: PreviewView, x: number, y: number) {
  const { preview } = view.shown;
  return roomPoint(view, preview, preview.x + x, tileRow(preview, y));
}

/**
 * Centre this facing's visible pixels, so a tail to one side uses the whole
 * chamber. A portrait fits only the face and keeps the eyes at the same
 * height. The body stands on the chamber floor below the wardrobe keys.
 */
export function anatomyFit(
  preview: CharacterPreviewDrawing,
  bounds: DrawnBounds | undefined,
  head: boolean,
  zoom: number,
) {
  const { left, right, top, bottom } = previewExtent(preview, bounds);
  const [, eyes] = previewFramePoint(
    preview,
    1,
    0,
    0,
    preview.x + TILE / 2,
    tileRow(preview, 6),
  );
  const feet = Math.min(0, bottom);
  const rise = head ? top + eyes : top - feet;
  const fitScale = Math.max(
    1,
    Math.floor(
      Math.min(
        head ? 22 : 11,
        ANATOMY_BOX.width / (right - left),
        ((head ? CENTRE : FLOOR) - 50) / Math.max(1, rise),
      ),
    ),
  );
  const scale = zoomedScale(fitScale, zoom);
  const focus = head ? -eyes : (FLOOR - CENTRE) / fitScale + feet;
  return {
    fitScale,
    scale,
    x: Math.round((ANATOMY_BOX.width - (left + right) * scale) / 2),
    y: Math.round(CENTRE + focus * scale),
  };
}

/** Every direction has its own 63px slot above the indicator. */
export function directionFit(
  preview: CharacterPreviewDrawing,
  bounds: DrawnBounds | undefined,
) {
  const { left, right, top, bottom } = previewExtent(preview, bounds);
  const scale = Math.min(2, 61 / (right - left), 72 / (top - bottom));
  return {
    scale,
    x: Math.round((63 - (left + right) * scale) / 2),
    y: Math.round(76 + Math.min(0, bottom) * scale),
  };
}
