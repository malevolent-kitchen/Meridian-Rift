// THIS IS AN APHELION UI FILE
import { useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import type { Personality, PreferencesMenuData } from '../../types';
import { useServerPrefs } from '../../useServerPrefs';
import { askQuestions } from './questions';
import { Reason } from './Reason';

const LIST = new Intl.ListFormat('en');

/** Personalities as answers to questions, and below them what's pointed at or what the character's do. */
export function PersonalityTable() {
  const { act, data } = useBackend<PreferencesMenuData>();
  const serverData = useServerPrefs();
  const [pointed, setPointed] = useState<Personality>();

  if (!serverData) {
    return null;
  }

  const { personalities } = serverData.personality;
  const { max_personalities, selected_personalities } = data;
  const selected = personalities
    .filter(({ path }) => selected_personalities?.includes(path))
    .sort((first, second) => first.name.localeCompare(second.name));
  const full = max_personalities !== -1 && selected.length >= max_personalities;

  function reasonToNotSelect(personality: Personality) {
    if (selected.includes(personality)) {
      return;
    }
    const clash = selected.find((other) =>
      other.groups?.some((group) => personality.groups?.includes(group)),
    );
    if (clash) {
      return `You cannot select this personality with ${clash.name}.`;
    }
    if (full) {
      return 'You are at the maximum number of personalities.';
    }
  }

  return (
    <>
      <div
        className={classes([
          'PersonalityTable',
          'TraitPanel',
          full && 'TraitPanel--full',
        ])}
        onMouseLeave={() => setPointed(undefined)}
      >
        <header className="TraitPanel__head">
          <b>
            {selected.length
              ? `You are ${LIST.format(selected.map(({ name }) => name))}.`
              : 'You have no personality.'}
          </b>
          <span>
            {selected.length} /{' '}
            {max_personalities === -1 ? '∞' : max_personalities}
          </span>
          <button
            type="button"
            className="PersonalityTable__clear"
            disabled={!selected.length}
            onClick={() => act('clear_personalities')}
          >
            <Icon name="trash" />
            Clear
          </button>
        </header>
        {askQuestions(personalities).map(({ question, answers }) => (
          <div key={question} className="PersonalityTable__row">
            <span>{question}</span>
            {answers.map((personality) => {
              const refused = !!reasonToNotSelect(personality);
              return (
                <button
                  key={personality.path}
                  type="button"
                  className="PersonalityTable__answer"
                  aria-pressed={selected.includes(personality)}
                  aria-disabled={refused}
                  onClick={() =>
                    !refused &&
                    act('handle_personality', {
                      personality_type: personality.path,
                    })
                  }
                  onMouseEnter={() => setPointed(personality)}
                  onFocus={(event) =>
                    event.currentTarget.matches(':focus-visible') &&
                    setPointed(personality)
                  }
                >
                  <span className="TraitPanel__box" />
                  {personality.name}
                </button>
              );
            })}
          </div>
        ))}
      </div>

      <div className="TraitReadout TraitPanel">
        {!pointed && !selected.length && (
          <span className="TraitPanel__none">None</span>
        )}
        {pointed ? (
          <PersonalityDetails
            personality={pointed}
            reason={reasonToNotSelect(pointed)}
          />
        ) : (
          selected.map((personality) => (
            <div key={personality.path}>
              <h4>{personality.name}</h4>
              <Effects personality={personality} />
            </div>
          ))
        )}
      </div>
    </>
  );
}

function PersonalityDetails(props: {
  personality: Personality;
  reason?: string;
}) {
  const { personality, reason } = props;

  return (
    <div>
      <h4>{personality.name}</h4>
      <p className="TraitReadout__quote">{personality.description}</p>
      <Effects personality={personality} />
      {reason && <Reason>{reason}</Reason>}
    </div>
  );
}

function Effects(props: { personality: Personality }) {
  const {
    pos_gameplay_description,
    neg_gameplay_description,
    neut_gameplay_description,
  } = props.personality;

  return (
    <>
      {pos_gameplay_description && (
        <p className="TraitReadout__effect TraitReadout__effect--good">
          {pos_gameplay_description}
        </p>
      )}
      {neg_gameplay_description && (
        <p className="TraitReadout__effect TraitReadout__effect--bad">
          {neg_gameplay_description}
        </p>
      )}
      {neut_gameplay_description && (
        <p className="TraitReadout__effect TraitReadout__effect--mixed">
          {neut_gameplay_description}
        </p>
      )}
    </>
  );
}
