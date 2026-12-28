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
// @mod ADDITION START - Mining MODsuit burst

/// A target lost after the first shot should not cause the two delayed shots to launch.
/datum/unit_test/mod_micromissiles
	/// Count launches before aiming can delete a missile.
	var/missiles_created = 0

/datum/unit_test/mod_micromissiles/Run()
	var/obj/item/mod/control/pre_equipped/mining/suit = allocate(__IMPLIED_TYPE__)
	var/mob/living/carbon/human/consistent/wearer = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(wearer.equip_to_slot_if_possible(suit, ITEM_SLOT_BACK), "Could not equip the mining MODsuit.")
	suit.quick_activation()
	var/obj/item/mod/module/sphere_transform/module = locate() in suit.modules
	TEST_ASSERT(module?.activate(wearer), "Could not activate sphere mode.")

	var/mob/living/basic/mining/legion_brood/target = allocate(__IMPLIED_TYPE__, run_loc_floor_top_right)
	RegisterSignal(wearer.loc, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON, PROC_REF(on_missile_created))
	// The launcher requires low pressure only when starting the burst.
	var/datum/gas_mixture/air = run_loc_floor_bottom_left.return_air()
	var/datum/gas_mixture/removed_air = air.remove_ratio(1)
	var/started = module.on_select_use(target)
	air.merge(removed_air)
	TEST_ASSERT(started, "Could not start the micromissile burst.")
	TEST_ASSERT_EQUAL(missiles_created, 1, "The first missile did not launch.")
	qdel(target)

	var/deadline = world.time + 5 SECONDS
	UNTIL(!length(module._active_timers) || world.time >= deadline)
	TEST_ASSERT(!length(module._active_timers), "The burst timers did not finish.")
	TEST_ASSERT_EQUAL(missiles_created, 1, "The launcher created more missiles for a deleted target.")

/datum/unit_test/mod_micromissiles/proc/on_missile_created(atom/source, atom/created)
	SIGNAL_HANDLER
	if(istype(created, /obj/projectile/bullet/mining_missile))
		missiles_created++
// @mod ADDITION END
