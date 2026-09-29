/// Compact native panel; every placement belongs to its original storage owner.
/datum/storage_interface/grid
	var/mob/viewer
	var/datum/storage/grid
	var/ui_style
	var/list/palette
	var/list/grid_cells = list()
	var/list/item_displays = list()
	var/columns = 7
	var/rows = 3
	var/header_height = 24
	/// Measure only when the title or available width changes, never during a drag.
	var/title_measurement_key
	/// The measurement of title_measurement_key this panel shows, as GLOB.grid_inventory_titles holds it, or null until
	/// one exists. It outlives the shared cache dropping that entry; see update_title().
	var/list/title_measurement
	/// The title is cut to fit its header, so the title bar's tooltip shows the full name.
	var/title_cut = FALSE
	var/overflow_page = 0
	var/position_x
	var/position_y
	var/z_order = 1
	/// The z_order apply_layers() last layered the panel's elements at, or null before the first time; see raise_panel().
	var/layered_z_order
	var/atom/movable/screen/grid_inventory_holder/holder
	var/atom/movable/screen/grid_inventory/frame
	var/atom/movable/screen/grid_inventory/titlebar
	var/atom/movable/screen/grid_inventory/close_button
	var/atom/movable/screen/grid_inventory/page_button
	var/atom/movable/screen/grid_inventory/sort_button
	var/atom/movable/screen/grid_inventory_art/preview_display
	/// The fill painted on each filled cell; see paint_cells(). Cells showing their normal icon are left out.
	var/list/cell_fills = list()
	/// The stoppable timer that shows tooltip_item's tooltip after the viewer's tooltip delay.
	var/tooltip_timer
	/// The hovered item whose tooltip is pending or shown. Moving between its cells keeps the tooltip.
	var/obj/item/tooltip_item
	/// A completed pickup can be reversed by the client's native double-click event.
	var/datum/weakref/clicked_item_ref
	var/datum/grid_placement/clicked_placement
	var/clicked_x
	var/clicked_y
	var/clicked_page
	var/clicked_columns
	var/clicked_rows
	/// The clicked container's panel was open, so a double-click closes it instead of opening it.
	var/clicked_panel_open = FALSE
	var/click_opened = FALSE
	var/suppress_click = FALSE

/datum/storage_interface/grid/New(new_style, datum/storage/storage, mob/user)
	// This interface supplies its own chrome instead of constructing the legacy storage frame.
	parent_storage = storage
	viewer = user
	storage.ensure_grid()
	grid = storage
	frame = new(null, user.hud_used)
	titlebar = new(null, user.hud_used)
	close_button = new(null, user.hud_used)
	page_button = new(null, user.hud_used)
	sort_button = new(null, user.hud_used)
	for(var/atom/movable/screen/grid_inventory/element as anything in list(frame, titlebar, close_button, page_button, sort_button))
		element.interface = src
	frame.action = "frame"
	titlebar.action = "title"
	close_button.action = "close"
	close_button.name = "Close container"
	page_button.action = "page"
	page_button.name = "Next page"
	sort_button.action = "sort"
	sort_button.name = "Auto-sort"
	preview_display = new(null, user.hud_used)
	preview_display.alpha = 0
	// Screen objects ignore pixel offsets, but visual contents apply them. The holder stays put
	// on the screen, the frame's offsets place the panel, and everything else is drawn from the frame.
	holder = new(null, user.hud_used)
	holder.vis_contents += frame
	frame.vis_contents += list(titlebar, close_button, page_button, sort_button, preview_display)
	update_ui_style(new_style)

/datum/storage_interface/grid/uses_item_proxies()
	return TRUE

/// Only the holder joins the client's screen, so a drag updates one object: the frame.
/datum/storage_interface/grid/list_ui_elements(initializing = FALSE)
	return list(holder)

/datum/storage_interface/grid/Destroy()
	cancel_click()
	cancel_tooltip()
	cell_fills.Cut()
	QDEL_LIST(grid_cells)
	QDEL_LIST_ASSOC_VAL(item_displays)
	QDEL_NULL(holder)
	QDEL_NULL(frame)
	QDEL_NULL(titlebar)
	QDEL_NULL(close_button)
	QDEL_NULL(page_button)
	QDEL_NULL(sort_button)
	QDEL_NULL(preview_display)
	viewer = null
	grid = null
	return ..()

/**
 * Returns the panel's width in grid columns: its grid's own, or GRID_INVENTORY_MIN_PANEL_COLUMNS for a narrower grid,
 * which sits centred in the panel; see grid_offset_x().
 */
/datum/storage_interface/grid/proc/panel_columns()
	return max(columns, GRID_INVENTORY_MIN_PANEL_COLUMNS)

/**
 * Returns how far right of the panel's left inset the grid sits, in pixels: half the width of the columns a narrow grid
 * lacks, so it is centred. Cells, item art, previews and the frame's grid lines all add it.
 */
/datum/storage_interface/grid/proc/grid_offset_x()
	return (panel_columns() - columns) * 12

/datum/storage_interface/grid/proc/panel_width()
	return panel_columns() * 24 + 8

/datum/storage_interface/grid/proc/panel_height()
	return rows * 24 + 8 + header_height

/**
 * Returns whether the viewer can use this panel: through its session, or through its storage without one.
 *
 * Arguments:
 * - access: A pointer event's access memo, or null to check reach afresh; see grid_inventory_can_reach().
 */
/datum/storage_interface/grid/proc/can_interact(alist/access)
	if(!viewer || QDELETED(parent_storage))
		return FALSE
	if(viewer.grid_inventory)
		return viewer.grid_inventory.can_interact(parent_storage, access)
	return grid?.can_grid_interact(viewer)

/datum/storage_interface/grid/proc/get_placement(obj/item/item)
	return grid.placements[item]

/**
 * Sizes the panel to its storage's fixed grid, plus a take-only row when anything overflows.
 */
/datum/storage_interface/grid/proc/fit_grid_size()
	columns = grid.grid_width
	rows = grid.grid_height + !!length(grid.overflow)

