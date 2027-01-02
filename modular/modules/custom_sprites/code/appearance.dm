/datum/dna
	/// This owner's hair drawing; DNA and head snapshots are copied independently.
	var/list/custom_hair
	/// This owner's facial hair drawing; DNA and head snapshots are copied independently.
	var/list/custom_facial_hair
	/// Body zone -> paint inherited by newly created limbs.
	var/list/custom_limb_markings

/// Appearance copies honor the master preference without changing saved layer settings, appendages' included.
/proc/custom_sprite_appearance_drawing(list/drawing, allow_emissives)
	if(!drawing)
		return null
	var/list/result = deep_copy_list(drawing)
	result["emissive"] = custom_sprite_emissive_settings(allow_emissives ? result["emissive"] : FALSE)
	for(var/_key, appendage in result["appendages"])
		appendage["emissive"] = custom_sprite_emissive_settings(allow_emissives ? appendage["emissive"] : FALSE)
	return result

/**
 * Character setup's dummy stretches as one piece, with height maps that only cover its own tile, so
 * anything drawn above the head (tall hair, lifted hairstyles, tall hats) would stay put as the head
 * moved and tear where the tile ends. Each map carries on 32 rows upward as its top row, moved up so
 * its own rows stay on the tile, and everything above the tile moves as the head does. A transparent
 * spacer as tall as the maps keeps the rows they lift from being cut off at the top.
 */
/mob/living/carbon/human/dummy/apply_height(image/appearance, body_area)
	. = ..()
	if(appearance != src || body_area != ENTIRE_BODY)
		return
	var/static/list/tall_maps = list()
	var/stretched = FALSE
	for(var/list/filter_info as anything in filter_data)
		if(filter_info["type"] != "displace")
			continue
		var/icon/map = filter_info["icon"]
		if(!map)
			continue
		tall_maps[map] ||= custom_sprite_extend_up(map, 64)
		modify_filter(filter_info["name"], list("icon" = tall_maps[map], "y" = 16))
		stretched = TRUE
	if(stretched)
		// The body is drawn only as far as its images reach, so rows lifted past the top need room to land in.
		var/static/mutable_appearance/headroom = mutable_appearance(custom_sprite_blank_icon(32, 64))
		add_overlay(headroom)

/obj/item/bodypart/head
	/// This owner's hair drawing; DNA and head snapshots are copied independently.
	var/list/custom_hair
	/// This owner's facial hair drawing; DNA and head snapshots are copied independently.
	var/list/custom_facial_hair

/// The drawing this head carries for one head target.
/obj/item/bodypart/head/proc/custom_head_drawing(target)
	return target == "facial_hair" ? custom_facial_hair : custom_hair

/// Replaces the drawing this head carries for one head target.
/obj/item/bodypart/head/proc/set_custom_head_drawing(target, list/drawing)
	if(target == "facial_hair")
		custom_facial_hair = drawing
	else
		custom_hair = drawing

/// A hairstyle with no accessory datum, such as one that no longer exists, has nothing to draw with. This nameless
/// accessory is never selectable; it only lets those heads carry custom paint.
/datum/sprite_accessory/hair/custom_sprite_blank
	icon_state = SPRITE_ACCESSORY_NONE

/datum/sprite_accessory/hair/custom_sprite_blank/get_overlays(list/hair_masks, image_dir)
	return list()

/// A bald base whose custom hair canvas is CUSTOM_SPRITE_TALL_HEIGHT tall, for hair that reaches well above the head as Afro (Huge) does.
/datum/sprite_accessory/hair/custom_sprite_blank/tall
	name = CUSTOM_SPRITE_TALL_HAIRSTYLE
	natural_spawn = FALSE

/// The accessory this head's hair draws with: the real one, or the nameless blank so a head without one can carry paint.
/obj/item/bodypart/head/proc/custom_sprite_hair_accessory()
	var/static/datum/sprite_accessory/hair/custom_sprite_blank/blank = new
	return SSaccessories.hairstyles_list[hairstyle] || (custom_hair ? blank : null)

/// Shaved faces register no accessory datum, so paint needs the same nameless stand-in.
/datum/sprite_accessory/facial_hair/custom_sprite_blank
	icon_state = SPRITE_ACCESSORY_NONE

