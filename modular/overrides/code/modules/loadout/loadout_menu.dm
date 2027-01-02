/// The maximum number of changes that Undo can take back.
#define LOADOUT_MAX_UNDO 30

/datum/preference_middleware/loadout
	/// The current loadout before each change, as JSON text. The newest text is last. Use steps_to_undo() to read this list.
	var/list/undo_steps = list()
	/// The current loadout as JSON text. The next change adds this text to undo_steps.
	var/loadout_now
	/// The character slot and the loadout that undo_steps and loadout_now are about.
	var/undo_steps_of
	/// The current loadout while select_item() adds an item. Until select_item() is done, save_current_loadout() does not save.
	var/list/draft
	/// The item that the player copied.
	var/datum/loadout_item/copied_item
	/// The player's changes to the copied item, such as the name, the description and the colors.
	var/list/copied_details

/datum/preference_middleware/loadout/New(datum/preferences)
	. = ..()
	action_delegations += list(
		"add_loadout_preset" = PROC_REF(add_loadout_preset),
		"remove_loadout_preset" = PROC_REF(remove_loadout_preset),
		"set_loadout_preset" = PROC_REF(set_loadout_preset),
		"rename_loadout_preset" = PROC_REF(rename_loadout_preset),
		"undo_loadout_change" = PROC_REF(undo_change),
		"copy_loadout_item" = PROC_REF(copy_item),
		"paste_loadout_item" = PROC_REF(paste_item),
	)

/datum/preference_middleware/loadout/proc/add_loadout_preset(list/params, mob/user)
	PRIVATE_PROC(TRUE)
	var/list/loadout_entries = preferences.read_preference(/datum/preference/loadout)

	if (loadout_entries.len >= LOADOUT_MAX_PRESETS)
		return TRUE

	var/loadout_name = params["name"]
	if (!istext(loadout_name) || length(loadout_name) > LOADOUT_MAX_NAME_LENGTH || length(loadout_name) < 1)
		return TRUE

	if (islist(loadout_entries[loadout_name]))
		return TRUE

	loadout_entries[loadout_name] = list()
	preferences.update_preference(GLOB.preference_entries[/datum/preference/loadout], loadout_entries)
	preferences.update_preference(GLOB.preference_entries[/datum/preference/loadout_index], loadout_name)
	return TRUE

/datum/preference_middleware/loadout/proc/remove_loadout_preset(list/params, mob/user)
	PRIVATE_PROC(TRUE)

	var/loadout_name = preferences.read_preference(/datum/preference/loadout_index)
	if(loadout_name == "Default")
		return TRUE

	var/list/loadout_entries = preferences.read_preference(/datum/preference/loadout)

	if (loadout_entries.len <= 1)
		return TRUE

	loadout_entries.Remove(loadout_name)
	preferences.update_preference(GLOB.preference_entries[/datum/preference/loadout], loadout_entries)
	preferences.update_preference(GLOB.preference_entries[/datum/preference/loadout_index], "Default")
	return TRUE

/datum/preference_middleware/loadout/proc/set_loadout_preset(list/params, mob/user)
	PRIVATE_PROC(TRUE)

	var/loadout_name = params["name"]
	if(!istext(loadout_name))
		return TRUE

	var/list/loadout_entries = preferences.read_preference(/datum/preference/loadout)

	if (loadout_name in loadout_entries)
		preferences.update_preference(GLOB.preference_entries[/datum/preference/loadout_index], loadout_name)

	return TRUE

/datum/preference_middleware/loadout/proc/rename_loadout_preset(list/params, mob/user)
	PRIVATE_PROC(TRUE)

	var/loadout_name = preferences.read_preference(/datum/preference/loadout_index)
	var/new_loadout_name = params["name"]
	if(!istext(new_loadout_name) || loadout_name == "Default")
		return TRUE

	var/list/loadout_entries = preferences.read_preference(/datum/preference/loadout)

	if(new_loadout_name in loadout_entries)
		return TRUE

	loadout_entries[new_loadout_name] = loadout_entries[loadout_name]
	loadout_entries.Remove(loadout_name)
	preferences.update_preference(GLOB.preference_entries[/datum/preference/loadout], loadout_entries)
	preferences.update_preference(GLOB.preference_entries[/datum/preference/loadout_index], new_loadout_name)
	return TRUE

