// THIS IS AN APHELION UI FILE
import { atom } from 'jotai';
import type { CSSProperties } from 'react';

/** A deleted character as the stage last showed it, on its way out of the airlock. */
export type Spaced = { picture: string; style: CSSProperties };

export const spacedAtom = atom<Spaced | null>(null);

/** The character on the stage. None while another page is open, or for a player who wants less motion. */
export function figureOnStage(): Spaced | null {
  const figure = document.querySelector<HTMLCanvasElement>(
    '.AnatomyPreview .CharacterPreview__figure',
  );
  if (!figure || matchMedia('(prefers-reduced-motion: reduce)').matches) {
    return null;
  }
  const { left, top, width, height } = figure.style;
  return { picture: figure.toDataURL(), style: { left, top, width, height } };
}
