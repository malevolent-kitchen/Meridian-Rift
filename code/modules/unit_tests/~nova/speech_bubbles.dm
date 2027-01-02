/// Every bubble on offer has its pictures, and a picked one gives way only to a worn one and to signing.
/datum/unit_test/speech_bubbles/Run()
	var/datum/preference/choiced/speech_bubble/preference = GLOB.preference_entries[/datum/preference/choiced/speech_bubble]
	var/natural = preference.create_default_value()
	var/list/files = preference.compile_constant_data()["files"]
	for(var/bubble in preference.get_choices() - natural)
		var/file = get_speech_bubble_file(bubble)
		TEST_ASSERT(splittext(files["[file]"][bubble], "|")[1], "The page can't play the [bubble] bubble.")
		for(var/state in 0 to 3)
			TEST_ASSERT(icon_exists(file, "[bubble][state]"), "The [bubble] bubble has no picture [state].")

	var/mob/living/carbon/human/speaker = allocate(/mob/living/carbon/human/consistent)
	speaker.set_species(/datum/species/jelly/roundstartslime)
	TEST_ASSERT_EQUAL(speaker.bubble_icon, "slime", "The slime core gave no bubble.")
	preference.apply_to_human(speaker, "fox")
	preference.apply_to_human(speaker, "moth")
	TEST_ASSERT_EQUAL(speaker.bubble_icon, "moth", "The pick isn't worn over the organ's.")

	var/obj/item/clothing/head/fedora/hat = allocate(/obj/item/clothing/head/fedora)
	hat.AddComponent(/datum/component/bubble_icon_override, "lawyer", BUBBLE_ICON_PRIORITY_ACCESSORY)
	speaker.equip_to_slot_if_possible(hat, ITEM_SLOT_HEAD)
	TEST_ASSERT_EQUAL(speaker.bubble_icon, "lawyer", "The pick is worn over the hat's.")
	speaker.dropItemToGround(hat)
	TEST_ASSERT_EQUAL(speaker.bubble_icon, "moth", "The pick didn't come back after the hat's.")

	speaker.AddComponent(/datum/component/sign_language)
	ADD_TRAIT(speaker, TRAIT_SIGN_LANG, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT_EQUAL(speaker.bubble_icon, "signlang", "Signing shows the bubble of speech.")
	speaker.equip_to_slot_if_possible(hat, ITEM_SLOT_HEAD)
	TEST_ASSERT_EQUAL(speaker.bubble_icon, "signlang", "A hat put on while signing shows its bubble.")
	speaker.dropItemToGround(hat)
	TEST_ASSERT_EQUAL(speaker.bubble_icon, "signlang", "A hat taken off while signing shows the bubble of speech.")
	REMOVE_TRAIT(speaker, TRAIT_SIGN_LANG, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT_EQUAL(speaker.bubble_icon, "moth", "The pick didn't come back after signing.")

	preference.apply_to_human(speaker, natural)
	TEST_ASSERT_EQUAL(speaker.bubble_icon, "slime", "Without a pick, the organ's bubble didn't come back.")

	var/mob/living/carbon/human/dummy/consistent/preview = allocate(/mob/living/carbon/human/dummy/consistent)
	preview.set_species(/datum/species/jelly/roundstartslime)
	preference.apply_to_human(preview, "moth")
	TEST_ASSERT_EQUAL(preview.bubble_icon, "slime", "The preview doesn't tell the species' own bubble.")
