## Style lists

Module ID: STYLE_LISTS

### Description:

The server side of the style lists in character setup, such as ears, tails, hair and underwear. It makes a picture of
every style, and draws the character in the style under the pointer.

#### Pictures

`/datum/asset/spritesheet_batched/part_styles` has the picture of each style, and a body to show it on. Parts that only
players with ERP on can see have a sheet of their own, `part_styles/erp`, without a body. Init draws neither sheet.
`SSasset_loading` makes them in the background. If a player asks for a sheet first, that request makes it.

The page loads the sheets after the character appears. When a player opens a list, the pictures are ready.

If a style takes its colors from the character, its picture is drawn in red, green and blue, and the page swaps those
for the character's colors.

#### Trying on a style

A spare body tries on the style. It is dressed as the character, with only that one preference swapped
(`/datum/preferences/var/tried_on`). The character, its save and its drawing on the page stay as they are.

- If possible, the spare body stays dressed and only its style changes (`/datum/preference/proc/restyle()`). This takes
  about a tenth of the time. It must look the same as a body that is dressed again, which `style_lists_restyle` tests.
- While a list is open, the character takes off only the clothes that cover its styles, such as shoes for socks.

Saddlebags are only listed for a taur that can wear them. The backpack preference sends the names of those taurs with
its choices (`taurs`).

#### Adding a list

Set these on the preference. `code/views.dm` has the ones for the current lists.

- `style_sheet`: the sheet with its pictures. Without one, the list only shows names. If the styles are not in
  `SSaccessories.sprite_accessories` under the preference's `relevant_mutant_bodypart`, override `get_style()` too, as
  hair does.
- `style_view`: the way the body faces and the area that the pictures show. You only need it if the whole body from the
  front does not show the part well.
- `style_area`: for styles worn under clothes, the part of the body they are on. Clothes that cover it come off.
- `style_outfit`: the outfit that the character wears while the list is open, if the list needs one.
- `restyles`: set it to `TRUE` if `apply_to_human()` is enough to change the style of a dressed body.
- `can_try_on`: set it to `TRUE` for a preference that is not `choiced`, and write its `styles_to_try()` and `try_on()`.
  For an example, see the loadout (`modular/modules/loadout_page`).

### TG Proc/File Changes:

- `code/modules/client/preferences/_preference.dm`: `/datum/preferences/proc/read_preference()` returns the style being
  tried on
- `code/modules/client/preferences.dm` and `code/modules/mob/dead/new_player/preferences_setup.dm`: the preview wears
  `preview_outfit()`, and takes off what covers the open list's styles
- `code/modules/client/preferences/species_features/basic.dm`: `hairstyle` and `facial_hairstyle` no longer make icons,
  because `part_styles` has their pictures

### Modular Overrides:

- `/datum/preference/choiced/compile_constant_data()`: adds `pictures`, with the name of the list's sheet and the size
  of its pictures

### Defines:

- N/A

### Included files that are not contained in this module:

- `modular/modules/character_preview/code/rebuilds.dm`: the queue of styles to try on
- `modular/modules/loadout_page/code/trying_on.dm`: trying on loadout items
- `modular/modules/preferences/code/middleware/page_sheets.dm`: sends the window a sheet when a page asks for it
- `tgui/packages/tgui/interfaces/PreferencesMenu/CharacterPreferences/CharacterPreview/tryOn.ts`
- `tgui/packages/tgui/interfaces/PreferencesMenu/CharacterPreferences/Visuals/StyleDrawer.tsx` and `StylePictures.tsx`
- `code/modules/unit_tests/~nova/style_lists.dm`
