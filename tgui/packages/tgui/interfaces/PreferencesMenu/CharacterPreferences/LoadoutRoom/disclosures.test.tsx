// THIS IS AN APHELION UI FILE
import { afterEach, beforeEach, expect, it, type Mock, spyOn } from 'bun:test';
import { cleanup, fireEvent, render } from '@testing-library/react';
import * as acts from 'tgui/events/act';
import { gameDataAtom, store } from 'tgui/events/store';

import { Browser } from './Browser';
import type { CatalogueFile, Chosen, ShelfItem } from './catalogue';
import { difference, shelfGroups } from './variants';

const hat = (path: string, name: string, group = 'Hats'): ShelfItem => ({
  path,
  name,
  group,
  buttons: 0,
  worn: true,
  icon: null,
  icon_state: null,
});

const stacked = (path: string, name: string, stack: string) => ({
  ...hat(path, name),
  stack,
});

const tab = { category_icon: null, category_info: null, erp_category: false };
const stock: CatalogueFile = {
  version: 1,
  button_lists: [[]],
  loadout_tabs: [
    {
      ...tab,
      name: 'Head',
      contents: [
        stacked('/beanie', 'Beanie  (Colorable)', '/beanie'),
        stacked('/black', 'Beanie (Black)', '/beanie'),
        { ...stacked('/gold', 'Beanie (Gold)', '/beanie'), donator_only: true },
        stacked('/red', 'Beanie (Red)', '/beanie'),
        hat('/festive', 'Beanie - Christmas'),
        hat('/beret', 'Beret', 'Jobs'),
      ],
    },
    {
      ...tab,
      name: 'Suits',
      contents: [
        hat('/jacket', 'Jacket', 'Jobs'),
        hat('/coat', 'Coat', 'Formalwear'),
      ],
    },
  ],
};

const saved = store.get(gameDataAtom);
let sent: Mock<typeof acts.sendAct>;

function wear(loadout: Chosen) {
  store.set(gameDataAtom, {
    character_preferences: { misc: { loadout_lists: { loadout } } },
  });
}

beforeEach(() => {
  sent = spyOn(acts, 'sendAct').mockImplementation(() => {});
  wear({});
});
afterEach(() => {
  cleanup();
  sent.mockRestore();
  store.set(gameDataAtom, saved);
});

function browse() {
  const page = render(<Browser file={stock} />);
  const find = (selector: string) =>
    page.container.querySelector<HTMLButtonElement>(selector)!;
  const values = (selector: string) =>
    [...page.container.querySelectorAll<HTMLButtonElement>(selector)].map(
      (button) => button.value,
    );
  return {
    ...page,
    stack: () => find('.LoadoutRoom__stack'),
    tray: () => values('.LoadoutRoom__tray .LoadoutRoom__tile'),
    tiles: () => values('.LoadoutRoom__tile'),
    find,
  };
}

it('only stacks items with the same stack, under the name they share', () => {
  const contents = [
    stacked('/atmos', "Atmos Tech's Tailcoat", '/tailcoat'),
    hat('/d20', 'D20'),
    hat('/weighted', 'D20 (Weighted)'),
    stacked('/bar', 'Medal - Bar', '/bar'),
    stacked('/hollow', 'Medal - Bar (Hollow)', '/bar'),
    stacked('/scarf', 'Scarf (Red)', '/hidden'),
    stacked('/tailcoat', 'Tailcoat', '/tailcoat'),
    stacked('/loose', 'Tie - Loose', '/tie'),
    stacked('/tie', 'Tie (Black)', '/tie'),
  ];
  const [group] = shelfGroups({ ...tab, name: 'Items', contents });
  const shown = group.items.map(({ path, name, variants }) => [
    path,
    name,
    variants?.map((variant) => difference(variant, name)),
  ]);
  expect(shown).toEqual([
    ['/tailcoat', 'Tailcoat', ["Atmos Tech's Tailcoat", 'Tailcoat']],
    ['/d20', 'D20', undefined],
    ['/weighted', 'D20 (Weighted)', undefined],
    ['/bar', 'Medal - Bar', ['Medal - Bar', 'Hollow']],
    ['/scarf', 'Scarf (Red)', undefined],
    ['/tie', 'Tie', ['Loose', 'Black']],
  ]);
});

