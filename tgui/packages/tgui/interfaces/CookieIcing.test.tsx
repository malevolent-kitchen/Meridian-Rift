// THIS IS AN APHELION UI FILE
import { expect, mock, spyOn, test } from 'bun:test';
import { fireEvent, render } from '@testing-library/react';
import { createStore, Provider } from 'jotai';
import * as actions from '../events/act';
import { gameDataAtom, store } from '../events/store';
import { CookieIcing } from './CookieIcing';
import { dirAtom, layerAtom } from './common/SpriteEditor/atoms';
import { Dir } from './common/SpriteEditor/Types/types';

test('icing strokes skip transparent pixels and finishing is explicit', () => {
  const previous = store.get(gameDataAtom);
  const send = spyOn(actions, 'sendAct').mockImplementation(() => undefined);
  const context = spyOn(
    HTMLCanvasElement.prototype,
    'getContext',
  ).mockReturnValue({
    clearRect: mock(),
    drawImage: mock(),
    fillRect: mock(),
  } as unknown as CanvasRenderingContext2D);
  try {
    store.set(gameDataAtom, {
      cookie: { w: 32, pal: '', grid: '' },
      drawMask: ['010'],
      palette: ['#ffffff', '#e63946'],
      toolFlags: 15,
      undoStack: [],
      redoStack: [],
      sprite: {
        width: 3,
        height: 1,
        dirs: 1,
        compactStrokes: true,
        canvas: { palette: ['#00000000'], digits: 1, views: { 2: '000' } },
      },
    });
    // A pooled window may have just edited a different layer and direction.
    const pooled = createStore();
    pooled.set(dirAtom, Dir.NORTH);
    pooled.set(layerAtom, 1);
    const view = render(
      <Provider store={pooled}>
        <CookieIcing />
      </Provider>,
    );
    const canvas = view.container.querySelector('canvas')!;
    canvas.getBoundingClientRect = () => new DOMRect(0, 0, 90, 30);
    fireEvent.mouseDown(canvas, { clientX: 5, clientY: 10 });
    fireEvent.mouseMove(window, { clientX: 85, clientY: 10 });
    fireEvent.mouseUp(window, { clientX: 85, clientY: 10 });
    expect(send).toHaveBeenCalledWith('spriteEditorCommand', {
      command: 'transaction',
      transaction: expect.objectContaining({
        type: 'pencil',
        mask: '2',
        dir: '2',
        layer: 1,
      }),
    });
    expect(send).not.toHaveBeenCalledWith('finish');
    fireEvent.click(view.getByText('Finish'));
    expect(send).toHaveBeenLastCalledWith('finish');
  } finally {
    context.mockRestore();
    send.mockRestore();
    store.set(gameDataAtom, previous);
  }
});
