/datum/atom_hud/alternate_appearance/erp
	reposition_with_holder = FALSE
	/// Target atom that this alt_appearance is applied to.
	var/atom/target
	/// The final mixdown image actually displayed in client.images, including layered overlays via BLEND_INSET_OVERLAY.
	var/image/image
	/// The original image that was provided for this overlay, before edits for BLEND_INSET_OVERLAY support.
	var/image/original_image
	/// A larger variant takes priority when the viewer can see it
	var/next_size_key
	/// Shared only during a synchronous rebuild so each viewer's preferences are read once
	var/list/initial_caps
	/// The size of this ERP part.  Used for bellies, et al, so people can disable hyper stuff.
	var/size
	/// HUDs on this target with the same layer, offsets and masks. Only the first subscribes to overlay changes.
	var/list/inset_group
	/// Frozen foreground appearances used by this group's most recent stack
	var/list/inset_cache

	/// Icon state used for the off-hand mask.  Some unique hand types will require overriding this.
	var/offhand_iconstate = "offhand_clip"
	/// List of bespoke off-hand mask variants for unique hand types.
	var/static/list/supported_offhands = list(
		SPECIES_TESHARI = "offhand_clip_teshari",
		SPECIES_VOX_PRIMALIS = "offhand_clip_vox_primalis"
	)
	/// Icon state used for the shoe mask.  Some unique leg types will require overriding this.
	var/shoe_iconstate = "shoe_clip"
	/// List of bespoke shoe mask variants for unique leg types.
	var/static/list/supported_shoes = list(
		SPECIES_TESHARI = "shoe_clip_teshari",
		SPECIES_VOX_PRIMALIS = "shoe_clip_vox_primalis"
	)

	uses_global_hud_category = FALSE
	/// List of hooked signals, as per basic alt_appearances.
	var/static/list/signals_registering = list(
		COMSIG_MOB_ANTAGONIST_REMOVED,
		COMSIG_MOB_GHOSTIZED,
		COMSIG_MOB_MIND_TRANSFERRED_INTO,
		COMSIG_MOB_MIND_TRANSFERRED_OUT_OF,
	)

/datum/atom_hud/alternate_appearance/erp/New(key, image/base_image, options = AA_TARGET_SEE_APPEARANCE, in_target, in_basekey, in_size, in_bodytype, list/inset_groups, list/viewer_caps)
	// Parent New checks visibility before registering this HUD on the wearer
	target = in_target
	size = in_size
	next_size_key = "[in_basekey][size + 1]"
	initial_caps = viewer_caps
	if(in_bodytype in supported_offhands)
		offhand_iconstate = supported_offhands[in_bodytype]
	if(in_bodytype in supported_shoes)
		shoe_iconstate = supported_shoes[in_bodytype]
	..()

	// Keep the tinted sprite inside the composite. The outer image supplies its offset and opacity.
	image = base_image
	original_image = image(base_image)
	original_image.pixel_w -= image.pixel_w
	original_image.pixel_z -= image.pixel_z
	original_image.alpha = 255
	image.appearance_flags |= KEEP_TOGETHER
	var/old_alpha = image.alpha
	image.color = COLOR_WHITE
	image.alpha = old_alpha
	LAZYADD(target.update_on_z, image)

	transfer_overlays = options & AA_MATCH_TARGET_OVERLAYS
	if(transfer_overlays && inset_groups)
		join_inset_group(inset_groups)
	if(transfer_overlays)
		copy_overlays(target, TRUE)

	add_atom_to_hud(target)
	target.set_hud_image_active(appearance_key, exclusive_hud = src)
	if((options & AA_TARGET_SEE_APPEARANCE) && ismob(target))
		apply_to_new_mob(target)
	initial_caps = null

/// All facings in one rebuild use the same wearer and masks. Layer and sheet offsets decide
/// which foreground sprites to include and where they land on each image.
/datum/atom_hud/alternate_appearance/erp/proc/join_inset_group(list/inset_groups)
	var/group_key = "[num2text(image.layer, 12)]/[image.pixel_w]/[image.pixel_z]"
	inset_group = inset_groups[group_key]
	if(!length(inset_group))
		inset_group = list(src)
		inset_groups[group_key] = inset_group
		return

	// Only the first HUD processes changes. Each member keeps its own final sprite.
	var/datum/atom_hud/alternate_appearance/erp/first = inset_group[1]
	var/list/parts = first.image.overlays.Copy()
	parts[length(parts)] = original_image
	image.overlays = parts
	inset_group += src
	transfer_overlays = FALSE

/datum/atom_hud/alternate_appearance/erp/mobShouldSee(mob/viewer)
	if(!target || !size)
		return FALSE
	var/maxsize = initial_caps?[viewer]
	if(isnull(maxsize))
		maxsize = get_max_size(viewer)
		if(initial_caps)
			initial_caps[viewer] = maxsize
	if(size > maxsize)
		return FALSE

	return size == maxsize || !target.alternate_appearances?[next_size_key]

