## Character visibility

Module ID: CHARACTER_VISIBILITY

### Description:

Game Options > ERP has a checkbox for each kind of part a player sees on characters: penises, testicles, clothing
bulges, vaginas, breasts, butts, anuses and climax residue. All are checked for a new player. Unchecking one hides
that part from that player alone. It changes nothing on the character, for anyone else, or in examine text. With ERP
preferences turned off, by the player or in the config, all of them are hidden. Bellies (`modular_nova/modules/tums`) are
the other way round: a player sees none until they turn them on, and then up to the largest size they chose.

- **What each one hides.** A stain that lies on a hidden part goes with it. Hiding penises leaves the bulges they make
  in clothing. A garment that a penis lifts is drawn closed, as over underwear that holds the penis in
  (`bulge_closed_shape()`), and testicles only show through the opening it had. Hiding testicles leaves everything else.
  Hiding clothing bulges makes every garment whole again, and what only shows because of a bulge goes with it. Parts in
  the open only follow their own checkbox. Climax residue goes from skin, parts and clothing, and other dirt stays.
  Dirt that a hidden part only covers in places, thins or cuts is drawn as if the part wasn't there: once a player
  needs that, it's baked a second time (`/datum/dirt_drawing/proc/add_stains()`).
- **How it draws.** A body with parts that someone near it hides gets an override image without them, a look
  (`/datum/character_look`), which only those players are shown in the body's place. Players who hide the same of its
  parts share one. A player who hides nothing is never given one. The body hands its colour, opacity and turn on to the
  look (`KEEP_APART`). In something that draws the body in its own `vis_contents`, such as a cryo tube, the look copies
  them instead, so the tube's window cuts it as it cuts the body.
- **Bellies.** A belly is drawn beside the body, or beside a look of it: a front, a back and a side image for each size
  that someone near it sees (`/datum/character_look/belly`). Players who see the same size, and hide the same of the
  body's parts, share them. The images draw what's worn over the belly again, taken from what those players see of the
  body. `set_belly()` tells the body's component which belly it has, and `/obj/item/belly_function/proc/draw_bellies()`
  does the drawing.
- **How a part is found.** By its overlay's name (`SScharacter_visibility.part_names`). A name is part of an
  appearance, so it stays through copies, groups and plane changes. To make a new part hideable, name its overlays
  where they're drawn. A sprite cut for a bulge has an icon of its own, which leads to the whole one (`register_cut()`).
  Stains are found by their icon (`/mob/living/carbon/human/proc/drawn_stains()`), as the same icon can hold other dirt
  too.
- **When it draws.** `/datum/component/character_visibility` is on every person who isn't a dummy, and on whatever
  draws a copy of one: a wall portal's relay, a portal device, the examine panel. New overlays queue it, and the queue
  is done before the tick's changes are sent, so a hidden part never shows for a moment. The subsystem also compares
  each body's appearance every tick, which notices everything else that changes how a body looks. Only overlays that
  weren't there before are looked through. One that no choice changes is added to each look as it is.
- **For whom.** The map is split into 24-tile cells. A normal camera watches its own cell and the ones around it, on
  every level stacked with its own. A wide or far-shifted view, and a body or camera inside something, reach the
  whole stack, and a player with a second map or an AI's camera windows open gets every body. Only bodies near a player
  who hides something, and bellies near one who sees any, are kept up to date. Every other body costs one check when it
  changes cells.
- **Cyborgs.** Their customization parts are an image of its own. `/datum/stripped_images` gives players who hide some
  of them a copy without those.

These are presentation preferences. The sprites still reach every client.

Known limits:

- Mirrors, holograms, statues, photos, records, character previews, blob zombies, the views past a map's edge and
  effects that copy a character for a moment (after-images, illusions, a body sliding into a morgue) show the character
  as everyone sees it.
- An image or effect attached to a body without `KEEP_APART`, such as an item that floats in the hands, doesn't take
  the body's turn, size or colour for a player who sees a look in the body's place. In a cryo tube it also keeps the
  window from cutting that look.
- Code that sets `client.eye` or a mob's `see_invisible` without `set_eye()` or `set_invis_see()`, or that shifts a view
  by more than 8 tiles, should call `check_camera()` on the client's `character_viewer`. Otherwise it's noticed on the
  next tick, or within half a second for a player who hides nothing and only sees bellies.
