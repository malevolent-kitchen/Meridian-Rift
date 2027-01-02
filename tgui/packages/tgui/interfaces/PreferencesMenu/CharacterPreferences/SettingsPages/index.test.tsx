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
import { act, cleanup, fireEvent, render } from '@testing-library/react';
import type { PropsWithChildren } from 'react';
import * as acts from 'tgui/events/act';
import { gameDataAtom, store } from 'tgui/events/store';

import { ServerPrefs } from '../../useServerPrefs';
import { PAGES, type PageName } from './rows';

// Webpack's require.context loads the features, which bun can't.
mock.module('../../preferences/features', () => ({ features: {} }));
const { SettingsPage } = await import('./index');
const { SliderInput } = await import('./inputs');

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

/** What the server has of the character: these values, and ERP on. */
function send(values: Record<string, unknown>, active_slot = 1) {
  store.set(gameDataAtom, {
    active_slot,
    character_preferences: {
      misc: { species: 'human' },
      names: { real_name: 'Saffron' },
      vocals: {},
      erp: {},
      non_contextual: values,
      secondary_features: {},
      manually_rendered_features: {},
      game_preferences: { master_erp_pref: 1 },
    },
  });
}

/** The values the page has saved. */
const saves = () =>
  sent.mock.calls
    .filter(([action]) => action === 'set_preference')
    .map(([, payload]) => payload?.value);

/** Before the server's constant data is there. */
const wrapper = ({ children }: PropsWithChildren) => (
  <ServerPrefs.Provider value={undefined}>{children}</ServerPrefs.Provider>
);

it("opens every page, and every box on it, before the server's constant data is there", () => {
  const rows = Object.values(PAGES)
    .flat()
    .flatMap(({ columns }) => columns.flat().flatMap(({ rows }) => rows))
    // Bellies open a menu of their own.
    .filter(({ look }) => look !== 'menu');
  send(Object.fromEntries(rows.map(({ id }) => [id, ''])));
  for (const page of Object.keys(PAGES) as PageName[]) {
    const { container, unmount } = render(<SettingsPage page={page} />, {
      wrapper,
    });
    const boxes = container.querySelectorAll(
      '.SettingRow__open, .SettingsCard, [title="Open a bigger box"]',
    );
    for (const box of boxes) {
      fireEvent.click(box);
      expect(container.querySelectorAll('.SettingsPopup')).toHaveLength(1);
      fireEvent.keyDown(window, { key: 'Escape' });
    }
    unmount();
  }
});

it('goes on in the bigger box with what was typed on the page, which the server answers later', () => {
  send({ flavor_text: 'Tall' });
  const { container, getByTitle, rerender } = render(
    <SettingsPage page="identity" />,
    { wrapper },
  );
  const answer = (flavor_text: string, slot?: number) =>
    act(() => {
      send({ flavor_text }, slot);
      rerender(<SettingsPage page="identity" />);
    });
  const text = (selector: string) =>
    container.querySelector(selector) as HTMLTextAreaElement;
  const type = (selector: string, value: string) =>
    fireEvent.change(text(selector), { target: { value } });
  const inBox = '.SettingsPopup textarea';

  type('textarea', 'Tall and thin');
  fireEvent.blur(text('textarea'));
  fireEvent.click(getByTitle('Open a bigger box'));
  expect(text(inBox).value).toBe('Tall and thin');

  type(inBox, 'Tall and thin, with a hat');
  answer('Tall and thin');
  expect(text(inBox).value).toBe('Tall and thin, with a hat');
  fireEvent.keyDown(window, { key: 'Escape' });
  expect(saves()).toEqual(['Tall and thin', 'Tall and thin, with a hat']);

  // With nothing typed since, the box follows the server.
  answer('Tall and thin, with a hat');
  fireEvent.click(getByTitle('Open a bigger box'));
  answer('Short');
  expect(text(inBox).value).toBe('Short');
  fireEvent.keyDown(window, { key: 'Escape' });
  expect(saves()).toHaveLength(2);

  // Another character has a text of its own.
  type('textarea', 'Shorter');
  answer('Wide', 2);
  expect(text('textarea').value).toBe('Wide');
});

it('saves going back to the old value before the server answers', () => {
  send({ flavor_text: 'Tall' });
  const page = render(<SettingsPage page="identity" />, { wrapper });
  const text = page.container.querySelector('textarea') as HTMLTextAreaElement;
  for (const value of ['Short', 'Tall']) {
    fireEvent.change(text, { target: { value } });
    fireEvent.blur(text);
  }
  expect(saves()).toEqual(['Short', 'Tall']);
  page.unmount();
  sent.mockClear();

  const limits = { minimum: 0, maximum: 10, step: 1 };
  const { getByRole } = render(
    <SliderInput
      id="size"
      label="Size"
      value={5}
      slot={1}
      limits={limits}
      step={1}
    />,
  );
  const slider = getByRole('slider');
  for (const value of [8, 5]) {
    fireEvent.change(slider, { target: { value } });
    fireEvent.pointerUp(slider);
  }
  expect(saves()).toEqual([8, 5]);
});

it("leaves what was typed on one page out of another page's box", () => {
  send({ flavor_text: '', silicon_flavor_text: '' });
  const { container, rerender } = render(<SettingsPage page="identity" />, {
    wrapper,
  });
  const text = () => container.querySelector('textarea') as HTMLTextAreaElement;

  fireEvent.change(text(), { target: { value: 'Tall' } });
  fireEvent.blur(text());
  // The server hasn't answered yet.
  rerender(<SettingsPage page="silicon" />);
  expect(text().value).toBe('');
});
