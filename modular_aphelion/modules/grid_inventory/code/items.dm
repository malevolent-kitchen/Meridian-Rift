/// Optional physical footprint, independent of world icons and inventory artwork.
/obj/item
	var/list/storage_footprint
	var/storage_inventory_icon

/**
 * Returns the cells this item occupies inside a grid, as list(width, height).
 *
 * Without a storage_footprint override, it is its weight class's footprint. A long one lies long side down when its
 * type's art is wider than tall, and stands otherwise; see grid_inventory_lies_flat(). Either way its area, and so the
 * capacity it takes, is the same.
 *
 * A container is an honest shell: it is at least as large outside as its natural grid inside, so nesting never adds
 * space, and it keeps its weight class's footprint standing. A vacuum-sealed kit holds more than that until items come
 * out, but it cannot be refilled. Organizers are the exception; their slots hold items too small to matter, and they
 * keep their own footprint.
 *
 * Honest shells are an anti-meta rule, so admin and debug tools are exempt too: storage that grows to fit keeps the
 * item's own footprint, whatever its grid grows to. See grid_expands_to_fit.
 *
 * Returns:
 * - list(width, height): A new list the caller may keep.
 */
/obj/item/proc/get_storage_footprint()
	var/list/footprint
	if(storage_footprint)
		footprint = storage_footprint.Copy()
	else
		footprint = grid_inventory_default_footprint(w_class)
		if(!atom_storage && footprint[1] != footprint[2] && grid_inventory_lies_flat(type))
			footprint = list(footprint[2], footprint[1])
	if(atom_storage && !atom_storage.grid_organizer && !atom_storage.grid_expands_to_fit)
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
		var/mutable_appearance/art = mutable_appearance(grid_inventory_sampled_art(storage_inventory_icon))
		art.color = color
		return art
	var/mutable_appearance/live_art = new(appearance)
	live_art.overlays = get_storage_inventory_overlays()
	return live_art

/**
 * Returns dedicated storage art sampled down to at most 96px on its longer side, shared and read-only. The art files
 * are drawn far larger than a panel ever shows them.
 *
 * Arguments:
 * - art_file: A storage_inventory_icon file.
 */
/proc/grid_inventory_sampled_art(art_file)
	var/static/list/sampled_art = list()
	var/icon/art = sampled_art[art_file]
	if(!art)
		art = icon(art_file)
		var/scale = min(1, 96 / max(art.Width(), art.Height()))
		art.Scale(max(1, round(art.Width() * scale)), max(1, round(art.Height() * scale)))
		sampled_art[art_file] = art
	return art

/// World lighting masks are not item artwork and must not enter the HUD planes.
/obj/item/proc/get_storage_inventory_overlays()
	var/list/visible_overlays = list()
	for(var/mutable_appearance/overlay as anything in overlays)
		if(PLANE_TO_TRUE(overlay.plane) != EMISSIVE_PLANE)
			visible_overlays += overlay
	return visible_overlays

/obj/item/proc/can_use_storage_inventory_art()
	return icon_state == initial(icon_state) && !length(get_storage_inventory_overlays())

/**
 * Returns the text a real icon file is cached by, or null for anything else: a runtime-generated icon resource, whose
 * name is empty, or an /icon. A round keeps making new runtime icons, so a cache of them must stay bounded; see
 * grid_inventory_visible_bounds() and get_icon_dimensions().
 *
 * Arguments:
 * - icon_file: An icon file or /icon.
 */
/proc/grid_inventory_icon_key(icon_file)
	if(istext(icon_file) || (isfile(icon_file) && length("[icon_file]")))
		return "[icon_file]"

/**
 * Trims a cache that holds more than its limit by removing its oldest half. Lists keep insertion order, so the oldest
 * entries are the first ones. A cache within its limit is left alone.
 *
 * Arguments:
 * - cache: The cache, keyed by what it caches. It is trimmed in place.
 * - limit: The most entries it may hold.
 */
