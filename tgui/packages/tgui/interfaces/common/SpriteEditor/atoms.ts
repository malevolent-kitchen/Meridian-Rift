import { atom } from 'jotai';
import { sendAct as act } from 'tgui/events/act';
import { colorToHexString } from './colorSpaces';
import type { Tool } from './Types/Tool';
import { Bucket } from './Types/Tools/Bucket';
import { Eraser } from './Types/Tools/Eraser';
import { Eyedropper } from './Types/Tools/Eyedropper';
import { Pencil } from './Types/Tools/Pencil';
import { Select } from './Types/Tools/Select'; // @mod ADDITION
import {
  Dir,
  type EditorColor,
  type SelectionBounds, // @mod ADDITION
  type SelectionMask, // @mod ADDITION
  type SpriteEditorToolCancelContext,
  type StringLayer,
} from './Types/types';

export const colorsAtom = atom<EditorColor[]>([]);
export const currentColorInternalAtom = atom<EditorColor>({
  r: 255,
  g: 255,
  b: 255,
});
export const onSelectServerColorAtom = atom<string | undefined>(undefined);
export const currentColorAtom = atom<EditorColor, [EditorColor], void>(
  (get) => get(currentColorInternalAtom),
  (get, set, color) => {
    if (!color) {
      return;
    }
    const onSetServerColor = get(onSelectServerColorAtom);
    if (onSetServerColor) {
      act(onSetServerColor, { color: colorToHexString(color) });
    }
    set(currentColorInternalAtom, color);
  },
);

export const tools: Tool[] = [
  new Pencil(),
  new Eraser(),
  new Eyedropper(),
  new Bucket(),
  new Select(), // @mod ADDITION
];

const currentToolInternalAtom = atom(tools[0]);
export const currentToolAtom = atom<
  Tool,
  [Tool, SpriteEditorToolCancelContext],
  void
>(
  (get) => get(currentToolInternalAtom),
  (get, set, tool, context) => {
    if (!tool) {
      return;
    }
    const oldTool = get(currentToolInternalAtom);
    if (oldTool !== tool) {
      /* // @mod REMOVAL START
      oldTool?.cancel?.(context);
      */ // @mod REMOVAL END
      // @mod ADDITION START - finish a tool that can release its work.
      if (oldTool?.release) oldTool.release(context);
      else oldTool?.cancel?.(context);
      // @mod ADDITION END
    }
    set(currentToolInternalAtom, tool);
  },
);
export const dirAtom = atom(Dir.SOUTH);
export const layerAtom = atom(0);
export const previewLayerAtom = atom<number | undefined>();
export const previewDataAtom = atom<StringLayer | undefined>();
export const selectionBoundsAtom = atom<SelectionBounds | undefined>(); // @mod ADDITION
export const selectionMaskAtom = atom<SelectionMask | undefined>(); // @mod ADDITION
