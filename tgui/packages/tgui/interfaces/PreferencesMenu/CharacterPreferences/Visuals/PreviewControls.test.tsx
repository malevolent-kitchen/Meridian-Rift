// THIS IS AN APHELION UI FILE
import { afterEach, beforeEach, expect, it, type Mock, spyOn } from 'bun:test';
import { act, cleanup, fireEvent, render } from '@testing-library/react';
import { useState } from 'react';
import * as acts from 'tgui/events/act';
import { gameDataAtom, store } from 'tgui/events/store';

import { RandomSetting } from '../../types';
import { RandomToggleState } from '../../useRandomToggleState';
import { PreviewControls } from './PreviewControls';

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

it('refreshes preview modes when the selection or a same-length list changes', () => {
  const page = (current: string, options: string[]) => {
    store.set(gameDataAtom, {
      character_preferences: { misc: { background_state: 'Grey' } },
      preview_options: options,
      preview_selection: current,
    });
    return <PreviewControls />;
  };
  const view = render(page('Job', ['Job', 'Loadout']));
  const pressed = (mode: string) =>
    view.getByLabelText(`Preview in ${mode}`).getAttribute('aria-pressed');
  expect(pressed('job clothes')).toBe('true');
  const options = ['Job', 'Underwear'];
  act(() => view.rerender(page('Job', options)));
  expect(view.queryByLabelText('Preview in loadout')).toBeNull();
  fireEvent.click(view.getByLabelText('Preview in underwear'));
  expect(sent).toHaveBeenLastCalledWith('update_preview', {
    updated_preview: 'Underwear',
  });
  act(() => view.rerender(page('Underwear', options)));
  fireEvent.click(view.getByLabelText('Preview in underwear'));
  expect(sent).toHaveBeenCalledTimes(1);
  expect(pressed('underwear')).toBe('true');
});

it('rolls what is set to random, and only offers to when something is', () => {
  function Page() {
    return (
      <RandomToggleState.Provider value={useState(false)}>
        <PreviewControls />
      </RandomToggleState.Provider>
    );
  }
  function setRandom(
    randomization: Record<string, RandomSetting>,
    name = RandomSetting.Disabled,
  ) {
    store.set(gameDataAtom, {
      character_preferences: {
        misc: { background_state: 'Grey' },
        non_contextual: { random_name: name },
        randomization,
      },
      preview_options: [],
    });
  }
  const title = 'Randomize everything set to random';
  setRandom({ eye_color: RandomSetting.AntagOnly });
  const view = render(<Page />);
  fireEvent.click(view.getByLabelText(title));
  expect(view.queryByLabelText(title)).toBeNull();
  fireEvent.click(view.getByLabelText(/^Nothing is set to random/));
  expect(sent).not.toHaveBeenCalled();

  act(() => setRandom({ eye_color: RandomSetting.Enabled }));
  fireEvent.click(view.getByLabelText(title));
  act(() => setRandom({}, RandomSetting.Enabled));
  fireEvent.click(view.getByLabelText(title));
  expect(sent.mock.calls.map(([action]) => action)).toEqual([
    'randomize_character',
    'randomize_character',
  ]);
  fireEvent.click(view.getByLabelText('Put the dice away'));
  expect(view.queryByLabelText('Put the dice away')).toBeNull();
});
