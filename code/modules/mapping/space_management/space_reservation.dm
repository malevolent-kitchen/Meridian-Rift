//Yes, they can only be rectangular.
//Yes, I'm sorry.
/datum/turf_reservation
	/// All turfs that we've reserved
	var/list/reserved_turfs = list()

	/// Turfs around the reservation for cordoning
	var/list/cordon_turfs = list()

	/// Area of turfs next to the cordon to fill with pre_cordon_area's
	var/list/pre_cordon_turfs = list()

	/// The width of the reservation
	var/width = 0

	/// The height of the reservation
	var/height = 0

	/// The z stack size of the reservation. Note that reservations are ALWAYS reserved from the bottom up
	var/z_size = 0

	/// List of the bottom left turfs. Indexed by what their z index for this reservation is
	var/list/bottom_left_turfs = list()

	/// List of the top right turfs. Indexed by what their z index for this reservation is
	var/list/top_right_turfs = list()

	/// The turf type the reservation is initially made with
	var/turf_type = /turf/open/space

	/// Do we override baseturfs with turf_type?
	var/turf_type_is_baseturf = TRUE

	///Distance away from the cordon where we can put a "sort-cordon" and run some extra code (see make_repel). 0 makes nothing happen
	var/pre_cordon_distance = 0

	// APHELION EDIT ADDITION START - CONDO_APARTMENTS - See modular_nova/modules/condo_apartments
	/// Inset, in tiles, of an interior region whose turf_type fill _reserve_area() skips because the caller is about
	/// to stamp a map template over it anyway. 0 fills the whole reservation, which is the upstream behaviour.
	///
	/// Turfs inside the inset keep the type and the blocks_air they had as pool turfs (RESERVED_TURF_TYPE, isolated)
	/// until the template replaces them. Only ever set this when the caller genuinely overwrites that whole region -
	/// RESERVED_TURF_TYPE is /turf/open/space/basic, which deliberately never runs Initialize() and so has no air
	/// mixture, and anything left behind atmos-adjacent to a live turf drives process_cell() into a null archive.
	var/fill_inset = 0
	// APHELION EDIT ADDITION END

/datum/turf_reservation/transit
	turf_type = /turf/open/space/transit
	pre_cordon_distance = 7

/datum/turf_reservation/proc/Release()
	bottom_left_turfs.Cut()
	top_right_turfs.Cut()

	var/list/reserved_copy = reserved_turfs.Copy()
	SSmapping.used_turfs -= reserved_turfs
	reserved_turfs = list()

	var/list/cordon_copy = cordon_turfs.Copy()
	SSmapping.used_turfs -= cordon_turfs
	cordon_turfs = list()

	var/release_turfs = reserved_copy + cordon_copy

	for(var/turf/reserved_turf as anything in release_turfs)
		SEND_SIGNAL(reserved_turf, COMSIG_TURF_RESERVATION_RELEASED, src)

		// immediately disconnect from atmos
		reserved_turf.blocks_air = TRUE
		CALCULATE_ADJACENT_TURFS(reserved_turf, KILL_EXCITED)

	// Makes the linter happy, even tho we don't await this
	INVOKE_ASYNC(SSmapping, TYPE_PROC_REF(/datum/controller/subsystem/mapping, reserve_turfs), release_turfs)

/// Attempts to calaculate and store a list of turfs around the reservation for cordoning. Returns whether a valid cordon was calculated
/datum/turf_reservation/proc/calculate_cordon_turfs(turf/bottom_left, turf/top_right)
	if(bottom_left.x < 2 || bottom_left.y < 2 || top_right.x > (world.maxx - 2) || top_right.y > (world.maxy - 2))
		return FALSE // no space for a cordon here

	var/list/possible_turfs = CORNER_OUTLINE(bottom_left, width, height)
	// if they're our cordon turfs, accept them
	possible_turfs -= cordon_turfs
	for(var/turf/cordon_turf as anything in possible_turfs)
		if(!(cordon_turf.turf_flags & UNUSED_RESERVATION_TURF))
			return FALSE
	cordon_turfs |= possible_turfs

	if(pre_cordon_distance)
		var/turf/offset_turf = locate(bottom_left.x + pre_cordon_distance, bottom_left.y + pre_cordon_distance, bottom_left.z)
		var/list/to_add = CORNER_OUTLINE(offset_turf, width - pre_cordon_distance * 2, height - pre_cordon_distance * 2) //we step-by-stop move inwards from the outer cordon
		for(var/turf/turf_being_added as anything in to_add)
			pre_cordon_turfs |= turf_being_added //add one by one so we can filter out duplicates

	return TRUE

