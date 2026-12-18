// THIS IS AN APHELION UI FILE
import { expect, mock, spyOn, test } from 'bun:test';
import { fireEvent, render } from '@testing-library/react';
import { createStore, Provider } from 'jotai';
import * as actions from '../events/act';
import { gameDataAtom, gameStaticDataAtom, store } from '../events/store';
import { CookieIcing } from './CookieIcing';
import { dirAtom, layerAtom } from './common/SpriteEditor/atoms';
import { Dir } from './common/SpriteEditor/Types/types';

test('icing strokes skip transparent pixels and finishing is explicit', () => {
  const previous = store.get(gameDataAtom);
  const previousStatic = store.get(gameStaticDataAtom);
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
    store.set(gameStaticDataAtom, {
      cookie: { w: 32, pal: '', grid: '' },
      drawMask: ['010'],
      toolFlags: 15,
      sprite: {
        width: 3,
        height: 1,
        dirs: 1,
        compactStrokes: true,
      },
    });
    store.set(gameDataAtom, {
      undoStack: ['Pencil'],
      redoStack: [],
      canvas: { palette: ['#00000000'], digits: 1, views: { 2: '000' } },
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
    const swatches = view.getAllByLabelText(/^Icing #/);
    expect(
      new Set(swatches.map((s) => s.getAttribute('aria-label'))).size,
    ).toBe(112);
    const blue = view.getByLabelText('Icing #8cc8f0');
    expect(blue.getAttribute('type')).toBe('button');
    fireEvent.click(blue);
    expect(blue.getAttribute('aria-pressed')).toBe('true');
    const hex = view.getByRole('textbox');
    expect((hex as HTMLInputElement).value).toBe('8CC8F0');
    fireEvent.click(view.getByText('Custom'));
    fireEvent.input(hex, { target: { value: '47B39F' } });
    fireEvent.click(view.getByText('Palette'));
    expect(send).not.toHaveBeenCalled();
    fireEvent.click(view.getByLabelText('Undo'));
    expect(send).toHaveBeenLastCalledWith(
      'spriteEditorCommand',
      expect.objectContaining({ command: 'undo' }),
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
        color: '#47b39fff',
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
    store.set(gameStaticDataAtom, previousStatic);
  }
});
