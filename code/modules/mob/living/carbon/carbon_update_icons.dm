/// Updates features and clothing attached to a specific limb with limb-specific offsets
/mob/living/carbon/proc/update_features(feature_key)
	switch(feature_key)
		if(OFFSET_UNIFORM)
			update_worn_undersuit()
		if(OFFSET_ID)
			update_worn_id()
		if(OFFSET_GLOVES)
			update_worn_gloves()
		if(OFFSET_GLASSES)
			update_worn_glasses()
		if(OFFSET_EARS)
			update_worn_ears()
		if(OFFSET_SHOES)
			update_worn_shoes()
		if(OFFSET_S_STORE)
			update_suit_storage()
		if(OFFSET_FACEMASK)
			update_worn_mask()
		if(OFFSET_HEAD)
			update_worn_head()
		if(OFFSET_FACE)
			update_face_offset() // updates eye and lipstick icon
			update_worn_mask()
		if(OFFSET_BELT)
			update_worn_belt()
		if(OFFSET_BACK)
			update_worn_back()
		if(OFFSET_SUIT)
			update_worn_oversuit()
		if(OFFSET_NECK)
			update_worn_neck()
		if(OFFSET_HELD)
			update_held_items()

/mob/living/carbon
	var/list/overlays_standing[TOTAL_LAYERS]

/mob/living/carbon/proc/apply_overlay(cache_index)
	if((. = overlays_standing[cache_index]))
		. = overlays_standing[cache_index] = prepare_worn_emissive_overlays(cache_index, .) // APHELION EDIT ADDITION - WORN_EMISSIVES
		add_overlay(.)
	SEND_SIGNAL(src, COMSIG_CARBON_APPLY_OVERLAY, cache_index, .)

/mob/living/carbon/proc/remove_overlay(cache_index)
	var/I = overlays_standing[cache_index]
	if(I)
		cut_overlay(I)
		overlays_standing[cache_index] = null
	SEND_SIGNAL(src, COMSIG_CARBON_REMOVE_OVERLAY, cache_index, I)

/mob/living/carbon/update_body(is_creating = FALSE)
	update_body_parts(is_creating)

/mob/living/carbon/on_changed_z_level(turf/old_turf, turf/new_turf, same_z_layer, notify_contents)
	. = ..()
	if(same_z_layer)
		return
	update_z_overlays(GET_TURF_PLANE_OFFSET(new_turf), TRUE)

/mob/living/carbon/proc/refresh_loop(iter_cnt, rebuild = FALSE)
	for(var/i in 1 to iter_cnt)
		update_z_overlays(1, rebuild)
		sleep(0.3 SECONDS)
		update_z_overlays(0, rebuild)
		sleep(0.3 SECONDS)

// APHELION EDIT CHANGE START - Multiz overlays. Originally build_planeed_apperance_queue() rebuilt every node and redrew each root separately.
/// Replay the standing slots on a single snapshot. Equal-layer sprites draw in insertion order, including
/// sprites outside the standing cache. Even an unchanged root must move to its place in the final stack.
/mob/living/carbon/proc/update_z_overlays(new_offset, rebuild = FALSE)
	var/list/stack
	for(var/index in 1 to length(overlays_standing))
		var/group = overlays_standing[index]
		if(!group || (islist(group) && !length(group)))
			continue
		stack ||= overlays.Copy()
		overlays_standing[index] = update_appearance_planes(group, new_offset, stack)
	if(stack)
		apply_plane_overlays(src, stack)

/// Replace one group in draw order and return its new mutable roots. Custom statues call this directly.
/// Carbon mobs pass a working stack so matching alternate appearances only see the finished result.
/atom/proc/update_appearance_planes(list/mutable_appearance/appearances, new_offset, list/stack)
	if(!appearances || (islist(appearances) && !length(appearances)))
		return appearances
	var/publish = isnull(stack)
	stack ||= overlays.Copy()
	var/list/roots = islist(appearances) ? appearances.Copy() : list(appearances)
	build_appearance_list(roots)

	// A plain list holds frozen appearances. Remove the exact old values before adding any replacements.
	for(var/index in length(roots) to 1 step -1)
		var/image/root = roots[index]
		var/frozen = root.appearance
		stack -= frozen
		roots[index] = frozen

	for(var/index in 1 to length(roots))
		var/mutable_appearance/updated = offset_overlay_tree(roots[index], new_offset)
		// The cache owns mutable roots even when all descendants can be reused.
		updated ||= new(roots[index])
		roots[index] = updated
		stack += updated.appearance
		// Keep the BYOND workaround for cached roots whose nested overlays can otherwise stick.
		var/list/children = updated.overlays.Copy()
		pass(children)

	if(publish && length(roots))
		apply_plane_overlays(src, stack)
	return roots