- An overlay added or removed without `apply_overlay()` or `remove_overlay()` is noticed on the next tick.
- A filter that moves on a body, such as a stasis ripple or a radiation glow, doesn't move on a look.
- A belly on a body that's half-transparent, outlined or cut by a filter is blended, outlined or cut on its own, for a
  player who sees a look of that body.
- Tops fitted over pecs (`modular_aphelion/modules/fitness/code/garment_fit_styles.dm`) keep their shape, and flex with
  the pecs, for a player who hides breasts.
- Residue that lands on a garment draws the mud on it over its blood. A player who hides the residue sees that too.

### TG Proc/File Changes:

- `code/modules/mob/login.dm`: `/mob/Login()` gives the client its looks again after it clears the client's images
- `code/modules/mob/living/carbon/human/human.dm`: `/mob/living/carbon/human/Initialize()` adds the component
- `code/game/atom/atom_invisibility.dm`: `/atom/proc/RecalculateInvisibility()` sends
  `COMSIG_ATOM_RECALCULATE_INVISIBILITY`. An image is shown whether or not its body can be seen, so a look has to be
  taken away with the body.
- `code/modules/lootpanel/search_object.dm`: `/datum/search_object/proc/generate_icon()` pictures what the player sees
- `code/modules/surgery/organs/internal/eyes/_eyes.dm`: `/obj/effect/abstract/eyelid_effect` is drawn apart from its
  body. One drawn with the body would keep a cryo tube's window from cutting a look.
- `code/modules/mob/living/carbon/human/human_update_icons.dm`: `get_held_overlays()` takes the holders of floating
  items off a body while they're empty, for the same reason

### Modular Overrides:

- `modular_aphelion/modules/character_visibility/code/preferences.dm`:
  `/datum/preference/toggle/master_erp_preferences/apply_to_client_updated()`,
  `/datum/controller/configuration/admin_reload()`
- `modular_aphelion/modules/character_visibility/code/stripped_images.dm`: `show_image_to()`, `hide_image_from()` and
  `Destroy()` on `/obj/effect/client_image_holder/cyborg_customization`
- `modular_aphelion/modules/character_visibility/code/viewers.dm`: `/client/proc/register_map_obj()`,
  `/datum/component/scope/process()` and `/mob/proc/set_invis_see()`, which change what a player sees

### Defines:

- `code/__DEFINES/~aphelion_defines/character_visibility.dm`
- `code/__DEFINES/~aphelion_defines/bulge.dm`: `BULGE_PENIS_NAME`, `BULGE_TESTICLES_NAME`, `BULGE_CLOTH_NAME`
- `code/__DEFINES/~aphelion_defines/dirt.dm`: `DIRT_REDRAW_VIEWS`

### Included files that are not contained in this module:

- `tgui/packages/tgui/interfaces/PreferencesMenu/preferences/features/game_preferences/aphelion/characterVisibility.tsx`
- `code/modules/unit_tests/~nova/character_visibility.dm`, `tums_rendering.dm`
- `modular_nova/modules/tums/code/belly_display.dm`: draws the bellies, and hands them to their wearer's component
- `modular_nova/modules/tums/code/belly_prefs.dm`: `largest_belly_seen()`, and what asks for it to be read again
- Where the parts are drawn and named:
  - `modular_nova/modules/modular_items/lewd_items/code/lewd_organs/_genital.dm`
  - `modular_nova/modules/modular_items/lewd_items/code/lewd_items/portal_fleshlight.dm`
  - `modular_aphelion/modules/bulge/code/bulge.dm`, `cut_cover.dm`, `look.dm`, `print_derivation.dm`
  - `modular_aphelion/modules/cyborg_customization/code/rendering.dm`
  - `modular_aphelion/modules/dirt/code/skin.dm`
- `modular_aphelion/modules/cyborg_customization/code/rendering.dm`: `update_from_owner()` draws the copies again
- `modular_aphelion/modules/dirt/code/subsystem.dm`: notes which choices change each mask, and tells when a bake without
  what someone hides is done
- `modular_aphelion/modules/dirt/code/worn.dm`: a drawing that drops its masks drops these other bakes too, and one that
  gets new ones tells
- `modular_nova/modules/holosynth/code/holosynth.dm`: a hologram's scan line is drawn apart from its body, like the
  eyelids
- Where copies of a person get the component:
  - `modular_nova/modules/modular_items/lewd_items/code/lewd_machinery/lewd_portals.dm`
  - `modular_nova/modules/modular_items/lewd_items/code/lewd_items/portal_fleshlight.dm`
  - `modular_nova/master_files/code/modules/mob/living/examine_tgui.dm`
