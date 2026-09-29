/datum/grid_inventory_session
	/// The reserved rects last worked out, or null to work them out afresh; see reserved_rects().
	var/list/reserved_cache
	/// The signature reserved_cache was worked out for; see reserved_signature().
	var/reserved_cache_signature

/**
 * Returns the screen areas panels keep off, as a taskbar's area is kept free: the rects of what the viewer's shown HUD
 * buttons draw, each as list(left, bottom, right, top, edge, corner) in panel position coordinates, where a panel at p
 * covers pointer offsets p + 1 to p + its size. A button's rect covers its visible pixels alone, its icon state's, its
 * overlays' and its underlays', not its whole tile, unless it draws nothing, when it covers the tile, since a blank
 * state can turn visible without refreshing the rects; see grid_inventory_button_bounds(). A button with visible bounds
 * (x1, y1, x2, y2) at grid_inventory_screen_offset() offset (x, y) reserves list(x + x1 - 1, y + y1 - 1, x + x2, y + y2,
 * edge, corner). edge is the screen edge its screen_loc anchors it to, and corner is "bottom_right" for a button anchored
 * to both the right and the bottom edge, the bottom-right cluster that Bottom right stands on, or else null; see
 * grid_inventory_screen_edge() and grid_inventory_screen_corner(). The dock, placement and settling keep panels
 * GRID_INVENTORY_RESERVED_GAP clear of them; see plan_dock(), place_panel() and settle_panel().
 *
 * The buttons are the objects of the viewer's HUD groups that show_hud() shows, and the HUD's action buttons: listed,
 * palette and floating; see reserved_sources(). With a client, only those on its screen count, so the HUD version (F12)
 * is honoured. Mouse-transparent objects, except the info displays, which the hunger bar is among, objects without a
 * screen_loc or with a ranged one, and anything whose icon covers more than half the view are left out. While the HUD
 * is standard, the five screen-alert slots are reserved as well, whether or not an alert shows, each a tile anchored to
 * the right edge at get_ui_alert_placement()'s spot, so no panel covers an alert thrown later.
 *
 * The rects are kept until their signature changes, so a call that finds them current costs the signature and a list
 * read; see reserved_signature(). view_changed() and hud_buttons_changed() drop them. A button whose art changes size
 * without either keeps its old rect until the next; the states that swap in place, such as toggles and hands, are the
 * same size. The list is shared: callers must not change it.
 */
/datum/grid_inventory_session/proc/reserved_rects()
	var/signature = reserved_signature()
	if(!isnull(reserved_cache) && signature == reserved_cache_signature)
		return reserved_cache
	reserved_cache_signature = signature
	reserved_cache = list()
	var/datum/hud/hud = viewer_hud
	if(!hud)
		return reserved_cache
	var/view = viewer_client?.view || world.view
	var/list/view_size = view_to_pixels(view)
	var/list/on_screen
	if(viewer_client)
		on_screen = list()
		for(var/atom/movable/screen/shown in viewer_client.screen)
			on_screen[shown] = TRUE
	var/list/displays = list()
	for(var/atom/movable/screen/display in hud.screen_groups[HUD_GROUP_INFO])
		displays[display] = TRUE
	for(var/atom/movable/screen/button in reserved_sources(hud))
		if(on_screen && !on_screen[button])
			continue
		if(!button.screen_loc || findtext(button.screen_loc, " to ") || (button.mouse_opacity == MOUSE_OPACITY_TRANSPARENT && !displays[button]))
			continue
		var/list/size = get_icon_dimensions(button.icon)
		if(size["width"] * size["height"] * 2 > view_size[1] * view_size[2])
			continue
		var/list/bounds = grid_inventory_button_bounds(button) || list(1, 1, size["width"], size["height"])
		var/list/offset = grid_inventory_screen_offset(button.screen_loc, view)
		var/list/rect = list(offset[1] + bounds[1] - 1, offset[2] + bounds[2] - 1, offset[1] + bounds[3], offset[2] + bounds[4])
		reserved_cache += list(list(rect[1], rect[2], rect[3], rect[4], grid_inventory_screen_edge(button.screen_loc, rect, view_size), grid_inventory_screen_corner(button.screen_loc)))
	if(hud.hud_version == HUD_STYLE_STANDARD)
		// tg's HUD lays its alerts out in five slots; see /datum/hud/proc/get_ui_alert_placement().
		for(var/index in 1 to 5)
			var/list/offset = grid_inventory_screen_offset(hud.get_ui_alert_placement(index), view)
			reserved_cache += list(list(offset[1], offset[2], offset[1] + ICON_SIZE_X, offset[2] + ICON_SIZE_Y, "right", null))
	return reserved_cache

