/obj/effect/turf_empty_guard_test_target
	name = "turf empty guard test target"

/datum/turf_empty_guard/test
	var/prepare_result = TRUE
	var/delete_result_override
	var/finish_result = TRUE
	var/delete_failure_index
	var/prepare_call_count = 0
	var/finish_call_count = 0
	var/list/prepared_targets
	var/list/turf/prepared_turfs = list()
	var/list/turf/deleted_turfs = list()
	var/list/turf/finished_turfs = list()
	var/list/delete_order = list()
	var/list/completed_delete_targets = list()

/datum/turf_empty_guard/test/prepare_turf(turf/target_turf, list/deletion_targets)
	prepare_call_count++
	prepared_turfs += target_turf
	prepared_targets = deletion_targets.Copy()
	return prepare_result

/datum/turf_empty_guard/test/delete_target(turf/target_turf, atom/movable/target)
	deleted_turfs += target_turf
	delete_order += target
	if(!isnull(delete_result_override))
		return delete_result_override
	if(length(delete_order) == delete_failure_index)
		return FALSE
	. = ..()
	if(. == TRUE)
		completed_delete_targets += target

/datum/turf_empty_guard/test/finish_turf(turf/target_turf, list/deletion_targets)
	finish_call_count++
	finished_turfs += target_turf
	return finish_result

/datum/unit_test/turf_empty_guard
	abstract_type = /datum/unit_test/turf_empty_guard
	var/turf/original_turf
	var/original_turf_type
	var/original_baseturfs

/datum/unit_test/turf_empty_guard/proc/prepare_fixture()
	original_turf = run_loc_floor_bottom_left
	original_turf_type = original_turf.type
	original_baseturfs = islist(original_turf.baseturfs) ? original_turf.baseturfs.Copy() : original_turf.baseturfs

/datum/unit_test/turf_empty_guard/Destroy()
	if(original_turf)
		original_turf = original_turf.ChangeTurf(original_turf_type, original_baseturfs)
	return ..()

/datum/unit_test/turf_empty_guard_prepare_failure_is_non_mutating
	parent_type = /datum/unit_test/turf_empty_guard

/datum/unit_test/turf_empty_guard_prepare_failure_is_non_mutating/Run()
	prepare_fixture()
	var/obj/effect/turf_empty_guard_test_target/root = new(original_turf)
	var/obj/effect/turf_empty_guard_test_target/child = new(root)
	var/datum/turf_empty_guard/test/guard = new
	guard.prepare_result = FALSE

	var/result = original_turf.empty(/turf/open/space, clear_guard = guard)

	TEST_ASSERT(!result, "A rejected guarded preparation must report failure.")
	TEST_ASSERT_EQUAL(original_turf.type, original_turf_type, "Preparation failure must not replace the turf.")
	TEST_ASSERT(!QDELETED(root) && !QDELETED(child), "Preparation failure must not delete any target.")
	TEST_ASSERT_EQUAL(guard.prepare_call_count, 1, "The guarded path must prepare exactly once.")
	TEST_ASSERT_EQUAL(length(guard.delete_order), 0, "Preparation failure must stop before target deletion.")
	TEST_ASSERT_EQUAL(guard.finish_call_count, 0, "Preparation failure must stop before final validation.")
	qdel(root)

/datum/unit_test/turf_empty_guard_delete_failure_stops_before_turf_change
	parent_type = /datum/unit_test/turf_empty_guard

/datum/unit_test/turf_empty_guard_delete_failure_stops_before_turf_change/Run()
	prepare_fixture()
	var/obj/effect/turf_empty_guard_test_target/root = new(original_turf)
	var/obj/effect/turf_empty_guard_test_target/child = new(root)
	var/datum/turf_empty_guard/test/guard = new
	guard.delete_failure_index = 2

	var/result = original_turf.empty(/turf/open/space, clear_guard = guard)

	TEST_ASSERT(!result, "A rejected guarded target deletion must report failure.")
	TEST_ASSERT_EQUAL(original_turf.type, original_turf_type, "Target-deletion failure must not replace the turf.")
	TEST_ASSERT_EQUAL(length(guard.prepared_targets), 2, "Preparation must receive the exact deletion graph once.")
	TEST_ASSERT_EQUAL(guard.delete_order[1], child, "The guarded deletion graph must be processed deepest-first.")
	TEST_ASSERT_EQUAL(guard.delete_order[2], root, "A parent must be processed only after its contained child.")
	TEST_ASSERT(QDELETED(child), "A successful earlier guarded deletion must complete before the later failure.")
	TEST_ASSERT(!QDELETED(root), "The target whose guard rejects deletion must remain present.")
	TEST_ASSERT_EQUAL(guard.finish_call_count, 0, "A deletion failure must stop before final validation.")
	qdel(root)