/proc/grid_inventory_trim_cache(list/cache, limit)
	if(length(cache) > limit)
		cache.Cut(1, floor(length(cache) / 2) + 1)

/**
 * Returns the state the map draws for an icon state: that state if the icon has it, else the icon's default "" state,
 * else null, when nothing is drawn. icon() returns every state when asked for a missing one, so extract this instead.
 *
 * Arguments:
 * - icon_file: An icon file or /icon.
 * - icon_state: The state asked for.
 */
/proc/grid_inventory_drawn_state(icon_file, icon_state)
	var/list/states = grid_inventory_icon_key(icon_file) ? icon_states_fast(icon_file) : icon_states(icon_file)
	var/state = "[icon_state]"
	if(state in states)
		return state
	return ("" in states) ? "" : null

/**
 * Returns the box around the visible pixels of an icon state, as list(x1, y1, x2, y2) in GetPixel() coordinates:
 * 1,1 is the bottom-left pixel.
 *
 * It reads the first animation frame of the state the map draws (see grid_inventory_drawn_state()) in that direction.
 * Real files are measured once and cached. A runtime-generated icon resource never changes, and the same pixels always
 * make the same resource, so it is cached too, keyed by the resource itself, in a cache that keeps the newest
 * GRID_INVENTORY_RUNTIME_ICON_CACHE_SIZE resources; see grid_inventory_trim_cache(). An /icon can still be drawn on, so
 * it is measured on every call.
 *
 * Arguments:
 * - icon_file: An icon file or /icon.
 * - icon_state: The state to measure.
 * - dir: The direction to measure. A direction the state lacks counts as nothing visible.
 *
 * Returns:
 * - list(x1, y1, x2, y2): Shared with the cache; callers must not modify it.
 * - null: Nothing in that frame is visible.
 */
/proc/grid_inventory_visible_bounds(icon_file, icon_state, dir = SOUTH)
	if(!icon_file)
		return null
	var/static/list/cached_bounds = list()
	var/static/list/runtime_bounds = list()
	var/file_key = grid_inventory_icon_key(icon_file)
	var/key = "[icon_state]|[dir]"
	var/list/cache
	if(file_key)
		key = "[file_key]|[key]"
		cache = cached_bounds
	else if(isfile(icon_file))
		// Each runtime resource keys its own list of states. An /icon is not a file, so it is never cached.
		cache = runtime_bounds[icon_file]
		if(!cache)
			cache = list()
			runtime_bounds[icon_file] = cache
			grid_inventory_trim_cache(runtime_bounds, GRID_INVENTORY_RUNTIME_ICON_CACHE_SIZE)
	if(cache)
		var/cached = cache[key]
		if(!isnull(cached))
			return cached || null
	var/state = grid_inventory_drawn_state(icon_file, icon_state)
	var/list/bounds = isnull(state) ? null : grid_inventory_frame_bounds(icon(icon_file, state, dir, 1))
	if(cache)
		cache[key] = bounds || FALSE
	return bounds

/**
 * Returns the scale a grid panel draws art at in a footprint, 2px inside each edge. Art measured by its visible pixels
 * scales by the largest whole number at which they fit, so it stays crisp. Art that fits the whole footprint at 1x but
 * not inside that margin is drawn at 1x over it, and only art too big for the footprint at 1x shrinks, to fit inside the
 * margin. Art with no visible bounds, such as dedicated art, fits its whole canvas inside the margin instead.
 *
 * Arguments:
 * - bounds: The art's visible bounds, from grid_inventory_visible_bounds(), or null to fit its whole canvas.
 * - art_width, art_height: The art's canvas size in pixels.
 * - width, height: The footprint in cells, as placed.
 * - rotated: Clockwise quarter turns.
 * - cell_size: The size of a grid cell, in pixels.
 */
