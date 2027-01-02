/// A style tried on shows on the spare body alone. The character, its saved copy and its preview's outfit stay as they were.
/datum/unit_test/style_lists/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	mock_client.prefs = preferences
	var/datum/preference/choiced/horns = GLOB.preference_entries[/datum/preference/choiced/mutant_choice/horns]
	var/datum/preference/horns_toggle = GLOB.preference_entries[/datum/preference/toggle/mutant_toggle/horns]
	var/datum/preference/mismatched = GLOB.preference_entries[/datum/preference/toggle/allow_mismatched_parts]
	var/style = /datum/sprite_accessory/horns/ram::name
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.write_preference(horns, SPRITE_ACCESSORY_NONE)
	preferences.write_preference(horns_toggle, FALSE)
	preferences.write_preference(mismatched, TRUE)
	preferences.preview_pref = PREVIEW_PREF_JOB
	preferences.set_job_preference_level(SSjob.get_job_type(/datum/job/assistant), JP_HIGH)

	var/datum/preference_middleware/style_lists/lists = locate() in preferences.middleware
	TEST_ASSERT_NOTNULL(lists, "The lists of styles have no middleware.")
	lists.open_list(list("preference" = horns.savefile_key))
	var/mob/living/carbon/human/dummy/body = lists.dress_spare_body(style)
	TEST_ASSERT_NOTNULL(body, "Horns that are off couldn't be tried on.")
	var/datum/mutant_bodypart/part = body.dna.mutant_bodyparts[FEATURE_HORNS]
	TEST_ASSERT_EQUAL(part?.name, style, "The spare body doesn't have the style tried on.")
	TEST_ASSERT_EQUAL(preferences.read_preference(horns.type), SPRITE_ACCESSORY_NONE, "Trying horns on changed the character's.")
	TEST_ASSERT(!preferences.read_preference(horns_toggle.type), "Trying horns on turned them on.")

	// Only what would hide it comes off.
	var/datum/preference/choiced/undershirt = GLOB.preference_entries[/datum/preference/choiced/undershirt]
	lists.open_list(list("preference" = undershirt.savefile_key))
	body = lists.dress_spare_body(undershirt.get_choices()[1])
	TEST_ASSERT_NULL(body?.w_uniform, "An undershirt was tried on under a uniform.")
	TEST_ASSERT_NOTNULL(body.shoes, "Trying an undershirt on took the shoes off.")
	TEST_ASSERT_EQUAL(preferences.preview_pref, PREVIEW_PREF_JOB, "Trying an undershirt on changed what the preview wears.")
	lists.open_list(list())
	body.wipe_state()
	preferences.render_new_preview_appearance(body)
	TEST_ASSERT_NOTNULL(body.w_uniform, "The uniform stayed off once the list of undershirts was closed.")
	lists.open_list(list("preference" = undershirt.savefile_key))
	preferences.preview_drawing.request_preview(list())
	TEST_ASSERT_NULL(preferences.open_style_list, "The list of undershirts stayed open for a page that was reloaded.")

	preferences.save_character()
	var/list/saved = preferences.savefile.get_entry("character[preferences.default_slot]")
	TEST_ASSERT_EQUAL(saved[horns.savefile_key], SPRITE_ACCESSORY_NONE, "Trying horns on saved them.")
	TEST_ASSERT(!saved[horns_toggle.savefile_key], "Trying horns on saved them as turned on.")

	lists.open_list(list("preference" = horns.savefile_key))
	preferences.write_preference(mismatched, FALSE)
	TEST_ASSERT_NULL(lists.dress_spare_body(style), "A human tried on horns without mismatched parts.")
	preferences.write_preference(mismatched, TRUE)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/master_erp_preferences], FALSE)
	var/datum/preference/choiced/adult_part = GLOB.preference_entries[/datum/preference/choiced/genital/butt]
	lists.open_list(list("preference" = adult_part.savefile_key))
	TEST_ASSERT_NULL(lists.dress_spare_body(/datum/sprite_accessory/genital/butt/pair::name), "An adult part was tried on with ERP off.")

	lists.open_list(list("preference" = horns.savefile_key))
	lists.try_styles(list("styles" = list("No such style", SPRITE_ACCESSORY_NONE)))
	lists.try_styles(list("styles" = list(style, "No such style")))
	SScharacter_preview.tries -= lists
	TEST_ASSERT_EQUAL(jointext(lists.wanted, ", "), style, "The styles that wait aren't the last ones asked for.")

	// A part that's off keeps its colours for its styles' pictures, and an adult one doesn't with ERP off.
	var/list/colours = lists.get_character_preferences(preferences.parent?.mob)["spare_colours"]
	TEST_ASSERT(length(colours["horns_color"]), "Horns that are off have no colours.")
	TEST_ASSERT_NULL(colours["butt_color"], "An adult part's colours were sent with ERP off.")

	// With the Smooth-Headed quirk, each hairstyle is tried on as a wig of its own.
	var/datum/preference/hairstyle = GLOB.preference_entries[/datum/preference/choiced/hairstyle]
	preferences.all_quirks = list(/datum/quirk/item_quirk/bald::name)
	lists.open_list(list("preference" = hairstyle.savefile_key))
	for(var/hair in list(/datum/sprite_accessory/hair/afro::name, /datum/sprite_accessory/hair/bob::name))
		body = lists.dress_spare_body(hair)
		TEST_ASSERT_EQUAL(astype(body?.head, /obj/item/clothing/head/wig)?.hairstyle, hair, "[hair] was tried on as another wig.")

	// The quirk gives the hair back as it goes, which must not be to the next character.
	var/bald = /datum/sprite_accessory/hair/bald::name
	preferences.all_quirks = list()
	preferences.write_preference(hairstyle, bald)
	lists.open_list(list("preference" = horns.savefile_key))
	body = lists.dress_spare_body(style)
	TEST_ASSERT_EQUAL(body?.hairstyle, bald, "A bald character tried horns on with the hair of the last one.")

	// The censor bars' page draws on the same body. A second eye color and see-through hair must not stay on it either.
	var/datum/preference/hair_opacity = GLOB.preference_entries[/datum/preference/toggle/mutant_toggle/hair_opacity]
	preferences.all_quirks = list(/datum/quirk/heterochromatic::name)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/color/heterochromatic], "#ff0000")
	preferences.write_preference(hair_opacity, TRUE)
	var/datum/preference_middleware/censor_bars/bars = locate() in preferences.middleware
	body = bars.undressed_body()
	TEST_ASSERT_EQUAL(body.get_right_eye_color(), "#ff0000", "The censor bars' page doesn't show the second eye color.")
	preferences.all_quirks = list()
	preferences.write_preference(hair_opacity, FALSE)
	body = lists.dress_spare_body(style)
	TEST_ASSERT_EQUAL(body?.get_right_eye_color(), body?.get_left_eye_color(), "A character tried horns on with the second eye color of the last one.")
	TEST_ASSERT_NULL(body.hair_alpha, "A character tried horns on with the hair opacity of the last one.")

	// A dwarf's body takes no other height, so the next character has to get theirs after their species.
	body.set_species(/datum/species/dwarf)
	SScharacter_preview.spare_body_look = null
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/mob_height], "Tall")
	body = lists.dress_spare_body(style)
	TEST_ASSERT_EQUAL(body?.mob_height, HUMAN_HEIGHT_TALL, "A tall character tried horns on after a dwarf and lost their height.")

