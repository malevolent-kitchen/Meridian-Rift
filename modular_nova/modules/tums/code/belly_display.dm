// APHELION EDIT CHANGE START - Tums rendering
/// Previews draw directly on the dummy. Live wearers have one HUD per facing and size.
/obj/item/belly_function/proc/clear_belly_overlays(mob/living/carbon/human/user)
	if(!user || !overlay_south)
		return

	if(isdummy(user))
		user.cut_overlay(list(overlay_south, overlay_north, overlay_horizontal))
	else
		for(var/size in 1 to last_size)
			user.remove_alt_appearance("erp_belly_south-[size]")
			user.remove_alt_appearance("erp_belly_north-[size]")
			user.remove_alt_appearance("erp_belly_horizontal-[size]")

	overlay_south = null
	overlay_north = null
	overlay_horizontal = null
	last_size = 0

/// Keep the item's worn offsets and layering when positioning a facing on the torso.
/obj/item/belly_function/proc/build_belly_facing(mob/living/carbon/human/user, sheet, state, facing_layer, offset_w, offset_z)
	var/mutable_appearance/sprite = build_worn_icon(default_layer = facing_layer, override_file = sheet, override_state = state)
	sprite.pixel_w += offset_w
	sprite.pixel_z += offset_z
	return image(sprite, loc = user, layer = sprite.layer)

/// Draw the largest size first so each smaller HUD can check whether its viewer already sees a larger one.
/obj/item/belly_function/proc/refresh_overlays(mob/living/carbon/human/user, inbound_size)
	clear_belly_overlays(user)
	last_size = clamp(round(inbound_size), 0, min(maxsize, 16))
	if(!last_size)
		return

	var/is_teshari = istype(user.dna.species, /datum/species/teshari)
	var/small_sheet = worn_icon
	var/large_sheet = worn_icon_64x
	if(use_skintone && draw_color == color)
		small_sheet = skintone_worn_icon
		large_sheet = skintone_worn_icon_64x
	else if(is_teshari)
		small_sheet = worn_icon_teshari
		large_sheet = worn_icon_teshari_64x

	var/old_color = color
	var/old_alpha = alpha
	color = draw_color
	if(istype(user.dna.species, /datum/species/jelly))
		alpha = 155

	var/is_preview = isdummy(user)
	var/min_size = is_preview ? last_size : 1
	var/list/inset_groups = is_preview ? null : list()
	var/options = AA_TARGET_SEE_APPEARANCE | AA_MATCH_TARGET_OVERLAYS
	var/bodytype = user.dna.species.id
	for(var/size in last_size to min_size step -1)
		// Center the 64px sheets over a 32px body. Teshari chests sit three pixels lower.
		var/large = size > 10
		var/sheet = large ? large_sheet : small_sheet
		var/offset_w = large ? -16 : 0
		var/offset_z = offset_w - (is_teshari ? 3 : 0)
		var/state = "[base_icon_state]-[size]"
		overlay_horizontal = build_belly_facing(user, sheet, "[state]_HORIZONTAL", horizontal_layer, offset_w, offset_z)
		overlay_south = build_belly_facing(user, sheet, "[state]_FRONT", south_layer, offset_w, offset_z)
		overlay_north = build_belly_facing(user, sheet, "[state]_BACK", north_layer, offset_w, offset_z)

		if(is_preview)
			user.add_overlay(list(overlay_south, overlay_north, overlay_horizontal))
			continue

		user.add_alt_appearance(/datum/atom_hud/alternate_appearance/erp/belly, "erp_belly_south-[size]", overlay_south, options, user, "erp_belly_south-", size, bodytype, inset_groups)
		user.add_alt_appearance(/datum/atom_hud/alternate_appearance/erp/belly, "erp_belly_north-[size]", overlay_north, options, user, "erp_belly_north-", size, bodytype, inset_groups)
		user.add_alt_appearance(/datum/atom_hud/alternate_appearance/erp/belly, "erp_belly_horizontal-[size]", overlay_horizontal, options, user, "erp_belly_horizontal-", size, bodytype, inset_groups)

	color = old_color
	alpha = old_alpha

/// Zero hides every size, including the wearer's own sprite.
/datum/atom_hud/alternate_appearance/erp/belly/get_max_size(mob/viewer)
	if(!viewer)
		return 0
	var/datum/client_interface/viewer_client = GET_CLIENT(viewer)
	var/datum/preferences/prefs = viewer_client?.prefs
	if(!prefs?.tums_enabled() || !prefs.read_preference(/datum/preference/toggle/erp/belly))
		return 0
	return prefs.read_preference(/datum/preference/numeric/erp_belly_maxsize) || 0

/// The base HUD removes the viewer at their body's Z. Looking up or using a camera can
/// leave them registered on a different level, even after moving their body again.
/datum/atom_hud/alternate_appearance/erp/belly/hide_from(mob/former_viewer, absolute)
	var/was_subscribed = !QDELETED(src) && hud_users_all_z_levels[former_viewer]
	. = ..()
	if(!was_subscribed || hud_users_all_z_levels[former_viewer])
		return

	var/was_remote = FALSE
	for(var/list/viewers as anything in hud_users)
		if(viewers[former_viewer])
			viewers -= former_viewer
			was_remote = TRUE
	if(was_remote)
		remove_atom_from_single_hud(former_viewer, target)

/// A plane change cuts and restores each standing overlay separately. Only the final stack is visible.
/// Pause the belly subscriptions while the parent updates planes. Other alternate appearances still run.
/mob/living/carbon/human/update_z_overlays(new_offset, rebuild = FALSE)
	if(!alternate_appearances)
		return ..()

	var/list/deferred
	for(var/key, appearance_datum in alternate_appearances)
		var/datum/atom_hud/alternate_appearance/erp/belly/belly = appearance_datum
		if(istype(belly) && belly.transfer_overlays)
			belly.transfer_overlays = FALSE
			LAZYADD(deferred, belly)

	. = ..()
	for(var/datum/atom_hud/alternate_appearance/erp/belly/belly as anything in deferred)
		if(!QDELETED(belly))
			belly.transfer_overlays = AA_MATCH_TARGET_OVERLAYS
			belly.copy_overlays(src, TRUE)
// APHELION EDIT CHANGE END
