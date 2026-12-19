export type Pin = [
  name: string,
  x: number,
  y: number,
  z: number,
  room: string,
  icon: string,
  state: string,
  direction: number,
];
export type AreaPin = [
  name: string,
  x: number,
  y: number,
  z: number,
  color?: string | null,
];
export type Position = [x: number, y: number, z: number];
export type Sample = [supply: number, draw: number];
export type Deck = {
  z: number;
  x: number;
  y: number;
  width: number;
  height: number;
  image: string;
};
type Bank = {
  name: string;
  input: number | null;
  output: number | null;
  x: number;
  y: number;
  z: number;
};
export type Grid = {
  id: number;
  areas: AreaPin[];
  sources: Pin[];
  // Per deck, a PNG mask or a flat list of x, y, directions triples.
  wires: Record<string, string | number[]>;
  history: Sample[];
};
export type Readings = {
  sample: number;
  samplePower: Sample | null;
  power: Sample;
  areas: [charge: number, watts: number, modes: number][];
  generation: number[];
};
export type Layout = {
  origin: Position;
  version: string;
  grids: Grid[];
  banks: Bank[];
};
export type MonitorData = {
  powerDecks: Deck[];
  powerLayout: Layout;
  powerReadings: {
    version: string;
    grids: Readings[];
    banks: [charge: number, input: number, output: number][];
  };
};
export const tabs = ['Sources', 'SMES', 'Subnetworks', 'APCs'] as const;
export type Tab = (typeof tabs)[number];
export type Target = {
  position: Position;
  name: string;
  // Original index on this grid, independent of APC name, sort and search.
  areaIndex?: number;
};
export type SelectGrid = (id: number, target?: Target, tab?: Tab) => void;

export type Network = ReturnType<typeof connections>;

export function connections(layout: Layout) {
  // The host grid arrives first. Pick the same main grid from either side of a SMES.
  const ranked = layout.grids
    .map((grid, index) => ({ ...grid, index }))
    .sort((a, b) => b.areas.length - a.areas.length || a.id - b.id);
  const banks = layout.banks.map((bank, index) => ({ ...bank, index }));
  const grids = ranked.map((grid, rank) => {
    const feeding = banks.filter((bank) => bank.output === grid.id);
    const drawing = banks.filter(
      (bank) => bank.input === grid.id && bank.output !== grid.id,
    );
    const feed = drawing[0]?.name.replace(/ SMES$/, '') ?? `Grid ${grid.id}`;
    const name =
      rank === 0 ? 'Main grid' : (feeding[0]?.name ?? `${feed} feed`);
    const branch = rank === 0 || feeding.length > 0;
    return { ...grid, feeding, drawing, name, branch };
  });
  const byId = new Map(grids.map((grid) => [grid.id, grid]));
  return {
    origin: layout.origin,
    banks,
    grids,
    local: layout.grids[0].id,
    main: grids[0],
    getGrid: (id: number | null) => (id === null ? undefined : byId.get(id)),
    branches: grids.filter((grid) => grid.branch),
    feeds: grids
      .filter((grid) => !grid.branch)
      .sort(
        (a, b) =>
          b.sources.length - a.sources.length || a.name.localeCompare(b.name),
      ),
  };
}

export function bankTarget(bank: Bank): Target {
  return { name: bank.name, position: [bank.x, bank.y, bank.z] };
}

export function pinTarget(
  [name, x, y, z]: Pin | AreaPin,
  areaIndex?: number,
): Target {
  return { name, position: [x, y, z], areaIndex };
}

export function shortName(name: string) {
  return name
    .replace(/ (Server Room|Engine Room|Maintenance|Central|Division|Lab)$/, '')
    .replace('Testing Chambers', 'SMES')
    .replace('Gravity Generator Room', 'Gravity Generator')
    .replace('RB-MK2 Reactor Room', 'RB-MK2 Reactor');
}

export function areaRows(grid: Grid, readings: Readings) {
  return grid.areas.map((pin, index) => {
    const [charge, watts, modes] = readings.areas[index];
    return { index, pin, charge, watts, modes };
  });
}

export type AreaEntry = ReturnType<typeof areaRows>[number];

export function byDraw(a: AreaEntry, b: AreaEntry) {
  return b.watts - a.watts;
}
