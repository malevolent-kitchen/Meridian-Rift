// THIS IS AN APHELION UI FILE
import { afterEach, beforeEach, expect, it, mock, spyOn } from 'bun:test';
import { act, cleanup, fireEvent, render } from '@testing-library/react';
import { useState } from 'react';
import * as acts from 'tgui/events/act';
import { gameDataAtom, store } from 'tgui/events/store';

import type { SectionName } from './sections';

// Webpack's require.context loads the features, which bun can't.
mock.module('../preferences/features', () => ({ features: {} }));
const { CharacterPage } = await import('./CharacterPage');

const saved = store.get(gameDataAtom);
let sent: ReturnType<typeof spyOn>;
beforeEach(() => {
  sent = spyOn(acts, 'sendAct').mockImplementation(() => {});
});
afterEach(() => {
  cleanup();
  sent.mockRestore();
  store.set(gameDataAtom, saved);
});

/** The tab in a window that keeps its section while another tab is open. */
function Window(props: { isOpen: boolean }) {
  const [section, setSection] = useState<SectionName>('Silicon');
  return (
    props.isOpen && (
      <CharacterPage
        section={section}
        setSection={setSection}
        opened={null}
        setOpened={() => {}}
      />
    )
  );
}

it('goes to the setting of a link in chat once for each click on it', () => {
  const page = (show_setting: string | null, isOpen = true) => {
    store.set(gameDataAtom, {
      active_slot: 1,
      show_setting,
      character_preferences: {
        misc: { species: 'fox' },
        names: { real_name: 'Saffron' },
        vocals: {},
        erp: {},
        non_contextual: { flavor_text: '', ooc_notes: '' },
        manually_rendered_features: {},
        game_preferences: {},
      },
    });
    return <Window isOpen={isOpen} />;
  };
  const view = render(page(null));
  const update = (setting: string | null, isOpen = true) =>
    act(() => view.rerender(page(setting, isOpen)));
  const isShown = () =>
    !!view.container.querySelector(
      '.SettingRow--lit[data-setting="flavor_text"]',
    );
  const answers = () =>
    sent.mock.calls.filter(([action]) => action === 'setting_shown').length;
  expect(isShown()).toBe(false);

  update('flavor_text');
  expect(isShown()).toBe(true);
  expect(answers()).toBe(1);

  // An update from before the server's answer doesn't take the player back, and neither does any after it.
  fireEvent.click(view.getByText('ROUND'));
  update('flavor_text');
  expect(isShown()).toBe(false);
  update(null);
  update(null, false);
  update(null);
  expect(isShown()).toBe(false);
  expect(answers()).toBe(1);

  // Clicked again while another tab is open.
  update('flavor_text', false);
  update('flavor_text');
  expect(isShown()).toBe(true);
  expect(answers()).toBe(2);
});
