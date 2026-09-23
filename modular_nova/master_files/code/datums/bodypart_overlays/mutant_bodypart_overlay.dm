/// The greatest amount of colors that can be in a matrixed bodypart_overlay.
#define MAX_MATRIXED_COLORS 3
/// Default value for alpha, making it fully opaque.
#define ALPHA_OPAQUE 255

/datum/bodypart_overlay/mutant
	/// Alpha value associated to the overlay, to be inherited from the parent limb.
	var/alpha = ALPHA_OPAQUE
	/// An associative list of color indexes (i.e. "1") to boolean that says
	/// whether or not that color should get an emissive overlay. Can be null.
	var/list/emissive_eligibility_by_color_index
	/// A simple list of indexes to color (as we don't want to color emissives, MOD overlays or inner ears)
	var/list/overlay_indexes_to_color
	/// Where each overlay from get_images() would sit if every layer had art for every color.
	/// Colors and emissive prefs are looked up by this, as layers skip the colors they have no art for.
	var/list/overlay_slots
	/// A simple cache of what the last icon_states built were.
	/// It's really only there to help with debugging what's happening.
	var/list/last_built_icon_states


/**
 * Allows us to set the appearance from data that's located within the provided DNA,
 * for a little more control over what exactly is displayed.
 *
 * Arguments:
 * * dna - The `/datum/dna` datum from which we're going to be extracting the data to set the
 * * accessory_name - instead of using the name from mutant_bodyparts[feature_key] you can optionally pass one explicitly
 * * feature_key - same as with accessory_key, you can optionally pass a feature_key explicitly
 * appearance.
 */
/datum/bodypart_overlay/mutant/proc/set_appearance_from_dna(datum/dna/dna, accessory_name, feature_key, obj/item/bodypart/limb)
	if(isnull(feature_key)) // if not explicitly set, just use the feature_key of the bodypart_overlay
		feature_key = src.feature_key
	var/list/mutantparts_list = dna.mutant_bodyparts
	if(isnull(mutantparts_list[feature_key]))
		return FALSE
	var/datum/mutant_bodypart/mutant_part = mutantparts_list[feature_key]
	sprite_datum = fetch_sprite_datum_from_name(accessory_name ? accessory_name : mutant_part.name)
	draw_color = mutant_part.get_colors()
	emissive_eligibility_by_color_index = mutant_part.get_emissive_tri_bool_list()
	return TRUE

// We do this here like this so that we handle matrixed color bodypart overlays and emissives.
/datum/bodypart_overlay/mutant/get_overlay(obj/item/bodypart/limb, layer_index, layer_real)
	inherit_color(limb) // If draw_color is not set yet, go ahead and do that (matches upstream, needed for ORGAN_COLOR_INHERIT overlays)
	var/list/images = get_images(limb, layer_index, layer_real)
	color_images(images, limb, layer_index)
	var/image_flags = get_sprite_overlay_flags(limb?.owner)
	. = list()
	for(var/image in images)
		.[image] = image_flags
	add_emissives(., images, limb, layer_index)
	dirt_shape_overlay(., limb, layer_index)


/**
 * Returns the overlay flags for this overlay's sprites.
 *
 * Bodypart textures are filters centered on each sprite, one tile wide. Sprites bigger than a tile,
 * like wings, taurs and big ears, get the wide or tall flag so the texture covers all of them.
 * Sizes come from the icon file itself, not the sprite accessory's dimensions, which only matter when centering.
 *
 * Arguments:
 * - owner: The mob the sprites are drawn for, since some accessories pick their icon per mob. Can be null.
 */
/datum/bodypart_overlay/mutant/proc/get_sprite_overlay_flags(mob/living/carbon/human/owner)
	. = overlay_flags
	if(!(. & LIMB_OVERLAY_TEXTURED))
		return
	var/sprite_icon = sprite_datum.get_special_icon(owner, src)
	if(!sprite_icon)
		return
	var/list/dimensions = get_icon_dimensions(sprite_icon)
	if(dimensions["width"] > ICON_SIZE_X)
		. |= LIMB_OVERLAY_WIDE_ICON
	if(dimensions["height"] > ICON_SIZE_Y)
		. |= LIMB_OVERLAY_TALL_ICON


