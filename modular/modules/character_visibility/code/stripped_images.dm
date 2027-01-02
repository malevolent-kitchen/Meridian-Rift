/**
 * Copies of an image that only some players are given, for the ones who hide parts it draws: a cyborg's customization parts.
 * Players who hide the same parts share a copy.
 */
/datum/stripped_images
	/// The image everyone else is given.
	var/image/original
	/// The copies: HIDE_DRAWN_* bits -> image.
	var/alist/copies = alist()

/datum/stripped_images/New(image/original)
	src.original = original

/// Gives a player who hides these parts their copy in place of the original.
/datum/stripped_images/proc/swap_in(client/client, hidden)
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
	var/list/stripped = SScharacter_visibility.strip_overlays(original.overlays, hidden)
	if(stripped)
		copy.overlays = stripped

/// Gives a player the cyborg parts that fit what they hide now.
/datum/controller/subsystem/character_visibility/proc/refresh_stripped_images(client/client)
	for(var/obj/effect/client_image_holder/cyborg_customization/holder as anything in GLOB.cyborg_customization_holders)
		holder.stripped_images?.swap_out(client)
		holder.swap_in_copy(client)

/obj/effect/client_image_holder/cyborg_customization
	/// The parts image's copies. Null until a player needs one.
	var/datum/stripped_images/stripped_images

/// Gives a player who hides some of the parts a copy without them.
/obj/effect/client_image_holder/cyborg_customization/proc/swap_in_copy(client/client)
	// A cyborg can turn a part on later without changing who sees its image.
	var/static/supported_parts = NONE
	if(!supported_parts)
		for(var/slot in cyborg_layout_supported_slots())
			supported_parts |= SScharacter_visibility.part_names[drawn_part_name(slot)]
	var/hidden = client?.character_viewer?.choices & supported_parts
	if(!hidden || !(shown_image in client.images))
		return
	stripped_images ||= new(shown_image)
	stripped_images.swap_in(client, hidden)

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
