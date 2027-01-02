/// Enables the choice of background in the character preview menu
/datum/preference/choiced/background_state
	savefile_key = "background_state"
	savefile_identifier = PREFERENCE_CHARACTER
	// The page draws the background behind the character preview's drawing.
	should_update_preview = FALSE

/// The custom sprite editors' backgrounds. The character preview only takes the plain ones.
GLOBAL_LIST_INIT(background_state_options, list(
	"Black",
	"Dark",
	"Grey",
	"White",
	"White Tiles",
	"Plasteel",
	"Dark Tiles" ,
	"Plating",
	"Reinforced Floor",
))

/datum/preference/choiced/background_state/create_default_value()
	return "Dark"

/datum/preference/choiced/background_state/init_possible_values()
	return list("Black", "Dark", "Grey", "White")

/datum/preference/choiced/background_state/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return
