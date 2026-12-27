/obj/item
	/// How much power would this item use?
	var/power_use_amount = POWER_CELL_USE_NORMAL

	/// Worn overlay will be shifted by this along x axis
	var/worn_x_offset = 0
	/// The list("x", "y") that moves this garment's blood or rips onto its wearer's body, as they're drawn for a human
	/// one. It's set while the garment is drawn from a sprite shaped to the wearer's species and holds blood or
	/// rips. The worn offsets put human sprites on that body, but skip shaped ones.
	var/list/worn_effect_offset

/// Ask the power component to supply power. Return the signal flags.
/proc/item_use_power(obj/item/powered_item, use_amount, mob/user, check_only)
	return SEND_SIGNAL(powered_item, COMSIG_ITEM_POWER_USE, use_amount, user, check_only)

/**
 * Big Legs and Vox templates provide their own shading. Use the original
 * fabric color from the worn GAGS layers to avoid shading it twice.
 * Sample the sprite for fixed colors and patterns like camouflage.
 */
/obj/item/proc/get_leg_template_color(icon/base_icon, palette, state)
	var/worn_config = greyscale_config_worn
	// Chameleon clothing copies the disguise's worn icon but keeps its own palette.
	if(length(actions))
		var/datum/action/item_action/chameleon/change/change = locate() in actions
		var/obj/item/disguise = change?.active_type
		if(disguise)
			worn_config = disguise::greyscale_config_worn
			palette = disguise::greyscale_colors
	if(!palette)
		return get_general_color(base_icon)

	var/list/colors = SSgreyscale.ParseColorString(palette)
	if(length(colors) == 1)
		return colors[1]

	var/datum/greyscale_config/config = SSgreyscale.configurations["[worn_config]"]
	var/color_id = config?.leg_color_id(state)
	if(color_id && color_id <= length(colors))
		return colors[color_id]
	return get_general_color(base_icon)
