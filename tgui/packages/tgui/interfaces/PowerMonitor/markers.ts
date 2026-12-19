import type { Deck, Grid, Network, Tab, Target } from './model';
import { bankTarget, pinTarget, shortName } from './model';

export type Marker = {
  target: Target;
  grid: number;
  kind: 'SMES' | 'Subnetwork' | 'APCs' | 'Sources' | 'Console';
  caption?: string;
  color?: string;
  priority?: number;
};

const departments: Record<string, string> = {
  '#1B67A5': '#ffed48',
  '#5B97BC': '#71ddf5',
  '#C96DBF': '#f785e5',
  '#CB0000': '#ff5353',
  '#FFA62B': '#ffb43b',
  '#B18644': '#ef9d37',
  '#58C800': '#a4ec48',
};

function isFocused(point: Target, focus: Target | null) {
  return (
    point.name === focus?.name &&
    point.areaIndex === focus.areaIndex &&
    point.position.every((coord, i) => coord === focus.position[i])
  );
}

export function markers(
  network: Network,
  grid: Grid,
  tab: Tab,
  focus: Target | null,
) {
  const all: Marker[] = [];
  const seen = new Set<string>();
  const main = network.main.id;
  const overview = grid.id === main;
  for (const bank of network.banks) {
    if (!overview && bank.input !== grid.id && bank.output !== grid.id)
      continue;
    const key = [bank.name, bank.input, bank.output, bank.z].join();
    const target = bankTarget(bank);
    const duplicate = seen.has(key);
    if (tab !== 'SMES' && duplicate && !isFocused(target, focus)) continue;
    const branch = bank.output !== null && bank.output !== main;
    all.push({
      target,
      kind: branch && tab !== 'SMES' ? 'Subnetwork' : 'SMES',
      grid: bank.output ?? bank.input ?? grid.id,
      caption: duplicate ? undefined : shortName(bank.name),
      priority: 3,
      color: branch ? '#fff468' : '#ffab46',
    });
    seen.add(key);
  }
  for (const net of network.grids) {
    if (overview || tab === 'Sources' || net.id === grid.id) {
      for (const pin of net.sources) {
        all.push({ target: pinTarget(pin), grid: net.id, kind: 'Sources' });
      }
    }
    if (net.id !== grid.id) continue;
    for (const [index, pin] of net.areas.entries()) {
      const [name, , , , color] = pin;
      const title = name
        .replace(/ (Central|Division|Lab)$/, '')
        .replace('Supermatter Engine Room', 'Supermatter')
        .replace('Departure Lounge', 'Departures');
      const landmark =
        /^(Bridge|Cargo Bay|Brig|Hydroponics|Bar|Library|Departures|Research|Medbay|Dormitories|Engineering|Chapel|Robotics|Armory|Kitchen|Chemistry|Courtroom|Warehouse|Atmospherics|Supermatter)$/.test(
          title,
        );
      all.push({
        target: pinTarget(pin, index),
        grid: net.id,
        kind: 'APCs',
        caption: overview ? title : `${shortName(name)} APC`,
        priority: !overview ? 3 : landmark ? 2 : 1,
        color: !overview
          ? '#a9f864'
          : (departments[color?.toUpperCase() ?? ''] ?? '#c5c6c7'),
      });
    }
  }
  all.push({
    target: { position: network.origin, name: 'Monitor' },
    grid: network.local,
    kind: 'Console',
  });
  return all;
}

type Rect = { x: number; y: number; w: number; h: number };

function collides(a: Rect, b: Rect) {
  return (
    a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y
  );
}

export type PlacedMarker = {
  point: Marker;
  px: number;
  py: number;
  active: boolean;
  priority: number;
  label?: { caption: string; x: number; y: number };
};

// Resolve collisions in deck coordinates. Panning only changes which pins are in view.
export function placeMarkers(
  points: Marker[],
  deck: Deck,
  scale: number,
  focus: Target | null,
  labels: boolean,
) {
  const pins: PlacedMarker[] = [];
  const occupied: Rect[] = [];
  for (const point of points) {
    const [x, y, z] = point.target.position;
    if (z !== deck.z) continue;
    const px = (x - deck.x + 0.5) * scale;
    const py = (deck.height - y + deck.y - 0.5) * scale;
    const active = isFocused(point.target, focus);
    const priority = active ? 4 : (point.priority ?? 0);
    pins.push({ point, px, py, active, priority });
    if (point.kind !== 'APCs' || active || scale > 4) {
      occupied.push({ x: px - 6, y: py - 6, w: 12, h: 12 });
    }
  }

  pins.sort((a, b) => b.priority - a.priority);
  for (const pin of pins) {
    const { point, px, py, active, priority } = pin;
    const bank = point.kind === 'SMES' || point.kind === 'Subnetwork';
    const caption = active
      ? bank
        ? `${point.target.name.replace(/ SMES$/, '')} SMES`
        : point.target.name
      : point.caption;
    const show =
      active ||
      (labels &&
        (priority >= 3 || (priority === 2 && scale >= 2.5) || scale >= 5.5));
    if (!show || !caption) continue;
    const w = Math.ceil(caption.length * 6.85) + 10;
    const h = 20;
    const above = { x: -w / 2, y: -h - 13 };
    const below = { x: -w / 2, y: 13 };
    const right = { x: 13, y: -h / 2 };
    const left = { x: -w - 13, y: -h / 2 };
    // Ordinary area names stay directly above their APC. In tight clusters
    // the marker itself reveals the name on hover or keyboard focus.
    const positions = priority === 1 ? [above] : [above, below, right, left];
    for (const offset of positions) {
      const rect = { x: px + offset.x, y: py + offset.y, w, h };
      if (occupied.some((box) => collides(rect, box))) continue;
      occupied.push(rect);
      pin.label = { caption, x: offset.x + w / 2, y: offset.y + h / 2 };
      break;
    }
    if (active && !pin.label) {
      // Even in a dense cluster, reserve space for the selected name first.
      occupied.push({ x: px + above.x, y: py + above.y, w, h });
      pin.label = { caption, x: 0, y: above.y + h / 2 };
    }
  }
  return pins;
}
