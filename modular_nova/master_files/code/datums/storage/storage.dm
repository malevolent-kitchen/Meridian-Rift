// CONDO_APARTMENTS: tack-on override, layers the live per-container insertion cap on top of the base check - a
// no-op outside an owned apartment.
/datum/storage/can_insert(obj/item/to_insert, mob/user, messages = TRUE, force = STORAGE_NOT_LOCKED)
	. = ..()
	if(!.)
		return
	var/obj/container = real_location
	if(!istype(container))
		return
	if(!condo_container_insertion_allowed(container, to_insert))
		if(messages && user)
			user.balloon_alert(user, "apartment full!")
		return FALSE
