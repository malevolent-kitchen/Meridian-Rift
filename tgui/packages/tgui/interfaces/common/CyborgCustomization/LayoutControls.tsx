// THIS IS AN APHELION UI FILE
import type { ReactNode } from 'react';
import { Box, Section, Tooltip } from 'tgui-core/components';
import { AdjustmentSlider } from './AdjustmentSlider';
import {
  EditorButton as Button,
  ColorControls,
  EditorSelect,
} from './controls';
import {
  type PlacementTarget,
  placementBase,
  placementGroup,
  placementScope,
  posePlacement,
} from './placement';
import type {
  CyborgEditorStore,
  CyborgSlot,
  DirectionEntry,
  LayoutAction,
  PartMetadata,
  PlacementCommand,
} from './types';
import { editorLabel } from './types';

const adjustments = {
  pixel_x: {
    label: 'Horizontal position',
    min: -128,
    max: 128,
    step: 1,
    unit: 'px',
  },
  pixel_y: {
    label: 'Vertical position',
    hint: 'Higher numbers move it up.',
    min: -128,
    max: 128,
    step: 1,
    unit: 'px',
  },
  rotation: { label: 'Rotation', min: -180, max: 180, step: 1, unit: '°' },
  scale: {
    label: 'Part scale',
    hint: 'Stretches or shrinks the sprite. Part size picks another sprite instead.',
    min: 25,
    max: 200,
    step: 5,
    unit: '%',
  },
  priority: {
    label: 'Layer order',
    hint: '1 is behind the other parts, 10 is in front of them. The body itself can still cover it.',
    min: 1,
    max: 10,
    step: 1,
    unit: '',
  },
};

const TARGETS = [
  ['base', 'Every pose', 'Where the part sits, whatever your cyborg does.'],
  [
    'pose',
    'This pose',
    'Moves it only in the pose and direction you see now, on top of Every pose.',
  ],
  [
    'arousal',
    'This arousal',
    'Like This pose, but only at the arousal you picked on the left.',
  ],
] as const;

const RESETS = [
  ['position', 'placement', 'Puts Every pose back to the start.'],
  ['colors', 'colors', 'Makes this part white again.'],
  [
    'overrides',
    'poses',
    'Removes what you set under This pose and This arousal, for every pose.',
  ],
] as const;