/// The accessory this head's facial hair draws with: the real one, or the nameless blank so a shaved face can carry paint.
/obj/item/bodypart/head/proc/custom_sprite_facial_hair_accessory()
	var/static/datum/sprite_accessory/facial_hair/custom_sprite_blank/blank = new
	return SSaccessories.facial_hairstyles_list[facial_hairstyle] || (custom_facial_hair ? blank : null)

/// Whether the head carries custom paint for any of `targets` (HEAD_HAIR, HEAD_FACIAL_HAIR). Paint is hair, even over a bald or shaved base style.
/mob/living/carbon/human/proc/has_custom_hair(targets = HEAD_HAIR)
	var/obj/item/bodypart/head/head = get_bodypart(BODY_ZONE_HEAD)
	return !!(((targets & HEAD_HAIR) && head?.custom_hair) || ((targets & HEAD_FACIAL_HAIR) && head?.custom_facial_hair))

/// Takes custom paint off `targets` (HEAD_HAIR, HEAD_FACIAL_HAIR) for the round along with the hair a shave or a cut to bald removes, redrawing once. Returns TRUE when there was paint.
/mob/living/carbon/human/proc/remove_custom_hair(targets = HEAD_HAIR)
	var/obj/item/bodypart/head/head = get_bodypart(BODY_ZONE_HEAD)
	if((targets & HEAD_HAIR) && (head?.custom_hair || dna?.custom_hair))
		head?.custom_hair = null
		dna?.custom_hair = null
		. = TRUE
	if((targets & HEAD_FACIAL_HAIR) && (head?.custom_facial_hair || dna?.custom_facial_hair))
		head?.custom_facial_hair = null
		dna?.custom_facial_hair = null
		. = TRUE
	if(.)
		update_hair()

/// Include explicit blank frames: a missing facing would fall back to the South mask.
/proc/custom_sprite_directional_mask(icon/source, geometry_key, list/directions, glowing)
	// Bounded cache of directional drawing emission and blocker masks.
	var/static/list/emissive_icons = list()
	var/list/selected = list()
	for(var/direction in GLOB.cardinals)
		if((directions?["[direction]"] == TRUE) == glowing)
			selected += direction
	if(!length(selected))
		return null
	if(length(selected) == 4)
		return source
	var/key = "[geometry_key]|[jointext(selected, ",")]"
	var/icon/cached = emissive_icons[key]
	if(cached)
		return cached
	var/icon/source_icon = icon(source)
	var/icon/masked = custom_sprite_blank_icon(source_icon.Width(), source_icon.Height())
	for(var/direction in selected)
		masked.Insert(icon(source_icon, "", direction), "", direction)
	return custom_sprite_cache_put(emissive_icons, key, masked)

/// Each head gets a private masked copy; the shared accessory cache is never painted.
/obj/item/bodypart/head/proc/get_custom_hair_paint(datum/sprite_accessory/hair/hairstyle, target = "hair")
	var/icon/cached = custom_sprite_paint_icon(custom_head_drawing(target))
	if(!cached)
		return null
	var/icon/paint = icon(cached)
	if(target == "facial_hair")
		return paint
	for(var/datum/hair_mask/mask as anything in owner?.hair_masks)
		var/icon/mask_icon = icon(mask.icon, mask.icon_state)
		mask_icon.Shift(SOUTH, hairstyle.y_offset)
		// Tall paint reaches above the mask, which carries on upward as its top row does.
		paint.Blend(custom_sprite_extend_up(mask_icon, paint.Height()), ICON_ADD)
	return paint

/**
 * The overlays this head's hair starts from, each with its base icon, as the hairstyle's get_overlays() gives them.
 * Untinted paint is blended into the base, so it takes the hair's colour and gradient. A hairstyle with no sprite,
 * such as Bald, carries paint on a blank.
 */
