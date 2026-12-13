/// A speed change during pursuit must respect the same one-tick minimum as loop setup.
/datum/unit_test/ai_movement_delay/Run()
	var/mob/living/basic/goat/goat = allocate(__IMPLIED_TYPE__)
	var/datum/ai_controller/controller = goat.ai_controller
	controller.ai_movement.start_moving_towards(controller, run_loc_floor_top_right, 1)
	var/datum/move_loop/loop = GLOB.move_manager.processing_on(goat, SSai_movement)
	TEST_ASSERT_NOTNULL(loop, "The goat did not start pursuing its target.")

	// Cancel the other speed modifiers through the normal mob-to-controller update.
	goat.set_varspeed(goat.speed - goat.cached_multiplicative_slowdown)
	TEST_ASSERT_EQUAL(goat.cached_multiplicative_slowdown, 0, "The test requires a zero slowdown.")
	loop.process()
	TEST_ASSERT_NOTEQUAL(goat.loc, run_loc_floor_bottom_left, "The goat must complete a step to exercise glide sizing.")
	TEST_ASSERT_EQUAL(loop.delay, world.tick_lag, "The AI set a delay shorter than one tick.")

	goat.set_varspeed(initial(goat.speed))
	loop.process()
	TEST_ASSERT_EQUAL(loop.delay, controller.movement_delay, "The loop did not pick up the restored movement delay.")
	controller.ai_movement.stop_moving_towards(controller)