/**
 * Returns where a screen_loc puts an object's bottom-left pixel, list(x, y), in the offsets screen_loc_to_offset()
 * gives, with CENTER where BYOND draws it. That helper counts tiles from 32, WEST being 32 and EAST the view's width,
 * yet puts CENTER at half the view's width, tile 7.5 of 15, while BYOND centres the object on the view, whose middle in
 * that count is half the view's width plus 32: the centre tile's start, 256 of 480. So a CENTER part gets half an icon
 * added, in a view of any size. The helper itself stays as it is, since offset_to_screen_loc() and other callers
 * round-trip with it.
 *
 * Arguments:
 * - screen_loc: The object's screen_loc, "x,y".
 * - view: The view, world.view or a client's, for the edges.
 */
/proc/grid_inventory_screen_offset(screen_loc, view)
	var/list/offset = screen_loc_to_offset(screen_loc, view)
	var/comma = findtext(screen_loc, ",")
	if(findtext(copytext(screen_loc, 1, comma), "CENTER"))
		offset[1] += ICON_SIZE_X / 2
	if(findtext(copytext(screen_loc, comma + 1), "CENTER"))
		offset[2] += ICON_SIZE_Y / 2
	return offset

/**
 * Returns the box around what a HUD button draws on its own canvas, as list(x1, y1, x2, y2) in GetPixel() coordinates,
 * where 1,1 is the canvas's bottom-left pixel, or null when it draws nothing. It is the union of the visible bounds of
 * the button's icon state and of each of its overlays and underlays, each moved by its pixel offsets; see
 * grid_inventory_visible_bounds() and grid_inventory_union_bounds(). Transforms and filters are ignored. The list may be
 * the cache's: callers must not change it.
 *
 * Arguments:
 * - button: The HUD button.
 */
/proc/grid_inventory_button_bounds(atom/movable/screen/button)
	var/list/box = grid_inventory_visible_bounds(button.icon, button.icon_state, button.dir)
	for(var/mutable_appearance/layer as anything in button.overlays)
		box = grid_inventory_union_bounds(box, layer)
	for(var/mutable_appearance/layer as anything in button.underlays)
		box = grid_inventory_union_bounds(box, layer)
	return box

/**
 * Returns the union of some visible bounds and an overlay's or underlay's, moved by its pixel offsets, as a new list,
 * or the bounds themselves when the layer draws nothing, as one with no icon does; see grid_inventory_button_bounds().
 *
 * Arguments:
 * - box: The bounds so far, list(x1, y1, x2, y2), or null.
 * - layer: The overlay or underlay.
 */
/proc/grid_inventory_union_bounds(list/box, mutable_appearance/layer)
	var/list/bounds = grid_inventory_visible_bounds(layer.icon, layer.icon_state, layer.dir)
	if(!bounds)
		return box
	var/left = bounds[1] + layer.pixel_x
	var/bottom = bounds[2] + layer.pixel_y
	var/right = bounds[3] + layer.pixel_x
	var/top = bounds[4] + layer.pixel_y
	// The cached bounds are shared, so the union is a new list.
	return box ? list(min(box[1], left), min(box[2], bottom), max(box[3], right), max(box[4], top)) : list(left, bottom, right, top)

