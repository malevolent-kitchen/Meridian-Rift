/// One native inventory workspace per viewer; the real storages still own their contents and viewers.
/mob
	var/datum/grid_inventory_session/grid_inventory

/mob/proc/prepare_grid_inventory(datum/storage/storage)
	// Opaque and exempt storage keep their ordinary interface, which replaces the grid workspace.
	if(!storage.uses_grid())
		grid_inventory?.close_all()
		return null
	if(!grid_inventory)
		active_storage?.hide_contents(src)
		grid_inventory = new(src)
	return grid_inventory

/datum/grid_inventory_session
	var/mob/viewer
	var/client/viewer_client
	var/datum/hud/viewer_hud
	var/list/panels = list()
	var/list/enclosing = list()
	var/closing = FALSE
	var/removal_depth = 0
	var/atom/drag_source
	var/datum/storage_interface/grid/drag_panel
	var/obj/item/drag_item
	var/drag_revision
	var/drag_rotation = 0
	/// The cell a grid item was grabbed by, as list(dx, dy) from its placement's origin in its current orientation.
	/// Unset counts as 0,0. See /datum/storage_interface/grid/proc/drop_origin().
	var/list/drag_grab
	var/dragging = FALSE
	var/pointer_dragged = FALSE
	var/mouse_held = FALSE
	var/list/drag_origin
	var/panel_start_x
	var/panel_start_y
	var/atom/movable/screen/grid_inventory/hover_cell
	/// Counts the pointer's entries into grid cells, so a deferred exit can tell whether it entered another since.
	var/hover_serial = 0
	/// hover_serial when the pointer last left hover_cell; see pointer_exited().
	var/exit_serial
	var/preview_key
	var/gesture_id = 0
	var/datum/weakref/held_preview_ref
	var/held_rotation = 0
	/// The client's map zoom: how many screen pixels its map draws per game pixel. Drag ghosts are drawn at it, so they
	/// show panels and items at the size the map draws them. 1 until measured, and without a client; see
	/// measure_map_zoom().
	var/map_zoom = 1
	/// The main map control's size in screen pixels when last measured, as list(width, height), or null before then.
	var/list/map_size
	/// When the last map measurement was sent, in world.time, or null before the first; see measure_map_zoom().
	var/zoom_measured_at
	/// Whether a map measurement is waiting on the client.
	var/measuring_zoom = FALSE

/datum/grid_inventory_session/New(mob/user)
	viewer = user
	viewer_client = user.client
	viewer_hud = user.hud_used
	memory = user.ckey ? grid_inventory_memory(user.ckey) : new /datum/grid_inventory_memory
	default_side = grid_inventory_dock_side_for(viewer_client?.prefs?.read_preference(/datum/preference/choiced/grid_inventory_dock))
	user.grid_inventory = src
	RegisterSignals(user, list(COMSIG_MOB_LOGOUT, COMSIG_QDELETING, SIGNAL_ADDTRAIT(TRAIT_HANDS_BLOCKED)), PROC_REF(close_on_signal))
	RegisterSignal(user, COMSIG_MOVABLE_MOVED, PROC_REF(validate_on_signal))
	RegisterSignal(user, COMSIG_VIEWDATA_UPDATE, PROC_REF(view_changed))
	RegisterSignal(user, COMSIG_MOB_HUD_REFRESHED, PROC_REF(hud_buttons_changed))
	RegisterSignals(user, list(COMSIG_MOB_SWAP_HANDS, COMSIG_MOB_EQUIPPED_ITEM, COMSIG_MOB_UNEQUIPPED_ITEM, COMSIG_MOB_DROPPED_ITEM), PROC_REF(hand_changed))
	RegisterSignal(viewer_hud, COMSIG_QDELETING, PROC_REF(close_on_signal))
	RegisterSignal(viewer_client, COMSIG_CLIENT_MOUSEDOWN, PROC_REF(mouse_down))
	RegisterSignal(viewer_client, COMSIG_CLIENT_MOUSEDRAG, PROC_REF(mouse_drag))
	RegisterSignal(viewer_client, COMSIG_CLIENT_MOUSEUP, PROC_REF(mouse_up))
	measure_map_zoom()

/datum/grid_inventory_session/Destroy()
	closing = TRUE
	cancel_drag()
	close_menu()
	if(menu_holder)
		viewer_client?.screen -= menu_holder
		QDEL_NULL(menu_holder)
	if(dock_holder)
		viewer_client?.screen -= dock_holder
		QDEL_NULL(dock_holder)
	if(side_holder)
		viewer_client?.screen -= side_holder
		QDEL_NULL(side_holder)
	QDEL_LIST(marker_pool)
	QDEL_LIST(side_marker_pool)
	for(var/datum/storage/storage as anything in panels.Copy())
		storage.hide_contents(viewer)
	if(viewer)
		UnregisterSignal(viewer, list(COMSIG_MOB_LOGOUT, COMSIG_QDELETING, SIGNAL_ADDTRAIT(TRAIT_HANDS_BLOCKED), COMSIG_MOVABLE_MOVED, COMSIG_VIEWDATA_UPDATE, COMSIG_MOB_HUD_REFRESHED))
		UnregisterSignal(viewer, list(COMSIG_MOB_SWAP_HANDS, COMSIG_MOB_EQUIPPED_ITEM, COMSIG_MOB_UNEQUIPPED_ITEM, COMSIG_MOB_DROPPED_ITEM))
		if(viewer.grid_inventory == src)
			viewer.grid_inventory = null
	if(viewer_hud)
		UnregisterSignal(viewer_hud, COMSIG_QDELETING)
	if(viewer_client)
		UnregisterSignal(viewer_client, list(COMSIG_CLIENT_MOUSEDOWN, COMSIG_CLIENT_MOUSEDRAG, COMSIG_CLIENT_MOUSEUP))
	viewer = null
	viewer_client = null
	viewer_hud = null
	memory = null
	enclosing.Cut()
	return ..()