/datum/storage_interface/grid/update_position(screen_start_x, screen_pixel_x, screen_start_y, screen_pixel_y, unused_columns, unused_rows, mob/user_looking, atom/real_location, list/datum/numbered_display/numbered_contents)
	if(isnull(position_x))
		// Start at the existing storage HUD anchor; later refreshes preserve dragged positions.
		position_x = screen_start_x * 32 + screen_pixel_x
		position_y = screen_start_y * 32 + screen_pixel_y
	fit_grid_size()
	overflow_page =min(overflow_page, max(0, ceil(length(grid.overflow) / columns) - 1))
	var/list/visible_items = grid.placements.Copy()
	for(var/index in overflow_page * columns + 1 to min(length(grid.overflow), (overflow_page + 1) * columns))
		visible_items[grid.overflow[index]] = null
	// Removing the first-clicked item must not destroy or move the second click's target.
	if(clicked_item_ref?.resolve() && clicked_page == overflow_page)
		rows = max(rows, clicked_rows)
	while(length(grid_cells) > columns * rows)
		var/atom/movable/screen/grid_inventory/old_cell = grid_cells[length(grid_cells)]
		grid_cells -= old_cell
		frame.vis_contents -= old_cell
		qdel(old_cell)
	while(length(grid_cells) < columns * rows)
		var/atom/movable/screen/grid_inventory/cell = new(null, viewer.hud_used)
		cell.interface = src
		grid_cells += cell
		frame.vis_contents += cell
	// Every cell is repainted to its normal icon below.
	cell_fills.Cut()
	var/plain_icon = grid_inventory_cell_icon(null)
	var/take_only_icon = grid_inventory_cell_icon("#ba8055")
	for(var/index in 1 to length(grid_cells))
		var/atom/movable/screen/grid_inventory/cell = grid_cells[index]
		cell.cell_x = (index - 1) % columns + 1
		cell.cell_y = round((index - 1) / columns) + 1
		cell.take_only = cell.cell_y > grid.grid_height || index > grid.grid_capacity
		cell.item = null
		if(cell.cell_y > grid.grid_height)
			var/overflow_index = overflow_page * columns + cell.cell_x
			if(overflow_index <= length(grid.overflow))
				cell.item = grid.overflow[overflow_index]
		else if(!cell.take_only)
			cell.item = grid.occupancy[index]
		cell.name = cell.item ? cell.item.name : "Empty grid cell"
		cell.icon = cell.take_only ? take_only_icon : plain_icon
	for(var/obj/item/item as anything in item_displays.Copy())
		if(!(item in visible_items) || QDELETED(item))
			var/atom/movable/screen/grid_inventory_art/old = item_displays[item]
			item_displays -= item
			frame.vis_contents -= old.plate
			frame.vis_contents -= old
			qdel(old)
	for(var/obj/item/item as anything in visible_items)
		var/atom/movable/screen/grid_inventory_art/display = item_displays[item]
		if(!display)
			display = new(null, viewer.hud_used)
			display.interface = src
			display.bind(item)
			display.plate = new(null, viewer.hud_used)
			item_displays[item] = display
			frame.vis_contents += list(display.plate, display)
		display.render(get_placement(item))
	assign_drag_ghosts()
	page_button.alpha = length(grid.overflow) > columns ? 255 : 0
	page_button.mouse_opacity = page_button.alpha ? MOUSE_OPACITY_OPAQUE : MOUSE_OPACITY_TRANSPARENT
	// Grids narrower than three columns leave that header room to their title.
	sort_button.alpha = columns >= 3 ? 255 : 0
	sort_button.mouse_opacity = sort_button.alpha ? MOUSE_OPACITY_OPAQUE : MOUSE_OPACITY_TRANSPARENT
	paint_sort_button()
	update_title()
	viewer.grid_inventory?.check_dock_size(src)
	reposition()
	if(viewer.grid_inventory)
		addtimer(CALLBACK(viewer.grid_inventory, TYPE_PROC_REF(/datum/grid_inventory_session, refresh_hover)), 0, TIMER_UNIQUE)

/**
 * Returns the zoom this panel's drag ghosts are drawn at: its viewer's map zoom, or 1 without a session; see
 * /datum/grid_inventory_session/var/map_zoom.
 */
/datum/storage_interface/grid/proc/ghost_zoom()
	return viewer.grid_inventory?.map_zoom || 1

/**
 * Gives the title bar, and every cell of a placed item, drag ghosts at the viewer's map zoom now, after it changed. Each
 * item display drops the ghosts it kept at the old zoom. See /datum/grid_inventory_session/proc/update_map_zoom().
 */
/datum/storage_interface/grid/proc/refresh_drag_ghosts()
	titlebar.mouse_drag_pointer = grid_inventory_panel_ghost_icon(panel_width(), panel_height(), header_height, ghost_zoom())
	titlebar.mouse_drop_pointer = titlebar.mouse_drag_pointer
	for(var/item, display_entry in item_displays)
		var/atom/movable/screen/grid_inventory_art/display = display_entry
		display.drag_ghosts = null
	assign_drag_ghosts()

/**
 * Gives each cell of a placed item that item's drag ghost, held by that cell, as its drag and drop pointers, and every
 * other cell neither. The client draws an item drag as the ghost of the pressed cell, over a drop zone such as a mob
 * too. Take-only cells cannot be dragged. See /atom/movable/screen/grid_inventory_art/proc/get_drag_ghost().
 *
 * A cell's pointers are written only when either differs from its ghost, since most refreshes change none.
 */
/datum/storage_interface/grid/proc/assign_drag_ghosts()
	var/list/placements = grid.placements
	for(var/atom/movable/screen/grid_inventory/cell as anything in grid_cells)
		var/atom/movable/screen/grid_inventory_art/display = cell.take_only ? null : item_displays[cell.item]
		var/datum/grid_placement/placement = display && placements[cell.item]
		var/pointer = placement && display.get_drag_ghost(cell.cell_x - placement.x, cell.cell_y - placement.y) || initial(cell.mouse_drag_pointer)
		if(cell.mouse_drag_pointer != pointer || cell.mouse_drop_pointer != pointer)
			cell.mouse_drag_pointer = pointer
			cell.mouse_drop_pointer = pointer

/// Titles measured on a client, keyed "[title]|[width]": list(the text to show, one line's height in pixels). It keeps
/// only the newest GRID_INVENTORY_TITLE_CACHE_SIZE; see measure_title().
GLOBAL_LIST_EMPTY(grid_inventory_titles)

/**
 * Shows the panel's title on one line of its fixed header, cut with "…" when it is too wide; see measure_title().
 *
 * Each title and width is measured once, on a client, and every panel shares the result. Until then the full title
 * shows, clipped to one line of the default height. A client's round trip must not block input, so measuring is
 * asynchronous, and it happens only when the title or available width changes, never during a drag. A panel keeps
 * showing its title's measurement after the shared cache drops it.
 */
