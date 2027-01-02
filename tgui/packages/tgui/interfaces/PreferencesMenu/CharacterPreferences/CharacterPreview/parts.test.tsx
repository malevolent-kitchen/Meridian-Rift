// THIS IS AN APHELION UI FILE
import { afterEach, beforeEach, expect, it, type Mock, spyOn } from 'bun:test';
import { act, cleanup, renderHook } from '@testing-library/react';
import { createStore, Provider } from 'jotai';
import type { ReactNode } from 'react';

import * as acts from '../../../../events/act';
import { gameDataAtom, store } from '../../../../events/store';
import type { PreviewView } from './drawing';
import { usePartMap, usePreviewParts } from './parts';

const TAIL = 'feature_tail';
const parts = {
  image: 'parts',
  key: 'first',
  parts: ['body', TAIL],
  width: 32,
  height: 32,
  x: 0,
  y: 0,
  frames: { north: 0, south: 32, east: 64, west: 96 },
};

const original = store.get(gameDataAtom);
const OriginalImage = globalThis.Image;
let sent: Mock<typeof acts.sendAct>;
let context: Mock<typeof HTMLCanvasElement.prototype.getContext>;
beforeEach(() => {
  sent = spyOn(acts, 'sendAct').mockImplementation(() => {});
  context = spyOn(HTMLCanvasElement.prototype, 'getContext').mockReturnValue({
    clearRect() {},
    drawImage() {},
    getImageData: () => ({ data: new Uint8ClampedArray(32 * 32 * 4) }),
  } as unknown as CanvasRenderingContext2D);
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
  context.mockRestore();
  globalThis.Image = OriginalImage;
  store.set(gameDataAtom, original);
});

it('keeps the place of a part through a new colour, but not a new style', async () => {
  const page = createStore();
  const wrapper = ({ children }: { children: ReactNode }) => (
    <Provider store={page}>{children}</Provider>
  );
  const look = (id: number, tail: string, wanted = false) => ({
    view: { dir: 'south', shown: { preview: { id } } } as PreviewView,
    values: { [TAIL]: tail },
    wanted,
  });
  const hook = renderHook(
    ({ view, values, wanted }) => {
      usePreviewParts(view, values, wanted);
      return usePartMap(view, values);
    },
    { initialProps: look(1, 'Fox', true), wrapper },
  );
  const known = () => [
    !!hook.result.current.parts,
    !!hook.result.current.mapOf(TAIL),
  ];
  expect(known()).toEqual([false, false]);
  expect(sent.mock.calls).toEqual([
    ['character_preview_parts', { id: 1, have: undefined }],
  ]);

  await act(async () => {
    store.set(gameDataAtom, {
      character_preview_parts: parts,
      character_preview_parts_for: 1,
    });
    hook.rerender(look(1, 'Fox'));
  });
  expect(known()).toEqual([true, true]);
  hook.rerender(look(2, 'Fox'));
  expect(known()).toEqual([false, true]);
  hook.rerender(look(3, 'Monkey'));
  expect(known()).toEqual([false, false]);
  hook.rerender(look(3, 'Monkey', true));
  // The pointer goes and comes back before the answer.
  hook.rerender(look(3, 'Monkey'));
  hook.rerender(look(3, 'Monkey', true));
  expect(sent.mock.calls.slice(1)).toEqual([
    ['character_preview_parts', { id: 3, have: 'first' }],
  ]);
});