/datum/grid_inventory_session/proc/add_panel(datum/storage/storage, datum/storage_interface/grid/panel)
	if(panels[storage])
		return
	// Not laid out yet, so size it from its storage before placing it.
	panel.fit_grid_size()
	var/atom/container = storage.parent.loc
	var/datum/storage/parent_storage = container?.atom_storage
	var/datum/storage_interface/grid/parent_panel = panels[parent_storage]
	panels[storage] = panel
	// A new panel keeps the default z_order until raised, which can tie it with an older panel.
	panel.raise_panel()
	var/list/pin = memory.pin(storage.parent)
	if(pin)
		// A pinned container opens at its pin, root or nested, and the docks flow around it.
		if(parent_panel)
			enclosing[storage] = parent_storage
		else
			open_roots += panel
		panel.pinned = TRUE
		place_pinned(panel, pin)
		layout_dock()
	else if(parent_panel)
		enclosing[storage] = parent_storage
		place_panel(panel, parent_panel)
	else
		// A root panel docks where it belongs, or floats from the usual storage spot.
		open_roots += panel
		var/side = wanted_dock_side(panel)
		if(side == "none")
			var/list/origin = dock_origin()
			place_panel(panel, preferred_x = origin[1], preferred_y = origin[2])
		else
			var/list/target = dock_list(side)
			target += panel
		layout_dock()
	RegisterSignal(storage, COMSIG_QDELETING, PROC_REF(storage_deleted))
	RegisterSignal(storage.parent, COMSIG_MOVABLE_MOVED, PROC_REF(validate_on_signal))
	RegisterSignal(storage.real_location, COMSIG_ATOM_EXITED, PROC_REF(contents_exited))
	measure_map_zoom()

/**
 * Places a panel as close as it can to a preferred spot without covering the HUD's buttons or another panel. By default
 * that spot is beside its parent. Root panels dock instead; see layout_dock().
 *
 * Candidates are the preferred spot, spots 8 pixels clear of each other open panel's edges, and spots
 * GRID_INVENTORY_RESERVED_GAP clear of each side of each reserved rect, moved along one axis only, so a panel leaves a
 * button the shortest way; see reserved_rects(). Each is clamped to the view. The candidate covering the least reserved
 * area wins, so one that covers none always beats one that covers some; then the one covering the least of other panels,
 * then the one nearest the preferred spot. Among other panels, covering a title bar counts
 * GRID_INVENTORY_TITLE_OVERLAP_WEIGHT times as much as covering a body, so the panel hides contents before it hides a
 * handle; see placement_cost(). Dock overflow, nested panels and settling all place panels here, always in view.
 *
 * Each other open panel's rect is read once per call, and a candidate's cover stops being summed once it can no longer
 * win.
 *
 * Arguments:
 * - panel: The panel to place, already sized: one being opened, or an open one being settled.
 * - parent_panel: The open panel of the storage that holds it. Needed only without a preferred spot.
 * - preferred_x, preferred_y: A spot to prefer instead of the default, such as where a dropped panel already is.
 */
/datum/grid_inventory_session/proc/place_panel(datum/storage_interface/grid/panel, datum/storage_interface/grid/parent_panel = null, preferred_x, preferred_y)
	var/width = panel.panel_width()
	var/height = panel.panel_height()
	var/list/view_size = view_to_pixels(viewer_client?.view || world.view)
	var/max_x = max(32, view_size[1] + 32 - width)
	var/max_y = max(32, view_size[2] + 32 - height)
	if(isnull(preferred_x))
		preferred_x = parent_panel.position_x + parent_panel.panel_width() + 8
		preferred_y = parent_panel.position_y + 16
	var/list/rects = reserved_rects()
	// Every other open panel as list(left, bottom, right, top, title bottom), in panel order.
	var/list/others = list()
	for(var/storage, panel_entry in panels)
		var/datum/storage_interface/grid/other = panel_entry
		if(other == panel)
			continue
		var/other_top = other.position_y + other.panel_height()
		others[++others.len] = list(other.position_x, other.position_y, other.position_x + other.panel_width(), other_top, other_top - other.header_height)
	// The spot in view nearest the preferred one is the best whenever it covers nothing.
	var/start_x = clamp(preferred_x, 32, max_x)
	var/start_y = clamp(preferred_y, 32, max_y)
	if(!reserved_overlap(start_x, start_y, width, height, rects) && !placement_cost(start_x, start_y, width, height, panel.header_height, others))
		panel.position_x = start_x
		panel.position_y = start_y
		return
	var/list/candidates = list(list(preferred_x, preferred_y))
	for(var/list/other as anything in others)
		var/right = other[3] + 8
		var/top = other[4] + 8
		candidates += list(
			list(right, other[2]),
			list(right, top - 8 - height),
			list(other[1], top),
			list(other[1], other[2] - 8 - height),
			list(other[1] - 8 - width, other[2]),
		)
	for(var/list/rect as anything in rects)
		candidates += list(
			list(rect[3] + GRID_INVENTORY_RESERVED_GAP, preferred_y),
			list(rect[1] - GRID_INVENTORY_RESERVED_GAP - width, preferred_y),
			list(preferred_x, rect[4] + GRID_INVENTORY_RESERVED_GAP),
			list(preferred_x, rect[2] - GRID_INVENTORY_RESERVED_GAP - height),
		)
	// A row of buttons gives many candidates that clamp to the same spot.
	var/list/tried = list()
	var/best_reserved
	var/best_cost
	var/best_distance
	for(var/list/candidate as anything in candidates)
		var/candidate_x = clamp(candidate[1], 32, max_x)
		var/candidate_y = clamp(candidate[2], 32, max_y)
		var/key = "[candidate_x],[candidate_y]"
		if(tried[key])
			continue
		tried[key] = TRUE
		// A sum past the best so far can no longer win, so it stops there.
		var/reserved = length(rects) ? reserved_overlap(candidate_x, candidate_y, width, height, rects, best_reserved) : 0
		if(!isnull(best_reserved) && reserved > best_reserved)
			continue
		// At the best reserved cover, a spot wins only by cost and then distance.
		var/cost = placement_cost(candidate_x, candidate_y, width, height, panel.header_height, others, (!isnull(best_reserved) && reserved == best_reserved) ? best_cost : null)
		var/distance = (candidate_x - preferred_x) ** 2 + (candidate_y - preferred_y) ** 2
		if(isnull(best_reserved) || reserved < best_reserved || cost < best_cost || (cost == best_cost && distance < best_distance))
			best_reserved = reserved
			best_cost = cost
			best_distance = distance
			panel.position_x = candidate_x
			panel.position_y = candidate_y