// APHELION EDIT ADDITION START - CONDO_APARTMENTS - See modular_nova/modules/condo_apartments
/// Drops every turf in `claiming` out of SSmapping.unused_turfs, in one filtered pass per z instead of one linear
/// `-=` scan per turf.
///
/// That inner list is the whole reservable region of its z-level - 50,176 turfs on a district z - so removing a
/// 2,499-turf reservation one element at a time was on the order of 10^8 comparisons, seven times over at boot.
/// The rebuild preserves order, which matters beyond speed: _reserve_area() picks its bottom-left candidate by
/// scanning this list, so reservations have to keep landing in the same place for block positions to stay
/// reproducible across restarts. Mutates each list in place rather than replacing it, so any caller holding a
/// reference still sees the right one.
/proc/drop_from_unused_turfs(list/turf/claiming)
	var/list/claimed_by_z = list()
	for(var/turf/claimed_turf as anything in claiming)
		var/z_key = "[claimed_turf.z]"
		var/list/for_z = claimed_by_z[z_key]
		if(!for_z)
			for_z = list()
			claimed_by_z[z_key] = for_z
		for_z[claimed_turf] = TRUE

	for(var/z_key in claimed_by_z)
		var/list/still_unused = SSmapping.unused_turfs[z_key]
		if(!length(still_unused))
			continue
		var/list/claimed = claimed_by_z[z_key]
		var/list/kept = list()
		for(var/turf/unused_turf as anything in still_unused)
			if(!claimed[unused_turf])
				kept += unused_turf
		still_unused.Cut()
		still_unused += kept
// APHELION EDIT ADDITION END

/// Actually generates the cordon around the reservation, and marking the cordon turfs as reserved
/datum/turf_reservation/proc/generate_cordon()
	for(var/turf/cordon_turf as anything in cordon_turfs)
		var/area/misc/cordon/cordon_area = GLOB.areas_by_type[/area/misc/cordon] || new
		var/area/old_area = cordon_turf.loc

		LISTASSERTLEN(old_area.turfs_to_uncontain_by_zlevel, cordon_turf.z, list())
		LISTASSERTLEN(cordon_area.turfs_by_zlevel, cordon_turf.z, list())
		old_area.turfs_to_uncontain_by_zlevel[cordon_turf.z] += cordon_turf
		cordon_area.turfs_by_zlevel[cordon_turf.z] += cordon_turf
		cordon_area.contents += cordon_turf

		// Its no longer unused, but its also not "used"
		cordon_turf.turf_flags &= ~UNUSED_RESERVATION_TURF
		cordon_turf.empty(/turf/cordon, /turf/cordon)
		// APHELION EDIT CHANGE - CONDO_APARTMENTS - ORIGINAL: SSmapping.unused_turfs["[cordon_turf.z]"] -= cordon_turf
		// Batched below instead - see drop_from_unused_turfs().
		// still gets linked to us though
		SSmapping.used_turfs[cordon_turf] = src

	// APHELION EDIT ADDITION START - CONDO_APARTMENTS - See modular_nova/modules/condo_apartments
	drop_from_unused_turfs(cordon_turfs)
	// APHELION EDIT ADDITION END

	//swap the area with the pre-cordoning area
	for(var/turf/pre_cordon_turf as anything in pre_cordon_turfs)
		make_repel(pre_cordon_turf)

///Register signals in the cordon "danger zone" to do something with whoever trespasses
/datum/turf_reservation/proc/make_repel(turf/pre_cordon_turf)
	SHOULD_CALL_PARENT(TRUE)
	//Okay so hear me out. If we place a special turf IN the reserved area, it will be overwritten, so we can't do that
	//But signals are preserved even between turf changes, so even if we register a signal now it will stay even if that turf is overriden by the template
	RegisterSignals(pre_cordon_turf, list(COMSIG_QDELETING, COMSIG_TURF_RESERVATION_RELEASED), PROC_REF(on_stop_repel))

/datum/turf_reservation/proc/on_stop_repel(turf/pre_cordon_turf)
	SHOULD_CALL_PARENT(TRUE)
	SIGNAL_HANDLER

	stop_repel(pre_cordon_turf)

