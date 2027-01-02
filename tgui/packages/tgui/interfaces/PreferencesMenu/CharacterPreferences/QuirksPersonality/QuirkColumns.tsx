// THIS IS AN APHELION UI FILE
import { pick } from 'es-toolkit';
import { memo, useRef, useState } from 'react';
import { flushSync } from 'react-dom';
import { useBackend } from 'tgui/backend';
import { Floating, Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';
import { createSearch } from 'tgui-core/string';

import { SearchBar } from '../../../common/SearchBar';
import { useRandomizing } from '../../randomization';
import type { PreferencesMenuData, Quirk } from '../../types';
import { usePreferencesData } from '../../usePreferencesData';
import { useServerPrefs } from '../../useServerPrefs';
import { getRandomization, PreferenceList } from '../MainPage';
import { Reason } from './Reason';
import { quirkBalance, reasonToNotAdd, reasonToNotRemove } from './rules';

const KINDS = [
  { name: 'Positive', holds: (quirk: Quirk) => quirk.value > 0 },
  { name: 'Neutral', holds: (quirk: Quirk) => quirk.value === 0 },
  { name: 'Negative', holds: (quirk: Quirk) => quirk.value < 0 },
];

const signed = (value: number) => (value > 0 ? `+${value}` : `${value}`);

/** The quirk whose row an event is on. */
const quirkAt = ({ target }: { target: EventTarget }) =>
  (target as Element).closest<HTMLElement>('.QuirkColumns__row')?.dataset.quirk;

/** Every quirk, ticked where the character has it, and below them what's pointed at or what they have. */
export function QuirkColumns() {
  const { act, data } = useBackend<PreferencesMenuData>();
  const serverData = useServerPrefs();
  const columns = useRef<HTMLDivElement>(null);
  const [query, setQuery] = useState('');
  const [pointed, setPointed] = useState<string>();
  const waiting = useRef(false);
  // A click shows at once, and stays until the server sends the quirks anew.
  const { selected_quirks: sent } = data;
  const [clicked, setClicked] = useState({ before: sent, after: sent });
  const selected = clicked.before === sent ? clicked.after : sent;

  if (!serverData) {
    return null;
  }

  const info = serverData.quirks;
  const quirks = Object.entries(info.quirk_info)
    .filter(([, quirk]) => !quirk.erp_quirk || data.erp_pref)
    .sort(([, first], [, second]) => first.name.localeCompare(second.name));
  const taken = quirks.filter(([key]) => selected.includes(key));
  const takenQuirks = taken.map(([, quirk]) => quirk);
  const kinds = KINDS.filter((kind) =>
    quirks.some(([, quirk]) => kind.holds(quirk)),
  );
  const matches = createSearch(
    query,
    (quirk: Quirk) => `${quirk.name} ${quirk.description}`,
  );

  function reasonAgainst(key: string, quirk: Quirk) {
    return selected.includes(key)
      ? reasonToNotRemove(quirk, info, data)
      : reasonToNotAdd(quirk, takenQuirks, info, data);
  }

  function toggle(key: string) {
    const quirk = info.quirk_info[key];
    if (waiting.current || reasonAgainst(key, quirk)) {
      return;
    }
    const has = selected.includes(key);
    setClicked({
      before: sent,
      after: has
        ? selected.filter((other) => other !== key)
        : selected.concat(key),
    });
    // The next click waits for the server to catch up.
    waiting.current = true;
    setTimeout(() => {
      waiting.current = false;
    }, 200);
    act(has ? 'remove_quirk' : 'give_quirk', { quirk: quirk.name });
  }

  /** Brings a taken quirk's row into view, wherever its list is scrolled to, and opens its settings if it has any. */
  function show(key: string) {
    flushSync(() => setQuery(''));
    const row = columns.current?.querySelector<HTMLElement>(
      `[data-quirk="${key}"]`,
    );
    const name = row?.querySelector('button');
    name?.focus();
    name?.animate([{ background: 'rgb(var(--aug-hot-rgb) / 0.6)' }, {}], 700);
    row?.querySelector<HTMLElement>('.QuirkColumns__setup')?.click();
  }

  const pointedQuirk = pointed && info.quirk_info[pointed];

  return (
    <>
      <div className="QuirkColumns__tools">
        <div className="QuirkColumns__search">
          <SearchBar
            query={query}
            onSearch={setQuery}
            placeholder="Search quirks..."
          />
        </div>
        {!!info.points_enabled && (
          <span>
            Quirk Balance <b>{quirkBalance(data)}</b>
          </span>
        )}
      </div>

      <div
        ref={columns}
        className={classes([
          'QuirkColumns',
          'TraitPanel',
          info.points_enabled && 'QuirkColumns--points',
        ])}
        onClick={(event) => {
          const name = (event.target as Element).closest(
            '.QuirkColumns__quirk',
          );
          const key = name && quirkAt(event);
          if (key) {
            toggle(key);
          }
        }}
        onFocus={(event) => {
          if (event.target.matches('.QuirkColumns__quirk:focus-visible')) {
            setPointed(quirkAt(event));
          }
        }}
        onMouseOver={(event) => {
          const key = quirkAt(event);
          if (key) {
            setPointed(key);
          }
        }}
        onMouseLeave={() => setPointed(undefined)}
      >
        {kinds.map((kind) => {
          const listed = quirks.filter(
            ([, quirk]) => kind.holds(quirk) && matches(quirk),
          );
          const count = takenQuirks.filter(kind.holds).length;
          const limited =
            kind.name === 'Positive' && info.max_positive_quirks !== -1;
          return (
            <section
              key={kind.name}
              className={classes([
                'QuirkColumns__column',
                limited &&
                  count >= info.max_positive_quirks &&
                  'TraitPanel--full',
              ])}
            >
              <header className="TraitPanel__head">
                <h3>{kind.name}</h3>
                <span>
                  {count}
                  {limited && ` / ${info.max_positive_quirks}`}
                </span>
              </header>
              <div className="QuirkColumns__list">
                {!listed.length && <p className="TraitPanel__none">No match</p>}
                {listed.map(([key, quirk]) => (
                  <QuirkRow
                    key={key}
                    quirkKey={key}
                    quirk={quirk}
                    taken={selected.includes(key)}
                    refused={!!reasonAgainst(key, quirk)}
                    points={!!info.points_enabled}
                  />
                ))}
              </div>
            </section>
          );
        })}
      </div>

      <div className="TraitReadout TraitPanel">
        {pointedQuirk ? (
          <QuirkDetails
            quirk={pointedQuirk}
            reason={reasonAgainst(pointed, pointedQuirk)}
          />
        ) : (
          kinds.map((kind) => (
            <div key={kind.name} className="TraitReadout__taken">
              {!takenQuirks.some(kind.holds) && (
                <span className="TraitPanel__none">None</span>
              )}
              {taken
                .filter(([, quirk]) => kind.holds(quirk))
                .map(([key, quirk]) => (
                  <button key={key} type="button" onClick={() => show(key)}>
                    <Icon name={quirk.icon} />
                    {quirk.name}
                  </button>
                ))}
            </div>
          ))
        )}
      </div>
    </>
  );
}

type QuirkRowProps = {
  quirkKey: string;
  quirk: Quirk;
  taken: boolean;
  /** Whether the server would refuse to give it or take it away. */
  refused: boolean;
  /** Whether quirks cost points, and show what they cost. */
  points: boolean;
};

/** The columns hear its clicks, so pointing at one quirk doesn't draw all the others again. */
const QuirkRow = memo(function QuirkRow(props: QuirkRowProps) {
  const { quirkKey, quirk, taken, refused, points } = props;
  const options = quirk.customization_options;

  return (
    <div className="QuirkColumns__row" data-quirk={quirkKey}>
      <button
        type="button"
        className={classes([
          'QuirkColumns__quirk',
          quirk.erp_quirk && 'QuirkColumns__quirk--erp',
        ])}
        aria-pressed={taken}
        aria-disabled={refused}
      >
        <span className="TraitPanel__box" />
        <span className="QuirkColumns__name">{quirk.name}</span>
        {points && (
          <span className="QuirkColumns__value">{signed(quirk.value)}</span>
        )}
        <Icon name={quirk.icon} />
      </button>
      {taken && !!options?.length && <QuirkSetup options={options} />}
    </div>
  );
});

/** Opens the settings a taken quirk brings. */
function QuirkSetup({ options }: { options: string[] }) {
  const serverData = useServerPrefs();
  const { character_preferences } = usePreferencesData();
  const randomizing = useRandomizing();
  const [open, setOpen] = useState(false);
  const preferences = pick(
    character_preferences.manually_rendered_features,
    options,
  );

  return (
    <Floating
      placement="bottom-end"
      contentClasses="QuirkSetup AugmentsRoom--augments"
      onOpenChange={setOpen}
      content={
        <PreferenceList
          preferences={preferences}
          randomizations={getRandomization(
            preferences,
            serverData,
            randomizing,
          )}
          maxHeight="250px"
        />
      }
    >
      <button
        type="button"
        className="QuirkColumns__setup"
        title="Settings"
        aria-label="Settings"
        aria-expanded={open}
      >
        <Icon name="gear" />
      </button>
    </Floating>
  );
}

function QuirkDetails(props: { quirk: Quirk; reason?: string }) {
  const { quirk, reason } = props;

  return (
    <div className="TraitReadout__quirk">
      <Icon name={quirk.icon} />
      <div>
        <h4>{quirk.name}</h4>
        <p>{quirk.description}</p>
        {reason && <Reason>{reason}</Reason>}
      </div>
    </div>
  );
}
