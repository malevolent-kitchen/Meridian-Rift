/// A fresh server-authored pool and a fully released pool must both satisfy the same allocation policy.
/datum/unit_test/apartment_pool_repeated_real_allocation
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_pool_repeated_real_allocation/Run()
	for(var/iteration in 1 to 3)
		var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
		TEST_ASSERT(reservation, "Real allocation [iteration] must succeed after the preceding complete release.")
		tracked_reservations |= reservation
		TEST_ASSERT(reservation.Release(TRUE), "Real release [iteration] must succeed before allocating again.")
		TEST_ASSERT(release_and_qdel_turf_reservation(reservation), "An empty released reservation must delete cleanly.")

/datum/unit_test/apartment_pool_populated_real_release
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_pool_populated_real_release/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "A populated reservation must allocate normally.")
	tracked_reservations |= reservation
	var/turf/interior = reservation.bottom_left_turfs[1]
	interior = interior.ChangeTurf(/turf/open/floor/plating)
	allocate(/obj/item/pen, interior)
	TEST_ASSERT(reservation.Release(TRUE), "A real ordinary item and floor must release through the exact guard.")
	TEST_ASSERT(release_and_qdel_turf_reservation(reservation), "The completed populated release must delete cleanly.")

/datum/unit_test/apartment_district_real_allocation_area_identity
	parent_type = /datum/unit_test/apartment_district_failed_load_cleanup

/datum/unit_test/apartment_district_real_allocation_area_identity/Run()
	var/datum/turf_reservation/district_block/reservation = track_test_district_reservation(SSmapping.request_turf_block_reservation(13, 13, 1, reservation_type = /datum/turf_reservation/district_block))
	TEST_ASSERT(reservation, "A real padded district footprint must retain its frozen area identity during space-turf conversion.")
	TEST_ASSERT(dispose_test_district_reservation(reservation), "The district allocation must release its entire exact claim.")

/// Adds one deliberately sleeping post-ChangeTurf callback which raw-locs living onto the replacement coordinate.
/// Pool normalization must finish this callback before deciding whether the coordinate is reusable.
/datum/apartment_pool_late_living_injector
	var/turf/registered_turf
	var/mob/living/injected_living
	var/queue_count = 0
	var/callback_started_at
	var/callback_finished_at

/datum/apartment_pool_late_living_injector/New(turf/target, mob/living/living_target)
	. = ..()
	registered_turf = target
	injected_living = living_target
	RegisterSignal(registered_turf, COMSIG_TURF_CHANGE, PROC_REF(on_turf_change))

/datum/apartment_pool_late_living_injector/Destroy()
	UnregisterSignal(registered_turf, COMSIG_TURF_CHANGE)
	registered_turf = null
	injected_living = null
	return ..()

