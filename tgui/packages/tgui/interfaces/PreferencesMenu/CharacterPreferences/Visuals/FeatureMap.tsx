// THIS IS AN APHELION UI FILE
import { useAtom } from 'jotai';
import { useEffect, useMemo } from 'react';
import { Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import { useAnatomyView } from '../CharacterPreview/AnatomyPreview';
import { pointedAtom, usePartMap } from '../CharacterPreview/parts';
import type { Anatomy, Part, Target } from './anatomy';
import { ANCHORS } from './anchors';
import { SpareCaption, WornCaption } from './Caption';
import {
  guide,
  inView,
  type Label,
  layLabels,
  laySites,
  pinOnPart,
  type Spot,
} from './mapLayout';

type Props = {
  parts: Part[];
  selected: Part | undefined;
  values: Anatomy['values'];
  /** The parts are ones to add, each going to the + of its zone. */
  adding: boolean;
  /** Only the parts of this zone, or all of them without one. */
  zone: string;
  /** Shows the labels alone, with nothing on the character. */
  hidden: boolean;
  /** Something is open over the labels on the right. */
  covered: boolean;
  /** Where a place on the character leads. */
  targetOf: (place: string) => Target | undefined;
  onZone: (zone: string) => void;
  onSelect: (part: Part) => void;
  onRemove: (part: Part) => void;
};

/** The parts' labels on both sides of the character. The one under the pointer has a guide to its place on it, or else the selected one. */
export function FeatureMap(props: Props) {
  const { parts, selected, values, adding, zone, hidden, covered } = props;
  const { targetOf, onZone, onSelect, onRemove } = props;
  const view = useAnatomyView();
  const { mapOf } = usePartMap(view, values);
  const [hover, setHover] = useAtom(pointedAtom);
  // Another layer's labels, or a list over the ones on the right, take a label away without the pointer leaving it.
  useEffect(() => setHover(''), [covered]);
  const labels = useMemo(
    () => layLabels(parts, view, adding),
    [parts, view, adding],
  );
  const sites = useMemo(
    () => laySites(adding ? parts : [], view),
    [parts, view, adding],
  );

  const hovered = labels.find(({ part }) => part.id === hover)?.part;
  // What's under the pointer can also be another layer's.
  const lit = hovered ?? (hover in ANCHORS ? undefined : selected);
  const active = (part: Part) => part === lit;
  const visible = labels.filter(
    ({ part, left }) =>
      (!zone || part.zone === zone) && (!covered || left || part === selected),
  );
  /** Where the guide of a part ends. An accessory can be on any side of the character, so its guide waits for the map. */
  function endOf({ part, pin }: Label) {
    if (part.whole) {
      return undefined;
    }
    const site = part.zone && sites.get(part.zone);
    const places = mapOf(part.id);
    if (site || !view || !places) {
      return site || (part.zone ? undefined : pin);
    }
    return pinOnPart(pin, view, places, (place) => targetOf(place) === part);
  }

  const ends = new Map<Part, Spot>();
  if (view && (!hidden || adding)) {
    for (const label of visible.filter(({ part }) => active(part))) {
      const end = endOf(label);
      if (end && inView(end)) {
        ends.set(label.part, end);
      }
    }
  }

  return (
    <>
      {ends.size > 0 && (
        <svg
          className="Visuals__guides"
          viewBox="0 0 900 820"
          aria-hidden="true"
        >
          {visible.map((label) => {
            const end = ends.get(label.part);
            return end && <path key={label.part.id} d={guide(label, end)} />;
          })}
        </svg>
      )}
      {!!view &&
        Array.from(sites, ([name, [left, top]]) => (
          <button
            type="button"
            key={name}
            className="Visuals__site"
            aria-label={name}
            aria-pressed={name === zone || name === hovered?.zone}
            title={name}
            style={{ left, top }}
            onClick={() => onZone(name === zone ? '' : name)}
          >
            <Icon name="plus" />
          </button>
        ))}
      {visible.map(({ part, left, y, tight }) => {
        const { id, label, extra, removable } = part;
        const end = ends.get(part);
        const hovers = {
          onMouseEnter: () => setHover(id),
          onMouseLeave: () => setHover(''),
        };
        return (
          <div
            key={id}
            className={classes([
              'Visuals__part',
              active(part) && 'is-active',
              extra && 'is-extra',
            ])}
          >
            {end && !adding && (
              <i
                className="Visuals__dot"
                style={{ left: end[0], top: end[1] }}
              />
            )}
            {(left || !covered) && (
              <div
                className={classes([
                  'Visuals__caption',
                  left ? 'west' : 'east',
                  adding && 'spare',
                  tight && 'tight',
                ])}
                style={{ top: y }}
                {...hovers}
              >
                <button
                  type="button"
                  aria-pressed={part === selected}
                  title={label}
                  onClick={() => onSelect(part)}
                >
                  {adding ? (
                    <SpareCaption part={part} />
                  ) : (
                    <WornCaption part={part} values={values} />
                  )}
                </button>
                {removable && !adding && (
                  <button
                    type="button"
                    className="Visuals__remove"
                    aria-label={`Remove ${label}`}
                    title={`Remove ${label}`}
                    onClick={() => onRemove(part)}
                  >
                    <Icon name="xmark" />
                  </button>
                )}
              </div>
            )}
          </div>
        );
      })}
    </>
  );
}
