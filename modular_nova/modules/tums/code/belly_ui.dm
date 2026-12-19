GLOBAL_DATUM_INIT(erp_belly_prefshelper, /datum/erp_belly_prefshelper, new)

/datum/preferences
	/// The helper is shared, but each player controls a separate window.
	var/tums_tab
	/// Standalone edits need one save on close when character setup isn't open.
	var/tums_changed = FALSE

/// Only these preference types have live counterparts. Field names never come from the UI.
/datum/erp_belly_prefshelper
	/// Preference type to the field of the current body it may change
	var/static/list/belly_fields = list(
		/datum/preference/color/erp_bellyquirk_color = nameof(/obj/item/belly_function::color),
		/datum/preference/toggle/erp_bellyquirk_skintone = nameof(/obj/item/belly_function::use_skintone),
		/datum/preference/toggle/erp_bellyquirk_hide_with_uniform = nameof(/obj/item/belly_function::hide_with_uniform),
		/datum/preference/toggle/erp_bellyquirk_color_with_uniform = nameof(/obj/item/belly_function::color_with_uniform),
		/datum/preference/choiced/erp_bellyquirk_layer_mode = nameof(/obj/item/belly_function::layer_mode),
		/datum/preference/numeric/erp_bellyquirk_sizemod = nameof(/obj/item/belly_function::sizemod),
		/datum/preference/numeric/erp_bellyquirk_sizemod_nutrition = nameof(/obj/item/belly_function::sizemod_nutrition),
		/datum/preference/numeric/erp_bellyquirk_sizemod_audio = nameof(/obj/item/belly_function::sizemod_audio),
		/datum/preference/toggle/erp_bellyquirk_groans = nameof(/obj/item/belly_function::allow_sound_groans),
		/datum/preference/toggle/erp_bellyquirk_gurgles = nameof(/obj/item/belly_function::allow_sound_gurgles),
		/datum/preference/toggle/erp_bellyquirk_move_creaks = nameof(/obj/item/belly_function::allow_sound_move_creaks),
		/datum/preference/toggle/erp_bellyquirk_move_sloshes = nameof(/obj/item/belly_function::allow_sound_move_sloshes),
		/datum/preference/numeric/erp_bellyquirk_maxsize = nameof(/obj/item/belly_function::maxsize),
		/datum/preference/numeric/erp_bellyquirk_size_base = nameof(/obj/item/belly_function::base_size_cosmetic),
		/datum/preference/numeric/erp_bellyquirk_size_full = nameof(/obj/item/belly_function::base_size_full),
		/datum/preference/numeric/erp_bellyquirk_size_stuffed = nameof(/obj/item/belly_function::base_size_stuffed),
		/datum/preference/choiced/erp_bellyquirk_pred_pref = nameof(/obj/item/belly_function::pred_mode),
		/datum/preference/numeric/erp_bellyquirk_size_endo = nameof(/obj/item/belly_function::endo_size),
	)
	/// Player settings that affect other wearers' appearance and sounds
	var/static/list/viewer_fields = list(
		/datum/preference/toggle/erp/belly = "global_belly_visibility",
		/datum/preference/numeric/erp_belly_maxsize = "global_maxsize",
		/datum/preference/toggle/erp/belly/sound_groans = "global_sound_groans",
		/datum/preference/toggle/erp/belly/sound_gurgles = "global_sound_gurgles",
		/datum/preference/toggle/erp/belly/sound_move_creaks = "global_sound_move_creaks",
		/datum/preference/toggle/erp/belly/sound_move_sloshes = "global_sound_move_sloshes",
	)

/// Return the controlling player's preferences while this body still belongs to them.
/datum/erp_belly_prefshelper/proc/get_preferences(mob/user)
	RETURN_TYPE(/datum/preferences)
	if(QDELETED(user))
		return null
	var/datum/client_interface/player = GET_CLIENT(user)
	return player?.mob == user ? player.prefs : null

/// A guest can carry a helper that belongs to another body.
/datum/erp_belly_prefshelper/proc/get_assoc_belly(mob/user)
	RETURN_TYPE(/obj/item/belly_function)
	var/obj/item/belly_function/belly = locate() in user
	if(!QDELETED(belly) && belly.lastuser == user)
		return belly
	return null

/// Fall back to character settings when a local helper is unavailable.
/datum/erp_belly_prefshelper/proc/current_tab(datum/preferences/preferences, obj/item/belly_function/belly)
	if(preferences.tums_tab == "global" || preferences.tums_tab == "character")
		return preferences.tums_tab
	return belly ? "local" : "character"

