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
	if(!evacuate_reservation_occupants(final))
		return FALSE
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
/// Moves every recursively contained living mob off `turfs` as one transaction before physical clear. Every
/// destination passes the full teleport safety predicate before the first move; return keys/messages commit only
/// after all moves verify. An unexpected later failure rolls earlier live occupants back to their exact old loc.
/// Global rather than reservation-scoped so district slots/whole block unions use the identical boundary.
/proc/is_verified_reservation_evacuation_destination(turf/candidate, list/danger_lookup)
	if(!candidate || danger_lookup[candidate] || !is_safe_turf(candidate, extended_safety_checks = TRUE, dense_atoms = TRUE, no_teleport = TRUE))
		return FALSE
	// is_safe_turf()'s historical dense_atoms branch is inverted relative to its argument documentation. Keep the
	// requested strongest call above, then enforce the actual dense-movable postcondition explicitly.
	for(var/atom/movable/obstacle as anything in candidate)
		if(obstacle.density)
			return FALSE
	return TRUE

/// Every supplied apartment content escrow must remain at the exact authenticated EVACUATING boundary. The caller
/// owns phase transitions; this helper only verifies the identities it was given and never mutates an escrow.
/proc/verify_reservation_evacuation_content_escrows(list/content_escrows)
	if(isnull(content_escrows))
		return TRUE
	if(!islist(content_escrows))
		return FALSE
	if(!length(content_escrows))
		return TRUE
	var/list/seen_escrows = list()
	for(var/entry as anything in content_escrows)
		var/datum/apartment_content_escrow/escrow = entry
		if(!istype(escrow) || QDELETED(escrow))
			return FALSE
		var/reference_key = REF(escrow)
		if(seen_escrows[reference_key])
			return FALSE
		seen_escrows[reference_key] = TRUE
		if(escrow.verify_integrity(
			APARTMENT_ESCROW_PHASE_EVACUATING,
			require_no_living_mobs_under_roots = FALSE,
			physical_footprint_unmutated = TRUE,
		) != TRUE)
			return FALSE
	return TRUE

/proc/evacuate_reservation_occupants(list/turf/turfs, turf/preferred_destination, success_message, list/content_escrows)
	if(!length(turfs))
		return FALSE
	// Keep the exact caller-supplied identities even if an unrelated callback mutates its source list later.
	if(!islist(content_escrows) && !isnull(content_escrows))
		return FALSE
	var/list/verified_content_escrows = isnull(content_escrows) ? list() : content_escrows.Copy()
	if(!verify_reservation_evacuation_content_escrows(verified_content_escrows))
		return FALSE
	var/list/danger_lookup = list()
	var/list/occupants = list()
	for(var/turf/current_turf as anything in turfs)
		if(!current_turf)
			return FALSE
		danger_lookup[current_turf] = TRUE
		for(var/mob/living/occupant as anything in current_turf.get_all_contents_type(/mob/living))
			occupants |= occupant

	var/list/move_plans = list()
	var/list/reserved_destinations = list()
	for(var/mob/living/occupant as anything in occupants)
		if(QDELETED(occupant))
			return FALSE
		if(!danger_lookup[get_turf(occupant)])
			continue
		var/list/candidates = list()
		var/turf/remembered = SSapartments?.get_return_location(occupant)
		if(remembered && !reserved_destinations[remembered] && is_verified_reservation_evacuation_destination(remembered, danger_lookup))
			candidates |= remembered
		if(remembered)
			for(var/turf/nearby_remembered in view(3, remembered))
				if(!reserved_destinations[nearby_remembered] && is_verified_reservation_evacuation_destination(nearby_remembered, danger_lookup))
					candidates |= nearby_remembered
		if(preferred_destination && !reserved_destinations[preferred_destination] && is_verified_reservation_evacuation_destination(preferred_destination, danger_lookup))
			candidates |= preferred_destination
		if(preferred_destination)
			for(var/turf/nearby_preferred in view(3, preferred_destination))
				if(!reserved_destinations[nearby_preferred] && is_verified_reservation_evacuation_destination(nearby_preferred, danger_lookup))
					candidates |= nearby_preferred
		var/turf/origin = get_turf(occupant)
		for(var/turf/nearby in view(3, origin))
			if(!reserved_destinations[nearby] && is_verified_reservation_evacuation_destination(nearby, danger_lookup))
				candidates |= nearby
		// The upstream parameter branch is inverted relative to its documentation, so request FALSE to make the
		// helper itself reject density, retry a bounded set, and still independently revalidate every result here.
		for(var/fallback_attempt in 1 to 5)
			var/turf/global_fallback = find_safe_turf(extended_safety_checks = TRUE, dense_atoms = FALSE)
			if(global_fallback && !reserved_destinations[global_fallback] && is_verified_reservation_evacuation_destination(global_fallback, danger_lookup))
				candidates |= global_fallback
			if(global_fallback)
				for(var/turf/nearby_fallback in view(3, global_fallback))
					if(!reserved_destinations[nearby_fallback] && is_verified_reservation_evacuation_destination(nearby_fallback, danger_lookup))
						candidates |= nearby_fallback
		if(!length(candidates))
			return FALSE
		var/turf/destination = candidates[1]
		reserved_destinations[destination] = occupant
		var/list/movable_chain = list()
		var/list/original_locs = list()
		var/atom/movable/chain_member = occupant
		while(ismovable(chain_member))
			movable_chain += chain_member
			original_locs[chain_member] = chain_member.loc
			chain_member = ismovable(chain_member.loc) ? chain_member.loc : null
		move_plans += list(list(
			"occupant" = occupant,
			"origin_turf" = origin,
			"destination" = destination,
			"movable_chain" = movable_chain,
			"original_locs" = original_locs,
		))

	var/list/moved_plans = list()
	// Planning above is non-mutating. Reverify every escrow at the last boundary before the first occupant move.
	if(!verify_reservation_evacuation_content_escrows(verified_content_escrows))
		return FALSE
	for(var/list/move_plan as anything in move_plans)
		var/mob/living/occupant = move_plan["occupant"]
		var/turf/destination = move_plan["destination"]
		if(!is_verified_reservation_evacuation_destination(destination, danger_lookup))
			return rollback_reservation_evacuation_moves(moved_plans, danger_lookup, verified_content_escrows)
		occupant.forceMove(destination)
		var/escrows_verified_after_move = verify_reservation_evacuation_content_escrows(verified_content_escrows)
		var/list/observed_moves = list()
		var/list/original_locs = move_plan["original_locs"]
		for(var/atom/movable/chain_member as anything in move_plan["movable_chain"])
			if(QDELETED(chain_member) || chain_member.loc != original_locs[chain_member])
				observed_moves += list(list(
					"root" = chain_member,
					"observed_source" = chain_member.loc,
					"captured_destination" = original_locs[chain_member],
				))
		if(length(observed_moves))
			// Record every changed identity before evaluating failure. A callback may have moved both a nested
			// container and its outer root, and abort recovery needs their exact outer-to-inner reverse order.
			move_plan["observed_moves"] = observed_moves
			moved_plans += list(move_plan)
		if(QDELETED(occupant) \
			|| length(observed_moves) != 1 \
			|| get_turf(occupant) != destination \
			|| !escrows_verified_after_move)
			return rollback_reservation_evacuation_moves(moved_plans, danger_lookup, verified_content_escrows)

	for(var/list/move_plan as anything in move_plans)
		var/mob/living/occupant = move_plan["occupant"]
		if(QDELETED(occupant) || danger_lookup[get_turf(occupant)])
			return rollback_reservation_evacuation_moves(moved_plans, danger_lookup, verified_content_escrows)
	if(!verify_reservation_evacuation_content_escrows(verified_content_escrows))
		return rollback_reservation_evacuation_moves(moved_plans, danger_lookup, verified_content_escrows)
	for(var/list/move_plan as anything in move_plans)
		var/mob/living/occupant = move_plan["occupant"]
		SSapartments?.clear_return_location(occupant)
		to_chat(occupant, span_userdanger(success_message || "Space violently warps around you as it's claimed for construction, shoving you out of the way!"))
	return TRUE

