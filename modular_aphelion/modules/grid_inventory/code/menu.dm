/datum/grid_inventory_session
	/// The open right-click menu, or null; see open_menu().
	var/atom/movable/screen/grid_inventory_menu/menu
	/// The screen object that draws the right-click menus, made at the first one.
	var/atom/movable/screen/grid_inventory_holder/menu_holder

/**
 * Opens a right-click menu at the pointer, replacing any menu already open, so a session never shows more than one.
 * Each entry is list("label" = text, "glyph" = name, "action" = a callback, or a list of entries for a submenu,
 * "checked" = bool); see /atom/movable/screen/grid_inventory_menu_row.
 *
 * The menu is drawn in the HUD style's palette, exactly as its panels are: its "border" for the 1-pixel border, its
 * "background" behind the rows, its "text" for labels and glyphs, and its "accent", at the alpha of a panel's hover
 * fill, behind the hovered row; see grid_inventory_menu_icon() and grid_inventory_menu_row_icon(). Rows are
 * GRID_INVENTORY_MENU_ROW_HEIGHT tall, 2 pixels inside the border, each a 16-pixel glyph and a label, with ▸ at the
 * right of a submenu row. The menu is as wide as its longest label needs, at GRID_INVENTORY_MENU_CHAR_WIDTH a character,
 * and at least GRID_INVENTORY_MENU_MIN_WIDTH.
 *
 * It opens with its top-left corner at the pointer, flipped left or up where it would pass the view's right or bottom
 * edge, and draws above every panel. Hovering a row fills it, and a submenu row opens its submenu beside it; see
 * hover_menu_row(). Clicking an action row closes the menu and runs the action. See close_menu() for everything else
 * that closes it.
 *
 * Arguments:
 * - entries: The menu's entries, top to bottom.
 * - at: The pointer, list(x, y), in pointer offsets.
 * - ui_style: The HUD style, as passed to storage interfaces.
 * - owner: The panel the menu belongs to, whose closing closes it, if any.
 */
/datum/grid_inventory_session/proc/open_menu(list/entries, list/at, ui_style, datum/storage_interface/grid/owner)
	close_menu()
	if(!menu_holder)
		menu_holder = new(null, viewer_hud)
	// Toggling the HUD clears the screen, so the holder rejoins it at every menu.
	viewer_client?.screen |= menu_holder
	menu = make_menu(entries, ui_style, at[1], at[2], at[1], at[2], view_to_pixels(viewer_client?.view || world.view))
	menu.owner = owner
	menu_holder.vis_contents += menu

/**
 * Closes the open right-click menu and its submenu, if one is open. Picking an action closes it, as do a press anywhere
 * but on it (see mouse_down()), its panel closing, a HUD refresh, a view change, a HUD style change and the session
 * ending.
 */
/datum/grid_inventory_session/proc/close_menu()
	if(!menu)
		return
	menu_holder.vis_contents.Cut()
	QDEL_NULL(menu)

/**
 * Returns whether an object is part of the open menu: the menu, its submenu, or a row of either.
 *
 * Arguments:
 * - object: The object pressed.
 */
/datum/grid_inventory_session/proc/menu_holds(atom/object)
	for(var/atom/movable/screen/grid_inventory_menu/open as anything in list(menu, menu?.submenu))
		if(open && (object == open || (object in open.rows)))
			return TRUE
	return FALSE

/**
 * Makes a right-click menu of some entries and returns it, not yet shown. Its top-left corner is at a point, but where
 * the menu would pass the view's right edge it is flipped left to end at another x, and where it would pass the bottom
 * it is flipped up to start at another y. As a last resort, as when it is larger than the room either way, it is kept
 * in the view.
 *
 * Arguments:
 * - entries: The menu's entries; see open_menu().
 * - ui_style: The HUD style, as passed to storage interfaces.
 * - left, top: The menu's top-left corner, in pointer offsets.
 * - flipped_right: Its right edge when flipped left.
 * - flipped_bottom: Its bottom edge when flipped up.
 * - view_size: The view's size in pixels.
 */
