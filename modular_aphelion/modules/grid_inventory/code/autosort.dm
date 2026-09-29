/datum/storage
	/// Keeps this grid packed after every change while a complete packing exists. Shared by every viewer.
	var/grid_autosort = FALSE
	/// Whether this storage sorts itself from the start, as admin and debug storage does, so its panel's Sort button
	/// toggles grid_autosort. Elsewhere the button organizes; see organize_grid(). Set wherever grid_autosort is set by
	/// type or at install.
	var/grid_autosort_default = FALSE
	/// Revision that grid_fit_cache belongs to.
	var/grid_fit_cache_revision
	/// Hover preview verdicts for "fits once sorted", keyed by footprint, so hovering never reruns the planner.
	var/list/grid_fit_cache

/// Set while panels evaluate hover previews, so capacity checks stay on the planner's cheap path.
GLOBAL_VAR_INIT(grid_inventory_previewing, FALSE)

/**
 * Switches auto-sort for this grid, as its panel's Sort button does on storage that sorts itself; see
 * grid_autosort_default.
 *
 * Arguments:
 * - user: The mob pressing the button. They must be able to interact with this grid.
 *
 * Returns:
 * - TRUE: The toggle changed.
 * - FALSE: The grid is not enabled or the user cannot interact with it.
 */
/datum/storage/proc/toggle_grid_autosort(mob/user)
	if(!grid_enabled || !can_grid_interact(user))
		return FALSE
	set_grid_autosort(!grid_autosort, user)
	return TRUE

/**
 * Turns auto-sort on or off. Turning it on sorts immediately. Every viewer's Sort button refreshes.
 *
 * Arguments:
 * - enabled: The new state.
 * - user: The mob that caused the change, who gets a balloon alert. Optional.
 */
/datum/storage/proc/set_grid_autosort(enabled, mob/user)
	if(grid_autosort == enabled)
		return
	grid_autosort = enabled
	if(enabled)
		sort_grid()
	if(user)
		parent.balloon_alert(user, enabled ? "auto-sort on" : "auto-sort off")
	refresh_views()

/**
 * Organizes this grid for a user, as its panel's Sort button does on storage that doesn't sort itself: they stand still
 * through a do_after of grid_inventory_organize_time() for the items it holds, then it sorts once, packing whatever it
 * holds by then. Moving, or anything else that breaks the do_after, leaves the grid as it was, and so does a sort that
 * finds no complete packing, which the user is told. It sleeps for the do_after.
 *
 * The user reads the exact container they organize. Others read the outermost one they can see, so a box in a worn
 * backpack reads as the backpack; see grid_visible_container(). The blind hear only someone rummaging.
 *
 * While the user is already organizing, it refuses at once, and silently.
 *
 * Arguments:
 * - user: The mob organizing. They must be able to interact with this grid.
 *
 * Returns:
 * - TRUE: The grid sorted.
 * - FALSE: It refused, the do_after broke, or no complete packing exists.
 */
/datum/storage/proc/organize_grid(mob/user)
	if(!grid_enabled || DOING_INTERACTION(user, "grid_organize") || !can_grid_interact(user))
		return FALSE
	var/atom/seen = grid_visible_container()
	user.visible_message(
		span_notice("[user] starts organizing [seen.loc == user ? "[user.p_their()] [seen.name]" : "\the [seen]"]..."),
		span_notice("You start organizing \the [parent]..."),
		span_hear("You hear someone rummaging through something..."),
	)
	// The progress bar draws over the first target, and the container can be out of sight in a bag.
	if(!do_after(user, grid_inventory_organize_time(length(placements) + length(overflow)), list(user, parent), interaction_key = "grid_organize"))
		return FALSE
	if(!sort_grid())
		parent.balloon_alert(user, "can't pack any tighter")
		return FALSE
	refresh_views()
	to_chat(user, span_notice("You finish organizing \the [parent]."))
	return TRUE

/**
 * Returns how long organizing a grid takes for the items it holds: GRID_INVENTORY_ORGANIZE_BASE, and
 * GRID_INVENTORY_ORGANIZE_PER_ITEM for each item, at most GRID_INVENTORY_ORGANIZE_MAX.
 *
 * Arguments:
 * - item_count: The items in the grid, placed and overflowing.
 */
