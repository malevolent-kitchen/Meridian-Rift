// CONDO_APARTMENTS: tack-on override, layers the live per-container insertion cap on top of the base check -
// checked before ..() since ..() itself performs the move, and skipped for mapload so starting contents are
// never rejected.
/obj/structure/closet/insert(atom/movable/inserted, mapload = FALSE)
	if(!mapload && isobj(inserted) && !condo_container_insertion_allowed(src, inserted))
		return -1 // LOCKER_FULL
	return ..()
