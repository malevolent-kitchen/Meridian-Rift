// THIS IS AN APHELION UI FILE
import { expect, it, mock, spyOn } from 'bun:test';
import { fireEvent, render } from '@testing-library/react';
import { gameDataAtom, resetStore, store } from '../../events/store';
import { PowerMonitorContent } from '../PowerMonitor';
import { AreaList } from './AreaList';
import { markers, placeMarkers } from './markers';
import { connections, type Layout, pinTarget, type Readings } from './model';
import { PowerTrend } from './PowerTrend';
import { cablePaths } from './Wireframe';

const layout: Layout = {
  version: 'test',
  origin: [5, 5, 1],
  banks: [],
  grids: [
    {
      id: 1,
      areas: [
        ['Storage', 10, 20, 1],
        ['Storage', 30, 20, 1],
        ['Bar', 30, 20, 2],
      ],
      history: [
        [1234567, 0],
        [100, 25],
        [70, 50],
      ],
      sources: [],
      wires: {},
    },
  ],
};
const grid = layout.grids[0];
const readings: Readings = {
  sample: 50,
  samplePower: [70, 50],
  power: [99, 88],
  generation: [],
  areas: [
    [70, 30, 0],
    [80, 90, 0],
    [0, 0, 0],
  ],
};

it('reads the nearest recorded pair and follows a growing history without moving the pointer', () => {
  const view = render(
    <PowerTrend layout={layout} readings={[readings]} index={0} />,
  );
  const cursor = view.container.querySelector('.PowerTrend__cursor')!;
  cursor.getBoundingClientRect = () => new DOMRect(10, 10, 100, 50);
  const hover = (clientX: number) => fireEvent.pointerMove(cursor, { clientX });
  const values = () =>
    [...view.getByRole('tooltip').querySelectorAll('strong')].map(
      (el) => el.textContent,
    );
  hover(10);
  expect(values()).toEqual(['1,234,567 W', '0 W']);
  hover(45);
  expect(values()).toEqual(['100 W', '25 W']);
  hover(109);
  expect(values()).toEqual(['70 W', '50 W']);
  const next: Readings = { ...readings, sample: 100, samplePower: [80, 55] };
  view.rerender(<PowerTrend layout={layout} readings={[next]} index={0} />);
  expect(values()).toEqual(['80 W', '55 W']);
  fireEvent.pointerLeave(cursor);
  expect(view.queryByRole('tooltip')).toBeNull();
});

it('reveals the requested APC through a conflicting search, once per click even after reordering', () => {
  const locate = mock();
  const view = render(
    <AreaList grid={grid} readings={readings} locate={locate} focus={null} />,
  );
  const scroll = spyOn(
    HTMLElement.prototype,
    'scrollIntoView',
  ).mockImplementation(() => {});
  try {
    const input = view.getByPlaceholderText('Find an area');
    fireEvent.change(input, { target: { value: 'Bar' } });
    expect(view.queryByText('Storage')).toBeNull();
    const focus = pinTarget(grid.areas[0], 0);
    view.rerender(
      <AreaList
        grid={grid}
        readings={readings}
        locate={locate}
        focus={focus}
      />,
    );
    const selected = () => view.container.querySelector('[aria-current=true]')!;
    expect(selected().closest('tr')?.textContent).toContain('30 W');
    expect(scroll).toHaveBeenCalledTimes(1);
    const changed: Readings = {
      ...readings,
      areas: [[70, 150, 0], ...readings.areas.slice(1)],
    };
    view.rerender(
      <AreaList grid={grid} readings={changed} locate={locate} focus={focus} />,
    );
    expect(selected().closest('tr')?.textContent).toContain('150 W');
    expect(scroll).toHaveBeenCalledTimes(1);
    view.rerender(
      <AreaList
        grid={grid}
        readings={changed}
        locate={locate}
        focus={{ ...focus }}
      />,
    );
    expect(scroll).toHaveBeenCalledTimes(2);
    fireEvent.click(selected());
    expect(locate).toHaveBeenCalledWith(focus);
  } finally {
    scroll.mockRestore();
  }
});

it('places both same-named APCs in deck coordinates and keeps focus with labels off', () => {
  const deck = { x: 1, y: 1, z: 1, width: 40, height: 40, image: '' };
  const network = connections(layout);
  const points = markers(network, grid, 'APCs', null);
  const pins = placeMarkers(points, deck, 10, null, true).filter(
    (pin) => pin.point.kind === 'APCs',
  );
  expect(pins.map((pin) => pin.label?.caption)).toEqual(['Storage', 'Storage']);
  expect(pins.map((pin) => pin.point.target.areaIndex)).toEqual([0, 1]);
  const focus = pins[1].point.target;
  const focused = placeMarkers(points, deck, 10, focus, false);
  expect(
    focused.filter((pin) => pin.label).map((pin) => pin.point.target),
  ).toEqual([focus]);
});

it('keeps Generation feeds open when switching between feeds and the main grid', () => {
  const banks = [2, 3].map((input) => ({
    name: `Generator ${input} SMES`,
    input,
    output: 1,
    x: input,
    y: 1,
    z: 1,
  }));
  const feeds = banks.map(({ input }) => ({ ...grid, id: input, areas: [] }));
  store.set(gameDataAtom, {
    powerLayout: { ...layout, grids: [grid, ...feeds], banks },
    powerReadings: {
      version: layout.version,
      grids: [readings, readings, readings],
      banks: banks.map(() => [100, 50, 20]),
    },
  });
  try {
    const view = render(<PowerMonitorContent />);
    const group = view.getByText('Generation feeds (2)');
    fireEvent.click(group);
    for (const name of ['Generator 2', 'Generator 3']) {
      const feed = view.getByText(name);
      fireEvent.click(feed);
      expect(view.getByText('Subnetworks').getAttribute('aria-pressed')).toBe(
        'true',
      );
      expect(feed.closest('button')?.getAttribute('aria-pressed')).toBe('true');
      expect(
        view.getByText('Generation feeds (2)').getAttribute('aria-expanded'),
      ).toBe('true');
    }
    fireEvent.click(view.getByText('Main grid', { selector: 'strong' }));
    expect(
      view.getByText('Generation feeds (2)').getAttribute('aria-expanded'),
    ).toBe('true');
    fireEvent.click(group);
    expect(view.queryByText('Generator 2')).toBeNull();
  } finally {
    resetStore();
  }
});

it('draws connected solar cables over blank space without wrapping across deck edges', async () => {
  const deck = { x: 80, y: 180, z: 2, width: 3, height: 2, image: '' };
  const feed = {
    ...grid,
    id: 2,
    areas: [],
    wires: {
      2: [
        [80, 181, 4], // east across the catwalk
        [81, 181, 10], // west and south
        [81, 180, 1], // north to the catwalk
        [82, 181, 4], // right edge
        [80, 180, 8], // left edge on the next row
        [84, 181, 4], // would overwrite the turn if the x coordinate wrapped
      ].flat(),
    },
  };
  const network = connections({ ...layout, grids: [grid, feed] });
  const result = await cablePaths(deck, network.getGrid(feed.id)!, network);
  expect(result.paths).toEqual(['M0 0h1M1 0v1', '', '']);
});
