/// Permanent bonuses follow the attachment, and only its current wearer can earn more.
/datum/unit_test/style_meter_wearer/Run()
	var/mob/living/carbon/human/miner = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/clothing/glasses/sunglasses/glasses = allocate(/obj/item/clothing/glasses/sunglasses)
	var/obj/item/style_meter/meter = allocate(/obj/item/style_meter)
	var/obj/structure/ore_vent/vent = allocate(/obj/structure/ore_vent)
	vent.boulder_size = BOULDER_SIZE_MEDIUM

	miner.equip_to_slot_if_possible(glasses, ITEM_SLOT_EYES)
	meter.interact_with_atom(glasses, miner)
	SEND_SIGNAL(miner, COMSIG_LIVING_ON_VENT_WIN, vent)
	TEST_ASSERT_EQUAL(meter.style_meter?.permanent_multiplier, ACTION_MULTIPLIER_PER_VENT_VALUE, "A worn meter should earn one vent bonus.")

	miner.dropItemToGround(glasses)
	var/mob/living/carbon/human/next_miner = allocate(/mob/living/carbon/human/consistent)
	next_miner.equip_to_slot_if_possible(glasses, ITEM_SLOT_EYES)
	SEND_SIGNAL(miner, COMSIG_LIVING_ON_VENT_WIN, vent)
	TEST_ASSERT_EQUAL(meter.style_meter?.permanent_multiplier, ACTION_MULTIPLIER_PER_VENT_VALUE, "A former wearer increased another miner's bonus.")
	SEND_SIGNAL(next_miner, COMSIG_LIVING_ON_VENT_WIN, vent)
	TEST_ASSERT_EQUAL(meter.style_meter?.permanent_multiplier, 2 * ACTION_MULTIPLIER_PER_VENT_VALUE, "The new wearer should earn one more bonus.")
