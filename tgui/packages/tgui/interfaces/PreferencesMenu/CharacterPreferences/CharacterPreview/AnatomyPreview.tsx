// THIS IS AN APHELION UI FILE
import { useAtom, useAtomValue, useSetAtom } from 'jotai';
import {
  createContext,
  type Dispatch,
  memo,
  type ReactNode,
  type SetStateAction,
  useContext,
  useMemo,
  useRef,
  useState,
} from 'react';
import { useBackend } from 'tgui/backend';
import { classes } from 'tgui-core/react';

import { bloomSize } from '../../../common/LightsOff';
import type { PreferencesMenuData } from '../../types';
import {
  regionBounds,
  regionsMask,
  regionUnder,
} from '../MarkingsRoom/regions';
import { SPRITE_DIRS } from '../SpeciesRegistry/constants';
import { type Part, type Target, targetId } from '../Visuals/anatomy';
import { keepDrawer } from '../Visuals/Drawer';
import { PreviewLoader, PreviewScene } from '.';
import {
  ANATOMY_BOX,
  anatomyFit,
  boxAround,
  directionFit,
  portraitEnd,
} from './anatomyFit';
import {
  facingBounds,
  PreviewCanvas,
  type PreviewView,
  previewFrameStyle,
  usePreviewImage,
  zoomedScale,
} from './drawing';
import { usePreviewGestures } from './gestures';
import { previewLightsOffAtom } from './lights';
import { PartHalo, pointedAtom, usePartMap, usePreviewParts } from './parts';
import { useTriedLook } from './tryOn';
import { previewFacing, previewTurnAtom, turnPreviewBy } from './turn';

type AnatomyState = {
  view?: PreviewView;
  facings?: ReturnType<typeof facingBounds>;
  fitScale: number;
  bloom: number;
  pending: boolean;
  setZoom: Dispatch<SetStateAction<number>>;
};

const Anatomy = createContext<AnatomyState | undefined>(undefined);

export const useAnatomyView = () => useContext(Anatomy)?.view;

/**
 * One image shared by the portrait, its pins and the four turn keys. Changes
 * to a label or a hovered style leave the placement and canvases untouched.
 */
export function AnatomyPreviewProvider(props: {
  head: boolean;
  children: ReactNode;
}) {
  const { head, children } = props;
  const { data } = useBackend<PreferencesMenuData>();
  const drawing = data.character_preview;
  const { species } = data.character_preferences.misc;
  // Visuals remounts for each slot and species, but its drawing arrives in
  // a separate update. A silicon job has no species and still owns its slot.
  const shown = usePreviewImage(
    drawing?.slot === data.active_slot &&
      (drawing.species === null || drawing.species === species)
      ? drawing
      : undefined,
  );
  const bloom = bloomSize(data.emissive_bloom);
  const pending = !!data.character_preview_pending;
  const dir = previewFacing(useAtomValue(previewTurnAtom));
  const dark = useAtomValue(previewLightsOffAtom);
  const headZoom = useState(0);
  const bodyZoom = useState(0);
  const [zoom, setZoom] = head ? headZoom : bodyZoom;

  const facings = useMemo(
    () =>
      shown &&
      facingBounds(shown.image, shown.preview, portraitEnd(shown.preview)),
    [shown],
  );

  const state = useMemo<AnatomyState>(() => {
    const display = { bloom, pending, setZoom };
    if (!shown) {
      return { ...display, fitScale: 1 };
    }
    const bounds = facings?.get(dir);
    const { fitScale, scale, x, y } = anatomyFit(
      shown.preview,
      head ? bounds?.head : bounds?.body,
      head,
      zoom,
    );
    const view = { shown, dir, dark, scale, x, y };
    return { ...display, view, fitScale, facings };
  }, [shown, facings, dir, dark, head, zoom, setZoom, bloom, pending]);

  return <Anatomy.Provider value={state}>{children}</Anatomy.Provider>;
}

const still = () => {};

type PreviewProps = {
  /** The character's preferences, to tell the styles it has. */
  values: Record<string, unknown>;
  /** Where a place on the character leads. */
  targetOf: (place: string) => Target | undefined;
  /** The part a guide runs to with nothing under the pointer. */
  marked?: Part;
  /** A click on one of its places, or beside them. */
  onPick: (place?: string) => void;
};

/**
 * The drawing turns and zooms with its pins. As on Augments, it cannot pan.
 * The part under the pointer glows, here or on its label. What another layer
 * is about gets brackets and its name, as a region in the hair editor does.
 */
