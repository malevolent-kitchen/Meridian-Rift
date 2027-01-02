/// Character setup has the account settings it shows beside the character's, and the ERP switch takes effect at once.
/datum/unit_test/account_settings

/datum/unit_test/account_settings/Run()
	if(CONFIG_GET(flag/disable_erp_preferences))
		TEST_NOTICE(src, "The config disables the ERP settings.")
		return
	var/shown = 0
	for(var/datum/preference/setting as anything in get_preferences_on_page(PREFERENCE_TAB_CHARACTER_PREFERENCES))
		if(setting.category != PREFERENCE_CATEGORY_GAME_PREFERENCES)
			continue
		shown++
		TEST_ASSERT(setting.should_show_on_page(PREFERENCE_TAB_GAME_PREFERENCES), "[setting.type] isn't on the game preferences page.")
	TEST_ASSERT(shown, "Character setup has no account settings.")

	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	mock_client.prefs = preferences
	preferences.current_window = PREFERENCE_TAB_CHARACTER_PREFERENCES
	var/datum/preference/erp_switch = GLOB.preference_entries[/datum/preference/toggle/master_erp_preferences]
	var/datum/preference/interactions = GLOB.preference_entries[/datum/preference/toggle/erp]
	var/datum/preference/status = GLOB.preference_entries[/datum/preference/choiced/erp_status]
	var/list/sent = settings_sent(preferences)
	TEST_ASSERT((erp_switch in sent) && (interactions in sent), "The character page doesn't get the ERP settings.")

	// Neither is saved yet when the switch goes off.
	TEST_ASSERT(preferences.update_preference(interactions, TRUE), "Could not turn on interactions.")
	TEST_ASSERT(preferences.update_preference(status, "Yes"), "Could not set the status.")
	TEST_ASSERT(preferences.update_preference(erp_switch, FALSE), "Could not turn ERP off.")
	TEST_ASSERT(!preferences.read_preference(interactions.type), "Interactions still work with ERP off.")
	TEST_ASSERT_EQUAL(preferences.read_preference(status.type), "No", "The status still shows with ERP off.")
	TEST_ASSERT_EQUAL(length(settings_sent(preferences)), 2, "With ERP off, more is sent than its switch and the directory's.")

	TEST_ASSERT(preferences.update_preference(erp_switch, TRUE), "Could not turn ERP back on.")
	TEST_ASSERT(preferences.read_preference(interactions.type), "Turning ERP off lost the choice of interactions.")
	TEST_ASSERT_EQUAL(preferences.read_preference(status.type), "Yes", "Turning ERP off lost the status.")

/// The account settings that go to the character page. Asked for on their own, as some others on it need a real client.
/datum/unit_test/account_settings/proc/settings_sent(datum/preferences/preferences)
	. = list()
	for(var/datum/preference/setting as anything in get_preferences_on_page(PREFERENCE_TAB_CHARACTER_PREFERENCES))
		if(setting.category == PREFERENCE_CATEGORY_GAME_PREFERENCES && setting.is_accessible(preferences))
			. += setting

/// With ERP off, a player spawns without the ERP quirks and loadout items they picked. They get them again once it's on.
/datum/unit_test/erp_switch_spawn/Run()
	if(CONFIG_GET(flag/disable_erp_preferences) || CONFIG_GET(flag/disable_lewd_items))
		TEST_NOTICE(src, "The config disables ERP or its items.")
		return
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	mock_client.prefs = preferences
	preferences.all_quirks = list(/datum/quirk/masochism::name)
	// One goes in the ERP box, the other is worn
	var/list/items = list(/datum/loadout_item/erp/magic_wand::item_path, /datum/loadout_item/under/bunny/black::item_path)
	var/list/loadout = list()
	for(var/item_path in items)
		loadout[item_path] = list()
	var/index = preferences.read_preference(/datum/preference/loadout_index)
	TEST_ASSERT(preferences.write_preference(GLOB.preference_entries[/datum/preference/loadout], list("[index]" = loadout)), "Could not pick the loadout.")

	for(var/erp_on in list(FALSE, TRUE))
		TEST_ASSERT(preferences.update_preference(GLOB.preference_entries[/datum/preference/toggle/master_erp_preferences], erp_on), "Could not turn ERP [erp_on ? "on" : "off"].")
		var/mob/living/carbon/human/body = allocate(/mob/living/carbon/human/consistent)
		SSquirks.AssignQuirks(body, mock_client)
		body.equip_outfit_and_loadout(new /datum/outfit/job/assistant, preferences)
		TEST_ASSERT_EQUAL(body.has_quirk(/datum/quirk/masochism), erp_on, "With ERP [erp_on ? "on" : "off"], the ERP quirk is wrong.")
		var/list/spawned = body.loc.get_all_contents()
		for(var/item_path in items)
			TEST_ASSERT_EQUAL(!!(locate(item_path) in spawned), erp_on, "With ERP [erp_on ? "on" : "off"], [item_path] is wrong.")
