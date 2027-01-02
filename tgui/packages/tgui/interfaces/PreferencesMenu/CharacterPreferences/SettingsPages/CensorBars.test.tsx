// THIS IS AN APHELION UI FILE
import {
  afterEach,
  beforeEach,
  expect,
  it,
  type Mock,
  mock,
  spyOn,
} from 'bun:test';
import { act, cleanup, render } from '@testing-library/react';

import * as acts from '../../../../events/act';
import { gameDataAtom, store } from '../../../../events/store';

// Webpack's require.context loads the features, which bun can't.
mock.module('../../preferences/features', () => ({ features: {} }));
const { CensorBars } = await import('./CensorBars');

const drawn = {
  image: 'bare',
  width: 32,
  height: 32,
  x: 0,
  y: 0,
  frames: { south: 0, north: 32 },
  skin: '#C86432',
};

const saved = store.get(gameDataAtom);
let sent: Mock<typeof acts.sendAct>;
beforeEach(() => {
  sent = spyOn(acts, 'sendAct').mockImplementation(() => {});
});
afterEach(() => {
  cleanup();
  sent.mockRestore();
  store.set(gameDataAtom, saved);
});

it('asks once for each drawing of the character and each visit, and shows it when it comes', () => {
  const send = (id: number, bare?: number) =>
    store.set(gameDataAtom, {
      active_slot: 1,
      character_preview: { id, slot: 1 },
      censored_character: bare && { ...drawn, id: bare },
      character_preferences: {
        misc: { species: 'human' },
        secondary_features: { feature_butt: 'Pair', feature_breasts: 'Pair' },
      },
    });
  send(1);
  const bars = (
    <CensorBars
      row={{ id: 'censor_look', label: 'Censor bars' }}
      label="Censor bars"
      help=""
      value="mosaic"
      limits={{ choices: ['bar', 'mosaic'] }}
      slot={1}
    />
  );
  const { container, unmount } = render(bars);
  const pictures = () => container.querySelectorAll('img[src="bare"]').length;
  expect(pictures()).toBe(0);
  act(() => send(1, 1));
  expect(pictures()).toBe(2);
  for (const place of ['behind', 'chest']) {
    expect(
      container.querySelector(`.CensorBars__frame .censor-mosaic-${place}-4`),
    ).toBeTruthy();
  }
  // The character changed, so what came before no longer shows them.
  act(() => send(2, 1));
  expect(pictures()).toBe(0);
  act(() => send(2, 2));
  expect(pictures()).toBe(2);
  expect(sent).toHaveBeenCalledTimes(2);
  unmount();
  render(bars);
  expect(sent.mock.calls).toEqual([
    ['censored_character'],
    ['censored_character'],
    ['censored_character'],
  ]);
});
