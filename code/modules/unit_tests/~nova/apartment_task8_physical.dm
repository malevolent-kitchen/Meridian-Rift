
/// Observes whether a guarded synchronous release retains the entire reservation claim while each coordinate is
/// cleared. A rejected later coordinate lets the test distinguish an atomic withheld claim from an early publish.
/datum/turf_empty_guard/apartment_release_atomicity_test
	var/datum/turf_reservation/expected_reservation
	var/list/expected_union
	var/reject_prepare_index
	var/prepare_call_count = 0
	var/finish_call_count = 0
	var/list/turf/prepared_turfs = list()
	var/list/turf/deleted_turfs = list()
	var/list/turf/finished_turfs = list()
	var/claim_was_always_intact = TRUE
	var/retirement_call_count = 0
	var/retirement_observed_exact_publication = FALSE

/datum/turf_empty_guard/apartment_release_atomicity_test/New(
	datum/turf_reservation/reservation,
	list/turf/frozen_union,
	reject_prepare_index,
)
	. = ..()
	expected_reservation = reservation
	expected_union = frozen_union.Copy()
	src.reject_prepare_index = reject_prepare_index

/datum/turf_empty_guard/apartment_release_atomicity_test/Destroy()
	expected_reservation = null
	expected_union = null
	prepared_turfs = null
	deleted_turfs = null
	finished_turfs = null
	return ..()

/datum/turf_empty_guard/apartment_release_atomicity_test/proc/claim_is_intact()
	// qdel marks a datum before entering Destroy(); a secure subtype's Destroy() must still be able to prove that it
	// owns the complete physical claim while its release guard is running.
	if(!expected_reservation)
		return FALSE
	var/list/current_union = list()
	current_union |= expected_reservation.reserved_turfs
	current_union |= expected_reservation.cordon_turfs
	if(!apartment_same_turf_footprint(current_union, expected_union))
		return FALSE
	for(var/turf/claimed_turf as anything in expected_union)
		if(!claimed_turf || SSmapping.used_turfs[claimed_turf] != expected_reservation)
			return FALSE
		var/list/unused_on_z = SSmapping.unused_turfs["[claimed_turf.z]"]
		if(claimed_turf in unused_on_z)
			return FALSE
	return TRUE

/// Retirement now occurs only after the complete claim has been published into the reusable pool. Prove the exact
/// published state here while the reservation's frozen lists still make the expected union independently available.
/datum/turf_empty_guard/apartment_release_atomicity_test/proc/publication_is_exact()
	if(!expected_reservation || !apartment_same_turf_footprint(
		expected_reservation.reserved_turfs + expected_reservation.cordon_turfs,
		expected_union,
	))
		return FALSE
	var/area/world_area = GLOB.areas_by_type[world.area]
	var/static/list/ignored_pool_contents = typecacheof(list(/mob/dead, /obj/effect/landmark, /obj/docking_port))
	for(var/turf/target as anything in expected_union)
		var/list/unused_on_z = SSmapping.unused_turfs["[target.z]"]
		var/pool_occurrences = 0
		for(var/turf/pooled_turf as anything in unused_on_z)
			if(pooled_turf == target)
				pool_occurrences++
		var/list/remaining_contents = typecache_filter_list_reverse(
			target.get_all_contents_ignoring(),
			ignored_pool_contents,
		)
		remaining_contents -= target
		if(target.type != /turf/open/space \
			|| !reservation_baseturfs_equal(target.baseturfs, RESERVED_TURF_TYPE) \
			|| target.loc != world_area || target.blocks_air != TRUE \
			|| target.turf_flags != UNUSED_RESERVATION_TURF \
			|| SSmapping.used_turfs[target] || pool_occurrences != 1 \
			|| length(remaining_contents) || length(target.get_all_contents_type(/mob/living)))
			return FALSE
	return TRUE

/datum/turf_empty_guard/apartment_release_atomicity_test/prepare_turf(turf/target_turf, list/deletion_targets)
	prepare_call_count++
	prepared_turfs += target_turf
	if(!claim_is_intact())
		claim_was_always_intact = FALSE
	if(prepare_call_count == reject_prepare_index)
		return FALSE
	return TRUE

/datum/turf_empty_guard/apartment_release_atomicity_test/delete_target(turf/target_turf, atom/movable/target)
	deleted_turfs += target_turf
	return ..()

/datum/turf_empty_guard/apartment_release_atomicity_test/finish_turf(turf/target_turf, list/deletion_targets)
	finish_call_count++
	finished_turfs += target_turf
	if(!claim_is_intact())
		claim_was_always_intact = FALSE
	return TRUE

/datum/turf_empty_guard/apartment_release_atomicity_test/retire_after_success(list/turf/expected_footprint)
	SHOULD_NOT_SLEEP(TRUE)
	retirement_call_count++
	retirement_observed_exact_publication = publication_is_exact()
	return apartment_same_turf_footprint(expected_footprint, expected_union) \
		&& claim_was_always_intact && retirement_observed_exact_publication \
		&& prepare_call_count == length(expected_union) \
		&& finish_call_count == length(expected_union) \
		&& apartment_same_turf_footprint(prepared_turfs, expected_union) \
		&& apartment_same_turf_footprint(deleted_turfs, expected_union) \
		&& apartment_same_turf_footprint(finished_turfs, expected_union)

/// Only fixtures deliberately standing in for a server-created secure guard opt into this production capability.
/datum/turf_empty_guard/apartment_release_atomicity_test/secure

/datum/turf_empty_guard/apartment_release_atomicity_test/secure/is_secure_transaction_authority(list/turf/expected_footprint)
	return apartment_same_turf_footprint(expected_footprint, expected_union) && claim_is_intact()

/// One real deletion target per coordinate makes per-turf clear progress independently observable.
/obj/effect/apartment_physical_release_sentinel
	name = "apartment physical release sentinel"

/// Queues one deliberately sleeping ChangeTurf completion callback, then raw-locs living onto the replacement turf.
/// A guarded clear must keep this callback inside its synchronous transaction so the normalizer observes the living
/// residue before the reservation can retire its barrier or publish the coordinate.
/datum/apartment_physical_sleeping_turf_change_attacker
	var/turf/registered_turf
	var/mob/living/injected_living
	var/queue_count = 0
	var/callback_started_at
	var/callback_finished_at

/datum/apartment_physical_sleeping_turf_change_attacker/New(turf/target, mob/living/living_target)
	. = ..()
	registered_turf = target
	injected_living = living_target
	RegisterSignal(registered_turf, COMSIG_TURF_CHANGE, PROC_REF(on_turf_change))

/datum/apartment_physical_sleeping_turf_change_attacker/Destroy()
	UnregisterSignal(registered_turf, COMSIG_TURF_CHANGE)
	registered_turf = null
	injected_living = null
	return ..()

/datum/apartment_physical_sleeping_turf_change_attacker/proc/on_turf_change(
	turf/source,
	path,
	list/new_baseturfs,
	flags,
	list/post_change_callbacks,
)
	SIGNAL_HANDLER
	if(source != registered_turf || queue_count)
		return
	queue_count++
	post_change_callbacks += CALLBACK(src, PROC_REF(insert_living_after_sleep))

/// Intentionally sleeps and bypasses movement signals. The guarded caller's own exact content validation is the
/// authority which must reject the residue after this callback has synchronously returned.
/datum/apartment_physical_sleeping_turf_change_attacker/proc/insert_living_after_sleep(turf/new_turf)
	callback_started_at = world.time
	sleep(1)
	if(injected_living && !QDELETED(injected_living))
		injected_living.loc = new_turf
	callback_finished_at = world.time

/// Observes the state handed to a deferred ChangeTurf callback. The optional mutation happens only after the
/// observation, proving both halves of the contract: engine carryovers are scrubbed before callbacks, while a
/// callback's own mutation remains visible to the caller's final non-mutating canonical scan.
/datum/apartment_physical_canonical_turf_callback
	var/turf/registered_turf
	var/callback_count = 0
	var/observed_canonical_carryover_state = FALSE
	var/mutation_mode

/datum/apartment_physical_canonical_turf_callback/New(turf/target, mutation_mode)
	. = ..()
	registered_turf = target
	src.mutation_mode = mutation_mode == TRUE ? "physics" : mutation_mode
	RegisterSignal(registered_turf, COMSIG_TURF_CHANGE, PROC_REF(on_turf_change))

/datum/apartment_physical_canonical_turf_callback/Destroy()
	UnregisterSignal(registered_turf, COMSIG_TURF_CHANGE)
	registered_turf = null
	return ..()

/datum/apartment_physical_canonical_turf_callback/proc/on_turf_change(
	turf/source,
	path,
	list/new_baseturfs,
	flags,
	list/post_change_callbacks,
)
	SIGNAL_HANDLER
	if(source != registered_turf || callback_count)
		return
	post_change_callbacks += CALLBACK(src, PROC_REF(observe_replacement))

/datum/apartment_physical_canonical_turf_callback/proc/observe_replacement(turf/open/space/replacement)
	callback_count++
	observed_canonical_carryover_state = replacement \
		&& replacement.type == /turf/open/space \
		&& replacement.loc == GLOB.areas_by_type[world.area] \
		&& replacement.turf_flags == RESERVATION_TURF \
		&& replacement.blocks_air == TRUE \
		&& isnull(replacement.explosion_throw_details) \
		&& replacement.explosive_resistance == /turf/open/space::explosive_resistance \
		&& replacement.inherent_explosive_resistance == /turf/open/space::inherent_explosive_resistance \
		&& replacement.rcd_memory == /turf/open/space::rcd_memory \
		&& replacement.lattice_underneath == /turf/open/space::lattice_underneath \
		&& isnull(replacement.liquids) && isnull(replacement.lgroup) \
		&& isnull(replacement.pollution) && isnull(replacement.active_hotspot) \
		&& !(replacement in SSexplosions.lowturf) \
		&& !(replacement in SSexplosions.medturf) \
		&& !(replacement in SSexplosions.highturf) \
		&& !(replacement in SSexplosions.flameturf) \
		&& !(replacement in SSexplosions.throwturf) \
		&& !(replacement in SSexplosions.held_throwturf)
	switch(mutation_mode)
		if("physics")
			replacement.rcd_memory = RCD_MEMORY_WALL
			replacement.turf_flags = UNUSED_RESERVATION_TURF
			var/area/misc/cordon/cordon_area = GLOB.areas_by_type[/area/misc/cordon] || new
			cordon_area.contents += replacement
		if("blocks_air")
			replacement.blocks_air = FALSE
		if("area_index")
			var/area/world_area = GLOB.areas_by_type[world.area]
			LISTASSERTLEN(world_area.turfs_by_zlevel, replacement.z, list())
			world_area.turfs_by_zlevel[replacement.z] += replacement

/// Poisons a fill-inset coordinate at the final under-lock availability seam. The production caller must perform
/// one non-overridable admissibility scan after this overridable seam and before publish_secure_reservation_plan().
/datum/turf_reservation/condo/apartment_physical_publication_poison_test
	fill_inset = 1
	var/turf/poisoned_candidate
	var/original_density
	var/publication_call_count = 0
	var/list/turf/candidate_union

/datum/turf_reservation/condo/apartment_physical_publication_poison_test/secure_reservation_plan_is_available(
	list/plan_bundle,
	candidate_width,
	candidate_height,
	candidate_z_size,
)
	. = ..()
	if(!. || !SSmapping.clearing_reserved_turfs || poisoned_candidate)
		return
	var/list/layers = plan_bundle?["layers"]
	var/list/first_layer = layers?[1]
	var/turf/bottom_left = first_layer?["bottom_left"]
	var/turf/top_right = first_layer?["top_right"]
	if(!bottom_left || !top_right)
		return
	poisoned_candidate = locate(bottom_left.x + 1, bottom_left.y + 1, bottom_left.z)
	var/list/planned_reserved = first_layer?["reserved_turfs"]
	if(!poisoned_candidate || !(poisoned_candidate in planned_reserved))
		poisoned_candidate = null
		return
	candidate_union = plan_bundle?["union"]?.Copy()
	original_density = poisoned_candidate.density
	poisoned_candidate.density = !original_density

/datum/turf_reservation/condo/apartment_physical_publication_poison_test/publish_secure_reservation_plan(
	list/plan_bundle,
	candidate_width,
	candidate_height,
	candidate_z_size,
)
	publication_call_count++
	return ..()

/// Adds a duplicate raw world-area index only after one allocation ChangeTurf callback observes canonical
/// pre-callback state. The allocator must retain the whole published claim instead of silently repairing the index
/// while preparing its later cordon phase.
/datum/turf_reservation/condo/apartment_physical_atomicity_test/allocation_area_index_poison
	var/list/turf/candidate_union
	var/turf/attacked_turf
	var/datum/apartment_physical_canonical_turf_callback/attacker

/datum/turf_reservation/condo/apartment_physical_atomicity_test/allocation_area_index_poison/create_allocation_clear_guard(
	list/layer_plans,
	list/turf/frozen_union,
)
	candidate_union = frozen_union?.Copy()
	var/list/first_layer = layer_plans?[1]
	var/list/planned_reserved = first_layer?["reserved_turfs"]
	attacked_turf = planned_reserved?[1]
	if(attacked_turf)
		attacker = new(attacked_turf, "area_index")
	return ..()

/obj/effect/apartment_physical_qdel_race_sibling
	name = "apartment physical qdel race sibling"
	var/destroy_call_count = 0

/obj/effect/apartment_physical_qdel_race_sibling/Destroy(force)
	destroy_call_count++
	return ..()

/// Exercises qdel attempts made from inside the exact target's Destroy(). The injected living uses a raw loc write
/// deliberately: the physical barrier, rather than movement signaling, must preserve it and retain the full claim.
/obj/effect/apartment_physical_qdel_race_target
	name = "apartment physical qdel race target"
	var/race_mode
	var/destroy_call_count = 0
	var/cleanup_mode = FALSE
	var/mob/living/injected_living
	var/obj/effect/apartment_physical_qdel_race_sibling/sibling_target

/obj/effect/apartment_physical_qdel_race_target/Destroy(force)
	destroy_call_count++
	if(cleanup_mode)
		return ..()
	switch(race_mode)
		if("recursive_self")
			qdel(src, force = TRUE)
			if(injected_living)
				injected_living.loc = src
		if("tokenless_sibling")
			sibling_target = new(loc)
			qdel(sibling_target, force = TRUE)
			if(injected_living)
				injected_living.loc = sibling_target
	return ..()

