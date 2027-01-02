import { useAtom, useAtomValue, useSetAtom, useStore } from 'jotai'; // @mod WAS: import { useAtom, useAtomValue, useSetAtom } from 'jotai';
import { useEffect, useMemo } from 'react'; // @mod WAS: import { useEffect, useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Button, Stack } from 'tgui-core/components'; // @mod WAS: import { Box, Button, Floating, Stack } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { capitalize } from 'tgui-core/string';
import {
  colorsAtom,
  currentColorAtom,
  currentColorInternalAtom,
  currentToolAtom,
  dirAtom,
  layerAtom,
  onSelectServerColorAtom,
  previewDataAtom,
  previewLayerAtom,
  selectionBoundsAtom, // @mod ADDITION
  selectionMaskAtom, // @mod ADDITION
  tools,
} from './atoms';
import {
  AdvancedCanvas,
  type AdvancedCanvasPropsBase,
} from './Components/AdvancedCanvas';
import {
  ColorPicker as BaseColorPicker,
  type ColorPickerProps as BaseColorPickerProps,
} from './Components/ColorPicker';
import {
  LayerManager as BaseLayerManager,
  type LayerManagerProps as BaseLayerManagerProps,
} from './Components/LayerManager';
import {
  Palette as BasePalette,
  type PaletteProps as BasePaletteProps,
} from './Components/Palette';
import {
  colorsAreEqual,
  colorToHexString,
  parseHexColorString,
} from './colorSpaces';
/* // @mod REMOVAL START
import { getFlattenedSpriteDir, localizeCoords } from './helpers';
*/ // @mod REMOVAL END
// @mod ADDITION START
import {
  getFlattenedSpriteDir,
  isTextEntryTarget,
  localizeCoords,
} from './helpers';
import { useSelectionCommands } from './selection';
// @mod ADDITION END
import type { Tool } from './Types/Tool';
import {
  type IncludeOrOmitEntireType,
  type SpriteData,
  SpriteEditorToolFlags,
} from './Types/types';
// @mod ADDITION START
import {
  toolTooltip,
  useSpriteEditorHistory,
  useSpriteEditorHotkeys,
  useSpriteEditorToolHotkeys,
} from './useSpriteEditorHotkeys';

// @mod ADDITION END
type ToolbarButtonProps = Omit<
  Parameters<typeof Button>[0],
  'icon' | 'onClick' | 'selected' | 'ellipsis'
>;

type ToolbarProps = {
  toolButtonProps?: ToolbarButtonProps;
  perButtonProps?: (tool: Tool, i: number) => ToolbarButtonProps;
  toolFlags?: SpriteEditorToolFlags;
} & Parameters<typeof Stack>[0];

type TransactionType = 'undo' | 'redo';

type HistoryButtonProps = {
  stack: string[];
  type: TransactionType;
  icon?: string; // @mod ADDITION
};