/proc/grid_inventory_organize_time(item_count)
	return min(GRID_INVENTORY_ORGANIZE_MAX, GRID_INVENTORY_ORGANIZE_BASE + item_count * GRID_INVENTORY_ORGANIZE_PER_ITEM)

/**
 * Returns the outermost container others can see this storage in: its parent, or the item with storage that holds it,
 * and so on outward, up to the first holder that is not an item with storage, such as a mob or a turf. A box in a worn
 * backpack is seen as the backpack.
 */
/datum/storage/proc/grid_visible_container()
	var/atom/container = parent
	while(isitem(container.loc) && container.loc.atom_storage)
		container = container.loc
	return container

/**
 * Keeps an auto-sorted grid sorted after a change.
 *
 * Insertions and resizes sort immediately, so a new item never flashes through overflow. Removals, and every change
 * during a mass insertion or removal, sort once on the next tick instead.
 *
 * Arguments:
 * - now: Sort immediately unless a mass operation is running.
 */
/datum/storage/proc/request_grid_sort(now = FALSE)
	if(!grid_autosort || !grid_enabled)
		return
	if(now && !block_insert_remove_updates)
		sort_grid()
		return
	addtimer(CALLBACK(src, PROC_REF(deferred_grid_sort)), 0, TIMER_UNIQUE)

/datum/storage/proc/deferred_grid_sort()
	if(QDELETED(src) || !grid_autosort || !grid_enabled)
		return
	if(sort_grid())
		refresh_views()

/**
 * Repacks every item in this grid, including overflow, into a sorted layout.
 *
 * Returns:
 * - TRUE: Every item was placed; overflow is now empty.
 * - FALSE: No complete packing was found within budget. The layout is unchanged.
 */
/datum/storage/proc/sort_grid()
	if(!grid_enabled)
		return FALSE
	var/list/items = list()
	for(var/obj/item/item as anything in placements)
		items += item
	items += overflow
	var/list/layout = plan_grid_layout(items)
	if(!layout)
		return FALSE
	apply_grid_layout(layout)
	return TRUE

/**
 * Returns whether an item would fit if this grid were sorted, without changing the grid.
 *
 * Hover previews reuse a verdict cached per revision and footprint, and never run the exact search, so a preview can
 * show red for an item that a real insertion would still fit.
 */
/datum/storage/proc/can_fit_after_sort(obj/item/to_insert)
	var/list/size = get_item_footprint(to_insert)
	var/key = "[min(size[1], size[2])]x[max(size[1], size[2])]"
	var/previewing = GLOB.grid_inventory_previewing
	if(previewing)
		if(grid_fit_cache_revision != revision)
			grid_fit_cache = list()
			grid_fit_cache_revision = revision
		if(!isnull(grid_fit_cache[key]))
			return grid_fit_cache[key]
	var/list/items = list(to_insert)
	for(var/obj/item/item as anything in placements)
		items |= item
	items |= overflow
	. = !isnull(plan_grid_layout(items, exact = !previewing))
	if(previewing)
		grid_fit_cache[key] = .

/**
 * Plans a sorted layout: largest first, identical items together, filled in reading order from the top-left, landscape first.
 *
 * A greedy pass places each item at the first spot that fits. When that leaves something out and exact is set, a
 * depth-first search takes the first empty cell in reading order and either anchors an unplaced shape there or leaves
 * it empty. By the bottom-left placement theorem that search finds a packing whenever one exists, but it gives up after
 * GRID_INVENTORY_SORT_BUDGET steps.
 *
 * Arguments:
 * - items: The items to place.
 * - exact: Whether to search when the greedy pass fails. Hover previews skip it.
 *
 * Returns:
 * - list: item -> /datum/grid_placement for every item. The caller owns the placements.
 * - null: No complete packing was found.
 */
