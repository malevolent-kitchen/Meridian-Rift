/**
 * Copies of an image that only some players are given, for the ones who hide parts it draws. That's a cyborg's
 * customization parts, and a belly, which draws what's worn over it again. Players who hide the same parts share a copy.
 */
/datum/stripped_images
	/// The image everyone else is given.
	var/image/original
	/// The copies: HIDE_DRAWN_* bits -> image.
	var/alist/copies = alist()

/datum/stripped_images/New(image/original)
	src.original = original

/// Gives a player who hides something their copy in place of the original, if they have that.
/datum/stripped_images/proc/swap_in(client/client)
	if(!(original in client.images))
		return
	var/hidden = client.character_viewer.hidden
	var/image/copy = copies[hidden]
	if(!copy)
		copy = image(loc = original.loc)
		copies[hidden] = copy
		redraw_copy(copy, hidden)
	client.images -= original
	client.images |= copy

/// Gives a player the original back in place of a copy, if they have one.
/datum/stripped_images/proc/swap_out(client/client)
	for(var/hidden, copy in copies)
		if(!(copy in client.images))
			continue
		client.images -= copy
		client.images |= original

/// Takes a player's copy away, as the original was.
/datum/stripped_images/proc/take_away(client/client)
	for(var/hidden, copy in copies)
		client.images -= copy

/// Draws every copy again, once the original was.
/datum/stripped_images/proc/redraw()
	for(var/hidden, copy in copies)
		redraw_copy(copy, hidden)

/datum/stripped_images/proc/redraw_copy(image/copy, hidden)
	copy.appearance = original.appearance
	copy.dir = original.dir // an appearance leaves it as it was
	var/atom/body = original.loc
	var/datum/component/character_visibility/character = body?.GetComponent(/datum/component/character_visibility)
	var/parts = hidden & character?.drawn_parts
	var/datum/character_look/look = character?.looks[parts]
	if(look) // the body doesn't hand anything on to it now, so it's drawn as the look is
		copy.appearance_flags |= look.image.appearance_flags & (KEEP_APART | PIXEL_SCALE)
		copy.color = look.image.color
		copy.alpha *= look.image.alpha / 255
		copy.transform = look.image.transform
	var/list/stripped = SScharacter_visibility.strip_overlays(original.overlays, hidden, character?.stains_without(parts))
	if(stripped)
		copy.overlays = stripped

/// Gives a player the cyborg parts and bellies that fit what they hide now.
/datum/controller/subsystem/character_visibility/proc/refresh_stripped_images(client/client)
	for(var/obj/effect/client_image_holder/cyborg_customization/holder as anything in GLOB.cyborg_customization_holders)
		holder.stripped_images?.swap_out(client)
		holder.swap_in_copy(client)
	for(var/datum/atom_hud/alternate_appearance/erp/belly in GLOB.active_alternate_appearances)
		belly.stripped_images?.swap_out(client)
		belly.swap_in_copy(client)

/obj/effect/client_image_holder/cyborg_customization
	/// The parts image's copies. Null until a player needs one.
	var/datum/stripped_images/stripped_images

/// Gives a player who hides some of the parts a copy without them.
/obj/effect/client_image_holder/cyborg_customization/proc/swap_in_copy(client/client)
	if(!client?.character_viewer)
		return
	stripped_images ||= new(shown_image)
	stripped_images.swap_in(client)

/obj/effect/client_image_holder/cyborg_customization/show_image_to(mob/show_to)
	. = ..()
	swap_in_copy(show_to.client)

/obj/effect/client_image_holder/cyborg_customization/hide_image_from(mob/hide_from)
	. = ..()
	if(hide_from.client)
		stripped_images?.take_away(hide_from.client)

/obj/effect/client_image_holder/cyborg_customization/Destroy(force)
	. = ..()
	stripped_images = null

/datum/atom_hud/alternate_appearance/erp
	/// The belly's copies. Null until a player needs one.
	var/datum/stripped_images/stripped_images

/datum/atom_hud/alternate_appearance/erp/Destroy(force)
	. = ..()
	stripped_images = null

/// Gives a player who hides something drawn over the belly a copy without it.
/datum/atom_hud/alternate_appearance/erp/proc/swap_in_copy(client/client)
	if(!client?.character_viewer)
		return
	stripped_images ||= new(image)
	stripped_images.swap_in(client)

/datum/atom_hud/alternate_appearance/erp/add_atom_to_single_mob_hud(mob/requesting_mob, atom/hud_atom)
	. = ..()
	swap_in_copy(requesting_mob?.client)

/datum/atom_hud/alternate_appearance/erp/add_all_atoms_to_single_mob_hud(mob/requesting_mob, list/atom/hud_atoms)
	. = ..()
	swap_in_copy(requesting_mob?.client)

/datum/atom_hud/alternate_appearance/erp/add_atom_to_all_mob_huds(list/mob/requesting_mobs, atom/hud_atom)
	. = ..()
	for(var/mob/requesting_mob as anything in requesting_mobs)
		swap_in_copy(requesting_mob.client)

/datum/atom_hud/alternate_appearance/erp/add_single_hud_category_on_atom(atom/hud_atom, hud_category_to_add)
	. = ..()
	for(var/mob/hud_user as anything in hud_users_all_z_levels)
		swap_in_copy(hud_user.client)

/datum/atom_hud/alternate_appearance/erp/remove_atom_from_single_hud(mob/client_mob, atom/atom_to_remove)
	. = ..()
	if(client_mob?.client)
		stripped_images?.take_away(client_mob.client)

/datum/atom_hud/alternate_appearance/erp/remove_all_atoms_from_single_hud(mob/client_mob, list/atom/atoms_to_remove)
	. = ..()
	if(client_mob?.client && length(atoms_to_remove))
		stripped_images?.take_away(client_mob.client)

/datum/atom_hud/alternate_appearance/erp/remove_atom_from_all_huds(list/mob/client_mobs, atom/atom_to_remove)
	. = ..()
	for(var/mob/client_mob as anything in client_mobs)
		if(client_mob.client)
			stripped_images?.take_away(client_mob.client)

/datum/atom_hud/alternate_appearance/erp/remove_single_hud_category_on_atom(atom/hud_atom, hud_category_to_remove)
	. = ..()
	for(var/mob/hud_user as anything in hud_users_all_z_levels)
		if(hud_user.client)
			stripped_images?.take_away(hud_user.client)

/// Draws the body's bellies again for players who hide something drawn over them. The bellies themselves follow the
/// body's overlays at once.
/datum/component/character_visibility/proc/redraw_bellies(atom/movable/body)
	for(var/key, value in body.alternate_appearances)
		var/datum/atom_hud/alternate_appearance/erp/belly = value
		if(istype(belly))
			belly.stripped_images?.redraw()