/datum/storage_interface/grid/proc/update_title()
	var/title = capitalize(parent_storage.parent.name)
	titlebar.name = parent_storage.parent.name
	titlebar.maptext_width = panel_width() - 30 - (sort_button.alpha ? 18 : 0) - (page_button.alpha ? 16 : 0)
	var/key = "[title]|[titlebar.maptext_width]"
	var/list/measured = GLOB.grid_inventory_titles[key]
	if(!measured && title_measurement_key == key)
		measured = title_measurement
	title_measurement = measured
	title_cut = measured ? measured[1] != title : FALSE
	// 14 pixels hold one line of the maptext font until a client measures it.
	show_title(measured ? measured[1] : title, measured ? measured[2] : 14)
	if(title_measurement_key == key)
		return
	title_measurement_key = key
	if(!measured && viewer.client)
		INVOKE_ASYNC(src, PROC_REF(measure_title), key, title, titlebar.maptext_width)

/**
 * Measures a title on the viewer's client, cuts it to fit when it is too wide, and shows and caches the result for
 * every panel. Storing it trims the cache to its newest GRID_INVENTORY_TITLE_CACHE_SIZE titles; see
 * grid_inventory_trim_cache().
 *
 * The full title is measured once. A title too wide is cut by grid_inventory_truncate_title(). Characters differ in
 * width, so the cut is measured again and shortened a character at a time while it is still too wide, for at most
 * three measurements in all. It sleeps on each client round trip.
 *
 * Arguments:
 * - key: The title's measurement key. A rename, resize or close while measuring abandons it.
 * - title: The full title.
 * - width: The width the title must fit, in pixels.
 */
/datum/storage_interface/grid/proc/measure_title(key, title, width)
	var/list/size = measure_title_text(title)
	if(QDELETED(src) || title_measurement_key != key || !size)
		return
	var/shown = title
	if(size[1] > width)
		shown = grid_inventory_truncate_title(title, width, size[1])
		for(var/attempt in 1 to 2)
			var/list/cut_size = measure_title_text(shown)
			if(QDELETED(src) || title_measurement_key != key || !cut_size)
				return
			if(cut_size[1] <= width || length_char(shown) <= 2)
				break
			shown = "[trim_right(copytext_char(shown, 1, length_char(shown) - 1))]…"
	title_measurement = list(shown, size[2])
	GLOB.grid_inventory_titles[key] = title_measurement
	grid_inventory_trim_cache(GLOB.grid_inventory_titles, GRID_INVENTORY_TITLE_CACHE_SIZE)
	title_cut = shown != title
	show_title(shown, size[2])

/**
 * Returns a title's size on one line of the title bar, measured on the viewer's client, as list(width, height) in
 * pixels, or null when there is no client to measure it. It sleeps for the client's round trip.
 *
 * Arguments:
 * - text: The title, or a cut of it.
 */
/datum/storage_interface/grid/proc/measure_title_text(text)
	// With no width limit, the client measures one unwrapped line.
	var/measurement = viewer.client?.MeasureText(title_maptext(text))
	if(!measurement)
		return null
	var/split = findtext(measurement, "x")
	var/text_width = text2num(copytext(measurement, 1, split))
	var/text_height = text2num(copytext(measurement, split + 1))
	return text_width && text_height ? list(text_width, text_height) : null

/**
 * Returns a title as title bar maptext: plain text in the theme's colour, without the usual black outline.
 *
 * Arguments:
 * - text: The title, or a cut of it.
 */
/datum/storage_interface/grid/proc/title_maptext(text)
	return "<span class='maptext' style='-dm-text-outline:0px;color:[palette["text"]]'>[html_encode(text)]</span>"

/**
 * Shows a title on the title bar's single line, centred in the header. The maptext is one line high, so any wrapped
 * overflow is clipped.
 *
 * Arguments:
 * - text: The title, or a cut of it.
 * - line_height: The height of one line of the maptext font, in pixels.
 */
/datum/storage_interface/grid/proc/show_title(text, line_height)
	titlebar.maptext = title_maptext(text)
	titlebar.maptext_height = line_height
	titlebar.maptext_y = round((header_height - 1 - line_height) / 2)

/**
 * Returns a panel title cut to one line: unchanged when it fits, otherwise cut at the end, without trailing spaces,
 * and ended with "…".
 *
 * The cut keeps max(1, floor(length * available_width / measured_width) - 2) characters, so even a very narrow panel
 * shows at least one. The caller measures the result again, since characters differ in width.
 *
 * Arguments:
 * - title: The full title.
 * - available_width: The width the title may take, in pixels.
 * - measured_width: The full title's measured width, in pixels. 0 when unmeasured, which keeps the title.
 */
/proc/grid_inventory_truncate_title(title, available_width, measured_width)
	if(measured_width <= available_width)
		return title
	var/keep = max(1, floor(length_char(title) * available_width / measured_width) - 2)
	return "[trim_right(copytext_char(title, 1, keep + 1))]…"

/**
 * Moves the panel to a position kept inside the view. Only the frame changes, and only when it is not there already.
 *
 * Arguments:
 * - x, y: The new position; the first screen tile's bottom-left corner is 32,32.
 * - animated: Whether the frame glides there over a decisecond instead of jumping. The position changes at once.
 * - view_size: The view's size in pixels, from view_to_pixels(), if the caller has it.
 */
/datum/storage_interface/grid/proc/move_panel(x, y, animated = FALSE, list/view_size)
	view_size ||= view_to_pixels(viewer.client?.view || world.view)
	position_x = clamp(round(x), 32, max(32, view_size[1] + 32 - panel_width()))
	position_y = clamp(round(y), 32, max(32, view_size[2] + 32 - panel_height()))
	// Offsets from the holder's fixed 1,1 anchor, which is position 32,32.
	var/frame_x = position_x - 32
	var/frame_y = position_y - 32
	if(frame.pixel_x == frame_x && frame.pixel_y == frame_y)
		return
	if(animated)
		animate(frame, pixel_x = frame_x, pixel_y = frame_y, time = 1)
	else
		frame.pixel_x = frame_x
		frame.pixel_y = frame_y

