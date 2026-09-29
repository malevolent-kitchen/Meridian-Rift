/datum/grid_inventory_session
	/// Panels docked along the bottom edge, in dock order; see layout_dock(). Tests and reset_dock() replace the list, so
	/// dock code reaches each side's list through dock_list().
	var/list/dock_order = list()
	/// Panels docked along the left edge, in dock order; see dock_list().
	var/list/left_dock = list()
	/// Panels docked at the top right, hanging from the top-right corner, in dock order; see dock_list().
	var/list/top_right_dock = list()
	/// Panels docked at the bottom right, standing on the bottom-right button cluster, in dock order; see dock_list().
	var/list/bottom_right_dock = list()
	/// Open root panels, docked or not, in the order they were opened; see reset_dock().
	var/list/open_roots = list()
	/// The dock side panels take when their containers have no recorded side: "bottom", "left", "top_right",
	/// "bottom_right", or "none" while the viewer's "Inventory dock" preference is Off; see default_dock_side().
	var/default_side = "bottom"
	/// The bottom dock's landing markers shown during a title drag, one per insertion point in dock_order, in order. Null
	/// when none show.
	var/list/dock_markers
	/// The side docks' landing markers shown during a title drag, the left dock's in dock order, then Top right's, then
	/// Bottom right's; see show_side_markers(). Null when none show.
	var/list/side_markers
	/// Every landing marker showing, the bottom dock's first, for light_dock_marker(). Null when none show.
	var/list/shown_markers
	/// Hidden bottom dock markers, kept for the next title drag; see hide_dock_markers(). Deleted with the session.
	var/list/marker_pool = list()
	/// Hidden side dock markers, kept for the next title drag; see hide_dock_markers(). Deleted with the session.
	var/list/side_marker_pool = list()
	/// The landing marker lit under the pointer during a title drag, or null.
	var/atom/movable/screen/grid_inventory_dock_marker/lit_marker
	/// The screen object that draws the bottom dock's landing markers, made at the first title drag.
	var/atom/movable/screen/grid_inventory_holder/dock_holder
	/// The screen object that draws the side docks' landing markers, made at the first title drag.
	var/atom/movable/screen/grid_inventory_holder/side_holder
	/// The panel being title dragged, as landing_marker() reads it: list(anchor x, anchor y, width, height). Set with the
	/// markers; see show_dock_markers().
	var/list/dock_drag_box
	/// How far a title drag's landing rect engages each dock, by side, each as list(left, bottom, right, top); see
	/// landing_marker(). Set with the markers.
	var/list/dock_reach

/datum/storage_interface/grid
	/// The panel's width when the dock last laid it out; see /datum/grid_inventory_session/proc/check_dock_size().
	var/docked_width
	/// The panel's height when the dock last laid it out; see /datum/grid_inventory_session/proc/check_dock_size().
	var/docked_height
	/// Whether the panel is pinned where its player put it; see /datum/grid_inventory_session/proc/pin_panel().
	var/pinned = FALSE

/**
 * Returns where the dock starts, as list(x, y): the usual storage spot, from /datum/storage's default screen anchor.
 */
/datum/grid_inventory_session/proc/dock_origin()
	return list(/datum/storage::screen_start_x * 32 + /datum/storage::screen_pixel_x, /datum/storage::screen_start_y * 32 + /datum/storage::screen_pixel_y)

/**
 * Returns the bottom dock's slots without moving anything: one for each of its panels in dock order, then one more for
 * a panel added after them, each its panel's position, list(x, y). The side docks' slots are the corners their panels
 * hang from or stand on; see plan_left_dock() and plan_right_dock().
 *
 * Bottom panels flow right from dock_origin(), 8 pixels apart and bottom-aligned per row, inside the work area that the
 * reserved rects leave, as a taskbar's area is kept free; see reserved_rects():
 * - The first row sits at the dock's baseline, above the hotbar and other buttons anchored to the bottom edge under the
 *   dock; see dock_baseline(). Later rows stack above it.
 * - Each row ends at the view's right edge, or before the buttons anchored to the right edge beside it; see
 *   dock_row_end(). A panel that would pass its row's end starts a new row, 8 pixels above the tallest panel of the row
 *   below, though the first panel of a row stays on it however wide it is.
 * - A slot that would come within 8 pixels of a pinned panel moves past it along the row, so the dock flows around
 *   pinned panels, which nothing else moves; see pinned_rects().
 * The extra slot lies past the last panel's 8-pixel gap, or starts a new row when that gap would pass its row's end. An
 * empty dock's only slot is its baseline at the origin. With nothing reserved or pinned, the slots are the view's alone.
 * Slots are not yet kept inside the view or below buttons anchored to the top edge; see layout_dock().
 *
 * Arguments:
 * - view_size: The view's size in pixels, from view_to_pixels(), if the caller has it.
 */
/datum/grid_inventory_session/proc/plan_dock(list/view_size)
	view_size ||= view_to_pixels(viewer_client?.view || world.view)
	var/list/origin = dock_origin()
	var/view_right = view_size[1] + 32
	var/list/rects = reserved_rects()
	var/list/pins = pinned_rects()
	var/list/slots = list()
	var/slot_x = origin[1]
	var/row_y = dock_baseline(rects, origin, view_right)
	var/row_height = 0
	for(var/datum/storage_interface/grid/panel as anything in dock_order)
		var/width = panel.panel_width()
		var/height = panel.panel_height()
		for(var/step in 0 to length(pins))
			if(slot_x > origin[1] && slot_x + width > dock_row_end(rects, row_y, row_y + max(row_height, height), view_right))
				slot_x = origin[1]
				row_y += row_height + 8
				row_height = 0
			var/list/pin = grid_inventory_pin_near(pins, slot_x, row_y, width, height)
			if(!pin)
				break
			slot_x = pin[3] + GRID_INVENTORY_DOCK_GAP
		slots += list(list(slot_x, row_y))
		slot_x += width + 8
		row_height = max(row_height, height)
	// The extra slot takes the dragged panel's size, if any, for the pinned panels it flows around.
	var/extra_width = drag_panel?.panel_width() || 0
	var/extra_height = drag_panel?.panel_height() || 0
	for(var/step in 0 to length(pins))
		if(slot_x > dock_row_end(rects, row_y, row_y + row_height, view_right))
			slot_x = origin[1]
			row_y += row_height + 8
			row_height = 0
		var/list/pin = grid_inventory_pin_near(pins, slot_x, row_y, extra_width, extra_height)
		if(!pin)
			break
		slot_x = pin[3] + GRID_INVENTORY_DOCK_GAP
	slots += list(list(slot_x, row_y))
	return slots

/**
 * Returns the rects of the open pinned panels, each list(left, bottom, right, top) as panel positions. The docks flow
 * around them, since nothing but their own title drags moves them; see plan_dock(), plan_left_dock() and
 * plan_right_dock().
 */
/datum/grid_inventory_session/proc/pinned_rects()
	. = list()
	for(var/storage, panel_entry in panels)
		var/datum/storage_interface/grid/panel = panel_entry
		if(panel.pinned && !isnull(panel.position_x))
			. += list(list(panel.position_x, panel.position_y, panel.position_x + panel.panel_width(), panel.position_y + panel.panel_height()))

/**
 * Returns the first pinned rect that a rect comes within GRID_INVENTORY_DOCK_GAP of, or null when it comes near none.
 *
 * Arguments:
 * - pins: The pinned panels' rects; see /datum/grid_inventory_session/proc/pinned_rects().
 * - x, y: The rect's bottom-left corner, as a panel position.
 * - width, height: The rect's size in pixels.
 */
/proc/grid_inventory_pin_near(list/pins, x, y, width, height)
	for(var/list/pin as anything in pins)
		if(x < pin[3] + GRID_INVENTORY_DOCK_GAP && x + width > pin[1] - GRID_INVENTORY_DOCK_GAP && y < pin[4] + GRID_INVENTORY_DOCK_GAP && y + height > pin[2] - GRID_INVENTORY_DOCK_GAP)
			return pin
	return null

/**
 * Returns the y the dock's first row sits at: dock_origin()'s, or GRID_INVENTORY_RESERVED_GAP above every reserved rect
 * anchored to the bottom edge that lies under the dock's strip, from the origin to the view's right edge, if that is
 * higher. So the dock sits just clear of a hotbar under it. A rect beside the strip does not lift it, even within
 * GRID_INVENTORY_RESERVED_GAP of it: the pop-up inventory's column ends just left of the origin, and the dock's first
 * panel sits beside it.
 *
 * Arguments:
 * - rects: The reserved rects; see reserved_rects().
 * - origin: dock_origin().
 * - view_right: The view's right edge, as a panel position.
 */
/datum/grid_inventory_session/proc/dock_baseline(list/rects, list/origin, view_right)
	. = origin[2]
	for(var/list/rect as anything in rects)
		if(rect[5] == "bottom" && rect[3] > origin[1] && rect[1] < view_right)
			. = max(., rect[4] + GRID_INVENTORY_RESERVED_GAP)

/**
 * Returns where a dock row's work area ends on the right: the view's right edge, or GRID_INVENTORY_RESERVED_GAP short of
 * the nearest reserved rect anchored to the right edge whose grown height overlaps the row's, if that comes first.
 *
 * Arguments:
 * - rects: The reserved rects; see reserved_rects().
 * - row_bottom, row_top: The row's bottom and top, as panel positions.
 * - view_right: The view's right edge, as a panel position.
 */
/datum/grid_inventory_session/proc/dock_row_end(list/rects, row_bottom, row_top, view_right)
	. = view_right
	for(var/list/rect as anything in rects)
		if(rect[5] == "right" && rect[2] - GRID_INVENTORY_RESERVED_GAP < row_top && rect[4] + GRID_INVENTORY_RESERVED_GAP > row_bottom)
			. = min(., rect[1] - GRID_INVENTORY_RESERVED_GAP)

