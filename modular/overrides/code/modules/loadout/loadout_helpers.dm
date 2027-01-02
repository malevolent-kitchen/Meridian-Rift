///Fetches the current loadout list from prefs and formats it via loadout_list_to_datums().
/client/proc/get_loadout_datums()
	RETURN_TYPE(/list)

	return prefs?.get_loadout_datums() || list()

/// Returns the items of the current loadout. While ERP is off, the ERP ones are left out, but they stay saved.
/datum/preferences/proc/get_loadout_datums()
	RETURN_TYPE(/list)

	var/list/loadout_entries = read_preference(/datum/preference/loadout)
	var/list/loadout_datums = loadout_list_to_datums(loadout_entries[read_preference(/datum/preference/loadout_index)])
	if(read_preference(/datum/preference/toggle/master_erp_preferences))
		return loadout_datums
	. = list()
	for(var/datum/loadout_item/item as anything in loadout_datums)
		if(!item.erp_item)
			. += item
