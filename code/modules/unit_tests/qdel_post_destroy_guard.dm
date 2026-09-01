/datum/qdel_post_destroy_guard_test_target
	var/destroy_call_count = 0
	var/destroy_completed = FALSE
	var/destroy_hint = QDEL_HINT_IWILLGC

/datum/qdel_post_destroy_guard_test_target/New(destroy_hint = QDEL_HINT_IWILLGC)
	src.destroy_hint = destroy_hint
	return ..()

/datum/qdel_post_destroy_guard_test_target/Destroy(force)
	destroy_call_count++
	. = ..()
	destroy_completed = TRUE
	return destroy_hint

/obj/effect/qdel_recursive_pre_guard_test
	name = "recursive qdel pre-guard test fixture"
	var/datum/callback/recursive_pre_destroy_guard

/obj/effect/qdel_recursive_pre_guard_test/Destroy(force)
	qdel(src, force, pre_destroy_guard = recursive_pre_destroy_guard)
	return ..()

/obj/effect/qdel_pre_destroy_token_test
	name = "qdel pre-Destroy token test fixture"

/datum/unit_test/qdel_post_destroy_guard
	abstract_type = /datum/unit_test/qdel_post_destroy_guard
	var/callback_call_count = 0
	var/datum/callback_target
	var/callback_force
	var/callback_hint
	var/callback_destroy_crossed_world_time
	var/callback_result
	var/pre_destroy_callback_call_count = 0
	var/datum/pre_destroy_callback_target
	var/pre_destroy_callback_force
	var/pre_destroy_callback_result
	var/atom/movable/pre_destroy_observer_target
	var/pre_destroy_signal_call_count = 0
	var/pre_destroy_signal_force
	var/pre_destroy_signal_token
	var/atom/movable/recursive_target
	var/recursive_pre_qdel_count = 0

/datum/unit_test/qdel_post_destroy_guard/proc/observe_post_destroy(
	datum/target,
	force,
	hint,
	destroy_crossed_world_time,
)
	callback_call_count++
	callback_target = target
	callback_force = force
	callback_hint = hint
	callback_destroy_crossed_world_time = destroy_crossed_world_time
	return callback_result

/datum/unit_test/qdel_post_destroy_guard/proc/authorize_pre_destroy(
	datum/target,
	force,
)
	pre_destroy_callback_call_count++
	pre_destroy_callback_target = target
	pre_destroy_callback_force = force
	return pre_destroy_callback_result

/datum/unit_test/qdel_post_destroy_guard/proc/observe_pre_destroy_token(
	datum/source,
	atom/movable/target,
	force,
	pre_destroy_token,
)
	SIGNAL_HANDLER
	if(target != pre_destroy_observer_target)
		return
	pre_destroy_signal_call_count++
	pre_destroy_signal_force = force
	pre_destroy_signal_token = pre_destroy_token

/datum/unit_test/qdel_post_destroy_guard/proc/block_recursive_qdel(
	datum/source,
	atom/movable/target,
	force,
)
	SIGNAL_HANDLER
	if(target != recursive_target)
		return
	recursive_pre_qdel_count++
	if(QDESTROYING(target))
		return COMPONENT_GLOB_BLOCK_MOVABLE_QDEL

/datum/unit_test/qdel_post_destroy_guard_observes_exact_destroy_result
	parent_type = /datum/unit_test/qdel_post_destroy_guard

/datum/unit_test/qdel_post_destroy_guard_observes_exact_destroy_result/Run()
	var/datum/qdel_post_destroy_guard_test_target/target = new(QDEL_HINT_IWILLGC)
	var/datum/callback/guard = CALLBACK(src, TYPE_PROC_REF(/datum/unit_test/qdel_post_destroy_guard, observe_post_destroy))

	qdel(target, force = TRUE, post_destroy_guard = guard)

	TEST_ASSERT_EQUAL(callback_call_count, 1, "The post-Destroy guard must run exactly once for one qdel call.")
	TEST_ASSERT_EQUAL(callback_target, target, "The guard must receive the exact datum whose complete Destroy chain just returned.")
	TEST_ASSERT(callback_force, "The guard must receive the outer qdel force flag unchanged.")
	TEST_ASSERT_EQUAL(callback_hint, QDEL_HINT_IWILLGC, "The guard must receive the clean, unmodified Destroy hint.")
	TEST_ASSERT(!callback_destroy_crossed_world_time, "A nonsleeping Destroy must report that it did not cross world.time.")
	TEST_ASSERT(target.destroy_completed, "The complete Destroy chain must return before the guard is invoked.")
	TEST_ASSERT(QDELETED(target), "A noncancelling guard must preserve the selected qdel hint behavior.")

TEST_FOCUS(/datum/unit_test/qdel_post_destroy_guard_observes_exact_destroy_result)

/datum/unit_test/qdel_post_destroy_guard_cancel_beats_forced_harddel_now
	parent_type = /datum/unit_test/qdel_post_destroy_guard

