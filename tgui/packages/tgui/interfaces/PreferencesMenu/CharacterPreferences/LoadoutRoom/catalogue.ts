// THIS IS AN APHELION UI FILE
import type { BooleanLike } from 'tgui-core/react';

import {
  type CatalogueRef,
  createCatalogueLoader,
} from '../../../common/catalogue';
import type {
  LoadoutCategory,
  LoadoutItem,
  LoadoutManagerData,
  typePath,
} from '../loadout/base';
import type { LoadoutButton } from '../loadout/ModifyPanel';

export type ShelfItem = Omit<LoadoutItem, 'buttons'> & {
  erp_item?: BooleanLike;
  /** Which of the file's lists of buttons it has. */
  buttons: number;
  /** Whether the worn sheet has a sprite of it. */
  worn?: BooleanLike;
  /** The items with the same one share a tile. It's the path of the item that tile shows. */
  stack?: typePath;
};

export type Category = Omit<LoadoutCategory, 'contents'> & {
  contents: ShelfItem[];
};

export type CatalogueFile = {
  version: number;
  loadout_tabs: Category[];
  button_lists: LoadoutButton[][];
};

export type LoadoutData = LoadoutManagerData & {
  /** Where the catalogue is. Sent once the page has asked for it. */
  loadout_catalogue?: CatalogueRef;
  loadout_can_undo?: BooleanLike;
  /** The item that Paste adds. If the player renamed the item, the name is the player's name for the item. */
  loadout_copied?: { path: typePath; name: string };
};

export const { useShownCatalogue, useCatalogueFile, isShownCatalogue } =
  createCatalogueLoader<CatalogueFile>(unpackCatalogue);

/** Restore icons and tooltips once per build, before any category is filtered. */
export function unpackCatalogue(
  file: CatalogueFile & {
    icons?: string[];
    info_lists?: NonNullable<ShelfItem['information']>[];
  },
) {
  const { icons, info_lists } = file;
  if (icons && info_lists) {
    for (const { contents } of file.loadout_tabs) {
      for (const item of contents) {
        if (typeof item.icon === 'number') {
          item.icon = icons[item.icon];
        }
        if (typeof item.information === 'number') {
          item.information = info_lists[item.information];
        }
      }
    }
    delete file.icons;
    delete file.info_lists;
  }
  return file;
}

/** What's chosen, by path, with what was changed about each item. */
export type Chosen = Record<typePath, Record<string, string> | []>;

const EMPTY_CHOSEN: Chosen = {};

/** The chosen items. With none the server sends an empty list, or the word "Default". */
export function chosenItems(data: LoadoutData): Chosen {
  const { loadout } = data.character_preferences.misc.loadout_lists;
  return typeof loadout === 'object' && !Array.isArray(loadout)
    ? (loadout as unknown as Chosen)
    : EMPTY_CHOSEN;
}

/** Tells the worn loadout from the character's others, and from other characters' ones. */
export const loadoutId = (data: LoadoutData) =>
  `${data.active_slot} ${data.character_preferences.misc.loadout_index}`;

/** How many items of a category fit in a loadout. The server only says it in words, "(3 allowed)". */
export const maximumOf = (category: Category) =>
  Number(/\d+/.exec(category.category_info ?? '')?.[0] ?? 1);

/** The categories and items that aren't for ERP. */
export const withoutErp = (categories: Category[]) =>
  categories
    .filter((category) => !category.erp_category)
    .map((category) => ({
      ...category,
      contents: category.contents.filter((item) => !item.erp_item),
    }));

/** What decides which items a player gets to see. */
export type Access = Pick<
  LoadoutData,
  'ckey' | 'is_donator' | 'is_nova_star' | 'nova_star_restrictions'
>;

function isListed(item: ShelfItem, access: Access) {
  return (
    (!item.ckey_whitelist || item.ckey_whitelist.includes(access.ckey)) &&
    (!item.donator_only || !!access.is_donator) &&
    (!item.nova_stars_only ||
      !access.nova_star_restrictions ||
      !!access.is_nova_star)
  );
}

/** The categories and items this player gets to see. */
export const listedCategories = (categories: Category[], access: Access) =>
  categories.map((category) => ({
    ...category,
    contents: category.contents.filter((item) => isListed(item, access)),
  }));

/** A tile on the shelf. One with variants is a stack: one of them, under the name they share. */
export type TileItem = ShelfItem & { variants?: ShelfItem[] };

/** Items under one heading. */
export type Group = {
  title: string;
  /** The category they're all in. */
  category: string;
  items: TileItem[];
};

/** The class of an item's worn sprite: its path with dashes, as the server names them. */
export const wornClass = (item: ShelfItem) =>
  `loadout_worn32x32 ${item.path.replaceAll('/', '-')}`;
