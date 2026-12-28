// THIS IS AN APHELION UI FILE
import { expect, it, spyOn } from 'bun:test';
import { fireEvent, render, screen } from '@testing-library/react';

import * as actions from '../events/act';
import { gameDataAtom, store } from '../events/store';
import { DogmosKennel } from './DogmosKennel';

const overview = {
  heat_telemetry: {},
  event_counts: {},
  process_metrics: {
    dreamdaemon: {
      available: false,
      private_bytes: 0,
      virtual_bytes: 2097152,
      working_set_bytes: 1048576,
    },
  },
  kennel_fire_group_notable_size: 5,
  kennel_reaction_magnitude_threshold: 20,
  kennel_machine_cost_ms_threshold: 2,
  kennel_high_cost_ms_threshold: 0.5,
};

it('colors stage costs at the 5 and 10 ms thresholds and flags invalid samples', () => {
  const previous = store.get(gameDataAtom);
  try {
    store.set(gameDataAtom, {
      ...overview,
      dogmos_costs: {
        turfs: 4.991,
        groups: 5,
        equalize: 9.991,
        highpressure: 10,
        hotspots: -1,
      },
    });
    render(<DogmosKennel />);
    const bar = (text: string) =>
      screen.getByText(text).closest('.ProgressBar')?.className;
    expect(bar('Active Turfs (whole phase) 4.99ms')).toContain('--good');
    expect(bar('Excited Groups 5.00ms')).toContain('--average');
    expect(bar('Native equalizer 9.99ms')).toContain('--average');
    expect(bar('Pressure callbacks and movement 10.00ms')).toContain('--bad');
    expect(bar('Hotspots invalid sample')).toContain('--bad');
  } finally {
    store.set(gameDataAtom, previous);
  }
});

it('shows partial memory samples and applies machine thresholds on commit', () => {
  const previous = store.get(gameDataAtom);
  const send = spyOn(actions, 'sendAct').mockImplementation(() => undefined);
  try {
    store.set(gameDataAtom, overview);
    render(<DogmosKennel />);
    expect(screen.getByText('Unavailable')).toBeTruthy();
    expect(screen.getByText('2.00 MiB')).toBeTruthy();
    expect(screen.getByText('1.00 MiB')).toBeTruthy();

    fireEvent.mouseDown(screen.getByText('2'));
    fireEvent.mouseUp(document);
    const input = screen.getByRole('textbox');
    for (const value of ['0', '0.', '0.5']) {
      fireEvent.change(input, { target: { value } });
    }
    expect(send).not.toHaveBeenCalled();
    fireEvent.keyDown(input, { key: 'Enter' });
    expect(send).toHaveBeenCalledTimes(1);
    expect(send).toHaveBeenCalledWith('kennel_set_threshold', {
      threshold: 'machine_cost_ms_threshold',
      value: 0.5,
    });
  } finally {
    send.mockRestore();
    store.set(gameDataAtom, previous);
  }
});
