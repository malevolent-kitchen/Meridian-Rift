import { useLayoutEffect, useMemo, useRef, useState } from 'react'; // @mod WAS: import { useLayoutEffect, useRef, useState } from 'react';
import transparency_checkerboard from 'tgui/assets/transparency_checkerboard.svg';
import {
  type BooleanStyleMap,
  computeBoxProps,
  type StringStyleMap,
} from 'tgui-core/ui';
import { colorToCssString } from '../colorSpaces';
import { getShadedAreas, type ShadeRenderer } from '../drawBounds'; // @mod ADDITION
import { useClickAndDragEventHandler, useDimensions } from '../helpers';
import type {
  BorderStyleProps,
  EditorColor,
  IncludeOrOmitEntireType,
  InlineStyle,
  Layer,
  SelectionBounds, // @mod ADDITION
  SelectionMask, // @mod ADDITION
  StringLayer,
} from '../Types/types';
import { SelectionOutline } from './SelectionOutline'; // @mod ADDITION

type AdvancedCanvasMouseEventHandler = (
  event: MouseEvent,
  ref: React.RefObject<HTMLCanvasElement | null>,
) => void;

type AdvancedCanvasClickHandler = {
  onClick: AdvancedCanvasMouseEventHandler;
};
type AdvancedCanvasClickAndDragHandlers = Partial<{
  onMouseDown: AdvancedCanvasMouseEventHandler;
  onMouseMove: AdvancedCanvasMouseEventHandler;
  onMouseUp: AdvancedCanvasMouseEventHandler;
}>;

type AdvancedCanvasEventHandlers =
  | AdvancedCanvasClickHandler
  | AdvancedCanvasClickAndDragHandlers;

export type AdvancedCanvasPropsBase = {
  data: Layer | StringLayer;
  showGrid?: boolean;
  border?: BorderStyleProps;
  background?: string | string[];
  backgroundImage?: CanvasImageSource; // @mod ADDITION
  backdropColor?: string;
  drawBounds?: [number, number, number, number]; // @mod ADDITION
  drawMask?: string[]; // @mod ADDITION
  selectionBounds?: SelectionBounds; // @mod ADDITION
  selectionMask?: SelectionMask; // @mod ADDITION
  shade?: ShadeRenderer; // @mod ADDITION
  overlay?: (canvasWidth: number, canvasHeight: number) => React.ReactNode; // @mod ADDITION
  pixelColor?: (pixel: string) => string; // @mod ADDITION - the colour a pixel is drawn in, when not its own
} & Partial<BooleanStyleMap & StringStyleMap & InlineStyle>;

type AdvancedCanvasProps = IncludeOrOmitEntireType<
  AdvancedCanvasEventHandlers,
  AdvancedCanvasPropsBase
>;

const propsHaveClickHandler = (
  props: AdvancedCanvasProps,
): props is AdvancedCanvasPropsBase & AdvancedCanvasClickHandler =>
  Object.keys(props).includes('onClick');
const propsHaveClickAndDragHandlers = (
  props: AdvancedCanvasProps,
): props is AdvancedCanvasPropsBase & AdvancedCanvasClickAndDragHandlers => {
  const keys = Object.keys(props);
  return keys.includes('onMouseMove') || keys.includes('onMouseUp');
};

const extractBaseProps = (props: AdvancedCanvasProps) => {
  switch (true) {
    case propsHaveClickHandler(props): {
      const { onClick, ...rest } = props;
      return { ...rest };
    }
    case propsHaveClickAndDragHandlers(props): {
      const { onMouseDown, onMouseMove, onMouseUp, ...rest } = props;
      return { ...rest };
    }
    default:
      return props;
  }
};