/**
 * Returns whether a docked panel cannot use its slot and overflows to place_panel() instead: when its top would pass the
 * view's top, or reach the grown margin of a reserved rect anchored to the top edge above it, such as an action button,
 * or when it is wider than its row's work area; see dock_row_end(). Only the first panel of a row can be too wide, since
 * plan_dock() wraps the rest.
 *
 * Arguments:
 * - rects: The reserved rects; see reserved_rects().
 * - slot: The panel's slot, list(x, y), from plan_dock().
 * - width, height: The panel's size in pixels.
 * - view_size: The view's size in pixels.
 */
/datum/grid_inventory_session/proc/dock_slot_blocked(list/rects, list/slot, width, height, list/view_size)
	var/right = slot[1] + width
	var/top = slot[2] + height
	if(top > view_size[2] + 32 || right > dock_row_end(rects, slot[2], top, view_size[1] + 32))
		return TRUE
	for(var/list/rect as anything in rects)
		if(rect[5] == "top" && top > rect[2] - GRID_INVENTORY_RESERVED_GAP && slot[1] < rect[3] + GRID_INVENTORY_RESERVED_GAP && right > rect[1] - GRID_INVENTORY_RESERVED_GAP)
			return TRUE
	return FALSE

/**
 * Returns the left dock's slots without moving anything: one for each of its panels in dock order, then one more for a
 * panel added after them, each as list(x, top, column): the corner its panel hangs from, x being its column's left
 * edge, and its column's number.
 *
 * Panels flow down in columns, 8 pixels apart, inside the work area the reserved rects and the bottom dock leave:
 * - The first column stands GRID_INVENTORY_DOCK_GAP in from the view's left edge, at x 40.
 * - A column's top is GRID_INVENTORY_RESERVED_GAP below the lowest button over it anchored to the top edge or to the
 *   left edge, or GRID_INVENTORY_DOCK_GAP below the view's top; see side_column_top().
 * - A panel whose bottom would pass its floor starts a new column, 8 pixels right of the widest panel of the column
 *   before. A column's first panel stays however tall it is. The floor keeps GRID_INVENTORY_RESERVED_GAP above the
 *   buttons anchored to the bottom edge under the panel, and GRID_INVENTORY_DOCK_GAP above the bottom dock's panels,
 *   planned before it, within that gap of it, so the docks keep it from each other; see side_floors().
 * - A slot that would come within GRID_INVENTORY_DOCK_GAP of a pinned panel moves down past it, so the dock flows
 *   around pinned panels; see pinned_rects().
 * The extra slot follows the last panel's gap, or starts a new column when that gap is already below its column's
 * floor. An empty dock's only slot is its first column's top. Slots are not yet kept inside the view or off reserved
 * areas; see layout_dock().
 *
 * Arguments:
 * - view_size: The view's size in pixels, from view_to_pixels().
 * - rects: The reserved rects; see reserved_rects().
 * - floors: side_floors() for the left dock.
 */
/datum/grid_inventory_session/proc/plan_left_dock(list/view_size, list/rects, list/floors)
	var/list/pins = pinned_rects()
	var/column_x = 32 + GRID_INVENTORY_DOCK_GAP
	var/column = 1
	var/column_width = 0
	var/column_count = 0
	var/new_column = TRUE
	var/slot_top
	var/list/slots = list()
	for(var/datum/storage_interface/grid/panel as anything in left_dock)
		var/width = panel.panel_width()
		var/height = panel.panel_height()
		for(var/step in 0 to length(pins))
			if(column_count && slot_top - height < side_column_floor(floors, column_x, column_x + width))
				column_x += column_width + 8
				column++
				column_width = 0
				column_count = 0
				new_column = TRUE
			if(new_column)
				slot_top = side_column_top(rects, "left", column_x, column_x + width, view_size)
				new_column = FALSE
			var/list/pin = grid_inventory_pin_near(pins, column_x, slot_top - height, width, height)
			if(!pin)
				break
			slot_top = pin[2] - GRID_INVENTORY_DOCK_GAP
		slots += list(list(column_x, slot_top, column))
		slot_top -= height + 8
		column_width = max(column_width, width)
		column_count++
	if(column_count && slot_top < side_column_floor(floors, column_x, column_x + column_width))
		column_x += column_width + 8
		column++
		new_column = TRUE
	// The extra slot takes the dragged panel's size, if any, for the buttons over a new column and the pinned panels it
	// flows around.
	var/extra_width = drag_panel?.panel_width() || 0
	var/extra_height = drag_panel?.panel_height() || 0
	if(new_column)
		slot_top = side_column_top(rects, "left", column_x, column_x + extra_width, view_size)
	for(var/step in 1 to length(pins))
		var/list/pin = grid_inventory_pin_near(pins, column_x, slot_top - extra_height, extra_width, extra_height)
		if(!pin)
			break
		slot_top = pin[2] - GRID_INVENTORY_DOCK_GAP
	slots += list(list(column_x, slot_top, column))
	return slots

/**
 * Returns a right dock's slots without moving anything: one for each of its panels in dock order, then one more for a
 * panel added after them, each as list(x, y, column): x is the panel's own line, its right edge; y is the top it hangs
 * from on Top right, or the bottom it stands on on Bottom right; and column is its column's number.
 *
 * Top right hangs from the top-right corner and stacks down, Bottom right stands on the bottom-right button cluster
 * and stacks up, and both hug the free right edge at each panel's own height:
 * - A panel's line is right_line() for its own vertical span, or a later column's edge where that lies further left,
 *   and it stands at its line less its width. So a panel steps left of the status displays beside it, and no further.
 * - Top right's column top is GRID_INVENTORY_DOCK_GAP below the view's top, or GRID_INVENTORY_RESERVED_GAP below the
 *   lowest button over the panel anchored to the top edge; see side_column_top(). Each next panel hangs 8 pixels below
 *   the one before. A panel whose bottom would pass its floor starts a new column: the floor keeps
 *   GRID_INVENTORY_RESERVED_GAP above the buttons under the panel and below its slot anchored to the bottom or right
 *   edge, the cluster among them, and GRID_INVENTORY_DOCK_GAP above the panels of the docks planned before it; see
 *   side_floors().
 * - Bottom right's first panel stands on its base, the lowest height where its whole span is clear of what lies over
 *   its x-span: GRID_INVENTORY_DOCK_GAP above the view's bottom, GRID_INVENTORY_RESERVED_GAP above the cluster, the
 *   right-anchored buttons whose screen_loc names SOUTH, or above the buttons anchored to the bottom edge, or
 *   GRID_INVENTORY_DOCK_GAP above the panels of the bottom and left docks, whichever of those fits it lowest; see
 *   right_column_base(). So a wide panel under a high left-dock panel stands on the cluster below it. Its line and its
 *   base depend on each other, so they are worked out in turn; see right_column_start(). Each next panel stands 8
 *   pixels above the one before. A panel whose top would pass its ceiling starts a new column: GRID_INVENTORY_DOCK_GAP
 *   below the view's top, GRID_INVENTORY_RESERVED_GAP below the buttons over it anchored to the top edge, or
 *   GRID_INVENTORY_DOCK_GAP below the panels of the docks planned before it that end above the panel's bottom; see
 *   side_ceilings() and side_column_ceiling(). A panel wholly below it never caps it.
 * - A new column's edge is 8 pixels left of the leftmost panel of the column before. A column's first panel stays
 *   however tall it is.
 * - A slot that would come within GRID_INVENTORY_DOCK_GAP of a pinned panel moves past it along the flow, so the dock
 *   flows around pinned panels; see pinned_rects().
 * The extra slot takes the dragged panel's size, if any. It follows the last panel's gap, or starts a new column when
 * that gap is already past the column's floor or ceiling under the last panel. An empty dock's only slot is its first
 * column's start. Slots are not yet kept inside the view or off reserved areas; see layout_dock().
 *
 * Arguments:
 * - view_size: The view's size in pixels, from view_to_pixels().
 * - side: "top_right" or "bottom_right".
 * - rects: The reserved rects; see reserved_rects().
 * - floors: side_floors() for this side: what Top right's panels keep above, or what Bottom right's stand on.
 * - ceilings: side_ceilings() for Bottom right, which its panels keep below.
 */