/// Generate a unique key based on our sprites. So that if we've aleady drawn these sprites,
/// they can be found in the cache and wont have to be drawn again (blessing and curse, but mostly curse)
/datum/bodypart_overlay/mutant/icon_render_key(obj/item/bodypart/limb)
	RETURN_TYPE(/list)
	. = list()
	. += "[get_base_icon_state()]"
	. += "[get_feature_key_for_overlay()]"
	. += "[sprite_datum.get_special_icon(limb?.owner, src)]"
	for(var/layer_postfix, layer_number in layers)
		. += "layer=[layer_postfix]:[layer_number]"

	// MOD overlays on mutant parts
	var/hardlight_theme = sprite_datum?.get_hardlight_theme_key(limb?.owner)
	if(hardlight_theme)
		. += "MOD_[hardlight_theme]"

	// A dye (set_dye_color()) colours the whole part over its own colours, as color_images() draws it.
	var/colour = dye_color || draw_color
	if(islist(colour))
		for(var/sub_color in colour)
			. += "[sub_color]"

	else
		. += "[colour]"

	if(alpha != ALPHA_OPAQUE)
		. += "[alpha]"

	if(emissive_eligibility_by_color_index)
		for(var/emissive_boolean in emissive_eligibility_by_color_index)
			. += emissive_boolean

	dirt_shape_render_key(., limb)
	return .


/**
 * Helper to fetch the `feature_key` of the bodypart_overlay, so that it can be
 * overriden in the cases where `feature_key` is not what we want to use here.
 */
/datum/bodypart_overlay/mutant/proc/get_feature_key_for_overlay()
	return sprite_datum?.feature_key_override || feature_key


/datum/bodypart_overlay/mutant/can_draw_on_bodypart(obj/item/bodypart/bodypart_owner, mob/living/carbon/owner)
	if(!..())
		return FALSE
	var/mob/living/carbon/human/human = owner || bodypart_owner.owner
	if(!istype(human))
		return TRUE
	// The accessory reads this overlay's own state, as wings read their slot_blocker.
	return !isnull(sprite_datum) && !sprite_datum.is_hidden(human, src)


/// Get the images we need to draw on the person. Called from get_overlay() which is called from _bodyparts.dm.
/// `limb` can be null.
/// This is different from the base procs as it allows for multiple overlays to
/// be generated for one bodypart_overlay. Useful for matrixed color mutant bodyparts.
/datum/bodypart_overlay/mutant/proc/get_images(obj/item/bodypart/limb, layer_index, layer_real)
	if(!sprite_datum)
		CRASH("Trying to call get_images() on [type] while it didn't have a sprite_datum. This shouldn't happen, report it as soon as possible.")

	var/returned_images = list()
	var/gender = limb?.limb_gender || "m"

	overlay_indexes_to_color = list()
	overlay_slots = list()

	var/mob/living/carbon/human/owner = limb?.owner
	var/sprite_icon = sprite_datum.get_special_icon(owner, src)
	// Every state in each icon file, read once for the round.
	var/static/list/sprite_states_by_icon = list()
	var/list/sprite_states = sprite_icon && sprite_states_by_icon[sprite_icon]
	if(sprite_icon && !sprite_states)
		sprite_states = list()
		for(var/state in icon_states(sprite_icon))
			sprite_states[state] = TRUE
		sprite_states_by_icon[sprite_icon] = sprite_states

	last_built_icon_states = list()

	var/mutable_appearance/mod_overlay
	var/datum/mod_theme/mod_theme = sprite_datum.get_mod_overlay_theme(owner)
	if(mod_theme)
		mod_overlay = mutable_appearance(layer = layer_real)
		if(sprite_datum.center)
			center_image(mod_overlay, sprite_datum.special_x_dimension ? sprite_datum.get_special_x_dimension(owner) : sprite_datum.dimension_x, sprite_datum.dimension_y)

	var/list/color_layer_states = list()
	if(sprite_datum.color_src == USE_MATRIXED_COLORS)
		for(var/_color_index, color_layer_name in sprite_datum.color_layer_names)
			color_layer_states += build_icon_state_nova(gender, layer_index, color_layer_name)
	else
		color_layer_states += build_icon_state_nova(gender, layer_index)

	var/slot = 0
	for(var/color_layer_state in color_layer_states)
		slot++
		// A layer may lack art for some colors; drawing those would only make blank overlays and bad emissives.
		if(!sprite_states?[color_layer_state])
			continue

		var/mutable_appearance/color_layer_image = get_singular_image(color_layer_state, layer_index, layer_real, owner, icon_override = sprite_icon, limb = limb)
		returned_images += color_layer_image
		overlay_indexes_to_color += length(returned_images)
		overlay_slots += slot

		if(mod_overlay)
			var/mod_icon = sprite_datum.get_custom_mod_icon(color_layer_image, mod_theme)
			mod_overlay.add_overlay(mutable_appearance(mod_icon))

	if(sprite_datum.has_inner)
		slot++
		var/inner_state = build_icon_state_nova(gender, layer_index, feature_key_suffix = "inner")
		if(sprite_states?[inner_state])
			returned_images += get_singular_image(inner_state, layer_index, layer_real, owner, icon_override = sprite_icon, limb = limb)
			overlay_slots += slot

	// Gets the icon_state of a single or matrix colored accessory and overlays it with a texture
	if(mod_overlay)
		returned_images += mod_overlay
		overlay_slots += slot + 1

	return returned_images


