// THIS IS AN APHELION UI FILE
import { useState } from 'react';
import { Box, Input } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { EditorButton as Button, EditorSelect } from './controls';
import type { CyborgEditorStore, LayoutAction } from './types';

export function PresetControls({
  store,
  model,
  modelDefaultAvailable = false,
  onAction,
  models = [],
  disabled = false,
}: {
  disabled?: boolean;
  store: CyborgEditorStore;
  model?: string;
  modelDefaultAvailable?: BooleanLike;
  models?: { id: string; department: string; skin: string }[];
  onAction: LayoutAction;
}) {
  const [name, setName] = useState(store.active_preset || '');
  const trimmedName = name.trim();
  const exists = !!store.presets[trimmedName];
  const presetModel = store.preset_models?.[trimmedName];
  const modelLabel = (id?: string) => {
    const item = models.find((entry) => entry.id === id);
    return item
      ? `${item.department} / ${item.skin}`
      : id
        ? 'Saved chassis'
        : 'No chassis saved';
  };
  const assigned = model ? store.model_presets?.[model] : undefined;
  const hasDefault = !!model && !!modelDefaultAvailable;
  return (
    <div className="CyborgEditor__presets">
      <div
        className="CyborgEditor__presetHeading"
        title="A preset keeps your whole setup: chassis, parts, colors and placement."
      >
        <Box bold mb={1}>
          Saved setups
        </Box>
      </div>
      <div>
        <Box color="label" mb={0.5}>
          Saved presets
        </Box>
        <EditorSelect
          label="Saved presets"
          options={Object.keys(store.presets).map((value) => ({
            value,
            label: `${value} · ${modelLabel(store.preset_models?.[value])}`,
          }))}
          value={exists ? trimmedName : ''}
          placeholder="Choose a saved preset"
          onChange={setName}
        />
      </div>
      {exists && (
        <Box mt={0.5} color="label">
          {modelLabel(presetModel)}
        </Box>
      )}
      <Input
        fluid
        mt={1}
        value={name}
        maxLength={24}
        placeholder="Preset name"
        aria-label="Preset name"
        onChange={setName}
      />
      <Box mt={1} className="CyborgEditor__presetActions">
        <Button
          tooltip="Saves your setup as a new preset."
          disabled={
            disabled ||
            !trimmedName ||
            exists ||
            Object.keys(store.presets).length >= 10
          }
          onClick={() => onAction({ operation: 'save', name: trimmedName })}
        >
          Save new
        </Button>
        <Button.Confirm
          key={`overwrite-${trimmedName}`}
          tooltip="Overwrites this preset with your setup."
          disabled={disabled || !exists}
          onClick={() =>
            onAction({
              operation: 'save',
              name: trimmedName,
              overwrite: true,
            })
          }
        >
          Update preset
        </Button.Confirm>
        <Button.Confirm
          key={`load-${trimmedName}`}
          tooltip="Replaces your setup with this preset, chassis included."
          disabled={disabled || !exists}
          onClick={() => onAction({ operation: 'load', name: trimmedName })}
        >
          Load preset
        </Button.Confirm>
        <Button.Confirm
          key={`delete-${trimmedName}`}
          tooltip="Deletes this preset."
          disabled={disabled || !exists}
          color="bad"
          onClick={() => onAction({ operation: 'delete', name: trimmedName })}
        >
          Delete preset
        </Button.Confirm>
      </Box>
      <Box mt={1} color="label">
        {Object.keys(store.presets).length}/10 presets
      </Box>
      <div
        className="CyborgEditor__modelDefaults"
        title="What you look like when you pick this chassis in a round."
      >
        <Box bold mb={0.5}>
          Spawn appearance
        </Box>
        <Box color="label" mb={0.5}>
          {modelLabel(model)}
        </Box>
        <Box mb={0.75}>
          On spawn:{' '}
          {assigned || (hasDefault ? 'Legacy saved appearance' : 'Your setup')}
        </Box>
        <Box className="CyborgEditor__presetActions">
          <Button.Confirm
            key={`assign-${model}-${trimmedName}`}
            disabled={
              disabled ||
              !model ||
              !exists ||
              (!!presetModel && presetModel !== model)
            }
            tooltip="You'll spawn with this preset on this chassis. If you changed something, press Update preset first."
            onClick={() =>
              onAction({ operation: 'assign_default', name: trimmedName })
            }
          >
            Use on spawn
          </Button.Confirm>
          <Button.Confirm
            key={`clear-${model}-${assigned}`}
            color="bad"
            disabled={disabled || !hasDefault}
            tooltip="You'll spawn with your setup again. The preset is kept."
            onClick={() => onAction({ operation: 'delete_default' })}
          >
            Clear assignment
          </Button.Confirm>
          {hasDefault && (
            <Button.Confirm
              key={`load-default-${model}`}
              disabled={disabled}
              tooltip="Replaces your setup with what you spawn with."
              onClick={() => onAction({ operation: 'load_default' })}
            >
              Load spawn appearance
            </Button.Confirm>
          )}
        </Box>
        {!exists && (
          <Box color="label" mt={0.5}>
            Save or select a preset to assign it.
          </Box>
        )}
        {!!presetModel && presetModel !== model && (
          <Box color="label" mt={0.5}>
            Load this preset to switch to its chassis before assigning it.
          </Box>
        )}
      </div>
    </div>
  );
}
