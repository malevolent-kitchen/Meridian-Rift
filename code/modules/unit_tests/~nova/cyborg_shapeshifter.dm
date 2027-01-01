/// Held projectors restore the cyborg through its model, so it has to put them away before the model is deleted.
/datum/unit_test/cyborg_shapeshifter_teardown/Run()
	var/mob/living/silicon/robot/robot = EASY_ALLOCATE()
	var/obj/item/borg_shapeshifter/projector = new(robot.model)
	var/obj/item/borg_chameleon/saboteur_projector = new(robot.model)
	for(var/obj/item/module as anything in list(projector, saboteur_projector))
		robot.model.add_module(module)
		TEST_ASSERT(robot.activate_module(module), "Failed to equip [module.type].")
	projector.disguise_model_name = /obj/item/robot_model/engineering::name
	projector.disguise = /obj/item/robot_model/engineering::cyborg_base_icon
	projector.activate(robot)
	saboteur_projector.activate(robot)
	qdel(robot)
	TEST_ASSERT(QDELETED(projector) && QDELETED(saboteur_projector), "A projector survived the cyborg.")

/// A stowed projector is deleted along with the model it disguised, and the new model keeps its own look.
/datum/unit_test/cyborg_shapeshifter_model_swap/Run()
	var/mob/living/silicon/robot/robot = EASY_ALLOCATE()
	robot.bubble_icon = /mob/living/silicon/robot/model/syndicate::bubble_icon
	var/obj/item/borg_shapeshifter/projector = new(robot.model)
	robot.model.add_module(projector)
	projector.disguise_model_name = /obj/item/robot_model/engineering::name
	projector.disguise = /obj/item/robot_model/engineering::cyborg_base_icon
	projector.activate(robot)
	robot.model.transform_to(/obj/item/robot_model/medical, TRUE, FALSE)
	TEST_ASSERT_EQUAL(robot.model.name, /obj/item/robot_model/medical::name, "The old model's name ended up on the new one.")
	TEST_ASSERT_EQUAL(robot.bubble_icon, /mob/living/silicon/robot/model/syndicate::bubble_icon, "The cyborg kept the disguise's speech bubble.")

/// Turning on a second projector turns off the first, or it would save the first disguise as the cyborg's own look.
/datum/unit_test/cyborg_shapeshifter_two_projectors/Run()
	var/mob/living/silicon/robot/robot = EASY_ALLOCATE()
	var/obj/item/borg_shapeshifter/projector
	for(var/disguise_name in list("First disguise", "Second disguise"))
		projector = new(robot.model)
		robot.model.add_module(projector)
		projector.disguise_model_name = disguise_name
		projector.disguise = /obj/item/robot_model/engineering::cyborg_base_icon
		projector.activate(robot)
	TEST_ASSERT_EQUAL(robot.model.name, "Second disguise", "The second projector never applied its disguise.")
	TEST_ASSERT_NOTEQUAL(projector.process(), PROCESS_KILL, "The projector only charged its upkeep once.")
	SEND_SIGNAL(robot, COMSIG_ATOM_FIRE_ACT, 1000, 1)
	TEST_ASSERT_EQUAL(robot.model.name, /obj/item/robot_model::name, "One hit left the cyborg in the first disguise.")
