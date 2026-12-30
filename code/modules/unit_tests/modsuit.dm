/// Checks all pre-equipped MODsuit paths to see if they have something set wrong.
/datum/unit_test/modsuit_checks

/datum/unit_test/modsuit_checks/Run()
	var/list/paths = typesof(/obj/item/mod/control/pre_equipped)

	for(var/modpath in paths)
		var/obj/item/mod/control/pre_equipped/mod = new modpath()
		TEST_ASSERT(mod.theme, "[modpath] spawned without a theme.")
		var/list/modules = list()
		var/complexity_max = mod.complexity_max
		var/complexity = 0
		for(var/obj/item/mod/module/module as anything in mod.applied_modules + mod.theme.inbuilt_modules)
			module = new module()
			complexity += module.complexity
			TEST_ASSERT(complexity <= complexity_max, "[modpath] starting modules reach above max complexity.")
			TEST_ASSERT(module.has_required_parts(mod.mod_parts), "[modpath] initial module [module.type] is not supported by its parts.")
			for(var/obj/item/mod/module/module_to_check as anything in modules)
				TEST_ASSERT(!is_type_in_list(module, module_to_check.incompatible_modules), "[modpath] initial module [module.type] is incompatible with initial module [module_to_check.type]")
				TEST_ASSERT(!is_type_in_list(module_to_check, module.incompatible_modules), "[modpath] initial module [module.type] is incompatible with initial module [module_to_check.type]")
			modules += module

// @mod ADDITION START - MOD helmet overslot
/// An attached hood folds into its suit as soon as it is unequipped.
/datum/unit_test/modsuit_attached_hood/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(__IMPLIED_TYPE__)
	var/obj/item/mod/control/pre_equipped/mining/mod = allocate(__IMPLIED_TYPE__)
	var/obj/item/clothing/suit/hooded/explorer/suit = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(wearer.equip_to_slot_if_possible(mod, ITEM_SLOT_BACK), "Could not equip the mining MODsuit.")
	TEST_ASSERT(wearer.equip_to_slot_if_possible(suit, ITEM_SLOT_OCLOTHING), "Could not equip the explorer suit.")
	var/datum/component/toggle_attached_clothing/hood = suit.GetComponent(/datum/component/toggle_attached_clothing)
	var/datum/mod_part/helmet = mod.get_part_datum_from_slot(ITEM_SLOT_HEAD)
	for(var/with_storage in list(FALSE, TRUE))
		if(with_storage)
			TEST_ASSERT(wearer.equip_to_slot_if_possible(allocate(/obj/item/flashlight), ITEM_SLOT_SUITSTORE), "Could not fill suit storage.")
		hood.toggle_deployable()
		TEST_ASSERT_EQUAL(wearer.head, suit.hood, "Could not raise the explorer hood.")
		TEST_ASSERT(mod.deploy(wearer, helmet.part_item), "Could not deploy the MOD helmet.")
		TEST_ASSERT_EQUAL(suit.hood.loc, suit, "The hood should have folded into the explorer suit.")
		TEST_ASSERT_NULL(helmet.overslotting, "The helmet still tracks a folded hood.")
		TEST_ASSERT(mod.retract(wearer, helmet.part_item), "Could not retract the MOD helmet.")
		TEST_ASSERT_NULL(wearer.head, "The MOD helmet equipped a hood that had folded away.")

	var/obj/item/clothing/head/helmet/hat = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(wearer.equip_to_slot_if_possible(hat, ITEM_SLOT_HEAD), "Could not equip a separate hat.")
	TEST_ASSERT(mod.deploy(wearer, helmet.part_item), "Could not deploy the helmet over the hat.")
	TEST_ASSERT_EQUAL(helmet.overslotting, hat, "The helmet did not store the hat.")
	TEST_ASSERT(mod.retract(wearer, helmet.part_item), "Could not retract the helmet over the hat.")
	TEST_ASSERT_EQUAL(wearer.head, hat, "The helmet did not restore the hat.")

// @mod ADDITION END
/datum/unit_test/mod_storage

/datum/unit_test/mod_storage/Run()
	var/mob/living/carbon/human/consistent/dummy = allocate(__IMPLIED_TYPE__)
	dummy.equipOutfit(/datum/outfit/admin)
	TEST_ASSERT(istype(dummy.back, /obj/item/mod/control/pre_equipped), "Admin outfit did not equip a MODsuit.")
	// mod storage is owned by the modsuit but the actual items are stored in the module itseslf
	var/obj/item/mod/module/storage/storage = locate() in dummy.back
	TEST_ASSERT_NOTNULL(storage, "Admin outfit MODsuit did not have a storage module.")
	TEST_ASSERT(length(storage.contents) > 0, "Admin outfit's storage module was empty.")
// @mod ADDITION START - Atrocinator lattice and multi-level reservation regression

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

	TEST_ASSERT(!wearer.can_z_move(UP, z_move_flags = ZMOVE_CHECK_PULLS), "The wearer could jump through the lattice.")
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

	// A ladder only blocks downward exit. Reverse gravity still has to respect it.
	allocate(/obj/structure/ladder, middle)
	TEST_ASSERT_EQUAL(wearer.can_z_move(UP, z_move_flags = ZMOVE_CHECK_PULLS), middle, "The ladder blocked a jump from below.")
	TEST_ASSERT(!wearer.can_z_move(UP, z_move_flags = ZMOVE_FALL_FLAGS), "The wearer could fall up through the ladder.")

/// Atmos can run at CHECK_TICK while the next level of a reservation is being found.
/datum/turf_reservation/atrocinator_test/_reserve_area(width, height, zlevel)
	. = ..()
	if(. && length(bottom_left_turfs) == 1)
		var/turf/first_level = bottom_left_turfs[1]
		first_level.immediate_calculate_adjacent_turfs()
// @mod ADDITION END
