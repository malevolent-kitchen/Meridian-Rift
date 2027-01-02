/**
 * The colours saved for parts that are off, for the page to show their styles in. They're a group of their own, as the
 * other groups only hold what the character has.
 *
 * Each is asked for as if its part were on, so one that's hidden for another reason, like ERP being off, isn't sent.
 */
/datum/preference_middleware/style_lists/get_character_preferences(mob/user)
	if(preferences.current_window != PREFERENCE_TAB_CHARACTER_PREFERENCES)
		return null
	var/list/colours = list()
	for(var/datum/preference/tri_color/colour, part_on in get_part_colours())
		if(colour.is_accessible(preferences))
			continue
		preferences.tried_on = list((colour.type_to_check) = part_on)
		if(colour.is_accessible(preferences))
			colours[colour.savefile_key] = colour.compile_ui_data(user, preferences.read_preference(colour.type))
		preferences.tried_on = null
	return list("spare_colours" = colours)

/// Every colour that only shows with its part on, with what the part's own preference is set to then.
/datum/preference_middleware/style_lists/proc/get_part_colours()
	var/static/list/part_colours
	if(part_colours)
		return part_colours
	part_colours = list()
	for(var/preference_type, entry in GLOB.preference_entries)
		var/datum/preference/tri_color/colour = entry
		if(!istype(colour) || colour.check_mode == TRICOLOR_NO_CHECK)
			continue
		part_colours[colour] = TRUE
		if(colour.check_mode != TRICOLOR_CHECK_ACCESSORY)
			continue
		for(var/style in SSaccessories.sprite_accessories[colour.relevant_mutant_bodypart])
			if(is_factual_sprite_accessory(colour.relevant_mutant_bodypart, style))
				part_colours[colour] = style
				break
	return part_colours
