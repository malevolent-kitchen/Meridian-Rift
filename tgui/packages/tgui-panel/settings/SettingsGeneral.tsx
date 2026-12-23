import {
  IMPL_HUB_STORAGE,
  IMPL_IFRAME_INDEXED_DB,
  IMPL_UNAVAILABLE, // APHELION EDIT ADDITION - CHAT_SETTINGS
  type StorageImplementation,
  storage,
} from 'common/storage';
import { atom, useAtom, useAtomValue } from 'jotai'; // APHELION EDIT ADDITION - CHAT_SETTINGS
import { useEffect, useState } from 'react';
import {
  Box,
  Button,
  Collapsible,
  Divider,
  Icon,
  Input,
  LabeledList,
  Section,
  Slider,
  Stack,
  Tooltip,
} from 'tgui-core/components';
import { toFixed } from 'tgui-core/math';
import { capitalize } from 'tgui-core/string';
// APHELION EDIT ADDITION START - CHAT_SETTINGS
import { chatLoadedAtom } from '../chat/atom';
import { chatHistorySnapshot } from '../chat/helpers';
// APHELION EDIT ADDITION END
import { chatRenderer } from '../chat/renderer';
import { FONTS, THEMES } from './constants';
import { resetPaneSplitters, setEditPaneSplitters } from './scaling';
import { exportChatSettings, importChatSettings } from './settingsImExport';
import { useSettings } from './use-settings';

export function SettingsGeneral(props) {
  const { settings, updateSettings } = useSettings();
  const [freeFont, setFreeFont] = useState(false);

  const [editingPanes, setEditingPanes] = useState(false);

  return (
    <Section>
      <LabeledList>
        <LabeledList.Item label="Theme">
          {THEMES.map((THEME) => (
            <Button
              key={THEME}
              selected={settings.theme === THEME}
              color="transparent"
              onClick={() =>
                updateSettings({
                  theme: THEME,
                })
              }
            >
              {capitalize(THEME)}
            </Button>
          ))}
        </LabeledList.Item>
        <LabeledList.Item label="UI sizes">
          <Stack>
            <Stack.Item>
              <Button
                onClick={() =>
                  setEditingPanes((val) => {
                    setEditPaneSplitters(!val);
                    return !val;
                  })
                }
                color={editingPanes ? 'red' : undefined}
                icon={editingPanes ? 'save' : undefined}
              >
                {editingPanes ? 'Save' : 'Adjust UI Sizes'}
              </Button>
            </Stack.Item>
            <Stack.Item>
              <Button onClick={resetPaneSplitters} icon="refresh" color="red">
                Reset
              </Button>
            </Stack.Item>
          </Stack>
        </LabeledList.Item>
        <LabeledList.Item label="Font style">
          <Stack.Item>
            {!freeFont ? (
              <Collapsible
                title={settings.fontFamily}
                width="100%"
                buttons={
                  <Button
                    icon={freeFont ? 'lock-open' : 'lock'}
                    color={freeFont ? 'good' : 'bad'}
                    onClick={() => {
                      setFreeFont(!freeFont);
                    }}
                  >
                    Custom font
                  </Button>
                }
              >
                {FONTS.map((FONT) => (
                  <Button
                    key={FONT}
                    fontFamily={FONT}
                    selected={settings.fontFamily === FONT}
                    color="transparent"
                    onClick={() =>
                      updateSettings({
                        fontFamily: FONT,
                      })
                    }
                  >
                    {FONT}
                  </Button>
                ))}
              </Collapsible>
            ) : (
              <Stack>
                <Input
                  fluid
                  value={settings.fontFamily}
                  onBlur={(value) =>
                    updateSettings({
                      fontFamily: value,
                    })
                  }
                />
                <Button
                  ml={0.5}
                  icon={freeFont ? 'lock-open' : 'lock'}
                  color={freeFont ? 'good' : 'bad'}
                  onClick={() => {
                    setFreeFont(!freeFont);
                  }}
                >
                  Custom font
                </Button>
              </Stack>
            )}
          </Stack.Item>
        </LabeledList.Item>
        <LabeledList.Item label="Font size" verticalAlign="middle">
          <Stack textAlign="center">
            <Stack.Item grow>
              <Slider
                width="100%"
                step={1}
                stepPixelSize={20}
                minValue={8}
                maxValue={32}
                value={settings.fontSize}
                unit="px"
                format={(value) => toFixed(value)}
                onChange={(e, value) => updateSettings({ fontSize: value })}
              />
            </Stack.Item>
          </Stack>
        </LabeledList.Item>
        <LabeledList.Item label="Line height">
          <Slider
            width="100%"
            step={0.01}
            minValue={0.8}
            maxValue={5}
            value={settings.lineHeight}
            format={(value) => toFixed(value, 2)}
            onChange={(e, value) =>
              updateSettings({
                lineHeight: value,
              })
            }
          />
        </LabeledList.Item>
        <LabeledList.Item label="Command bar">
          <Button.Checkbox
            checked={settings.eagerCommandBarSuggestions}
            color="transparent"
            onClick={() =>
              updateSettings({
                eagerCommandBarSuggestions:
                  !settings.eagerCommandBarSuggestions,
              })
            }
          >
            Show suggestions while typing
          </Button.Checkbox>
        </LabeledList.Item>
        <LabeledList.Item label="Storage">
          <StorageIndicator />
          {/* APHELION EDIT ADDITION START - CHAT_SETTINGS */}
          <HistoryRecovery />
          {/* APHELION EDIT ADDITION END */}
        </LabeledList.Item>
      </LabeledList>
      <Divider />
      <Stack fill>
        <Stack.Item mt={0.15}>
          <Button
            icon="compact-disc"
            tooltip="Export chat settings"
            onClick={exportChatSettings}
          >
            Export settings
          </Button>
        </Stack.Item>
        <Stack.Item mt={0.15}>
          <Button.File
            accept=".json"
            tooltip="Import chat settings"
            icon="arrow-up-from-bracket"
            onSelectFiles={importChatSettings}
          >
            Import settings
          </Button.File>
        </Stack.Item>
        <Stack.Item grow mt={0.15}>
          <Button
            icon="save"
            tooltip="Export current tab history into HTML file"
            onClick={() => chatRenderer.saveToDisk()}
          >
            Save chat log
          </Button>
        </Stack.Item>
        <Stack.Item mt={0.15}>
          <Button.Confirm
            icon="trash"
            tooltip="Erase current tab history"
            onClick={() => chatRenderer.clearChat()}
          >
            Clear chat
          </Button.Confirm>
        </Stack.Item>
      </Stack>
    </Section>
  );
}

