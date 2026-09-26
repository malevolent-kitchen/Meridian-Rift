/// A placement belongs to its container, never to the item's world appearance.
/datum/grid_placement
	var/x
	var/y
	var/width
	var/height
	/// Clockwise quarter turns, 0 through 3. Parity determines the physical footprint.
	var/rotated

/datum/grid_placement/New(x, y, width, height, rotated = FALSE)
	src.x = x
	src.y = y
	src.width = width
	src.height = height
	src.rotated = rotated

/datum/storage/backpack/grid
	storage_type = /datum/storage_interface/grid
	separate_item_displays = TRUE
	grid_width = 7
	grid_height = 4

/// Packing belongs to the original storage owner, including ordinary nested containers.
/datum/storage
	var/grid_enabled = FALSE
	/// Explicit profile until first measured, then the current grid, which a vacuum seal can enlarge.
	var/grid_width
	var/grid_height
	/// The grid this storage holds when not vacuum-sealed, and the shell it occupies outside. Fixed when first measured.
	var/list/grid_natural
	/// Narrow single-type storage keeps its slot count: every item takes one cell and its outer size is unchanged.
	var/grid_organizer = FALSE
	var/grid_capacity
	var/list/occupancy
	var/list/placements
	/// Forced/preloaded items which cannot fit stay accessible, but cannot be rearranged.
	var/list/overflow
	var/revision = 0
	var/obj/item/pending_item
	var/datum/grid_placement/pending_placement

/// Default shells for containers that fit in a backpack, indexed by weight class, as list(width, height).
GLOBAL_LIST_INIT(grid_inventory_class_shells, list(list(1, 2), list(2, 2), list(3, 3)))

/datum/storage/backpack/grid/New()
	..()
	enable_grid()

/**
 * Returns the grid this storage holds when not vacuum-sealed, as list(width, height). This is also the shell it
 * occupies inside another grid; see get_storage_footprint().
 *
 * An explicit profile wins: grid_width and grid_height, set on the datum type or copied from the parent item's
 * grid_profile. An organizer gets one cell per slot. Anything else gets as many cells as the most weight it could hold
 * before grids, and a container that fits in a backpack is capped at its weight class's shell, so nesting it never
 * gains space.
 *
 * Returns:
 * - list(width, height): A new list the caller may keep.
 */
/datum/storage/proc/get_natural_grid_dimensions()
	if(grid_natural)
		return grid_natural.Copy()
	if(grid_width && grid_height)
		return list(grid_width, grid_height)
	if(grid_organizer)
		return grid_inventory_layout(max_slots)
	return get_derived_grid_dimensions()

/**
 * Returns this storage's current grid as list(width, height), which sizes its own panel.
 *
 * The first call fixes the natural grid and vacuum-seals the storage if its contents need more; see
 * seal_grid_to_contents(). It never depends on grid_enabled: closed containers are measured before anything tracks them.
 *
 * Returns:
 * - list(width, height): A new list the caller may keep.
 */
/datum/storage/proc/get_grid_dimensions()
	if(!grid_natural)
		grid_natural = get_natural_grid_dimensions()
		grid_width = grid_natural[1]
		grid_height = grid_natural[2]
		seal_grid_to_contents()
	return list(grid_width, grid_height)

/// The capacity-derived grid, before any profile. See get_natural_grid_dimensions().
/datum/storage/proc/get_derived_grid_dimensions()
	var/list/largest = grid_inventory_default_footprint(max_specific_storage)
	var/cells = min(max_total_storage, max_slots * largest[1] * largest[2])
	var/list/dimensions
	var/obj/item/item_parent = parent
	if(istype(item_parent) && item_parent.w_class <= WEIGHT_CLASS_NORMAL)
		var/list/shell = GLOB.grid_inventory_class_shells[max(item_parent.w_class, WEIGHT_CLASS_TINY)]
		if(cells >= shell[1] * shell[2])
			dimensions = shell.Copy()
	dimensions ||= grid_inventory_layout(cells)
	// Hold at least one of every admitted shape: a sheath for one Bulky item must still take a 1x3 knife.
	var/long_side = 1
	var/short_side = 1
	for(var/weight_class in WEIGHT_CLASS_TINY to min(max_specific_storage, WEIGHT_CLASS_GIGANTIC))
		var/list/footprint = grid_inventory_default_footprint(weight_class)
		long_side = max(long_side, footprint[1], footprint[2])
		short_side = max(short_side, min(footprint[1], footprint[2]))
	var/current_long = max(dimensions[1], dimensions[2])
	var/current_short = min(dimensions[1], dimensions[2])
	if(current_long < long_side || current_short < short_side)
		dimensions = list(max(current_long, long_side), max(current_short, short_side))
	return dimensions

