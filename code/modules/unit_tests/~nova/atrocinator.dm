/// The Atrocinator should stop under a lattice, but still lift its wearer through an open shaft.
/datum/unit_test/atrocinator_lattice/Run()
	var/datum/turf_reservation/shaft = SSmapping.request_turf_block_reservation(
		1, 1, 3,
		reservation_type = /datum/turf_reservation/atrocinator_test,
		turf_type_override = /turf/open/indestructible,
	)
	TEST_ASSERT_NOTNULL(shaft, "Could not reserve three connected levels.")
	allocated += shaft
	var/turf/lower = shaft.bottom_left_turfs[3]
	var/turf/middle = get_step_multiz(lower, UP)
	TEST_ASSERT_NOTNULL(middle, "The test shaft needs a middle level.")
	// Reserved turfs start in space. Give the shaft normal gravity.
	set_turfs_to_area(shaft.reserved_turfs, get_area(run_loc_floor_bottom_left))
	middle = middle.ChangeTurf(/turf/open/openspace)
	var/obj/structure/lattice/support = allocate(__IMPLIED_TYPE__, middle)

	var/mob/living/carbon/human/consistent/wearer = allocate(__IMPLIED_TYPE__, lower)
	var/obj/item/mod/control/pre_equipped/standard/suit = allocate(__IMPLIED_TYPE__)
	var/obj/item/mod/module/atrocinator/module = allocate(__IMPLIED_TYPE__)
	suit.install(module)
	TEST_ASSERT_EQUAL(module.mod, suit, "Could not install the Atrocinator.")
	TEST_ASSERT(wearer.equip_to_slot_if_possible(suit, ITEM_SLOT_BACK), "Could not equip the MODsuit.")
	suit.quick_activation()

	TEST_ASSERT(module.activate(wearer), "Could not activate the Atrocinator.")
	TEST_ASSERT(wearer.has_gravity() <= NEGATIVE_GRAVITY, "The Atrocinator did not reverse gravity.")
	if(wearer.loc != lower)
		TEST_FAIL("The wearer fell up through the lattice.")
	module.deactivate(wearer)
	TEST_ASSERT_EQUAL(wearer.loc, lower, "The wearer was stranded above the lattice after deactivation.")

	// Jump jets use the same path without the fall checks.
	TEST_ASSERT(wearer.can_z_move(UP, z_move_flags = ZMOVE_CHECK_PULLS), "The lattice blocked a jump from below.")
	TEST_ASSERT(!wearer.can_z_move(DOWN, middle, lower, ZMOVE_FALL_FLAGS), "The lattice no longer supports a normal fall.")

	// With the lattice one level higher, the fall must stop on the second check.
	var/turf/upper = get_step_multiz(middle, UP)
	TEST_ASSERT_NOTNULL(upper, "The test shaft needs an upper level.")
	upper = upper.ChangeTurf(/turf/open/openspace)
	support.forceMove(upper)
	TEST_ASSERT(module.activate(wearer), "Could not reactivate the Atrocinator.")
	TEST_ASSERT_EQUAL(wearer.loc, middle, "The wearer should rise one level and stop below the lattice.")
	TEST_ASSERT_EQUAL(wearer.can_z_move(UP, z_move_flags = ZMOVE_FALL_FLAGS|ZMOVE_IGNORE_OBSTACLES), upper, "Ignoring obstacles should allow passage through the lattice.")
	module.deactivate(wearer)
	TEST_ASSERT_EQUAL(wearer.loc, lower, "The wearer did not fall back through the open shaft.")

/// Atmos can run at CHECK_TICK while the next level of a reservation is being found.
/datum/turf_reservation/atrocinator_test/_reserve_area(width, height, zlevel)
	. = ..()
	if(. && length(bottom_left_turfs) == 1)
		var/turf/first_level = bottom_left_turfs[1]
		first_level.immediate_calculate_adjacent_turfs()
