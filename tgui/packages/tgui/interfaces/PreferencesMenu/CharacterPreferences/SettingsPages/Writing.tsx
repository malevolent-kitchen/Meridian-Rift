// THIS IS AN APHELION UI FILE
import { type ReactNode, useEffect, useState } from 'react';
import { Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import { Randomize } from '../Visuals/Field';
import { Heading, type RowSource } from './FormPage';
import { Row, type RowProps } from './Row';
import { DIRECTORY_SWITCH, type SettingSection } from './rows';
import { useDraft } from './useDraft';

type Props = {
  sections: SettingSection[];
  propsOf: RowSource;
  /** Whether the directory switch stands beside the advert. */
  hasDirectory: boolean;
  /** The text the search or a link in chat went to, a new one each time. */
  found?: { id: string };
};

/** The long texts: a list, and the one being written. */
export function Writing(props: Props) {
  const { sections, propsOf, hasDirectory, found } = props;
  const [picked, setPicked] = useState('character_ad');
  useEffect(() => {
    if (found) {
      setPicked(
        found.id === DIRECTORY_SWITCH.id ? 'character_ad' : found.id,
      );
    }
  }, [found]);

  const texts = sections.flatMap(({ rows }) => rows);
  const open = texts.find(({ id }) => id === picked) ?? texts[0];

  return (
    <div className="SettingsSheet SettingsWriting">
      <div className="SettingsWriting__list">
        {sections.map(({ heading, rows }) => (
          <section key={heading} aria-label={heading}>
            <Heading>{heading}</Heading>
            {rows.map((row) => {
              const { label, value } = propsOf(row);
              const text = String(value);
              return (
                <button
                  type="button"
                  key={row.id}
                  className="SettingsWriting__text"
                  aria-pressed={row === open}
                  onClick={() => setPicked(row.id)}
                >
                  <span>
                    <b>{label}</b>
                    {!!text && <span>{text.length}</span>}
                  </span>
                  {text ? (
                    <small>{text.split('\n')[0]}</small>
                  ) : (
                    <small className="SettingsWriting__none">Nothing yet</small>
                  )}
                </button>
              );
            })}
          </section>
        ))}
      </div>
      {open && (
        <Editor key={open.id} {...propsOf(open)}>
          {hasDirectory && open.id === 'character_ad' && (
            <Row {...propsOf(DIRECTORY_SWITCH)} icon="eye" />
          )}
        </Editor>
      )}
    </div>
  );
}

function Editor(props: RowProps & { children: ReactNode }) {
  const { row, label, value, limits, slot, lit, children } = props;
  const max = limits?.maximum_length;
  const { text, type, commit } = useDraft({
    id: row.id,
    value: String(value),
    slot,
  });
  return (
    <section className="SettingsWriting__editor" aria-label={label}>
      <Heading
        extra={
          <>
            <span>
              {text.length} / {max}
            </span>
            <Randomize id={row.id} />
          </>
        }
      >
        {label}
      </Heading>
      {row.does && (
        <p>
          <Icon name="eye" /> {row.does}
        </p>
      )}
      {children}
      <textarea
        className={classes(['SettingsText', lit && 'SettingRow--lit'])}
        data-setting={row.id}
        aria-label={label}
        value={text}
        maxLength={max}
        placeholder={row.placeholder}
        onChange={(event) => type(event.target.value)}
        onBlur={commit}
      />
    </section>
  );
}
