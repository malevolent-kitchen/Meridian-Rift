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

/// One preview body switches heads in place. Insect heads supply ordinary eye sprites but have no moth eye sprites.
/datum/unit_test/head_augment_eyes/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/prefs = allocate(/datum/preferences/preferences_import_test, mock_client)
	prefs.preview_pref = PREVIEW_PREF_NAKED
	prefs.create_character_preview_view(mock_client.mob)
	var/insect = /datum/augment_item/limb/head/species/insect
	for(var/datum/species/species as anything in list(/datum/species/moth, /datum/species/human))
		prefs.value_cache[/datum/preference/choiced/species] = species
		var/obj/item/organ/eyes/eye_type = species::mutanteyes
		for(var/choice in list(insect, /datum/augment_item/limb/head/species/human, null, insect, null))
			if(choice)
				prefs.augments[AUGMENT_SLOT_HEAD] = choice
			else
				prefs.augments -= AUGMENT_SLOT_HEAD
			prefs.character_preview_view.update_body()

			var/list/eyes = prefs.character_preview_view.body.overlays_standing[EYES_LAYER]
			var/expected_icon = (species == /datum/species/human && choice == insect) ? /obj/item/bodypart/head/mutant/insect::eyes_icon : eye_type::eye_icon
			var/context = "[species] with [choice || "no head augment"]"
			TEST_ASSERT(length(eyes) >= 2, "[context] lost its eyes.")
			for(var/i in 1 to 2)
				var/image/eye = eyes[i]
				TEST_ASSERT_EQUAL(eye.icon, expected_icon, "[context] used the wrong eye sprites.")
				TEST_ASSERT_EQUAL(eye.icon_state, "[eye_type::eye_icon_state]_[i == 1 ? "l" : "r"]", "[context] drew the wrong eye state.")

	// A synth can change eye states without changing the head augment.
	prefs.value_cache[/datum/preference/choiced/species] = /datum/species/synthetic
	prefs.augments[AUGMENT_SLOT_HEAD] = insect
	prefs.value_cache[/datum/preference/choiced/mutant_choice/ipc_screen] = /datum/sprite_accessory/screen/blank::name
	prefs.character_preview_view.update_body()
	var/image/synth_eye = prefs.character_preview_view.body.overlays_standing[EYES_LAYER][1]
	TEST_ASSERT_EQUAL(synth_eye.alpha, 0, "The screen should hide the synth's eyes.")
	prefs.value_cache[/datum/preference/choiced/mutant_choice/ipc_screen] = SPRITE_ACCESSORY_NONE
	prefs.character_preview_view.update_body()
	synth_eye = prefs.character_preview_view.body.overlays_standing[EYES_LAYER][1]
	TEST_ASSERT_EQUAL(synth_eye.icon, /obj/item/bodypart/head/mutant/insect::eyes_icon, "Removing the screen should restore the Insect head's eyes.")