///Unregister all the signals we added in RegisterRepelSignals
/datum/turf_reservation/proc/stop_repel(turf/pre_cordon_turf)
	UnregisterSignal(pre_cordon_turf, list(COMSIG_QDELETING, COMSIG_TURF_RESERVATION_RELEASED))

/datum/turf_reservation/transit/make_repel(turf/pre_cordon_turf)
	..()

	RegisterSignal(pre_cordon_turf, COMSIG_ATOM_ENTERED, PROC_REF(space_dump_soft))

/datum/turf_reservation/transit/stop_repel(turf/pre_cordon_turf)
	..()

	UnregisterSignal(pre_cordon_turf, COMSIG_ATOM_ENTERED)

/datum/turf_reservation/transit/proc/space_dump(atom/source, atom/movable/enterer)
	SIGNAL_HANDLER

	dump_in_space(enterer)

///Only dump if we don't have the hyperspace cordon movement exemption trait
/datum/turf_reservation/transit/proc/space_dump_soft(atom/source, atom/movable/enterer)
	SIGNAL_HANDLER

	if(!HAS_TRAIT(enterer, TRAIT_FREE_HYPERSPACE_SOFTCORDON_MOVEMENT))
		space_dump(source, enterer)

/datum/turf_reservation/turf_not_baseturf
	turf_type_is_baseturf = FALSE

/// Internal proc which handles reserving the area for the reservation.
/datum/turf_reservation/proc/_reserve_area(width, height, zlevel)
	src.width = width
	src.height = height
	if(width > world.maxx || height > world.maxy || width < 1 || height < 1)
		return FALSE
	var/list/avail = SSmapping.unused_turfs["[zlevel]"]
	var/turf/BL
	var/turf/TR
	var/list/turf/final = list()
	var/passing = FALSE
	for(var/i in avail)
		CHECK_TICK
		BL = i
		if(!(BL.turf_flags & UNUSED_RESERVATION_TURF))
			continue
		if(BL.x + width > world.maxx || BL.y + height > world.maxy)
			continue
		TR = locate(BL.x + width - 1, BL.y + height - 1, BL.z)
		if(!(TR.turf_flags & UNUSED_RESERVATION_TURF))
			continue
		final = block(BL, TR)
		if(!final)
			continue
		passing = TRUE
		for(var/I in final)
			var/turf/checking = I
			if(!(checking.turf_flags & UNUSED_RESERVATION_TURF))
				passing = FALSE
				break
		if(passing) // found a potentially valid area, now try to calculate its cordon
			passing = calculate_cordon_turfs(BL, TR)
		if(!passing)
			continue
		break
	if(!passing || !istype(BL) || !istype(TR))
		return FALSE
	// APHELION EDIT ADDITION START - See modular_nova/modules/condo_apartments
	// T.empty() below force-qdel()s anything standing on `final` except dead mobs/landmarks/docking ports - evacuate
	// living mobs first so a reservation landing on ordinary walkable space can't silently delete someone.
	evacuate_reservation_occupants(final)
	// APHELION EDIT ADDITION END
	// APHELION EDIT ADDITION START - CONDO_APARTMENTS - See modular_nova/modules/condo_apartments
	// `final` is a fresh block() and every turf in it was UNUSED_RESERVATION_TURF, so it can hold no duplicates and
	// neither list can already contain any of them - a bulk append and a single filtered pass are equivalent to the
	// per-turf `|=` and `-=` these replace, without their linear scans.
	reserved_turfs += final
	drop_from_unused_turfs(final)
	// APHELION EDIT ADDITION END
	// APHELION EDIT ADDITION START - CONDO_APARTMENTS - See modular_nova/modules/condo_apartments
	// Interior bounds of the region fill_inset excludes. Computed once rather than per turf; when fill_inset is 0
	// these collapse so that no turf can satisfy the test and every turf is filled, as upstream.
	var/skip_min_x = BL.x + fill_inset
	var/skip_min_y = BL.y + fill_inset
	var/skip_max_x = TR.x - fill_inset
	var/skip_max_y = TR.y - fill_inset
	// APHELION EDIT ADDITION END
	for(var/i in final)
		var/turf/T = i
		// APHELION EDIT REMOVAL - CONDO_APARTMENTS - ORIGINAL: reserved_turfs |= T and SSmapping.unused_turfs["[T.z]"] -= T were here
		SSmapping.used_turfs[T] = src
		T.turf_flags = (T.turf_flags | RESERVATION_TURF) & ~UNUSED_RESERVATION_TURF
		// APHELION EDIT ADDITION START - CONDO_APARTMENTS - See modular_nova/modules/condo_apartments
		// Filling here and then having the caller's template stamp the same turfs microseconds later is the single
		// largest cost in a district block load: turf.empty() is a full ChangeTurf plus a KILL_EXCITED adjacency
		// rebuild per turf, and the interior is ~58% of the footprint.
		if(fill_inset && ISINRANGE(T.x, skip_min_x, skip_max_x) && ISINRANGE(T.y, skip_min_y, skip_max_y))
			continue
		// APHELION EDIT ADDITION END
		T.empty(turf_type, turf_type_is_baseturf ? turf_type : null)

	bottom_left_turfs += BL
	top_right_turfs += TR
	return TRUE

