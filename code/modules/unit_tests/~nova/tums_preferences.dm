/// Use the real in-memory save tree and UI actions without opening a native window.
/datum/tgui/tums_preferences
	/// Updates sent to this window
	var/updates = 0

/datum/tgui/tums_preferences/New(mob/user, datum/src_object)
	src.user = user
	src.src_object = src_object

/datum/tgui/tums_preferences/send_update(custom_data, force)
	updates++

/datum/tgui/tums_preferences/proc/change(tab, key, value, slot = 1)
	var/list/params = list("tab" = tab, "slot" = slot, "key" = key, "value" = value)
	if(tab == "local")
		params["helper"] = src_object.ui_data(user)["helper"]
	return src_object.ui_act("change", params, src)

/datum/erp_belly_prefshelper/tums_test
	/// Response to the local settings prompt
	var/sync = FALSE
	/// Switch slots while waiting for a response
	var/change_slot = FALSE
	/// Color supplied to the picker
	var/initial_color

/datum/erp_belly_prefshelper/tums_test/pick_color(mob/user, current_color)
	initial_color = current_color
	if(change_slot)
		user.mock_client.prefs.default_slot++
	return "#123456"

/datum/erp_belly_prefshelper/tums_test/confirm_sync(mob/user)
	if(change_slot)
		user.mock_client.prefs.default_slot++
	return sync

/atom/movable/screen/map_view/char_preview/tums_test
	/// Character preview updates
	var/rebuilds = 0

/atom/movable/screen/map_view/char_preview/tums_test/update_body(catching_up = FALSE)
	rebuilds++

/datum/preferences/preferences_import_test/tums
	/// Whole preference saves
	var/saves = 0
	/// Viewer refresh requests
	var/visibility_checks = 0

/datum/preferences/preferences_import_test/tums/save_preferences()
	saves++
	return ..()

/datum/preferences/preferences_import_test/tums/refresh_belly_visibility()
	visibility_checks++

/// Lobby and live edits share one window. They must never write to the other scope by accident.
/datum/unit_test/tums_preferences
	parent_type = /datum/unit_test/mock_player_preferences