// APHELION EDIT ADDITION START - CHAT_SETTINGS
// Keep the verification state if the player closes and reopens Settings.
const recoveryAtom = atom<'idle' | 'saving' | 'failed' | 'saved'>('idle');

function HistoryRecovery() {
  const loaded = useAtomValue(chatLoadedAtom);
  const [status, setStatus] = useAtom(recoveryAtom);
  if (!loaded) return null;
  if (status === 'saving') return <Box>Checking saved history...</Box>;
  if (status === 'saved') {
    return <Box color="good">Chat history saving resumed.</Box>;
  }
  if (!storage.canReplaceChatHistory()) return null;

  return (
    <Box mt={0.5} color="average" maxWidth="max(12em, 100vw - 17em)">
      {status === 'failed'
        ? "Couldn't verify the new history. Saving is still paused."
        : 'Replace the old log with messages from this session? This cannot be undone. Tabs and settings stay unchanged.'}
      <Box mt={0.5}>
        <Button.Confirm
          icon="save"
          confirmContent="Overwrite old history?"
          onClick={async (event) => {
            // Holding Enter or Space must not confirm an overwrite.
            if (event.repeat) return;
            setStatus('saving');
            const saved = await storage.replaceChatHistory(
              chatHistorySnapshot(),
            );
            setStatus(saved ? 'saved' : 'failed');
          }}
        >
          Replace saved history
        </Button.Confirm>
      </Box>
    </Box>
  );
}

// APHELION EDIT ADDITION END
function StorageIndicator() {
  const [impl, setImpl] = useState<StorageImplementation | null>(null);

  useEffect(() => {
    storage.getImpl().then(setImpl);
  }, []);

  switch (impl) {
    // APHELION EDIT ADDITION START - CHAT_SETTINGS
    case IMPL_UNAVAILABLE:
      return (
        <Box inline color="bad">
          Storage unavailable
        </Box>
      );
    // APHELION EDIT ADDITION END
    case IMPL_IFRAME_INDEXED_DB:
      return (
        // <Tooltip content={`Saved to the storage CDN (${Byond.storageCdn}).`}> // APHELION EDIT REMOVAL - CHAT_SETTINGS
        // APHELION EDIT ADDITION START - CHAT_SETTINGS
        <Tooltip content={`Browser storage for ${Byond.storageCdn}`}>
          {/* APHELION EDIT ADDITION END */}
          <Box inline color="good">
            <Icon mr={0.5} name="cloud" />
            Storage CDN
          </Box>
        </Tooltip>
      );
    case IMPL_HUB_STORAGE:
      return (
        // <Tooltip content="The storage CDN did not load, so settings are saved in BYOND's built-in storage instead."> // APHELION EDIT REMOVAL - CHAT_SETTINGS
        // APHELION EDIT ADDITION START - CHAT_SETTINGS
        <Tooltip
          content={
            Byond.storageCdn
              ? 'Using BYOND storage. When the CDN returns, its saved settings take priority.'
              : "Using BYOND's built-in storage."
          }
        >
          {/* APHELION EDIT ADDITION END */}
          <Box inline color="average">
            <Icon mr={0.5} name="hard-drive" />
            byondstorage (fallback)
          </Box>
        </Tooltip>
      );
    default:
      return (
        <Box inline color="label">
          Checking...
        </Box>
      );
  }
}