/datum/grid_inventory_session/proc/make_menu(list/entries, ui_style, left, top, flipped_right, flipped_bottom, list/view_size)
	var/longest = 0
	for(var/list/entry as anything in entries)
		longest = max(longest, length_char(entry["label"]))
	// 3 pixels of border and padding each side, the glyph, a 4-pixel gap and a column for the submenu arrow.
	var/width = max(GRID_INVENTORY_MENU_MIN_WIDTH, longest * GRID_INVENTORY_MENU_CHAR_WIDTH + 38)
	var/height = length(entries) * GRID_INVENTORY_MENU_ROW_HEIGHT + 6
	if(left + width - 1 > view_size[1] + 32)
		left = flipped_right - width + 1
	if(top - height + 1 < 33)
		top = flipped_bottom + height - 1
	left = clamp(left, 33, max(33, view_size[1] + 33 - width))
	top = clamp(top, min(view_size[2] + 32, height + 32), view_size[2] + 32)
	var/atom/movable/screen/grid_inventory_menu/new_menu = new
	new_menu.session = src
	new_menu.ui_style = ui_style
	new_menu.left = left
	new_menu.top = top
	new_menu.right = left + width - 1
	new_menu.bottom = top - height + 1
	new_menu.icon = grid_inventory_menu_icon(width, height, ui_style)
	// Offsets from the holder's fixed 1,1 anchor, whose first pixel is pointer offset 33.
	new_menu.pixel_x = left - 33
	new_menu.pixel_y = new_menu.bottom - 33
	var/list/palette = grid_inventory_theme(ui_style)
	for(var/index in 1 to length(entries))
		var/list/entry = entries[index]
		var/atom/movable/screen/grid_inventory_menu_row/row = new
		row.menu = new_menu
		row.label = entry["label"]
		row.glyph = entry["glyph"]
		row.action = entry["action"]
		row.checked = !!entry["checked"]
		row.left = left + 3
		row.right = new_menu.right - 3
		row.top = top - 3 - (index - 1) * GRID_INVENTORY_MENU_ROW_HEIGHT
		row.bottom = row.top - GRID_INVENTORY_MENU_ROW_HEIGHT + 1
		row.pixel_x = 3
		row.pixel_y = row.bottom - new_menu.bottom
		// The label starts 4 pixels past the glyph, on one 12-pixel line of the maptext font, as a client measures it,
		// centred on the glyph. Its box runs to the row's end, so a label a little wider than estimated still fits.
		row.maptext_x = 20
		row.maptext_y = 3
		row.maptext_width = row.right - row.left + 1 - 20
		row.maptext_height = 12
		row.maptext = "<span class='maptext' style='-dm-text-outline:0px;color:[palette["text"]]'>[html_encode(row.label)]</span>"
		row.paint()
		new_menu.rows += row
	new_menu.vis_contents += new_menu.rows
	return new_menu

/**
 * Hovers a menu row: fills it with the accent, and puts out the row hovered before in its menu. A submenu row opens its
 * submenu beside it, and any other row closes an open one, so only one submenu shows.
 *
 * Arguments:
 * - row: The row under the pointer.
 */
/datum/grid_inventory_session/proc/hover_menu_row(atom/movable/screen/grid_inventory_menu_row/row)
	var/atom/movable/screen/grid_inventory_menu/row_menu = row.menu
	for(var/atom/movable/screen/grid_inventory_menu_row/other as anything in row_menu.rows)
		if(other.hovered && other != row)
			other.hovered = FALSE
			other.paint()
	if(!row.hovered)
		row.hovered = TRUE
		row.paint()
	if(row_menu.submenu_row == row)
		return
	close_submenu(row_menu)
	if(islist(row.action))
		open_submenu(row)

/**
 * Opens a submenu row's submenu beside its row: its top-left corner 1 pixel past its menu's right edge, with its first
 * row level with the row. Where that would pass the view's edges, it is flipped to end 1 pixel before its menu's left
 * edge, or to end level with the row's bottom. It belongs to its menu's panel.
 *
 * Arguments:
 * - row: The submenu row.
 */
/datum/grid_inventory_session/proc/open_submenu(atom/movable/screen/grid_inventory_menu_row/row)
	var/atom/movable/screen/grid_inventory_menu/parent = row.menu
	var/atom/movable/screen/grid_inventory_menu/submenu = make_menu(row.action, parent.ui_style, parent.right + 1, row.top + 3, parent.left - 1, row.bottom - 3, view_to_pixels(viewer_client?.view || world.view))
	submenu.owner = parent.owner
	parent.submenu = submenu
	parent.submenu_row = row
	menu_holder.vis_contents += submenu

/**
 * Closes the submenu open beside a menu's row, if any.
 *
 * Arguments:
 * - parent: The menu.
 */