/**
 * Returns the corner a screen_loc anchors a HUD object to: "bottom_right" when its x part names EAST and its y part
 * names SOUTH, as the bottom-right cluster's do, the intents, movement and resist buttons among them, else null. Bottom
 * right stands on those rects; see /datum/grid_inventory_session/proc/side_floors().
 *
 * Arguments:
 * - screen_loc: The object's screen_loc, "x,y".
 */
/proc/grid_inventory_screen_corner(screen_loc)
	var/comma = findtext(screen_loc, ",")
	if(findtext(copytext(screen_loc, 1, comma), "EAST") && findtext(copytext(screen_loc, comma + 1), "SOUTH"))
		return "bottom_right"
	return null

/**
 * Returns what reserved_rects() depends on, as text: the HUD's version and toggles, the view, how many objects each
 * screen group it reads holds, and the screen_loc of every action button, so moving a button refreshes the rects. Null
 * without a HUD.
 */
/datum/grid_inventory_session/proc/reserved_signature()
	var/datum/hud/hud = viewer_hud
	if(!hud)
		return null
	var/list/groups = hud.screen_groups
	. = "[hud.hud_version]|[hud.inventory_shown]|[hud.hotkey_ui_hidden]|[viewer_client?.view || world.view]|[length(groups[HUD_GROUP_STATIC])]|[length(groups[HUD_GROUP_TOGGLEABLE_INVENTORY])]|[length(groups[HUD_GROUP_HOTKEYS])]|[length(groups[HUD_GROUP_INFO])]"
	for(var/atom/movable/screen/button in hud.listed_actions?.actions)
		. += "|[button.screen_loc]"
	for(var/atom/movable/screen/button in hud.palette_actions?.actions)
		. += "|[button.screen_loc]"
	for(var/atom/movable/screen/button in hud.floating_actions)
		. += "|[button.screen_loc]"

/**
 * Returns the HUD objects that can reserve screen area, as show_hud() shows them: the static group, the toggleable
 * inventory while it is shown, the hotkeys unless they are hidden, the info displays, and the action buttons, listed,
 * palette and floating. Screen overlays and storage, grid inventory panels among it, never count. reserved_rects()
 * leaves out the mouse-transparent ones, except the info displays.
 *
 * With a client, its screen decides what the HUD version shows; see reserved_rects(). Without one, show_hud()'s rules
 * for the version are mirrored: the reduced HUD keeps only the info displays and the hands, and a hidden HUD nothing.
 *
 * Arguments:
 * - hud: The viewer's HUD.
 */
/datum/grid_inventory_session/proc/reserved_sources(datum/hud/hud)
	. = list()
	var/list/groups = hud.screen_groups
	switch(viewer_client ? HUD_STYLE_STANDARD : hud.hud_version)
		if(HUD_STYLE_STANDARD)
			. += groups[HUD_GROUP_STATIC]
			if(hud.inventory_shown)
				. += groups[HUD_GROUP_TOGGLEABLE_INVENTORY]
			if(!hud.hotkey_ui_hidden)
				. += groups[HUD_GROUP_HOTKEYS]
			. += groups[HUD_GROUP_INFO]
			. += hud.listed_actions?.actions
			. += hud.palette_actions?.actions
			. += hud.floating_actions
		if(HUD_STYLE_REDUCED)
			. += groups[HUD_GROUP_INFO]
			for(var/index in 1 to length(viewer.held_items))
				. += hud.screen_objects[HUD_KEY_HAND_SLOT(index)]

/**
 * Returns the area of the reserved rects that a box would cover, each rect first grown by GRID_INVENTORY_RESERVED_GAP on
 * every side; see reserved_rects(). Where two grown rects overlap, the box's share of both counts.
 *
 * Arguments:
 * - x, y: The box's bottom-left corner, as a panel position.
 * - width, height: The box's size in pixels.
 * - rects: reserved_rects(), when the caller already has them, as place_panel() does for every candidate.
 * - cap: An area past which the caller has no use for the exact figure. Once the sum passes it, the sum so far returns.
 */
