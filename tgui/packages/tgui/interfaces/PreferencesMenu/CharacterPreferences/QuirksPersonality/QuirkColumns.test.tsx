// THIS IS AN APHELION UI FILE
import { afterEach, expect, it, mock, spyOn } from 'bun:test';
import { cleanup, fireEvent, render } from '@testing-library/react';
import * as acts from 'tgui/events/act';
import { gameDataAtom, store } from 'tgui/events/store';

import type { ServerData } from '../../types';
import { ServerPrefs } from '../../useServerPrefs';

// Webpack's require.context loads the features, which bun can't.
mock.module('../../preferences/features', () => ({ features: {} }));
const { QuirkColumns } = await import('./QuirkColumns');

const quirk = (name: string, erp_quirk: boolean) => ({
  name,
  erp_quirk,
  description: `What ${name} does`,
  icon: 'star',
  value: 0,
});
const server = {
  quirks: {
    quirk_info: {
      foodie: quirk('Foodie', false),
      picked: quirk('Picked', true),
      other: quirk('Other', true),
    },
    quirk_blacklist: [],
    max_positive_quirks: -1,
    points_enabled: false,
  },
} as unknown as ServerData;

const page = () => (
  <ServerPrefs.Provider value={server}>
    <QuirkColumns />
  </ServerPrefs.Provider>
);

const saved = store.get(gameDataAtom);
afterEach(() => {
  cleanup();
  store.set(gameDataAtom, saved);
});

it('lists no adult quirk with ERP off, not even one the character has', () => {
  const listed = (erp_pref: number) => {
    store.set(gameDataAtom, {
      erp_pref,
      selected_quirks: ['picked'],
      species_disallowed_quirks: [],
      quirks_balance: 0,
    });
    const { container } = render(page());
    const names = [...container.querySelectorAll('.QuirkColumns__name')].map(
      (name) => name.textContent,
    );
    cleanup();
    return names;
  };
  expect(listed(0)).toEqual(['Foodie']);
  expect(listed(1)).toEqual(['Foodie', 'Other', 'Picked']);
});

it('ticks a clicked quirk at once, until the server says what the character has', () => {
  const sent = spyOn(acts, 'sendAct').mockImplementation(() => {});
  const quirks = {
    erp_pref: 0,
    selected_quirks: [] as string[],
    species_disallowed_quirks: [],
    quirks_balance: 0,
  };
  store.set(gameDataAtom, quirks);
  const view = render(page());
  const foodie = view.container.querySelector('.QuirkColumns__quirk')!;
  const ticked = () => foodie.getAttribute('aria-pressed');

  fireEvent.mouseOver(foodie);
  view.getByText('What Foodie does');
  fireEvent.click(foodie);
  expect(sent.mock.calls).toEqual([['give_quirk', { quirk: 'Foodie' }]]);
  expect(ticked()).toBe('true');
  expect(quirks.selected_quirks).toEqual([]);
  store.set(gameDataAtom, { ...quirks, selected_quirks: [] });
  view.rerender(page());
  expect(ticked()).toBe('false');
  sent.mockRestore();
});