/obj/item/bodypart/head/proc/custom_hair_base_overlays(datum/sprite_accessory/hair/hairstyle, icon/paint, image_dir)
	RETURN_TYPE(/list)
	var/list/hair_overlays = hairstyle?.get_overlays(owner?.hair_masks, image_dir)
	if(!custom_hair)
		// With nothing blended in, the hairstyle's own file has the same picture, and drawing a preview needs no copy of it on disk.
		if(length(hair_overlays) && !LAZYLEN(owner?.hair_masks) && !LAZYLEN(hairstyle.hair_appendages_inner))
			var/image/base_overlay = hair_overlays[1]
			base_overlay.icon = hairstyle.icon
			base_overlay.icon_state = hairstyle.icon_state
		return hair_overlays
	if(!length(hair_overlays))
		var/icon/blank = custom_sprite_blank_icon()
		hair_overlays = list()
		hair_overlays[image(blank, layer = -HAIR_LAYER, dir = image_dir)] = blank
	if(paint && !custom_hair["tint"])
		var/image/base_overlay = hair_overlays[1]
		var/icon/base_icon = hair_overlays[base_overlay]
		base_icon.Blend(paint, ICON_OVERLAY)
		base_overlay.icon = base_icon // The image was made before the paint.
	return hair_overlays

/// Adds the painted layer for one head target to `hair_overlays`: its blocker, the tinted paint (with its gradient), then its glow. Hair's appendages follow.
/obj/item/bodypart/head/proc/append_custom_hair_paint_overlays(list/hair_overlays, icon/paint, datum/sprite_accessory/hair/hairstyle, dropped, target = "hair")
	if(!paint)
		return
	var/list/drawing = custom_head_drawing(target)
	var/facial = target == "facial_hair"
	// Hair can carry appendages without paint of its own.
	if(length(drawing["dirs"]))
		var/list/geometry = list(target, custom_sprite_pixel_hash(drawing), hairstyle.type, facial ? 0 : hairstyle.y_offset)
		if(!facial)
			for(var/datum/hair_mask/mask as anything in owner?.hair_masks)
				geometry += "[mask.icon]|[mask.icon_state]"
		// Legacy paint is merged into the base hair; its OFF mask must still cover base hair emission.
		append_custom_paint_image(hair_overlays, paint, drawing["tint"], drawing["emissive"], -HAIR_LAYER, json_encode(geometry), hairstyle, dropped, target, merged = !drawing["tint"])
	if(!facial)
		append_custom_appendage_overlays(hair_overlays, hairstyle, dropped)

/**
 * Adds one painted layer to `hair_overlays` where the head draws it: its blocker mask, the paint and
 * its gradient, then its glow mask.
 *
 * Arguments:
 * - tint: The drawing's colour filter. Paint without one follows the hair colour, as untinted paint
 *   merged into the hair always has.
 * - emissive: This layer's own per-view emission settings.
 * - layer: The paint's layer, -HAIR_LAYER or -OUTER_HAIR_LAYER.
 * - geometry_key: Identifies the paint's pixels and trimming for the shared mask caches.
 * - merged: The paint is already part of the hair's own image, so only its masks are added.
 */