/// Return zero to hide this series from the viewer.
/datum/atom_hud/alternate_appearance/erp/proc/get_max_size(mob/viewer)
	return 0

/datum/atom_hud/alternate_appearance/erp/Destroy(force)
	. = ..()
	if(inset_group)
		var/was_first = inset_group[1] == src
		inset_group -= src
		if(was_first && length(inset_group))
			var/datum/atom_hud/alternate_appearance/erp/next = inset_group[1]
			next.transfer_overlays = AA_MATCH_TARGET_OVERLAYS
			next.inset_cache = inset_cache
		inset_group = null
	inset_cache = null
	original_image = null
	if(target)
		LAZYREMOVE(target.update_on_z, image)
	image = null
	target = null

/datum/atom_hud/alternate_appearance/erp/track_mob(mob/new_viewer)
	RegisterSignals(new_viewer, signals_registering, PROC_REF(check_hud), override = TRUE)

/datum/atom_hud/alternate_appearance/erp/untrack_mob(mob/former_viewer)
	UnregisterSignal(former_viewer, signals_registering)

/datum/atom_hud/alternate_appearance/erp/add_atom_to_hud(atom/target_atom)
	LAZYINITLIST(target_atom.hud_list)
	target_atom.hud_list[appearance_key] = image
	return ..()

/datum/atom_hud/alternate_appearance/erp/remove_atom_from_hud(atom/target_atom)
	. = ..()
	// unregister_atom also calls this for a departing viewer. Their own HUD can use the same key.
	if(!.)
		return FALSE
	LAZYREMOVE(target_atom.hud_list, appearance_key)
	target_atom.set_hud_image_inactive(appearance_key)
	if(!QDELETED(src))
		qdel(src)

/// Only the fixed species masks live beyond the current stack.
/datum/atom_hud/alternate_appearance/erp/proc/get_masked_icon(source_icon, mask_iconstate)
	var/static/list/mask_icons = list()
	if(!mask_icons[mask_iconstate])
		mask_icons[mask_iconstate] = icon('modular_nova/modules/tums/icons/helpers.dmi', mask_iconstate)
	var/icon/masked_iconfile = icon(source_icon)
	masked_iconfile.Blend(mask_icons[mask_iconstate], ICON_MULTIPLY)
	return masked_iconfile

/// prepare_bodypart_overlays groups plain limbs at the same layer. Compare the entire holder
/// appearance so a root with any tint, transform, offset, filters or emissive plane stays intact.
/datum/atom_hud/alternate_appearance/erp/proc/grouped_limbs(mutable_appearance/holder)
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

/// Only arms move above the belly. A chest in the same holder keeps its own layer.
/datum/atom_hud/alternate_appearance/erp/proc/add_inset(list/parts, list/current, mutable_appearance/part)
	var/cached = inset_cache?[part]
	if(cached)
		current[part] = cached
		parts += cached
		return
	var/is_arm = part.layer == -BODYPARTS_LAYER && findtextEx(part.icon_state, "_arm")
	if(part.layer < image.layer && !is_arm)
		return

	var/image/inset = image(part)
	if(is_arm)
		inset.layer = -BODYPARTS_HIGH_LAYER

	if(inset.icon)
		if(inset.layer == -HANDS_LAYER || inset.layer == -GLOVES_LAYER || inset.layer == -BODYPARTS_HIGH_LAYER)
			inset.icon = get_masked_icon(inset.icon, offhand_iconstate)
		else if(inset.layer == -SHOES_LAYER)
			inset.icon = get_masked_icon(inset.icon, shoe_iconstate)
	inset.blend_mode = BLEND_INSET_OVERLAY
	inset.pixel_w -= image.pixel_w
	inset.pixel_z -= image.pixel_z
	current[part] = inset.appearance
	parts += inset.appearance

/// Layer the wearer's foreground over this sprite using BLEND_INSET_OVERLAY.
/// Build in order and assign once. Replacing a held item can change every pixel without changing the length.
/datum/atom_hud/alternate_appearance/erp/copy_overlays(atom/other, cut_old)
	var/list/parts = list()
	var/list/current = list()
	for(var/mutable_appearance/part as anything in target.overlays)
		if(!part.icon && (part.layer == -BODYPARTS_LAYER || part.layer == -BODYPARTS_HIGH_LAYER))
			var/list/limbs = grouped_limbs(part)
			if(limbs)
				for(var/mutable_appearance/limb as anything in limbs)
					add_inset(parts, current, limb)
				continue
		add_inset(parts, current, part)

	inset_cache = current
	parts += original_image.appearance
	if(parts ~= image.overlays)
		return
	image.overlays = parts
	// Assigning to image.overlays snapshots the list. Keep each client image and its own final sprite.
	for(var/datum/atom_hud/alternate_appearance/erp/peer as anything in inset_group)
		if(peer == src)
			continue
		parts[length(parts)] = peer.original_image
		peer.image.overlays = parts
