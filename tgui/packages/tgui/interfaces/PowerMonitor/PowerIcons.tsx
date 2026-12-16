import { memo } from 'react';
import { DmIcon } from 'tgui-core/components';
import type { Marker } from './markers';
import type { Pin } from './model';

type PinKind = Marker['kind'];

type ToggleProps = {
  checked: boolean;
  onClick: () => void;
  label: string;
  hint?: string;
  color?: string;
};

export function MapToggle({
  checked,
  onClick,
  label,
  hint,
  color,
}: ToggleProps) {
  return (
    <button title={hint} aria-pressed={checked} onClick={onClick}>
      <span className="PowerMap__check" style={{ color }}>
        {checked && '✓'}
      </span>
      {label}
    </button>
  );
}

export const MapSymbol = memo(function MapSymbol({ kind }: { kind: PinKind }) {
  return (
    <svg
      viewBox="0 0 16 16"
      aria-hidden="true"
      className={`PowerMap__symbol is-${kind}`}
    >
      {kind === 'Sources' && <circle cx="8" cy="8" r="7" fill="#800080" />}
      {kind === 'SMES' && (
        <path
          d="M5 1h6l4 7-4 7H5L1 8Z"
          strokeLinejoin="round"
          stroke="#ff4500"
          fill="#ff4500"
        />
      )}
      {kind === 'Substation' && (
        <rect x="1" y="1" width="14" height="14" rx="1.5" fill="#ffff00" />
      )}
      {kind === 'APCs' && (
        <path
          d="M6.7 2.4q1.3-2.1 2.6 0L15 12q1.2 2.1-1.3 2.1H2.3Q-.2 14.1 1 12Z"
          fill="#32cd32"
        />
      )}
      {kind === 'Console' && (
        <circle cx="8" cy="8" r="7" fill="#00ffff" stroke="#fff" />
      )}
    </svg>
  );
});

export function FlowArrow({ supply = false }: { supply?: boolean }) {
  return (
    <svg
      className="PowerMonitor__arrow"
      width="28"
      height="32"
      viewBox="0 0 28 32"
      aria-hidden="true"
    >
      <path
        fill="currentColor"
        d={
          supply
            ? 'M8 32V10H4.5L10 1l5.5 9H12v4h12v4H12v14Z'
            : 'M8 0h4v14h4V10.5L25 16l-9 5.5V18h-4v14H8Z'
        }
      />
    </svg>
  );
}

function Switchgear() {
  return (
    <svg viewBox="0 0 32 32" shapeRendering="crispEdges">
      <path
        fill="#151618"
        d="M2 5h28v26H2zM5 1h3v5H5zm9 0h3v5h-3zm9 0h3v5h-3z"
      />
      <path fill="#e1e1dc" d="M3 6h26v23H3z" />
      <path fill="#8a8b8b" d="M4 7h24v7H4zm1 8h22v11H5z" />
      <path fill="#464445" d="M5 8h22v5H5zM6 16h10v9H6zm11 0h9v9h-9z" />
      <path
        fill="#d9dad9"
        d="M4 2h5v1H4zm9 0h5v1h-5zm9 0h5v1h-5zM6 9h20v1H6zm0 2h20v1H6zM7 17h8v7H7zm11 0h7v7h-7z"
      />
      <path
        fill="#494b4e"
        d="M6 3h1v7H6zm9 0h1v7h-1zm9 0h1v7h-1zM8 18h6v4H8zm11 0h5v1h-5zm0 2h5v1h-5zm0 2h5v1h-5z"
      />
      <path fill="#ff7628" d="M9 19h4v2H9z" />
      <path fill="#151618" d="M3 26h26v3H3z" />
      <path
        fill="#ffde22"
        d="M3 29l2-3h3l-2 3zm6 0 2-3h3l-2 3zm6 0 2-3h3l-2 3zm6 0 2-3h3l-2 3z"
      />
    </svg>
  );
}

type Device = 'SMES' | 'APC' | 'Substation' | 'Source';

function sourceSprite(pin?: Pin, feedName?: string) {
  if (pin) return { icon: pin[5], icon_state: pin[6] };
  if (feedName && /\bsolar\b/i.test(feedName)) {
    return {
      icon: 'icons/obj/machines/solar.dmi',
      icon_state: 'solar_panel_glass',
    };
  }
}

export function DeviceIcon({
  kind,
  source,
  feedName,
}: {
  kind: Device;
  source?: Pin;
  feedName?: string;
}) {
  if (kind === 'APC')
    return <span className="PowerMonitor__device is-APC" aria-hidden="true" />;
  const sprite =
    kind === 'SMES'
      ? { icon: 'icons/obj/machines/engine/other.dmi', icon_state: 'smes' }
      : sourceSprite(source, feedName);
  const fallback = <MapSymbol kind={kind === 'SMES' ? 'SMES' : 'Sources'} />;
  return (
    <span className="PowerMonitor__device" aria-hidden="true">
      {kind === 'Substation' ? (
        <Switchgear />
      ) : sprite ? (
        <DmIcon
          icon={sprite.icon}
          icon_state={sprite.icon_state}
          direction={source?.[7]}
          fallback={fallback}
        />
      ) : (
        fallback
      )}
    </span>
  );
}
