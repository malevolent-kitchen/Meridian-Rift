// THIS IS AN APHELION UI FILE
import { afterEach, expect, it, mock } from 'bun:test';
import { act, cleanup, render } from '@testing-library/react';

import { gameDataAtom, store } from '../../../../events/store';
import { CheckboxInput } from '../../preferences/features/base';
import { RandomSetting, type ServerData } from '../../types';
import { ServerPrefs } from '../../useServerPrefs';
import type { RowProps } from './Row';
import type { SettingRow } from './rows';

// Webpack's require.context loads the features, which bun can't.
mock.module('../../preferences/features', () => ({
  features: { green_pin: { name: 'Pin', component: CheckboxInput } },
}));
const { Row } = await import('./Row');
const { Blocks } = await import('./FormPage');
const { Writing } = await import('./Writing');

const LIMITS: Record<string, RowProps['limits']> = {
  general_record: { maximum_length: 4096 },
  flavor_text: { maximum_length: 4096 },
  custom_taste: { maximum_length: 64 },
  clown_name: { can_randomize: 1 },
};
const VALUES: Record<string, unknown> = { green_pin: 1 };
const server = {
  random: {
    defaults: {
      green_pin: 3,
      general_record: 3,
      flavor_text: 3,
      custom_taste: 3,
      clown_name: 3,
    },
  },
} as unknown as ServerData;

const propsOf = (row: SettingRow): RowProps => ({
  row,
  label: row.id,
  help: '',
  value: VALUES[row.id] ?? '',
  limits: LIMITS[row.id],
  slot: 1,
});
const row = (id: string, look?: SettingRow['look']): SettingRow => ({
  id,
  label: id,
  look,
});

const saved = store.get(gameDataAtom);
afterEach(() => {
  cleanup();
  store.set(gameDataAtom, saved);
});

function send(random_body: RandomSetting) {
  store.set(gameDataAtom, {
    active_slot: 1,
    character_preferences: {
      non_contextual: { random_body },
      randomization_overrides: {},
    },
  });
}

it('shows dice for each eligible row when only the random body setting changes', () => {
  const area = { columns: [[{ rows: [row('flavor_text', 'area')] }]] };
  const texts = [{ heading: 'Texts', rows: [row('general_record')] }];
  send(RandomSetting.Disabled);
  const { container } = render(
    <ServerPrefs.Provider value={server}>
      <Row {...propsOf(row('custom_taste'))} />
      <Row {...propsOf(row('green_pin'))} />
      <Row {...propsOf(row('general_record', 'long'))} />
      <Blocks blocks={[area]} propsOf={propsOf} />
      <Writing sections={texts} propsOf={propsOf} hasDirectory={false} />
      <Row {...propsOf(row('clown_name', 'name'))} />
    </ServerPrefs.Provider>,
  );
  expect(container.querySelector('.fa-dice-d20')).toBeNull();
  act(() => send(RandomSetting.Enabled));
  for (const selector of [
    '[data-setting="custom_taste"]',
    '[data-setting="green_pin"]',
    '.SettingRow[data-setting="general_record"]',
    '.SettingsBlock',
    '.SettingsWriting',
  ]) {
    expect(container.querySelectorAll(`${selector} .fa-dice-d20`)).toHaveLength(
      1,
    );
  }
  // Names use the separate Random name setting.
  expect(
    container.querySelector('[data-setting="clown_name"] .fa-dice-d20'),
  ).toBeNull();
});