/proc/grid_inventory_art_scale(list/bounds, art_width, art_height, width, height, rotated, cell_size = 24)
	var/box_width = bounds ? bounds[3] - bounds[1] + 1 : art_width
	var/box_height = bounds ? bounds[4] - bounds[2] + 1 : art_height
	// The box as it lies in the footprint.
	var/placed_width = rotated % 2 ? box_height : box_width
	var/placed_height = rotated % 2 ? box_width : box_height
	var/scale = min((width * cell_size - 4) / placed_width, (height * cell_size - 4) / placed_height)
	if(!bounds)
		return scale
	if(scale >= 1)
		return floor(scale)
	if(placed_width <= width * cell_size && placed_height <= height * cell_size)
		return 1
	return scale

/// Drag ghosts of stored items' real files, keyed as grid_inventory_item_ghost_icon() describes: each a resource file, or
/// FALSE when nothing is drawn. It keeps only the newest GRID_INVENTORY_GHOST_CACHE_SIZE.
GLOBAL_LIST_EMPTY(grid_inventory_item_ghosts)

/**
 * Returns the drag pointer one cell of a stored item carries, as a resource file: the item's sprite at about 60% alpha,
 * sized and turned as a grid panel draws it in its footprint, and laid out so the pointer's hotspot falls on the centre
 * of that cell. The client then draws the item where it sits as the drag begins, matching the landing preview, which
 * keeps the grabbed cell under the pointer too. Null when nothing would be drawn.
 *
 * It draws the item's dedicated storage art as panels sample it, or else the first frame of its base sprite facing
 * south, without overlays or colour, straightened once a panel has straightened it; see get_storage_art_turn(). It is
 * sized by grid_inventory_art_scale(), then by the client's map zoom, so it shows the item at the size the map draws it,
 * turned clockwise by quarter turns, and laid out by grid_inventory_ghost_canvas(). A ghost whose canvas would pass
 * GRID_INVENTORY_GHOST_MAX_SIZE on either side is drawn at the zoom that fits instead, still held by that cell's centre.
 *
 * Ghosts of real files are cached in GLOB.grid_inventory_item_ghosts per file, state, straightening, footprint,
 * rotation, cell and zoom, the zoom rounded to 0.01, so a sprite's ghost is made again once its straightened art is
 * ready. A round keeps making new runtime icons,
 * so a runtime icon's ghost is made on every call, from its cached visible bounds, and the caller keeps it; see
 * /atom/movable/screen/grid_inventory_art/proc/get_drag_ghost(). Resource files are shared by content, so remaking an
 * unchanged ghost adds nothing to the resource cache.
 *
 * Arguments:
 * - item: The stored item.
 * - width, height: Its footprint as placed, in cells.
 * - rotated: The placement's clockwise quarter turns.
 * - grab_x, grab_y: The cell the ghost is held by, counted from 0,0 at the placement's origin.
 * - zoom: The client's map zoom; see /datum/grid_inventory_session/var/map_zoom.
 */