/// Attempts both nonliving and living qdels wholly outside the guarded footprint while its own authorized Destroy()
/// is active. The physical barrier must reject both before either exterior target enters Destroy().
/obj/effect/apartment_physical_exterior_qdel_attacker
	name = "apartment physical exterior qdel attacker"
	var/destroy_call_count = 0
	var/cleanup_mode = FALSE
	var/obj/effect/apartment_physical_qdel_race_sibling/exterior_nonliving
	var/mob/living/exterior_living

/obj/effect/apartment_physical_exterior_qdel_attacker/Destroy(force)
	destroy_call_count++
	if(!cleanup_mode)
		qdel(exterior_nonliving, force = TRUE)
		qdel(exterior_living, force = TRUE)
	return ..()

/// Deliberately yields inside the outer target's PRE-qdel broadcast, then probes the barrier's lazy EXPIRED rules.
/// This intentionally cannot be marked SIGNAL_HANDLER: sleeping is the adversarial behavior under test.
/datum/apartment_physical_pre_qdel_expiry_attacker
	var/atom/movable/expected_target
	var/obj/effect/apartment_physical_qdel_race_sibling/exterior_nonliving
	var/mob/living/exterior_living
	var/triggered = FALSE
	var/start_time
	var/end_time

/datum/apartment_physical_pre_qdel_expiry_attacker/New(
	atom/movable/target,
	obj/effect/apartment_physical_qdel_race_sibling/nonliving_target,
	mob/living/living_target,
)
	. = ..()
	expected_target = target
	exterior_nonliving = nonliving_target
	exterior_living = living_target
	RegisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL, PROC_REF(on_pre_qdel))

/datum/apartment_physical_pre_qdel_expiry_attacker/Destroy()
	UnregisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL)
	expected_target = null
	exterior_nonliving = null
	exterior_living = null
	return ..()

/datum/apartment_physical_pre_qdel_expiry_attacker/proc/on_pre_qdel(
	datum/source,
	atom/movable/target,
	force,
	pre_destroy_token,
)
	if(triggered || target != expected_target || !force || !pre_destroy_token)
		return
	triggered = TRUE
	start_time = world.time
	sleep(1)
	end_time = world.time
	qdel(exterior_nonliving, force = TRUE)
	qdel(exterior_living, force = TRUE)

/// A later authorized target hides living beneath an already-QDELETED target from an earlier guarded coordinate.
/// Turf-only and current-target-only scans cannot see that ancestry because the earlier target has a null turf.
/obj/effect/apartment_physical_retained_identity_attacker
	name = "apartment physical retained identity attacker"
	var/destroy_call_count = 0
	var/cleanup_mode = FALSE
	var/atom/movable/hidden_parent
	var/mob/living/injected_living

/obj/effect/apartment_physical_retained_identity_attacker/Destroy(force)
	destroy_call_count++
	if(!cleanup_mode && hidden_parent && injected_living)
		injected_living.loc = hidden_parent
	return ..()

/// Records the exact publication state visible to COMSIG_TURF_RESERVATION_RELEASED listeners. Release callbacks
/// retire cordon signals, so they run after physical normalization but while the whole claim is still withheld.
/datum/apartment_release_signal_observer
	var/datum/turf_reservation/expected_reservation
	var/list/turf/expected_union
	var/list/turf/seen_turfs = list()
	var/observed_only_normalized_withheld_state = TRUE

/datum/apartment_release_signal_observer/New(datum/turf_reservation/reservation, list/turf/frozen_union)
	. = ..()
	expected_reservation = reservation
	expected_union = frozen_union.Copy()
	for(var/turf/target as anything in expected_union)
		RegisterSignal(target, COMSIG_TURF_RESERVATION_RELEASED, PROC_REF(on_released))

/datum/apartment_release_signal_observer/Destroy()
	for(var/turf/target as anything in expected_union)
		UnregisterSignal(target, COMSIG_TURF_RESERVATION_RELEASED)
	expected_reservation = null
	expected_union = null
	seen_turfs = null
	return ..()

/datum/apartment_release_signal_observer/proc/on_released(turf/source, datum/turf_reservation/released_reservation)
	SIGNAL_HANDLER
	if(released_reservation != expected_reservation || !(source in expected_union) || seen_turfs[source] \
		|| expected_reservation.release_in_progress != TRUE \
		|| !apartment_same_turf_footprint(expected_reservation.reserved_turfs + expected_reservation.cordon_turfs, expected_union) \
		|| SSmapping.used_turfs[source] != expected_reservation \
		|| (source in SSmapping.unused_turfs["[source.z]"]) \
		|| !(source.turf_flags & RESERVATION_TURF) || (source.turf_flags & UNUSED_RESERVATION_TURF) \
		|| source.type != /turf/open/space || source.loc != GLOB.areas_by_type[world.area] || source.blocks_air != TRUE)
		observed_only_normalized_withheld_state = FALSE
	seen_turfs[source] = TRUE

/// Makes a real ChangeTurf() request return its unchanged source coordinate so the guarded normalizer must prove
/// the canonical postcondition rather than treating any non-null return as success.
/datum/apartment_turf_change_blocker
	var/turf/blocked_turf
	var/call_count = 0

/datum/apartment_turf_change_blocker/New(turf/target)
	. = ..()
	blocked_turf = target
	RegisterSignal(blocked_turf, COMSIG_TURF_PRE_CHANGE, PROC_REF(block_change))

/datum/apartment_turf_change_blocker/Destroy()
	UnregisterSignal(blocked_turf, COMSIG_TURF_PRE_CHANGE)
	blocked_turf = null
	return ..()

/datum/apartment_turf_change_blocker/proc/block_change(turf/source, path, new_baseturfs, flags)
	SIGNAL_HANDLER
	call_count++
	return COMPONENT_BLOCK_TURF_CHANGE

/// A pass-through subtype gives red tests a cleanup-only no-op after they have captured the real parent Release()
/// behavior. The behavior under test always reaches the production implementation.
/datum/turf_reservation/apartment_legacy_release_test
	var/bypass_release_for_test_cleanup = FALSE

/datum/turf_reservation/apartment_legacy_release_test/Release(await = FALSE, datum/turf_empty_guard/clear_guard)
	if(bypass_release_for_test_cleanup)
		return TRUE
	return ..(await, clear_guard)

/datum/turf_reservation/condo/apartment_physical_atomicity_test
	var/bypass_release_for_test_cleanup = FALSE
	var/release_claim_integrity_check_count = 0

/datum/turf_reservation/condo/apartment_physical_atomicity_test/Release(await = FALSE, datum/turf_empty_guard/clear_guard)
	if(bypass_release_for_test_cleanup)
		return TRUE
	return ..(await, clear_guard)

/datum/turf_reservation/condo/apartment_physical_atomicity_test/release_claim_is_intact(list/turf/frozen_union)
	release_claim_integrity_check_count++
	return ..()

/// Exercises the generic caller-supplied guarded Release() contract without weakening the secure condo subtype.
/datum/turf_reservation/condo/apartment_physical_atomicity_test/generic/requires_server_release_clear_guard()
	return FALSE

/// Deterministic override of the narrow server-owned factory seam expected from secure apartment reservation
/// subtypes. The caller never supplies this guard; Release()/Destroy() must select it from the reservation itself.
/datum/turf_reservation/condo/apartment_physical_atomicity_test/factory
	var/factory_call_count = 0
	var/factory_reject_prepare_index
	var/list/turf/factory_union
	var/datum/turf_empty_guard/apartment_release_atomicity_test/secure/factory_guard

/datum/turf_reservation/condo/apartment_physical_atomicity_test/factory/create_release_clear_guard(list/turf/frozen_union)
	factory_call_count++
	factory_union = frozen_union?.Copy()
	factory_guard = new /datum/turf_empty_guard/apartment_release_atomicity_test/secure(src, frozen_union, factory_reject_prepare_index)
	return factory_guard

/datum/turf_reservation/district_block/apartment_physical_atomicity_test
	var/bypass_release_for_test_cleanup = FALSE
	var/factory_call_count = 0
	var/factory_reject_prepare_index
	var/list/turf/factory_union
	var/datum/turf_empty_guard/apartment_release_atomicity_test/secure/factory_guard

/datum/turf_reservation/district_block/apartment_physical_atomicity_test/Release(await = FALSE, datum/turf_empty_guard/clear_guard)
	if(bypass_release_for_test_cleanup)
		return TRUE
	return ..(await, clear_guard)

/datum/turf_reservation/district_block/apartment_physical_atomicity_test/create_release_clear_guard(list/turf/frozen_union)
	factory_call_count++
	factory_union = frozen_union?.Copy()
	factory_guard = new /datum/turf_empty_guard/apartment_release_atomicity_test/secure(src, frozen_union, factory_reject_prepare_index)
	return factory_guard

/// Keeps the real district-block guard factory while still giving failed RED fixtures a cleanup-only release bypass.
/datum/turf_reservation/district_block/apartment_physical_production_guard_test
	var/bypass_release_for_test_cleanup = FALSE

/datum/turf_reservation/district_block/apartment_physical_production_guard_test/Release(await = FALSE, datum/turf_empty_guard/clear_guard)
	if(bypass_release_for_test_cleanup)
		return TRUE
	return ..(await, clear_guard)

/// Injects a movement-hostile living identity only after the production allocator has built its complete immutable
/// candidate plan, but before its production barrier evacuates or publishes one coordinate.
/datum/turf_reservation/condo/apartment_physical_atomicity_test/cordon_refusal
	pre_cordon_distance = 1
	var/list/candidate_turfs
	var/list/candidate_cordon_turfs
	var/list/candidate_pre_cordon_turfs
	var/list/candidate_union
	var/list/candidate_initial_state
	var/turf/injection_turf
	var/mob/living/carbon/human/consistent/apartment_evacuation_blocked/injected_living

/datum/turf_reservation/condo/apartment_physical_atomicity_test/cordon_refusal/create_allocation_clear_guard(
	list/layer_plans,
	list/turf/frozen_union,
)
	var/list/first_layer = layer_plans?[1]
	var/list/planned_reserved = first_layer?["reserved_turfs"]
	var/list/planned_cordon = first_layer?["cordon_turfs"]
	var/list/planned_pre_cordon = first_layer?["pre_cordon_turfs"]
	candidate_turfs = planned_reserved?.Copy()
	candidate_cordon_turfs = planned_cordon?.Copy()
	candidate_pre_cordon_turfs = planned_pre_cordon?.Copy()
	candidate_union = frozen_union?.Copy()
	candidate_initial_state = list()
	for(var/turf/candidate_turf as anything in candidate_union)
		candidate_initial_state += list(list(
			"turf" = candidate_turf,
			"type" = candidate_turf.type,
			"area" = candidate_turf.loc,
			"baseturfs" = islist(candidate_turf.baseturfs) ? candidate_turf.baseturfs.Copy() : candidate_turf.baseturfs,
			"turf_flags" = candidate_turf.turf_flags,
			"blocks_air" = candidate_turf.blocks_air,
		))
	injection_turf = candidate_cordon_turfs[1]
	if(injection_turf)
		injected_living = new(injection_turf)
	return ..()

/datum/unit_test/apartment_physical_atomicity
	abstract_type = /datum/unit_test/apartment_physical_atomicity
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_physical_atomicity/proc/reservation_union(datum/turf_reservation/reservation)
	var/list/turf/union = list()
	union |= reservation.reserved_turfs
	union |= reservation.cordon_turfs
	return union

/datum/unit_test/apartment_physical_atomicity/proc/identity_lists_match_exactly(list/observed, list/expected)
	if(!islist(observed) || !islist(expected) || length(observed) != length(expected))
		return FALSE
	var/list/expected_lookup = list()
	for(var/datum/expected_entry as anything in expected)
		if(!expected_entry || expected_lookup[expected_entry])
			return FALSE
		expected_lookup[expected_entry] = TRUE
	var/list/observed_lookup = list()
	for(var/datum/observed_entry as anything in observed)
		if(!observed_entry || observed_lookup[observed_entry] || !expected_lookup[observed_entry])
			return FALSE
		observed_lookup[observed_entry] = TRUE
	return length(observed_lookup) == length(expected_lookup)

/datum/unit_test/apartment_physical_atomicity/proc/ordered_lists_match(list/observed, list/expected)
	if(!islist(observed) || !islist(expected) || length(observed) != length(expected))
		return FALSE
	for(var/index in 1 to length(expected))
		if(observed[index] != expected[index])
			return FALSE
	return TRUE

/datum/unit_test/apartment_physical_atomicity/proc/baseturfs_match(observed, expected)
	if(islist(observed) != islist(expected))
		return FALSE
	if(!islist(observed))
		return observed == expected
	return ordered_lists_match(observed, expected)

/datum/unit_test/apartment_physical_atomicity/proc/seed_release_sentinels(list/turf/frozen_union)
	var/list/obj/effect/apartment_physical_release_sentinel/sentinels = list()
	for(var/turf/target as anything in frozen_union)
		sentinels += new /obj/effect/apartment_physical_release_sentinel(target)
	return sentinels

/datum/unit_test/apartment_physical_atomicity/proc/all_sentinels_deleted(list/obj/effect/apartment_physical_release_sentinel/sentinels)
	for(var/obj/effect/apartment_physical_release_sentinel/sentinel as anything in sentinels)
		if(!QDELETED(sentinel))
			return FALSE
	return TRUE

/datum/unit_test/apartment_physical_atomicity/proc/release_queue_contains_turf(turf/target)
	for(var/datum/reservation_pool_packet/pending_packet as anything in SSmapping.lists_to_reserve)
		if(pending_packet?.frozen_lookup[target])
			return TRUE
	return FALSE

/datum/unit_test/apartment_physical_atomicity/proc/release_queue_intersects_union(list/turf/expected_union)
	for(var/turf/target as anything in expected_union)
		if(release_queue_contains_turf(target))
			return TRUE
	return FALSE

/datum/unit_test/apartment_physical_atomicity/proc/capture_release_queue_snapshot()
	var/list/snapshot = list()
	for(var/datum/reservation_pool_packet/pending_packet as anything in SSmapping.lists_to_reserve)
		snapshot += list(list(
			"packet" = pending_packet,
			"members" = pending_packet.frozen_turfs.Copy(),
		))
	return snapshot