/obj/item/bodypart/head/proc/append_custom_paint_image(list/hair_overlays, icon/paint, tint, list/emissive, layer, geometry_key, datum/sprite_accessory/hair/hairstyle, dropped, target = "hair", merged = FALSE)
	var/facial = target == "facial_hair"
	var/offset_x = 0
	var/offset_z = facial ? 0 : hairstyle.y_offset
	if(!facial && LAZYFIND(owner?.dna?.species?.offset_features, OFFSET_HAIR))
		offset_x = owner.dna.species.offset_features[OFFSET_HAIR][INDEX_W]
		offset_z += owner.dna.species.offset_features[OFFSET_HAIR][INDEX_Z]
	var/alpha_to_use = facial ? facial_hair_alpha : hair_alpha
	var/image/painted = image(paint, layer = layer, dir = dropped ? SOUTH : null)
	if(tint || merged)
		painted.appearance_flags |= RESET_COLOR
		painted.color = tint
	else
		set_overlay_hair_color(painted, hair_color)
	painted.alpha = alpha_to_use
	painted.pixel_x = offset_x
	painted.pixel_z = offset_z
	worn_face_offset?.apply_offset(painted)
	var/atom/location = loc || owner || src
	custom_sprite_append_mask(hair_overlays, paint, geometry_key, emissive, FALSE, painted, location, dropped)
	if(!merged)
		hair_overlays += painted
		// The base gradient is built from the accessory alone, so painted pixels need their own copy.
		var/gradient_key = custom_style_gradient_key(target)
		var/gradient_style = get_hair_gradient_style(gradient_key)
		var/datum/sprite_accessory/gradient = gradient_style != SPRITE_ACCESSORY_NONE ? custom_style_hair_gradients(target)[gradient_style] : null
		if(gradient)
			var/image/paint_gradient = get_gradient_overlay(paint, layer, gradient, get_hair_gradient_color(gradient_key), dropped)
			// The gradient sheet is 32 rows; over tall paint it carries on upward as its top row does.
			if(paint.Height() > 32)
				var/icon/tall_gradient = custom_sprite_extend_up(icon(gradient.icon, gradient.icon_state), paint.Height())
				tall_gradient.Blend(paint, ICON_ADD)
				paint_gradient.icon = tall_gradient
			paint_gradient.pixel_x += offset_x
			paint_gradient.pixel_z += offset_z
			if(alpha_to_use == 255)
				hair_overlays += paint_gradient
			else
				// Match native hair composition: blend first, then apply opacity once.
				hair_overlays -= painted
				var/image/shared_holder = image(layer = layer, dir = dropped ? SOUTH : null)
				shared_holder.alpha = alpha_to_use
				shared_holder.appearance_flags |= KEEP_TOGETHER
				var/image/opaque_paint = image(painted)
				opaque_paint.alpha = 255
				shared_holder.overlays += opaque_paint
				shared_holder.overlays += paint_gradient
				hair_overlays += shared_holder
	custom_sprite_append_mask(hair_overlays, paint, geometry_key, emissive, TRUE, painted, location, dropped)

/// Adds `paint`'s glow mask (`glowing`) or blocker mask to `overlays` for the facings whose emissive setting matches,
/// placed like `visible`. Adds nothing when no facing matches. Dropped heads and limbs face South.
/proc/custom_sprite_append_mask(list/overlays, icon/paint, geometry_key, list/emissive, glowing, image/visible, atom/location, dropped = FALSE)
	var/icon/masked = custom_sprite_directional_mask(paint, geometry_key, emissive, glowing)
	if(!masked)
		return
	var/mutable_appearance/mask = custom_sprite_emissive_mask(visible, location, glowing)
	mask.icon = masked
	if(dropped)
		mask = make_mutable_appearance_directional(mask, SOUTH)
	overlays += mask

/// Reuse the visible paint's placement; shared worn/bodypart preparation owns pose transforms.
/proc/custom_sprite_emissive_mask(image/source, atom/location, glowing)
	var/mutable_appearance/mask = glowing ? emissive_appearance(source.icon, source.icon_state, location, source.layer, source.alpha) : emissive_blocker(source.icon, source.icon_state, location, source.layer, source.alpha)
	// Leave dir unassigned so nested masks inherit the character's facing.
	// Copying an image's default South fixes the frame inside the emissive group.
	mask.pixel_x = source.pixel_x
	mask.pixel_y = source.pixel_y
	mask.pixel_w = source.pixel_w
	mask.pixel_z = source.pixel_z
	mask.transform = source.transform
	mask.filters = source.filters
	return mask

/// A drawing painted on a bodypart, clipped to the limb's own geometry. Subtypes keep a limb's zone, hand and taur paint apart.
/datum/bodypart_overlay/custom_marking
	layers = list("" = BODYPARTS_LAYER)
	draw_on_husks = HUSK_OVERLAY_NONE
	offset_location = ENTIRE_BODY
	overlay_flags = LIMB_OVERLAY_TEXTURED|LIMB_OVERLAY_CORE // Textured like the limb under it, so suit meshes skip it too
	/// Private drawing snapshot owned by this limb overlay.
	var/list/drawing
	/// Full drawing identity used to skip unchanged overlay updates.
	var/drawing_hash
	/// Pixel identity shared by cached masks with different appearance settings.
	var/drawing_pixel_hash
	/// Whether built icons go into the shared caches. Throwaway overlays, such as region-map scratch, skip them.
	var/cache_icons = TRUE

