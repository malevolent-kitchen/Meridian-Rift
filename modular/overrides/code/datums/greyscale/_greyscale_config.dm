#define LEG_REPLACEMENT_HEIGHT 11

/datum/greyscale_config
	/// Color ID per worn state. Zero means the pattern has no dominant color.
	var/list/leg_color_ids

/datum/greyscale_config/proc/leg_color_id(state)
	var/color_id = leg_color_ids?[state]
	if(!isnull(color_id))
		return color_id

	var/list/layers = icon_states[state]
	if(!length(layers) || !expected_colors)
		return NONE
	color_id = find_leg_color_id(layers)
	LAZYSET(leg_color_ids, state, color_id)
	return color_id

/// A color must cover a majority of the lower fabric in every view.
/// Count the source layers so prints retain their base color.
/datum/greyscale_config/proc/find_leg_color_id(list/layers)
	// Collapse each row into one alpha value. A single pixel for the whole
	// region would lose precision on close patterns (32 * 11 > 255).
	// Only compiled sheets are shared. Live edits must read the new artwork.
	var/static/list/row_masks = list()
	var/icon/rows = isnull(icon_file_hash) ? row_masks[icon_file] : null
	var/columns = get_icon_dimensions(icon_file)["width"]
	if(!rows)
		rows = icon(icon_file)
		rows.Crop(1, 1, columns, LEG_REPLACEMENT_HEIGHT)
		rows.ChangeOpacity(255) // Count partially transparent fabric as one pixel.
		rows.Scale(1, LEG_REPLACEMENT_HEIGHT)
		if(isnull(icon_file_hash))
			row_masks[icon_file] = rows

	var/color_id = NONE
	for(var/facing in GLOB.cardinals)
		var/list/coverage = new /list(expected_colors)
		var/total = 0
		for(var/datum/greyscale_layer/icon_state/layer as anything in layers)
			if(!istype(layer) || layer.blend_mode != ICON_OVERLAY || layer.icon_file != icon_file)
				return NONE
			var/layer_state = layer.icon_state
			var/pixels = 0
			for(var/y in 1 to LEG_REPLACEMENT_HEIGHT)
				var/pixel = rows.GetPixel(1, y, layer_state, facing, 1)
				if(pixel)
					var/opacity = length(pixel) == 7 ? 255 : text2num(copytext(pixel, 8), 16)
					pixels += round(opacity * columns / 255, 1)
			total += pixels
			if(length(layer.color_ids) && isnum(layer.color_ids[1]))
				coverage[layer.color_ids[1]] += pixels

		var/most = max(coverage)
		if(most * 2 <= total)
			return NONE
		var/winner = coverage.Find(most)
		if(color_id && color_id != winner)
			return NONE
		color_id = winner
	return color_id

/// Make a greyscale icon for a taur with large legs.
/proc/generate_big_legs_icons(icon/base_icon, greyscale_colors, bodyshape, leg_state)
	var/greyscale_config = /datum/greyscale_config/digitigrade/big_leg
	if(bodyshape & BODYSHAPE_TAUR_BIG_LEGS_STANCED)
		greyscale_config = /datum/greyscale_config/digitigrade/big_leg_stanced
	var/icon/legs = icon(SSgreyscale.GetColoredIconByType(greyscale_config, greyscale_colors), leg_state)
	return replace_icon_legs(base_icon, legs)

/**
 * Cuts the legs (y 1-11) off a worn icon and staples new_legs on.
 *
 * Upstream replaced this with apply_icon_mask(LEGS_MASK), which only cuts y 1-9.
 * The big legs and vox leg templates are drawn to replace all 11 rows, so the
 * upstream cut leaves stray human thigh pixels around them.
 */
/proc/replace_icon_legs(icon/base_icon, icon/new_legs)
	base_icon.DrawBox(null, 1, 1, base_icon.Width(), LEG_REPLACEMENT_HEIGHT)
	base_icon.Blend(new_legs, ICON_OVERLAY)
	return base_icon

#undef LEG_REPLACEMENT_HEIGHT