/datum/unit_test/apartment_physical_atomicity/proc/release_queue_snapshot_contains_packet(
	list/snapshot,
	datum/reservation_pool_packet/candidate_packet,
)
	for(var/list/record as anything in snapshot)
		if(record["packet"] == candidate_packet)
			return TRUE
	return FALSE

/datum/unit_test/apartment_physical_atomicity/proc/new_release_queue_packets(list/snapshot)
	var/list/new_packets = list()
	for(var/datum/reservation_pool_packet/pending_packet as anything in SSmapping.lists_to_reserve)
		if(!release_queue_snapshot_contains_packet(snapshot, pending_packet))
			new_packets += pending_packet
	return new_packets

/datum/unit_test/apartment_physical_atomicity/proc/release_queue_added_exact_packet(list/snapshot, list/turf/expected_union)
	var/list/new_packets = new_release_queue_packets(snapshot)
	if(length(new_packets) != 1)
		return FALSE
	var/datum/reservation_pool_packet/packet = new_packets[1]
	return identity_lists_match_exactly(packet.frozen_turfs, expected_union)

/datum/unit_test/apartment_physical_atomicity/proc/release_queue_matches_snapshot(list/snapshot)
	if(length(SSmapping.lists_to_reserve) != length(snapshot))
		return FALSE
	for(var/index in 1 to length(snapshot))
		var/list/record = snapshot[index]
		var/datum/reservation_pool_packet/current_packet = SSmapping.lists_to_reserve[index]
		if(current_packet != record["packet"] \
			|| !ordered_lists_match(current_packet.frozen_turfs, record["members"]))
			return FALSE
	return TRUE

/datum/unit_test/apartment_physical_atomicity/proc/union_is_claimed_by(
	datum/turf_reservation/reservation,
	list/turf/expected_union,
)
	var/list/current_union = reservation_union(reservation)
	if(!apartment_same_turf_footprint(current_union, expected_union))
		return FALSE
	for(var/turf/target as anything in expected_union)
		if(SSmapping.used_turfs[target] != reservation)
			return FALSE
	return TRUE

/datum/unit_test/apartment_physical_atomicity/proc/union_is_withheld(list/turf/expected_union)
	for(var/turf/target as anything in expected_union)
		var/list/unused_on_z = SSmapping.unused_turfs["[target.z]"]
		if((target in unused_on_z) || release_queue_contains_turf(target))
			return FALSE
	return TRUE

/// Matches the mapping worker's final pool contract for test-only teardown without yielding through unrelated queued
/// work. This is deliberately not behavior under test; all assertions capture state before cleanup begins.
/datum/unit_test/apartment_physical_atomicity/proc/normalize_fixture_turf(turf/target)
	var/list/unused_on_z = SSmapping.unused_turfs["[target.z]"]
	if(target in unused_on_z)
		return
	target.empty(RESERVED_TURF_TYPE, RESERVED_TURF_TYPE, null, TRUE)
	LAZYINITLIST(SSmapping.unused_turfs["[target.z]"])
	SSmapping.unused_turfs["[target.z]"] |= target
	var/area/world_area = GLOB.areas_by_type[world.area]
	var/area/old_area = target.loc
	if(old_area != world_area)
		LISTASSERTLEN(old_area.turfs_to_uncontain_by_zlevel, target.z, list())
		old_area.turfs_to_uncontain_by_zlevel[target.z] += target
		world_area.contents += target
	LISTASSERTLEN(world_area.turfs_by_zlevel, target.z, list())
	LISTASSERTLEN(world_area.turfs_to_uncontain_by_zlevel, target.z, list())
	world_area.turfs_to_uncontain_by_zlevel[target.z] -= target
	world_area.turfs_by_zlevel[target.z] -= target
	world_area.turfs_by_zlevel[target.z] += target
	target.turf_flags = UNUSED_RESERVATION_TURF
	target.blocks_air = TRUE

/datum/unit_test/apartment_physical_atomicity/proc/pool_turf_is_normalized(turf/target)
	var/list/unused_on_z = SSmapping.unused_turfs["[target.z]"]
	return target.type == /turf/open/space \
		&& target.loc == GLOB.areas_by_type[world.area] \
		&& baseturfs_match(target.baseturfs, RESERVED_TURF_TYPE) \
		&& target.turf_flags == UNUSED_RESERVATION_TURF \
		&& target.blocks_air == TRUE \
		&& (target in unused_on_z) \
		&& !SSmapping.used_turfs[target]

/datum/unit_test/apartment_physical_atomicity/proc/explosion_queues_contain(turf/target)
	return (target in SSexplosions.lowturf) \
		|| (target in SSexplosions.medturf) \
		|| (target in SSexplosions.highturf) \
		|| (target in SSexplosions.flameturf) \
		|| (target in SSexplosions.throwturf) \
		|| (target in SSexplosions.held_throwturf)

/// Removes only this fixture's identities from each packet's complete state graph. A mixed packet keeps its datum
/// identity and unrelated frozen members; an emptied fixture-only packet is completed and disposed. Remaining
/// fixture turfs are normalized directly so an expected RED cannot leak work into a later unit test.
/datum/unit_test/apartment_physical_atomicity/proc/cleanup_test_reservation(
	datum/turf_reservation/reservation,
	list/turf/frozen_union,
	list/queue_snapshot,
	list/obj/effect/apartment_physical_release_sentinel/sentinels,
)
	var/list/fixture_lookup = list()
	for(var/turf/target as anything in frozen_union)
		fixture_lookup[target] = TRUE
	for(var/datum/reservation_pool_packet/pending_packet as anything in SSmapping.lists_to_reserve.Copy())
		var/packet_index = SSmapping.lists_to_reserve.Find(pending_packet)
		var/had_fixture_member = FALSE
		for(var/turf/queued_turf as anything in pending_packet.frozen_turfs.Copy())
			if(!fixture_lookup[queued_turf])
				continue
			had_fixture_member = TRUE
			pending_packet.frozen_turfs -= queued_turf
			pending_packet.frozen_lookup -= queued_turf
			pending_packet.pending_turfs -= queued_turf
			pending_packet.staged_turfs -= queued_turf
			pending_packet.staged_lookup -= queued_turf
			pending_packet.failures -= queued_turf
			if(pending_packet.active_turf == queued_turf)
				pending_packet.active_turf = null
			if(SSmapping.reservation_turfs_normalizing[queued_turf] == pending_packet)
				SSmapping.reservation_turfs_normalizing -= queued_turf
		if(!had_fixture_member)
			continue
		if(islist(pending_packet.source_turfs))
			var/list/kept_source_turfs = list()
			for(var/turf/source_turf as anything in pending_packet.source_turfs)
				if(!fixture_lookup[source_turf])
					kept_source_turfs += source_turf
			pending_packet.source_turfs.Cut()
			pending_packet.source_turfs += kept_source_turfs
		if(length(pending_packet.frozen_turfs) \
			|| release_queue_snapshot_contains_packet(queue_snapshot, pending_packet))
			continue
		if(packet_index)
			SSmapping.lists_to_reserve.Cut(packet_index, packet_index + 1)
		pending_packet.finish(FALSE)
		qdel(pending_packet)

	for(var/obj/effect/apartment_physical_release_sentinel/sentinel as anything in sentinels)
		if(!QDELETED(sentinel))
			qdel(sentinel, force = TRUE)
	for(var/turf/target as anything in frozen_union)
		SEND_SIGNAL(target, COMSIG_TURF_RESERVATION_RELEASED, reservation)
		if(SSmapping.used_turfs[target] == reservation)
			SSmapping.used_turfs -= target
		normalize_fixture_turf(target)
	if(reservation && !QDELETED(reservation))
		reservation.reserved_turfs.Cut()
		reservation.cordon_turfs.Cut()
		reservation.pre_cordon_turfs.Cut()
		reservation.bottom_left_turfs.Cut()
		reservation.top_right_turfs.Cut()
		if("server_release_clear_guard" in reservation.vars)
			var/datum/apartment_living_arrival_barrier/retained_barrier = reservation.vars["server_release_clear_guard"]
			if(retained_barrier && !QDELETED(retained_barrier))
				retained_barrier.release()
				retained_barrier.recovery_only_delete_target = null
				qdel(retained_barrier)
			reservation.vars["server_release_clear_guard"] = null
		if("quarantined" in reservation.vars)
			reservation.vars["quarantined"] = FALSE
			reservation.vars["quarantine_reason"] = null
		if("bypass_release_for_test_cleanup" in reservation.vars)
			reservation.vars["bypass_release_for_test_cleanup"] = TRUE
		qdel(reservation)
	return release_queue_matches_snapshot(queue_snapshot)

/datum/unit_test/apartment_physical_atomicity/proc/cleanup_recursive_living_guard(
	datum/apartment_living_arrival_barrier/barrier,
	obj/apartment_policy_test_node/container/root,
	mob/living/carbon/human/consistent/nested_living,
	turf/safe_turf,
)
	barrier.release()
	qdel(barrier)
	if(!QDELETED(root))
		root.forceMove(safe_turf)
		qdel(root, force = TRUE)
	if(!QDELETED(nested_living))
		nested_living.forceMove(safe_turf)
		qdel(nested_living, force = TRUE)

/datum/unit_test/turf_reservation_unguarded_release_remains_async
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/turf_reservation_unguarded_release_remains_async/Run()
	var/datum/turf_reservation/apartment_legacy_release_test/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/apartment_legacy_release_test,
	)
	TEST_ASSERT(reservation, "The ordinary Release() compatibility fixture must allocate a real reservation.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/list/obj/effect/apartment_physical_release_sentinel/sentinels = seed_release_sentinels(frozen_union)
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list(
		"initial_claim_was_valid" = union_is_claimed_by(reservation, frozen_union),
	)

	reservation.Release()

	results["released_lists_immediately"] = !length(reservation.reserved_turfs) && !length(reservation.cordon_turfs)
	results["used_claim_released_immediately"] = TRUE
	results["not_yet_published_as_unused"] = TRUE
	for(var/turf/target as anything in frozen_union)
		if(SSmapping.used_turfs[target] == reservation)
			results["used_claim_released_immediately"] = FALSE
		if(target in SSmapping.unused_turfs["[target.z]"])
			results["not_yet_published_as_unused"] = FALSE
	results["sentinels_untouched"] = TRUE
	for(var/obj/effect/apartment_physical_release_sentinel/sentinel as anything in sentinels)
		if(QDELETED(sentinel))
			results["sentinels_untouched"] = FALSE
			break
	results["queued_exact_union"] = release_queue_added_exact_packet(queue_snapshot, frozen_union)
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, sentinels)

	TEST_ASSERT(length(frozen_union), "The ordinary Release() compatibility fixture must own a nonempty turf union.")
	TEST_ASSERT(results["initial_claim_was_valid"], "The ordinary Release() compatibility fixture must begin with one exact used-turf claim.")
	TEST_ASSERT(results["released_lists_immediately"] && results["used_claim_released_immediately"], "Ordinary Release() must preserve its legacy immediate ownership handoff.")
	TEST_ASSERT(results["not_yet_published_as_unused"] && results["sentinels_untouched"], "Ordinary Release() must remain asynchronous instead of clearing inline.")
	TEST_ASSERT(results["queued_exact_union"], "Ordinary Release() must enqueue one exact, duplicate-free reserved-plus-cordon packet with no extras.")
	TEST_ASSERT(results["queue_restored"], "Ordinary Release() teardown must reconcile only fixture-owned queued work back to the exact baseline.")

TEST_FOCUS(/datum/unit_test/turf_reservation_unguarded_release_remains_async)

/datum/unit_test/turf_reservation_empty_unguarded_release_enqueues_nothing
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/turf_reservation_empty_unguarded_release_enqueues_nothing/Run()
	var/datum/turf_reservation/apartment_legacy_release_test/reservation = new
	var/list/queue_snapshot = capture_release_queue_snapshot()

	reservation.Release()

	var/list/results = list(
		"added_packet_count" = length(new_release_queue_packets(queue_snapshot)),
	)
	results["queue_restored"] = cleanup_test_reservation(reservation, list(), queue_snapshot, list())
	TEST_ASSERT_EQUAL(results["added_packet_count"], 0, "Release() with no owned coordinates must not enqueue an empty mapping-worker packet.")
	TEST_ASSERT(results["queue_restored"], "Empty Release() teardown must restore the exact pre-test queue.")

TEST_FOCUS(/datum/unit_test/turf_reservation_empty_unguarded_release_enqueues_nothing)

/datum/unit_test/apartment_guarded_release_retains_claim_until_later_clear_failure
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_guarded_release_retains_claim_until_later_clear_failure/Run()
	var/datum/turf_reservation/condo/apartment_physical_atomicity_test/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test/generic,
	)
	TEST_ASSERT(reservation, "The guarded Release() failure fixture must allocate a real condo reservation.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/list/obj/effect/apartment_physical_release_sentinel/sentinels = seed_release_sentinels(frozen_union)
	var/datum/turf_empty_guard/apartment_release_atomicity_test/guard = new(reservation, frozen_union, 2)
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list(
		"expected_reserved" = reservation.reserved_turfs.Copy(),
		"expected_cordon" = reservation.cordon_turfs.Copy(),
	)

	results["release_result"] = reservation.Release(TRUE, guard)

	results["prepared_exactly"] = identity_lists_match_exactly(guard.prepared_turfs, list(frozen_union[1], frozen_union[2]))
	results["deleted_exactly"] = identity_lists_match_exactly(guard.deleted_turfs, list(frozen_union[1]))
	results["finished_exactly"] = identity_lists_match_exactly(guard.finished_turfs, list(frozen_union[1]))
	results["first_distinct_coordinate_was_deleted"] = QDELETED(sentinels[1])
	results["second_distinct_coordinate_survived"] = !QDELETED(sentinels[2]) && get_turf(sentinels[2]) == frozen_union[2]
	results["claim_stayed_intact_during_clear"] = guard.claim_was_always_intact
	results["full_lists_retained"] = apartment_same_turf_footprint(reservation.reserved_turfs, results["expected_reserved"]) \
		&& apartment_same_turf_footprint(reservation.cordon_turfs, results["expected_cordon"])
	results["full_claim_retained"] = union_is_claimed_by(reservation, frozen_union)
	results["full_claim_withheld"] = union_is_withheld(frozen_union)
	results["was_quarantined"] = reservation.quarantined
	results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, sentinels)
	qdel(guard)

	TEST_ASSERT(length(results["expected_cordon"]), "The guarded Release() failure fixture must exercise a real cordon as part of the frozen union.")
	TEST_ASSERT(isnum(results["release_result"]) && results["release_result"] == FALSE, "A later guarded clear rejection must make synchronous Release() report exact FALSE.")
	TEST_ASSERT(results["prepared_exactly"], "The deterministic refusal must prepare exactly the first two distinct coordinates, once each and with no extras.")
	TEST_ASSERT(results["deleted_exactly"] && results["finished_exactly"], "Only the first distinct coordinate may delete and finish before the second coordinate refuses.")
	TEST_ASSERT(results["first_distinct_coordinate_was_deleted"] && results["second_distinct_coordinate_survived"], "A later refusal must prove real partial progress: the first coordinate's sentinel is deleted while the second survives in place.")
	TEST_ASSERT(results["claim_stayed_intact_during_clear"], "Every guarded clear callback must observe the complete reserved-plus-cordon claim still owned.")
	TEST_ASSERT(results["full_lists_retained"] && results["full_claim_retained"], "A later clear failure must retain the complete reservation lists and used-turf ownership.")
	TEST_ASSERT(results["full_claim_withheld"], "A failed guarded release must not publish any coordinate as unused or queue it for publication.")
	TEST_ASSERT(results["was_quarantined"], "A partial guarded clear failure must quarantine its condo reservation.")
	TEST_ASSERT(results["no_packet_was_queued"], "A failed guarded release must enqueue no mapping-worker packet.")
	TEST_ASSERT(results["queue_restored"], "Failed guarded-release teardown must restore the exact pre-test queue.")

