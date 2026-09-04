/// External evidence survives even when the guarded target legitimately requests HARDDEL_NOW.
/datum/apartment_load_window_exact_delete_witness
	var/destroy_call_count = 0

/// Adversarial Destroy fixture for the one-target load-window cleanup capability. Each optional action happens
/// after PRE-qdel authorization, so the post-Destroy guard—not a predictive placement rule—must arbitrate it.
/obj/effect/apartment_load_window_exact_delete_probe
	name = "apartment load-window exact-delete probe"
	var/destroy_call_count = 0
	var/use_parent_destroy = TRUE
	var/destroy_hint = QDEL_HINT_QUEUE
	var/return_null_hint = FALSE
	var/mob/living/raw_loc_living
	var/atom/raw_loc_destination
	var/atom/movable/nested_qdel_target
	var/datum/apartment_living_arrival_barrier/living_only/window_to_tamper
	var/atom/movable/replacement_active_target
	var/atom/movable/retained_identity_to_replace
	var/atom/movable/replacement_retained_identity
	var/retained_nonmovable_replacement
	var/datum/apartment_load_window_exact_delete_witness/witness

/obj/effect/apartment_load_window_exact_delete_probe/Destroy(force)
	destroy_call_count++
	if(witness)
		witness.destroy_call_count++
	if(raw_loc_living && !QDELETED(raw_loc_living))
		raw_loc_living.loc = raw_loc_destination || src
	if(nested_qdel_target)
		qdel(nested_qdel_target)
	if(window_to_tamper)
		if(replacement_active_target)
			window_to_tamper.active_delete_target = replacement_active_target
		if(retained_identity_to_replace && replacement_retained_identity)
			var/retained_index = window_to_tamper.retained_delete_targets.Find(retained_identity_to_replace)
			if(retained_index)
				window_to_tamper.retained_delete_targets[retained_index] = replacement_retained_identity
				window_to_tamper.retained_delete_target_lookup -= retained_identity_to_replace
				window_to_tamper.retained_delete_target_lookup[replacement_retained_identity] = TRUE
		else if(retained_identity_to_replace && !isnull(retained_nonmovable_replacement))
			var/nonmovable_retained_index = window_to_tamper.retained_delete_targets.Find(retained_identity_to_replace)
			if(nonmovable_retained_index)
				window_to_tamper.retained_delete_targets[nonmovable_retained_index] = retained_nonmovable_replacement
				window_to_tamper.retained_delete_target_lookup -= retained_identity_to_replace
				window_to_tamper.retained_delete_target_lookup[retained_nonmovable_replacement] = TRUE
	if(use_parent_destroy)
		return ..()
	return return_null_hint ? null : destroy_hint

/datum/unit_test/apartment_load_window_exact_delete
	abstract_type = /datum/unit_test/apartment_load_window_exact_delete
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_load_window_exact_delete/proc/new_exact_delete_window(turf/guarded_turf, turf/safe_turf)
	return new /datum/apartment_living_arrival_barrier/living_only(list(guarded_turf), safe_turf)

/datum/unit_test/apartment_load_window_exact_delete/proc/dispose_exact_delete_fixture(
	datum/apartment_living_arrival_barrier/living_only/load_window,
	list/atom/movable/targets,
	list/mob/living/living_targets,
	turf/safe_turf,
)
	load_window?.release()
	for(var/mob/living/occupant as anything in living_targets)
		if(!QDELETED(occupant) && safe_turf)
			occupant.forceMove(safe_turf)
	for(var/obj/effect/apartment_load_window_exact_delete_probe/probe as anything in targets)
		if(QDELETED(probe))
			continue
		probe.raw_loc_living = null
		probe.raw_loc_destination = null
		probe.nested_qdel_target = null
		probe.window_to_tamper = null
		probe.replacement_active_target = null
		probe.retained_identity_to_replace = null
		probe.replacement_retained_identity = null
		probe.retained_nonmovable_replacement = null
		probe.witness = null
		probe.return_null_hint = FALSE
		probe.use_parent_destroy = TRUE
		qdel(probe, force = TRUE)
	if(load_window && !QDELETED(load_window))
		qdel(load_window)
	for(var/mob/living/occupant as anything in living_targets)
		if(!QDELETED(occupant))
			qdel(occupant, force = TRUE)