// APHELION EDIT ADDITION START - See modular_nova/modules/condo_apartments
/// Moves any living mob off `turfs` before something force-clears them. Global rather than scoped to
/// /datum/turf_reservation so it also covers footprints that aren't a reservation in their own right (e.g. one
/// slot within an already-reserved block).
/proc/evacuate_reservation_occupants(list/turf/turfs)
	for(var/turf/current_turf as anything in turfs)
		for(var/mob/living/occupant in current_turf)
			var/turf/safe_turf
			for(var/turf/nearby in view(3, current_turf))
				if((nearby in turfs) || nearby.density)
					continue
				safe_turf = nearby
				break
			occupant.forceMove(safe_turf || find_safe_turf())
			to_chat(occupant, span_userdanger("Space violently warps around you as it's claimed for construction, shoving you out of the way!"))
// APHELION EDIT ADDITION END

/datum/turf_reservation/proc/reserve(width, height, z_size, z_reservation)
	src.z_size = z_size
	var/failed_reservation = FALSE
	for(var/_ in 1 to z_size)
		if(!_reserve_area(width, height, z_reservation))
			failed_reservation = TRUE
			break

	if(failed_reservation)
		Release()
		return FALSE

	generate_cordon()
	return TRUE

/// Calculates the effective bounds information for the given turf. Returns a list of the information, or null if not applicable.
/datum/turf_reservation/proc/calculate_turf_bounds_information(turf/target)
	for(var/z_idx in 1 to z_size)
		var/turf/bottom_left = bottom_left_turfs[z_idx]
		var/turf/top_right = top_right_turfs[z_idx]
		var/bl_x = bottom_left.x
		var/bl_y = bottom_left.y
		var/tr_x = top_right.x
		var/tr_y = top_right.y

		if(target.x < bl_x)
			continue

		if(target.y < bl_y)
			continue

		if(target.x > tr_x)
			continue

		if(target.y > tr_y)
			continue

		var/list/return_information = list()
		return_information["z_idx"] = z_idx
		return_information["offset_x"] = target.x - bl_x
		return_information["offset_y"] = target.y - bl_y
		return return_information
	return null

/// Gets the turf below the given target. Returns null if there is no turf below the target
/datum/turf_reservation/proc/get_turf_below(turf/target)
	var/list/bounds_info = calculate_turf_bounds_information(target)
	if(isnull(bounds_info))
		return null

	var/z_idx = bounds_info["z_idx"]
	// check what z level, if its the max, then there is no turf below
	if(z_idx == z_size)
		return null

	var/offset_x = bounds_info["offset_x"]
	var/offset_y = bounds_info["offset_y"]
	var/turf/bottom_left = bottom_left_turfs[z_idx + 1]
	return locate(bottom_left.x + offset_x, bottom_left.y + offset_y, bottom_left.z)

/// Gets the turf above the given target. Returns null if there is no turf above the target
/datum/turf_reservation/proc/get_turf_above(turf/target)
	var/list/bounds_info = calculate_turf_bounds_information(target)
	if(isnull(bounds_info))
		return null

	var/z_idx = bounds_info["z_idx"]
	// check what z level, if its the min, then there is no turf above
	if(z_idx == 1)
		return null

	var/offset_x = bounds_info["offset_x"]
	var/offset_y = bounds_info["offset_y"]
	var/turf/bottom_left = bottom_left_turfs[z_idx - 1]
	return locate(bottom_left.x + offset_x, bottom_left.y + offset_y, bottom_left.z)

/datum/turf_reservation/New()
	LAZYADD(SSmapping.turf_reservations, src)

/datum/turf_reservation/Destroy()
	Release()
	LAZYREMOVE(SSmapping.turf_reservations, src)
	return ..()
