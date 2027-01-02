/**
 * Which part of the character each pixel of a drawing (params["id"]) belongs to, for the page to tell what the pointer is on.
 * The page asks once the pointer comes over the character or the selected part has a new style, and gets the body drawn
 * again with each part in a colour of its own: part N of "parts" is rgb(N * 8, 255 - N * 8, 128). Of its clothes, only what
 * the head wears is on it. A new colour leaves the parts where they were, and the page keeps the ones it has (params["have"]).
 */
/datum/preference_middleware/character_preview/proc/send_parts(list/params, mob/user)
	var/atom/movable/screen/map_view/char_preview/view = preferences?.character_preview_view
	var/mob/living/carbon/human/dummy/body = view?.body
	if(QDELETED(body) || view.silicon_preview || isnull(preview) || preview["id"] != params["id"])
		return FALSE
	var/generation = window_generation
	var/list/parts = list()
	var/mutable_appearance/look = new
	look.overlays = character_preview_part_images(body, parts)
	var/list/walk = character_preview_walk(look, stretch = character_preview_stretches(body))
	var/list/effects = character_preview_effects(body, walk["height"], walk["y"])
	var/list/drawn = draw_preview(walk)
	forget_unshown(drawn?["name"])
	if(isnull(drawn) || session_over(generation) || preview?["id"] != params["id"])
		return FALSE
	var/key = md5("[drawn["name"]] [json_encode(effects)]")
	var/list/update = list("character_preview_parts_for" = params["id"])
	if(params["have"] != key)
		update["character_preview_parts"] = drawn + effects + list("key" = key, "parts" = parts)
	send_preview_update(update)
	return FALSE

/**
 * Everything a preview body draws but the clothes below its head, each image filled with its part's colour. Adds the parts to
 * `parts`, each by the preference that styles it, or "head" or "body" for what has none.
 */
/proc/character_preview_part_images(mob/living/carbon/human/dummy/body, list/parts)
	. = list()
	var/list/headwear = list()
	for(var/worn_layer in list(HEAD_LAYER, FACEMASK_LAYER, GLASSES_LAYER, EARS_LAYER))
		if(body.overlays_standing[worn_layer])
			headwear += body.overlays_standing[worn_layer]
	// Under everything else, so a hat doesn't cover the hair or ears that can be picked
	for(var/mutable_appearance/worn as anything in character_preview_fill_part(headwear, "head", parts))
		worn.layer = -TOTAL_LAYERS - 1
		. += worn
	var/list/limbs = body.get_bodyparts()
	// The limbs with all that's on them, then what's a part of its own once more on top, so what both draw is the part's.
	for(var/obj/item/bodypart/limb as anything in limbs)
		var/part = "body"
		if(limb.body_zone == BODY_ZONE_HEAD)
			part = "head"
		else if(limb.body_zone in GLOB.leg_zones)
			part = /datum/preference/choiced/digitigrade_legs::savefile_key
		. += character_preview_fill_part(body.limb_icon_cache[body.icon_render_keys[limb.body_zone]], part, parts)
	for(var/obj/item/bodypart/limb as anything in limbs)
		for(var/datum/bodypart_overlay/mutant/overlay in limb.bodypart_overlays)
			if(!overlay.can_draw_on_bodypart(limb, body))
				continue
			var/list/images = overlay.get_all_overlays(limb)
			for(var/image/drawn as anything in images)
				body.apply_height(drawn, overlay.offset_location)
			var/feature = istype(overlay, /datum/bodypart_overlay/mutant/tail/taur) ? FEATURE_TAUR : overlay.feature_key
			. += character_preview_fill_part(images, "feature_[feature]", parts)
	. += character_preview_fill_part(body.overlays_standing[EYES_LAYER], /datum/preference/color/eye_color::savefile_key, parts)
	. += character_preview_fill_part(body.overlays_standing[HAIR_LAYER], /datum/preference/choiced/hairstyle::savefile_key, parts)
	var/obj/item/bodypart/head/head = body.get_bodypart(BODY_ZONE_HEAD)
	var/list/facial_hair = head?.get_facial_hair_overlays()
	for(var/image/drawn as anything in facial_hair)
		body.apply_height(drawn, UPPER_BODY)
	. += character_preview_fill_part(facial_hair, /datum/preference/choiced/facial_hairstyle::savefile_key, parts)

/// Copies of a part's images and all that's on them in its colour. A see-through one is filled too, so what's behind it doesn't mix in.
/proc/character_preview_fill_part(list/images, part, list/parts)
	. = list()
	for(var/image/drawn as anything in images)
		if(PLANE_TO_TRUE(drawn.plane) == EMISSIVE_PLANE)
			continue
		parts |= part
		var/shade = parts.Find(part) * 8 / 255
		var/mutable_appearance/filled = new(drawn)
		filled.alpha = 255
		filled.color = list(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, shade, 1 - shade, 128 / 255, 0)
		// A wig's hair, for one, doesn't take the colour of what it's on
		if(length(drawn.overlays))
			filled.overlays = character_preview_fill_part(drawn.overlays, part, parts)
		. += filled

/// The facial hair alone, as get_hair_overlays() adds it.
/obj/item/bodypart/head/proc/get_facial_hair_overlays()
	if(is_husked || (owner?.obscured_slots & HIDEFACIALHAIR) || !(head_flags & HEAD_FACIAL_HAIR))
		return null
	return get_base_facial_hair_overlays()
