// THIS IS AN APHELION UI FILE
import { isEqual } from 'es-toolkit';
import { atom, useAtomValue } from 'jotai';
import { useEffect, useRef, useState } from 'react';
import { useBackend } from 'tgui/backend';
import { gameDataAtom, store } from 'tgui/events/store';

import type {
  CharacterPreviewDrawing,
  CharacterPreviewTried,
  PreferencesMenuData,
} from '../../types';
import { NONE } from '../Visuals/settings';
import { loadPreview, type ShownPreview } from './drawing';

type OpenList = {
  preference: string;
  /** The style under the pointer, or the one the arrows went to. */
  pointed?: string;
  /** What the character has on of the list already, where that isn't the value of its preference. */
  own?: string;
  /** The styles to have drawn before the pointer gets to them, the first one first. */
  near: string[];
};

/** The list of styles that's open. */
export const openListAtom = atom<OpenList | null>(null);

/**
 * The character in the style pointed at in the open list, or undefined while
 * it isn't trying one on. The server draws the styles near it ahead of time.
 * What it has drawn stays good until something else about the character changes.
 */
export function useTriedLook(
  worn: CharacterPreviewDrawing | undefined,
  values: Record<string, unknown>,
) {
  const { act } = useBackend<PreferencesMenuData>();
  const open = useAtomValue(openListAtom);
  // A closed list's stays until the character is drawn in the style picked from it.
  const [list, setList] = useState<string>();
  if (open && open.preference !== list) {
    setList(open.preference);
  }
  const over = `${worn?.look} ${list}`;
  const [tried, setTried] = useState<{
    over?: string;
    looks: Record<string, ShownPreview>;
  }>({ looks: {} });
  const looks = tried.over === over ? tried.looks : {};
  const asked = useRef<{ over?: string; styles: string[] }>({ styles: [] });
  const [last, setLast] = useState<string>();

  // The server leaves out the style of a part that's off.
  const own = open?.own ?? (list && String(values[list] ?? NONE));

  useEffect(() => {
    let current = true;
    let heard: CharacterPreviewTried | undefined;
    async function hear() {
      const { character_preview_tried: answer }: Partial<PreferencesMenuData> =
        store.get(gameDataAtom);
      if (
        !worn ||
        !answer ||
        answer === heard ||
        answer.look !== worn.look ||
        answer.preference !== list
      ) {
        return;
      }
      heard = answer;
      const { id, species, slot } = worn;
      const loaded = await Promise.all(
        Object.entries(answer.looks).map(async ([style, frames]) => [
          style,
          await loadPreview({ ...frames, id, species, slot }),
        ]),
      );
      if (current) {
        setTried((had) => ({
          over,
          looks: {
            ...(had.over === over && had.looks),
            ...Object.fromEntries(loaded.filter(([, look]) => look)),
          },
        }));
      }
    }
    hear();
    // Two answers can come before the page renders again.
    const unsubscribe = store.sub(gameDataAtom, hear);
    return () => {
      current = false;
      unsubscribe();
    };
  }, [over]);

  const missing =
    open?.near.filter((style) => style !== own && !looks[style]) ?? [];
  useEffect(() => {
    if (!worn) {
      return;
    }
    // The server forgets what it still had to draw when it's asked for others, and when the list closes.
    if (asked.current.over !== over || !open) {
      asked.current = { over, styles: [] };
    }
    if (missing.some((style) => !asked.current.styles.includes(style))) {
      asked.current.styles = missing;
      act('try_styles', { styles: missing });
    }
  }, [over, !open, missing.join()]);

  // The last one stays until the next has come.
  let shown = last;
  const pointed = open?.pointed ?? own;
  if (pointed === own || (pointed && looks[pointed])) {
    shown = pointed;
  }
  if (shown !== last) {
    setLast(shown);
  }
  const look = shown === undefined ? undefined : looks[shown];
  // One that was picked stays until the character is drawn in it. Heights can share a drawing, and move its rows.
  const isWorn =
    look?.preview.name === worn?.name &&
    isEqual(look?.preview.rows, worn?.rows);
  return isWorn ? undefined : look;
}