/// Copy only changed branches. A floating or unoffset parent can still contain a fixed-plane child.
/// Returning null means the caller can keep the original frozen appearance at this exact position.
/proc/offset_overlay_tree(mutable_appearance/source, new_offset)
	var/mutable_appearance/updated
	var/old_plane = source.plane
	if(old_plane != FLOAT_PLANE)
		var/base_plane = PLANE_TO_TRUE(old_plane)
		var/new_plane = GET_NEW_PLANE(base_plane, new_offset)
		if(old_plane != new_plane)
			updated = new(source)
			updated.plane = new_plane

	for(var/use_underlays in FALSE to TRUE)
		var/list/children = use_underlays ? source.underlays : source.overlays
		if(!length(children))
			continue
		var/list/changed
		var/index = 0
		for(var/image/child as anything in children)
			index++
			if(!child || (child.plane == FLOAT_PLANE && !length(child.overlays) && !length(child.underlays)))
				continue
			var/mutable_appearance/replacement = offset_overlay_tree(child, new_offset)
			if(!replacement)
				continue
			changed ||= children.Copy()
			changed[index] = replacement.appearance
		if(!changed)
			continue
		updated ||= new(source)
		if(use_underlays)
			updated.underlays = changed
		else
			updated.overlays = changed
	return updated

/// Apply the same overlay limits, observer notifications and accounting as add_overlay() once per stack.
/proc/apply_plane_overlays(atom/target, list/stack)
	STAT_START_STOPWATCH
	target.overlays = stack
	VALIDATE_OVERLAY_LIMIT(target)
	POST_OVERLAY_CHANGE(target)
	STAT_STOP_STOPWATCH
	STAT_LOG_ENTRY(SSoverlays.stats, target.type)
// APHELION EDIT CHANGE END

/mob/living/carbon/regenerate_icons()
	if(HAS_TRAIT(src, TRAIT_NO_TRANSFORM))
		return
	icon_render_keys = list() //Clear this bad larry out
	update_held_items()
	update_worn_handcuffs()
	update_worn_legcuffs()
	update_body()
	update_appearance(UPDATE_OVERLAYS)

/mob/living/carbon/update_held_items()
	. = ..()
	remove_overlay(HANDS_LAYER)
	overlays_standing[HANDS_LAYER] = get_held_overlays()
	apply_overlay(HANDS_LAYER)

/// Generate held item overlays
/mob/living/carbon/proc/get_held_overlays()
	var/list/hands = list()
	for(var/held_index in get_active_held_indexes())
		var/obj/item/held_item = get_item_for_held_index(held_index)
		var/icon_file = IS_LEFT_INDEX(held_index) ? held_item.lefthand_file : held_item.righthand_file

		hands += held_item.build_worn_icon(default_layer = HANDS_LAYER, default_icon_file = icon_file, isinhands = TRUE, bodyshape = bodyshape)
	return hands

/mob/living/carbon/proc/get_fire_icon_state(stacks, on_fire)
	return "[dna?.species.fire_overlay || "human"]_[stacks > MOB_BIG_FIRE_STACK_THRESHOLD ? "big_fire" : "small_fire"]"

/mob/living/carbon/get_fire_overlay(stacks, on_fire)
	var/fire_icon = get_fire_icon_state(stacks, on_fire)
	var/list/overrides = list()
	SEND_SIGNAL(src, COMSIG_CARBON_GET_FIRE_OVERLAY, stacks, on_fire, fire_icon, overrides)
	if (length(overrides))
		return overrides[1]

	if(GLOB.fire_appearances[fire_icon])
		return GLOB.fire_appearances[fire_icon]

	GLOB.fire_appearances[fire_icon] = mutable_appearance(
		'icons/mob/effects/onfire.dmi',
		fire_icon,
		-HIGHEST_LAYER,
		appearance_flags = RESET_COLOR|KEEP_APART,
	)
	return GLOB.fire_appearances[fire_icon]

