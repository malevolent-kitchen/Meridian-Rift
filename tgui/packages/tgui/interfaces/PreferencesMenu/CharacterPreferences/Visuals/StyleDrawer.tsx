// THIS IS AN APHELION UI FILE
import { chunk } from 'es-toolkit';
import { useSetAtom } from 'jotai';
import {
  memo,
  type ReactNode,
  useEffect,
  useLayoutEffect,
  useMemo,
  useRef,
  useState,
} from 'react';
import { useBackend } from 'tgui/backend';
import { Button, Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';
import { createSearch } from 'tgui-core/string';

import type { PreferencesMenuData } from '../../types';
import { openListAtom } from '../CharacterPreview/tryOn';
import { Muscles } from '../Muscles';
import { choiceName } from '../SettingsPages/inputs';
import { type Anatomy, type Catalog, choicesOf } from './anatomy';
import { Drawer, DrawerSearch } from './Drawer';
import { Control, Randomize } from './Field';
import {
  type Pictures,
  StylePictures,
  StyleTints,
  useStylePictures,
} from './StylePictures';
import { NONE } from './settings';

/** How the choices are laid out: pictures side by side, or names one under the other. The heights are in the stylesheet too. */
const TILES = { columns: 3, height: 76 };
const WIDE_TILES = { columns: 2, height: 76 };
const ROWS = { columns: 1, height: 34 };
/** About the height of the list. This much of it is made at a time, as it comes into view. */
const BLOCK = 450;
/** Lines over the current choice as the list opens. */
const LINES_OVER = 1;
/** A list longer than this has a search. */
const SHORT = 10;
/** How many styles before and after the one pointed at the character has on hand. */
const NEAR = 6;

/** The styles a player can draw for themselves, by what the sprite editor calls them. */
const DRAWABLE: Record<string, string> = {
  hairstyle_name: 'hair',
  facial_style_name: 'facial_hair',
};

function layoutOf(pictures?: Pictures) {
  if (!pictures) {
    return ROWS;
  }
  return pictures.wide ? WIDE_TILES : TILES;
}

/** This style, then those before and after it, nearest first. */
function stylesNear(style: string, styles: string[]) {
  const at = styles.indexOf(style);
  const near = [style];
  for (let step = 1; step <= NEAR; step++) {
    near.push(styles[at + step], styles[at - step]);
  }
  return near.filter((it) => it !== undefined);
}

type StyleDrawerProps = {
  model: Anatomy;
  id: string;
  /** The part or the like it's for. */
  section: string;
  title: string;
  catalog: Catalog;
  /** What it has now: None for a part that's off. */
  current: string;
  onPick: (style: string) => void;
  /** The bar shows it too, with its dice. */
  inBar?: boolean;
  /** Goes back to the parts that can be added. */
  back?: () => void;
  close: () => void;
};

/** Every choice of a setting, as pictures if they have any. The character tries on the one under the pointer. It stays open for the next pick. */
export function StyleDrawer(props: StyleDrawerProps) {
  const { model, id, section, title, catalog, current, onPick } = props;
  const { act, data } = useBackend<PreferencesMenuData>();
  const { gender } = data.character_preferences.misc;
  const taur = model.values.feature_taur;
  const [query, setQuery] = useState('');
  const [pointed, setPointed] = useState<string>();
  const setOpenList = useSetAtom(openListAtom);
  const list = useRef<HTMLDivElement>(null);
  const pictures = useStylePictures(id, catalog);

  const { columns, height } = layoutOf(pictures);
  const lines = Math.ceil(BLOCK / height);
  const styles = useMemo(
    () => choicesOf(id, catalog, gender, taur),
    [id, catalog, gender, taur],
  );
  const found = useMemo(() => {
    const matches = createSearch(query, (style: string) =>
      choiceName(style, catalog),
    );
    return query ? styles.filter(matches) : styles;
  }, [catalog, styles, query]);
  const blocks = useMemo(
    () => chunk(found, lines * columns),
    [found, lines, columns],
  );
  const shown = pointed ?? current;

  // Blocks out of view are empty, so where the current one is comes from its number.
  const line = Math.floor(styles.indexOf(current) / columns) - LINES_OVER;
  const top = Math.max(0, line);
  const first = Math.floor(top / lines);
  useLayoutEffect(() => {
    list.current!.scrollTop = query ? 0 : top * height;
  }, [query]);

  useEffect(() => {
    act('open_style_list', { preference: id });
    return () => {
      act('open_style_list');
      setOpenList(null);
    };
  }, [id]);
  useEffect(() => {
    setOpenList({ preference: id, pointed, near: stylesNear(shown, found) });
  }, [id, pointed, shown, found]);
  useEffect(() => {
    // The arrows' one has come. A later click of theirs may still be on its way.
    if (pointed === current) {
      setPointed(undefined);
    }
  }, [current]);

  /** Picks the next or previous choice, round the ends, and brings it into view. */
  function step(by: 1 | -1) {
    const at = found.indexOf(shown);
    const next = found.at((at < 0 && by < 0 ? by : at + by) % found.length);
    if (next === undefined || next === shown) {
      return;
    }
    setPointed(next);
    onPick(next);
    const rows = list.current!;
    const row = Math.floor(found.indexOf(next) / columns) * height;
    const last = row + height - rows.clientHeight;
    rows.scrollTop = Math.min(row, Math.max(rows.scrollTop, last));
  }

  /** The choice an event is on. */
  const choiceAt = ({ target }: { target: EventTarget }) =>
    (target as HTMLElement).closest('button')?.value;

  const target = DRAWABLE[id];
  // Hair has its colour in the bar. Clothes have no bar of their own.
  const colour = model.clothes.includes(id)
    ? catalog.supplemental_feature
    : undefined;

  return (
    <Drawer
      section={section}
      title={title}
      back={props.back}
      close={props.close}
    >
      {catalog.pictures && <StyleTints model={model} id={id} />}
      {styles.length > SHORT && (
        <DrawerSearch placeholder="Search styles" onSearch={setQuery} />
      )}
      <div
        ref={list}
        className="Visuals__rows"
        role="listbox"
        aria-label={`${section}: ${title}`}
        onClick={(event) => {
          const style = choiceAt(event);
          if (style && style !== current) {
            onPick(style);
          }
        }}
        onPointerOver={(event) => {
          const style = choiceAt(event);
          setPointed(style);
        }}
        onPointerLeave={() => setPointed(undefined)}
      >
        {blocks.map((block, index) => (
          <StyleBlock
            key={index}
            inView={index === first || index === first + 1}
            styles={block}
            catalog={catalog}
            pictures={pictures}
            current={block.includes(current) ? current : undefined}
          />
        ))}
        {!blocks.length && <div className="fly-none">No matching styles</div>}
      </div>
      <div className="Visuals__tools">
        {target && !!data.allow_custom_sprite_editing && (
          <Button
            icon="paintbrush"
            onClick={() => act('open_custom_sprite_editor', { target })}
          >
            Draw your own
          </Button>
        )}
        {!props.inBar && <Randomize id={id} />}
        {colour && colour in model.values && (
          <Control id={colour} model={model} />
        )}
        {id === 'body_type' && (
          <Muscles character_preferences={data.character_preferences} />
        )}
      </div>
      <div className="Visuals__current">
        <button type="button" aria-label="Previous" onClick={() => step(-1)}>
          <Icon name="chevron-left" />
        </button>
        <span>{choiceName(shown, catalog)}</span>
        <button type="button" aria-label="Next" onClick={() => step(1)}>
          <Icon name="chevron-right" />
        </button>
      </div>
    </Drawer>
  );
}

type BlockProps = {
  /** Whether the list opens on it. */
  inView: boolean;
  styles: string[];
  catalog: Catalog;
  pictures?: Pictures;
  /** The current style, if it's one of these. */
  current?: string;
};

/** Some of the choices. They're made when they first come near the view. */
const StyleBlock = memo(function StyleBlock(props: BlockProps) {
  const { styles, catalog, pictures, current } = props;
  const { to_hex: tones } = catalog;
  const { columns, height } = layoutOf(pictures);
  const box = useRef<HTMLDivElement>(null);
  const [seen, setSeen] = useState(props.inView);

  useEffect(() => {
    const block = box.current!;
    const watcher = new IntersectionObserver(
      (entries) => {
        if (entries.some(({ isIntersecting }) => isIntersecting)) {
          setSeen(true);
        }
      },
      { root: block.parentElement, rootMargin: '100% 0px' },
    );
    watcher.observe(block);
    return () => watcher.disconnect();
  }, []);

  const shown = seen ? styles : [];
  const found = shown.map((style) =>
    style === NONE ? undefined : pictures?.find(style),
  );

  return (
    <div
      ref={box}
      className={classes([
        'Visuals__block',
        pictures && 'Visuals__tiles',
        pictures?.wide && 'is-wide',
      ])}
      role="presentation"
      style={{ height: Math.ceil(styles.length / columns) * height }}
    >
      {shown.map((style, index) => {
        const name = choiceName(style, catalog);
        const choice = {
          type: 'button',
          role: 'option',
          value: style,
          'aria-selected': style === current,
        } as const;
        const check = style === current && <Icon name="check" />;
        if (!pictures) {
          return (
            <button {...choice} key={style} className="Visuals__row">
              {tones && <i style={{ backgroundColor: tones[style].value }} />}
              <span className="Visuals__name">{name}</span>
              {check}
            </button>
          );
        }
        let noPicture: ReactNode;
        if (style === NONE) {
          noPicture = <Icon name="ban" />;
        } else if (!found[index]) {
          noPicture = <small>{name}</small>;
        }
        return (
          <button
            {...choice}
            key={style}
            className="Visuals__tile"
            title={name}
          >
            {noPicture}
            {check}
          </button>
        );
      })}
      {pictures && <StylePictures pictures={pictures} found={found} />}
    </div>
  );
});
