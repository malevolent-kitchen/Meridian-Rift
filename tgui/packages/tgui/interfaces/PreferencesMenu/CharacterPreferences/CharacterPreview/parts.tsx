// THIS IS AN APHELION UI FILE
import { atom, useAtomValue, useSetAtom } from 'jotai';
import { type CSSProperties, useEffect, useRef } from 'react';
import { useBackend } from 'tgui/backend';
import { classes } from 'tgui-core/react';

import type { CharacterPreviewParts, PreferencesMenuData } from '../../types';
import type { FrameRegions } from '../MarkingsRoom/regions';
import type { SpriteDir } from '../SpeciesRegistry/constants';
import { loadImage, type PreviewView, readFacings } from './drawing';

type Values = Record<string, unknown>;

/** What's under the pointer, on the character or by its label or tab: a part by its main preference, or a layer by its name. */
export const pointedAtom = atom('');

const readPartsAtom = atom<{
  parts: CharacterPreviewParts;
  facings: ReturnType<typeof partFacings>;
}>();
/** The character's preferences in the look those are the parts of. */
const placedAtom = atom<Values>({});

/** Which part each pixel is, for every facing. */
function partFacings(image: HTMLImageElement, parts: CharacterPreviewParts) {
  const { width, height } = parts;
  const facings = new Map<SpriteDir, FrameRegions>();
  readFacings(image, parts, (dir, pixels) => {
    const index = new Uint8Array(width * height);
    for (let at = 0; at < index.length; at++) {
      if (pixels[at * 4 + 3]) {
        index[at] = Math.round(pixels[at * 4] / 8);
      }
    }
    facings.set(dir, { width, height, zones: parts.parts, index });
  });
  return facings;
}

export type PartMap = { frames: CharacterPreviewParts; map: FrameRegions };

/**
 * Where the character's parts are in a view, by the preferences that style
 * them: all of them (`parts`), once the page has those of the drawing, or one
 * (`mapOf`), which stays where it was for as long as it keeps its style.
 */
export function usePartMap(view: PreviewView | undefined, values: Values) {
  const { data } = useBackend<PreferencesMenuData>();
  const frames = data.character_preview_parts;
  const read = useAtomValue(readPartsAtom);
  const placed = useAtomValue(placedAtom);
  const map =
    view && read?.parts === frames ? read?.facings.get(view.dir) : undefined;
  const known: PartMap | undefined = frames && map && { frames, map };
  const current = view?.shown.preview.id === data.character_preview_parts_for;
  return {
    parts: current ? known : undefined,
    mapOf: (id: string) =>
      current || placed[id] === values[id] ? known : undefined,
  };
}

/** Asks for the parts of each drawing once, when they're wanted, and reads what the server sends. */
export function usePreviewParts(
  view: PreviewView | undefined,
  values: Values,
  wanted: boolean,
) {
  const { act, data } = useBackend<PreferencesMenuData>();
  const parts = data.character_preview_parts;
  const drawn = data.character_preview_parts_for;
  const id = view?.shown.preview.id;
  const setRead = useSetAtom(readPartsAtom);
  const setPlaced = useSetAtom(placedAtom);
  const asked = useRef<number>(undefined);

  useEffect(() => {
    if (wanted && id !== undefined && id !== drawn && id !== asked.current) {
      asked.current = id;
      act('character_preview_parts', { id, have: parts?.key });
    }
  }, [wanted, id]);

  useEffect(() => {
    setPlaced(id === drawn ? values : {});
  }, [drawn]);

  useEffect(() => {
    if (!parts) {
      return;
    }
    let current = true;
    loadImage(parts.image).then((image) => {
      if (current && image) {
        setRead({ parts, facings: partFacings(image, parts) });
      }
    });
    return () => {
      current = false;
    };
  }, [parts]);
}

/** The glow round a part of the character, or a thin line: its own shape (a mask from regions.ts) with that on, then cut away. */
export function PartHalo(props: {
  mask: string;
  style: CSSProperties;
  line?: boolean;
}) {
  const shape = `url(${props.mask})`;
  const around = `linear-gradient(#000 0 0), ${shape}`;
  return (
    <span
      className={classes([
        'AugStage__halo',
        props.line && 'AugStage__halo--line',
      ])}
      data-preview-pan=""
      style={{ ...props.style, maskImage: around, WebkitMaskImage: around }}
    >
      <span
        className="AugStage__haloZone"
        style={{ maskImage: shape, WebkitMaskImage: shape }}
      />
    </span>
  );
}
