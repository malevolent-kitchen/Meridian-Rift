// THIS IS AN APHELION UI FILE
import {
  type CharacterPreferencesData,
  type CharacterRandomization,
  RandomSetting,
  type ServerData,
} from './types';
import { usePreferencesData } from './usePreferencesData';
import { useRandomToggleState } from './useRandomToggleState';

/** Whether settings show their randomization: with a random body, or once the player has asked to randomize. */
export function useRandomizing() {
  const { character_preferences } = usePreferencesData();
  const [asked] = useRandomToggleState();
  const { random_body } = character_preferences.non_contextual;
  return asked || random_body !== RandomSetting.Disabled;
}

/** A missing key is disabled in a full save, or the shared default in an override list. */
export function randomSettingFor(
  key: string,
  prefs: CharacterRandomization,
  server: Pick<ServerData, 'random'> | undefined,
): RandomSetting | undefined {
  const initial = server?.random.defaults[key];
  if (initial === undefined) {
    return undefined;
  }

  if (prefs.randomization !== undefined) {
    const saved = prefs.randomization;
    return Array.isArray(saved)
      ? RandomSetting.Disabled
      : saved[key] || RandomSetting.Disabled;
  }

  const overrides = prefs.randomization_overrides;
  return Array.isArray(overrides) ? initial : (overrides[key] ?? initial);
}

/** Whether a roll would change anything. The name has a setting of its own, and the defaults have some that are random. */
export function isAnythingRandom({
  non_contextual,
  randomization: saved,
}: CharacterPreferencesData) {
  return (
    !saved ||
    Object.values(saved).includes(RandomSetting.Enabled) ||
    non_contextual.random_name === RandomSetting.Enabled
  );
}