/// Lays the panel out at its position, kept inside the view. Moving the panel changes only the frame.
/datum/storage_interface/grid/proc/reposition()
	if(isnull(position_x))
		return
	move_panel(position_x, position_y)
	frame.icon = grid_inventory_panel_icon(panel_columns(), columns, rows, ui_style, header_height)
	var/header_bottom = rows * 24 + 7
	titlebar.pixel_x = 4
	titlebar.pixel_y = header_bottom
	titlebar.icon = grid_inventory_title_icon(panel_width() - 28, ui_style, header_height - 1)
	// Cached per size and zoom, so the pointer only changes when one of them does.
	titlebar.mouse_drag_pointer = grid_inventory_panel_ghost_icon(panel_width(), panel_height(), header_height, ghost_zoom())
	// A carbon mob is a drop zone, where DreamSeeker shows the drop pointer instead.
	titlebar.mouse_drop_pointer = titlebar.mouse_drag_pointer
	titlebar.maptext_x = 2
	var/button_y = header_bottom + round((header_height - 1 - 16) / 2)
	close_button.pixel_x = panel_width() - 21
	close_button.pixel_y = button_y
	sort_button.pixel_x = panel_width() - 39
	sort_button.pixel_y = button_y
	page_button.pixel_x = panel_width() - (sort_button.alpha ? 57 : 39)
	page_button.pixel_y = button_y
	var/grid_left = 4 + grid_offset_x()
	for(var/atom/movable/screen/grid_inventory/cell as anything in grid_cells)
		cell.pixel_x = grid_left + (cell.cell_x - 1) * 24
		cell.pixel_y = 4 + (cell.cell_y - 1) * 24
	for(var/obj/item/item as anything in item_displays)
		var/datum/grid_placement/placement = get_placement(item)
		var/cell_x = placement ? placement.x : (grid.overflow.Find(item) - 1) % columns + 1
		var/cell_y = placement ? placement.y : grid.grid_height + 1
		var/atom/movable/screen/grid_inventory_art/display = item_displays[item]
		display.pixel_x = grid_left + (cell_x - 1) * 24
		display.pixel_y = 4 + (cell_y - 1) * 24
		// A take-only item shows in one cell, so its plate covers that one.
		display.plate.icon = grid_inventory_plate_icon(placement ? placement.width : 1, placement ? placement.height : 1, ui_style)
		display.plate.pixel_x = display.pixel_x
		display.plate.pixel_y = display.pixel_y
	apply_layers()
	clear_preview()
	cancel_tooltip()

/**
 * Raises the panel above its session's other panels: it goes to the end of the session's panel order, which is the
 * z-order, and every panel is numbered by its place in it. Only a panel whose number changed, or that was never layered
 * at its number, is layered again; see apply_layers().
 */
/datum/storage_interface/grid/proc/raise_panel()
	var/datum/grid_inventory_session/session = viewer.grid_inventory
	if(!session)
		return
	// Reorder the small panel list and renumber layers; never accumulate an unbounded z index.
	session.panels -= parent_storage
	session.panels[parent_storage] = src
	var/index = 0
	for(var/storage, panel_entry in session.panels)
		var/datum/storage_interface/grid/panel = panel_entry
		if(panel.layered_z_order != ++index)
			panel.z_order = index
			panel.apply_layers()

/**
 * Layers the panel's elements above its z_order's base layer: plates half a layer above the frame, below the cells,
 * so the cells' translucent fills tint them; then the title bar and cells, the buttons and item art, and the preview on
 * top.
 */
/datum/storage_interface/grid/proc/apply_layers()
	layered_z_order = z_order
	var/base_layer = z_order * 10
	frame.layer = base_layer
	titlebar.layer = base_layer + 1
	close_button.layer = base_layer + 2
	page_button.layer = base_layer + 2
	sort_button.layer = base_layer + 2
	for(var/atom/movable/screen/grid_inventory/cell as anything in grid_cells)
		cell.layer = base_layer + 1
	for(var/obj/item/item as anything in item_displays)
		var/atom/movable/screen/grid_inventory_art/display = item_displays[item]
		display.plate.layer = base_layer + 0.5
		display.layer = base_layer + 2
	preview_display.layer = base_layer + 3

/datum/storage_interface/grid/proc/update_ui_style(new_style)
	ui_style = new_style
	palette = grid_inventory_theme(new_style)
	close_button.icon = grid_inventory_close_icon(ui_style)
	paint_sort_button()
	page_button.icon = grid_inventory_tooltip_icon(16, 16, ui_style)
	page_button.maptext = MAPTEXT("<center><span style='color:[palette["text"]]'>&gt;</span></center>")
	update_title()
	reposition()

/**
 * Paints the Sort button for its grid. On storage that sorts itself, it reads "Auto-sort: on" or "Auto-sort: off", lit
 * while auto-sort is on, and toggles it. Elsewhere it reads "Organize", unlit, and organizes; see
 * /datum/storage/var/grid_autosort_default.
 */
/datum/storage_interface/grid/proc/paint_sort_button()
	var/autosorting = grid.grid_autosort_default && grid.grid_autosort
	sort_button.icon = grid_inventory_sort_icon(ui_style, autosorting)
	if(grid.grid_autosort_default)
		sort_button.name = autosorting ? "Auto-sort: on" : "Auto-sort: off"
	else
		sort_button.name = "Organize"

/**
 * Paints this panel's cells to a set of fills, assigning an icon only to a cell whose fill changes. Assigning cell icons
 * is the costly part of hovering, so every hover, preview and highlight paints through here.
 *
 * Arguments:
 * - fills: The fill colour of every cell to fill, keyed by cell. Any other cell takes its normal icon.
 */
/datum/storage_interface/grid/proc/paint_cells(list/fills)
	if(!length(fills) && !length(cell_fills))
		return
	for(var/atom/movable/screen/grid_inventory/cell as anything in grid_cells)
		var/fill = fills[cell]
		if(fill == cell_fills[cell])
			continue
		if(fill)
			cell.icon = grid_inventory_cell_icon(fill, filled = TRUE)
			cell_fills[cell] = fill
		else
			cell.icon = grid_inventory_cell_icon(cell.take_only ? "#ba8055" : null)
			cell_fills -= cell

/**
 * Hides this panel's preview and clears its cell fills. If the session's hover is over this panel, its next update
 * recomputes the preview.
 */
/datum/storage_interface/grid/proc/clear_preview()
	preview_display.alpha = 0
	var/datum/grid_inventory_session/session = viewer.grid_inventory
	if(session?.hover_cell?.interface == src)
		session.preview_key = null
	paint_cells(list())

/**
 * Adds a plain hover's fills: the whole footprint of the item under the pointer, including rotated items.
 *
 * Arguments:
 * - target: The cell under the pointer.
 * - fills: This panel's fills being composed for paint_cells().
 */
/datum/storage_interface/grid/proc/show_hover(atom/movable/screen/grid_inventory/target, list/fills)
	if(!target.item)
		return
	for(var/atom/movable/screen/grid_inventory/cell as anything in grid_cells)
		if(cell.item == target.item)
			fills[cell] = "#ffffff30"

