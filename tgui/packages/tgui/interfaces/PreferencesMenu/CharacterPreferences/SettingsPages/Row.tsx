// THIS IS AN APHELION UI FILE
import { memo, useRef } from 'react';
import { sendAct } from 'tgui/events/act';
import { Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import { features } from '../../preferences/features';
import {
  type FeatureChoicedServerData,
  type FeatureNumericData,
  FeatureValueInput,
} from '../../preferences/features/base';
import { FeatureDropdownInput } from '../../preferences/features/dropdowns';
import { RandomSetting } from '../../types';
import { useRandomToggleState } from '../../useRandomToggleState';
import { Helped } from '../Helped';
import { CopyButton } from '../Visuals/CopyButton';
import { isToggle, Randomize } from '../Visuals/Field';
import { Switch } from '../Visuals/Switch';
import { ChoiceInput, DroneNameInput, LineInput, SliderInput } from './inputs';
import type { SettingRow } from './rows';
import { usePicked } from './useDraft';

/** What the server's constant data says of a setting. */
export type Limits = Partial<
  FeatureChoicedServerData &
    FeatureNumericData & {
      maximum_length: number;
      /** For names. */
      can_randomize: boolean | number;
      prefixes: string[];
    }
>;

/** A setting in a box of its own, and what was typed of it on the page. */
export type Opened = { id: string; text?: string };

export type RowProps = {
  row: SettingRow;
  /** The label, with the character's name in it. */
  label: string;
  /** Before the label. */
  icon?: string;
  /** What it does. */
  help: string;
  value: unknown;
  limits?: Limits;
  placeholder?: string;
  slot: number;
  /** Opens its own box over the page. */
  onOpen?: (opened: Opened) => void;
  /** The search went here. */
  lit?: boolean;
  /** The switch it goes off with is off. */
  isOff?: boolean;
  /** The wheel goes through its dropdown while the pointer is on it. */
  byWheel?: boolean;
};

const NAME_LENGTH = 42;

const RANDOM_CHOICES = {
  choices: [
    RandomSetting.Disabled,
    RandomSetting.Enabled,
    RandomSetting.AntagOnly,
  ] as unknown as string[],
  display_names: {
    [RandomSetting.Disabled]: 'Do not randomise',
    [RandomSetting.Enabled]: 'Always randomise',
    [RandomSetting.AntagOnly]: 'Randomise when antagonist',
  },
};

export const limitsOf = (
  id: string,
  server?: Record<string, unknown> & { names?: { types: object } },
): Limits | undefined =>
  (server?.names?.types[id] ?? server?.[id]) as Limits | undefined;

type KeyProps = { icon: string; label: string; onClick: () => void };

export function RowKey({ icon, label, onClick }: KeyProps) {
  return (
    <button
      type="button"
      className="SettingRow__key"
      aria-label={label}
      title={label}
      onClick={onClick}
    >
      <Icon name={icon} />
    </button>
  );
}

function Label({
  label,
  icon,
  help,
}: Pick<RowProps, 'label' | 'icon' | 'help'>) {
  return (
    <span className="SettingRow__label">
      {icon && <Icon name={icon} />}
      <Helped help={help}>{label}</Helped>
    </span>
  );
}

/** One setting on a line of its own. */
export const Row = memo(function Row(props: RowProps) {
  const { row, label, limits, lit } = props;
  return (
    <div
      className={classes([
        'SettingRow',
        row.look === 'name' && 'SettingRow--name',
        lit && 'SettingRow--lit',
      ])}
      data-setting={row.id}
    >
      <RowInput {...props} />
      {/* Names go by "Random name". */}
      {limits?.can_randomize === undefined && <Randomize id={row.id} />}
      {row.keys?.map((key) => (
        <RowKey
          key={key.act}
          icon={key.icon}
          label={`${key.label}: ${label.toLowerCase()}`}
          onClick={() => sendAct(key.act)}
        />
      ))}
    </div>
  );
});

function RowInput(props: RowProps) {
  const { row, label, help, value, limits, placeholder, slot, byWheel } = props;
  const { id, look } = row;
  const box = useRef<HTMLDivElement>(null);
  const text = String(value ?? '');

  if (look === 'random') {
    return <RandomRow {...props} />;
  }
  if (look === 'menu') {
    return <MenuRow {...props} />;
  }
  if (look === 'long') {
    return <LongRow {...props} />;
  }
  if (isToggle(id)) {
    return <ToggleRow {...props} />;
  }

  let input = features[id] && (
    <FeatureValueInput
      shrink
      featureId={id}
      feature={features[id]}
      value={value}
    />
  );
  if (limits?.prefixes) {
    input = (
      <DroneNameInput
        id={id}
        label={label}
        value={text}
        slot={slot}
        prefixes={limits.prefixes}
      />
    );
  } else if (limits?.can_randomize !== undefined || limits?.maximum_length) {
    const isName = limits.can_randomize !== undefined;
    input = (
      <LineInput
        id={id}
        label={label}
        value={text}
        slot={slot}
        max={limits.maximum_length ?? NAME_LENGTH}
        mayRefuse={isName}
        placeholder={
          placeholder ??
          (isName ? undefined : `Up to ${limits.maximum_length} characters`)
        }
      />
    );
  } else if (look === 'slider' && limits?.maximum !== undefined) {
    input = (
      <SliderInput
        id={id}
        label={label}
        value={Number(value)}
        slot={slot}
        limits={limits as FeatureNumericData}
        step={row.step ?? 1}
      />
    );
  } else if (
    limits?.choices &&
    (row.keys ||
      !features[id] ||
      features[id].component === FeatureDropdownInput)
  ) {
    input = (
      <ChoiceInput
        id={id}
        value={value as string}
        slot={slot}
        choices={limits as FeatureChoicedServerData}
        wheelBox={byWheel ? box : undefined}
      />
    );
  }

  return (
    <>
      <Label label={label} help={help} />
      <div ref={box} className="SettingRow__input">
        {look === 'colour' && (
          <CopyButton
            text={text}
            title={`Copy ${text}`}
            label={text.toUpperCase()}
          />
        )}
        {input}
      </div>
      {!!limits?.can_randomize && (
        <RowKey
          icon="dice"
          label={`Roll a name: ${label.toLowerCase()}`}
          onClick={() => sendAct('randomize_name', { preference: id })}
        />
      )}
    </>
  );
}

function ToggleRow(props: RowProps) {
  const { row, label, icon, help, value, slot, isOff } = props;
  const [picked, pick] = usePicked(row.id, !!value, slot);
  const on = picked && !isOff;
  return (
    <Switch on={on} disabled={isOff} onToggle={() => pick(!on)}>
      <Label label={label} icon={icon} help={help} />
      <span className="SettingRow__value">{on ? 'On' : 'Off'}</span>
    </Switch>
  );
}

type OpenProps = Pick<RowProps, 'label' | 'help'> & {
  text: string;
  icon: string;
  isEmpty?: boolean;
  onClick: () => void;
};

/** A row that opens something. */
function OpenRow(props: OpenProps) {
  const { label, help, text, icon, isEmpty, onClick } = props;
  return (
    <button type="button" className="SettingRow__open" onClick={onClick}>
      <Label label={label} help={help} />
      <span
        className={classes([
          'SettingRow__value',
          isEmpty && 'SettingRow__value--empty',
        ])}
      >
        {text}
      </span>
      <Icon name={icon} />
    </button>
  );
}

function LongRow({ row, label, help, value, placeholder, onOpen }: RowProps) {
  const firstLine = String(value).split('\n')[0];
  return (
    <OpenRow
      label={label}
      help={help}
      text={firstLine || placeholder || 'Nothing yet'}
      icon="pen"
      isEmpty={!firstLine}
      onClick={() => onOpen?.({ id: row.id })}
    />
  );
}

/** The menu bellies have of their own. The server has no such setting while bellies are off. */
function MenuRow({ row, label, help, value }: RowProps) {
  if (value === undefined) {
    return (
      <>
        <Label label={label} help={help} />
        <span className="SettingRow__value SettingRow__value--empty">
          Bellies are off
        </span>
      </>
    );
  }
  return (
    <OpenRow
      label={label}
      help={help}
      text="Open"
      icon="chevron-right"
      isEmpty
      onClick={() => sendAct('open_belly_prefs', { preference: row.id })}
    />
  );
}

/** Whether something is random. For the body, also the dice on every other setting. */
function RandomRow({ row, label, help, value, slot }: RowProps) {
  const [asked, setAsked] = useRandomToggleState();
  const isBody = row.id === 'random_body';

  return (
    <>
      <Label label={label} help={help} />
      <div className="SettingRow__input">
        <ChoiceInput
          id={row.id}
          value={value as number}
          slot={slot}
          choices={RANDOM_CHOICES}
          onPick={
            row.id === 'random_species'
              ? (setting) =>
                  sendAct('set_random_preference', {
                    preference: 'species',
                    value: setting,
                  })
              : undefined
          }
        />
      </div>
      {isBody && asked && (
        <RowKey
          icon="check"
          label="Roll a new look now"
          onClick={() => {
            sendAct('randomize_character');
            setAsked(false);
          }}
        />
      )}
      {isBody && (
        <RowKey
          icon={asked ? 'xmark' : 'dice'}
          label={asked ? 'Put the dice away' : 'Roll a new look'}
          onClick={() => setAsked(!asked)}
        />
      )}
    </>
  );
}
