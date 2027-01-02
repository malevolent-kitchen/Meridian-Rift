// THIS IS AN APHELION UI FILE
import { useAtomValue, useSetAtom } from 'jotai';
import {
  Fragment,
  type ReactNode,
  type RefObject,
  useEffect,
  useLayoutEffect,
  useRef,
  useState,
} from 'react';
import { useBackend } from 'tgui/backend';

import { DiagnosticLoader } from '../../../common/DiagnosticLoader';
import { bloomSize, LIGHTS_OFF_SHADE } from '../../../common/LightsOff';
import type { CharacterPreviewDrawing, PreferencesMenuData } from '../../types';
import { useServerPrefs } from '../../useServerPrefs';
import { useArrival } from './arrival';
import {
  PreviewCanvas,
  type PreviewView,
  previewBodyFit,
  previewFit,
  TILE,
  useShownPreview,
  zoomedScale,
} from './drawing';
import { usePreviewGestures } from './gestures';
import { previewLightsOffAtom } from './lights';
import { createPreviewPan, type PreviewPan } from './pan';
import { useTriedLook } from './tryOn';
import { previewFacing, previewTurnAtom, turnPreviewBy } from './turn';

/**
 * What a tab shows the character in: a plain portrait on the chosen
 * background, the club mirror (Augments+ Markings, see MarkingsRoom), or the
 * augments stage's scan chamber (MarkingsRoom/augments).
 */
export type PreviewMotif = 'portrait' | 'club' | 'chamber';

type Props = {
  /** The box's CSS size. It fills it. */
  width: string;
  height: string;
  /** What the tab shows the character in. A portrait unless it says. */
  motif?: PreviewMotif;
  /** The largest scale the fit may take, in place of a tile filling the box's shorter side. */
  maxScale?: number;
  /**
   * Drawn over the character, in its arrival with it, lined up with it however
   * it turns and zooms. Each layer marked `data-preview-pan` pans with it. They
   * sit beside the character's canvas, so a layer can blend with it.
   */
  overlay?: (view: PreviewView) => ReactNode;
  /** A press on the preview let go before it dragged, where it went down, in page pixels. */
  onTap?: (x: number, y: number) => void;
  /** In front of the character, such as what is stuck on a mirror's glass. Panned with the character when marked `data-preview-pan`. */
  children?: ReactNode;
  /**
   * Whether a drag up or down pans it, as it does unless told not to. The
   * augments stage's doesn't: its traces are drawn from where the character
   * stands, and a pan would leave them pointing at nothing.
   */
  pannable?: boolean;
  /**
   * Fits a drawing larger than its tile (a taur's lower body, a large icon) by
   * its tile, so its body stands the size and in the place any other does and
   * the rest runs out of the box. The augments stage's does: its traces land
   * on a taur's parts where they land on anyone's.
   */
  fitBody?: boolean;
};

const still = () => {};

/** Only Visuals has lists of styles, and it has a preview of its own. */
const NO_STYLES = {};

/**
 * The character preview every tab of character setup shows: the one drawing
 * the server makes of the character, turned by the page and stood on the
 * chosen background, as large as a whole-number scale fits the box. A loader
 * shows while a newer drawing is on its way.
 *
 * The character comes in the theme's own way, on the tab opening and for each
 * other character; see _portrait-arrival.scss.
 *
 * Dragging across it turns the character, a quarter per DRAG_STEP pixels, and
 * the wheel zooms it a whole step at a time, from 1x to twice the fit. A drag
 * that sets off up or down pans it instead, every way until the pointer lets
 * go, as far as brings any part of the character to the middle, unless it isn't
 * `pannable`. Double-clicking goes back to the fit, unpanned.
 */