/**
 * Previews an item dropped on a cell, title or frame. It fills the cells the item would take green, or red when it
 * cannot go there, and draws a translucent copy at the landing spot. Over a container, or the title or frame, it fills
 * the container's cells instead. An insertion into an auto-sorted grid fills the whole grid.
 *
 * Arguments:
 * - item: The dragged or held item.
 * - target: The cell, title or frame under the pointer.
 * - rotation: The item's clockwise quarter turns.
 * - fills: This panel's fills being composed for paint_cells(). A caller that only wants the copy may leave it out.
 * - access: The pointer event's access memo, or null to check reach afresh; see grid_inventory_can_reach().
 */
/datum/storage_interface/grid/proc/preview_item(obj/item/item, atom/movable/screen/grid_inventory/target, rotation, list/fills = list(), alist/access)
	if(QDELETED(item))
		preview_display.alpha = 0
		return
	var/datum/grid_inventory_session/session = viewer.grid_inventory
	var/datum/storage/automatic = automatic_destination(target, item)
	// An auto-sorted grid chooses the position itself, so an insertion lights up the whole grid.
	var/sorted_insert = !automatic && grid.grid_autosort && item.loc != parent_storage.real_location
	var/list/size = grid.get_item_footprint(item)
	var/width = size[rotation % 2 ? 2 : 1]
	var/height = size[rotation % 2 ? 1 : 2]
	var/list/origin = automatic ? null : drop_origin(target, item, rotation)
	var/valid
	if(automatic)
		valid = session?.can_preview_item(item, access) && can_receive(target, item, rotation, automatic, null, access)
	else if(sorted_insert)
		valid = session?.can_preview_item(item, access) && !target.take_only && can_interact(access) && parent_storage.can_insert(item, viewer, messages = FALSE)
	else
		valid = session?.can_preview_item(item, access) && !target.take_only && can_interact(access) && grid.fits(item, origin[1], origin[2], rotation)
		if(item.loc != parent_storage.real_location)
			valid = valid && parent_storage.can_insert(item, viewer, messages = FALSE)
		else if(grid && session?.drag_panel == src)
			valid = valid && session.drag_revision == grid.revision
	var/preview_color = valid ? "#75bf9160" : "#cf777760"
	for(var/atom/movable/screen/grid_inventory/cell as anything in grid_cells)
		// Over a container, color its footprint and leave the payload's footprint unfilled.
		if(automatic)
			if(target.action ? cell.take_only : cell.item != target.item)
				continue
		else if(sorted_insert)
			if(cell.take_only)
				continue
		else if(cell.cell_x < origin[1] || cell.cell_y < origin[2] || cell.cell_x >= origin[1] + width || cell.cell_y >= origin[2] + height)
			continue
		fills[cell] = preview_color
	if(preview_display.item != item)
		preview_display.bind(item)
	preview_display.render(new /datum/grid_placement(1, 1, width, height, rotation))
	// Offsets are relative to the frame, so the frame itself is the origin, moved with a centred grid. Over a cell, the
	// copy is drawn at its landing origin, so the cell it is held by stays under the pointer.
	if(target == frame)
		preview_display.pixel_x = grid_offset_x()
		preview_display.pixel_y = 0
	else
		preview_display.pixel_x = target.pixel_x + (origin ? origin[1] - target.cell_x : 0) * 24
		preview_display.pixel_y = target.pixel_y + (origin ? origin[2] - target.cell_y : 0) * 24
	preview_display.alpha = 130

/**
 * Returns the cell an item would take as its placement's origin if dropped with the pointer over a cell, as list(x, y).
 * The cell the item is held by stays under the pointer: the cell an item dragged within the grids was grabbed by, or
 * the centre cell of an item from a hand or slot, in its current orientation. The origin may fall outside the grid,
 * which fits() then refuses. Containers, titles and frames choose where items go themselves, so they never use it.
 *
 * Arguments:
 * - target: The cell under the pointer.
 * - item: The dragged or held item.
 * - rotation: The item's clockwise quarter turns.
 */
/datum/storage_interface/grid/proc/drop_origin(atom/movable/screen/grid_inventory/target, obj/item/item, rotation)
	var/list/size = grid.get_item_footprint(item)
	var/width = size[rotation % 2 ? 2 : 1]
	var/height = size[rotation % 2 ? 1 : 2]
	var/datum/grid_inventory_session/session = viewer.grid_inventory
	if(session?.dragging && session.drag_panel && item == session.drag_item)
		// Kept within this grid's footprint, which an organizer shrinks to one cell.
		var/list/grab = session.drag_grab || list(0, 0)
		return list(target.cell_x - min(grab[1], width - 1), target.cell_y - min(grab[2], height - 1))
	return list(target.cell_x - ceil(width / 2) + 1, target.cell_y - ceil(height / 2) + 1)

/**
 * Adds a blue fill to every visible container in this panel that could take an item. Each container is checked once,
 * even when its art spans several cells.
 *
 * Arguments:
 * - item: The dragged or held item.
 * - rotation: The item's clockwise quarter turns.
 * - fills: This panel's fills being composed for paint_cells().
 * - access: The pointer event's access memo, or null to check reach afresh; see grid_inventory_can_reach().
 */
/datum/storage_interface/grid/proc/highlight_containers(obj/item/item, rotation, list/fills, alist/access)
	var/list/eligible = list()
	var/list/checked = list()
	for(var/atom/movable/screen/grid_inventory/cell as anything in grid_cells)
		var/datum/storage/storage = cell.item?.atom_storage
		if(!storage || cell.item == item || cell.take_only || (storage in checked))
			continue
		checked += storage
		if(can_receive(cell, item, rotation, storage, null, access))
			eligible += cell.item
	for(var/atom/movable/screen/grid_inventory/cell as anything in grid_cells)
		if(cell.item in eligible)
			fills[cell] = "#66b8df60"

/// Container artwork and panel chrome are automatic targets; empty cells retain exact placement.
/datum/storage_interface/grid/proc/automatic_destination(atom/movable/screen/grid_inventory/target, obj/item/item)
	if(target.action == "title" || target.action == "frame")
		return parent_storage
	if(target.item != item)
		return target.item?.atom_storage

/**
 * Returns whether this panel would take an item dropped on a cell, title or frame.
 *
 * Arguments:
 * - target: The cell, title or frame under the pointer.
 * - item: The dragged or held item.
 * - rotation: The item's clockwise quarter turns.
 * - automatic: The storage that places the item itself, from automatic_destination(), or null for an exact placement.
 * - origin: The exact placement's origin, from drop_origin(). Null works it out now.
 * - access: A pointer event's access memo, which only previews and highlights pass, or null to check reach afresh, as a
 *   drop does; see grid_inventory_can_reach().
 */
