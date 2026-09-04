
/// Records whether a legitimate nonliving template object reached Destroy() while a load-window barrier was active.
/obj/effect/apartment_load_window_qdel_probe
	name = "apartment load-window qdel probe"
	var/destroy_call_count = 0

/obj/effect/apartment_load_window_qdel_probe/Destroy(force)
	destroy_call_count++
	return ..()

/// Models the exact limit of a PRE-qdel-only load window: the target contains no living identity when PRE-qdel runs,
/// then its own Destroy() performs a raw loc write. LETMELIVE keeps the resulting graph observable by the mandatory
/// phase scan. Production code which raw-deletes such a newly injected identity needs its own existing engine hook;
/// the load barrier cannot predict future Destroy() mutations and must not claim that it can.
/obj/effect/apartment_load_window_late_living_injector
	name = "apartment load-window late living injector"
	var/destroy_call_count = 0
	var/cleanup_mode = FALSE
	var/mob/living/injected_living

/obj/effect/apartment_load_window_late_living_injector/Destroy(force)
	destroy_call_count++
	if(cleanup_mode)
		injected_living = null
		return ..()
	if(injected_living && !QDELETED(injected_living))
		injected_living.loc = src
	return QDEL_HINT_LETMELIVE

/datum/unit_test/apartment_load_window_barrier
	abstract_type = /datum/unit_test/apartment_load_window_barrier
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_load_window_barrier/proc/new_load_window(turf/guarded_turf, turf/safe_turf)
	return new /datum/apartment_living_arrival_barrier/living_only(list(guarded_turf), safe_turf)

/datum/unit_test/apartment_load_window_barrier/proc/cleanup_load_window_fixture(
	datum/apartment_living_arrival_barrier/barrier,
	list/atom/movable/cleanup_targets,
	turf/safe_turf,
)
	if(barrier && !QDELETED(barrier))
		barrier.release()
		qdel(barrier)
	// Move every living identity out before deleting any parent which may still recursively contain it.
	for(var/mob/living/occupant as anything in cleanup_targets)
		if(!QDELETED(occupant) && safe_turf)
			occupant.forceMove(safe_turf)
	for(var/atom/movable/target as anything in cleanup_targets)
		if(!QDELETED(target))
			qdel(target, force = TRUE)

/// The subtype itself is the immutable mode bit. The established base type remains the only sealable secure clear
/// authority, while LIVING_ONLY can neither seal nor satisfy the reservation authority contract.
/datum/unit_test/apartment_load_window_mode_is_immutable
	parent_type = /datum/unit_test/apartment_load_window_barrier

