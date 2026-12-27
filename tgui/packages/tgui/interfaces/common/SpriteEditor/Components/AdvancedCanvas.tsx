import { useLayoutEffect, useMemo, useRef, useState } from 'react'; // @mod WAS: import { useLayoutEffect, useRef, useState } from 'react';
import transparency_checkerboard from 'tgui/assets/transparency_checkerboard.svg';
import {
  type BooleanStyleMap,
  computeBoxProps,
  type StringStyleMap,
} from 'tgui-core/ui';
import { colorToCssString } from '../colorSpaces';
import { getShadedAreas, type ShadeRenderer } from '../drawBounds'; // @mod ADD
import { useClickAndDragEventHandler, useDimensions } from '../helpers';
import type {
  BorderStyleProps,
  EditorColor,
  IncludeOrOmitEntireType,
  InlineStyle,
  Layer,
  SelectionBounds, // @mod ADD
  SelectionMask, // @mod ADD
  StringLayer,
} from '../Types/types';
import { SelectionOutline } from './SelectionOutline'; // @mod ADD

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
  backgroundImage?: CanvasImageSource; // @mod ADD
  backdropColor?: string;
  drawBounds?: [number, number, number, number]; // @mod ADD
  drawMask?: string[]; // @mod ADD
  selectionBounds?: SelectionBounds; // @mod ADD
  selectionMask?: SelectionMask; // @mod ADD
  shade?: ShadeRenderer; // @mod ADD
  overlay?: (canvasWidth: number, canvasHeight: number) => React.ReactNode; // @mod ADD
  pixelColor?: (pixel: string) => string; // @mod ADD - the colour a pixel is drawn in, when not its own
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
    backgroundImage, // @mod ADD
    backdropColor,
    drawBounds, // @mod ADD
    drawMask, // @mod ADD
    selectionBounds, // @mod ADD
    selectionMask, // @mod ADD
    shade, // @mod ADD
    overlay, // @mod ADD
    pixelColor, // @mod ADD
    ...rest
  } = extractBaseProps(props);
  const { onClick } = propsHaveClickHandler(props) ? props : {};
  const imageHeight = data.length;
  const imageWidth = data.at(0)?.length ?? 0;
  // @mod ADD START
  const shadedAreas = useMemo(
    () => getShadedAreas(imageWidth, imageHeight, drawBounds, drawMask),
    [
      imageWidth,
      imageHeight,
      JSON.stringify(drawBounds),
      JSON.stringify(drawMask),
    ],
  );
  // @mod ADD END
  const parentRef = useRef<HTMLDivElement>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const [parentWidth, parentHeight] = useDimensions(parentRef);
  const [[canvasWidth, canvasHeight], setCanvasDimensions] = useState<
    [number, number]
  >([0, 0]);
  /* // @mod REMOVE START
  const mouseDownHandler = propsHaveClickAndDragHandlers(props)
    ? useClickAndDragEventHandler(
        canvasRef,
        props.onMouseDown,
        props.onMouseMove,
        props.onMouseUp,
      )
    : undefined;
  */ // @mod REMOVE END
  // @mod ADD START - call the lifecycle hook in every render mode.
  const drag = propsHaveClickAndDragHandlers(props) ? props : undefined;
  const dragHandler = useClickAndDragEventHandler(
    canvasRef,
    drag?.onMouseDown,
    drag?.onMouseMove,
    drag?.onMouseUp,
  );
  const mouseDownHandler = drag && dragHandler;
  // @mod ADD END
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
    // @mod ADD START
    if (backgroundImage) {
      context.imageSmoothingEnabled = false;
      context.drawImage(backgroundImage, 0, 0, canvasWidth, canvasHeight);
    }
    // @mod ADD END
    if (backdropColor) {
      context.fillStyle = backdropColor;
      context.fillRect(0, 0, canvasWidth, canvasHeight);
    }
    data.forEach((row: string[] | EditorColor[], y) => {
      row.forEach((pixel: string | EditorColor, x) => {
        /* // @mod REMOVE START
        context.fillStyle =
          typeof pixel === 'string' ? pixel : colorToCssString(pixel);
        */ // @mod REMOVE END
        // @mod ADD START
        context.fillStyle =
          typeof pixel === 'string'
            ? (pixelColor?.(pixel) ?? pixel)
            : colorToCssString(pixel);
        // @mod ADD END
        context.fillRect(
          x * scalingFactor,
          y * scalingFactor,
          scalingFactor,
          scalingFactor,
        );
      });
    });
    // @mod ADD START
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
    // @mod ADD END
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
    // @mod ADD START
    backgroundImage,
    shadedAreas,
    shade,
    pixelColor,
    // @mod ADD END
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
      {/* @mod ADD START */}
      <div
        style={{
          position: 'relative',
          display: 'inline-block',
          width: canvasWidth,
          height: canvasHeight,
        }}
      >
        {/* @mod ADD END */}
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
            // @mod ADD START
            backgroundSize:
              background || backgroundImage ? '100% 100%' : undefined,
            backgroundRepeat:
              background || backgroundImage ? 'no-repeat' : undefined,
            imageRendering: 'pixelated',
            // @mod ADD END
            outline: '2px solid black',
            ...borderProps,
          }}
        />
        {/* @mod ADD START */}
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
      {/* @mod ADD END */}
    </div>
  );
};
