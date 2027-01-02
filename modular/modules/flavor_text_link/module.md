# Flavor text link

If the config has `MIN_FLAVOR_TEXT` on, a player with too little flavor text cannot join. When they click READY or JOIN
GAME, a chat message tells them how much they need and how much they have. A link in the message opens character setup
at the flavor text.

- `needs_flavor_text()` checks the length. Everything that refuses a player for their flavor text uses it, so the limit
  is the same everywhere.
- `flavor_text_stops()` sends the message. For JOIN GAME, and for a player whose wait in the queue is over, the job list
  still opens, with every job greyed out.
- The link sets `setting_to_show`, which the page gets as `show_setting`. The page goes to that setting and answers with
  `setting_shown`. The server then clears it, so one click moves the player only once.

This module also needs these edits in other files:

- `on_message()` in `code/modules/lobby_menu/lobby_menu.dm`
- `ui_interact()`, `fallback_ui()` and `ui_act()` in `code/modules/mob/dead/new_player/latejoin_menu.dm`
- `check_job_eligibility()` in `code/controllers/subsystem/job.dm`

The page's side is in `CharacterPreferences/index.tsx` and `CharacterPreferences/CharacterPage.tsx`, in
`tgui/packages/tgui/interfaces/PreferencesMenu`. The unit test is `code/modules/unit_tests/~nova/flavor_text_link.dm`.