/**
 * Returns what placing a panel at a spot would cover of the other open panels, weighting title bars. Each covered
 * square pixel counts once, or GRID_INVENTORY_TITLE_OVERLAP_WEIGHT times where it lies in the covered panel's title bar
 * or the placed panel's own, however many panels cover it. A title bar, a panel's top header_height pixels, is its only
 * drag handle and holds its close button, so losing it costs more than hiding contents.
 *
 * Arguments:
 * - x, y: The spot for the panel's bottom-left corner, in the same coordinates as panel positions.
 * - width, height: The size of the panel being placed, in pixels.
 * - header_height: The height of its title bar, in pixels.
 * - others: The other open panels, each list(left, bottom, right, top, title bottom); see place_panel().
 * - cap: A cost past which the caller has no use for the exact figure. Once the sum passes it, the sum so far returns.
 */
/datum/grid_inventory_session/proc/placement_cost(x, y, width, height, header_height, list/others, cap)
	. = 0
	var/right = x + width
	var/top = y + height
	var/title_bottom = top - header_height
	for(var/list/other as anything in others)
		var/covered_width = min(right, other[3]) - max(x, other[1])
		var/covered_bottom = max(y, other[2])
		var/covered_top = min(top, other[4])
		if(covered_width <= 0 || covered_top <= covered_bottom)
			continue
		// Each title bar is a band of rows reaching the covered area's top, so the rows under either are those under
		// one plus those under the other, less those under both.
		var/own_rows = max(0, covered_top - max(covered_bottom, title_bottom))
		var/other_rows = max(0, covered_top - max(covered_bottom, other[5]))
		var/shared_rows = max(0, covered_top - max(covered_bottom, title_bottom, other[5]))
		. += covered_width * (covered_top - covered_bottom + (GRID_INVENTORY_TITLE_OVERLAP_WEIGHT - 1) * (own_rows + other_rows - shared_rows))
		if(!isnull(cap) && . > cap)
			return

/**
 * Returns the pixel area of open panels that a rectangle would cover.
 *
 * Arguments:
 * - x, y: The rectangle's bottom-left corner, in the same coordinates as panel positions.
 * - width, height: The rectangle's size in pixels.
 * - exclude: An open panel to leave out, such as the one being placed.
 */
/datum/grid_inventory_session/proc/overlap_area(x, y, width, height, datum/storage_interface/grid/exclude)
	. = 0
	for(var/datum/storage/open as anything in panels)
		var/datum/storage_interface/grid/other = panels[open]
		if(other == exclude)
			continue
		var/overlap_width = min(x + width, other.position_x + other.panel_width()) - max(x, other.position_x)
		var/overlap_height = min(y + height, other.position_y + other.panel_height()) - max(y, other.position_y)
		if(overlap_width > 0 && overlap_height > 0)
			. += overlap_width * overlap_height

/**
 * Drops a title-dragged panel where its ghost was released. The first of these that applies decides where it goes:
 * - With Ctrl or Shift held, it floats free where released, neither docking nor swapping; see float_panel().
 * - On a lit landing marker, it moves to that place in the marker's dock; see dock_panel() and light_dock_marker().
 * - Over another panel, the two trade places; see swap_panels().
 * - Anywhere else, it floats free where released.
 *
 * Every drop but a free one records the side the panel ended on for its container, or "none" if it floats, so the
 * container docks there when it opens again; see /datum/grid_inventory_memory. A free drop is a one-off move, not a
 * choice of side. While docking is Off, a drop only floats or swaps, which chooses nothing, so it records nothing.
 *
 * A pinned panel always lands with its anchor under the release point, kept in view and unsettled, whatever keys are
 * held, and its pin moves there. It never docks or swaps, and it records no side. Nor does any panel swap with a pinned
 * one: a drop over it floats and settles clear of it instead.
 *
 * A panel that refuses_dock(), recorded "never" by Don't dock, floats free where released as a free drop does, whatever
 * keys are held, and records nothing, so "never" stays. Nor does any panel swap with it: a drop over it floats and
 * settles clear of it, as over a pinned one.
 *
 * Arguments:
 * - panel: The dragged panel. It has not moved since the drag began at panel_start_x, panel_start_y.
 * - release: The release point, list(x, y), from screen_loc_to_offset().
 * - free: Whether Ctrl or Shift was held at the release.
 */
/datum/grid_inventory_session/proc/drop_panel(datum/storage_interface/grid/panel, list/release, free = FALSE)
	var/marker_index = lit_marker?.index
	var/marker_side = lit_marker?.side
	// Hidden first, so the layout below does not rebuild them.
	hide_dock_markers()
	if(panel.pinned)
		var/list/geometry = grid_inventory_panel_drag_geometry(panel.panel_width(), panel.panel_height(), panel.header_height)
		var/list/anchor = geometry["anchor"]
		panel.move_panel(release[1] - anchor[1], release[2] - anchor[2])
		memory.set_pin(panel.parent_storage.parent, list(panel.position_x, panel.position_y))
		layout_dock()
		return
	if(free || refuses_dock(panel))
		float_panel(panel, release)
		return
	if(marker_index)
		dock_panel(panel, marker_index, marker_side)
	else
		var/datum/storage_interface/grid/other = panel_at(release, panel)
		if(other && !other.pinned && !refuses_dock(other))
			swap_panels(panel, other)
		else
			float_panel(panel, release)
	if(default_side != "none")
		memory.set_dock_side(panel.parent_storage.parent, dock_side_of(panel) || "none")

/**
 * Returns the topmost open panel under a point, or null.
 *
 * Arguments:
 * - point: The point, list(x, y), as pointer offsets count: a panel at position p covers offsets p + 1 to p + its size.
 * - exclude: A panel to look through, such as the one being dropped.
 */