/datum/grid_inventory_session/proc/close_submenu(atom/movable/screen/grid_inventory_menu/parent)
	if(!parent.submenu)
		return
	menu_holder.vis_contents -= parent.submenu
	QDEL_NULL(parent.submenu)
	parent.submenu_row = null

/**
 * Moves a panel to a dock, or out of every dock, as its menu's Dock entries ask, and records the side for its container.
 * A pinned panel is unpinned first. While docking is Off, nothing docks, but the side is still recorded, for when docking
 * is on again.
 *
 * Arguments:
 * - panel: An open panel.
 * - side: "bottom", "left", "top_right", "bottom_right", or "never" for Don't dock, which floats it where it is and
 *   keeps it from docking; see refuses_dock().
 */
/datum/grid_inventory_session/proc/choose_dock_side(datum/storage_interface/grid/panel, side)
	if(panels[panel.parent_storage] != panel)
		return
	if(panel.pinned)
		unpin_panel(panel)
	memory.set_dock_side(panel.parent_storage.parent, side)
	if(side == "never" || default_side == "none")
		undock(panel)
		layout_dock()
		return
	var/list/target = dock_list(side)
	dock_panel(panel, target.Find(panel) || length(target) + 1, side)

/**
 * Opens this panel's menu at the pointer, as a right-click on its title bar, border or a header button does: Pin, or
 * Unpin when pinned; Dock, whose submenu offers Bottom, Left, Top right, Bottom right and Don't dock, with the panel's
 * docked side checked, or Don't dock when its container is recorded "never", so a merely floating panel checks nothing;
 * and Close.
 *
 * Arguments:
 * - params: The right-click's mouse parameters, which place the menu.
 */
/datum/storage_interface/grid/proc/open_panel_menu(params)
	var/datum/grid_inventory_session/session = viewer.grid_inventory
	var/list/pointer = grid_inventory_pointer(params)
	if(!session || !pointer)
		return
	var/side = session.dock_side_of(src) || (session.refuses_dock(src) ? "never" : null)
	var/list/dock_entries = list()
	for(var/list/choice as anything in list(list("Bottom", "bottom"), list("Left", "left"), list("Top right", "top_right"), list("Bottom right", "bottom_right"), list("Don't dock", "never")))
		dock_entries += list(list(
			"label" = choice[1],
			"action" = CALLBACK(session, TYPE_PROC_REF(/datum/grid_inventory_session, choose_dock_side), src, choice[2]),
			"checked" = side == choice[2],
		))
	var/datum/callback/pin_action = pinned ? CALLBACK(session, TYPE_PROC_REF(/datum/grid_inventory_session, unpin_panel), src) : CALLBACK(session, TYPE_PROC_REF(/datum/grid_inventory_session, pin_panel), src)
	session.open_menu(list(
		list("label" = pinned ? "Unpin" : "Pin", "glyph" = "pin", "action" = pin_action),
		list("label" = "Dock", "glyph" = "gear", "action" = dock_entries),
		list("label" = "Close", "glyph" = "close", "action" = CALLBACK(parent_storage, TYPE_PROC_REF(/datum/storage, hide_contents), viewer)),
	), pointer, ui_style, src)

/**
 * Opens the menu of an item in this panel at the pointer, as a right-click on its cell does: Put in hand; Open storage,
 * or Close storage while its panel is open, for a container; Examine; and Point. Each entry checks the item again when
 * picked, so one changed or gone meanwhile fails safely.
 *
 * Arguments:
 * - item: The item right-clicked.
 * - params: The right-click's mouse parameters, which place the menu.
 */
/datum/storage_interface/grid/proc/open_item_menu(obj/item/item, params)
	var/datum/grid_inventory_session/session = viewer.grid_inventory
	var/list/pointer = grid_inventory_pointer(params)
	if(!session || !pointer)
		return
	var/datum/weakref/item_ref = WEAKREF(item)
	var/list/entries = list(list("label" = "Put in hand", "glyph" = "hand", "action" = CALLBACK(src, PROC_REF(take_to_hand), item_ref)))
	if(item.atom_storage)
		var/open = !!session.panels[item.atom_storage]
		entries += list(list("label" = open ? "Close storage" : "Open storage", "glyph" = "open", "action" = CALLBACK(src, PROC_REF(toggle_item_storage), item_ref, !open)))
	entries += list(
		list("label" = "Examine", "glyph" = "eye", "action" = CALLBACK(src, PROC_REF(examine_item), item_ref)),
		list("label" = "Point", "glyph" = "point", "action" = CALLBACK(src, PROC_REF(point_at_item), item_ref)),
	)
	session.open_menu(entries, pointer, ui_style, src)