/**
 * Vacuum-seals this storage when it holds more than its natural grid.
 *
 * The grid inside expands until it holds everything, while the shell outside stays natural, so a kit spawned with
 * seven flashbangs is still a 3x3 box. A sealed storage accepts nothing new, and it shrinks back toward its natural grid
 * as items come out; see shrink_sealed_grid(). The extra room can never be refilled, so sealing adds no storage meta.
 * When nothing up to GRID_INVENTORY_MAX_CELLS holds the contents, the natural grid stays and the excess overflows.
 */
/datum/storage/proc/seal_grid_to_contents()
	if(is_grid_opaque())
		return
	var/list/items = list()
	for(var/obj/item/item in real_location)
		items += item
	if(!length(items))
		return
	var/list/layout = plan_grid_layout(items)
	if(layout)
		QDEL_LIST_ASSOC_VAL(layout)
		return
	var/list/dimensions = find_grid_fit(items, grid_natural[1] * grid_natural[2] + 1, GRID_INVENTORY_MAX_CELLS)
	grid_width = dimensions ? dimensions[1] : grid_natural[1]
	grid_height = dimensions ? dimensions[2] : grid_natural[2]

/**
 * Returns the smallest grid, within a range of cell counts, that packs every item.
 *
 * It borrows grid_width and grid_height while planning and restores them before returning.
 *
 * Arguments:
 * - items: The items that must all fit.
 * - min_cells, max_cells: The range of grid sizes to try.
 *
 * Returns:
 * - list(width, height)
 * - null: Nothing in the range holds them all.
 */
/datum/storage/proc/find_grid_fit(list/items, min_cells, max_cells)
	var/original_width = grid_width
	var/original_height = grid_height
	var/area = 0
	for(var/obj/item/item as anything in items)
		var/list/size = get_item_footprint(item)
		area += size[1] * size[2]
	var/list/found
	var/last_key
	for(var/cells in max(area, min_cells) to max_cells)
		var/list/dimensions = grid_inventory_layout(cells)
		var/key = "[dimensions[1]]x[dimensions[2]]"
		if(key == last_key)
			continue
		last_key = key
		grid_width = dimensions[1]
		grid_height = dimensions[2]
		var/list/layout = plan_grid_layout(items)
		if(layout)
			QDEL_LIST_ASSOC_VAL(layout)
			found = dimensions
			break
	grid_width = original_width
	grid_height = original_height
	return found

/// Whether this grid is vacuum-sealed: larger inside than its natural grid.
/datum/storage/proc/is_grid_sealed()
	return grid_natural && grid_width * grid_height > grid_natural[1] * grid_natural[2]

/**
 * Shrinks a vacuum-sealed grid after items come out, repacking what remains. Once everything fits the natural grid,
 * the seal is gone for good. It never grows the grid.
 */
/datum/storage/proc/shrink_sealed_grid()
	if(QDELETED(src) || !grid_enabled || !is_grid_sealed())
		return
	var/list/items = list()
	for(var/obj/item/item as anything in placements)
		items += item
	items += overflow
	var/original_width = grid_width
	var/original_height = grid_height
	var/list/target = grid_natural.Copy()
	grid_width = target[1]
	grid_height = target[2]
	var/list/layout = length(items) ? plan_grid_layout(items) : list()
	if(!layout)
		// Still too full for the natural grid: shrink as far as the remaining items allow.
		grid_width = original_width
		grid_height = original_height
		target = find_grid_fit(items, grid_natural[1] * grid_natural[2] + 1, original_width * original_height - 1)
		if(!target)
			return
		grid_width = target[1]
		grid_height = target[2]
		layout = plan_grid_layout(items)
		if(!layout)
			grid_width = original_width
			grid_height = original_height
			return
	grid_capacity = grid_width * grid_height
	apply_grid_layout(layout)
	refresh_views()

