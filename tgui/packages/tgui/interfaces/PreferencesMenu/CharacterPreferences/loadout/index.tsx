import { useSetAtom } from 'jotai'; // @mod ADDITION - Drawn character preview
import { Fragment, useState } from 'react';
import { useBackend } from 'tgui/backend';
// import { CharacterPreview } from 'tgui/interfaces/common/CharacterPreview'; // @mod REMOVAL - Drawn character preview
import { removeAllSkiplines } from 'tgui/interfaces/TextInputModal'; // @mod ADDITION - Multiple loadout presets
import {
  Box,
  Button,
  Dimmer, // @mod ADDITION - Multiple loadout presets
  Divider,
  Dropdown, // @mod ADDITION - Multiple loadout presets
  Flex, // @mod ADDITION - Multiple loadout presets
  Icon,
  Input,
  NoticeBox,
  Section,
  Stack,
  Tabs,
} from 'tgui-core/components';

import type { PreferencesMenuData } from '../../types'; // @mod ADDITION - Multiple loadout presets
import { useServerPrefs } from '../../useServerPrefs';
import { CharacterPreview } from '../CharacterPreview'; // @mod ADDITION - Drawn character preview
import { turnPreview } from '../CharacterPreview/turn'; // @mod ADDITION - Drawn character preview
import type {
  LoadoutCategory,
  LoadoutItem,
  LoadoutManagerData,
  typePath,
} from './base';
import { ItemIcon, LoadoutTabDisplay, SearchDisplay } from './ItemDisplay';
import { LoadoutModifyDimmer } from './ModifyPanel';

// @mod ADDITION START - MERIDIAN_UI
export const LOADOUT_CATEGORY_TABS_CLASS =
  'PreferencesMenu__LoadoutCategoryTabs';

// @mod ADDITION END
export function LoadoutPage(props) {
  const serverData = useServerPrefs();
  const loadout_tabs = serverData?.loadout.loadout_tabs || [];
  const erp_pref = useBackend<LoadoutManagerData>().data.erp_pref; // @mod ADDITION - Replaces the local const { data } = useBackend<LoadoutManagerData>();

  const [searchLoadout, setSearchLoadout] = useState('');
  const [selectedTabName, setSelectedTab] = useState(
    loadout_tabs?.[0].name || '',
  );
  const [modifyItemDimmer, setModifyItemDimmer] = useState<LoadoutItem | null>(
    null,
  );
  // @mod ADDITION START - Multiple loadout presets
  const [managingPreset, _setManagingPreset] = useState<string | null>(null);
  const { act, data } = useBackend<PreferencesMenuData>();
  const [input, setInput] = useState('');
  const setManagingPreset = (value) => {
    _setManagingPreset(value);
    setInput('');
  };
  const onType = (value: string) => {
    if (value === input) {
      return;
    }
    setInput(removeAllSkiplines(value));
  };
  // @mod ADDITION END

  if (!serverData) {
    return <NoticeBox>Loading...</NoticeBox>;
  }

  return (
    <Stack vertical fill>
      <Stack.Item>
        {/* @mod ADDITION START - Multiple loadout presets */}
        {!!managingPreset && (
          <Dimmer style={{ zIndex: '100' }}>
            <Stack
              vertical
              width="400px"
              backgroundColor="#101010"
              style={{
                borderRadius: '2px',
                position: 'relative',
                display: 'inline-block',
                padding: '5px',
              }}
            >
              <Stack.Item height="20px" width="100%">
                <Flex>
                  <Flex.Item fontSize="1.3rem">
                    {managingPreset} Loadout Preset
                  </Flex.Item>
                  {managingPreset === 'Add' && (
                    <Flex.Item ml="6px" mt="4px">
                      (
                      {
                        data.character_preferences.misc.loadout_lists.loadouts
                          .length
                      }{' '}
                      of 12 total)
                    </Flex.Item>
                  )}
                  <Flex.Item ml="auto">
                    <Button
                      icon="times"
                      color="red"
                      onClick={() => {
                        setManagingPreset(null);
                      }}
                    />
                  </Flex.Item>
                </Flex>
              </Stack.Item>
              <Stack.Item width="100%" height="20px">
                <Input
                  placeholder="Maximum of 24 characters long"
                  width="100%"
                  maxLength={24}
                  onChange={(value) => onType(value)}
                  onEnter={() => {
                    act(`${managingPreset.toLowerCase()}_loadout_preset`, {
                      name: input,
                    });
                    setManagingPreset(null);
                  }}
                  onEscape={() => setManagingPreset(null)}
                />
              </Stack.Item>
              <Stack.Item>
                <Stack justify="center">
                  <Button
                    onClick={() => {
                      act(`${managingPreset.toLowerCase()}_loadout_preset`, {
                        name: input,
                      });
                      setManagingPreset(null);
                    }}
                  >
                    Done
                  </Button>
                </Stack>
              </Stack.Item>
            </Stack>
          </Dimmer>
        )}
        {/* @mod ADDITION END */}
        {!!modifyItemDimmer && (
          <LoadoutModifyDimmer
            modifyItemDimmer={modifyItemDimmer}
            setModifyItemDimmer={setModifyItemDimmer}
          />
        )}
        <Section
          fitted
          // title="&nbsp;" // @mod REMOVAL - MERIDIAN_UI
          buttons={
            <Input
              width="200px"
              onChange={setSearchLoadout}
              placeholder="Search for an item..."
              value={searchLoadout}
            />
          }
        >
          {/* @mod WAS: <Tabs fluid align="center"> */}
          <Tabs className={LOADOUT_CATEGORY_TABS_CLASS} fluid align="center">
            {/* // @mod REMOVAL START - Adds filter before map() - Prefslocked tabs
            {loadout_tabs.map((curTab) => (
            // @mod REMOVAL END */}
            {/* @mod ADDITION START - Adds filter before map() - Prefslocked tabs */}
            {loadout_tabs
              .filter(
                (curTab) =>
                  !curTab.erp_category || (curTab.erp_category && erp_pref),
              )
              .map((curTab) => (
            // @mod ADDITION END
                <Tabs.Tab
                  key={curTab.name}
                  selected={
                    searchLoadout.length <= 1 && curTab.name === selectedTabName
                  }
                  onClick={() => {
                    setSelectedTab(curTab.name);
                    setSearchLoadout('');
                  }}
                >
                  <Box>
                    {curTab.category_icon && (
                      <Icon name={curTab.category_icon} mr={1} />
                    )}
                    {curTab.name}
                  </Box>
                </Tabs.Tab>
              ))}
          </Tabs>
        </Section>
      </Stack.Item>
      <Stack.Item grow>
        <LoadoutTabs
          loadout_tabs={loadout_tabs}
          currentTab={selectedTabName}
          currentSearch={searchLoadout}
          modifyItemDimmer={modifyItemDimmer}
          setModifyItemDimmer={setModifyItemDimmer}
          setManagingPreset={setManagingPreset} // @mod ADDITION - Multiple loadout presets
        />
      </Stack.Item>
    </Stack>
  );
}