/datum/grid_inventory_session/proc/plan_right_dock(list/view_size, side, list/rects, list/floors, list/ceilings)
	var/standing = side == "bottom_right"
	var/list/pins = pinned_rects()
	// The current column: its number, the edge its lines keep left of, its leftmost panel, and how many it holds.
	var/column = 1
	var/column_edge = view_size[1] + 32
	var/column_leftmost = column_edge
	var/column_count = 0
	// Where the next slot goes along the flow: the top a panel hangs from, or the bottom it stands on.
	var/slot_y
	// The last panel's slot and width, for the extra slot's check of the gap after it.
	var/list/last
	var/last_width = 0
	var/list/slots = list()
	for(var/datum/storage_interface/grid/panel as anything in dock_list(side))
		var/width = panel.panel_width()
		var/height = panel.panel_height()
		var/list/slot
		if(column_count)
			slot = right_slot(rects, side, slot_y, column_edge, height, view_size)
			if(right_slot_past(side, slot, width, height, floors, ceilings, view_size))
				column++
				column_edge = column_leftmost - 8
				column_leftmost = column_edge
				column_count = 0
		if(!column_count)
			slot = right_column_start(rects, side, floors, ceilings, column_edge, width, height, view_size)
		for(var/step in 1 to length(pins))
			var/list/pin = grid_inventory_pin_near(pins, slot[1] - width, standing ? slot[2] : slot[2] - height, width, height)
			if(!pin)
				break
			slot = right_slot(rects, side, standing ? pin[4] + GRID_INVENTORY_DOCK_GAP : pin[2] - GRID_INVENTORY_DOCK_GAP, column_edge, height, view_size)
		last = list(slot[1], slot[2], column)
		slots += list(last)
		column_leftmost = min(column_leftmost, slot[1] - width)
		slot_y = standing ? slot[2] + height + 8 : slot[2] - height - 8
		last_width = width
		column_count++
	var/extra_width = drag_panel?.panel_width() || 0
	var/extra_height = drag_panel?.panel_height() || 0
	var/list/slot
	if(column_count)
		// The ceilings over the last panel's bottom, and the floors below its top, as the panel itself saw them.
		var/gap_past = standing ? slot_y > side_column_ceiling(ceilings, last[1] - last_width, last[1], view_size, last[2]) : slot_y < side_column_floor(floors, last[1] - last_width, last[1], last[2])
		if(gap_past)
			column++
			column_edge = column_leftmost - 8
			column_leftmost = column_edge
			column_count = 0
		else
			slot = right_slot(rects, side, slot_y, column_edge, extra_height, view_size)
	if(!column_count)
		slot = right_column_start(rects, side, floors, ceilings, column_edge, extra_width, extra_height, view_size)
	for(var/step in 1 to length(pins))
		var/list/pin = grid_inventory_pin_near(pins, slot[1] - extra_width, standing ? slot[2] : slot[2] - extra_height, extra_width, extra_height)
		if(!pin)
			break
		slot = right_slot(rects, side, standing ? pin[4] + GRID_INVENTORY_DOCK_GAP : pin[2] - GRID_INVENTORY_DOCK_GAP, column_edge, extra_height, view_size)
	slots += list(list(slot[1], slot[2], column))
	return slots

/**
 * Returns a right dock slot at a point along the flow, list(x, y): for a panel of some height hanging from y on Top
 * right, or standing on y on Bottom right, x is its own line, right_line() for its span, or its column's edge where
 * that lies further left.
 *
 * Arguments:
 * - rects: The reserved rects; see reserved_rects().
 * - side: "top_right" or "bottom_right".
 * - y: The top the panel hangs from, or the bottom it stands on.
 * - column_edge: The right edge the column's lines keep left of.
 * - height: The panel's height in pixels.
 * - view_size: The view's size in pixels.
 */
/datum/grid_inventory_session/proc/right_slot(list/rects, side, y, column_edge, height, list/view_size)
	var/bottom = side == "bottom_right" ? y : y - height
	return list(min(right_line(rects, bottom, bottom + height, view_size), column_edge), y)

/**
 * Returns whether a right dock slot's panel would pass its column's floor, on Top right, or its ceiling, on Bottom
 * right, and so starts a new column; see side_column_floor() and side_column_ceiling(). Only the floors starting below
 * a Top right slot and the ceilings ending above a Bottom right slot count: what lies wholly past the panel never
 * wraps it.
 *
 * Arguments:
 * - side: "top_right" or "bottom_right".
 * - slot: The slot, list(x, y); see right_slot().
 * - width, height: The panel's size in pixels.
 * - floors: side_floors() for the side.
 * - ceilings: side_ceilings(), for Bottom right.
 * - view_size: The view's size in pixels.
 */
/datum/grid_inventory_session/proc/right_slot_past(side, list/slot, width, height, list/floors, list/ceilings, list/view_size)
	if(side == "bottom_right")
		return slot[2] + height > side_column_ceiling(ceilings, slot[1] - width, slot[1], view_size, slot[2])
	return slot[2] - height < side_column_floor(floors, slot[1] - width, slot[1], slot[2])

/**
 * Returns the first slot of a right dock column for a panel of some size, list(x, y): hanging from the column's top on
 * Top right, or standing on its base on Bottom right. The panel's line depends on its vertical span, and the span on the
 * top or base, which depends on what lies over or under the panel's own x-span, so the two are worked out in turn until
 * the line holds, at most three times: from GRID_INVENTORY_DOCK_GAP below the view's top on Top right, lowering the top
 * under the buttons over the panel with side_column_top(); and from the view's edge, or the column's edge, on Bottom
 * right, finding the lowest base that keeps the panel clear of what is over its x-span with right_column_base().
 *
 * Arguments:
 * - rects: The reserved rects; see reserved_rects().
 * - side: "top_right" or "bottom_right".
 * - floors: side_floors() for the side.
 * - ceilings: side_ceilings(), for Bottom right.
 * - column_edge: The right edge the column's lines keep left of: the view's right edge for the first column.
 * - width, height: The panel's size in pixels.
 * - view_size: The view's size in pixels.
 */
/datum/grid_inventory_session/proc/right_column_start(list/rects, side, list/floors, list/ceilings, column_edge, width, height, list/view_size)
	if(side == "bottom_right")
		var/line = min(view_size[1] + 32 - GRID_INVENTORY_DOCK_GAP, column_edge)
		var/base = right_column_base(floors, ceilings, line - width, line, height)
		for(var/pass in 1 to 3)
			var/held = min(right_line(rects, base, base + height, view_size), column_edge)
			if(held == line)
				break
			line = held
			base = right_column_base(floors, ceilings, line - width, line, height)
		return list(line, base)
	var/top = view_size[2] + 32 - GRID_INVENTORY_DOCK_GAP
	var/list/slot = right_slot(rects, side, top, column_edge, height, view_size)
	for(var/pass in 1 to 3)
		var/held = side_column_top(rects, side, slot[1] - width, slot[1], view_size)
		if(held == top)
			break
		top = held
		slot = right_slot(rects, side, top, column_edge, height, view_size)
	return slot

/**
 * Returns the right edge a right-side panel spanning some heights stands at: GRID_INVENTORY_DOCK_GAP in from the view's
 * right edge, or GRID_INVENTORY_RESERVED_GAP left of the leftmost reserved rect anchored to the right edge that overlaps
 * the span, whichever is further left. So a panel hugs the view's edge where the edge is free, and steps left of the
 * status displays, the alert slots and the bottom-right cluster where it would overlap them.
 *
 * Arguments:
 * - rects: The reserved rects; see reserved_rects().
 * - bottom, top: The span, as panel positions.
 * - view_size: The view's size in pixels.
 */
/datum/grid_inventory_session/proc/right_line(list/rects, bottom, top, list/view_size)
	. = view_size[1] + 32 - GRID_INVENTORY_DOCK_GAP
	for(var/list/rect as anything in rects)
		if(rect[5] == "right" && rect[2] < top && rect[4] > bottom)
			. = min(., rect[1] - GRID_INVENTORY_RESERVED_GAP)

/**
 * Returns the top of a side dock column over a span: GRID_INVENTORY_RESERVED_GAP below the lowest reserved rect over it
 * anchored to the top edge, or for the left dock to the left edge, or GRID_INVENTORY_DOCK_GAP below the view's top
 * without one. A rect counts when it overlaps the span itself, not its margin. Rects anchored to the right edge never
 * count: they push a right dock's panels left through their lines, never down; see right_line().
 *
 * Arguments:
 * - rects: The reserved rects; see reserved_rects().
 * - side: "left", "top_right" or "bottom_right".
 * - left, right: The span, as panel positions.
 * - view_size: The view's size in pixels.
 */
/datum/grid_inventory_session/proc/side_column_top(list/rects, side, left, right, list/view_size)
	. = view_size[2] + 32 - GRID_INVENTORY_DOCK_GAP
	for(var/list/rect as anything in rects)
		if((rect[5] == "top" || rect[5] == side) && rect[1] < right && rect[3] > left)
			. = min(., rect[2] - GRID_INVENTORY_RESERVED_GAP)

/**
 * Returns what a side dock's panels stand on or keep above, as list(left, right, floor, start) spans:
 * GRID_INVENTORY_RESERVED_GAP above each reserved rect anchored to the bottom edge, such as the hotbar and the pop-up
 * inventory; for Top right, also above each rect anchored to the right edge under its panels, such as the bottom-right
 * cluster; for Bottom right, also above each corner rect, the cluster it stands on, and no other right-anchored rect,
 * since the status displays beside its panels push them left through their lines, never up; and GRID_INVENTORY_DOCK_GAP
 * above each panel of the docks planned before it. start is where the thing itself begins, less the same gap, so
 * side_column_floor() can tell what lies below a slot from what lies above it. A dock's panel spans
 * GRID_INVENTORY_DOCK_GAP wider than itself, so a column beside it keeps that gap too, while a HUD button counts only
 * under the column itself, as the pop-up inventory's column beside the left dock does not.
 *
 * Arguments:
 * - rects: The reserved rects; see reserved_rects().
 * - side: "left", "top_right" or "bottom_right".
 * - planned: The rects of the panels of the docks planned before this one, each list(left, bottom, right, top); see
 *   planned_rects().
 */
/datum/grid_inventory_session/proc/side_floors(list/rects, side, list/planned)
	. = list()
	for(var/list/rect as anything in rects)
		if(rect[5] == "bottom" || (side == "top_right" && rect[5] == "right") || (side == "bottom_right" && rect[6] == "bottom_right"))
			. += list(list(rect[1], rect[3], rect[4] + GRID_INVENTORY_RESERVED_GAP, rect[2] - GRID_INVENTORY_RESERVED_GAP))
	for(var/list/rect as anything in planned)
		. += list(list(rect[1] - GRID_INVENTORY_DOCK_GAP, rect[3] + GRID_INVENTORY_DOCK_GAP, rect[4] + GRID_INVENTORY_DOCK_GAP, rect[2] - GRID_INVENTORY_DOCK_GAP))

