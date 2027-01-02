/datum/preferences
	/// The savefile key of the setting that character setup should go to, until the page says it's there.
	var/setting_to_show

/// Whether this character's flavor text is too short to join the round.
/datum/preferences/proc/needs_flavor_text()
	return CONFIG_GET(flag/min_flavor_text) && length_char(read_preference(/datum/preference/text/flavor_text)) < CONFIG_GET(number/flavor_text_character_requirement)

/// Returns TRUE if the flavor text is too short to join the round. Also tells the player, with a link to where they write it.
/datum/preferences/proc/flavor_text_stops(mob/user)
	if(!needs_flavor_text())
		return FALSE
	to_chat(user, flavor_text_notice())
	return TRUE

/// What a player with too little flavor text is told.
/datum/preferences/proc/flavor_text_notice()
	var/written = length_char(read_preference(/datum/preference/text/flavor_text))
	return span_notice("You need at least [CONFIG_GET(number/flavor_text_character_requirement)] characters of flavor text to join the round. You have [written]. <a href='byond://?src=[REF(src)];open_flavor_text=1'>Write your flavor text</a>")

/datum/preferences/Topic(href, list/href_list)
	. = ..()
	if(. || !href_list["open_flavor_text"] || usr != parent?.mob)
		return
	setting_to_show = /datum/preference/text/flavor_text::savefile_key
	current_window = PREFERENCE_TAB_CHARACTER_PREFERENCES
	update_static_data(usr)
	ui_interact(usr)
	return TRUE

/// Sends the page the setting to go to, until the page answers that it's there.
/datum/preference_middleware/show_setting
	action_delegations = list(
		"setting_shown" = PROC_REF(setting_shown),
	)

/datum/preference_middleware/show_setting/get_ui_data(mob/user)
	return list("show_setting" = preferences.setting_to_show)

/// The page is there. The update this asks for takes the setting off the page, so it can't go there again by itself.
/datum/preference_middleware/show_setting/proc/setting_shown(list/params, mob/user)
	preferences.setting_to_show = null
	return TRUE
