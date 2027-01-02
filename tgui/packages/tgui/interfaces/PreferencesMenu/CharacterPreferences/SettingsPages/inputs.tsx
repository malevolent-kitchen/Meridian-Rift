// THIS IS AN APHELION UI FILE
import type { KeyboardEvent, RefObject } from 'react';
import { Dropdown } from 'tgui-core/components';
import { capitalizeFirst } from 'tgui-core/string';

import type {
  FeatureChoicedServerData,
  FeatureNumericData,
} from '../../preferences/features/base';
import { generateOptions } from '../../preferences/features/dropdowns';
import { useDraft, useLastSent, usePicked } from './useDraft';
import { useWheelChoice } from './useWheelChoice';

type InputProps<T> = {
  id: string;
  label: string;
  value: T;
  slot: number;
};

type LineProps = InputProps<string> & {
  max?: number;
  placeholder?: string;
  mayRefuse?: boolean;
  complete?: (text: string) => string | undefined;
};

export function LineInput(props: LineProps) {
  const { label, max, placeholder } = props;
  const { text, type, commit, revert } = useDraft(props);

  function onKeyDown(event: KeyboardEvent<HTMLInputElement>) {
    if (event.key === 'Escape') {
      revert();
    }
    if (event.key === 'Enter') {
      event.currentTarget.blur();
    }
  }

  return (
    <input
      className="SettingRow__text"
      aria-label={label}
      value={text}
      maxLength={max}
      placeholder={placeholder}
      spellCheck={false}
      onChange={(event) => type(event.target.value)}
      onBlur={commit}
      onKeyDown={onKeyDown}
    />
  );
}

type ChoiceProps = Omit<InputProps<string | number>, 'label'> & {
  choices: FeatureChoicedServerData;
  /** For a setting that isn't saved like the others. */
  onPick?: (choice: string | number) => void;
  /** The wheel goes through them while the pointer is on this. */
  wheelBox?: RefObject<HTMLElement | null>;
};

/** Choices that stand for nothing in particular. They're written in grey, like the switches that are off. */
const NOTHING = [
  'No',
  'None',
  'Default',
  'Random',
  'Unset',
  'Do not randomise',
];

/** What the player reads for a choice. */
export const choiceName = (
  value: unknown,
  choices?: Partial<FeatureChoicedServerData>,
) => capitalizeFirst(choices?.display_names?.[String(value)] ?? String(value));

export function ChoiceInput(props: ChoiceProps) {
  const { id, value, slot, choices, onPick, wheelBox } = props;
  const [picked, pick] = usePicked(id, value, slot, onPick);
  const shown = useWheelChoice(wheelBox, choices.choices, picked, pick);
  // Numbers have no name of their own, and the list wants one.
  const names =
    choices.display_names ??
    (typeof choices.choices[0] === 'number'
      ? Object.fromEntries(
          choices.choices.map((choice) => [choice, String(choice)]),
        )
      : undefined);
  const long = choices.choices.length > 10;
  const name = choiceName(shown, choices);
  return (
    <Dropdown
      className={NOTHING.includes(name) ? 'is-nothing' : undefined}
      width="100%"
      options={generateOptions({ ...choices, display_names: names })}
      selected={shown as string}
      displayText={name}
      searchInput={long}
      styledInput={long}
      onSelected={pick}
    />
  );
}

type SliderProps = InputProps<number> & {
  limits: FeatureNumericData;
  step: number;
};

export function SliderInput(props: SliderProps) {
  const { id, label, value, slot, limits, step } = props;
  const [picked, pick, setPicked] = usePicked(id, value, slot);
  const sent = useLastSent(value, slot);

  function commit() {
    if (picked !== sent.current) {
      sent.current = picked;
      pick(picked);
    }
  }

  return (
    <>
      <input
        type="range"
        className="SettingRow__slider"
        aria-label={label}
        min={limits.minimum}
        max={limits.maximum}
        step={step}
        value={picked}
        onChange={(event) => setPicked(Number(event.target.value))}
        onPointerUp={commit}
        onKeyUp={commit}
      />
      <b>{Number(picked.toFixed(2))}</b>
    </>
  );
}

type DroneProps = InputProps<string> & { prefixes: string[] };

/** A drone's name: one of the server's prefixes, and three digits. */
export function DroneNameInput(props: DroneProps) {
  const { id, label, slot, value, prefixes } = props;
  const name = value || `${prefixes[0]}-001`;
  const [prefix, digits = ''] = name.split('-');
  return (
    <>
      <ChoiceInput
        id={id}
        value={name}
        slot={slot}
        choices={{
          choices: prefixes.map((other) => `${other}-${digits}`),
          display_names: Object.fromEntries(
            prefixes.map((other) => [`${other}-${digits}`, other]),
          ),
        }}
      />
      <LineInput
        id={id}
        label={`${label}: number`}
        value={digits}
        slot={slot}
        max={3}
        mayRefuse
        complete={(text) =>
          /^\d*$/.test(text) ? `${prefix}-${text.padStart(3, '0')}` : undefined
        }
      />
    </>
  );
}