/**
 * Returns what Bottom right's panels keep below, as list(left, right, ceiling, end) spans: GRID_INVENTORY_RESERVED_GAP
 * below each reserved rect anchored to the top edge, and GRID_INVENTORY_DOCK_GAP below each panel of the docks planned
 * before it, each spanning GRID_INVENTORY_DOCK_GAP wider than itself, as the floors do; see side_floors(). end is where
 * the thing itself ends, plus the same gap, so side_column_ceiling() can leave out what lies wholly below a panel, and
 * right_obstacle_blocks() can count the entry as an obstacle from its ceiling to its end.
 *
 * Arguments:
 * - rects: The reserved rects; see reserved_rects().
 * - planned: The rects of the panels of the docks planned before it; see planned_rects().
 */
/datum/grid_inventory_session/proc/side_ceilings(list/rects, list/planned)
	. = list()
	for(var/list/rect as anything in rects)
		if(rect[5] == "top")
			. += list(list(rect[1], rect[3], rect[2] - GRID_INVENTORY_RESERVED_GAP, rect[4] + GRID_INVENTORY_RESERVED_GAP))
	for(var/list/rect as anything in planned)
		. += list(list(rect[1] - GRID_INVENTORY_DOCK_GAP, rect[3] + GRID_INVENTORY_DOCK_GAP, rect[2] - GRID_INVENTORY_DOCK_GAP, rect[4] + GRID_INVENTORY_DOCK_GAP))

/**
 * Adds a dock's panels' rects at their slots, each list(left, bottom, right, top), to the rects the docks planned after
 * it keep clear of; see side_floors() and side_ceilings().
 *
 * Arguments:
 * - planned: The list, which is changed.
 * - side: The dock, "bottom", "left", "top_right" or "bottom_right".
 * - slots: Its slots; see plan_dock(), plan_left_dock() and plan_right_dock().
 */
/datum/grid_inventory_session/proc/planned_rects(list/planned, side, list/slots)
	var/list/side_panels = dock_list(side)
	for(var/index in 1 to length(side_panels))
		var/datum/storage_interface/grid/panel = side_panels[index]
		var/width = panel.panel_width()
		var/height = panel.panel_height()
		var/list/spot = side == "bottom" ? slots[index] : grid_inventory_side_spot(side, slots[index], width, height)
		planned += list(list(spot[1], spot[2], spot[1] + width, spot[2] + height))

/**
 * Plans the side docks in order, left, Bottom right then Top right, each keeping clear of the panels of the docks
 * planned before it, and returns list(slots, floors, ceilings), each by side: the slots (see plan_left_dock() and
 * plan_right_dock()), the floors (see side_floors()) and, for Bottom right, the ceilings (see side_ceilings()) that
 * side_slot_blocked() checks the slots against.
 *
 * Arguments:
 * - view_size: The view's size in pixels.
 * - rects: The reserved rects; see reserved_rects().
 * - bottom_slots: The bottom dock's slots; see plan_dock().
 */
/datum/grid_inventory_session/proc/plan_side_docks(list/view_size, list/rects, list/bottom_slots)
	var/list/planned = list()
	planned_rects(planned, "bottom", bottom_slots)
	var/list/slots_by_side = list()
	var/list/floors_by_side = list()
	var/list/ceilings_by_side = list()
	for(var/side in list("left", "bottom_right", "top_right"))
		var/list/floors = side_floors(rects, side, planned)
		var/list/ceilings = side == "bottom_right" ? side_ceilings(rects, planned) : null
		var/list/slots = side == "left" ? plan_left_dock(view_size, rects, floors) : plan_right_dock(view_size, side, rects, floors, ceilings)
		slots_by_side[side] = slots
		floors_by_side[side] = floors
		ceilings_by_side[side] = ceilings
		planned_rects(planned, side, slots)
	return list(slots_by_side, floors_by_side, ceilings_by_side)

/**
 * Returns the lowest a side dock panel over a span may reach: the highest of the floors under it, or
 * GRID_INVENTORY_DOCK_GAP above the view's bottom. A floor counts when it overlaps the span itself, not its margin, and,
 * given a height to look below, only when what it stands for starts below that, as a Top right panel looks below its
 * slot: the alert slots above a panel lower down never lift it, while a panel it would hang onto does; see
 * plan_right_dock().
 *
 * Arguments:
 * - floors: side_floors().
 * - left, right: The span, as panel positions.
 * - below: The height that what a floor stands for must start below to count, if any.
 */
/datum/grid_inventory_session/proc/side_column_floor(list/floors, left, right, below)
	. = 32 + GRID_INVENTORY_DOCK_GAP
	for(var/list/floor as anything in floors)
		if(floor[1] < right && floor[2] > left && (isnull(below) || floor[4] < below))
			. = max(., floor[3])

/**
 * Returns the highest a Bottom right panel over a span may reach: the lowest of the ceilings over it, or
 * GRID_INVENTORY_DOCK_GAP below the view's top. A ceiling counts when it overlaps the span itself, not its margin, and,
 * given a height to look above, only when what it stands for ends above that: a bottom-dock panel under a Bottom right
 * panel never caps it.
 *
 * Arguments:
 * - ceilings: side_ceilings().
 * - left, right: The span, as panel positions.
 * - view_size: The view's size in pixels.
 * - above: The height that what a ceiling stands for must end above to count, the panel's bottom, if any.
 */
/datum/grid_inventory_session/proc/side_column_ceiling(list/ceilings, left, right, list/view_size, above)
	. = view_size[2] + 32 - GRID_INVENTORY_DOCK_GAP
	for(var/list/ceiling as anything in ceilings)
		if(ceiling[1] < right && ceiling[2] > left && (isnull(above) || ceiling[4] > above))
			. = min(., ceiling[3])

/**
 * Returns whether a Bottom right panel over an x-span, between two heights, would overlap an obstacle: what a floor
 * stands for, from its start to its end (see side_floors()), or what a ceiling stands for, from its ceiling to its end
 * (see side_ceilings()), each counted where it overlaps the x-span itself. Touching is not overlapping: a panel may
 * stand on an obstacle's end or reach up to another's start.
 *
 * Arguments:
 * - floors: side_floors() for Bottom right.
 * - ceilings: side_ceilings().
 * - left, right: The x-span, as panel positions.
 * - bottom, top: The heights, as panel positions.
 */
/datum/grid_inventory_session/proc/right_obstacle_blocks(list/floors, list/ceilings, left, right, bottom, top)
	for(var/list/floor as anything in floors)
		if(floor[1] < right && floor[2] > left && floor[4] < top && floor[3] > bottom)
			return TRUE
	for(var/list/ceiling as anything in ceilings)
		if(ceiling[1] < right && ceiling[2] > left && ceiling[3] < top && ceiling[4] > bottom)
			return TRUE
	return FALSE

/**
 * Returns the base a Bottom right column's first panel stands on over an x-span: the lowest height at which the whole
 * panel is clear of every obstacle over the span, tried in ascending order from GRID_INVENTORY_DOCK_GAP above the
 * view's bottom and the end of each floor over the span; see right_obstacle_blocks(). So a panel stands on the
 * cluster, or on a bottom-dock panel, under a left-dock panel hanging high above it, rather than above the neighbour.
 * When nothing fits, the highest floor over the span, as side_column_floor() gives it, so side_slot_blocked() overflows
 * the panel.
 *
 * Arguments:
 * - floors: side_floors() for Bottom right.
 * - ceilings: side_ceilings().
 * - left, right: The x-span, as panel positions.
 * - height: The panel's height in pixels.
 */
/datum/grid_inventory_session/proc/right_column_base(list/floors, list/ceilings, left, right, height)
	var/list/candidates = list(32 + GRID_INVENTORY_DOCK_GAP)
	for(var/list/floor as anything in floors)
		if(floor[1] < right && floor[2] > left)
			candidates |= floor[3]
	sortTim(candidates, GLOBAL_PROC_REF(cmp_numeric_asc))
	for(var/base in candidates)
		if(!right_obstacle_blocks(floors, ceilings, left, right, base, base + height))
			return base
	return side_column_floor(floors, left, right)

/**
 * Returns whether a side dock panel cannot use its slot and overflows to place_panel() instead: when it would leave the
 * view, reach below its floor on the left or Top right, overlap an obstacle over its x-span on Bottom right (see
 * right_obstacle_blocks()), which only a column's first panel can, or cover a reserved rect's margin.
 *
 * Arguments:
 * - rects: The reserved rects; see reserved_rects().
 * - side: The dock, "left", "top_right" or "bottom_right".
 * - floors: side_floors() for the side.
 * - ceilings: side_ceilings(), for Bottom right.
 * - spot: Where the panel would stand, list(x, y); see grid_inventory_side_spot().
 * - width, height: The panel's size in pixels.
 * - view_size: The view's size in pixels.
 */
/datum/grid_inventory_session/proc/side_slot_blocked(list/rects, side, list/floors, list/ceilings, list/spot, width, height, list/view_size)
	var/right = spot[1] + width
	var/top = spot[2] + height
	if(spot[1] < 32 || right > view_size[1] + 32 || top > view_size[2] + 32)
		return TRUE
	if(side == "bottom_right")
		if(right_obstacle_blocks(floors, ceilings, spot[1], right, spot[2], top))
			return TRUE
	else if(spot[2] < side_column_floor(floors, spot[1], right, side == "top_right" ? top : null))
		return TRUE
	return reserved_overlap(spot[1], spot[2], width, height, rects) > 0

/**
 * Returns where a side dock panel stands in its slot, list(x, y): hanging from the slot's corner, left-aligned, on the
 * left, or right-aligned on Top right, and standing on it, right-aligned, on Bottom right; see
 * /datum/grid_inventory_session/proc/plan_left_dock() and plan_right_dock().
 *
 * Arguments:
 * - side: "left", "top_right" or "bottom_right".
 * - slot: The slot, list(x, y).
 * - width, height: The panel's size in pixels.
 */