export function AnatomyPreview(props: PreviewProps) {
  const { values, targetOf, marked, onPick } = props;
  const { view, fitScale, setZoom, bloom, pending } = useContext(Anatomy)!;
  const box = useRef<HTMLDivElement>(null);
  const frame = useRef<HTMLSpanElement>(null);
  const [over, setOver] = useState(false);
  const [pointed, setPointed] = useAtom(pointedAtom);
  const tried = useTriedLook(view?.shown.preview, values);
  const scene = view && tried ? { ...view, shown: tried } : view;
  const { parts, mapOf } = usePartMap(view, values);
  const lost = !!marked?.zone && !mapOf(marked.id);
  usePreviewParts(view, values, over || !!pointed || lost);

  const placeAt = (x: number, y: number) =>
    regionUnder(parts?.map, frame.current, x, y);
  const idOf = (place: string) => targetId(targetOf(place)) ?? '';
  const places =
    pointed && parts
      ? parts.map.zones.filter((it) => idOf(it) === pointed)
      : [];
  const target = places.length ? targetOf(places[0]) : undefined;
  const layer = typeof target === 'string';
  const mask = parts && regionsMask(parts.map, places);
  const bounds = layer && !tried && regionBounds(parts!.map, ...places);
  const lock = bounds && boxAround(view!, parts!.frames, bounds);
  const style =
    view &&
    parts &&
    previewFrameStyle(parts.frames, view.scale, view.x, view.y);

  const gestures = usePreviewGestures(box, {
    onTurn: useSetAtom(turnPreviewBy),
    onZoom: (steps) =>
      setZoom((value) => zoomedScale(fitScale, value + steps) - fitScale),
    onPanStart: still,
    onPan: still,
    onPanEnd: still,
    onTap: (x, y) => onPick(placeAt(x, y)),
  });

  return (
    <div
      ref={box}
      className={classes([
        'CharacterPreview',
        'AnatomyPreview',
        'CharacterPreview--chamber',
        over && !!mask && 'is-pointed',
        !!tried && 'is-trying',
      ])}
      style={ANATOMY_BOX}
      title={typeof target === 'object' ? target.label : undefined}
      onClick={keepDrawer}
      onDoubleClick={() => setZoom(0)}
      {...gestures}
      onPointerMove={(event) => {
        gestures.onPointerMove(event);
        // A held pointer is turning the character.
        if (!event.buttons) {
          setOver(true);
          setPointed(idOf(placeAt(event.clientX, event.clientY) ?? ''));
        }
      }}
      onPointerLeave={() => {
        setOver(false);
        setPointed('');
      }}
    >
      {scene && <PreviewScene view={scene} bloom={bloom} />}
      {style && <span ref={frame} className="AugStage__frame" style={style} />}
      {style && mask && !tried && (
        <PartHalo mask={mask} style={style} line={layer} />
      )}
      {lock && (
        <span
          className={classes([
            'AnatomyPreview__lock',
            // Under the wardrobe's keys there's no room for the name on top.
            lock.top < 60 && 'is-low',
          ])}
          style={lock}
        >
          <b>{pointed.toUpperCase()}</b>
        </span>
      )}
      {(!view || pending) && <PreviewLoader />}
    </div>
  );
}

const DIRECTIONS = [
  ['south', 'Front'],
  ['east', 'Right'],
  ['north', 'Back'],
  ['west', 'Left'],
] as const;

export const PreviewDirections = memo(function PreviewDirections() {
  const { view, facings } = useContext(Anatomy)!;
  const turn = useSetAtom(previewTurnAtom);
  const shown = view?.shown;
  // The keys show each facing's first frame. Only the large figure needs an
  // animation clock, and a turn only moves the active indicator.
  const keys = useMemo(() => {
    if (!shown?.image) {
      return [];
    }
    const { image, preview } = shown;
    const frame = { image, preview };
    return DIRECTIONS.map(([dir]) => ({
      dir,
      shown: frame,
      ...directionFit(preview, facings?.get(dir)?.body),
    }));
  }, [shown, facings]);

  return (
    <div
      className="PreviewDirections"
      role="group"
      aria-label="Character direction"
    >
      {DIRECTIONS.map(([dir, label], index) => (
        <button
          type="button"
          key={dir}
          title={label}
          aria-label={label}
          aria-pressed={view?.dir === dir}
          onClick={() => turn(SPRITE_DIRS.indexOf(dir))}
        >
          {keys[index] && <PreviewCanvas {...keys[index]} />}
        </button>
      ))}
    </div>
  );
});
