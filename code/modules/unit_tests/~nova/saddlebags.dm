/// Saddlebags in the loadout of a saved character become its backpack, if it spawned with them and can wear them.
/datum/unit_test/saddlebags_migration

/datum/unit_test/saddlebags_migration/Run()
	var/horse = /datum/sprite_accessory/taur/horse::name
	var/naga = /datum/sprite_accessory/taur/naga::name
	check_save("A horse with saddlebags in the loadout it uses", horse, "Travel", SADDLEBAGS)
	check_save("A horse with saddlebags in another loadout", horse, "Default", LSATCHEL)
	check_save("A naga with saddlebags", naga, "Travel", LSATCHEL)
	check_save("A character without a taur body", SPRITE_ACCESSORY_NONE, "Travel", LSATCHEL)
	check_save("A human who can't have the horse body they picked", horse, "Travel", LSATCHEL, mismatched = FALSE)

/datum/unit_test/saddlebags_migration/proc/check_save(what, taur, loadout, expected, mismatched = TRUE)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, allocate(/datum/client_interface))
	preferences.savefile.set_entry("character1", list(
		"version" = 52,
		"modular_version" = 23,
		"tgui_prefs_migration" = TRUE,
		"allow_mismatched_parts_toggle" = mismatched,
		"taur_toggle" = TRUE,
		"feature_taur" = taur,
		"backpack" = LSATCHEL,
		"loadout_index" = loadout,
		"loadout_lists" = list(
			"Default" = list("/obj/item/cane" = list("name" = "Walking stick")),
			"Travel" = list("/obj/item/storage/backpack/saddlebags" = list(), "/obj/item/cane" = list("name" = "Walking stick")),
		),
	))
	TEST_ASSERT(preferences.load_character(), "[what] did not load.")
	TEST_ASSERT_EQUAL(preferences.read_preference(/datum/preference/choiced/backpack), expected, "[what] has the wrong backpack.")
	var/list/presets = preferences.read_preference(/datum/preference/loadout)
	for(var/preset in list("Default", "Travel"))
		var/list/items = presets[preset]
		TEST_ASSERT_EQUAL(length(items), 1, "[what] has the wrong number of items in [preset].")
		TEST_ASSERT_EQUAL(items[/obj/item/cane]?["name"], "Walking stick", "[what] lost another item of [preset].")

/// A job gives saddlebags to a body that can carry them, with everything a backpack would hold, and a backpack to any other.
/datum/unit_test/saddlebags_outfit

/datum/unit_test/saddlebags_outfit/Run()
	var/list/bodies = list(
		/datum/sprite_accessory/taur/horse::name = /obj/item/storage/backpack/saddlebags,
		/datum/sprite_accessory/taur/naga::name = /obj/item/storage/backpack/medic,
		SPRITE_ACCESSORY_NONE = /obj/item/storage/backpack/medic,
	)
	for(var/taur, expected in bodies)
		var/mob/living/carbon/human/consistent/character = allocate(__IMPLIED_TYPE__)
		character.dna.mutant_bodyparts[FEATURE_TAUR] = build_mutant_part(taur)
		character.dna.species.regenerate_organs(character)
		character.backpack = SADDLEBAGS
		character.equipOutfit(/datum/outfit/job/doctor)
		TEST_ASSERT_EQUAL(character.back?.type, expected, "A character with the taur body [taur] has the wrong backpack.")
		TEST_ASSERT(locate(/obj/item/storage/box/survival/medical) in character.back, "The survival box is not in the [character.back] of a character with the taur body [taur].")