type LoadoutTabsProps = {
  loadout_tabs: LoadoutCategory[];
  currentTab: string;
  currentSearch: string;
  modifyItemDimmer: LoadoutItem | null;
  setModifyItemDimmer: (dimmer: LoadoutItem | null) => void;
  setManagingPreset: (string) => void; // @mod ADDITION - Multiple loadout presets
};

function LoadoutTabs(props: LoadoutTabsProps) {
  const {
    loadout_tabs,
    currentTab,
    currentSearch,
    modifyItemDimmer,
    setModifyItemDimmer,
    setManagingPreset, // @mod ADDITION - Multiple loadout presets
  } = props;
  const activeCategory = loadout_tabs.find((curTab) => {
    return curTab.name === currentTab;
  });
  const searching = currentSearch.length > 1;

  const { act, data } = useBackend<PreferencesMenuData>(); // @mod ADDITION - Multiple loadout presets
  return (
    <Stack fill>
      <Stack.Item align="center" width="250px" height="100%">
        <Stack vertical fill>
          {/* // @mod REMOVAL START - Better loadout pref
          <Stack.Item height="60%">
          // @mod REMOVAL END */}
          {/* @mod ADDITION START - Better loadout pref */}
          <Stack.Item
            height="50%"
          >
          {/* @mod ADDITION END */}
            <LoadoutPreviewSection />
          </Stack.Item>
          {/* @mod ADDITION START - Multiple loadout presets */}
          <Stack.Item>
            <Section>
              <Stack vertical>
                <Stack.Item>
                  <Stack>
                    <Stack.Item>
                      <Dropdown
                        width="209px"
                        options={
                          data.character_preferences.misc.loadout_lists.loadouts
                        }
                        selected={data.character_preferences.misc.loadout_index}
                        onSelected={(value) =>
                          act('set_loadout_preset', { name: value })
                        }
                      />
                    </Stack.Item>
                    <Stack.Item>
                      <Button
                        icon="pen"
                        onClick={() => setManagingPreset('Rename')}
                        disabled={
                          data.character_preferences.misc.loadout_index ===
                          'Default'
                        }
                      />
                    </Stack.Item>
                  </Stack>
                </Stack.Item>
                <Stack.Item>
                  <Stack>
                    <Stack.Item>
                      <Button
                        onClick={() => setManagingPreset('Add')}
                        icon="plus"
                        color="good"
                      >
                        Add New Loadout
                      </Button>
                    </Stack.Item>
                    <Stack.Item ml={12.5}>
                      <Button.Confirm
                        icon="trash"
                        color="red"
                        align="center"
                        confirmContent="✓"
                        disabled={
                          data.character_preferences.misc.loadout_index ===
                          'Default'
                        }
                        tooltip={
                          data.character_preferences.misc.loadout_index ===
                          'Default'
                            ? "Can't delete the default loadout entry."
                            : 'Delete the current loadout entry.'
                        }
                        onClick={() => act('remove_loadout_preset')}
                      />
                    </Stack.Item>
                  </Stack>
                </Stack.Item>
              </Stack>
            </Section>
          </Stack.Item>
          {/* @mod ADDITION END */}
          <Stack.Item grow>
            <LoadoutSelectedSection
              all_tabs={loadout_tabs}
              modifyItemDimmer={modifyItemDimmer}
              setModifyItemDimmer={setModifyItemDimmer}
            />
          </Stack.Item>
        </Stack>
      </Stack.Item>
      <Stack.Item grow>
        {searching || activeCategory?.contents ? (
          <Section
            title={searching ? 'Search results' : 'Catalog'}
            fill
            scrollable
            buttons={
              activeCategory?.category_info ? (
                <Box italic mt={0.5}>
                  {activeCategory.category_info}
                </Box>
              ) : null
            }
          >
            <Stack vertical>
              <Stack.Item>
                {searching ? (
                  <SearchDisplay
                    loadout_tabs={loadout_tabs}
                    currentSearch={currentSearch}
                  />
                ) : (
                  <LoadoutTabDisplay category={activeCategory} />
                )}
              </Stack.Item>
            </Stack>
          </Section>
        ) : (
          <Section fill>
            <Box>No contents for selected tab.</Box>
          </Section>
        )}
      </Stack.Item>
    </Stack>
  );
}

