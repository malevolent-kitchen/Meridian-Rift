/datum/lobby_menu/initialize_browser()
	. = ..()
	deliver_meridian_theme_art(client, client?.prefs?.read_preference(/datum/preference/choiced/meridian_theme))
	send_title_screen_assets()
