// THIS IS AN APHELION UI FILE
import { groupBy } from 'es-toolkit';

import type { typePath } from '../loadout/base';
import type { Category, Group, ShelfItem, TileItem } from './catalogue';

/** Where what sets an item apart can start: "Tie - Loose", "Tie (Black)", "Envirosuit Kit: Black". */
const CUTS = / \(| - |: |$/g;
/** What sets an item apart, in the rest of its name. */
const DIFFERENCE = /^ \((.+)\)$|^(?: -|:) (.+)$/;

const nameOf = ({ name }: ShelfItem) => name.trim().replace(/\s+/g, ' ');

/** The longest start that all the names share, if they have one: "Tie" for "Tie - Loose" and "Tie (Black)". */
function sharedName(items: ShelfItem[]) {
  const names = items.map(nameOf);
  const cutUp = names.map((name) =>
    Array.from(name.matchAll(CUTS), ({ index }) => name.slice(0, index)),
  );
  return cutUp[0].findLast((start) =>
    cutUp.every((starts) => starts.includes(start)),
  );
}

/** What sets an item apart from the rest of its stack: "Black" for "Tie (Black)". */
export function difference(item: ShelfItem, stack: string) {
  const name = nameOf(item);
  const found =
    name.startsWith(stack) && DIFFERENCE.exec(name.slice(stack.length));
  return found ? (found[1] ?? found[2]) : name;
}

/** Items with the same stack share a tile, where the first of them would be. */
function stackedTiles(items: ShelfItem[]): TileItem[] {
  const stacks = groupBy(items, ({ stack, path }) => stack ?? path);
  return Object.entries(stacks).map(([path, variants]) => {
    // A player may only get to see some of them.
    const shown = variants.find((item) => item.path === path) ?? variants[0];
    return variants.length > 1
      ? { ...shown, name: sharedName(variants) ?? shown.name, variants }
      : shown;
  });
}

/** A category's items by their group, in the order the groups first come up. */
export function shelfGroups({ name, contents }: Category): Group[] {
  const groups = groupBy(contents, (item) => item.group);
  return Object.entries(groups).map(([title, items]) => ({
    title,
    category: name,
    items: stackedTiles(items),
  }));
}

/** The stack an item is in. */
export function stackOf(path: typePath, groups: Group[]) {
  for (const { items } of groups) {
    const stack = items.find(({ variants }) =>
      variants?.some((variant) => variant.path === path),
    );
    if (stack) {
      return stack;
    }
  }
}
