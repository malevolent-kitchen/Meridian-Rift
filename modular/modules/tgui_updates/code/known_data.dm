/datum/tgui
	/// What the window has of its data, as JSON by key, so updates can leave it out. Null if they always carry all of it.
	var/list/known_data
	/// The keys that hold a list of parts, each known and sent on its own.
	var/list/data_in_parts

/**
 * public
 *
 * From now on updates leave out what the window already has, and the page keeps it. For windows with a lot of data of
 * which little changes at a time.
 *
 * optional in_parts list Keys that hold a list of parts, such as the groups of a character's settings. Updates carry the
 * parts that changed instead of the whole list.
 */
/datum/tgui/proc/skip_known_data(list/in_parts)
	known_data = list()
	data_in_parts = in_parts

/**
 * private
 *
 * Takes what the window already has out of a message.
 *
 * required payload list The message. Changed in place.
 * optional is_custom bool Whether its data is custom. That always goes, and the next update sends those keys again.
 * optional starts_over bool Whether the window gets everything, as it does when it opens or reloads.
 */
/datum/tgui/proc/drop_known_data(list/payload, is_custom, starts_over)
	if(starts_over)
		known_data.Cut()
	var/list/data = payload["data"]
	if(!data)
		return
	if(is_custom)
		known_data -= data
		return

	var/list/changed = take_unknown_data(data - data_in_parts, known_data)
	var/list/changed_parts = list()
	for(var/key in data_in_parts)
		LAZYINITLIST(known_data[key])
		var/list/known_parts = known_data[key]
		var/list/parts = take_unknown_data(data[key], known_parts)
		for(var/gone in known_parts - data[key])
			known_parts -= gone
			parts[gone] = null
		if(length(parts))
			changed_parts[key] = parts
	if(starts_over)
		return
	payload["data"] = changed
	if(length(changed_parts))
		payload["data_parts"] = changed_parts

/// Returns the values that aren't known yet, by their key, and makes them known.
/datum/tgui/proc/take_unknown_data(list/values, list/known)
	PRIVATE_PROC(TRUE)
	. = list()
	for(var/key, value in values)
		var/json = json_encode(value)
		if(known[key] != json)
			known[key] = json
			.[key] = value