/datum/unit_test/tums_preferences/Run()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human/consistent)
	var/datum/preferences/preferences_import_test/tums/prefs = create_preferences(user, /datum/preferences/preferences_import_test/tums)
	var/datum/erp_belly_prefshelper/tums_test/menu = allocate(/datum/erp_belly_prefshelper/tums_test)
	var/datum/tgui/tums_preferences/ui = allocate(/datum/tgui/tums_preferences, user, menu)
	var/datum/preference/master = GLOB.preference_entries[/datum/preference/toggle/erp/belly_master]
	var/datum/preference/erp = GLOB.preference_entries[/datum/preference/toggle/master_erp_preferences]
	prefs.write_preference(erp, TRUE)
	prefs.write_preference(master, TRUE)
	if(CONFIG_GET(flag/disable_erp_preferences) || CONFIG_GET(flag/disable_tums_preferences))
		TEST_ASSERT_EQUAL(menu.ui_status(user), UI_CLOSE, "Configuration must disable the editor.")
		return
	TEST_ASSERT_EQUAL(menu.ui_status(user), UI_INTERACTIVE, "Both master switches should enable the editor.")
	var/atom/movable/screen/map_view/char_preview/tums_test/preview = allocate(/atom/movable/screen/map_view/char_preview/tums_test, null, null, prefs)
	prefs.character_preview_view = preview
	prefs.saves = 0
	prefs.all_quirks = list(/datum/quirk/belly::name)
	var/list/data = menu.ui_data(user)
	TEST_ASSERT_EQUAL(data["tab"], "character", "Without a live helper, the first edit must target saved preferences.")
	var/list/options = menu.ui_static_data(user)
	TEST_ASSERT_NULL(options["tab"], "Personal tabs must stay out of TGUI shared state.")
	TEST_ASSERT_EQUAL(options["modifier"]["step"], /datum/preference/numeric/erp_bellyquirk_sizemod::step, "Slider precision disagrees with saved settings.")
	TEST_ASSERT(!ui.change("character", "erp_bellyquirk_sizemod", 0), "A personal edit requested a broadcast to every user.")
	TEST_ASSERT_EQUAL(ui.updates, 1, "The editing user should receive one update.")
	ui.change("character", "erp_bellyquirk_sizemod_audio", 0)
	ui.change("character", "erp_bellyquirk_sizemod_nutrition", 0)
	ui.change("character", "erp_bellyquirk_size_endo", 0)
	ui.change("character", "erp_bellyquirk_size_full", 1000)
	ui.change("character", "erp_bellyquirk_size_full", 3000, 2)
	ui.change("character", "erp_bellyquirk_size_full", 10001)
	ui.change("character", "erp_bellyquirk_size_full", list(3))
	data = menu.ui_data(user)
	for(var/field in list("sizemod", "sizemod_audio", "sizemod_nutrition", "endo_size"))
		TEST_ASSERT_EQUAL(data[field], 0, "A saved zero for [field] displayed a non-zero default.")
	TEST_ASSERT_EQUAL(data["base_size_full"], 1000, "A stale slot or invalid value overwrote the current character.")
	TEST_ASSERT_EQUAL(data["sprite_size"], 0, "The readout ignored a zero visual multiplier.")
	TEST_ASSERT_NULL(data["nutrition"], "A zero multiplier cannot produce a nutrition estimate.")
	TEST_ASSERT_EQUAL(preview.rebuilds, 2, "Only the visual multiplier and full size should refresh the preview.")
	var/list/saved = prefs.savefile.get_entry("character1")
	TEST_ASSERT_EQUAL(saved["erp_bellyquirk_size_endo"], 0, "The guest size was not written to the selected character.")
	TEST_ASSERT_EQUAL(prefs.saves, 0, "An individual edit flushed the whole save.")
	menu.ui_close(user)
	TEST_ASSERT_EQUAL(prefs.saves, 1, "Standalone edits should flush together on close.")

	for(var/preference_type in menu.belly_fields)
		prefs.value_cache -= preference_type
	var/datum/quirk/belly/quirk = allocate(/datum/quirk/belly)
	quirk.add_to_holder(user, client_source = user.mock_client)
	var/obj/item/belly_function/belly = quirk.the_bwelly
	TEST_ASSERT_EQUAL(belly.endo_size, 0, "A saved zero was lost on spawn.")
	menu.ui_act("setTab", list("tab" = "local"), ui)
	menu.ui_act("change", list("tab" = "local", "slot" = 1, "helper" = "old_body", "key" = "erp_bellyquirk_sizemod", "value" = 5), ui)
	TEST_ASSERT_EQUAL(belly.sizemod, 0, "An edit from a previous body affected the new helper.")
	ui.change("local", "erp_bellyquirk_sizemod", 4)
	ui.change("local", "erp_bellyquirk_sizemod", -1)
	ui.change("local", "erp_bellyquirk_sizemod", 11)
	ui.change("local", "erp_bellyquirk_layer_mode", "invalid")
	ui.change("local", "erp_bellyquirk_pred", "invalid")
	ui.change("local", "erp_belly_vore_prey", "Always")
	ui.change("character", "erp_bellyquirk_sizemod", 6)
	ui.change("local", "erp_belly_maxsize", 0)
	TEST_ASSERT_EQUAL(belly.sizemod, 4, "A bad or stale request changed the local visual multiplier.")
	TEST_ASSERT_EQUAL(belly.layer_mode, "Standard", "An unknown layer reached the live helper.")
	TEST_ASSERT_EQUAL(belly.pred_mode, "Never", "An unknown consent mode reached the live helper.")
	TEST_ASSERT_EQUAL(prefs.read_preference(/datum/preference/choiced/erp_vore_prey_pref), "Never", "Local controls wrote saved prey consent.")
	TEST_ASSERT_EQUAL(prefs.read_preference(/datum/preference/numeric/erp_bellyquirk_sizemod), 0, "Local edits changed the saved multiplier.")
	TEST_ASSERT_EQUAL(prefs.read_preference(/datum/preference/numeric/erp_belly_maxsize), 3, "Local edits changed the viewer limit.")
	belly.color = COLOR_WHITE
	TEST_ASSERT_EQUAL(menu.ui_data(user)["color"], COLOR_WHITE, "White must not disappear from the editor.")
	ui.change("local", "erp_bellyquirk_color")
	TEST_ASSERT_EQUAL(menu.initial_color, COLOR_WHITE, "The picker received null for white.")
	belly.color = "#abcdef"
	ui.change("local", "erp_bellyquirk_color")
	TEST_ASSERT_EQUAL(menu.initial_color, "#abcdef", "The local picker started from the saved color.")
	TEST_ASSERT_EQUAL(belly.color, "#123456", "The selected local color was lost.")
	var/mob/living/carbon/human/other = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/second = allocate(/mob/living/carbon/human/consistent)
	ui.change("local", "erp_bellyquirk_pred", "Always")
	TEST_ASSERT(belly.do_nom(other, user) && belly.do_nom(second, user), "The host fixture needs two guests.")
	ui.change("local", "erp_bellyquirk_pred", "Never")
	TEST_ASSERT(other.loc == user.loc && second.loc == user.loc, "Withdrawing host consent did not release all guests.")
	menu.ui_close(user)
	TEST_ASSERT_EQUAL(prefs.saves, 1, "Local edits triggered a disk save.")
	TEST_ASSERT_EQUAL(preview.rebuilds, 2, "Local edits rebuilt the saved character preview.")

	menu.ui_act("setTab", list("tab" = "character"), ui)
	ui.change("character", "erp_bellyquirk_sizemod", 1)
	TEST_ASSERT_EQUAL(belly.sizemod, 4, "Declining synchronization changed the current body.")
	menu.sync = TRUE
	ui.change("character", "erp_bellyquirk_sizemod", 2)
	TEST_ASSERT_EQUAL(belly.sizemod, 2, "Confirmed synchronization missed the current body.")
	menu.change_slot = TRUE
	ui.change("character", "erp_bellyquirk_sizemod", 3)
	prefs.default_slot = 1
	TEST_ASSERT_EQUAL(belly.sizemod, 2, "A stale sync confirmation affected the current body.")
	var/old_color = prefs.read_preference(/datum/preference/color/erp_bellyquirk_color)
	ui.change("character", "erp_bellyquirk_color")
	prefs.default_slot = 1
	menu.change_slot = FALSE
	TEST_ASSERT_EQUAL(prefs.read_preference(/datum/preference/color/erp_bellyquirk_color), old_color, "A late picker response overwrote character color.")
	TEST_ASSERT_EQUAL(belly.color, "#123456", "A late picker response changed the live helper.")

	var/previous_rebuilds = preview.rebuilds
	menu.ui_act("setTab", list("tab" = "global"), ui)
	ui.change("global", "erp_belly_base")
	ui.change("global", "erp_belly_maxsize", 0)
	ui.change("global", "erp_belly_sound_gurgles")
	ui.change("global", "erp_bellyquirk_maxsize", 0)
	ui.change("global", "master_erp_pref")
	data = menu.ui_data(user)
	TEST_ASSERT(data["global_belly_visibility"] && data["global_sound_gurgles"], "Viewer choices were lost.")
	TEST_ASSERT_EQUAL(data["global_maxsize"], 0, "A viewer cannot set a zero size limit.")
	TEST_ASSERT_EQUAL(belly.maxsize, 16, "Viewer edits changed the wearer's maximum.")
	TEST_ASSERT_EQUAL(prefs.visibility_checks, 2, "Only visibility and the size cap should recheck appearances.")
	TEST_ASSERT_EQUAL(preview.rebuilds, previous_rebuilds, "Viewer edits rebuilt the character preview.")

	var/obj/item/belly_function/host = allocate(/obj/item/belly_function, other)
	menu.ui_act("setTab", list("tab" = "character"), ui)
	ui.change("character", "erp_belly_vore_prey", "Always")
	TEST_ASSERT(host.do_nom(user, other), "Guest fixture did not enter.")
	prefs.update_preference(GLOB.preference_entries[/datum/preference/choiced/erp_vore_prey_pref], "Never")
	TEST_ASSERT_EQUAL(user.loc, other.loc, "Withdrawing prey consent did not release the player.")
	ui.change("character", "erp_belly_vore_prey", "Always")
	TEST_ASSERT(host.do_nom(user, other), "Guest fixture did not re-enter.")
	prefs.update_preference(master, FALSE)
	TEST_ASSERT_EQUAL(preview.rebuilds, previous_rebuilds + 1, "Opt-out left an obsolete sprite in character setup.")
	TEST_ASSERT_EQUAL(user.loc, other.loc, "The belly master opt-out must release an active guest.")
	TEST_ASSERT_EQUAL(menu.ui_status(user), UI_CLOSE, "The editor stayed active after opt-out.")
	TEST_ASSERT_EQUAL(prefs.read_preference(/datum/preference/toggle/erp/belly), TRUE, "The master switch rewrote a viewer preference.")
	prefs.update_preference(master, TRUE)
	TEST_ASSERT_EQUAL(prefs.visibility_checks, 4, "Each belly master toggle should recheck visibility once.")
	TEST_ASSERT_EQUAL(preview.rebuilds, previous_rebuilds + 2, "Opting back in should refresh the preview once.")
	TEST_ASSERT_EQUAL(belly.lastuser, user, "Opting back in did not restore the live helper.")
	prefs.update_preference(erp, FALSE)
	TEST_ASSERT_EQUAL(prefs.visibility_checks, 4, "The ERP master already refreshes character visibility.")
	TEST_ASSERT_EQUAL(menu.ui_status(user), UI_CLOSE, "A cached belly switch overrode ERP opt-out.")
	TEST_ASSERT_NULL(belly.lastuser, "The ERP master opt-out left a live helper active.")

