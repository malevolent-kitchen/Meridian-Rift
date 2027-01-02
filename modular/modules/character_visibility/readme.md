## Character visibility

Module ID: CHARACTER_VISIBILITY

### Description:

Players can choose which parts they see on characters: penises, testicles, clothing bulges, vaginas, breasts, butts and
anuses. Each has a switch in the game options and on the ERP page of character setup. The lobby's NSFW notice
(`modular/modules/nsfw_notice`) lists them too, before a player's first join. All of them are on for a new player.

If a player turns a switch off, that part's sprites are hidden from that player alone. The character, its examine text
and what other players see do not change. The switches only change what is drawn, and the sprites still reach every
client.

If ERP is off, for the player or in the config, all of these parts are hidden. Climax residue, which has no switch of
its own, is hidden too, and examine text does not mention genitals or arousal.

Bellies (`modular/modules/tums`) are the other way round. A player sees none until they turn them on, and then up to the
largest size they chose.

#### What each switch hides

- A stain on a hidden part is hidden with it. Dirt that the part only partly covers, thins or cuts is drawn as if the
  part was not there. That dirt is baked a second time, once a player needs it
  (`/datum/dirt_drawing/proc/add_stains()`).
- Hiding penises hides clothing bulges too, whatever their own switch says (`hidden_character_parts()`).
- Hiding clothing bulges makes every garment whole again, and hides what only shows because of a bulge. Parts in the
  open only follow their own switch.
- While ERP is off, climax residue is hidden on skin, parts and clothing. Other dirt stays.

#### Censor bars

If a player hides a part that is in the open, they see a small bar there, so they can still tell that the person is
undressed (`censor_bars()`). The chest, groin and rear each have a bar of their own. Pecs, clothing bulges and covered
parts have none. A bar moves and turns with the body, what covers the part covers the bar, and a click on it is a click
on the person.

The character's player picks the style of the bars on the ERP page (`/datum/preference/choiced/censor_look`). Each style
is a set of icon states in `icons/censor_bars.dmi` that start with its name. The mosaic takes its color from the
person's bare chest (`skin_color()`).

#### How it works

If someone near a body hides a part of it, they get an override image of that body without the part. The code calls this
image a look (`/datum/character_look`). Players who hide the same parts of a body share one look, and a player who hides
nothing never gets one.

`/datum/component/character_visibility` makes the looks. It is on every person who is not a dummy, and on whatever draws
a copy of one: a wall portal's relay, a portal device, the examine panel. It skips bodies with no player near who hides
something or sees bellies.

A belly is a set of images beside the body or its look (`/datum/character_look/belly`). `set_belly()` tells the
component which belly the body has, and `/obj/item/belly_function/proc/draw_bellies()` draws it.

A cyborg's customization parts share one image. Players who hide some of them get a copy without those parts
(`/datum/stripped_images`).

#### When you change the code

- To make a new part hideable, name its overlays where they are drawn. The code finds parts by these names
  (`SScharacter_visibility.part_names`), and an overlay keeps its name through copies, groups and plane changes.
- If you cut a sprite for a bulge, register it with `register_cut()`, so that the whole sprite can be found again.
- If you draw a copy of a person, add the component after you build the copy's overlays. It saves the stains and the
  garment shape from that moment (`/datum/copied_stains`), so residue can still be hidden in the copy after the person
  washes.
- Change overlays with `apply_overlay()` and `remove_overlay()`. Other changes are only noticed on the next tick.
- Use `set_eye()` and `set_invis_see()` to change `client.eye` or a mob's `see_invisible`. If you set them directly, or
  shift a view by more than 8 tiles, call `check_camera()` on the client's `character_viewer`. Otherwise it is noticed
  on the next tick, or within half a second for a player who hides nothing and only sees bellies.

#### Known limits

- Some things show the character as everyone sees it: mirrors, holograms, statues, photos, records, character previews,
  blob zombies, the views past a map's edge, and effects that copy a character for a moment (after-images, illusions, a
  body sliding into a morgue).
- Cyborgs have no censor bars, and neither do copies of a person, such as the examine panel.
- If an image or effect is attached to a body without `KEEP_APART`, such as an item that floats in the hands, it does
  not take the body's turn, size or color for a player who sees a look. In a cryo tube it also keeps the window from
  cutting that look.
- A filter that moves on a body, such as a stasis ripple or a radiation glow, does not move on a look.
- If a body is half-transparent, outlined or cut by a filter, a player who sees a look of it sees its belly blended,
  outlined or cut on its own.
