/// A lobby menu that records its messages instead of sending them.
/datum/lobby_menu/nsfw_notice_test
	/// Every state message since the last click().
	var/list/updates = list()

/datum/lobby_menu/nsfw_notice_test/New()
	return

/datum/lobby_menu/nsfw_notice_test/send_update(list/data)
	updates += list(data)

/datum/client_interface/nsfw_notice_test
	/// The lobby menu reads this from every client.
	var/interviewee = FALSE

/// A new player that only counts its OBSERVE clicks, and never becomes a ghost.
/mob/dead/new_player/nsfw_notice_test
	/// How many OBSERVE clicks the notice let through since the last click().
	var/observed = 0

/mob/dead/new_player/nsfw_notice_test/make_me_an_observer()
	observed++
	return FALSE

/// Skips the settings page, because some settings on it need a real client.
/datum/preferences/preferences_import_test/nsfw_notice/compile_character_preferences(mob/user)
	return list()

/// A new player in the lobby of a server that allows ERP.
/datum/unit_test/nsfw_notice
	abstract_type = /datum/unit_test/nsfw_notice
	/// Whether the config had ERP disabled before the test.
	var/configured
	/// The player's settings.
	var/datum/preferences/preferences
	/// The player's lobby menu.
	var/datum/lobby_menu/nsfw_notice_test/lobby
	/// The player.
	var/mob/dead/new_player/nsfw_notice_test/player

/datum/unit_test/nsfw_notice/New()
	..()
	configured = CONFIG_GET(flag/disable_erp_preferences)
	CONFIG_SET(flag/disable_erp_preferences, FALSE)
	var/datum/client_interface/nsfw_notice_test/mock_client = allocate(/datum/client_interface/nsfw_notice_test)
	preferences = allocate(/datum/preferences/preferences_import_test/nsfw_notice, mock_client)
	player = allocate(/mob/dead/new_player/nsfw_notice_test)
	lobby = allocate(/datum/lobby_menu/nsfw_notice_test)
	mock_client.prefs = preferences
	mock_client.mob = player
	lobby.client = mock_client

/datum/unit_test/nsfw_notice/Destroy()
	CONFIG_SET(flag/disable_erp_preferences, configured)
	var/datum/client_interface/mock_client = preferences.parent
	mock_client.mob = null
	preferences = null
	lobby = null
	player = null
	return ..()

/**
 * Clicks a button of the lobby.
 *
 * Arguments:
 * - action: The button's action.
 * - choices: What's checked in the notice, or null for a click that doesn't come from the notice.
 */
/datum/unit_test/nsfw_notice/proc/click(action, choices)
	lobby.updates.Cut()
	player.observed = 0
	var/list/message = list("action" = action)
	if(!isnull(choices))
		message["nsfwChoices"] = choices
	lobby.on_message("action", message)

/// Returns the notice the last click was answered with, or null.
/datum/unit_test/nsfw_notice/proc/notice()
	return length(lobby.updates) ? lobby.updates[1]["nsfwNotice"] : null

/// Whether the last click closed the notice and did nothing else.
/datum/unit_test/nsfw_notice/proc/taken_away()
	return !player.observed && length(lobby.updates) == 1 && ("nsfwNotice" in lobby.updates[1]) && !notice()

/**
 * Sets one of the player's settings.
 *
 * Arguments:
 * - preference_type: The setting's type.
 * - value: What to set it to.
 */
/datum/unit_test/nsfw_notice/proc/set_preference(preference_type, value)
	TEST_ASSERT(preferences.update_preference(GLOB.preference_entries[preference_type], value), "Could not set [preference_type].")

/// A new player who tries to join gets the notice instead. Other buttons still work.
/datum/unit_test/nsfw_notice/new_player/Run()
	for(var/action in list("ready_toggle", "join", "observe"))
		click(action)
		TEST_ASSERT(!player.observed, "A new player observes without the notice.")
		TEST_ASSERT_EQUAL(json_encode(notice()?["click"]), json_encode(list("action" = action)), "The notice for [action] has another click.")
	TEST_ASSERT(!lobby.nsfw_notice_stops(list("action" = "character_setup")), "The notice stops character setup.")