/datum/unit_test/apartment_load_window_mode_is_immutable/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/exclusive = new(frozen_footprint, safe_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_load_window(guarded_turf, safe_turf)
	var/datum/apartment_living_arrival_barrier/living_only/prepare_window = new_load_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_qdel_probe/nonliving_target = new(guarded_turf)
	var/exclusive_sealed = exclusive.seal_after_evacuation(frozen_footprint)
	var/exclusive_is_authority = exclusive.is_secure_transaction_authority(frozen_footprint) == TRUE
	var/load_window_is_not_authority = load_window.is_secure_transaction_authority(frozen_footprint) == FALSE
	var/load_window_seal_result = load_window.seal_after_evacuation(frozen_footprint)
	var/load_window_stayed_unsealed = !load_window.sealed
	var/load_window_was_poisoned = !isnull(load_window.violation_reason)
	var/load_window_prepare_result = prepare_window.prepare_turf(guarded_turf, list(nonliving_target))
	var/prepare_window_was_poisoned = !isnull(prepare_window.violation_reason)

	exclusive.release()
	qdel(exclusive)
	cleanup_load_window_fixture(load_window, list(), safe_turf)
	cleanup_load_window_fixture(prepare_window, list(nonliving_target), safe_turf)

	TEST_ASSERT(guarded_turf && safe_turf && exclusive_sealed && exclusive_is_authority, "The established barrier base type must remain the default sealed secure turf-clear authority.")
	TEST_ASSERT(load_window_prepare_result == FALSE && prepare_window_was_poisoned, "A LIVING_ONLY load window must reject direct entry into the turf-empty deletion protocol and fail closed.")
	TEST_ASSERT(load_window_seal_result == FALSE && load_window_stayed_unsealed, "A LIVING_ONLY load window must reject every attempt to seal or upgrade it into turf-empty authority.")
	TEST_ASSERT(load_window_is_not_authority && load_window_was_poisoned, "A rejected LIVING_ONLY authority escalation must fail closed and remain unusable as a secure reservation guard.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_mode_is_immutable)

/// A normal template cleanup may qdel nonliving atoms after the map loader yields. LIVING_ONLY must not turn that
/// legitimate load work into a global deletion embargo.
/datum/unit_test/apartment_load_window_allows_nonliving_qdel_after_yield
	parent_type = /datum/unit_test/apartment_load_window_barrier

/datum/unit_test/apartment_load_window_allows_nonliving_qdel_after_yield/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_load_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_qdel_probe/nonliving_target = new(guarded_turf)
	var/initial_scan_passed = load_window.load_window_is_safe(frozen_footprint) == TRUE
	var/start_time = world.time
	sleep(1)
	var/crossed_world_time = world.time > start_time
	qdel(nonliving_target, force = TRUE)
	var/nonliving_qdel_completed = QDELETED(nonliving_target) && nonliving_target.destroy_call_count == 1
	var/post_qdel_scan_passed = load_window.load_window_is_safe(frozen_footprint) == TRUE
	var/retired_cleanly = load_window.retire_load_window_after_success(frozen_footprint) == TRUE
	var/hooks_were_released = !load_window.active && isnull(load_window.violation_reason)

	qdel(load_window)
	if(!QDELETED(nonliving_target))
		qdel(nonliving_target, force = TRUE)

	TEST_ASSERT(guarded_turf && safe_turf && initial_scan_passed && crossed_world_time, "The nonliving-qdel fixture must establish a clean load window which remains active across a real yield.")
	TEST_ASSERT(nonliving_qdel_completed, "LIVING_ONLY must allow a legitimate nonliving template qdel inside its frozen footprint after the loader yields.")
	TEST_ASSERT(post_qdel_scan_passed && retired_cleanly && hooks_were_released, "Allowed nonliving cleanup must neither poison the load window nor prevent its explicit successful retirement.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_allows_nonliving_qdel_after_yield)

/// Destination preflight walks the complete containment chain. Both a living root and a nonliving root recursively
/// carrying living must therefore be stopped before either enters the frozen footprint.
/datum/unit_test/apartment_load_window_blocks_direct_and_recursive_living_arrivals
	parent_type = /datum/unit_test/apartment_load_window_barrier

/datum/unit_test/apartment_load_window_blocks_direct_and_recursive_living_arrivals/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_load_window(guarded_turf, safe_turf)
	var/mob/living/carbon/human/consistent/direct_living = allocate(/mob/living/carbon/human/consistent, safe_turf)
	var/obj/effect/apartment_load_window_qdel_probe/recursive_root = new(safe_turf)
	var/mob/living/carbon/human/consistent/nested_living = allocate(/mob/living/carbon/human/consistent, recursive_root)

	var/direct_move_result = direct_living.forceMove(guarded_turf)
	var/recursive_move_result = recursive_root.forceMove(guarded_turf)
	var/direct_was_blocked = direct_move_result == FALSE && direct_living.loc == safe_turf
	var/recursive_was_blocked = recursive_move_result == FALSE \
		&& recursive_root.loc == safe_turf && nested_living.loc == recursive_root
	var/window_remained_safe = load_window.load_window_is_safe(frozen_footprint) == TRUE
	var/retired_cleanly = load_window.retire_load_window_after_success(frozen_footprint) == TRUE

	qdel(load_window)
	cleanup_load_window_fixture(null, list(direct_living, nested_living, recursive_root), safe_turf)

	TEST_ASSERT(guarded_turf && safe_turf && direct_was_blocked, "LIVING_ONLY destination preflight must block a direct living arrival before its loc changes.")
	TEST_ASSERT(recursive_was_blocked, "LIVING_ONLY destination preflight must block a nonliving arrival root which recursively carries living.")
	TEST_ASSERT(window_remained_safe && retired_cleanly, "Fully blocked arrivals leave no living residue and must not force an otherwise clean load to quarantine.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_blocks_direct_and_recursive_living_arrivals)

/// Initialization cannot be cancelled before the atom exists. The existing global post-init hook must eject both a
/// direct new living and one initialized inside a nonliving root, then poison the load so publication cannot proceed.
/datum/unit_test/apartment_load_window_ejects_initialized_direct_and_nested_living
	parent_type = /datum/unit_test/apartment_load_window_barrier

/datum/unit_test/apartment_load_window_ejects_initialized_direct_and_nested_living/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_load_window(guarded_turf, safe_turf)
	var/mob/living/carbon/human/consistent/direct_living = allocate(/mob/living/carbon/human/consistent, guarded_turf)
	var/obj/effect/apartment_load_window_qdel_probe/nested_root = new(guarded_turf)
	var/mob/living/carbon/human/consistent/nested_living = allocate(/mob/living/carbon/human/consistent, nested_root)

	var/direct_was_ejected = !QDELETED(direct_living) && direct_living.loc == safe_turf
	var/nested_was_ejected = !QDELETED(nested_living) && nested_living.loc == safe_turf \
		&& nested_root.loc == guarded_turf
	var/window_failed = load_window.load_window_is_safe(frozen_footprint) == FALSE \
		&& !isnull(load_window.violation_reason)

	cleanup_load_window_fixture(load_window, list(direct_living, nested_living, nested_root), safe_turf)

	TEST_ASSERT(guarded_turf && safe_turf && direct_was_ejected, "A living identity initialized directly in a LIVING_ONLY footprint must survive and be ejected through the existing post-init hook.")
	TEST_ASSERT(nested_was_ejected, "A living identity initialized inside a nonliving root in the footprint must survive and be ejected without deleting that root.")
	TEST_ASSERT(window_failed, "An uncancellable initialized arrival must poison the load window so the caller cannot publish a mixed-time apartment load.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_ejects_initialized_direct_and_nested_living)

/// Raw loc writes emit neither destination preflight nor Moved(). Explicit phase scans are therefore mandatory and
/// must recurse through nonliving roots rather than inspecting only direct turf contents.
/datum/unit_test/apartment_load_window_phase_scan_detects_raw_nested_living
	parent_type = /datum/unit_test/apartment_load_window_barrier

/datum/unit_test/apartment_load_window_phase_scan_detects_raw_nested_living/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_load_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_qdel_probe/nested_root = new(guarded_turf)
	var/mob/living/carbon/human/consistent/nested_living = allocate(/mob/living/carbon/human/consistent, safe_turf)

	nested_living.loc = nested_root
	var/raw_write_bypassed_signals = isnull(load_window.violation_reason) && nested_living.loc == nested_root
	var/scan_result = load_window.load_window_is_safe(frozen_footprint)
	var/scan_failed_closed = scan_result == FALSE && !isnull(load_window.violation_reason)
	var/living_survived = !QDELETED(nested_living) && nested_living.loc == nested_root

	cleanup_load_window_fixture(load_window, list(nested_living, nested_root), safe_turf)

	TEST_ASSERT(guarded_turf && safe_turf && raw_write_bypassed_signals, "The raw-loc fixture must reach the explicit phase boundary without falsely exercising a movement or initialization hook.")
	TEST_ASSERT(scan_failed_closed, "A LIVING_ONLY phase scan must reject living hidden recursively beneath a nonliving footprint root.")
	TEST_ASSERT(living_survived, "Phase validation must preserve the raw-loc living identity for evacuation and recovery rather than deleting it.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_phase_scan_detects_raw_nested_living)

/// PRE-qdel can prove that a graph already contains living. It must veto the nonliving root before Destroy(), retain
/// the complete graph in place, and poison the load window.
/datum/unit_test/apartment_load_window_blocks_qdel_of_recursive_living_graph
	parent_type = /datum/unit_test/apartment_load_window_barrier

/datum/unit_test/apartment_load_window_blocks_qdel_of_recursive_living_graph/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_load_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_qdel_probe/recursive_root = new(safe_turf)
	var/mob/living/carbon/human/consistent/nested_living = allocate(/mob/living/carbon/human/consistent, recursive_root)
	recursive_root.loc = guarded_turf

	qdel(recursive_root, force = TRUE)
	var/root_survived_before_destroy = !QDELETED(recursive_root) \
		&& recursive_root.destroy_call_count == 0 && recursive_root.loc == guarded_turf
	var/living_survived = !QDELETED(nested_living) && nested_living.loc == recursive_root
	var/window_failed = load_window.load_window_is_safe(frozen_footprint) == FALSE \
		&& !isnull(load_window.violation_reason)

	cleanup_load_window_fixture(load_window, list(nested_living, recursive_root), safe_turf)

	TEST_ASSERT(guarded_turf && safe_turf && root_survived_before_destroy, "LIVING_ONLY must veto qdel of a nonliving footprint root which already recursively contains living before Destroy() runs.")
	TEST_ASSERT(living_survived, "Vetoing the recursive root qdel must preserve the exact nested living identity in place.")
	TEST_ASSERT(window_failed, "An attempted qdel of a recursively living footprint graph must poison the load window and prevent successful retirement.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_blocks_qdel_of_recursive_living_graph)

/// PRE-qdel cannot know that an otherwise nonliving target will raw-loc external living during its own Destroy(). The
/// target is deliberately allowed to enter Destroy(); because this fixture remains alive, the next required phase
/// scan observes the resulting graph and fails. No generic post-Destroy interception is claimed for LIVING_ONLY.
/datum/unit_test/apartment_load_window_late_destroy_injection_requires_phase_scan
	parent_type = /datum/unit_test/apartment_load_window_barrier

/datum/unit_test/apartment_load_window_late_destroy_injection_requires_phase_scan/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_load_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_late_living_injector/injector = new(guarded_turf)
	var/mob/living/carbon/human/consistent/injected_living = allocate(/mob/living/carbon/human/consistent, safe_turf)
	injector.injected_living = injected_living

	qdel(injector)
	var/pre_qdel_correctly_did_not_predict_future_mutation = injector.destroy_call_count == 1 \
		&& !QDELETED(injector) && isnull(load_window.violation_reason)
	var/injected_graph_is_observable = !QDELETED(injected_living) && injected_living.loc == injector \
		&& injector.loc == guarded_turf
	var/scan_result = load_window.load_window_is_safe(frozen_footprint)
	var/phase_scan_failed = scan_result == FALSE && !isnull(load_window.violation_reason)

	load_window.release()
	qdel(load_window)
	if(!QDELETED(injected_living))
		injected_living.forceMove(safe_turf)
	injector.injected_living = null
	injector.cleanup_mode = TRUE
	if(!QDELETED(injector))
		qdel(injector, force = TRUE)
	if(!QDELETED(injected_living))
		qdel(injected_living, force = TRUE)

	TEST_ASSERT(guarded_turf && safe_turf && pre_qdel_correctly_did_not_predict_future_mutation, "LIVING_ONLY must allow an initially nonliving target into Destroy() instead of imposing a speculative nonliving qdel embargo.")
	TEST_ASSERT(injected_graph_is_observable && phase_scan_failed, "When late raw-loc living remains observable, the mandatory post-yield/destructive-boundary scan must preserve it and fail the load window.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_late_destroy_injection_requires_phase_scan)
