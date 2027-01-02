// THIS IS AN APHELION UI FILE
import {
  afterEach,
  beforeEach,
  expect,
  it,
  type Mock,
  mock,
  spyOn,
} from 'bun:test';
import { act, cleanup, fireEvent, render } from '@testing-library/react';
import * as acts from 'tgui/events/act';
import { gameDataAtom, store } from 'tgui/events/store';

import { type CatalogueFile, unpackCatalogue } from './catalogue';

// Webpack's require.context loads the features, which bun can't.
mock.module('../../preferences/features', () => ({ features: {} }));
const { LoadoutPage } = await import('./index');

const catalogue = { url: 'loadout.json', version: 1 };
const hats = {
  version: 1,
  button_lists: [[]],
  loadout_tabs: [
    {
      name: 'Head',
      contents: [{ path: '/hat', name: 'Hat', group: 'Hats', buttons: 0 }],
    },
  ],
} as unknown as CatalogueFile;

it('restores the first shared icon and hints without adding hints to other items', () => {
  const hints = [{ icon: 'fa-palette', tooltip: 'Colorable' }];
  const decoded = unpackCatalogue({
    ...hats,
    version: 2,
    icons: ['hats.dmi'],
    info_lists: [hints],
    loadout_tabs: [
      {
        ...hats.loadout_tabs[0],
        contents: [{ icon: 0, information: 0 }, { icon: 0 }, { icon: null }],
      },
    ],
  } as unknown as CatalogueFile);
  const items = decoded.loadout_tabs[0].contents;
  expect(items.map((item) => item.icon)).toEqual([
    'hats.dmi',
    'hats.dmi',
    null,
  ]);
  expect(items[0].information).toBe(hints);
  expect(items[1]).not.toHaveProperty('information');
  expect(unpackCatalogue(hats)).toBe(hats);
});

const saved = store.get(gameDataAtom);
let sent: Mock<typeof acts.sendAct>;
let fetched: Mock<typeof fetch>;
beforeEach(() => {
  sent = spyOn(acts, 'sendAct').mockImplementation(() => {});
  fetched = spyOn(globalThis, 'fetch').mockImplementation((async () =>
    Response.json(hats)) as unknown as typeof fetch);
});
afterEach(() => {
  cleanup();
  sent.mockRestore();
  fetched.mockRestore();
  store.set(gameDataAtom, saved);
});

function wear(loadout_index: string, active_slot: number) {
  store.set(gameDataAtom, {
    active_slot,
    loadout_catalogue: catalogue,
    preview_options: [],
    character_preferences: {
      misc: {
        species: 'human',
        loadout_index,
        loadout_lists: {
          loadouts: ['Default', 'Casual', 'Formal'],
          loadout: { '/hat': [] },
        },
      },
    },
  });
}

it("doesn't take a first click on one loadout for the second one on another", async () => {
  wear('Casual', 1);
  const { container, rerender } = await act(async () =>
    render(<LoadoutPage />),
  );
  const change = (loadout: string, slot: number) => {
    wear(loadout, slot);
    rerender(<LoadoutPage />);
  };
  const press = () => {
    for (const key of ['.LoadoutRoom__key--delete', '.LoadoutRoom__clear']) {
      fireEvent.click(container.querySelector(key)!);
    }
  };
  const done = () =>
    sent.mock.calls
      .map(([action]) => action)
      .filter((action) => /remove|clear/.test(action));

  press();
  change('Formal', 1);
  press();
  change('Formal', 2);
  press();
  expect(done()).toEqual([]);
  press();
  expect(done()).toEqual(['remove_loadout_preset', 'clear_all_items']);
});

it('loads a cold shelf, reopens it immediately and keeps it during a replacement', async () => {
  wear('Default', 1);
  function requestVersion(version: number) {
    store.set(gameDataAtom, (data) => ({
      ...data,
      loadout_catalogue: { ...catalogue, version },
    }));
  }
  requestVersion(2);
  const first = Promise.withResolvers<Response>();
  const next = Promise.withResolvers<Response>();
  fetched.mockReturnValueOnce(first.promise).mockReturnValueOnce(next.promise);
  const page = await act(async () => render(<LoadoutPage />));
  expect(page.container.querySelector('.LoadoutRoom__loading')).toBeTruthy();
  await act(async () => first.resolve(Response.json({ ...hats, version: 2 })));
  const tile = (container: HTMLElement) =>
    container.querySelector('.LoadoutRoom__tile')?.textContent;
  expect(tile(page.container)).toBe('Hat');
  await act(async () => page.unmount());

  const reopened = await act(async () => render(<LoadoutPage />));
  expect(tile(reopened.container)).toBe('Hat');
  expect(fetched).toHaveBeenCalledTimes(1);

  await act(async () => {
    requestVersion(3);
    reopened.rerender(<LoadoutPage />);
  });
  expect(tile(reopened.container)).toBe('Hat');
  await act(async () => {
    const [head] = hats.loadout_tabs;
    next.resolve(
      Response.json({
        ...hats,
        version: 3,
        loadout_tabs: [
          { ...head, contents: [{ ...head.contents[0], name: 'New hat' }] },
        ],
      }),
    );
  });
  expect(tile(reopened.container)).toBe('New hat');
  expect(fetched).toHaveBeenCalledTimes(2);
});
