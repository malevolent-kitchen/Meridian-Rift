GLOBAL_LIST_EMPTY(aaerp_maskcache)

// == EXPANDED MIRROR OF ALT_APPEARANCE/BASIC ==
/datum/atom_hud/alternate_appearance/erp
	/// Target atom that this alt_appearance is applied to.
	var/atom/target
	/// The final mixdown image actually displayed in client.images, including layered overlays via BLEND_INSET_OVERLAY.
	var/image/image
	/// The original image that was provided for this overlay, before edits for BLEND_INSET_OVERLAY support.
	var/image/original_image
	/// The base key for this ERP part's series of appearances.  Used for finding other related alt_appearances.
	var/base_key = ""
	/// The size of this ERP part.  Used for bellies, et al, so people can disable hyper stuff.
	var/size
	// APHELION EDIT CHANGE START - Tums - share static lookups and group the matching HUDs
	/// HUDs on this target with the same layer, offsets and masks. Only the first subscribes to overlay changes.
	var/list/inset_group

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
	// APHELION EDIT CHANGE END

// APHELION EDIT CHANGE START - Tums - share the inset stack within a single rebuild
/datum/atom_hud/alternate_appearance/erp/New(key, image/base_image, options = AA_TARGET_SEE_APPEARANCE, in_target, in_basekey, in_size, in_bodytype, list/inset_groups)
	// Parent New checks visibility before this HUD is registered on its wearer.
	target = in_target
	base_key = in_basekey
	size = in_size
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

/// All facings in one rebuild use the same wearer and masks. Layer and sheet offsets decide
/// which foreground sprites to include and where they land on each image.
/datum/atom_hud/alternate_appearance/erp/proc/join_inset_group(list/inset_groups)
	var/group_key = "[num2text(image.layer, 12)]/[image.pixel_w]/[image.pixel_z]"
	inset_group = inset_groups[group_key]
	if(!inset_group)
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
	var/maxsize = get_max_size(viewer)
	if(size > maxsize)
		return FALSE

	// Larger variants register first. The largest may be this target's very first HUD.
	if(size + 1 <= maxsize && target.alternate_appearances?["[base_key][size + 1]"])
		return FALSE
	return TRUE

/// Return zero to hide this series from the viewer.
/datum/atom_hud/alternate_appearance/erp/proc/get_max_size(mob/viewer)
	return 0

/datum/atom_hud/alternate_appearance/erp/Destroy(force)
	if(inset_group)
		var/was_first = inset_group[1] == src
		inset_group -= src
		if(was_first && length(inset_group))
			var/datum/atom_hud/alternate_appearance/erp/next = inset_group[1]
			next.transfer_overlays = AA_MATCH_TARGET_OVERLAYS
		inset_group = null
	original_image = null
	if(target)
		LAZYREMOVE(target.update_on_z, image)
	QDEL_NULL(image)
	target = null
	return ..()
// APHELION EDIT CHANGE END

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
	// APHELION EDIT ADDITION START - Tums
	// unregister_atom also calls this for a departing viewer. Their own HUD can use the same key.
	if(!.)
		return FALSE
	LAZYREMOVE(target_atom.hud_list, appearance_key)
	target_atom.set_hud_image_inactive(appearance_key)
	if(!QDELETED(src))
		qdel(src)
	// APHELION EDIT ADDITION END

// APHELION EDIT ADDITION START - Tums
/// Keep only named, immutable sheets in the shared cache. Generated icons can change, and retaining
/// every fitted or recolored variant here would keep its whole sheet alive for the rest of the round.
/datum/atom_hud/alternate_appearance/erp/proc/get_masked_icon(image/source_overlay, mask_iconstate)
	var/source_icon = source_overlay.icon
	if(!source_icon)
		return null
	var/list/icon_cache
	if(isfile(source_icon) && length("[source_icon]"))
		icon_cache = GLOB.aaerp_maskcache[source_icon]
		var/icon/cached = icon_cache?[mask_iconstate]
		if(cached)
			return cached
		if(!icon_cache)
			icon_cache = list()
			GLOB.aaerp_maskcache[source_icon] = icon_cache

	var/static/list/mask_icons = list()
	if(!mask_icons[mask_iconstate])
		mask_icons[mask_iconstate] = icon('modular_nova/modules/tums/icons/helpers.dmi', mask_iconstate)
	var/icon/masked_iconfile = icon(source_icon)
	masked_iconfile.Blend(mask_icons[mask_iconstate], ICON_MULTIPLY)
	if(icon_cache)
		icon_cache[mask_iconstate] = masked_iconfile
	return masked_iconfile

/// prepare_bodypart_overlays groups plain limbs at the same layer. Compare the entire holder
/// appearance so a root with any tint, transform, offset, filters or emissive plane stays intact.
/datum/atom_hud/alternate_appearance/erp/proc/grouped_limbs(mutable_appearance/holder)
	var/list/limbs = holder.overlays
	if(holder.plane != FLOAT_PLANE || length(limbs) < 2)
		return
	var/mutable_appearance/neutral = mutable_appearance(layer = holder.layer)
	neutral.overlays = limbs
	if(neutral.appearance != holder)
		return
	for(var/mutable_appearance/limb as anything in limbs)
		if(limb.layer != holder.layer || !is_plain_bodypart_sprite(limb))
			return
	return limbs

/// Only arms move above the belly. A chest in the same holder keeps its own layer.
/datum/atom_hud/alternate_appearance/erp/proc/add_inset(list/parts, mutable_appearance/part)
	var/is_arm = part.layer == -BODYPARTS_LAYER && findtextEx(part.icon_state, "_arm")
	if(part.layer < image.layer && !is_arm)
		return

	var/image/inset = image(part)
	if(is_arm)
		inset.layer = -BODYPARTS_HIGH_LAYER

	if(inset.icon)
		if(inset.layer == -HANDS_LAYER || inset.layer == -GLOVES_LAYER || inset.layer == -BODYPARTS_HIGH_LAYER)
			inset.icon = get_masked_icon(inset, offhand_iconstate)
		else if(inset.layer == -SHOES_LAYER)
			inset.icon = get_masked_icon(inset, shoe_iconstate)
	inset.blend_mode = BLEND_INSET_OVERLAY
	inset.pixel_w -= image.pixel_w
	inset.pixel_z -= image.pixel_z
	parts += inset.appearance

/// Layer the wearer's foreground over this sprite using BLEND_INSET_OVERLAY.
/// Build in order and assign once. Replacing a held item can change every pixel without changing the length.
/datum/atom_hud/alternate_appearance/erp/copy_overlays(atom/other, cut_old)
	var/list/parts = list()
	for(var/mutable_appearance/part as anything in target.overlays)
		if(!part.icon && (part.layer == -BODYPARTS_LAYER || part.layer == -BODYPARTS_HIGH_LAYER))
			var/list/limbs = grouped_limbs(part)
			if(limbs)
				for(var/mutable_appearance/limb as anything in limbs)
					add_inset(parts, limb)
				continue
		add_inset(parts, part)

	parts += original_image
	image.overlays = parts
	// Assigning to image.overlays snapshots the list. Keep each client image and its own final sprite.
	for(var/datum/atom_hud/alternate_appearance/erp/peer as anything in inset_group)
		if(peer == src)
			continue
		parts[length(parts)] = peer.original_image
		peer.image.overlays = parts
// APHELION EDIT ADDITION END