export const AdvancedCanvas = (props: AdvancedCanvasProps) => {
  const {
    data,
    showGrid,
    border: borderProps,
    background,
    backgroundImage, // @mod ADDITION
    backdropColor,
    drawBounds, // @mod ADDITION
    drawMask, // @mod ADDITION
    selectionBounds, // @mod ADDITION
    selectionMask, // @mod ADDITION
    shade, // @mod ADDITION
    overlay, // @mod ADDITION
    pixelColor, // @mod ADDITION
    ...rest
  } = extractBaseProps(props);
  const { onClick } = propsHaveClickHandler(props) ? props : {};
  const imageHeight = data.length;
  const imageWidth = data.at(0)?.length ?? 0;
  // @mod ADDITION START
  const shadedAreas = useMemo(
    () => getShadedAreas(imageWidth, imageHeight, drawBounds, drawMask),
    [
      imageWidth,
      imageHeight,
      JSON.stringify(drawBounds),
      JSON.stringify(drawMask),
    ],
  );
  // @mod ADDITION END
  const parentRef = useRef<HTMLDivElement>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const [parentWidth, parentHeight] = useDimensions(parentRef);
  const [[canvasWidth, canvasHeight], setCanvasDimensions] = useState<
    [number, number]
  >([0, 0]);
  /* // @mod REMOVAL START
  const mouseDownHandler = propsHaveClickAndDragHandlers(props)
    ? useClickAndDragEventHandler(
        canvasRef,
        props.onMouseDown,
        props.onMouseMove,
        props.onMouseUp,
      )
    : undefined;
  */ // @mod REMOVAL END
  // @mod ADDITION START - call the lifecycle hook in every render mode.
  const drag = propsHaveClickAndDragHandlers(props) ? props : undefined;
  const dragHandler = useClickAndDragEventHandler(
    canvasRef,
    drag?.onMouseDown,
    drag?.onMouseMove,
    drag?.onMouseUp,
  );
  const mouseDownHandler = drag && dragHandler;
  // @mod ADDITION END
  useLayoutEffect(() => {
    const parent = parentRef.current;
    if (!parent) return;
    const { width: parentWidth, height: parentHeight } =
      parent.getBoundingClientRect();
    const scalingFactor = Math.floor(
      Math.min(parentWidth / imageWidth, parentHeight / imageHeight),
    );
    setCanvasDimensions([
      imageWidth * scalingFactor,
      imageHeight * scalingFactor,
    ]);
  }, [imageWidth, imageHeight, parentWidth, parentHeight, parentRef]);
  useLayoutEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) {
      return;
    }
    const scalingFactor = canvasWidth / imageWidth;
    const context = canvas.getContext('2d')!;
    context.clearRect(0, 0, canvasWidth, canvasHeight);
    // @mod ADDITION START
    if (backgroundImage) {
      context.imageSmoothingEnabled = false;
      context.drawImage(backgroundImage, 0, 0, canvasWidth, canvasHeight);
    }
    // @mod ADDITION END
    if (backdropColor) {
      context.fillStyle = backdropColor;
      context.fillRect(0, 0, canvasWidth, canvasHeight);
    }
    data.forEach((row: string[] | EditorColor[], y) => {
      row.forEach((pixel: string | EditorColor, x) => {
        /* // @mod REMOVAL START
        context.fillStyle =
          typeof pixel === 'string' ? pixel : colorToCssString(pixel);
        */ // @mod REMOVAL END
        // @mod ADDITION START
        if (pixel === '#00000000') return;
        context.fillStyle =
          typeof pixel === 'string'
            ? (pixelColor?.(pixel) ?? pixel)
            : colorToCssString(pixel);
        // @mod ADDITION END
        context.fillRect(
          x * scalingFactor,
          y * scalingFactor,
          scalingFactor,
          scalingFactor,
        );
      });
    });
    // @mod ADDITION START
    if (shadedAreas.length) {
      if (shade) {
        shade(context, shadedAreas, scalingFactor);
      } else {
        context.fillStyle = 'rgba(50, 50, 50, 0.75)';
        for (const [x, y, width, height] of shadedAreas) {
          context.fillRect(
            x * scalingFactor,
            y * scalingFactor,
            width * scalingFactor,
            height * scalingFactor,
          );
        }
      }
    }
    // @mod ADDITION END
    if (showGrid && scalingFactor >= 5) {
      context.beginPath();
      context.strokeStyle = 'black';
      context.lineWidth = 2;
      for (let y = 0; y <= canvasHeight; y += scalingFactor) {
        context.moveTo(0, y);
        context.lineTo(canvasWidth, y);
      }
      for (let x = 0; x <= canvasWidth; x += scalingFactor) {
        context.moveTo(x, 0);
        context.lineTo(x, canvasHeight);
      }
      context.stroke();
    }
  }, [
    JSON.stringify(data),
    canvasWidth,
    canvasHeight,
    canvasRef,
    showGrid,
    backdropColor,
    // @mod ADDITION START
    backgroundImage,
    shadedAreas,
    shade,
    pixelColor,
    // @mod ADDITION END
  ]);
  return (
    <div
      ref={parentRef}
      {...computeBoxProps({
        ...rest,
        inline: true,
        align: 'center',
        verticalAlign: 'middle',
      })}
    >
      {/* @mod ADDITION START */}
      <div
        style={{
          position: 'relative',
          display: 'inline-block',
          width: canvasWidth,
          height: canvasHeight,
        }}
      >
        {/* @mod ADDITION END */}
        <canvas
          width={canvasWidth}
          height={canvasHeight}
          ref={canvasRef}
          onClick={onClick && ((ev) => onClick(ev.nativeEvent, canvasRef))}
          onMouseDown={mouseDownHandler}
          style={{
            backgroundImage: [
              ...(Array.isArray(background)
                ? background
                : background
                  ? [background]
                  : []),
              `url(${transparency_checkerboard})`,
            ].join(','),
            // @mod ADDITION START
            backgroundSize:
              background || backgroundImage ? '100% auto' : undefined,
            backgroundRepeat:
              background || backgroundImage ? 'repeat-y' : undefined,
            backgroundPosition: 'bottom',
            imageRendering: 'pixelated',
            // @mod ADDITION END
            outline: '2px solid black',
            ...borderProps,
          }}
        />
        {/* @mod ADDITION START */}
        {selectionBounds && (
          <SelectionOutline
            bounds={selectionBounds}
            mask={selectionMask}
            scaleX={canvasWidth / imageWidth}
            scaleY={canvasHeight / imageHeight}
          />
        )}
        {overlay?.(canvasWidth, canvasHeight)}
      </div>
      {/* @mod ADDITION END */}
    </div>
  );
};