/* // @mod REMOVAL START
const HistoryButton = (props: HistoryButtonProps) => {
  const { stack, type } = props;
  const { act } = useBackend();
  const [historyOpen, setHistoryOpen] = useState(false);
  const stackEmpty = stack.length < 1;
  const action = (count = 1) =>
    act(`spriteEditorCommand`, { command: type, count });
  return (
    <Floating
      handleOpen={historyOpen}
      disabled
      content={
        <Box backgroundColor="rgba(0, 0, 0, 33%)">
          <Stack vertical maxHeight="15rem" overflowY="scroll">
            {stack.map((transaction, i) => (
              <Stack.Item key={i} m={0}>
                <Button
                  mx="0.5rem"
                  color="transparent"
                  width="100%"
                  ellipsis
                  onClick={() => {
                    action(i);
                    setHistoryOpen(false);
                  }}
                >
                  {transaction}
                </Button>
              </Stack.Item>
            ))}
          </Stack>
        </Box>
      }
    >
      <Button
        inline
        mr={0}
        icon={type}
        disabled={stackEmpty}
        tooltip={`${capitalize(type)}${stackEmpty ? '' : ` ${stack[stack.length - 1]}`}`}
        onClick={() => action()}
        style={{
          borderTopRightRadius: 0,
          borderBottomRightRadius: 0,
          borderRight: '1px solid rgba(255, 255, 255, 0.33)',
        }}
      />
      <Button
        inline
        ml={0}
        icon={historyOpen ? 'chevron-up' : 'chevron-down'}
        disabled={stackEmpty}
        iconSize={0.5}
        onClick={() => setHistoryOpen(!historyOpen)}
        style={{
          borderTopLeftRadius: 0,
          borderBottomLeftRadius: 0,
        }}
      />
    </Floating>
  );
};
*/ // @mod REMOVAL END
// @mod ADDITION START
const HistoryButton = (props: HistoryButtonProps) => {
  const { stack, type, icon = type } = props;
  const history = useSpriteEditorHistory();
  const stackEmpty = stack.length < 1;
  return (
    <Button
      icon={icon}
      aria-label={capitalize(type)}
      disabled={stackEmpty}
      tooltip={`${capitalize(type)} (${type === 'undo' ? 'Ctrl+Z' : 'Ctrl+Y or Ctrl+Shift+Z'})${stackEmpty ? '' : `: ${stack[stack.length - 1]}`}`}
      onClick={() => history(type)}
    />
  );
};
// @mod ADDITION END

type ServerColorProps = {
  serverPalette: string[];
  /* // @mod REMOVAL START
  maxServerColors: number;
  onAddServerColor: string;
  onRemoveServerColor: string;
  */ // @mod REMOVAL END
  // @mod ADDITION START
  maxServerColors?: number;
  onAddServerColor?: string;
  onRemoveServerColor?: string;
  // @mod ADDITION END
};

type PaletteProps = IncludeOrOmitEntireType<
  ServerColorProps,
  Omit<
    BasePaletteProps,
    | 'colors'
    | 'selectedColor'
    | 'onClickColor'
    | 'onClickAddColor'
    | 'onRemoveColor'
    | 'canAddColor'
  >
>;

/* // @mod REMOVAL START
const hasServerColorProps = (
  props: PaletteProps,
): props is PaletteProps & ServerColorProps => {
  return Object.hasOwn(props, 'serverPalette');
};
*/ // @mod REMOVAL END

type CanvasProps = {
  data: SpriteData;
  disabled?: BooleanLike;
  // @mod ADDITION START
  onSave?: () => void;
  onSampleBackdrop?: (x: number, y: number) => void;
  onDraw?: (x: number, y: number, erasing?: boolean) => void;
  onPointerDown?: (x: number, y: number) => void;
  // @mod ADDITION END
} & Omit<AdvancedCanvasPropsBase, 'data' | 'backdropColor'>;

export namespace SpriteEditor {
  export const syncBackend = (
    onSelectServerColor?: string,
    serverSelectedColor?: string,
  ) => {
    // const [currentColor, setCurrentColor] = useAtom(currentColorInternalAtom); // @mod REMOVAL
    // @mod ADDITION START
    const store = useStore();
    const setCurrentColor = useSetAtom(currentColorInternalAtom);
    // @mod ADDITION END
    const setOnSelectServerColor = useSetAtom(onSelectServerColorAtom);
    useEffect(
      () => setOnSelectServerColor(onSelectServerColor),
      [onSelectServerColor],
    );
    useEffect(() => {
      if (serverSelectedColor) {
        const parsedColor = parseHexColorString(serverSelectedColor);
        const currentColor = store.get(currentColorInternalAtom); // @mod ADDITION
        if (!colorsAreEqual(parsedColor, currentColor)) {
          setCurrentColor(parsedColor);
        }
      }
    }, [serverSelectedColor]);
  };

  export const ColorPicker = (
    props: Omit<BaseColorPickerProps, 'initialColor' | 'onSelectColor'>,
  ) => {
    const [currentColor, setCurrentColor] = useAtom(currentColorAtom);
    return (
      <BaseColorPicker
        initialColor={currentColor ?? { v: 1 }}
        onSelectColor={setCurrentColor}
        {...props}
      />
    );
  };