export function CharacterPreview(props: Props) {
  const {
    width,
    height,
    motif = 'portrait',
    maxScale,
    overlay,
    onTap,
    children,
    pannable = true,
    fitBody,
  } = props;
  const { data } = useBackend<PreferencesMenuData>();
  const serverData = useServerPrefs();
  const drawing = data.character_preview;
  const box = useRef<HTMLDivElement>(null);
  const [size, setSize] = useState<[number, number]>();
  const [zoom, setZoom] = useState(0);
  // The fitted scale the drawing last had, which bounds the zoom.
  const fitScale = useRef(1);
  // The same pan for as long as the box is shown.
  const [pan] = useState(() => createPreviewPan(box));
  const turnBy = useSetAtom(turnPreviewBy);
  const gestures = usePreviewGestures(box, {
    onTurn: turnBy,
    onZoom: (steps) =>
      setZoom((value) => {
        const base = fitScale.current;
        // Stored within reach, so wheeling back always moves at once.
        return zoomedScale(base, value + steps) - base;
      }),
    onPanStart: pannable ? pan.start : still,
    onPan: pannable ? pan.move : still,
    onPanEnd: pannable ? pan.end : still,
    onTap,
  });

  useLayoutEffect(() => {
    const element = box.current;
    if (!element) {
      return;
    }
    // The same size draws nothing again: the observer's first word is the
    // size just measured, and it speaks again for moves that keep the size.
    const measure = () => {
      const width = element.clientWidth;
      const height = element.clientHeight;
      setSize((last) =>
        last?.[0] === width && last[1] === height ? last : [width, height],
      );
    };
    measure();
    if (typeof ResizeObserver === 'undefined') {
      return;
    }
    const observer = new ResizeObserver(measure);
    observer.observe(element);
    return () => observer.disconnect();
  }, []);

  // The club mirror has its own glass behind the portrait, with no tiled floor,
  // and the scan chamber its own grid. Their hidden background must not be
  // baked back into the emissive canvas.
  const tile =
    motif === 'club' || motif === 'chamber'
      ? undefined
      : serverData?.background_state?.tiles?.[
          data.character_preferences?.misc?.background_state
        ];
  const dark = useAtomValue(previewLightsOffAtom);
  const bloom = bloomSize(data.emissive_bloom);

  return (
    <div
      ref={box}
      className={`CharacterPreview CharacterPreview--${motif}`}
      style={{ width, height }}
      onDoubleClick={() => {
        pan.reset();
        setZoom(0);
      }}
      {...gestures}
    >
      {!!size &&
        (drawing ? (
          <DrawnCharacter
            drawing={drawing}
            width={size[0]}
            height={size[1]}
            tile={tile}
            zoom={zoom}
            fitScale={fitScale}
            pan={pan}
            dark={dark}
            bloom={bloom}
            maxScale={maxScale}
            fitBody={fitBody}
            overlay={overlay}
          />
        ) : (
          <>
            <PreviewBackground
              tile={tile}
              fit={previewFit(undefined, ...size, undefined, 0, maxScale)}
            />
            {dark && <PreviewDark />}
          </>
        ))}
      {children}
      {(!drawing || !!data.character_preview_pending) && <PreviewLoader />}
    </div>
  );
}

export function PreviewLoader() {
  return (
    <span className="CharacterPreview__drawing">
      <DiagnosticLoader
        size="compact"
        label={null}
        ariaLabel="Drawing your character"
      />
    </span>
  );
}

type DrawnCharacterProps = {
  drawing: CharacterPreviewDrawing;
  width: number;
  height: number;
  tile?: string;
  /** Whole steps added to the fitted scale. */
  zoom: number;
  /** Told the fitted scale, which bounds the zoom. */
  fitScale: RefObject<number>;
  /** Told the scale and how far it may pan, before the browser paints. */
  pan: PreviewPan;
  /** Whether the lights are off, so it shows what glows. */
  dark: boolean;
  /** How far what glows blooms with the lights off. */
  bloom: number;
  /** The largest scale the fit may take. */
  maxScale?: number;
  /** Fits a drawing larger than its tile by its tile; see Props. */
  fitBody?: boolean;
  /** Drawn over the character, in its arrival with it; see Props. */
  overlay?: (view: PreviewView) => ReactNode;
};

