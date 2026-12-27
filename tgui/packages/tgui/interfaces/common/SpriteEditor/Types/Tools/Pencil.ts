import { sendAct as act } from 'tgui/events/act';
import { colorToHexString } from '../../colorSpaces';
// import { bresenhamLine, constrainToIconGrid, copyLayer } from '../../helpers'; // @mod REMOVE
// @mod ADD START
import {
  bresenhamLine,
  constrainToIconGrid,
  copyLayer,
  isWithinDrawBounds,
} from '../../helpers';
import { strokeLayer, strokePixels } from '../../strokeMask';
// @mod ADD END
import { Tool } from '../Tool';
import type { LayerTransaction } from '../Transaction';
import type {
  Dir,
  SpriteData,
  SpriteEditorToolCancelContext,
  SpriteEditorToolContext,
  StringLayer,
} from '../types';

class PencilTransaction implements LayerTransaction {
  color: string;
  layer: number;
  dir: Dir;
  points: Map<string, [number, number]> = new Map();
  sprite?: SpriteData; // @mod ADD

  constructor(dir: Dir, layer: number, color: string) {
    this.dir = dir;
    this.layer = layer;
    this.color = color;
  }

  addPoint(x: number, y: number) {
    const hashKey = `${x},${y}`;
    if (this.points.has(hashKey)) return;
    this.points.set(`${x},${y}`, [x, y]);
  }

  getPreviewLayer(layer: StringLayer) {
    const outLayer = copyLayer(layer);
    this.points.values().forEach(([x, y]) => {
      outLayer[y][x] = this.color;
    });
    return outLayer;
  }

  commit() {
    act('spriteEditorCommand', {
      command: 'transaction',
      transaction: {
        type: 'pencil',
        name: 'Pencil',
        ...strokeLayer(this.sprite, this.layer), // @mod WAS: layer: this.layer + 1,
        dir: `${this.dir}`,
        color: this.color,
        ...strokePixels(this.points, this.sprite), // @mod WAS: points: this.points.values().toArray(),
      },
    });
  }
}

export class Pencil extends Tool {
  icon = 'pencil';
  name = 'Pencil';
  currentTransaction: PencilTransaction | null;
  lastPoint: [number, number] | null = null;

  onMouseDown(
    context: SpriteEditorToolContext,
    data: SpriteData,
    x: number,
    y: number,
    isRightClick: boolean,
  ) {
    const {
      selectedDir,
      selectedLayer,
      currentColor,
      setPreviewLayer,
      setPreviewData,
    } = context;
    const { width, height, layers } = data;
    const [px, py, inBounds] = constrainToIconGrid(x, y, width, height);
    if (isRightClick) return;
    this.currentTransaction = new PencilTransaction(
      selectedDir,
      selectedLayer,
      colorToHexString(currentColor),
    );
    this.currentTransaction.sprite = data; // @mod ADD
    // if (inBounds) { // @mod REMOVE
    // @mod ADD START
    if (
      inBounds &&
      isWithinDrawBounds(px, py, context.drawBounds, context.drawMask)
    ) {
      // @mod ADD END
      this.currentTransaction.addPoint(px, py);
      context.onDraw?.(px, py); // @mod ADD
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
    const { setPreviewData } = context;
    const { width, height, layers } = data;
    const { dir, layer } = currentTransaction;
    const [px, py] = constrainToIconGrid(x, y, width, height);
    const [opx, opy] = lastPoint!;
    // @mod ADD START
    if (px === opx && py === opy) return;
    const previousSize = currentTransaction.points.size;
    // @mod ADD END
    bresenhamLine(opx, opy, px, py, (x, y) => {
      /* // @mod REMOVE START
      if (x < 0 || x >= width || y < 0 || y >= height) {
        return;
      }
      */ // @mod REMOVE END
      // @mod ADD START
      if (
        x < 0 ||
        x >= width ||
        y < 0 ||
        y >= height ||
        !isWithinDrawBounds(x, y, context.drawBounds, context.drawMask)
      ) {
        return;
      }
      // @mod ADD END
      const previousPointCount = currentTransaction.points.size; // @mod ADD
      currentTransaction.addPoint(x, y);
      // @mod ADD START
      if (currentTransaction.points.size > previousPointCount)
        context.onDraw?.(x, y);
      // @mod ADD END
    });
    this.lastPoint = [px, py];
    if (currentTransaction.points.size === previousSize) return; // @mod ADD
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
    this.onMouseMove(context, data, x, y); // @mod ADD
    if (this.currentTransaction.points.size !== 0) {
      this.currentTransaction.commit();
      // @mod ADD START
    } else {
      this.cancel(context);
      // @mod ADD END
    }
    this.currentTransaction = null;
    this.lastPoint = null;
  }

  cancel(context: SpriteEditorToolCancelContext) {
    this.currentTransaction = null;
    const { setPreviewLayer, setPreviewData } = context;
    setPreviewLayer(undefined);
    setPreviewData(undefined);
    this.lastPoint = null;
  }
}