/**
 * Returns whether this storage keeps its own rules inside grids instead of packing its contents.
 *
 * Numerically stacking bags, such as ore bags, merge contents that a grid cannot. They occupy a fixed shell, never
 * grid-enable, and open with their ordinary interface. Organizers are never opaque.
 */
/datum/storage/proc/is_grid_opaque()
	return numerical_stacking && !grid_organizer

/**
 * Returns the footprint an item takes in this storage's grid, as list(width, height).
 *
 * Organizers give every item one cell, so they hold exactly as many items as they have slots.
 */
/datum/storage/proc/get_item_footprint(obj/item/item)
	if(grid_organizer)
		return list(1, 1)
	return item.get_storage_footprint()

/**
 * Starts packing this storage's contents into a grid, in a planned layout when one exists.
 *
 * Arguments:
 * - width, height: An explicit natural size. Omit both to use get_natural_grid_dimensions(). Either way, contents
 *   that need more vacuum-seal the grid.
 */
/datum/storage/proc/enable_grid(width, height)
	if(grid_enabled || is_grid_opaque())
		return
	grid_enabled = TRUE
	if(width && height)
		grid_natural = list(width, height)
		grid_width = width
		grid_height = height
		seal_grid_to_contents()
	var/list/dimensions = get_grid_dimensions()
	grid_width = dimensions[1]
	grid_height = dimensions[2]
	grid_capacity = grid_width * grid_height
	occupancy = new /list(grid_capacity)
	placements = list()
	overflow = list()
	var/list/items = list()
	for(var/obj/item/item in real_location)
		items += item
	if(!length(items))
		return
	// Preloaded kits start in their planned layout, so a vacuum-sealed grid never overflows.
	var/list/layout = plan_grid_layout(items)
	if(layout)
		var/obj/item/previous_item = pending_item
		var/datum/grid_placement/previous_placement = pending_placement
		for(var/obj/item/item as anything in layout)
			pending_item = item
			pending_placement = layout[item]
			track_item(item)
		pending_item = previous_item
		pending_placement = previous_placement
		QDEL_LIST_ASSOC_VAL(layout)
		return
	var/list/areas = list()
	for(var/obj/item/item as anything in items)
		var/list/size = get_item_footprint(item)
		areas[item] = size[1] * size[2]
	sortTim(areas, GLOBAL_PROC_REF(cmp_numeric_dsc), associative = TRUE)
	for(var/obj/item/item as anything in areas)
		track_item(item)

/**
 * Returns the full rectangle, at most max_width wide and no taller than twice its width, that holds at least the
 * requested cells while wasting the fewest. Ties go to the squarer shape, then the wider one.
 *
 * Arguments:
 * - cells: How many cells the grid needs. Clamped to 1 through GRID_INVENTORY_MAX_CELLS.
 * - max_width: The widest grid allowed.
 * - max_height: The tallest grid allowed. Optional.
 *
 * Returns:
 * - list(width, height)
 * - null: No rectangle meets the limits.
 */
/proc/grid_inventory_layout(cells, max_width = 7, max_height)
	cells = clamp(ceil(cells), 1, GRID_INVENTORY_MAX_CELLS)
	var/best_width
	var/best_height
	for(var/width in 1 to min(max_width, cells))
		var/height = ceil(cells / width)
		if(height > width * 2 || (max_height && height > max_height))
			continue
		if(best_width)
			var/waste = width * height - cells
			var/best_waste = best_width * best_height - cells
			if(waste > best_waste || (waste == best_waste && abs(width - height) > abs(best_width - best_height)))
				continue
		best_width = width
		best_height = height
	return best_width ? list(best_width, best_height) : null

/datum/storage/proc/clear_grid()
	for(var/obj/item/item as anything in placements + overflow)
		untrack_item(item)
	QDEL_NULL(pending_placement)
	pending_item = null