/// Acknowledging saves the choices and lets that one click through. The notice doesn't come back.
/datum/unit_test/nsfw_notice/acknowledge/Run()
	click("observe", list("show_breasts_overlay" = TRUE, "show_bulges_overlay" = TRUE, "master_erp_pref" = TRUE))
	TEST_ASSERT_EQUAL(player.observed, 1, "The click didn't go on after I ACKNOWLEDGE.")
	TEST_ASSERT(("nsfwNotice" in lobby.updates[1]) && !notice(), "The notice stays open after I ACKNOWLEDGE.")
	var/hidden = HIDE_DRAWN_ALL & ~(HIDE_DRAWN_BREASTS | HIDE_DRAWN_CLIMAX)
	for(var/source in list("kept", "saved"))
		TEST_ASSERT(preferences.read_preference(/datum/preference/toggle/master_erp_preferences), "The ERP switch is off in the [source] settings.")
		TEST_ASSERT(!preferences.read_preference(/datum/preference/toggle/erp), "The notice turned ERP interactions on in the [source] settings.")
		TEST_ASSERT_EQUAL(preferences.hidden_character_parts(), hidden, "The [source] settings show other parts than the ticked ones, or bulges without penises.")
		preferences.value_cache = list()

	click("observe", list("show_penis_overlay" = TRUE))
	TEST_ASSERT(taken_away(), "The second click on I ACKNOWLEDGE went through.")
	TEST_ASSERT_EQUAL(preferences.hidden_character_parts(), hidden, "The second click on I ACKNOWLEDGE changed the settings.")
	click("observe")
	TEST_ASSERT(player.observed && !length(lobby.updates), "The notice came back.")

/// Acknowledging with ENABLE ERP unchecked only turns the ERP switch off, whatever else is checked. The rest stays saved.
/datum/unit_test/nsfw_notice/erp_unchecked/Run()
	set_preference(/datum/preference/toggle/master_erp_preferences, TRUE)
	set_preference(/datum/preference/toggle/erp, TRUE)
	set_preference(/datum/preference/toggle/character_overlay/butt, FALSE)
	click("observe")
	var/list/options = notice()["options"]
	TEST_ASSERT(options["master_erp_pref"] && options["show_breasts_overlay"] && !options["show_butt_overlay"], "The notice doesn't start with the player's settings.")

	click("observe", list("master_erp_pref" = FALSE, "show_butt_overlay" = TRUE))
	TEST_ASSERT(player.observed, "Acknowledging with ERP unchecked doesn't let the player in.")
	preferences.value_cache = list()
	TEST_ASSERT(!preferences.read_preference(/datum/preference/toggle/master_erp_preferences), "The ERP switch stayed on.")
	TEST_ASSERT_EQUAL(preferences.hidden_character_parts(), HIDE_DRAWN_ALL, "A part is shown with ERP unchecked.")

	set_preference(/datum/preference/toggle/master_erp_preferences, TRUE)
	TEST_ASSERT(preferences.read_preference(/datum/preference/toggle/erp), "Unchecking ERP turned ERP interactions off.")
	TEST_ASSERT_EQUAL(preferences.hidden_character_parts(), HIDE_DRAWN_BUTT, "Unchecking ERP changed which parts are shown.")

/// There's no notice while the server has ERP off, and joining then doesn't count as acknowledging it.
/datum/unit_test/nsfw_notice/erp_disabled/Run()
	CONFIG_SET(flag/disable_erp_preferences, TRUE)
	click("observe")
	TEST_ASSERT(player.observed && !length(lobby.updates), "The notice shows on a server without ERP.")
	click("observe", list("master_erp_pref" = TRUE))
	TEST_ASSERT(taken_away(), "An open notice stays when the server turns ERP off.")
	CONFIG_SET(flag/disable_erp_preferences, FALSE)
	TEST_ASSERT(preferences.needs_nsfw_notice(), "A server without ERP acknowledged the notice.")

/// Aroused previews need the ERP switch. If the config turns ERP off and on again, players get their settings back.
/datum/unit_test/nsfw_notice/server_switch/Run()
	// Middleware data needs an open window
	QDEL_LIST(preferences.middleware)
	var/list/kept = list(/datum/preference/toggle/master_erp_preferences, /datum/preference/toggle/erp)
	set_preference(/datum/preference/toggle/master_erp_preferences, FALSE)
	TEST_ASSERT(!(PREVIEW_PREF_NAKED_AROUSED in preferences.ui_data(player)["preview_options"]), "An aroused preview is offered with ERP off.")
	for(var/preference_type in kept)
		set_preference(preference_type, TRUE)
	TEST_ASSERT(PREVIEW_PREF_NAKED_AROUSED in preferences.ui_data(player)["preview_options"], "No aroused preview is offered with ERP on.")

	// Neither setting is saved yet when the server turns ERP off
	CONFIG_SET(flag/disable_erp_preferences, TRUE)
	preferences.drop_erp_values()
	for(var/preference_type in kept)
		TEST_ASSERT(!preferences.read_preference(preference_type), "[preference_type] still reads as on.")
	preferences.save_preferences()
	CONFIG_SET(flag/disable_erp_preferences, FALSE)
	preferences.drop_erp_values()
	for(var/preference_type in kept)
		TEST_ASSERT(preferences.read_preference(preference_type), "The server turning ERP off lost [preference_type].")
