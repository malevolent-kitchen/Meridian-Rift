import { useSetAtom } from 'jotai'; // @mod ADDITION - Drawn character preview
import { Suspense, useEffect, useState } from 'react';
import { exhaustiveCheck } from 'tgui-core/exhaustive';
import { preferenceAsset, unpackPreferences } from './preferenceAsset'; // @mod WAS: import { fetchRetry } from 'tgui-core/http';

import { resolveAsset } from '../../assets';
import { useBackend } from '../../backend';
import { Window } from '../../layouts';
import { logger } from '../../logging';
import { LoadingScreen } from '../common/LoadingScreen';
import { CharacterPreferenceWindow } from './CharacterPreferences';
import { previewLightsOffAtom } from './CharacterPreferences/CharacterPreview/lights'; // @mod ADDITION - Preview lights
import { useRoomTheme } from './CharacterPreferences/MarkingsRoom/Room'; // @mod ADDITION - MERIDIAN_UI
import { previewTurnAtom } from './CharacterPreferences/CharacterPreview/turn'; // @mod ADDITION - Drawn character preview
import { GamePreferenceWindow } from './GamePreferences';
import {
  GamePreferencesSelectedPage,
  type PreferencesMenuData,
  PrefsWindow,
  type ServerData,
} from './types';
import { RandomToggleState } from './useRandomToggleState';
import { ServerPrefs } from './useServerPrefs';
// @mod ADDITION START - Species page: two whole rows of its roster, in every theme, under the chamber.
// Window dimensions per state
const WINDOW_WIDTH_DEFAULT = 920;
const WINDOW_HEIGHT_DEFAULT = 820;
const WINDOW_HEIGHT_CHARACTER = 980; // The character's pages are all as tall as the tallest, so it never resizes.
// @mod ADDITION END

export function PreferencesMenu(props) {
  // @mod ADDITION START
  const { data } = useBackend<PreferencesMenuData>();
  // Drawn character preview: tgui keeps a closed window's page for the next, so the
  // character is turned back to face south as the window opens, as the game's preview was.
  const setPreviewTurn = useSetAtom(previewTurnAtom);
  useEffect(() => setPreviewTurn(0), []);
  // Its lights come back on too, as the server's do when the window closes.
  const setPreviewLightsOff = useSetAtom(previewLightsOffAtom);
  useEffect(() => setPreviewLightsOff(false), []);

  // The character's rooms keep their size whatever the theme frames the window with: a thicker frame takes a larger window.
  const isCharacter = data.window === PrefsWindow.Character;
  const roomTheme = useRoomTheme();
  const [frameWidth, frameHeight] = (isCharacter && roomTheme?.frame) || [0, 0];
  const width = WINDOW_WIDTH_DEFAULT + frameWidth;
  const height =
    (isCharacter ? WINDOW_HEIGHT_CHARACTER : WINDOW_HEIGHT_DEFAULT) +
    frameHeight;
  // @mod ADDITION END
  return (
    // @mod WAS: <Window width={920} height={770}>
    <Window width={width} height={height}>
      <Window.Content>
        <Suspense fallback={<LoadingScreen />}>
          <PrefsWindowInner />
        </Suspense>
      </Window.Content>
    </Window>
  );
}

// @mod ADDITION START
const loadPreferences = preferenceAsset<ServerData>(unpackPreferences);

// @mod ADDITION END
/** We're abstracting this by one level to use Suspense */
function PrefsWindowInner(props) {
  const { data } = useBackend<PreferencesMenuData>();
  const { window } = data;

  const [serverData, setServerData] = useState<ServerData>();
  const randomization = useState(false);

  useEffect(() => {
    /* // @mod REMOVAL START
    fetchRetry(resolveAsset('preferences.json'))
      .then((response) => response.json())
    */ // @mod REMOVAL END
    // @mod ADDITION START
    loadPreferences(resolveAsset('preferences.json'))
    // @mod ADDITION END
      .then((data) => {
        setServerData(data);
      })
      .catch((error) => {
        logger.log('Failed to fetch preferences.json', error);
      });
  }, []);

  let content;
  let title;
  switch (window) {
    case PrefsWindow.Character:
      content = <CharacterPreferenceWindow />;
      title = 'Character Preferences';
      break;
    case PrefsWindow.Game:
      content = <GamePreferenceWindow />;
      title = 'Game Preferences';
      break;
    case PrefsWindow.Keybindings:
      content = (
        <GamePreferenceWindow
          startingPage={GamePreferencesSelectedPage.Keybindings}
        />
      );
      title = 'Keybindings';
      break;
    default:
      exhaustiveCheck(window);
  }

  return (
    <ServerPrefs.Provider value={serverData}>
      <RandomToggleState.Provider value={randomization}>
        {content}
      </RandomToggleState.Provider>
    </ServerPrefs.Provider>
  );
}
