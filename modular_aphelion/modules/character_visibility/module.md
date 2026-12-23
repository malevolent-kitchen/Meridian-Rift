## Character visibility

Module ID: CHARACTER_VISIBILITY

### Description:

Game Options > ERP has a checkbox for each kind of part a player sees on characters: penises, testicles, clothing
bulges, vaginas, breasts, butts, anuses and climax residue. All are checked for a new player. Unchecking one hides
that part from that player alone. It changes nothing on the character, for anyone else, or in examine text. With ERP
preferences turned off, by the player or in the config, all of them are hidden.

- **What each one hides.** A stain on a hidden part goes with it. Hiding penises also hides their bulges. Hiding
  bulges leaves a bare penis. Either one makes clothing that was cut for a bulge whole again. Testicles in a bulge go
  with testicles or with bulges. Climax residue goes from skin, parts and clothing, and other dirt stays: residue
  that's baked together with other dirt is baked a second time without it, once a player needs that.
- **How it draws.** A body with parts that someone near it hides gets an override image without them, a look
  (`/datum/character_look`), which only those players are shown in the body's place. Players who hide the same of its
  parts share one. A player who hides nothing is never given anything.
- **How a part is found.** By its overlay's name (`SScharacter_visibility.part_names`). A name is part of an
  appearance, so it stays through copies, groups and plane changes. To make a new part hideable, name its overlays
  where they're drawn. A cut sprite's name leads to the whole one (`cut_name()`). Climax residue is found by its icon
  (`/mob/living/carbon/human/proc/climax_icons()`), as the same icon can hold other dirt too.
- **When it draws.** `/datum/component/character_visibility` is on every person who isn't a dummy, and on whatever
  draws a copy of one: a wall portal's relay, a portal device, the examine panel. New overlays queue it, and the queue
  is done before the tick's changes are sent, so a hidden part never shows for a moment. The subsystem also compares
  each body's appearance every tick, which notices everything else that changes how a body looks. Only overlays that
  weren't there before are looked through.
- **For whom.** The map is split into 24-tile cells. A normal camera watches its own cell and the ones around it, on
  every level stacked with its own. A wide or far-shifted view, and a body or camera inside something, reach the
  whole stack, and a player with a second map open gets every body. Bodies that nobody hiding something could see cost
  one check when they change cells.
- **Images that repeat a body.** A cyborg's customization parts and a belly's sprite are images of their own, and a
  belly draws what's worn over it again. `/datum/stripped_images` gives players who hide some of that a copy without
  it.

These are presentation preferences. The sprites still reach every client.

Known limits:

- Mirrors, holograms, statues, photos, records, character previews and the views past a map's edge show the character
  as everyone sees it.
- An image or effect attached to a body that lies down turns with it only if it has `KEEP_APART`, for a player who
  sees a look in the body's place.
- Code that sets `client.eye` or a mob's `see_invisible` without telling anyone is noticed on the next tick.
- The last 1,024 cut sprites can be made whole. Clothing cut before that stays cut for a player who hides its bulge
  until it's drawn again.

### TG Proc/File Changes:

- `code/modules/mob/login.dm`: `/mob/Login()` gives the client its looks again after it clears the client's images
- `code/modules/mob/living/carbon/human/human.dm`: `/mob/living/carbon/human/Initialize()` adds the component
- `code/game/atom/atom_invisibility.dm`: `/atom/proc/RecalculateInvisibility()` sends
  `COMSIG_ATOM_RECALCULATE_INVISIBILITY`. An image is shown whether or not its body can be seen, so a look has to be
  taken away with the body.

### Modular Overrides:

- `modular_aphelion/modules/character_visibility/code/preferences.dm`:
  `/datum/preference/toggle/master_erp_preferences/apply_to_client_updated()`,
  `/datum/controller/configuration/admin_reload()`
- `modular_aphelion/modules/character_visibility/code/stripped_images.dm`: `show_image_to()`, `hide_image_from()`,
  `regenerate_image()` and `Destroy()` on `/obj/effect/client_image_holder/cyborg_customization`; `Destroy()` and the
  eight `/datum/atom_hud` procs that give and take images on `/datum/atom_hud/alternate_appearance/erp`

### Defines:

- `code/__DEFINES/~aphelion_defines/character_visibility.dm`
- `code/__DEFINES/~aphelion_defines/bulge.dm`: `BULGE_PART_NAME`, `BULGE_TESTICLES_NAME`
- `code/__DEFINES/~aphelion_defines/dirt.dm`: `DIRT_REDRAW_VIEWS`

### Included files that are not contained in this module:

- `tgui/packages/tgui/interfaces/PreferencesMenu/preferences/features/game_preferences/aphelion/characterVisibility.tsx`
- `code/modules/unit_tests/~nova/character_visibility.dm`
- Where the parts are drawn and named:
  - `modular_nova/modules/modular_items/lewd_items/code/lewd_organs/_genital.dm`
  - `modular_nova/modules/modular_items/lewd_items/code/lewd_items/portal_fleshlight.dm`
  - `modular_aphelion/modules/bulge/code/bulge.dm`, `cut_cover.dm`
  - `modular_aphelion/modules/cyborg_customization/code/rendering.dm`
  - `modular_aphelion/modules/dirt/code/skin.dm`
- `modular_aphelion/modules/dirt/code/subsystem.dm`: notes which masks hold climax residue, and tells when a bake
  without it is done
- Where copies of a person get the component:
  - `modular_nova/modules/modular_items/lewd_items/code/lewd_machinery/lewd_portals.dm`
  - `modular_nova/modules/modular_items/lewd_items/code/lewd_items/portal_fleshlight.dm`
  - `modular_nova/master_files/code/modules/mob/living/examine_tgui.dm`
