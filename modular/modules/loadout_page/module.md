## Loadout page

Module ID: LOADOUT_PAGE

### Description:

The server side of Character Preferences > Loadout. The page asks for two things, once each:

- `loadout_catalogue.json` has every item. Values that many items share are stored once, and the items refer to them by
  number. If you change the format, raise `version` in `code/catalogue.dm`, so that the page does not use an old file.
- The `loadout_worn` spritesheet shows the clothes as they look on a body, for the page's "Worn" view. An item is only
  in it if its category has a `worn_slot` and its worn sprite exists. Those items have the `worn` flag in the catalogue.

#### Stacks

Versions of the same thing, such as "Beanie (Black)" and "Beanie (Red)", can share one tile, called a stack. A click on
the stack opens a tray under its row with all of them. Escape, or a click anywhere else, closes the tray. The stack
shows what is picked from it.

To put items in a stack, pick the one that the tile will show. Then set `stack` to its item path on all of them, that
one too:

```dm
/datum/loadout_item/head/black_beanie
	name = "Beanie (Black)"
	item_path = /obj/item/clothing/head/beanie/black
	stack = /obj/item/clothing/head/beanie
```

- All items of a stack must be in the same category and `group`, and no two can have the same name. The
  `loadout_stacks` unit test checks this.
- Subtypes get the `stack` of their parent. Set `stack = null` on a subtype that does not belong in it.
- The title of the stack is the start that all the names share, up to a ` (`, ` - ` or `: `. The tray shows the rest of
  each name. If the names do not start the same, the title is the name of the item that the tile shows.
- If a player can only see one item of a stack, it is a normal tile.

Search shows every matching item that the player can access on its own tile, without stacks. Opening a selected item
opens the stack it is in.

#### Trying on items

The character tries on the item under the pointer, over what is already picked. This works as it does for styles (see
`modular/modules/style_lists`), with a few differences in `code/trying_on.dm`:

- Only an item with a worn sprite can be tried on. It takes the place of another item of its category.
- Only the clothes of the spare body change. If the character has a quirk that changes how they look, the whole body is
  dressed again, because some of those quirks put things on after the clothes.
- After the player picks an item, everything they tried on before is drawn again.

#### Undo, copy and paste

- Undo takes back the last change to the current loadout. Each press takes back one more change, up to 30. If the player
  goes to another loadout or character, or renames the loadout, Undo forgets these changes.
- Copy and Paste add an item to another loadout or character. The item keeps its name, description, colors and other
  details.

Code that changes the current loadout must get the list with `get_current_loadout()` and save the list with
`save_current_loadout()`. Undo only knows about changes that are saved this way.

If a player picks an item, the category can remove other items to make room. The loadout is saved after that, so one
Undo brings back the other items too.

### TG Proc/File Changes:

- `code/modules/loadout/loadout_menu.dm`: `/datum/preference_middleware/loadout/get_constant_data()` is commented out

### Modular Overrides:

- `/datum/preference_middleware/loadout/select_item()`: saves the loadout once, and can add a copied item
- `/datum/preference_middleware/loadout/get_ui_data()`: adds `loadout_can_undo` and `loadout_copied`
- `/datum/loadout_item/var/stack`: new
- `/datum/loadout_item/to_ui_data()`: adds `stack` and `worn`, and leaves out `information` and `reskins` if an item
  has none

### Defines:

- N/A

### Included files that are not contained in this module:

- `modular/overrides/code/modules/loadout/loadout_menu.dm`: undo, copy and paste
- `tgui/packages/tgui/interfaces/PreferencesMenu/CharacterPreferences/LoadoutRoom/` (the page)
- `tgui/packages/tgui/styles/meridianos/_loadout-room.scss`
- `code/modules/unit_tests/~nova/loadout_sanity.dm`: `loadout_stacks` and `loadout_undo_and_copy`
- `code/modules/unit_tests/~nova/style_lists.dm`: `style_lists_loadout`
