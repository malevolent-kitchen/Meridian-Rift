import type { Dispatch, SetStateAction } from 'react';
import type { Box } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

export type RGB = {
  r: number;
  g: number;
  b: number;
};

export type RGBA = RGB & { a?: number };

export type HSV = {
  h?: number;
  s?: number;
  v: number;
};

export type HSVA = HSV & { a?: number };

export type EditorColor = HSVA | RGBA;

export enum Dir {
  NORTH = 1,
  SOUTH = 2,
  EAST = 4,
  WEST = 8,
}

export type IconDirCount = 1 | 4;
export type Layer = EditorColor[][];
export type LayerStack = Layer[];
type IconData1Dir = {
  dirs: 1;
  data: LayerStack;
};
type IconData4Dirs = {
  dirs: 4;
  data: Map<Dir, LayerStack>;
};
export type IconData = IconData1Dir | IconData4Dirs;

export type WindowEventHandler = (event: MouseEvent) => void;

export type ClickAndDragEventHandler<T> = (
  event: MouseEvent,
  ref: React.Ref<T>,
) => void;

export type IncludeOrOmitEntireType<T, V> = V | (T & V);

type PickByType<T, V> = {
  [K in keyof T as T[K] extends V ? K : never]: T[K];
};

export type InlineStyle = Pick<Parameters<typeof Box>[0], 'style'>;

export type BorderStyleProps = Omit<
  React.CSSProperties,
  keyof PickByType<
    {
      [K in keyof Required<React.CSSProperties>]: K extends `border${string}`
        ? React.CSSProperties[K]
        : never;
    },
    never
  >
>;

export type StringLayer = string[][];
export type SelectionBounds = [number, number, number, number]; // @mod ADDITION
// @mod ADDITION START
/** Rows of '1' for the selected pixels of a selection box, relative to the box. */
export type SelectionMask = string[];
// @mod ADDITION END

export type SpriteDataLayer = {
  name: string;
  visible: BooleanLike;
  data: {
    [key in Dir]: key extends Dir.SOUTH ? StringLayer : StringLayer | undefined;
  };
};

// @mod ADDITION START
export type BaseCopyInfo = {
  source: string;
  style?: string | null;
  origin: [number, number];
  height: number;
};
export type BaseCopyResult = { request: number } & (
  | { error: true }
  | {
      error?: false;
      source: string;
      origin: [number, number];
      width: number;
      height: number;
      palette: string[];
      codes: string;
    }
);
/**
 * What a canvas's strokes name so one that comes too late is refused: the server layer it paints, by
 * index, with the layer's id where it shows one of several, or how it shows the body.
 */
export type LayerTarget = { layer: number } & (
  | { layerId?: string; exposure?: undefined }
  | { exposure: number; layerId?: undefined }
);
/**
 * The view's other paint layers in draw order, below and above the one being painted, for a merged
 * copy. A getter, so the layers are gathered only when a copy is made and never serialized with the
 * sprite.
 */
export type MergeLayers = () => {
  dir: Dir;
  below: StringLayer[];
  above: StringLayer[];
};
// @mod ADDITION END
export type SpriteData = {
  width: number;
  height: number;
  dirs: IconDirCount;
  backdrop: string;
  layers: SpriteDataLayer[];
  // @mod ADDITION START
  compactStrokes?: BooleanLike;
  selectionPreview?: BooleanLike;
  baseCopyInfo?: BaseCopyInfo;
  layerTarget?: LayerTarget;
  mergeLayers?: MergeLayers;
  /** Ctrl+V pastes nothing: graffiti on a surface is painted by hand. */
  noPaste?: BooleanLike;
  /** Freehand paint cannot be undone or redone. */
  noHistory?: BooleanLike;
  // @mod ADDITION END
};

export enum SpriteEditorColorMode {
  Rgba = 'rgba',
  Rgb = 'rgb',
  Greyscale = 'greyscale',
}

export enum SpriteEditorToolFlags {
  Pencil = 1 << 0,
  Eraser = 1 << 1,
  Dropper = 1 << 2,
  Bucket = 1 << 3,
  Select = 1 << 4, // @mod ADDITION
  All = (1 << 5) - 1, // @mod WAS: All = (1 << 4) - 1,
}

export type ServerColorData = {
  serverSelectedColor: string;
  serverPalette: string[];
  maxServerColors: number;
  onSelectServerColor?: string;
  onAddServerColor?: string;
  onRemoveServerColor?: string;
};

export type SpriteEditorData = IncludeOrOmitEntireType<
  ServerColorData,
  {
    colorMode: SpriteEditorColorMode;
    undoStack: string[];
    redoStack: string[];
    toolFlags?: SpriteEditorToolFlags;
    sprite: SpriteData;
  }
>;

export type SpriteEditorToolContext = {
  // @mod ADDITION START
  drawBounds?: [number, number, number, number];
  drawMask?: string[];
  onSampleBackdrop?: (x: number, y: number) => void;
  onDraw?: (x: number, y: number, erasing?: boolean) => void;
  setSelectionBounds?: Dispatch<SetStateAction<SelectionBounds | undefined>>;
  setSelectionMask?: Dispatch<SetStateAction<SelectionMask | undefined>>;
  // @mod ADDITION END
  currentColor: EditorColor;
  setCurrentColor: Dispatch<SetStateAction<EditorColor>>;
  selectedDir: Dir;
  selectedLayer: number;
  setPreviewLayer: Dispatch<SetStateAction<number | undefined>>;
  setPreviewData: Dispatch<SetStateAction<StringLayer | undefined>>;
};

export type SpriteEditorToolCancelContext = Pick<
  SpriteEditorToolContext,
  /* // @mod REMOVAL START
  'setPreviewLayer' | 'setPreviewData'
  */ // @mod REMOVAL END
  // @mod ADDITION START
  | 'setPreviewLayer'
  | 'setPreviewData'
  | 'setSelectionBounds'
  | 'setSelectionMask'
  // @mod ADDITION END
>;