function typepathToLoadoutItem(
  typepath: typePath,
  all_tabs: LoadoutCategory[],
) {
  // Maybe a bit inefficient, could be replaced with a hashmap?
  for (const tab of all_tabs) {
    for (const item of tab.contents) {
      if (item.path === typepath) {
        return item;
      }
    }
  }
  return null;
}

type LoadoutSelectedItemProps = {
  path: typePath;
  all_tabs: LoadoutCategory[];
  modifyItemDimmer: LoadoutItem | null;
  setModifyItemDimmer: (dimmer: LoadoutItem | null) => void;
};

// @mod ADDITION START - MERIDIAN_UI - shared loadout action buttons
type LoadoutActionButtonProps = {
  icon: string;
  iconColor: string;
  iconSize: number;
  label: string;
  onClick: () => void;
};

const LOADOUT_ACTION_BUTTON_ROLE = { role: 'button' } as const;

export function LoadoutActionButton(props: LoadoutActionButtonProps) {
  return (
    <Button
      {...LOADOUT_ACTION_BUTTON_ROLE}
      aria-label={props.label}
      align="center"
      color="none"
      icon={props.icon}
      iconColor={props.iconColor}
      iconSize={props.iconSize}
      height="32px"
      onClick={props.onClick}
      tooltip={props.label}
      tooltipPosition="bottom"
      verticalAlignContent="middle"
      width="32px"
    />
  );
}
// @mod ADDITION END

function LoadoutSelectedItem(props: LoadoutSelectedItemProps) {
  const { all_tabs, path, modifyItemDimmer, setModifyItemDimmer } = props;
  const { act } = useBackend();

  const item = typepathToLoadoutItem(path, all_tabs);
  if (!item) {
    return null;
  }

  return (
    <Stack align={'center'}>
      <Stack.Item>
        <ItemIcon item={item} scale={1} />
      </Stack.Item>
      <Stack.Item width="55%">{item.name}</Stack.Item>
      {item.buttons.length || item.reskins?.length ? (
        <Stack.Item>
          {/* // @mod REMOVAL START - MERIDIAN_UI
          <Button
            color="none"
            width="32px"
            onClick={() => {
              setModifyItemDimmer(item);
            }}
          >
            <Icon size={1.8} name="cogs" color="grey" />
          </Button>
          // @mod REMOVAL END */}
          {/* @mod ADDITION START - MERIDIAN_UI */}
          <LoadoutActionButton
            icon="cogs"
            iconColor="grey"
            iconSize={1.8}
            label={`Configure ${item.name}`}
            onClick={() => {
              setModifyItemDimmer(item);
            }}
          />
          {/* @mod ADDITION END */}
        </Stack.Item>
      ) : (
        <Stack.Item width="32px" /> // empty space
      )}
      <Stack.Item>
        {/* // @mod REMOVAL START - MERIDIAN_UI
        <Button
          color="none"
          width="32px"
          onClick={() => act('select_item', { path: path, deselect: true })}
        >
          <Icon size={2.4} name="times" color="red" />
        </Button>
        // @mod REMOVAL END */}
        {/* @mod ADDITION START - MERIDIAN_UI */}
        <LoadoutActionButton
          icon="times"
          iconColor="red"
          iconSize={2}
          label={`Remove ${item.name}`}
          onClick={() => act('select_item', { path: path, deselect: true })}
        />
        {/* @mod ADDITION END */}
      </Stack.Item>
    </Stack>
  );
}

