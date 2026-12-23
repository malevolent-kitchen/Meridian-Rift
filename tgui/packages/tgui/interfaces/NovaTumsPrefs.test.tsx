import { afterEach, beforeEach, describe, expect, it, spyOn } from 'bun:test';
import { cleanup, fireEvent, render, screen } from '@testing-library/react';

import * as actions from '../events/act';
import { gameDataAtom, gameStaticDataAtom, store } from '../events/store';
import { NovaTumsPrefs } from './NovaTumsPrefs';

let sendAct: ReturnType<typeof spyOn<typeof actions, 'sendAct'>>;
let previousData: Record<string, unknown>;
let previousStaticData: Record<string, unknown>;

beforeEach(() => {
  previousData = store.get(gameDataAtom);
  previousStaticData = store.get(gameStaticDataAtom);
  store.set(gameStaticDataAtom, {
    modifier: { minimum: 0, maximum: 10, step: 0.01 },
    sprite_limit: 16,
    layer_options: ['Standard'],
    pred_options: ['Never', 'Query', 'Always'],
    prey_options: ['Never', 'Query', 'Always'],
  });
  store.set(gameDataAtom, {
    tab: 'character',
    slot: 2,
    helper: null,
    name: 'Casey',
    radius: 0,
    sprite_size: 0,
    guest_radius: 0,
    has_belly: true,
    color: '#ffffff',
    layer_mode: 'Standard',
    pred_mode: 'Never',
    prey_mode: 'Query',
    maxsize: 16,
    global_maxsize: 3,
    base_size_max: 10000,
    base_size_cosmetic: 0,
    base_size_full: 0,
    base_size_stuffed: 0,
    endo_size: 0,
    sizemod: 0,
    sizemod_nutrition: 0,
    sizemod_audio: 0,
  });
  sendAct = spyOn(actions, 'sendAct').mockImplementation(() => undefined);
});

afterEach(() => {
  cleanup();
  sendAct.mockRestore();
  store.set(gameDataAtom, previousData);
  store.set(gameStaticDataAtom, previousStaticData);
});

const sounds = [
  ['full groans', 'groans'],
  ['stuffed gurgles', 'gurgles'],
  ['movement creaks', 'move_creaks'],
  ['movement sloshes', 'move_sloshes'],
] as const;

function checkSoundSettings(tab: 'character' | 'local' | 'global') {
  const action = tab === 'global' ? 'hearing' : 'emitting';
  const prefix = tab === 'global' ? 'erp_belly_sound' : 'erp_bellyquirk_sound';
  for (const [label, setting] of sounds) {
    fireEvent.click(screen.getByText(`Allow ${action} ${label}?`));
    expect(sendAct).toHaveBeenLastCalledWith('change', {
      key: `${prefix}_${setting}`,
      slot: 2,
      helper: tab === 'local' ? 'current-body' : null,
      tab,
      value: undefined,
    });
  }
  expect(sendAct).toHaveBeenCalledTimes(sounds.length);
}

describe('NovaTumsPrefs', () => {
  it('uses the saved slot for lobby edits without a live body', () => {
    render(<NovaTumsPrefs />);
    expect(screen.getByText(/0\/16 clamped\) or N\/A nutrition/)).toBeTruthy();
    checkSoundSettings('character');
  });

  it('keeps local edits separate and links to saved prey consent', () => {
    store.set(gameDataAtom, (data) => ({
      ...data,
      tab: 'local',
      helper: 'current-body',
    }));
    render(<NovaTumsPrefs />);
    checkSoundSettings('local');
    fireEvent.click(screen.getByText('Query (edit in Character Prefs)'));
    expect(sendAct).toHaveBeenLastCalledWith('setTab', { tab: 'character' });
    expect(sendAct).toHaveBeenCalledTimes(sounds.length + 1);
  });

  it('uses the new slot and keeps static limits after a partial update', () => {
    const view = render(<NovaTumsPrefs />);
    store.set(gameDataAtom, (data) => ({
      ...data,
      slot: 3,
      sprite_size: 4,
      radius: 4.2,
      nutrition: 0,
    }));
    view.rerender(<NovaTumsPrefs />);
    expect(
      screen.getByText(/4.2\/16 \(4\/16 clamped\) or 0 nutrition/),
    ).toBeTruthy();
    fireEvent.click(screen.getByText('Hide belly with uniform?'));
    expect(sendAct).toHaveBeenCalledWith('change', {
      tab: 'character',
      slot: 3,
      helper: null,
      key: 'erp_bellyquirk_hide_with_uniform',
      value: undefined,
    });
  });

  it('changes viewer settings without touching the wearer', () => {
    store.set(gameDataAtom, (data) => ({ ...data, tab: 'global' }));
    render(<NovaTumsPrefs />);
    checkSoundSettings('global');
    fireEvent.click(screen.getByText('Character Prefs'));
    expect(sendAct).toHaveBeenLastCalledWith('setTab', { tab: 'character' });
    expect(sendAct).toHaveBeenCalledTimes(sounds.length + 1);
  });
});