/datum/erp_belly_prefshelper/ui_status(mob/user, datum/ui_state/state)
	return get_preferences(user)?.tums_enabled() ? UI_INTERACTIVE : UI_CLOSE

/datum/erp_belly_prefshelper/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui && get_preferences(user)?.tums_enabled())
		ui = new(user, src, "NovaTumsPrefs", "Belly Preferences")
		ui.set_autoupdate(FALSE)
		ui.open()

/datum/erp_belly_prefshelper/ui_close(mob/user)
	var/datum/preferences/preferences = get_preferences(user)
	if(preferences?.tums_changed)
		preferences.tums_changed = FALSE
		if(!SStgui.get_open_ui(user, preferences))
			preferences.save_preferences()

/// Standalone windows only need the choices and limits for these controls.
/datum/erp_belly_prefshelper/ui_static_data(mob/user)
	var/static/list/options
	if(options)
		return options
	var/datum/preference/choiced/pred = GLOB.preference_entries[/datum/preference/choiced/erp_bellyquirk_pred_pref]
	var/datum/preference/choiced/prey = GLOB.preference_entries[/datum/preference/choiced/erp_vore_prey_pref]
	var/datum/preference/choiced/layers = GLOB.preference_entries[/datum/preference/choiced/erp_bellyquirk_layer_mode]
	var/datum/preference/numeric/modifier = GLOB.preference_entries[/datum/preference/numeric/erp_bellyquirk_sizemod]
	options = list(
		"pred_options" = pred.get_choices(),
		"prey_options" = prey.get_choices(),
		"layer_options" = layers.get_choices(),
		"modifier" = modifier.compile_constant_data(),
		"sprite_limit" = /datum/preference/numeric/erp_bellyquirk_maxsize::maximum,
	)
	return options

/datum/erp_belly_prefshelper/ui_data(mob/user)
	var/datum/preferences/preferences = get_preferences(user)
	if(!preferences?.tums_enabled())
		return list()

	var/obj/item/belly_function/belly = get_assoc_belly(user)
	var/tab = current_tab(preferences, belly)
	. = list(
		"tab" = tab,
		"slot" = preferences.default_slot,
		"helper" = belly ? REF(belly) : null,
	)
	if(tab == "global")
		for(var/preference_type, field in viewer_fields)
			.[field] = preferences.read_preference(preference_type)
		return

	var/is_local = tab == "local"
	.["name"] = is_local ? "[user]" : preferences.read_preference(/datum/preference/name/real_name)
	.["prey_mode"] = preferences.read_preference(/datum/preference/choiced/erp_vore_prey_pref)
	.["has_belly"] = is_local || (/datum/quirk/belly::name in preferences.all_quirks)
	if(!.["has_belly"])
		return

	for(var/preference_type, field in belly_fields)
		.[field] = is_local ? belly.vars[field] : preferences.read_preference(preference_type)
	.["color"] ||= COLOR_WHITE
	build_size_data(.)

/// Match belly_process for the three permanent size contributions, excluding current guests and food.
/datum/erp_belly_prefshelper/proc/build_size_data(list/data)
	var/base_size = data["base_size_cosmetic"] + data["base_size_full"] + data["base_size_stuffed"]
	var/sizemod = data["sizemod"]
	var/unclamped = tums_volume(base_size / 10 * sizemod)
	var/maxsize = data["maxsize"]
	data["radius"] = unclamped
	data["sprite_size"] = tums_sprite_size(unclamped, maxsize)
	data["guest_radius"] = tums_volume(data["endo_size"] / 10 * sizemod)
	if(data["sizemod_nutrition"] > 0 && sizemod > 0)
		data["nutrition"] = (base_size / data["sizemod_nutrition"] + 500) / 0.4
	// Limit the sliders to one step beyond the largest sprite, keeping existing values reachable.
	var/limit = /datum/preference/numeric/erp_bellyquirk_size_base::maximum
	if(sizemod > 0)
		limit = min(limit, round(25.9852 * (17 ** 2) / sizemod, 1))
	data["base_size_max"] = max(limit, data["base_size_cosmetic"], data["base_size_full"], data["base_size_stuffed"], data["endo_size"])

