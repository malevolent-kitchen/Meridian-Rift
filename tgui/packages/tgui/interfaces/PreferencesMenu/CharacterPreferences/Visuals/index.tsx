// THIS IS AN APHELION UI FILE
import {
  type Dispatch,
  type ReactNode,
  type SetStateAction,
  useMemo,
  useState,
} from 'react';
import { useBackend } from 'tgui/backend';
import { Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import { createSetPreference, type PreferencesMenuData } from '../../types';
import { useServerPrefs } from '../../useServerPrefs';
import {
  AnatomyPreview,
  AnatomyPreviewProvider,
} from '../CharacterPreview/AnatomyPreview';
import type { PageName } from '../SettingsPages/rows';
import {
  anatomy,
  catalogFor,
  isChoice,
  isStyle,
  type Part,
  partFields,
  partWith,
  targetOn,
} from './anatomy';
import { LAYERS, type Layer } from './anchors';
import { FeatureMap } from './FeatureMap';
import { fieldName } from './Field';
import { FieldsDrawer } from './FieldsDrawer';
import { Finder } from './Finder';
import { LayerTabs } from './LayerTabs';
import { PreviewControls } from './PreviewControls';
import { VisualsProfile } from './Profile';
import { PartSettings } from './SettingsBar';
import { StyleDrawer } from './StyleDrawer';
import { PreloadPictures } from './StylePictures';
import { ADULT, FIND, MISMATCHED, MORE, NONE, OTHER } from './settings';
import { Wardrobe } from './Wardrobe';

const FIRST_SHOWN = 'feature_ears';

type Props = {
  opened: string | null;
  setOpened: Dispatch<SetStateAction<string | null>>;
  goTo: (id: string, page: PageName) => void;
};

export function Visuals({ opened, setOpened, goTo }: Props) {
  const { act, data } = useBackend<PreferencesMenuData>();
  const server = useServerPrefs();
  const prefs = data.character_preferences;
  const model = useMemo(() => anatomy(prefs, server), [prefs, server]);
  const layers = LAYERS.filter(
    (name) => name !== 'Anatomy' || ADULT in model.values,
  );
  const [picked, setLayer] = useState<Layer>('Body');
  // If ERP gets turned off while the Anatomy tab is open, show Body instead.
  const layer = layers.includes(picked) ? picked : 'Body';
  const [pinned, setPinned] = useState('');
  const [hidden, setHidden] = useState(false);
  // While a part is being added, the zone picked for it, or '' for all of them.
  const [addingTo, setAddingTo] = useState<string | null>(null);
  const [unfolding, setUnfolding] = useState(false);

  const worn = model.worn[layer];
  const spare = model.spare[layer];
  const selected =
    worn.find(({ id }) => id === pinned) ??
    worn.find(({ id }) => id === FIRST_SHOWN) ??
    worn[0];
  // Without mismatched parts to turn on, only the species' own parts that are off can be added.
  const canAdd =
    spare.length > 0 || (layer !== 'Anatomy' && MISMATCHED in model.values);
  const adding = addingTo !== null && canAdd;
  const zone =
    adding && spare.some((it) => it.zone === addingTo) ? addingTo : '';
  const openPart = opened ? partWith(model, opened) : undefined;
  const fitting = openPart && !openPart.on ? openPart.part : undefined;

  if (addingTo !== null && opened && !fitting) {
    setAddingTo(null);
  }
  // Or the labels a list covered would unfold once it closes.
  if (unfolding && opened && !adding) {
    setUnfolding(false);
  }

  function close() {
    setOpened(null);
    setAddingTo(null);
  }

  function goBack() {
    if (drawer) {
      setOpened(null);
    } else {
      setAddingTo(null);
    }
  }

  function show(next: Layer, part = '') {
    close();
    setUnfolding(false);
    setLayer(next);
    setPinned(part);
  }

  function jump(id: string) {
    const found = partWith(model, id);
    if (found) {
      setLayer(found.layer);
      setPinned(found.part.id);
    }
    setAddingTo(null);
    // All there is to open of a part that's off are its styles.
    setOpened(found && !found.on ? found.part.id : id);
  }

  function set(id: string, value: unknown) {
    createSetPreference(act, id)(value);
  }

  function select(part: Part) {
    if (spare.includes(part)) {
      setOpened(part.id);
    } else {
      setOpened(part.fields[0]);
      setAddingTo(null);
    }
    setPinned(part.id);
  }

  const targetOf = (place: string) =>
    adding ? undefined : targetOn(model, layer, place);

  function pick(place = '') {
    if (adding) {
      goBack();
      return;
    }
    const target = targetOf(place);
    if (typeof target === 'string') {
      show(target, partWith(model, place)?.part.id);
      return;
    }
    close();
    if (!target) {
      setPinned('');
    } else if (target !== openPart?.part) {
      select(target);
    }
  }

  function remove(part: Part) {
    if (part.toggle) {
      set(part.toggle, false);
    } else {
      set(part.id, NONE);
    }
  }

  function wear(part: Part, style: string) {
    if (part.removable && style === NONE) {
      remove(part);
      return;
    }
    // The server only takes a part's style once the part is on.
    if (part.toggle && !model.values[part.toggle]) {
      set(part.toggle, true);
    }
    set(part.id, style);
    setPinned(part.id);
    setAddingTo(null);
  }

  function drawerFor(id: string) {
    const catalog = catalogFor(server, id);
    const part = openPart?.part;
    const name = catalog?.name ?? fieldName(id);
    if (!isChoice(catalog)) {
      return (
        <FieldsDrawer
          model={model}
          section={part?.label ?? 'Character'}
          title={name}
          ids={[id]}
          open={setOpened}
          close={goBack}
        />
      );
    }
    const main = part?.id === id;
    return (
      <StyleDrawer
        key={id}
        model={model}
        id={id}
        section={part?.label ?? name}
        title={(main || !part) && isStyle(model, id, catalog) ? 'Style' : name}
        catalog={catalog}
        current={fitting ? NONE : String(model.values[id])}
        onPick={(style) => (main ? wear(part, style) : set(id, style))}
        inBar={!!part && partFields(part).visible.includes(id)}
        back={adding ? goBack : undefined}
        close={goBack}
      />
    );
  }

  let drawer: ReactNode = null;
  if (opened === FIND) {
    drawer = <Finder model={model} pick={jump} goTo={goTo} close={goBack} />;
  } else if (opened && (fitting || model.editable.has(opened))) {
    drawer = drawerFor(opened);
  } else if (opened === OTHER || (opened === MORE && selected)) {
    const other = opened === OTHER;
    drawer = (
      <FieldsDrawer
        model={model}
        section={other ? 'Character' : selected.label}
        title={other ? 'Other settings' : 'More settings'}
        ids={other ? model.other : partFields(selected).more}
        open={setOpened}
        close={goBack}
      />
    );
  }

  // While the drawer is about something else, like the clothes, no line runs to it.
  const marked = !drawer || openPart || opened === MORE ? selected : undefined;

  let bar: ReactNode;
  if (fitting) {
    bar = <span>Pick a style.</span>;
  } else if (adding) {
    let hint = 'Pick a part.';
    if (!spare.length) {
      hint = model.values[MISMATCHED]
        ? 'Nothing left to add here.'
        : 'Turn on mismatched parts below for those of other species.';
    }
    bar = <span>{hint}</span>;
  } else if (selected) {
    bar = (
      <PartSettings
        model={model}
        parts={worn}
        selected={selected}
        open={setOpened}
        openMore={() => setOpened(MORE)}
      />
    );
  } else if (layer === 'Anatomy' && !model.values[ADULT]) {
    bar = <span>Adult parts are off. Turn them on below.</span>;
  } else {
    bar = <span>Nothing here yet.</span>;
  }

  return (
    <AnatomyPreviewProvider head={layer === 'Head'}>
      {/* If the pictures load first, the character preview appears later. */}
      {!!data.character_preview && <PreloadPictures model={model} />}
      <LayerTabs label="Layer" layers={layers} layer={layer} onPick={show} />
      <div
        className={classes([
          'Visuals__stage',
          drawer && 'is-open',
          adding && 'is-adding',
          unfolding && 'is-unfolding',
        ])}
        onKeyDown={(event) => {
          if (event.key === 'Escape' && (drawer || adding)) {
            event.stopPropagation();
            goBack();
          }
        }}
        onClick={({ currentTarget, target }) => {
          // The bar has the selected part's settings, and the card the switch that allows more to add.
          // A menu they open is outside the page.
          const place = target as Element;
          const used =
            !currentTarget.contains(place) ||
            place.closest('button, .Visuals__bar, .VisualsProfile');
          if (used) {
            return;
          }
          if (!adding) {
            setPinned('');
          } else if (!drawer) {
            setAddingTo(null);
          }
        }}
      >
        <AnatomyPreview
          values={model.values}
          targetOf={targetOf}
          marked={drawer || hidden || adding ? undefined : marked}
          onPick={pick}
        />
        <div className="ch-over" aria-hidden="true">
          {['tl', 'tr', 'bl', 'br'].map((corner) => (
            <span key={corner} className={`brk c-${corner}`} />
          ))}
        </div>
        <Wardrobe model={model} open={setOpened} />
        {!drawer && (!adding || spare.length > 0) && (
          <button
            type="button"
            className="Visuals__action left"
            onClick={() => (adding ? setAddingTo('') : setHidden(!hidden))}
          >
            {!adding && <Icon name={hidden ? 'eye-slash' : 'eye'} />}
            {adding ? zone || 'All parts' : `${hidden ? 'Show' : 'Hide'} lines`}
          </button>
        )}
        {!drawer && canAdd && (
          <button
            type="button"
            className="Visuals__action right"
            onClick={() => {
              setAddingTo(adding ? null : '');
              setUnfolding(true);
            }}
          >
            <Icon name={adding ? 'xmark' : 'plus'} />
            {adding ? 'Done' : 'Add part'}
          </button>
        )}
        <FeatureMap
          key={`${layer}-${adding}`}
          parts={fitting ? [...worn, fitting] : adding ? spare : worn}
          selected={fitting ?? (adding ? undefined : marked)}
          values={model.values}
          adding={adding && !fitting}
          zone={fitting ? '' : zone}
          hidden={hidden}
          covered={!!drawer}
          targetOf={targetOf}
          onZone={setAddingTo}
          onSelect={select}
          onRemove={remove}
        />
        <div className="Visuals__bar">{bar}</div>
        <PreviewControls />
        {model.other.length > 0 && (
          <button
            type="button"
            className="Visuals__other"
            onClick={() => setOpened(OTHER)}
          >
            Other settings <Icon name="chevron-right" />
          </button>
        )}
        {drawer}
        <VisualsProfile model={model} onPalette={jump} />
      </div>
    </AnatomyPreviewProvider>
  );
}
