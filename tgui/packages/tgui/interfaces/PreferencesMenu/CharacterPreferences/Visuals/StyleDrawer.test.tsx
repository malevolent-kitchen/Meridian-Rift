// THIS IS AN APHELION UI FILE
import { afterEach, beforeEach, expect, it, mock, spyOn } from 'bun:test';
import { act, cleanup, fireEvent, render } from '@testing-library/react';
import { getDefaultStore } from 'jotai';
import * as acts from 'tgui/events/act';
import { gameDataAtom, store } from 'tgui/events/store';

import type { ServerData } from '../../types';
import { ServerPrefs } from '../../useServerPrefs';
import { openListAtom } from '../CharacterPreview/tryOn';
import type { Anatomy, Catalog } from './anatomy';

// Webpack's require.context loads the features, which bun can't.
mock.module('../../preferences/features', () => ({ features: {} }));
const { StyleDrawer } = await import('./StyleDrawer');
const { PreloadPictures, tintMatrix } = await import('./StylePictures');

const catalog: Catalog = {
  choices: [
    'None',
    ...Array.from({ length: 60 }, (_, index) => `Bob ${index}`),
  ],
  icons: {},
};
const model = {
  values: { hairstyle_name: 'Bob 9' },
  clothes: [],
} as unknown as Anatomy;

const saved = store.get(gameDataAtom);
beforeEach(() => {
  store.set(gameDataAtom, {
    character_preferences: { misc: { gender: 'male' }, non_contextual: {} },
  });
});
afterEach(() => {
  cleanup();
  store.set(gameDataAtom, saved);
});

/** The list of hairstyles, as pictures or by name. */
function open(pictures = true) {
  const pick = mock((_style: string) => {});
  const view = render(
    <StyleDrawer
      model={model}
      id="hairstyle_name"
      section="Hair"
      title="Style"
      catalog={pictures ? catalog : { ...catalog, icons: undefined }}
      current="Bob 9"
      onPick={pick}
      close={() => {}}
    />,
  );
  const choice = (name: string) => view.getByRole('option', { name });
  return { ...view, pick, choice };
}

for (const pictures of [true, false]) {
  it(`picks any other style ${pictures ? 'by its picture' : 'by name'}`, () => {
    const { choice, pick } = open(pictures);
    expect(choice('Bob 9').getAttribute('aria-selected')).toBe('true');
    fireEvent.click(choice('Bob 9'));
    expect(pick).not.toHaveBeenCalled();
    fireEvent.click(choice('Bob 10'));
    expect(pick.mock.calls).toEqual([['Bob 10']]);
  });
}

it('goes round the styles found with the arrows, on from the last even before the server has it', () => {
  const { getByRole, getByPlaceholderText, pick } = open();
  const press = (name: string) =>
    fireEvent.click(getByRole('button', { name }));
  press('Next');
  press('Next');
  press('Previous');
  fireEvent.input(getByPlaceholderText('Search styles'), {
    target: { value: 'Bob 1' },
  });
  press('Previous');
  press('Previous');
  press('Next');
  expect(pick.mock.calls.flat()).toEqual([
    'Bob 10',
    'Bob 11',
    'Bob 10',
    'Bob 1',
    'Bob 19',
    'Bob 1',
  ]);
});

it('has only the styles beside the pointer drawn ahead, also at the start of the list', () => {
  const { choice } = open();
  const near = (name: string) => {
    fireEvent.pointerOver(choice(name));
    return getDefaultStore().get(openListAtom)?.near;
  };
  expect(near('Bob 0')?.slice(0, 4)).toEqual([
    'Bob 0',
    'Bob 1',
    'None',
    'Bob 2',
  ]);
  expect(near('Bob 0')).toHaveLength(8);
});

it('makes the choices out of view when they come near it', () => {
  const real = globalThis.IntersectionObserver;
  const tell: IntersectionObserverCallback[] = [];
  globalThis.IntersectionObserver = class {
    constructor(told: IntersectionObserverCallback) {
      tell.push(told);
    }
    observe() {}
    disconnect() {}
  } as unknown as typeof real;
  const { queryByRole, choice } = open();
  globalThis.IntersectionObserver = real;

  const near = (...reports: boolean[]) =>
    act(() =>
      tell.at(-1)?.(
        reports.map((isIntersecting) => ({ isIntersecting })) as never,
        {} as never,
      ),
    );
  near(false);
  expect(queryByRole('option', { name: 'Bob 59' })).toBeNull();
  // Two reports can come at once.
  near(false, true);
  expect(choice('Bob 59')).toBeTruthy();
});

it('asks for the sheets with pictures one at a time, before any list is open', () => {
  const on = (sheet: string, size: string) => ({
    choices: ['Fox'],
    pictures: { sheet, size, body: true, untinted: [] },
  });
  const server = {
    hair_gradient: { choices: ['Full'] },
    hairstyle_name: on('first', '22x22'),
    feature_breasts: on('second', '32x32'),
    feature_horns: on('first', '32x32'),
  } as unknown as ServerData;
  const lists = {
    editable: new Set(['hair_gradient', 'hairstyle_name']),
    styles: new Set(['feature_breasts', 'feature_horns']),
  } as unknown as Anatomy;
  const page = () => (
    <ServerPrefs.Provider value={server}>
      <PreloadPictures model={lists} />
    </ServerPrefs.Provider>
  );
  const sent = spyOn(acts, 'sendAct').mockImplementation(() => {});
  let arrived = false;
  const style = spyOn(globalThis, 'getComputedStyle').mockImplementation(
    ({ className }) =>
      ({
        backgroundImage:
          arrived && className.startsWith('first') ? 'url("first.png")' : '',
        backgroundPosition: '0px 0px',
        width: '32px',
        height: '32px',
      }) as CSSStyleDeclaration,
  );
  try {
    const { rerender } = render(page());
    rerender(page());
    expect(sent.mock.calls).toEqual([
      ['style_pictures', { preference: 'hairstyle_name' }],
    ]);
    arrived = true;
    rerender(page());
    expect(sent.mock.calls.slice(1)).toEqual([
      ['style_pictures', { preference: 'feature_breasts' }],
    ]);
  } finally {
    sent.mockRestore();
    style.mockRestore();
  }
});

it("swaps a picture's red, green and blue for the part's colours", () => {
  const numbers = tintMatrix(['#C86432', '#0A14FA', '#000000'])
    .split(' ')
    .map(Number);
  const swap = (pixel: number[]) =>
    pixel.map((_, row) =>
      Math.round(
        pixel.reduce(
          (sum, value, column) => sum + value * numbers[row * 5 + column],
          0,
        ),
      ),
    );
  expect(swap([255, 0, 0, 255])).toEqual([200, 100, 50, 255]);
  expect(swap([0, 51, 0, 128])).toEqual([2, 4, 50, 128]);
  expect(swap([0, 0, 255, 255])).toEqual([0, 0, 0, 255]);
});
