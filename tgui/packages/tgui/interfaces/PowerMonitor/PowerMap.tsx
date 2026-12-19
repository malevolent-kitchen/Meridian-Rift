import { memo, useMemo, useRef, useState } from 'react';
import { clamp } from 'tgui-core/math';
import { classes } from 'tgui-core/react';
import { useDimensions } from '../common/SpriteEditor/helpers';
import { markers, type PlacedMarker, placeMarkers } from './markers';
import type { Deck, Grid, Network, SelectGrid, Tab, Target } from './model';
import { MapSymbol, MapToggle } from './PowerIcons';
import { Wireframe } from './Wireframe';

type Props = {
  visible: boolean[];
  network: Network;
  decks: Deck[];
  grid: Grid;
  tab: Tab;
  focus: Target | null;
  select: SelectGrid;
};

const fit = { zoom: 1, x: 0, y: 0 };
const initialZoom = 2.4;
type View = typeof fit & { level: number; focus: Target | null };
const devices = [
  ['Sources', 'Sources'],
  ['SMES', 'SMES'],
  ['Subnetwork', 'Subnetwork'],
  ['APCs', 'APC'],
] as const;

export const PowerMap = memo(function PowerMap({
  visible,
  grid,
  tab,
  network,
  decks,
  focus,
  select,
}: Props) {
  const [labels, setLabels] = useState(true);
  const [view, setView] = useState<View>();
  const viewport = useRef<HTMLDivElement>(null);
  const [width, height] = useDimensions(viewport);
  const [drag, setDrag] = useState<{ x: number; y: number } | null>(null);
  const points = useMemo(
    () => markers(network, grid, tab, focus),
    [grid, tab, network, focus],
  );
  const target = focus?.position ?? network.origin;
  const level = view?.level ?? target[2];
  const deck = decks.find((d) => d.z === level) ?? decks[0];
  const unit = deck
    ? Math.max(
        0.1,
        Math.min((width - 28) / deck.width, (height - 28) / deck.height),
      )
    : 0;
  const closeUp = grid.areas.length > 0 && grid.areas.length < 4;
  const zoom = view?.zoom ?? (focus ? (closeUp ? 6 : 4) : initialZoom);
  const scale = unit * zoom;
  const pins = useMemo(
    () => (deck ? placeMarkers(points, deck, scale, focus, labels) : []),
    [points, deck, scale, focus, labels],
  );
  if (view && view.focus !== focus) {
    setView(undefined);
    return null;
  }
  if (!deck) {
    return (
      <div className="PowerMonitor__empty">
        No station map for this console.
      </div>
    );
  }

  const centerX = (deck.width - 1) / 2;
  const centerY = (deck.height - 1) / 2;
  const limitX = Math.max(0, centerX - width / (2 * scale));
  const limitY = Math.max(0, centerY - (height * 0.74) / scale);
  const dx = centerX - target[0] + deck.x;
  const dy = target[1] - deck.y - centerY;
  const x = view?.x ?? (focus ? dx : clamp(dx, -limitX, limitX));
  const y = view?.y ?? (focus ? dy : clamp(dy, -limitY, limitY));
  const left = (width - deck.width * scale) / 2 + x * scale;
  const top = (height - deck.height * scale) / 2 + y * scale;
  const markerSize = clamp(4.8 * Math.sqrt(scale), 12, 24);

  function move({ zoom, x, y }: typeof fit, deckLevel = level) {
    setView({ zoom, x, y, level: deckLevel, focus });
  }

  function zoomBy(factor: number, mouseX = 0, mouseY = 0) {
    const next = clamp(zoom * factor, 1, 12);
    const shift = 1 / (unit * next) - 1 / scale;
    move(
      next === 1
        ? fit
        : { zoom: next, x: x + mouseX * shift, y: y + mouseY * shift },
    );
  }

  return (
    <div className="PowerMap">
      <div className="PowerMap__toolbar">
        <div className="PowerMap__zoom">
          <span>Zoom: {(zoom / initialZoom).toFixed(1)}x</span>
          <button aria-label="Zoom out" onClick={() => zoomBy(0.8)}>
            −
          </button>
          <button aria-label="Zoom in" onClick={() => zoomBy(1.25)}>
            +
          </button>
        </div>
        <MapToggle
          label="Show departments"
          checked={labels}
          onClick={() => setLabels(!labels)}
        />
        <button className="PowerMap__action" onClick={() => setView(undefined)}>
          Recenter
        </button>
      </div>
      <div
        className="PowerMap__viewport"
        ref={viewport}
        onWheel={(event) => {
          const box = event.currentTarget.getBoundingClientRect();
          zoomBy(
            event.deltaY < 0 ? 1.25 : 0.8,
            event.clientX - box.left - width / 2,
            event.clientY - box.top - height / 2,
          );
        }}
        onPointerDown={(event) => {
          if (event.button !== 0 || (event.target as Element).closest('button'))
            return;
          setDrag({
            x: event.clientX - x * scale,
            y: event.clientY - y * scale,
          });
          event.currentTarget.setPointerCapture(event.pointerId);
        }}
        onPointerMove={(event) => {
          if (!drag) return;
          move({
            zoom,
            x: (event.clientX - drag.x) / scale,
            y: (event.clientY - drag.y) / scale,
          });
        }}
        onLostPointerCapture={() => setDrag(null)}
      >
        <div
          className="PowerMap__sheet"
          style={{
            // Composite the deck during drags. At rest snap fine SVG lines to the pixel grid.
            transform: drag ? `translate3d(${left}px,${top}px,0)` : undefined,
            left: drag ? 0 : left,
            top: drag ? 0 : top,
            width: scale * deck.width,
            height: scale * deck.height,
          }}
        >
          <Wireframe
            network={network}
            deck={deck}
            scale={scale}
            selected={grid.id}
            visible={visible}
          />
          {pins.map((pin) => {
            const { px, py, point } = pin;
            if (
              px + left < 0 ||
              px + left > width ||
              py + top < 0 ||
              py + top > height
            )
              return null;
            return (
              <MapPin
                key={
                  point.target.areaIndex ??
                  point.kind + point.target.position.join() + point.target.name
                }
                pin={pin}
                tab={tab}
                size={markerSize}
                small={scale < 4}
                select={select}
              />
            );
          })}
        </div>
      </div>
      <div className="PowerMap__legend">
        <div className="PowerMap__devices">
          {devices.map(([kind, name]) => (
            <span key={kind}>
              <MapSymbol kind={kind} />
              {name}
            </span>
          ))}
        </div>
        <div className="PowerMap__decks">
          {decks.map((d, i) => (
            <button
              key={d.z}
              aria-pressed={level === d.z}
              onClick={() => move(fit, d.z)}
            >
              Deck {i + 1}
            </button>
          ))}
          <button onClick={() => move(fit)}>Fit deck</button>
        </div>
      </div>
    </div>
  );
});

