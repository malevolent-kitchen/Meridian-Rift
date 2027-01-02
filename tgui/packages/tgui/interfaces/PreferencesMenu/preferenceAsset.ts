// THIS IS AN APHELION UI FILE
import { mapValues, pick } from 'es-toolkit';
import { fetchRetry } from 'tgui-core/http';

import { markingIcons } from '../common/CustomSpriteEditor/regions';
import type { ServerData } from './types';

/**
 * A reused TGUI window can reopen the same catalogue many times. Keep only the
 * last build, and only when its URL contains BYOND's content hash. Plain file
 * names can change in place. The caller must treat the JSON as read-only.
 */
export function preferenceAsset<T>(decode?: (file: T) => T) {
  let last: { url: string; result: Promise<T> } | undefined;

  return (url: string): Promise<T> => {
    if (last?.url === url) {
      return last.result;
    }
    const forget = () => {
      if (last?.result === result) {
        last = undefined;
      }
    };
    const result: Promise<T> = fetchRetry(url).then((response) => {
      if (!response.ok) {
        forget();
      }
      const json = response.json();
      return decode ? json.then(decode) : json;
    });
    if (/(?:^|\/)asset\.[a-f\d]{32}\.json$/i.test(url)) {
      last = { url, result };
      result.catch(forget);
    }
    return result;
  };
}

type Markings = NonNullable<ServerData['limbs_and_markings']>;

/** Expand shared names once, before the window caches the read-only asset. */
export function unpackPreferences(file: ServerData) {
  const names = file.species_feature_names as string[] | undefined;
  if (names) {
    for (const species of Object.values(file.species)) {
      const indices: (number | string)[] = species.enabled_features;
      species.enabled_features = indices.map((id) =>
        typeof id === 'number' ? names[id] : id,
      );
    }
    delete file.species_feature_names;
  }

  const markings:
    | (Markings & { marking_icon_ids?: Record<string, number> })
    | undefined = file.limbs_and_markings;
  const ids = markings?.marking_icon_ids;
  if (markings && ids) {
    markings.marking_icons = mapValues(
      markings.marking_choices,
      (choices, zone) => markingIcons(zone, pick(ids, choices)),
    );
    delete markings.marking_icon_ids;
  }
  return file;
}
