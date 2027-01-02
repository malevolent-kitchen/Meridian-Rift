// THIS IS AN APHELION UI FILE
import {
  useDeferredValue,
  useEffect,
  useLayoutEffect,
  useMemo,
  useRef,
  useState,
} from 'react';
import { flushSync } from 'react-dom';
import { useBackend } from 'tgui/backend';
import { Icon } from 'tgui-core/components';
import { createSearch } from 'tgui-core/string';

import type { Target } from './Browser';
import {
  type Category,
  type Chosen,
  type Group,
  maximumOf,
  type ShelfItem,
  type TileItem,
} from './catalogue';
import { TileGroup } from './Tiles';
import { useTryOn } from './tryOn';
import { useWornPictures } from './useWornPictures';
import { shelfGroups, stackOf } from './variants';

/** A group counts as the one in view from this far above its heading. */
const HEADING_SLACK = 40;

/** An opening tray scrolls into view up to this variant, the last of three rows. */
const LAST_IN_VIEW = 20;

type Place = { clientX: number; clientY: number };
const placeOf = ({ clientX, clientY }: Place) => `${clientX} ${clientY}`;

type Props = {
  categories: Category[];
  open: Category;
  query: string;
  setQuery: (query: string) => void;
  /** An item to scroll to. */
  target?: Target;
  chosen: Chosen;
};

/** The open category's items, or what a search finds in all of them. */
export function Shelf(props: Props) {
  const { categories, open, query, setQuery, target, chosen } = props;
  const [worn, setWorn] = useState(false);
  const deferred = useDeferredValue(query);
  // One letter still shows the open category. Keep its tile blocks intact.
  const wanted = deferred.length > 1 ? deferred : '';
  const searching = !!wanted;
  const sections = useMemo(() => shelfGroups(open), [open]);
  const results = useMemo(() => {
    if (!wanted) {
      return;
    }
    const matches = createSearch(wanted, (item: ShelfItem) => item.name);
    return categories
      .map(({ name, contents }) => ({
        title: name,
        category: name,
        items: contents.filter(matches),
      }))
      .filter((group) => group.items.length);
  }, [categories, wanted]);

  const maximum = maximumOf(open);
  const limit = !searching && maximum > 1 && `Pick up to ${maximum}`;
  const bodyClass = useWornPictures(categories, worn);

  return (
    <section
      className="LoadoutRoom__shelf"
      aria-label={searching ? 'Search results' : open.name}
    >
      <header className="LoadoutRoom__shelfHead">
        <h2>{searching ? 'Search results' : open.name}</h2>
        <span>{worn && !bodyClass ? 'Loading worn pictures' : limit}</span>
        <div
          className="LoadoutRoom__views"
          role="group"
          aria-label="Show each item as"
        >
          <button
            type="button"
            aria-pressed={!worn}
            onClick={() => setWorn(false)}
          >
            Item
          </button>
          <button
            type="button"
            aria-pressed={worn}
            onClick={() => setWorn(true)}
          >
            Worn
          </button>
        </div>
        <label className="LoadoutRoom__search">
          <Icon name="magnifying-glass" />
          <input
            type="search"
            value={query}
            placeholder="Search for an item..."
            aria-label="Search for an item"
            onChange={(event) => setQuery(event.target.value)}
          />
        </label>
      </header>
      {/* A new list for each category and search, so each starts at its top. */}
      <Groups
        key={searching ? `search ${wanted}` : open.name}
        groups={results ?? sections}
        searching={searching}
        bodyClass={bodyClass}
        target={searching ? undefined : target}
        chosen={chosen}
      />
    </section>
  );
}

type GroupsProps = {
  groups: Group[];
  searching: boolean;
  /** The bare body to draw the clothes on, for the worn view. */
  bodyClass?: string;
  target?: Target;
  chosen: Chosen;
};

