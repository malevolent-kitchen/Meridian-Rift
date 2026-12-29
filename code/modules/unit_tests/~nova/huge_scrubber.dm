/// SSair can run while a mapped scrubber is still waiting for LateInitialize.
/datum/unit_test/huge_scrubber_power/Run()
	SSatoms.map_loader_begin(REF(src))
	var/obj/machinery/portable_atmospherics/scrubber/huge/movable/scrubber = EASY_ALLOCATE()
	SSatoms.map_loader_stop(REF(src))
	RegisterSignal(scrubber, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZE, PROC_REF(early_tick))
	SSatoms.InitializeAtoms(list(scrubber))
	TEST_ASSERT_EQUAL(scrubber.use_power, IDLE_POWER_USE, "The idle scrubber should draw power.")
	TEST_ASSERT(HAS_TRAIT_FROM(scrubber, TRAIT_AREA_SENSITIVE, INNATE_TRAIT), "The scrubber never connected to area power.")

/datum/unit_test/huge_scrubber_power/proc/early_tick(obj/machinery/portable_atmospherics/scrubber/huge/scrubber)
	SIGNAL_HANDLER
	scrubber.process_atmos(0.5)
	TEST_ASSERT(!HAS_TRAIT_FROM(scrubber, TRAIT_AREA_SENSITIVE, INNATE_TRAIT), "The first tick registered area power before late initialization.")
