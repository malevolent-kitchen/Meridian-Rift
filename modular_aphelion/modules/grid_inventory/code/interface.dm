/// Cached appearance, separate from the full-cell interaction targets beneath it.
/atom/movable/screen/grid_inventory_art
	plane = ABOVE_HUD_PLANE
	layer = 2
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	hud_group_key = HUD_GROUP_STORAGE
	var/obj/item/item
	var/datum/storage_interface/grid/interface
	var/dirty = TRUE
	var/last_width
	var/last_height
	var/last_rotated
	var/last_cell_size = 24
	/// This item's drag ghosts for the last render, keyed "dx,dy" by the cell each is held by: a file, or FALSE for none.
	/// See get_drag_ghost().
	var/list/drag_ghosts
	/// The plate under this display's footprint, drawn in its panel's frame below the cells; see
	/// /atom/movable/screen/grid_inventory_plate.
	var/atom/movable/screen/grid_inventory_plate/plate

/atom/movable/screen/grid_inventory_art/proc/bind(obj/item/source)
	if(item)
		UnregisterSignal(item, list(COMSIG_ATOM_UPDATED_ICON, COMSIG_ATOM_COLOR_UPDATED, COMSIG_QDELETING))
	item = source
	dirty = TRUE
	if(item)
		RegisterSignals(item, list(COMSIG_ATOM_UPDATED_ICON, COMSIG_ATOM_COLOR_UPDATED), PROC_REF(appearance_changed))
		RegisterSignal(item, COMSIG_QDELETING, PROC_REF(item_deleted))

/atom/movable/screen/grid_inventory_art/Destroy()
	bind(null)
	interface = null
	QDEL_NULL(plate)
	return ..()

/atom/movable/screen/grid_inventory_art/proc/item_deleted()
	SIGNAL_HANDLER
	bind(null)
	alpha = 0

/atom/movable/screen/grid_inventory_art/proc/appearance_changed()
	SIGNAL_HANDLER
	dirty = TRUE
	if(interface)
		render(interface.get_placement(item), last_cell_size)
		// Container appearance updates also announce locks and changed insertion rules.
		if(item.atom_storage && interface.viewer.grid_inventory)
			addtimer(CALLBACK(interface.viewer.grid_inventory, TYPE_PROC_REF(/datum/grid_inventory_session, refresh_hover)), 0, TIMER_UNIQUE)
		return
	var/datum/storage/storage = item.loc?.atom_storage
	if(storage?.grid_enabled)
		render(storage.placements[item], last_cell_size)

/**
 * Draws the item's art in a placement's footprint, 2px inside each edge.
 *
 * Dedicated storage art fits its whole canvas to the footprint. Any other sprite scales by the largest whole number at
 * which its visible pixels fit. Art that fits the whole footprint at 1x but not inside the margin draws at 1x, and only
 * art too big for that shrinks to fit. Its visible pixels are centred rather than its canvas. A sprite with nothing
 * visible falls back to the canvas fit. See grid_inventory_art_scale().
 *
 * Art drawn on a diagonal draws straightened upright, once its background job has made it; see
 * /obj/item/proc/get_storage_art_turn(). Until then this draws the sprite as it is and waits for the job, which draws it
 * again; see straightened_art_ready().
 *
 * Arguments:
 * - placement: The footprint and rotation to draw. Null draws one unrotated cell.
 * - cell_size: The size of a grid cell, in pixels.
 */