/proc/grid_inventory_side_spot(side, list/slot, width, height)
	switch(side)
		if("left")
			return list(slot[1], slot[2] - height)
		if("top_right")
			return list(slot[1] - width, slot[2] - height)
		if("bottom_right")
			return list(slot[1] - width, slot[2])

/**
 * Moves every docked panel to its slot, the bottom dock first, then the left, Bottom right and Top right docks in that
 * planning order, then settles any floating panel a dock covers. Only frames whose position changes move: a panel
 * already shown glides when animated, and one placed for the first time appears in place. Records each docked panel's
 * size for check_dock_size(). Markers showing mid-drag are rebuilt for the new layout, none lit until the next drag
 * event.
 *
 * A panel that cannot use its slot does not use it; see dock_slot_blocked() and side_slot_blocked(). Nor does one whose
 * slot still comes within 8 pixels of a pinned panel, when flowing around the pinned panels found no room. Once every
 * panel that fits is in its slot, each of those, bottom dock first and in dock order, takes place_panel()'s best spot,
 * preferring its slot, instead of being clamped onto its neighbours: the one covering least, where covering a title bar
 * counts most. It stays docked, keeps its landing marker at its slot, and returns there at the first layout that fits
 * it. Pinned panels are never settled.
 *
 * Arguments:
 * - animated: Whether moved frames glide to their slots over a decisecond instead of jumping.
 */
/datum/grid_inventory_session/proc/layout_dock(animated = TRUE)
	var/list/view_size = view_to_pixels(viewer_client?.view || world.view)
	var/list/rects = reserved_rects()
	var/list/pins = pinned_rects()
	var/list/bottom_slots = plan_dock(view_size)
	var/list/overflowing = list()
	for(var/index in 1 to length(dock_order))
		var/datum/storage_interface/grid/panel = dock_order[index]
		var/list/slot = bottom_slots[index]
		panel.docked_width = panel.panel_width()
		panel.docked_height = panel.panel_height()
		if(dock_slot_blocked(rects, slot, panel.docked_width, panel.docked_height, view_size) || grid_inventory_pin_near(pins, slot[1], slot[2], panel.docked_width, panel.docked_height))
			overflowing[panel] = slot
		else
			panel.move_panel(slot[1], slot[2], animated && !isnull(panel.position_x), view_size)
	if(length(left_dock) || length(top_right_dock) || length(bottom_right_dock))
		var/list/plan = plan_side_docks(view_size, rects, bottom_slots)
		var/list/slots_by_side = plan[1]
		var/list/floors_by_side = plan[2]
		var/list/ceilings_by_side = plan[3]
		for(var/side, slots_entry in slots_by_side)
			var/list/slots = slots_entry
			var/list/floors = floors_by_side[side]
			var/list/ceilings = ceilings_by_side[side]
			var/list/side_panels = dock_list(side)
			for(var/index in 1 to length(side_panels))
				var/datum/storage_interface/grid/panel = side_panels[index]
				panel.docked_width = panel.panel_width()
				panel.docked_height = panel.panel_height()
				var/list/spot = grid_inventory_side_spot(side, slots[index], panel.docked_width, panel.docked_height)
				if(side_slot_blocked(rects, side, floors, ceilings, spot, panel.docked_width, panel.docked_height, view_size) || grid_inventory_pin_near(pins, spot[1], spot[2], panel.docked_width, panel.docked_height))
					overflowing[panel] = spot
				else
					panel.move_panel(spot[1], spot[2], animated && !isnull(panel.position_x), view_size)
	for(var/datum/storage_interface/grid/overflowed, planned_slot in overflowing)
		var/shown = !isnull(overflowed.position_x)
		place_panel(overflowed, preferred_x = planned_slot[1], preferred_y = planned_slot[2])
		overflowed.move_panel(overflowed.position_x, overflowed.position_y, animated && shown, view_size)
	for(var/storage, panel_entry in panels)
		var/datum/storage_interface/grid/floating = panel_entry
		if(!floating.pinned && !dock_side_of(floating) && covers_dock(floating))
			settle_panel(floating)
			floating.move_panel(floating.position_x, floating.position_y, animated, view_size)
	if(dock_markers)
		hide_dock_markers()
		show_dock_markers()

/**
 * Returns whether a panel covers any docked panel other than itself, on any side.
 *
 * Arguments:
 * - panel: An open panel with a position.
 */
/datum/grid_inventory_session/proc/covers_dock(datum/storage_interface/grid/panel)
	var/right = panel.position_x + panel.panel_width()
	var/top = panel.position_y + panel.panel_height()
	for(var/datum/storage_interface/grid/docked as anything in dock_order + left_dock + top_right_dock + bottom_right_dock)
		if(docked != panel && panel.position_x < docked.position_x + docked.panel_width() && docked.position_x < right && panel.position_y < docked.position_y + docked.panel_height() && docked.position_y < top)
			return TRUE
	return FALSE

/**
 * Lays the docks out again if a docked panel is no longer the size it was at the last layout, so it neither covers its
 * neighbours nor leaves them a gap.
 *
 * Arguments:
 * - panel: A panel just sized from its storage; see /datum/storage_interface/grid/proc/update_position().
 */
/datum/grid_inventory_session/proc/check_dock_size(datum/storage_interface/grid/panel)
	if((panel.docked_width != panel.panel_width() || panel.docked_height != panel.panel_height()) && dock_side_of(panel))
		layout_dock()

/**
 * Resets the docks, as the "Reset Inventory Layout" verb asks: forgets the recorded dock side of every open root panel's
 * container, Don't dock's "never" included, then re-docks each at the default side, in the order they were opened, and
 * lays the docks out. While docking is Off, each is placed afresh from the usual storage spot instead, as it would open;
 * see place_panel(). Nested panels stay where they are, and so do pinned panels, whose pins and records it leaves alone.
 */
/datum/grid_inventory_session/proc/reset_dock()
	dock_order = list()
	left_dock = list()
	top_right_dock = list()
	bottom_right_dock = list()
	var/list/origin = dock_origin()
	for(var/datum/storage_interface/grid/panel as anything in open_roots)
		if(panel.pinned)
			continue
		memory.clear_dock_side(panel.parent_storage.parent)
		if(default_side == "none")
			place_panel(panel, preferred_x = origin[1], preferred_y = origin[2])
			panel.move_panel(panel.position_x, panel.position_y, TRUE)
		else
			var/list/target = dock_list(default_side)
			target += panel
	layout_dock()

/**
 * Returns the panels docked on one side, in dock order: dock_order for "bottom", left_dock for "left", top_right_dock
 * for "top_right" and bottom_right_dock for "bottom_right". Dock code reads a side's list through this rather than
 * keeping it, since reset_dock() and tests replace dock_order.
 *
 * Arguments:
 * - side: "bottom", "left", "top_right" or "bottom_right".
 */
/datum/grid_inventory_session/proc/dock_list(side)
	switch(side)
		if("bottom")
			return dock_order
		if("left")
			return left_dock
		if("top_right")
			return top_right_dock
		if("bottom_right")
			return bottom_right_dock

/**
 * Returns the side a panel is docked on, "bottom", "left", "top_right" or "bottom_right", or null when it floats.
 *
 * Arguments:
 * - panel: An open panel.
 */
/datum/grid_inventory_session/proc/dock_side_of(datum/storage_interface/grid/panel)
	if(panel in dock_order)
		return "bottom"
	if(panel in left_dock)
		return "left"
	if(panel in top_right_dock)
		return "top_right"
	if(panel in bottom_right_dock)
		return "bottom_right"
	return null

/**
 * Takes a panel out of whichever dock holds it, leaving it where it is. Returns whether one did.
 *
 * Arguments:
 * - panel: An open panel.
 */
/datum/grid_inventory_session/proc/undock(datum/storage_interface/grid/panel)
	return dock_order.Remove(panel) || left_dock.Remove(panel) || top_right_dock.Remove(panel) || bottom_right_dock.Remove(panel)

/**
 * Moves a dropped panel to an insertion point in a dock, leaving any other dock or docking it if it floats, then lays
 * the docks out.
 *
 * Arguments:
 * - panel: The dropped panel.
 * - index: The index in the side's dock of the panel it goes before, or one past the last to go after them all.
 * - side: The dock it joins, "bottom", "left", "top_right" or "bottom_right"; see dock_list().
 */
/datum/grid_inventory_session/proc/dock_panel(datum/storage_interface/grid/panel, index, side = "bottom")
	var/list/target = dock_list(side)
	var/old_index = target.Find(panel)
	if(old_index)
		target.Cut(old_index, old_index + 1)
		if(old_index < index)
			index--
	else
		undock(panel)
	target.Insert(index, panel)
	layout_dock()

/**
 * Pins an open panel where it is for the round, and records the pin for its container; see
 * /datum/grid_inventory_memory/proc/set_pin(). It leaves any dock, and the docks flow around it. Nothing but its own
 * title drag moves it, which moves the pin; see drop_panel(). Its container opens at the pin again; see add_panel().
 *
 * Arguments:
 * - panel: An open panel.
 */
/datum/grid_inventory_session/proc/pin_panel(datum/storage_interface/grid/panel)
	panel.pinned = TRUE
	undock(panel)
	memory.set_pin(panel.parent_storage.parent, list(panel.position_x, panel.position_y))
	layout_dock()

/**
 * Unpins a pinned panel and forgets its pin. It stays where it is, floating, with its container's side recorded as
 * floating, unless it is recorded "never", which stays; see refuses_dock().
 *
 * Arguments:
 * - panel: A pinned panel.
 */
/datum/grid_inventory_session/proc/unpin_panel(datum/storage_interface/grid/panel)
	panel.pinned = FALSE
	var/atom/container = panel.parent_storage.parent
	memory.clear_pin(container)
	if(memory.dock_side(container) != "never")
		memory.set_dock_side(container, "none")
	layout_dock()