/datum/erp_belly_prefshelper/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	if(..() || !islist(params))
		return FALSE
	var/mob/user = ui.user
	var/datum/preferences/preferences = get_preferences(user)
	if(!preferences?.tums_enabled())
		ui.close()
		return FALSE

	var/obj/item/belly_function/belly = get_assoc_belly(user)
	switch(action)
		if("setTab")
			var/tab = params["tab"]
			if(tab == "character" || tab == "global" || (tab == "local" && belly))
				preferences.tums_tab = tab
		if("change")
			var/tab = current_tab(preferences, belly)
			if(tab == params["tab"] && preferences.default_slot == params["slot"] && (tab != "local" || params["helper"] == REF(belly)))
				change_setting(ui, preferences, belly, tab, params["key"], params["value"])
		else
			return FALSE

	// Returning TRUE would broadcast each personal edit to every open copy of this helper.
	if(!QDELETED(ui))
		ui.send_update()
	return FALSE

/// Start the picker at the active tab's color.
/datum/erp_belly_prefshelper/proc/pick_color(mob/user, current_color)
	return tgui_color_picker(user, "Enter new color:", "Color", current_color)

/// Saved changes only affect the current body with a separate confirmation.
/datum/erp_belly_prefshelper/proc/confirm_sync(mob/user)
	return tgui_alert(user, "Update your current in-round prefs to match the new value?", "Update Local?", list("Yes", "No")) == "Yes"

/// A prompt can outlive its window, the acting body, its helper or the selected character.
/datum/erp_belly_prefshelper/proc/prompt_current(datum/tgui/ui, mob/user, datum/preferences/preferences, slot, obj/item/belly_function/belly, tab)
	if(QDELETED(ui) || ui.closing || QDELETED(user) || ui.user != user || get_preferences(user) != preferences)
		return FALSE
	if(QDELETED(preferences) || !preferences.tums_enabled() || slot != preferences.default_slot)
		return FALSE
	return get_assoc_belly(user) == belly && current_tab(preferences, belly) == tab

/// Validate against the active tab before applying a viewer, character or in-round edit.
/datum/erp_belly_prefshelper/proc/change_setting(datum/tgui/ui, datum/preferences/preferences, obj/item/belly_function/belly, tab, key, value)
	if(!istext(key))
		return
	var/datum/preference/entry = GLOB.preference_entries_by_key[key]
	if(!entry)
		return
	var/is_local = tab == "local"
	var/is_global = tab == "global"
	var/is_prey = entry.type == /datum/preference/choiced/erp_vore_prey_pref
	var/field = belly_fields[entry.type]
	if(is_global)
		if(!viewer_fields[entry.type])
			return
	else if(is_prey)
		if(is_local)
			return
	else if(!field || (!is_local && !(/datum/quirk/belly::name in preferences.all_quirks)))
		return

	var/mob/user = ui.user
	var/slot = preferences.default_slot
	var/live_value = belly && field ? belly.vars[field] : null
	var/current_value = is_local ? live_value : preferences.read_preference(entry.type)
	if(istype(entry, /datum/preference/toggle))
		value = !current_value
	else if(istype(entry, /datum/preference/color))
		value = pick_color(user, current_value || COLOR_WHITE)
		if(isnull(value) || !prompt_current(ui, user, preferences, slot, belly, tab))
			return
		if((is_local ? belly.vars[field] : preferences.read_preference(entry.type)) != current_value)
			return
	else if(istype(entry, /datum/preference/numeric))
		if(!IS_FINITE(value))
			return
	else if(!istext(value))
		return

	// Validate before deserialization can replace invalid input with a default.
	if(!entry.is_valid(value, preferences))
		return
	if(value == current_value)
		return

	if(is_global)
		if(preferences.update_preference(entry, value))
			preferences.tums_changed = TRUE
		return
	if(is_local)
		value = entry.deserialize(value, preferences)
	else
		// Write into this slot before a prompt can switch characters
		if(!preferences.write_preference(entry, value))
			return
		preferences.tums_changed = TRUE
		if(is_prey)
			return
		value = preferences.read_preference(entry.type)
		if(entry.should_update_preview)
			preferences.character_preview_view?.update_body()
		if(!belly || value == live_value || !confirm_sync(user))
			return
		if(QDELETED(belly) || !prompt_current(ui, user, preferences, slot, belly, tab))
			return
		if(preferences.read_preference(entry.type) != value || belly.vars[field] != live_value)
			return

	belly.vars[field] = value
	if(entry.type == /datum/preference/choiced/erp_bellyquirk_pred_pref && value == "Never")
		belly.release_guests()