/datum/storage_interface/grid/proc/can_receive(atom/movable/screen/grid_inventory/target, obj/item/item, rotation, datum/storage/automatic, list/origin, alist/access)
	if(QDELETED(target) || target.interface != src || !can_interact(access) || target.take_only)
		return FALSE
	if(automatic)
		if(QDELETED(automatic) || automatic_destination(target, item) != automatic || automatic.locked)
			return FALSE
		if(automatic != parent_storage && (automatic.parent.loc != parent_storage.real_location || !grid_inventory_can_reach(viewer, automatic.parent, FORBID_TELEKINESIS_REACH, access)))
			return FALSE
		// Never insert a container into one of its own descendants.
		for(var/atom/ancestor = automatic.parent, ancestor, ancestor = ancestor.loc)
			if(ancestor == item)
				return FALSE
		automatic.ensure_grid()
		// The current container already holds the item; can_insert() would count it twice.
		return item.loc == automatic.real_location || automatic.can_insert(item, viewer, messages = FALSE)
	if(target.action || !parent_storage.can_insert(item, viewer, messages = FALSE))
		return FALSE
	// Auto-sort places insertions itself; can_insert() already checked that a sorted layout fits.
	if(grid.grid_autosort && item.loc != parent_storage.real_location)
		return TRUE
	origin ||= drop_origin(target, item, rotation)
	return grid.fits(item, origin[1], origin[2], rotation)

/datum/storage_interface/grid/proc/receive_drop(atom/movable/screen/grid_inventory/target, obj/item/held_item)
	var/datum/grid_inventory_session/session = viewer.grid_inventory
	if(!session || !can_interact() || target.take_only || (held_item ? session.dragging || !session.can_preview_item(held_item) : !session.dragging || !session.can_drag_item()))
		return
	var/obj/item/item = held_item || session.drag_item
	var/rotation = held_item ? session.held_rotation : session.drag_rotation
	var/datum/storage/automatic = automatic_destination(target, item)
	// Worked out now: removal hooks below can sleep while the gesture changes.
	var/list/origin = (automatic || target.action) ? null : drop_origin(target, item, rotation)
	if(!held_item && session.drag_panel == src && !automatic)
		if(target.action)
			return
		if(item.loc != parent_storage.real_location)
			return
		grid.move_item(viewer, item, origin[1], origin[2], session.drag_rotation, session.drag_revision)
		return
	// Cross-container transfers use the existing pickup/removal path and insertion restrictions.
	if(!can_receive(target, item, rotation, automatic, origin))
		return
	// The current container is a valid target, but there is nothing to transfer.
	if(automatic && item.loc == automatic.real_location)
		return
	var/target_page = overflow_page
	var/datum/storage_interface/grid/source_panel = held_item ? null : session.drag_panel
	var/datum/storage/source_storage = source_panel?.parent_storage
	var/datum/storage/source_grid = source_panel?.grid
	var/datum/grid_placement/source_placement = source_grid?.placements[item]
	var/source_x = source_placement?.x
	var/source_y = source_placement?.y
	var/source_rotation = source_placement?.rotated
	var/datum/storage/destination = automatic || parent_storage
	var/datum/storage/destination_grid = destination
	var/mob/user = viewer
	var/turf/recovery_turf = get_turf(user)
	if(source_storage && (item.loc != source_storage.real_location || !source_storage.remove_single(user, item, recovery_turf)))
		return
	// Removal hooks can sleep. A closed panel, changed item or destination invalidates the drop.
	if(QDELETED(item) || item.loc != (source_storage ? recovery_turf : user))
		return
	if(!QDELETED(user) && !QDELETED(src) && (source_storage ? !QDELETED(source_panel) && source_panel.can_interact() : session.can_preview_item(item)) && can_receive(target, item, rotation, automatic, origin) && !destination_grid.pending_item && (automatic || overflow_page == target_page))
		if(destination_grid)
			destination_grid.pending_item = item
			destination_grid.pending_placement = automatic ? destination_grid.first_fit(item, rotation) : destination_grid.make_placement(item, origin[1], origin[2], rotation)
		destination.attempt_insert(item, user)
		if(destination_grid && !QDELETED(destination_grid))
			destination_grid.pending_item = null
			QDEL_NULL(destination_grid.pending_placement)
		// Insertion hooks may delete or redirect the item. Only recover what remains staged here.
		if(QDELETED(item) || item.loc != recovery_turf)
			return
	// A rejected inventory drop stays equipped; it was never staged on the ground.
	if(!source_storage)
		return
	if(!QDELETED(source_storage) && !QDELETED(user) && source_storage.can_be_reached_by(user) && (!source_grid || !source_grid.pending_item))
		if(source_grid && source_x && source_grid.fits(item, source_x, source_y, source_rotation))
			source_grid.pending_item = item
			source_grid.pending_placement = source_grid.make_placement(item, source_x, source_y, source_rotation)
		source_storage.attempt_insert(item, user, messages = FALSE)
		if(source_grid && !QDELETED(source_grid))
			source_grid.pending_item = null
			QDEL_NULL(source_grid.pending_placement)
		if(QDELETED(item) || item.loc != recovery_turf)
			return
	if(!QDELETED(user) && item.IsReachableBy(user))
		user.put_in_hands(item)

/datum/storage_interface/grid/proc/cancel_click()
	clicked_item_ref = null
	QDEL_NULL(clicked_placement)
	clicked_x = null
	clicked_y = null
	clicked_page = null
	clicked_columns = null
	clicked_rows = null
	clicked_panel_open = FALSE
	click_opened = FALSE
	suppress_click = FALSE

/datum/storage_interface/grid/proc/matches_click(atom/movable/screen/grid_inventory/cell)
	if(!istype(cell) || cell.interface != src || cell.action || clicked_page != overflow_page || !clicked_item_ref?.resolve())
		return FALSE
	if(clicked_placement)
		return cell.cell_x >= clicked_placement.x && cell.cell_x < clicked_placement.x + clicked_placement.width && cell.cell_y >= clicked_placement.y && cell.cell_y < clicked_placement.y + clicked_placement.height
	return cell.cell_x == clicked_x && cell.cell_y == clicked_y

/// MouseDown starts a new physical click. A trailing Click after DblClick has no new MouseDown.
/datum/storage_interface/grid/proc/begin_click(atom/object, list/modifiers)
	if(click_opened || !matches_click(object) || LAZYACCESS(modifiers, BUTTON) != LEFT_CLICK || LAZYACCESS(modifiers, SHIFT_CLICK) || LAZYACCESS(modifiers, ALT_CLICK) || LAZYACCESS(modifiers, CTRL_CLICK))
		cancel_click()