TEST_FOCUS(/datum/unit_test/apartment_guarded_release_retains_claim_until_later_clear_failure)

/datum/unit_test/apartment_guarded_release_rejects_blocked_turf_replacement
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_guarded_release_rejects_blocked_turf_replacement/Run()
	var/datum/turf_reservation/condo/apartment_physical_atomicity_test/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test/generic,
	)
	TEST_ASSERT(reservation, "The guarded ChangeTurf refusal fixture must allocate a real condo reservation.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/list/obj/effect/apartment_physical_release_sentinel/sentinels = seed_release_sentinels(frozen_union)
	var/turf/blocked_turf = reservation.cordon_turfs[1]
	var/blocked_type = blocked_turf?.type
	var/datum/apartment_turf_change_blocker/blocker = new(blocked_turf)
	var/datum/turf_empty_guard/apartment_release_atomicity_test/guard = new(reservation, frozen_union)
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list(
		"expected_reserved" = reservation.reserved_turfs.Copy(),
		"expected_cordon" = reservation.cordon_turfs.Copy(),
	)

	results["release_result"] = reservation.Release(TRUE, guard)
	results["blocker_ran_once"] = blocker.call_count == 1
	results["blocked_coordinate_stayed_unreplaced"] = blocked_turf?.type == blocked_type
	results["full_lists_retained"] = apartment_same_turf_footprint(reservation.reserved_turfs, results["expected_reserved"]) \
		&& apartment_same_turf_footprint(reservation.cordon_turfs, results["expected_cordon"])
	results["full_claim_retained"] = union_is_claimed_by(reservation, frozen_union)
	results["full_claim_withheld"] = union_is_withheld(frozen_union)
	results["was_quarantined"] = reservation.quarantined
	results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)
	qdel(blocker)
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, sentinels)
	qdel(guard)

	TEST_ASSERT(blocked_turf && blocked_type == /turf/cordon, "The fixture must target a real non-pool cordon turf so ChangeTurf cannot legitimately no-op.")
	TEST_ASSERT(isnum(results["release_result"]) && results["release_result"] == FALSE, "A blocked ChangeTurf must make guarded synchronous Release() report exact FALSE.")
	TEST_ASSERT(results["blocker_ran_once"] && results["blocked_coordinate_stayed_unreplaced"], "The test must prove a real turf-change veto left the target's noncanonical type in place.")
	TEST_ASSERT(results["full_lists_retained"] && results["full_claim_retained"], "A blocked turf replacement must retain the exact complete reservation claim.")
	TEST_ASSERT(results["full_claim_withheld"] && results["was_quarantined"], "A blocked turf replacement must quarantine without publishing any coordinate unused.")
	TEST_ASSERT(results["no_packet_was_queued"] && results["queue_restored"], "A blocked guarded release must not enqueue deferred destructive work or disturb the queue baseline.")

TEST_FOCUS(/datum/unit_test/apartment_guarded_release_rejects_blocked_turf_replacement)

/datum/unit_test/apartment_guarded_release_success_is_synchronous_and_single_shot
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_guarded_release_success_is_synchronous_and_single_shot/Run()
	var/datum/turf_reservation/condo/apartment_physical_atomicity_test/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test/generic,
	)
	TEST_ASSERT(reservation, "The guarded Release() success fixture must allocate a real condo reservation.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/list/obj/effect/apartment_physical_release_sentinel/sentinels = seed_release_sentinels(frozen_union)
	var/datum/turf_empty_guard/apartment_release_atomicity_test/guard = new(reservation, frozen_union)
	var/datum/apartment_release_signal_observer/release_observer = new(reservation, frozen_union)
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	reservation.release_claim_integrity_check_count = 0
	results["release_result"] = reservation.Release(TRUE, guard)
	results["release_claim_integrity_check_count"] = reservation.release_claim_integrity_check_count
	results["prepared_exactly"] = identity_lists_match_exactly(guard.prepared_turfs, frozen_union)
	results["deleted_exactly"] = identity_lists_match_exactly(guard.deleted_turfs, frozen_union)
	results["finished_exactly"] = identity_lists_match_exactly(guard.finished_turfs, frozen_union)
	results["all_sentinels_were_deleted"] = all_sentinels_deleted(sentinels)
	results["claim_stayed_intact_during_clear"] = guard.claim_was_always_intact
	results["retirement_call_count"] = guard.retirement_call_count
	results["retirement_observed_exact_publication"] = guard.retirement_observed_exact_publication
	results["no_packet_after_release"] = release_queue_matches_snapshot(queue_snapshot)
	results["signals_saw_normalized_withheld_state"] = release_observer.observed_only_normalized_withheld_state \
		&& identity_lists_match_exactly(release_observer.seen_turfs, frozen_union)
	results["all_coordinates_are_normalized"] = TRUE
	for(var/turf/target as anything in frozen_union)
		if(!pool_turf_is_normalized(target))
			results["all_coordinates_are_normalized"] = FALSE
			break
	qdel(release_observer)
	qdel(reservation, force = TRUE)
	results["destroy_did_not_queue_again"] = release_queue_matches_snapshot(queue_snapshot)
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, sentinels)
	qdel(guard)

	TEST_ASSERT(results["release_result"] == TRUE, "A fully accepted guarded synchronous Release() must report exact TRUE.")
	TEST_ASSERT_EQUAL(results["release_claim_integrity_check_count"], 6, "Guarded Release() must perform exactly six full claim checks independent of footprint size: initial ownership, pre-area-prep, post-area-prep, post-normalization, post-signal, and no-yield commit entry.")
	TEST_ASSERT(results["prepared_exactly"] && results["deleted_exactly"] && results["finished_exactly"], "Guarded synchronous release must prepare, delete, and finish the exact complete union once per coordinate with no duplicates or extras.")
	TEST_ASSERT(results["all_sentinels_were_deleted"], "Successful guarded release must perform a real deletion on every distinct reserved and cordon coordinate.")
	TEST_ASSERT(results["claim_stayed_intact_during_clear"], "A successful guarded release must retain its complete claim through the final guarded clear.")
	TEST_ASSERT(results["retirement_call_count"] == 1 && results["retirement_observed_exact_publication"], "Guarded Release() must retire exactly once, only after every coordinate has reached the exact canonical published-unused state.")
	TEST_ASSERT(results["no_packet_after_release"], "Guarded synchronous Release() must not leave deferred mapping-worker work behind.")
	TEST_ASSERT(results["signals_saw_normalized_withheld_state"], "Every release signal must fire exactly once after full physical normalization while the complete claim is still owned and withheld from the unused pool.")
	TEST_ASSERT(results["all_coordinates_are_normalized"], "Successful release must publish every coordinate with the mapping pool's exact type, area, baseturf, flags, blocks_air, and ownership contract.")
	TEST_ASSERT(results["destroy_did_not_queue_again"], "Destroy after a completed guarded release must not queue a second or empty release packet.")
	TEST_ASSERT(results["queue_restored"], "Successful guarded-release teardown must preserve the exact pre-test queue.")

TEST_FOCUS(/datum/unit_test/apartment_guarded_release_success_is_synchronous_and_single_shot)

/datum/unit_test/apartment_secure_reservation_release_selects_server_guard
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_secure_reservation_release_selects_server_guard/Run()
	var/list/reservation_types = list(
		/datum/turf_reservation/condo/apartment_physical_atomicity_test/factory,
		/datum/turf_reservation/district_block/apartment_physical_atomicity_test,
	)
	for(var/reservation_type as anything in reservation_types)
		var/datum/turf_reservation/reservation = SSmapping.request_turf_block_reservation(
			2,
			2,
			1,
			reservation_type = reservation_type,
		)
		if(!reservation)
			TEST_FAIL("[reservation_type] must allocate a real reservation for its server-owned Release() guard test.")
			continue
		var/list/turf/frozen_union = reservation_union(reservation)
		var/list/obj/effect/apartment_physical_release_sentinel/sentinels = seed_release_sentinels(frozen_union)
		reservation.vars["factory_reject_prepare_index"] = 2
		var/list/queue_snapshot = capture_release_queue_snapshot()
		var/list/results = list()

		results["release_result"] = call(reservation, "Release")(TRUE)

		var/datum/turf_empty_guard/apartment_release_atomicity_test/secure/guard = reservation.vars["factory_guard"]
		results["factory_call_count"] = reservation.vars["factory_call_count"]
		results["factory_received_exact_union"] = identity_lists_match_exactly(reservation.vars["factory_union"], frozen_union)
		results["exact_lifecycle"] = guard \
			&& identity_lists_match_exactly(guard.prepared_turfs, list(frozen_union[1], frozen_union[2])) \
			&& identity_lists_match_exactly(guard.deleted_turfs, list(frozen_union[1])) \
			&& identity_lists_match_exactly(guard.finished_turfs, list(frozen_union[1]))
		results["real_partial_delete"] = QDELETED(sentinels[1]) \
			&& !QDELETED(sentinels[2]) \
			&& get_turf(sentinels[2]) == frozen_union[2]
		results["guard_saw_intact_claim"] = guard?.claim_was_always_intact
		results["claim_retained"] = union_is_claimed_by(reservation, frozen_union)
		results["claim_withheld"] = union_is_withheld(frozen_union)
		results["was_quarantined"] = !!reservation.vars["quarantined"]
		results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)
		results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, sentinels)
		qdel(guard)

		TEST_ASSERT_EQUAL(results["factory_call_count"], 1, "[reservation_type] Release(TRUE) must select exactly one server-owned guard when its caller omits one.")
		TEST_ASSERT(results["factory_received_exact_union"], "[reservation_type] must freeze the exact reserved-plus-cordon union before creating its guard.")
		TEST_ASSERT(isnum(results["release_result"]) && results["release_result"] == FALSE, "[reservation_type] must report exact FALSE when its own guard refuses the second coordinate.")
		TEST_ASSERT(results["exact_lifecycle"] && results["real_partial_delete"], "[reservation_type] must prepare two exact coordinates but delete/finish only the first before refusal.")
		TEST_ASSERT(results["guard_saw_intact_claim"] && results["claim_retained"], "[reservation_type] must retain its full list and used-turf claim through partial clearing.")
		TEST_ASSERT(results["claim_withheld"] && results["no_packet_was_queued"], "[reservation_type] must withhold its complete union after partial clearing.")
		TEST_ASSERT(results["was_quarantined"], "[reservation_type] must quarantine after a partial physical clear.")
		TEST_ASSERT(results["queue_restored"], "[reservation_type] direct-release teardown must restore the exact pre-test queue.")

TEST_FOCUS(/datum/unit_test/apartment_secure_reservation_release_selects_server_guard)

/datum/unit_test/apartment_secure_reservation_production_guard
	abstract_type = /datum/unit_test/apartment_secure_reservation_production_guard
	parent_type = /datum/unit_test/apartment_physical_atomicity
	var/reservation_type

/datum/unit_test/apartment_secure_reservation_production_guard/Run()
	var/datum/turf_reservation/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = reservation_type,
	)
	TEST_ASSERT(reservation, "[reservation_type] must allocate a real reservation for its production-guard test.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/list/obj/effect/apartment_physical_release_sentinel/sentinels = seed_release_sentinels(frozen_union)
	var/turf/original_turf = reservation.reserved_turfs[1]
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/apartment_evacuation_blocked/blocked_living = allocate(
		/mob/living/carbon/human/consistent/apartment_evacuation_blocked,
		original_turf,
	)
	var/fixture_ready = original_turf && safe_turf && blocked_living
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	results["release_result"] = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/retained_guard = reservation.vars["server_release_clear_guard"]
	results["production_guard_retained"] = retained_guard \
		&& retained_guard.matches_footprint(frozen_union) \
		&& !retained_guard.sealed
	results["living_survived_in_place"] = !QDELETED(blocked_living) && blocked_living.loc == original_turf
	results["all_sentinels_survived"] = TRUE
	for(var/obj/effect/apartment_physical_release_sentinel/sentinel as anything in sentinels)
		if(QDELETED(sentinel))
			results["all_sentinels_survived"] = FALSE
			break
	results["claim_retained"] = union_is_claimed_by(reservation, frozen_union)
	results["claim_withheld"] = union_is_withheld(frozen_union)
	results["was_quarantined"] = !!reservation.vars["quarantined"]
	results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)
	blocked_living.block_apartment_evacuation = FALSE
	if(safe_turf)
		blocked_living.forceMove(safe_turf)
	qdel(blocked_living)
	if(retained_guard && !QDELETED(retained_guard))
		retained_guard.release()
		qdel(retained_guard)
	reservation.vars["server_release_clear_guard"] = null
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, sentinels)

	TEST_ASSERT(fixture_ready, "[reservation_type] production-guard fixture must create a real hostile living occupant and safe cleanup destination.")
	TEST_ASSERT(isnum(results["release_result"]) && results["release_result"] == FALSE, "[reservation_type] must report exact FALSE when its production guard cannot evacuate living.")
	TEST_ASSERT(results["production_guard_retained"], "[reservation_type] must retain its exact unsealed production barrier as recovery evidence.")
	TEST_ASSERT(results["living_survived_in_place"] && results["all_sentinels_survived"], "[reservation_type] production preflight refusal must preserve all identities before destructive clearing.")
	TEST_ASSERT(results["claim_retained"] && results["claim_withheld"] && results["was_quarantined"], "[reservation_type] must quarantine and retain its complete withheld claim after production preflight refusal.")
	TEST_ASSERT(results["no_packet_was_queued"] && results["queue_restored"], "[reservation_type] production guard refusal must not enqueue destructive worker work or disturb the queue baseline.")

