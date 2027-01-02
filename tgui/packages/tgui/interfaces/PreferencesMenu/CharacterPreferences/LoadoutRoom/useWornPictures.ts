// THIS IS AN APHELION UI FILE
import { useEffect } from 'react';
import { useBackend } from 'tgui/backend';

import { useServerPrefs } from '../../useServerPrefs';
import { useSprites } from '../MarkingsRoom/sprites';
import { speciesSpriteClasses } from '../SpeciesRegistry/constants';
import { type Category, type LoadoutData, wornClass } from './catalogue';

/**
 * The class of the character's bare body for the worn view. It's undefined
 * while the view is off or its sheets are still on their way, which are asked
 * for the first time it's turned on.
 */
export function useWornPictures(categories: Category[], on: boolean) {
  const { act, data } = useBackend<LoadoutData>();
  const { species } = data.character_preferences.misc;
  const icon = useServerPrefs()?.species[species]?.icon;
  const bodyClass = icon && speciesSpriteClasses(icon, 'south', true);
  // The first wearable item's class identifies the whole clothes sheet.
  let clothesClass: string | undefined;
  if (on) {
    for (const category of categories) {
      const item = category.contents.find((item) => item.worn);
      if (item) {
        clothesClass = wornClass(item);
        break;
      }
    }
  }
  const [body, clothes] = useSprites(
    on ? [bodyClass, clothesClass] : [],
    'css',
  );

  useEffect(() => {
    if (on && !body) {
      act('species_page_sprites', { body: true });
    }
    if (on && !clothes) {
      act('loadout_worn_sprites');
    }
  }, [on]);

  return body && clothes ? bodyClass : undefined;
}
