// THIS IS AN APHELION UI FILE
import { memo, type ReactNode } from 'react';
import { sendAct } from 'tgui/events/act';
import { Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import type { FeatureChoicedServerData } from '../../preferences/features/base';
import { Helped } from '../Helped';
import { Randomize } from '../Visuals/Field';
import { CensorBars } from './CensorBars';
import { Chassis } from './Chassis';
import { Picture } from './Popup';
import { Portrait } from './Portrait';
import { Row, type RowProps } from './Row';
import type { SettingBlock, SettingRow, SettingSection } from './rows';
import { BubblePicker, SpeechPicture } from './Speech';
import { useDraft } from './useDraft';

/** What a row needs, by its setting. */
export type RowSource = (row: SettingRow) => RowProps;

type BlocksProps = { blocks: SettingBlock[]; propsOf: RowSource };

/** A page's rows, block under block. */
export function Blocks({ blocks, propsOf }: BlocksProps) {
  return blocks.map((block, index) => (
    <Block key={block.title ?? index} block={block} propsOf={propsOf} />
  ));
}

type BlockProps = { block: SettingBlock; propsOf: RowSource };

function Block({ block, propsOf }: BlockProps) {
  const { title, icon, layout, columns } = block;
  return (
    <>
      {title && (
        <h2 className="SettingsBlock__title">
          <Icon name={icon ?? ''} /> {title}
        </h2>
      )}
      <div
        className={classes([
          'SettingsBlock',
          layout && `SettingsBlock--${layout}`,
        ])}
      >
        {layout === 'portrait' && <Portrait scale={8} top={0} />}
        {layout === 'speech' && <SpeechPicture />}
        {columns.map((sections, column) => (
          <div key={column} className="SettingsBlock__column">
            {sections.map((section, index) => (
              <Section
                key={section.heading ?? index}
                section={section}
                propsOf={propsOf}
              />
            ))}
          </div>
        ))}
      </div>
    </>
  );
}

type SectionProps = { section: SettingSection; propsOf: RowSource };

// Preview replies can change the portrait or censor bars without changing any rows.
const Section = memo(function Section({ section, propsOf }: SectionProps) {
  const { heading, cyborgEditor, rows } = section;
  const area = rows.find((row) => row.look === 'area');
  const pictures = rows.filter((row) => row.look === 'picture');
  const bubble = rows.find((row) => row.look === 'bubble');
  const bars = rows.find((row) => row.look === 'bars');
  const drawn = [area, bubble, bars, ...pictures];
  const lines = rows.filter((row) => !drawn.includes(row));
  return (
    <section aria-label={heading}>
      {area ? (
        // Two pages have one in the same place. Each keeps its own text.
        <AreaInput key={area.id} {...propsOf(area)} />
      ) : (
        heading && (
          <Heading>
            <Helped help={bars?.does}>{heading}</Helped>
          </Heading>
        )
      )}
      {cyborgEditor && (
        <>
          <Chassis />
          <button
            type="button"
            className="SettingsBlock__editor"
            onClick={() => sendAct('open_cyborg_editor')}
          >
            <Icon name="robot" /> Open the cyborg editor
          </button>
        </>
      )}
      {pictures.length > 0 && (
        <div className="SettingsBlock__pictures">
          {pictures.map((row) => (
            <PictureCard key={row.id} {...propsOf(row)} />
          ))}
        </div>
      )}
      {lines.map((row) => (
        <Row key={row.id} {...propsOf(row)} />
      ))}
      {bubble && <BubblePicker {...propsOf(bubble)} />}
      {bars && <CensorBars {...propsOf(bars)} />}
    </section>
  );
});

export function Heading(props: { children: ReactNode; extra?: ReactNode }) {
  return (
    <header className="SettingsHeading">
      <h3>{props.children}</h3>
      {props.extra}
    </header>
  );
}

/** A text typed on the page itself, with a key to the bigger box. */
const AreaInput = memo(function AreaInput(props: RowProps) {
  const { row, label, help, value, limits, slot, lit, onOpen } = props;
  const max = limits?.maximum_length;
  const { text, type, commit } = useDraft({
    id: row.id,
    value: String(value),
    slot,
  });
  return (
    <>
      <Heading
        extra={
          <>
            <span>
              {text.length} / {max}
            </span>
            <Randomize id={row.id} />
            <button
              type="button"
              className="SettingRow__key"
              aria-label={`Open a bigger box: ${label.toLowerCase()}`}
              title="Open a bigger box"
              onClick={() => onOpen?.({ id: row.id, text })}
            >
              <Icon name="expand" />
            </button>
          </>
        }
      >
        <Helped help={help}>{label}</Helped>
      </Heading>
      <textarea
        className={classes(['SettingsText', lit && 'SettingRow--lit'])}
        data-setting={row.id}
        aria-label={label}
        value={text}
        maxLength={max}
        placeholder={row.does}
        onChange={(event) => type(event.target.value)}
        onBlur={commit}
      />
    </>
  );
});

const PictureCard = memo(function PictureCard(props: RowProps) {
  const { row, label, help, value, limits, lit, onOpen } = props;
  return (
    <button
      type="button"
      className={classes(['SettingsCard', lit && 'SettingRow--lit'])}
      data-setting={row.id}
      onClick={() => onOpen?.({ id: row.id })}
    >
      <Picture
        choice={String(value)}
        choices={limits as FeatureChoicedServerData}
      />
      <b>
        <Helped help={help}>{label}</Helped>
      </b>
      <span>{String(value)}</span>
    </button>
  );
});
