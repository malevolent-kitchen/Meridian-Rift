/// Staff charging and core preservation share one tendril interaction.
/datum/unit_test/ashwalker_tendril/Run()
	var/obj/structure/lavaland/ash_walker/nest = allocate(/obj/structure/lavaland/ash_walker)
	STOP_PROCESSING(SSprocessing, nest)
	allocated += nest.ashies
	allocated += nest.linked_objective
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/ash_staff/staff = allocate(/obj/item/ash_staff)
	var/obj/item/organ/monster_core/regenerative_core/legion/core = allocate(/obj/item/organ/monster_core/regenerative_core/legion)
	var/decay_timer = core.decay_timer
	TEST_ASSERT(decay_timer, "A fresh core should be decaying")

	TEST_ASSERT_EQUAL(nest.item_interaction(user, staff, list()), NONE, "A user without a mind should not recharge the staff")
	TEST_ASSERT_EQUAL(staff.interact_with_atom(nest, user, list()), NONE, "The staff should ignore the tendril when the user has no mind")
	TEST_ASSERT_EQUAL(nest.item_interaction(user, core, list()), ITEM_INTERACT_BLOCKING, "A user without a mind should not preserve the core")

	user.mind_initialize()
	allocated += user.mind
	TEST_ASSERT_EQUAL(nest.item_interaction(user, staff, list()), NONE, "A non-Ashwalker should not recharge the staff")
	TEST_ASSERT_EQUAL(staff.staff_time, 0, "Denied staff interactions should leave the charge unchanged")
	TEST_ASSERT_EQUAL(nest.item_interaction(user, core, list()), ITEM_INTERACT_BLOCKING, "A non-Ashwalker should be blocked from preserving a core")
	TEST_ASSERT_EQUAL(core.decay_timer, decay_timer, "A non-Ashwalker should not preserve the core")

	// Delete the role before the mind. Removing the last role clears the mind's antag_datums list.
	var/datum/antagonist/ashwalker/role = user.mind.add_antag_datum(/datum/antagonist/ashwalker, nest.ashies)
	allocated.Insert(1, role)
	TEST_ASSERT(staff.melee_attack_chain(user, nest, list()), "An Ashwalker should be able to recharge the staff")
	TEST_ASSERT_EQUAL(staff.staff_time, world.time + 5 MINUTES, "Recharging the staff should grant five minutes from now")
	TEST_ASSERT(core.melee_attack_chain(user, nest, list()), "An Ashwalker should be able to preserve a fresh core")
	TEST_ASSERT_NULL(core.decay_timer, "Preserving a core should cancel its decay timer")
	TEST_ASSERT_EQUAL(core.icon_state, core.icon_state_preserved, "Preserving a core should update its appearance")
	TEST_ASSERT_EQUAL(nest.item_interaction(user, core, list()), ITEM_INTERACT_BLOCKING, "A core cannot be preserved twice")

	var/obj/item/organ/monster_core/regenerative_core/expired = allocate(/obj/item/organ/monster_core/regenerative_core)
	expired.go_inert()
	TEST_ASSERT_EQUAL(nest.item_interaction(user, expired, list()), ITEM_INTERACT_BLOCKING, "The tendril should reject a decayed core")
	TEST_ASSERT(expired.inert, "A decayed core should stay inert")

	var/obj/item/organ/monster_core/rush_gland/gland = allocate(/obj/item/organ/monster_core/rush_gland)
	var/gland_timer = gland.decay_timer
	TEST_ASSERT_EQUAL(nest.item_interaction(user, gland, list()), NONE, "Other organs should use normal item handling")
	TEST_ASSERT_EQUAL(gland.decay_timer, gland_timer, "The tendril should leave other organs alone")