/**
 * Puts a pinned panel opening again at its pin, kept inside the view and off the HUD's buttons. The pin itself stays,
 * so the panel returns to it when the view has room again.
 *
 * Arguments:
 * - panel: The pinned panel being opened.
 * - pin: Its pin, list(x, y); see /datum/grid_inventory_memory/proc/pin().
 */
/datum/grid_inventory_session/proc/place_pinned(datum/storage_interface/grid/panel, list/pin)
	var/list/view_size = view_to_pixels(viewer_client?.view || world.view)
	var/width = panel.panel_width()
	var/height = panel.panel_height()
	panel.position_x = clamp(pin[1], 32, max(32, view_size[1] + 32 - width))
	panel.position_y = clamp(pin[2], 32, max(32, view_size[2] + 32 - height))
	if(reserved_overlap(panel.position_x, panel.position_y, width, height))
		place_panel(panel, preferred_x = panel.position_x, preferred_y = panel.position_y)

/**
 * Returns the dock side new panels take when their containers have no recorded side: "bottom", "left", "top_right",
 * "bottom_right", or "none" while the viewer's "Inventory dock" preference is Off; see set_default_dock_side().
 */
/datum/grid_inventory_session/proc/default_dock_side()
	return default_side

/**
 * Returns the side an open root panel belongs on: its container's recorded side, or else the default. While docking is
 * Off, it is "none" whatever the record, and so it is for a container recorded "never"; see refuses_dock().
 *
 * Arguments:
 * - panel: An open root panel.
 */
/datum/grid_inventory_session/proc/wanted_dock_side(datum/storage_interface/grid/panel)
	if(default_side == "none")
		return "none"
	var/side = memory.dock_side(panel.parent_storage.parent)
	if(side == "never")
		return "none"
	return side || default_side

/**
 * Returns whether a panel's container is recorded "never", as Don't dock records it, so the panel never docks: it opens
 * floating, its title drags show no markers and land where released, and no panel swaps with it; see
 * /datum/grid_inventory_session/proc/choose_dock_side() and drop_panel().
 *
 * Arguments:
 * - panel: An open panel.
 */
/datum/grid_inventory_session/proc/refuses_dock(datum/storage_interface/grid/panel)
	return memory.dock_side(panel.parent_storage.parent) == "never"

/**
 * Sets the dock side that panels take when their containers have no recorded side, as the viewer's "Inventory dock"
 * preference does when it changes, and re-docks the open root panels at once. Records never change here.
 * - Off floats every docked panel where it is, recorded or not.
 * - A side after Off re-docks each open root panel at its recorded side, or else the new one, in the order they opened.
 *   One recorded "never" stays floating; see wanted_dock_side().
 * - Between sides, each docked panel with no recorded side moves to the new one. Recorded and floating panels stay.
 * Pinned panels stay pinned throughout.
 *
 * Arguments:
 * - side: "bottom", "left", "top_right", "bottom_right", or "none" for Off.
 */
/datum/grid_inventory_session/proc/set_default_dock_side(side)
	var/old_side = default_side
	default_side = side
	if(side == old_side)
		return
	if(side == "none")
		dock_order.Cut()
		left_dock.Cut()
		top_right_dock.Cut()
		bottom_right_dock.Cut()
	else if(old_side == "none")
		for(var/datum/storage_interface/grid/panel as anything in open_roots)
			if(panel.pinned)
				continue
			var/wanted = wanted_dock_side(panel)
			if(wanted != "none")
				var/list/target = dock_list(wanted)
				target += panel
	else
		var/list/target = dock_list(side)
		for(var/datum/storage_interface/grid/panel as anything in dock_order + left_dock + top_right_dock + bottom_right_dock)
			if(dock_side_of(panel) != side && !memory.dock_side(panel.parent_storage.parent))
				undock(panel)
				target += panel
	layout_dock()

/**
 * Shows a landing marker in the bottom dock's gap before each docked panel, and one after the last, for the panel being
 * title dragged, then the side docks' markers; see show_side_markers(). A marker is as tall as the panel it sits beside.
 * One after the last panel that starts a new row, or the one at the origin of an empty dock, is as tall as the dragged
 * panel. Markers come from plan_dock(), so they mark each slot even where the view clamps its panel, or where
 * layout_dock() places a panel whose slot passes the view's top. Pooled markers are reused, first to last, so an
 * unchanged dock shows each at its old spot, and new ones are made only when the pool runs short. Every one shows unlit.
 * While docking is Off, or for a pinned panel or one that refuses_dock(), none show.
 *
 * Each marker also gets the hit zone that light_dock_marker() lights it in:
 * - Sideways, it reaches a third of the way into a docked panel beside its gap in the same row, which leaves the middle
 *   third of every docked panel for swaps. Where its row has no panel on that side, it reaches
 *   GRID_INVENTORY_DOCK_SNAP_DISTANCE past the gap.
 * - Up and down, rows split the space between them: a row's zones run from 4 pixels below it to 4 pixels below the row
 *   above. The top row's zones reach GRID_INVENTORY_DOCK_SNAP_DISTANCE above its tallest panel, and the bottom row's
 *   reach 16 pixels below it. A marker that starts a new row gives that row the dragged panel's height.
 *
 * Each marker keeps its slot, and the session the dragged panel's landing geometry and how far each dock reaches, for
 * landing_marker(). The bottom dock reaches GRID_INVENTORY_DOCK_SNAP_DISTANCE above its top row of real panels, or
 * above its baseline when empty: a new row for the dragged panel or the extra slot never grows it.
 */
/datum/grid_inventory_session/proc/show_dock_markers()
	if(default_side == "none" || drag_panel.pinned || refuses_dock(drag_panel))
		return
	if(!dock_holder)
		dock_holder = new(null, viewer_hud)
	// Toggling the HUD clears the screen, so the holder rejoins it at every drag.
	viewer_client?.screen |= dock_holder
	var/list/view_size = view_to_pixels(viewer_client?.view || world.view)
	var/list/slots = plan_dock(view_size)
	var/docked = length(dock_order)
	var/list/geometry = grid_inventory_panel_drag_geometry(drag_panel.panel_width(), drag_panel.panel_height(), drag_panel.header_height)
	var/list/anchor = geometry["anchor"]
	dock_drag_box = list(anchor[1], anchor[2], drag_panel.panel_width(), drag_panel.panel_height())
	// The right edge of the dock's widest row.
	var/span_right = slots[docked + 1][1]
	// The top of the dock's real panels, or its baseline when empty.
	var/panels_top = slots[1][2]
	// The tallest panel of the row being marked, and after the last marker, of the top row.
	var/row_height = 0
	dock_markers = list()
	for(var/index in 1 to docked + 1)
		var/list/slot = slots[index]
		// The docked panel left of the gap, if it is in the gap's row.
		var/datum/storage_interface/grid/before
		if(index > 1 && slots[index - 1][2] == slot[2])
			before = dock_order[index - 1]
		else
			row_height = 0
		var/datum/storage_interface/grid/beside = drag_panel
		if(index <= docked)
			beside = dock_order[index]
		else if(before)
			beside = before
		row_height = max(row_height, beside.panel_height())
		var/atom/movable/screen/grid_inventory_dock_marker/marker
		if(length(marker_pool))
			marker = marker_pool[1]
			marker_pool.Cut(1, 2)
		else
			marker = new
		marker.side = "bottom"
		marker.index = index
		marker.slot_x = slot[1]
		marker.slot_y = slot[2]
		if(index <= docked)
			span_right = max(span_right, slot[1] + beside.panel_width())
			panels_top = max(panels_top, slot[2] + beside.panel_height())
		// Centred in the 8-pixel gap left of the slot, as pointer offsets count: a panel at x covers x + 1 onwards.
		marker.left = slot[1] - 5
		marker.right = slot[1] - 2
		marker.bottom = slot[2] + 1
		marker.top = slot[2] + beside.panel_height()
		// The gap itself covers slot - 7 to slot.
		marker.zone_left = slot[1] - 7 - (before ? floor(before.panel_width() / 3) : GRID_INVENTORY_DOCK_SNAP_DISTANCE)
		marker.zone_right = slot[1] + (index <= docked ? floor(beside.panel_width() / 3) : GRID_INVENTORY_DOCK_SNAP_DISTANCE)
		// Offsets from the holder's fixed 1,1 anchor, which is position 32,32. paint() sets pixel_x.
		marker.pixel_y = slot[2] - 32
		marker.paint(drag_panel.ui_style, FALSE)
		dock_markers += marker
	dock_reach = list("bottom" = list(slots[1][1] - GRID_INVENTORY_DOCK_SNAP_DISTANCE, slots[1][2] - 16, span_right + GRID_INVENTORY_DOCK_SNAP_DISTANCE, panels_top + GRID_INVENTORY_DOCK_SNAP_DISTANCE))
	// Rows only go up, so walking down from the top row, each row's zones end 4 pixels below the row above.
	var/zone_top = slots[docked + 1][2] + row_height + GRID_INVENTORY_DOCK_SNAP_DISTANCE
	for(var/index in docked + 1 to 1 step -1)
		var/list/slot = slots[index]
		if(index <= docked && slots[index + 1][2] != slot[2])
			zone_top = slots[index + 1][2] - 4
		var/atom/movable/screen/grid_inventory_dock_marker/marker = dock_markers[index]
		marker.zone_top = zone_top
		marker.zone_bottom = slot[2] - (slot[2] == slots[1][2] ? 16 : 4) + 1
	dock_holder.vis_contents += dock_markers
	show_side_markers(view_size, slots)
	shown_markers = dock_markers + side_markers