/datum/storage/proc/plan_grid_layout(list/items, exact = TRUE)
	var/list/entries = list()
	var/total_area = 0
	for(var/obj/item/item as anything in items)
		var/list/size = get_item_footprint(item)
		entries[++entries.len] = list(item, size[1], size[2])
		total_area += size[1] * size[2]
	if(total_area > grid_width * grid_height)
		return null
	sortTim(entries, GLOBAL_PROC_REF(cmp_grid_sort_entries))
	var/list/cells = new /list(grid_width * grid_height)
	var/list/layout = list()
	for(var/list/entry as anything in entries)
		var/list/spot = grid_sort_first_spot(cells, entry[2], entry[3])
		if(!spot)
			return exact ? grid_sort_search(entries, total_area) : null
		var/width = spot[3] ? entry[3] : entry[2]
		var/height = spot[3] ? entry[2] : entry[3]
		grid_sort_mark(cells, spot[1], spot[2], width, height, TRUE)
		layout[entry[1]] = new /datum/grid_placement(spot[1], spot[2], width, height, spot[3])
	return layout

/// Returns list(x, y, rotated) for the first reading-order spot where a width by height footprint fits. Every spot is
/// tried lying flat before any is tried upright, so long items line up in rows. Only spots whose footprint stays inside
/// the grid are tried, and the planning cells are read directly.
/datum/storage/proc/grid_sort_first_spot(list/cells, width, height)
	var/list/orientations = width == height ? list(0) : (width > height ? list(0, 1) : list(1, 0))
	for(var/rotated in orientations)
		var/placed_width = rotated ? height : width
		var/placed_height = rotated ? width : height
		for(var/top in grid_height to placed_height step -1)
			var/y = top - placed_height + 1
			for(var/x in 1 to grid_width - placed_width + 1)
				var/free = TRUE
				for(var/cell_y in y to top)
					var/row = (cell_y - 1) * grid_width
					for(var/cell_x in x to x + placed_width - 1)
						if(cells[row + cell_x])
							free = FALSE
							break
					if(!free)
						break
				if(free)
					return list(x, y, rotated)

/datum/storage/proc/grid_sort_fits(list/cells, x, y, width, height)
	if(x < 1 || y < 1 || x + width - 1 > grid_width || y + height - 1 > grid_height)
		return FALSE
	for(var/cell_y in y to y + height - 1)
		for(var/cell_x in x to x + width - 1)
			if(cells[(cell_y - 1) * grid_width + cell_x])
				return FALSE
	return TRUE

/datum/storage/proc/grid_sort_mark(list/cells, x, y, width, height, value)
	for(var/cell_y in y to y + height - 1)
		for(var/cell_x in x to x + width - 1)
			cells[(cell_y - 1) * grid_width + cell_x] = value

/**
 * The exact fallback for plan_grid_layout(). Identical shapes are interchangeable, so it branches on shapes rather than
 * items, then hands each shape's placements to its items in sorted order.
 *
 * Returns:
 * - list: item -> /datum/grid_placement.
 * - null: The budget ran out or no packing exists.
 */
/datum/storage/proc/grid_sort_search(list/entries, total_area)
	var/list/shape_keys = list()
	var/list/shape_sizes = list()
	var/list/shape_items = list()
	var/list/remaining = list()
	var/list/own_sizes = list()
	for(var/list/entry as anything in entries)
		var/key = "[min(entry[2], entry[3])]x[max(entry[2], entry[3])]"
		if(!shape_items[key])
			shape_keys += key
			shape_sizes[key] = list(max(entry[2], entry[3]), min(entry[2], entry[3]))
			shape_items[key] = list()
			remaining[key] = 0
		shape_items[key] += entry[1]
		remaining[key] += 1
		own_sizes[entry[1]] = list(entry[2], entry[3])
	var/list/placed = list()
	var/list/steps = list(0)
	if(!grid_sort_step(new /list(grid_width * grid_height), shape_keys, shape_sizes, remaining, placed, total_area, grid_width * grid_height, 1, steps))
		return null
	var/list/layout = list()
	var/list/used = list()
	for(var/list/spot as anything in placed)
		var/key = spot[1]
		used[key] = (used[key] || 0) + 1
		var/obj/item/item = shape_items[key][used[key]]
		var/list/own = own_sizes[item]
		layout[item] = new /datum/grid_placement(spot[2], spot[3], spot[4], spot[5], (spot[4] == own[1] && spot[5] == own[2]) ? 0 : 1)
	return layout