/// Returns the current loadout. To change the loadout, edit this list and give the list to save_current_loadout().
/datum/preference_middleware/loadout/proc/get_current_loadout()
	if(draft)
		return draft
	steps_to_undo() // Store the text of the loadout before the caller edits the list.
	var/list/loadout_entries = preferences.read_preference(/datum/preference/loadout)
	return loadout_entries[preferences.read_preference(/datum/preference/loadout_index)]

/**
 * Saves the current loadout. If the loadout changed, Undo can take the change back.
 *
 * Arguments:
 * - loadout: The new contents of the loadout.
 * - undoing: TRUE if Undo does this save. Undo does not add a step of its own.
 */
/datum/preference_middleware/loadout/proc/save_current_loadout(list/loadout, undoing = FALSE)
	if(draft)
		return
	var/list/steps = steps_to_undo()
	var/list/loadout_entries = preferences.read_preference(/datum/preference/loadout)
	var/index = preferences.read_preference(/datum/preference/loadout_index)
	loadout_entries[index] = loadout
	preferences.update_preference(GLOB.preference_entries[/datum/preference/loadout], loadout_entries)
	var/loadout_before = loadout_now
	loadout_now = json_encode(loadout_entries[index])
	if(undoing || loadout_now == loadout_before)
		return
	steps += loadout_before
	if(length(steps) > LOADOUT_MAX_UNDO)
		steps.Cut(1, 2)

/datum/preference_middleware/loadout/proc/action_clear_all(list/params, mob/user)
	save_current_loadout(null)
	return TRUE

/**
 * Adds an item to the current loadout. If the category removes other items to make room, one Undo also brings back the removed items.
 *
 * Arguments:
 * - selected_item: The item to add.
 * - details: The details of the copied item. If the loadout already has the item, the copied details replace the old details.
 */
/datum/preference_middleware/loadout/select_item(datum/loadout_item/selected_item, list/details)
	draft = get_current_loadout() || list()
	if(!(selected_item.item_path in draft))
		..()
	if(details && (selected_item.item_path in draft)) // The category can refuse the item.
		draft[selected_item.item_path] = details
	var/list/loadout = draft
	draft = null
	save_current_loadout(loadout)

/// Returns undo_steps. If the player changed to another loadout or character, this proc clears undo_steps first.
/datum/preference_middleware/loadout/proc/steps_to_undo()
	var/current = "[preferences.default_slot] [preferences.read_preference(/datum/preference/loadout_index)]"
	if(undo_steps_of != current)
		undo_steps_of = current
		undo_steps = list()
		var/list/loadout_entries = preferences.read_preference(/datum/preference/loadout)
		loadout_now = json_encode(loadout_entries[preferences.read_preference(/datum/preference/loadout_index)])
	return undo_steps

/datum/preference_middleware/loadout/proc/undo_change(list/params, mob/user)
	PRIVATE_PROC(TRUE)
	var/list/steps = steps_to_undo()
	if(!length(steps))
		return FALSE
	save_current_loadout(json_decode(pop(steps)), undoing = TRUE)
	return TRUE

/datum/preference_middleware/loadout/proc/copy_item(list/params, mob/user)
	PRIVATE_PROC(TRUE)
	var/item_path = text2path(params["path"])
	var/list/loadout = get_current_loadout()
	if(!(item_path in loadout))
		return FALSE
	copied_item = GLOB.all_loadout_datums[item_path]
	var/list/details = loadout[item_path]
	copied_details = LAZYCOPY(details)
	return TRUE

/datum/preference_middleware/loadout/proc/paste_item(list/params, mob/user)
	PRIVATE_PROC(TRUE)
	if(!copied_item || copied_item.is_disabled())
		return FALSE
	select_item(copied_item, copied_details)
	return TRUE

/datum/preference_middleware/loadout/get_ui_data(mob/user)
	. = ..()
	.["loadout_can_undo"] = length(steps_to_undo()) > 0
	if(copied_item)
		.["loadout_copied"] = list("path" = copied_item.item_path, "name" = copied_details[INFO_NAMED] || copied_item.name)

#undef LOADOUT_MAX_UNDO
