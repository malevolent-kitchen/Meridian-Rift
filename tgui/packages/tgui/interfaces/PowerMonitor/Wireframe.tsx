import { memo, useEffect, useMemo, useState } from 'react';
import type { Deck, Network } from './model';

export const circuits = [
  { label: 'Feeds', color: '#ff4500', hint: 'Generation feeds into storage' },
  { label: 'Main', color: '#ffff00', hint: 'Shared distribution lines' },
  {
    label: 'APC runs',
    color: '#45f625',
    hint: 'Subnetwork outputs and final runs to APCs',
  },
];

async function pixels(base64: string) {
  const tileMap = new Image();
  tileMap.src = `data:image/png;base64,${base64}`;
  await tileMap.decode();
  const canvas = document.createElement('canvas');
  canvas.width = tileMap.width;
  canvas.height = tileMap.height;
  const context = canvas.getContext('2d')!;
  context.drawImage(tileMap, 0, 0);
  return context.getImageData(0, 0, tileMap.width, tileMap.height).data;
}

async function floorPlan(deck: Deck) {
  const { width, height } = deck;
  const data = await pixels(deck.image);
  const solid = new Uint8Array(width * height);
  let floors = '';
  let edges = '';
  let hatch = '';
  let doors = '';

  // Canvas rounds translucent minimap colors by a channel value on some clients.
  for (let i = 0; i < solid.length; i++) {
    const r = data[i * 4];
    const g = data[i * 4 + 1];
    const b = data[i * 4 + 2];
    if (!data[i * 4 + 3]) continue;
    if (Math.abs(r - 17) <= 1 && g === r && b === r) solid[i] = 1;
    if (Math.abs(r - 82) <= 1 && g === r && b === r) solid[i] = 2;
    if (
      Math.abs(r - 69) <= 1 &&
      Math.abs(g - 30) <= 1 &&
      Math.abs(b - 94) <= 1
    ) {
      doors += `M${i % width} ${Math.floor(i / width)}h1v1h-1z m.5 0v1`;
    }
  }
  for (let y = 0; y < height; y++) {
    let start = 0;
    for (let x = 0; x < width; x++) {
      const i = y * width + x;
      if (!data[i * 4 + 3]) {
        start = x + 1;
        continue;
      }
      if (x + 1 === width || !data[(i + 1) * 4 + 3]) {
        const run = x - start + 1;
        floors += `M${start} ${y}h${run}v1h-${run}z`;
      }
      if (!solid[i]) continue;
      const corner = `M${x} ${y}`;
      if (!solid[i - width]) edges += `${corner}h1`;
      if (!solid[i + width]) edges += `${corner}m0 1h1`;
      if (!x || !solid[i - 1]) edges += `${corner}v1`;
      if (x === width - 1 || !solid[i + 1]) edges += `${corner}m1 0v1`;
      if (solid[i] === 1) hatch += `${corner}l1 1`;
    }
  }
  return { floors, edges, hatch, doors };
}

// Short feeds arrive as (world x, world y, directions) triples. Clip them
// before indexing so a tile beyond one edge can't wrap onto another row.
function cableTiles(deck: Deck, tiles: number[], occupied: number[]) {
  const { width, height } = deck;
  const data = new Uint8Array(width * height);
  for (let i = 0; i < tiles.length; i += 3) {
    const x = tiles[i] - deck.x;
    const y = deck.y + height - 1 - tiles[i + 1];
    if (x >= 0 && x < width && y >= 0 && y < height) {
      const index = y * width + x;
      data[index] = tiles[i + 2];
      occupied.push(index);
    }
  }
  return data;
}

