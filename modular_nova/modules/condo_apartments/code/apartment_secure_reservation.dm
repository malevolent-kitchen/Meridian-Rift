// Apartment-owned reservation security and recovery. Central TG call sites only dispatch into this module.

/datum/turf_reservation
	/// Reentrant release/allocation cancellation is sticky until exact recovery retires the claim.
	var/release_in_progress = FALSE
	var/release_cancelled = FALSE
	var/secure_allocation_in_progress = FALSE
	var/secure_allocation_cancelled = FALSE
	var/secure_allocation_failure_reason

/datum/turf_reservation/proc/release_apartment_guarded_reservation(await = FALSE, datum/turf_empty_guard/clear_guard)
	if(release_in_progress || secure_allocation_in_progress)
		if(release_in_progress)
			release_cancelled = TRUE
		if(secure_allocation_in_progress)
			secure_allocation_cancelled = TRUE
		return FALSE
	if(release_cancelled)
		return FALSE

	var/list/turf/release_turfs = list()
	release_turfs += reserved_turfs
	release_turfs += cordon_turfs
	var/list/release_lookup = list()
	for(var/turf/release_turf as anything in release_turfs)
		release_lookup[release_turf] = TRUE
	var/requires_server_guard = requires_server_release_clear_guard()
	if(!length(release_turfs))
		bottom_left_turfs.Cut()
		top_right_turfs.Cut()
		return (await || requires_server_guard) ? TRUE : null

	var/server_owned_guard = FALSE
	var/guarded_release = !!clear_guard || requires_server_guard
	if(requires_server_guard && clear_guard)
		// Apartment/district callers cannot substitute the generic always-ready guard for server-owned authority.
		on_release_clear_failure(clear_guard, FALSE)
		return FALSE
	if(guarded_release && !await && !requires_server_guard)
		return FALSE
	if(guarded_release)
		release_in_progress = TRUE
		if(!release_claim_is_intact(release_turfs))
			on_release_clear_failure(clear_guard, FALSE)
			release_in_progress = FALSE
			return FALSE
	var/list/release_metadata_snapshot = guarded_release ? capture_guarded_release_metadata() : null
	if(guarded_release && !guarded_release_metadata_is_exact(release_metadata_snapshot))
		on_release_clear_failure(clear_guard, FALSE)
		release_in_progress = FALSE
		return FALSE
	if(requires_server_guard)
		await = TRUE
		if(!clear_guard)
			clear_guard = create_release_clear_guard(release_turfs.Copy())
			server_owned_guard = TRUE
		if(!clear_guard || release_cancelled || !guarded_release_metadata_is_exact(release_metadata_snapshot) \
			|| clear_guard.is_secure_transaction_authority(release_turfs) != TRUE)
			on_release_clear_failure(clear_guard, server_owned_guard)
			release_in_progress = FALSE
			return FALSE
	// Even a rejected ignored-root graph must leave this exact claim behind an active arrival barrier.
	// Capture after the guard's verified evacuation, so moved living inventories cannot become stale ignored roots.
	var/list/ignored_roots_by_turf = guarded_release ? capture_reservation_ignored_roots(release_turfs) : null
	if(guarded_release && !islist(ignored_roots_by_turf))
		on_release_clear_failure(clear_guard, server_owned_guard)
		release_in_progress = FALSE
		return FALSE

	if(!clear_guard)
		bottom_left_turfs.Cut()
		top_right_turfs.Cut()
		SSmapping.used_turfs -= reserved_turfs
		reserved_turfs = list()
		SSmapping.used_turfs -= cordon_turfs
		cordon_turfs = list()

		for(var/turf/reserved_turf as anything in release_turfs)
			SEND_SIGNAL(reserved_turf, COMSIG_TURF_RESERVATION_RELEASED, src)
			// Immediately disconnect from atmos while the mapping worker owns the physical clear.
			reserved_turf.blocks_air = TRUE
			CALCULATE_ADJACENT_TURFS(reserved_turf, KILL_EXCITED)

		if(await)
			return SSmapping.reserve_turfs(release_turfs, await = TRUE) == TRUE
		INVOKE_ASYNC(SSmapping, TYPE_PROC_REF(/datum/controller/subsystem/mapping, reserve_turfs), release_turfs)
		return

	if(!release_claim_is_intact(release_turfs))
		on_release_clear_failure(clear_guard, server_owned_guard)
		release_in_progress = FALSE
		return FALSE
	if(clear_guard.footprint_is_ready(release_turfs) != TRUE)
		on_release_clear_failure(clear_guard, server_owned_guard)
		release_in_progress = FALSE
		return FALSE
	// Relocate and exactify the complete area's indexes once per affected z before any ChangeTurf callback can run.
	// The mapping helper publishes nothing; every coordinate remains isolated and owned by this reservation.
	if(SSmapping.prepare_reservation_turfs_for_guarded_clear(release_turfs, src) != TRUE \
		|| SSmapping.reservation_turfs_have_exact_world_area_indices(release_turfs, src) != TRUE \
		|| release_cancelled || !release_in_progress \
		|| !guarded_release_metadata_is_exact(release_metadata_snapshot) \
		|| !release_claim_is_intact(release_turfs) \
		|| clear_guard.footprint_is_ready(release_turfs) != TRUE)
		on_release_clear_failure(clear_guard, server_owned_guard)
		release_in_progress = FALSE
		return FALSE
	for(var/turf/reserved_turf as anything in release_turfs)
		if(!release_in_progress || !release_lookup[reserved_turf] \
			|| !guarded_release_metadata_is_exact(release_metadata_snapshot) \
			|| SSmapping.used_turfs[reserved_turf] != src \
			|| !(reserved_turf.turf_flags & RESERVATION_TURF) \
			|| (reserved_turf.turf_flags & UNUSED_RESERVATION_TURF) \
			|| SSmapping.normalize_reservation_turf(reserved_turf, clear_guard, FALSE) != TRUE)
			on_release_clear_failure(clear_guard, server_owned_guard)
			release_in_progress = FALSE
			return FALSE

	if(release_cancelled || !guarded_release_metadata_is_exact(release_metadata_snapshot) \
		|| !release_claim_is_intact(release_turfs) \
		|| clear_guard.footprint_is_ready(release_turfs) != TRUE \
		|| !release_union_is_canonical(release_turfs, ignored_roots_by_turf, FALSE))
		on_release_clear_failure(clear_guard, server_owned_guard)
		release_in_progress = FALSE
		return FALSE

	// Release listeners run against physically normalized but still withheld coordinates. No allocator can claim a
	// callback-visible turf, and any callback mutation is caught by the complete scan before publication.
	for(var/turf/released_turf as anything in release_turfs)
		SEND_SIGNAL(released_turf, COMSIG_TURF_RESERVATION_RELEASED, src)
	if(release_cancelled || !guarded_release_metadata_is_exact(release_metadata_snapshot) \
		|| !release_claim_is_intact(release_turfs) \
		|| clear_guard.footprint_is_ready(release_turfs) != TRUE \
		|| !release_union_is_canonical(release_turfs, ignored_roots_by_turf, FALSE))
		on_release_clear_failure(clear_guard, server_owned_guard)
		release_in_progress = FALSE
		return FALSE

	if(!commit_guarded_release_publication(
		release_turfs,
		ignored_roots_by_turf,
		release_metadata_snapshot,
		clear_guard,
		server_owned_guard,
	))
		rollback_guarded_release_publication(release_turfs)
		restore_guarded_release_metadata(release_metadata_snapshot)
		restore_reservation_registry_membership()
		if(server_owned_guard && clear_guard?.is_secure_transaction_authority(release_turfs) != TRUE)
			recover_guarded_release_authority(clear_guard, release_turfs, release_metadata_snapshot)
		else
			on_release_clear_failure(clear_guard, server_owned_guard)
		release_in_progress = FALSE
		return FALSE

	if(server_owned_guard)
		qdel(clear_guard)
		if(!QDELETED(clear_guard) || release_cancelled || QDELETED(src) \
			|| !SSmapping || !islist(SSmapping.turf_reservations) || !(src in SSmapping.turf_reservations) \
			|| !guarded_release_metadata_is_exact(release_metadata_snapshot) \
			|| !release_union_is_canonical(release_turfs, ignored_roots_by_turf, TRUE))
			recover_guarded_release_authority(clear_guard, release_turfs, release_metadata_snapshot)
			release_in_progress = FALSE
			return FALSE
	bottom_left_turfs.Cut()
	top_right_turfs.Cut()
	reserved_turfs = list()
	cordon_turfs = list()
	release_in_progress = FALSE
	return TRUE

/proc/evacuate_reservation_occupants(list/turf/turfs, turf/preferred_destination, success_message, list/content_escrows, list/extra_barriers)
	if(!length(turfs))
		return FALSE
	// Keep the exact caller-supplied identities even if an unrelated callback mutates its source list later.
	if(!islist(content_escrows) && !isnull(content_escrows))
		return FALSE
	if(!islist(extra_barriers) && !isnull(extra_barriers))
		return FALSE
	var/list/verified_content_escrows = isnull(content_escrows) ? list() : content_escrows.Copy()
	var/list/verified_extra_barriers = isnull(extra_barriers) ? list() : extra_barriers.Copy()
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
		var/list/original_root_graphs = list()
		var/atom/movable/chain_member = occupant
		while(ismovable(chain_member))
			movable_chain += chain_member
			original_locs[chain_member] = chain_member.loc
			chain_member = ismovable(chain_member.loc) ? chain_member.loc : null
		for(var/atom/movable/planned_root as anything in movable_chain)
			var/list/root_graph = list()
			if(!apartment_evacuation_abort_capture_root_graph(planned_root, root_graph))
				return FALSE
			original_root_graphs[planned_root] = root_graph
		move_plans += list(list(
			"occupant" = occupant,
			"origin_turf" = origin,
			"destination" = destination,
			"movable_chain" = movable_chain,
			"original_locs" = original_locs,
			"original_root_graphs" = original_root_graphs,
		))

	var/list/moved_plans = list()
	// Planning above is non-mutating. Reverify every escrow at the last boundary before the first occupant move.
	if(!verify_reservation_evacuation_content_escrows(verified_content_escrows))
		return FALSE
	var/datum/apartment_evacuation_batch/evacuation_batch = new(
		SSapartments,
		move_plans,
		occupants,
		verified_content_escrows,
		verified_extra_barriers,
		danger_lookup,
	)
	if(!evacuation_batch || !evacuation_batch.authority_is_intact())
		if(evacuation_batch)
			qdel(evacuation_batch)
		return FALSE
	for(var/list/move_plan as anything in move_plans)
		var/mob/living/occupant = move_plan["occupant"]
		var/turf/destination = move_plan["destination"]
		if(!is_verified_reservation_evacuation_destination(destination, danger_lookup))
			return rollback_reservation_evacuation_moves(moved_plans, danger_lookup, verified_content_escrows, verified_extra_barriers, evacuation_batch)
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
		for(var/list/observed_move as anything in observed_moves)
			if(!evacuation_batch.record_observed_move(
				evacuation_batch.plan_for(observed_move["root"]),
				observed_move["root"],
				observed_move["observed_source"],
				observed_move["captured_destination"],
			))
				escrows_verified_after_move = FALSE
		if(QDELETED(occupant) \
			|| length(observed_moves) != 1 \
			|| get_turf(occupant) != destination \
			|| !escrows_verified_after_move \
			|| !evacuation_batch.authority_is_intact())
			return rollback_reservation_evacuation_moves(moved_plans, danger_lookup, verified_content_escrows, verified_extra_barriers, evacuation_batch)

	for(var/list/move_plan as anything in move_plans)
		var/mob/living/occupant = move_plan["occupant"]
		if(QDELETED(occupant) || danger_lookup[get_turf(occupant)])
			return rollback_reservation_evacuation_moves(moved_plans, danger_lookup, verified_content_escrows, verified_extra_barriers, evacuation_batch)
	if(!verify_reservation_evacuation_content_escrows(verified_content_escrows))
		return rollback_reservation_evacuation_moves(moved_plans, danger_lookup, verified_content_escrows, verified_extra_barriers, evacuation_batch)
	for(var/list/move_plan as anything in move_plans)
		var/mob/living/occupant = move_plan["occupant"]
		SSapartments?.clear_return_location(occupant)
		to_chat(occupant, span_userdanger(success_message || "Space violently warps around you as it's claimed for construction, shoving you out of the way!"))
	qdel(evacuation_batch)
	return TRUE


/// Whether this reservation must supply a server-owned guard whenever its turf claim is released.
/datum/turf_reservation/proc/requires_server_release_clear_guard()
	return FALSE

/// Narrow factory seam for reservation types whose release is always guarded. The caller owns a non-null result.
/datum/turf_reservation/proc/create_release_clear_guard(list/turf/frozen_union)
	return null

/// Gives secure reservation types one failure hook without teaching the mapping core about their quarantine state.
/datum/turf_reservation/proc/on_release_clear_failure(datum/turf_empty_guard/clear_guard, server_owned_guard)
	return

/// Secure reservation subtypes create one server-owned guard for the complete, still-unpublished allocation plan.
/datum/turf_reservation/proc/create_allocation_clear_guard(list/layer_plans, list/turf/frozen_union)
	return null

/// Retains a published claim after an unexpected allocation-time physical failure.
/datum/turf_reservation/proc/on_allocation_clear_failure(datum/turf_empty_guard/clear_guard)
	return

/// Secure base reservations may create only the canonical vacuum pool turf. Modular reservation types must opt into
/// any different server-configured target type rather than letting a mutable candidate choose the policy.
/datum/turf_reservation/proc/secure_allocation_target_type_is_admissible(candidate_type)
	return candidate_type == /turf/open/space

/// Resolves the trusted representation of one still-unused pool coordinate. A null result rejects the coordinate
/// before any physical state is snapshotted.
/datum/turf_reservation/proc/secure_pool_turf_expected_type(turf/candidate)
	// APHELION EDIT ADDITION START - initialize_reserved_level publishes this exact engine-authored fresh form.
	if(candidate?.type == /turf/open/space/basic)
		return /turf/open/space/basic
	return candidate?.type == /turf/open/space ? /turf/open/space : null
	// APHELION EDIT ADDITION END

/datum/turf_reservation/proc/secure_pool_turf_expected_baseturfs(turf/candidate, expected_type)
	// APHELION EDIT ADDITION START - never infer a fresh pool baseturf from mutable candidate state.
	if(expected_type == /turf/open/space/basic)
		return /turf/baseturf_bottom
	// APHELION EDIT ADDITION END
	return expected_type == /turf/open/space ? RESERVED_TURF_TYPE : null

/datum/turf_reservation/proc/secure_pool_turf_expected_area(turf/candidate)
	return GLOB.areas_by_type[world.area]

/// Complete live admissibility check for one pool candidate. It derives type, baseturfs, and area only from this
/// reservation's server-owned policy, then compares current state without allocating a prototype turf.
/datum/turf_reservation/proc/secure_pool_turf_is_admissible(turf/candidate, expected_turf_flags = UNUSED_RESERVATION_TURF)
	var/expected_type = secure_pool_turf_expected_type(candidate)
	var/expected_baseturfs = secure_pool_turf_expected_baseturfs(candidate, expected_type)
	var/area/expected_area = secure_pool_turf_expected_area(candidate)
	if(!expected_type || !expected_baseturfs || !expected_area)
		return FALSE
	return reservation_turf_matches_canonical_physics(
		candidate,
		expected_type,
		expected_baseturfs,
		expected_area,
		expected_turf_flags,
		TRUE,
	)

