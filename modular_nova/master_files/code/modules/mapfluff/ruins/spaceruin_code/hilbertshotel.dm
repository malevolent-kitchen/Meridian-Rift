// CONDO_APARTMENTS: an owned apartment's door sends each occupant back to wherever *they* personally came from,
// not a single shared parentSphere.
/turf/closed/indestructible/hoteldoor/promptExit(mob/living/user)
	var/area/misc/condo/current_area = get_area(src)
	if(!isnull(current_area?.owner_ckey))
		SSapartments.prompt_apartment_exit(src, user)
		return
	return ..()
