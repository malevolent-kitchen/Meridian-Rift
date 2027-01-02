// These are the player's, so they're with the game options, but the character window's heart page has them too.
/datum/preference/toggle/master_erp_preferences/should_show_on_page(preference_tab)
	return ..() || preference_tab == PREFERENCE_TAB_CHARACTER_PREFERENCES

/// The belly settings under this type keep their place.
/datum/preference/toggle/erp/should_show_on_page(preference_tab)
	return ..() || (category == PREFERENCE_CATEGORY_GAME_PREFERENCES && preference_tab == PREFERENCE_TAB_CHARACTER_PREFERENCES)

/datum/preference/choiced/erp_sexuality/should_show_on_page(preference_tab)
	return ..() || preference_tab == PREFERENCE_TAB_CHARACTER_PREFERENCES

/datum/preference/toggle/character_overlay/should_show_on_page(preference_tab)
	return ..() || preference_tab == PREFERENCE_TAB_CHARACTER_PREFERENCES

/datum/preference/toggle/show_in_directory/should_show_on_page(preference_tab)
	return ..() || preference_tab == PREFERENCE_TAB_CHARACTER_PREFERENCES
