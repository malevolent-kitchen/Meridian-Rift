// THIS IS AN APHELION UI FILE
import { useEffect, useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Button, Input, Modal, Section, Stack } from 'tgui-core/components';

import type { FeatureNumericData } from '../../preferences/features/base';
import { createSetPreference, type PreferencesMenuData } from '../../types';
import { useServerPrefs } from '../../useServerPrefs';
import { keepDrawer } from './Drawer';

/** What the profile card has a pencil for. */
export const PROFILE_FIELDS = {
  custom_species: 'Displayed species',
  age: 'Physical age',
  name: 'Name',
  flavor_text: 'Flavor text',
};

export type ProfileField = keyof typeof PROFILE_FIELDS;

/** What a press may land on and keep the editor open: its own box, and the window's drag and resize handles. */
const KEEPS_OPEN = [
  '.Modal',
  '.TitleBar__dragZone',
  '.Window__resizeHandle__e',
  '.Window__resizeHandle__s',
  '.Window__resizeHandle__se',
].join();

type EditorProps = {
  /** The flavor text has a box of its own. */
  field: Exclude<ProfileField, 'flavor_text'>;
  initial: string;
  onClose: () => void;
};

/** Edits one field of the profile card. A click beside it keeps what was typed, as leaving any other input does. */
export function ProfileEditor({ field, initial, onClose }: EditorProps) {
  const { act, data } = useBackend<PreferencesMenuData>();
  const server = useServerPrefs();
  const [value, setValue] = useState(initial);
  const key = field === 'name' ? data.name_to_use : field;
  const limits = server?.[key] as { maximum_length?: number } | undefined;
  const age = server?.age as FeatureNumericData | undefined;
  const valid =
    field === 'age'
      ? !!age &&
        Number.isInteger(Number(value)) &&
        Number(value) >= age.minimum &&
        Number(value) <= age.maximum
      : field !== 'name' || !!value.trim();

  function save() {
    if (!valid) {
      return;
    }
    if (value !== initial) {
      createSetPreference(act, key)(field === 'age' ? Number(value) : value);
    }
    onClose();
  }

  // A press rather than a click: selecting text can let go of the pointer out there.
  // On the whole window, whose tabs and other characters take the editor away.
  useEffect(() => {
    function onPress(event: MouseEvent) {
      if (!(event.target as Element).closest(KEEPS_OPEN)) {
        (valid ? save : onClose)();
      }
    }
    document.addEventListener('mousedown', onPress, true);
    return () => document.removeEventListener('mousedown', onPress, true);
  });

  return (
    <div onClick={keepDrawer}>
      <Modal width="420px" onEscape={onClose}>
        <Section title={PROFILE_FIELDS[field]}>
          <Stack vertical>
            <Stack.Item>
              <Input
                autoFocus
                autoSelect
                fluid
                value={value}
                maxLength={limits?.maximum_length}
                onChange={setValue}
                onEnter={save}
                onEscape={onClose}
              />
            </Stack.Item>
            <Stack.Item>
              <Stack align="center">
                <Stack.Item grow>
                  {field === 'age' &&
                    age &&
                    `${age.minimum}–${age.maximum} years`}
                  {limits?.maximum_length &&
                    `${value.length} / ${limits.maximum_length}`}
                </Stack.Item>
                <Stack.Item>
                  <Button onClick={onClose}>Cancel</Button>
                  <Button disabled={!valid} onClick={save}>
                    Save
                  </Button>
                </Stack.Item>
              </Stack>
            </Stack.Item>
          </Stack>
        </Section>
      </Modal>
    </div>
  );
}
