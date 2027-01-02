# NSFW notice

The first time a player clicks READY, JOIN GAME or OBSERVE, the lobby shows a notice in place of its menu. The notice
warns that the server has NSFW content, and has checkboxes for what the player wants to turn on.

The player cannot join until they press I ACKNOWLEDGE, which they only have to do once. LEAVE goes back to the menu, and
the next click opens the notice again. If the config has ERP disabled, there is no notice, and joining does not count as
acknowledging it.

## Checkboxes

There is one for "Enable ERP" and one for every `/datum/preference/toggle/character_overlay`. They start as the player's
current settings. For a new player, all of them are checked.

- "Enable ERP" is the player's ERP switch (`master_erp_pref`). If it is unchecked, I ACKNOWLEDGE only turns that switch
  off, which hides every part. The other checkboxes are greyed out and look unchecked, but their settings stay saved.
- The bulges checkbox is greyed out in the same way while penises are unchecked.
- ERP interactions (`erp_pref`) are a separate setting. The notice does not change it.

## How it works

`code/nsfw_notice.dm` blocks the click and sends it to the page together with the checkboxes. I ACKNOWLEDGE sends the
same click again with the player's choices. The server saves the choices, then handles the click as usual.

The acknowledgement is saved as `NSFW_NOTICE_KEY` in the root of the player's savefile. Importing preferences does not
change it.

This module also needs these edits in other files:

- `on_message()` in `code/modules/lobby_menu/lobby_menu.dm`
- `prefs_import_player_root()` in `modular/modules/preferences_import/code/_sanitise.dm`

The page is `tgui/packages/tgui-lobby/components/NsfwNotice.tsx`. The unit tests are in
`code/modules/unit_tests/~nova/nsfw_notice.dm`.
