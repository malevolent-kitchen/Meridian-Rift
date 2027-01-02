// THIS IS AN APHELION UI FILE
import { memo, useEffect } from 'react';
import { useBackend } from 'tgui/backend';
import { sendAct } from 'tgui/events/act';

import { LoadingScreen } from '../../../common/LoadingScreen';
import { createSetPreference, type PreferencesMenuData } from '../../types';
import { useServerPrefs } from '../../useServerPrefs';
import { SpeciesBrowser } from './SpeciesBrowser';

// Only redraw the browser for its own inputs, including the character on stage.
const Browser = memo(SpeciesBrowser);
const choose = createSetPreference(sendAct, 'species');
const loadBodySprites = () => sendAct('species_page_sprites', { body: true });

type SpeciesPageProps = {
  closeSpecies: () => void;
};

/** Backend wiring only; everything visual lives in SpeciesBrowser. */
export function SpeciesPage(props: SpeciesPageProps) {
  const { act, data } = useBackend<PreferencesMenuData>();
  const serverData = useServerPrefs();
  const currentSpecies = data.character_preferences.misc.species;
  // The character preview every tab shows, until the character is drawn again as a newly chosen species.
  const selfPreview =
    data.character_preview?.species === currentSpecies
      ? data.character_preview
      : undefined;

  // The sprites come when the page opens, not with every preferences window.
  useEffect(() => {
    act('species_page_sprites');
  }, []);

  if (!serverData) {
    return <LoadingScreen />;
  }

  return (
    <Browser
      species={serverData.species}
      families={serverData.species_families}
      currentSpecies={currentSpecies}
      selfPreview={selfPreview}
      selfPending={!!data.character_preview_pending}
      novaStarLocked={!!data.nova_star_restrictions && !data.is_nova_star}
      onBack={props.closeSpecies}
      onChoose={choose}
      onLoadBodySprites={loadBodySprites}
    />
  );
}