export function LayoutControls(props: {
  store: CyborgEditorStore;
  onAction: LayoutAction;
  slot: CyborgSlot;
  part?: PartMetadata;
  spriteControl?: ReactNode;
  disabled?: boolean;
  wide?: boolean;
  placementTarget: PlacementTarget;
  onPlacementTarget: (target: PlacementTarget) => void;
  preview: {
    direction: string;
    pose: string;
    arousal: string;
  };
}) {
  const { store, slot, part, onAction, placementTarget: target } = props;
  const stateOverride = target === 'arousal';
  const { direction, pose, arousal } = props.preview;
  const entry = store.active[slot];
  const group = placementGroup(!!props.wide, direction);
  const base = placementBase(entry, group);
  const sizeIndex = Math.max(
    0,
    part?.sizes.findIndex(
      (size) =>
        size.value ===
        (entry.sprite_size ??
          (slot === 'penis' || slot === 'testicles' || slot === 'sheath'
            ? 2
            : 1)),
    ) ?? 0,
  );
  const set = (field: string, value: unknown) =>
    onAction({ operation: 'set', slot, field, value, placement_group: group });
  const placement = (scope: 'base' | 'pose' | 'arousal') => ({
    scope,
    direction,
    pose,
    arousal,
  });
  const setPlacement = (field: string, value: unknown) =>
    onAction({
      operation: 'set_placement',
      slot,
      target: placement(target),
      changes: { [field]: value },
    } as PlacementCommand);
  const {
    key: directionKey,
    directional,
    effective: arousalPlacement,
  } = posePlacement(entry, direction, pose, arousal);
  const effective = stateOverride ? arousalPlacement : directional;
  const own = entry.advanced[directionKey];
  const inherited =
    target !== 'base' && !(stateOverride ? own?.arousal?.[arousal] : own);
  const sliders = (
    values: DirectionEntry | typeof entry,
    update: typeof set,
    advanced = false,
  ) =>
    (advanced
      ? (['pixel_x', 'pixel_y', 'rotation', 'scale', 'priority'] as const)
      : (['pixel_x', 'pixel_y', 'rotation', 'scale'] as const)
    ).map((field) => (
      <AdjustmentSlider
        key={
          slot +
          '-' +
          (advanced
            ? directionKey + stateOverride + arousal
            : (group ?? 'base')) +
          '-' +
          field
        }
        {...adjustments[field]}
        wholeNumbers={field === 'pixel_x' || field === 'pixel_y'}
        disabled={props.disabled}
        value={Number(values[field]) * (field === 'scale' ? 100 : 1)}
        onChange={(value) =>
          update(field, value / (field === 'scale' ? 100 : 1))
        }
      />
    ));
  return (
    <Section title={`${editorLabel(slot)} appearance`}>
      {props.spriteControl}
      {!!part?.sizes.length && (
        <div className="CyborgEditor__size">
          <Tooltip content="Each size is a sprite of its own. The pictures here don't show your colors.">
            <Box inline color="label" className="CyborgEditor__explained">
              Part size
            </Box>
          </Tooltip>
          <div className="CyborgEditor__sizeOptions">
            <Button
              icon="chevron-left"
              aria-label="Smaller part size"
              disabled={props.disabled || sizeIndex <= 0}
              onClick={() =>
                set('sprite_size', part.sizes[sizeIndex - 1].value)
              }
            />
            {part.sizes[sizeIndex]?.icon && (
              <img
                src={`data:image/png;base64,${part.sizes[sizeIndex].icon}`}
                alt="Selected part size"
              />
            )}
            <EditorSelect
              label="Part size"
              disabled={props.disabled}
              value={String(part.sizes[sizeIndex]?.value)}
              options={part.sizes.map((size) => ({
                value: String(size.value),
                label: size.label,
              }))}
              onChange={(value) => set('sprite_size', Number(value))}
            />
            <Button
              icon="chevron-right"
              aria-label="Larger part size"
              disabled={props.disabled || sizeIndex >= part.sizes.length - 1}
              onClick={() =>
                set('sprite_size', part.sizes[sizeIndex + 1].value)
              }
            />
          </div>
        </div>
      )}
      {!!part?.color_channels.length && (
        <Box bold my={1}>
          Colors
        </Box>
      )}
      <ColorControls
        key={slot}
        colors={entry.colors}
        channels={part?.color_channels ?? []}
        disabled={props.disabled}
        onChange={(colors) => set('colors', colors)}
      />
      {props.wide && (
        <Button.Checkbox
          checked={!!entry.reuse_south}
          disabled={props.disabled}
          tooltip="Shows this part's front sprite when your cyborg faces away. Useful if it has nothing drawn for the back."
          onClick={() => set('reuse_south', !entry.reuse_south)}
        >
          Use the front sprite from behind
        </Button.Checkbox>
      )}
      <Box bold className="CyborgEditor__placement">
        Placement
      </Box>
      <div
        className="CyborgEditor__selectors"
        role="group"
        aria-label="Placement target"
      >
        {TARGETS.map(([value, label, tooltip]) => (
          <Button
            key={value}
            selected={target === value}
            tooltip={tooltip}
            onClick={() => props.onPlacementTarget(value)}
          >
            {label}
          </Button>
        ))}
      </div>
      <Box my={1} color="label">
        {placementScope(target, props.preview, !!props.wide)}
        {target === 'base' &&
          props.wide &&
          ' · Part scale applies from every angle'}
        {inherited && ' · Nothing set here yet'}
      </Box>
      {target === 'base' ? (
        <>
          {props.wide && (
            <Button.Checkbox
              checked={!!(entry.mirror_sides ?? true)}
              disabled={props.disabled}
              tooltip="Facing west shows the east placement flipped. With this off, both use the same position."
              onClick={() => set('mirror_sides', !(entry.mirror_sides ?? true))}
            >
              Flip it when facing west
            </Button.Checkbox>
          )}
          {sliders(base, setPlacement)}
        </>
      ) : (
        <>
          {!stateOverride && directional.arousal?.[arousal] && (
            <Box my={1} color="label">
              This arousal has a placement of its own, so you may not see
              changes here. Pick This arousal to edit it.
            </Box>
          )}
          <Button.Checkbox
            disabled={props.disabled}
            checked={!!effective.visible}
            onClick={() => setPlacement('visible', !effective.visible)}
          >
            Visible in this view
          </Button.Checkbox>
          {sliders(effective, setPlacement, true)}
          <Button.Confirm
            disabled={props.disabled || inherited}
            tooltip="Drops what you set here."
            onClick={() =>
              onAction({
                operation: 'inherit_placement',
                slot,
                target: placement(target),
              } satisfies PlacementCommand)
            }
          >
            {stateOverride ? 'Same as This pose' : 'Same as Every pose'}
          </Button.Confirm>
        </>
      )}
      <div className="CyborgEditor__resets">
        {RESETS.map(([kind, label, tooltip]) => (
          <Button.Confirm
            key={`${slot}-${kind}`}
            disabled={props.disabled}
            tooltip={tooltip}
            confirmContent="Confirm?"
            onClick={() => onAction({ operation: `reset_${kind}`, slot })}
          >
            Reset {label}
          </Button.Confirm>
        ))}
      </div>
    </Section>
  );
}