/datum/grid_inventory_session/proc/panel_at(list/point, datum/storage_interface/grid/exclude)
	for(var/index in length(panels) to 1 step -1)
		var/datum/storage_interface/grid/other = panels[panels[index]]
		if(other != exclude && point[1] > other.position_x && point[1] <= other.position_x + other.panel_width() && point[2] > other.position_y && point[2] <= other.position_y + other.panel_height())
			return other
	return null

/**
 * Floats a dropped panel free: it leaves its dock, lands with its anchor under the release point, and settles; see
 * grid_inventory_panel_drag_geometry() and settle_panel(). The dock then closes up behind it. It never swaps.
 *
 * Arguments:
 * - panel: The dropped panel.
 * - release: The release point, list(x, y), from screen_loc_to_offset().
 */
/datum/grid_inventory_session/proc/float_panel(datum/storage_interface/grid/panel, list/release)
	undock(panel)
	var/list/geometry = grid_inventory_panel_drag_geometry(panel.panel_width(), panel.panel_height(), panel.header_height)
	var/list/anchor = geometry["anchor"]
	panel.position_x = release[1] - anchor[1]
	panel.position_y = release[2] - anchor[2]
	settle_panel(panel)
	panel.move_panel(panel.position_x, panel.position_y)
	layout_dock()

/**
 * Trades a dropped panel's place with another panel's, then lays the docks out. A docked panel's place is its slot in
 * its dock, which may be another dock than the dropped panel's. A floating panel's is its position, and for the dropped
 * panel that is where it was before the drag.
 *
 * When both float, each lands in the other's place and settles, the dropped panel first. Otherwise the one left
 * floating settles once the docks are laid out.
 *
 * Arguments:
 * - panel: The dropped panel. It has not moved since the drag began at panel_start_x, panel_start_y.
 * - other: The panel it was dropped on.
 */
/datum/grid_inventory_session/proc/swap_panels(datum/storage_interface/grid/panel, datum/storage_interface/grid/other)
	var/list/panel_dock = dock_list(dock_side_of(panel))
	var/list/other_dock = dock_list(dock_side_of(other))
	var/panel_index = panel_dock?.Find(panel)
	var/other_index = other_dock?.Find(other)
	var/datum/storage_interface/grid/floated
	if(panel_index && other_index)
		panel_dock[panel_index] = other
		other_dock[other_index] = panel
	else if(panel_index)
		panel_dock[panel_index] = other
		panel.position_x = other.position_x
		panel.position_y = other.position_y
		floated = panel
	else if(other_index)
		other_dock[other_index] = panel
		other.position_x = panel_start_x
		other.position_y = panel_start_y
		floated = other
	else
		panel.position_x = other.position_x
		panel.position_y = other.position_y
		other.position_x = panel_start_x
		other.position_y = panel_start_y
		settle_panel(panel)
		panel.move_panel(panel.position_x, panel.position_y)
		settle_panel(other)
		other.move_panel(other.position_x, other.position_y)
	layout_dock()
	if(floated)
		settle_panel(floated)
		floated.move_panel(floated.position_x, floated.position_y, animated = TRUE)

/**
 * Settles a panel that a title drop moved: lines it up with its neighbours, keeps it on screen and moves it off any
 * panel or HUD button it covers.
 *
 * Each axis snaps to the nearest candidate within 12 pixels: another panel's matching edge, a spot 8 pixels beside
 * another panel as place_panel() uses, or the view's edge. The panel is then clamped to the view. If it still covers
 * another panel, or a reserved area with its GRID_INVENTORY_RESERVED_GAP margin, it moves to place_panel()'s best spot,
 * preferring where it is, so a dropped panel is nudged the shortest way clear of a button; see reserved_rects(). Docked
 * panels keep their slots and are never settled.
 *
 * Arguments:
 * - panel: An open panel. The caller repositions it afterwards.
 */
/datum/grid_inventory_session/proc/settle_panel(datum/storage_interface/grid/panel)
	var/width = panel.panel_width()
	var/height = panel.panel_height()
	var/list/view_size = view_to_pixels(viewer_client?.view || world.view)
	var/max_x = max(32, view_size[1] + 32 - width)
	var/max_y = max(32, view_size[2] + 32 - height)
	var/list/snap_x = list(32, max_x)
	var/list/snap_y = list(32, max_y)
	for(var/datum/storage/open as anything in panels)
		var/datum/storage_interface/grid/other = panels[open]
		if(other == panel)
			continue
		var/other_right = other.position_x + other.panel_width()
		var/other_top = other.position_y + other.panel_height()
		snap_x += list(other.position_x, other_right - width, other_right + 8, other.position_x - 8 - width)
		snap_y += list(other.position_y, other_top - height, other_top + 8, other.position_y - 8 - height)
	panel.position_x = clamp(grid_inventory_snap(panel.position_x, snap_x), 32, max_x)
	panel.position_y = clamp(grid_inventory_snap(panel.position_y, snap_y), 32, max_y)
	if(overlap_area(panel.position_x, panel.position_y, width, height, panel) || reserved_overlap(panel.position_x, panel.position_y, width, height))
		place_panel(panel, preferred_x = panel.position_x, preferred_y = panel.position_y)

/**
 * Returns the candidate nearest a value within 12 pixels, or the value itself when none is that close. Ties go to the
 * earlier candidate.
 *
 * Arguments:
 * - value: A panel coordinate.
 * - candidates: Coordinates to snap to.
 */
/proc/grid_inventory_snap(value, list/candidates)
	. = value
	var/best = 13
	for(var/candidate in candidates)
		var/distance = abs(candidate - value)
		if(distance < best)
			best = distance
			. = candidate

/// Close before storage Destroy clears the parent and real-location signal owners.
/datum/grid_inventory_session/proc/storage_deleted(datum/storage/source)
	SIGNAL_HANDLER
	source.hide_contents(viewer)