/**
 * One step of grid_sort_search(). Every cell before position in reading order is already decided, so the first empty
 * cell can only be covered by a footprint whose top-left corner sits on it, or stay empty.
 *
 * Arguments:
 * - cells: Occupancy for the plan; TRUE for filled, "empty" for cells deliberately left free.
 * - remaining_area: Cells the unplaced shapes still need.
 * - free_cells: Undecided cells from position onward.
 * - position: Reading-order index to start looking for the first empty cell.
 * - steps: A one-element list counting search steps against GRID_INVENTORY_SORT_BUDGET.
 */
/datum/storage/proc/grid_sort_step(list/cells, list/shape_keys, list/shape_sizes, list/remaining, list/placed, remaining_area, free_cells, position, list/steps)
	if(!remaining_area)
		return TRUE
	if(remaining_area > free_cells || position > grid_width * grid_height || ++steps[1] > GRID_INVENTORY_SORT_BUDGET)
		return FALSE
	var/cell_x
	var/cell_top
	for(position in position to grid_width * grid_height)
		cell_x = (position - 1) % grid_width + 1
		cell_top = grid_height - round((position - 1) / grid_width)
		if(!cells[(cell_top - 1) * grid_width + cell_x])
			break
	if(cells[(cell_top - 1) * grid_width + cell_x])
		return FALSE
	for(var/key in shape_keys)
		if(!remaining[key])
			continue
		var/list/size = shape_sizes[key]
		for(var/rotated in (size[1] == size[2] ? list(0) : list(0, 1)))
			var/width = rotated ? size[2] : size[1]
			var/height = rotated ? size[1] : size[2]
			var/y = cell_top - height + 1
			if(!grid_sort_fits(cells, cell_x, y, width, height))
				continue
			grid_sort_mark(cells, cell_x, y, width, height, TRUE)
			remaining[key]--
			placed[++placed.len] = list(key, cell_x, y, width, height)
			if(grid_sort_step(cells, shape_keys, shape_sizes, remaining, placed, remaining_area - width * height, free_cells - width * height, position + 1, steps))
				return TRUE
			placed.len--
			remaining[key]++
			grid_sort_mark(cells, cell_x, y, width, height, null)
			if(steps[1] > GRID_INVENTORY_SORT_BUDGET)
				return FALSE
	if(free_cells - 1 < remaining_area)
		return FALSE
	var/index = (cell_top - 1) * grid_width + cell_x
	cells[index] = "empty"
	if(grid_sort_step(cells, shape_keys, shape_sizes, remaining, placed, remaining_area, free_cells - 1, position + 1, steps))
		return TRUE
	cells[index] = null
	return FALSE

/// Replaces every placement with a planned layout in one revision.
/datum/storage/proc/apply_grid_layout(list/layout)
	for(var/obj/item/item as anything in placements)
		qdel(placements[item])
	placements = list()
	occupancy = new /list(grid_capacity)
	overflow.Cut()
	for(var/obj/item/item as anything in layout)
		var/datum/grid_placement/placement = layout[item]
		placements[item] = placement
		for(var/cell_y in placement.y to placement.y + placement.height - 1)
			for(var/cell_x in placement.x to placement.x + placement.width - 1)
				occupancy[(cell_y - 1) * grid_width + cell_x] = item
	revision++
	refresh_parent_grid_previews()

/// Auto-sort order for list(item, width, height) entries: largest area, longest side, type path, then name.
/proc/cmp_grid_sort_entries(list/first, list/second)
	var/difference = second[2] * second[3] - first[2] * first[3]
	if(difference)
		return difference
	difference = max(second[2], second[3]) - max(first[2], first[3])
	if(difference)
		return difference
	var/obj/item/first_item = first[1]
	var/obj/item/second_item = second[1]
	difference = sorttext("[second_item.type]", "[first_item.type]")
	if(difference)
		return difference
	return sorttext(second_item.name, first_item.name)
