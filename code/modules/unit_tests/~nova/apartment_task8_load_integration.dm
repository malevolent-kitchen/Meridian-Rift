
/// Exercises the shared protected slot loader with a real yielding template. The lower barrier tests prove the
/// primitive hooks; these tests prove the caller keeps that exact window live and checks it after the yield.
/datum/unit_test/apartment_task8_load_integration
	abstract_type = /datum/unit_test/apartment_task8_load_integration
	parent_type = /datum/unit_test/apartment_lifecycle
	var/load_callback_ran = FALSE
	var/load_callback_move_result

/datum/unit_test/apartment_task8_load_integration/proc/raw_loc_living_during_load(mob/living/occupant, turf/target)
	load_callback_ran = TRUE
	occupant.loc = target

/datum/unit_test/apartment_task8_load_integration/proc/attempt_supported_living_move_during_load(mob/living/occupant, turf/target)
	load_callback_ran = TRUE
	load_callback_move_result = occupant.forceMove(target)

/datum/unit_test/apartment_task8_load_integration/proc/make_protected_load_fixture(suffix)
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(
		1,
		1,
		1,
		reservation_type = /datum/turf_reservation/condo,
	)
	if(!reservation)
		return null
	tracked_reservations |= reservation
	var/turf/target = reservation.bottom_left_turfs[1]
	target = target.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/district_slot/slot = new
	tracked_slots |= slot
	slot.bottom_left = target
	slot.footprint_turfs = list(target)
	var/datum/map_template/condo/apartment_lifecycle_test/template = new
	template.name = "Task 8 protected load [suffix]"
	tracked_escrow_templates |= template
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	if(!target || !safe_turf)
		return null
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new(list(target), safe_turf)
	if(load_window.load_window_is_safe(list(target)) != TRUE)
		qdel(load_window)
		return null
	return list(
		"reservation" = reservation,
		"slot" = slot,
		"target" = target,
		"safe_turf" = safe_turf,
		"template" = template,
		"load_window" = load_window,
	)

/datum/unit_test/apartment_task8_load_integration/proc/cleanup_protected_load_fixture(
	list/fixture,
	datum/apartment_protected_template_load/result,
)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = fixture?["load_window"]
	load_window?.release()
	qdel(load_window)
	if(result?.phase == APARTMENT_PROTECTED_LOAD_LOADED_NOT_INSTALLED)
		SSapartments.discard_uninstalled_protected_template_load(result)
	else if(result)
		result.created_atoms = SSapartments.cleanup_failed_protected_template_load(null, result.created_atoms)
	qdel(result)

/// A raw loc write bypasses movement signals. The first instruction after the yielding loader must nevertheless
/// scan the frozen footprint and reject publication while the still-active window keeps the living identity alive.
/datum/unit_test/apartment_protected_load_rechecks_window_after_yield
	parent_type = /datum/unit_test/apartment_task8_load_integration

/datum/unit_test/apartment_protected_load_rechecks_window_after_yield/Run()
	var/list/fixture = make_protected_load_fixture("raw loc")
	TEST_ASSERT(fixture, "The raw-loc protected-load fixture must allocate an exact guarded footprint.")
	if(!fixture)
		return
	var/turf/target = fixture["target"]
	var/turf/safe_turf = fixture["safe_turf"]
	var/datum/district_slot/slot = fixture["slot"]
	var/datum/map_template/condo/apartment_lifecycle_test/template = fixture["template"]
	var/datum/apartment_living_arrival_barrier/living_only/load_window = fixture["load_window"]
	var/mob/living/carbon/human/consistent/occupant = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/datum/apartment_protected_template_load/result = new
	template.during_load_callback = CALLBACK(src, PROC_REF(raw_loc_living_during_load), occupant, target)

	var/load_succeeded = SSapartments.load_protected_slot_template(
		slot,
		template,
		target,
		slot.footprint_turfs,
		result,
		load_window,
	)
	template.during_load_callback = null
	var/living_survived = occupant && !QDELETED(occupant)
	if(living_survived && get_turf(occupant) == target)
		occupant.forceMove(safe_turf)

	TEST_ASSERT(load_callback_ran, "The real template load must cross its yielding raw-loc callback.")
	TEST_ASSERT(!load_succeeded, "A protected template load must fail before install when its post-yield full scan sees a raw-loc living arrival.")
	TEST_ASSERT(living_survived, "The active load window must prevent the map clear from deleting the raw-loc living identity.")
	TEST_ASSERT(load_window.violation_reason, "The rejected load must retain explicit load-window violation evidence.")
	cleanup_protected_load_fixture(fixture, result)

TEST_FOCUS(/datum/unit_test/apartment_protected_load_rechecks_window_after_yield)

/// Supported movement is rejected before loc changes and does not poison an otherwise valid load. This proves the
/// guard stays registered across the real sleep while still allowing ordinary nonliving template replacement.
/datum/unit_test/apartment_protected_load_blocks_supported_arrival_across_yield
	parent_type = /datum/unit_test/apartment_task8_load_integration

/datum/unit_test/apartment_protected_load_blocks_supported_arrival_across_yield/Run()
	var/list/fixture = make_protected_load_fixture("supported move")
	TEST_ASSERT(fixture, "The supported-move protected-load fixture must allocate an exact guarded footprint.")
	if(!fixture)
		return
	var/turf/target = fixture["target"]
	var/turf/safe_turf = fixture["safe_turf"]
	var/datum/district_slot/slot = fixture["slot"]
	var/datum/map_template/condo/apartment_lifecycle_test/template = fixture["template"]
	var/datum/apartment_living_arrival_barrier/living_only/load_window = fixture["load_window"]
	var/mob/living/carbon/human/consistent/occupant = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/datum/apartment_protected_template_load/result = new
	template.during_load_callback = CALLBACK(src, PROC_REF(attempt_supported_living_move_during_load), occupant, target)

	var/load_succeeded = SSapartments.load_protected_slot_template(
		slot,
		template,
		target,
		slot.footprint_turfs,
		result,
		load_window,
	)
	template.during_load_callback = null
	var/window_stayed_safe = load_window.load_window_is_safe(slot.footprint_turfs) == TRUE

	TEST_ASSERT(load_callback_ran, "The real template load must cross its yielding supported-move callback.")
	TEST_ASSERT(load_callback_move_result == FALSE && occupant.loc == safe_turf, "The active load window must block a supported living arrival before its loc changes.")
	TEST_ASSERT(load_succeeded && window_stayed_safe, "A blocked supported arrival must not poison or prevent a legitimate nonliving protected load.")
	cleanup_protected_load_fixture(fixture, result)

TEST_FOCUS(/datum/unit_test/apartment_protected_load_blocks_supported_arrival_across_yield)
