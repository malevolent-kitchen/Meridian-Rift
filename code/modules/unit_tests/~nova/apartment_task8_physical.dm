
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

/// One real deletion target per coordinate makes per-turf clear progress independently observable.
/obj/effect/apartment_physical_release_sentinel
	name = "apartment physical release sentinel"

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

/datum/turf_reservation/condo/apartment_physical_atomicity_test/Release(await = FALSE, datum/turf_empty_guard/clear_guard)
	if(bypass_release_for_test_cleanup)
		return TRUE
	return ..(await, clear_guard)

/// Deterministic override of the narrow server-owned factory seam expected from secure apartment reservation
/// subtypes. The caller never supplies this guard; Release()/Destroy() must select it from the reservation itself.
/datum/turf_reservation/condo/apartment_physical_atomicity_test/factory
	var/factory_call_count = 0
	var/factory_reject_prepare_index
	var/list/turf/factory_union
	var/datum/turf_empty_guard/apartment_release_atomicity_test/factory_guard

/datum/turf_reservation/condo/apartment_physical_atomicity_test/factory/proc/create_release_clear_guard(list/turf/frozen_union)
	factory_call_count++
	factory_union = frozen_union?.Copy()
	factory_guard = new(src, frozen_union, factory_reject_prepare_index)
	return factory_guard

/datum/turf_reservation/district_block/apartment_physical_atomicity_test
	var/bypass_release_for_test_cleanup = FALSE
	var/factory_call_count = 0
	var/factory_reject_prepare_index
	var/list/turf/factory_union
	var/datum/turf_empty_guard/apartment_release_atomicity_test/factory_guard

/datum/turf_reservation/district_block/apartment_physical_atomicity_test/Release(await = FALSE, datum/turf_empty_guard/clear_guard)
	if(bypass_release_for_test_cleanup)
		return TRUE
	return ..(await, clear_guard)

/datum/turf_reservation/district_block/apartment_physical_atomicity_test/proc/create_release_clear_guard(list/turf/frozen_union)
	factory_call_count++
	factory_union = frozen_union?.Copy()
	factory_guard = new(src, frozen_union, factory_reject_prepare_index)
	return factory_guard

/// Injects a movement-hostile living identity onto the exact cordon accepted by the real allocator. This deliberately
/// hooks the existing calculation callback instead of copying candidate-search logic into the test. Replace this
/// temporary seam with the pure candidate-plan factory once production exposes that plan before any reservation
/// fields are mutated.
/datum/turf_reservation/condo/apartment_physical_atomicity_test/cordon_refusal
	pre_cordon_distance = 1
	var/list/candidate_turfs
	var/list/candidate_cordon_turfs
	var/list/candidate_pre_cordon_turfs
	var/list/candidate_union
	var/list/candidate_initial_state
	var/turf/injection_turf
	var/mob/living/carbon/human/consistent/apartment_evacuation_blocked/injected_living

/datum/turf_reservation/condo/apartment_physical_atomicity_test/cordon_refusal/calculate_cordon_turfs(turf/bottom_left, turf/top_right)
	var/calculated = ..()
	if(calculated != TRUE || candidate_union)
		return calculated
	candidate_turfs = block(bottom_left, top_right)
	candidate_cordon_turfs = cordon_turfs.Copy()
	candidate_pre_cordon_turfs = pre_cordon_turfs.Copy()
	candidate_union = candidate_turfs.Copy()
	candidate_union |= candidate_cordon_turfs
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
	return TRUE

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
	for(var/list/pending_packet as anything in SSmapping.lists_to_reserve)
		if(target in pending_packet)
			return TRUE
	return FALSE

/datum/unit_test/apartment_physical_atomicity/proc/release_queue_intersects_union(list/turf/expected_union)
	for(var/turf/target as anything in expected_union)
		if(release_queue_contains_turf(target))
			return TRUE
	return FALSE

/datum/unit_test/apartment_physical_atomicity/proc/capture_release_queue_snapshot()
	var/list/snapshot = list()
	for(var/list/pending_packet as anything in SSmapping.lists_to_reserve)
		snapshot += list(list(
			"packet" = pending_packet,
			"members" = pending_packet.Copy(),
		))
	return snapshot

/datum/unit_test/apartment_physical_atomicity/proc/release_queue_snapshot_contains_packet(list/snapshot, list/candidate_packet)
	for(var/list/record as anything in snapshot)
		if(record["packet"] == candidate_packet)
			return TRUE
	return FALSE

