/// SSair can run while a mapped scrubber is still waiting for LateInitialize.
/datum/unit_test/huge_scrubber_power/Run()
	var/area/room = get_area(run_loc_floor_bottom_left)
	var/initial_usage = room.energy_usage[AREA_USAGE_STATIC_EQUIP]
	SSatoms.map_loader_begin(REF(src))
	var/obj/machinery/portable_atmospherics/scrubber/huge/movable/scrubber = EASY_ALLOCATE()
	scrubber.on = TRUE
	SSatoms.map_loader_stop(REF(src))
	RegisterSignal(scrubber, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZE, PROC_REF(early_tick))
	SSatoms.InitializeAtoms(list(scrubber))
	TEST_ASSERT_EQUAL(scrubber.use_power, IDLE_POWER_USE, "Late initialization should set up idle power.")
	TEST_ASSERT(HAS_TRAIT_FROM(scrubber, TRAIT_AREA_SENSITIVE, INNATE_TRAIT), "The scrubber never connected to area power.")
	scrubber.process_atmos(0.5)
	TEST_ASSERT_EQUAL(scrubber.use_power, ACTIVE_POWER_USE, "The scrubber failed to start after power setup.")
	TEST_ASSERT_EQUAL(room.energy_usage[AREA_USAGE_STATIC_EQUIP] - initial_usage, power_to_energy(scrubber.active_power_usage), "Incorrect active power draw.")
	scrubber.moveToNullspace()
	TEST_ASSERT_EQUAL(room.energy_usage[AREA_USAGE_STATIC_EQUIP] - initial_usage, 0, "The old area is still supplying the scrubber.")

/datum/unit_test/huge_scrubber_power/proc/early_tick(obj/machinery/portable_atmospherics/scrubber/huge/scrubber)
	SIGNAL_HANDLER
	TEST_ASSERT(scrubber.process_atmos(0.5) != PROCESS_KILL, "The scrubber stopped before power setup.")
	TEST_ASSERT_EQUAL(scrubber.use_power, NO_POWER_USE, "The scrubber drew power before late initialization.")
	TEST_ASSERT(!HAS_TRAIT_FROM(scrubber, TRAIT_AREA_SENSITIVE, INNATE_TRAIT), "The first tick registered area power before late initialization.")
