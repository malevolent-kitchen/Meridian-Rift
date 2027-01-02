/// Whether the player sees a kind of part on characters. Checked means shown, and it changes nobody else's view.
/datum/preference/toggle/character_overlay
	abstract_type = /datum/preference/toggle/character_overlay
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_identifier = PREFERENCE_PLAYER
	default_value = TRUE
	/// What they hide while it's unchecked: a HIDE_DRAWN_* bit.
	var/hides = NONE

/datum/preference/toggle/character_overlay/is_accessible(datum/preferences/preferences)
	return ..() && !CONFIG_GET(flag/disable_erp_preferences) && preferences.read_preference(/datum/preference/toggle/master_erp_preferences)

/datum/preference/toggle/character_overlay/apply_to_client_updated(client/client, value)
	SScharacter_visibility.refresh_viewer(client)

/datum/preference/toggle/character_overlay/penis
	savefile_key = "show_penis_overlay"
	hides = HIDE_DRAWN_PENIS

/datum/preference/toggle/character_overlay/testicles
	savefile_key = "show_testicles_overlay"
	hides = HIDE_DRAWN_TESTICLES

/datum/preference/toggle/character_overlay/bulges
	savefile_key = "show_bulges_overlay"
	hides = HIDE_DRAWN_BULGES

/datum/preference/toggle/character_overlay/vagina
	savefile_key = "show_vagina_overlay"
	hides = HIDE_DRAWN_VAGINA

/datum/preference/toggle/character_overlay/breasts
	savefile_key = "show_breasts_overlay"
	hides = HIDE_DRAWN_BREASTS

/datum/preference/toggle/character_overlay/butt
	savefile_key = "show_butt_overlay"
	hides = HIDE_DRAWN_BUTT

/datum/preference/toggle/character_overlay/anus
	savefile_key = "show_anus_overlay"
	hides = HIDE_DRAWN_ANUS

/datum/preference/toggle/master_erp_preferences/apply_to_client_updated(client/client, value)
	. = ..()
	SScharacter_visibility.refresh_viewer(client)

/// The server may have turned ERP on or off.
/datum/controller/configuration/admin_reload()
	var/was_disabled = CONFIG_GET(flag/disable_erp_preferences)
	. = ..()
	if(was_disabled != CONFIG_GET(flag/disable_erp_preferences))
		for(var/ckey, player_preferences in GLOB.preferences_datums)
			var/datum/preferences/preferences = player_preferences
			preferences.drop_erp_values()
			preferences.redraw_character_preview()
			SStgui.update_uis(preferences)
	for(var/client/client as anything in GLOB.clients)
		SScharacter_visibility.refresh_viewer(client)

/// Returns how this player sees characters: what they hide (HIDE_DRAWN_* bits), and the largest belly they see (BELLY_CHOICE()).
/datum/preferences/proc/character_choices()
	return hidden_character_parts() | BELLY_CHOICE(largest_belly_seen())

/// Returns what this player hides on characters, as HIDE_DRAWN_* bits. That's everything while they or the server have
/// ERP turned off. Hiding penises hides bulges too.
/datum/preferences/proc/hidden_character_parts()
	if(CONFIG_GET(flag/disable_erp_preferences) || !read_preference(/datum/preference/toggle/master_erp_preferences))
		return HIDE_DRAWN_ALL
	. = NONE
	for(var/datum/preference/toggle/character_overlay/shown as anything in subtypesof(/datum/preference/toggle/character_overlay))
		if(!read_preference(shown))
			. |= shown::hides
	if(. & HIDE_DRAWN_PENIS)
		. |= HIDE_DRAWN_BULGES