function Groups(props: GroupsProps) {
  const { groups, searching, bodyClass, target, chosen } = props;
  const { act } = useBackend();
  const list = useRef<HTMLDivElement>(null);
  const [stack, setStack] = useState<TileItem>();
  const [shownTarget, setShownTarget] = useState<Target>();
  // An item that's asked for shows among its stack's variants.
  if (target !== shownTarget) {
    setShownTarget(target);
    setStack(target && stackOf(target.path, groups));
  }
  const { point, pick } = useTryOn(groups, chosen, stack);
  const [inView, setInView] = useState(0);
  // The last groups can't scroll up to the top, so a jump says itself where it went.
  const jumpedTo = useRef(-1);
  /** Where a click opened or closed a tray. Another tile may be under the pointer then, which didn't go there. */
  const movedAt = useRef<string>(undefined);

  function jump(index: number) {
    const shelf = list.current!;
    shelf.scrollTop = (shelf.children[index] as HTMLElement).offsetTop;
    jumpedTo.current = shelf.scrollTop;
    setInView(index);
  }

  function onScroll() {
    const shelf = list.current!;
    const top = shelf.scrollTop;
    if (top === jumpedTo.current) {
      return;
    }
    jumpedTo.current = -1;
    let index = shelf.children.length - 1;
    while (
      index > 0 &&
      (shelf.children[index] as HTMLElement).offsetTop > top + HEADING_SLACK
    ) {
      index--;
    }
    setInView(Math.max(0, index));
  }

  /** The tile an event is on. */
  const tileAt = ({ target }: { target: EventTarget }) =>
    (target as Element).closest<HTMLButtonElement>('.LoadoutRoom__tile');

  /** Opens a stack, or closes the open one. What was clicked stays in place as far as the list can scroll. */
  function showStack(
    next: TileItem | undefined,
    clicked: Element,
    place?: Place,
  ) {
    movedAt.current = place && placeOf(place);
    const top = clicked.getBoundingClientRect().top;
    flushSync(() => setStack(next));
    const shelf = list.current!;
    shelf.scrollTop += clicked.getBoundingClientRect().top - top;
    const variants = shelf.querySelectorAll(
      '.LoadoutRoom__tray .LoadoutRoom__tile',
    );
    const last = variants[LAST_IN_VIEW] ?? variants[variants.length - 1];
    last?.scrollIntoView({ block: 'nearest' });
  }

  function onClick(event: Place & { target: EventTarget }) {
    const tile = tileAt(event);
    if (!tile) {
      return;
    }
    const path = tile.value;
    if (tile.matches('.LoadoutRoom__stack')) {
      const clicked = stackOf(path, groups);
      showStack(clicked === stack ? undefined : clicked, tile, event);
    } else {
      pick(path);
      act('select_item', { path, deselect: path in chosen });
    }
  }

  useEffect(() => {
    if (!stack) {
      return;
    }
    function onKey({ key }: KeyboardEvent) {
      if (key === 'Escape') {
        const tile = list.current!.querySelector<HTMLButtonElement>(
          '.LoadoutRoom__stack[aria-expanded="true"]',
        )!;
        tile.focus({ preventScroll: true });
        showStack(undefined, tile);
      }
    }
    // Not on the press: the rows would move before the click, and it would miss.
    function onOutside(event: MouseEvent) {
      const clicked = event.target as Element;
      if (!clicked.closest('.LoadoutRoom__tray, .LoadoutRoom__stack')) {
        showStack(undefined, clicked, event);
      }
    }
    window.addEventListener('keydown', onKey);
    document.addEventListener('click', onOutside, true);
    return () => {
      window.removeEventListener('keydown', onKey);
      document.removeEventListener('click', onOutside, true);
    };
  }, [stack]);

  useLayoutEffect(() => {
    if (target) {
      const tile = list.current!.querySelector(
        `.LoadoutRoom__tile:not(.LoadoutRoom__stack)[value="${target.path}"]`,
      );
      tile?.scrollIntoView({ block: 'center' });
    }
  }, [target]);

  return (
    <>
      {groups.length > 1 && (
        <div className="LoadoutRoom__jumps">
          {groups.map(({ title }, index) => (
            <button
              type="button"
              key={title}
              aria-pressed={index === inView}
              onClick={() => jump(index)}
            >
              {title}
            </button>
          ))}
        </div>
      )}
      <div
        className="LoadoutRoom__items"
        ref={list}
        onScroll={onScroll}
        onClick={onClick}
        onPointerOver={(event) => {
          if (placeOf(event) !== movedAt.current) {
            point(tileAt(event)?.value);
          }
        }}
        onPointerLeave={() => point(undefined)}
      >
        {groups.map((group) => (
          <TileGroup
            key={group.title}
            group={group}
            headed={searching || groups.length > 1}
            stack={stack}
            bodyClass={bodyClass}
            chosen={chosen}
          />
        ))}
        {!groups.length && (
          <p className="LoadoutRoom__none">Nothing has that name.</p>
        )}
      </div>
    </>
  );
}
