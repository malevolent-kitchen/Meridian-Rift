/// Where a player's grid inventory panels dock when their containers have no recorded side, or Off, so none dock; see
/// /datum/grid_inventory_session/proc/default_dock_side().
/datum/preference/choiced/grid_inventory_dock
	category = PREFERENCE_CATEGORY_GAME_PREFERENCES
	savefile_key = "grid_inventory_dock"
	savefile_identifier = PREFERENCE_PLAYER

/datum/preference/choiced/grid_inventory_dock/init_possible_values()
	return list("Bottom", "Left", "Top right", "Bottom right", "Off")

/datum/preference/choiced/grid_inventory_dock/create_default_value()
	return "Bottom"

/// A "Right" saved before Part Q2 split the right dock into Top right and Bottom right loads as Top right, which took
/// its place. The preferences datum is not read, so the value loads without one as well.
/datum/preference/choiced/grid_inventory_dock/deserialize(input, datum/preferences/preferences)
	if(input == "Right")
		input = "Top right"
	return ..()

/datum/preference/choiced/grid_inventory_dock/apply_to_client_updated(client/client, value)
	client?.mob?.grid_inventory?.set_default_dock_side(grid_inventory_dock_side_for(value))

/**
 * Returns the dock side an "Inventory dock" preference value stands for: "bottom", "left", "top_right", "bottom_right",
 * or "none" for Off. Anything else, such as no value without a client, stands for the default, "bottom".
 *
 * Arguments:
 * - value: The preference's value.
 */
/proc/grid_inventory_dock_side_for(value)
	switch(value)
		if("Left")
			return "left"
		if("Top right")
			return "top_right"
		if("Bottom right")
			return "bottom_right"
		if("Off")
			return "none"
	return "bottom"