/datum/unit_test/qdel_post_destroy_guard_cancel_beats_forced_harddel_now/Run()
	var/datum/qdel_post_destroy_guard_test_target/target = new(QDEL_HINT_HARDDEL_NOW)
	var/datum/callback/guard = CALLBACK(src, TYPE_PROC_REF(/datum/unit_test/qdel_post_destroy_guard, observe_post_destroy))
	callback_result = QDEL_POST_DESTROY_CANCEL

	qdel(target, force = TRUE, post_destroy_guard = guard)

	TEST_ASSERT_EQUAL(callback_call_count, 1, "A cancelling guard must still be invoked exactly once.")
	TEST_ASSERT_EQUAL(callback_hint, QDEL_HINT_HARDDEL_NOW, "Cancellation must inspect the exact HARDDEL_NOW result before qdel handles it.")
	TEST_ASSERT(!QDELETED(target), "Explicit post-Destroy cancellation must beat force and HARDDEL_NOW.")
	TEST_ASSERT_NULL(target.gc_destroyed, "Cancellation must reset gc_destroyed so the retained target can enter recovery.")
	TEST_ASSERT_EQUAL(target.destroy_call_count, 1, "Cancellation must not repeat the target's Destroy chain.")

	// The cancelled datum is recovery-only in production. This deliberately simple fixture can be finalized once
	// the assertions no longer need it, without teaching the qdel seam a second lifecycle.
	target.destroy_hint = QDEL_HINT_IWILLGC
	qdel(target, force = TRUE)

TEST_FOCUS(/datum/unit_test/qdel_post_destroy_guard_cancel_beats_forced_harddel_now)

/datum/unit_test/qdel_without_post_destroy_guard_preserves_legacy_hint
	parent_type = /datum/unit_test/qdel_post_destroy_guard

/datum/unit_test/qdel_without_post_destroy_guard_preserves_legacy_hint/Run()
	var/datum/qdel_post_destroy_guard_test_target/target = new(QDEL_HINT_IWILLGC)

	qdel(target, force = TRUE)

	TEST_ASSERT(QDELETED(target), "Omitting the optional guard must preserve ordinary qdel hint handling.")
	TEST_ASSERT_EQUAL(target.destroy_call_count, 1, "An unguarded qdel must retain the legacy single-Destroy behavior.")
	TEST_ASSERT_EQUAL(callback_call_count, 0, "Omitting the guard must not synthesize a callback invocation.")

TEST_FOCUS(/datum/unit_test/qdel_without_post_destroy_guard_preserves_legacy_hint)

/datum/unit_test/qdel_pre_destroy_guard_forwards_exact_token
	parent_type = /datum/unit_test/qdel_post_destroy_guard

/datum/unit_test/qdel_pre_destroy_guard_forwards_exact_token/Run()
	var/obj/effect/qdel_pre_destroy_token_test/target = new(run_loc_floor_bottom_left)
	pre_destroy_observer_target = target
	pre_destroy_callback_result = src
	var/datum/callback/pre_destroy_guard = CALLBACK(src, TYPE_PROC_REF(/datum/unit_test/qdel_post_destroy_guard, authorize_pre_destroy))
	RegisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL, TYPE_PROC_REF(/datum/unit_test/qdel_post_destroy_guard, observe_pre_destroy_token))

	qdel(target, force = TRUE, pre_destroy_guard = pre_destroy_guard)

	UnregisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL)
	TEST_ASSERT_EQUAL(pre_destroy_callback_call_count, 1, "The optional pre-Destroy callback must run exactly once before one ordinary qdel entry.")
	TEST_ASSERT_EQUAL(pre_destroy_callback_target, target, "The pre-Destroy callback must receive the exact target.")
	TEST_ASSERT(pre_destroy_callback_force, "The pre-Destroy callback must receive the outer force flag unchanged.")
	TEST_ASSERT_EQUAL(pre_destroy_signal_call_count, 1, "The global PRE-qdel signal must observe the ordinary outer entry exactly once.")
	TEST_ASSERT(pre_destroy_signal_force, "The global PRE-qdel signal must receive the outer force flag unchanged.")
	TEST_ASSERT_EQUAL(pre_destroy_signal_token, src, "qdel must forward the callback's exact opaque return token to global PRE listeners.")
	TEST_ASSERT(QDELETED(target), "An observing pre-Destroy callback must not change ordinary qdel behavior.")

TEST_FOCUS(/datum/unit_test/qdel_pre_destroy_guard_forwards_exact_token)

/datum/unit_test/qdel_recursive_target_can_be_blocked_before_crash
	parent_type = /datum/unit_test/qdel_post_destroy_guard

/datum/unit_test/qdel_recursive_target_can_be_blocked_before_crash/Run()
	recursive_target = new /obj/effect/qdel_recursive_pre_guard_test(run_loc_floor_bottom_left)
	pre_destroy_callback_result = src
	var/datum/callback/pre_destroy_guard = CALLBACK(src, TYPE_PROC_REF(/datum/unit_test/qdel_post_destroy_guard, authorize_pre_destroy))
	var/obj/effect/qdel_recursive_pre_guard_test/recursive_fixture = recursive_target
	recursive_fixture.recursive_pre_destroy_guard = pre_destroy_guard
	RegisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL, TYPE_PROC_REF(/datum/unit_test/qdel_post_destroy_guard, block_recursive_qdel))

	qdel(recursive_target, pre_destroy_guard = pre_destroy_guard)

	UnregisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL)
	TEST_ASSERT_EQUAL(pre_destroy_callback_call_count, 1, "A recursive currently-destroying qdel must not mint a second pre-Destroy token.")
	TEST_ASSERT_EQUAL(recursive_pre_qdel_count, 2, "The global pre-delete guard must see both the outer qdel and the recursive currently-destroying attempt.")
	TEST_ASSERT(QDELETED(recursive_target), "Blocking only the recursive attempt must allow the authorized outer qdel to finish.")
	recursive_target = null

TEST_FOCUS(/datum/unit_test/qdel_recursive_target_can_be_blocked_before_crash)
