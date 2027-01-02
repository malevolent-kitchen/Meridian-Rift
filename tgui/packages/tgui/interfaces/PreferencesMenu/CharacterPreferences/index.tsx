import { memo, useCallback, useEffect, useMemo, useState } from 'react'; // @mod WAS - Nova previously imported useState and useMemo: import { useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Dropdown, Stack } from 'tgui-core/components'; // @mod WAS: import { Button, Stack } from 'tgui-core/components';
import { exhaustiveCheck } from 'tgui-core/exhaustive';
import { shallowDiffers } from 'tgui-core/react'; // @mod ADDITION - Character page

import { PageButton } from '../components/PageButton';
import type { PreferencesMenuData } from '../types';
import { AntagsPage } from './AntagsPage';
import { CharacterPage } from './CharacterPage'; // @mod ADDITION - Character page
import { JobsPage } from './JobsPage';
// @mod ADDITION START
import { LanguagesPage } from './LanguagesMenu';
import { LimbsPage } from './LimbsPage';
// @mod ADDITION END
import { LoadoutPage } from './LoadoutRoom'; // @mod WAS: import { LoadoutPage } from './loadout';
// import { MainPage } from './MainPage'; // @mod REMOVAL - Character page
import { BRAND_SPRITES_INTENT } from './MarkingsRoom/augments/brands'; // @mod ADDITION - Recolourable augments
import { QuirkPersonalityPage } from './QuirksPersonality'; // @mod WAS: import { QuirkPersonalityPage } from './QuirksPage';
import type { SectionName } from './sections'; // @mod ADDITION - Character page
import { SpeciesPage } from './SpeciesRegistry'; // @mod WAS: import { SpeciesPage } from './SpeciesPage';
// @mod ADDITION START - Character page
import { CharacterStrip } from './Visuals/CharacterStrip';
import { FIND } from './Visuals/settings';
// @mod ADDITION END

enum Page {
  Antags,
  Main,
  Jobs,
  Species,
  Quirks,
  Loadout,
  // @mod ADDITION START
  Limbs,
  Languages,
  // @mod ADDITION END
}

type ProfileProps = {
  activeSlot: number;
  onClick: (index: number) => void;
  profiles: (string | null)[];
};

function CharacterProfiles(props: ProfileProps) {
  const { activeSlot, onClick, profiles } = props;
  // @mod ADDITION START
  const firstEmptySlot = profiles.findIndex((profile) => !profile); // Index of the first null slot
  type CharacterOption = { value: number; displayText: string };
  const dropdownOptions = useMemo<CharacterOption[]>(() => {
    const emptySlots = profiles.filter((profile) => !profile).length;

    const characterOptions = profiles.reduce<CharacterOption[]>(
      (options, profile, slot) => {
        if (profile) {
          options.push({ value: slot, displayText: profile });
        }
        return options;
      },
      [],
    );

    if (firstEmptySlot !== -1) {
      characterOptions.push({
        value: firstEmptySlot,
        displayText: `New Character (${emptySlots} slots left)`,
      });
    }

    return characterOptions;
  }, [profiles, firstEmptySlot]);
  // @mod ADDITION END

  /* // @mod REMOVAL START - Nova uses a dropdown instead of buttons
  return (
    <Stack justify="center" wrap>
      {profiles.map((profile, slot) => (
        <Stack.Item key={slot} mb={1}>
          <Button
            selected={slot === activeSlot}
            onClick={() => {
              onClick(slot);
            }}
            fluid
          >
            {profile ?? 'New Character'}
          </Button>
        </Stack.Item>
      ))}
    </Stack>
  );
}
  */ // @mod REMOVAL END
  // @mod ADDITION START
  return (
    <Dropdown
      width="100%"
      selected={activeSlot as unknown as string}
      displayText={profiles[activeSlot]}
      options={dropdownOptions}
      searchInput
      styledInput
      onSelected={(slot) => {
        onClick(slot);
      }}
    />
  );
}

// The names come as a new list with every update, whatever it changed.
const ProfilePicker = memo(
  CharacterProfiles,
  (last, next) =>
    last.activeSlot === next.activeSlot &&
    !shallowDiffers(last.profiles, next.profiles),
);
// @mod ADDITION END