export async function cablePaths(
  deck: Deck,
  grid: Network['main'],
  network: Network,
) {
  const result = { id: grid.id, paths: ['', '', ''] };
  const mask = grid.wires[deck.z];
  if (!mask) return result;
  const sparse = Array.isArray(mask);
  const occupied: number[] = [];
  const data = sparse ? cableTiles(deck, mask, occupied) : await pixels(mask);
  const stride = sparse ? 1 : 4;
  const { width, height } = deck;
  const main = grid === network.main;
  const role = main ? 1 : grid.branch ? 2 : 0;
  const links = (i: number) => data[i * stride] & 15;
  const branches = new Set<number>();

  // Only color the spur up to the first fork. A shared trunk can feed several APCs.
  if (main) {
    for (const [, x, y, z] of grid.areas) {
      if (z !== deck.z || x < deck.x || x >= deck.x + width) continue;
      let i = (height + deck.y - y - 1) * width + x - deck.x;
      let back = 0;
      while (!branches.has(i)) {
        const next = links(i) & ~back;
        if (!next || next & (next - 1)) break;
        branches.add(i);
        if (next === 4 && i % width === width - 1) break;
        if (next === 8 && i % width === 0) break;
        i += next === 1 ? -width : next === 2 ? width : next === 4 ? 1 : -1;
        back = next === 1 ? 2 : next === 2 ? 1 : next === 4 ? 8 : 4;
      }
    }
  }

  const count = sparse ? occupied.length : width * height;
  for (let j = 0; j < count; j++) {
    const i = sparse ? occupied[j] : j;
    const dirs = links(i);
    if (!dirs) continue;
    const point = `M${i % width} ${Math.floor(i / width)}`;
    if (dirs & 4 && i % width !== width - 1 && links(i + 1) & 8) {
      result.paths[branches.has(i) || branches.has(i + 1) ? 2 : role] +=
        `${point}h1`;
    }
    if (dirs & 2 && links(i + width) & 1) {
      result.paths[branches.has(i) || branches.has(i + width) ? 2 : role] +=
        `${point}v1`;
    }
  }
  return result;
}

async function drawDeck(deck: Deck, network: Network) {
  const [floor, networks] = await Promise.all([
    floorPlan(deck),
    Promise.all(network.grids.map((grid) => cablePaths(deck, grid, network))),
  ]);
  return { floor, networks, deck };
}

type Props = {
  deck: Deck;
  network: Network;
  scale: number;
  selected: number;
  visible: boolean[];
};

export const Wireframe = memo(function Wireframe({
  deck,
  network,
  scale,
  selected,
  visible,
}: Props) {
  const plans = useMemo(
    () => new Map<Deck, ReturnType<typeof drawDeck>>(),
    [network],
  );
  const [plan, setPlan] = useState<Awaited<ReturnType<typeof drawDeck>>>();
  useEffect(() => {
    let cancelled = false;
    const pending = plans.get(deck) ?? drawDeck(deck, network);
    plans.set(deck, pending);
    pending.then((next) => {
      if (!cancelled) setPlan(next);
    });
    return () => {
      cancelled = true;
    };
  }, [deck, network, plans]);
  if (plan?.deck !== deck) return null;
  const { floor, networks } = plan;
  const overview = selected === network.main.id;
  const wall = 1 / scale;
  return (
    <svg
      aria-hidden="true"
      width="100%"
      height="100%"
      viewBox={`0 0 ${deck.width} ${deck.height}`}
      fill="none"
    >
      <path d={floor.floors} fill="#030b0f" />
      <g stroke="#66a4d9" strokeWidth={wall} opacity={scale < 4 ? 0.7 : 1}>
        <path d={floor.edges} shapeRendering="crispEdges" />
        {scale >= 4 && (
          <path
            d={floor.hatch}
            opacity=".90"
            strokeWidth={wall * 0.8}
            shapeRendering="crispEdges"
          />
        )}
        <path d={floor.doors} opacity=".75" strokeWidth={wall * 0.75} />
      </g>
      <g
        transform="translate(.5 .5)"
        shapeRendering="crispEdges"
        strokeLinecap="square"
      >
        {networks.map(({ id, paths }) => {
          const highlight = !overview && selected === id;
          return (
            <g key={id} opacity={overview || highlight ? 1 : 0.35}>
              {paths.map(
                (path, i) =>
                  path &&
                  visible[i] && (
                    <path
                      key={i}
                      d={path}
                      stroke={circuits[i].color}
                      transform={i === 0 ? 'translate(-.2 -.2)' : undefined}
                      strokeWidth={Math.max(1 / scale, highlight ? 0.22 : 0.2)}
                    />
                  ),
              )}
            </g>
          );
        })}
      </g>
    </svg>
  );
});
