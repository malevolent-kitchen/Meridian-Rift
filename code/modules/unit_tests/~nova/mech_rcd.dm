/datum/unit_test/mech_rcd_design_change
	normal_floor_required = TRUE

/datum/unit_test/mech_rcd_design_change/Run()
	var/obj/vehicle/sealed/mecha/ripley/mech = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/slow/pilot = EASY_ALLOCATE()
	var/obj/item/mecha_parts/mecha_equipment/rcd/module = EASY_ALLOCATE()
	module.attach(mech)
	mech.mob_enter(pilot)
	mech.setDir(NORTH)

	var/turf/target = get_step(mech, NORTH)
	var/obj/item/construction/rcd/exosuit/rcd = module.internal_rcd
	rcd.handle_ui_act("design", list("category" = "Structures", "index" = 2))
	ASYNC
		module.action(pilot, target)
	TEST_ASSERT(DOING_INTERACTION(pilot, target), "Window construction did not start.")

	rcd.handle_ui_act("design", list("category" = "Structures", "index" = 1))
	var/deadline = world.time + 3 SECONDS
	UNTIL(!DOING_INTERACTION(pilot, target) || world.time >= deadline)
	TEST_ASSERT(!(locate(/obj/structure/window) in target), "Changing designs did not cancel the window.")

	module.action(pilot, target)
	TEST_ASSERT_EQUAL(target.type, /turf/closed/wall, "The next click should build the selected wall.")
	target.ScrapeAway()