export function CharacterPreferenceWindow(props) {
  const { act, data } = useBackend<PreferencesMenuData>();

  // const [currentPage, setCurrentPage] = useState(Page.Main); // @mod REMOVAL
  // @mod ADDITION START
  const [section, setSection] = useState<SectionName>('Visuals');
  const [opened, setOpened] = useState<string | null>(null);
  const [currentPage, setCurrentPageRaw] = useState(Page.Main);
  // The character preview every tab shows: asked for once the window opens, then sent
  // whenever the character changes, unless the window already holds it.
  const heldPreview = data.character_preview?.id;
  useEffect(() => {
    act('character_preview', { have: heldPreview });
  }, []);
  const setCurrentPage = useCallback((page: Page) => {
    setOpened(null);
    setSection('Visuals');
    document.querySelector('[style*="overflow"]')?.scrollTo(0, 0);
    setCurrentPageRaw(page);
  }, []);
  const closeSpecies = useCallback(
    () => setCurrentPage(Page.Main),
    [setCurrentPage],
  );
  // A link in chat goes to a setting, which the Character page then shows.
  useEffect(() => {
    if (data.show_setting && currentPage !== Page.Main) {
      setCurrentPage(Page.Main);
    }
  }, [data.show_setting]);
  // @mod ADDITION END

  let pageContents;

  switch (currentPage) {
    case Page.Antags:
      pageContents = <AntagsPage />;
      break;
    case Page.Jobs:
      pageContents = <JobsPage />;
      break;
    case Page.Main:
      pageContents = (
        /* // @mod REMOVAL START
        <MainPage openSpecies={() => setCurrentPage(Page.Species)} />
        */ // @mod REMOVAL END
        // @mod ADDITION START - Character page
        <CharacterPage
          section={section}
          setSection={setSection}
          opened={opened}
          setOpened={setOpened}
        />
        // @mod ADDITION END
      );

      break;
    case Page.Species:
      pageContents = (
        <SpeciesPage closeSpecies={closeSpecies} /> // @mod WAS: <SpeciesPage closeSpecies={() => setCurrentPage(Page.Main)} />
      );

      break;
    case Page.Quirks:
      pageContents = <QuirkPersonalityPage />;
      break;

    case Page.Loadout:
      pageContents = <LoadoutPage />;
      break;
    // @mod ADDITION START
    case Page.Limbs:
      pageContents = <LimbsPage />;
      break;
    case Page.Languages:
      pageContents = <LanguagesPage />;
      break;
    // @mod ADDITION END

    default:
      exhaustiveCheck(currentPage);
  }

  // @mod ADDITION START - Character page
  function find() {
    const finding = currentPage === Page.Main && opened === FIND;
    setCurrentPage(Page.Main);
    setOpened(finding ? null : FIND);
  }
  // Whatever a click opens has already taken the place of what was open.
  function clickOutside() {
    setOpened((now) => (now === opened ? null : now));
  }
  // @mod ADDITION END
  return (
    <Stack vertical fill onClick={clickOutside}>{/* @mod WAS: <Stack vertical fill> */}
      <Stack.Item>
        {/* @mod REMOVAL START - Character page
        <CharacterProfiles
          activeSlot={data.active_slot - 1}
          onClick={(slot) => {
            act('change_slot', {
              slot: slot + 1,
            });
          }}
          profiles={data.character_profiles}
        />
        @mod REMOVAL END */}
        {/* @mod ADDITION START - Character page */}
        <CharacterStrip
          onFind={find}
          openSpecies={() => setCurrentPage(Page.Species)}
        >
          <ProfilePicker
            activeSlot={data.active_slot - 1}
            onClick={(slot) => {
              act('change_slot', {
                slot: slot + 1,
              });
            }}
            profiles={data.character_profiles}
          />
        </CharacterStrip>
        {/* @mod ADDITION END */}
      </Stack.Item>
      {/* @mod REMOVAL START - Character page
      {!data.content_unlocked && (
        <Stack.Item align="center">
          Buy BYOND premium for more slots!
        </Stack.Item>
      )}
      <Stack.Divider />
      @mod REMOVAL END */}
      <Stack.Item>
        <Stack fill className="VisualsTabs">{/* @mod WAS: <Stack fill> */}
          <Stack.Item grow>
            <PageButton
              currentPage={currentPage}
              page={Page.Main}
              setPage={setCurrentPage}
              otherActivePages={[Page.Species]}
            >
              Character
            </PageButton>
          </Stack.Item>

          <Stack.Item grow>
            <PageButton
              currentPage={currentPage}
              page={Page.Loadout}
              setPage={setCurrentPage}
            >
              Loadout
            </PageButton>
          </Stack.Item>

          <Stack.Item grow>
            <PageButton
              currentPage={currentPage}
              page={Page.Jobs}
              setPage={setCurrentPage}
            >
              {/*
                    Fun fact: This isn't "Jobs" so that it intentionally
                    catches your eyes, because it's really important!
                  */}
              Occupations
            </PageButton>
          </Stack.Item>
          {/* @mod ADDITION START */}
          <Stack.Item grow {...BRAND_SPRITES_INTENT}>
            <PageButton
              currentPage={currentPage}
              page={Page.Limbs}
              setPage={setCurrentPage}
            >
              Augments+
            </PageButton>
          </Stack.Item>

          <Stack.Item grow>
            <PageButton
              currentPage={currentPage}
              page={Page.Languages}
              setPage={setCurrentPage}
            >
              Languages
            </PageButton>
          </Stack.Item>
          {/* @mod ADDITION END */}
          <Stack.Item grow>
            <PageButton
              currentPage={currentPage}
              page={Page.Antags}
              setPage={setCurrentPage}
            >
              Antagonists
            </PageButton>
          </Stack.Item>

          <Stack.Item grow>
            <PageButton
              currentPage={currentPage}
              page={Page.Quirks}
              setPage={setCurrentPage}
            >
              Quirks and Personality
            </PageButton>
          </Stack.Item>
        </Stack>
      </Stack.Item>
      <Stack.Divider />
      <Stack.Item grow position="relative" overflowX="hidden" overflowY="auto">
        {pageContents}
      </Stack.Item>
    </Stack>
  );
}