/datum/grid_inventory_session/proc/remove_panel(datum/storage/storage)
	var/datum/storage_interface/grid/panel = panels[storage]
	if(!panel)
		return
	removal_depth++
	if(drag_panel == panel)
		cancel_drag()
	else if(hover_cell?.interface == panel)
		update_preview(null)
	UnregisterSignal(storage, COMSIG_QDELETING)
	UnregisterSignal(storage.parent, COMSIG_MOVABLE_MOVED)
	UnregisterSignal(storage.real_location, COMSIG_ATOM_EXITED)
	panels -= storage
	enclosing -= storage
	open_roots -= panel
	var/docked = undock(panel)
	if(menu?.owner == panel)
		close_menu()
	for(var/datum/storage/child as anything in enclosing.Copy())
		if(enclosing[child] == storage)
			child.hide_contents(viewer)
	if(!viewer.active_storage && length(panels))
		viewer.active_storage = panels[length(panels)]
	removal_depth--
	if(!length(panels) && !closing && !removal_depth)
		qdel(src)
	// The docks close up behind a docked panel, and flow back where a pinned one stood.
	else if((docked || panel.pinned) && !closing)
		layout_dock()

/datum/grid_inventory_session/proc/close_all()
	qdel(src)

/datum/grid_inventory_session/proc/close_on_signal()
	SIGNAL_HANDLER
	close_all()

/datum/grid_inventory_session/proc/contents_exited()
	SIGNAL_HANDLER
	// Exit signals precede the storage owner's refresh and can run during movement.
	addtimer(CALLBACK(src, PROC_REF(validate)), 0, TIMER_UNIQUE)

/datum/grid_inventory_session/proc/validate_on_signal()
	SIGNAL_HANDLER
	validate()

/**
 * Returns whether the viewer can use one of this session's open panels: the storage is open here, unlocked and shown,
 * the viewer can reach it and use storage, and a nested panel's container is still in its parent's storage.
 *
 * Arguments:
 * - storage: The panel's storage.
 * - access: A pointer event's access memo, or null to check reach afresh; see grid_inventory_can_reach().
 */
/datum/grid_inventory_session/proc/can_interact(datum/storage/storage, alist/access)
	if(!panels[storage] || QDELETED(storage) || storage.locked || !storage.display_contents || ismecha(viewer.loc))
		return FALSE
	if(!isliving(viewer))
		return FALSE
	var/mob/living/user = viewer
	if(!(user.mobility_flags & MOBILITY_STORAGE) || !grid_inventory_can_reach(user, storage.parent, FORBID_TELEKINESIS_REACH, access))
		return FALSE
	var/datum/storage/parent_storage = enclosing[storage]
	if(parent_storage && (!panels[parent_storage] || storage.parent.loc != parent_storage.real_location))
		return FALSE
	return TRUE

/datum/grid_inventory_session/proc/validate()
	// Observers only look and are not bound by reach, so moving never closes their panels.
	if(closing || isobserver(viewer))
		return
	for(var/datum/storage/storage as anything in panels.Copy())
		if(!can_interact(storage))
			storage.hide_contents(viewer)
			if(QDELETED(src))
				return

/**
 * Returns whether a viewer can reach a target for an action, as can_perform_action() decides, remembering the verdict
 * in a pointer event's access memo so the event asks about each target and action once.
 *
 * Only the panels' previews and highlights pass a memo: a new one per pointer event, made where the event starts
 * (mouse_drag() or update_preview()) and handed down as an argument. Nothing keeps it, so a verdict never outlives its
 * event, even one a runtime cuts short. Every real action (a drop, a click, an insertion, a transfer, validate()) passes
 * none and checks afresh.
 *
 * Arguments:
 * - viewer: The mob acting.
 * - target: The atom acted on.
 * - action_bitflags: can_perform_action()'s action flags.
 * - access: The event's memo, keyed by target and then by action flags, or null to check afresh.
 */
/proc/grid_inventory_can_reach(mob/viewer, atom/target, action_bitflags, alist/access)
	if(isnull(access))
		return viewer.can_perform_action(target, action_bitflags)
	var/alist/verdicts = access[target]
	if(isnull(verdicts))
		verdicts = alist()
		access[target] = verdicts
	. = verdicts[action_bitflags]
	if(isnull(.))
		. = viewer.can_perform_action(target, action_bitflags) ? TRUE : FALSE
		verdicts[action_bitflags] = .

/**
 * Measures the client's map zoom and keeps it in map_zoom: the pixel-size preference when that is fixed
 * (view_size.zoom), and otherwise the smaller of the map control's width and height over the view's, in pixels; see
 * query_map_size(). The client's round trip runs asynchronously, at most one at a time and at most once every
 * GRID_INVENTORY_ZOOM_INTERVAL, so measuring never blocks input and never runs on the drag path. A change of more than
 * 1% gives every open panel drag ghosts at the new zoom; see update_map_zoom().
 *
 * The session measures when it opens, when a panel opens, when the view changes and when the pointer enters a title
 * bar, since the skin reports no resize and the client reads a drag pointer when the drag starts.
 */
/datum/grid_inventory_session/proc/measure_map_zoom()
	if(viewer_client?.view_size?.zoom)
		update_map_zoom()
		return
	if(measuring_zoom || (!isnull(zoom_measured_at) && world.time < zoom_measured_at + GRID_INVENTORY_ZOOM_INTERVAL))
		return
	measuring_zoom = TRUE
	zoom_measured_at = world.time
	INVOKE_ASYNC(src, PROC_REF(receive_map_size))

/**
 * Asks the client for its map's size and works out the zoom from it; see measure_map_zoom(). It sleeps for the round
 * trip.
 */
/datum/grid_inventory_session/proc/receive_map_size()
	var/list/size = query_map_size()
	if(QDELETED(src))
		return
	measuring_zoom = FALSE
	if(size)
		map_size = size
		update_map_zoom()

/**
 * Returns the size of the viewer's main map control (SKIN_MAPWINDOW_MAP) in screen pixels, as list(width, height), or
 * null without a client or a usable reply. It sleeps for the client's round trip.
 */