it('opens a stack on its listed variants and shows the one picked', () => {
  const { stack, tray, tiles, find, rerender } = browse();
  expect(tiles()).toEqual(['/beanie', '/festive', '/beret']);
  expect(stack().textContent).toBe('Beanie');
  fireEvent.click(stack());
  expect(stack().getAttribute('aria-expanded')).toBe('true');
  expect(tray()).toEqual(['/beanie', '/black', '/red']);
  expect(sent).not.toHaveBeenCalled();

  const red = find('.LoadoutRoom__tray [value="/red"]');
  expect(red.textContent).toBe('Red');
  fireEvent.click(red);
  expect(sent).toHaveBeenCalledWith('select_item', {
    path: '/red',
    deselect: false,
  });
  wear({ '/red': [] });
  rerender(<Browser file={stock} />);
  expect(tray()).toHaveLength(3);
  fireEvent.click(stack());
  expect(tiles()).toEqual(['/red', '/festive', '/beret']);
  expect(stack().getAttribute('aria-pressed')).toBe('true');
  expect(stack().textContent).toBe('Beanie (Red)');
  expect(sent).toHaveBeenCalledTimes(1);

  wear({ '/red': [], '/black': [] });
  rerender(<Browser file={stock} />);
  expect(stack().value).toBe('/black');
  expect(stack().textContent).toBe('Beanie');
});

it('closes the tray on a click outside it, which still does its work', () => {
  const { stack, tray, find } = browse();
  fireEvent.click(stack());
  fireEvent.click(find('.LoadoutRoom__tray'));
  fireEvent.pointerDown(document.body);
  expect(tray()).toHaveLength(3);
  fireEvent.click(find('[value="/festive"]'));
  expect(tray()).toEqual([]);
  expect(sent).toHaveBeenCalledWith('select_item', {
    path: '/festive',
    deselect: false,
  });

  fireEvent.click(stack());
  fireEvent.click(document.body);
  expect(tray()).toEqual([]);

  fireEvent.click(stack());
  fireEvent.keyDown(document.body, { key: 'Escape' });
  expect(tray()).toEqual([]);
  expect(document.activeElement).toBe(stack());
});

it('searches inside stacks and opens the one a selected item is in', () => {
  wear({ '/red': [] });
  const { stack, tray, tiles, getByLabelText, getByText, getByTitle } =
    browse();
  const query = getByLabelText('Search for an item');
  fireEvent.change(query, { target: { value: 'be' } });
  expect(tiles()).toEqual(['/beanie', '/black', '/red', '/festive', '/beret']);
  expect(stack()).toBeNull();

  fireEvent.click(getByText('Suits'));
  expect(tiles()).toEqual(['/jacket', '/coat']);
  fireEvent.click(getByTitle('Show Beanie (Red)'));
  expect(tray()).toEqual(['/beanie', '/black', '/red']);
  expect(sent).not.toHaveBeenCalled();
});

it("keeps an item's options closed after a character without the item", () => {
  const file = { ...stock, button_lists: [[{ label: 'Recolor' }]] };
  wear({ '/beret': [] });
  const { container, getByTitle, rerender } = render(<Browser file={file} />);
  const options = () => container.querySelector('.LoadoutRoom__options');
  fireEvent.click(getByTitle('Change'));
  expect(options()).toBeTruthy();
  for (const loadout of [{}, { '/beret': [] }] as Chosen[]) {
    wear(loadout);
    rerender(<Browser file={file} />);
    expect(options()).toBeNull();
  }
});