/// Takes a private copy of the drawing and records its identities; hand overlays follow their arm's aux layer.
/datum/bodypart_overlay/custom_marking/proc/set_drawing(list/new_drawing, obj/item/bodypart/limb)
	drawing = deep_copy_list(new_drawing)
	drawing_hash = custom_sprite_hash(drawing)
	drawing_pixel_hash = custom_sprite_pixel_hash(drawing)
	if(limb.aux_zone)
		set_layer("aux", limb.aux_layer)

/datum/bodypart_overlay/custom_marking/can_draw_on_bodypart(obj/item/bodypart/bodypart_owner, mob/living/carbon/owner)
	return ..() && drawing && !(bodypart_owner.bodyshape & BODYSHAPE_TAUR)

/datum/bodypart_overlay/custom_marking/icon_render_key(obj/item/bodypart/limb)
	return list("custom-marking", drawing_hash, drawing?["tint"], limb.body_zone, limb.bodyshape, limb.limb_gender, limb.is_dimorphic, limb.custom_sprite_icon_file(), custom_sprite_limb_state(limb), limb.aux_zone, limb.aux_layer, limb.markings_alpha)

/// Pixel caches depend on paint and mask geometry, not tint, opacity, emission or layer.
/datum/bodypart_overlay/custom_marking/proc/pixel_render_key(obj/item/bodypart/limb)
	return list("custom-marking", drawing_pixel_hash, limb.custom_sprite_icon_file(), custom_sprite_limb_state(limb), limb.aux_zone ? custom_sprite_limb_state(limb, TRUE) : null)

/datum/bodypart_overlay/custom_marking/get_image(obj/item/bodypart/limb, layer_index, layer_real)
	var/key = "[jointext(pixel_render_key(limb), "|")]|[layer_index]"
	var/icon/clipped = GLOB.custom_sprite_limb_icons[key]
	if(!clipped)
		clipped = clip_paint(custom_sprite_paint_icon(drawing, cache_icons), limb, layer_index)
		if(cache_icons)
			custom_sprite_cache_put(GLOB.custom_sprite_limb_icons, key, clipped)
	var/image/result = image(clipped, layer = layer_real)
	result.appearance_flags |= RESET_COLOR
	result.alpha = limb.markings_alpha
	return result

/// A copy of `paint`, or a blank without any, clipped to where this overlay shows on `limb` in one of its layers.
/datum/bodypart_overlay/custom_marking/proc/clip_paint(icon/paint, obj/item/bodypart/limb, layer_index)
	var/icon/clipped = paint ? icon(paint) : icon('icons/blanks/32x32.dmi', "nothing")
	clipped.Blend(custom_sprite_silhouette(limb, layer_index == "aux"), ICON_MULTIPLY)
	return clipped

/datum/bodypart_overlay/custom_marking/color_image(image/overlay, obj/item/bodypart/limb, layer_index)
	overlay.color = drawing?["tint"]

/// Bodypart overlays are collected after the normal leg split, so split our own overlays here.
/// Content keys avoid the runtime-icon reference reuse issue in generate_masked_leg().
/datum/bodypart_overlay/custom_marking/get_all_overlays(obj/item/bodypart/limb)
	. = ..()
	var/split_leg = !!limb.owner && (limb.body_zone in list(BODY_ZONE_L_LEG, BODY_ZONE_R_LEG))
	var/key = jointext(pixel_render_key(limb), "|")
	if(split_leg)
		var/list/split_overlays = list()
		var/overlay_index = 0
		for(var/image/overlay as anything in .)
			overlay_index++
			for(var/lower_layer in list(FALSE, TRUE))
				var/cache_key = "[key]|leg|[overlay_index]|[lower_layer]"
				var/icon/masked = GLOB.custom_sprite_limb_icons[cache_key]
				if(!masked)
					masked = icon(overlay.icon, overlay.icon_state)
					var/leg = limb.body_zone == BODY_ZONE_R_LEG ? "right_leg" : "left_leg"
					masked.Blend(icon('icons/mob/leg_masks.dmi', "[leg][lower_layer ? "_lower" : ""]"), ICON_MULTIPLY)
					if(cache_icons)
						custom_sprite_cache_put(GLOB.custom_sprite_limb_icons, cache_key, masked)
				var/image/split_overlay = image(overlay)
				split_overlay.icon = masked
				split_overlay.icon_state = ""
				split_overlay.layer = lower_layer ? -BODYPARTS_LOW_LAYER : -BODYPARTS_LAYER
				split_overlays += split_overlay
		. = split_overlays
	var/list/flagged_overlays = list()
	var/list/masks = list()
	var/index = 0
	for(var/image/overlay as anything in .)
		if(PLANE_TO_TRUE(overlay.plane) == EMISSIVE_PLANE)
			continue
		flagged_overlays[overlay] = overlay_flags
		index++
		var/geometry_key = "marking|[key]|split=[split_leg]|[index]|[overlay.layer]"
		custom_sprite_append_mask(masks, overlay.icon, geometry_key, drawing?["emissive"], TRUE, overlay, limb)
		if(blocks_emissive != EMISSIVE_BLOCK_NONE)
			custom_sprite_append_mask(masks, overlay.icon, geometry_key, drawing?["emissive"], FALSE, overlay, limb)
	// Each facing emits OR blocks; translucent edges must not receive both masks.
	for(var/mask in masks)
		flagged_overlays[mask] = LIMB_OVERLAY_META
	return flagged_overlays

