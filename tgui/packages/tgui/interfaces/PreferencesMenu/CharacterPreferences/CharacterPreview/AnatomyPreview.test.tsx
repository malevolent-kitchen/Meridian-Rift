// THIS IS AN APHELION UI FILE
import { afterEach, beforeEach, describe, expect, it, spyOn } from 'bun:test';
import { act, fireEvent, render } from '@testing-library/react';
import { createStore, Provider } from 'jotai';

import { gameDataAtom, store } from '../../../../events/store';
import type { CharacterPreviewDrawing } from '../../types';
import {
  AnatomyPreview,
  AnatomyPreviewProvider,
  PreviewDirections,
} from './AnatomyPreview';
import { anatomyFit, anatomyPoint, portraitEnd } from './anatomyFit';
import { previewFacing, previewTurnAtom } from './turn';

const tile: CharacterPreviewDrawing = {
  id: 1,
  species: 'human',
  slot: 1,
  image: 'preview.png',
  width: 32,
  height: 32,
  x: 0,
  y: 0,
  frames: { north: 0, south: 32, east: 64, west: 96 },
};

describe('anatomy placement', () => {
  it('centres a one-sided tail and keeps the feet on the floor', () => {
    const fit = anatomyFit(tile, [8, 1, 32, 32], false, 0);
    const view = {
      ...fit,
      shown: { preview: tile },
      dir: 'east' as const,
      dark: false,
    };

    expect(fit.scale).toBe(11);
    expect(anatomyPoint(view, 20, 32)).toEqual([450, 487]);
    expect(anatomyPoint(view, 16, 32)).toEqual([406, 487]);
  });

  it('pins the face to the same point after height, body size and zoom', () => {
    const tall: CharacterPreviewDrawing = {
      ...tile,
      width: 48,
      x: 8,
      height: 48,
      y: 4,
      rows: [[10, 12, 12]],
      transform: [1.25, 0, 0, 0, 1.25, 4],
    };
    expect(portraitEnd(tall)).toBe(22);
    for (const zoom of [0, 2]) {
      const fit = anatomyFit(tall, [16, 10, 32, 22], true, zoom);
      expect(fit.scale).toBe(17 + zoom);
      expect(
        anatomyPoint(
          { ...fit, shown: { preview: tall }, dir: 'north', dark: false },
          16,
          6,
        ),
      ).toEqual([450, 282]);
    }
  });

  it('lowers the face of a species shorter than its tile, but not its feet', () => {
    const rows = (preview: CharacterPreviewDrawing) => {
      const fit = anatomyFit(preview, [8, 1, 24, 32], false, 0);
      const view = { ...fit, shown: { preview }, dark: false };
      return [6, 32].map(
        (row) => anatomyPoint({ ...view, dir: 'south' }, 16, row)[1],
      );
    };
    const short = { ...tile, species: 'teshari' };
    const [face, feet] = rows(tile);
    expect(rows(short)).toEqual([face + 54, feet]);
    expect(portraitEnd(tile)).toBe(12);
    expect(portraitEnd(short)).toBe(15);
  });
});

