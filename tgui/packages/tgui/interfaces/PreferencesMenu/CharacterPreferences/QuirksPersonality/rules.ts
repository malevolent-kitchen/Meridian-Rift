// THIS IS AN APHELION UI FILE
import type { PreferencesMenuData, Quirk, QuirkInfo } from '../../types';

/** What the taken quirks cost together. Above zero, the character can't afford them. */
export function quirkBalance(data: PreferencesMenuData) {
  return -data.quirks_balance;
}

/** Why the server would refuse the character this quirk, if it would. */
export function reasonToNotAdd(
  quirk: Quirk,
  taken: Quirk[],
  info: QuirkInfo,
  data: PreferencesMenuData,
): string | undefined {
  if (quirk.value > 0) {
    if (
      info.max_positive_quirks !== -1 &&
      taken.filter((other) => other.value > 0).length >=
        info.max_positive_quirks
    ) {
      return "You can't have any more positive quirks!";
    }
    if (info.points_enabled && quirkBalance(data) + quirk.value > 0) {
      return 'You need a negative quirk to balance this out!';
    }
  }
  if (
    data.nova_star_restrictions &&
    quirk.nova_stars_only &&
    !data.is_nova_star
  ) {
    return 'You need to be a Nova star to select this quirk, apply today!';
  }
  for (const blacklist of info.quirk_blacklist) {
    if (!blacklist.includes(quirk.name)) {
      continue;
    }
    const clash = taken.find(
      (other) => other.name !== quirk.name && blacklist.includes(other.name),
    );
    if (clash) {
      return `This is incompatible with ${clash.name}!`;
    }
  }
  if (data.species_disallowed_quirks.includes(quirk.name)) {
    return 'This quirk is incompatible with your selected species.';
  }
}

/** Why the server would refuse to take this quirk away again, if it would. */
export function reasonToNotRemove(
  quirk: Quirk,
  info: QuirkInfo,
  data: PreferencesMenuData,
): string | undefined {
  if (info.points_enabled && quirkBalance(data) - quirk.value > 0) {
    return 'You need to remove a positive quirk first!';
  }
}