/// Independent final candidate scan used after callback/yield-capable planning seams and under the publication lock.
/// In particular, fill-inset members are checked even though physical application will intentionally skip them.
/datum/turf_reservation/proc/secure_reservation_plan_turfs_are_admissible(list/plan_bundle)
	var/list/turf/full_union = plan_bundle?["union"]
	if(!islist(full_union) || !length(full_union))
		return FALSE
	var/list/seen = list()
	var/list/area/expected_areas = list()
	var/list/expected_counts_by_area = list()
	for(var/turf/candidate as anything in full_union)
		if(!candidate || seen[candidate] || !secure_pool_turf_is_admissible(candidate))
			return FALSE
		seen[candidate] = TRUE
		var/area/expected_area = secure_pool_turf_expected_area(candidate)
		var/list/area_expectations = expected_counts_by_area[expected_area]
		if(!area_expectations)
			area_expectations = list()
			expected_counts_by_area[expected_area] = area_expectations
			expected_areas += expected_area
		area_expectations[candidate] = 1
	if(length(seen) != length(full_union))
		return FALSE
	for(var/area/expected_area as anything in expected_areas)
		if(!reservation_turf_area_index_expectations_are_exact(expected_counts_by_area[expected_area], expected_area))
			return FALSE
	// A stale cordon-area entry is also allocator poison even while the coordinate's live loc is world area.
	var/area/misc/cordon/cordon_area = GLOB.areas_by_type[/area/misc/cordon]
	if(cordon_area)
		var/list/cordon_absence_expectations = list()
		for(var/turf/candidate as anything in full_union)
			cordon_absence_expectations[candidate] = 0
		if(!reservation_turf_area_index_expectations_are_exact(cordon_absence_expectations, cordon_area))
			return FALSE
	return TRUE

/// Ordered equality for the scalar-or-list representation used by turf.baseturfs.
/proc/reservation_baseturfs_equal(observed, expected)
	if(islist(observed) != islist(expected))
		return FALSE
	if(!islist(observed))
		return observed == expected
	if(length(observed) != length(expected))
		return FALSE
	for(var/index in 1 to length(expected))
		if(observed[index] != expected[index])
			return FALSE
	return TRUE

/// Whether an explosion which already captured this coordinate can still act on it after ChangeTurf(). Turf
/// identity survives replacement, so every queue must be checked explicitly rather than trusting the new type.
/proc/reservation_turf_is_queued_for_explosion(turf/target)
	return SSexplosions && ((target in SSexplosions.lowturf) \
		|| (target in SSexplosions.medturf) \
		|| (target in SSexplosions.highturf) \
		|| (target in SSexplosions.flameturf) \
		|| (target in SSexplosions.throwturf) \
		|| (target in SSexplosions.held_throwturf))

/// Allocation-free comparison against the exact type-owned security state of an already type-checked turf. Air is
/// intentionally validated by representation, not by evolving temperature or mole values: space must point at the
/// shared immutable vacuum mixture, while configured planetary sky owns one ordinary turf mixture.
/proc/reservation_turf_type_physics_is_canonical(turf/target, expected_type)
	if(!target || !ispath(expected_type, /turf) || target.type != expected_type)
		return FALSE
	var/expected_directional_opacity = initial(target.opacity) ? ALL_CARDINALS : initial(target.directional_opacity)
	if(target.density != initial(target.density) \
		|| target.opacity != initial(target.opacity) \
		|| target.directional_opacity != expected_directional_opacity \
		|| !isnull(target.opacity_sources) \
		|| target.pass_flags_self != initial(target.pass_flags_self) \
		|| target.pathing_pass_method != initial(target.pathing_pass_method) \
		|| target.explosive_resistance != initial(target.explosive_resistance) \
		|| target.inherent_explosive_resistance != initial(target.inherent_explosive_resistance) \
		|| target.resistance_flags != initial(target.resistance_flags) \
		|| target.rust_resistance != initial(target.rust_resistance) \
		|| target.rad_insulation != initial(target.rad_insulation) \
		|| target.init_air != initial(target.init_air) \
		|| target.initial_gas_mix != initial(target.initial_gas_mix) \
		|| target.force_no_gravity != initial(target.force_no_gravity) \
		|| target.rcd_memory != initial(target.rcd_memory) \
		|| target.explosion_throw_details != initial(target.explosion_throw_details) \
		|| target.lattice_underneath != initial(target.lattice_underneath) \
		|| target.liquids != initial(target.liquids) \
		|| target.lgroup != initial(target.lgroup) \
		|| reservation_turf_is_queued_for_explosion(target))
		return FALSE
	if(!ispath(expected_type, /turf/open))
		return TRUE
	var/turf/open/open_target = target
	if(open_target.planetary_atmos != initial(open_target.planetary_atmos) \
		|| open_target.pollution != initial(open_target.pollution) \
		|| open_target.active_hotspot != initial(open_target.active_hotspot))
		return FALSE
	if(ispath(expected_type, /turf/open/space))
		return open_target.air == /turf/open/space::space_gas
	if(initial(open_target.planetary_atmos))
		return open_target.air && !QDELETED(open_target.air) && open_target.air.type == /datum/gas_mixture/turf
	return TRUE

/// Exact O(1) physical contract shared by mapping-pool publication and secure apartment allocation/release. Area
/// index cardinality is validated once per affected z by the mapping transaction; this helper never scans area lists.
/proc/reservation_turf_matches_canonical_physics(
	turf/target,
	expected_type,
	expected_baseturfs,
	area/expected_area,
	expected_turf_flags,
	expected_blocks_air,
)
	return target \
		&& target.type == expected_type \
		&& reservation_baseturfs_equal(target.baseturfs, expected_baseturfs) \
		&& target.loc == expected_area \
		&& target.turf_flags == expected_turf_flags \
		&& target.blocks_air == expected_blocks_air \
		&& reservation_turf_type_physics_is_canonical(target, expected_type)

/// Root reservation procs are overridable without changing their TG definitions. The module owns the complete
/// awaited/guarded release contract; secure allocation opts in before the historical implementation can mutate.
/datum/turf_reservation/Release(await = FALSE, datum/turf_empty_guard/clear_guard)
	return release_apartment_guarded_reservation(await, clear_guard)

/datum/turf_reservation/reserve(width, height, z_size, z_reservation)
	if(requires_server_release_clear_guard())
		return reserve_secure(width, height, z_size, z_reservation)
	return ..(width, height, z_size, z_reservation)

/// Null inner buckets are lazy empty lists; a non-null scalar is corrupt evidence, never proof of absence.
/proc/reservation_area_buckets_are_well_formed(area/target, z_level)
	if(!target || !islist(target.turfs_by_zlevel) || !islist(target.turfs_to_uncontain_by_zlevel))
		return FALSE
	var/area_index = length(target.turfs_by_zlevel) >= z_level ? target.turfs_by_zlevel[z_level] : null
	var/pending_removals = length(target.turfs_to_uncontain_by_zlevel) >= z_level ? target.turfs_to_uncontain_by_zlevel[z_level] : null
	return (isnull(area_index) || islist(area_index)) && (isnull(pending_removals) || islist(pending_removals))

/// Batch area-index verifier. Expected values are exact raw-list occurrence counts (zero or one); pending-removal
/// occurrences are always forbidden. Each affected area/z list is scanned once, never once per reservation turf.
/proc/reservation_turf_area_index_expectations_are_exact(
	list/expected_counts_by_turf,
	area/expected_area,
)
	if(!islist(expected_counts_by_turf) || !length(expected_counts_by_turf) || !expected_area)
		return FALSE
	var/list/expectations_by_z = list()
	var/list/seen_turfs = list()
	for(var/turf/target as anything in expected_counts_by_turf)
		var/expected_count = expected_counts_by_turf[target]
		if(!target || seen_turfs[target] || (expected_count != 0 && expected_count != 1) \
			|| (expected_count == 1 && target.loc != expected_area) \
			|| (expected_count == 0 && target.loc == expected_area))
			return FALSE
		seen_turfs[target] = TRUE
		var/z_key = "[target.z]"
		var/list/on_z = expectations_by_z[z_key]
		if(!on_z)
			on_z = list()
			expectations_by_z[z_key] = on_z
		on_z[target] = expected_count
	if(length(seen_turfs) != length(expected_counts_by_turf))
		return FALSE
	var/list/index_counts = list()
	var/list/pending_counts = list()
	for(var/z_key in expectations_by_z)
		var/z_level = text2num("[z_key]")
		if(!reservation_area_buckets_are_well_formed(expected_area, z_level))
			return FALSE
		var/list/on_z = expectations_by_z[z_key]
		var/list/area_index = length(expected_area.turfs_by_zlevel) >= z_level \
			? expected_area.turfs_by_zlevel[z_level] \
			: null
		if(islist(area_index))
			for(var/indexed_turf as anything in area_index)
				if(!isnull(on_z[indexed_turf]))
					index_counts[indexed_turf] = (index_counts[indexed_turf] || 0) + 1
		var/list/pending_removals = length(expected_area.turfs_to_uncontain_by_zlevel) >= z_level \
			? expected_area.turfs_to_uncontain_by_zlevel[z_level] \
			: null
		if(islist(pending_removals))
			for(var/pending_turf as anything in pending_removals)
				if(!isnull(on_z[pending_turf]))
					pending_counts[pending_turf] = (pending_counts[pending_turf] || 0) + 1
	for(var/turf/target as anything in expected_counts_by_turf)
		if((index_counts[target] || 0) != expected_counts_by_turf[target] \
			|| (pending_counts[target] || 0) != 0)
			return FALSE
	return TRUE

/// Scrubs only known scalar/queue carryovers which ChangeTurf() deliberately transfers. Complex liquid, pollution,
/// hotspot, and opacity-source residue is never destroyed here: its presence fails closed, avoiding another callback
/// surface inside the fence. RESERVATION_TURF marks the coordinate withheld until its owner publishes it; cordon
/// additionally retains its type-owned NOJAUNT security bit.
/proc/canonicalize_reservation_turf_before_callbacks(turf/target)
	if(!target)
		return FALSE
	if(SSexplosions)
		SSexplosions.wipe_turf(target)
	target.turf_flags = istype(target, /turf/cordon) \
		? (initial(target.turf_flags) | RESERVATION_TURF) \
		: RESERVATION_TURF
	target.blocks_air = TRUE
	target.density = initial(target.density)
	target.opacity = initial(target.opacity)
	target.directional_opacity = initial(target.opacity) ? ALL_CARDINALS : initial(target.directional_opacity)
	target.pass_flags_self = initial(target.pass_flags_self)
	target.pathing_pass_method = initial(target.pathing_pass_method)
	target.explosive_resistance = initial(target.explosive_resistance)
	target.inherent_explosive_resistance = initial(target.inherent_explosive_resistance)
	target.resistance_flags = initial(target.resistance_flags)
	target.rust_resistance = initial(target.rust_resistance)
	target.rad_insulation = initial(target.rad_insulation)
	target.init_air = initial(target.init_air)
	target.initial_gas_mix = initial(target.initial_gas_mix)
	target.force_no_gravity = initial(target.force_no_gravity)
	target.rcd_memory = initial(target.rcd_memory)
	// APHELION EDIT ADDITION START - remove inherited planetary-atmos state at the guarded pool boundary.
	if(isopenturf(target))
		var/turf/open/open_target = target
		open_target.planetary_atmos = initial(open_target.planetary_atmos)
	// APHELION EDIT ADDITION END
	target.explosion_throw_details = initial(target.explosion_throw_details)
	target.lattice_underneath = initial(target.lattice_underneath)
	return reservation_turf_type_physics_is_canonical(target, target.type) ? TRUE : FALSE

/// Ordered identity/value equality for reservation metadata lists. These lists are numeric sequences; accepting a
/// set-equivalent reorder would let callbacks redirect later layer and boundary work.
/proc/reservation_ordered_list_is_exact(list/observed, list/expected)
	if(!islist(observed) || !islist(expected) || length(observed) != length(expected))
		return FALSE
	for(var/index in 1 to length(expected))
		if(observed[index] != expected[index])
			return FALSE
	return TRUE

/// Captures every exact ignored identity turf.empty() deliberately preserves, together with its exact parent. A
/// direct-root-only snapshot is insufficient: a callback could substitute a new ignored landmark beneath an
/// original ignored root and the type-filtered canonical scan would otherwise accept it.
/proc/capture_reservation_ignored_roots(list/turf/footprint)
	if(!islist(footprint))
		return null
	var/static/list/ignored_pool_contents = typecacheof(list(/mob/dead, /obj/effect/landmark, /obj/docking_port))
	var/list/by_turf = list()
	var/list/footprint_lookup = list()
	for(var/turf/target as anything in footprint)
		if(!isturf(target) || footprint_lookup[target])
			return null
		footprint_lookup[target] = TRUE
	for(var/turf/target as anything in footprint)
		if(!target || !isnull(by_turf[target]))
			return null
		var/list/ignored_graph = list()
		var/list/processing = list(target)
		var/list/visited = list()
		var/index = 0
		while(index < length(processing))
			var/atom/current = processing[++index]
			if(!current || visited[current])
				return null
			visited[current] = TRUE
			if(current != target)
				if(!ismovable(current))
					return null
				var/atom/movable/current_movable = current
				if(ignored_pool_contents[current_movable.type])
					ignored_graph[current_movable] = current_movable.loc
			for(var/atom/movable/child as anything in current.contents)
				// BYOND enumerates a multi-tile root on overlapping turfs. Its exact primary must belong to this
				// frozen footprint; only that primary traversal may seal the root's ignored descendants.
				if(child && child.loc != current && current == target && isobj(child) \
					&& is_multi_tile_object(child) && isturf(child.loc) && footprint_lookup[child.loc])
					continue
				if(!child || child.loc != current)
					return null
				processing += child
		by_turf[target] = ignored_graph
	return by_turf

/// Freezes the physical fields which an intentionally skipped fill-inset coordinate must preserve until its
/// caller's template replaces it. It also detects plan drift across allocator yields before publication.
/proc/capture_reservation_turf_states(list/turf/footprint)
	if(!islist(footprint))
		return null
	var/list/by_turf = list()
	for(var/turf/target as anything in footprint)
		if(!target || !isnull(by_turf[target]))
			return null
		by_turf[target] = list(
			"type" = target.type,
			"baseturfs" = islist(target.baseturfs) ? target.baseturfs.Copy() : target.baseturfs,
			"area" = target.loc,
			"blocks_air" = target.blocks_air,
		)
	return by_turf

/// Verifies the complete ignored identity/parent graph. Any non-ignored residue, missing ignored identity, newly
/// inserted same-type identity, parent substitution, duplicate traversal, or containment cycle is rejected.
/proc/reservation_ignored_roots_are_exact(turf/target, list/expected_ignored_roots)
	if(!target || !islist(expected_ignored_roots))
		return FALSE
	var/static/list/ignored_pool_contents = typecacheof(list(/mob/dead, /obj/effect/landmark, /obj/docking_port))
	var/list/processing = list(target)
	var/list/visited = list()
	var/ignored_count = 0
	var/index = 0
	while(index < length(processing))
		var/atom/current = processing[++index]
		if(!current || visited[current])
			return FALSE
		visited[current] = TRUE
		if(current != target)
			if(!ismovable(current))
				return FALSE
			var/atom/movable/current_movable = current
			if(!ignored_pool_contents[current_movable.type] \
				|| isnull(expected_ignored_roots[current_movable]) \
				|| expected_ignored_roots[current_movable] != current_movable.loc)
				return FALSE
			ignored_count++
		for(var/atom/movable/child as anything in current.contents)
			if(!child || child.loc != current)
				return FALSE
			processing += child
	if(ignored_count != length(expected_ignored_roots))
		return FALSE
	for(var/atom/movable/expected as anything in expected_ignored_roots)
		if(!expected || QDELETED(expected) || !visited[expected] \
			|| !ignored_pool_contents[expected.type] \
			|| expected_ignored_roots[expected] != expected.loc)
			return FALSE
	return TRUE

/// Reauthenticates the exact reservation datum and its global publication after any yielding/callback-capable phase.
/datum/turf_reservation/proc/secure_allocation_is_current()
	return secure_allocation_in_progress && !secure_allocation_cancelled && !QDELETED(src) \
		&& SSmapping && islist(SSmapping.turf_reservations) && (src in SSmapping.turf_reservations)

