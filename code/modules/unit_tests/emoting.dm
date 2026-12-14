/datum/unit_test/emoting
	var/emotes_used = 0

/datum/unit_test/emoting/Run()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human/consistent)
	human.key = "EmoteTestKey"
	RegisterSignal(human, COMSIG_MOB_EMOTE, PROC_REF(on_emote_used))

	human.say("*shrug")
	TEST_ASSERT_EQUAL(emotes_used, 1, "Human did not shrug")

	//NOVA EDIT REMOVAL BEGIN - Following check does not affect us
	/*
	human.say("*beep")
	TEST_ASSERT_EQUAL(emotes_used, 1, "Human beeped, when that should be restricted to silicons")
	*/
	//NOVA EDIT REMOVAL END

	human.set_oxy_loss(140)

	TEST_ASSERT(IS_UNCONSCIOUS_OR_CRIT(human), "Human is somehow conscious after receiving suffocation damage")

	human.say("*shrug")
	TEST_ASSERT_EQUAL(emotes_used, 1, "Human shrugged while unconscious")

	//NOVA EDIT REMOVAL BEGIN - Following check fails due to global cooldown from the above test step (.8s)
	/*
	human.say("*deathgasp")
	TEST_ASSERT_EQUAL(emotes_used, 2, "Human could not deathgasp while unconscious")
	*/
	//NOVA EDIT REMOVAL END

	human.key = null

/datum/unit_test/emoting/proc/on_emote_used()
	SIGNAL_HANDLER
	emotes_used += 1
// APHELION EDIT ADDITION START - TONGUE_EMOTE_OVERLAY

/// A pet lizard uses the same tongue emote as humans, without human bodypart overlays.
/datum/unit_test/tongue_emote_lizard/Run()
	var/mob/living/basic/lizard/wags_his_tail/pet_lizard = allocate(/mob/living/basic/lizard/wags_his_tail)
	var/datum/emote/living/tongue/tongue_emote = allocate(/datum/emote/living/tongue)
	TEST_ASSERT(tongue_emote.can_run_emote(pet_lizard), "The living tongue emote should accept a pet lizard")
	tongue_emote.run_emote(pet_lizard)

	// Exercise pet_bonus's emote dispatch without its random chance of emoting.
	TEST_ASSERT(pet_lizard.emote("tongue"), "Wags-His-Tail should be able to stick its tongue out when pet")

/// Human tongue overlays still require an attached tongue organ.
/datum/unit_test/tongue_emote_human/Run()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/bodypart/head/head = human.get_bodypart(BODY_ZONE_HEAD)
	var/obj/item/organ/tongue/tongue = human.get_organ_slot(ORGAN_SLOT_TONGUE)
	TEST_ASSERT_NOTNULL(head, "The test human should have a head")
	TEST_ASSERT_NOTNULL(tongue, "The test human should have a tongue")

	TEST_ASSERT(human.emote("tongue", intentional = FALSE), "A human with a tongue should be able to use the tongue emote")
	var/datum/bodypart_overlay/simple/emote/tongue/tongue_overlay = locate(/datum/bodypart_overlay/simple/emote/tongue) in head.bodypart_overlays
	TEST_ASSERT_NOTNULL(tongue_overlay, "The tongue emote should add a tongue overlay to the human's head")
	qdel(tongue_overlay)

	allocated += tongue
	tongue.Remove(human, special = TRUE)
	TEST_ASSERT(human.emote("tongue", intentional = FALSE), "The tongue emote should reach its organ check without a cooldown")
	TEST_ASSERT_NULL(locate(/datum/bodypart_overlay/simple/emote/tongue) in head.bodypart_overlays, "A human without a tongue should not receive a tongue overlay")
// APHELION EDIT ADDITION END - TONGUE_EMOTE_OVERLAY
