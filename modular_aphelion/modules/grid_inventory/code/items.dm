/// Optional physical footprint, independent of world icons and inventory artwork.
/obj/item
	var/list/storage_footprint
	var/storage_inventory_icon

/**
 * Returns the cells this item occupies inside a grid, as list(width, height).
 *
 * A container is an honest shell: it is at least as large outside as its natural grid inside, so nesting never adds
 * space. A vacuum-sealed kit holds more than that until items come out, but it cannot be refilled. Organizers are the
 * exception; their slots hold items too small to matter, and they keep their own footprint.
 *
 * Returns:
 * - list(width, height): A new list the caller may keep.
 */
/obj/item/proc/get_storage_footprint()
	var/list/footprint = storage_footprint ? storage_footprint.Copy() : grid_inventory_default_footprint(w_class)
	if(atom_storage && !atom_storage.grid_organizer)
		var/list/inner = atom_storage.get_natural_grid_dimensions()
		if(inner[1] * inner[2] > footprint[1] * footprint[2])
			return inner
	return footprint

/**
 * Returns the default footprint for a weight class, as list(width, height).
 *
 * Tiny through Bulky have an area equal to their weight class, so pre-grid weight budgets carry over as cells.
 */
/proc/grid_inventory_default_footprint(w_class)
	switch(w_class)
		if(WEIGHT_CLASS_TINY)
			return list(1, 1)
		if(WEIGHT_CLASS_SMALL)
			return list(1, 2)
		if(WEIGHT_CLASS_NORMAL)
			return list(1, 3)
		if(WEIGHT_CLASS_BULKY)
			return list(2, 2)
		if(WEIGHT_CLASS_HUGE)
			return list(2, 3)
	return list(3, 3)

/obj/item/storage
	/// Explicit grid for this item's storage, as list(width, height). Lets kits that share a storage datum differ.
	var/list/grid_profile

/obj/item/storage/create_storage(max_slots, max_specific_storage, max_total_storage, list/canhold, list/canthold, storage_type, rustle_sound, remove_rustle_sound)
	. = ..()
	if(grid_profile)
		atom_storage.grid_width = grid_profile[1]
		atom_storage.grid_height = grid_profile[2]

/// Call after changing custom footprint state (weight changes already notify storage).
/obj/item/proc/storage_footprint_changed()
	SEND_SIGNAL(src, COMSIG_ITEM_WEIGHT_CLASS_CHANGED, w_class, w_class)

/// Mutable copy: transforming this must never transform the world item.
/obj/item/proc/get_storage_inventory_appearance()
	// Changed states/overlays use the live appearance until dedicated variants exist.
	if(storage_inventory_icon && can_use_storage_inventory_art())
		var/static/list/sampled_art = list()
		if(!sampled_art[storage_inventory_icon])
			var/icon/art = icon(storage_inventory_icon)
			var/scale = min(1, 96 / max(art.Width(), art.Height()))
			art.Scale(max(1, round(art.Width() * scale)), max(1, round(art.Height() * scale)))
			sampled_art[storage_inventory_icon] = art
		var/mutable_appearance/art = mutable_appearance(sampled_art[storage_inventory_icon])
		art.color = color
		return art
	var/mutable_appearance/live_art = new(appearance)
	live_art.overlays = get_storage_inventory_overlays()
	return live_art

/// World lighting masks are not item artwork and must not enter the HUD planes.
/obj/item/proc/get_storage_inventory_overlays()
	var/list/visible_overlays = list()
	for(var/mutable_appearance/overlay as anything in overlays)
		if(PLANE_TO_TRUE(overlay.plane) != EMISSIVE_PLANE)
			visible_overlays += overlay
	return visible_overlays

/obj/item/proc/can_use_storage_inventory_art()
	return icon_state == initial(icon_state) && !length(get_storage_inventory_overlays())

/obj/item/storage/backpack/grid_pilot
	name = "grid inventory pilot backpack"
	desc = "An experimental backpack with a 7 by 4 packing grid. Drag items to arrange them, and rotate during the drag with Q, E or the mouse wheel. Double-click containers to open them."
	storage_type = /datum/storage/backpack/grid

/// Explicitly spawnable showcase. No loadouts, vendors or ordinary backpacks are converted.
/obj/item/storage/backpack/grid_pilot/sample/PopulateContents()
	new /obj/item/lighter/grid_sample(src)
	new /obj/item/reagent_containers/cup/glass/bottle/grid_sample(src)
	new /obj/item/crowbar/grid_sample(src)
	new /obj/item/storage/medkit/grid_sample(src)

/obj/item/lighter/grid_sample
	storage_footprint = list(1, 1)
	storage_inventory_icon = 'modular_aphelion/modules/grid_inventory/icons/lighter.png'

/obj/item/lighter/grid_sample/can_use_storage_inventory_art()
	// The stock engraving is replaced by the dedicated case art, not pasted on it.
	// A flame or additional overlays must still use the live item appearance.
	if(lit)
		return FALSE
	for(var/mutable_appearance/overlay as anything in get_storage_inventory_overlays())
		if(overlay.icon != icon || overlay.icon_state != "lighter_overlay_[overlay_state]")
			return FALSE
	return TRUE

/obj/item/reagent_containers/cup/glass/bottle/grid_sample
	storage_footprint = list(1, 2)
	storage_inventory_icon = 'modular_aphelion/modules/grid_inventory/icons/bottle.png'

/obj/item/crowbar/grid_sample
	storage_footprint = list(1, 3)
	storage_inventory_icon = 'modular_aphelion/modules/grid_inventory/icons/crowbar.png'

/obj/item/storage/medkit/grid_sample
	storage_inventory_icon = 'modular_aphelion/modules/grid_inventory/icons/firstaid.png'