/mob/living/carbon/update_damage_overlays()
	remove_overlay(DAMAGE_LAYER)

	var/mutable_appearance/damage_overlay
	for(var/obj/item/bodypart/iter_part as anything in get_bodyparts())
		var/list/part_overlays = iter_part.get_bodypart_damage_state()
		if(!LAZYLEN(part_overlays))
			continue

		damage_overlay ||= mutable_appearance(layer = -DAMAGE_LAYER)
		damage_overlay.overlays += part_overlays

	if(isnull(damage_overlay))
		return

	apply_height(damage_overlay, ENTIRE_BODY)
	overlays_standing[DAMAGE_LAYER] = damage_overlay
	apply_overlay(DAMAGE_LAYER)

/// Handles bleeding overlays
/mob/living/carbon/proc/update_wound_overlays()
	remove_overlay(WOUND_LAYER)

	var/datum/blood_type/blood_type = get_bloodtype()
	if(!blood_type || !can_bleed())
		return

	var/mutable_appearance/wound_overlay
	for(var/obj/item/bodypart/iter_part as anything in get_bodyparts())
		if(iter_part.bleed_overlay_icon)
			var/mutable_appearance/blood_overlay = mutable_appearance('icons/mob/effects/bleed_overlays.dmi', "blank", -WOUND_LAYER, appearance_flags = KEEP_TOGETHER)
			blood_overlay.color = blood_type.get_wound_color(src)
			wound_overlay ||= blood_overlay
			wound_overlay.add_overlay(iter_part.bleed_overlay_icon)

	if(isnull(wound_overlay))
		return

	apply_height(wound_overlay, ENTIRE_BODY)
	overlays_standing[WOUND_LAYER] = wound_overlay
	apply_overlay(WOUND_LAYER)

/mob/living/carbon/update_worn_legcuffs()
	remove_overlay(LEGCUFF_LAYER)
	clear_alert("legcuffed")
	if(!legcuffed)
		return
	if(astype(legcuffed, /obj/item/restraints/legcuffs)?.legcuff_state)
		var/obj/item/restraints/legcuffs/cuffs = legcuffed
		overlays_standing[LEGCUFF_LAYER] = mutable_appearance('icons/mob/simple/mob.dmi', cuffs.legcuff_state, -LEGCUFF_LAYER)
	apply_overlay(LEGCUFF_LAYER)
	throw_alert("legcuffed", /atom/movable/screen/alert/restrained/legcuffed, new_master = src.legcuffed)

/mob/living/carbon/update_worn_handcuffs()
	remove_overlay(HANDCUFF_LAYER)
	hud_used?.update_inventory_slot(ITEM_SLOT_HANDS)
	if(handcuffed)
		var/mutable_appearance/handcuff_overlay = mutable_appearance('icons/mob/simple/mob.dmi', "handcuff1", -HANDCUFF_LAYER)
		if(handcuffed.blocks_emissive != EMISSIVE_BLOCK_NONE)
			handcuff_overlay.overlays += emissive_blocker(handcuff_overlay.icon, handcuff_overlay.icon_state, src, alpha = handcuff_overlay.alpha)
		apply_height(handcuff_overlay, LOWER_BODY) // low hanging
		overlays_standing[HANDCUFF_LAYER] = handcuff_overlay
		apply_overlay(HANDCUFF_LAYER)


//mob HUD updates for items in our inventory

/// Overlays for the worn overlay so you can overlay while you overlay
/// eg: ammo counters, primed grenade flashing, etc.
/// "icon_file" is used automatically for inhands etc. to make sure it gets the right inhand file
/obj/item/proc/worn_overlays(mutable_appearance/standing, isinhands = FALSE, icon_file, bodyshape = NONE)
	SHOULD_CALL_PARENT(TRUE)
	RETURN_TYPE(/list)

	. = list()
	if(blocks_emissive != EMISSIVE_BLOCK_NONE)
		. += emissive_blocker(standing.icon, standing.icon_state, src)
	SEND_SIGNAL(src, COMSIG_ITEM_GET_WORN_OVERLAYS, ., standing, isinhands, icon_file, bodyshape)

