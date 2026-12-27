import { sendAct as act } from 'tgui/events/act';
import { parseHexColorString } from '../../colorSpaces';
import {
  bresenhamLine,
  constrainToIconGrid,
  copyLayer,
  getDataPixel,
  isPainted, // @mod ADDITION
  isWithinDrawBounds, // @mod ADDITION
} from '../../helpers';
import { strokeLayer, strokePixels } from '../../strokeMask'; // @mod ADDITION
import { Tool } from '../Tool';
import type { LayerTransaction } from '../Transaction';
import type {
  Dir,
  SpriteData,
  SpriteEditorToolCancelContext,
  SpriteEditorToolContext,
  StringLayer,
} from '../types';

class EraserTransaction implements LayerTransaction {
  name = 'Eraser';
  layer: number;
  dir: Dir;
  points: Map<string, [number, number]> = new Map();
  sprite?: SpriteData; // @mod ADDITION

  constructor(dir: Dir, layer: number) {
    this.dir = dir;
    this.layer = layer;
  }

  addPoint(x: number, y: number, color: string) {
    const hashKey = `${x},${y}`;
    if (this.points.has(hashKey)) return;
    if (parseHexColorString(color).a === 0) return;
    this.points.set(`${x},${y}`, [x, y]);
  }

  getPreviewLayer(layer: StringLayer) {
    const outLayer = copyLayer(layer);
    this.points.values().forEach(([x, y]) => {
      outLayer[y][x] = '#00000000';
    });
    return outLayer;
  }

  commit() {
    act('spriteEditorCommand', {
      command: 'transaction',
      transaction: {
        type: 'eraser',
        name: 'Eraser',
        ...strokeLayer(this.sprite, this.layer), // @mod WAS: layer: this.layer + 1,
        dir: `${this.dir}`,
        ...strokePixels(this.points, this.sprite), // @mod WAS: points: this.points.values().toArray(),
      },
    });
  }
}

export class Eraser extends Tool {
  icon = 'eraser';
  name = 'Eraser';
  currentTransaction: EraserTransaction | null;
  lastPoint: [number, number] | null = null;

  onMouseDown(
    context: SpriteEditorToolContext,
    data: SpriteData,
    x: number,
    y: number,
    isRightClick: boolean,
  ) {
    const { selectedDir, selectedLayer, setPreviewLayer, setPreviewData } =
      context;
    const { width, height, layers } = data;
    const [px, py, inBounds] = constrainToIconGrid(x, y, width, height);
    if (isRightClick) return;
    this.currentTransaction = new EraserTransaction(selectedDir, selectedLayer);
    this.currentTransaction.sprite = data; // @mod ADDITION
    // if (inBounds) { // @mod REMOVAL
    // @mod ADDITION START
    // Paint left outside changed bounds can still be erased.
    if (
      inBounds &&
      (isWithinDrawBounds(px, py, context.drawBounds, context.drawMask) ||
        isPainted(getDataPixel(data, selectedLayer, selectedDir, px, py)))
    ) {
      // @mod ADDITION END
      this.currentTransaction.addPoint(
        px,
        py,
        getDataPixel(data, selectedLayer, selectedDir, px, py),
      );
      if (this.currentTransaction.points.size) context.onDraw?.(px, py, true); // @mod ADDITION
    }
    this.lastPoint = [px, py];
    setPreviewLayer(selectedLayer);
    setPreviewData(
      this.currentTransaction.getPreviewLayer(
        layers[selectedLayer].data[selectedDir]!,
      ),
    );
    return true;
  }

  onMouseMove(
    context: SpriteEditorToolContext,
    data: SpriteData,
    x: number,
    y: number,
  ) {
    const { currentTransaction, lastPoint } = this;
    if (!currentTransaction) return;
    const { selectedDir, selectedLayer, setPreviewData } = context;
    const { width, height, layers } = data;
    const { dir, layer } = currentTransaction;
    const [px, py] = constrainToIconGrid(x, y, width, height);
    const [opx, opy] = lastPoint!;
    // @mod ADDITION START
    if (px === opx && py === opy) return;
    const previousSize = currentTransaction.points.size;
    // @mod ADDITION END
    bresenhamLine(opx, opy, px, py, (x, y) => {
      /* // @mod REMOVAL START
      if (x < 0 || x >= width || y < 0 || y >= height) {
        return;
      }
      */ // @mod REMOVAL END
      // @mod ADDITION START
      if (
        x < 0 ||
        x >= width ||
        y < 0 ||
        y >= height ||
        (!isWithinDrawBounds(x, y, context.drawBounds, context.drawMask) &&
          !isPainted(getDataPixel(data, selectedLayer, selectedDir, x, y)))
      ) {
        return;
      }
      // @mod ADDITION END
      const previousPointCount = currentTransaction.points.size; // @mod ADDITION
      currentTransaction.addPoint(
        x,
        y,
        getDataPixel(data, selectedLayer, selectedDir, x, y),
      );
      // @mod ADDITION START
      if (currentTransaction.points.size > previousPointCount)
        context.onDraw?.(x, y, true);
      // @mod ADDITION END
    });
    this.lastPoint = [px, py];
    if (currentTransaction.points.size === previousSize) return; // @mod ADDITION
    setPreviewData(
      currentTransaction.getPreviewLayer(layers[layer].data[dir]!),
    );
  }

  onMouseUp(
    context: SpriteEditorToolContext,
    data: SpriteData,
    x: number,
    y: number,
  ) {
    if (!this.currentTransaction) return;
    this.onMouseMove(context, data, x, y); // @mod ADDITION
    if (this.currentTransaction.points.size !== 0) {
      this.currentTransaction.commit();
      // @mod ADDITION START
    } else {
      this.cancel(context);
      // @mod ADDITION END
    }
    // this.currentTransaction.commit(); // @mod REMOVAL
    this.currentTransaction = null;
    this.lastPoint = null; // @mod ADDITION
  }

  cancel(context: SpriteEditorToolCancelContext) {
    this.currentTransaction = null;
    const { setPreviewLayer, setPreviewData } = context;
    setPreviewLayer(undefined);
    setPreviewData(undefined);
    this.lastPoint = null;
  }
}