/datum/apartment_pool_late_living_injector/proc/on_turf_change(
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

/datum/apartment_pool_late_living_injector/proc/insert_living_after_sleep(turf/new_turf)
	callback_started_at = world.time
	sleep(1)
	if(injected_living && !QDELETED(injected_living))
		injected_living.loc = new_turf
	callback_finished_at = world.time

/// A later packet member poisons an already staged earlier member. Only the packet-wide final scan can detect this.
/datum/apartment_pool_later_member_mutator
	var/turf/registered_turf
	var/turf/earlier_turf
	var/queue_count = 0

/datum/apartment_pool_later_member_mutator/New(turf/later_turf, turf/earlier_turf)
	. = ..()
	registered_turf = later_turf
	src.earlier_turf = earlier_turf
	RegisterSignal(registered_turf, COMSIG_TURF_CHANGE, PROC_REF(on_turf_change))

/datum/apartment_pool_later_member_mutator/Destroy()
	UnregisterSignal(registered_turf, COMSIG_TURF_CHANGE)
	registered_turf = null
	earlier_turf = null
	return ..()

/datum/apartment_pool_later_member_mutator/proc/on_turf_change(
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
	post_change_callbacks += CALLBACK(src, PROC_REF(poison_earlier_member))

/datum/apartment_pool_later_member_mutator/proc/poison_earlier_member(turf/new_turf)
	if(earlier_turf)
		earlier_turf.density = TRUE

/// Removes the packet's registry entry after ChangeTurf. Missing authority must quarantine; a different owner must
/// not be overwritten.
/datum/apartment_pool_registry_remover
	var/turf/registered_turf
	var/queue_count = 0

/datum/apartment_pool_registry_remover/New(turf/target)
	. = ..()
	registered_turf = target
	RegisterSignal(registered_turf, COMSIG_TURF_CHANGE, PROC_REF(on_turf_change))

/datum/apartment_pool_registry_remover/Destroy()
	UnregisterSignal(registered_turf, COMSIG_TURF_CHANGE)
	registered_turf = null
	return ..()

/datum/apartment_pool_registry_remover/proc/on_turf_change(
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
	post_change_callbacks += CALLBACK(src, PROC_REF(remove_registry_entry))

/datum/apartment_pool_registry_remover/proc/remove_registry_entry(turf/new_turf)
	SSmapping.reservation_turfs_normalizing -= new_turf

/// A callback may compact the worker's current sequence while the yielded normalization still holds its head.
/datum/apartment_pool_pending_compactor
	parent_type = /datum/apartment_pool_registry_remover

/datum/apartment_pool_pending_compactor/remove_registry_entry(turf/new_turf)
	var/datum/reservation_pool_packet/packet = SSmapping.reservation_turfs_normalizing[new_turf]
	packet.pending_turfs.Cut()

/datum/apartment_pool_change_counter
	var/turf/registered_turf
	var/change_count = 0

/datum/apartment_pool_change_counter/New(turf/target)
	. = ..()
	registered_turf = target
	RegisterSignal(registered_turf, COMSIG_TURF_CHANGE, PROC_REF(on_turf_change))

/datum/apartment_pool_change_counter/Destroy()
	UnregisterSignal(registered_turf, COMSIG_TURF_CHANGE)
	registered_turf = null
	return ..()

/datum/apartment_pool_change_counter/proc/on_turf_change(datum/source)
	SIGNAL_HANDLER
	change_count++

/// Does not run SUBSYSTEM_DEF(mapping)'s global replacement New(); used only to exercise the extracted recovery
/// state transfer against isolated lists.
/datum/controller/subsystem/mapping/apartment_pool_recovery_fixture
	ss_flags = SS_NO_INIT | SS_NO_FIRE

/datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/New()
	return

/datum/unit_test/apartment_reservation_pool
	abstract_type = /datum/unit_test/apartment_reservation_pool
	var/list/turf/claimed_pool_turfs = list()
	var/list/datum/test_signal_handlers = list()
	var/list/mob/living/protected_living = list()
	var/list/datum/reservation_pool_packet/test_packets = list()
	var/list/datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/test_mapping_controllers = list()

/datum/unit_test/apartment_reservation_pool/proc/count_identity_occurrences(list/haystack, datum/needle)
	if(!islist(haystack))
		return 0
	var/count = 0
	for(var/entry as anything in haystack)
		if(entry == needle)
			count++
	return count

/// Claims canonical coordinates from the tail of one real reservation pool list. Restoring them in this same order
/// leaves allocator ordering unchanged and avoids mutating the unit-test room into reservation space.
/datum/unit_test/apartment_reservation_pool/proc/claim_pool_turfs(amount)
	var/area/world_area = GLOB.areas_by_type[world.area]
	for(var/z_key in SSmapping.unused_turfs)
		var/list/unused_on_z = SSmapping.unused_turfs[z_key]
		if(!islist(unused_on_z) || length(unused_on_z) < amount)
			continue
		var/list/turf/candidates = list()
		for(var/index in length(unused_on_z) to 1 step -1)
			var/turf/candidate = unused_on_z[index]
			var/list/world_turfs_on_z = world_area.turfs_by_zlevel[candidate.z]
			var/list/world_pending_removals = world_area.turfs_to_uncontain_by_zlevel[candidate.z]
			if(!reservation_turf_matches_canonical_physics(
				candidate,
				/turf/open/space,
				RESERVED_TURF_TYPE,
				world_area,
				UNUSED_RESERVATION_TURF,
				TRUE,
			) \
				|| SSmapping.used_turfs[candidate] \
				|| SSmapping.reservation_turfs_normalizing[candidate] \
				|| length(candidate.contents) \
				|| count_identity_occurrences(unused_on_z, candidate) != 1 \
				|| count_identity_occurrences(world_turfs_on_z, candidate) != 1 \
				|| count_identity_occurrences(world_pending_removals, candidate))
				continue
			candidates.Insert(1, candidate)
			if(length(candidates) == amount)
				break
		if(length(candidates) != amount)
			continue
		for(var/turf/candidate as anything in candidates)
			unused_on_z -= candidate
			candidate.turf_flags &= ~UNUSED_RESERVATION_TURF
		claimed_pool_turfs += candidates
		return candidates
	return null

/datum/unit_test/apartment_reservation_pool/proc/restore_pool_turf(turf/target)
	if(!target)
		return
	for(var/z_key in SSmapping.unused_turfs)
		var/list/unused_on_z = SSmapping.unused_turfs[z_key]
		if(islist(unused_on_z))
			unused_on_z -= target
	SSmapping.quarantined_reservation_turfs -= target
	SSmapping.reservation_turfs_normalizing -= target
	SSmapping.used_turfs -= target
	var/x = target.x
	var/y = target.y
	var/z = target.z
	var/static/datum/turf_empty_guard/reservation_pool_normalization/restore_guard = new
	var/turf/restored_turf = target.empty(RESERVED_TURF_TYPE, RESERVED_TURF_TYPE, null, TRUE, restore_guard)
	if(!restored_turf)
		SSmapping.quarantine_reservation_turf(target, "unit-test cleanup refused a guarded clear")
		return
	target = locate(x, y, z)
	if(canonicalize_reservation_turf_before_callbacks(target) != TRUE)
		SSmapping.quarantine_reservation_turf(target, "unit-test cleanup could not restore canonical reservation physics")
		return
	var/area/world_area = GLOB.areas_by_type[world.area]
	var/area/old_area = target.loc
	if(old_area != world_area)
		target.change_area(old_area, world_area)
	LISTASSERTLEN(world_area.turfs_by_zlevel, z, list())
	LISTASSERTLEN(world_area.turfs_to_uncontain_by_zlevel, z, list())
	world_area.turfs_to_uncontain_by_zlevel[z] -= target
	world_area.turfs_by_zlevel[z] -= target
	world_area.turfs_by_zlevel[z] += target
	target.turf_flags = UNUSED_RESERVATION_TURF
	target.blocks_air = TRUE
	SSair.remove_from_active(target)
	CALCULATE_ADJACENT_TURFS(target, KILL_EXCITED)
	LAZYINITLIST(SSmapping.unused_turfs["[z]"])
	SSmapping.unused_turfs["[z]"] += target

/datum/unit_test/apartment_reservation_pool/proc/wait_for_packets(list/datum/reservation_pool_packet/packets, timeout = 5 SECONDS)
	var/deadline = world.time + timeout
	while(world.time < deadline)
		var/all_complete = TRUE
		for(var/datum/reservation_pool_packet/packet as anything in packets)
			if(!packet.complete)
				all_complete = FALSE
				break
		if(all_complete)
			return TRUE
		sleep(1)
	return FALSE

/datum/unit_test/apartment_reservation_pool/proc/copy_recovery_state(
	datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/destination,
	datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/source,
)
	destination.unused_turfs = source.unused_turfs
	destination.used_turfs = source.used_turfs
	destination.quarantined_reservation_turfs = source.quarantined_reservation_turfs
	destination.lists_to_reserve = source.lists_to_reserve
	destination.reservation_turfs_normalizing = source.reservation_turfs_normalizing
	destination.active_reservation_pool_packet = source.active_reservation_pool_packet

/datum/unit_test/apartment_reservation_pool/Destroy()
	for(var/mob/living/living_target as anything in protected_living)
		if(living_target && !QDELETED(living_target) && (get_turf(living_target) in claimed_pool_turfs))
			living_target.forceMove(run_loc_floor_bottom_left)
	QDEL_LIST(test_signal_handlers)
	QDEL_LIST(test_packets)
	QDEL_LIST(test_mapping_controllers)
	for(var/turf/target as anything in claimed_pool_turfs)
		restore_pool_turf(target)
	claimed_pool_turfs = null
	protected_living = null
	return ..()

/datum/unit_test/apartment_pool_worker_quarantines_failed_coordinate
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_worker_quarantines_failed_coordinate/Run()
	var/list/turf/fixtures = claim_pool_turfs(2)
	TEST_ASSERT_EQUAL(length(fixtures), 2, "The reservation pool must expose two canonical test coordinates.")
	if(length(fixtures) != 2)
		return
	var/turf/failed_turf = fixtures[1]
	var/turf/healthy_turf = fixtures[2]
	var/mob/living/carbon/human/consistent/failed_turf_living = allocate(/mob/living/carbon/human/consistent, failed_turf)
	protected_living += failed_turf_living
	failed_turf.blocks_air = FALSE
	SSair.active_turfs |= failed_turf
	var/list/source_packet = list(failed_turf, healthy_turf)

	var/awaited_result = SSmapping.reserve_turfs(source_packet, await = TRUE)

	var/list/failed_pool = SSmapping.unused_turfs["[failed_turf.z]"]
	var/list/healthy_pool = SSmapping.unused_turfs["[healthy_turf.z]"]
	TEST_ASSERT(awaited_result != TRUE, "An awaited packet must report aggregate failure when one coordinate is quarantined.")
	TEST_ASSERT(!length(source_packet), "Packet completion must consume the compatibility input list exactly once.")
	TEST_ASSERT(!QDELETED(failed_turf_living) && failed_turf_living.loc == failed_turf, "The guarded pre-clear failure must not delete living.")
	TEST_ASSERT(failed_turf in SSmapping.quarantined_reservation_turfs, "A failed coordinate must retain explicit quarantine evidence.")
	TEST_ASSERT(!(failed_turf in failed_pool) && !(failed_turf.turf_flags & (RESERVATION_TURF | UNUSED_RESERVATION_TURF)), "A failed coordinate must be unlisted with both allocator flags cleared.")
	TEST_ASSERT_EQUAL(failed_turf.blocks_air, TRUE, "A pre-clear quarantine must remain atmos-isolated.")
	TEST_ASSERT(!(failed_turf in SSair.active_turfs), "A quarantined pre-clear failure must be removed from active atmos processing.")
	TEST_ASSERT(healthy_turf in healthy_pool, "A failed packet member must not prevent an independently valid sibling from returning to the pool.")
	TEST_ASSERT(reservation_turf_matches_canonical_physics(healthy_turf, /turf/open/space, RESERVED_TURF_TYPE, GLOB.areas_by_type[world.area], UNUSED_RESERVATION_TURF, TRUE), "The healthy packet member must publish only in canonical reusable state.")


/datum/unit_test/apartment_pool_waits_for_late_change_callback
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_waits_for_late_change_callback/Run()
	var/list/turf/fixtures = claim_pool_turfs(1)
	TEST_ASSERT_EQUAL(length(fixtures), 1, "The reservation pool must expose one canonical test coordinate.")
	if(length(fixtures) != 1)
		return
	var/turf/target = fixtures[1]
	target = target.ChangeTurf(/turf/open/floor/plating, RESERVED_TURF_TYPE)
	var/mob/living/carbon/human/consistent/injected_living = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	protected_living += injected_living
	var/datum/apartment_pool_late_living_injector/injector = new(target, injected_living)
	test_signal_handlers += injector
	var/list/source_packet = list(target)

	var/normalization_result = SSmapping.reserve_turfs(source_packet, await = TRUE)
	var/callback_finished_before_return = injector.callback_finished_at && injected_living.loc == target

	TEST_ASSERT_EQUAL(injector.queue_count, 1, "The fixture must queue exactly one sleeping post-change callback.")
	TEST_ASSERT(callback_finished_before_return, "Awaited normalization must not return before its post-change callback finishes.")
	TEST_ASSERT(normalization_result != TRUE, "Living inserted by a post-change callback must reject normalization.")
	TEST_ASSERT(!QDELETED(injected_living) && injected_living.loc == target, "Rejected late-arriving living must survive on the quarantined coordinate.")
	TEST_ASSERT(target in SSmapping.quarantined_reservation_turfs, "A callback-poisoned coordinate must retain quarantine evidence.")
	TEST_ASSERT(!(target.turf_flags & (RESERVATION_TURF | UNUSED_RESERVATION_TURF)) && target.blocks_air == TRUE, "A callback-poisoned coordinate must be unallocatable and atmos-isolated.")


/datum/unit_test/apartment_pool_revalidates_earlier_staged_member
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_revalidates_earlier_staged_member/Run()
	var/list/turf/fixtures = claim_pool_turfs(2)
	TEST_ASSERT_EQUAL(length(fixtures), 2, "The reservation pool must expose two canonical test coordinates.")
	if(length(fixtures) != 2)
		return
	var/turf/earlier_turf = fixtures[1]
	var/turf/later_turf = fixtures[2]
	var/datum/apartment_pool_later_member_mutator/mutator = new(later_turf, earlier_turf)
	test_signal_handlers += mutator
	var/list/source_packet = list(earlier_turf, later_turf)

	var/normalization_result = SSmapping.reserve_turfs(source_packet, await = TRUE)

	TEST_ASSERT_EQUAL(mutator.queue_count, 1, "The later member must run its deliberate mutation callback exactly once.")
	TEST_ASSERT(normalization_result != TRUE, "Packet result must report a later callback poisoning an earlier staged member.")
	TEST_ASSERT_EQUAL(earlier_turf.density, TRUE, "Final rejection must preserve the callback mutation as quarantine evidence rather than silently repairing it.")
	TEST_ASSERT(earlier_turf in SSmapping.quarantined_reservation_turfs, "The poisoned earlier member must be quarantined.")
	TEST_ASSERT(!(earlier_turf.turf_flags & (RESERVATION_TURF | UNUSED_RESERVATION_TURF)), "The poisoned earlier member must have both allocator flags cleared.")
	TEST_ASSERT(later_turf in SSmapping.unused_turfs["[later_turf.z]"], "The independently valid later member must still publish.")


/datum/unit_test/apartment_pool_canonicalizes_duplicate_input_and_area_index
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_canonicalizes_duplicate_input_and_area_index/Run()
	var/list/turf/fixtures = claim_pool_turfs(1)
	TEST_ASSERT_EQUAL(length(fixtures), 1, "The reservation pool must expose one canonical test coordinate.")
	if(length(fixtures) != 1)
		return
	var/turf/target = fixtures[1]
	var/area/world_area = GLOB.areas_by_type[world.area]
	var/list/world_index = world_area.turfs_by_zlevel[target.z]
	var/list/world_pending_removals = world_area.turfs_to_uncontain_by_zlevel[target.z]
	world_index += target
	world_index += target
	world_pending_removals += target
	world_pending_removals += target
	SSmapping.quarantined_reservation_turfs[target] = "historical quarantine evidence"
	var/datum/apartment_pool_change_counter/counter = new(target)
	test_signal_handlers += counter
	var/list/source_packet = list(target, target)

	var/normalization_result = SSmapping.reserve_turfs(source_packet, await = TRUE)
	var/list/unused_on_z = SSmapping.unused_turfs["[target.z]"]

	TEST_ASSERT_EQUAL(normalization_result, TRUE, "Current packet success must not be poisoned by historical quarantine evidence.")
	TEST_ASSERT_EQUAL(counter.change_count, 1, "Duplicate input identities must be frozen and normalized only once.")
	TEST_ASSERT_EQUAL(count_identity_occurrences(world_index, target), 1, "Preparation must collapse duplicate world-area index membership exactly once.")
	TEST_ASSERT_EQUAL(count_identity_occurrences(world_pending_removals, target), 0, "Preparation must cancel every stale world-area pending removal.")
	TEST_ASSERT_EQUAL(count_identity_occurrences(unused_on_z, target), 1, "A deduplicated successful packet must publish exactly one allocator entry.")
	TEST_ASSERT(!(target in SSmapping.quarantined_reservation_turfs), "Successful current normalization must clear historical quarantine evidence for that coordinate.")


/datum/unit_test/apartment_pool_queue_removes_exact_completed_head
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_queue_removes_exact_completed_head/Run()
	var/queue_deadline = world.time + 5 SECONDS
	while(length(SSmapping.lists_to_reserve) && world.time < queue_deadline)
		sleep(1)
	TEST_ASSERT(!length(SSmapping.lists_to_reserve), "The queue-removal fixture requires an idle reservation worker.")
	if(length(SSmapping.lists_to_reserve))
		return
	var/list/turf/fixtures = claim_pool_turfs(2)
	TEST_ASSERT_EQUAL(length(fixtures), 2, "The reservation pool must expose two canonical test coordinates.")
	if(length(fixtures) != 2)
		return
	var/list/first_source = list(fixtures[1])
	var/list/second_source = list(fixtures[2])
	var/datum/reservation_pool_packet/first_packet = new(SSmapping, first_source, TRUE)
	var/datum/reservation_pool_packet/second_packet = new(SSmapping, second_source, TRUE)
	test_packets += first_packet
	test_packets += second_packet
	SSmapping.lists_to_reserve += first_packet
	SSmapping.lists_to_reserve += second_packet

	var/completed = wait_for_packets(list(first_packet, second_packet))

	TEST_ASSERT(completed, "Both queued packet datums must reach explicit completion.")
	TEST_ASSERT(first_packet.result == TRUE && second_packet.result == TRUE, "Both canonical queue-head packets must report exact TRUE.")
	TEST_ASSERT(!SSmapping.lists_to_reserve.Find(first_packet) && !SSmapping.lists_to_reserve.Find(second_packet), "Cut(1, 2) must remove each exact completed queue head without leaving a spin entry.")
	TEST_ASSERT(!length(first_source) && !length(second_source), "Each completed packet must consume only its own compatibility input list.")


/datum/unit_test/apartment_pool_missing_registry_fails_closed
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_missing_registry_fails_closed/Run()
	var/list/turf/fixtures = claim_pool_turfs(1)
	TEST_ASSERT_EQUAL(length(fixtures), 1, "The reservation pool must expose one canonical test coordinate.")
	if(length(fixtures) != 1)
		return
	var/turf/target = fixtures[1]
	var/datum/apartment_pool_registry_remover/remover = new(target)
	test_signal_handlers += remover
	var/list/source_packet = list(target)

	var/normalization_result = SSmapping.reserve_turfs(source_packet, await = TRUE)

	TEST_ASSERT_EQUAL(remover.queue_count, 1, "The fixture must remove the live normalization registry entry exactly once.")
	TEST_ASSERT(normalization_result != TRUE, "A missing registry entry after callbacks must fail the awaited packet.")
	TEST_ASSERT(!SSmapping.reservation_turfs_normalizing[target], "The removed registry entry must not be silently recreated after callbacks.")
	TEST_ASSERT(target in SSmapping.quarantined_reservation_turfs, "An unowned frozen coordinate with missing authority must retain quarantine evidence.")
	TEST_ASSERT(!(target.turf_flags & (RESERVATION_TURF | UNUSED_RESERVATION_TURF)) && target.blocks_air == TRUE, "Registry-loss quarantine must clear both allocator flags while preserving atmos isolation.")

/datum/unit_test/apartment_pool_compacted_pending_fails_closed
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_compacted_pending_fails_closed/Run()
	var/list/turf/fixtures = claim_pool_turfs(1)
	TEST_ASSERT_EQUAL(length(fixtures), 1, "The compaction test requires a canonical pool coordinate.")
	var/turf/target = fixtures[1]
	var/datum/apartment_pool_pending_compactor/compactor = new(target)
	test_signal_handlers += compactor
	var/list/source_packet = list(target)
	var/datum/reservation_pool_packet/packet = new(SSmapping, source_packet, TRUE)
	test_packets += packet
	SSmapping.lists_to_reserve += packet
	TEST_ASSERT(wait_for_packets(list(packet)), "A compacted pending list must complete fail-closed rather than runtime and strand its waiter.")
	TEST_ASSERT(packet.result != TRUE && !length(source_packet), "The failed packet must wake its compatibility waiter exactly once.")
	TEST_ASSERT(target in SSmapping.quarantined_reservation_turfs, "The exact failed coordinate must remain quarantined.")


/datum/unit_test/apartment_pool_recovery_preserves_or_aborts_exact_state
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_recovery_preserves_or_aborts_exact_state/Run()
	var/list/turf/fixtures = claim_pool_turfs(2)
	TEST_ASSERT_EQUAL(length(fixtures), 2, "The reservation pool must expose two canonical test coordinates.")
	if(length(fixtures) != 2)
		return
	var/turf/pending_turf = fixtures[1]
	var/turf/old_quarantine_turf = fixtures[2]
	var/datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/old_mapping = new
	var/datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/recovered_mapping = new
	var/datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/active_recovery_mapping = new
	test_mapping_controllers += old_mapping
	test_mapping_controllers += recovered_mapping
	test_mapping_controllers += active_recovery_mapping
	old_mapping.unused_turfs = list()
	old_mapping.used_turfs = list()
	old_mapping.quarantined_reservation_turfs = list()
	old_mapping.reservation_turfs_normalizing = list()
	old_mapping.lists_to_reserve = list()
	old_mapping.quarantined_reservation_turfs[old_quarantine_turf] = "older unrelated quarantine"
	var/list/source_packet = list(pending_turf)
	var/datum/reservation_pool_packet/packet = new(old_mapping, source_packet, TRUE)
	test_packets += packet
	packet.prepared = TRUE
	packet.pending_turfs += pending_turf
	old_mapping.reservation_turfs_normalizing[pending_turf] = packet
	old_mapping.lists_to_reserve += packet
	pending_turf.turf_flags = RESERVATION_TURF

	copy_recovery_state(recovered_mapping, old_mapping)
	var/coherent_recovery_result = recovered_mapping.recover_reservation_pool_state(old_mapping)
	var/coherent_state_preserved = coherent_recovery_result == TRUE \
		&& packet.controller == recovered_mapping \
		&& !packet.complete \
		&& recovered_mapping.lists_to_reserve[1] == packet \
		&& recovered_mapping.reservation_turfs_normalizing[pending_turf] == packet
	var/old_evidence_preserved = recovered_mapping.quarantined_reservation_turfs[old_quarantine_turf] == "older unrelated quarantine"

	recovered_mapping.active_reservation_pool_packet = packet
	packet.active_turf = pending_turf
	copy_recovery_state(active_recovery_mapping, recovered_mapping)
	var/active_recovery_result = active_recovery_mapping.recover_reservation_pool_state(recovered_mapping)

	TEST_ASSERT(coherent_state_preserved, "Recover must rebind a coherent idle packet and its exact normalizing registry without replaying work.")
	TEST_ASSERT(old_evidence_preserved, "Recover must preserve unrelated historical quarantine evidence.")
	TEST_ASSERT_EQUAL(active_recovery_result, TRUE, "Recovery must handle an in-flight packet through explicit fail-closed cancellation.")
	TEST_ASSERT(packet.complete && packet.result != TRUE && !length(source_packet), "An in-flight packet cannot be replayed after recovery and must complete FALSE for its waiter.")
	TEST_ASSERT(!active_recovery_mapping.reservation_turfs_normalizing[pending_turf] && !length(active_recovery_mapping.lists_to_reserve), "Recovery cancellation must remove only the exact packet registry and queue entry.")
	TEST_ASSERT(pending_turf in active_recovery_mapping.quarantined_reservation_turfs, "The exact unowned in-flight coordinate must retain recovery quarantine evidence.")
	TEST_ASSERT(!(pending_turf.turf_flags & (RESERVATION_TURF | UNUSED_RESERVATION_TURF)) && pending_turf.blocks_air == TRUE, "Recovery quarantine must remain unallocatable and atmos-isolated.")


/datum/unit_test/apartment_pool_packet_destroy_fails_closed_without_deleting_living
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_packet_destroy_fails_closed_without_deleting_living/Run()
	var/list/turf/fixtures = claim_pool_turfs(1)
	TEST_ASSERT_EQUAL(length(fixtures), 1, "The reservation pool must expose one canonical test coordinate.")
	if(length(fixtures) != 1)
		return
	var/turf/target = fixtures[1]
	var/list/source_packet = list(target)
	var/datum/reservation_pool_packet/packet = new(SSmapping, source_packet, TRUE)
	test_packets += packet
	var/prepared = SSmapping.prepare_reservation_pool_packet(packet)
	var/mob/living/carbon/human/consistent/protected_mob = allocate(/mob/living/carbon/human/consistent, target)
	protected_living += protected_mob

	qdel(packet)

	TEST_ASSERT_EQUAL(prepared, TRUE, "The teardown fixture must reach the pending registered state before packet destruction.")
	TEST_ASSERT(QDELETED(packet), "The explicitly destroyed packet datum must complete deletion.")
	TEST_ASSERT(!QDELETED(protected_mob) && protected_mob.loc == target, "Incomplete packet destruction must never clear or delete living.")
	TEST_ASSERT(!length(source_packet), "Fail-closed packet destruction must wake compatibility/await state by consuming its source list.")
	TEST_ASSERT(!SSmapping.reservation_turfs_normalizing[target], "Packet destruction must remove its exact pending registry entry.")
	TEST_ASSERT(target in SSmapping.quarantined_reservation_turfs, "Packet destruction must retain explicit evidence for its unowned pending coordinate.")
	TEST_ASSERT(!(target.turf_flags & (RESERVATION_TURF | UNUSED_RESERVATION_TURF)) && target.blocks_air == TRUE, "Destroyed packet state must remain unallocatable and atmos-isolated.")
