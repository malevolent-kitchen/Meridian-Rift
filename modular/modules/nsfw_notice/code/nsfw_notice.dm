/**
 * Returns TRUE if the NSFW notice blocks this click in the lobby. Also tells the page to open or close the notice.
 *
 * Arguments:
 * - click: The message from the page. If the player pressed I ACKNOWLEDGE, it's the blocked click again, with their
 *   checkboxes in `nsfwChoices`.
 */
/datum/lobby_menu/proc/nsfw_notice_stops(list/click)
	if(!(click["action"] in list("ready_toggle", "join", "observe")))
		return FALSE
	// The whitelist check before this can sleep, so the player may have left
	var/datum/preferences/preferences = client?.prefs
	if(!preferences)
		return TRUE
	var/due = preferences.needs_nsfw_notice()
	var/list/choices = click["nsfwChoices"]
	if(!islist(choices))
		if(due)
			send_update(list("nsfwNotice" = list("click" = click, "options" = preferences.nsfw_notice_options())))
		return due
	if(due)
		preferences.acknowledge_nsfw_notice(choices)
	send_update(list("nsfwNotice" = null))
	// If it wasn't due, this is a double click on I ACKNOWLEDGE, or the server just turned ERP off.
	// We block that click, because a second READY would unready the player
	return !due

/// Whether this player still has to acknowledge the NSFW notice before joining.
/datum/preferences/proc/needs_nsfw_notice()
	return !CONFIG_GET(flag/disable_erp_preferences) && !savefile.get_entry(NSFW_NOTICE_KEY)

/// Returns the checkboxes of the NSFW notice, as savefile key -> whether it starts checked.
/datum/preferences/proc/nsfw_notice_options()
	. = list()
	.[/datum/preference/toggle/master_erp_preferences::savefile_key] = read_preference(/datum/preference/toggle/master_erp_preferences)
	for(var/datum/preference/toggle/character_overlay/shown as anything in subtypesof(/datum/preference/toggle/character_overlay))
		.[shown::savefile_key] = read_preference(shown)

/**
 * Saves what the player chose in the NSFW notice, and that they acknowledged it.
 *
 * Arguments:
 * - choices: Savefile key -> whether its checkbox is checked. Keys that aren't in the notice are ignored.
 */
/datum/preferences/proc/acknowledge_nsfw_notice(list/choices)
	var/erp_key = /datum/preference/toggle/master_erp_preferences::savefile_key
	// The rest does nothing while ERP is off, so we leave it as it was saved
	for(var/savefile_key in choices[erp_key] ? nsfw_notice_options() : list(erp_key))
		update_preference(GLOB.preference_entries_by_key[savefile_key], choices[savefile_key])
	savefile.set_entry(NSFW_NOTICE_KEY, TRUE)
	save_preferences()
	SStgui.update_uis(src)
