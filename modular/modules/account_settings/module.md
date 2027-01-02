# Account settings in character setup

The ERP settings, what a player sees on characters, and the directory switch belong to the account, not to one
character. Players change them in the game options, under ERP, or on the ERP page of character setup, the one with the
heart (`PreferencesMenu/CharacterPreferences/SettingsPages`).

## The ERP switch

The ERP switch (`master_erp_pref`) turns ERP off for one player. Their other choices stay saved, but while it is off:

- Every ERP setting reads as off.
- Their character has no genitals, and they see none on other characters (`modular/modules/character_visibility`).
- They get no ERP quirks (`add_quirk()` asks `can_get_erp_quirks()`) and no ERP loadout items
  (`/datum/preferences/proc/get_loadout_datums()`). Character setup does not list them.

If a player turns ERP off during a round, their body keeps its quirks, items and genitals until they spawn again.

## Files

- `code/pages.dm` shows these settings on the character page too. They are sent there as the group `game_preferences`.
- `code/erp_switch.dm` reads every ERP setting again when the ERP switch changes. Without this, old values stay cached
  until the player reconnects. If a config reload turns ERP on or off, `drop_erp_values()` clears the old values for
  every player.
- `ai_core_display.dm`, `ai_emote_display.dm` and `ai_hologram_display.dm` in `code/modules/client/preferences/` are
  edited so that the page always gets these settings, whatever jobs the player picked.
- The unit test is `code/modules/unit_tests/~nova/account_settings.dm`.
