// THIS IS AN APHELION UI FILE
import {
  type DirectionEntry,
  editorLabel,
  facingOf,
  type LayoutEntry,
} from './types';

export type PlacementTarget = 'base' | 'pose' | 'arousal';

export function placementGroup(wide: boolean, direction: number | string) {
  if (!wide) return undefined;
  if (direction === 1 || direction === 'north') return 'north';
  if (direction === 2 || direction === 'south') return 'south';
  return 'side';
}

export function placementBase(entry: LayoutEntry, group?: string) {
  return { ...entry, ...(group ? entry.placement_groups?.[group] : {}) };
}

const SEEN_FROM = {
  north: ', seen from behind',
  south: ', seen from the front',
  side: ', seen from the side',
};

/** Says when a change to a part's placement shows. */
export function placementScope(
  target: PlacementTarget,
  view: { direction: string; pose: string; arousal: string },
  wide: boolean,
) {
  if (target === 'base') {
    const group = placementGroup(wide, view.direction);
    return `Applies to: every pose${group ? SEEN_FROM[group] : ''}`;
  }
  const { pose, direction, arousal } = view;
  const shown =
    target === 'arousal' ? [pose, direction, arousal] : [pose, direction];
  return `Applies to: ${shown.map(editorLabel).join(' · ')}`;
}

/** Legacy direction entries remain shared fallbacks; every pose gets its own key. */
export function posePlacement(
  entry: LayoutEntry,
  direction: string | number,
  pose: string,
  arousal: string,
) {
  const facing =
    typeof direction === 'number' ? facingOf(direction) : direction;
  const key = `${pose}_${facing}`;
  const saved: Partial<DirectionEntry> =
    entry.advanced[key] ?? entry.advanced[facing] ?? {};
  const directional: DirectionEntry = {
    visible: true,
    pixel_x: 0,
    pixel_y: 0,
    rotation: 0,
    scale: 1,
    priority: 5,
    ...saved,
  };
  return {
    key,
    directional,
    effective: { ...directional, ...directional.arousal?.[arousal] },
  };
}
