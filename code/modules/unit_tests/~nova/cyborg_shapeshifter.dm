/// A held projector is deleted after the cyborg has already cleared its model.
/datum/unit_test/cyborg_shapeshifter_teardown/Run()
	var/mob/living/silicon/robot/robot = EASY_ALLOCATE()
	robot.model.transform_to(/obj/item/robot_model/roleplay, TRUE, FALSE)
	var/obj/item/borg_shapeshifter/stable/projector = locate() in robot.model
	TEST_ASSERT_NOTNULL(projector, "The roleplay cyborg needs a stable projector.")
	TEST_ASSERT(robot.activate_module(projector), "Failed to equip the projector.")
	projector.disguise_model_name = "Engineering"
	projector.disguise = "engineer"
	projector.activate(robot)
	TEST_ASSERT_EQUAL(robot.model.name, "Engineering", "The projector never applied a disguise.")
	qdel(robot)
	TEST_ASSERT(QDELETED(projector), "The projector survived the cyborg.")

/// A disruption should only undo the disguise on the model it was applied to.
/datum/unit_test/cyborg_shapeshifter_disruption/Run()
	var/mob/living/silicon/robot/robot = EASY_ALLOCATE()
	var/obj/item/borg_shapeshifter/projector = new(robot.model)
	robot.model.add_module(projector)
	TEST_ASSERT(robot.activate_module(projector), "Failed to equip the projector.")
	projector.disguise_model_name = "Engineering"
	projector.disguise = "engineer"
	var/original_name = robot.model.name
	projector.activate(robot)
	SEND_SIGNAL(robot, COMSIG_ATOM_FIRE_ACT, 1000, 1)
	TEST_ASSERT_EQUAL(robot.model.name, original_name, "Disruption left the disguise on the original model.")

	projector.activate(robot)
	TEST_ASSERT_EQUAL(robot.model.name, "Engineering", "The projector could not be activated again.")
	var/obj/item/robot_model/old_model = robot.model
	robot.model = new /obj/item/robot_model(robot)
	robot.model.name = "Replacement"
	SEND_SIGNAL(robot, COMSIG_ATOM_FIRE_ACT, 1000, 1)
	qdel(old_model)
	TEST_ASSERT_EQUAL(robot.model.name, "Replacement", "Disruption overwrote the new model.")
	TEST_ASSERT_NULL(projector.user, "The projector retained its previous user.")
