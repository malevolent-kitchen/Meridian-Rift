/// An egg creates an Ashwalker with random accessories before transferring the player's preferences.
/datum/unit_test/ashwalker_appearance/Run()
	var/mob/living/carbon/human/ashwalker = allocate(/mob/living/carbon/human, null, /datum/species/lizard/ashwalker)
	ashwalker.dna.mutant_bodyparts[FEATURE_SNOUT] = build_mutant_part(/datum/sprite_accessory/snouts/sharp::name)
	ashwalker.dna.mutant_bodyparts[FEATURE_FRILLS] = build_mutant_part(/datum/sprite_accessory/frills/aquatic::name)
	ashwalker.dna.species.regenerate_organs(ashwalker)

	var/datum/preferences/prefs = allocate(/datum/preferences/preferences_import_test, allocate(/datum/client_interface))
	prefs.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_LIZARD_ASH)
	prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/mutant_toggle/snout], FALSE)
	prefs.write_preference(GLOB.preference_entries[/datum/preference/choiced/mutant_choice/snout], /datum/sprite_accessory/snouts/sharp::name)
	prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/mutant_toggle/frills], TRUE)
	prefs.write_preference(GLOB.preference_entries[/datum/preference/choiced/mutant_choice/frills], SPRITE_ACCESSORY_NONE)
	prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/mutant_toggle/tail], TRUE)
	prefs.write_preference(GLOB.preference_entries[/datum/preference/choiced/mutant_choice/tail], /datum/sprite_accessory/tails/lizard/smooth::name)
	prefs.safe_transfer_prefs_to(ashwalker)

	TEST_ASSERT_NULL(ashwalker.get_organ_slot(ORGAN_SLOT_EXTERNAL_SNOUT), "Disabling the snout must remove the egg's random snout.")
	TEST_ASSERT_NULL(ashwalker.get_organ_slot(ORGAN_SLOT_EXTERNAL_FRILLS), "Choosing None must remove the egg's random frills.")
	var/datum/mutant_bodypart/tail = ashwalker.dna.mutant_bodyparts[FEATURE_TAIL]
	TEST_ASSERT_EQUAL(tail?.name, /datum/sprite_accessory/tails/lizard/smooth::name, "The selected tail must survive the transfer.")