/**
 * Shows the side docks' landing markers for the panel being title dragged, the left dock's, then Top right's, then
 * Bottom right's: one in the 8-pixel gap between each docked panel and the one before it in its column, and one past
 * the last. On the hanging docks, left and Top right, a marker's gap is above its panel; on Bottom right, which stands
 * its panels up from the cluster, it is below. Each is a bar across the panel it belongs to, or for the one past the
 * last, across the panel before it in its column, or the dragged panel where it starts a new column or the dock is
 * empty, at its own slot's line. Pooled side markers are reused first to last, as the bottom dock's are.
 *
 * The zones are the bottom dock's turned a quarter:
 * - Along the flow, a zone reaches a third of the way into the docked panels on either side of its gap, and
 *   GRID_INVENTORY_DOCK_SNAP_DISTANCE past the gap where its column has none there. The extra slot's zone reaches down
 *   to its column's floor on the left, and to the right strip's split on the right docks, so the pointer lights it
 *   anywhere down the free strip; see side_column_floor().
 * - Across, columns split the space between them: a column's zones run from 4 pixels before it to 4 pixels before the
 *   next, before meaning toward the view's edge. The first column's reach 16 pixels toward the view's edge, and the
 *   outermost column's reach GRID_INVENTORY_DOCK_SNAP_DISTANCE past its widest docked panel, or past its line when it
 *   has none, as in an empty dock or a new column for the extra slot. On the right docks, whose panels take their own
 *   lines, a column's edge toward the view is its rightmost line. The dragged panel never widens them: the pointer is at
 *   its title bar's centre, halfway across it, so a zone as wide as the panel would take drops far from the dock.
 *
 * Each side dock reaches, for landing_marker(), from 16 pixels outside its line to GRID_INVENTORY_DOCK_SNAP_DISTANCE past
 * the far edge of its outermost column of real panels, or past its line when empty. Along the flow, the left dock
 * reaches from its first column's floor to that far above its columns' tops; the floor is side_column_floor() over the
 * span from the line out by the column's width, or by the dragged panel's width when the dock is empty. The right strip
 * is split between the right docks midway between Top right's extra slot top and Bottom right's extra slot bottom: Top
 * right reaches from the split to that far above its column tops, and Bottom right from 16 pixels below its base to the
 * split. A new column for the dragged panel or the extra slot never grows a reach across.
 *
 * Arguments:
 * - view_size: The view's size in pixels.
 * - bottom_slots: The bottom dock's slots; see plan_dock().
 */
/datum/grid_inventory_session/proc/show_side_markers(list/view_size, list/bottom_slots)
	if(!side_holder)
		side_holder = new(null, viewer_hud)
	viewer_client?.screen |= side_holder
	side_markers = list()
	var/list/plan = plan_side_docks(view_size, reserved_rects(), bottom_slots)
	var/list/slots_by_side = plan[1]
	var/list/floors_by_side = plan[2]
	var/drag_width = drag_panel.panel_width()
	var/list/top_right_slots = slots_by_side["top_right"]
	var/list/bottom_right_slots = slots_by_side["bottom_right"]
	var/split = (top_right_slots[length(top_right_slots)][2] + bottom_right_slots[length(bottom_right_slots)][2]) / 2
	for(var/side in list("left", "top_right", "bottom_right"))
		var/left_side = side == "left"
		var/standing = side == "bottom_right"
		var/list/floors = floors_by_side[side]
		var/list/side_panels = dock_list(side)
		var/docked = length(side_panels)
		var/list/slots = slots_by_side[side]
		var/list/markers = list()
		// Each column's edge toward the view's edge, its line, and its far edge over its docked panels, or its line again
		// when it holds none, in order, for the zones across and the reach.
		var/list/column_near = list()
		var/list/column_far = list()
		var/top_edge = slots[1][2]
		for(var/index in 1 to docked + 1)
			var/list/slot = slots[index]
			var/column = slot[3]
			// The docked panel before the gap in its column: above it on a hanging dock, below it on Bottom right.
			var/datum/storage_interface/grid/before
			if(index > 1 && slots[index - 1][3] == column)
				before = side_panels[index - 1]
			var/datum/storage_interface/grid/beside = drag_panel
			if(index <= docked)
				beside = side_panels[index]
			else if(before)
				beside = before
			var/width = beside.panel_width()
			var/atom/movable/screen/grid_inventory_dock_marker/marker
			if(length(side_marker_pool))
				marker = side_marker_pool[1]
				side_marker_pool.Cut(1, 2)
			else
				marker = new
			marker.side = side
			marker.index = index
			marker.slot_x = slot[1]
			marker.slot_y = slot[2]
			marker.column = column
			// A bar across the panel it belongs to, centred in the 8-pixel gap beside its slot: above a hanging slot, which
			// covers top + 1 to top + 8, or below a standing one, which covers bottom - 7 to bottom.
			marker.left = left_side ? slot[1] + 1 : slot[1] - width + 1
			marker.right = left_side ? slot[1] + width : slot[1]
			marker.bottom = standing ? slot[2] - 5 : slot[2] + 3
			marker.top = standing ? slot[2] - 2 : slot[2] + 6
			// Past its gap, a zone reaches a third of the way into the panel before it, or GRID_INVENTORY_DOCK_SNAP_DISTANCE
			// where its column has none. Into its own panel it reaches a third of the way too; the extra slot's zone
			// reaches the column's floor or the strip's split instead, set below.
			var/past = 8 + (before ? floor(before.panel_height() / 3) : GRID_INVENTORY_DOCK_SNAP_DISTANCE)
			if(standing)
				marker.zone_bottom = slot[2] + 1 - past
				if(index <= docked)
					marker.zone_top = slot[2] + floor(beside.panel_height() / 3)
			else
				marker.zone_top = slot[2] + past
				if(index <= docked)
					marker.zone_bottom = slot[2] + 1 - floor(beside.panel_height() / 3)
			marker.paint(drag_panel.ui_style, FALSE)
			markers += marker
			if(length(column_near) < column)
				column_near += slot[1]
				column_far += slot[1]
			if(index <= docked)
				column_near[column] = left_side ? slot[1] : max(column_near[column], slot[1])
				column_far[column] = left_side ? max(column_far[column], slot[1] + width) : min(column_far[column], slot[1] - width)
			if(!before)
				top_edge = max(top_edge, slot[2])
		var/columns = length(column_near)
		// The columns holding docked panels: only the extra slot's can hold none.
		var/filled = docked ? slots[docked][3] : 0
		for(var/index in 1 to docked + 1)
			var/atom/movable/screen/grid_inventory_dock_marker/marker = markers[index]
			var/column = slots[index][3]
			if(left_side)
				marker.zone_left = column_near[column] - (column == 1 ? 16 : 4) + 1
				marker.zone_right = column < columns ? column_near[column + 1] - 4 : column_far[column] + GRID_INVENTORY_DOCK_SNAP_DISTANCE
			else
				marker.zone_right = column_near[column] + (column == 1 ? 16 : 4) - 1
				marker.zone_left = column < columns ? column_near[column + 1] + 4 : column_far[column] - GRID_INVENTORY_DOCK_SNAP_DISTANCE
			if(index <= docked)
				continue
			if(left_side)
				// A column with no docked panel is as wide as the dragged panel, which would stand in it.
				var/extra_width = (column_far[column] - column_near[column]) || drag_width
				marker.zone_bottom = side_column_floor(floors, column_near[column], column_near[column] + extra_width) + 1
			else if(standing)
				marker.zone_top = split
			else
				marker.zone_bottom = split + 1
		var/far_edge = filled ? column_far[filled] : column_near[1]
		if(left_side)
			var/first_width = (column_far[1] - column_near[1]) || drag_width
			dock_reach["left"] = list(column_near[1] - 16, side_column_floor(floors, column_near[1], column_near[1] + first_width), far_edge + GRID_INVENTORY_DOCK_SNAP_DISTANCE, top_edge + GRID_INVENTORY_DOCK_SNAP_DISTANCE)
		else if(standing)
			dock_reach[side] = list(far_edge - GRID_INVENTORY_DOCK_SNAP_DISTANCE, slots[1][2] - 16, column_near[1] + 16, split)
		else
			dock_reach[side] = list(far_edge - GRID_INVENTORY_DOCK_SNAP_DISTANCE, split, column_near[1] + 16, top_edge + GRID_INVENTORY_DOCK_SNAP_DISTANCE)
		side_markers += markers
	side_holder.vis_contents += side_markers

/**
 * Hides the landing markers, if any show, and puts out the lit one. They go back to the front of their pools, in order,
 * for the next title drag; show_dock_markers() repaints each unlit. Each pool then keeps only as many as the next drag
 * shows, one per docked panel and one more per dock, and the rest are deleted.
 */
/datum/grid_inventory_session/proc/hide_dock_markers()
	if(!dock_markers)
		return
	lit_marker = null
	dock_holder.vis_contents.Cut()
	marker_pool = dock_markers + marker_pool
	dock_markers = null
	trim_marker_pool(marker_pool, length(dock_order) + 1)
	side_holder.vis_contents.Cut()
	side_marker_pool = side_markers + side_marker_pool
	side_markers = null
	shown_markers = null
	trim_marker_pool(side_marker_pool, length(left_dock) + length(top_right_dock) + length(bottom_right_dock) + 3)

/**
 * Deletes a marker pool's markers past a count, keeping the first.
 *
 * Arguments:
 * - pool: The pool, which is changed.
 * - needed: How many to keep.
 */
/datum/grid_inventory_session/proc/trim_marker_pool(list/pool, needed)
	if(length(pool) <= needed)
		return
	var/list/unneeded = pool.Copy(needed + 1)
	pool.Cut(needed + 1)
	QDEL_LIST(unneeded)

