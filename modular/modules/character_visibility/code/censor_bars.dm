/// The DNA feature that keeps the look a player picked for their character's censor bars.
#define FEATURE_CENSOR_LOOK "censor_look"
/// The look of a character whose player picked none.
#define CENSOR_LOOK_BLACK "bar"
/// Blocks in the colour of the person's chest. Red in the icon is how much of that colour a block has, green how much white.
#define CENSOR_LOOK_MOSAIC "mosaic"

/// What players who hide this character's parts see there: a small bar with this look.
/datum/preference/choiced/censor_look
	category = PREFERENCE_CATEGORY_ERP
	savefile_identifier = PREFERENCE_CHARACTER
	savefile_key = "censor_look"
	should_update_preview = FALSE
	can_randomize = FALSE

/// Put all preview frames on the existing sheet, so changing the look never requests individual icons.
/datum/asset/spritesheet_batched/preferences/proc/insert_censor_bars()
	var/datum/preference/choiced/censor_look/bars = GLOB.preference_entries[/datum/preference/choiced/censor_look]
	for(var/look in bars.get_choices())
		var/frames = look == CENSOR_LOOK_MOSAIC ? 4 : 1
		for(var/place in list("chest", "tall", "flat", "behind"))
			var/facing = place == "behind" ? NORTH : SOUTH
			for(var/frame in 1 to frames)
				insert_icon("censor-[look]-[place]-[frame]", uni_icon('modular/modules/character_visibility/icons/censor_bars.dmi', "[look]_[place]", facing, frame))

/// Every look, by what its icon states start with.
/datum/preference/choiced/censor_look/init_possible_values()
	return list(
		CENSOR_LOOK_BLACK,
		"tape",
		CENSOR_LOOK_MOSAIC,
	)

/datum/preference/choiced/censor_look/create_default_value()
	return CENSOR_LOOK_BLACK

/datum/preference/choiced/censor_look/compile_constant_data()
	var/list/data = ..()
	data[CHOICED_PREFERENCE_DISPLAY_NAMES] = list(
		CENSOR_LOOK_BLACK = "Black bar",
		"tape" = "Hazard tape",
		CENSOR_LOOK_MOSAIC = "Mosaic",
	)
	return data

/datum/preference/choiced/censor_look/is_accessible(datum/preferences/preferences)
	return ..() && !CONFIG_GET(flag/disable_erp_preferences) && preferences.read_preference(/datum/preference/toggle/master_erp_preferences)

/datum/preference/choiced/censor_look/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	target.dna.features[FEATURE_CENSOR_LOOK] = value

/datum/component/character_visibility
	/// The colour of the person's bare chest, once a mosaic needed it (skin_color()).
	var/skin
	/// The chest's render key it was read under.
	var/skin_key

/**
 * Returns the bars some players see on a person, as overlays. A bar goes over each place where the person shows a part these
 * players hide, so they can still tell that the person is undressed: the chest, the groin, and behind. Pecs never get one, and
 * neither do copies of a person, like the one a wall portal shows.
 *
 * Arguments:
 * - hidden: What these players hide, as HIDE_DRAWN_* bits.
 */
/datum/component/character_visibility/proc/censor_bars(hidden)
	RETURN_TYPE(/list)
	. = list()
	if(person != parent)
		return
	var/open = NONE
	for(var/overlay, bits in hideable)
		open |= OPEN_PARTS(bits)
	open &= hidden
	if((open & HIDE_DRAWN_BREASTS) && !person.has_pecs())
		. += censor_bar("chest", HIDE_DRAWN_BREASTS, UPPER_BODY)
	var/groin = open & (HIDE_DRAWN_PENIS | HIDE_DRAWN_TESTICLES | HIDE_DRAWN_VAGINA)
	if(groin)
		. += censor_bar((groin & ~HIDE_DRAWN_VAGINA) ? "tall" : "flat", groin, LOWER_BODY)
	var/behind = open & (HIDE_DRAWN_BUTT | HIDE_DRAWN_ANUS)
	if(behind)
		. += censor_bar("behind", behind, LOWER_BODY)

/**
 * Returns one bar. It's drawn on the layer of the highest part it stands in for, so whatever covers that part covers the bar.
 *
 * Arguments:
 * - shape: What its icon state ends with.
 * - parts: The parts it stands in for, as HIDE_DRAWN_* bits.
 * - body_area: What it moves with on short and tall people, UPPER_BODY or LOWER_BODY.
 */
/datum/component/character_visibility/proc/censor_bar(shape, parts, body_area)
	var/bar_layer = -BUTT_LAYER // some parts are drawn behind the body, and the bar never is
	for(var/overlay, bits in hideable)
		if(OPEN_PARTS(bits) & parts)
			var/image/part = overlay
			bar_layer = max(bar_layer, part.layer)
	var/look = person.dna?.features[FEATURE_CENSOR_LOOK] || CENSOR_LOOK_BLACK
	var/mutable_appearance/bar = mutable_appearance('modular/modules/character_visibility/icons/censor_bars.dmi', "[look]_[shape]", bar_layer)
	if(look == CENSOR_LOOK_MOSAIC)
		var/list/channels = rgb2num(skin_color())
		bar.color = list(channels[1] / 255, channels[2] / 255, channels[3] / 255, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0)
	person.apply_height(bar, body_area)
	if(isteshari(person))
		bar.pixel_z -= 3
	return bar.appearance

/// Returns the colour of the person's bare chest. It's read again once the chest is drawn another way, but not for dirt on it.
/datum/component/character_visibility/proc/skin_color()
	var/key = person.icon_render_keys[BODY_ZONE_CHEST]
	if(key != skin_key && (!skin || !findtextEx(key, DIRT_PRIVATE_KEY)))
		skin_key = key
		skin = person.bare_chest_color()
	return skin

/// Returns the colour in the middle of the chest as it's drawn, so with fur, markings and paint, but without breasts.
/mob/living/carbon/human/proc/bare_chest_color()
	var/list/images = limb_icons_for(get_bodypart(BODY_ZONE_CHEST), icon_render_keys[BODY_ZONE_CHEST], FALSE)
	var/mutable_appearance/chest = new
	chest.overlays = SScharacter_visibility.strip_overlays(images, HIDE_DRAWN_ALL) || images
	var/icon/middle = getFlatIcon(chest, SOUTH, no_anim = TRUE, clip_bounds = list(16, 15, 17, 16))
	var/list/total = list(0, 0, 0)
	var/drawn = 0
	for(var/column in 1 to 2)
		for(var/row in 1 to 2)
			var/pixel = middle.GetPixel(column, row)
			if(!pixel)
				continue
			drawn++
			var/list/channels = rgb2num(pixel)
			for(var/channel in 1 to 3)
				total[channel] += channels[channel]
	return drawn ? rgb(total[1] / drawn, total[2] / drawn, total[3] / drawn) : COLOR_GRAY

#undef FEATURE_CENSOR_LOOK
#undef CENSOR_LOOK_BLACK
#undef CENSOR_LOOK_MOSAIC
