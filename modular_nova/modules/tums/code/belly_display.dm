/// The last size on the small sheets
#define LAST_SMALL_BELLY 10

/obj/item/belly_function
	/// Sprite states of the facings, in drawing order
	var/static/list/facings = list("FRONT", "BACK", "HORIZONTAL")
	/// Dummies draw the selected size directly on their standing sprite
	var/list/preview_facings
	/// The facings of each size a player sees, before anything is drawn over them
	var/alist/drawn_facings
	/// What the wearer draws over the small sheets, and over the large ones: overlay -> its insets (make_insets())
	var/list/list/inset_cache

/// Every player sees the sprite up to the size they allow. Zero clears it.
/obj/item/belly_function/proc/refresh_overlays(mob/living/carbon/human/user, size)
	last_size = size
	if(!isdummy(user))
		var/datum/component/character_visibility/character = user.GetComponent(/datum/component/character_visibility)
		character?.set_belly(size ? src : null)
		return
	if(preview_facings)
		user.cut_overlay(preview_facings)
	preview_facings = size ? build_facings(size) : null
	if(preview_facings)
		user.add_overlay(preview_facings)

/// Keep the item's worn offsets and layering when positioning each facing on the torso.
/obj/item/belly_function/proc/build_facings(size)
	RETURN_TYPE(/list)
	var/is_large = size > LAST_SMALL_BELLY
	var/is_teshari = ispath(rendered_species, /datum/species/teshari)
	var/sheet = is_large ? worn_icon_64x : worn_icon
	if(rendered_skintone)
		sheet = is_large ? skintone_worn_icon_64x : skintone_worn_icon
	else if(is_teshari)
		sheet = is_large ? worn_icon_teshari_64x : worn_icon_teshari
	// Center the larger sheet and lower the chest for Teshari
	var/offset = is_large ? -16 : 0

	var/old_color = color
	var/old_alpha = alpha
	color = draw_color
	if(ispath(rendered_species, /datum/species/jelly))
		alpha = 155
	. = list()
	for(var/facing in facings)
		var/facing_layer = facing == "BACK" ? BODY_BEHIND_LAYER : rendered_layer
		var/mutable_appearance/sprite = build_worn_icon(default_layer = facing_layer, override_file = sheet, override_state = "[base_icon_state]-[size]_[facing]")
		sprite.pixel_w += offset
		sprite.pixel_z += offset - (is_teshari ? 3 : 0)
		. += sprite
	color = old_color
	alpha = old_alpha

/// The outer image supplies the offset and opacity. The tinted sprite stays inside, last, so nothing drawn over it takes its color.
/obj/item/belly_function/proc/get_drawn_facings(size)
	RETURN_TYPE(/list)
	drawn_facings ||= alist()
	if(drawn_facings[size])
		return drawn_facings[size]
	. = list()
	for(var/mutable_appearance/sprite as anything in build_facings(size))
		var/mutable_appearance/composite = new(sprite)
		composite.appearance_flags |= KEEP_TOGETHER
		composite.color = COLOR_WHITE
		composite.alpha = sprite.alpha
		composite.overlays.Cut()
		sprite.pixel_w = 0
		sprite.pixel_z = 0
		sprite.alpha = 255
		composite.overlays += sprite
		. += composite.appearance
	drawn_facings[size] = .

/// The sprites block glows on a plane of the deck they were drawn on.
/obj/item/belly_function/on_changed_z_level(turf/old_turf, turf/new_turf, same_z_layer, notify_contents)
	. = ..()
	if(!same_z_layer)
		drawn_facings = null

/**
 * Draws the sprites players see on the wearer again. BLEND_INSET_OVERLAY keeps what's drawn over a sprite inside it, so
 * the wearer's foreground covers the sprite wherever the client sorts it.
 *
 * Arguments:
 * - bellies: What players see: their choices (BELLY_CHOICE()) -> /datum/character_look/belly.
 * - looks: What they see in place of the wearer's body, if they hide some of it: HIDE_DRAWN_* bits -> /datum/character_look.
 * - overlays: What everyone else sees on that body.
 * - redrawn: Whether the body or a look changed since the last time. If not, only sprites that are new are drawn.
 */
/obj/item/belly_function/proc/draw_bellies(alist/bellies, alist/looks, list/overlays, redrawn)
	var/list/old_insets = inset_cache || list(list(), list())
	inset_cache = redrawn ? list(list(), list()) : old_insets // only keep the ones that are still drawn
	for(var/choices, value in bellies)
		var/datum/character_look/belly/belly = value
		var/size = CHOSEN_BELLY(choices)
		var/list/drawn = get_drawn_facings(size)
		if(!redrawn && belly.facings == drawn)
			continue
		var/datum/character_look/look = looks[choices & HIDE_DRAWN_ALL]
		var/sheet = size > LAST_SMALL_BELLY ? 2 : 1
		var/list/known = inset_cache[sheet]
		var/list/over_back = list()
		for(var/overlay in (look ? look.overlays : overlays))
			var/list/insets = known[overlay]
			if(!insets)
				insets = old_insets[sheet][overlay] || make_insets(overlay, drawn[1])
				known[overlay] = insets
			over_back += insets
		var/list/over_front = list()
		for(var/image/inset as anything in over_back)
			if(inset.layer >= -rendered_layer)
				over_front += inset
		belly.draw(drawn, list(over_front, over_back, over_front), look?.image)