/// Verifies that callbacks have not changed any part of the frozen claim during an atomic guarded release.
/datum/turf_reservation/proc/release_claim_is_intact(list/turf/frozen_union)
	if(!SSmapping || !islist(SSmapping.turf_reservations) || !(src in SSmapping.turf_reservations) \
		|| !islist(frozen_union) || !islist(reserved_turfs) || !islist(cordon_turfs) \
		|| length(frozen_union) != length(reserved_turfs) + length(cordon_turfs))
		return FALSE
	var/list/frozen_lookup = list()
	for(var/frozen_entry as anything in frozen_union)
		if(!isturf(frozen_entry) || frozen_lookup[frozen_entry])
			return FALSE
		frozen_lookup[frozen_entry] = TRUE
	var/list/current_lookup = list()
	var/list/claim_lookup_by_z = list()
	for(var/list/claim_part as anything in list(reserved_turfs, cordon_turfs))
		for(var/claimed_entry as anything in claim_part)
			if(!isturf(claimed_entry) || !frozen_lookup[claimed_entry] || current_lookup[claimed_entry])
				return FALSE
			var/turf/claimed_turf = claimed_entry
			if(SSmapping.used_turfs[claimed_turf] != src \
				|| !(claimed_turf.turf_flags & RESERVATION_TURF) \
				|| (claimed_turf.turf_flags & UNUSED_RESERVATION_TURF))
				return FALSE
			current_lookup[claimed_turf] = TRUE
			var/z_key = "[claimed_turf.z]"
			var/list/on_z = claim_lookup_by_z[z_key]
			if(!on_z)
				on_z = list()
				claim_lookup_by_z[z_key] = on_z
			on_z[claimed_turf] = TRUE
	if(length(current_lookup) != length(frozen_lookup))
		return FALSE
	// Scan each relevant pool once. `turf in unused_on_z` for every claim member is claim_size * pool_size.
	for(var/z_key in claim_lookup_by_z)
		var/list/unused_on_z = SSmapping.unused_turfs[z_key]
		if(!islist(unused_on_z))
			return FALSE
		var/list/on_z = claim_lookup_by_z[z_key]
		for(var/turf/unused_turf as anything in unused_on_z)
			if(on_z[unused_turf])
				return FALSE
	return TRUE

/// Freezes all reservation-owned metadata which release callbacks and guard disposal must not replace or reorder.
/// The mapping registry itself is authenticated separately by release_claim_is_intact().
/datum/turf_reservation/proc/capture_guarded_release_metadata()
	var/list/snapshot = list(
		"width" = width,
		"height" = height,
		"z_size" = z_size,
		"turf_type" = turf_type,
		"turf_type_is_baseturf" = turf_type_is_baseturf,
		"fill_inset" = fill_inset,
		"pre_cordon_distance" = pre_cordon_distance,
	)
	snapshot["reserved_identity"] = reserved_turfs
	snapshot["reserved_values"] = reserved_turfs.Copy()
	snapshot["cordon_identity"] = cordon_turfs
	snapshot["cordon_values"] = cordon_turfs.Copy()
	snapshot["pre_cordon_identity"] = pre_cordon_turfs
	snapshot["pre_cordon_values"] = pre_cordon_turfs.Copy()
	snapshot["bottom_left_identity"] = bottom_left_turfs
	snapshot["bottom_left_values"] = bottom_left_turfs.Copy()
	snapshot["top_right_identity"] = top_right_turfs
	snapshot["top_right_values"] = top_right_turfs.Copy()
	return snapshot

/// Exact scalar, list-identity, and ordered-list validation for a live guarded release.
/datum/turf_reservation/proc/guarded_release_metadata_is_exact(list/snapshot)
	return islist(snapshot) \
		&& width == snapshot["width"] && height == snapshot["height"] && z_size == snapshot["z_size"] \
		&& turf_type == snapshot["turf_type"] \
		&& turf_type_is_baseturf == snapshot["turf_type_is_baseturf"] \
		&& fill_inset == snapshot["fill_inset"] \
		&& pre_cordon_distance == snapshot["pre_cordon_distance"] \
		&& reserved_turfs == snapshot["reserved_identity"] \
		&& reservation_ordered_list_is_exact(reserved_turfs, snapshot["reserved_values"]) \
		&& cordon_turfs == snapshot["cordon_identity"] \
		&& reservation_ordered_list_is_exact(cordon_turfs, snapshot["cordon_values"]) \
		&& pre_cordon_turfs == snapshot["pre_cordon_identity"] \
		&& reservation_ordered_list_is_exact(pre_cordon_turfs, snapshot["pre_cordon_values"]) \
		&& bottom_left_turfs == snapshot["bottom_left_identity"] \
		&& reservation_ordered_list_is_exact(bottom_left_turfs, snapshot["bottom_left_values"]) \
		&& top_right_turfs == snapshot["top_right_identity"] \
		&& reservation_ordered_list_is_exact(top_right_turfs, snapshot["top_right_values"])

/// Restores the exact trusted metadata identities after a post-retirement callback. This does not make the release
/// successful; it only leaves the reclaimed used claim coherent for explicit quarantined recovery.
/datum/turf_reservation/proc/restore_guarded_release_metadata(list/snapshot)
	if(!islist(snapshot))
		return FALSE
	width = snapshot["width"]
	height = snapshot["height"]
	z_size = snapshot["z_size"]
	turf_type = snapshot["turf_type"]
	turf_type_is_baseturf = snapshot["turf_type_is_baseturf"]
	fill_inset = snapshot["fill_inset"]
	pre_cordon_distance = snapshot["pre_cordon_distance"]
	reserved_turfs = snapshot["reserved_identity"]
	reserved_turfs.Cut()
	reserved_turfs += snapshot["reserved_values"]
	cordon_turfs = snapshot["cordon_identity"]
	cordon_turfs.Cut()
	cordon_turfs += snapshot["cordon_values"]
	pre_cordon_turfs = snapshot["pre_cordon_identity"]
	pre_cordon_turfs.Cut()
	pre_cordon_turfs += snapshot["pre_cordon_values"]
	bottom_left_turfs = snapshot["bottom_left_identity"]
	bottom_left_turfs.Cut()
	bottom_left_turfs += snapshot["bottom_left_values"]
	top_right_turfs = snapshot["top_right_identity"]
	top_right_turfs.Cut()
	top_right_turfs += snapshot["top_right_values"]
	return guarded_release_metadata_is_exact(snapshot)

/// Restores only this exact datum's pre-existing registry membership. Never replaces the shared registry list.
/datum/turf_reservation/proc/restore_reservation_registry_membership()
	if(!SSmapping || !islist(SSmapping.turf_reservations))
		return FALSE
	SSmapping.turf_reservations |= src
	return src in SSmapping.turf_reservations

/// Exact physical and pool-publication postcondition for a guarded release. The reservation lists remain frozen
/// until the published form has also passed this check, which makes publication rollback a no-callback operation.
/datum/turf_reservation/proc/release_union_is_canonical(
	list/turf/frozen_union,
	list/ignored_roots_by_turf,
	published_as_unused = FALSE,
)
	if(!islist(frozen_union) || !length(frozen_union) || !islist(ignored_roots_by_turf) \
		|| length(ignored_roots_by_turf) != length(frozen_union))
		return FALSE
	var/area/world_area = GLOB.areas_by_type[world.area]
	if(!world_area || !islist(world_area.turfs_by_zlevel) || !islist(world_area.turfs_to_uncontain_by_zlevel))
		return FALSE
	var/list/union_lookup = list()
	var/list/union_by_z = list()
	var/list/z_numbers = list()
	for(var/turf/target as anything in frozen_union)
		var/list/expected_ignored_roots = ignored_roots_by_turf[target]
		if(!target || union_lookup[target] || !islist(expected_ignored_roots) \
			|| !reservation_turf_matches_canonical_physics( \
				target, \
				/turf/open/space, \
				RESERVED_TURF_TYPE, \
				world_area, \
				published_as_unused ? UNUSED_RESERVATION_TURF : RESERVATION_TURF, \
				TRUE, \
			) \
			|| (published_as_unused ? !!SSmapping.used_turfs[target] : SSmapping.used_turfs[target] != src) \
			|| !reservation_ignored_roots_are_exact(target, expected_ignored_roots))
			return FALSE
		union_lookup[target] = TRUE
		var/z_key = "[target.z]"
		var/list/on_z = union_by_z[z_key]
		if(!on_z)
			on_z = list()
			union_by_z[z_key] = on_z
			z_numbers[z_key] = target.z
		on_z[target] = TRUE
	var/list/pool_counts = list()
	var/list/world_area_counts = list()
	var/list/world_pending_counts = list()
	for(var/z_key in union_by_z)
		var/list/unused_on_z = SSmapping.unused_turfs[z_key]
		var/z_number = z_numbers[z_key]
		var/list/world_turfs_on_z = length(world_area.turfs_by_zlevel) >= z_number \
			? world_area.turfs_by_zlevel[z_number] \
			: null
		var/list/world_pending_on_z = length(world_area.turfs_to_uncontain_by_zlevel) >= z_number \
			? world_area.turfs_to_uncontain_by_zlevel[z_number] \
			: null
		// APHELION EDIT ADDITION START - a lazily absent pending-removal list is the canonical empty queue.
		if(!islist(unused_on_z) || !islist(world_turfs_on_z) || (!isnull(world_pending_on_z) && !islist(world_pending_on_z)))
			return FALSE
		// APHELION EDIT ADDITION END
		var/list/on_z = union_by_z[z_key]
		for(var/turf/unused_turf as anything in unused_on_z)
			if(on_z[unused_turf])
				pool_counts[unused_turf] = (pool_counts[unused_turf] || 0) + 1
		for(var/turf/world_turf as anything in world_turfs_on_z)
			if(on_z[world_turf])
				world_area_counts[world_turf] = (world_area_counts[world_turf] || 0) + 1
		for(var/turf/pending_turf as anything in world_pending_on_z)
			if(on_z[pending_turf])
				world_pending_counts[pending_turf] = (world_pending_counts[pending_turf] || 0) + 1
	for(var/turf/target as anything in frozen_union)
		if((pool_counts[target] || 0) != (published_as_unused ? 1 : 0) \
			|| (world_area_counts[target] || 0) != 1 \
			|| (world_pending_counts[target] || 0) != 0)
			return FALSE
	// APHELION EDIT ADDITION START - released cordons must not poison a future allocator's exact absence check.
	var/area/misc/cordon/cordon_area = GLOB.areas_by_type[/area/misc/cordon]
	if(cordon_area)
		var/list/cordon_absence = list()
		for(var/turf/target as anything in frozen_union)
			cordon_absence[target] = 0
		if(!reservation_turf_area_index_expectations_are_exact(cordon_absence, cordon_area))
			return FALSE
	// APHELION EDIT ADDITION END
	return TRUE

/// Reclaims a publication attempt without callbacks. The frozen reservation lists were deliberately not cleared,
/// so restoring the two mapping indexes and exact reservation flag is sufficient to withhold the whole union.
/datum/turf_reservation/proc/rollback_guarded_release_publication(list/turf/frozen_union)
	for(var/turf/target as anything in frozen_union)
		var/list/unused_on_z = SSmapping.unused_turfs["[target.z]"]
		if(islist(unused_on_z))
			unused_on_z -= target
		SSmapping.used_turfs[target] = src
		target.turf_flags = RESERVATION_TURF
	return release_claim_is_intact(frozen_union)

