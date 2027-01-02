/// Counts how often the window is asked to open. A mock client can't have one.
/datum/preferences/preferences_import_test/flavor_text_link
	var/opened = 0

/datum/preferences/preferences_import_test/flavor_text_link/ui_interact(mob/user, datum/tgui/ui)
	opened++

/// The link in the flavor text message opens character setup at the flavor text, once for each click.
/datum/unit_test/flavor_text_link
	/// Whether the config asked for flavor text before the test.
	var/configured
	/// How much the config asked for before the test.
	var/configured_length
	/// The player's settings.
	var/datum/preferences/preferences_import_test/flavor_text_link/preferences

/datum/unit_test/flavor_text_link/New()
	..()
	configured = CONFIG_GET(flag/min_flavor_text)
	configured_length = CONFIG_GET(number/flavor_text_character_requirement)
	CONFIG_SET(flag/min_flavor_text, TRUE)
	CONFIG_SET(number/flavor_text_character_requirement, 5)

/datum/unit_test/flavor_text_link/Destroy()
	CONFIG_SET(flag/min_flavor_text, configured)
	CONFIG_SET(number/flavor_text_character_requirement, configured_length)
	preferences?.parent?.mob = null
	preferences = null
	return ..()

/datum/unit_test/flavor_text_link/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/mob/dead/new_player/player = allocate(/mob/dead/new_player)
	preferences = allocate(/datum/preferences/preferences_import_test/flavor_text_link, mock_client)
	mock_client.prefs = preferences
	mock_client.mob = player

	var/datum/preference/flavor_text = GLOB.preference_entries[/datum/preference/text/flavor_text]
	preferences.update_preference(flavor_text, "12345")
	TEST_ASSERT(!preferences.needs_flavor_text(), "Exactly as much flavor text as needed is refused.")
	preferences.update_preference(flavor_text, "1234")
	TEST_ASSERT(preferences.needs_flavor_text(), "Too little flavor text is let through.")

	var/notice = preferences.flavor_text_notice()
	var/link_start = findtext(notice, "?") + 1
	var/href = copytext(notice, link_start, findtext(notice, "'", link_start))
	var/list/href_list = params2list(href)
	TEST_ASSERT_EQUAL(locate(href_list["src"]), preferences, "The link doesn't lead to the player's preferences.")

	var/datum/preference_middleware/show_setting/middleware = locate() in preferences.middleware
	preferences.current_window = PREFERENCE_TAB_GAME_PREFERENCES
	preferences.Topic(href, href_list)
	TEST_ASSERT(!preferences.opened, "Someone else's click opened the window.")

	usr = player
	for(var/click in 1 to 2)
		preferences.current_window = PREFERENCE_TAB_GAME_PREFERENCES
		preferences.Topic(href, href_list)
		TEST_ASSERT_EQUAL(preferences.opened, click, "Click [click] on the link didn't open the window.")
		TEST_ASSERT_EQUAL(preferences.current_window, PREFERENCE_TAB_CHARACTER_PREFERENCES, "Click [click] on the link opened another tab.")
		TEST_ASSERT_EQUAL(middleware.get_ui_data(player)["show_setting"], flavor_text.savefile_key, "Click [click] on the link doesn't go to the flavor text.")
		TEST_ASSERT(call(middleware, middleware.action_delegations["setting_shown"])(list(), player), "The page isn't told that the setting was cleared.")
		TEST_ASSERT_NULL(middleware.get_ui_data(player)["show_setting"], "The page is sent to the flavor text again after click [click].")