/// Checks only the proposed rectangle; ignoring an item makes moves atomic.
/datum/storage/proc/fits(obj/item/item, x, y, rotated = FALSE, list/size)
	if(!size)
		size = get_item_footprint(item)
	if(rotated != round(rotated) || rotated < 0 || rotated > 3)
		return FALSE
	var/width = size[rotated % 2 ? 2 : 1]
	var/height = size[rotated % 2 ? 1 : 2]
	if(width < 1 || height < 1 || width != round(width) || height != round(height))
		return FALSE
	if(x != round(x) || y != round(y) || x < 1 || y < 1 || x + width - 1 > grid_width || y + height - 1 > grid_height)
		return FALSE
	for(var/cell_y in y to y + height - 1)
		for(var/cell_x in x to x + width - 1)
			var/index = (cell_y - 1) * grid_width + cell_x
			if(index > grid_capacity)
				return FALSE
			var/obj/item/occupant = occupancy[index]
			if(occupant && occupant != item)
				return FALSE
	return TRUE

/datum/storage/proc/first_fit(obj/item/item, rotation = 0)
	var/list/size = get_item_footprint(item)
	for(var/cell_y in 1 to grid_height)
		for(var/cell_x in 1 to grid_width)
			for(var/rotated in list(rotation, (rotation + 1) % 4))
				if(fits(item, cell_x, cell_y, rotated, size))
					return make_placement(item, cell_x, cell_y, rotated)

/datum/storage/proc/make_placement(obj/item/item, x, y, rotated)
	var/list/size = get_item_footprint(item)
	return new /datum/grid_placement(x, y, size[rotated % 2 ? 2 : 1], size[rotated % 2 ? 1 : 2], rotated)

/datum/storage/proc/clear_placement(obj/item/item)
	var/datum/grid_placement/old = placements[item]
	if(!old)
		return
	for(var/cell_y in old.y to old.y + old.height - 1)
		for(var/cell_x in old.x to old.x + old.width - 1)
			occupancy[(cell_y - 1) * grid_width + cell_x] = null
	placements -= item
	qdel(old)

/datum/storage/proc/commit_placement(obj/item/item, datum/grid_placement/placement)
	clear_placement(item)
	overflow -= item
	if(placement)
		placements[item] = placement
		for(var/cell_y in placement.y to placement.y + placement.height - 1)
			for(var/cell_x in placement.x to placement.x + placement.width - 1)
				occupancy[(cell_y - 1) * grid_width + cell_x] = item
	else
		overflow |= item
	revision++
	refresh_parent_grid_previews()

/// A closed container can change eligibility without refreshing any panel of its own.
/datum/storage/proc/refresh_parent_grid_previews()
	var/datum/storage/enclosing_storage = parent?.loc?.atom_storage
	for(var/mob/user as anything in enclosing_storage?.storage_interfaces)
		if(user.grid_inventory)
			addtimer(CALLBACK(user.grid_inventory, TYPE_PROC_REF(/datum/grid_inventory_session, refresh_hover)), 0, TIMER_UNIQUE)

/datum/storage/proc/grid_has_capacity(obj/item/to_insert)
	// A vacuum-sealed kit cannot be restuffed until it shrinks back to its natural grid.
	if(is_grid_sealed())
		return FALSE
	if(grid_autosort)
		return can_fit_after_sort(to_insert)
	if(length(overflow))
		return FALSE
	if(to_insert == pending_item && pending_placement)
		return fits(to_insert, pending_placement.x, pending_placement.y, pending_placement.rotated)
	var/datum/grid_placement/free = first_fit(to_insert)
	. = !isnull(free)
	qdel(free)

/datum/storage/proc/track_item(obj/item/item)
	if(QDELETED(item))
		return
	// The after-initialize callback also catches storage created during item initialization.
	item.atom_storage?.enable_grid()
	if(placements[item] || item in overflow)
		return
	RegisterSignal(item, COMSIG_ITEM_WEIGHT_CLASS_CHANGED, PROC_REF(item_resized))
	RegisterSignal(item, COMSIG_QDELETING, PROC_REF(item_deleted))
	var/datum/grid_placement/placement
	if(item == pending_item && pending_placement && fits(item, pending_placement.x, pending_placement.y, pending_placement.rotated))
		placement = make_placement(item, pending_placement.x, pending_placement.y, pending_placement.rotated)
	else
		placement = first_fit(item)
	commit_placement(item, placement)
	request_grid_sort(now = TRUE)