describe('anatomy preview', () => {
  const original = store.get(gameDataAtom);
  const OriginalImage = globalThis.Image;
  const images: { onload?: () => void }[] = [];

  beforeEach(() => {
    globalThis.Image = class {
      onload?: () => void;
      constructor() {
        images.push(this);
      }
    } as unknown as typeof Image;
    store.set(gameDataAtom, {
      active_slot: 1,
      character_preferences: { misc: { species: 'human' } },
      character_preview: tile,
    });
  });

  afterEach(() => {
    globalThis.Image = OriginalImage;
    images.length = 0;
    store.set(gameDataAtom, original);
  });

  function draw(turns: ReturnType<typeof createStore>, head = true) {
    return (
      <Provider store={turns}>
        <AnatomyPreviewProvider head={head}>
          <AnatomyPreview
            values={{}}
            targetOf={() => undefined}
            onPick={() => {}}
          />
          <PreviewDirections />
        </AnatomyPreviewProvider>
      </Provider>
    );
  }

  it('shares one loaded image across the portrait, keys and local updates', async () => {
    const turns = createStore();
    turns.set(previewTurnAtom, 1);
    const ui = render(draw(turns));
    await act(async () => images[0].onload?.());
    const keys = ui.getAllByRole('button');
    expect(ui.container.querySelectorAll('canvas')).toHaveLength(5);
    expect(keys[3].getAttribute('aria-pressed')).toBe('true');
    fireEvent.click(keys[1]);
    expect(previewFacing(turns.get(previewTurnAtom))).toBe('east');
    expect(keys[1].getAttribute('aria-pressed')).toBe('true');
    ui.rerender(draw(turns));
    expect(images).toHaveLength(1);
    store.set(gameDataAtom, {
      ...store.get(gameDataAtom),
      character_preview_pending: true,
    });
    ui.rerender(draw(turns));
    expect(
      ui.container.querySelector('.CharacterPreview__drawing'),
    ).not.toBeNull();
    expect(ui.container.querySelectorAll('canvas')).toHaveLength(5);
  });

  it('reads each facing once per drawing, sharing the scan across layers and turns', async () => {
    const pixels = new Uint8ClampedArray(tile.width * tile.height * 4);
    // A narrow face above the cutoff and a full-width body below it.
    pixels[(11 * tile.width + 16) * 4 + 3] = 255;
    pixels[12 * tile.width * 4 + 3] = 255;
    pixels[pixels.length - 1] = 255;
    let reads = 0;
    const context = spyOn(
      HTMLCanvasElement.prototype,
      'getContext',
    ).mockReturnValue({
      clearRect() {},
      drawImage() {},
      getImageData() {
        reads++;
        return { data: pixels };
      },
    } as unknown as CanvasRenderingContext2D);
    try {
      const turns = createStore();
      const ui = render(draw(turns));
      const width = () =>
        ui.container.querySelector<HTMLCanvasElement>('.AnatomyPreview canvas')!
          .style.width;
      await act(async () => images[0].onload?.());
      expect(width()).toBe(`${tile.width * 22}px`);
      expect(reads).toBe(4);
      fireEvent.click(ui.getAllByRole('button')[1]);
      ui.rerender(draw(turns, false));
      expect(width()).toBe(`${tile.width * 11}px`);
      ui.rerender(draw(turns));
      expect(width()).toBe(`${tile.width * 22}px`);
      expect(reads).toBe(4);

      pixels[3] = 255;
      pixels[4 * tile.width - 1] = 255;
      store.set(gameDataAtom, {
        ...store.get(gameDataAtom),
        character_preview: { ...tile, id: tile.id + 1 },
      });
      ui.rerender(draw(turns));
      await act(async () => images[1].onload?.());
      expect(width()).toBe(`${tile.width * 11}px`);
      expect(reads).toBe(8);
    } finally {
      context.mockRestore();
    }
  });

  it('waits for the current slot and species but accepts a silicon job', async () => {
    const turns = createStore();
    const switched = {
      active_slot: 2,
      character_preferences: { misc: { species: 'moth' } },
    };
    store.set(gameDataAtom, {
      ...switched,
      character_preview: { ...tile, species: 'moth' },
    });
    const ui = render(draw(turns));
    expect(images).toHaveLength(0);
    store.set(gameDataAtom, {
      ...switched,
      character_preview: { ...tile, id: 2, slot: 2 },
    });
    ui.rerender(draw(turns));
    expect(images).toHaveLength(0);
    expect(ui.container.querySelector('canvas')).toBeNull();

    for (const [i, species] of ['moth', null].entries()) {
      store.set(gameDataAtom, {
        ...switched,
        character_preview: { ...tile, id: i + 3, slot: 2, species },
      });
      ui.rerender(draw(turns));
      await act(async () => images[i].onload?.());
      expect(ui.container.querySelectorAll('canvas')).toHaveLength(5);
    }
  });

  it('keeps independent zoom offsets for Head and Body without reloading', async () => {
    const turns = createStore();
    const ui = render(draw(turns));
    await act(async () => images[0].onload?.());
    const box = ui.container.querySelector('.AnatomyPreview')!;
    const width = () =>
      Number.parseInt(box.querySelector('canvas')!.style.width, 10);
    const face = width();
    fireEvent.wheel(box, { deltaY: -100 });
    expect(width()).toBe(face + tile.width);
    ui.rerender(draw(turns, false));
    const body = tile.width * 11;
    expect(width()).toBe(body);
    fireEvent.wheel(box, { deltaY: 100 });
    expect(width()).toBe(body - tile.width);
    ui.rerender(draw(turns));
    expect(width()).toBe(face + tile.width);
    expect(images).toHaveLength(1);
  });
});