/datum/unit_test/apartment_physical_atomicity/proc/new_release_queue_packets(list/snapshot)
	var/list/new_packets = list()
	for(var/list/pending_packet as anything in SSmapping.lists_to_reserve)
		if(!release_queue_snapshot_contains_packet(snapshot, pending_packet))
			new_packets += list(pending_packet)
	return new_packets

/datum/unit_test/apartment_physical_atomicity/proc/release_queue_added_exact_packet(list/snapshot, list/turf/expected_union)
	var/list/new_packets = new_release_queue_packets(snapshot)
	if(length(new_packets) != 1)
		return FALSE
	var/list/packet = new_packets[1]
	return identity_lists_match_exactly(packet, expected_union)

/datum/unit_test/apartment_physical_atomicity/proc/release_queue_matches_snapshot(list/snapshot)
	if(length(SSmapping.lists_to_reserve) != length(snapshot))
		return FALSE
	for(var/index in 1 to length(snapshot))
		var/list/record = snapshot[index]
		var/list/current_packet = SSmapping.lists_to_reserve[index]
		if(current_packet != record["packet"] || !ordered_lists_match(current_packet, record["members"]))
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
		LISTASSERTLEN(world_area.turfs_by_zlevel, target.z, list())
		old_area.turfs_to_uncontain_by_zlevel[target.z] += target
		world_area.turfs_by_zlevel[target.z] += target
		world_area.contents += target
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

/// Removes only this fixture's members from every packet. A mixed packet keeps its unrelated entries and identity;
/// fixture-only packets created after the snapshot are removed. Remaining fixture turfs are normalized directly so
/// an expected RED cannot leak ownership or destructive queued work into a later unit test.
/datum/unit_test/apartment_physical_atomicity/proc/cleanup_test_reservation(
	datum/turf_reservation/reservation,
	list/turf/frozen_union,
	list/queue_snapshot,
	list/obj/effect/apartment_physical_release_sentinel/sentinels,
)
	var/list/fixture_lookup = list()
	for(var/turf/target as anything in frozen_union)
		fixture_lookup[target] = TRUE
	for(var/list/pending_packet as anything in SSmapping.lists_to_reserve.Copy())
		var/packet_index = SSmapping.lists_to_reserve.Find(pending_packet)
		var/list/kept_members = list()
		var/had_fixture_member = FALSE
		for(var/queued_entry as anything in pending_packet)
			if(fixture_lookup[queued_entry])
				had_fixture_member = TRUE
				continue
			kept_members += queued_entry
		if(!had_fixture_member && length(pending_packet))
			continue
		pending_packet.Cut()
		pending_packet += kept_members
		if(length(pending_packet) || release_queue_snapshot_contains_packet(queue_snapshot, pending_packet))
			continue
		if(packet_index)
			SSmapping.lists_to_reserve.Cut(packet_index, packet_index + 1)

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
		reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test,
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

/datum/unit_test/apartment_guarded_release_success_is_synchronous_and_single_shot
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_guarded_release_success_is_synchronous_and_single_shot/Run()
	var/datum/turf_reservation/condo/apartment_physical_atomicity_test/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test,
	)
	TEST_ASSERT(reservation, "The guarded Release() success fixture must allocate a real condo reservation.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/list/obj/effect/apartment_physical_release_sentinel/sentinels = seed_release_sentinels(frozen_union)
	var/datum/turf_empty_guard/apartment_release_atomicity_test/guard = new(reservation, frozen_union)
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	results["release_result"] = reservation.Release(TRUE, guard)
	results["prepared_exactly"] = identity_lists_match_exactly(guard.prepared_turfs, frozen_union)
	results["deleted_exactly"] = identity_lists_match_exactly(guard.deleted_turfs, frozen_union)
	results["finished_exactly"] = identity_lists_match_exactly(guard.finished_turfs, frozen_union)
	results["all_sentinels_were_deleted"] = all_sentinels_deleted(sentinels)
	results["claim_stayed_intact_during_clear"] = guard.claim_was_always_intact
	results["no_packet_after_release"] = release_queue_matches_snapshot(queue_snapshot)
	results["all_coordinates_are_normalized"] = TRUE
	for(var/turf/target as anything in frozen_union)
		if(!pool_turf_is_normalized(target))
			results["all_coordinates_are_normalized"] = FALSE
			break
	qdel(reservation)
	results["destroy_did_not_queue_again"] = release_queue_matches_snapshot(queue_snapshot)
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, sentinels)
	qdel(guard)

	TEST_ASSERT(results["release_result"] == TRUE, "A fully accepted guarded synchronous Release() must report exact TRUE.")
	TEST_ASSERT(results["prepared_exactly"] && results["deleted_exactly"] && results["finished_exactly"], "Guarded synchronous release must prepare, delete, and finish the exact complete union once per coordinate with no duplicates or extras.")
	TEST_ASSERT(results["all_sentinels_were_deleted"], "Successful guarded release must perform a real deletion on every distinct reserved and cordon coordinate.")
	TEST_ASSERT(results["claim_stayed_intact_during_clear"], "A successful guarded release must retain its complete claim through the final guarded clear.")
	TEST_ASSERT(results["no_packet_after_release"], "Guarded synchronous Release() must not leave deferred mapping-worker work behind.")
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

		var/datum/turf_empty_guard/apartment_release_atomicity_test/guard = reservation.vars["factory_guard"]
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