/datum/unit_test/apartment_secure_condo_release_uses_production_guard
	parent_type = /datum/unit_test/apartment_secure_reservation_production_guard
	reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test

TEST_FOCUS(/datum/unit_test/apartment_secure_condo_release_uses_production_guard)

/datum/unit_test/apartment_secure_district_release_uses_production_guard
	parent_type = /datum/unit_test/apartment_secure_reservation_production_guard
	reservation_type = /datum/turf_reservation/district_block/apartment_physical_production_guard_test

TEST_FOCUS(/datum/unit_test/apartment_secure_district_release_uses_production_guard)

/datum/unit_test/apartment_secure_reservation_direct_qdel
	abstract_type = /datum/unit_test/apartment_secure_reservation_direct_qdel
	parent_type = /datum/unit_test/apartment_physical_atomicity
	var/reservation_type

/datum/unit_test/apartment_secure_reservation_direct_qdel/Run()
	var/datum/turf_reservation/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = reservation_type,
	)
	TEST_ASSERT(reservation, "[reservation_type] must allocate a real reservation for its direct-qdel test.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/list/expected_reserved = reservation.reserved_turfs.Copy()
	var/list/expected_cordon = reservation.cordon_turfs.Copy()
	var/list/obj/effect/apartment_physical_release_sentinel/sentinels = seed_release_sentinels(frozen_union)
	reservation.vars["factory_reject_prepare_index"] = 2
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	qdel(reservation, force = TRUE)

	results["reservation_was_retained"] = !QDELETED(reservation) && isnull(reservation.gc_destroyed)
	results["factory_was_not_called"] = reservation.vars["factory_call_count"] == 0 \
		&& isnull(reservation.vars["factory_guard"]) \
		&& isnull(reservation.vars["server_release_clear_guard"])
	results["no_coordinate_was_cleared"] = TRUE
	for(var/obj/effect/apartment_physical_release_sentinel/sentinel as anything in sentinels)
		if(QDELETED(sentinel))
			results["no_coordinate_was_cleared"] = FALSE
			break
	results["full_lists_retained"] = apartment_same_turf_footprint(reservation.reserved_turfs, expected_reserved) \
		&& apartment_same_turf_footprint(reservation.cordon_turfs, expected_cordon)
	results["claim_retained"] = union_is_claimed_by(reservation, frozen_union)
	results["claim_withheld"] = union_is_withheld(frozen_union)
	results["was_quarantined"] = !!reservation.vars["quarantined"]
	results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, sentinels)

	TEST_ASSERT(results["reservation_was_retained"], "[reservation_type] forced direct qdel must be blocked before deletion while a physical claim remains.")
	TEST_ASSERT(results["factory_was_not_called"], "[reservation_type] the direct-qdel gate must never create a guard or enter a yielding physical release.")
	TEST_ASSERT(results["no_coordinate_was_cleared"], "[reservation_type] forced direct qdel must not mutate or delete any claimed coordinate content.")
	TEST_ASSERT(results["full_lists_retained"] && results["claim_retained"] && results["claim_withheld"], "[reservation_type] forced direct qdel must retain the exact complete withheld claim.")
	TEST_ASSERT(results["was_quarantined"], "[reservation_type] unexpected forced direct qdel of a live claim must quarantine it for explicit recovery.")
	TEST_ASSERT(results["no_packet_was_queued"] && results["queue_restored"], "[reservation_type] forced direct qdel must not enqueue destructive work or disturb the queue baseline.")

/datum/unit_test/apartment_secure_condo_direct_qdel_is_nonmutating
	parent_type = /datum/unit_test/apartment_secure_reservation_direct_qdel
	reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test/factory

TEST_FOCUS(/datum/unit_test/apartment_secure_condo_direct_qdel_is_nonmutating)

/datum/unit_test/apartment_secure_district_direct_qdel_is_nonmutating
	parent_type = /datum/unit_test/apartment_secure_reservation_direct_qdel
	reservation_type = /datum/turf_reservation/district_block/apartment_physical_atomicity_test

TEST_FOCUS(/datum/unit_test/apartment_secure_district_direct_qdel_is_nonmutating)

/datum/unit_test/apartment_secure_reservation_forced_qdel_retains_empty_failure_evidence
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_secure_reservation_forced_qdel_retains_empty_failure_evidence/Run()
	var/list/reservation_types = list(
		/datum/turf_reservation/condo,
		/datum/turf_reservation/district_block,
	)
	for(var/reservation_type as anything in reservation_types)
		var/datum/turf_reservation/reservation = new reservation_type
		var/datum/apartment_living_arrival_barrier/retained_barrier = new(list(run_loc_floor_bottom_left))
		reservation.vars["server_release_clear_guard"] = retained_barrier
		reservation.vars["quarantined"] = TRUE
		reservation.vars["quarantine_reason"] = APARTMENT_UNLOAD_FAILURE_PHYSICAL

		qdel(reservation, force = TRUE)

		var/reservation_was_retained = !QDELETED(reservation) && isnull(reservation.gc_destroyed)
		var/barrier_was_retained = !QDELETED(retained_barrier) \
			&& retained_barrier.active \
			&& reservation.vars["server_release_clear_guard"] == retained_barrier
		retained_barrier.release()
		qdel(retained_barrier)
		reservation.vars["server_release_clear_guard"] = null
		reservation.vars["quarantined"] = FALSE
		reservation.vars["quarantine_reason"] = null
		qdel(reservation, force = TRUE)

		TEST_ASSERT(reservation_was_retained, "[reservation_type] forced qdel must retain an empty reservation datum which still owns quarantined failure evidence.")
		TEST_ASSERT(barrier_was_retained, "[reservation_type] forced qdel must not release the retained physical barrier for an empty quarantined claim.")
		TEST_ASSERT(QDELETED(reservation), "[reservation_type] must become deletable only after explicit test recovery clears its barrier and quarantine evidence.")

TEST_FOCUS(/datum/unit_test/apartment_secure_reservation_forced_qdel_retains_empty_failure_evidence)

/datum/unit_test/apartment_physical_cleanup_preserves_unrelated_mixed_packet_members
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_physical_cleanup_preserves_unrelated_mixed_packet_members/Run()
	var/datum/turf_reservation/apartment_legacy_release_test/fixture_reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/apartment_legacy_release_test,
	)
	var/datum/turf_reservation/apartment_legacy_release_test/unrelated_reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/apartment_legacy_release_test,
	)
	if(!fixture_reservation || !unrelated_reservation)
		TEST_FAIL("Mixed-packet cleanup requires two real, disjoint turf reservations.")
		if(fixture_reservation)
			cleanup_test_reservation(fixture_reservation, reservation_union(fixture_reservation), capture_release_queue_snapshot(), list())
		if(unrelated_reservation)
			cleanup_test_reservation(unrelated_reservation, reservation_union(unrelated_reservation), capture_release_queue_snapshot(), list())
		return
	var/list/turf/fixture_union = reservation_union(fixture_reservation)
	var/list/turf/unrelated_union = reservation_union(unrelated_reservation)
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/mixed_members = fixture_union + unrelated_union
	var/datum/reservation_pool_packet/mixed_packet = new(SSmapping, mixed_members)
	var/list/results = list()
	SSmapping.lists_to_reserve += mixed_packet

	cleanup_test_reservation(fixture_reservation, fixture_union, queue_snapshot, list())

	results["mixed_packet_was_preserved"] = SSmapping.lists_to_reserve.Find(mixed_packet) \
		&& identity_lists_match_exactly(mixed_packet.frozen_turfs, unrelated_union)
	results["unrelated_claim_was_preserved"] = union_is_claimed_by(unrelated_reservation, unrelated_union)
	var/mixed_packet_index = SSmapping.lists_to_reserve.Find(mixed_packet)
	if(mixed_packet_index)
		SSmapping.lists_to_reserve.Cut(mixed_packet_index, mixed_packet_index + 1)
	if(!QDELETED(mixed_packet))
		mixed_packet.finish(FALSE)
		qdel(mixed_packet)
	results["final_queue_restored"] = cleanup_test_reservation(unrelated_reservation, unrelated_union, queue_snapshot, list())

	TEST_ASSERT(results["mixed_packet_was_preserved"], "Fixture cleanup must remove only fixture members from a mixed queued packet and preserve every unrelated member without duplicates.")
	TEST_ASSERT(results["unrelated_claim_was_preserved"], "Fixture cleanup must not disturb an unrelated reservation represented in the same queued packet.")
	TEST_ASSERT(results["final_queue_restored"], "Mixed-packet cleanup must reconcile all fixture work back to the exact original queue baseline.")

TEST_FOCUS(/datum/unit_test/apartment_physical_cleanup_preserves_unrelated_mixed_packet_members)

/datum/unit_test/apartment_allocation_cordon_refusal_rolls_back_candidate_union
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_allocation_cordon_refusal_rolls_back_candidate_union/Run()
	var/zlevel
	for(var/z_key in SSmapping.unused_turfs)
		if(length(SSmapping.unused_turfs[z_key]))
			zlevel = text2num("[z_key]")
			break
	TEST_ASSERT(zlevel, "The allocation rollback fixture requires an initialized reservation z-level.")
	if(!zlevel)
		return
	var/datum/turf_reservation/condo/apartment_physical_atomicity_test/cordon_refusal/reservation = new
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	if(!safe_turf)
		reservation.bypass_release_for_test_cleanup = TRUE
		qdel(reservation)
		TEST_FAIL("The allocation rollback fixture requires a safe cleanup coordinate.")
		return
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	results["reserve_result"] = reservation.reserve(5, 5, 1, zlevel)

	var/list/turf/frozen_union = reservation.candidate_union?.Copy()
	if(!islist(frozen_union))
		frozen_union = list()
	results["injection_was_constructed"] = reservation.injected_living && reservation.injection_turf
	results["cordon_was_nonempty"] = length(reservation.candidate_cordon_turfs) > 0
	results["living_survived_in_place"] = results["injection_was_constructed"] \
		&& !QDELETED(reservation.injected_living) \
		&& reservation.injected_living.loc == reservation.injection_turf
	results["candidate_state_is_pristine"] = length(frozen_union) > 0
	for(var/list/initial_state as anything in reservation.candidate_initial_state)
		var/turf/target = initial_state["turf"]
		if(target.type != initial_state["type"] \
			|| target.loc != initial_state["area"] \
			|| !baseturfs_match(target.baseturfs, initial_state["baseturfs"]) \
			|| target.turf_flags != initial_state["turf_flags"] \
			|| target.blocks_air != initial_state["blocks_air"] \
			|| !(target in SSmapping.unused_turfs["[target.z]"]) \
			|| SSmapping.used_turfs[target])
			results["candidate_state_is_pristine"] = FALSE
			break
	results["local_plan_was_rolled_back"] = !length(reservation.reserved_turfs) \
		&& !length(reservation.cordon_turfs) \
		&& !length(reservation.pre_cordon_turfs) \
		&& !length(reservation.bottom_left_turfs) \
		&& !length(reservation.top_right_turfs)
	results["candidate_was_not_queued"] = !release_queue_intersects_union(frozen_union)
	results["queue_was_unchanged"] = release_queue_matches_snapshot(queue_snapshot)
	results["was_quarantined"] = reservation.quarantined
	if(reservation.injected_living && !QDELETED(reservation.injected_living))
		reservation.injected_living.block_apartment_evacuation = FALSE
		if(safe_turf)
			reservation.injected_living.forceMove(safe_turf)
		qdel(reservation.injected_living)
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(results["injection_was_constructed"] && results["cordon_was_nonempty"], "The allocation refusal fixture must inject living onto the allocator's real nonempty cordon.")
	TEST_ASSERT(isnum(results["reserve_result"]) && results["reserve_result"] == FALSE, "A movement-hostile living identity on the cordon must refuse the complete allocation.")
	TEST_ASSERT(results["living_survived_in_place"], "A refused cordon allocation must preserve the exact living identity at its original coordinate.")
	TEST_ASSERT(results["candidate_state_is_pristine"], "A refused allocation must restore every interior and cordon coordinate to its exact pre-allocation state.")
	TEST_ASSERT(results["local_plan_was_rolled_back"], "A refused allocation must publish no reserved, cordon, pre-cordon, or bounds metadata.")
	TEST_ASSERT(results["candidate_was_not_queued"] && results["queue_was_unchanged"], "A refused allocation must not queue any candidate or cordon coordinate for destructive clearing.")
	TEST_ASSERT(!results["was_quarantined"], "A refusal before the first evacuation or qdel mutation must roll back cleanly without quarantine.")
	TEST_ASSERT(results["queue_restored"], "Allocation-refusal teardown must restore the exact pre-test queue.")

TEST_FOCUS(/datum/unit_test/apartment_allocation_cordon_refusal_rolls_back_candidate_union)

/datum/unit_test/apartment_physical_guard_blocks_nonliving_root_with_recursive_living
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_physical_guard_blocks_nonliving_root_with_recursive_living/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/obj/apartment_policy_test_node/container/root = new(safe_turf)
	var/mob/living/carbon/human/consistent/nested_living = allocate(/mob/living/carbon/human/consistent, root)
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/barrier = new(frozen_footprint, safe_turf)
	var/list/results = list(
		"sealed" = barrier.seal_after_evacuation(frozen_footprint),
	)
	if(results["sealed"])
		root.loc = guarded_turf

	qdel(root, force = TRUE)

	results["root_survived_in_place"] = !QDELETED(root) && root.loc == guarded_turf
	results["living_survived_in_place"] = !QDELETED(nested_living) && nested_living.loc == root
	results["violation_was_recorded"] = !isnull(barrier.violation_reason)
	cleanup_recursive_living_guard(barrier, root, nested_living, safe_turf)

	TEST_ASSERT(guarded_turf && safe_turf && results["sealed"], "The recursive-living qdel fixture must establish one sealed physical guard.")
	TEST_ASSERT(results["root_survived_in_place"], "A physical guard must block tokenless qdel of a nonliving root whose recursive graph contains living.")
	TEST_ASSERT(results["living_survived_in_place"], "Blocking the nonliving root must preserve its nested living identity in place.")
	TEST_ASSERT(results["violation_was_recorded"], "A blocked recursive-living qdel must poison the physical guard for fail-closed recovery.")

