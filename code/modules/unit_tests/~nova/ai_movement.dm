/// A speed change during pursuit must respect the same one-tick minimum as loop setup.
/datum/unit_test/ai_movement_delay/Run()
	var/mob/living/basic/goat/pawn = allocate(__IMPLIED_TYPE__)
	var/datum/ai_controller/controller = pawn.ai_controller
	controller.ai_movement.start_moving_towards(controller, run_loc_floor_top_right, 1)
	var/datum/move_loop/loop = GLOB.move_manager.processing_on(pawn, SSai_movement)
	TEST_ASSERT_NOTNULL(loop, "The goat did not start pursuing its target.")

	// Cancel the other speed modifiers through the normal mob-to-controller update.
	pawn.set_varspeed(pawn.speed - pawn.cached_multiplicative_slowdown)
	TEST_ASSERT_EQUAL(pawn.cached_multiplicative_slowdown, 0, "The test requires a zero slowdown.")
	loop.process()
	TEST_ASSERT_NOTEQUAL(pawn.loc, run_loc_floor_bottom_left, "The goat must complete a step to exercise glide sizing.")
	TEST_ASSERT_EQUAL(loop.delay, world.tick_lag, "The AI set a delay shorter than one tick.")

	pawn.set_varspeed(initial(pawn.speed))
	loop.process()
	TEST_ASSERT_EQUAL(loop.delay, controller.movement_delay, "The loop did not pick up the restored movement delay.")
	controller.ai_movement.stop_moving_towards(controller)