/// worn_overlays to use when you'd want to use KEEP_APART. Don't use KEEP_APART neither there nor here, as it would break floating overlays
/obj/item/proc/separate_worn_overlays(mutable_appearance/standing, mutable_appearance/draw_target, isinhands = FALSE, icon_file, bodyshape = NONE)
	SHOULD_CALL_PARENT(TRUE)
	RETURN_TYPE(/list)
	. = list()
	SEND_SIGNAL(src, COMSIG_ITEM_GET_SEPARATE_WORN_OVERLAYS, ., standing, draw_target, isinhands, icon_file, bodyshape)

///Checks to see if any bodyparts need to be redrawn, then does so. update_limb_data = TRUE redraws the limbs to conform to the owner.
///Returns an integer representing the number of limbs that were updated.
/mob/living/carbon/proc/update_body_parts(update_limb_data)
	update_damage_overlays()
	update_wound_overlays()
	var/limb_count_update = 0
	var/head_update = FALSE
	var/list/new_limbs = list()
	for(var/body_zone, limb_untyped in get_bodyparts_by_zones())
		var/obj/item/bodypart/limb = limb_untyped
		if(isnull(limb) || IS_STUMP(limb))
			if(body_zone == BODY_ZONE_HEAD)
				head_update = TRUE
			if(icon_render_keys[body_zone])
				icon_render_keys -= body_zone
				limb_count_update += 1
			continue

		// Update limb actually doesn't do much, get_limb_icon is the cpu eater.
		limb.update_limb(FALSE, update_limb_data) // APHELION EDIT CHANGE - positional: a named argument costs the call ~150 ns - ORIGINAL: limb.update_limb(is_creating = update_limb_data)

		var/old_key = icon_render_keys[limb.body_zone]
		var/new_key = limb.get_cache_key()

		if(new_key == old_key)
			new_limbs += DIRT_LIMB_ICONS_STEADY(limb, new_key) // APHELION EDIT CHANGE - DIRT - A dirty limb's images are kept on its mob, out of the shared cache - ORIGINAL: new_limbs += limb_icon_cache[new_key]
		else
			if(body_zone == BODY_ZONE_HEAD)
				head_update = TRUE
			/* // APHELION EDIT REMOVAL START - DIRT - A dirty limb's images are kept on its mob, out of the shared cache
			limb_icon_cache[new_key] ||= limb.get_limb_icon(dropped = FALSE)
			new_limbs += limb_icon_cache[new_key]
			*/ // APHELION EDIT REMOVAL END
			new_limbs += DIRT_LIMB_ICONS_CHANGED(limb, new_key) // APHELION EDIT ADDITION - DIRT
			icon_render_keys[limb.body_zone] = new_key
			limb_count_update += 1

	. = limb_count_update
	/* // APHELION EDIT REMOVAL START
	if(!.)
		return

	remove_overlay(BODYPARTS_LAYER)

	if(new_limbs.len)
		overlays_standing[BODYPARTS_LAYER] = new_limbs

	apply_overlay(BODYPARTS_LAYER)
	*/ // APHELION EDIT REMOVAL END
	// APHELION EDIT ADDITION START - Cached limbs must not skip forced hair/eye refreshes below.
	if(.)
		remove_overlay(BODYPARTS_LAYER)
		if(new_limbs.len)
			overlays_standing[BODYPARTS_LAYER] = new_limbs
		apply_overlay(BODYPARTS_LAYER)
	// APHELION EDIT ADDITION END
	// for legacy support, head changes triggers an eye/hair update
	// also run hair/eyes update on mob creation and other forced data updates to apply any custom changes made
	if(head_update || update_limb_data)
		update_eyes()
		update_hair()

/mob/living/carbon/proc/update_face_offset()
	return

/////////////////////////
// Limb Icon Cache 2.0 //
/////////////////////////

/// Returns a string representing the bodyparts icon cache key
/obj/item/bodypart/proc/get_cache_key()
	if(is_husked)
		return jointext(generate_husk_key(), "-")
	return jointext(generate_icon_key(), "-")