TEST_FOCUS(/datum/unit_test/apartment_physical_guard_blocks_nonliving_root_with_recursive_living)

/datum/unit_test/apartment_release_guard_blocks_unauthorized_qdel
	abstract_type = /datum/unit_test/apartment_release_guard_blocks_unauthorized_qdel
	parent_type = /datum/unit_test/apartment_physical_atomicity
	var/race_mode

/datum/unit_test/apartment_release_guard_blocks_unauthorized_qdel/Run()
	var/datum/turf_reservation/condo/apartment_physical_atomicity_test/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test,
	)
	TEST_ASSERT(reservation, "The [race_mode] qdel-race fixture must allocate a real condo reservation.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/turf/target_turf = frozen_union[1]
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/injected_living = allocate(/mob/living/carbon/human/consistent, safe_turf)
	var/obj/effect/apartment_physical_qdel_race_target/attack_target = new(target_turf)
	attack_target.race_mode = race_mode
	attack_target.injected_living = injected_living
	var/fixture_ready = target_turf && safe_turf && injected_living && attack_target
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	results["release_result"] = reservation.Release(TRUE)

	var/datum/apartment_living_arrival_barrier/retained_guard = reservation.server_release_clear_guard
	var/obj/effect/apartment_physical_qdel_race_sibling/sibling_target = attack_target.sibling_target
	results["attack_target_destroyed_once"] = attack_target.destroy_call_count == 1
	results["attack_target_was_retained"] = !QDELETED(attack_target)
	results["sibling_attempt_was_blocked"] = race_mode != "tokenless_sibling" \
		|| (sibling_target && !QDELETED(sibling_target) && sibling_target.destroy_call_count == 0)
	results["living_survived"] = injected_living && !QDELETED(injected_living)
	results["guard_was_retained"] = retained_guard \
		&& retained_guard.violation_reason \
		&& retained_guard.recovery_only_delete_target == attack_target
	results["claim_retained"] = union_is_claimed_by(reservation, frozen_union)
	results["claim_withheld"] = union_is_withheld(frozen_union)
	results["was_quarantined"] = reservation.quarantined
	results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)

	if(retained_guard && !QDELETED(retained_guard))
		retained_guard.release()
		retained_guard.recovery_only_delete_target = null
		qdel(retained_guard)
	reservation.server_release_clear_guard = null
	if(injected_living && !QDELETED(injected_living))
		injected_living.forceMove(safe_turf)
		qdel(injected_living, force = TRUE)
	if(sibling_target && !QDELETED(sibling_target))
		qdel(sibling_target, force = TRUE)
	if(!QDELETED(attack_target))
		attack_target.cleanup_mode = TRUE
		qdel(attack_target, force = TRUE)
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(fixture_ready, "The [race_mode] qdel-race fixture must establish a target, living identity, and exterior cleanup turf.")
	TEST_ASSERT(isnum(results["release_result"]) && results["release_result"] == FALSE, "A [race_mode] qdel attempt from Destroy() must fail the guarded Release exactly.")
	TEST_ASSERT(results["attack_target_destroyed_once"] && results["attack_target_was_retained"], "The authorized outer [race_mode] target must run Destroy() once and remain as recovery evidence after cancellation.")
	TEST_ASSERT(results["sibling_attempt_was_blocked"], "A tokenless sibling qdel must be blocked before the sibling enters Destroy().")
	TEST_ASSERT(results["living_survived"], "The raw-loc living identity must survive the complete [race_mode] qdel race.")
	TEST_ASSERT(results["guard_was_retained"], "The [race_mode] qdel race must poison and retain the exact production barrier and recovery target.")
	TEST_ASSERT(results["claim_retained"] && results["claim_withheld"] && results["was_quarantined"], "The [race_mode] qdel race must retain and quarantine the complete withheld claim.")
	TEST_ASSERT(results["no_packet_was_queued"] && results["queue_restored"], "The [race_mode] qdel race must not enqueue destructive worker work or disturb the queue baseline.")

/datum/unit_test/apartment_release_guard_blocks_recursive_self_qdel
	parent_type = /datum/unit_test/apartment_release_guard_blocks_unauthorized_qdel
	race_mode = "recursive_self"

TEST_FOCUS(/datum/unit_test/apartment_release_guard_blocks_recursive_self_qdel)

/datum/unit_test/apartment_release_guard_blocks_tokenless_sibling_qdel
	parent_type = /datum/unit_test/apartment_release_guard_blocks_unauthorized_qdel
	race_mode = "tokenless_sibling"

TEST_FOCUS(/datum/unit_test/apartment_release_guard_blocks_tokenless_sibling_qdel)

/datum/unit_test/apartment_physical_guard_blocks_active_exterior_qdel
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_physical_guard_blocks_active_exterior_qdel/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/obj/effect/apartment_physical_qdel_race_sibling/exterior_nonliving = new(safe_turf)
	var/mob/living/carbon/human/consistent/exterior_living = allocate(/mob/living/carbon/human/consistent, safe_turf)
	var/obj/effect/apartment_physical_exterior_qdel_attacker/attack_target = new(guarded_turf)
	attack_target.exterior_nonliving = exterior_nonliving
	attack_target.exterior_living = exterior_living
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/barrier = new(frozen_footprint, safe_turf)
	var/list/results = list(
		"sealed" = barrier.seal_after_evacuation(frozen_footprint),
	)
	if(results["sealed"])
		results["prepared"] = barrier.prepare_turf(guarded_turf, list(attack_target))
	if(results["prepared"])
		results["delete_result"] = barrier.delete_target(guarded_turf, attack_target)
	results["outer_destroyed_once"] = attack_target.destroy_call_count == 1
	results["outer_was_retained"] = !QDELETED(attack_target)
	results["exterior_nonliving_was_blocked"] = !QDELETED(exterior_nonliving) && exterior_nonliving.destroy_call_count == 0
	results["exterior_living_was_blocked"] = !QDELETED(exterior_living) && exterior_living.loc == safe_turf
	results["guard_was_poisoned"] = !isnull(barrier.violation_reason)

	barrier.release()
	barrier.recovery_only_delete_target = null
	qdel(barrier)
	if(!QDELETED(attack_target))
		attack_target.cleanup_mode = TRUE
		qdel(attack_target, force = TRUE)
	if(!QDELETED(exterior_nonliving))
		qdel(exterior_nonliving, force = TRUE)
	if(!QDELETED(exterior_living))
		qdel(exterior_living, force = TRUE)

	TEST_ASSERT(guarded_turf && safe_turf && results["sealed"] && results["prepared"], "The ACTIVE exterior-qdel fixture must establish one exact authorized physical deletion.")
	TEST_ASSERT(isnum(results["delete_result"]) && results["delete_result"] == FALSE, "An authorized Destroy which attempts an exterior qdel must fail closed.")
	TEST_ASSERT(results["outer_destroyed_once"] && results["outer_was_retained"], "The authorized outer target must run Destroy exactly once and remain as recovery evidence.")
	TEST_ASSERT(results["exterior_nonliving_was_blocked"], "ACTIVE physical authority must block and poison an unrelated exterior nonliving qdel before Destroy.")
	TEST_ASSERT(results["exterior_living_was_blocked"], "ACTIVE physical authority must block every exterior living qdel before Destroy.")
	TEST_ASSERT(results["guard_was_poisoned"], "Either unauthorized ACTIVE qdel attempt must poison the physical operation.")

TEST_FOCUS(/datum/unit_test/apartment_physical_guard_blocks_active_exterior_qdel)

/datum/unit_test/apartment_physical_guard_expires_after_pre_qdel_sleep
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_physical_guard_expires_after_pre_qdel_sleep/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/obj/effect/apartment_physical_release_sentinel/outer_target = new(guarded_turf)
	var/obj/effect/apartment_physical_qdel_race_sibling/exterior_nonliving = new(safe_turf)
	var/mob/living/carbon/human/consistent/exterior_living = allocate(/mob/living/carbon/human/consistent, safe_turf)
	// Register before the barrier so this listener deterministically advances world.time before the barrier sees the
	// outer PRE broadcast. Nested probes then exercise the same still-open authorization in its lazy EXPIRED state.
	var/datum/apartment_physical_pre_qdel_expiry_attacker/expiry_attacker = new(
		outer_target,
		exterior_nonliving,
		exterior_living,
	)
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/barrier = new(frozen_footprint, safe_turf)
	var/list/results = list(
		"sealed" = barrier.seal_after_evacuation(frozen_footprint),
	)
	if(results["sealed"])
		results["prepared"] = barrier.prepare_turf(guarded_turf, list(outer_target))
	if(results["prepared"])
		results["delete_result"] = barrier.delete_target(guarded_turf, outer_target)
	results["pre_listener_slept"] = expiry_attacker.triggered && expiry_attacker.end_time > expiry_attacker.start_time
	results["expired_nonliving_was_allowed"] = QDELETED(exterior_nonliving) && exterior_nonliving.destroy_call_count == 1
	results["expired_living_was_blocked"] = !QDELETED(exterior_living) && exterior_living.loc == safe_turf
	results["outer_was_retained"] = !QDELETED(outer_target)
	results["guard_was_poisoned"] = !isnull(barrier.violation_reason)

	qdel(expiry_attacker)
	barrier.release()
	barrier.recovery_only_delete_target = null
	qdel(barrier)
	if(!QDELETED(outer_target))
		qdel(outer_target, force = TRUE)
	if(!QDELETED(exterior_nonliving))
		qdel(exterior_nonliving, force = TRUE)
	if(!QDELETED(exterior_living))
		qdel(exterior_living, force = TRUE)

	TEST_ASSERT(guarded_turf && safe_turf && results["sealed"] && results["prepared"], "The PRE-expiry fixture must establish one exact authorized physical deletion.")
	TEST_ASSERT(results["pre_listener_slept"], "The adversarial PRE listener must cross world.time before probing EXPIRED behavior.")
	TEST_ASSERT(results["expired_nonliving_was_allowed"], "EXPIRED physical authority may allow an unrelated exterior nonliving qdel.")
	TEST_ASSERT(results["expired_living_was_blocked"], "EXPIRED physical authority must still block every living qdel before Destroy.")
	TEST_ASSERT(isnum(results["delete_result"]) && results["delete_result"] == FALSE && results["outer_was_retained"], "A PRE phase which crosses world.time must refuse and retain its authorized outer target.")
	TEST_ASSERT(results["guard_was_poisoned"], "PRE time drift or an EXPIRED living-qdel attempt must poison the physical operation.")

TEST_FOCUS(/datum/unit_test/apartment_physical_guard_expires_after_pre_qdel_sleep)

/datum/unit_test/apartment_physical_guard_retains_qdeleted_ancestry_across_turfs
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_physical_guard_retains_qdeleted_ancestry_across_turfs/Run()
	var/turf/first_turf = run_loc_floor_bottom_left
	var/turf/second_turf = run_loc_floor_top_right
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/obj/effect/apartment_physical_release_sentinel/earlier_target = new(first_turf)
	var/obj/effect/apartment_physical_retained_identity_attacker/later_target = new(second_turf)
	var/mob/living/carbon/human/consistent/injected_living = allocate(/mob/living/carbon/human/consistent, safe_turf)
	later_target.hidden_parent = earlier_target
	later_target.injected_living = injected_living
	var/list/turf/frozen_footprint = list(first_turf, second_turf)
	var/datum/apartment_living_arrival_barrier/barrier = new(frozen_footprint, safe_turf)
	var/list/results = list(
		"sealed" = barrier.seal_after_evacuation(frozen_footprint),
	)
	if(results["sealed"])
		results["first_prepared"] = barrier.prepare_turf(first_turf, list(earlier_target))
	if(results["first_prepared"])
		results["first_deleted"] = barrier.delete_target(first_turf, earlier_target)
	if(results["first_deleted"])
		results["first_finished"] = barrier.finish_turf(first_turf, list(earlier_target))
	results["earlier_target_is_qdeleted"] = QDELETED(earlier_target)
	if(results["first_finished"])
		results["second_prepared"] = barrier.prepare_turf(second_turf, list(later_target))
	if(results["second_prepared"])
		results["second_delete_result"] = barrier.delete_target(second_turf, later_target)
	results["living_was_hidden_under_earlier_identity"] = !QDELETED(injected_living) && injected_living.loc == earlier_target
	results["later_target_was_retained"] = !QDELETED(later_target) && later_target.destroy_call_count == 1
	results["guard_was_poisoned"] = !isnull(barrier.violation_reason)

	if(!QDELETED(injected_living))
		injected_living.forceMove(safe_turf)
	barrier.release()
	barrier.recovery_only_delete_target = null
	qdel(barrier)
	if(!QDELETED(later_target))
		later_target.cleanup_mode = TRUE
		qdel(later_target, force = TRUE)
	if(!QDELETED(injected_living))
		qdel(injected_living, force = TRUE)

	TEST_ASSERT(first_turf && second_turf && first_turf != second_turf && safe_turf && results["sealed"], "The retained-ancestry fixture must establish two distinct guarded coordinates and one safe exterior turf.")
	TEST_ASSERT(results["first_prepared"] && results["first_deleted"] && results["first_finished"] && results["earlier_target_is_qdeleted"], "The first guarded coordinate must settle one real QDELETED identity before the later deletion begins.")
	TEST_ASSERT(results["second_prepared"] && isnum(results["second_delete_result"]) && results["second_delete_result"] == FALSE, "Living hidden under an earlier QDELETED identity must cancel the later authorized deletion.")
	TEST_ASSERT(results["living_was_hidden_under_earlier_identity"], "The hidden living identity must survive beneath the exact earlier QDELETED parent for recovery.")
	TEST_ASSERT(results["later_target_was_retained"] && results["guard_was_poisoned"], "The later target and poisoned operation must remain available as recovery evidence.")