/datum/grid_inventory_session/proc/query_map_size()
	if(!viewer_client)
		return null
	var/list/reply = splittext("[winget(viewer_client, SKIN_MAPWINDOW_MAP, "size")]", "x")
	var/width = length(reply) == 2 && text2num(reply[1])
	var/height = length(reply) == 2 && text2num(reply[2])
	return width && height ? list(width, height) : null

/**
 * Works out the client's map zoom from what is known of it: the pixel-size preference when that is fixed, or else the
 * map's last measured size against the view's, in pixels. A change of more than 1% gives every open panel drag ghosts at
 * the new zoom. See measure_map_zoom().
 */
/datum/grid_inventory_session/proc/update_map_zoom()
	var/zoom = viewer_client?.view_size?.zoom
	if(!zoom)
		if(!map_size)
			return
		var/list/view_size = view_to_pixels(viewer_client?.view || world.view)
		zoom = min(map_size[1] / view_size[1], map_size[2] / view_size[2])
	if(abs(zoom - map_zoom) <= map_zoom / 100)
		return
	map_zoom = zoom
	for(var/storage, panel_entry in panels)
		var/datum/storage_interface/grid/panel = panel_entry
		panel.refresh_drag_ghosts()

/datum/grid_inventory_session/proc/view_changed()
	SIGNAL_HANDLER
	close_menu()
	// Buttons anchored to the view's edges move with them.
	reserved_cache = null
	for(var/datum/storage/storage as anything in panels)
		var/datum/storage_interface/grid/panel = panels[storage]
		panel.reposition()
	// A new view width can change where the dock wraps.
	layout_dock(animated = FALSE)
	refresh_hover()
	// The same map shows a new view at a new zoom, at once; the map itself may have changed size too.
	update_map_zoom()
	measure_map_zoom()

/datum/grid_inventory_session/proc/update_ui_style(ui_style)
	close_menu()
	clear_preview()
	for(var/datum/storage/storage as anything in panels)
		var/datum/storage_interface/grid/panel = panels[storage]
		panel.update_ui_style(ui_style)
	refresh_hover()

/// Inventory slots can receive mouse events on either their item or their HUD background.
/datum/grid_inventory_session/proc/inventory_item(atom/object)
	if(isitem(object))
		var/obj/item/item = object
		return item.loc == viewer && viewer.get_slot_by_item(item) ? item : null
	if(!istype(object, /atom/movable/screen/inventory))
		return null
	var/atom/movable/screen/inventory/slot = object
	if(slot.get_mob() != viewer)
		return null
	if(istype(slot, /atom/movable/screen/inventory/hand))
		var/atom/movable/screen/inventory/hand/hand = slot
		return viewer.get_item_for_held_index(hand.held_index)
	return viewer.get_item_by_slot(slot.slot_id)

/**
 * Returns whether the viewer can still drag its drag_item: from its panel, which it must still be in, or from a hand or
 * slot it can still take it from.
 *
 * Arguments:
 * - access: A pointer event's access memo, or null to check reach afresh; see grid_inventory_can_reach().
 */
/datum/grid_inventory_session/proc/can_drag_item(alist/access)
	if(QDELETED(drag_item))
		return FALSE
	if(drag_panel)
		return drag_panel.can_interact(access) && drag_item.loc == drag_panel.parent_storage.real_location
	return inventory_item(drag_item) && drag_item.can_mob_unequip(viewer) && grid_inventory_can_reach(viewer, drag_item, FORBID_TELEKINESIS_REACH, access)

/// A real panel drag owns the preview until it ends, even with an occupied active hand.
/datum/grid_inventory_session/proc/held_preview_item()
	var/obj/item/item = viewer.get_active_held_item()
	if(item != held_preview_ref?.resolve())
		held_preview_ref = item ? WEAKREF(item) : null
		held_rotation = 0
	return item

/**
 * Returns whether an item may preview its placement: the dragged item while it can still be dragged, or else the item
 * in the viewer's active hand while the viewer can take it from there.
 *
 * Arguments:
 * - item: The dragged or held item.
 * - access: A pointer event's access memo, or null to check reach afresh; see grid_inventory_can_reach().
 */
/datum/grid_inventory_session/proc/can_preview_item(obj/item/item, alist/access)
	if(dragging)
		return item == drag_item && can_drag_item(access)
	return item && item == viewer.get_active_held_item() && inventory_item(item) && item.can_mob_unequip(viewer) && grid_inventory_can_reach(viewer, item, FORBID_TELEKINESIS_REACH, access)

/datum/grid_inventory_session/proc/hand_changed()
	SIGNAL_HANDLER
	cancel_tooltips()
	// Equipment signals can precede the final hand/location update.
	addtimer(CALLBACK(src, PROC_REF(refresh_hover)), 0, TIMER_UNIQUE)

/datum/grid_inventory_session/proc/refresh_hover()
	preview_key = null
	update_preview(hover_cell)

/// An open bag's inventory icon is also an automatic destination for this workspace.
/datum/grid_inventory_session/proc/drop_target(atom/object)
	if(istype(object, /atom/movable/screen/grid_inventory))
		return object
	var/obj/item/container = inventory_item(object)
	if(!container)
		return null
	var/datum/storage_interface/grid/panel = panels[container.atom_storage]
	return panel?.titlebar

/datum/grid_inventory_session/proc/receive_inventory_drop(atom/source, atom/over)
	if(source != drag_source || !dragging || istype(over, /atom/movable/screen/grid_inventory))
		return FALSE
	var/atom/movable/screen/grid_inventory/target = drop_target(over)
	if(!target)
		return FALSE
	target.interface.receive_drop(target)
	return TRUE