/datum/storage_interface/grid/proc/remember_click(obj/item/item, atom/movable/screen/grid_inventory/cell)
	cancel_click()
	clicked_item_ref = WEAKREF(item)
	clicked_x = cell.cell_x
	clicked_y = cell.cell_y
	clicked_page = overflow_page
	clicked_columns = columns
	clicked_rows = rows
	// Recorded before the pickup, which closes the panel of a container leaving its storage.
	clicked_panel_open = !!viewer.grid_inventory?.panels[item.atom_storage]
	var/datum/grid_placement/placement = get_placement(item)
	if(placement)
		clicked_placement = new(placement.x, placement.y, placement.width, placement.height, placement.rotated)

/// Immediate single-click, with an undo record rather than a delayed pickup timer.
/datum/storage_interface/grid/proc/item_click(obj/item/item, params, atom/movable/screen/grid_inventory/cell)
	if(!can_interact() || QDELETED(item) || item.loc != parent_storage.real_location)
		return
	var/list/modifiers = params2list(params)
	var/plain = !LAZYACCESS(modifiers, SHIFT_CLICK) && !LAZYACCESS(modifiers, ALT_CLICK) && !LAZYACCESS(modifiers, CTRL_CLICK)
	// A right-click opens the item's menu, except on the take-only row.
	if(plain && LAZYACCESS(modifiers, BUTTON) == RIGHT_CLICK && !cell?.take_only)
		cancel_click()
		open_item_menu(item, params)
		return
	if(item.atom_storage && plain && LAZYACCESS(modifiers, BUTTON) == LEFT_CLICK)
		remember_click(item, cell)
	else
		cancel_click()
	viewer.ClickOn(item, params)

/// Keep native Click/DblClick ordering from picking up the item again after opening it.
/datum/storage_interface/grid/proc/repeat_click(atom/movable/screen/grid_inventory/cell)
	if(!matches_click(cell))
		cancel_click()
		return FALSE
	if(suppress_click)
		suppress_click = FALSE
		return TRUE
	var/obj/item/item = clicked_item_ref.resolve()
	if(viewer.is_holding(item))
		// If Click precedes DblClick, putting it back is also the ordinary empty-cell action.
		restore_click()
		return TRUE
	return FALSE

/// Undo only our own pickup, through normal insertion checks. Never reclaim an item used elsewhere.
/datum/storage_interface/grid/proc/restore_click()
	var/obj/item/item = clicked_item_ref?.resolve()
	if(!item || !can_interact())
		return FALSE
	if(item.loc == parent_storage.real_location)
		return TRUE
	if(!viewer.is_holding(item))
		return FALSE
	var/datum/storage/owner_grid = grid
	if(owner_grid)
		if(owner_grid.pending_item || !clicked_placement || !owner_grid.fits(item, clicked_placement.x, clicked_placement.y, clicked_placement.rotated))
			return FALSE
		owner_grid.pending_item = item
		owner_grid.pending_placement = owner_grid.make_placement(item, clicked_placement.x, clicked_placement.y, clicked_placement.rotated)
	var/datum/storage/storage = parent_storage
	var/inserted = storage.attempt_insert(item, viewer, messages = FALSE)
	if(owner_grid && !QDELETED(owner_grid))
		owner_grid.pending_item = null
		QDEL_NULL(owner_grid.pending_placement)
	if(QDELETED(src) || QDELETED(item) || !inserted || item.loc != storage.real_location)
		return FALSE
	return TRUE

/datum/storage_interface/grid/proc/double_click(atom/movable/screen/grid_inventory/cell)
	if(!can_interact())
		return FALSE
	if(matches_click(cell))
		if(click_opened)
			return TRUE
		if(!restore_click())
			return FALSE
	else
		if(!cell.item?.atom_storage)
			return FALSE
		remember_click(cell.item, cell)
	var/obj/item/item = clicked_item_ref.resolve()
	click_opened = TRUE
	suppress_click = TRUE
	if(clicked_panel_open)
		item.atom_storage.hide_contents(viewer)
		return TRUE
	return open_container(item)

/datum/storage_interface/grid/proc/open_container(obj/item/item)
	if(!can_interact() || QDELETED(item) || item.loc != parent_storage.real_location || !item.atom_storage)
		return FALSE
	return item.atom_storage.open_storage(viewer)

/**
 * Returns one of a viewer's preferences, or its default value when the viewer has no client, as in unit tests.
 *
 * Arguments:
 * - viewer: The mob whose client's preferences are read.
 * - preference_type: The /datum/preference type to read.
 */
/proc/grid_inventory_read_pref(mob/viewer, preference_type)
	if(viewer.client?.prefs)
		return viewer.client.prefs.read_preference(preference_type)
	var/datum/preference/preference = GLOB.preference_entries[preference_type]
	return preference.create_default_value()

/**
 * Returns the item a cell's tooltip describes: the item in the cell or, on the title bar of a title cut to fit, the
 * container itself, whose full name it shows. Null when hovering the cell shows no tooltip.
 *
 * Arguments:
 * - cell: A cell, the title bar or the frame.
 */
/datum/storage_interface/grid/proc/tooltip_subject(atom/movable/screen/grid_inventory/cell)
	if(cell == titlebar)
		return title_cut && isitem(parent_storage.parent) ? parent_storage.parent : null
	return cell.item

/**
 * Starts the tooltip of what the pointer is over, as tg's items do: only when the viewer has tooltips on, and after
 * their tooltip delay. It describes the item under the pointer, or gives the full name of a title cut to fit; see
 * tooltip_subject(). Moving to another cell of the same item keeps the tooltip, pending or shown. Anything else
 * cancels it first.
 *
 * Arguments:
 * - cell: The cell, title or frame under the pointer.
 * - params: The mouse parameters, which place the tooltip.
 */
/datum/storage_interface/grid/proc/hover_tooltip(atom/movable/screen/grid_inventory/cell, params)
	var/obj/item/subject = tooltip_subject(cell)
	if(subject == tooltip_item)
		return
	cancel_tooltip()
	tooltip_item = subject
	if(subject && grid_inventory_read_pref(viewer, /datum/preference/toggle/enable_tooltips))
		tooltip_timer = addtimer(CALLBACK(src, PROC_REF(show_tooltip), cell, params), grid_inventory_read_pref(viewer, /datum/preference/numeric/tooltip_delay) / 100, TIMER_STOPPABLE)

