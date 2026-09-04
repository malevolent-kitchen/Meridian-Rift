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

	/// Prevents callbacks fired during a guarded synchronous clear from starting a second release of the same claim.
	var/release_in_progress = FALSE
	/// Sticky cancellation set by a re-entrant release or an unsafe direct-qdel attempt during guarded release.
	var/release_cancelled = FALSE
	/// Exact lease covering secure planning, guard creation, publication, and physical application across yields.
	var/secure_allocation_in_progress = FALSE
	/// Sticky cancellation set when deletion is attempted while the secure allocation lease is active.
	var/secure_allocation_cancelled = FALSE
	/// Last fail-closed phase from a secure allocation, retained for operator diagnosis when its claim is quarantined.
	var/secure_allocation_failure_reason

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
	return candidate?.type == /turf/open/space ? /turf/open/space : null

/datum/turf_reservation/proc/secure_pool_turf_expected_baseturfs(turf/candidate, expected_type)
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
	if(!world_area)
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
		if(!islist(unused_on_z) || !islist(world_turfs_on_z) || !islist(world_pending_on_z))
			return FALSE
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

/// Releases this claim. The source-compatible no-argument path keeps its historical asynchronous handoff. Supplying
/// both `await` and `clear_guard` instead clears the frozen union inline and publishes none of it until all clears
/// have succeeded. Secure subtypes opt into creating their own guard through requires_server_release_clear_guard().
/datum/turf_reservation/proc/Release(await = FALSE, datum/turf_empty_guard/clear_guard)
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
	var/list/ignored_roots_by_turf = guarded_release ? capture_reservation_ignored_roots(release_turfs) : null
	if(guarded_release && !islist(ignored_roots_by_turf))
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
	return QDELETED(reservation)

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

/// Exact pre-cordon area-index state. This runs only at phase boundaries: one scan of the world area (and, when it
/// exists, one scan of the cordon area) per affected z, regardless of footprint size.
/datum/turf_reservation/proc/secure_allocation_pool_area_indices_are_canonical(list/plan_bundle)
	var/list/turf/full_union = plan_bundle?["union"]
	var/area/world_area = GLOB.areas_by_type[world.area]
	if(!islist(full_union) || !length(full_union) || !world_area)
		return FALSE
	var/list/world_expectations = list()
	var/list/cordon_absence_expectations = list()
	for(var/turf/target as anything in full_union)
		if(!target || !isnull(world_expectations[target]))
			return FALSE
		world_expectations[target] = 1
		cordon_absence_expectations[target] = 0
	if(length(world_expectations) != length(full_union) \
		|| !reservation_turf_area_index_expectations_are_exact(world_expectations, world_area))
		return FALSE
	var/area/misc/cordon/cordon_area = GLOB.areas_by_type[/area/misc/cordon]
	return !cordon_area \
		|| reservation_turf_area_index_expectations_are_exact(cordon_absence_expectations, cordon_area)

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
	var/list/seen_cordon = list()
	for(var/turf/cordon_turf as anything in expected_cordon)
		var/list/initial_state = initial_states_by_turf[cordon_turf]
		if(!cordon_turf || seen_cordon[cordon_turf] || !islist(initial_state) \
			|| initial_state["area"] != world_area \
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
	if(length(seen_cordon) != length(expected_cordon))
		return FALSE

	for(var/turf/cordon_turf as anything in expected_cordon)
		LISTASSERTLEN(world_area.turfs_to_uncontain_by_zlevel, cordon_turf.z, list())
		LISTASSERTLEN(cordon_area.turfs_by_zlevel, cordon_turf.z, list())
		world_area.turfs_to_uncontain_by_zlevel[cordon_turf.z] += cordon_turf
		cordon_area.turfs_by_zlevel[cordon_turf.z] += cordon_turf
		cordon_area.contents += cordon_turf
		if(cordon_turf.loc != cordon_area)
			return FALSE

	for(var/z_key in cordon_by_z)
		var/z_level = text2num("[z_key]")
		var/list/turf/on_z = cordon_by_z[z_key]
		var/list/on_z_lookup = list()
		for(var/turf/cordon_turf as anything in on_z)
			on_z_lookup[cordon_turf] = TRUE

		LISTASSERTLEN(world_area.turfs_by_zlevel, z_level, list())
		var/list/world_index = world_area.turfs_by_zlevel[z_level]
		var/list/canonical_world_index = list()
		for(var/indexed_turf as anything in world_index)
			if(!on_z_lookup[indexed_turf])
				canonical_world_index += indexed_turf
		world_index.Cut()
		world_index += canonical_world_index

		LISTASSERTLEN(world_area.turfs_to_uncontain_by_zlevel, z_level, list())
		var/list/world_pending = world_area.turfs_to_uncontain_by_zlevel[z_level]
		var/list/canonical_world_pending = list()
		for(var/pending_turf as anything in world_pending)
			if(!on_z_lookup[pending_turf])
				canonical_world_pending += pending_turf
		world_pending.Cut()
		world_pending += canonical_world_pending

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

	var/list/world_absence_expectations = list()
	var/list/cordon_presence_expectations = list()
	for(var/turf/cordon_turf as anything in expected_cordon)
		var/list/initial_state = initial_states_by_turf[cordon_turf]
		world_absence_expectations[cordon_turf] = 0
		cordon_presence_expectations[cordon_turf] = 1
		if(!reservation_turf_matches_canonical_physics( \
			cordon_turf, \
			initial_state["type"], \
			initial_state["baseturfs"], \
			cordon_area, \
			RESERVATION_TURF, \
			TRUE, \
		) || SSmapping.used_turfs[cordon_turf] != src)
			return FALSE
	return reservation_turf_area_index_expectations_are_exact(world_absence_expectations, world_area) \
		&& reservation_turf_area_index_expectations_are_exact(cordon_presence_expectations, cordon_area)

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
	var/list/world_area_expectations = list()
	var/list/cordon_area_expectations = list()
	for(var/turf/target as anything in full_union)
		if(!target || full_union_lookup[target] || !seen_turfs[target])
			return FALSE
		full_union_lookup[target] = TRUE
		var/is_cordon = cordon_lookup[target] == TRUE
		world_area_expectations[target] = is_cordon ? 0 : 1
		cordon_area_expectations[target] = is_cordon ? 1 : 0
	return length(full_union_lookup) == length(full_union) \
		&& reservation_turf_area_index_expectations_are_exact( \
			world_area_expectations, \
			GLOB.areas_by_type[world.area], \
		) \
		&& reservation_turf_area_index_expectations_are_exact(cordon_area_expectations, cordon_area)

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
			if(!cordon_turf.empty(/turf/cordon, /turf/cordon, clear_guard = clear_guard))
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
	if(requires_server_release_clear_guard())
		return reserve_secure(width, height, z_size, z_reservation)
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