TEST_FOCUS(/datum/unit_test/apartment_physical_guard_retains_qdeleted_ancestry_across_turfs)

/datum/unit_test/apartment_guarded_changeturf_callbacks_finish_before_retirement
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_guarded_changeturf_callbacks_finish_before_retirement/Run()
	var/datum/turf_reservation/condo/apartment_physical_atomicity_test/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test,
	)
	TEST_ASSERT(reservation, "The guarded ChangeTurf callback-fence fixture must allocate a real condo reservation.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/turf/attacked_turf = reservation.reserved_turfs[1]
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/injected_living = allocate(
		/mob/living/carbon/human/consistent,
		safe_turf,
	)
	var/datum/apartment_physical_sleeping_turf_change_attacker/attacker = new(attacked_turf, injected_living)
	var/list/obj/effect/apartment_physical_release_sentinel/sentinels = seed_release_sentinels(frozen_union)
	var/fixture_ready = attacked_turf && safe_turf && injected_living && attacker
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	results["release_result"] = reservation.Release(TRUE)
	var/release_returned_at = world.time
	// On the vulnerable InvokeAsync path Release() returns before the callback's sleep ends. Give that detached tail
	// enough time to expose itself so this test also leaves deterministic cleanup state when run against the RED.
	if(!attacker.callback_finished_at)
		sleep(2)
	var/datum/apartment_living_arrival_barrier/retained_guard = reservation.server_release_clear_guard
	results["callback_queued_once"] = attacker.queue_count == 1
	results["callback_really_slept"] = !isnull(attacker.callback_started_at) \
		&& attacker.callback_finished_at > attacker.callback_started_at
	results["callback_finished_before_release_return"] = !isnull(attacker.callback_finished_at) \
		&& attacker.callback_finished_at <= release_returned_at
	results["living_residue_was_observed"] = injected_living && !QDELETED(injected_living) \
		&& get_turf(injected_living) == attacked_turf
	results["production_guard_retained"] = retained_guard && !QDELETED(retained_guard) \
		&& retained_guard.active && retained_guard.sealed \
		&& retained_guard.matches_footprint(frozen_union)
	results["claim_retained"] = union_is_claimed_by(reservation, frozen_union)
	results["claim_withheld"] = union_is_withheld(frozen_union)
	results["was_quarantined"] = reservation.quarantined
	results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)

	qdel(attacker)
	if(injected_living && !QDELETED(injected_living))
		injected_living.forceMove(safe_turf)
		qdel(injected_living, force = TRUE)
	if(retained_guard && !QDELETED(retained_guard))
		retained_guard.release()
		retained_guard.recovery_only_delete_target = null
		qdel(retained_guard)
	reservation.server_release_clear_guard = null
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, sentinels)

	TEST_ASSERT(fixture_ready, "The guarded ChangeTurf callback-fence fixture must establish one target coordinate, exterior turf, and living identity.")
	TEST_ASSERT(results["callback_queued_once"] && results["callback_really_slept"], "The adversarial COMSIG_TURF_CHANGE listener must queue and complete one genuinely sleeping callback.")
	TEST_ASSERT(results["callback_finished_before_release_return"], "A guarded ChangeTurf must synchronously finish every deferred callback before Release() can return or retire its barrier.")
	TEST_ASSERT(isnum(results["release_result"]) && results["release_result"] == FALSE, "Living inserted by a completed ChangeTurf callback must make guarded Release() fail exactly.")
	TEST_ASSERT(results["living_residue_was_observed"], "The raw-loc living residue must survive on the still-claimed coordinate for explicit recovery.")
	TEST_ASSERT(results["production_guard_retained"], "Callback-created living residue must retain the exact active production barrier.")
	TEST_ASSERT(results["claim_retained"] && results["claim_withheld"] && results["was_quarantined"], "Callback-created living residue must quarantine and retain the complete unpublished claim.")
	TEST_ASSERT(results["no_packet_was_queued"] && results["queue_restored"], "The callback-fence failure must not enqueue destructive worker work or disturb the queue baseline.")

TEST_FOCUS(/datum/unit_test/apartment_guarded_changeturf_callbacks_finish_before_retirement)

/datum/unit_test/ordinary_changeturf_callbacks_remain_async
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/ordinary_changeturf_callbacks_remain_async/Run()
	var/turf/fixture_turf = run_loc_floor_bottom_left
	var/original_type = fixture_turf.type
	var/original_baseturfs = islist(fixture_turf.baseturfs) ? fixture_turf.baseturfs.Copy() : fixture_turf.baseturfs
	var/datum/apartment_physical_sleeping_turf_change_attacker/attacker = new(fixture_turf, null)

	var/turf/changed_turf = fixture_turf.ChangeTurf(
		/turf/open/floor/plating,
		list(/turf/open/floor/plating),
		CHANGETURF_FORCEOP,
	)
	var/callback_was_detached_at_return = !isnull(attacker.callback_started_at) \
		&& isnull(attacker.callback_finished_at)
	sleep(2)
	var/callback_eventually_finished = attacker.callback_finished_at > attacker.callback_started_at
	var/callback_queue_count = attacker.queue_count

	qdel(attacker)
	if(changed_turf)
		changed_turf.ChangeTurf(original_type, original_baseturfs, CHANGETURF_FORCEOP)

	TEST_ASSERT(changed_turf, "The ordinary ChangeTurf callback-compatibility fixture must complete a real forced turf replacement.")
	TEST_ASSERT_EQUAL(callback_queue_count, 1, "Ordinary ChangeTurf must enqueue the signal listener's callback exactly once.")
	TEST_ASSERT(callback_was_detached_at_return, "ChangeTurf without a deferred-callback output list must preserve its historical InvokeAsync return boundary.")
	TEST_ASSERT(callback_eventually_finished, "The preserved ordinary InvokeAsync callback must still resume and complete after its sleep.")

TEST_FOCUS(/datum/unit_test/ordinary_changeturf_callbacks_remain_async)

/datum/unit_test/apartment_canonical_turf_helper_rejects_every_security_drift
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_canonical_turf_helper_rejects_every_security_drift/Run()
	var/turf/open/space/target
	for(var/z_key in SSmapping.unused_turfs)
		for(var/turf/open/space/candidate as anything in SSmapping.unused_turfs[z_key])
			if(candidate.type == /turf/open/space && candidate.turf_flags == UNUSED_RESERVATION_TURF)
				target = candidate
				break
		if(target)
			break
	TEST_ASSERT(target, "The canonical turf helper fixture requires one real unused base-space pool coordinate.")
	if(!target)
		return
	var/area/world_area = GLOB.areas_by_type[world.area]
	TEST_ASSERT(reservation_turf_matches_canonical_physics(
		target,
		/turf/open/space,
		RESERVED_TURF_TYPE,
		world_area,
		UNUSED_RESERVATION_TURF,
		TRUE,
	), "An untouched allocator coordinate must satisfy the complete canonical turf helper.")

	var/datum/reference_poison = new
	var/list/mutations = list(
		list("field" = "blocks_air", "value" = FALSE),
		list("field" = "turf_flags", "value" = RESERVATION_TURF),
		list("field" = "density", "value" = !target.density),
		list("field" = "opacity", "value" = !target.opacity),
		list("field" = "directional_opacity", "value" = target.directional_opacity == NONE ? NORTH : NONE),
		list("field" = "opacity_sources", "value" = list(reference_poison)),
		list("field" = "pass_flags_self", "value" = target.pass_flags_self ^ PASSGLASS),
		list("field" = "pathing_pass_method", "value" = target.pathing_pass_method == TURF_PATHING_PASS_DENSITY ? TURF_PATHING_PASS_PROC : TURF_PATHING_PASS_DENSITY),
		list("field" = "explosive_resistance", "value" = target.explosive_resistance + 1),
		list("field" = "inherent_explosive_resistance", "value" = target.inherent_explosive_resistance + 1),
		list("field" = "resistance_flags", "value" = target.resistance_flags ^ FIRE_PROOF),
		list("field" = "rust_resistance", "value" = target.rust_resistance + 1),
		list("field" = "rad_insulation", "value" = target.rad_insulation + 1),
		list("field" = "init_air", "value" = !target.init_air),
		list("field" = "initial_gas_mix", "value" = "o2=poison"),
		list("field" = "planetary_atmos", "value" = !target.planetary_atmos),
		list("field" = "force_no_gravity", "value" = !target.force_no_gravity),
		list("field" = "rcd_memory", "value" = RCD_MEMORY_WALL),
		list("field" = "explosion_throw_details", "value" = list("poison")),
		list("field" = "lattice_underneath", "value" = !target.lattice_underneath),
		list("field" = "liquids", "value" = reference_poison),
		list("field" = "lgroup", "value" = reference_poison),
		list("field" = "pollution", "value" = reference_poison),
		list("field" = "active_hotspot", "value" = reference_poison),
		list("field" = "air", "value" = reference_poison),
	)
	for(var/list/mutation as anything in mutations)
		var/field = mutation["field"]
		var/original_value = target.vars[field]
		target.vars[field] = mutation["value"]
		TEST_ASSERT(!reservation_turf_matches_canonical_physics(
			target,
			/turf/open/space,
			RESERVED_TURF_TYPE,
			world_area,
			UNUSED_RESERVATION_TURF,
			TRUE,
		), "Canonical turf validation must reject a mutation of '[field]'.")
		target.vars[field] = original_value

	TEST_ASSERT(!reservation_turf_matches_canonical_physics(target, /turf/cordon, /turf/cordon, world_area, UNUSED_RESERVATION_TURF, TRUE), "Canonical turf validation must compare the exact expected turf type.")
	TEST_ASSERT(!reservation_turf_matches_canonical_physics(target, /turf/open/space, /turf/open/space, world_area, UNUSED_RESERVATION_TURF, TRUE), "Canonical turf validation must compare the exact expected baseturf representation.")
	TEST_ASSERT(!reservation_turf_matches_canonical_physics(target, /turf/open/space, RESERVED_TURF_TYPE, GLOB.areas_by_type[/area/misc/cordon], UNUSED_RESERVATION_TURF, TRUE), "Canonical turf validation must compare the exact expected area.")

	SSexplosions.lowturf |= target
	SSexplosions.medturf |= target
	SSexplosions.highturf |= target
	SSexplosions.flameturf |= target
	SSexplosions.throwturf |= target
	SSexplosions.held_throwturf |= target
	target.blocks_air = FALSE
	target.density = !target.density
	target.opacity = !target.opacity
	target.directional_opacity = NORTH
	target.pass_flags_self ^= PASSGLASS
	target.pathing_pass_method = TURF_PATHING_PASS_PROC
	target.explosive_resistance += 7
	target.inherent_explosive_resistance = 9
	target.resistance_flags ^= FIRE_PROOF
	target.rust_resistance++
	target.rad_insulation++
	target.init_air = !target.init_air
	target.initial_gas_mix = "n2=poison"
	target.planetary_atmos = !target.planetary_atmos
	target.force_no_gravity = !target.force_no_gravity
	target.rcd_memory = RCD_MEMORY_WALL
	target.explosion_throw_details = list("poison")
	target.lattice_underneath = !target.lattice_underneath
	var/canonicalize_result = canonicalize_reservation_turf_before_callbacks(target)
	var/canonical_after_scrub = reservation_turf_matches_canonical_physics(
		target,
		/turf/open/space,
		RESERVED_TURF_TYPE,
		world_area,
		RESERVATION_TURF,
		TRUE,
	)
	target.turf_flags = UNUSED_RESERVATION_TURF
	qdel(reference_poison)

	TEST_ASSERT(canonicalize_result == TRUE, "The guarded pre-callback canonicalizer must accept a base-space turf after removing only known engine carryovers.")
	TEST_ASSERT(canonical_after_scrub, "The pre-callback canonicalizer must restore every type-owned security field and remove every queued explosion reference without allocating a prototype turf.")
	TEST_ASSERT(!explosion_queues_contain(target), "Canonicalization must remove the coordinate from every pending turf-explosion queue.")

TEST_FOCUS(/datum/unit_test/apartment_canonical_turf_helper_rejects_every_security_drift)

/datum/unit_test/apartment_secure_plan_rejects_prepoisoned_fill_inset_candidate
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_secure_plan_rejects_prepoisoned_fill_inset_candidate/Run()
	var/datum/turf_reservation/condo/reservation = new
	reservation.fill_inset = 1
	var/list/clean_plan
	var/zlevel
	for(var/z_key in SSmapping.unused_turfs)
		if(!length(SSmapping.unused_turfs[z_key]))
			continue
		var/candidate_z = text2num("[z_key]")
		clean_plan = reservation.build_secure_reservation_plan(3, 3, 1, candidate_z)
		if(islist(clean_plan))
			zlevel = candidate_z
			break
	TEST_ASSERT(islist(clean_plan) && zlevel, "The pre-poison fixture requires one clean 3x3 secure reservation plan.")
	if(!islist(clean_plan) || !zlevel)
		qdel(reservation)
		return
	var/list/layers = clean_plan["layers"]
	var/list/first_layer = layers?[1]
	var/turf/bottom_left = first_layer?["bottom_left"]
	var/turf/poisoned_turf = bottom_left ? locate(bottom_left.x + 1, bottom_left.y + 1, bottom_left.z) : null
	var/list/planned_reserved = first_layer?["reserved_turfs"]
	var/fixture_is_skipped_member = poisoned_turf && (poisoned_turf in planned_reserved)
	var/original_resistance_flags = poisoned_turf?.resistance_flags
	if(poisoned_turf)
		poisoned_turf.resistance_flags ^= FIRE_PROOF
	var/list/replanned = reservation.build_secure_reservation_plan(3, 3, 1, zlevel)
	var/poison_was_rejected = !islist(replanned) || !(poisoned_turf in replanned["union"])
	if(poisoned_turf)
		poisoned_turf.resistance_flags = original_resistance_flags
	var/duplicate_world_index_was_rejected = FALSE
	var/area/world_area = GLOB.areas_by_type[world.area]
	if(poisoned_turf && world_area)
		LISTASSERTLEN(world_area.turfs_by_zlevel, poisoned_turf.z, list())
		var/list/world_index = world_area.turfs_by_zlevel[poisoned_turf.z]
		var/list/original_world_index = world_index.Copy()
		world_index += poisoned_turf
		replanned = reservation.build_secure_reservation_plan(3, 3, 1, zlevel)
		duplicate_world_index_was_rejected = !islist(replanned) || !(poisoned_turf in replanned["union"])
		world_index.Cut()
		world_index += original_world_index
	qdel(reservation)

	TEST_ASSERT(fixture_is_skipped_member, "The pre-poison fixture must select the original plan's real fill-inset-skipped center coordinate.")
	TEST_ASSERT(poison_was_rejected, "Secure planning must reject a poisoned UNUSED coordinate before any snapshot can authenticate it, including a member later skipped by fill_inset.")
	TEST_ASSERT(duplicate_world_index_was_rejected, "Secure planning must reject a duplicate raw world-area index entry before snapshotting even when the poisoned member would be skipped by fill_inset.")