/**
 * Takes an item from this panel's storage into the viewer's hands, as a plain click picks it up. With the active hand
 * empty, it is that pickup, attempt_pickup(), heavy gravity's delay and the pickup animation included. With only the
 * other hand free, the item goes there the same way: after the same delay, which the viewer must stand still through,
 * with the same animation and pickup hooks. With both hands full, it tells the viewer so and moves nothing.
 *
 * Nothing happens once the item has left the storage, or the viewer can no longer reach it, or for an item a click never
 * picks up. An item no hand can hold goes back into the storage.
 *
 * Arguments:
 * - item_ref: A weak reference to the item.
 */
/datum/storage_interface/grid/proc/take_to_hand(datum/weakref/item_ref)
	var/obj/item/item = item_ref.resolve()
	if(!item || !can_interact() || item.loc != parent_storage.real_location || !(item.interaction_flags_item & INTERACT_ITEM_ATTACK_HAND_PICKUP))
		return
	if(!viewer.get_active_held_item())
		item.attempt_pickup(viewer)
		return
	if(!length(viewer.get_empty_held_indexes()))
		viewer.balloon_alert(viewer, "your hands are full")
		return
	// The same wait heavy gravity puts on a click's pickup; see /obj/item/proc/attempt_pickup().
	var/gravity = viewer.has_gravity()
	if(gravity > STANDARD_GRAVITY)
		to_chat(viewer, span_notice("You start picking up [item]..."))
		if(!do_after(viewer, 30 * min(3, gravity - STANDARD_GRAVITY), item))
			return
		if(QDELETED(src) || QDELETED(item) || !can_interact() || item.loc != parent_storage.real_location || !length(viewer.get_empty_held_indexes()))
			return
	var/datum/storage/storage = parent_storage
	var/turf/storage_turf = isturf(viewer.loc) ? get_turf(item) : null
	if(!storage.remove_single(viewer, item, viewer, silent = TRUE) || QDELETED(item))
		return
	if(storage_turf)
		item.do_pickup_animation(viewer, storage_turf)
	item.pickup(viewer)
	item.add_fingerprint(viewer)
	if(!viewer.put_in_hands(item) && !QDELETED(item))
		storage.attempt_insert(item, viewer, messages = FALSE)

/**
 * Opens or closes a container's storage as its menu entry says, as a right-click did before the menu. Nothing happens
 * once the container has left this panel's storage, or the viewer can no longer reach it.
 *
 * Arguments:
 * - item_ref: A weak reference to the container.
 * - opening: Whether to open it, or else close it.
 */
/datum/storage_interface/grid/proc/toggle_item_storage(datum/weakref/item_ref, opening)
	var/obj/item/item = item_ref.resolve()
	if(!item?.atom_storage || !can_interact() || item.loc != parent_storage.real_location)
		return
	if(opening)
		open_container(item)
	else
		item.atom_storage.hide_contents(viewer)

/**
 * Examines an item as the examine verb does, at once rather than through the verb's queue.
 *
 * Arguments:
 * - item_ref: A weak reference to the item.
 */
/datum/storage_interface/grid/proc/examine_item(datum/weakref/item_ref)
	var/obj/item/item = item_ref.resolve()
	if(item)
		viewer.run_examinate(item)

/**
 * Points at an item as the point verb does; see grid_inventory_point().
 *
 * Arguments:
 * - item_ref: A weak reference to the item.
 */
/datum/storage_interface/grid/proc/point_at_item(datum/weakref/item_ref)
	var/obj/item/item = item_ref.resolve()
	if(item)
		grid_inventory_point(viewer, item)

/**
 * Points a mob at an item as the point verb does, message and all, at once rather than through the verb's queue. tg's
 * point_at() shows its thought bubble only for the mob's direct contents, and points at anything else's turf, which for
 * an item nested on the mob is the mob's own tile. So an item nested anywhere in the mob's contents gets the verb's
 * message and, as a direct one would, the bubble while the mob stands on a turf. Anything else goes through the verb's
 * own steps.
 *
 * Arguments:
 * - pointer: The mob pointing.
 * - item: The item pointed at.
 */
