import { binaryInsertWith } from 'common/collections';
import { sortBy } from 'es-toolkit';
import { memo, type ReactNode, useState } from 'react'; // @mod WAS: import { type ReactNode, useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Box, Flex, Tooltip } from 'tgui-core/components';

import { features } from '../preferences/features';
import { FeatureValueInput } from '../preferences/features/base';
import type { PreferencesMenuData } from '../types';
import { TabbedMenu } from './TabbedMenu';

type PreferenceChild = {
  name: string;
  children: ReactNode;
};

function binaryInsertPreference(
  collection: PreferenceChild[],
  value: PreferenceChild,
) {
  return binaryInsertWith(collection, value, (child) => child.name);
}

function sortByName(array: [string, PreferenceChild[]][]) {
  return sortBy(array, [([name]) => name]);
}

/* // @mod REMOVAL START
export function GamePreferencesPage(props) {
  const { data } = useBackend<PreferencesMenuData>();
*/ // @mod REMOVAL END
// @mod ADDITION START
// The input resets its predicted value on slot changes. Ghost controls
// also read content access. Both come from the backend snapshot.
type GameRowProps = Pick<
  PreferencesMenuData,
  'active_slot' | 'content_unlocked'
> & {
  featureId: string;
  value: unknown;
};
// @mod ADDITION END

/* // @mod REMOVAL START
  const gamePreferences: Record<string, PreferenceChild[]> = {};

  for (const [featureId, value] of Object.entries(
    data.character_preferences.game_preferences,
  )) {
*/ // @mod REMOVAL END
// @mod ADDITION START
const GameRow = memo(
  // Reuse the controls while this row and its backend inputs stay the same.
  function GameRow({ featureId, value }: GameRowProps) {
// @mod ADDITION END
    const feature = features[featureId];

    let nameInner: ReactNode = feature?.name || featureId;

    if (feature?.description) {
      nameInner = (
        <Box
          as="span"
          style={{
            borderBottom: '2px dotted rgba(255, 255, 255, 0.8)',
          }}
        >
          {nameInner}
        </Box>
      );
    }

    let name: ReactNode = (
      <Flex.Item grow={1} pr={2} basis={0} ml={2}>
        {nameInner}
      </Flex.Item>
    );

    if (feature?.description) {
      name = (
        <Tooltip content={feature.description} position="bottom-start">
          {name}
        </Tooltip>
      );
    }

    /* // @mod REMOVAL START
    const child = (
      <Flex align="center" key={featureId} pb={2}>
    */ // @mod REMOVAL END
    // @mod ADDITION START
    return (
      <Flex align="center" pb={2}>
    {/* @mod ADDITION END */}
        {name}

        <Flex.Item grow={1} basis={0}>
          {feature ? (
            <FeatureValueInput
              feature={feature}
              featureId={featureId}
              value={value}
            />
          ) : (
            <Box as="b" color="red">
              ...is not filled out properly!!!
            </Box>
          )}
        </Flex.Item>
      </Flex>
    );

  // @mod ADDITION START
  },
);

export function GamePreferencesPage(props) {
  const { data } = useBackend<PreferencesMenuData>();

  const gamePreferences: Record<string, PreferenceChild[]> = {};

  for (const [featureId, value] of Object.entries(
    data.character_preferences.game_preferences,
  )) {
    const feature = features[featureId];
  // @mod ADDITION END
    const entry = {
      name: feature?.name || featureId,
      /* // @mod REMOVAL START
      children: child,
      */ // @mod REMOVAL END
      // @mod ADDITION START
      children: (
        <GameRow
          key={featureId}
          featureId={featureId}
          value={value}
          active_slot={data.active_slot}
          content_unlocked={data.content_unlocked}
        />
      ),
      // @mod ADDITION END
    };

    const category = feature?.category || 'ERROR';

    gamePreferences[category] = binaryInsertPreference(
      gamePreferences[category] || [],
      entry,
    );
  }

  // @mod ADDITION START
  return <SettingsList categories={sortByName(Object.entries(gamePreferences))} />;
}

// Searching changes which rows are visible, without rebuilding or sorting them.
function SettingsList({ categories: rows }: { categories: [string, PreferenceChild[]][] }) {
  // @mod ADDITION END
  const [searchText, setSearchText] = useState('');
  /* // @mod REMOVAL START

  const gamePreferenceEntries: [string, ReactNode[]][] = sortByName(
    Object.entries(gamePreferences),
  ).map(([category, preferences]) => {
  */ // @mod REMOVAL END
  // @mod ADDITION START
  type Menu = [string, ReactNode[]][];
  const gamePreferenceEntries: Menu = rows.map(([category, preferences]) => {
  // @mod ADDITION END
    return [
      category,
      preferences
        .filter((entry) => {
          return (
            !searchText ||
            searchText.length < 2 ||
            entry.name.toLowerCase().includes(searchText.toLowerCase())
          );
        })
        .map((entry) => entry.children),
    ];
  });

  return (
    <TabbedMenu
      categoryEntries={gamePreferenceEntries}
      contentProps={{
        fontSize: 1.5,
      }}
      searchText={searchText}
      setSearchText={setSearchText}
    />
  );
}