/// Publishes, validates, and retires one guarded release without yielding. Until every reusable-pool postcondition
/// passes, the barrier remains active; a failed retirement always rolls the publication back before returning.
/datum/turf_reservation/proc/commit_guarded_release_publication(
	list/turf/frozen_union,
	list/ignored_roots_by_turf,
	list/metadata_snapshot,
	datum/turf_empty_guard/clear_guard,
	require_secure_authority = FALSE,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(release_cancelled || !release_in_progress || !guarded_release_metadata_is_exact(metadata_snapshot) \
		|| !release_claim_is_intact(frozen_union) \
		|| (require_secure_authority && clear_guard?.is_secure_transaction_authority(frozen_union) != TRUE) \
		|| clear_guard.footprint_is_ready(frozen_union) != TRUE \
		|| !release_union_is_canonical(frozen_union, ignored_roots_by_turf, FALSE))
		return FALSE
	var/list/released_by_z = list()
	for(var/turf/released_turf as anything in frozen_union)
		released_turf.turf_flags = UNUSED_RESERVATION_TURF
		SSmapping.used_turfs -= released_turf
		var/z_key = "[released_turf.z]"
		var/list/on_z = released_by_z[z_key]
		if(!on_z)
			on_z = list()
			released_by_z[z_key] = on_z
		on_z += released_turf
	for(var/z_key in released_by_z)
		LAZYINITLIST(SSmapping.unused_turfs[z_key])
		var/list/unused_on_z = SSmapping.unused_turfs[z_key]
		var/list/on_z = released_by_z[z_key]
		var/old_unused_count = length(unused_on_z)
		unused_on_z += on_z
		if(length(unused_on_z) != old_unused_count + length(on_z))
			rollback_guarded_release_publication(frozen_union)
			return FALSE
	if(release_cancelled || !release_in_progress || !guarded_release_metadata_is_exact(metadata_snapshot) \
		|| !release_union_is_canonical(frozen_union, ignored_roots_by_turf, TRUE) \
		|| clear_guard.retire_after_success(frozen_union) != TRUE)
		rollback_guarded_release_publication(frozen_union)
		return FALSE
	if(release_cancelled || !release_in_progress || !guarded_release_metadata_is_exact(metadata_snapshot) \
		|| !release_union_is_canonical(frozen_union, ignored_roots_by_turf, TRUE))
		rollback_guarded_release_publication(frozen_union)
		return FALSE
	return TRUE

/// Recovers from authority loss after publication began. Rollback and metadata restoration are repeated around
/// guard disposal/factory calls because either can invoke hostile callbacks. The allocation factory is a fallback
/// for quarantined secure subtypes whose ordinary release factory correctly refuses a second live release.
/datum/turf_reservation/proc/recover_guarded_release_authority(
	datum/turf_empty_guard/clear_guard,
	list/turf/frozen_union,
	list/metadata_snapshot,
)
	restore_guarded_release_metadata(metadata_snapshot)
	restore_reservation_registry_membership()
	rollback_guarded_release_publication(frozen_union)
	if(clear_guard && !QDELETED(clear_guard))
		qdel(clear_guard)
	restore_guarded_release_metadata(metadata_snapshot)
	restore_reservation_registry_membership()
	rollback_guarded_release_publication(frozen_union)
	var/datum/turf_empty_guard/recovery_guard = create_release_clear_guard(frozen_union.Copy())
	if(recovery_guard?.is_secure_transaction_authority(frozen_union) != TRUE)
		if(recovery_guard && !QDELETED(recovery_guard))
			qdel(recovery_guard)
		restore_guarded_release_metadata(metadata_snapshot)
		restore_reservation_registry_membership()
		rollback_guarded_release_publication(frozen_union)
		recovery_guard = create_allocation_clear_guard(list(), frozen_union.Copy())
	restore_guarded_release_metadata(metadata_snapshot)
	restore_reservation_registry_membership()
	rollback_guarded_release_publication(frozen_union)
	on_release_clear_failure(recovery_guard, TRUE)
	return recovery_guard?.is_secure_transaction_authority(frozen_union) == TRUE \
		&& release_claim_is_intact(frozen_union) \
		&& guarded_release_metadata_is_exact(metadata_snapshot)

/// The only safe deletion sequence for a live reservation: complete and verify physical release before qdel enters
/// Destroy(). Secure reservation Destroy implementations deliberately refuse to perform this yielding work themselves.
/proc/release_and_qdel_turf_reservation(
	datum/turf_reservation/reservation,
	datum/turf_empty_guard/clear_guard,
)
	if(!reservation || QDELETED(reservation) || reservation.Release(TRUE, clear_guard) != TRUE)
		return FALSE
	if(QDELETED(reservation))
		return TRUE
	if(length(reservation.reserved_turfs) || length(reservation.cordon_turfs) || reservation.release_in_progress)
		return FALSE
	qdel(reservation)
	return !!QDELETED(reservation)

/// Builds one immutable candidate layer without touching reservation fields, turf flags, or mapping ownership.
/// `planned_lookup` prevents a multi-layer reservation from selecting the same still-unused coordinate twice.
/datum/turf_reservation/proc/build_secure_reservation_layer_plan(
	candidate_width,
	candidate_height,
	zlevel,
	list/planned_lookup,
	list/available_lookup,
)
	if(!secure_allocation_target_type_is_admissible(turf_type) \
		|| candidate_width > world.maxx || candidate_height > world.maxy \
		|| candidate_width < 1 || candidate_height < 1)
		return null
	var/list/available_turfs = SSmapping.unused_turfs["[zlevel]"]
	if(!islist(available_turfs) || !islist(available_lookup))
		return null
	for(var/turf/bottom_left as anything in available_turfs)
		CHECK_TICK
		if(!bottom_left || !available_lookup[bottom_left] || planned_lookup[bottom_left] \
			|| bottom_left.turf_flags != UNUSED_RESERVATION_TURF \
			|| SSmapping.used_turfs[bottom_left] \
			|| !secure_pool_turf_is_admissible(bottom_left))
			continue
		if(bottom_left.x + candidate_width > world.maxx || bottom_left.y + candidate_height > world.maxy)
			continue
		var/turf/top_right = locate(
			bottom_left.x + candidate_width - 1,
			bottom_left.y + candidate_height - 1,
			bottom_left.z,
		)
		if(!top_right || !available_lookup[top_right] || planned_lookup[top_right] \
			|| top_right.turf_flags != UNUSED_RESERVATION_TURF \
			|| SSmapping.used_turfs[top_right] \
			|| !secure_pool_turf_is_admissible(top_right))
			continue
		var/list/turf/candidate_reserved = block(bottom_left, top_right)
		if(length(candidate_reserved) != candidate_width * candidate_height)
			continue
		var/candidate_valid = TRUE
		for(var/turf/candidate_turf as anything in candidate_reserved)
			if(!candidate_turf || planned_lookup[candidate_turf] \
				|| candidate_turf.turf_flags != UNUSED_RESERVATION_TURF \
				|| !available_lookup[candidate_turf] \
				|| SSmapping.used_turfs[candidate_turf] \
				|| !secure_pool_turf_is_admissible(candidate_turf))
				candidate_valid = FALSE
				break
		if(!candidate_valid || bottom_left.x < 2 || bottom_left.y < 2 \
			|| top_right.x > world.maxx - 2 || top_right.y > world.maxy - 2)
			continue
		var/list/turf/candidate_cordon = CORNER_OUTLINE(bottom_left, candidate_width, candidate_height)
		for(var/turf/cordon_turf as anything in candidate_cordon)
			if(!cordon_turf || planned_lookup[cordon_turf] \
				|| cordon_turf.turf_flags != UNUSED_RESERVATION_TURF \
				|| !available_lookup[cordon_turf] \
				|| SSmapping.used_turfs[cordon_turf] \
				|| !secure_pool_turf_is_admissible(cordon_turf))
				candidate_valid = FALSE
				break
		if(!candidate_valid)
			continue
		var/list/turf/candidate_pre_cordon = list()
		if(pre_cordon_distance)
			var/turf/offset_turf = locate(
				bottom_left.x + pre_cordon_distance,
				bottom_left.y + pre_cordon_distance,
				bottom_left.z,
			)
			candidate_pre_cordon |= CORNER_OUTLINE(
				offset_turf,
				candidate_width - pre_cordon_distance * 2,
				candidate_height - pre_cordon_distance * 2,
			)
		var/list/turf/candidate_union = candidate_reserved.Copy()
		candidate_union |= candidate_cordon
		if(length(candidate_union) != length(candidate_reserved) + length(candidate_cordon))
			continue
		return list(
			"bottom_left" = bottom_left,
			"top_right" = top_right,
			"reserved_turfs" = candidate_reserved,
			"cordon_turfs" = candidate_cordon,
			"pre_cordon_turfs" = candidate_pre_cordon,
			"union" = candidate_union,
		)
	return null

/// Plans every virtual layer before the first coordinate is claimed or cleared.
/datum/turf_reservation/proc/build_secure_reservation_plan(candidate_width, candidate_height, candidate_z_size, zlevel)
	if(!secure_allocation_target_type_is_admissible(turf_type))
		return null
	var/list/layer_plans = list()
	var/list/planned_lookup = list()
	var/list/turf/full_union = list()
	var/list/available_turfs = SSmapping.unused_turfs["[zlevel]"]
	if(!islist(available_turfs))
		return null
	var/list/available_lookup = list()
	for(var/turf/available_turf as anything in available_turfs)
		if(!available_turf || available_lookup[available_turf])
			return null
		available_lookup[available_turf] = TRUE
	for(var/layer_index in 1 to candidate_z_size)
		var/list/layer_plan = build_secure_reservation_layer_plan(
			candidate_width,
			candidate_height,
			zlevel,
			planned_lookup,
			available_lookup,
		)
		if(!islist(layer_plan))
			return null
		layer_plans += list(layer_plan)
		for(var/turf/planned_turf as anything in layer_plan["union"])
			planned_lookup[planned_turf] = TRUE
			full_union += planned_turf
	// Each layer search can yield. Recheck the whole union, including exact area indexes, before authenticating any
	// current state into the plan. Fill-inset members are deliberately part of this scan.
	if(!secure_reservation_plan_turfs_are_admissible(list("union" = full_union)))
		return null
	var/list/ignored_roots_by_turf = capture_reservation_ignored_roots(full_union)
	var/list/initial_states_by_turf = capture_reservation_turf_states(full_union)
	if(!islist(ignored_roots_by_turf) || !islist(initial_states_by_turf))
		return null
	return list(
		"layers" = layer_plans,
		"union" = full_union,
		"ignored_roots_by_turf" = ignored_roots_by_turf,
		"initial_states_by_turf" = initial_states_by_turf,
	)

/// Deeply freezes the plan and the exact metadata/configuration which publication is allowed to install. Factory
/// and publication overrides receive disposable copies; this private snapshot remains authoritative through every
/// callback-capable clear, guard retirement, disposal, and final completion check.
/datum/turf_reservation/proc/freeze_secure_reservation_plan(
	list/plan_bundle,
	candidate_width,
	candidate_height,
	candidate_z_size,
)
	if(!islist(plan_bundle))
		return null
	var/list/source_layers = plan_bundle["layers"]
	var/list/turf/source_union = plan_bundle["union"]
	var/list/source_ignored_roots = plan_bundle["ignored_roots_by_turf"]
	var/list/source_initial_states = plan_bundle["initial_states_by_turf"]
	if(!islist(source_layers) || !islist(source_union) || !length(source_union) \
		|| !islist(source_ignored_roots) || !islist(source_initial_states))
		return null
	var/list/frozen_layers = list()
	var/list/turf/expected_reserved = list()
	var/list/turf/expected_cordon = list()
	var/list/turf/expected_pre_cordon = list()
	var/list/turf/expected_bottom_left = list()
	var/list/turf/expected_top_right = list()
	for(var/list/source_layer as anything in source_layers)
		var/list/turf/source_reserved = source_layer?["reserved_turfs"]
		var/list/turf/source_cordon = source_layer?["cordon_turfs"]
		var/list/turf/source_pre_cordon = source_layer?["pre_cordon_turfs"]
		var/list/turf/source_layer_union = source_layer?["union"]
		var/turf/source_bottom_left = source_layer?["bottom_left"]
		var/turf/source_top_right = source_layer?["top_right"]
		if(!source_bottom_left || !source_top_right || !islist(source_reserved) || !islist(source_cordon) \
			|| !islist(source_pre_cordon) || !islist(source_layer_union))
			return null
		var/list/frozen_layer = list(
			"bottom_left" = source_bottom_left,
			"top_right" = source_top_right,
		)
		frozen_layer["reserved_turfs"] = source_reserved.Copy()
		frozen_layer["cordon_turfs"] = source_cordon.Copy()
		frozen_layer["pre_cordon_turfs"] = source_pre_cordon.Copy()
		frozen_layer["union"] = source_layer_union.Copy()
		frozen_layers += list(frozen_layer)
		expected_reserved += source_reserved
		expected_cordon += source_cordon
		expected_pre_cordon |= source_pre_cordon
		expected_bottom_left += source_bottom_left
		expected_top_right += source_top_right
	var/list/frozen_ignored_roots = list()
	var/list/frozen_initial_states = list()
	for(var/turf/target as anything in source_union)
		var/list/source_ignored_graph = source_ignored_roots[target]
		var/list/source_initial_state = source_initial_states[target]
		if(!target || !islist(source_ignored_graph) || !islist(source_initial_state) \
			|| !isnull(frozen_ignored_roots[target]) || !isnull(frozen_initial_states[target]))
			return null
		frozen_ignored_roots[target] = source_ignored_graph.Copy()
		var/list/frozen_initial_state = source_initial_state.Copy()
		var/list/source_baseturfs = source_initial_state["baseturfs"]
		if(islist(source_baseturfs))
			frozen_initial_state["baseturfs"] = source_baseturfs.Copy()
		frozen_initial_states[target] = frozen_initial_state
	var/list/snapshot = list(
		"candidate_width" = candidate_width,
		"candidate_height" = candidate_height,
		"candidate_z_size" = candidate_z_size,
		"initial_width" = width,
		"initial_height" = height,
		"initial_z_size" = z_size,
		"turf_type" = turf_type,
		"turf_type_is_baseturf" = turf_type_is_baseturf,
		"fill_inset" = fill_inset,
		"pre_cordon_distance" = pre_cordon_distance,
	)
	snapshot["layers"] = frozen_layers
	snapshot["union"] = source_union.Copy()
	snapshot["ignored_roots_by_turf"] = frozen_ignored_roots
	snapshot["initial_states_by_turf"] = frozen_initial_states
	snapshot["reserved_identity"] = reserved_turfs
	snapshot["expected_reserved"] = expected_reserved
	snapshot["cordon_identity"] = cordon_turfs
	snapshot["expected_cordon"] = expected_cordon
	snapshot["pre_cordon_identity"] = pre_cordon_turfs
	snapshot["expected_pre_cordon"] = expected_pre_cordon
	snapshot["bottom_left_identity"] = bottom_left_turfs
	snapshot["expected_bottom_left"] = expected_bottom_left
	snapshot["top_right_identity"] = top_right_turfs
	snapshot["expected_top_right"] = expected_top_right
	return snapshot

/// Makes a disposable plan copy for overridable factory/publication seams without exposing the authoritative
/// snapshot's nested lists to them.
/proc/copy_secure_reservation_operation_plan(list/plan_snapshot)
	if(!islist(plan_snapshot))
		return null
	var/list/copied_layers = list()
	for(var/list/source_layer as anything in plan_snapshot["layers"])
		if(!islist(source_layer))
			return null
		var/list/copied_layer = list(
			"bottom_left" = source_layer["bottom_left"],
			"top_right" = source_layer["top_right"],
		)
		for(var/list_key in list("reserved_turfs", "cordon_turfs", "pre_cordon_turfs", "union"))
			var/list/source_values = source_layer[list_key]
			if(!islist(source_values))
				return null
			copied_layer[list_key] = source_values.Copy()
		copied_layers += list(copied_layer)
	var/list/copy = list()
	copy["layers"] = copied_layers
	var/list/source_union = plan_snapshot["union"]
	if(!islist(source_union))
		return null
	copy["union"] = source_union.Copy()
	return copy

/datum/turf_reservation/proc/secure_allocation_configuration_is_exact(list/plan_snapshot)
	return islist(plan_snapshot) \
		&& turf_type == plan_snapshot["turf_type"] \
		&& turf_type_is_baseturf == plan_snapshot["turf_type_is_baseturf"] \
		&& fill_inset == plan_snapshot["fill_inset"] \
		&& pre_cordon_distance == plan_snapshot["pre_cordon_distance"]

/// Checks the original empty metadata containers immediately before publication. Identity replacement is rejected
/// even when a hostile callback supplied a new, equally empty list.
/datum/turf_reservation/proc/secure_allocation_prepublication_metadata_is_exact(list/plan_snapshot)
	return secure_allocation_configuration_is_exact(plan_snapshot) \
		&& width == plan_snapshot["initial_width"] \
		&& height == plan_snapshot["initial_height"] \
		&& z_size == plan_snapshot["initial_z_size"] \
		&& reserved_turfs == plan_snapshot["reserved_identity"] && !length(reserved_turfs) \
		&& cordon_turfs == plan_snapshot["cordon_identity"] && !length(cordon_turfs) \
		&& pre_cordon_turfs == plan_snapshot["pre_cordon_identity"] && !length(pre_cordon_turfs) \
		&& bottom_left_turfs == plan_snapshot["bottom_left_identity"] && !length(bottom_left_turfs) \
		&& top_right_turfs == plan_snapshot["top_right_identity"] && !length(top_right_turfs)

/// Exact post-publication metadata contract, including list identity and order rather than set equivalence.
/datum/turf_reservation/proc/secure_allocation_metadata_is_exact(list/plan_snapshot)
	return secure_allocation_configuration_is_exact(plan_snapshot) \
		&& width == plan_snapshot["candidate_width"] \
		&& height == plan_snapshot["candidate_height"] \
		&& z_size == plan_snapshot["candidate_z_size"] \
		&& reserved_turfs == plan_snapshot["reserved_identity"] \
		&& reservation_ordered_list_is_exact(reserved_turfs, plan_snapshot["expected_reserved"]) \
		&& cordon_turfs == plan_snapshot["cordon_identity"] \
		&& reservation_ordered_list_is_exact(cordon_turfs, plan_snapshot["expected_cordon"]) \
		&& pre_cordon_turfs == plan_snapshot["pre_cordon_identity"] \
		&& reservation_ordered_list_is_exact(pre_cordon_turfs, plan_snapshot["expected_pre_cordon"]) \
		&& bottom_left_turfs == plan_snapshot["bottom_left_identity"] \
		&& reservation_ordered_list_is_exact(bottom_left_turfs, plan_snapshot["expected_bottom_left"]) \
		&& top_right_turfs == plan_snapshot["top_right_identity"] \
		&& reservation_ordered_list_is_exact(top_right_turfs, plan_snapshot["expected_top_right"])

/// Restores the trusted published metadata snapshot before handing a failed claim to quarantine recovery.
/datum/turf_reservation/proc/restore_secure_allocation_metadata(list/plan_snapshot)
	if(!islist(plan_snapshot))
		return FALSE
	width = plan_snapshot["candidate_width"]
	height = plan_snapshot["candidate_height"]
	z_size = plan_snapshot["candidate_z_size"]
	turf_type = plan_snapshot["turf_type"]
	turf_type_is_baseturf = plan_snapshot["turf_type_is_baseturf"]
	fill_inset = plan_snapshot["fill_inset"]
	pre_cordon_distance = plan_snapshot["pre_cordon_distance"]
	reserved_turfs = plan_snapshot["reserved_identity"]
	reserved_turfs.Cut()
	reserved_turfs += plan_snapshot["expected_reserved"]
	cordon_turfs = plan_snapshot["cordon_identity"]
	cordon_turfs.Cut()
	cordon_turfs += plan_snapshot["expected_cordon"]
	pre_cordon_turfs = plan_snapshot["pre_cordon_identity"]
	pre_cordon_turfs.Cut()
	pre_cordon_turfs += plan_snapshot["expected_pre_cordon"]
	bottom_left_turfs = plan_snapshot["bottom_left_identity"]
	bottom_left_turfs.Cut()
	bottom_left_turfs += plan_snapshot["expected_bottom_left"]
	top_right_turfs = plan_snapshot["top_right_identity"]
	top_right_turfs.Cut()
	top_right_turfs += plan_snapshot["expected_top_right"]
	return secure_allocation_metadata_is_exact(plan_snapshot)

/// Restores the untouched prepublication form when a guard callback cancels before any coordinate is claimed.
/datum/turf_reservation/proc/restore_secure_allocation_prepublication_metadata(list/plan_snapshot)
	if(!islist(plan_snapshot))
		return FALSE
	width = plan_snapshot["initial_width"]
	height = plan_snapshot["initial_height"]
	z_size = plan_snapshot["initial_z_size"]
	turf_type = plan_snapshot["turf_type"]
	turf_type_is_baseturf = plan_snapshot["turf_type_is_baseturf"]
	fill_inset = plan_snapshot["fill_inset"]
	pre_cordon_distance = plan_snapshot["pre_cordon_distance"]
	reserved_turfs = plan_snapshot["reserved_identity"]
	reserved_turfs.Cut()
	cordon_turfs = plan_snapshot["cordon_identity"]
	cordon_turfs.Cut()
	pre_cordon_turfs = plan_snapshot["pre_cordon_identity"]
	pre_cordon_turfs.Cut()
	bottom_left_turfs = plan_snapshot["bottom_left_identity"]
	bottom_left_turfs.Cut()
	top_right_turfs = plan_snapshot["top_right_identity"]
	top_right_turfs.Cut()
	return secure_allocation_prepublication_metadata_is_exact(plan_snapshot)

/// Revalidates a complete plan against the live allocator immediately before publication.
/datum/turf_reservation/proc/secure_reservation_plan_is_available(
	list/plan_bundle,
	candidate_width,
	candidate_height,
	candidate_z_size,
)
	if(!islist(plan_bundle) || !secure_allocation_target_type_is_admissible(turf_type))
		return FALSE
	var/list/layer_plans = plan_bundle["layers"]
	var/list/turf/full_union = plan_bundle["union"]
	var/list/ignored_roots_by_turf = plan_bundle["ignored_roots_by_turf"]
	var/list/initial_states_by_turf = plan_bundle["initial_states_by_turf"]
	if(!islist(layer_plans) || length(layer_plans) != candidate_z_size || !islist(full_union) || !length(full_union) \
		|| !islist(ignored_roots_by_turf) || length(ignored_roots_by_turf) != length(full_union) \
		|| !islist(initial_states_by_turf) || length(initial_states_by_turf) != length(full_union))
		return FALSE
	var/expected_union_count = 0
	var/list/seen_turfs = list()
	var/list/turf/expected_full_union = list()
	var/list/available_lookups_by_z = list()
	for(var/list/layer_plan as anything in layer_plans)
		var/turf/bottom_left = layer_plan["bottom_left"]
		var/turf/top_right = layer_plan["top_right"]
		var/list/turf/layer_reserved = layer_plan["reserved_turfs"]
		var/list/turf/layer_cordon = layer_plan["cordon_turfs"]
		var/list/turf/layer_pre_cordon = layer_plan["pre_cordon_turfs"]
		var/list/turf/layer_union = layer_plan["union"]
		if(!bottom_left || !top_right || !islist(layer_reserved) || !islist(layer_cordon) \
			|| !islist(layer_pre_cordon) || !islist(layer_union) \
			|| top_right.x - bottom_left.x + 1 != candidate_width \
			|| top_right.y - bottom_left.y + 1 != candidate_height \
			|| top_right.z != bottom_left.z \
			|| length(layer_reserved) != candidate_width * candidate_height \
			|| length(layer_union) != length(layer_reserved) + length(layer_cordon))
			return FALSE
		var/list/turf/expected_layer_union = layer_reserved.Copy()
		expected_layer_union += layer_cordon
		if(!reservation_ordered_list_is_exact(layer_union, expected_layer_union))
			return FALSE
		expected_union_count += length(layer_union)
		expected_full_union += layer_union
		for(var/turf/planned_turf as anything in layer_union)
			if(!planned_turf || seen_turfs[planned_turf])
				return FALSE
			var/z_key = "[planned_turf.z]"
			var/list/available_lookup = available_lookups_by_z[z_key]
			if(!available_lookup)
				var/list/unused_on_z = SSmapping.unused_turfs[z_key]
				if(!islist(unused_on_z))
					return FALSE
				available_lookup = list()
				for(var/turf/available_turf as anything in unused_on_z)
					if(!available_turf || available_lookup[available_turf])
						return FALSE
					available_lookup[available_turf] = TRUE
				available_lookups_by_z[z_key] = available_lookup
			var/list/expected_ignored_roots = ignored_roots_by_turf[planned_turf]
			var/list/initial_state = initial_states_by_turf[planned_turf]
			if(!islist(initial_state) \
				|| !secure_pool_turf_is_admissible(planned_turf) \
				|| planned_turf.type != initial_state["type"] \
				|| !reservation_baseturfs_equal(planned_turf.baseturfs, initial_state["baseturfs"]) \
				|| planned_turf.loc != initial_state["area"] \
				|| planned_turf.blocks_air != initial_state["blocks_air"] \
				|| planned_turf.turf_flags != UNUSED_RESERVATION_TURF \
				|| !available_lookup[planned_turf] \
				|| SSmapping.used_turfs[planned_turf] \
				|| !islist(expected_ignored_roots) \
				|| !reservation_ignored_roots_are_exact(planned_turf, expected_ignored_roots))
				return FALSE
			seen_turfs[planned_turf] = TRUE
	if(length(full_union) != expected_union_count || length(seen_turfs) != expected_union_count \
		|| !reservation_ordered_list_is_exact(full_union, expected_full_union))
		return FALSE
	var/list/full_union_lookup = list()
	for(var/turf/planned_turf as anything in full_union)
		if(!planned_turf || full_union_lookup[planned_turf] || !seen_turfs[planned_turf])
			return FALSE
		full_union_lookup[planned_turf] = TRUE
	return length(full_union_lookup) == expected_union_count

/// Atomically publishes every planned layer as one exact used-turf claim. No callback or CHECK_TICK runs here.
/datum/turf_reservation/proc/publish_secure_reservation_plan(
	list/plan_bundle,
	candidate_width,
	candidate_height,
	candidate_z_size,
)
	if(!secure_allocation_is_current() \
		|| length(reserved_turfs) || length(cordon_turfs) || length(pre_cordon_turfs) \
		|| length(bottom_left_turfs) || length(top_right_turfs))
		return FALSE
	var/list/layer_plans = plan_bundle["layers"]
	var/list/turf/full_union = plan_bundle["union"]
	src.width = candidate_width
	src.height = candidate_height
	src.z_size = candidate_z_size
	for(var/list/layer_plan as anything in layer_plans)
		reserved_turfs += layer_plan["reserved_turfs"]
		cordon_turfs += layer_plan["cordon_turfs"]
		pre_cordon_turfs |= layer_plan["pre_cordon_turfs"]
		bottom_left_turfs += layer_plan["bottom_left"]
		top_right_turfs += layer_plan["top_right"]
	drop_from_unused_turfs(full_union)
	for(var/turf/claimed_turf as anything in full_union)
		SSmapping.used_turfs[claimed_turf] = src
		claimed_turf.turf_flags = RESERVATION_TURF
	return TRUE

/// Exact phase-owned area assignment. District pools belong to their registered field area, not world.area.
/// Every expected area comes from the already authenticated initial plan, never from a callback's current loc.
/datum/turf_reservation/proc/secure_allocation_area_indices_are_canonical(list/plan_bundle, cordon_installed = FALSE)
	var/list/turf/full_union = plan_bundle?["union"]
	var/list/initial_states = plan_bundle?["initial_states_by_turf"]
	var/list/expected_cordon = plan_bundle?["expected_cordon"]
	var/area/world_area = GLOB.areas_by_type[world.area]
	var/area/misc/cordon/cordon_area = GLOB.areas_by_type[/area/misc/cordon]
	if(!islist(full_union) || !length(full_union) || !islist(initial_states) || !world_area \
		|| (cordon_installed && (!islist(expected_cordon) || !cordon_area)))
		return FALSE
	var/list/checked_areas = list(world_area)
	if(cordon_area)
		checked_areas |= cordon_area
	var/list/expected_areas = list()
	for(var/turf/target as anything in full_union)
		var/area/initial_area = initial_states[target]?["area"]
		if(!target || expected_areas[target] || !isarea(initial_area))
			return FALSE
		checked_areas |= initial_area
		expected_areas[target] = (cordon_installed && (target in expected_cordon)) ? cordon_area : initial_area
	for(var/area/checked_area as anything in checked_areas)
		var/list/expectations = list()
		for(var/turf/target as anything in full_union)
			expectations[target] = expected_areas[target] == checked_area ? 1 : 0
		if(!reservation_turf_area_index_expectations_are_exact(expectations, checked_area))
			return FALSE
	return TRUE

/datum/turf_reservation/proc/secure_allocation_pool_area_indices_are_canonical(list/plan_bundle)
	return secure_allocation_area_indices_are_canonical(plan_bundle)

/// Moves the complete cordon set before the first cordon ChangeTurf callback and exactifies both affected area
/// indexes in batches. Any later callback mutation remains visible to the final non-mutating union verifier.
/datum/turf_reservation/proc/prepare_secure_allocation_cordon_area(
	list/plan_bundle,
	area/misc/cordon/cordon_area,
)
	var/list/turf/expected_cordon = plan_bundle?["expected_cordon"]
	var/list/initial_states_by_turf = plan_bundle?["initial_states_by_turf"]
	var/area/world_area = GLOB.areas_by_type[world.area]
	if(!islist(expected_cordon) || !length(expected_cordon) || !islist(initial_states_by_turf) \
		|| !world_area || !cordon_area)
		return FALSE
	var/list/cordon_by_z = list()
	var/list/departures_by_area = list()
	var/list/seen_cordon = list()
	for(var/turf/cordon_turf as anything in expected_cordon)
		var/list/initial_state = initial_states_by_turf[cordon_turf]
		var/area/initial_area = initial_state?["area"]
		if(!cordon_turf || seen_cordon[cordon_turf] || !islist(initial_state) \
			|| !isarea(initial_area) || cordon_turf.loc != initial_area \
			|| !reservation_area_buckets_are_well_formed(initial_area, cordon_turf.z) \
			|| !reservation_area_buckets_are_well_formed(cordon_area, cordon_turf.z) \
			|| !secure_pool_turf_is_admissible(cordon_turf, RESERVATION_TURF) \
			|| secure_pool_turf_expected_type(cordon_turf) != initial_state["type"] \
			|| SSmapping.used_turfs[cordon_turf] != src)
			return FALSE
		seen_cordon[cordon_turf] = TRUE
		var/z_key = "[cordon_turf.z]"
		var/list/turf/on_z = cordon_by_z[z_key]
		if(!on_z)
			on_z = list()
			cordon_by_z[z_key] = on_z
		on_z += cordon_turf
		var/list/departures = departures_by_area[initial_area]
		if(!departures)
			departures = list()
			departures_by_area[initial_area] = departures
		var/list/departures_on_z = departures[z_key]
		if(!departures_on_z)
			departures_on_z = list()
			departures[z_key] = departures_on_z
		departures_on_z[cordon_turf] = TRUE
	if(length(seen_cordon) != length(expected_cordon))
		return FALSE

	for(var/turf/cordon_turf as anything in expected_cordon)
		var/area/old_area = initial_states_by_turf[cordon_turf]["area"]
		LISTASSERTLEN(old_area.turfs_to_uncontain_by_zlevel, cordon_turf.z, list())
		LISTASSERTLEN(cordon_area.turfs_by_zlevel, cordon_turf.z, list())
		if(isnull(old_area.turfs_to_uncontain_by_zlevel[cordon_turf.z]))
			old_area.turfs_to_uncontain_by_zlevel[cordon_turf.z] = list()
		if(isnull(cordon_area.turfs_by_zlevel[cordon_turf.z]))
			cordon_area.turfs_by_zlevel[cordon_turf.z] = list()
		old_area.turfs_to_uncontain_by_zlevel[cordon_turf.z] += cordon_turf
		cordon_area.turfs_by_zlevel[cordon_turf.z] += cordon_turf
		cordon_area.contents += cordon_turf
		if(cordon_turf.loc != cordon_area)
			return FALSE

	for(var/area/old_area as anything in departures_by_area)
		var/list/departures = departures_by_area[old_area]
		for(var/z_key in departures)
			var/z_level = text2num("[z_key]")
			var/list/departures_on_z = departures[z_key]
			var/list/old_index = old_area.turfs_by_zlevel[z_level]
			var/list/old_pending = old_area.turfs_to_uncontain_by_zlevel[z_level]
			if(!islist(old_index) || !islist(old_pending))
				return FALSE
			var/list/kept_index = list()
			var/list/kept_pending = list()
			for(var/indexed_turf as anything in old_index)
				if(!departures_on_z[indexed_turf])
					kept_index += indexed_turf
			for(var/pending_turf as anything in old_pending)
				if(!departures_on_z[pending_turf])
					kept_pending += pending_turf
			old_index.Cut()
			old_index += kept_index
			old_pending.Cut()
			old_pending += kept_pending

	for(var/z_key in cordon_by_z)
		var/z_level = text2num("[z_key]")
		var/list/turf/on_z = cordon_by_z[z_key]
		var/list/on_z_lookup = list()
		for(var/turf/cordon_turf as anything in on_z)
			on_z_lookup[cordon_turf] = TRUE

		LISTASSERTLEN(cordon_area.turfs_by_zlevel, z_level, list())
		var/list/cordon_index = cordon_area.turfs_by_zlevel[z_level]
		var/list/canonical_cordon_index = list()
		for(var/indexed_turf as anything in cordon_index)
			if(!on_z_lookup[indexed_turf])
				canonical_cordon_index += indexed_turf
		canonical_cordon_index += on_z
		cordon_index.Cut()
		cordon_index += canonical_cordon_index

		LISTASSERTLEN(cordon_area.turfs_to_uncontain_by_zlevel, z_level, list())
		var/list/cordon_pending = cordon_area.turfs_to_uncontain_by_zlevel[z_level]
		var/list/canonical_cordon_pending = list()
		for(var/pending_turf as anything in cordon_pending)
			if(!on_z_lookup[pending_turf])
				canonical_cordon_pending += pending_turf
		cordon_pending.Cut()
		cordon_pending += canonical_cordon_pending

	for(var/turf/cordon_turf as anything in expected_cordon)
		var/list/initial_state = initial_states_by_turf[cordon_turf]
		if(!reservation_turf_matches_canonical_physics( \
			cordon_turf, \
			initial_state["type"], \
			initial_state["baseturfs"], \
			cordon_area, \
			RESERVATION_TURF, \
			TRUE, \
		) || SSmapping.used_turfs[cordon_turf] != src)
			return FALSE
	return secure_allocation_area_indices_are_canonical(plan_bundle, TRUE)

/// Verifies every allocation coordinate after all callback-capable turf work. Immediate per-coordinate checks
/// cannot detect a later callback mutating an earlier coordinate, and fill-inset coordinates intentionally retain
/// their exact pre-allocation physical state until the caller stamps its template.
/datum/turf_reservation/proc/secure_allocation_union_is_canonical(list/plan_bundle)
	if(!islist(plan_bundle))
		return FALSE
	var/list/layer_plans = plan_bundle["layers"]
	var/list/turf/full_union = plan_bundle["union"]
	var/list/ignored_roots_by_turf = plan_bundle["ignored_roots_by_turf"]
	var/list/initial_states_by_turf = plan_bundle["initial_states_by_turf"]
	if(!islist(layer_plans) || !islist(full_union) || !length(full_union) \
		|| !islist(ignored_roots_by_turf) || !islist(initial_states_by_turf) \
		|| length(ignored_roots_by_turf) != length(full_union) \
		|| length(initial_states_by_turf) != length(full_union) \
		|| !secure_allocation_metadata_is_exact(plan_bundle))
		return FALSE
	var/expected_turf_type = plan_bundle["turf_type"]
	var/expected_turf_type_is_baseturf = plan_bundle["turf_type_is_baseturf"]
	var/expected_fill_inset = plan_bundle["fill_inset"]
	var/area/misc/cordon/cordon_area = GLOB.areas_by_type[/area/misc/cordon]
	if(!secure_allocation_target_type_is_admissible(expected_turf_type) \
		|| (length(cordon_turfs) && !cordon_area))
		return FALSE
	var/list/seen_turfs = list()
	var/list/cordon_lookup = list()
	for(var/list/layer_plan as anything in layer_plans)
		var/turf/bottom_left = layer_plan["bottom_left"]
		var/turf/top_right = layer_plan["top_right"]
		if(!bottom_left || !top_right)
			return FALSE
		var/skip_min_x = bottom_left.x + expected_fill_inset
		var/skip_min_y = bottom_left.y + expected_fill_inset
		var/skip_max_x = top_right.x - expected_fill_inset
		var/skip_max_y = top_right.y - expected_fill_inset
		for(var/turf/target as anything in layer_plan["reserved_turfs"])
			var/list/initial_state = initial_states_by_turf[target]
			var/list/expected_ignored_roots = ignored_roots_by_turf[target]
			if(!target || !islist(initial_state) || !islist(expected_ignored_roots) || seen_turfs[target])
				return FALSE
			var/was_skipped = expected_fill_inset \
				&& ISINRANGE(target.x, skip_min_x, skip_max_x) \
				&& ISINRANGE(target.y, skip_min_y, skip_max_y)
			var/expected_type = was_skipped ? initial_state?["type"] : expected_turf_type
			var/expected_baseturfs = was_skipped \
				? initial_state?["baseturfs"] \
				: (expected_turf_type_is_baseturf ? expected_turf_type : initial_state?["baseturfs"])
			var/expected_area = initial_state?["area"]
			if((was_skipped && (!secure_pool_turf_is_admissible(target, RESERVATION_TURF) \
					|| secure_pool_turf_expected_type(target) != initial_state["type"] \
					|| initial_state["blocks_air"] != TRUE)) \
				|| !reservation_turf_matches_canonical_physics( \
					target, \
					expected_type, \
					expected_baseturfs, \
					expected_area, \
					RESERVATION_TURF, \
					TRUE, \
				) \
				|| SSmapping.used_turfs[target] != src \
				|| !reservation_ignored_roots_are_exact(target, expected_ignored_roots))
				return FALSE
			seen_turfs[target] = TRUE
		for(var/turf/target as anything in layer_plan["cordon_turfs"])
			var/list/expected_ignored_roots = ignored_roots_by_turf[target]
			if(!target || !islist(expected_ignored_roots) || seen_turfs[target])
				return FALSE
			if(!reservation_turf_matches_canonical_physics( \
				target, \
				/turf/cordon, \
				/turf/cordon, \
				cordon_area, \
				(/turf/cordon::turf_flags | RESERVATION_TURF), \
				TRUE, \
			) \
				|| SSmapping.used_turfs[target] != src \
				|| !reservation_ignored_roots_are_exact(target, expected_ignored_roots))
				return FALSE
			seen_turfs[target] = TRUE
			cordon_lookup[target] = TRUE
	if(length(seen_turfs) != length(full_union))
		return FALSE
	var/list/full_union_lookup = list()
	for(var/turf/target as anything in full_union)
		if(!target || full_union_lookup[target] || !seen_turfs[target])
			return FALSE
		full_union_lookup[target] = TRUE
	return length(full_union_lookup) == length(full_union) \
		&& secure_allocation_area_indices_are_canonical(plan_bundle, TRUE)

/// Final reservation identity/claim check after the allocation lease is closed and the inactive guard is disposed.
/datum/turf_reservation/proc/secure_allocation_completion_is_current(list/plan_bundle)
	if(secure_allocation_in_progress || secure_allocation_cancelled || QDELETED(src) \
		|| !SSmapping || !islist(SSmapping.turf_reservations) || !(src in SSmapping.turf_reservations))
		return FALSE
	var/list/turf/full_union = plan_bundle?["union"]
	return secure_allocation_metadata_is_exact(plan_bundle) \
		&& release_claim_is_intact(full_union) \
		&& secure_allocation_union_is_canonical(plan_bundle)

/// Performs the physical half of a published secure allocation while one sealed barrier covers the full union.
/datum/turf_reservation/proc/apply_secure_reservation_plan(list/plan_bundle, datum/turf_empty_guard/clear_guard)
	var/list/layer_plans = plan_bundle["layers"]
	var/list/turf/full_union = plan_bundle["union"]
	var/expected_turf_type = plan_bundle["turf_type"]
	var/expected_turf_type_is_baseturf = plan_bundle["turf_type_is_baseturf"]
	var/expected_fill_inset = plan_bundle["fill_inset"]
	var/list/turf/expected_pre_cordon = plan_bundle["expected_pre_cordon"]
	var/list/initial_states_by_turf = plan_bundle["initial_states_by_turf"]
	if(!secure_allocation_is_current() || !secure_allocation_metadata_is_exact(plan_bundle) \
		|| !secure_allocation_target_type_is_admissible(expected_turf_type) \
		|| !islist(initial_states_by_turf))
		secure_allocation_failure_reason = "stale_before_physical_apply"
		return FALSE
	for(var/list/layer_plan as anything in layer_plans)
		var/turf/bottom_left = layer_plan["bottom_left"]
		var/turf/top_right = layer_plan["top_right"]
		var/skip_min_x = bottom_left.x + expected_fill_inset
		var/skip_min_y = bottom_left.y + expected_fill_inset
		var/skip_max_x = top_right.x - expected_fill_inset
		var/skip_max_y = top_right.y - expected_fill_inset
		for(var/turf/reserving_turf as anything in layer_plan["reserved_turfs"])
			if(expected_fill_inset && ISINRANGE(reserving_turf.x, skip_min_x, skip_max_x) \
				&& ISINRANGE(reserving_turf.y, skip_min_y, skip_max_y))
				continue
			var/x = reserving_turf.x
			var/y = reserving_turf.y
			var/z = reserving_turf.z
			var/list/initial_state = initial_states_by_turf[reserving_turf]
			var/expected_baseturfs = expected_turf_type_is_baseturf \
				? expected_turf_type \
				: initial_state?["baseturfs"]
			var/area/expected_area = initial_state?["area"]
			if(!islist(initial_state) || !expected_baseturfs || !expected_area)
				secure_allocation_failure_reason = "reserved_initial_state_[x]_[y]_[z]"
				return FALSE
			if(!reserving_turf.empty(
				expected_turf_type,
				expected_turf_type_is_baseturf ? expected_turf_type : null,
				flags = CHANGETURF_NO_AREA_CHANGE,
				clear_guard = clear_guard,
			))
				secure_allocation_failure_reason = "reserved_empty_[x]_[y]_[z]"
				return FALSE
			if(!secure_allocation_is_current() || !secure_allocation_metadata_is_exact(plan_bundle))
				secure_allocation_failure_reason = "stale_reserved_empty_[x]_[y]_[z]"
				return FALSE
			var/turf/cleared_turf = locate(x, y, z)
			if(!reservation_turf_matches_canonical_physics( \
				cleared_turf, \
				expected_turf_type, \
				expected_baseturfs, \
				expected_area, \
				RESERVATION_TURF, \
				TRUE, \
			) \
				|| SSmapping.used_turfs[cleared_turf] != src \
				|| length(cleared_turf.get_all_contents_type(/mob/living)))
				secure_allocation_failure_reason = "reserved_postcondition_[x]_[y]_[z]"
				return FALSE

	// Filled-turf callbacks must not be able to poison a later cordon's raw area indexes and have the intentional
	// relocation silently repair that mutation. Validate the whole still-world-area union first, then move and index
	// every cordon before the first cordon ChangeTurf callback can observe it.
	if(!secure_allocation_pool_area_indices_are_canonical(plan_bundle))
		secure_allocation_failure_reason = "pre_cordon_area_indices"
		return FALSE
	var/area/misc/cordon/cordon_area = GLOB.areas_by_type[/area/misc/cordon] || new
	if(!prepare_secure_allocation_cordon_area(plan_bundle, cordon_area))
		secure_allocation_failure_reason = "cordon_area_preparation"
		return FALSE
	for(var/list/layer_plan as anything in layer_plans)
		for(var/turf/cordon_turf as anything in layer_plan["cordon_turfs"])
			var/x = cordon_turf.x
			var/y = cordon_turf.y
			var/z = cordon_turf.z
			var/list/initial_state = initial_states_by_turf[cordon_turf]
			if(!islist(initial_state) \
				|| !reservation_turf_matches_canonical_physics( \
					cordon_turf, \
					initial_state["type"], \
					initial_state["baseturfs"], \
					cordon_area, \
					RESERVATION_TURF, \
					TRUE, \
				) \
				|| SSmapping.used_turfs[cordon_turf] != src)
				secure_allocation_failure_reason = "cordon_initial_state_[x]_[y]_[z]"
				return FALSE
			if(!cordon_turf.empty(/turf/cordon, /turf/cordon, flags = CHANGETURF_NO_AREA_CHANGE, clear_guard = clear_guard))
				secure_allocation_failure_reason = "cordon_empty_[x]_[y]_[z]"
				return FALSE
			if(!secure_allocation_is_current() || !secure_allocation_metadata_is_exact(plan_bundle))
				secure_allocation_failure_reason = "stale_cordon_empty_[x]_[y]_[z]"
				return FALSE
			var/turf/cleared_cordon = locate(x, y, z)
			if(!reservation_turf_matches_canonical_physics( \
				cleared_cordon, \
				/turf/cordon, \
				/turf/cordon, \
				cordon_area, \
				(/turf/cordon::turf_flags | RESERVATION_TURF), \
				TRUE, \
			) \
				|| SSmapping.used_turfs[cleared_cordon] != src \
				|| length(cleared_cordon.get_all_contents_type(/mob/living)))
				secure_allocation_failure_reason = "cordon_postcondition_[x]_[y]_[z]"
				return FALSE

	for(var/turf/pre_cordon_turf as anything in expected_pre_cordon)
		make_repel(pre_cordon_turf)
		if(!secure_allocation_is_current() || !secure_allocation_metadata_is_exact(plan_bundle))
			secure_allocation_failure_reason = "stale_pre_cordon_registration"
			return FALSE
	if(!secure_allocation_is_current() || !secure_allocation_metadata_is_exact(plan_bundle) \
		|| clear_guard.footprint_is_ready(full_union) != TRUE \
		|| !release_claim_is_intact(full_union) \
		|| !secure_allocation_union_is_canonical(plan_bundle))
		secure_allocation_failure_reason = "final_guard_validation"
		return FALSE
	return TRUE

/// Secure apartment/district reservations allocate from a complete preflighted plan. A controllable refusal before
/// publication leaves every allocator structure pristine; a later failure retains the complete claim and barrier.
/datum/turf_reservation/proc/reserve_secure(width, height, z_size, z_reservation)
	if(length(reserved_turfs) || length(cordon_turfs) || length(pre_cordon_turfs) \
		|| length(bottom_left_turfs) || length(top_right_turfs) || release_in_progress \
		|| secure_allocation_in_progress || secure_allocation_cancelled \
		|| QDELETED(src) || !SSmapping || !islist(SSmapping.turf_reservations) \
		|| !(src in SSmapping.turf_reservations))
		return FALSE
	secure_allocation_in_progress = TRUE
	var/result = FALSE
	var/claim_published = FALSE
	var/allocation_lock_acquired = FALSE
	var/guard_retired = FALSE
	var/datum/turf_empty_guard/clear_guard
	var/list/turf/full_union
	secure_allocation_failure_reason = "plan"
	var/list/plan_bundle = build_secure_reservation_plan(width, height, z_size, z_reservation)
	var/list/plan_snapshot
	if(secure_allocation_is_current() \
		&& secure_reservation_plan_is_available(plan_bundle, width, height, z_size))
		plan_snapshot = freeze_secure_reservation_plan(plan_bundle, width, height, z_size)
	if(secure_allocation_is_current() && secure_allocation_prepublication_metadata_is_exact(plan_snapshot) \
		&& secure_reservation_plan_is_available(plan_snapshot, width, height, z_size))
		secure_allocation_failure_reason = "guard"
		full_union = plan_snapshot["union"]
		var/list/guard_operation_plan = copy_secure_reservation_operation_plan(plan_snapshot)
		clear_guard = create_allocation_clear_guard(guard_operation_plan?["layers"], full_union.Copy())
		var/guard_ready = secure_allocation_is_current() \
			&& secure_allocation_prepublication_metadata_is_exact(plan_snapshot) \
			&& clear_guard?.is_secure_transaction_authority(full_union) == TRUE \
			&& clear_guard.footprint_is_ready(full_union) == TRUE
		if(guard_ready)
			secure_allocation_failure_reason = "post_guard_revalidation"
		if(guard_ready && secure_allocation_is_current() \
			&& secure_allocation_prepublication_metadata_is_exact(plan_snapshot))
			var/list/publication_plan = copy_secure_reservation_operation_plan(plan_snapshot)
			// Planning and barrier setup may yield. Hold the global allocator lock only across this final no-yield
			// compare-and-publish section, so callback code cannot deadlock by requesting another reservation.
			UNTIL(!SSmapping.clearing_reserved_turfs)
			if(secure_allocation_is_current() \
				&& secure_allocation_prepublication_metadata_is_exact(plan_snapshot))
				SSmapping.clearing_reserved_turfs = TRUE
				allocation_lock_acquired = TRUE
				if(islist(publication_plan) \
					&& secure_reservation_plan_is_available(plan_snapshot, width, height, z_size) \
					&& secure_reservation_plan_turfs_are_admissible(plan_snapshot) \
					&& secure_allocation_prepublication_metadata_is_exact(plan_snapshot))
					secure_allocation_failure_reason = "publication"
					var/publish_result = publish_secure_reservation_plan(publication_plan, width, height, z_size)
					claim_published = length(reserved_turfs) || length(cordon_turfs) \
						|| length(bottom_left_turfs) || length(top_right_turfs)
					if(!claim_published)
						for(var/turf/candidate as anything in full_union)
							if(SSmapping.used_turfs[candidate] == src)
								claim_published = TRUE
								break
					if(claim_published)
						secure_allocation_failure_reason = "post_publication_validation"
						result = publish_result == TRUE \
							&& secure_allocation_is_current() \
							&& secure_allocation_metadata_is_exact(plan_snapshot) \
							&& release_claim_is_intact(full_union)
				SSmapping.clearing_reserved_turfs = FALSE
				allocation_lock_acquired = FALSE
			if(result)
				secure_allocation_failure_reason = "physical_apply"
				result = apply_secure_reservation_plan(plan_snapshot, clear_guard)
	if(allocation_lock_acquired)
		// No callback or CHECK_TICK is permitted while this branch owns the lock. Keep an exact cleanup tail anyway.
		SSmapping.clearing_reserved_turfs = FALSE
	if(result)
		secure_allocation_failure_reason = "guard_retirement"
		result = secure_allocation_metadata_is_exact(plan_snapshot) \
			&& release_claim_is_intact(full_union) \
			&& secure_allocation_union_is_canonical(plan_snapshot)
		if(result)
			guard_retired = clear_guard?.retire_after_success(full_union) == TRUE
			result = guard_retired && secure_allocation_is_current() \
				&& secure_allocation_metadata_is_exact(plan_snapshot) \
				&& release_claim_is_intact(full_union) \
				&& secure_allocation_union_is_canonical(plan_snapshot)
	secure_allocation_in_progress = FALSE
	if(result)
		secure_allocation_failure_reason = "guard_disposal"
		qdel(clear_guard)
		result = QDELETED(clear_guard) && secure_allocation_completion_is_current(plan_snapshot)
	if(!result && claim_published)
		restore_secure_allocation_metadata(plan_snapshot)
		restore_reservation_registry_membership()
		if(guard_retired || !clear_guard || QDELETED(clear_guard))
			// Publication remains withheld as a used claim. Quarantine before creating replacement recovery authority,
			// because that factory may evacuate and yield.
			on_allocation_clear_failure(null)
			if(clear_guard && !QDELETED(clear_guard))
				qdel(clear_guard)
			restore_secure_allocation_metadata(plan_snapshot)
			restore_reservation_registry_membership()
			var/list/recovery_operation_plan = copy_secure_reservation_operation_plan(plan_snapshot)
			clear_guard = create_allocation_clear_guard(recovery_operation_plan?["layers"], full_union?.Copy())
			restore_secure_allocation_metadata(plan_snapshot)
			restore_reservation_registry_membership()
		on_allocation_clear_failure(clear_guard)
	else if(!result)
		if(clear_guard)
			qdel(clear_guard)
		restore_secure_allocation_prepublication_metadata(plan_snapshot)
		restore_reservation_registry_membership()
	if(result)
		secure_allocation_failure_reason = null
	if(!result && islist(plan_snapshot))
		log_runtime("Secure turf reservation [type] failed during '[secure_allocation_failure_reason || "unknown"]'; published claim: [claim_published ? "yes" : "no"].")
	return result

// APHELION EDIT ADDITION START - CONDO_APARTMENTS - See modular_nova/modules/condo_apartments

/// Immutable identity receipt for one complete evacuation transaction. The batch is made before the first move so
/// abort recovery never has to infer ownership from a callback-mutated post-move graph.
/datum/apartment_evacuation_batch
	var/datum/controller/subsystem/apartments/subsystem
	var/list/move_plans = list()
	var/list/living_identities = list()
	var/list/content_escrows = list()
	var/list/extra_barriers = list()
	var/list/danger_lookup = list()
	var/list/observed_moves_by_ref = list()
	var/nonce
	var/started_at
	var/active = TRUE

/datum/apartment_evacuation_batch/New(
	datum/controller/subsystem/apartments/owner_subsystem,
	list/plans,
	list/living,
	list/escrow_set,
	list/barrier_set,
	list/danger_set,
)
	SHOULD_NOT_SLEEP(TRUE)
	subsystem = owner_subsystem
	nonce = GUID()
	started_at = world.time
	if(!subsystem || !islist(plans) || !islist(living) || !islist(escrow_set) || !islist(barrier_set) || !islist(danger_set))
		active = FALSE
		return
	content_escrows = escrow_set.Copy()
	extra_barriers = barrier_set.Copy()
	danger_lookup = danger_set.Copy()
	for(var/mob/living/identity as anything in living)
		if(!identity || QDELETED(identity) || living_identities.Find(identity))
			active = FALSE
			return
		living_identities += identity
	for(var/list/plan as anything in plans)
		if(!islist(plan))
			active = FALSE
			return
		var/mob/living/occupant = plan["occupant"]
		var/list/chain = plan["movable_chain"]
		var/list/original_locs = plan["original_locs"]
		var/list/original_root_graphs = plan["original_root_graphs"]
		if(!occupant || QDELETED(occupant) || !islist(chain) || !length(chain) \
			|| !islist(original_locs) || !islist(original_root_graphs) || !chain.Find(occupant) \
			|| original_locs[occupant] != occupant.loc)
			active = FALSE
			return
		var/list/frozen_plan = plan.Copy()
		frozen_plan["movable_chain"] = chain.Copy()
		frozen_plan["original_locs"] = original_locs.Copy()
		var/list/copied_root_graphs = list()
		for(var/atom/movable/planned_root as anything in chain)
			var/list/root_graph = original_root_graphs[planned_root]
			if(!islist(root_graph) || !length(root_graph))
				active = FALSE
				return
			copied_root_graphs[planned_root] = root_graph.Copy()
		frozen_plan["original_root_graphs"] = copied_root_graphs
		frozen_plan["batch_nonce"] = nonce
		frozen_plan["plan_nonce"] = GUID()
		// One immutable associative record per outer-list element.
		move_plans += list(frozen_plan)

/datum/apartment_evacuation_batch/Destroy()
	active = FALSE
	subsystem = null
	move_plans = null
	living_identities = null
	content_escrows = null
	extra_barriers = null
	danger_lookup = null
	observed_moves_by_ref = null
	return ..()

/datum/apartment_evacuation_batch/proc/authority_is_intact()
	SHOULD_NOT_SLEEP(TRUE)
	if(!active || !subsystem || started_at != world.time || !nonce || !islist(move_plans) || !islist(living_identities) \
		|| !islist(content_escrows) || !islist(extra_barriers) || !islist(danger_lookup))
		return FALSE
	for(var/mob/living/identity as anything in living_identities)
		if(!identity || QDELETED(identity))
			return FALSE
	for(var/list/plan as anything in move_plans)
		if(!islist(plan) || plan["batch_nonce"] != nonce || !plan["occupant"] || QDELETED(plan["occupant"]) \
			|| !islist(plan["movable_chain"]) || !islist(plan["original_locs"]) || !islist(plan["original_root_graphs"]))
			return FALSE
	for(var/datum/apartment_content_escrow/escrow as anything in content_escrows)
		if(!istype(escrow) || QDELETED(escrow))
			return FALSE
	for(var/datum/apartment_living_arrival_barrier/barrier as anything in extra_barriers)
		if(!istype(barrier) || QDELETED(barrier))
			return FALSE
	return TRUE

/datum/apartment_evacuation_batch/proc/plan_for(atom/movable/target)
	if(!target || !islist(move_plans))
		return null
	for(var/list/plan as anything in move_plans)
		if(islist(plan["movable_chain"]) && plan["movable_chain"].Find(target))
			return plan
	return null


/datum/apartment_evacuation_batch/proc/record_observed_move(list/plan, atom/movable/target, atom/observed_source, atom/captured_destination)
	SHOULD_NOT_SLEEP(TRUE)
	var/list/frozen_plan = plan_for(target)
	if(!authority_is_intact() || !frozen_plan || !plan || plan["plan_nonce"] != frozen_plan["plan_nonce"] || !target || QDELETED(target) \
		|| !observed_source || QDELETED(observed_source) || !captured_destination || QDELETED(captured_destination) \
		|| target.loc != observed_source || frozen_plan["original_locs"][target] != captured_destination \
		|| observed_source == captured_destination)
		return FALSE
	var/reference_key = REF(target)
	if(observed_moves_by_ref[reference_key])
		return FALSE
	observed_moves_by_ref[reference_key] = list(
		"plan" = frozen_plan,
		"root" = target,
		"observed_source" = observed_source,
		"captured_destination" = captured_destination,
	)
	return TRUE

/// Mirrors doMove()'s exact destination enumeration so every multi-tile arrival turf gets the same receipt.
/proc/apartment_evacuation_abort_capture_destination_arrivals(atom/movable/root, atom/destination)
	if(!root || !destination)
		return null
	if((root.bound_width <= ICON_SIZE_X && root.bound_height <= ICON_SIZE_Y) || !isturf(destination))
		return list(destination)
	var/dx = destination.x
	var/dy = destination.y
	var/dz = destination.z
	var/list/prospective_locs = block(
		dx,
		dy,
		dz,
		dx + ROUND_UP(root.bound_width / ICON_SIZE_X),
		dy + ROUND_UP(root.bound_height / ICON_SIZE_Y),
		dz,
	)
	return islist(prospective_locs) && length(prospective_locs) ? prospective_locs : null

/// One exact, synchronous receipt for restoring one root during an evacuation-batch abort. The receipt binds the
/// source entry, batch plan, authenticated escrows, explicitly supplied barriers, and each actual arrival stage.
/datum/apartment_evacuation_abort_operation
	var/datum/controller/subsystem/apartments/subsystem
	var/datum/apartment_evacuation_batch/batch
	var/list/frozen_move_plan
	var/atom/movable/root
	var/atom/expected_source
	var/atom/expected_destination
	var/datum/apartment_content_escrow/allowed_content_escrow
	var/list/content_escrows = list()
	var/list/extra_barriers = list()
	var/list/source_graph = list()
	var/list/destination_graph = list()
	var/list/root_graph = list()
	var/list/expected_events = list()
	var/nonce
	var/started_at
	var/source_entry_consumed = FALSE
	var/source_signal_registered = FALSE
	var/active = FALSE
	var/failed = FALSE

/datum/apartment_evacuation_abort_operation/New(
	datum/controller/subsystem/apartments/owner_subsystem,
	datum/apartment_evacuation_batch/owner_batch,
	list/owner_move_plan,
	atom/movable/moving_root,
	atom/source,
	atom/destination,
	list/content_escrow_set,
	list/guard_set,
	datum/apartment_content_escrow/allowed_escrow,
)
	SHOULD_NOT_SLEEP(TRUE)
	subsystem = owner_subsystem
	batch = owner_batch
	root = moving_root
	expected_source = source
	expected_destination = destination
	allowed_content_escrow = allowed_escrow
	nonce = GUID()
	started_at = world.time
	if(!batch || !batch.authority_is_intact() || batch.subsystem != subsystem || !islist(owner_move_plan) \
		|| !islist(content_escrow_set) || !islist(guard_set))
		failed = TRUE
		return
	content_escrows = content_escrow_set.Copy()
	extra_barriers = guard_set.Copy()
	var/list/batch_plan = batch.plan_for(root)
	if(!batch_plan || !islist(batch_plan["movable_chain"]) || !batch_plan["movable_chain"].Find(root) \
		|| batch_plan["batch_nonce"] != batch.nonce || !islist(batch_plan["original_locs"]) \
		|| batch_plan["original_locs"][root] != destination || !islist(batch_plan["original_root_graphs"]) \
		|| owner_move_plan["plan_nonce"] != batch_plan["plan_nonce"])
		failed = TRUE
		return
	frozen_move_plan = owner_move_plan.Copy()
	frozen_move_plan["movable_chain"] = owner_move_plan["movable_chain"].Copy()
	frozen_move_plan["original_locs"] = owner_move_plan["original_locs"].Copy()
	var/list/owner_root_graphs = owner_move_plan["original_root_graphs"]
	if(!islist(owner_root_graphs))
		failed = TRUE
		return
	var/list/frozen_target_graph = owner_root_graphs[root]
	if(!islist(frozen_target_graph) || !length(frozen_target_graph))
		failed = TRUE
		return
	var/list/copied_root_graphs = list()
	for(var/atom/movable/planned_root as anything in frozen_move_plan["movable_chain"])
		var/list/planned_root_graph = owner_root_graphs[planned_root]
		if(!islist(planned_root_graph) || !length(planned_root_graph))
			failed = TRUE
			return
		copied_root_graphs[planned_root] = planned_root_graph.Copy()
	frozen_move_plan["original_root_graphs"] = copied_root_graphs
	if(frozen_move_plan["batch_nonce"] != batch.nonce || !frozen_move_plan["movable_chain"].Find(root) \
		|| frozen_move_plan["original_locs"][root] != destination \
		|| frozen_move_plan["plan_nonce"] != batch_plan["plan_nonce"])
		failed = TRUE
		return
	var/list/observed_move = batch.observed_moves_by_ref[REF(root)]
	if(!islist(observed_move) || observed_move["plan"] != batch_plan \
		|| observed_move["root"] != root || observed_move["observed_source"] != source \
		|| observed_move["captured_destination"] != destination)
		failed = TRUE
		return
	for(var/datum/apartment_content_escrow/escrow as anything in content_escrows)
		if(escrow == allowed_content_escrow)
			if(!escrow.verify_evacuation_abort_authority(root, source, destination))
				failed = TRUE
				return
		else if(!escrow.verify_integrity(APARTMENT_ESCROW_PHASE_EVACUATING, FALSE, TRUE, TRUE, TRUE))
			failed = TRUE
			return
	var/list/source_chain = apartment_evacuation_abort_capture_chain(source)
	var/list/destination_chain = apartment_evacuation_abort_capture_chain(destination)
	var/list/destination_arrivals = apartment_evacuation_abort_capture_destination_arrivals(root, destination)
	if(!subsystem || !root || QDELETED(root) || !source || QDELETED(source) || !destination || QDELETED(destination) \
		|| source == destination || root.loc != source || !islist(source_chain) || !islist(destination_chain) \
		|| !islist(destination_arrivals) || !length(destination_arrivals))
		failed = TRUE
		return
	for(var/atom/source_member as anything in source_chain)
		source_graph[source_member] = source_member.loc
	for(var/atom/destination_member as anything in destination_chain)
		if(destination_member == root || frozen_target_graph.Find(destination_member))
			failed = TRUE
			return
		destination_graph[destination_member] = destination_member.loc
	root_graph = frozen_target_graph.Copy()
	if(!islist(root_graph) || !length(root_graph) || !root_graph[root])
		failed = TRUE
		return
	var/list/candidate_barriers = list()
	for(var/datum/apartment_content_escrow/escrow as anything in content_escrows)
		var/datum/apartment_living_arrival_barrier/escrow_barrier = escrow?.living_arrival_barrier
		if(escrow_barrier)
			candidate_barriers |= escrow_barrier
	for(var/datum/apartment_living_arrival_barrier/extra_barrier as anything in extra_barriers)
		if(extra_barrier)
			candidate_barriers |= extra_barrier
	for(var/atom/arrival_destination as anything in destination_arrivals)
		var/turf/arrival_turf = get_turf(arrival_destination)
		if(!arrival_turf)
			failed = TRUE
			return
		var/barrier_covers_arrival = FALSE
		for(var/datum/apartment_living_arrival_barrier/barrier as anything in candidate_barriers)
			if(!barrier || QDELETED(barrier) || !barrier.active || !barrier.guarded_turf_lookup[arrival_turf])
				continue
			barrier_covers_arrival = TRUE
			register_destination_listener(
				barrier,
				arrival_turf,
				arrival_destination,
				arrival_destination == destination && isturf(destination),
				FALSE,
			)
		var/datum/governed_container = subsystem.container_for_governed_apartment_turf(arrival_turf)
		var/is_exact_governed_container = FALSE
		for(var/datum/apartment_content_escrow/escrow as anything in content_escrows)
			if(escrow?.container_ref?.resolve() == governed_container)
				is_exact_governed_container = TRUE
				break
		if(governed_container && subsystem.is_apartment_unload_in_progress(governed_container) \
			&& (is_exact_governed_container || barrier_covers_arrival))
			register_destination_listener(
				subsystem,
				arrival_turf,
				arrival_destination,
				arrival_destination == destination && isturf(destination),
				FALSE,
			)
	for(var/atom/destination_member as anything in destination_chain)
		if(!ismovable(destination_member))
			continue
		var/datum/component/apartment_persistence_tracker/tracker = destination_member.GetComponent(/datum/component/apartment_persistence_tracker)
		if(!tracker || QDELETED(tracker) || !tracker.has_unload_lease_state())
			continue
		var/tracker_is_owned = FALSE
		for(var/datum/apartment_content_escrow/escrow as anything in content_escrows)
			if(islist(escrow?.bound_trackers_by_atom) && escrow.bound_trackers_by_atom[destination_member] == tracker)
				tracker_is_owned = TRUE
				break
		if(!tracker_is_owned)
			failed = TRUE
			return
		// A tracker only emits ABSTRACT_ENTERED for its immediate destination. Ancestors still participate in preflight.
		register_destination_listener(tracker, destination_member, destination, FALSE, destination_member == destination)

/datum/apartment_evacuation_abort_operation/Destroy()
	clear_operation_state()
	subsystem = null
	batch = null
	frozen_move_plan = null
	root = null
	expected_source = null
	expected_destination = null
	allowed_content_escrow = null
	content_escrows = null
	extra_barriers = null
	source_graph = null
	destination_graph = null
	root_graph = null
	expected_events = null
	return ..()

/datum/apartment_evacuation_abort_operation/proc/find_event(datum/listener, atom/signal_source, atom/exact_destination)
	for(var/list/event as anything in expected_events)
		if(event["listener"] == listener && event["signal_source"] == signal_source && event["exact_destination"] == exact_destination)
			return event
	return null

/datum/apartment_evacuation_abort_operation/proc/register_destination_listener(
	datum/listener,
	atom/signal_source,
	atom/exact_destination,
	post_arrival,
	nested_arrival,
)
	if(!listener || !signal_source || !exact_destination)
		failed = TRUE
		return FALSE
	var/list/event = find_event(listener, signal_source, exact_destination)
	if(!event)
		event = list(
			"listener" = listener,
			"signal_source" = signal_source,
			"exact_destination" = exact_destination,
			"requires_post" = FALSE,
			"requires_nested" = FALSE,
			"pre_initial" = null,
			"pre_final" = null,
			"post" = null,
			"nested" = null,
		)
		expected_events += list(event)
	if(post_arrival)
		event["requires_post"] = TRUE
	if(nested_arrival)
		event["requires_nested"] = TRUE
	return TRUE

/datum/apartment_evacuation_abort_operation/proc/authority_is_intact()
	SHOULD_NOT_SLEEP(TRUE)
	var/list/batch_plan = batch?.plan_for(root)
	if(!active || failed || !subsystem || subsystem.evacuation_abort_operation != src \
		|| !batch || !batch.authority_is_intact() || started_at != world.time \
		|| !frozen_move_plan || !batch_plan || batch_plan["batch_nonce"] != batch.nonce \
		|| frozen_move_plan["plan_nonce"] != batch_plan["plan_nonce"] \
		|| !frozen_move_plan["movable_chain"]?.Find(root) || !islist(content_escrows) || !islist(extra_barriers) \
		|| length(content_escrows) != length(batch.content_escrows) || length(extra_barriers) != length(batch.extra_barriers))
		return FALSE
	var/list/seen_content_escrows = list()
	for(var/datum/apartment_content_escrow/escrow as anything in content_escrows)
		if(!escrow || seen_content_escrows[escrow] || !(escrow in batch.content_escrows))
			return FALSE
		seen_content_escrows[escrow] = TRUE
	for(var/datum/apartment_content_escrow/escrow as anything in batch.content_escrows)
		if(!seen_content_escrows[escrow])
			return FALSE
	var/list/seen_extra_barriers = list()
	for(var/datum/apartment_living_arrival_barrier/barrier as anything in extra_barriers)
		if(!barrier || seen_extra_barriers[barrier] || !(barrier in batch.extra_barriers))
			return FALSE
		seen_extra_barriers[barrier] = TRUE
	for(var/datum/apartment_living_arrival_barrier/barrier as anything in batch.extra_barriers)
		if(!seen_extra_barriers[barrier])
			return FALSE
	return TRUE

/datum/apartment_evacuation_abort_operation/proc/verify_bound_content_authority()
	SHOULD_NOT_SLEEP(TRUE)
	if(!authority_is_intact())
		return FALSE
	for(var/datum/apartment_content_escrow/escrow as anything in content_escrows)
		if(!escrow || QDELETED(escrow))
			return FALSE
		if(escrow == allowed_content_escrow)
			if(!escrow.verify_evacuation_abort_authority(root, expected_source, expected_destination, root.loc, src))
				return FALSE
		else if(!escrow.verify_integrity(APARTMENT_ESCROW_PHASE_EVACUATING, FALSE, TRUE, TRUE, TRUE))
			return FALSE
	for(var/datum/apartment_living_arrival_barrier/barrier as anything in extra_barriers)
		if(!barrier || QDELETED(barrier) || !barrier.active)
			return FALSE
	return TRUE

/datum/apartment_evacuation_abort_operation/proc/permits_tracker_move_state(
	datum/component/apartment_persistence_tracker/tracker,
)
	SHOULD_NOT_SLEEP(TRUE)
	var/datum/apartment_content_escrow/escrow = allowed_content_escrow
	var/list/batch_plan = batch?.plan_for(root)
	var/datum/apartment_save_state/state = escrow?.save_state_ref?.resolve()
	var/atom/movable/tracked_parent = tracker?.parent
	var/atom/source = tracker?.unload_move_source_loc_ref?.resolve()
	var/atom/destination = tracker?.unload_move_destination_ref?.resolve()
	if(!authority_is_intact() || !escrow || QDELETED(escrow) || !(escrow in content_escrows) \
		|| !batch_plan || batch_plan["batch_nonce"] != batch.nonce \
		|| frozen_move_plan["batch_nonce"] != batch.nonce \
		|| batch_plan["plan_nonce"] != frozen_move_plan["plan_nonce"] \
		|| batch_plan["original_locs"]?[root] != expected_destination \
		|| !escrow.configured || escrow.resolved || escrow.phase != APARTMENT_ESCROW_PHASE_EVACUATING \
		|| !escrow.transaction_capability_matches(TRUE) || !state || QDELETED(state) \
		|| state != escrow.expected_save_state || state.container_ref != escrow.expected_state_container_ref \
		|| tracker != escrow.bound_trackers_by_atom?[root] || !tracker || QDELETED(tracker) \
		|| tracked_parent != root || root.GetComponent(/datum/component/apartment_persistence_tracker) != tracker \
		|| tracker.owner_key != escrow.owner_key || tracker.load_generation != escrow.expected_load_generation \
		|| !tracker.unload_lease_matches(escrow, escrow.lease_id, APARTMENT_ESCROW_PHASE_EVACUATING) \
		|| escrow.lease_id != tracker.unload_lease_id \
		|| source != expected_source || destination != expected_destination \
		|| !expected_source || QDELETED(expected_source) || !expected_destination || QDELETED(expected_destination) \
		|| expected_source == expected_destination \
		|| tracker.unload_move_action != APARTMENT_ESCROW_ACTION_EVACUATION_ABORT_RESTORE \
		|| tracker.unload_move_nonce != nonce || tracker.has_unload_lease_state() != TRUE)
		return FALSE
	var/completion_action = tracker.unload_move_completion_action
	var/completion_nonce = tracker.unload_move_completion_nonce
	if(isnull(completion_action) != isnull(completion_nonce) \
		|| (!isnull(completion_action) && (completion_action != APARTMENT_ESCROW_ACTION_EVACUATION_ABORT_RESTORE || completion_nonce != nonce)) \
		|| (tracker.unload_move_authorized && tracker.unload_move_authorization_consumed) \
		|| (!tracker.unload_move_authorized && !tracker.unload_move_authorization_consumed) \
		|| (tracked_parent.loc == expected_source \
			&& (!isnull(completion_action) || tracker.unload_move_authorized && tracker.unload_move_authorization_consumed)) \
		|| (tracked_parent.loc != expected_source && tracked_parent.loc != expected_destination) \
		|| (tracked_parent.loc == expected_destination \
			&& (!source_entry_consumed || tracker.unload_move_authorized || !tracker.unload_move_authorization_consumed)))
		return FALSE
	return TRUE

/datum/apartment_evacuation_abort_operation/proc/clear_operation_state()
	if(source_signal_registered && root && !QDELETED(root))
		UnregisterSignal(root, COMSIG_MOVABLE_PRE_UNCONDITIONAL_MOVE)
	source_signal_registered = FALSE
	source_entry_consumed = FALSE
	active = FALSE
	if(subsystem?.evacuation_abort_operation == src)
		subsystem.evacuation_abort_operation = null

/datum/apartment_evacuation_abort_operation/proc/abort()
	failed = TRUE
	clear_operation_state()
	return FALSE

/datum/apartment_evacuation_abort_operation/proc/begin()
	SHOULD_NOT_SLEEP(TRUE)
	if(failed || active || !batch || !batch.authority_is_intact() || !subsystem || subsystem.evacuation_abort_operation \
		|| !root || QDELETED(root) || root.loc != expected_source || !frozen_move_plan \
		|| !apartment_evacuation_abort_graph_is_intact(source_graph) \
		|| !apartment_evacuation_abort_graph_is_intact(destination_graph) \
		|| !root_graph_is_intact(root, FALSE))
		return FALSE
	subsystem.evacuation_abort_operation = src
	active = TRUE
	RegisterSignal(root, COMSIG_MOVABLE_PRE_UNCONDITIONAL_MOVE, PROC_REF(on_source_entry))
	source_signal_registered = TRUE
	if(!verify_bound_content_authority())
		return abort()
	return TRUE

/datum/apartment_evacuation_abort_operation/proc/on_source_entry(atom/movable/source, atom/destination, movement_kind)
	SIGNAL_HANDLER
	if(!authority_is_intact() || source_entry_consumed || source != root || destination != expected_destination \
		|| movement_kind != MOVEMENT_KIND_FORCE || root.loc != expected_source \
		|| !apartment_evacuation_abort_graph_is_intact(source_graph) \
		|| !apartment_evacuation_abort_graph_is_intact(destination_graph) \
		|| !root_graph_is_intact(root, FALSE) || !verify_bound_content_authority())
		abort()
		return COMPONENT_MOVABLE_BLOCK_UNCONDITIONAL_MOVE
	source_entry_consumed = TRUE
	return NONE

/datum/apartment_evacuation_abort_operation/proc/accept_pre_arrival(
	datum/listener,
	atom/signal_source,
	atom/movable/arrived,
	atom/old_loc,
	movement_kind,
	final_check,
	atom/exact_destination,
)
	SHOULD_NOT_SLEEP(TRUE)
	var/list/event = find_event(listener, signal_source, exact_destination)
	if(!event || !authority_is_intact() || !verify_bound_content_authority() || !source_entry_consumed \
		|| root != arrived || expected_source != old_loc || movement_kind != MOVEMENT_KIND_FORCE \
		|| (final_check != FALSE && final_check != TRUE) || QDELETED(root) || QDELETED(expected_source) \
		|| QDELETED(expected_destination) || root.loc != expected_source \
		|| !apartment_evacuation_abort_graph_is_intact(source_graph) \
		|| !apartment_evacuation_abort_graph_is_intact(destination_graph) \
		|| !root_graph_is_intact(root, FALSE))
		return abort()
	var/stage_key = final_check ? "pre_final" : "pre_initial"
	if(event[stage_key])
		return abort()
	if(final_check && event["pre_initial"] != nonce)
		return abort()
	event[stage_key] = nonce
	return TRUE

/datum/apartment_evacuation_abort_operation/proc/accept_post_arrival(
	datum/listener,
	atom/signal_source,
	atom/movable/arrived,
	atom/old_loc,
)
	SHOULD_NOT_SLEEP(TRUE)
	var/list/event = find_event(listener, signal_source, expected_destination)
	if(!event || !event["requires_post"] || !authority_is_intact() || !verify_bound_content_authority() \
		|| !source_entry_consumed || event["pre_initial"] != nonce || event["pre_final"] != nonce \
		|| root != arrived || expected_source != old_loc || QDELETED(root) || root.loc != expected_destination \
		|| !apartment_evacuation_abort_graph_is_intact(source_graph) \
		|| !apartment_evacuation_abort_graph_is_intact(destination_graph) \
		|| !root_graph_is_intact(root, TRUE))
		return abort()
	if(event["post"])
		return abort()
	event["post"] = nonce
	return TRUE

/datum/apartment_evacuation_abort_operation/proc/accept_nested_arrival(
	datum/listener,
	atom/signal_source,
	atom/movable/arrived,
	atom/old_loc,
)
	SHOULD_NOT_SLEEP(TRUE)
	var/list/event = find_event(listener, signal_source, expected_destination)
	if(!event || !event["requires_nested"] || !old_loc || !authority_is_intact() || !verify_bound_content_authority() \
		|| !source_entry_consumed || event["pre_initial"] != nonce || event["pre_final"] != nonce \
		|| root != arrived || expected_source != old_loc || QDELETED(root) || root.loc != expected_destination \
		|| !apartment_evacuation_abort_graph_is_intact(source_graph) \
		|| !apartment_evacuation_abort_graph_is_intact(destination_graph) \
		|| !root_graph_is_intact(root, TRUE))
		return abort()
	if(event["nested"])
		return abort()
	event["nested"] = nonce
	return TRUE

/datum/apartment_evacuation_abort_operation/proc/finish(move_succeeded)
	SHOULD_NOT_SLEEP(TRUE)
	if(!authority_is_intact() || !verify_bound_content_authority() || !source_entry_consumed || move_succeeded != TRUE \
		|| QDELETED(root) || root.loc != expected_destination \
		|| !apartment_evacuation_abort_graph_is_intact(source_graph) \
		|| !apartment_evacuation_abort_graph_is_intact(destination_graph) \
		|| !root_graph_is_intact(root, TRUE))
		return abort()
	for(var/list/event as anything in expected_events)
		if(event["pre_initial"] != nonce || event["pre_final"] != nonce \
			|| (event["requires_post"] && event["post"] != nonce) \
			|| (event["requires_nested"] && event["nested"] != nonce))
			return abort()
	clear_operation_state()
	return TRUE

/// Captures an atom's exact movable/turf ancestry without following areas or other non-containment owners.
/proc/apartment_evacuation_abort_capture_chain(atom/start)
	if(!start)
		return null
	var/list/chain = list()
	var/list/seen = list()
	var/atom/current = start
	while(current)
		if(seen[current])
			return null
		seen[current] = TRUE
		chain += current
		current = ismovable(current) ? current.loc : null
	return chain

/proc/apartment_evacuation_abort_capture_root_graph(atom/movable/root, list/output)
	if(!root || !islist(output))
		return FALSE
	var/list/pending = list(root)
	var/list/seen = list()
	while(length(pending))
		var/atom/movable/current = pending[1]
		pending.Cut(1, 2)
		if(!current || QDELETED(current) || seen[current])
			return FALSE
		seen[current] = TRUE
		output[current] = current.loc
		for(var/atom/movable/child as anything in current.contents)
			pending += child
	return TRUE

/proc/apartment_evacuation_abort_graph_is_intact(list/graph)
	if(!islist(graph))
		return FALSE
	for(var/atom/member in graph)
		if(!member || QDELETED(member) || member.loc != graph[member])
			return FALSE
	return TRUE

/datum/apartment_evacuation_abort_operation/proc/root_graph_is_intact(atom/movable/expected_root, after_move)
	if(expected_root != root || !islist(root_graph))
		return FALSE
	var/list/pending = list(root)
	var/list/seen = list()
	while(length(pending))
		var/atom/movable/current = pending[1]
		pending.Cut(1, 2)
		if(!current || QDELETED(current) || seen[current] || !(current in root_graph))
			return FALSE
		seen[current] = TRUE
		for(var/atom/movable/child as anything in current.contents)
			if(!child || child.loc != current)
				return FALSE
			pending += child
	if(length(seen) != length(root_graph))
		return FALSE
	for(var/atom/movable/member in root_graph)
		if(!member || QDELETED(member))
			return FALSE
		if(member == root)
			if(after_move ? member.loc != expected_destination : member.loc != expected_source)
				return FALSE
		else if(member.loc != root_graph[member])
			return FALSE
	return TRUE

/// Destination listeners call these helpers instead of consulting EVACUATING. A false result leaves their ordinary
/// deny/eject path unchanged; a true result is valid only for the frozen root, graph, source, destination and stage.
/proc/apartment_evacuation_abort_allows_pre_arrival(
	datum/listener,
	atom/signal_source,
	atom/movable/arrived,
	atom/old_loc,
	movement_kind,
	final_check,
	atom/exact_destination,
)
	var/datum/apartment_evacuation_abort_operation/operation = SSapartments?.evacuation_abort_operation
	return operation?.accept_pre_arrival(listener, signal_source, arrived, old_loc, movement_kind, final_check, exact_destination) == TRUE

/proc/apartment_evacuation_abort_allows_post_arrival(datum/listener, atom/signal_source, atom/movable/arrived, atom/old_loc)
	var/datum/apartment_evacuation_abort_operation/operation = SSapartments?.evacuation_abort_operation
	return operation?.accept_post_arrival(listener, signal_source, arrived, old_loc) == TRUE

/proc/apartment_evacuation_abort_allows_nested_arrival(datum/listener, atom/signal_source, atom/movable/arrived, atom/old_loc)
	var/datum/apartment_evacuation_abort_operation/operation = SSapartments?.evacuation_abort_operation
	return operation?.accept_nested_arrival(listener, signal_source, arrived, old_loc) == TRUE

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
/// owns phase transitions; this helper only verifies the identities it was given and never mutates an escrow. Abort
/// recovery may tolerate an already-recorded lease violation, but it never clears that evidence.
/proc/verify_reservation_evacuation_content_escrows(list/content_escrows, allow_recorded_violation = FALSE)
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
			allow_recorded_violation = allow_recorded_violation,
		) != TRUE)
			return FALSE
	return TRUE

