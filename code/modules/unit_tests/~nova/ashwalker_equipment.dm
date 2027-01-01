/// Only damaging Ashwalker hits count toward the trophy, including the killing blow.
/datum/unit_test/ashwalker_damage/Run()
	var/mob/living/carbon/human/species/lizard/ashwalker/hunter = EASY_ALLOCATE()
	var/mob/living/basic/target = EASY_ALLOCATE()
	target.AddElement(/datum/element/crusher_loot, trophy_type = /obj/item/crusher_trophy/goliath_tentacle, guaranteed_drop = 1)
	var/obj/item/ash_staff/staff = EASY_ALLOCATE()
	hunter.put_in_active_hand(staff)
	staff.melee_attack_chain(hunter, target)
	staff.melee_attack_chain(hunter, target)
	target.apply_damage(1)

	staff.force = target.maxHealth
	staff.melee_attack_chain(hunter, target)
	var/datum/status_effect/ashwalker_damage/credit = target.has_status_effect(/datum/status_effect/ashwalker_damage)
	TEST_ASSERT_EQUAL(credit?.total_damage, staff.force, "Only the damaging hit should count")
	TEST_ASSERT(target.guaranteed_butcher_results?[/obj/item/crusher_trophy/goliath_tentacle], "The killing blow must count before loot is decided")

/// A Goliath hide reinforces each piece of Ashwalker armor.
/datum/unit_test/ashwalker_armor/Run()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human/consistent)
	for(var/gear_type in list(
		/obj/item/clothing/under/costume/gladiator/ash_walker/ash_robes,
		/obj/item/clothing/head/ash_headdress,
		/obj/item/clothing/suit/ash_plates,
	))
		var/obj/item/clothing/gear = allocate(gear_type)
		var/obj/item/stack/sheet/animalhide/goliath_hide/hide = EASY_ALLOCATE()
		var/unreinforced = gear.get_armor_rating(MELEE)
		hide.melee_attack_chain(user, gear)
		TEST_ASSERT(gear.get_armor_rating(MELEE) > unreinforced, "[gear_type] gained no protection from a hide")
