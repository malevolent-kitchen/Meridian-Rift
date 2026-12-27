/datum/unit_test/augment_items

/datum/unit_test/augment_items/Run()
	var/list/slot_to_display = list(
		BODY_ZONE_L_ARM          = AUGMENT_SLOT_L_ARM,
		BODY_ZONE_PRECISE_L_HAND = AUGMENT_SLOT_L_HAND,
		BODY_ZONE_L_LEG          = AUGMENT_SLOT_L_LEG,
		BODY_ZONE_R_ARM          = AUGMENT_SLOT_R_ARM,
		BODY_ZONE_PRECISE_R_HAND = AUGMENT_SLOT_R_HAND,
		BODY_ZONE_R_LEG          = AUGMENT_SLOT_R_LEG,
		BODY_ZONE_HEAD           = AUGMENT_SLOT_HEAD,
		BODY_ZONE_CHEST          = AUGMENT_SLOT_CHEST,
	)
	var/list/flag_to_display = alist(
		ARM_LEFT   = AUGMENT_SLOT_L_ARM,
		ARM_RIGHT = AUGMENT_SLOT_R_ARM,
		LEG_LEFT   = AUGMENT_SLOT_L_LEG,
		LEG_RIGHT  = AUGMENT_SLOT_R_LEG,
		HEAD       = AUGMENT_SLOT_HEAD,
		CHEST      = AUGMENT_SLOT_CHEST,
		HAND_LEFT  = AUGMENT_SLOT_L_HAND,
		HAND_RIGHT = AUGMENT_SLOT_R_HAND,
	)

	for(var/datum/augment_item/limb/augment_path, augment_instance in GLOB.augment_items)
		var/datum/augment_item/limb/aug = augment_instance

		var/slot = aug.slot
		if(isnull(aug.slot))
			TEST_FAIL("[augment_path] does not have a slot set!")
			continue

		// Limb augment-specific
		var/datum/augment_item/limb/limb_aug = aug
		if(istype(limb_aug))
			var/slot_flag = limb_aug.slot_flag
			if(isnull(flag_to_display[slot_flag]))
				TEST_FAIL("[augment_path] has an invalid slot_flag value of [slot_flag]! valid values include: CHEST, LEG_LEFT, NONE")
				continue
			var/body_zone = aug.body_zone
			if(isnull(body_zone))
				TEST_FAIL("[augment_path] does not have a body_zone set!")
				continue

			var/expected_slot = slot_to_display[body_zone]
			TEST_ASSERT_EQUAL(slot, expected_slot, "augment_item ([augment_path]) has slot '[aug.slot]' but expected '[expected_slot]' from body_zone '[body_zone]'")

			var/expected_flag = flag_to_display[slot_flag]
			TEST_ASSERT_EQUAL(slot_flag, expected_flag, "augment_item ([augment_path]) has slot_flag '[aug.slot_flag]' but expected '[expected_flag]' for slot '[aug.slot]'")

			var/obj/item/bodypart/bodypart_path = aug.path
			var/expected_digitigrade = !!(bodypart_path::bodyshape & BODYSHAPE_DIGITIGRADE)
			TEST_ASSERT_EQUAL(aug.supports_digitigrade, expected_digitigrade, "augment_item ([augment_path]) should have supports_digitigrade = [expected_digitigrade])")

/// Changing a preview head in place must update the eyes already in it, including when the augment is cleared.
/datum/unit_test/head_augment_eyes/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/prefs = allocate(/datum/preferences/preferences_import_test, mock_client)
	prefs.value_cache[/datum/preference/choiced/species] = /datum/species/moth
	prefs.preview_pref = PREVIEW_PREF_NAKED
	prefs.create_character_preview_view(mock_client.mob)
	var/mob/living/carbon/human/dummy/body = prefs.character_preview_view.body

	// The insect sheet has ordinary eyes but no moth eyes. Clear it both through a human head and directly.
	var/insect = /datum/augment_item/limb/head/species/insect
	for(var/choice in list(insect, /datum/augment_item/limb/head/species/human, null, insect, null))
		if(choice)
			prefs.augments[AUGMENT_SLOT_HEAD] = choice
		else
			prefs.augments -= AUGMENT_SLOT_HEAD
		prefs.character_preview_view.update_body()
		var/selection = choice || "None"
		var/obj/item/bodypart/head/head = body.get_bodypart(BODY_ZONE_HEAD)
		TEST_ASSERT_EQUAL(head.eyes_icon, choice == insect ? /obj/item/bodypart/head/mutant/insect::eyes_icon : null, "The preview kept the wrong head override after selecting [selection].")
		var/list/overlays = body.overlays_standing[EYES_LAYER]
		TEST_ASSERT(length(overlays) >= 2, "The preview lost its eyes after selecting [selection].")
		for(var/index in 1 to 2)
			var/image/eye = overlays[index]
			TEST_ASSERT_EQUAL(eye.icon_state, "[/obj/item/organ/eyes/moth::eye_icon_state]_[index == 1 ? "l" : "r"]", "The preview replaced the moth eye sprite after selecting [selection].")
			TEST_ASSERT(icon_exists(eye.icon, eye.icon_state), "The preview tried to draw [eye.icon_state] from [eye.icon] after selecting [selection].")

	// Ordinary eyes should take the head's override on the very first draw.
	prefs.augments[AUGMENT_SLOT_HEAD] = insect
	prefs.value_cache[/datum/preference/choiced/species] = /datum/species/human
	prefs.character_preview_view.update_body()
	var/obj/item/organ/eyes/eyes = body.get_organ_slot(ORGAN_SLOT_EYES)
	TEST_ASSERT_EQUAL(eyes.eye_icon, /obj/item/bodypart/head/mutant/insect::eyes_icon, "Ordinary eyes missed the insect head override on the first draw.")
	prefs.augments -= AUGMENT_SLOT_HEAD
	prefs.character_preview_view.update_body()
	eyes = body.get_organ_slot(ORGAN_SLOT_EYES)
	TEST_ASSERT_EQUAL(eyes.eye_icon, initial(eyes.eye_icon), "Ordinary eyes kept the insect head override after clearing it.")