/datum/unit_test/apartment_secure_reservation_destroy_retains_failed_release
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_secure_reservation_destroy_retains_failed_release/Run()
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
			TEST_FAIL("[reservation_type] must allocate a real reservation for its Destroy() retention test.")
			continue
		var/list/turf/frozen_union = reservation_union(reservation)
		var/list/obj/effect/apartment_physical_release_sentinel/sentinels = seed_release_sentinels(frozen_union)
		reservation.vars["factory_reject_prepare_index"] = 2
		var/list/queue_snapshot = capture_release_queue_snapshot()
		var/list/results = list()

		qdel(reservation)

		var/datum/turf_empty_guard/apartment_release_atomicity_test/guard = reservation.vars["factory_guard"]
		results["reservation_was_retained"] = !QDELETED(reservation)
		results["factory_call_count"] = reservation.vars["factory_call_count"]
		results["evidence_was_retained"] = guard \
			&& identity_lists_match_exactly(guard.prepared_turfs, list(frozen_union[1], frozen_union[2])) \
			&& identity_lists_match_exactly(guard.deleted_turfs, list(frozen_union[1])) \
			&& identity_lists_match_exactly(guard.finished_turfs, list(frozen_union[1]))
		results["real_partial_delete"] = QDELETED(sentinels[1]) \
			&& !QDELETED(sentinels[2]) \
			&& get_turf(sentinels[2]) == frozen_union[2]
		results["guard_saw_intact_claim"] = guard?.claim_was_always_intact
		results["claim_retained"] = results["reservation_was_retained"] && union_is_claimed_by(reservation, frozen_union)
		results["claim_withheld"] = union_is_withheld(frozen_union)
		results["was_quarantined"] = !!reservation.vars["quarantined"]
		results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)
		results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, sentinels)
		qdel(guard)

		TEST_ASSERT(results["reservation_was_retained"], "[reservation_type] Destroy() must refuse final deletion when its server-owned physical clear partially fails.")
		TEST_ASSERT_EQUAL(results["factory_call_count"], 1, "[reservation_type] Destroy() must create exactly one server-owned clear guard.")
		TEST_ASSERT(results["evidence_was_retained"] && results["real_partial_delete"], "[reservation_type] Destroy() must retain auditable exact progress through the failed second coordinate.")
		TEST_ASSERT(results["guard_saw_intact_claim"] && results["claim_retained"], "[reservation_type] Destroy() must retain the complete physical claim after partial clearing.")
		TEST_ASSERT(results["claim_withheld"] && results["no_packet_was_queued"] && results["was_quarantined"], "[reservation_type] Destroy() failure must quarantine and withhold the complete union.")
		TEST_ASSERT(results["queue_restored"], "[reservation_type] Destroy() teardown must restore the exact pre-test queue.")

TEST_FOCUS(/datum/unit_test/apartment_secure_reservation_destroy_retains_failed_release)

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
	var/list/mixed_packet = fixture_union + unrelated_union
	var/list/results = list()
	SSmapping.lists_to_reserve += list(mixed_packet)

	cleanup_test_reservation(fixture_reservation, fixture_union, queue_snapshot, list())

	results["mixed_packet_was_preserved"] = SSmapping.lists_to_reserve.Find(mixed_packet) \
		&& identity_lists_match_exactly(mixed_packet, unrelated_union)
	results["unrelated_claim_was_preserved"] = union_is_claimed_by(unrelated_reservation, unrelated_union)
	var/mixed_packet_index = SSmapping.lists_to_reserve.Find(mixed_packet)
	if(mixed_packet_index)
		SSmapping.lists_to_reserve.Cut(mixed_packet_index, mixed_packet_index + 1)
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