/**
 * Lights the landing marker a title drag's pointer picks, if any, and puts out the one lit before. The first rule that
 * applies decides:
 * - A pointer in a marker's hit zone lights it; see show_dock_markers() for the zones. If several zones hold it, the
 *   marker whose bar is nearest it along the farther axis wins.
 * - A pointer over another open panel lights nothing, so a release there swaps; see panel_at().
 * - Otherwise the dragged panel's landing rect may snap to a slot; see landing_marker().
 * Only markers whose state changes are repainted. A release decides by the same rules; see mouse_up(). While docking
 * is Off, or for a pinned panel or one that refuses_dock(), nothing lights and nothing is checked.
 *
 * Arguments:
 * - params: The drag event's mouse parameters.
 */
/datum/grid_inventory_session/proc/light_dock_marker(params)
	if(default_side == "none" || drag_panel.pinned || refuses_dock(drag_panel))
		return
	var/list/pointer = grid_inventory_pointer(params)
	var/atom/movable/screen/grid_inventory_dock_marker/nearest
	if(pointer)
		var/pointer_x = pointer[1]
		var/pointer_y = pointer[2]
		var/best
		for(var/atom/movable/screen/grid_inventory_dock_marker/marker as anything in shown_markers)
			// Most zones are too far sideways, so that axis is checked first.
			if(pointer_x < marker.zone_left || pointer_x > marker.zone_right || pointer_y < marker.zone_bottom || pointer_y > marker.zone_top)
				continue
			// The distance to the marker's bar along the farther axis, or 0 on it.
			var/distance = max(marker.left - pointer_x, pointer_x - marker.right, marker.bottom - pointer_y, pointer_y - marker.top, 0)
			if(isnull(best) || distance < best)
				best = distance
				nearest = marker
		if(!nearest && !panel_at(pointer, drag_panel))
			nearest = landing_marker(pointer)
	if(nearest == lit_marker)
		return
	lit_marker?.paint(drag_panel.ui_style, FALSE)
	lit_marker = nearest
	nearest?.paint(drag_panel.ui_style, TRUE)

/**
 * Returns the landing marker a title drag's landing rect snaps to, or null. The rect is the dragged panel's frame where a
 * release at the pointer would put it, with its anchor under the pointer; see grid_inventory_panel_drag_geometry(). So a
 * big panel docks by its edges, not by where on it the pointer is, as window managers dock by a window's rect.
 *
 * Each dock reaches over a box; see dock_reach. The rect engages the bottom dock when its bottom edge is at or below the
 * box's top, its top edge above the box's bottom, and it overlaps the box's span. It engages the left dock when its left
 * edge is at or left of the box's right side, and a right dock when its right edge is at or right of the box's left
 * side, and it overlaps the side dock's box otherwise. When several docks engage, the one whose box the rect covers most
 * wins, in the order bottom, left, Top right, Bottom right on a tie.
 *
 * On the bottom, the row whose zone band holds the rect's bottom edge gives the marker whose slot is nearest the rect's
 * left edge, the left one on a tie; below the bottom row counts as the bottom row. On a side, the column whose zone band
 * holds the rect's edge facing the dock's line, its left on the left or its right on the right, gives the marker whose
 * slot is nearest the rect's top edge, or its bottom edge on Bottom right, the earlier one on a tie; beyond the first
 * column counts as the first. In effect, the rect's corner nearest the dock's start snaps to the nearest slot.
 *
 * Arguments:
 * - pointer: The pointer, list(x, y); see grid_inventory_pointer().
 */
/datum/grid_inventory_session/proc/landing_marker(list/pointer)
	var/left = pointer[1] - dock_drag_box[1]
	var/bottom = pointer[2] - dock_drag_box[2]
	var/right = left + dock_drag_box[3]
	var/top = bottom + dock_drag_box[4]
	var/best_side
	var/best_area = -1
	for(var/side, reach_entry in dock_reach)
		var/list/reach = reach_entry
		var/engaged
		switch(side)
			if("bottom")
				engaged = bottom <= reach[4] && top > reach[2] && left < reach[3] && right > reach[1]
			if("left")
				engaged = left <= reach[3] && right > reach[1] && top > reach[2] && bottom < reach[4]
			if("top_right", "bottom_right")
				engaged = right >= reach[1] && left < reach[3] && top > reach[2] && bottom < reach[4]
		if(!engaged)
			continue
		var/area = max(0, min(right, reach[3]) - max(left, reach[1])) * max(0, min(top, reach[4]) - max(bottom, reach[2]))
		if(area > best_area)
			best_area = area
			best_side = side
	if(best_side == "bottom")
		var/atom/movable/screen/grid_inventory_dock_marker/first = dock_markers[1]
		var/row_y = first.slot_y
		for(var/atom/movable/screen/grid_inventory_dock_marker/marker as anything in dock_markers)
			if(bottom >= marker.zone_bottom && bottom <= marker.zone_top)
				row_y = marker.slot_y
				break
		var/best
		for(var/atom/movable/screen/grid_inventory_dock_marker/marker as anything in dock_markers)
			if(marker.slot_y != row_y)
				continue
			var/distance = abs(marker.slot_x - left)
			if(isnull(best) || distance < best)
				best = distance
				. = marker
	else if(best_side)
		var/edge = best_side == "left" ? left : right
		var/along = best_side == "bottom_right" ? bottom : top
		var/column
		for(var/atom/movable/screen/grid_inventory_dock_marker/marker as anything in side_markers)
			if(marker.side != best_side)
				continue
			column ||= marker.column
			if(edge >= marker.zone_left && edge <= marker.zone_right)
				column = marker.column
				break
		var/best
		for(var/atom/movable/screen/grid_inventory_dock_marker/marker as anything in side_markers)
			if(marker.side != best_side || marker.column != column)
				continue
			var/distance = abs(marker.slot_y - along)
			if(isnull(best) || distance < best)
				best = distance
				. = marker

/**
 * Returns where the pointer is in mouse parameters, as list(x, y) in the offsets screen_loc_to_offset() gives, or null
 * off the map. It reads only the map's own "x:px,y:py" form, which is all its mouse events report, straight from the
 * parameter string, which the client sends unencoded and in any order. Drag events run on every pointer move, so they
 * skip params2list() and screen_loc_to_offset()'s parsing of edge-relative locations. The searches are case-sensitive:
 * the client sends the key in lower case, and findtextEx() is about three times cheaper than findtext() on Windows,
 * which the server runs.
 *
 * Arguments:
 * - params: A mouse event's parameters.
 */
/proc/grid_inventory_pointer(params)
	var/static/key = "[SCREEN_LOC]="
	var/start = findtextEx(params, key)
	if(!start)
		return null
	start += length(key)
	var/comma = findtextEx(params, ",", start)
	var/x_colon = findtextEx(params, ":", start)
	var/y_colon = findtextEx(params, ":", comma)
	return list(
		text2num(copytext(params, start, x_colon)) * 32 + text2num(copytext(params, x_colon + 1, comma)),
		text2num(copytext(params, comma + 1, y_colon)) * 32 + text2num(copytext(params, y_colon + 1, findtextEx(params, ";", y_colon))),
	)

/// A landing marker in a gap of a dock, shown during a title drag and lit while a release would land there.
/atom/movable/screen/grid_inventory_dock_marker
	plane = ABOVE_HUD_PLANE
	// Above every panel, which take z_order * 10 up to z_order * 10 + 3.
	layer = 1000
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	/// The index in its side's dock a release here moves the dragged panel to; see
	/// /datum/grid_inventory_session/proc/dock_list().
	var/index
	/// The dock this marker's slot is in, "bottom", "left", "top_right" or "bottom_right". A bottom marker is an upright
	/// bar, a side marker a level one.
	var/side
	/// The x of the slot this marker stands for; see /datum/grid_inventory_session/proc/landing_marker(). On the left, a
	/// marker's column shares it; on the right docks, each slot has its own line.
	var/slot_x
	/// The y of the slot this marker stands for: on the bottom, its row's; on the left and Top right, the top edge its
	/// panel hangs from; on Bottom right, the bottom its panel stands on.
	var/slot_y
	/// The number of the column a side marker's slot is in, for landing_marker(); null on the bottom.
	var/column
	/// The leftmost pointer offset the unlit bar covers; see /datum/grid_inventory_session/proc/light_dock_marker().
	var/left
	/// The lowest pointer offset the unlit bar covers.
	var/bottom
	/// The rightmost pointer offset the unlit bar covers.
	var/right
	/// The highest pointer offset the unlit bar covers.
	var/top
	/// The leftmost pointer offset that lights the marker; see /datum/grid_inventory_session/proc/show_dock_markers().
	var/zone_left
	/// The lowest pointer offset that lights the marker.
	var/zone_bottom
	/// The rightmost pointer offset that lights the marker.
	var/zone_right
	/// The highest pointer offset that lights the marker.
	var/zone_top

/**
 * Paints the marker in a HUD style's accent: a faint bar 4 pixels thick, or when lit, one that fills its 8-pixel gap at
 * full opacity. A bottom marker stands upright in its gap; a side marker lies level across its panel.
 *
 * Arguments:
 * - ui_style: The HUD style, as passed to storage interfaces.
 * - lit: Whether a release now would land here.
 */
/atom/movable/screen/grid_inventory_dock_marker/proc/paint(ui_style, lit)
	// Offsets from the holder's fixed 1,1 anchor, which is position 32,32. Lit, the bar starts 2 pixels further out, at
	// the gap's edge.
	if(side == "bottom")
		icon = grid_inventory_dock_marker_icon(top - bottom + 1, ui_style, lit)
		pixel_x = left - (lit ? 35 : 33)
		return
	icon = grid_inventory_dock_marker_icon(right - left + 1, ui_style, lit, TRUE)
	pixel_x = left - 33
	pixel_y = bottom - (lit ? 35 : 33)

/**
 * Resets the grid inventory's docks: every open root panel forgets its recorded side and docks at the default again, in
 * the order it was opened; see reset_dock().
 */
GAME_VERB(/mob, reset_inventory_layout, "Reset Inventory Layout", "IC")
	grid_inventory?.reset_dock()