/datum/unit_test/turf_empty_guard_finish_failure_stops_before_turf_change
	parent_type = /datum/unit_test/turf_empty_guard

/datum/unit_test/turf_empty_guard_finish_failure_stops_before_turf_change/Run()
	prepare_fixture()
	var/obj/effect/turf_empty_guard_test_target/root = new(original_turf)
	new /obj/effect/turf_empty_guard_test_target(root)
	var/datum/turf_empty_guard/test/guard = new
	guard.finish_result = FALSE

	var/result = original_turf.empty(/turf/open/space, clear_guard = guard)

	TEST_ASSERT(!result, "A rejected guarded finish must report failure.")
	TEST_ASSERT_EQUAL(original_turf.type, original_turf_type, "Final validation failure must not replace the turf.")
	TEST_ASSERT_EQUAL(length(guard.delete_order), 2, "Final validation must run only after every exact target was deleted.")
	TEST_ASSERT_EQUAL(guard.finish_call_count, 1, "The guarded path must finish exactly once.")

/datum/unit_test/turf_empty_guard_success_changes_only_after_finish
	parent_type = /datum/unit_test/turf_empty_guard

/datum/unit_test/turf_empty_guard_success_changes_only_after_finish/Run()
	prepare_fixture()
	var/obj/effect/turf_empty_guard_test_target/root = new(original_turf)
	var/obj/effect/turf_empty_guard_test_target/child = new(root)
	var/datum/turf_empty_guard/test/guard = new

	var/turf/result = original_turf.empty(/turf/open/space, clear_guard = guard)
	original_turf = result

	TEST_ASSERT(istype(result, /turf/open/space), "A fully accepted guarded clear must return the replacement turf.")
	TEST_ASSERT_EQUAL(guard.prepare_call_count, 1, "A successful guarded clear must prepare exactly once.")
	TEST_ASSERT_EQUAL(guard.finish_call_count, 1, "A successful guarded clear must finish exactly once.")
	TEST_ASSERT_EQUAL(guard.delete_order[1], child, "Successful guarded deletion must remain deepest-first.")
	TEST_ASSERT_EQUAL(guard.delete_order[2], root, "Successful guarded deletion must process the root last.")
	TEST_ASSERT(QDELETED(root) && QDELETED(child), "Successful guarded deletion must delete the complete graph.")

/datum/unit_test/turf_empty_unguarded_path_preserves_legacy_behavior
	parent_type = /datum/unit_test/turf_empty_guard

/datum/unit_test/turf_empty_unguarded_path_preserves_legacy_behavior/Run()
	prepare_fixture()
	var/obj/effect/turf_empty_guard_test_target/root = new(original_turf)
	var/obj/effect/turf_empty_guard_test_target/child = new(root)
	var/original_x = original_turf.x
	var/original_y = original_turf.y
	var/original_z = original_turf.z
	var/result = original_turf.empty(/turf/open/space)
	var/turf/replacement = locate(original_x, original_y, original_z)
	original_turf = replacement

	TEST_ASSERT_NULL(result, "The legacy unguarded empty() path must preserve its historical null return value.")
	TEST_ASSERT(istype(replacement, /turf/open/space), "The legacy unguarded empty() path must still replace the turf.")
	TEST_ASSERT(QDELETED(root) && QDELETED(child), "The legacy unguarded empty() path must still delete the complete contents graph.")

/datum/unit_test/turf_empty_guard_requires_exact_true
	parent_type = /datum/unit_test/turf_empty_guard