type LoadoutSelectedSectionProps = {
  all_tabs: LoadoutCategory[];
  modifyItemDimmer: LoadoutItem | null;
  setModifyItemDimmer: (dimmer: LoadoutItem | null) => void;
};

function LoadoutSelectedSection(props: LoadoutSelectedSectionProps) {
  const { act, data } = useBackend<LoadoutManagerData>();
  const loadout_list = data.character_preferences.misc.loadout_lists.loadout; // @mod WAS - Multiple loadout presets: const { loadout_list } = data.character_preferences.misc;
  const { all_tabs, modifyItemDimmer, setModifyItemDimmer } = props;

  return (
    <Section
      title="Selected Items"
      scrollable
      fill
      buttons={
        <Button.Confirm
          icon="times"
          color="red"
          align="center"
          disabled={!loadout_list || Object.keys(loadout_list).length === 0}
          tooltip="Clears ALL selected items from all categories."
          onClick={() => act('clear_all_items')}
        >
          Clear All
        </Button.Confirm>
      }
    >
      {!loadout_list.length && // @mod WAS: {loadout_list &&
        Object.entries(loadout_list).map(([path, item]) => (
          <Fragment key={path}>
            <LoadoutSelectedItem
              path={path}
              all_tabs={all_tabs}
              modifyItemDimmer={modifyItemDimmer}
              setModifyItemDimmer={setModifyItemDimmer}
            />
            <Divider />
          </Fragment>
        ))}
    </Section>
  );
}

function LoadoutPreviewSection() {
  const { act, data } = useBackend<LoadoutManagerData>();
  const turn = useSetAtom(turnPreview); // @mod ADDITION - Drawn character preview

  return (
    <Section
      fill
      title="Preview"
      buttons={
        <Button.Checkbox
          align="center"
          checked={data.job_clothes}
          onClick={() => act('toggle_job_clothes')}
        >
          Job Clothes
        </Button.Checkbox>
      }
    >
      <Stack vertical fill>
        <Stack.Item grow align="center">
          {/* @mod REMOVAL START - Drawn character preview
          <CharacterPreview height="100%" id={data.character_preview_view} />
          @mod REMOVAL END */}
          {/* @mod ADDITION START */}
          <CharacterPreview
            height="100%"
            width="240px"
            motif="mirror" // Preview frames: the loadout's mirror
            lightKey // Preview lights: the switch is a key on the mirror's glass
          />{' '}
          {/* @mod ADDITION END */}
        </Stack.Item>
        <Stack.Divider />
        <Stack.Item align="center">
          <Stack>
            {/* @mod ADDITION START - Better loadout pref */}
            <Stack.Item>
              <Dropdown
                selected={data.preview_selection}
                options={data.preview_options}
                onSelected={(value) =>
                  act('update_preview', {
                    updated_preview: value,
                  })
                }
              />
            </Stack.Item>
            {/* @mod ADDITION END */}
            <Stack.Item>
              <Button
                icon="chevron-left"
                /* // @mod REMOVAL START - The page turns the drawn preview.
                onClick={() =>
                  act('rotate_dummy', {
                    dir: 'left',
                  })
                }
                */ // @mod REMOVAL END
                onClick={() => turn(false)} // @mod ADDITION - The page turns the drawn preview.
              />
            </Stack.Item>
            <Stack.Item>
              <Button
                icon="chevron-right"
                /* // @mod REMOVAL START - The page turns the drawn preview.
                onClick={() =>
                  act('rotate_dummy', {
                    dir: 'right',
                  })
                }
                */ // @mod REMOVAL END
                onClick={() => turn(true)} // @mod ADDITION - The page turns the drawn preview.
              />
            </Stack.Item>
          </Stack>
        </Stack.Item>
      </Stack>
    </Section>
  );
}
