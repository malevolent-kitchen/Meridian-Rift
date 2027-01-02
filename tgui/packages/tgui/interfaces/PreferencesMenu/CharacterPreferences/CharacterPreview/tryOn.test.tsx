// THIS IS AN APHELION UI FILE
import { afterEach, beforeEach, expect, it, type Mock, spyOn } from 'bun:test';
import { act, cleanup, renderHook } from '@testing-library/react';
import { createStore, Provider } from 'jotai';
import type { ReactNode } from 'react';

import * as acts from '../../../../events/act';
import { gameDataAtom, store } from '../../../../events/store';
import type { CharacterPreviewDrawing } from '../../types';
import { openListAtom, useTriedLook } from './tryOn';

const frames = {
  width: 32,
  height: 32,
  x: 0,
  y: 0,
  frames: { north: 0, south: 32, east: 64, west: 96 },
};
/** Drawing `id` of the character, in a style over a look. */
const drawing = (
  id: number,
  style: string,
  look = 1,
): CharacterPreviewDrawing => ({
  id,
  name: `${style} over ${look}`,
  look,
  species: 'human',
  slot: 1,
  image: `drawing ${id}`,
  ...frames,
});

const original = store.get(gameDataAtom);
const OriginalImage = globalThis.Image;
let sent: Mock<typeof acts.sendAct>;
beforeEach(() => {
  sent = spyOn(acts, 'sendAct').mockImplementation(() => {});
  // Loads at once.
  globalThis.Image = class {
    onload?: () => void;
    set src(_: string) {
      this.onload?.();
    }
  } as unknown as typeof Image;
  store.set(gameDataAtom, {});
});
afterEach(() => {
  cleanup();
  sent.mockRestore();
  globalThis.Image = OriginalImage;
  store.set(gameDataAtom, original);
});

/** A character with these horns, and the list of horns open. */
function wear(style: string) {
  const page = createStore();
  const wrapper = ({ children }: { children: ReactNode }) => (
    <Provider store={page}>{children}</Provider>
  );
  let props = { worn: drawing(1, style), values: { feature_horns: style } };
  const hook = renderHook(({ worn, values }) => useTriedLook(worn, values), {
    initialProps: props,
    wrapper,
  });
  const answer = (styles: string[], look: number) =>
    store.set(gameDataAtom, {
      character_preview_tried: {
        look,
        preference: 'feature_horns',
        looks: Object.fromEntries(
          styles.map((it) => [
            it,
            { ...frames, name: `${it} over ${look}`, image: `tried ${it}` },
          ]),
        ),
      },
    });
  return {
    shown: () => hook.result.current?.preview.image,
    update(next: Partial<typeof props>) {
      props = { ...props, ...next };
      hook.rerender(props);
    },
    point(pointed?: string, near = ['Ram', 'Drake']) {
      act(() =>
        page.set(openListAtom, { preference: 'feature_horns', pointed, near }),
      );
    },
    close: () => act(() => page.set(openListAtom, null)),
    /** The server has drawn the character in these styles, each list an answer of its own. */
    answer: (answers: string[][], look = 1) =>
      act(async () => {
        for (const styles of answers) {
          answer(styles, look);
        }
      }),
  };
}
const asked = () => sent.mock.calls.map(([, params]) => params?.styles);

it('asks for the styles near the pointer once, and shows the one it is on', async () => {
  const { shown, point, answer } = wear('None');
  point();
  point('Ram');
  expect(asked()).toEqual([['Ram', 'Drake']]);
  expect(shown()).toBeUndefined();
  // Both come before the page renders.
  await answer([['Ram'], ['Drake']]);
  expect(shown()).toBe('tried Ram');
  point('Drake');
  expect(shown()).toBe('tried Drake');

  // The next one's drawing isn't here yet.
  point('Curly', ['Curly', 'Drake', 'None']);
  expect(shown()).toBe('tried Drake');
  expect(asked()).toEqual([['Ram', 'Drake'], ['Curly']]);
  await answer([['Curly']]);
  expect(shown()).toBe('tried Curly');
  point('None');
  expect(shown()).toBeUndefined();
  point('Curly');
  point();
  expect(shown()).toBeUndefined();
});

it('asks again for styles that others took the place of, or that waited when the list closed', () => {
  const { point, close } = wear('None');
  point('Ram', ['Ram']);
  point('Drake', ['Drake']);
  point('Ram', ['Ram']);
  close();
  point('Ram', ['Ram']);
  expect(asked()).toEqual([['Ram'], ['Drake'], ['Ram'], ['Ram']]);
});

it('asks again for one that still waited when the list closed on styles that are drawn', async () => {
  const { point, close, answer } = wear('None');
  point('Ram');
  await answer([['Ram']]);
  point('Ram', ['Ram']);
  close();
  point('Drake', ['Drake']);
  expect(asked()).toEqual([['Ram', 'Drake'], ['Drake']]);
});

it('keeps a picked style on until the character is drawn in it, and the rest for the next pick', async () => {
  const { shown, point, close, answer, update } = wear('None');
  point('Ram');
  await answer([['Ram', 'Drake']]);
  update({ values: { feature_horns: 'Ram' } });
  close();
  expect(shown()).toBe('tried Ram');
  update({ worn: drawing(2, 'Ram') });
  expect(shown()).toBeUndefined();
  point('Drake');
  expect(shown()).toBe('tried Drake');
});

it('shows a height that only moves the rows of the drawing the character has', async () => {
  const { shown, point, answer, update } = wear('None');
  const same = drawing(1, 'Ram');
  update({ worn: { ...same, rows: [[0, 1, -1]] } });
  point('Ram');
  await answer([['Ram']]);
  expect(shown()).toBe('tried Ram');
  update({ worn: { ...same, id: 2 } });
  expect(shown()).toBeUndefined();
});

it('drops what was tried on over a look the character no longer has', async () => {
  const { shown, point, answer, update } = wear('None');
  point('Ram');
  await answer([['Drake']]);
  update({ worn: drawing(2, 'None', 2) });
  await answer([['Ram']]);
  point('Drake');
  expect(shown()).toBeUndefined();
  expect(asked()).toEqual([
    ['Ram', 'Drake'],
    ['Ram', 'Drake'],
  ]);
});