- For a player who hides breasts, tops fitted over pecs (`modular/modules/fitness/code/garment_fit_styles.dm`) keep
  their shape and still flex with the pecs.
- When residue lands on a garment, the garment's mud is drawn over its blood. A player who hides the residue sees that
  too.

### TG Proc/File Changes:

- `code/modules/mob/login.dm`: `/mob/Login()` gives the client its looks again after it clears the client's images
- `code/modules/mob/living/carbon/human/human.dm`: `/mob/living/carbon/human/Initialize()` adds the component
- `code/game/atom/atom_invisibility.dm`: `/atom/proc/RecalculateInvisibility()` sends
  `COMSIG_ATOM_RECALCULATE_INVISIBILITY`. An image shows even if its body cannot be seen, so the look has to be taken
  away.
- `code/modules/lootpanel/search_object.dm`: `/datum/search_object/proc/generate_icon()` pictures what the player sees
- `code/modules/surgery/organs/internal/eyes/_eyes.dm`: `/obj/effect/abstract/eyelid_effect` has `KEEP_APART`, so that a
  cryo tube's window still cuts the look
- `code/modules/mob/living/carbon/human/human_update_icons.dm`: `get_held_overlays()` takes the holders of floating
  items off a body while they are empty, for the same reason

### Modular Overrides:

- `modular/modules/character_visibility/code/preferences.dm`:
  `/datum/preference/toggle/master_erp_preferences/apply_to_client_updated()`,
  `/datum/controller/configuration/admin_reload()`
- `modular/modules/character_visibility/code/stripped_images.dm`: `show_image_to()`, `hide_image_from()` and `Destroy()`
  on `/obj/effect/client_image_holder/cyborg_customization`
- `modular/modules/character_visibility/code/viewers.dm`: `/client/proc/register_map_obj()`,
  `/datum/component/scope/process()` and `/mob/proc/set_invis_see()`, which change what a player sees

### Defines:

- `code/__DEFINES/~aphelion_defines/character_visibility.dm`
- `code/__DEFINES/~aphelion_defines/bulge.dm`: `BULGE_PENIS_NAME`, `BULGE_TESTICLES_NAME`, `BULGE_CLOTH_NAME`
- `code/__DEFINES/~aphelion_defines/dirt.dm`: `DIRT_REDRAW_VIEWS`

### Included files that are not contained in this module:

- `tgui/packages/tgui/interfaces/PreferencesMenu/preferences/features/game_preferences/aphelion/characterVisibility.tsx`
- `tgui/packages/tgui/interfaces/PreferencesMenu/CharacterPreferences/SettingsPages/CensorBars.tsx`: picks the style of
  the censor bars and shows it on the character, which `code/censor_preview.dm` draws undressed and without the parts
  players can hide. Its CSS is in `styles/meridianos/_settings-pages.scss`.
- `code/modules/unit_tests/~nova/character_visibility.dm`, `tums_rendering.dm`
- `modular/modules/tums/code/belly_display.dm`: draws the bellies, and hands them to their wearer's component
- `modular/modules/tums/code/belly_prefs.dm`: `largest_belly_seen()`, and what asks for it to be read again
- Where the parts are drawn and named:
  - `modular/modules/modular_items/lewd_items/code/lewd_organs/_genital.dm`
  - `modular/modules/modular_items/lewd_items/code/lewd_items/portal_fleshlight.dm`
  - `modular/modules/bulge/code/bulge.dm`, `cut_cover.dm`, `look.dm`, `print_derivation.dm`
  - `modular/modules/cyborg_customization/code/rendering.dm`
  - `modular/modules/dirt/code/skin.dm`
- `modular/modules/cyborg_customization/code/rendering.dm`: `update_from_owner()` draws the copies again
- `modular/modules/dirt/code/subsystem.dm`: notes which choices change each mask, and reports when a bake without what
  someone hides is done
- `modular/modules/dirt/code/worn.dm`: a drawing that drops its masks also drops these second bakes, and a drawing that
  gets new masks reports it
- `modular/modules/holosynth/code/holosynth.dm`: a hologram's scan line has `KEEP_APART`, like the eyelids
- Where copies of a person get the component:
  - `modular/modules/modular_items/lewd_items/code/lewd_machinery/lewd_portals.dm`
  - `modular/modules/modular_items/lewd_items/code/lewd_items/portal_fleshlight.dm`
  - `modular/modules/examinemore/code/examine_tgui.dm`
