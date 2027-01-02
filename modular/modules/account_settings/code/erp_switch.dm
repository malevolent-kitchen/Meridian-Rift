/datum/preference/toggle/master_erp_preferences/apply_to_client_updated(client/client, value)
	. = ..()
	client?.prefs?.reread_erp_settings()

/// Returns every setting that can read as off because the ERP switch is, the player's and the character's.
/datum/preferences/proc/get_erp_settings()
	var/static/list/settings
	if(settings)
		return settings
	settings = list()
	for(var/preference_type, entry in GLOB.preference_entries)
		var/datum/preference/setting = entry
		if(setting.category == PREFERENCE_CATEGORY_ERP || istype(setting, /datum/preference/toggle/erp) || istype(setting, /datum/preference/choiced/erp_sexuality))
			settings += preference_type
	return settings

/// Saves the unsaved choices of these settings, and drops their cached values so they're read from the save again.
/datum/preferences/proc/drop_cached_values(list/settings)
	// write_preference() can't save them here, because it saves them as off while ERP is off
	for(var/preference_type in (settings & recently_updated_keys))
		var/datum/preference/setting = GLOB.preference_entries[preference_type]
		setting.write(get_save_data_for_savefile_identifier(setting.savefile_identifier), value_cache[preference_type], src)
	recently_updated_keys -= settings
	value_cache -= settings

/// Reads the ERP settings again after the switch changed, as a value once read is kept.
/datum/preferences/proc/reread_erp_settings()
	var/list/settings = get_erp_settings()
	var/list/last_values = list()
	for(var/preference_type in settings)
		last_values[preference_type] = value_cache[preference_type]
	drop_cached_values(settings)

	for(var/preference_type, last_value in last_values)
		var/datum/preference/setting = GLOB.preference_entries[preference_type]
		if(setting.savefile_identifier != PREFERENCE_PLAYER)
			continue
		var/value = read_preference(preference_type)
		if(value != last_value)
			setting.apply_to_client_updated(parent, value)
	redraw_character_preview()

/// Whether this mob can get ERP quirks. It can't if its player, or the given one, has ERP off. The quirks they picked stay saved.
/mob/living/proc/can_get_erp_quirks(client/override_client)
	var/datum/client_interface/player = override_client || GET_CLIENT(src)
	return !player?.prefs || player.prefs.read_preference(/datum/preference/toggle/master_erp_preferences)

/// Redraws the character preview in the background. Drawing it can open the AI portrait picker, which waits for the player.
/datum/preferences/proc/redraw_character_preview()
	if(character_preview_view)
		INVOKE_ASYNC(character_preview_view, TYPE_PROC_REF(/atom/movable/screen/map_view/char_preview, update_body))

/// Drops the cached values of the ERP switch and every setting that needs it, so they're read from the save again.
/datum/preferences/proc/drop_erp_values()
	drop_cached_values(get_erp_settings() + /datum/preference/toggle/master_erp_preferences)
