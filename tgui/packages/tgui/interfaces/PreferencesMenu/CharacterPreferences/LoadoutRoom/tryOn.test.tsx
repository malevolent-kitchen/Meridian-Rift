// THIS IS AN APHELION UI FILE
import { afterEach, beforeEach, expect, it, jest } from 'bun:test';
import { act, cleanup, renderHook } from '@testing-library/react';
import { createStore, Provider } from 'jotai';
import type { ReactNode } from 'react';

import { openListAtom } from '../CharacterPreview/tryOn';
import type { Chosen, Group } from './catalogue';
import { useTryOn } from './tryOn';

beforeEach(() => {
  jest.useFakeTimers();
});
afterEach(() => {
  cleanup();
  jest.useRealTimers();
});

/** A shelf of hats, with a pen that doesn't show on a character. */
const groups = [
  {
    title: 'Hats',
    category: 'Head',
    items: ['cap', 'pen', 'beret', 'fez'].map((path) => ({
      path,
      worn: path !== 'pen',
    })),
  },
] as Group[];

function open(chosen: Chosen = {}) {
  const page = createStore();
  const wrapper = ({ children }: { children: ReactNode }) => (
    <Provider store={page}>{children}</Provider>
  );
  const hook = renderHook((worn: Chosen) => useTryOn(groups, worn), {
    initialProps: chosen,
    wrapper,
  });
  return {
    list: () => page.get(openListAtom),
    wear: (worn: Chosen) => hook.rerender(worn),
    pick: (path: string) => act(() => hook.result.current.pick(path)),
    /** Rests the pointer on an item, or on none. */
    point: (path?: string) =>
      act(() => {
        hook.result.current.point(path);
        jest.advanceTimersByTime(100);
      }),
  };
}

it('tries on the item the pointer rests on, and has those beside it ready', () => {
  const { list, point } = open({ fez: [] });
  point('beret');
  expect(list()?.pointed).toBe('beret');
  expect(list()?.near).toEqual(['beret', 'cap']);
  point('pen');
  expect(list()?.pointed).toBeUndefined();
});

it('leaves an item off after the click that took it off, until the pointer has been elsewhere', () => {
  const { list, wear, pick, point } = open({ cap: [] });
  point('cap');
  expect(list()?.own).toBe('cap');
  pick('cap');
  wear({});
  point('cap');
  expect(list()?.pointed).toBeUndefined();
  point();
  point('cap');
  expect(list()?.pointed).toBe('cap');
});