/// Changing slots replaces guest consent, while local host settings belong to the current body.
/datum/unit_test/tums_preferences_slot_change
	parent_type = /datum/unit_test/mock_player_preferences

/datum/unit_test/tums_preferences_slot_change/Run()
	if(CONFIG_GET(flag/disable_erp_preferences) || CONFIG_GET(flag/disable_tums_preferences))
		return
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/other = allocate(/mob/living/carbon/human/consistent)
	var/datum/preferences/preferences_import_test/tums/prefs = create_preferences(user, /datum/preferences/preferences_import_test/tums)
	prefs.character_preview_view = allocate(/atom/movable/screen/map_view/char_preview/tums_test, null, null, prefs)
	prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/master_erp_preferences], TRUE)
	prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp/belly_master], TRUE)
	prefs.write_preference(GLOB.preference_entries[/datum/preference/choiced/erp_vore_prey_pref], "Always")
	prefs.all_quirks = list(/datum/quirk/belly::name)
	prefs.save_character()
	var/list/second_slot = deep_copy_list(prefs.savefile.get_entry("character1"))
	second_slot["erp_belly_vore_prey"] = "Never"
	second_slot["erp_bellyquirk_pred"] = "Never"
	prefs.savefile.set_entry("character2", second_slot)

	var/datum/quirk/belly/quirk = allocate(/datum/quirk/belly)
	quirk.add_to_holder(user, client_source = user.mock_client)
	quirk.the_bwelly.pred_mode = "Query"
	var/obj/item/belly_function/host = allocate(/obj/item/belly_function, other)
	TEST_ASSERT(host.do_nom(user, other), "The guest could not enter before switching slots.")
	var/datum/tgui/tums_preferences/ui = allocate(/datum/tgui/tums_preferences, user, GLOB.erp_belly_prefshelper)
	var/datum/tgui/tums_preferences/unrelated = allocate(/datum/tgui/tums_preferences, other, GLOB.erp_belly_prefshelper)
	SStgui.on_open(ui)
	SStgui.on_open(unrelated)
	prefs.switch_to_slot(2)
	SStgui.on_close(ui)
	SStgui.on_close(unrelated)
	TEST_ASSERT_EQUAL(prefs.default_slot, 2, "The fixture did not switch character slots.")
	TEST_ASSERT_EQUAL(user.loc, other.loc, "Switching to a character with Never left an active guest inside.")
	TEST_ASSERT_EQUAL(quirk.the_bwelly.pred_mode, "Query", "Changing character slots overwrote the current body's local host setting.")
	TEST_ASSERT_EQUAL(ui.updates, 1, "The open editor did not refresh the selected character.")
	TEST_ASSERT_EQUAL(unrelated.updates, 0, "Switching slots refreshed an unrelated player's editor.")

