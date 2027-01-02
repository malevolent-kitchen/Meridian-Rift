/**
 * Every style of the parts character setup picks from a list, as the part's own overlay draws it. Sprites are named
 * `[savefile_key]-[the style's number in the preference's choices]`, and `[savefile_key]-body` is the body to show it on.
 *
 * Where a style takes the character's colours it's drawn in red, green and blue, for the page to swap for them. One with
 * no art has an empty picture.
 *
 * Init does not make this sheet. SSasset_loading makes it in the background. If a player asks for the sheet first, that
 * request makes it.
 */
/datum/asset/spritesheet_batched/part_styles
	name = "part_styles"
	/// Whether each part comes with a body to show it on.
	var/with_body = TRUE

/// The parts only players with ERP on see, on their own.
/datum/asset/spritesheet_batched/part_styles/erp
	name = "part_styles_erp"
	with_body = FALSE

/datum/asset/spritesheet_batched/part_styles/create_spritesheets()
	return

/datum/asset/spritesheet_batched/part_styles/generate_spritesheets(yield)
	if(!length(entries))
		var/list/pictures = list()
		for(var/preference_type, entry in GLOB.preference_entries)
			var/datum/preference/choiced/preference = entry
			if(!istype(preference) || preference.style_sheet != type || preference.should_generate_icons)
				continue
			var/list/names = preference.get_choices()
			for(var/index in 1 to length(names))
				var/datum/universal_icon/picture = preference.draw_style(preference.get_style(names[index]))
				pictures["[preference.savefile_key]-[index]"] = picture.to_list()
				if(yield)
					CHECK_TICK
			if(with_body)
				var/datum/universal_icon/body = preference.draw_style_body()
				pictures["[preference.savefile_key]-body"] = body.to_list()
		// Set `entries` last. If a runtime error stops the loop, `entries` stays empty and the next call starts again.
		entries = pictures
	return ..()

/datum/preference/choiced
	/// The sheet with a picture of each of its styles, if they're sprite accessories. Null leaves them a list of names.
	var/style_sheet
	/// What of the body those pictures show: the way it faces, then the view's left, bottom, width and height.
	var/list/style_view = list(SOUTH, 1, 1, 32, 32)

/datum/preference/choiced/compile_constant_data()
	. = ..()
	if(!style_sheet || should_generate_icons)
		return
	var/datum/asset/spritesheet_batched/part_styles/sheet = style_sheet
	// The number of each style that keeps its own colours, for the page to leave alone.
	var/list/untinted = list()
	var/list/names = get_choices()
	for(var/index in 1 to length(names))
		if(!get_style(names[index]).is_tinted())
			untinted += index
	.["pictures"] = list(
		"sheet" = initial(sheet.name),
		"size" = "[style_view[4]]x[style_view[5]]",
		"body" = initial(sheet.with_body),
		"untinted" = untinted,
	)

/datum/preference/choiced/proc/get_style(name)
	RETURN_TYPE(/datum/sprite_accessory)
	return SSaccessories.sprite_accessories[relevant_mutant_bodypart][name]

/datum/preference/choiced/proc/draw_style(datum/sprite_accessory/style)
	RETURN_TYPE(/datum/universal_icon)
	var/datum/universal_icon/picture
	if(style.factual)
		var/mutable_appearance/look = new
		look.overlays = style.get_style_images()
		picture = get_flat_uni_icon(look, style_view[1], grow = TRUE)
	return crop_to_style_view(picture || uni_icon('icons/blanks/32x32.dmi', "nothing"))

/datum/preference/choiced/proc/draw_style_body()
	RETURN_TYPE(/datum/universal_icon)
	var/datum/universal_icon/body = uni_icon('icons/blanks/32x32.dmi', "nothing")
	for(var/limb in list("human_l_leg", "human_r_leg", "human_chest_m", "human_l_arm", "human_l_hand", "human_r_arm", "human_r_hand", "human_head_m"))
		body.blend_icon(uni_icon('icons/mob/human/bodyparts_greyscale.dmi', limb, style_view[1]), ICON_OVERLAY)
	body.blend_color("#FF0000", ICON_MULTIPLY)
	return crop_to_style_view(body)

/datum/preference/choiced/proc/crop_to_style_view(datum/universal_icon/picture)
	RETURN_TYPE(/datum/universal_icon)
	var/list/box = character_preview_flat_box(picture)
	var/left = style_view[2] + 1 - box[1]
	var/bottom = style_view[3] + 1 - box[2]
	return picture.crop(left, bottom, left + style_view[4] - 1, bottom + style_view[5] - 1)

/// The images that draw this style on nobody, its three colours red, green and blue.
/datum/sprite_accessory/proc/get_style_images()
	RETURN_TYPE(/list)
	var/overlay_type = get_overlay_type()
	var/datum/bodypart_overlay/mutant/overlay = new overlay_type
	return overlay.get_style_images(src)

/datum/sprite_accessory/hair/get_style_images()
	. = list()
	if(icon_state == SPRITE_ACCESSORY_NONE)
		return
	var/list/states = list(icon_state)
	for(var/list/appendages in list(hair_appendages_inner, hair_appendages_outer))
		states += appendages
	for(var/state in states)
		var/image/hair = image(icon, state)
		hair.color = "#FF0000"
		hair.pixel_z = y_offset
		. += hair

/datum/sprite_accessory/facial_hair/get_style_images()
	. = list()
	if(icon_state == SPRITE_ACCESSORY_NONE)
		return
	var/image/beard = image(icon, icon_state)
	beard.color = "#FF0000"
	. += beard

/// The overlay type that draws this style.
/datum/sprite_accessory/proc/get_overlay_type()
	var/obj/item/organ/organ = organ_type
	return organ::bodypart_overlay

/datum/sprite_accessory/genital/sheath/get_overlay_type()
	return /datum/bodypart_overlay/mutant/genital/penis

/// Whether the style takes the character's colours, rather than keep its own.
/datum/sprite_accessory/proc/is_tinted()
	return color_src == USE_ONE_COLOR || color_src == USE_MATRIXED_COLORS

/datum/sprite_accessory/hair/is_tinted()
	return TRUE

/datum/sprite_accessory/facial_hair/is_tinted()
	return TRUE

/// See /datum/sprite_accessory/proc/get_style_images().
/datum/bodypart_overlay/mutant/proc/get_style_images(datum/sprite_accessory/style)
	sprite_datum = style
	draw_color = list("#FF0000", "#00FF00", "#0000FF")
	. = list()
	for(var/layer_postfix, layer_number in layers)
		var/list/images = get_images(null, layer_postfix, -layer_number)
		color_images(images, null, layer_postfix)
		// The inside of an ear keeps its colour, which the page would take for the character's.
		if(style.is_tinted() && length(overlay_indexes_to_color))
			images.len = length(overlay_indexes_to_color)
		. += images

/datum/bodypart_overlay/mutant/genital/get_style_images(datum/sprite_accessory/style)
	sprite_suffix = style.get_sprite_suffix()
	return ..()

/datum/bodypart_overlay/mutant/body_hair/get_style_images(datum/sprite_accessory/style)
	sprite_datum = style
	draw_color = "#FF0000"
	. = list()
	for(var/layer_postfix, layer_number in layers)
		for(var/image/hair as anything in get_overlay(null, layer_postfix, -layer_number))
			. += hair

/datum/bodypart_overlay/mutant/taur_body/get_style_images(datum/sprite_accessory/taur/style)
	. = ..()
	if(!style.tail_icon)
		return
	var/datum/bodypart_overlay/mutant/tail/taur/tail = new
	. += tail.get_style_images(style)