/**
 * Called from update_body_parts() these procs handle the limb icon cache.
 * the limb icon cache adds an icon_render_key to a human mob, it represents:
 * - Gender, if applicable
 * - The ID of the limb
 * - Draw color, if applicable
 * These procs only store limbs as to increase the number of matching icon_render_keys
 * This cache exists because drawing 6/7 icons for humans constantly is quite a waste
 * See RemieRichards on irc.rizon.net #coderbus (RIP remie :sob:)
**/
/obj/item/bodypart/proc/generate_icon_key()
	RETURN_TYPE(/list)
	. = list()
	if(is_dimorphic)
		. += limb_gender
	. += limb_id
	. += body_zone
	// NOVA EDIT ADDITION START
	var/is_digi = (bodyshape & BODYSHAPE_DIGITIGRADE)
	if(is_digi)
		. += ICON_KEY_DIGI
	// NOVA EDIT ADDITION END
	if(should_draw_greyscale && draw_color)
		. += draw_color
	if(is_invisible)
		. += "invisible"
	for(var/datum/bodypart_overlay/overlay as anything in bodypart_overlays)
		if(overlay.can_draw_on_bodypart(src, owner))
			. += overlay.icon_render_key(src)
	for(var/datum/bodypart_texture/texture as anything in bodypart_textures)
		if(texture.can_texture_bodypart(src))
			. += texture.icon_render_key()
	if(isdummy(owner)) // dummies always cache as default height because they have optimizations
		. += "[/mob/living/carbon/human::mob_height]"
	else if(ishuman(owner)) // otherwise cache height because we apply height filters to bodypart images
		var/mob/living/carbon/human/human_owner = owner
		. += "[human_owner.mob_height]"
	SEND_SIGNAL(src, COMSIG_BODYPART_GENERATE_ICON_KEY, .)
	return .

/obj/item/bodypart/head/generate_icon_key()
	. = ..()
	if(lip_style)
		. += lip_color
		. += lip_style

///Generates a cache key specifically for husks
/obj/item/bodypart/proc/generate_husk_key()
	RETURN_TYPE(/list)
	. = list()
	if(is_dimorphic)
		. += limb_gender
	. += limb_id
	. += husk_type
	. += is_husked == HUSKED_ZOMBIE ? "zombie_husk" : "burn_husk"
	. += body_zone
	if(is_invisible)
		. += "invisible"
	for(var/datum/bodypart_overlay/overlay as anything in bodypart_overlays)
		if(overlay.can_draw_on_bodypart(src, owner))
			. += overlay.icon_render_key(src)
	. += "[LAZYLEN(blood_dna_info) ? get_color_from_blood_list(blood_dna_info) : BLOOD_COLOR_RED]"
	if(isdummy(owner)) // dummies always cache as default height because they have optimizations
		. += "[/mob/living/carbon/human::mob_height]"
	else if(ishuman(owner)) // otherwise cache height because we apply height filters to bodypart images
		var/mob/living/carbon/human/human_owner = owner
		. += "[human_owner.mob_height]"
	return .

GLOBAL_LIST_EMPTY(masked_leg_icons_cache)

/**
 * This proc serves as a way to ensure that legs layer properly on a mob.
 * To do this, two separate images are created - A low layer one, and a normal layer one.
 * Each of the image will appropriately crop out dirs that are not used on that given layer.
 *
 * Arguments:
 * * limb_overlay - The limb image being masked, not necessarily the original limb image as it could be an overlay on top of it
 * Returns the list of masked images, or `null` if the limb_overlay didn't exist
 */
/obj/item/bodypart/proc/handle_masking(image/limb_overlay)
	PROTECTED_PROC(TRUE)
	return