/datum/grid_inventory_session/proc/reserved_overlap(x, y, width, height, list/rects, cap)
	rects ||= reserved_rects()
	. = 0
	var/right = x + width
	var/top = y + height
	for(var/list/rect as anything in rects)
		var/covered_width = min(right, rect[3] + GRID_INVENTORY_RESERVED_GAP) - max(x, rect[1] - GRID_INVENTORY_RESERVED_GAP)
		if(covered_width <= 0)
			continue
		var/covered_height = min(top, rect[4] + GRID_INVENTORY_RESERVED_GAP) - max(y, rect[2] - GRID_INVENTORY_RESERVED_GAP)
		if(covered_height > 0)
			. += covered_width * covered_height
			if(!isnull(cap) && . > cap)
				return

/**
 * Returns the screen edge a screen_loc anchors a HUD object to: "right" when its x part names EAST, otherwise "bottom"
 * or "top" when its y part names SOUTH or NORTH, otherwise "left" when its x part names WEST. One naming no edge takes the
 * view edge nearest the object's rect, except one naming CENTER, which gets null. tg's HUD anchors by this convention:
 * its right-hand column to EAST, its hotbar and slots to SOUTH, and its action buttons to NORTH and WEST.
 *
 * Arguments:
 * - screen_loc: The object's screen_loc, "x,y".
 * - rect: Its rect, list(left, bottom, right, top), in panel position coordinates.
 * - view_size: The view's size in pixels, from view_to_pixels().
 */
/proc/grid_inventory_screen_edge(screen_loc, list/rect, list/view_size)
	var/comma = findtext(screen_loc, ",")
	var/x_part = copytext(screen_loc, 1, comma)
	var/y_part = copytext(screen_loc, comma + 1)
	if(findtext(x_part, "EAST"))
		return "right"
	if(findtext(y_part, "SOUTH"))
		return "bottom"
	if(findtext(y_part, "NORTH"))
		return "top"
	if(findtext(x_part, "WEST"))
		return "left"
	if(findtext(screen_loc, "CENTER"))
		return null
	// The view spans panel positions 32 to its size plus 32 on each axis.
	var/to_left = rect[1] - 32
	var/to_bottom = rect[2] - 32
	var/to_right = view_size[1] + 32 - rect[3]
	var/to_top = view_size[2] + 32 - rect[4]
	var/nearest = min(to_left, to_bottom, to_right, to_top)
	if(nearest == to_right)
		return "right"
	if(nearest == to_bottom)
		return "bottom"
	if(nearest == to_top)
		return "top"
	return "left"

/**
 * Lays the dock out again, unanimated, when the HUD buttons the viewer is shown change, so no docked panel sits on them
 * even for a moment. Every HUD refresh calls it, F12's among them, and so do the pop-up inventory toggle and the hotkey
 * buttons verb, which show and hide their buttons without one. The reserved rects are worked out afresh, since a refresh
 * can change what the screen shows without changing their signature. Floating panels stay where they are, unless the
 * moved dock covers one; see layout_dock(). An open right-click menu closes, as it could now sit on a moved panel.
 */
/datum/grid_inventory_session/proc/hud_buttons_changed()
	SIGNAL_HANDLER
	close_menu()
	reserved_cache = null
	layout_dock(animated = FALSE)

/// Showing or hiding the pop-up inventory sends no HUD refresh, so the clicker's dock is laid out here.
/atom/movable/screen/human/toggle/Click()
	. = ..()
	usr.grid_inventory?.hud_buttons_changed()

/// Showing or hiding the hotkey buttons sends no HUD refresh, so the dock is laid out here.
/mob/living/carbon/human/__gvb_toggle_hotkey_verbs(list/structured_args)
	. = ..()
	grid_inventory?.hud_buttons_changed()