/proc/grid_inventory_item_ghost_icon(obj/item/item, width, height, rotated, grab_x = 0, grab_y = 0, zoom = 1)
	var/dedicated = item.storage_inventory_icon && item.can_use_storage_inventory_art()
	var/icon_file = dedicated ? item.storage_inventory_icon : item.icon
	var/icon_state = dedicated ? "" : "[item.icon_state]"
	if(!icon_file)
		return null
	var/datum/grid_inventory_straightening/straightening = item.get_storage_art_turn() ? grid_inventory_straightening(icon_file, icon_state) : null
	var/upright_art = straightening?.art
	zoom = round(zoom, 0.01)
	var/file_key = grid_inventory_icon_key(icon_file)
	var/key = file_key && "[file_key]|[icon_state]|[upright_art ? "upright" : ""]|[width]x[height]|[rotated]|[grab_x],[grab_y]|[zoom]"
	if(key)
		var/cached = GLOB.grid_inventory_item_ghosts[key]
		if(!isnull(cached))
			return cached || null
	var/icon/sprite
	var/list/bounds
	if(dedicated)
		sprite = icon(grid_inventory_sampled_art(icon_file))
	else if(upright_art)
		bounds = straightening.bounds
		sprite = icon(upright_art)
		sprite.Crop(bounds[1], bounds[2], bounds[3], bounds[4])
	else
		bounds = grid_inventory_visible_bounds(icon_file, icon_state)
		if(bounds)
			sprite = icon(icon_file, grid_inventory_drawn_state(icon_file, icon_state), SOUTH, 1)
			sprite.Crop(bounds[1], bounds[2], bounds[3], bounds[4])
	var/icon/ghost
	if(sprite)
		var/scale = grid_inventory_art_scale(bounds, sprite.Width(), sprite.Height(), width, height, rotated)
		// Shrinking to fit aims 2 pixels short, so rounding cannot push the canvas back over.
		var/ghost_zoom = zoom
		var/icon/drawn
		for(var/attempt in 1 to 2)
			drawn = grid_inventory_ghost_sprite(sprite, scale * ghost_zoom, rotated)
			var/list/frame = grid_inventory_ghost_frame(drawn.Width(), drawn.Height(), width, height, grab_x, grab_y, ghost_zoom)
			var/largest = max(frame[3], frame[4])
			if(largest <= GRID_INVENTORY_GHOST_MAX_SIZE)
				break
			ghost_zoom *= (GRID_INVENTORY_GHOST_MAX_SIZE - 2) / largest
		drawn.ChangeOpacity(0.6)
		ghost = grid_inventory_ghost_canvas(drawn, width, height, grab_x, grab_y, ghost_zoom)
	// Cells take the ghost on every refresh. A resource file is the cheapest pointer to assign, and it reads back.
	var/pointer = ghost && fcopy_rsc(ghost)
	if(key)
		GLOB.grid_inventory_item_ghosts[key] = pointer || FALSE
		grid_inventory_trim_cache(GLOB.grid_inventory_item_ghosts, GRID_INVENTORY_GHOST_CACHE_SIZE)
	return pointer

/**
 * Returns a copy of a drag ghost's sprite, scaled and turned as the ghost draws it. BYOND's /icon.Scale() replicates
 * pixels when it enlarges, so whole-number upscales stay crisp, and at a zoom that is not a whole number some pixels are
 * a screen pixel wider than others, as the client's own map draws them.
 *
 * Arguments:
 * - sprite: The sprite cut to its visible pixels, or the dedicated art. It is not changed.
 * - scale: The scale to draw it at: the panel's, times the client's map zoom.
 * - rotated: Clockwise quarter turns.
 */
/proc/grid_inventory_ghost_sprite(icon/sprite, scale, rotated)
	var/icon/drawn = icon(sprite)
	if(scale != 1)
		drawn.Scale(max(1, round(drawn.Width() * scale, 1)), max(1, round(drawn.Height() * scale, 1)))
	if(rotated)
		// Only square icons turn: pad to a square from the bottom-left, turn it, then cut the sprite back out.
		var/sprite_width = drawn.Width()
		var/sprite_height = drawn.Height()
		var/side = max(sprite_width, sprite_height)
		drawn.Crop(1, 1, side, side)
		drawn.Turn(90 * rotated)
		switch(rotated)
			if(1)
				drawn.Crop(1, side + 1 - sprite_width, sprite_height, side)
			if(2)
				drawn.Crop(side + 1 - sprite_width, side + 1 - sprite_height, side, side)
			if(3)
				drawn.Crop(side + 1 - sprite_height, 1, side, sprite_width)
	return drawn

/**
 * Returns where a drag ghost's canvas holds its sprite, as list(anchor_x, anchor_y, canvas_width, canvas_height).
 *
 * The anchor is the sprite pixel, counted from 1, on the centre of the cell the ghost is held by, with the sprite
 * centred in its footprint as a grid panel draws it, and the footprint scaled by the zoom. It lies outside a sprite
 * smaller than the footprint when that cell is off to one side. render() rounds half pixels up, so an odd size's extra
 * pixel is right and top. The canvas is the smallest one symmetric about the anchor, where a centred hotspot puts the
 * pointer; see grid_inventory_pointer_hotspot().
 *
 * Arguments:
 * - sprite_width, sprite_height: The sprite's size as drawn, in pixels.
 * - width, height: The footprint as placed, in cells.
 * - grab_x, grab_y: The cell the ghost is held by, counted from 0,0 at the footprint's origin.
 * - zoom: The scale of the footprint, the same zoom the sprite was drawn at.
 */