/// Native layer ownership stays with the external organ; paint only reads this cached list.
/datum/bodypart_overlay/mutant/taur_body/proc/custom_sprite_layers()
	return layers

/// Lower-body paint uses the actual taur organ, never its invisible leg slots.
/datum/bodypart_overlay/custom_marking/taur
	overlay_flags = LIMB_OVERLAY_TEXTURED|LIMB_OVERLAY_WIDE_ICON // Textured like the taur body under it, suit meshes included

/// How far taur paint sits above each of the organ's own layers: less than the gap to any other mob layer.
#define CUSTOM_SPRITE_TAUR_PAINT_LIFT 0.001

/// Taur paint draws just above each of the organ's native layers, so the organ never covers it, whichever of the two the chest took last.
/datum/bodypart_overlay/custom_marking/taur/set_drawing(list/new_drawing, obj/item/bodypart/limb)
	. = ..()
	var/datum/bodypart_overlay/mutant/taur_body/taur = custom_sprite_taur_overlay(limb.owner)
	if(!taur)
		return
	var/list/paint_layers = list()
	for(var/layer_key, layer_number in taur.custom_sprite_layers())
		paint_layers[layer_key] = layer_number - CUSTOM_SPRITE_TAUR_PAINT_LIFT
	set_layers(paint_layers)

#undef CUSTOM_SPRITE_TAUR_PAINT_LIFT

/// Taur paint shows only while the taur organ itself draws on the chest.
/datum/bodypart_overlay/custom_marking/taur/can_draw_on_bodypart(obj/item/bodypart/bodypart_owner, mob/living/carbon/owner)
	var/datum/bodypart_overlay/mutant/taur_body/taur = custom_sprite_taur_overlay(owner)
	return ..() && taur?.can_draw_on_bodypart(bodypart_owner, owner)

/// Gives taur paint the height rule of the taur body under it, whichever of the two the chest draws first.
/datum/bodypart_overlay/custom_marking/taur/get_all_overlays(obj/item/bodypart/limb)
	var/datum/bodypart_overlay/mutant/taur_body/taur = custom_sprite_taur_overlay(limb.owner)
	if(taur)
		offset_location = taur.height_location()
	return ..()

/datum/bodypart_overlay/custom_marking/taur/pixel_render_key(obj/item/bodypart/limb)
	var/datum/bodypart_overlay/mutant/taur_body/taur = custom_sprite_taur_overlay(limb.owner)
	return list("custom-taur-marking", drawing_pixel_hash, limb.limb_gender, taur ? json_encode(custom_sprite_taur_key(taur, limb)) : "missing")

/datum/bodypart_overlay/custom_marking/taur/icon_render_key(obj/item/bodypart/limb)
	return pixel_render_key(limb) + list(drawing_hash, limb.markings_alpha)

/datum/bodypart_overlay/custom_marking/taur/clip_paint(icon/paint, obj/item/bodypart/limb, layer_index)
	var/icon/clipped = paint ? icon(paint) : custom_sprite_blank_icon(64)
	clipped.Blend(custom_sprite_taur_silhouette(limb.owner, layer_index), ICON_MULTIPLY)
	return clipped

