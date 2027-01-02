// THIS IS AN APHELION UI FILE
import { afterEach, beforeEach, expect, it, mock, spyOn } from 'bun:test';
import {
  act,
  cleanup,
  fireEvent,
  render,
  within,
} from '@testing-library/react';
import { useState } from 'react';
import * as acts from 'tgui/events/act';
import { gameDataAtom, store } from 'tgui/events/store';

import { FeatureColorInput } from '../../preferences/features/base';
import type { ServerData } from '../../types';
import { ServerPrefs } from '../../useServerPrefs';

// Webpack's require.context loads the features, which bun can't.
mock.module('../../preferences/features', () => ({
  features: { eye_color: { name: 'Eye color', component: FeatureColorInput } },
}));
const { Visuals } = await import('.');

const server = {
  species: {
    fox: { name: 'Fox', enabled_features: ['tail_toggle', 'ears_toggle'] },
  },
  hairstyle_name: { choices: ['Bald', 'Afro'], icons: {} },
  feature_ears: { choices: ['Fox', 'None'] },
  feature_horns: { choices: ['None', 'Dragon'] },
  hair_gradient: { choices: ['None', 'Full'] },
  body_type: { choices: ['male', 'female'] },
  socks: { name: 'Socks', choices: ['Nude', 'Striped'] },
  random: {
    defaults: {
      allow_mismatched_parts_toggle: 3,
      ears_toggle: 3,
      feature_ears: 3,
    },
  },
} as unknown as ServerData;

const saved = store.get(gameDataAtom);
let sent: ReturnType<typeof spyOn>;
beforeEach(() => {
  sent = spyOn(acts, 'sendAct');
});
afterEach(() => {
  cleanup();
  sent.mockRestore();
  store.set(gameDataAtom, saved);
});

const GROUPS = {
  features: { hairstyle_name: 'Bald' },
  clothing: {},
  non_contextual: { random_body: 2 },
};

/** The section in a window, which closes what's open for a click on anything else. */
function Window() {
  const [opened, setOpened] = useState<string | null>(null);
  return (
    <div
      title="window"
      onClick={() => setOpened((now) => (now === opened ? null : now))}
    >
      <div title="title bar" className="TitleBar__dragZone" />
      <Visuals opened={opened} setOpened={setOpened} goTo={() => {}} />
    </div>
  );
}

/** The page of a fox with hair and room for horns, its head in view, and what it has sent. */
function open(
  mixed: Record<string, unknown> = {
    allow_mismatched_parts_toggle: 1,
    horns_toggle: 0,
  },
  groups: Partial<typeof GROUPS> = GROUPS,
) {
  const page = (parts: Record<string, unknown>) => {
    store.set(gameDataAtom, {
      active_slot: 1,
      character_preferences: {
        misc: { species: 'fox', gender: 'male' },
        names: {},
        secondary_features: parts,
        randomization_overrides: {},
        ...groups,
      },
      preview_options: [],
    });
    return (
      <ServerPrefs.Provider value={server}>
        <Window />
      </ServerPrefs.Provider>
    );
  };
  const view = render(page(mixed));
  fireEvent.click(view.getByText('HEAD'));
  return {
    ...view,
    update: (parts: Record<string, unknown>) =>
      act(() => view.rerender(page({ ...mixed, ...parts }))),
    sent: () =>
      sent.mock.calls
        .filter(([action]) => action === 'set_preference')
        .map(([, { preference, value }]) => [preference, value]),
  };
}

it('turns a part on before it sends the style it was fitted in', () => {
  const { getByText, getByTitle, getByRole, sent } = open();
  fireEvent.click(getByText('Add part'));
  fireEvent.click(getByTitle('Horns'));
  expect(sent()).toEqual([]);
  fireEvent.click(getByRole('option', { name: 'Dragon' }));
  expect(sent()).toEqual([
    ['horns_toggle', true],
    ['feature_horns', 'Dragon'],
  ]);
});