/datum/storage/proc/untrack_item(obj/item/item)
	UnregisterSignal(item, list(COMSIG_ITEM_WEIGHT_CLASS_CHANGED, COMSIG_QDELETING))
	clear_placement(item)
	overflow -= item
	revision++
	refresh_parent_grid_previews()
	request_grid_sort()
	if(!QDELETED(src) && is_grid_sealed())
		addtimer(CALLBACK(src, PROC_REF(shrink_sealed_grid)), 0, TIMER_UNIQUE)

/datum/storage/proc/item_deleted(obj/item/source)
	SIGNAL_HANDLER
	untrack_item(source)
	refresh_views()

/datum/storage/proc/item_resized(obj/item/source)
	SIGNAL_HANDLER
	var/datum/grid_placement/old = placements[source]
	// Retain the player's anchor and orientation; never repack unrelated items.
	var/datum/grid_placement/replacement
	if(old && fits(source, old.x, old.y, old.rotated))
		replacement = make_placement(source, old.x, old.y, old.rotated)
	commit_placement(source, replacement)
	request_grid_sort(now = TRUE)
	refresh_views()

/datum/storage/proc/grid_contents_changed_w_class(obj/item/changed, new_w_class)
	SIGNAL_HANDLER
	// Geometry changes are handled above. Oversized contents remain take-only as well.
	if(new_w_class > max_specific_storage && !is_type_in_typecache(changed, exception_hold))
		commit_placement(changed, null)
		refresh_views()

/// All HUD mutations recheck access and ownership at the time of the action.
/datum/storage/proc/can_grid_interact(mob/user)
	if(user.grid_inventory)
		return user.grid_inventory.can_interact(src)
	if(!isliving(user) || user.active_storage != src || locked || ismecha(user.loc))
		return FALSE
	var/mob/living/living_user = user
	return (living_user.mobility_flags & MOBILITY_STORAGE) && user.can_perform_action(parent, FORBID_TELEKINESIS_REACH)

/datum/storage/proc/move_item(mob/user, obj/item/item, x, y, rotated, expected_revision)
	if(!can_grid_interact(user) || QDELETED(item) || item.loc != real_location || !placements[item])
		return FALSE
	if(expected_revision != revision || !fits(item, x, y, rotated))
		return FALSE
	// Arranging by hand takes over from auto-sort.
	if(grid_autosort)
		set_grid_autosort(FALSE, user)
	commit_placement(item, make_placement(item, x, y, rotated))
	refresh_views()
	return TRUE

/datum/storage/proc/insert_at(mob/user, obj/item/item, x, y, rotated)
	if(!can_grid_interact(user) || QDELETED(item) || item != user.get_active_held_item() || pending_item)
		return FALSE
	// With auto-sort on, the sort chooses the position, so only the container's capacity matters.
	if(!grid_autosort && !fits(item, x, y, rotated))
		return FALSE
	pending_item = item
	pending_placement = make_placement(item, x, y, rotated)
	. = attempt_insert(item, user) && item.loc == real_location
	pending_item = null
	QDEL_NULL(pending_placement)

/datum/storage/backpack/grid/refresh_views()
	var/list/viewers = list()
	for(var/mob/user in can_see_contents())
		if(!isobserver(user) && !can_grid_interact(user))
			hide_contents(user)
		else
			viewers += user
	// Orient once per mutation, not once per viewer (which would be quadratic).
	orient_storage()
	for(var/mob/user as anything in viewers)
		var/list/elements = storage_interfaces[user].list_ui_elements()
		LAZYOR(user.hud_used.screen_groups[HUD_GROUP_STORAGE], elements)
		user.client.screen |= elements

/datum/storage/backpack/grid/orient_storage()
	for(var/mob/user as anything in storage_interfaces)
		storage_interfaces[user].update_position(screen_start_x, screen_pixel_x, screen_start_y, screen_pixel_y, grid_width, grid_height, user, real_location)

// Physical items never serve as grid drop targets.
/datum/storage/backpack/grid/mousedrop_receive(atom/dropped_onto, atom/movable/target, mob/user, params)
	return