/datum/grid_inventory_session/proc/mouse_down(datum/source, atom/object, location, control, params)
	SIGNAL_HANDLER
	// Any press but one on the open menu closes it.
	if(menu && !menu_holds(object))
		close_menu()
	var/list/modifiers = params2list(params)
	for(var/datum/storage/storage as anything in panels)
		var/datum/storage_interface/grid/panel = panels[storage]
		panel.begin_click(object, modifiers)
	if(LAZYACCESS(modifiers, BUTTON) != LEFT_CLICK)
		return
	cancel_drag()
	if(!istype(object, /atom/movable/screen/grid_inventory))
		drag_item = inventory_item(object)
		if(drag_item)
			drag_source = object
			mouse_held = TRUE
		return
	var/atom/movable/screen/grid_inventory/cell = object
	if(panels[cell.interface?.parent_storage] != cell.interface || !can_interact(cell.interface.parent_storage))
		return
	viewer.active_storage = cell.interface.parent_storage
	cell.interface.raise_panel()
	if(cell.action != "title" && (!cell.item || cell.take_only))
		update_preview(cell)
		return
	drag_source = cell
	drag_panel = cell.interface
	mouse_held = TRUE
	drag_origin = screen_loc_to_offset(LAZYACCESS(modifiers, SCREEN_LOC), viewer_client?.view || world.view)
	panel_start_x = drag_panel.position_x
	panel_start_y = drag_panel.position_y
	if(cell.item)
		drag_item = cell.item
		var/datum/grid_placement/placement = drag_panel.get_placement(drag_item)
		drag_rotation = placement ? placement.rotated : 0
		drag_grab = placement ? list(cell.cell_x - placement.x, cell.cell_y - placement.y) : null
		drag_revision = drag_panel.grid?.revision
	update_preview(cell)

/datum/grid_inventory_session/proc/mouse_drag(datum/source, atom/object, atom/over, src_location, over_location, src_control, over_control, params)
	SIGNAL_HANDLER
	if(!mouse_held || object != drag_source)
		return
	// The client draws a title drag as the panel's ghost pointer and the panel moves on release, so a step only lights a
	// landing marker. The press checked access, and closing the panel ends the drag.
	if(!drag_item)
		if(!drag_panel)
			return
		if(!dragging)
			drag_panel.cancel_click()
			clear_preview()
			dragging = TRUE
			pointer_dragged = TRUE
			show_dock_markers()
		light_dock_marker(params)
		return
	// This event's access checks ask about each target once; see grid_inventory_can_reach().
	var/alist/access = alist()
	if(!can_drag_item(access))
		return
	var/atom/movable/screen/grid_inventory/target = drop_target(over)
	// Ordinary inventory drags retain their normal behavior until they enter this workspace.
	if(!drag_panel && !dragging && !target)
		return
	if(!dragging)
		drag_panel?.cancel_click()
		clear_preview()
	dragging = TRUE
	pointer_dragged = TRUE
	update_preview(target, access)

/datum/grid_inventory_session/proc/mouse_up(datum/source, atom/object, location, control, params)
	SIGNAL_HANDLER
	var/list/modifiers = params2list(params)
	if(LAZYACCESS(modifiers, BUTTON) != LEFT_CLICK)
		return
	mouse_held = FALSE
	// MouseDrop follows MouseUp. Retain the payload until its receiver has run.
	clear_preview()
	if(dragging)
		if(drag_panel && !drag_item)
			// A title drag lands where its ghost was released. A release off the map, or on the pixel it was pressed on,
			// leaves the panel where it was.
			var/release_loc = LAZYACCESS(modifiers, SCREEN_LOC)
			var/list/release = release_loc ? screen_loc_to_offset(release_loc, viewer_client?.view || world.view) : null
			if(release && (release[1] != drag_origin[1] || release[2] != drag_origin[2]))
				// DreamSeeker sends a drag event only when the object or tile under the pointer changes, so the marker the
				// last one lit can be stale. The release decides.
				light_dock_marker(params)
				drop_panel(drag_panel, release, LAZYACCESS(modifiers, CTRL_CLICK) || LAZYACCESS(modifiers, SHIFT_CLICK))
			cancel_drag(object, params)
		else if(!pointer_dragged)
			// A stationary press-and-rotate does not generate a native MouseDrop. A rolled-back drop can sleep.
			if(drag_panel)
				INVOKE_ASYNC(drag_panel, TYPE_PROC_REF(/datum/storage_interface/grid, receive_drop), drag_source)
			cancel_drag(drag_source, params)
		return COMPONENT_CLIENT_MOUSEUP_INTERCEPT
	refresh_hover()

/datum/grid_inventory_session/proc/is_dragging()
	return dragging

/datum/grid_inventory_session/proc/rotate_drag(turns)
	if(!mouse_held && !dragging)
		var/obj/item/held = held_preview_item()
		if(QDELETED(hover_cell) || !can_preview_item(held) || !can_interact(hover_cell.interface?.parent_storage))
			return FALSE
		// Rotating the pickup starts a new action, not the second half of a double-click.
		for(var/datum/storage/storage as anything in panels)
			var/datum/storage_interface/grid/panel = panels[storage]
			panel.cancel_click()
		held_rotation = (held_rotation + turns + 4) % 4
		update_preview(hover_cell)
		return TRUE
	if(!mouse_held || !can_drag_item() || (!drag_panel && !dragging))
		return FALSE
	dragging = TRUE
	drag_panel?.cancel_click()
	// A grid item turns about the cell it was grabbed by. One from a hand or slot stays held by its centre.
	if(drag_panel)
		var/list/size = drag_panel.grid.get_item_footprint(drag_item)
		drag_grab = grid_inventory_turn_grab(drag_grab, size[drag_rotation % 2 ? 2 : 1], size[drag_rotation % 2 ? 1 : 2], turns)
	drag_rotation = (drag_rotation + turns + 4) % 4
	drag_panel?.cancel_tooltip()
	update_preview(hover_cell || (!pointer_dragged ? drag_source : null))
	return TRUE

/**
 * Returns where a grabbed cell lies after a quarter turn of its item, so the item pivots on it, as list(dx, dy) from
 * the turned footprint's origin.
 *
 * With y up, a clockwise turn takes cell dx,dy of a w x h footprint to dy,w-1-dx of the h x w one. A counter-clockwise
 * turn is the inverse: dx,dy of a w x h footprint goes to h-1-dy,dx.
 *
 * Arguments:
 * - grab: The grabbed cell before the turn, as list(dx, dy). Null counts as 0,0.
 * - width, height: The footprint before the turn, in cells.
 * - turns: 1 for a clockwise quarter turn, -1 for a counter-clockwise one.
 */