/// The belly some players see on its wearer, as an image for each facing.
/datum/character_look/belly
	/// What the images show without their insets
	var/list/facings

/datum/character_look/belly/New(atom/movable/body)
	images = list(image(loc = body), image(loc = body), image(loc = body))

/**
 * Brings the images up to date.
 *
 * Arguments:
 * - new_facings: What each of them shows without any insets.
 * - insets: The insets of each.
 * - body_look: The image shown in the body's place, if there is one. The body hands nothing on to other images then.
 */
/datum/character_look/belly/proc/draw(list/new_facings, list/list/insets, image/body_look)
	for(var/index in 1 to length(images))
		var/image/shown = images[index]
		var/mutable_appearance/facing = new_facings[index]
		if(facings != new_facings)
			shown.appearance = facing
		var/list/parts = insets[index] + facing.overlays
		if(!(parts ~= shown.overlays))
			shown.overlays = parts
		if(!body_look)
			continue
		shown.appearance_flags = facing.appearance_flags | (body_look.appearance_flags & (KEEP_APART | PIXEL_SCALE))
		shown.color = body_look.color
		shown.alpha = facing.alpha * body_look.alpha / 255
		shown.transform = body_look.transform
	facings = new_facings

/// Only the fixed species masks live beyond the current stack. Players download what's returned, so it's the one sprite
/// that's drawn and not its whole sheet.
/obj/item/belly_function/proc/get_masked_icon(source_icon, source_iconstate, mask_iconstate)
	var/static/list/mask_icons = list()
	if(!mask_icons[mask_iconstate])
		mask_icons[mask_iconstate] = icon('modular_nova/modules/tums/icons/helpers.dmi', mask_iconstate)
	var/icon/masked_icon = icon(source_icon, source_iconstate)
	masked_icon.Blend(mask_icons[mask_iconstate], ICON_MULTIPLY)
	return masked_icon

/// prepare_bodypart_overlays groups plain limbs at the same layer. Compare the entire holder
/// appearance so a root with any tint, transform, offset, filters or emissive plane stays intact.
/obj/item/belly_function/proc/grouped_limbs(mutable_appearance/holder)
	if(holder.icon || (holder.layer != -BODYPARTS_LAYER && holder.layer != -BODYPARTS_HIGH_LAYER))
		return
	var/list/limbs = holder.overlays
	if(holder.plane != FLOAT_PLANE || length(limbs) < 2)
		return
	var/mutable_appearance/neutral = mutable_appearance(layer = holder.layer)
	neutral.overlays += limbs
	if(neutral.appearance != holder)
		return
	for(var/mutable_appearance/limb as anything in limbs)
		if(limb.layer != holder.layer || !is_plain_bodypart_sprite(limb))
			return
	return limbs

/**
 * Returns the insets that draw one of the wearer's overlays over the sprite, or none if every facing is above it. Only arms
 * move above the belly. A chest in the same holder keeps its own layer.
 *
 * Arguments:
 * - overlay: The overlay.
 * - composite: Any facing from the sheet. The insets make up for its offset.
 */
/obj/item/belly_function/proc/make_insets(mutable_appearance/overlay, mutable_appearance/composite)
	RETURN_TYPE(/list)
	/// Some unique hand and leg types have a mask of their own
	var/static/list/hand_masks = list(
		SPECIES_TESHARI = "offhand_clip_teshari",
		SPECIES_VOX_PRIMALIS = "offhand_clip_vox_primalis",
	)
	var/static/list/shoe_masks = list(
		SPECIES_TESHARI = "shoe_clip_teshari",
		SPECIES_VOX_PRIMALIS = "shoe_clip_vox_primalis",
	)
	var/datum/species/species = rendered_species
	. = list()
	for(var/mutable_appearance/part as anything in (grouped_limbs(overlay) || list(overlay)))
		var/is_arm = part.layer == -BODYPARTS_LAYER && findtextEx(part.icon_state, "_arm")
		if(part.layer < -BODY_BEHIND_LAYER && !is_arm)
			continue
		var/image/inset = image(part)
		if(is_arm)
			inset.layer = -BODYPARTS_HIGH_LAYER
		if(inset.icon)
			if(inset.layer == -HANDS_LAYER || inset.layer == -GLOVES_LAYER || inset.layer == -BODYPARTS_HIGH_LAYER)
				inset.icon = get_masked_icon(inset.icon, inset.icon_state, hand_masks[initial(species.id)] || "offhand_clip")
			else if(inset.layer == -SHOES_LAYER)
				inset.icon = get_masked_icon(inset.icon, inset.icon_state, shoe_masks[initial(species.id)] || "shoe_clip")
		inset.blend_mode = BLEND_INSET_OVERLAY
		inset.pixel_w -= composite.pixel_w
		inset.pixel_z -= composite.pixel_z
		. += inset.appearance

#undef LAST_SMALL_BELLY