// Cybernetic cat ears - special case - need a unique version for each inner color.
/datum/bodypart_overlay/mutant/cat_ears/cybernetic/icon_render_key(obj/item/bodypart/limb)
	. = ..()
	. += inner_color


/// Colors the given overlays list. Limb can be null.
/// This is different from the base procs as it allows for multiple overlays to be colored at once.
/// Useful for matrixed color mutant bodyparts.
/datum/bodypart_overlay/mutant/proc/color_images(list/image/overlays, obj/item/bodypart/limb, layer_index)
	if(!sprite_datum || !overlays)
		return

	if(limb?.is_husked)
		if(sprite_datum.color_src == USE_MATRIXED_COLORS) //Matrixed+husk needs special care, otherwise we get sparkle dogs
			draw_color = HUSK_COLOR_LIST
		else
			draw_color = "#AAA" //The gray husk color

	alpha = limb?.alpha || ALPHA_OPAQUE
	// A dye (set_dye_color()) colours every colour layer of the part, over its own colours; a husk keeps its grey.
	var/colour = (dye_color && !limb?.is_husked) ? dye_color : draw_color

	for(var/index_to_color in overlay_indexes_to_color)
		if(index_to_color > length(overlays))
			break

		var/image/overlay = overlays[index_to_color]
		var/color_slot = overlay_slots[index_to_color]

		switch(sprite_datum.color_src)
			if(USE_ONE_COLOR)
				overlay.color = islist(colour) ? colour[color_slot] : colour

			if(USE_MATRIXED_COLORS)
				if (color_slot > length(colour))
					overlay.color = islist(colour) ? colour[length(colour)] : colour
				else
					overlay.color = islist(colour) ? colour[color_slot] : colour

			else
				overlay.color = limb?.color

		overlay.alpha = alpha


/**
 * Helper to generate the icon_state for the bodypart_overlay we're trying to draw.
 *
 * Arguments:
 * * gender - The gender of the limb. Can be "f" or "m".
 * * layer_index - The icon state postfix of the layer being drawn (e.g. EXTERNAL_FRONT = "FRONT").
 * * color_layer - The color_layer of this icon_state, if any. Should be either "primary", "secondary", "tertiary" or `null`.
 * Defaults to `null`.
 * * feature_key_suffix - A string that will be directly appended to the result
 * of `get_feature_key_for_overlay()`. Defaults to `null`.
 */
/datum/bodypart_overlay/mutant/proc/build_icon_state_nova(gender, layer_index, color_layer = null, feature_key_suffix = null)
	var/list/icon_state_builder = list()

	icon_state_builder += sprite_datum.gender_specific ? gender : "m" //Male is default because sprite accessories are so ancient they predate the concept of not hardcoding gender
	icon_state_builder += get_feature_key_for_overlay() + feature_key_suffix
	icon_state_builder += get_base_icon_state()
	icon_state_builder += layer_index

	if(color_layer)
		icon_state_builder += color_layer

	var/built_icon_state = icon_state_builder.Join("_")

	LAZYADD(last_built_icon_states, built_icon_state)

	return built_icon_state


