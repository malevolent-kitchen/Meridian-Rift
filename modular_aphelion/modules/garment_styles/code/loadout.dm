// The previous index is still cached during post_write. This covers adding, renaming, deleting and switching presets.
/datum/preference/loadout_index/post_write(value, datum/preferences/preferences)
	. = ..()
	if(value != preferences.value_cache[type])
		var/datum/preference_middleware/loadout/manager = locate() in preferences.middleware
		manager?.invalidate_editors()

/datum/loadout_item/proc/set_custom_text(datum/preference_middleware/loadout/manager, mob/user, field, limit)
	var/list/loadout = manager.get_current_loadout()
	var/atom/movable/screen/map_view/char_preview/preview = manager.preferences.character_preview_view
	var/slot = manager.preferences.default_slot
	var/revision = manager.edit_revision
	var/new_text = tgui_input_text(
		user = user,
		message = "What [field] do you want to give the [name]? Leave blank to clear.",
		title = "[name] [field]",
		default = loadout?[item_path]?[field],
		max_length = limit,
	)
	if(isnull(new_text) || QDELETED(src) || QDELETED(user) || QDELETED(manager) || QDELETED(manager.preferences))
		return FALSE
	if(QDELETED(preview) || preview != manager.preferences.character_preview_view || slot != manager.preferences.default_slot || revision != manager.edit_revision)
		return FALSE

	loadout = manager.get_current_loadout()
	if(!loadout?[item_path])
		return FALSE
	if(new_text)
		loadout[item_path][field] = new_text
	else
		loadout[item_path] -= field
	manager.save_current_loadout(loadout)
	return TRUE

/**
 * Get the item type that supplies the GAGS configs for a saved style.
 * Use the loadout item if no style matches. A fixed style returns null.
 *
 * Arguments:
 * * chosen_name - The name that the loadout stores for the selected style.
 */
/datum/loadout_item/proc/get_garment_style_type(chosen_name)
	if(chosen_name)
		for(var/datum/atom_skin/style as anything in valid_subtypesof(reskin_datum))
			if((style::new_name || style::preview_name) == chosen_name)
				return style::greyscale_item_path
	return item_path

// The style determines the color channels. Apply the saved colors after the style.
/datum/loadout_item/on_equip_item(obj/item/equipped_item, list/item_details, mob/living/carbon/human/equipper, datum/outfit/outfit, visuals_only = FALSE)
	if(!ispath(reskin_datum, /datum/atom_skin/garment) || isnull(equipped_item))
		return ..()
	// Let the normal loadout path apply the skin and notify the toggle component.
	var/list/native_details = item_details
	if(item_details?[INFO_GREYSCALE])
		native_details = item_details.Copy()
		native_details -= INFO_GREYSCALE
	. = ..(equipped_item, native_details, equipper, outfit, visuals_only)
	var/chosen_name = item_details?[INFO_RESKIN]
	var/saved_colors = (loadout_flags & LOADOUT_FLAG_GREYSCALING_ALLOWED) ? item_details?[INFO_GREYSCALE] : null
	if(!chosen_name && !saved_colors)
		return
	var/obj/item/look = get_garment_style_type(chosen_name)
	if(look && equipped_item.greyscale_colors)
		var/colors = garment_style_colors(look::greyscale_colors, saved_colors)
		if(colors != equipped_item.greyscale_colors)
			equipped_item.set_greyscale(colors)
			equipped_item.update_item_action_buttons(UPDATE_BUTTON_OVERLAY)
			. |= equipped_item.slot_flags

// Use the GAGS configs of the selected style in the color editor.
/datum/loadout_item/set_item_color(datum/preference_middleware/loadout/manager, mob/user)
	if(!ispath(reskin_datum, /datum/atom_skin/garment))
		return ..()
	var/datum/greyscale_modify_menu/menu = create_garment_editor(manager, user)
	if(!menu)
		return FALSE
	menu.ui_interact(user)
	return TRUE

/datum/loadout_item/proc/create_garment_editor(datum/preference_middleware/loadout/manager, mob/user)
	RETURN_TYPE(/datum/greyscale_modify_menu)
	var/list/loadout = manager.get_current_loadout()
	if(manager.current_greyscale_menu() || !loadout?[item_path])
		return null
	var/obj/item/look = get_garment_style_type(loadout?[item_path]?[INFO_RESKIN])
	if(!look || !look::greyscale_config)
		to_chat(user, span_notice("This style keeps its own colours."))
		return null
	var/list/allowed_configs = list()
	for(var/config in list(
		look::greyscale_config,
		look::greyscale_config_worn,
		look::greyscale_config_worn_digi,
		look::greyscale_config_worn_vox,
		look::greyscale_config_worn_better_vox,
		look::greyscale_config_worn_teshari,
		look::greyscale_config_inhand_left,
		look::greyscale_config_inhand_right,
	))
		if(config)
			allowed_configs |= "[config]"
	var/datum/greyscale_modify_menu/menu = new(
		manager,
		user,
		allowed_configs,
		CALLBACK(src, PROC_REF(set_slot_greyscale), manager),
		starting_icon_state = INITIAL_ICON_STATE(look),
		starting_config = look::greyscale_config,
		starting_colors = garment_style_colors(look::greyscale_colors, loadout?[item_path]?[INFO_GREYSCALE]),
	)
	manager.register_greyscale_menu(menu)
	return menu