/**
 * The drawing facing the way the tabs have turned it, on its background. Each
 * character it shows comes in with the theme's arrival, once its drawing has
 * loaded: the arrival's wrapper and the sweep over it are made anew for it.
 * What a tab draws over the character arrives with it, and pans with it. What
 * it tries on is drawn where it stands, so it doesn't move under the pointer.
 */
function DrawnCharacter(props: DrawnCharacterProps) {
  const { width, height, tile, zoom, fitScale, pan, dark, bloom, maxScale } =
    props;
  const fitTo = props.fitBody ? previewBodyFit : previewFit;
  const shown = useShownPreview(props.drawing);
  const tried = useTriedLook(shown.preview, NO_STYLES);
  const turn = useAtomValue(previewTurnAtom);
  const dir = previewFacing(turn);
  const fit = fitTo(shown.preview, width, height, shown.bounds, zoom, maxScale);

  useLayoutEffect(() => {
    fitScale.current = fit.fitScale;
    pan.place(fit.scale, fit.panBounds);
  });

  return (
    <PreviewScene
      view={{
        shown: tried ?? shown,
        dir,
        scale: fit.scale,
        x: fit.x,
        y: fit.y,
        dark,
      }}
      tile={tile}
      bloom={bloom}
      overlay={props.overlay}
    />
  );
}

/** The same arrival, floor and lights for any placement of the drawing. */
export function PreviewScene(props: {
  view: PreviewView;
  tile?: string;
  bloom: number;
  overlay?: Props['overlay'];
}) {
  const { view, tile, bloom, overlay } = props;
  const arrival = useArrival(view.shown);
  const floor = useFloorTile(view.dark ? tile : undefined);

  return (
    <>
      <PreviewBackground tile={tile} fit={view} />
      {view.dark && <PreviewDark />}
      {!!view.shown.image && (
        <Fragment key={arrival}>
          <span className="CharacterPreview__arrival">
            <PreviewCanvas
              className="CharacterPreview__figure"
              {...view}
              bloom={bloom}
              floor={floor}
            />
            {overlay?.(view)}
          </span>
          <span className="CharacterPreview__sweep" />
        </Fragment>
      )}
    </>
  );
}

/** The background's tile, loaded, while it's wanted: the floor the bloom falls on with the lights off. */
function useFloorTile(tile: string | undefined) {
  const [floor, setFloor] = useState<HTMLImageElement>();
  useEffect(() => {
    setFloor(undefined);
    if (!tile) {
      return;
    }
    let current = true;
    const image = new Image();
    image.onload = () => current && setFloor(image);
    image.src = tile;
    return () => {
      current = false;
    };
  }, [tile]);
  return floor;
}

/**
 * The dark with the lights off, over the floor and under the character: the
 * floor keeps the light the character's unlit pixels keep, but for where the
 * bloom falls on it, which the character's canvas draws.
 */
function PreviewDark() {
  return (
    <span
      className="CharacterPreview__dark"
      style={{ backgroundColor: LIGHTS_OFF_SHADE }}
    />
  );
}

type PreviewBackgroundProps = {
  tile?: string;
  fit: Pick<PreviewView, 'x' | 'y' | 'scale'>;
};

/**
 * The background's tile repeated at the character's scale, one of them under
 * the character's own tile. It reaches a tile past the box above and to the
 * left, so a pan can move it by the pan less whole tiles, which looks the same
 * as the whole pan and never uncovers the box.
 */
function PreviewBackground(props: PreviewBackgroundProps) {
  const { tile, fit } = props;
  if (!tile) {
    return null;
  }
  const size = TILE * fit.scale;
  return (
    <span
      className="CharacterPreview__background"
      style={{
        top: `${-size}px`,
        left: `${-size}px`,
        backgroundImage: `url("${tile}")`,
        backgroundSize: `${size}px ${size}px`,
        backgroundPosition: `${fit.x - size / 2}px ${fit.y - size}px`,
      }}
    />
  );
}
