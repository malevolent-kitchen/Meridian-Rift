// CONDO_APARTMENTS: an owned apartment's door sends each occupant back to wherever *they* personally came from,
// not a single shared parentSphere.
/turf/closed/indestructible/hoteldoor/promptExit(mob/living/user)
	// istype, not just a null check - this proc runs for every hoteldoor in the game (the Hilbert's Hotel ruin
	// included), and reading owner_ckey through a mistyped cast is a runtime that aborts the base exit prompt too.
	var/area/misc/condo/current_area = get_area(src)
	if(istype(current_area) && !isnull(current_area.owner_ckey))
		SSapartments.prompt_apartment_exit(src, user)
		return
	return ..()