  export const Palette = (props: PaletteProps) => {
    const [colors, setColors] = useAtom(colorsAtom);
    const [currentColor, setCurrentColor] = useAtom(currentColorAtom);
    const {
      serverPalette,
      maxServerColors,
      onAddServerColor,
      onRemoveServerColor,
      /* // @mod REMOVAL START
    } = hasServerColorProps(props) ? props : {};
      */ // @mod REMOVAL END
      // @mod ADDITION START
      ...rest
    } = props as PaletteProps & Partial<ServerColorProps>;
    // @mod ADDITION END
    const { act } = useBackend();
    const parsedServerColors = serverPalette?.map(parseHexColorString);
    useEffect(() => {
      if (!parsedServerColors) {
        return;
      }
      if (
        !parsedServerColors.find((serverColor) =>
          colorsAreEqual(serverColor, currentColor),
        )
      ) {
        setCurrentColor(parsedServerColors[0]);
      }
    }, [JSON.stringify(parsedServerColors)]);
    return (
      <BasePalette
        colors={parsedServerColors ?? colors}
        selectedColor={currentColor}
        onClickColor={setCurrentColor}
        onClickAddColor={() => {
          if (onAddServerColor) {
            act(onAddServerColor, { color: colorToHexString(currentColor) });
          } else {
            setColors((colors) => [...colors, currentColor]);
          }
        }}
        onRemoveColor={(index) => {
          if (onRemoveServerColor) {
            act(onRemoveServerColor, { index });
          } else {
            setColors(colors.toSpliced(index, 1));
          }
        }}
        maxColors={maxServerColors}
        {...rest} // @mod WAS: {...props}
      />
    );
  };

  /* // @mod REMOVAL START - Allow an editor-specific history icon.
  export const Undo = (props: Pick<HistoryButtonProps, 'stack'>) => {
    const { stack } = props;
    return <HistoryButton stack={stack} type="undo" />;
  };

  export const Redo = (props: Pick<HistoryButtonProps, 'stack'>) => {
    const { stack } = props;
    return <HistoryButton stack={stack} type="redo" />;
  };
  */ // @mod REMOVAL END
  // @mod ADDITION START
  export const Undo = (props: Omit<HistoryButtonProps, 'type'>) => {
    return <HistoryButton {...props} type="undo" />;
  };

  export const Redo = (props: Omit<HistoryButtonProps, 'type'>) => {
    return <HistoryButton {...props} type="redo" />;
  };
  // @mod ADDITION END

  export const Toolbar = (props: ToolbarProps) => {
    const [currentTool, setCurrentTool] = useAtom(currentToolAtom);
    const setPreviewLayer = useSetAtom(previewLayerAtom);
    const setPreviewData = useSetAtom(previewDataAtom);
    // const cancelContext = { setPreviewLayer, setPreviewData }; // @mod REMOVAL
    // @mod ADDITION START
    const setSelectionBounds = useSetAtom(selectionBoundsAtom);
    const setSelectionMask = useSetAtom(selectionMaskAtom);
    const cancelContext = {
      setPreviewLayer,
      setPreviewData,
      setSelectionBounds,
      setSelectionMask,
    };
    // @mod ADDITION END
    const {
      toolButtonProps,
      perButtonProps,
      toolFlags = SpriteEditorToolFlags.All,
      ...rest
    } = props;
    useSpriteEditorToolHotkeys(toolFlags); // @mod ADDITION
    useEffect(() => {
      if (!(toolFlags & (1 << tools.indexOf(currentTool)))) {
        setCurrentTool(
          tools.find((_, i) => toolFlags & (1 << i))!,
          cancelContext,
        );
      }
    }, [toolFlags]);
    return (
      <Stack {...rest}>
        {/* // @mod REMOVAL START
        {tools.map(
          (tool, i) =>
            !!(toolFlags & (1 << i)) && (
              <Stack.Item key={i}>
                <Button
                  icon={tool.icon}
                  selected={currentTool === tool}
                  onClick={() => setCurrentTool(tool, cancelContext)}
                  {...toolButtonProps}
                  {...perButtonProps?.(tool, i)}
                />
              </Stack.Item>
            ),
        )}
        // @mod REMOVAL END */}
        {/* @mod ADDITION START - Display order does not change tool flags. */}
        {[tools[4], ...tools.slice(0, 4)].map((tool) => {
          const i = tools.indexOf(tool);
          return (
            !!(toolFlags & (1 << i)) && (
              <Stack.Item key={i}>
                <Button
                  icon={tool.icon}
                  selected={currentTool === tool}
                  tooltip={toolTooltip(tool)}
                  onClick={() => setCurrentTool(tool, cancelContext)}
                  {...toolButtonProps}
                  {...perButtonProps?.(tool, i)}
                />
              </Stack.Item>
            )
          );
        })}
        {/* @mod ADDITION END */}
      </Stack>
    );
  };