/proc/grid_inventory_point(mob/pointer, obj/item/item)
	if(item.loc == pointer || !(item in pointer.get_all_contents()))
		pointer._pointed(item)
		return
	pointer.log_message("points at [item]", LOG_EMOTE)
	pointer.visible_message(span_infoplain("[span_name("[pointer]")] points at [item]."), span_notice("You point at [item]."))
	if(isturf(pointer.loc))
		pointer.create_point_bubble(item)

/// A right-click menu: rows of a glyph and a label on a bordered background, in a panel's palette; see
/// /datum/grid_inventory_session/proc/open_menu().
/atom/movable/screen/grid_inventory_menu
	plane = ABOVE_HUD_PLANE
	// Above every panel and landing marker.
	layer = 1001
	mouse_opacity = MOUSE_OPACITY_OPAQUE
	/// The session showing the menu.
	var/datum/grid_inventory_session/session
	/// The panel the menu belongs to, whose closing closes it, or null.
	var/datum/storage_interface/grid/owner
	/// The HUD style it is drawn in, as passed to storage interfaces.
	var/ui_style
	/// The menu's rows, top to bottom.
	var/list/rows = list()
	/// The submenu open beside one of the rows, or null.
	var/atom/movable/screen/grid_inventory_menu/submenu
	/// The row whose submenu is open, or null.
	var/atom/movable/screen/grid_inventory_menu_row/submenu_row
	/// The leftmost pointer offset the menu covers.
	var/left
	/// The lowest pointer offset the menu covers.
	var/bottom
	/// The rightmost pointer offset the menu covers.
	var/right
	/// The highest pointer offset the menu covers.
	var/top

/atom/movable/screen/grid_inventory_menu/Destroy()
	QDEL_NULL(submenu)
	vis_contents.Cut()
	QDEL_LIST(rows)
	submenu_row = null
	owner = null
	session = null
	return ..()

/// One row of a right-click menu: a glyph and a label, filled with the accent while hovered.
/atom/movable/screen/grid_inventory_menu_row
	plane = ABOVE_HUD_PLANE
	layer = 1002
	mouse_opacity = MOUSE_OPACITY_OPAQUE
	/// The menu the row is in.
	var/atom/movable/screen/grid_inventory_menu/menu
	/// The row's label.
	var/label
	/// The name of the row's glyph, such as "pin"; see grid_inventory_menu_glyph_icon().
	var/glyph
	/// What picking the row does: a callback to run, or a list of entries for its submenu.
	var/action
	/// Whether the row shows a check mark, as the current choice.
	var/checked = FALSE
	/// Whether the pointer is over the row.
	var/hovered = FALSE
	/// The leftmost pointer offset the row covers.
	var/left
	/// The lowest pointer offset the row covers.
	var/bottom
	/// The rightmost pointer offset the row covers.
	var/right
	/// The highest pointer offset the row covers.
	var/top

/atom/movable/screen/grid_inventory_menu_row/Destroy()
	menu = null
	action = null
	return ..()

/**
 * Paints the row for its state: its glyph, its check mark, its submenu arrow and, while hovered, the accent fill; see
 * grid_inventory_menu_row_icon().
 */
/atom/movable/screen/grid_inventory_menu_row/proc/paint()
	icon = grid_inventory_menu_row_icon(right - left + 1, menu.ui_style, glyph, hovered, checked, islist(action))

/atom/movable/screen/grid_inventory_menu_row/MouseEntered(location, control, params)
	if(usr == menu?.session?.viewer)
		menu.session.hover_menu_row(src)

/atom/movable/screen/grid_inventory_menu_row/MouseExited()
	// A row whose submenu is open stays lit while the pointer is on the submenu.
	if(usr == menu?.session?.viewer && hovered && menu.submenu_row != src)
		hovered = FALSE
		paint()

/atom/movable/screen/grid_inventory_menu_row/Click(location, control, params)
	var/datum/grid_inventory_session/session = menu?.session
	if(!session || usr != session.viewer || LAZYACCESS(params2list(params), BUTTON) != LEFT_CLICK)
		return
	if(islist(action))
		session.hover_menu_row(src)
		return
	var/datum/callback/chosen = action
	session.close_menu()
	// An action can wait out a do_after, as Put in hand does under heavy gravity, so never in Click.
	chosen?.InvokeAsync()
