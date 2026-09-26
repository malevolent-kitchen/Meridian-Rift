/// A human whose strength the test sets, since the real stat is still a stub.
/mob/living/carbon/human/consistent/encumbrance_test
	var/test_strength = STRENGTH_DEFAULT

/mob/living/carbon/human/consistent/encumbrance_test/get_strength()
	return test_strength

/datum/unit_test/encumbrance_weight/Run()
	var/obj/item/storage/pill_bottle/bottle = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	for(var/index in 1 to 21)
		allocate(/obj/item/reagent_containers/applicator/pill, bottle)
	TEST_ASSERT(abs(bottle.get_carry_weight() - (1 + 21 * CARRY_WEIGHT_NEGLIGIBLE)) < 0.001, "A bottle of pills weighed [bottle.get_carry_weight()]")
	var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	bottle.forceMove(box)
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	box.forceMove(bag)
	TEST_ASSERT(abs(bag.get_carry_weight() - (4 + 2 + 1 + 21 * CARRY_WEIGHT_NEGLIGIBLE)) < 0.001, "Nested storage did not count its contents in full: [bag.get_carry_weight()]")
	var/obj/item/stack/ore/iron/ore = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left, 50)
	TEST_ASSERT_EQUAL(ore.get_carry_weight(), 1, "A full ore stack weighed as its size class")
	// Worn clothing counts only for what it stores.
	var/mob/living/carbon/human/consistent/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/obj/item/clothing/under/color/grey/jumpsuit = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	jumpsuit.create_storage(storage_type = /datum/storage/pockets)
	var/obj/item/lighter/lighter = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(jumpsuit.atom_storage.attempt_insert(lighter, messages = FALSE), "The jumpsuit pocket rejected a lighter")
	var/baseline = user.get_carried_weight()
	TEST_ASSERT(user.equip_to_slot_if_possible(jumpsuit, ITEM_SLOT_ICLOTHING), "Could not equip the jumpsuit")
	TEST_ASSERT(abs(user.get_carried_weight() - baseline - lighter.get_carry_weight()) < 0.001, "Worn clothing counted its own weight")

/datum/unit_test/encumbrance_tiers
	var/was_enabled

/datum/unit_test/encumbrance_tiers/Destroy()
	CONFIG_SET(flag/encumbrance, was_enabled)
	return ..()

/datum/unit_test/encumbrance_tiers/Run()
	was_enabled = CONFIG_GET(flag/encumbrance)
	CONFIG_SET(flag/encumbrance, TRUE)
	var/mob/living/carbon/human/consistent/encumbrance_test/user = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	user.test_strength = 1
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(user.equip_to_slot_if_possible(bag, ITEM_SLOT_BACK), "Could not equip the backpack")
	var/obj/item/storage/box/box = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(bag.atom_storage.attempt_insert(box, messages = FALSE), "Could not pack the box")
	sleep(1)
	TEST_ASSERT(!user.has_movespeed_modifier(/datum/movespeed_modifier/encumbrance), "Exactly full capacity slowed the carrier")
	// Adding to a box inside the backpack must reach the carrier through the storage notification.
	var/obj/item/lighter/lighter = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT(box.atom_storage.attempt_insert(lighter, messages = FALSE), "Could not pack the lighter")
	sleep(1)
	var/datum/movespeed_modifier/modifier = user.has_movespeed_modifier(/datum/movespeed_modifier/encumbrance)
	TEST_ASSERT(modifier, "A nested insertion over capacity did not slow the carrier")
	TEST_ASSERT_EQUAL(modifier.multiplicative_slowdown, ENCUMBRANCE_TIER_1_SLOWDOWN, "Just over capacity was not tier 1")
	TEST_ASSERT(user.alerts[ALERT_ENCUMBERED], "Over capacity threw no alert")
	TEST_ASSERT(("Load: 6.5 / 6" in user.get_status_tab_items()), "The Status tab did not show the load")
	var/obj/item/heavy = allocate(/obj/item, run_loc_floor_bottom_left)
	heavy.w_class = WEIGHT_CLASS_HUGE
	TEST_ASSERT(user.put_in_hands(heavy), "Could not hold the heavy item")
	sleep(1)
	modifier = user.has_movespeed_modifier(/datum/movespeed_modifier/encumbrance)
	TEST_ASSERT_EQUAL(modifier?.multiplicative_slowdown, ENCUMBRANCE_TIER_4_SLOWDOWN, "More than double capacity was not tier 4")
	ADD_TRAIT(user, TRAIT_STURDY_FRAME, TRAIT_GENERIC)
	sleep(1)
	modifier = user.has_movespeed_modifier(/datum/movespeed_modifier/encumbrance)
	TEST_ASSERT(abs(modifier?.multiplicative_slowdown - ENCUMBRANCE_TIER_4_SLOWDOWN * ENCUMBRANCE_STURDY_FRAME_MULTIPLIER) < 0.001, "A sturdy frame did not soften the slowdown")
	REMOVE_TRAIT(user, TRAIT_STURDY_FRAME, TRAIT_GENERIC)
	// Dragging a body already has its own slowdown.
	var/mob/living/carbon/human/consistent/patient = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	user.start_pulling(patient)
	sleep(1)
	TEST_ASSERT(!user.has_movespeed_modifier(/datum/movespeed_modifier/encumbrance), "Pulling a mob kept the encumbrance slowdown")
	user.stop_pulling()
	sleep(1)
	TEST_ASSERT(user.has_movespeed_modifier(/datum/movespeed_modifier/encumbrance), "Releasing the mob did not restore the slowdown")
	user.dropItemToGround(heavy)
	lighter.forceMove(run_loc_floor_bottom_left)
	sleep(1)
	TEST_ASSERT(!user.has_movespeed_modifier(/datum/movespeed_modifier/encumbrance), "Dropping back to capacity kept the slowdown")
	TEST_ASSERT(!user.alerts[ALERT_ENCUMBERED], "Dropping back to capacity kept the alert")
	// With the flag off, nothing applies, however heavy the load.
	CONFIG_SET(flag/encumbrance, FALSE)
	user.put_in_hands(heavy)
	sleep(1)
	TEST_ASSERT(!user.has_movespeed_modifier(/datum/movespeed_modifier/encumbrance), "Encumbrance applied with its config flag off")

/datum/unit_test/encumbrance_roundstart/Run()
	var/heaviest_load = 0
	var/heaviest_job
	for(var/datum/job/job as anything in SSjob.joinable_occupations)
		if(!(job.job_flags & JOB_EQUIP_RANK) || !job.outfit)
			continue
		var/mob/living/carbon/human/consistent/human = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
		human.equipOutfit(job.outfit)
		var/load = human.get_carried_weight()
		if(load > heaviest_load)
			heaviest_load = load
			heaviest_job = job.title
		if(load > human.get_carry_capacity())
			TEST_FAIL("[job.title] spawns carrying [load] of [human.get_carry_capacity()]")
	log_test("Heaviest roundstart load: [heaviest_job] at [heaviest_load] of [STRENGTH_DEFAULT * CARRY_CAPACITY_PER_STRENGTH]")