  export const Canvas = (props: CanvasProps) => {
    /* // @mod REMOVAL START
    const { data, disabled, ...rest } = props;
    */ // @mod REMOVAL END
    // @mod ADDITION START
    const {
      data,
      disabled,
      onSave,
      onSampleBackdrop,
      onDraw,
      onPointerDown,
      ...rest
    } = props;
    // @mod ADDITION END
    useSpriteEditorHotkeys(!!disabled, onSave, !!data.noHistory); // @mod ADDITION
    const { width, height, backdrop } = data;
    // const [currentColor, setCurrentColor] = useAtom(currentColorAtom); // @mod REMOVAL
    // @mod ADDITION START - The tools read the brush as they act, so a colour picker drag doesn't redraw the canvas.
    const store = useStore();
    const setCurrentColor = useSetAtom(currentColorAtom);
    // @mod ADDITION END
    const currentTool = useAtomValue(currentToolAtom);
    const selectedDir = useAtomValue(dirAtom);
    const selectedLayer = useAtomValue(layerAtom);
    const [previewLayer, setPreviewLayer] = useAtom(previewLayerAtom);
    const [previewData, setPreviewData] = useAtom(previewDataAtom);
    // @mod ADDITION START
    const [selectionBounds, setSelectionBounds] = useAtom(selectionBoundsAtom);
    const [selectionMask, setSelectionMask] = useAtom(selectionMaskAtom);
    const spriteKey = useMemo(() => JSON.stringify(data), [data]);
    const renderedData = useMemo(() => {
      // These editors normally have one layer; no pixel compositing is needed.
      if (
        data.layers.length === 1 &&
        (data.layers[0].visible || selectedLayer === 0)
      ) {
        return previewLayer === 0
          ? previewData!
          : data.layers[0].data[selectedDir]!;
      }
      return getFlattenedSpriteDir(
        data,
        selectedDir,
        selectedLayer,
        previewLayer,
        previewData,
      );
    }, [spriteKey, selectedDir, selectedLayer, previewLayer, previewData]);
    // @mod ADDITION END
    const toolContext = {
      // @mod ADDITION START
      drawBounds: props.drawBounds,
      drawMask: props.drawMask,
      onSampleBackdrop,
      onDraw,
      setSelectionBounds,
      setSelectionMask,
      // @mod ADDITION END
      // currentColor, // @mod REMOVAL
      // @mod ADDITION START
      get currentColor() {
        return store.get(currentColorAtom);
      },
      // @mod ADDITION END
      setCurrentColor,
      selectedDir,
      selectedLayer,
      setPreviewLayer,
      setPreviewData,
    };
    useEffect(() => {
      if (disabled) {
        currentTool.cancel?.(toolContext);
      }
    }, [disabled]);
    // @mod ADDITION START
    useSelectionCommands(currentTool, toolContext, data, !!disabled);
    // Changing tool, view, layer or bounds takes a selection's marquee away, dropping any floating paint.
    useEffect(
      () => () => {
        if (currentTool.release) currentTool.release(toolContext);
        else currentTool.cancel?.(toolContext);
      },
      [
        currentTool,
        selectedDir,
        selectedLayer,
        data.layerTarget?.layerId,
        data.layerTarget?.exposure,
        width,
        height,
        JSON.stringify(props.drawBounds),
        JSON.stringify(props.drawMask),
      ],
    );
    // The tools outlive this canvas, so on unmount (after the release above) they forget what it held.
    useEffect(
      () => () => {
        for (const tool of tools) tool.cancel?.(toolContext);
      },
      [],
    );
    // @mod ADDITION END
    useEffect(() => {
      setPreviewLayer(undefined);
      setPreviewData(undefined);
      currentTool.reconcile?.(toolContext, data); // @mod ADDITION
    }, [spriteKey, selectedDir, selectedLayer]); // @mod WAS: }, [JSON.stringify(data)]);
    // @mod ADDITION START
    useEffect(() => {
      if (disabled || !selectionBounds) return;
      const deselect = (event: KeyboardEvent) => {
        if (event.key !== 'Escape' || isTextEntryTarget(event.target)) return;
        currentTool.cancel?.(toolContext);
        event.preventDefault();
      };
      document.addEventListener('keydown', deselect);
      return () => document.removeEventListener('keydown', deselect);
    }, [disabled, !!selectionBounds, currentTool]);
    // @mod ADDITION END
    return (
      <AdvancedCanvas
        /* // @mod REMOVAL START
        data={getFlattenedSpriteDir(
          data,
          selectedDir,
          selectedLayer,
          previewLayer,
          previewData,
        )}
        */ // @mod REMOVAL END
        // @mod ADDITION START
        data={renderedData}
        selectionBounds={selectionBounds}
        selectionMask={selectionMask}
        // @mod ADDITION END
        backdropColor={backdrop}
        {...(disabled
          ? {}
          : {
              onMouseDown: (ev, ref) => {
                const [x, y] = localizeCoords(ev, ref, width, height);
                // @mod ADDITION START
                // Pressing the canvas takes focus off the last control pressed, so Enter and shortcuts reach the canvas.
                if (document.activeElement instanceof HTMLElement) {
                  document.activeElement.blur();
                }
                // Region pickers learn where every primary press lands, whatever the tool.
                if (ev.button === 0) {
                  onPointerDown?.(Math.floor(x), Math.floor(y));
                }
                // Eyedropper prevents drag setup without changing the selected tool.
                if (ev.altKey && ev.button === 0) {
                  tools[2].onMouseDown(toolContext, data, x, y);
                  ev.preventDefault();
                  return;
                }
                // @mod ADDITION END
                if (
                  !currentTool.onMouseDown(
                    toolContext,
                    data,
                    x,
                    y,
                    ev.button === 2,
                  )
                ) {
                  ev.preventDefault();
                }
              },
              onMouseMove: (ev, ref) => {
                const [x, y] = localizeCoords(ev, ref, width, height);
                currentTool.onMouseMove?.(toolContext, data, x, y);
              },
              onMouseUp: (ev, ref) => {
                const [x, y] = localizeCoords(ev, ref, width, height);
                currentTool.onMouseUp?.(toolContext, data, x, y);
              },
            })}
        {...rest}
      />
    );
  };

  export const LayerManager = (
    props: Omit<
      BaseLayerManagerProps,
      | 'context'
      | 'selectedDir'
      | 'setSelectedDir'
      | 'selectedLayer'
      | 'setSelectedLayer'
    >,
  ) => {
    const [selectedDir, setSelectedDir] = useAtom(dirAtom);
    const [selectedLayer, setSelectedLayer] = useAtom(layerAtom);
    return (
      <BaseLayerManager
        {...props}
        selectedDir={selectedDir}
        setSelectedDir={setSelectedDir}
        selectedLayer={selectedLayer}
        setSelectedLayer={setSelectedLayer}
      />
    );
  };
}
