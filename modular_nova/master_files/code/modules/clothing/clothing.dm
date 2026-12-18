GLOBAL_LIST_EMPTY(taur_clothing_icons)

/obj/item/clothing
	blocks_emissive = EMISSIVE_BLOCK_UNIQUE
	/// For clothing that does not have body_parts_covered = CHEST /etc but that we would still like to be able to attach an accessory to
	var/attachment_slot_override = NONE

/obj/item/clothing/take_damage(damage_amount, damage_type = BRUTE, damage_flag = "", sound_effect = TRUE, attack_dir, armour_penetration = 0)
	if(atom_integrity <= 0 && damage_flag == FIRE) // Our clothes don't get destroyed by fire, shut up stack trace >:(
		return

	return ..()

/obj/item/clothing/dropped(mob/living/user)
	worn_effect_offset = null
	return ..()

/**
 * Lines up blood or rips, drawn for a human body, with this item's worn sprite.
 * A taur-fitted sprite is 64 px wide and moved 16 px left as a whole, which would take the effect with it, and a sprite
 * shaped to its wearer's species sits where that body is, not a human's. On a taur, a uniform's or suit's effect stops
 * at the waist if its sprite is cropped there or taur-fitted (cuts_effects_at_taur_waist()). That way it doesn't hang
 * human legs over the body.
 */
/obj/item/clothing/proc/fit_worn_effect(mutable_appearance/effect)
	effect.pixel_w -= worn_x_offset // as fit_rider_overlay(), inlined: this runs for every stain on every redraw
	if(worn_effect_offset)
		effect.pixel_w += worn_effect_offset["x"]
		effect.pixel_z += worn_effect_offset["y"]
	var/mob/living/carbon/human/wearer = loc
	if(ishuman(wearer) && (wearer.bodyshape & BODYSHAPE_TAUR) && cuts_effects_at_taur_waist(wearer))
		var/static/list/waist_crop = alpha_mask_filter(icon = taur_waist_crop())
		effect.add_filter("taur_waist", 1, waist_crop)
		dirt_note_taur_stain(wearer, effect)
	return effect

/**
 * Returns whether this item's blood and rips stop at its taur wearer's waist. They do on a uniform or suit whose sprite
 * is cut at the waist (generate_taur_clothing()) or taur-fitted, unless it's LARGE_WORN_ICON. A taur with Big Legs
 * wears human legs, and a skirt or robe that isn't cropped hangs whole. So neither is cut.
 *
 * Arguments:
 * - wearer: Who wears it.
 */
/obj/item/clothing/proc/cuts_effects_at_taur_waist(mob/living/carbon/human/wearer)
	return (wearer.bodyshape & BODYSHAPE_TAUR) && !(wearer.bodyshape & BODYSHAPE_TAUR_BIG_LEGS_ALL) && (gets_cropped_on_taurs || worn_x_offset) && !(clothing_flags & LARGE_WORN_ICON) && (src == wearer.w_uniform || src == wearer.wear_suit)

/// Returns the mask that cuts a taur's uniform or suit effects at the waist, the one generate_taur_clothing() crops with
/proc/taur_waist_crop()
	RETURN_TYPE(/icon)
	return icon('modular_nova/master_files/icons/mob/clothing/taur_masking_helpers.dmi', "taur")

/// Keeps an overlay drawn for a taur's rider, such as an accessory, on the rider when this item's sprite is taur-fitted
/obj/item/clothing/proc/fit_rider_overlay(mutable_appearance/overlay)
	overlay.pixel_w -= worn_x_offset
	return overlay

/// Keeps a list of overlays drawn for a taur's rider on the rider, as fit_rider_overlay() does for one
/obj/item/clothing/proc/fit_rider_overlays(list/rider_overlays)
	if(!worn_x_offset)
		return rider_overlays
	for(var/mutable_appearance/overlay as anything in rider_overlays)
		overlay.pixel_w -= worn_x_offset
	return rider_overlays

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

/**
 * Proc to generate a taur variation of clothes, with the intent of caching them.
 * It is meant for suits and uniforms at the moment, to cut out the bottom half so that
 * it doesn't look too out of place.
 *
 * Arguments:
 * * index - The index at which the icon will be stored. Overwrites existing icons if there was one,
 * do your checks before calling this proc.
 * * icon_to_process (/icon) - The icon we want to run through the process of masking off the bottom part of.
 * * icon_state - The icon_state of the icon we're being given, to obtain a proper icon object.
 *
 * Add a `taur_type` here if you ever want to add different cropping options, for whatever reason.
 */
/proc/generate_taur_clothing(index, icon/icon_to_process, icon_state)
	var/icon/taur_clothing_icon = icon("icon" = icon_to_process, "icon_state" = icon_state)
	taur_clothing_icon.Blend(taur_waist_crop(), ICON_MULTIPLY)
	taur_clothing_icon = fcopy_rsc(taur_clothing_icon)
	GLOB.taur_clothing_icons[index] = taur_clothing_icon
	return taur_clothing_icon
