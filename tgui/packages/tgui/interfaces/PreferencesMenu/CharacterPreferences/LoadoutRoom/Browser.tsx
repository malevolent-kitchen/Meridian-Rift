// THIS IS AN APHELION UI FILE
import { useCallback, useMemo, useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Icon } from 'tgui-core/components';

import type { typePath } from '../loadout/base';
import {
  type CatalogueFile,
  chosenItems,
  type LoadoutData,
  listedCategories,
  loadoutId,
  withoutErp,
} from './catalogue';
import { ItemOptions } from './ItemOptions';
import { type ChosenItem, Selected } from './Selected';
import { Shelf } from './Shelf';

/** An item to scroll to. It's a new object each time, so asking twice scrolls twice. */
export type Target = { path: typePath };

/** The categories, the chosen items and the shelf of the open category. */
export function Browser({ file }: { file: CatalogueFile }) {
  const { act, data } = useBackend<LoadoutData>();
  const { ckey, is_donator, is_nova_star, erp_pref, nova_star_restrictions } =
    data;
  const categories = useMemo(
    () => (erp_pref ? file.loadout_tabs : withoutErp(file.loadout_tabs)),
    [file, erp_pref],
  );
  const [tab, setTab] = useState(categories[0].name);
  const [query, setQuery] = useState('');
  const [target, setTarget] = useState<Target>();
  const [changing, setChanging] = useState<typePath | null>(null);

  const listed = useMemo(
    () =>
      listedCategories(categories, {
        ckey,
        is_donator,
        is_nova_star,
        nova_star_restrictions,
      }),
    [categories, ckey, is_donator, is_nova_star, nova_star_restrictions],
  );
  const open = listed.find((category) => category.name === tab) ?? listed[0];
  const searching = query.length > 1;

  const chosen = chosenItems(data);
  const picks = useMemo<ChosenItem[]>(
    () =>
      categories.flatMap((category) =>
        category.contents
          .filter((item) => item.path in chosen)
          .map((item) => ({
            item,
            category,
            details: chosen[item.path],
            buttons: file.button_lists[item.buttons],
          })),
      ),
    [categories, chosen, file.button_lists],
  );
  const changed = picks.find(({ item }) => item.path === changing);
  // Another character may not have the item. Its box then stays closed once it's back.
  if (changing && !changed) {
    setChanging(null);
  }

  // If this function changes, React draws every selected item again.
  const openTab = useCallback((name: string, path?: typePath) => {
    setTab(name);
    setQuery('');
    setTarget(path ? { path } : undefined);
  }, []);

  return (
    <>
      <nav className="LoadoutRoom__tabs" aria-label="Kinds of items">
        {listed.map(({ name, category_icon }) => {
          const count = picks.filter(
            (pick) => pick.category.name === name,
          ).length;
          return (
            <button
              type="button"
              key={name}
              className="LoadoutRoom__tab"
              aria-pressed={!searching && name === open.name}
              onClick={() => openTab(name)}
            >
              {category_icon && <Icon name={category_icon} />}
              <span>{name}</span>
              {!!count && <b>{count}</b>}
            </button>
          );
        })}
      </nav>
      <Selected
        loadout={loadoutId(data)}
        picks={picks}
        onOpen={openTab}
        onChange={setChanging}
        onClear={() => act('clear_all_items')}
      />
      <Shelf
        categories={listed}
        open={open}
        query={query}
        setQuery={(value) => {
          setQuery(value);
          setTarget(undefined);
        }}
        target={target}
        chosen={chosen}
      />
      {changed && (
        <ItemOptions pick={changed} close={() => setChanging(null)} />
      )}
    </>
  );
}