it("puts a species' own part back on, and takes it off by its × or with None", () => {
  const { getByText, getByTitle, getByRole, getByLabelText, update, sent } =
    open({ ears_toggle: 0 });
  fireEvent.click(getByText('Add part'));
  fireEvent.click(getByTitle('Ears'));
  const style = (name: string) => getByRole('option', { name });
  expect(style('None').getAttribute('aria-selected')).toBe('true');
  fireEvent.click(style('Fox'));
  update({ ears_toggle: 1, feature_ears: 'Fox' });
  // The list is still there, for another one.
  expect(style('Fox').getAttribute('aria-selected')).toBe('true');
  fireEvent.click(style('None'));
  fireEvent.click(getByTitle('window'));
  fireEvent.click(getByLabelText('Remove Ears'));
  expect(sent()).toEqual([
    ['ears_toggle', true],
    ['feature_ears', 'Fox'],
    ['ears_toggle', false],
    ['ears_toggle', false],
  ]);
});

it("opens a part's styles with one click and closes them with another", () => {
  const { getByTitle, queryAllByRole } = open();
  fireEvent.click(getByTitle('Hair'));
  expect(queryAllByRole('option')).toHaveLength(2);
  fireEvent.click(getByTitle('Hair'));
  expect(queryAllByRole('option')).toHaveLength(0);
});

it('selects nothing for a click beside the parts, but not for one on their settings', () => {
  const { container, getByText, getByTitle } = open({
    ears_toggle: 1,
    feature_ears: 'Fox',
  });
  const bar = container.querySelector('.Visuals__bar')!;
  const shown = () => bar.querySelector('h3')!.textContent;
  fireEvent.click(getByTitle('Hair'));
  fireEvent.click(bar);
  expect(shown()).toBe('Hair');
  fireEvent.click(getByTitle('Edit name'));
  fireEvent.click(getByText('Cancel'));
  expect(shown()).toBe('Hair');
  fireEvent.click(container.querySelector('.Visuals__stage')!);
  expect(shown()).toBe('Ears');
});

it('saves what was typed in the profile for a press anywhere else in the window', () => {
  const identity = { ...GROUPS.non_contextual, custom_species: 'Fox' };
  const { getByTitle, getByRole, queryByRole, sent } = open(undefined, {
    ...GROUPS,
    non_contextual: identity,
  });
  fireEvent.click(getByTitle('Edit displayed species'));
  const box = getByRole('textbox');
  fireEvent.change(box, { target: { value: 'Red fox' } });
  fireEvent.mouseDown(box);
  fireEvent.mouseDown(getByTitle('title bar'));
  expect(sent()).toEqual([]);
  fireEvent.mouseDown(getByTitle('window'));
  expect(sent()).toEqual([['custom_species', 'Red fox']]);
  expect(queryByRole('textbox')).toBeNull();
});

it('keeps the flavor text typed on the card when Escape closes its box', () => {
  const identity = { ...GROUPS.non_contextual, flavor_text: 'Tall' };
  const { getByTitle, getByRole, queryByRole, sent } = open(undefined, {
    ...GROUPS,
    non_contextual: identity,
  });
  fireEvent.click(getByTitle('Edit flavor text'));
  const box = getByRole('textbox');
  fireEvent.change(box, { target: { value: 'Tall and thin' } });
  fireEvent.keyDown(window, { key: 'Escape' });
  expect(sent()).toEqual([['flavor_text', 'Tall and thin']]);
  expect(queryByRole('textbox')).toBeNull();
});

it("shows the settings of the part under the pointer, and then the selected one's again", () => {
  const { container, getByText, getByTitle } = open({
    ears_toggle: 1,
    feature_ears: 'Fox',
  });
  const shown = () => container.querySelector('.Visuals__bar h3')!.textContent;
  const lit = () =>
    container.querySelector('.Visuals__part.is-active strong')!.textContent;
  fireEvent.mouseEnter(getByTitle('Hair').parentElement!);
  expect([shown(), lit()]).toEqual(['Hair', 'Hair']);
  fireEvent.mouseLeave(getByTitle('Hair').parentElement!);
  expect([shown(), lit()]).toEqual(['Ears', 'Ears']);
  fireEvent.mouseEnter(getByText('BODY'));
  expect(getByText('Go to the body.')).toBeTruthy();
  fireEvent.mouseLeave(getByText('BODY'));
  // The tab that's on.
  fireEvent.mouseEnter(getByText('HEAD'));
  expect([shown(), lit()]).toEqual(['Ears', 'Ears']);
});