/obj/item/bodypart/leg/handle_masking(image/limb_overlay)
	RETURN_TYPE(/list)
	if(!limb_overlay)
		return
	. = list()

	var/icon_cache_key = "[limb_overlay.icon]-[limb_overlay.icon_state]-[body_zone]"
	var/icon/new_leg_icon
	var/icon/new_leg_icon_lower

	//in case we do not have a cached version of the two cropped icons for this key, we have to create it
	if(!GLOB.masked_leg_icons_cache[icon_cache_key])
		var/icon/leg_crop_mask = (body_zone == BODY_ZONE_R_LEG ? icon('icons/mob/leg_masks.dmi', "right_leg") : icon('icons/mob/leg_masks.dmi', "left_leg"))
		var/icon/leg_crop_mask_lower = (body_zone == BODY_ZONE_R_LEG ? icon('icons/mob/leg_masks.dmi', "right_leg_lower") : icon('icons/mob/leg_masks.dmi', "left_leg_lower"))

		new_leg_icon = icon(limb_overlay.icon, limb_overlay.icon_state)
		new_leg_icon.Blend(leg_crop_mask, ICON_MULTIPLY)

		new_leg_icon_lower = icon(limb_overlay.icon, limb_overlay.icon_state)
		new_leg_icon_lower.Blend(leg_crop_mask_lower, ICON_MULTIPLY)

		/* // APHELION EDIT REMOVAL START - Measure only finalized owned masked-leg icons.
		GLOB.masked_leg_icons_cache[icon_cache_key] = list(new_leg_icon, new_leg_icon_lower)
		*/ // APHELION EDIT REMOVAL END
		// APHELION EDIT ADDITION START - Exact dimensions share the cache entry's ownership lifecycle.
		set_owned_masked_leg_icons(icon_cache_key, list(new_leg_icon, new_leg_icon_lower))
		// APHELION EDIT ADDITION END
	new_leg_icon = GLOB.masked_leg_icons_cache[icon_cache_key][1]
	new_leg_icon_lower = GLOB.masked_leg_icons_cache[icon_cache_key][2]

	//this could break layering in oddjob cases, but i'm sure it will work fine most of the time... right?
	var/image/new_leg_appearance = new(limb_overlay)
	new_leg_appearance.icon = new_leg_icon
	new_leg_appearance.layer = -BODYPARTS_LAYER
	. += new_leg_appearance
	var/image/new_leg_appearance_lower = new(limb_overlay)
	new_leg_appearance_lower.icon = new_leg_icon_lower
	new_leg_appearance_lower.layer = -BODYPARTS_LOW_LAYER
	. += new_leg_appearance_lower
	return .

/proc/get_default_icon_by_slot(slot_flag)
	switch(slot_flag)
		if(ITEM_SLOT_HEAD)
			return 'icons/mob/clothing/head/default.dmi'
		if(ITEM_SLOT_EYES)
			return 'icons/mob/clothing/eyes.dmi'
		if(ITEM_SLOT_EARS)
			return 'icons/mob/clothing/ears.dmi'
		if(ITEM_SLOT_MASK)
			return 'icons/mob/clothing/mask.dmi'
		if(ITEM_SLOT_NECK)
			return 'icons/mob/clothing/neck.dmi'
		if(ITEM_SLOT_BACK)
			return 'icons/mob/clothing/back.dmi'
		if(ITEM_SLOT_BELT)
			return 'icons/mob/clothing/belt.dmi'
		if(ITEM_SLOT_ID)
			return 'icons/mob/clothing/id.dmi'
		if(ITEM_SLOT_ICLOTHING)
			return DEFAULT_UNIFORM_FILE
		if(ITEM_SLOT_OCLOTHING)
			return DEFAULT_SUIT_FILE
		if(ITEM_SLOT_GLOVES)
			return 'icons/mob/clothing/hands.dmi'
		if(ITEM_SLOT_FEET)
			return DEFAULT_SHOES_FILE

/proc/get_default_layer_by_slot(slot_flag)
	switch(text2num(slot_flag))
		if(ITEM_SLOT_HEAD)
			return HEAD_LAYER
		if(ITEM_SLOT_EYES)
			return GLASSES_LAYER
		if(ITEM_SLOT_EARS)
			return EARS_LAYER
		if(ITEM_SLOT_MASK)
			return FACEMASK_LAYER
		if(ITEM_SLOT_NECK)
			return NECK_LAYER
		if(ITEM_SLOT_BACK)
			return BACK_LAYER
		if(ITEM_SLOT_BELT)
			return BELT_LAYER
		if(ITEM_SLOT_ID)
			return ID_LAYER
		if(ITEM_SLOT_ICLOTHING)
			return UNIFORM_LAYER
		if(ITEM_SLOT_OCLOTHING)
			return SUIT_LAYER
		if(ITEM_SLOT_GLOVES)
			return GLOVES_LAYER
		if(ITEM_SLOT_FEET)
			return SHOES_LAYER