/**
 * Cancels this panel's pending tooltip and hides a shown one, so the next item hovered starts a fresh delay.
 */
/datum/storage_interface/grid/proc/cancel_tooltip()
	if(!tooltip_item && !tooltip_timer)
		return
	deltimer(tooltip_timer)
	tooltip_timer = null
	tooltip_item = null
	hide_tooltip()

/**
 * Shows a cell's tooltip once its delay ends; see hover_tooltip(). Nothing shows if the cell describes something else
 * by then, during a drag, or while the viewer holds an item.
 *
 * Arguments:
 * - cell: The cell or title bar the pointer was over.
 * - params: The mouse parameters, which place the tooltip.
 */
/datum/storage_interface/grid/proc/show_tooltip(atom/movable/screen/grid_inventory/cell, params)
	tooltip_timer = null
	var/obj/item/item = tooltip_subject(cell)
	if(!item || item != tooltip_item || !params || !viewer.client?.tooltips || viewer.grid_inventory?.dragging || viewer.get_active_held_item())
		return
	// The existing HUD browser renders at display resolution instead of enlarging map pixels. This span themes it.
	var/palette_span = "<span class='grid-tooltip' data-background='[palette["background"]]' data-border='[palette["border"]]' data-color='[palette["text"]]' data-accent='[palette["accent"]]'>"
	if(cell == titlebar)
		viewer.client.tooltips.show(cell, params, title = html_encode(capitalize(item.name)), content = "[palette_span]</span>", special = "grid-inventory")
		return
	var/category = item.atom_storage ? "Storage" : (item.tool_behaviour ? "Tool" : weight_class_to_text(item.w_class))
	var/description = length_char(item.desc) > 220 ? "[copytext_char(item.desc, 1, 218)]..." : item.desc
	var/details = html_encode(description)
	var/hint = item.atom_storage ? "Double-click to open" : "Click to take"
	var/content = "[palette_span]<span class='grid-tooltip-category'>\[[html_encode(category)]\]</span><span class='grid-tooltip-description'>[details]</span><span class='grid-tooltip-hint'>[hint]<br>Drag; Q/E or wheel: rotate</span></span>"
	viewer.client.tooltips.show(cell, params, title = html_encode(capitalize(item.name)), content = content, special = "grid-inventory")

/datum/storage_interface/grid/proc/hide_tooltip()
	var/atom/movable/screen/grid_inventory/target = viewer.client?.tooltips?.last_target
	if(istype(target) && target.interface == src)
		viewer.client.tooltips.hide()

/// Invisible screen anchor. Screen objects are placed only by screen_loc, so movement happens in its frame.
/atom/movable/screen/grid_inventory_holder
	icon = 'icons/blanks/32x32.dmi'
	icon_state = "nothing"
	screen_loc = "1,1"
	plane = ABOVE_HUD_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	hud_group_key = HUD_GROUP_STORAGE

/atom/movable/screen/grid_inventory
	plane = ABOVE_HUD_PLANE
	mouse_opacity = MOUSE_OPACITY_OPAQUE
	hud_group_key = HUD_GROUP_STORAGE
	var/datum/storage_interface/grid/interface
	var/cell_x
	var/cell_y
	var/obj/item/item
	var/take_only = FALSE
	var/action

/atom/movable/screen/grid_inventory/Destroy()
	interface = null
	item = null
	return ..()

/atom/movable/screen/grid_inventory/Click(location, control, params)
	if(usr != interface?.viewer)
		return
	var/list/modifiers = params2list(params)
	// The title bar, the frame and the header buttons open the panel's menu on a right-click, instead of acting.
	if(action && LAZYACCESS(modifiers, BUTTON) == RIGHT_CLICK)
		interface.cancel_click()
		interface.open_panel_menu(params)
		return
	if(action == "close")
		interface.parent_storage.hide_contents(usr)
		return
	if(!interface.can_interact())
		return
	if(action == "sort")
		interface.cancel_click()
		// Storage that sorts itself toggles it. Anything else organizes, which waits out a do_after, so never in Click.
		if(interface.grid.grid_autosort_default)
			interface.grid.toggle_grid_autosort(usr)
		else
			INVOKE_ASYNC(interface.grid, TYPE_PROC_REF(/datum/storage, organize_grid), usr)
		return
	if(action == "page")
		interface.cancel_click()
		interface.overflow_page++
		if(interface.overflow_page * interface.columns >= length(interface.grid.overflow))
			interface.overflow_page = 0
		interface.parent_storage.refresh_views()
		return
	if(LAZYACCESS(modifiers, BUTTON) == LEFT_CLICK && !LAZYACCESS(modifiers, SHIFT_CLICK) && !LAZYACCESS(modifiers, ALT_CLICK) && !LAZYACCESS(modifiers, CTRL_CLICK))
		if(interface.repeat_click(src))
			return
		var/obj/item/held = usr.grid_inventory?.held_preview_item()
		if(held)
			interface.receive_drop(src, held)
			usr.grid_inventory?.refresh_hover()
			return
	else
		interface.cancel_click()
	if(action)
		return
	if(item)
		interface.item_click(item, params, src)
	else if(!take_only)
		// Other clicks place a held item as a plain click does: where its preview shows it, turned the same way.
		// Without a session there is no preview, so the item lands unturned with its bottom-left cell here.
		var/datum/grid_inventory_session/session = usr.grid_inventory
		var/obj/item/held = session ? session.held_preview_item() : usr.get_active_held_item()
		if(held && session)
			interface.receive_drop(src, held)
			session.refresh_hover()
		else if(held)
			interface.grid.insert_at(usr, held, cell_x, cell_y, FALSE)

/atom/movable/screen/grid_inventory/DblClick(location, control, params)
	if(usr != interface?.viewer || action)
		return
	var/list/modifiers = params2list(params)
	if(LAZYACCESS(modifiers, BUTTON) != LEFT_CLICK || LAZYACCESS(modifiers, SHIFT_CLICK) || LAZYACCESS(modifiers, ALT_CLICK) || LAZYACCESS(modifiers, CTRL_CLICK))
		return
	interface.double_click(src)

/atom/movable/screen/grid_inventory/MouseEntered(location, control, params)
	if(usr == interface?.viewer && (!action || action == "title" || action == "frame"))
		usr.grid_inventory?.pointer_entered(src, params)

/atom/movable/screen/grid_inventory/MouseExited()
	if(usr == interface?.viewer)
		usr.grid_inventory?.pointer_exited(src)

/atom/movable/screen/grid_inventory/mouse_drop_receive(atom/dropped, mob/user, params)
	if(user == interface?.viewer)
		interface.receive_drop(src)