/**
 * Helper to generate one individual image for a multi-image overlay.
 * Very similar to get_image(), just a little simplified.
 *
 * Arguments:
 * * image_icon_state - The icon_state of the mutable_appearance we want to get.
 * * layer_index - The icon state postfix of the layer being drawn.
 * * layer_real - The actual (negative, float) layer the appearance will be drawn on.
 * * owner - The owner of the limb this is drawn on. Can be null.
 * * icon_override - The icon to use for the mutable_appearance, rather than
 * `sprite_datum.icon`. Default is `null`, and its value will be used if it's
 * anything else.
 */
/datum/bodypart_overlay/mutant/proc/get_singular_image(image_icon_state, layer_index, layer_real, mob/living/carbon/human/owner, icon_override = null, obj/item/bodypart/limb)
	// We get from icon_override if it is filled, and from sprite_datum.icon if not.
	var/mutable_appearance/appearance = mutable_appearance(icon_override || sprite_datum.get_special_icon(owner, src), image_icon_state, layer = layer_real)

	if(sprite_datum.center)
		center_image(appearance, sprite_datum.special_x_dimension ? sprite_datum.get_special_x_dimension(owner) : sprite_datum.dimension_x, sprite_datum.dimension_y)

	return appearance


/**
 * Adds glow or blockers to the emissive plane in the same order as the visible color layers.
 *
 * Arguments:
 * * output - The list of overlays to their flags, which the emissive overlays are added to.
 * * overlays - The list of mutable appearances previously generated and colored.
 * * limb - The limb containing this bodypart_overlay. Cannot be null, otherwise
 * there's going to be issues with how the emissives are generated, so it won't
 * add them if the limb is missing, somehow.
 * * layer_index - The icon state postfix of the layer being drawn. Every sprite on a
 * layer listed in the sprite accessory's `emissive_layers` glows, regardless of prefs.
 */
/datum/bodypart_overlay/mutant/proc/add_emissives(list/output, list/mutable_appearance/overlays, obj/item/bodypart/limb, layer_index)
	if(!limb)
		return

	var/max_emissive_index = min(MAX_MATRIXED_COLORS, length(emissive_eligibility_by_color_index))
	var/emissive_layer = (layer_index in sprite_datum.emissive_layers)
	for(var/index = 1 to length(overlays))
		var/mutable_appearance/overlay = overlays[index]
		if(!overlay.icon) // The MOD texture container has no sprite of its own.
			continue
		// APHELION EDIT ADDITION START - CUSTOMIZATION_CI_FIXES
		// Matrixed accessories may have a color channel on only some layers.
		// Keep its slot for color indexing, but an absent sprite has no glow or blocker.
		if(sprite_datum.color_src == USE_MATRIXED_COLORS && !icon_exists(overlay.icon, overlay.icon_state))
			continue
		// APHELION EDIT ADDITION END
		var/mutable_appearance/emissive_overlay
		if(emissive_layer || (color_index <= max_emissive_index && emissive_eligibility_by_color_index[color_index]))
			emissive_overlay = emissive_appearance(overlay.icon, overlay.icon_state, offset_spokesman = limb, layer = overlay.layer)
		else if(blocks_emissive != EMISSIVE_BLOCK_NONE)
			// Restore the parent builder's blocking for non-emitting parts, including taur bodies.
			// An emitting layer already covers lower emissives; an extra blocker would double-mask translucent edges.
			emissive_overlay = emissive_blocker(overlay.icon, overlay.icon_state, limb, layer = overlay.layer, alpha = overlay.alpha)
		else
			continue
		// These helpers create fresh appearances and do not inherit center_image()'s offsets.
		emissive_overlay.pixel_w = overlay.pixel_w
		emissive_overlay.pixel_z = overlay.pixel_z
		output[emissive_overlay] = LIMB_OVERLAY_META


#undef MAX_MATRIXED_COLORS
#undef ALPHA_OPAQUE