/proc/grid_inventory_turn_grab(list/grab, width, height, turns)
	var/grab_x = grab ? grab[1] : 0
	var/grab_y = grab ? grab[2] : 0
	return turns > 0 ? list(grab_y, width - 1 - grab_x) : list(height - 1 - grab_y, grab_x)

/// Clears every panel's preview and fills, and cancels every tooltip.
/datum/grid_inventory_session/proc/clear_preview()
	preview_key = null
	for(var/storage, panel_entry in panels)
		var/datum/storage_interface/grid/panel = panel_entry
		panel.clear_preview()
		panel.cancel_tooltip()

/**
 * Shows what the pointer is over: where a dragged or held item would land, with eligible containers in every panel,
 * or else a plain hover over the item under it.
 *
 * Each panel's fills are composed, then painted once by paint_cells(), which repaints only cells whose fill changes. A
 * preview keys on the cell under the pointer, since its landing spot follows the pointer. A plain hover keys on the
 * hovered item, so moving between that item's cells repaints nothing.
 *
 * Arguments:
 * - target: The cell, title or frame under the pointer, or null when it is over none.
 * - access: The pointer event's access memo, if its caller made one; otherwise this makes one. See
 *   grid_inventory_can_reach().
 */
/datum/grid_inventory_session/proc/update_preview(atom/movable/screen/grid_inventory/target, alist/access)
	var/obj/item/item = dragging ? drag_item : held_preview_item()
	var/rotation = dragging ? drag_rotation : held_rotation
	hover_cell = target
	var/key
	if(item)
		key = "[REF(target)]-[REF(item)]-[rotation]-[dragging]-[target?.interface?.grid?.revision]-[target?.item?.atom_storage?.revision]"
	else
		var/datum/storage_interface/grid/hovered_panel = target?.interface
		var/obj/item/hovered = target?.action ? null : target?.item
		key = "[REF(hovered_panel)]-[REF(hovered)]-[hovered_panel?.grid?.revision]"
	if(preview_key == key)
		return
	preview_key = key
	access ||= alist()
	var/datum/storage_interface/grid/target_panel
	if(!QDELETED(target) && (!target.action || target.action == "title" || target.action == "frame") && !QDELETED(target.interface) && panels[target.interface.parent_storage] == target.interface)
		target_panel = target.interface
	GLOB.grid_inventory_previewing = TRUE
	var/previewing = can_preview_item(item, access)
	for(var/storage, panel_entry in panels)
		var/datum/storage_interface/grid/panel = panel_entry
		var/list/fills = list()
		if(previewing)
			panel.highlight_containers(item, rotation, fills, access)
		if(panel == target_panel && item)
			panel.preview_item(item, target, rotation, fills, access)
		else
			if(panel.preview_display.alpha)
				panel.preview_display.alpha = 0
			if(panel == target_panel && !dragging && !target.action)
				panel.show_hover(target, fills)
		panel.paint_cells(fills)
	GLOB.grid_inventory_previewing = FALSE

/**
 * Moves the hover to a cell as soon as the pointer enters it: the cell's preview or hover fill, and its item's
 * delayed tooltip. A tooltip in any other panel is cancelled. Entering a title bar also measures the map zoom, throttled;
 * see measure_map_zoom().
 *
 * Arguments:
 * - cell: The cell, title or frame entered.
 * - params: The mouse parameters, which place the tooltip.
 */
/datum/grid_inventory_session/proc/pointer_entered(atom/movable/screen/grid_inventory/cell, params)
	hover_serial++
	update_preview(cell)
	cancel_tooltips(except = cell.interface)
	cell.interface.hover_tooltip(cell, params)
	// The client reads a title's drag pointer when the drag starts, so a title hover brings the zoom up to date first.
	if(cell.action == "title")
		measure_map_zoom()

/**
 * Notes that the pointer left a cell, and decides a tick later whether it left the item there. A client may report
 * leaving one cell before or after entering the next, so the decision waits for both. Leaving a cell the pointer has
 * already moved on from changes nothing.
 *
 * Arguments:
 * - cell: The cell, title or frame left.
 */
/datum/grid_inventory_session/proc/pointer_exited(atom/movable/screen/grid_inventory/cell)
	if(cell != hover_cell)
		return
	exit_serial = hover_serial
	addtimer(CALLBACK(src, PROC_REF(settle_exit)), 0, TIMER_UNIQUE)

/**
 * Clears the hover and cancels every tooltip if the pointer entered no cell since it last left one. An entry into
 * another cell has already moved the hover and tooltip, keeping both when that cell holds the same item.
 */
/datum/grid_inventory_session/proc/settle_exit()
	if(hover_serial != exit_serial)
		return
	cancel_tooltips()
	update_preview(null)

/**
 * Cancels every panel's pending or shown tooltip, except one.
 *
 * Arguments:
 * - except: The panel whose tooltip is kept, or null to cancel them all.
 */
/datum/grid_inventory_session/proc/cancel_tooltips(datum/storage_interface/grid/except)
	for(var/storage, panel_entry in panels)
		var/datum/storage_interface/grid/panel = panel_entry
		if(panel != except)
			panel.cancel_tooltip()

/datum/grid_inventory_session/proc/cancel_drag(atom/over, params)
	gesture_id++
	hide_dock_markers()
	clear_preview()
	drag_source = null
	drag_panel = null
	drag_item = null
	drag_rotation = 0
	drag_grab = null
	drag_revision = null
	hover_cell = null
	drag_origin = null
	dragging = FALSE
	pointer_dragged = FALSE
	mouse_held = FALSE
	if(closing)
		return
	// Restore eligible containers for the active hand even when the pointer is outside the UI.
	update_preview(drop_target(over))
	if(!istype(over, /atom/movable/screen/grid_inventory))
		return
	var/atom/movable/screen/grid_inventory/cell = over
	var/datum/storage_interface/grid/panel = cell.interface
	if(QDELETED(panel) || (cell.action && cell.action != "title" && cell.action != "frame") || !can_interact(panel.parent_storage))
		return
	if(!held_preview_item())
		panel.hover_tooltip(cell, params)