/// A style put on the body that has the one before looks exactly as on a body dressed for it: the page keeps both side by side.
/datum/unit_test/style_lists_restyle
	priority = TEST_LONGER

/datum/unit_test/style_lists_restyle/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	mock_client.prefs = preferences
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/allow_mismatched_parts], TRUE)
	var/datum/preference_middleware/style_lists/lists = locate() in preferences.middleware
	for(var/preference_type, entry in GLOB.preference_entries)
		var/datum/preference/choiced/preference = entry
		if(!istype(preference) || (!preference.style_sheet && !preference.restyles) || preference.style_sheet == /datum/asset/spritesheet_batched/part_styles/erp)
			continue
		lists.open_list(list("preference" = preference.savefile_key))
		var/list/choices = preference.get_choices()
		var/list/styles = list()
		for(var/index in 1 to 4)
			styles += choices[ceil(length(choices) * index / 4)]
		if(preference_type == /datum/preference/choiced/mutant_choice/taur) // each of these has a tail of its own
			styles += list(/datum/sprite_accessory/taur/canine::name, /datum/sprite_accessory/taur/feline::name)
		// The first style dresses the body from scratch. Only subsequent styles can reuse it.
		var/list/restyled = list()
		for(var/index in 1 to length(styles))
			var/style = styles[index]
			var/mob/living/carbon/human/dummy/body = lists.dress_spare_body(style)
			if(index > 1 && body)
				restyled[style] = json_encode(character_preview_walk(body))
		for(var/style, look in restyled)
			SScharacter_preview.spare_body_look = null
			TEST_ASSERT(look == json_encode(character_preview_walk(lists.dress_spare_body(style))), "[preference.savefile_key]: [style] looks different on a body that had another style.")