// During a drag only pins entering or leaving the viewport need DOM work.
const MapPin = memo(function MapPin({
  pin: { point, px, py, active, label },
  tab,
  size,
  small,
  select,
}: {
  pin: PlacedMarker;
  tab: Tab;
  size: number;
  small: boolean;
  select: SelectGrid;
}) {
  const { target, kind, grid: gridId, color } = point;
  const { name, position } = target;
  const tiny =
    ((kind === 'APCs' && tab !== 'APCs') || kind === 'Sources') &&
    small &&
    !active;
  const next =
    kind === 'Console' ||
    kind === 'Subnetwork' ||
    (kind === 'SMES' && tab !== 'SMES')
      ? 'Subnetworks'
      : kind;
  return (
    <button
      title={`${name} · ${position[0]}, ${position[1]}`}
      aria-label={name}
      className={classes([
        'PowerMap__marker',
        `is-${kind}`,
        active && 'is-active',
      ])}
      style={{
        left: px,
        top: py,
        width: tiny ? 9 : size,
      }}
      onClick={() => select(gridId, target, next)}
    >
      <MapSymbol kind={kind} />
      {label && (
        <b
          style={{
            color,
            left: `calc(50% + ${label.x}px)`,
            top: `calc(50% + ${label.y}px)`,
          }}
        >
          {label.caption}
        </b>
      )}
    </button>
  );
});
