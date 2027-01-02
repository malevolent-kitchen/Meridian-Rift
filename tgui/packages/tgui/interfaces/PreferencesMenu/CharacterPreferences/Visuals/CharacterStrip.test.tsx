// THIS IS AN APHELION UI FILE
import { expect, it, mock, spyOn } from 'bun:test';
import { fireEvent, render } from '@testing-library/react';
import * as acts from 'tgui/events/act';
import { gameDataAtom, store } from 'tgui/events/store';

// Webpack's require.context loads the features, which bun can't.
mock.module('../../preferences/features', () => ({ features: {} }));
const { CharacterStrip } = await import('./CharacterStrip');

it('wraps between filled slots and protects the last character', () => {
  const saved = store.get(gameDataAtom);
  const sent = spyOn(acts, 'sendAct');
  const strip = (
    <CharacterStrip onFind={() => {}} openSpecies={() => {}}>
      Picker
    </CharacterStrip>
  );
  const prefs = {
    active_slot: 2,
    character_preferences: { misc: { species: 'human' } },
  };
  try {
    store.set(gameDataAtom, {
      ...prefs,
      character_profiles: [null, 'Ash', null, 'Rook', null, 'Reed'],
    });
    const view = render(strip);
    fireEvent.click(view.getByTitle('Previous character'));
    expect(sent).toHaveBeenLastCalledWith('change_slot', { slot: 6 });
    fireEvent.click(view.getByTitle('Next character'));
    expect(sent).toHaveBeenLastCalledWith('change_slot', { slot: 4 });
    view.unmount();

    store.set(gameDataAtom, {
      ...prefs,
      character_profiles: [null, 'Ash', null],
    });
    const single = render(strip);
    for (const label of ['Next', 'Previous', 'Delete']) {
      const button = single.getByTitle(
        `${label} character`,
      ) as HTMLButtonElement;
      expect(button.disabled).toBeTrue();
    }
  } finally {
    sent.mockRestore();
    store.set(gameDataAtom, saved);
  }
});
