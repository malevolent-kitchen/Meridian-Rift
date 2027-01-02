/* // @mod REMOVAL START
import { useState } from 'react';
*/ // @mod REMOVAL END
// @mod ADDITION START
import { useMemo, useState } from 'react';
import { useBackend } from 'tgui/backend';
// @mod ADDITION END
import { Stack } from 'tgui-core/components';
import { exhaustiveCheck } from 'tgui-core/exhaustive';

import { PageButton } from '../components/PageButton';
/* // @mod REMOVAL START
import { GamePreferencesSelectedPage } from '../types';
*/ // @mod REMOVAL END
// @mod ADDITION START
import { GamePreferencesSelectedPage, type PreferencesMenuData } from '../types';
// @mod ADDITION END
import { GamePreferencesPage } from './GamePreferencesPage';
import { KeybindingsPage } from './KeybindingsPage';

type Props = {
  startingPage?: GamePreferencesSelectedPage;
};

export function GamePreferenceWindow(props: Props) {
  const [currentPage, setCurrentPage] = useState(
    props.startingPage ?? GamePreferencesSelectedPage.Settings,
  );

  // @mod ADDITION START
  // useBackend reads a snapshot. Refresh each page when its inputs change,
  // including the slot used by predicted values and access to ghost options.
  const { data } = useBackend<PreferencesMenuData>();
  const bindings = useMemo(() => <KeybindingsPage />, [data.keybindings]);
  const settings = useMemo(
    () => <GamePreferencesPage />,
    [data.character_preferences, data.active_slot, data.content_unlocked],
  );

  // @mod ADDITION END
  let pageContents;

  switch (currentPage) {
    case GamePreferencesSelectedPage.Keybindings:
      pageContents = bindings; // @mod WAS: pageContents = <KeybindingsPage />;
      break;
    case GamePreferencesSelectedPage.Settings:
      pageContents = settings; // @mod WAS: pageContents = <GamePreferencesPage />;
      break;
    default:
      exhaustiveCheck(currentPage);
  }

  return (
    <Stack vertical fill>
      <Stack.Item>
        <Stack fill>
          <Stack.Item grow>
            <PageButton
              currentPage={currentPage}
              page={GamePreferencesSelectedPage.Settings}
              setPage={setCurrentPage}
            >
              Settings
            </PageButton>
          </Stack.Item>

          <Stack.Item grow>
            <PageButton
              currentPage={currentPage}
              page={GamePreferencesSelectedPage.Keybindings}
              setPage={setCurrentPage}
            >
              Keybindings
            </PageButton>
          </Stack.Item>
        </Stack>
      </Stack.Item>

      <Stack.Divider />

      <Stack.Item grow shrink basis="1px">
        {pageContents}
      </Stack.Item>
    </Stack>
  );
}
