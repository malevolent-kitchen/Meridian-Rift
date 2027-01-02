/datum/preference/loadout
	can_try_on = TRUE

/// The items, by their path as text. In an outfit without the loadout there's nothing to see.
/datum/preference/loadout/styles_to_try(list/styles, datum/preferences/preferences)
	. = list()
	if(!(preferences.preview_outfit() in list(PREVIEW_PREF_JOB, PREVIEW_PREF_LOADOUT)))
		return
	for(var/style in styles)
		var/datum/loadout_item/item = istext(style) && GLOB.all_loadout_datums[text2path(style)]
		if(istype(item) && item.category.worn_slot && !item.is_disabled())
			. |= style

/// The loadout with the item in it, in place of another of its category, as only one of those is worn at a time.
/datum/preference/loadout/try_on(style, datum/preferences/preferences)
	var/datum/loadout_item/tried = GLOB.all_loadout_datums[text2path(style)]
	var/index = preferences.read_preference(/datum/preference/loadout_index)
	var/list/loadouts = preferences.read_preference(type)
	var/list/loadout = list()
	for(var/item_path, details in loadouts[index])
		var/datum/loadout_item/item = GLOB.all_loadout_datums[item_path]
		if(item?.category != tried.category)
			loadout[item_path] = details
	loadout[tried.item_path] = list()
	loadouts = loadouts.Copy()
	loadouts[index] = loadout
	return list((type) = loadouts)

/// Takes the clothes off and puts them on again with the item. The body under them stays as it is.
/datum/preference/loadout/restyle(mob/living/carbon/human/body, style, datum/preferences/preferences)
	// Some quirks add things of their own after the clothes, or change the body for good.
	for(var/quirk_name in preferences.all_quirks)
		var/datum/quirk/quirk_type = SSquirks.quirks[quirk_name]
		if(initial(quirk_type.quirk_flags) & QUIRK_CHANGES_APPEARANCE)
			return FALSE
	body.delete_equipment()
	preferences.dress_preview(body, preferences.preview_outfit(), isnull(preferences.character_preview_view) || preferences.character_preview_view.show_job_clothes)
	return TRUE