/// A loadout item is tried on over the picked ones, in place of the one in its slot, and looks as it does on a body dressed again.
/datum/unit_test/style_lists_loadout
	priority = TEST_LONGER

/datum/unit_test/style_lists_loadout/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	mock_client.prefs = preferences
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.preview_pref = PREVIEW_PREF_JOB
	preferences.set_job_preference_level(SSjob.get_job_type(/datum/job/assistant), JP_HIGH)

	var/picked_hat = /obj/item/clothing/head/beanie
	var/picked_shoes = /obj/item/clothing/shoes/high_heels
	var/other_hat = /obj/item/clothing/head/beret
	var/datum/preference/loadout = GLOB.preference_entries[/datum/preference/loadout]
	preferences.write_preference(loadout, list("Default" = list((picked_hat) = list(), (picked_shoes) = list())))
	var/picked = json_encode(preferences.read_preference(loadout.type))
	var/datum/preference_middleware/style_lists/lists = locate() in preferences.middleware
	lists.open_list(list("preference" = loadout.savefile_key))
	var/mob/living/carbon/human/dummy/body = lists.dress_spare_body("[other_hat]")
	TEST_ASSERT_EQUAL(body.head?.type, other_hat, "The hat tried on isn't on, in place of the picked one.")
	TEST_ASSERT_EQUAL(body.shoes?.type, picked_shoes, "Trying a hat on took the picked shoes off.")

	// Three items of every slot, but none in a random colour
	var/list/changed = list()
	for(var/datum/loadout_category/category as anything in GLOB.all_loadout_categories)
		if(!category.worn_slot)
			continue
		var/list/items = list()
		for(var/datum/loadout_item/item as anything in category.associated_items)
			if(!item.donator_only && !item.nova_stars_only && !item.ckeywhitelist && !item.species_whitelist && item.has_worn_sprite() && !findtext("[item.item_path]", "random"))
				items += item.item_path
		TEST_ASSERT(length(items), "No eligible items to try in [category.type].")
		var/samples = min(3, length(items))
		for(var/index in 1 to samples)
			var/item_path = "[items[ceil(length(items) * index / samples)]]"
			changed[item_path] = json_encode(character_preview_walk(lists.dress_spare_body(item_path)))
	for(var/item_path, look in changed)
		SScharacter_preview.spare_body_look = null
		TEST_ASSERT(look == json_encode(character_preview_walk(lists.dress_spare_body(item_path))), "[item_path] looks different on a body that only changed its clothes.")
	TEST_ASSERT_EQUAL(json_encode(preferences.read_preference(loadout.type)), picked, "Trying items on changed the loadout.")

	lists.try_styles(list("styles" = list("No such item", "/obj/item/gun/energy/pulse", "/obj/item/soap", "[other_hat]")))
	SScharacter_preview.tries -= lists
	TEST_ASSERT_EQUAL(jointext(lists.wanted, ", "), "[other_hat]", "Something can be tried on that isn't worn, or isn't in the loadout.")
