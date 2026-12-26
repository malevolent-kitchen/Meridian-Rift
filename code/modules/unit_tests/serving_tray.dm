/**
 * Check that standard food items fit on the serving tray
 */
/datum/unit_test/servingtray/Run()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human/consistent)
	var/obj/structure/table/the_table = allocate(/obj/structure/table)
	var/obj/item/storage/bag/tray/test_tray = allocate(/obj/item/storage/bag/tray)
	var/obj/item/food/banana = allocate(/obj/item/food/rationpack)
	var/obj/item/food/the_bread = allocate(/obj/item/food/breadslice)
	var/obj/item/food/sugarcookie = allocate(/obj/item/food/cookie/sugar)
	var/obj/item/clothing/under/jumpsuit = allocate(/obj/item/clothing/under/color/black)

	TEST_ASSERT_EQUAL((the_bread in test_tray.contents), FALSE, "The bread is on the serving tray at test start")

	// set the tray to single item mode the dirty way
	var/datum/storage/tray_storage = test_tray.atom_storage
	tray_storage.collection_mode = COLLECT_ONE

	test_tray.melee_attack_chain(human, the_bread)

	TEST_ASSERT_EQUAL((the_bread in test_tray.contents), TRUE, "The bread did not get picked up by the serving tray")

	test_tray.melee_attack_chain(human, banana)

	TEST_ASSERT_EQUAL((banana in test_tray.contents), TRUE, "The banana did not get picked up by the serving tray")

	test_tray.melee_attack_chain(human, the_table)

	TEST_ASSERT_EQUAL(test_tray.contents.len, 0, "The serving tray did not drop all items on hitting the table")

	test_tray.melee_attack_chain(human, sugarcookie)

	TEST_ASSERT_EQUAL((sugarcookie in test_tray.contents), TRUE, "The sugarcookie did not get picked up by the serving tray")

	human.equip_to_slot(jumpsuit, ITEM_SLOT_ICLOTHING)
	TEST_ASSERT(human.get_item_by_slot(ITEM_SLOT_ICLOTHING), "Human does not have jumpsuit on")

	human.equip_to_slot(test_tray, ITEM_SLOT_LPOCKET)
	TEST_ASSERT(human.get_item_by_slot(ITEM_SLOT_LPOCKET), "Serving tray failed to fit in the Left Pocket")

	human.equip_to_slot(test_tray, ITEM_SLOT_RPOCKET)
	TEST_ASSERT(human.get_item_by_slot(ITEM_SLOT_RPOCKET), "Serving tray failed to fit in the Right Pocket")

	test_tray.melee_attack_chain(human, human)

	TEST_ASSERT_EQUAL(test_tray.contents.len, 0, "The serving tray did not drop all items on hitting a human")

// APHELION EDIT ADDITION START - Oven trays
/datum/unit_test/oven_tray/Run()
	var/turf/counter = run_loc_floor_bottom_left
	var/mob/living/carbon/human/cook = allocate(/mob/living/carbon/human/consistent, get_step(counter, NORTH))
	var/obj/structure/table/table = allocate(/obj/structure/table, counter)
	var/obj/structure/rack/rack = allocate(/obj/structure/rack, get_step(counter, EAST))
	var/obj/item/plate/oven_tray/tray = allocate(/obj/item/plate/oven_tray/material/fake_tin)
	cook.put_in_hands(tray)
	tray.atom_storage.collection_mode = COLLECT_ONE
	var/obj/item/food/egg/egg = allocate(/obj/item/food/egg, counter)
	tray.melee_attack_chain(cook, egg)
	TEST_ASSERT(egg.loc == tray && (egg in tray.vis_contents), "The egg did not appear on the tray.")
	TEST_ASSERT(egg.appearance_flags & RESET_COLOR, "The tray tinted the egg.")
	TEST_ASSERT(!tray.atom_storage.attempt_insert(egg, cook), "The same egg was plated twice.")

	var/obj/machinery/oven/oven = allocate(/obj/machinery/oven, get_step(cook, EAST))
	oven.attack_hand(cook)
	tray.melee_attack_chain(cook, oven)
	TEST_ASSERT_EQUAL(oven.used_tray, tray, "Could not insert the loaded tray.")
	oven.attack_hand(cook)
	oven.process(25)
	oven.attack_hand(cook)
	var/obj/item/food/boiledegg/baked = locate() in tray
	TEST_ASSERT(baked && (baked in tray.vis_contents), "The gathered egg failed to bake on the tray.")
	tray.attack_hand(cook)
	tray.melee_attack_chain(cook, table)
	TEST_ASSERT_EQUAL(cook.get_active_held_item(), tray, "Unloading put the tray down.")
	TEST_ASSERT_EQUAL(baked.loc, counter, "The egg did not land on the table.")
	TEST_ASSERT_EQUAL(baked.appearance_flags, initial(baked.appearance_flags), "The tray left its flags on the egg.")
	TEST_ASSERT(!length(tray.vis_contents), "The tray still displays unloaded food.")

	var/obj/item/reagent_containers/cup/bowl/bowl = allocate(/obj/item/reagent_containers/cup/bowl, counter)
	bowl.appearance_flags |= KEEP_APART
	tray.melee_attack_chain(cook, bowl)
	TEST_ASSERT_EQUAL(bowl.loc, tray, "Could not gather a bowl like a serving tray.")
	tray.melee_attack_chain(cook, rack)
	TEST_ASSERT_EQUAL(bowl.loc, rack.loc, "The bowl did not land on the rack.")
	TEST_ASSERT(bowl.appearance_flags & KEEP_APART, "The tray cleared the bowl's own appearance flags.")

	tray.atom_storage.collection_mode = COLLECT_EVERYTHING
	var/turf/batch = get_step(cook, NORTH)
	for(var/i in 1 to tray.max_items + 1)
		allocate(/obj/item/food/cookie/sugar, batch)
	var/obj/item/food/cookie/sugar/cookie = locate() in batch
	tray.melee_attack_chain(cook, cookie)
	TEST_ASSERT_EQUAL(length(tray.contents), tray.max_items, "One click should gather a full tray of cookies.")
	TEST_ASSERT_EQUAL(length(tray.vis_contents), tray.max_items, "The gathered batch was not fully visible.")
	tray.melee_attack_chain(cook, table)
	TEST_ASSERT(!length(tray.contents) && !length(tray.vis_contents), "The batch did not fully unload.")
	tray.melee_attack_chain(cook, table)
	TEST_ASSERT_EQUAL(tray.loc, counter, "Could not put down the empty tray.")
// APHELION EDIT ADDITION END
