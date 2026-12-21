/obj/item/belly_function
	/// HUD key suffixes and their sprite states, in drawing order
	var/static/list/facings = list("south" = "FRONT", "north" = "BACK", "horizontal" = "HORIZONTAL")
	/// Dummies draw the selected size directly on their standing sprite
	var/list/preview_facings
	/// Live facings with the same layer and offsets share one foreground
	var/list/inset_groups

/// Drop the largest sizes first so a smaller size can take over their viewers.
/obj/item/belly_function/proc/clear_belly_overlays(mob/living/carbon/human/user, keep = 0)
	if(!last_size)
		return
	if(preview_facings)
		user.cut_overlay(preview_facings)
		preview_facings = null
	else
		for(var/size in last_size to keep + 1 step -1)
			for(var/facing in facings)
				var/datum/atom_hud/alternate_appearance/erp/belly/hud = user.alternate_appearances?["erp_belly_[facing]-[size]"]
				if(keep && hud)
					// Everyone above the new cap now sees the largest retained size
					var/datum/atom_hud/alternate_appearance/erp/belly/retained = user.alternate_appearances["erp_belly_[facing]-[keep]"]
					for(var/mob/viewer as anything in hud.hud_users_all_z_levels)
						retained.show_to(viewer)
				hud?.remove_atom_from_hud(user)
		if(!keep)
			inset_groups = null
	last_size = keep

/// Keep the item's worn offsets and layering when positioning a facing on the torso.
/obj/item/belly_function/proc/build_belly_facing(mob/living/carbon/human/user, sheet, state, facing_layer, offset_w, offset_z)
	var/mutable_appearance/sprite = build_worn_icon(default_layer = facing_layer, override_file = sheet, override_state = state)
	sprite.pixel_w += offset_w
	sprite.pixel_z += offset_z
	return image(sprite, loc = user, layer = sprite.layer)

/// Only the old or new largest size can change visibility among retained HUDs.
/obj/item/belly_function/proc/refresh_overlays(mob/living/carbon/human/user, size)
	var/is_preview = isdummy(user)
	if(is_preview || !size)
		clear_belly_overlays(user)
	if(!size)
		return

	// An alternate appearance can be removed independently of the item
	if(last_size)
		var/live_facings = 0
		for(var/key, group in inset_groups)
			live_facings += length(group)
		if(live_facings != last_size * length(facings))
			clear_belly_overlays(user)

	var/previous_size = last_size
	if(size == previous_size)
		return
	if(size < previous_size)
		clear_belly_overlays(user, size)
		return

	var/is_teshari = istype(user.dna.species, /datum/species/teshari)
	var/small_sheet = worn_icon
	var/large_sheet = worn_icon_64x
	if(rendered_skintone)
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

	var/list/viewer_caps = list()
	if(is_preview)
		preview_facings = list()
	else
		inset_groups ||= list()
	var/options = AA_TARGET_SEE_APPEARANCE | AA_MATCH_TARGET_OVERLAYS
	var/bodytype = user.dna.species.id
	var/min_size = is_preview ? size : previous_size + 1
	for(var/variant in size to min_size step -1)
		// Center the larger sheet and lower the chest for Teshari
		var/sheet = variant > 10 ? large_sheet : small_sheet
		var/offset_w = variant > 10 ? -16 : 0
		var/offset_z = offset_w - (is_teshari ? 3 : 0)
		for(var/facing, suffix in facings)
			var/facing_layer = facing == "north" ? BODY_BEHIND_LAYER : rendered_layer
			var/image/sprite = build_belly_facing(user, sheet, "[base_icon_state]-[variant]_[suffix]", facing_layer, offset_w, offset_z)
			if(is_preview)
				preview_facings += sprite
				continue
			var/key = "erp_belly_[facing]-"
			user.add_alt_appearance(/datum/atom_hud/alternate_appearance/erp/belly, "[key][variant]", sprite, options, user, key, variant, bodytype, inset_groups, viewer_caps)

	color = old_color
	alpha = old_alpha
	last_size = size
	if(is_preview)
		user.add_overlay(preview_facings)
	else if(previous_size)
		for(var/facing in facings)
			var/datum/atom_hud/alternate_appearance/erp/belly/hud = user.alternate_appearances["erp_belly_[facing]-[previous_size]"]
			for(var/mob/viewer as anything in hud.hud_users_all_z_levels)
				if(viewer_caps[viewer] > previous_size)
					hud.hide_from(viewer, absolute = TRUE)

/// Zero hides every size, including the wearer's own sprite.
/datum/atom_hud/alternate_appearance/erp/belly/get_max_size(mob/viewer)
	if(!viewer)
		return 0
	var/datum/client_interface/viewer_client = GET_CLIENT(viewer)
	var/datum/preferences/prefs = viewer_client?.prefs
	var/datum/preference/limit = GLOB.preference_entries[/datum/preference/numeric/erp_belly_maxsize]
	return prefs && limit.is_applicable(prefs) ? prefs.read_preference(limit.type) : 0