/// Restores every ancestor identity each occupant's forceMove() actually changed. The post-move chain is recorded
/// before any failure branch, then replayed outermost-first so nested parents exist at their captured location before
/// their children return. Ordinary identities use exact source/destination forceMove; a retained apartment identity
/// can move only through its owning escrow's EVACUATING abort capability.

/proc/rollback_reservation_evacuation_moves(
	list/moved_plans,
	list/danger_lookup,
	list/content_escrows,
	list/extra_barriers,
	datum/apartment_evacuation_batch/evacuation_batch,
)
	var/rollback_verified = TRUE
	if(!evacuation_batch || !evacuation_batch.authority_is_intact())
		rollback_verified = FALSE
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
			var/list/frozen_plan = evacuation_batch?.plan_for(moved_root)
			if(!frozen_plan)
				rollback_verified = FALSE
				continue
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
					extra_barriers,
					evacuation_batch,
					frozen_plan,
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
			var/datum/apartment_evacuation_abort_operation/operation = new(
				owner_subsystem = SSapartments,
				owner_batch = evacuation_batch,
				owner_move_plan = frozen_plan,
				moving_root = moved_root,
				source = observed_source,
				destination = captured_destination,
				content_escrow_set = content_escrows,
				guard_set = extra_barriers,
				allowed_escrow = null,
			)
			if(!operation || !operation.begin())
				if(operation)
					qdel(operation)
				rollback_verified = FALSE
				continue
			var/move_result
			var/exception/move_error
			try
				move_result = moved_root.forceMove(captured_destination)
			catch(var/exception/error)
				move_error = error
			var/operation_succeeded = !move_error && operation.finish(move_result)
			qdel(operation)
			if(move_error || !operation_succeeded || QDELETED(moved_root) || moved_root.loc != captured_destination)
				rollback_verified = FALSE
		if(QDELETED(occupant) || get_turf(occupant) != moved_plan["origin_turf"] || !danger_lookup[get_turf(occupant)])
			rollback_verified = FALSE
	if(!verify_reservation_evacuation_content_escrows(content_escrows, TRUE))
		rollback_verified = FALSE
	if(!rollback_verified)
		log_runtime("Reservation occupant evacuation failed and could not restore every previously moved root/occupant to its exact protected origin.")
	qdel(evacuation_batch)
	return FALSE
// APHELION EDIT ADDITION END