/atom/movable/screen/grid_inventory_art/proc/render(datum/grid_placement/placement, cell_size = 24)
	var/width = placement ? placement.width : 1
	var/height = placement ? placement.height : 1
	var/rotated = placement?.rotated
	if(!dirty && width == last_width && height == last_height && rotated == last_rotated && cell_size == last_cell_size)
		return
	dirty = FALSE
	last_width = width
	last_height = height
	last_rotated = rotated
	last_cell_size = cell_size
	drag_ghosts = null
	var/mutable_appearance/art = item.get_storage_inventory_appearance()
	var/list/bounds
	var/datum/grid_inventory_straightening/straightening = item.get_storage_art_turn() ? grid_inventory_straightening(art.icon, art.icon_state) : null
	if(straightening?.art)
		art.icon = straightening.art
		art.icon_state = null
		bounds = straightening.bounds
	else
		if(straightening)
			straightening.waiting |= WEAKREF(src)
		// Dedicated art keeps the canvas fit.
		if(!item.storage_inventory_icon || !item.can_use_storage_inventory_art())
			bounds = grid_inventory_visible_bounds(art.icon, art.icon_state)
	// Generated resources have empty text names; they cannot share a string-keyed size cache.
	var/list/dimensions = get_icon_dimensions(art.icon)
	var/list/size = list(max(1, dimensions["width"]), max(1, dimensions["height"]))
	var/matrix/fitted = matrix()
	fitted.Scale(grid_inventory_art_scale(bounds, size[1], size[2], width, height, rotated, cell_size))
	if(rotated)
		fitted.Turn(90 * rotated)
	art.transform = fitted
	art.pixel_x = (width * cell_size - size[1]) / 2
	art.pixel_y = (height * cell_size - size[2]) / 2
	if(bounds)
		// Transforms pivot on the icon's centre. Put the transformed centre of the visible box on the footprint's centre,
		// in whole pixels so whole-number scales stay crisp. Half pixels round up: an odd size's extra pixel is right and
		// top, as grid_inventory_ghost_canvas() expects.
		var/offset_x = (bounds[1] + bounds[3] - 1 - size[1]) / 2
		var/offset_y = (bounds[2] + bounds[4] - 1 - size[2]) / 2
		art.pixel_x = round(art.pixel_x - fitted.a * offset_x - fitted.b * offset_y, 1)
		art.pixel_y = round(art.pixel_y - fitted.d * offset_x - fitted.e * offset_y, 1)
	art.pixel_w = 0
	art.pixel_z = 0
	art.plane = FLOAT_PLANE
	art.layer = FLOAT_LAYER
	// PIXEL_SCALE reaches only this icon; KEEP_TOGETHER scales its overlays, such as a box's illustration, with it.
	art.appearance_flags = APPEARANCE_UI | PIXEL_SCALE | KEEP_TOGETHER
	art.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	icon = null
	cut_overlays()
	add_overlay(art)

/**
 * Draws this display's art again now that its sprite's straightened art is ready, at the footprint it last drew, and
 * gives its panel's cells ghosts of that art; see grid_inventory_straighten_sprite(). A display whose item has gone since
 * draws nothing.
 */
/atom/movable/screen/grid_inventory_art/proc/straightened_art_ready()
	if(!item)
		return
	dirty = TRUE
	render(new /datum/grid_placement(1, 1, last_width, last_height, last_rotated), last_cell_size)
	interface?.assign_drag_ghosts()

/**
 * Returns the drag ghost of this item as last rendered, held by one of its cells, at its panel's map zoom, or null when
 * it has none; see grid_inventory_item_ghost_icon(). Each cell's ghost is kept here, since that proc caches no runtime
 * icon's ghosts. Every render replaces them, and so does a change of zoom; see
 * /datum/storage_interface/grid/proc/refresh_drag_ghosts().
 *
 * Arguments:
 * - grab_x, grab_y: The cell the ghost is held by, counted from 0,0 at the placement's origin.
 */
/atom/movable/screen/grid_inventory_art/proc/get_drag_ghost(grab_x, grab_y)
	if(!item)
		return null
	var/key = "[grab_x],[grab_y]"
	var/ghost = LAZYACCESS(drag_ghosts, key)
	if(isnull(ghost))
		ghost = grid_inventory_item_ghost_icon(item, last_width, last_height, last_rotated, grab_x, grab_y, interface.ghost_zoom()) || FALSE
		LAZYSET(drag_ghosts, key, ghost)
	return ghost || null

/// A plate under one stored item in a grid panel, covering its footprint 1 pixel inside the cells, so every footprint
/// reads as one object; see grid_inventory_plate_icon(). It is drawn in the panel's frame half a layer above the panel's
/// background and below the cells, so their fills tint it. The item's art display keeps it, and it goes with the display.
/atom/movable/screen/grid_inventory_plate
	plane = ABOVE_HUD_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	hud_group_key = HUD_GROUP_STORAGE