/proc/grid_inventory_ghost_frame(sprite_width, sprite_height, width, height, grab_x, grab_y, zoom)
	var/anchor_x = round((grab_x * 24 + 12 - width * 12) * zoom, 1) + round(sprite_width / 2)
	var/anchor_y = round((grab_y * 24 + 12 - height * 12) * zoom, 1) + round(sprite_height / 2)
	return list(anchor_x, anchor_y, 2 * max(anchor_x, sprite_width - anchor_x), 2 * max(anchor_y, sprite_height - anchor_y))

/**
 * Returns a drag ghost's canvas: a sprite placed as a grid panel centres it in a footprint, at a zoom, with the pointer's
 * hotspot (see grid_inventory_pointer_hotspot()) on the centre of the cell the ghost is held by; see
 * grid_inventory_ghost_frame().
 *
 * Arguments:
 * - sprite: The sprite as the ghost draws it: cut to its visible pixels, sized and turned.
 * - width, height: The footprint as placed, in cells.
 * - grab_x, grab_y: The cell the ghost is held by, counted from 0,0 at the footprint's origin.
 * - zoom: The zoom the sprite was drawn at.
 */
/proc/grid_inventory_ghost_canvas(icon/sprite, width, height, grab_x, grab_y, zoom = 1)
	var/list/frame = grid_inventory_ghost_frame(sprite.Width(), sprite.Height(), width, height, grab_x, grab_y, zoom)
	var/list/hotspot = grid_inventory_pointer_hotspot(frame[3], frame[4])
	var/icon/canvas = icon('icons/blanks/32x32.dmi', "nothing")
	canvas.Crop(1, 1, frame[3], frame[4])
	canvas.Blend(sprite, ICON_OVERLAY, hotspot[1] - frame[1] + 1, hotspot[2] - frame[2] + 1)
	return canvas

/**
 * Returns the box around the visible pixels of a single-frame icon, as grid_inventory_visible_bounds() does.
 *
 * It scans inward from each edge and stops at the first visible row or column.
 *
 * Arguments:
 * - frame: The icon, holding one frame of one state.
 *
 * Returns:
 * - list(x1, y1, x2, y2)
 * - null: Nothing is visible, or the frame is empty.
 */
/proc/grid_inventory_frame_bounds(icon/frame)
	// A direction the state lacks extracts no frame at all.
	if(!length(icon_states(frame)))
		return null
	var/width = frame.Width()
	var/top = frame.Height()
	while(top >= 1 && !grid_inventory_pixels_visible(frame, 1, top, width, top))
		top--
	if(!top)
		return null
	var/bottom = 1
	while(!grid_inventory_pixels_visible(frame, 1, bottom, width, bottom))
		bottom++
	var/left = 1
	while(!grid_inventory_pixels_visible(frame, left, bottom, left, top))
		left++
	var/right = width
	while(!grid_inventory_pixels_visible(frame, right, bottom, right, top))
		right--
	return list(left, bottom, right, top)

/**
 * Returns whether any pixel in a rectangle of an icon has alpha, stopping at the first one found.
 *
 * Arguments:
 * - frame: The icon, holding a single frame.
 * - x1, y1, x2, y2: The rectangle's corners, inclusive, in GetPixel() coordinates.
 */
/proc/grid_inventory_pixels_visible(icon/frame, x1, y1, x2, y2)
	for(var/y in y1 to y2)
		for(var/x in x1 to x2)
			if(frame.GetPixel(x, y))
				return TRUE
	return FALSE

/// Debug spawn holding the four dedicated artwork samples.
/obj/item/storage/backpack/grid_samples
	name = "grid inventory sample backpack"
	desc = "A backpack holding the grid inventory's four artwork samples."

/obj/item/storage/backpack/grid_samples/PopulateContents()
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
