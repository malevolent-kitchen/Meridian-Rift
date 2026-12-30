/// A later wisp can lose its target between queued shots.
/datum/unit_test/dagger_wisp_target/Run()
	var/mob/living/carbon/human/consistent/miner = allocate(__IMPLIED_TYPE__)
	var/obj/item/cain_and_abel/daggers = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(miner.put_in_active_hand(daggers), "Could not hold the daggers.")
	daggers.set_combo(1, miner)
	var/obj/item/target = allocate(/obj/item/crowbar, run_loc_floor_top_right)
	qdel(target)
	daggers.fire_wisp(miner, target)
	TEST_ASSERT_EQUAL(daggers.combo_count, 1, "A shot at a deleted target consumed a wisp.")
	daggers.fire_wisp(miner, run_loc_floor_top_right)
	TEST_ASSERT_EQUAL(daggers.combo_count, 0, "A valid shot did not consume the saved wisp.")

	daggers.set_combo(daggers.max_combo, miner)
	var/list/previous = daggers.current_wisps
	daggers.set_combo(0, miner)
	daggers.set_combo(1, miner)
	daggers.fire_wisp(miner, run_loc_floor_top_right, previous)
	TEST_ASSERT_EQUAL(daggers.combo_count, 1, "A stale shot spent a new charge.")
	TEST_ASSERT_EQUAL(length(daggers.current_wisps), 1, "A new combo inherited fading wisps.")

/// A cancelled leap must release the wind-up even if no throw takes place.
/datum/unit_test/mook_leap_cancel
	var/denied = FALSE

/datum/unit_test/mook_leap_cancel/Run()
	var/mob/living/basic/mining/mook/worker/worker = allocate(__IMPLIED_TYPE__)
	var/datum/action/cooldown/mob_cooldown/mook_ability/mook_leap/leap = locate() in worker.actions
	TEST_ASSERT_NOTNULL(leap, "Worker missing its leap.")
	var/mob/living/carbon/human/consistent/target = allocate(__IMPLIED_TYPE__, run_loc_floor_top_right)
	TEST_ASSERT(leap.Activate(target), "Leap did not begin.")
	TEST_ASSERT_EQUAL(worker.attack_state, MOOK_ATTACK_WARMUP, "The test needs a ranged leap.")
	qdel(target)
	leap.launch_towards_target(target)
	TEST_ASSERT_EQUAL(worker.attack_state, MOOK_ATTACK_NEUTRAL, "The worker remained stuck winding up.")
	leap.ResetCooldown()
	TEST_ASSERT(leap.IsAvailable(), "The worker cannot leap again.")
	var/obj/item/new_target = allocate(/obj/item/crowbar, get_step(get_step(get_step(run_loc_floor_bottom_left, NORTH), NORTH), EAST))
	RegisterSignal(worker, COMSIG_MOVABLE_PRE_THROW, PROC_REF(deny_throw))
	TEST_ASSERT(leap.Activate(new_target), "The second leap did not start.")
	leap.launch_towards_target(new_target)
	TEST_ASSERT(denied, "Did not reach the throw.")
	TEST_ASSERT_EQUAL(worker.attack_state, MOOK_ATTACK_NEUTRAL, "The worker remained active after a refused throw.")
	qdel(worker)

/datum/unit_test/mook_leap_cancel/proc/deny_throw()
	SIGNAL_HANDLER
	denied = TRUE
	return COMPONENT_CANCEL_THROW
