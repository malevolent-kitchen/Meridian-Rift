// THIS IS AN APHELION UI FILE
import { type Dispatch, type SetStateAction, useEffect, useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Icon } from 'tgui-core/components';
import { classes } from 'tgui-core/react';

import type { PreferencesMenuData } from '../types';
import { HelpTip } from './Helped';
import { SettingsPage } from './SettingsPages';
import type { PageName } from './SettingsPages/rows';
import { pageOf } from './SettingsPages/settings';
import { SECTIONS, type SectionName } from './sections';
import { Visuals } from './Visuals';
import { LayerTabs } from './Visuals/LayerTabs';
import { Room } from './Visuals/Room';

const PROFILE_PAGES = ['identity', 'writing', 'voice', 'round'] as const;

type Props = {
  section: SectionName;
  setSection: (section: SectionName) => void;
  opened: string | null;
  setOpened: Dispatch<SetStateAction<string | null>>;
};

export function CharacterPage(props: Props) {
  const { setSection, opened, setOpened } = props;
  const { act, data } = useBackend<PreferencesMenuData>();
  const { misc, game_preferences } = data.character_preferences;
  const [profilePage, setProfilePage] = useState<PageName>('identity');
  // A new object each time, so finding the same setting again scrolls back to it.
  const [found, setFound] = useState<{ id: string }>();
  // Off, it still has the switch that turns it on. Without that the server doesn't want it.
  const hasHeart = 'master_erp_pref' in game_preferences;
  const section =
    props.section === 'ERP' && !hasHeart ? 'Visuals' : props.section;

  function open(name: SectionName) {
    setOpened(null);
    setFound(undefined);
    setSection(name);
  }

  function goTo(id: string, page: PageName) {
    if (page === 'silicon') {
      open('Silicon');
    } else if (page === 'heart') {
      open('ERP');
    } else {
      open('Profile');
      setProfilePage(page);
    }
    setFound({ id });
  }

  // The server clears it once told, so the player isn't brought back here.
  const { show_setting } = data;
  useEffect(() => {
    const page = show_setting && pageOf(show_setting);
    if (page) {
      goTo(show_setting, page);
      act('setting_shown');
    }
  }, [show_setting]);

  return (
    // It never resizes, so the window doesn't measure itself again for what happens in here.
    <div
      className="Visuals AugmentsRoom AugmentsRoom--augments AugStage"
      data-window-fit="fixed"
      data-preview-background={misc.background_state}
    >
      <header className="AugmentsRoom__header">
        <nav className="AugmentsRoom__modes" aria-label="Character sections">
          {SECTIONS.map(
            ([name, icon]) =>
              (name !== 'ERP' || hasHeart) && (
                <button
                  type="button"
                  key={name}
                  className={classes([
                    'AugmentsRoom__mode',
                    'AugmentsRoom__mode--augments',
                    name === section && 'AugmentsRoom__mode--on',
                  ])}
                  aria-label={name}
                  aria-pressed={name === section}
                  onClick={() => open(name)}
                >
                  <Icon name={icon} />
                  {name !== 'ERP' && name.toUpperCase()}
                </button>
              ),
          )}
        </nav>
      </header>
      {section === 'Profile' && (
        <LayerTabs<PageName>
          label="Profile pages"
          layers={PROFILE_PAGES}
          layer={profilePage}
          onPick={(name) => {
            setFound(undefined);
            setProfilePage(name);
          }}
        />
      )}
      {section === 'Visuals' ? (
        <>
          <Room />
          <Visuals
            key={`${data.active_slot}-${misc.species}`}
            opened={opened}
            setOpened={setOpened}
            goTo={goTo}
          />
        </>
      ) : (
        <SettingsPage
          page={
            section === 'Profile'
              ? profilePage
              : section === 'Silicon'
                ? 'silicon'
                : 'heart'
          }
          found={found}
        />
      )}
      <HelpTip />
    </div>
  );
}