TEST_FOCUS(/datum/unit_test/apartment_secure_plan_rejects_prepoisoned_fill_inset_candidate)

/datum/unit_test/apartment_secure_publication_rechecks_fill_inset_candidate_under_lock
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_secure_publication_rechecks_fill_inset_candidate_under_lock/Run()
	var/zlevel
	for(var/z_key in SSmapping.unused_turfs)
		if(length(SSmapping.unused_turfs[z_key]))
			zlevel = text2num("[z_key]")
			break
	TEST_ASSERT(zlevel, "The under-lock poison fixture requires an initialized reservation z-level.")
	if(!zlevel)
		return
	var/datum/turf_reservation/condo/apartment_physical_publication_poison_test/reservation = new
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/reserve_result = reservation.reserve(3, 3, 1, zlevel)
	var/turf/poisoned_turf = reservation.poisoned_candidate
	var/list/turf/frozen_union = reservation.candidate_union?.Copy()
	if(!islist(frozen_union))
		frozen_union = list()
	var/poisoned_turf_stayed_unused = poisoned_turf \
		&& (poisoned_turf in SSmapping.unused_turfs["[poisoned_turf.z]"]) \
		&& !SSmapping.used_turfs[poisoned_turf]
	var/no_claim_was_published = !length(reservation.reserved_turfs) \
		&& !length(reservation.cordon_turfs) \
		&& !length(reservation.bottom_left_turfs) \
		&& !length(reservation.top_right_turfs)
	var/not_quarantined = !reservation.quarantined && !reservation.server_release_clear_guard
	var/publication_call_count = reservation.publication_call_count
	if(poisoned_turf)
		poisoned_turf.density = reservation.original_density
	var/queue_restored = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(poisoned_turf, "The adversarial availability seam must poison one real planned fill-inset member while the allocation lock is held.")
	TEST_ASSERT(reserve_result == FALSE, "A candidate poisoned after yielding planning but before publication must make secure allocation fail exactly.")
	TEST_ASSERT_EQUAL(publication_call_count, 0, "The final non-overridable under-lock scan must reject poison before the publication seam is entered.")
	TEST_ASSERT(poisoned_turf_stayed_unused && no_claim_was_published, "Under-lock candidate rejection must leave every allocator ownership structure unpublished.")
	TEST_ASSERT(not_quarantined, "A fully prepublication refusal must not create a quarantined used claim or recovery barrier.")
	TEST_ASSERT(queue_restored, "Under-lock candidate rejection must preserve the exact mapping-worker queue baseline.")

TEST_FOCUS(/datum/unit_test/apartment_secure_publication_rechecks_fill_inset_candidate_under_lock)

/datum/unit_test/apartment_secure_allocation_rejects_callback_area_index_mutation
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_secure_allocation_rejects_callback_area_index_mutation/Run()
	var/zlevel
	for(var/z_key in SSmapping.unused_turfs)
		if(length(SSmapping.unused_turfs[z_key]))
			zlevel = text2num("[z_key]")
			break
	TEST_ASSERT(zlevel, "The allocation callback/index fixture requires an initialized reservation z-level.")
	if(!zlevel)
		return
	var/datum/turf_reservation/condo/apartment_physical_atomicity_test/allocation_area_index_poison/reservation = new
	var/list/queue_snapshot = capture_release_queue_snapshot()

	var/reserve_result = reservation.reserve(2, 2, 1, zlevel)
	var/turf/attacked_turf = reservation.attacked_turf
	var/datum/apartment_physical_canonical_turf_callback/attacker = reservation.attacker
	var/list/turf/frozen_union = reservation.candidate_union?.Copy()
	if(!islist(frozen_union))
		frozen_union = list()
	var/index_occurrences = 0
	var/area/world_area = GLOB.areas_by_type[world.area]
	if(attacked_turf && world_area && length(world_area.turfs_by_zlevel) >= attacked_turf.z)
		for(var/indexed_turf as anything in world_area.turfs_by_zlevel[attacked_turf.z])
			if(indexed_turf == attacked_turf)
				index_occurrences++
	var/callback_ran_against_canonical_state = attacker?.callback_count == 1 \
		&& attacker.observed_canonical_carryover_state
	var/datum/apartment_living_arrival_barrier/retained_guard = reservation.server_release_clear_guard
	var/failure_was_withheld = retained_guard && !QDELETED(retained_guard) \
		&& retained_guard.active && retained_guard.sealed \
		&& union_is_claimed_by(reservation, frozen_union) \
		&& union_is_withheld(frozen_union) && reservation.quarantined
	qdel(attacker)
	reservation.attacker = null
	var/queue_restored = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(reserve_result == FALSE, "An allocation callback-created duplicate raw area index must fail the physical allocation transaction exactly.")
	TEST_ASSERT(callback_ran_against_canonical_state, "The hostile allocation callback must run once against canonical withheld turf physics.")
	TEST_ASSERT_EQUAL(index_occurrences, 2, "The pre-cordon allocation boundary must detect callback index poison without silently canonicalizing it.")
	TEST_ASSERT(failure_was_withheld, "Allocation callback index drift must retain the complete used claim and active recovery barrier.")
	TEST_ASSERT(queue_restored, "The allocation callback/index fixture must preserve the mapping-worker queue baseline.")

TEST_FOCUS(/datum/unit_test/apartment_secure_allocation_rejects_callback_area_index_mutation)

/datum/unit_test/apartment_guarded_release_scrubs_carryovers_before_callbacks
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_guarded_release_scrubs_carryovers_before_callbacks/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/condo,
	)
	TEST_ASSERT(reservation, "The pre-callback canonicalization fixture must allocate a real secure condo reservation.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/turf/attacked_turf = reservation.reserved_turfs[1]
	var/datum/apartment_physical_canonical_turf_callback/observer = new(attacked_turf)
	var/list/queue_snapshot = capture_release_queue_snapshot()
	attacked_turf.blocks_air = FALSE
	attacked_turf.explosive_resistance += 7
	attacked_turf.inherent_explosive_resistance = 9
	attacked_turf.rcd_memory = RCD_MEMORY_WALL
	attacked_turf.explosion_throw_details = list("poison")
	attacked_turf.lattice_underneath = !attacked_turf.lattice_underneath

	var/release_result = reservation.Release(TRUE)
	var/callback_saw_scrubbed_state = observer.callback_count == 1 && observer.observed_canonical_carryover_state
	var/all_pool_turfs_are_canonical = TRUE
	for(var/turf/target as anything in frozen_union)
		if(!pool_turf_is_normalized(target) || !reservation_turf_matches_canonical_physics(
			target,
			/turf/open/space,
			RESERVED_TURF_TYPE,
			GLOB.areas_by_type[world.area],
			UNUSED_RESERVATION_TURF,
			TRUE,
		))
			all_pool_turfs_are_canonical = FALSE
			break
	qdel(observer)
	qdel(reservation, force = TRUE)
	var/queue_restored = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(release_result == TRUE, "Known ChangeTurf carryovers must be scrubbed without rejecting an otherwise valid guarded release.")
	TEST_ASSERT(callback_saw_scrubbed_state, "Deferred callbacks must observe canonical blocks_air, explosion, RCD, lattice, liquid, pollution, and hotspot state.")
	TEST_ASSERT(all_pool_turfs_are_canonical, "A successful release must publish only complete canonical turf physics, not merely matching type and baseturfs.")
	TEST_ASSERT(queue_restored, "The carryover canonicalization fixture must preserve the mapping-worker queue baseline.")

TEST_FOCUS(/datum/unit_test/apartment_guarded_release_scrubs_carryovers_before_callbacks)

/datum/unit_test/apartment_guarded_release_rejects_callback_physics_mutation
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_guarded_release_rejects_callback_physics_mutation/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/condo,
	)
	TEST_ASSERT(reservation, "The callback-physics mutation fixture must allocate a real secure condo reservation.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/turf/attacked_turf = reservation.reserved_turfs[1]
	var/datum/apartment_physical_canonical_turf_callback/attacker = new(attacked_turf, TRUE)
	var/list/queue_snapshot = capture_release_queue_snapshot()

	var/release_result = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/retained_guard = reservation.server_release_clear_guard
	var/callback_mutation_survived = attacker.callback_count == 1 \
		&& attacker.observed_canonical_carryover_state \
		&& attacked_turf.rcd_memory == RCD_MEMORY_WALL \
		&& attacked_turf.turf_flags == UNUSED_RESERVATION_TURF \
		&& attacked_turf.loc == GLOB.areas_by_type[/area/misc/cordon]
	var/failure_was_withheld = retained_guard && !QDELETED(retained_guard) \
		&& retained_guard.active && retained_guard.sealed \
		&& union_is_claimed_by(reservation, frozen_union) \
		&& union_is_withheld(frozen_union) && reservation.quarantined
	qdel(attacker)
	attacked_turf.rcd_memory = /turf/open/space::rcd_memory
	var/queue_restored = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(release_result == FALSE, "A callback which re-poisons turf physics after the pre-callback scrub must make guarded release fail exactly.")
	TEST_ASSERT(callback_mutation_survived, "The final validator must reject callback changes to physics, reservation flags, and area in place rather than silently canonicalizing them a second time.")
	TEST_ASSERT(failure_was_withheld, "Callback-created physical drift must retain the complete used claim and its active recovery barrier.")
	TEST_ASSERT(queue_restored, "The callback-physics refusal fixture must preserve the mapping-worker queue baseline.")

TEST_FOCUS(/datum/unit_test/apartment_guarded_release_rejects_callback_physics_mutation)

/datum/unit_test/apartment_guarded_release_rejects_callback_area_index_mutation
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_guarded_release_rejects_callback_area_index_mutation/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/condo,
	)
	TEST_ASSERT(reservation, "The callback area-index mutation fixture must allocate a real secure condo reservation.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/turf/attacked_turf = reservation.reserved_turfs[1]
	var/datum/apartment_physical_canonical_turf_callback/attacker = new(attacked_turf, "area_index")
	var/list/queue_snapshot = capture_release_queue_snapshot()

	var/release_result = reservation.Release(TRUE)
	var/index_occurrences = 0
	var/area/world_area = GLOB.areas_by_type[world.area]
	for(var/indexed_turf as anything in world_area.turfs_by_zlevel[attacked_turf.z])
		if(indexed_turf == attacked_turf)
			index_occurrences++
	var/callback_ran_against_canonical_state = attacker.callback_count == 1 \
		&& attacker.observed_canonical_carryover_state
	var/datum/apartment_living_arrival_barrier/retained_guard = reservation.server_release_clear_guard
	var/failure_was_withheld = retained_guard && !QDELETED(retained_guard) \
		&& retained_guard.active && retained_guard.sealed \
		&& union_is_claimed_by(reservation, frozen_union) \
		&& union_is_withheld(frozen_union) && reservation.quarantined
	qdel(attacker)
	var/queue_restored = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(release_result == FALSE, "A callback-created duplicate raw area index must make guarded release fail exactly.")
	TEST_ASSERT(callback_ran_against_canonical_state, "The hostile callback must run once against the canonical pre-callback turf state.")
	TEST_ASSERT_EQUAL(index_occurrences, 2, "Final validation must detect the callback's duplicate area index without silently canonicalizing it.")
	TEST_ASSERT(failure_was_withheld, "Callback-created area-index drift must retain the complete used claim and active recovery barrier.")
	TEST_ASSERT(queue_restored, "The callback area-index refusal fixture must preserve the mapping-worker queue baseline.")

TEST_FOCUS(/datum/unit_test/apartment_guarded_release_rejects_callback_area_index_mutation)

/datum/unit_test/apartment_guarded_release_reisolates_callback_blocks_air_mutation
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_guarded_release_reisolates_callback_blocks_air_mutation/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/condo,
	)
	TEST_ASSERT(reservation, "The callback atmos-isolation fixture must allocate a real secure condo reservation.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/turf/attacked_turf = reservation.reserved_turfs[1]
	var/datum/apartment_physical_canonical_turf_callback/attacker = new(attacked_turf, "blocks_air")
	var/list/queue_snapshot = capture_release_queue_snapshot()

	var/release_result = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/retained_guard = reservation.server_release_clear_guard
	var/callback_ran_against_canonical_state = attacker.callback_count == 1 \
		&& attacker.observed_canonical_carryover_state
	var/failed_coordinate_was_reisolated = attacked_turf.blocks_air == TRUE \
		&& attacked_turf.turf_flags == RESERVATION_TURF \
		&& attacked_turf.loc == GLOB.areas_by_type[world.area]
	var/failure_was_withheld = retained_guard && !QDELETED(retained_guard) \
		&& retained_guard.active && retained_guard.sealed \
		&& union_is_claimed_by(reservation, frozen_union) \
		&& union_is_withheld(frozen_union) && reservation.quarantined
	qdel(attacker)
	var/queue_restored = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(release_result == FALSE, "A callback which unblocks atmos after the canonical pre-callback fence must fail guarded release exactly.")
	TEST_ASSERT(callback_ran_against_canonical_state, "The hostile callback must first observe the canonical withheld replacement state.")
	TEST_ASSERT(failed_coordinate_was_reisolated, "Before returning failure, guarded empty must restore blocks_air and recompute adjacency for the withheld coordinate.")
	TEST_ASSERT(failure_was_withheld, "A callback-time atmos mutation must retain the complete claim and active recovery barrier.")
	TEST_ASSERT(queue_restored, "The callback atmos-isolation fixture must preserve the mapping-worker queue baseline.")

TEST_FOCUS(/datum/unit_test/apartment_guarded_release_reisolates_callback_blocks_air_mutation)