/// The 64 by 32 paint is centered on the body's tile, as the organ's own wide icon is.
/datum/bodypart_overlay/custom_marking/taur/get_image(obj/item/bodypart/limb, layer_index, layer_real)
	. = ..()
	center_image(., 64, 32)

/// The taur zone's own paint on the chest.
/datum/bodypart_overlay/custom_marking/taur/zone

/// Refresh only the lower-body snapshot; ordinary limb and donor paint remain independent.
/mob/living/carbon/human/proc/sync_custom_taur_markings()
	var/obj/item/bodypart/chest = get_bodypart(BODY_ZONE_CHEST)
	if(!chest)
		return
	chest.apply_custom_marking(custom_sprite_taur_overlay(src) ? dna.custom_limb_markings?[CUSTOM_MARKING_ZONE_TAUR] : null, /datum/bodypart_overlay/custom_marking/taur/zone)

/// A limb zone's own paint.
/datum/bodypart_overlay/custom_marking/zone

/// Hand paint belongs to the arm limb, alongside that arm's own zone drawing.
/datum/bodypart_overlay/custom_marking/zone/hand

/// Applies this limb's zone drawing and, for arms, its hand drawing.
/obj/item/bodypart/proc/sync_custom_zone_markings(list/zone_drawings)
	apply_custom_marking(zone_drawings?[body_zone], /datum/bodypart_overlay/custom_marking/zone)
	for(var/hand_zone, arm_zone in GLOB.custom_marking_hand_arms)
		if(arm_zone == body_zone)
			apply_custom_marking(zone_drawings?[hand_zone], /datum/bodypart_overlay/custom_marking/zone/hand)

/// This limb's custom marking overlay of exactly this type. Hand paint is a subtype of zone paint on the same arm.
/obj/item/bodypart/proc/get_custom_marking(overlay_type)
	for(var/datum/bodypart_overlay/custom_marking/candidate in bodypart_overlays)
		if(candidate.type == overlay_type)
			return candidate

/// Puts a zone drawing on this limb as an overlay of `overlay_type`, replacing, updating or removing the one it has.
/obj/item/bodypart/proc/apply_custom_marking(list/drawing, overlay_type = /datum/bodypart_overlay/custom_marking/zone)
	var/datum/bodypart_overlay/custom_marking/overlay = get_custom_marking(overlay_type)
	if(!drawing)
		if(overlay)
			remove_bodypart_overlay(overlay, FALSE)
			qdel(overlay)
		return
	if(overlay?.drawing_hash == custom_sprite_hash(drawing))
		return
	if(!overlay)
		overlay = new overlay_type
		add_bodypart_overlay(overlay, FALSE)
		// Hand paint draws over arm paint on the same limb, whichever was created first.
		if(overlay_type == /datum/bodypart_overlay/custom_marking/zone)
			for(var/datum/bodypart_overlay/custom_marking/zone/hand/hand in LAZYCOPY(bodypart_overlays))
				remove_bodypart_overlay(hand, FALSE)
				add_bodypart_overlay(hand, FALSE)
	overlay.set_drawing(drawing, src)

/// Copies DNA drawings onto every part, limb and the head; with `refresh_body` the body redraw does the limbs and head through the component.
/mob/living/carbon/human/proc/sync_custom_sprite_appearance(refresh_body = FALSE)
	AddComponent(/datum/component/custom_sprite_appearance)
	sync_custom_part_paint()
	// A body refresh already snapshots markings through the component and hair through update_limb().
	if(refresh_body)
		update_body(is_creating = TRUE)
		return
	for(var/obj/item/bodypart/limb as anything in bodyparts)
		limb.sync_custom_zone_markings(dna.custom_limb_markings)
	sync_custom_taur_markings()
	var/obj/item/bodypart/head/head = get_bodypart(BODY_ZONE_HEAD)
	if(head)
		head.custom_hair = deep_copy_list(dna.custom_hair)
		head.custom_facial_hair = deep_copy_list(dna.custom_facial_hair)

/// Painted hair shades follow the new color; see custom_sprite_recolor_hair().
/mob/living/carbon/human/set_haircolor(hex_string, override, update = TRUE)
	var/obj/item/bodypart/head/head = get_bodypart(BODY_ZONE_HEAD)
	var/old_color = custom_style_normal_color(head?.hair_color || hair_color)
	. = ..(hex_string, override, FALSE)
	custom_sprite_recolor_hair(old_color)
	if(update)
		update_hair()