/// A successful leaf deletion retains the exact QDELETED identity until the whole load window retires. The retained
/// reference must remain admissible to every later post-yield scan; otherwise more than one restore cleanup cannot run.
/datum/unit_test/apartment_load_window_exact_delete_retains_until_retirement
	parent_type = /datum/unit_test/apartment_load_window_exact_delete

/datum/unit_test/apartment_load_window_exact_delete_retains_until_retirement/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_exact_delete_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_exact_delete_probe/first_target = new(guarded_turf)
	var/obj/effect/apartment_load_window_exact_delete_probe/second_target = new(guarded_turf)
	var/start_time = world.time
	sleep(1)

	var/first_delete_succeeded = load_window.delete_exact_nonliving_target(first_target, frozen_footprint) == TRUE
	var/second_delete_succeeded = load_window.delete_exact_nonliving_target(second_target, frozen_footprint) == TRUE
	var/exact_identities_retained = QDELETED(first_target) && QDELETED(second_target) \
		&& first_target in load_window.retained_delete_targets \
		&& second_target in load_window.retained_delete_targets \
		&& load_window.retained_delete_target_lookup[first_target] == TRUE \
		&& load_window.retained_delete_target_lookup[second_target] == TRUE
	var/post_delete_scan_passed = load_window.load_window_is_safe(frozen_footprint) == TRUE
	var/retired_cleanly = load_window.retire_load_window_after_success(frozen_footprint) == TRUE
	var/retention_released = !length(load_window.retained_delete_targets) \
		&& !length(load_window.retained_delete_target_lookup) && !load_window.active

	qdel(load_window)

	TEST_ASSERT(world.time > start_time, "The exact-delete fixture must exercise a caller resuming after a real yield.")
	TEST_ASSERT(first_delete_succeeded && second_delete_succeeded && exact_identities_retained, "Each call must authorize only its requested leaf while preserving prior exact queued identities for the next cleanup.")
	TEST_ASSERT(post_delete_scan_passed, "A clean QDELETED strong reference must remain safe for later restore cleanup calls and phase scans.")
	TEST_ASSERT(retired_cleanly && retention_released, "Successful load-window retirement must release all qdel hooks and retained QDELETED identities exactly once.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_exact_delete_retains_until_retirement)

/// Destroy can raw-loc living only after the exact entry was authorized. The post guard must cancel the qdel, retain
/// the torn-down target as recovery evidence, and evacuate the living identity before returning FALSE to its caller.
/datum/unit_test/apartment_load_window_exact_delete_cancels_raw_living_injection
	parent_type = /datum/unit_test/apartment_load_window_exact_delete

/datum/unit_test/apartment_load_window_exact_delete_cancels_raw_living_injection/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_exact_delete_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_exact_delete_probe/target = new(guarded_turf)
	var/mob/living/carbon/human/consistent/injected_living = allocate(/mob/living/carbon/human/consistent, safe_turf)
	target.raw_loc_living = injected_living

	var/delete_result = load_window.delete_exact_nonliving_target(target, frozen_footprint)
	var/destroy_ran_once = target.destroy_call_count == 1
	var/target_was_retained = !QDELETED(target) \
		&& load_window.recovery_only_delete_target == target \
		&& target in load_window.retained_delete_targets
	var/living_was_evacuated = !QDELETED(injected_living) && get_turf(injected_living) == safe_turf
	var/window_failed_closed = load_window.load_window_is_safe(frozen_footprint) == FALSE \
		&& !isnull(load_window.violation_reason)

	dispose_exact_delete_fixture(load_window, list(target), list(injected_living), safe_turf)

	TEST_ASSERT(delete_result == FALSE && destroy_ran_once, "Late raw-loc living must cancel the already-entered exact qdel after one Destroy call.")
	TEST_ASSERT(target_was_retained, "A cancelled post-Destroy deletion must keep the exact nonliving target as recovery-only evidence.")
	TEST_ASSERT(living_was_evacuated, "Living introduced during Destroy must survive and be evacuated through the load window's existing recovery path.")
	TEST_ASSERT(window_failed_closed, "Post-Destroy living injection must permanently poison this load window so callers cannot publish it.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_exact_delete_cancels_raw_living_injection)

/// LETMELIVE and a missing hint are not successful cleanup proofs. Both must be post-cancelled and retained instead
/// of inheriting qdel's permissive fallback behavior for ordinary callers.
/datum/unit_test/apartment_load_window_exact_delete_rejects_abnormal_hints
	parent_type = /datum/unit_test/apartment_load_window_exact_delete

/datum/unit_test/apartment_load_window_exact_delete_rejects_abnormal_hints/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/letmelive_window = new_exact_delete_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_exact_delete_probe/letmelive_target = new(guarded_turf)
	letmelive_target.use_parent_destroy = FALSE
	letmelive_target.destroy_hint = QDEL_HINT_LETMELIVE
	var/letmelive_result = letmelive_window.delete_exact_nonliving_target(letmelive_target, frozen_footprint)
	var/letmelive_was_retained = !QDELETED(letmelive_target) \
		&& letmelive_window.recovery_only_delete_target == letmelive_target
	dispose_exact_delete_fixture(letmelive_window, list(letmelive_target), list(), safe_turf)

	var/datum/apartment_living_arrival_barrier/living_only/null_window = new_exact_delete_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_exact_delete_probe/null_target = new(guarded_turf)
	null_target.use_parent_destroy = FALSE
	null_target.return_null_hint = TRUE
	var/null_result = null_window.delete_exact_nonliving_target(null_target, frozen_footprint)
	var/null_was_retained = !QDELETED(null_target) \
		&& null_window.recovery_only_delete_target == null_target
	dispose_exact_delete_fixture(null_window, list(null_target), list(), safe_turf)

	TEST_ASSERT(letmelive_result == FALSE && letmelive_was_retained, "LETMELIVE must be an abnormal guarded-cleanup result which retains exact recovery evidence.")
	TEST_ASSERT(null_result == FALSE && null_was_retained, "A null Destroy hint must be rejected instead of silently entering qdel's ordinary fallback queue.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_exact_delete_rejects_abnormal_hints)

/// Direct mutation of the active-target field must not substitute another identity into the caller's capability.
/datum/unit_test/apartment_load_window_exact_delete_rejects_target_substitution
	parent_type = /datum/unit_test/apartment_load_window_exact_delete

/datum/unit_test/apartment_load_window_exact_delete_rejects_target_substitution/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_exact_delete_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_exact_delete_probe/target = new(guarded_turf)
	var/obj/effect/apartment_load_window_exact_delete_probe/substitute = new(guarded_turf)
	target.window_to_tamper = load_window
	target.replacement_active_target = substitute

	var/delete_result = load_window.delete_exact_nonliving_target(target, frozen_footprint)
	var/exact_target_retained = !QDELETED(target) \
		&& load_window.recovery_only_delete_target == target \
		&& target in load_window.retained_delete_targets
	var/substitute_untouched = !QDELETED(substitute) && substitute.destroy_call_count == 0

	dispose_exact_delete_fixture(load_window, list(target, substitute), list(), safe_turf)

	TEST_ASSERT(delete_result == FALSE && exact_target_retained, "Changing the active-target field during Destroy must cancel and retain the originally authorized identity.")
	TEST_ASSERT(substitute_untouched, "An identity substituted into mutable barrier state must never inherit the original target's qdel capability.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_exact_delete_rejects_target_substitution)

/// Freezing only the retention list object and count is insufficient: Destroy could replace one earlier entry and
/// its lookup key in place. The callback must compare a caller-private identity snapshot and recovery must use that
/// same snapshot to find living hidden beneath the removed QDELETED ancestry.
/datum/unit_test/apartment_load_window_exact_delete_rejects_retained_identity_swap
	parent_type = /datum/unit_test/apartment_load_window_exact_delete

/datum/unit_test/apartment_load_window_exact_delete_rejects_retained_identity_swap/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_exact_delete_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_exact_delete_probe/prior_target = new(guarded_turf)
	var/prior_delete_succeeded = load_window.delete_exact_nonliving_target(prior_target, frozen_footprint) == TRUE
	var/obj/effect/apartment_load_window_exact_delete_probe/replacement_identity = new(safe_turf)
	qdel(replacement_identity)
	var/obj/effect/apartment_load_window_exact_delete_probe/active_target = new(guarded_turf)
	var/mob/living/carbon/human/consistent/hidden_living = allocate(/mob/living/carbon/human/consistent, safe_turf)
	active_target.use_parent_destroy = FALSE
	active_target.raw_loc_living = hidden_living
	active_target.raw_loc_destination = prior_target
	active_target.window_to_tamper = load_window
	active_target.retained_identity_to_replace = prior_target
	active_target.replacement_retained_identity = replacement_identity

	var/delete_result = load_window.delete_exact_nonliving_target(active_target, frozen_footprint)
	var/equal_cardinality_swap_completed = length(load_window.retained_delete_targets) == 2 \
		&& length(load_window.retained_delete_target_lookup) == 2 \
		&& replacement_identity in load_window.retained_delete_targets \
		&& load_window.retained_delete_target_lookup[replacement_identity] == TRUE \
		&& !(prior_target in load_window.retained_delete_targets)
	var/active_target_retained = !QDELETED(active_target) \
		&& load_window.recovery_only_delete_target == active_target
	var/hidden_living_was_evacuated = !QDELETED(hidden_living) && get_turf(hidden_living) == safe_turf

	dispose_exact_delete_fixture(load_window, list(active_target), list(hidden_living), safe_turf)

	TEST_ASSERT(prior_delete_succeeded && QDELETED(prior_target) && QDELETED(replacement_identity), "The identity-swap fixture must begin with two distinct QDELETED references.")
	TEST_ASSERT(equal_cardinality_swap_completed, "The hostile Destroy must preserve the mutable retention lists' superficial shape while replacing an earlier exact identity.")
	TEST_ASSERT(delete_result == FALSE && active_target_retained, "An in-place retained-identity substitution must cancel and retain the currently authorized target.")
	TEST_ASSERT(hidden_living_was_evacuated, "Recovery must use the frozen identity snapshot to find living hidden below the removed prior ancestry.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_exact_delete_rejects_retained_identity_swap)

/// Corrupting an identity list to a non-movable value is not a publication bypass, but later safety scans must also
/// reject it without dereferencing datum-only qdel state and turning a contained failure into a runtime.
/datum/unit_test/apartment_load_window_exact_delete_rejects_nonmovable_retention_corruption
	parent_type = /datum/unit_test/apartment_load_window_exact_delete

/datum/unit_test/apartment_load_window_exact_delete_rejects_nonmovable_retention_corruption/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_exact_delete_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_exact_delete_probe/prior_target = new(guarded_turf)
	var/prior_delete_succeeded = load_window.delete_exact_nonliving_target(prior_target, frozen_footprint) == TRUE
	var/obj/effect/apartment_load_window_exact_delete_probe/active_target = new(guarded_turf)
	active_target.window_to_tamper = load_window
	active_target.retained_identity_to_replace = prior_target
	active_target.retained_nonmovable_replacement = "hostile-nonmovable-retained-identity"

	var/delete_result = load_window.delete_exact_nonliving_target(active_target, frozen_footprint)
	var/nonmovable_corruption_was_rejected = delete_result == FALSE \
		&& !QDELETED(active_target) \
		&& load_window.recovery_only_delete_target == active_target \
		&& load_window.load_window_is_safe(frozen_footprint) == FALSE

	dispose_exact_delete_fixture(load_window, list(active_target), list(), safe_turf)

	TEST_ASSERT(prior_delete_succeeded && QDELETED(prior_target), "The non-movable corruption fixture must begin with one retained queued identity.")
	TEST_ASSERT(nonmovable_corruption_was_rejected, "A non-movable retention entry must fail closed through later safety scans without a runtime.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_exact_delete_rejects_nonmovable_retention_corruption)

/// The capability is one qdel entry, not permission for arbitrary cleanup from inside Destroy(). A sibling attempt
/// must be stopped before its Destroy while the outer target is cancelled and retained as evidence of the violation.
/datum/unit_test/apartment_load_window_exact_delete_blocks_nested_sibling_qdel
	parent_type = /datum/unit_test/apartment_load_window_exact_delete

/datum/unit_test/apartment_load_window_exact_delete_blocks_nested_sibling_qdel/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_exact_delete_window(guarded_turf, safe_turf)
	var/obj/effect/apartment_load_window_exact_delete_probe/target = new(guarded_turf)
	var/obj/effect/apartment_load_window_exact_delete_probe/sibling = new(guarded_turf)
	target.nested_qdel_target = sibling

	var/delete_result = load_window.delete_exact_nonliving_target(target, frozen_footprint)
	var/sibling_was_blocked = !QDELETED(sibling) && sibling.destroy_call_count == 0
	var/outer_was_retained = !QDELETED(target) \
		&& load_window.recovery_only_delete_target == target \
		&& !isnull(load_window.violation_reason)

	dispose_exact_delete_fixture(load_window, list(target, sibling), list(), safe_turf)

	TEST_ASSERT(delete_result == FALSE && outer_was_retained, "A nested sibling qdel attempt must invalidate and retain the exact outer cleanup target.")
	TEST_ASSERT(sibling_was_blocked, "The nested sibling must be blocked before Destroy rather than sharing the outer target's authorization.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_exact_delete_blocks_nested_sibling_qdel)

/// HARDDEL_NOW is valid only after the post guard atomically drops its own strong retention. This proves the
/// immediate raw-delete path cannot leave a stale target key while still allowing a clean window retirement.
/datum/unit_test/apartment_load_window_exact_delete_harddel_clears_retention
	parent_type = /datum/unit_test/apartment_load_window_exact_delete

/datum/unit_test/apartment_load_window_exact_delete_harddel_clears_retention/Run()
	var/turf/guarded_turf = run_loc_floor_bottom_left
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/list/turf/frozen_footprint = list(guarded_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new_exact_delete_window(guarded_turf, safe_turf)
	var/datum/apartment_load_window_exact_delete_witness/witness = new
	var/obj/effect/apartment_load_window_exact_delete_probe/target = new(guarded_turf)
	target.use_parent_destroy = FALSE
	target.destroy_hint = QDEL_HINT_HARDDEL_NOW
	target.witness = witness

	var/delete_succeeded = load_window.delete_exact_nonliving_target(target, frozen_footprint) == TRUE
	var/harddel_completed = isnull(target) && witness.destroy_call_count == 1
	var/retention_was_removed = !length(load_window.retained_delete_targets) \
		&& !length(load_window.retained_delete_target_lookup)
	var/window_remained_safe = load_window.load_window_is_safe(frozen_footprint) == TRUE
	var/retired_cleanly = load_window.retire_load_window_after_success(frozen_footprint) == TRUE

	qdel(load_window)
	qdel(witness)

	TEST_ASSERT(delete_succeeded && harddel_completed, "An exact nonliving target may complete one valid immediate hard delete after post-Destroy validation.")
	TEST_ASSERT(retention_was_removed, "HARDDEL_NOW must remove the exact strong retention before qdel performs raw deletion.")
	TEST_ASSERT(window_remained_safe && retired_cleanly, "A clean immediate hard delete must leave no stale capability state and permit explicit retirement.")

TEST_FOCUS(/datum/unit_test/apartment_load_window_exact_delete_harddel_clears_retention)