/// Restores every ancestor identity each occupant's forceMove() actually changed. The post-move chain is recorded
/// before any failure branch, then replayed outermost-first so nested parents exist at their captured location before
/// their children return. Ordinary identities use exact source/destination forceMove; a retained apartment identity
/// can move only through its owning escrow's EVACUATING abort capability.
/proc/rollback_reservation_evacuation_moves(list/moved_plans, list/danger_lookup, list/content_escrows)
	var/rollback_verified = TRUE
	for(var/list/moved_plan as anything in reverseList(moved_plans))
		var/mob/living/occupant = moved_plan["occupant"]
		var/list/observed_moves = moved_plan["observed_moves"]
		if(!islist(observed_moves) || !length(observed_moves))
			rollback_verified = FALSE
			continue
		for(var/list/observed_move as anything in reverseList(observed_moves))
			var/atom/movable/moved_root = observed_move["root"]
			var/atom/observed_source = observed_move["observed_source"]
			var/atom/captured_destination = observed_move["captured_destination"]
			var/datum/apartment_content_escrow/owning_content_escrow
			var/multiple_content_escrow_claims = FALSE
			for(var/datum/apartment_content_escrow/candidate_escrow as anything in content_escrows)
				if(!candidate_escrow || QDELETED(candidate_escrow) || !candidate_escrow.claims_retained_atom_for_unload(moved_root))
					continue
				if(owning_content_escrow)
					multiple_content_escrow_claims = TRUE
					break
				owning_content_escrow = candidate_escrow

			var/datum/component/apartment_persistence_tracker/moved_root_tracker = \
				moved_root?.GetComponent(/datum/component/apartment_persistence_tracker)
			if(multiple_content_escrow_claims)
				rollback_verified = FALSE
				continue
			if(owning_content_escrow)
				if(!owning_content_escrow.restore_escaped_atom_for_evacuation_abort(
					moved_root,
					observed_source,
					captured_destination,
				))
					rollback_verified = FALSE
				continue
			// An unmatched lease is still apartment-owned evidence. Never downgrade it to an ordinary move merely
			// because the supplied escrow set or one of its identity maps was damaged.
			if(moved_root_tracker?.has_unload_lease_state())
				rollback_verified = FALSE
				continue
			if(!moved_root || QDELETED(moved_root) || !observed_source || QDELETED(observed_source) \
				|| !captured_destination || QDELETED(captured_destination) \
				|| moved_root.loc != observed_source || observed_source == captured_destination)
				rollback_verified = FALSE
				continue
			moved_root.forceMove(captured_destination)
			if(QDELETED(moved_root) || moved_root.loc != captured_destination)
				rollback_verified = FALSE
		if(QDELETED(occupant) || get_turf(occupant) != moved_plan["origin_turf"] || !danger_lookup[get_turf(occupant)])
			rollback_verified = FALSE
	if(!verify_reservation_evacuation_content_escrows(content_escrows))
		rollback_verified = FALSE
	if(!rollback_verified)
		log_runtime("Reservation occupant evacuation failed and could not restore every previously moved root/occupant to its exact protected origin.")
	return FALSE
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