/// Loading while disabled must not cache a different choice than the one the player saved.
/datum/unit_test/tums_preferences_cold_load
	parent_type = /datum/unit_test/mock_player_preferences

/datum/unit_test/tums_preferences_cold_load/Run()
	if(CONFIG_GET(flag/disable_erp_preferences) || CONFIG_GET(flag/disable_tums_preferences))
		return
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human/consistent)
	var/datum/preferences/preferences_import_test/tums/prefs = create_preferences(user, /datum/preferences/preferences_import_test/tums)
	var/datum/erp_belly_prefshelper/tums_test/menu = allocate(/datum/erp_belly_prefshelper/tums_test)
	var/datum/tgui/tums_preferences/ui = allocate(/datum/tgui/tums_preferences, user, menu)
	var/datum/preference/master = GLOB.preference_entries[/datum/preference/toggle/erp/belly_master]
	var/datum/preference/erp = GLOB.preference_entries[/datum/preference/toggle/master_erp_preferences]
	var/list/saved = prefs.savefile.get_entry("character1")
	saved["all_quirks"] = list(/datum/quirk/belly::name)
	saved["erp_bellyquirk_pred"] = "Query"
	saved["erp_bellyquirk_layer_mode"] = "Beneath Undersuit"
	prefs.savefile.set_entry("erp_belly_base", TRUE)
	prefs.savefile.set_entry("erp_belly_sound_gurgles", TRUE)

	for(var/datum/preference/disabled as anything in list(master, erp))
		saved["erp_belly_vore_prey"] = "Always"
		prefs.savefile.set_entry(master.savefile_key, disabled != master)
		prefs.savefile.set_entry(erp.savefile_key, disabled != erp)
		prefs.value_cache = list()
		TEST_ASSERT(prefs.load_character(1), "Could not load a character with [disabled.savefile_key] off.")
		TEST_ASSERT_EQUAL(menu.ui_status(user), UI_CLOSE, "Saved preferences overrode [disabled.savefile_key].")
		TEST_ASSERT(prefs.read_preference(/datum/preference/toggle/erp/belly), "Loading while disabled masked viewer visibility.")
		TEST_ASSERT(prefs.read_preference(/datum/preference/toggle/erp/belly/sound_gurgles), "Loading while disabled masked viewer sounds.")

		prefs.update_preference(disabled, TRUE)
		TEST_ASSERT_EQUAL(menu.ui_status(user), UI_INTERACTIVE, "Re-enabling [disabled.savefile_key] lost the other switch.")
		var/list/data = menu.ui_data(user)
		TEST_ASSERT_EQUAL(data["prey_mode"], "Always", "The editor masked saved guest consent.")
		TEST_ASSERT_EQUAL(data["pred_mode"], "Query", "The editor masked saved host consent.")
		TEST_ASSERT_EQUAL(data["layer_mode"], "Beneath Undersuit", "The editor masked the saved layer.")
		ui.change("character", "erp_belly_vore_prey", "Never")
		menu.ui_close(user)
		TEST_ASSERT(prefs.load_character(1), "Could not reload the edited character.")
		TEST_ASSERT_EQUAL(prefs.read_preference(/datum/preference/choiced/erp_vore_prey_pref), "Never", "Reloading restored withdrawn consent.")
