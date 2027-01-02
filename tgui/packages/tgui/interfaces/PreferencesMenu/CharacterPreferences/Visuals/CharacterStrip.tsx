// THIS IS AN APHELION UI FILE
import { useSetAtom } from 'jotai';
import { type ReactNode, useState } from 'react';
import { useBackend } from 'tgui/backend';
import { Icon } from 'tgui-core/components';

import { GENDERS } from '../../preferences/gender';
import { createSetPreference, type PreferencesMenuData } from '../../types';
import { useServerPrefs } from '../../useServerPrefs';
import { DeleteCharacterPopup } from '../DeleteCharacterPopup';
import { GenderButton } from '../MainPage';
import { Facing } from '../SettingsPages/Portrait';
import { figureOnStage, spacedAtom } from './spaced';

type StripProps = {
  children: ReactNode;
  onFind: () => void;
  openSpecies: () => void;
};

/** Above the tabs on the Character tab: who is open, their slot and what applies to all of them. */
export function CharacterStrip({ children, onFind, openSpecies }: StripProps) {
  const { act, data } = useBackend<PreferencesMenuData>();
  const {
    character_profiles: profiles,
    active_slot: slot,
    character_preview: drawing,
  } = data;
  const { misc } = data.character_preferences;
  const species = useServerPrefs()?.species[misc.species]?.name ?? misc.species;

  // Profile indices are zero-based but the slot sent to DM starts at one.
  function neighbour(direction: number) {
    for (let offset = 1; offset < profiles.length; offset++) {
      const index =
        (slot - 1 + direction * offset + profiles.length) % profiles.length;
      if (profiles[index]) {
        return index + 1;
      }
    }
  }

  const previous = neighbour(-1);
  const next = neighbour(1);

  return (
    <div className="CharacterStrip AugmentsRoom--augments">
      <div className="CharacterStrip__side">
        <div className="CharacterStrip__face" aria-hidden="true">
          {drawing?.slot === slot &&
          (drawing.species === null || drawing.species === misc.species) ? (
            <Facing drawing={drawing} dir="south" scale={2} top={3} />
          ) : (
            <Icon name="user" />
          )}
        </div>
        <button
          type="button"
          className="CharacterStrip__button CharacterStrip__species"
          onClick={openSpecies}
          title={`Change species (${species})`}
        >
          <span>
            <small>SPECIES</small>
            <strong>{species}</strong>
          </span>
          <Icon name="chevron-right" />
        </button>
        {GENDERS[misc.gender] && (
          <GenderButton
            gender={misc.gender}
            handleSetGender={createSetPreference(act, 'gender')}
          >
            <StripButton icon={GENDERS[misc.gender].icon} title="Gender" />
          </GenderButton>
        )}
        <StripButton
          icon="drumstick-bite"
          title="Edit food preferences"
          onClick={() => act('open_food')}
        />
      </div>
      <div className="CharacterStrip__picker">
        <StripButton
          icon="chevron-left"
          title="Previous character"
          disabled={!previous}
          onClick={() => act('change_slot', { slot: previous })}
        />
        {children}
        <StripButton
          icon="chevron-right"
          title="Next character"
          disabled={!next}
          onClick={() => act('change_slot', { slot: next })}
        />
      </div>
      <div className="CharacterStrip__side">
        <span className="CharacterStrip__count">
          SLOT <b>{String(slot).padStart(2, '0')}</b> OF{' '}
          {String(profiles.length).padStart(2, '0')}
          {!data.content_unlocked && (
            <small>Buy BYOND premium for more slots!</small>
          )}
        </span>
        <StripButton icon="search" title="Find a setting" onClick={onFind} />
        <DeleteSlot key={slot} enabled={!!next && !!profiles[slot - 1]} />
      </div>
    </div>
  );
}

type ButtonProps = {
  icon: string;
  title: string;
  onClick?: () => void;
  disabled?: boolean;
};

function StripButton({ icon, title, onClick, disabled }: ButtonProps) {
  return (
    <button
      type="button"
      className="CharacterStrip__button"
      title={title}
      aria-label={title}
      onClick={onClick}
      disabled={disabled}
    >
      <Icon name={icon} />
    </button>
  );
}

function DeleteSlot({ enabled }: { enabled: boolean }) {
  const [open, setOpen] = useState(false);
  const space = useSetAtom(spacedAtom);
  return (
    <>
      <StripButton
        icon="trash"
        title="Delete character"
        disabled={!enabled}
        onClick={() => setOpen(true)}
      />
      {enabled && open && (
        <DeleteCharacterPopup
          close={() => setOpen(false)}
          onDelete={() => space(figureOnStage())}
        />
      )}
    </>
  );
}
