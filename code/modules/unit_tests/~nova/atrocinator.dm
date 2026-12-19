/// The Atrocinator should stop under a lattice, but still lift its wearer through an open shaft.
/datum/unit_test/atrocinator_lattice/Run()
	var/datum/turf_reservation/shaft = SSmapping.request_turf_block_reservation(1, 1, 2, turf_type_override = /turf/open/indestructible)
	TEST_ASSERT_NOTNULL(shaft, "Could not reserve two connected levels.")
	allocated += shaft
	var/turf/lower = shaft.bottom_left_turfs[2]
	var/turf/upper = get_step_multiz(lower, UP)
	TEST_ASSERT_NOTNULL(upper, "The test shaft needs an upper level.")
	// Reserved turfs start in space. Give both levels normal gravity before opening the shaft.
	for(var/turf/tile as anything in shaft.reserved_turfs)
		set_turf_to_area(tile, get_area(run_loc_floor_bottom_left))
	upper = upper.ChangeTurf(/turf/open/openspace)
	var/obj/structure/lattice/support = allocate(__IMPLIED_TYPE__, upper)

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
	TEST_ASSERT(!wearer.can_z_move(DOWN, upper, lower, ZMOVE_FALL_FLAGS), "The lattice no longer supports a normal fall.")

	qdel(support)
	TEST_ASSERT(module.activate(wearer), "Could not reactivate the Atrocinator.")
	TEST_ASSERT_EQUAL(wearer.loc, upper, "The wearer did not rise through the open shaft.")
	module.deactivate(wearer)
	TEST_ASSERT_EQUAL(wearer.loc, lower, "The wearer did not fall back through the open shaft.")