/datum/unit_test/turf_empty_guard_requires_exact_true/Run()
	prepare_fixture()
	var/obj/effect/turf_empty_guard_test_target/root = new(original_turf)
	var/obj/effect/turf_empty_guard_test_target/child = new(root)
	var/datum/turf_empty_guard/test/guard = new
	guard.prepare_result = 2

	var/result = original_turf.empty(/turf/open/space, clear_guard = guard)
	var/root_survived = !QDELETED(root)
	var/child_survived = !QDELETED(child)
	var/prepare_calls = guard.prepare_call_count
	var/delete_calls = length(guard.delete_order)
	var/finish_calls = guard.finish_call_count
	qdel(child)
	qdel(root)
	qdel(guard)

	TEST_ASSERT(!result, "A guarded clear must reject every preparation result other than exact TRUE.")
	TEST_ASSERT_EQUAL(original_turf.type, original_turf_type, "A non-TRUE preparation result must not replace the turf.")
	TEST_ASSERT(root_survived && child_survived, "A non-TRUE preparation result must not delete any target.")
	TEST_ASSERT_EQUAL(prepare_calls, 1, "The guarded path must evaluate a non-TRUE preparation result exactly once.")
	TEST_ASSERT_EQUAL(delete_calls, 0, "A non-TRUE preparation result must stop before target deletion.")
	TEST_ASSERT_EQUAL(finish_calls, 0, "A non-TRUE preparation result must stop before final validation.")

/datum/unit_test/turf_empty_guard_delete_requires_exact_true
	parent_type = /datum/unit_test/turf_empty_guard

/datum/unit_test/turf_empty_guard_delete_requires_exact_true/Run()
	prepare_fixture()
	var/obj/effect/turf_empty_guard_test_target/root = new(original_turf)
	var/obj/effect/turf_empty_guard_test_target/child = new(root)
	var/datum/turf_empty_guard/test/guard = new
	guard.delete_result_override = 2

	var/result = original_turf.empty(/turf/open/space, clear_guard = guard)
	var/root_survived = !QDELETED(root)
	var/child_survived = !QDELETED(child)
	var/delete_calls = length(guard.delete_order)
	var/finish_calls = guard.finish_call_count
	qdel(child)
	qdel(root)
	qdel(guard)

	TEST_ASSERT(!result, "A guarded clear must reject every target-deletion result other than exact TRUE.")
	TEST_ASSERT_EQUAL(original_turf.type, original_turf_type, "A non-TRUE target-deletion result must not replace the turf.")
	TEST_ASSERT(root_survived && child_survived, "The test guard's non-TRUE deletion result must leave the exact graph intact.")
	TEST_ASSERT_EQUAL(delete_calls, 1, "A non-TRUE target-deletion result must stop at the first deepest target.")
	TEST_ASSERT_EQUAL(finish_calls, 0, "A non-TRUE target-deletion result must stop before final validation.")

/datum/unit_test/turf_empty_guard_finish_requires_exact_true
	parent_type = /datum/unit_test/turf_empty_guard

/datum/unit_test/turf_empty_guard_finish_requires_exact_true/Run()
	prepare_fixture()
	var/obj/effect/turf_empty_guard_test_target/root = new(original_turf)
	var/obj/effect/turf_empty_guard_test_target/child = new(root)
	var/datum/turf_empty_guard/test/guard = new
	guard.finish_result = 2

	var/result = original_turf.empty(/turf/open/space, clear_guard = guard)
	var/list/completed_delete_targets = guard.completed_delete_targets.Copy()
	var/delete_calls = length(guard.delete_order)
	var/finish_calls = guard.finish_call_count
	if(!QDELETED(child))
		qdel(child)
	if(!QDELETED(root))
		qdel(root)
	qdel(guard)

	TEST_ASSERT(!result, "A guarded clear must reject every final-validation result other than exact TRUE.")
	TEST_ASSERT_EQUAL(original_turf.type, original_turf_type, "A non-TRUE final-validation result must stop before turf replacement.")
	TEST_ASSERT_EQUAL(length(completed_delete_targets), 2, "Final validation must still run only after the exact deletion graph completed with no missing, duplicate, or extra target.")
	TEST_ASSERT_EQUAL(completed_delete_targets[1], child, "Final validation must run only after the deepest exact target completed deletion first.")
	TEST_ASSERT_EQUAL(completed_delete_targets[2], root, "Final validation must run only after the exact root completed deletion last.")
	TEST_ASSERT_EQUAL(delete_calls, 2, "A non-TRUE final-validation result must observe the complete deepest-first deletion graph.")
	TEST_ASSERT_EQUAL(finish_calls, 1, "The guarded path must evaluate a non-TRUE final-validation result exactly once.")

TEST_FOCUS(/datum/unit_test/turf_empty_unguarded_path_preserves_legacy_behavior)
TEST_FOCUS(/datum/unit_test/turf_empty_guard_requires_exact_true)
TEST_FOCUS(/datum/unit_test/turf_empty_guard_delete_requires_exact_true)
TEST_FOCUS(/datum/unit_test/turf_empty_guard_finish_requires_exact_true)