it('goes back a step at a time from what can be added, by a click beside it or the ×', () => {
  const { container, getByText, getByTitle, getByLabelText } = open();
  const stage = container.querySelector('.Visuals__stage')!;
  fireEvent.click(getByText('Add part'));
  fireEvent.click(getByText('Mismatched parts'));
  expect(getByText('Pick a part.')).toBeTruthy();
  fireEvent.click(getByTitle('Horns'));
  expect(getByText('Pick a style.')).toBeTruthy();
  fireEvent.click(getByTitle('window'));
  expect(getByText('Pick a part.')).toBeTruthy();
  fireEvent.click(getByTitle('Horns'));
  fireEvent.click(getByLabelText('Close'));
  expect(getByText('Pick a part.')).toBeTruthy();
  fireEvent.click(stage);
  expect(getByText('Add part')).toBeTruthy();
});

it('stops adding parts once something else is opened', () => {
  const { getByText, getByLabelText, getByTitle, queryByText } = open(
    undefined,
    {
      ...GROUPS,
      clothing: { socks: 'Nude' },
    },
  );
  fireEvent.click(getByText('Add part'));
  fireEvent.click(getByLabelText('Socks'));
  expect(queryByText('Pick a part.')).toBeNull();
  fireEvent.click(getByTitle('window'));
  expect(getByText('Add part')).toBeTruthy();
});

it('has the switches on the card, and adds what mismatched parts allow', () => {
  const { getByText, queryByText, queryByTitle, update, sent } = open();
  update({ allow_mismatched_parts_toggle: 0, allow_emissives_toggle: 1 });
  expect(queryByText('Adult parts')).toBeNull();
  fireEvent.click(getByText('Add part'));
  expect(queryByTitle('Horns')).toBeNull();
  fireEvent.click(getByText('Mismatched parts'));
  update({});
  expect(queryByTitle('Horns')).toBeTruthy();
  update({ allow_emissives_toggle: 1 });
  fireEvent.click(getByText('Emissives'));
  expect(sent()).toEqual([
    ['allow_mismatched_parts_toggle', true],
    ['allow_emissives_toggle', false],
  ]);
  fireEvent.click(getByText('Done'));
  expect(getByText('Hide lines')).toBeTruthy();
});

it('has adult parts in a layer of their own while the server sends their switch', () => {
  const { queryByText, getByText, getByTitle, update, sent } = open();
  expect(queryByText('ANATOMY')).toBeNull();
  update({ allow_genitals_toggle: 0 });
  fireEvent.click(getByText('ANATOMY'));
  fireEvent.click(getByText('Adult parts'));
  expect(sent()).toEqual([['allow_genitals_toggle', true]]);
  update({ allow_genitals_toggle: 1, feature_womb: 'Normal' });
  expect(getByTitle('Womb')).toBeTruthy();
});

it('goes to the body when ERP is turned off with the anatomy layer open', () => {
  const { getByText, queryByText, update } = open();
  update({ allow_genitals_toggle: 0 });
  fireEvent.click(getByText('ANATOMY'));
  update({});
  expect(queryByText('ANATOMY')).toBeNull();
  expect(getByText('BODY').getAttribute('aria-pressed')).toBe('true');
});

it('opens for a species with nothing in some groups, which the server leaves out', () => {
  const { container } = open(
    { eye_color: '#ffffff' },
    { non_contextual: GROUPS.non_contextual },
  );
  const palette = within(
    container.querySelector<HTMLElement>('.VisualsPalette')!,
  );
  expect(palette.getByTitle('Copy #FFFFFF')).toBeTruthy();
});

it("shows a part's dice in the bar while the body is random, and none in its list", () => {
  const { container, getByRole } = open(
    {
      allow_mismatched_parts_toggle: 1,
      ears_toggle: 1,
      feature_ears: 'Fox',
    },
    { ...GROUPS, non_contextual: { random_body: 3 } },
  );
  const dice = (within: Element) =>
    within.querySelectorAll('.fa-dice-d20').length;
  const bar = container.querySelector('.Visuals__bar')!;
  expect(bar.querySelector('h3')!.textContent).toBe('Ears');
  // One for whether it's on, one for its style.
  expect(dice(bar)).toBe(2);
  expect(dice(container.querySelector('.VisualsProfile__switches')!)).toBe(1);
  fireEvent.click(getByRole('button', { name: 'Style Fox' }));
  expect(dice(getByRole('dialog'))).toBe(0);
  expect(dice(container)).toBe(3);
});
