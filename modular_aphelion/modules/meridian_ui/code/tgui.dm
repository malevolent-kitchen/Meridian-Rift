/// Refresh presentation without asking the source object to produce UI data.
/datum/tgui/proc/send_config_update()
	if(!user.client || closing || !window)
		return FALSE
	window.send_message("update", list("config" = get_config()))
	return TRUE

/datum/tgui/get_config()
	. = ..()
	.["meridianTheme"] = user.client.prefs.read_preference(/datum/preference/choiced/meridian_theme)

/datum/tgui/on_message(type, list/payload, list/href_list)
	if(type == "setMeridianTheme")
		if(!user.client?.set_meridian_theme(payload?["theme"]))
			send_config_update()
		return TRUE
	return ..()

/// Every window also gets the art of its player's theme that isn't in tgui's bundle (art_stylesheet.dm), arrived before
/// the window draws, as tgui's own assets are.
/datum/tgui/send_assets()
	. = ..()
	if(!validate_window())
		return
	if(window.send_asset(meridian_theme_art(user.client.prefs.read_preference(/datum/preference/choiced/meridian_theme))))
		window.client?.browse_queue_flush()

/// The lobby gets the art of its player's theme that isn't in its bundle (art_stylesheet.dm) once it has started.
/datum/lobby_menu/initialize_browser()
	. = ..()
	deliver_meridian_theme_art(client, client?.prefs?.read_preference(/datum/preference/choiced/meridian_theme))
