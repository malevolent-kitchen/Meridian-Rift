// THIS IS AN APHELION UI FILE
import { useSetAtom } from 'jotai';
import { useEffect, useLayoutEffect, useMemo, useRef } from 'react';

import { openListAtom } from '../CharacterPreview/tryOn';
import type { Chosen, Group, TileItem } from './catalogue';

/** The preference the loadout is saved in, which the server knows this list by. */
export const LOADOUT = 'loadout_lists';

/** How long the pointer rests on an item before the character tries it on, in ms. Crossing the tiles asks for nothing. */
const REST = 80;

/**
 * Has the character try on the item under the pointer, if it's one that shows.
 * The ones before and after it are drawn too, so the next one is there sooner.
 * The open stack's variants count as well.
 */
export function useTryOn(groups: Group[], chosen: Chosen, stack?: TileItem) {
  const setOpenList = useSetAtom(openListAtom);
  const paths = useMemo(
    () =>
      groups.flatMap(({ items }) =>
        items
          .flatMap((item) => (item === stack && item.variants) || item)
          .filter(({ worn }) => worn)
          .map(({ path }) => path),
      ),
    [groups, stack],
  );
  const pointed = useRef<string>(undefined);
  const picked = useRef<string>(undefined);
  /** What a click took off. It stays off while the pointer is still on it. */
  const removed = useRef<string>(undefined);
  const timer = useRef<ReturnType<typeof setTimeout>>(undefined);

  function update() {
    const at = pointed.current ? paths.indexOf(pointed.current) : -1;
    const path = paths[at];
    const near = path ? [path, paths[at + 1], paths[at - 1]] : [];
    setOpenList({
      preference: LOADOUT,
      pointed: path,
      // The one just picked stays on until the character is drawn in it.
      own: [path, picked.current].find((it) => it && it in chosen),
      near: near.filter((it) => it && !(it in chosen)),
    });
  }

  const latest = useRef(update);
  useLayoutEffect(() => {
    latest.current = update;
  });
  useEffect(update, [paths, Object.keys(chosen).join()]);
  useEffect(
    () => () => {
      clearTimeout(timer.current);
      setOpenList(null);
    },
    [],
  );

  return {
    /** The pointer went to this item, or off all of them. */
    point(path?: string) {
      if (path && path === removed.current) {
        return;
      }
      removed.current = undefined;
      if (path !== pointed.current) {
        pointed.current = path;
        clearTimeout(timer.current);
        timer.current = setTimeout(() => latest.current(), REST);
      }
    },
    /** This item was clicked, which puts it on or takes it off. */
    pick(path: string) {
      const off = path in chosen;
      removed.current = off ? path : undefined;
      picked.current = off ? undefined : path;
      pointed.current = picked.current;
      clearTimeout(timer.current);
      update();
    },
  };
}