/// Painted facial hair shades follow the new color; see custom_sprite_recolor_hair().
/mob/living/carbon/human/set_facial_haircolor(hex_string, override, update = TRUE)
	var/obj/item/bodypart/head/head = get_bodypart(BODY_ZONE_HEAD)
	var/old_color = custom_style_normal_color(head?.facial_hair_color || facial_hair_color)
	. = ..(hex_string, override, FALSE)
	custom_sprite_recolor_hair(old_color, "facial_hair")
	if(update)
		update_hair()

/**
 * Carries painted hair shades along with a hair color change, the way the editor's palette does.
 *
 * Dyeing or recoloring hair moves paint drawn in the old shades to the matching new shade. Saved
 * custom colors and paint that isn't a hair shade keep their color. Temporary color overrides,
 * which leave the character's own hair color alone, change nothing.
 */
/mob/living/carbon/human/proc/custom_sprite_recolor_hair(old_color, target = "hair")
	var/obj/item/bodypart/head/head = get_bodypart(BODY_ZONE_HEAD)
	var/facial = target == "facial_hair"
	var/list/dna_drawing = facial ? dna?.custom_facial_hair : dna?.custom_hair
	var/list/head_drawing = head?.custom_head_drawing(target)
	if(!dna_drawing?["tint"] && !head_drawing?["tint"])
		return
	var/list/new_hair = custom_style_live_hair_context(src, target)
	if(new_hair["color"] == old_color)
		return
	var/list/old_hair = new_hair.Copy()
	old_hair["color"] = old_color
	var/datum/preferences/preferences = GLOB.preferences_datums[ckey]
	var/list/color_map = custom_style_hair_color_map(old_hair, new_hair, preferences?.read_preference(/datum/preference/custom_sprite_palette), target)
	if(!color_map)
		return
	if(facial)
		dna.custom_facial_hair = custom_style_recolor_drawing(dna_drawing, color_map) || dna_drawing
	else
		dna.custom_hair = custom_style_recolor_drawing(dna_drawing, color_map) || dna_drawing
	head?.set_custom_head_drawing(target, custom_style_recolor_drawing(head_drawing, color_map) || head_drawing)

/// Reapply on regenerated/species-replaced limbs; detached limbs retain their own snapshots.
/datum/component/custom_sprite_appearance
	dupe_mode = COMPONENT_DUPE_UNIQUE

/datum/component/custom_sprite_appearance/Initialize()
	if(!ishuman(parent))
		return COMPONENT_INCOMPATIBLE

/datum/component/custom_sprite_appearance/RegisterWithParent()
	RegisterSignal(parent, COMSIG_CARBON_BODYPART_UPDATED, PROC_REF(on_limb_updated))
	RegisterSignals(parent, list(COMSIG_CARBON_GAIN_ORGAN, COMSIG_CARBON_LOSE_ORGAN), PROC_REF(on_organ_changed))

/datum/component/custom_sprite_appearance/UnregisterFromParent()
	UnregisterSignal(parent, list(COMSIG_CARBON_BODYPART_UPDATED, COMSIG_CARBON_GAIN_ORGAN, COMSIG_CARBON_LOSE_ORGAN))

/// A regenerated or replaced limb takes its zone drawings from DNA.
/datum/component/custom_sprite_appearance/proc/on_limb_updated(mob/living/carbon/human/source, obj/item/bodypart/limb, dropping_limb, is_creating)
	SIGNAL_HANDLER
	if(!dropping_limb && is_creating)
		limb.sync_custom_zone_markings(source.dna.custom_limb_markings)
		if(limb.body_zone == BODY_ZONE_CHEST)
			source.sync_custom_taur_markings()

/// A taur organ coming or going changes where the taur zone's paint lives.
/datum/component/custom_sprite_appearance/proc/on_organ_changed(mob/living/carbon/human/source, obj/item/organ/organ, special)
	SIGNAL_HANDLER
	if(istype(organ, /obj/item/organ/taur_body))
		source.sync_custom_taur_markings()
