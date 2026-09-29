/// Native HUD storage/back colors, with accents from code/modules/tooltip/tooltip.html.
/// ui_style is a HUD icon resource, as passed to storage interfaces. Returned palettes are shared and read-only.
/proc/grid_inventory_theme(ui_style)
	var/static/list/themes = list(
		'icons/hud/screen_midnight.dmi' = list(
			"background" = "#16161a",
			"grid" = "#27272d",
			"border" = "#5a7a8f",
			"header" = "#384f5a",
			"text" = "#ffffff",
			"accent" = "#6087a0",
		),
		'icons/hud/screen_retro.dmi' = list(
			"background" = "#003366",
			"grid" = "#003481",
			"border" = "#009900",
			"header" = "#005e00",
			"text" = "#ffffff",
			"accent" = "#33cc00",
		),
		'icons/hud/screen_plasmafire.dmi' = list(
			"background" = "#11111f",
			"grid" = "#21213d",
			"border" = "#c88100",
			"header" = "#9f4900",
			"text" = "#ffffff",
			"accent" = "#ffa800",
		),
		'icons/hud/screen_slimecore.dmi' = list(
			"background" = "#161c1a",
			"grid" = "#2b3834",
			"border" = "#3c804e",
			"header" = "#2a543a",
			"text" = "#ffffff",
			"accent" = "#6ea161",
		),
		'icons/hud/screen_operative.dmi' = list(
			"background" = "#13121b",
			"grid" = "#282831",
			"border" = "#610633",
			"header" = "#3f1329",
			"text" = "#a0a0a4",
			"accent" = "#b01232",
		),
		'icons/hud/screen_clockwork.dmi' = list(
			"background" = "#170800",
			"grid" = "#2d1400",
			"border" = "#8a6819",
			"header" = "#523c15",
			"text" = "#cfbc47",
			"accent" = "#b18e25",
		),
		'icons/hud/screen_glass.dmi' = list(
			"background" = "#1f252b",
			"grid" = "#344b58",
			"border" = "#48687a",
			"header" = "#374e5f",
			"text" = "#ffffff",
			"accent" = "#75a4c4",
		),
		'icons/hud/screen_trasenknox.dmi' = list(
			"background" = "#151417",
			"grid" = "#1e1d21",
			"border" = "#998e81",
			"header" = "#19493f",
			"text" = "#bfb4a6",
			"accent" = "#3ce375",
		),
		'icons/hud/screen_detective.dmi' = list(
			"background" = "#221c1a",
			"grid" = "#372e2b",
			"border" = "#796755",
			"header" = "#49241a",
			"text" = "#c7b08b",
			"accent" = "#a08662",
		),
	)
	return themes[ui_style] || themes['icons/hud/screen_midnight.dmi']

/**
 * Returns the shared, read-only frame icon of a panel: its border, background and header at the panel's width, and grid
 * lines over just the grid, which sits centred in a panel wider than it. Cell origins are 4px in from the panel's left
 * and bottom edges, plus the grid's centring offset, with a 24px pitch. Cached per size and style.
 *
 * Arguments:
 * - panel_columns: The panel's width in columns; see /datum/storage_interface/grid/proc/panel_columns().
 * - columns, rows: The grid's size in cells.
 * - ui_style: The HUD style, as passed to storage interfaces.
 * - header_height: The header's height in pixels.
 */
/proc/grid_inventory_panel_icon(panel_columns, columns, rows, ui_style, header_height = 24)
	var/static/list/panel_cache = list()
	var/list/theme = grid_inventory_theme(ui_style)
	var/list/style_cache = panel_cache[theme]
	if(isnull(style_cache))
		style_cache = list()
		panel_cache[theme] = style_cache
	var/size_key = "[panel_columns]x[columns]x[rows]x[header_height]"
	var/icon/panel = style_cache[size_key]
	if(panel)
		return panel

	var/width = panel_columns * 24 + 8
	var/height = rows * 24 + 8 + header_height
	// The grid's left and right boundaries, as grid_offset_x() centres it.
	var/left = 5 + (panel_columns - columns) * 12
	var/right = left + columns * 24 - 1
	panel = icon('icons/blanks/32x32.dmi', "nothing")
	panel.Crop(1, 1, width, height)
	panel.DrawBox(theme["border"], 1, 1, width, height)
	panel.DrawBox(theme["background"], 3, 3, width - 2, height - 2)
	panel.DrawBox(theme["header"], 3, rows * 24 + 8, width - 2, height - 2)
	// Draw shared 1px boundaries, keeping every cell interior flat and unshaded.
	panel.DrawBox(theme["grid"], left, 5, right, rows * 24 + 4)
	panel.DrawBox(theme["background"], left + 1, 6, right - 1, rows * 24 + 3)
	for(var/column in 1 to columns - 1)
		var/grid_x = left - 1 + column * 24
		panel.DrawBox(theme["grid"], grid_x, 5, grid_x, rows * 24 + 4)
	for(var/row in 1 to rows - 1)
		var/grid_y = row * 24 + 4
		panel.DrawBox(theme["grid"], left, grid_y, right, grid_y)
	style_cache[size_key] = panel
	return panel

/// Shared read-only cell feedback, as a resource file, the cheapest icon to assign. Translucent fills leave the grid
/// visible beneath the item art.
/proc/grid_inventory_cell_icon(color, filled = FALSE)
	var/static/list/cell_cache = list()
	var/cache_key = "[color]-[filled]"
	if(cell_cache[cache_key])
		return cell_cache[cache_key]
	var/icon/cell = icon('icons/blanks/32x32.dmi', "nothing")
	cell.Crop(1, 1, 24, 24)
	cell.DrawBox(color, 1, 1, 24, 24)
	if(!filled)
		cell.DrawBox(null, 2, 2, 23, 23)
	cell_cache[cache_key] = fcopy_rsc(cell)
	return cell_cache[cache_key]

/**
 * Returns the plate under a stored item's footprint as a resource file, shared and read-only: a canvas the size of the
 * footprint with the plate 1px inside its edge, so neighbouring plates never touch. A resource file is the cheapest
 * icon to assign. Cached per style and size.
 *
 * The plate's fill is the theme's background lifted 70% of the way to its grid colour, a shade lighter than the empty
 * cells around it (#222227 in Midnight). Its 1px border is the accent at 45%, blended over the fill so the plate stays
 * opaque and the grid lines it covers never show through, and its corners are cut.
 *
 * Arguments:
 * - width, height: The footprint in cells, as placed.
 * - ui_style: The HUD style, as passed to storage interfaces.
 */
/proc/grid_inventory_plate_icon(width, height, ui_style)
	var/static/list/plate_cache = list()
	var/list/theme = grid_inventory_theme(ui_style)
	var/list/style_cache = plate_cache[theme]
	if(isnull(style_cache))
		style_cache = list()
		plate_cache[theme] = style_cache
	var/size_key = "[width]x[height]"
	if(style_cache[size_key])
		return style_cache[size_key]
	var/fill = BlendRGB(theme["background"], theme["grid"], 0.7)
	var/right = width * 24 - 1
	var/top = height * 24 - 1
	var/icon/plate = icon('icons/blanks/32x32.dmi', "nothing")
	plate.Crop(1, 1, width * 24, height * 24)
	plate.DrawBox(BlendRGB(fill, theme["accent"], 0.45), 2, 2, right, top)
	plate.DrawBox(fill, 3, 3, right - 1, top - 1)
	for(var/corner_x in list(2, right))
		for(var/corner_y in list(2, top))
			plate.DrawBox(null, corner_x, corner_y)
	style_cache[size_key] = fcopy_rsc(plate)
	return style_cache[size_key]

/// Shared read-only tooltip backing; width/height are pixel dimensions chosen by the interface.
/proc/grid_inventory_tooltip_icon(width, height, ui_style)
	var/static/list/tooltip_cache = list()
	var/list/theme = grid_inventory_theme(ui_style)
	var/list/style_cache = tooltip_cache[theme]
	if(isnull(style_cache))
		style_cache = list()
		tooltip_cache[theme] = style_cache
	var/size_key = "[width]x[height]"
	var/icon/background = style_cache[size_key]
	if(background)
		return background
	background = icon('icons/blanks/32x32.dmi', "nothing")
	background.Crop(1, 1, width, height)
	background.DrawBox(theme["border"], 1, 1, width, height)
	background.DrawBox(theme["background"], 3, 3, width - 2, height - 2)
	style_cache[size_key] = background
	return background

/// Shared read-only title mouse target; its opaque fill merges with the panel's flat header.
/proc/grid_inventory_title_icon(width, ui_style, height = 23)
	var/static/list/title_cache = list()
	var/list/theme = grid_inventory_theme(ui_style)
	var/list/style_cache = title_cache[theme]
	if(isnull(style_cache))
		style_cache = list()
		title_cache[theme] = style_cache
	var/size_key = "[width]x[height]"
	var/icon/title = style_cache[size_key]
	if(title)
		return title
	title = icon('icons/blanks/32x32.dmi', "nothing")
	title.Crop(1, 1, width, height)
	title.DrawBox(theme["header"], 1, 1, width, height)
	style_cache[size_key] = title
	return title

/// Shared read-only 16px close glyph, centered inside the panel's header by the interface.
/proc/grid_inventory_close_icon(ui_style)
	var/static/list/close_cache = list()
	var/list/theme = grid_inventory_theme(ui_style)
	var/icon/close = close_cache[theme]
	if(close)
		return close
	close = icon('icons/blanks/32x32.dmi', "nothing")
	close.Crop(1, 1, 16, 16)
	for(var/pixel in 4 to 13)
		close.DrawBox(theme["text"], pixel, pixel)
		close.DrawBox(theme["text"], pixel, 17 - pixel)
	close_cache[theme] = close
	return close

/// Shared read-only 16px sort glyph: three shortening bars. On, it is a lit button: an accent square with bright bars.
/// Off, only faint bars remain, so the switched-off state never reads as the active one.
/proc/grid_inventory_sort_icon(ui_style, enabled)
	var/static/list/sort_cache = list()
	var/list/theme = grid_inventory_theme(ui_style)
	var/cache_key = "[ui_style]-[!!enabled]"
	var/icon/glyph = sort_cache[cache_key]
	if(glyph)
		return glyph
	glyph = icon('icons/blanks/32x32.dmi', "nothing")
	glyph.Crop(1, 1, 16, 16)
	if(enabled)
		glyph.DrawBox(theme["accent"], 1, 1, 16, 16)
	var/bar_color = enabled ? theme["text"] : "[theme["text"]]60"
	glyph.DrawBox(bar_color, 3, 11, 13, 12)
	glyph.DrawBox(bar_color, 3, 7, 10, 8)
	glyph.DrawBox(bar_color, 3, 3, 7, 4)
	sort_cache[cache_key] = glyph
	return glyph

/**
 * Returns the frame of a right-click menu as a resource file, shared and read-only: the style's background inside a
 * 1-pixel border in its border colour. Cached per style and size.
 *
 * Arguments:
 * - width, height: The menu's size in pixels.
 * - ui_style: The HUD style, as passed to storage interfaces.
 */
/proc/grid_inventory_menu_icon(width, height, ui_style)
	var/static/list/menu_cache = list()
	var/list/theme = grid_inventory_theme(ui_style)
	var/list/style_cache = menu_cache[theme]
	if(isnull(style_cache))
		style_cache = list()
		menu_cache[theme] = style_cache
	var/size_key = "[width]x[height]"
	if(style_cache[size_key])
		return style_cache[size_key]
	var/icon/frame = icon('icons/blanks/32x32.dmi', "nothing")
	frame.Crop(1, 1, width, height)
	frame.DrawBox(theme["border"], 1, 1, width, height)
	frame.DrawBox(theme["background"], 2, 2, width - 1, height - 1)
	style_cache[size_key] = fcopy_rsc(frame)
	return style_cache[size_key]

/**
 * Returns a right-click menu row as a resource file, shared and read-only: GRID_INVENTORY_MENU_ROW_HEIGHT tall, with its
 * glyph, or a check mark for a checked row without one, 1 pixel up at its left, and ▸ in its last 12 pixels for a
 * submenu row. Hovered, it is filled with the style's accent at the alpha of a panel's hover fill. A resource file is the
 * cheapest icon to assign, and rows repaint at every hover. Cached per style, width and state.
 *
 * Arguments:
 * - width: The row's width in pixels.
 * - ui_style: The HUD style, as passed to storage interfaces.
 * - glyph: The glyph's name, or null; see grid_inventory_menu_glyph_icon().
 * - hovered: Whether the pointer is over the row.
 * - checked: Whether the row is the current choice.
 * - submenu: Whether the row opens a submenu.
 */
/proc/grid_inventory_menu_row_icon(width, ui_style, glyph, hovered, checked, submenu)
	var/static/list/row_cache = list()
	var/list/theme = grid_inventory_theme(ui_style)
	var/list/style_cache = row_cache[theme]
	if(isnull(style_cache))
		style_cache = list()
		row_cache[theme] = style_cache
	var/cache_key = "[width]-[glyph]-[!!hovered]-[!!checked]-[!!submenu]"
	if(style_cache[cache_key])
		return style_cache[cache_key]
	var/icon/row = icon('icons/blanks/32x32.dmi', "nothing")
	row.Crop(1, 1, width, GRID_INVENTORY_MENU_ROW_HEIGHT)
	if(hovered)
		row.DrawBox("[theme["accent"]]30", 1, 1, width, GRID_INVENTORY_MENU_ROW_HEIGHT)
	var/shown_glyph = glyph || (checked ? "check" : null)
	if(shown_glyph)
		row.Blend(grid_inventory_menu_glyph_icon(shown_glyph, ui_style), ICON_OVERLAY, 1, 2)
	if(submenu)
		row.Blend(grid_inventory_menu_glyph_icon("submenu", ui_style), ICON_OVERLAY, width - 15, 2)
	style_cache[cache_key] = fcopy_rsc(row)
	return style_cache[cache_key]

/**
 * Returns a shared, read-only 16px menu glyph in the style's text colour: "pin", "gear", "hand", "open", "eye", "point",
 * "check", "submenu" (▸), or "close", the panel's own X; see grid_inventory_close_icon(). Cached per style.
 *
 * Arguments:
 * - glyph: The glyph's name.
 * - ui_style: The HUD style, as passed to storage interfaces.
 */
/proc/grid_inventory_menu_glyph_icon(glyph, ui_style)
	if(glyph == "close")
		return grid_inventory_close_icon(ui_style)
	var/static/list/glyph_cache = list()
	var/list/theme = grid_inventory_theme(ui_style)
	var/list/style_cache = glyph_cache[theme]
	if(isnull(style_cache))
		style_cache = list()
		glyph_cache[theme] = style_cache
	var/icon/drawn = style_cache[glyph]
	if(drawn)
		return drawn
	var/ink = theme["text"]
	drawn = icon('icons/blanks/32x32.dmi', "nothing")
	drawn.Crop(1, 1, 16, 16)
	switch(glyph)
		if("pin")
			// A pushpin: its head, collar and needle.
			drawn.DrawBox(ink, 6, 13, 10, 14)
			drawn.DrawBox(ink, 7, 9, 9, 12)
			drawn.DrawBox(ink, 4, 8, 12, 8)
			drawn.DrawBox(ink, 8, 2, 8, 7)
		if("gear")
			// A ring with eight teeth.
			drawn.DrawBox(ink, 5, 5, 11, 11)
			drawn.DrawBox(null, 7, 7, 9, 9)
			drawn.DrawBox(ink, 7, 2, 9, 4)
			drawn.DrawBox(ink, 7, 12, 9, 14)
			drawn.DrawBox(ink, 2, 7, 4, 9)
			drawn.DrawBox(ink, 12, 7, 14, 9)
			for(var/corner_x in list(3, 12))
				for(var/corner_y in list(3, 12))
					drawn.DrawBox(ink, corner_x, corner_y, corner_x + 1, corner_y + 1)
		if("hand")
			// An open hand: a palm, three fingers and a thumb.
			drawn.DrawBox(ink, 4, 2, 11, 8)
			drawn.DrawBox(ink, 4, 9, 5, 12)
			drawn.DrawBox(ink, 7, 9, 8, 14)
			drawn.DrawBox(ink, 10, 9, 11, 13)
			drawn.DrawBox(ink, 12, 5, 13, 9)
		if("open")
			// An open folder: its back and tab, and the front flap leaning out.
			drawn.DrawBox(ink, 2, 3, 2, 12)
			drawn.DrawBox(ink, 2, 12, 6, 12)
			drawn.DrawBox(ink, 7, 11, 12, 11)
			drawn.DrawBox(ink, 12, 9, 12, 11)
			for(var/step in 0 to 5)
				drawn.DrawBox(ink, 2 + CEILING(step / 2, 1), 3 + step, 11 + CEILING(step / 2, 1), 3 + step)
		if("eye")
			// An almond outline around a pupil.
			drawn.DrawBox(ink, 2, 8, 2, 8)
			drawn.DrawBox(ink, 14, 8, 14, 8)
			for(var/mirror in list(1, -1))
				drawn.DrawBox(ink, 3, 8 + mirror, 3, 8 + mirror)
				drawn.DrawBox(ink, 13, 8 + mirror, 13, 8 + mirror)
				drawn.DrawBox(ink, 4, 8 + 2 * mirror, 5, 8 + 2 * mirror)
				drawn.DrawBox(ink, 11, 8 + 2 * mirror, 12, 8 + 2 * mirror)
				drawn.DrawBox(ink, 6, 8 + 3 * mirror, 10, 8 + 3 * mirror)
			drawn.DrawBox(ink, 7, 7, 9, 9)
		if("point")
			// A fist pointing right.
			drawn.DrawBox(ink, 3, 3, 9, 8)
			drawn.DrawBox(ink, 7, 9, 14, 10)
			drawn.DrawBox(ink, 2, 4, 2, 7)
		if("check")
			// A check mark: a short stroke down, then a long one up.
			for(var/step in 0 to 3)
				drawn.DrawBox(ink, 3 + step, 8 - step, 4 + step, 8 - step)
			for(var/step in 0 to 6)
				drawn.DrawBox(ink, 7 + step, 6 + step, 8 + step, 6 + step)
		if("submenu")
			// ▸, pointing right.
			for(var/column in 0 to 3)
				drawn.DrawBox(ink, 6 + column, 5 + column, 6 + column, 12 - column)
	style_cache[glyph] = drawn
	return drawn

/**
 * Returns the icon of a dock landing marker as a resource file, in the theme's accent: a bar 4 pixels thick at 40%
 * opacity, or when lit, one that fills the dock's 8-pixel gap at full opacity. Cached per style, length, orientation and
 * lit state. A resource file is the cheapest icon to assign.
 *
 * Arguments:
 * - length: The marker's length in pixels.
 * - ui_style: The HUD style, as passed to storage interfaces.
 * - lit: Whether the marker is lit.
 * - level: Whether the bar lies level, as a side dock's does, instead of standing upright, as the bottom dock's does.
 */
/proc/grid_inventory_dock_marker_icon(length, ui_style, lit, level = FALSE)
	var/static/list/marker_cache = list()
	var/list/theme = grid_inventory_theme(ui_style)
	var/list/style_cache = marker_cache[theme]
	if(isnull(style_cache))
		style_cache = list()
		marker_cache[theme] = style_cache
	var/cache_key = "[length]-[!!lit]-[!!level]"
	if(style_cache[cache_key])
		return style_cache[cache_key]
	var/thickness = lit ? 8 : 4
	var/width = level ? length : thickness
	var/height = level ? thickness : length
	var/icon/marker = icon('icons/blanks/32x32.dmi', "nothing")
	marker.Crop(1, 1, width, height)
	marker.DrawBox(lit ? theme["accent"] : "[theme["accent"]]66", 1, 1, width, height)
	style_cache[cache_key] = fcopy_rsc(marker)
	return style_cache[cache_key]

/**
 * Returns the pixel of a runtime-generated drag pointer that BYOND puts under the mouse, counted from 1 at the
 * bottom-left, as list(x, y). This is the one hotspot assumption for every grid inventory drag ghost.
 *
 * It is assumed to be the icon's centre, which only DreamSeeker can confirm. If it is the top-left pixel instead, return
 * list(1, height): panel drops then still land where their ghosts are drawn (see grid_inventory_panel_drag_geometry()).
 * Item ghosts could then show only the part of an item right of and below its grabbed cell, since the pointer would
 * sit on the canvas's corner; see grid_inventory_ghost_canvas().
 *
 * Arguments:
 * - width, height: The pointer icon's size in pixels.
 */
/proc/grid_inventory_pointer_hotspot(width, height)
	return list(width / 2, height / 2)

/**
 * Returns how a title drag holds a panel of this size at a map zoom, as an associative list. Pixels count from 1 at the
 * bottom-left.
 * - "anchor": list(x, y), the panel pixel, in game pixels, under the drag pointer's hotspot. A dropped panel lands with
 *   this pixel under the release point, so it lands where its ghost was shown, whatever the zoom.
 * - "size": list(width, height), the panel's outline in the ghost: its size times the ghost's scale, rounded.
 * - "canvas": list(width, height), the size of the ghost pointer.
 * - "offset": list(x, y), the ghost pixel that the outline's bottom-left pixel is drawn on.
 *
 * The ghost is drawn at the zoom, so it shows the panel at the size the client's map draws it, with the title bar's
 * centre, scaled, at its own centre. A ghost whose canvas would pass GRID_INVENTORY_GHOST_MAX_SIZE on either side is
 * drawn at the scale that fits instead, with the title bar's centre still at its centre.
 *
 * The anchor is whatever panel pixel lies under the hotspot that grid_inventory_pointer_hotspot() assumes, in the ghost
 * at 1x, so at 1x drops land where the ghost is drawn whichever way that assumption is settled. At other zooms they rely
 * on it being the centre, as DreamSeeker showed in the takeover of 2026-09-27.
 *
 * Arguments:
 * - width, height: The panel's size in pixels.
 * - header_height: The panel's header height in pixels.
 * - zoom: The client's map zoom; see /datum/grid_inventory_session/var/map_zoom.
 */
/proc/grid_inventory_panel_drag_geometry(width, height, header_height, zoom = 1)
	// The title bar's centre pixel, as reposition() lays the title bar out.
	var/title_x = 4 + round((width - 28) / 2)
	var/title_y = height - header_height - 1 + round(header_height / 2)
	var/canvas_width = 2 * max(title_x, width - title_x)
	var/canvas_height = 2 * max(title_y, height - title_y)
	var/list/hotspot = grid_inventory_pointer_hotspot(canvas_width, canvas_height)
	// The panel pixel under the hotspot in the ghost at 1x, whose centre is the title bar's centre.
	var/list/anchor = list(hotspot[1] - canvas_width / 2 + title_x, hotspot[2] - canvas_height / 2 + title_y)
	// Shrinking to fit aims 2 pixels short, so rounding cannot push the canvas back over.
	var/scale = zoom
	var/list/size
	var/list/centre
	for(var/attempt in 1 to 2)
		size = list(round(width * scale, 1), round(height * scale, 1))
		centre = list(round(title_x * scale, 1), round(title_y * scale, 1))
		canvas_width = 2 * max(centre[1], size[1] - centre[1])
		canvas_height = 2 * max(centre[2], size[2] - centre[2])
		var/largest = max(canvas_width, canvas_height)
		if(largest <= GRID_INVENTORY_GHOST_MAX_SIZE)
			break
		scale *= (GRID_INVENTORY_GHOST_MAX_SIZE - 2) / largest
	return list(
		"anchor" = anchor,
		"size" = size,
		"canvas" = list(canvas_width, canvas_height),
		"offset" = list(canvas_width / 2 - centre[1] + 1, canvas_height / 2 - centre[2] + 1),
	)

/// Title bar drag ghosts, keyed "[width]x[height]x[header height]x[zoom]": each a resource file. It keeps only the newest
/// GRID_INVENTORY_GHOST_CACHE_SIZE; see grid_inventory_panel_ghost_icon().
GLOBAL_LIST_EMPTY(grid_inventory_panel_ghosts)

/**
 * Returns the drag pointer for a panel's title bar, as a resource file: a green silhouette of the panel at the client's
 * map zoom, which the client draws under the mouse for the whole drag, so the server redraws nothing until the drop.
 * Cached in GLOB.grid_inventory_panel_ghosts per size and zoom, the zoom rounded to 0.01.
 *
 * The silhouette is an outline and a fill, so it is exact at any zoom. It is placed so the title bar's centre sits at
 * the icon's centre, as BYOND puts a runtime cursor icon's hotspot at its centre; see grid_inventory_pointer_hotspot()
 * and grid_inventory_panel_drag_geometry(), which also caps its size.
 *
 * Arguments:
 * - width, height: The panel's size in pixels.
 * - header_height: The panel's header height in pixels.
 * - zoom: The client's map zoom; see /datum/grid_inventory_session/var/map_zoom.
 */
/proc/grid_inventory_panel_ghost_icon(width, height, header_height, zoom = 1)
	zoom = round(zoom, 0.01)
	var/size_key = "[width]x[height]x[header_height]x[zoom]"
	var/cached = GLOB.grid_inventory_panel_ghosts[size_key]
	if(cached)
		return cached
	var/list/geometry = grid_inventory_panel_drag_geometry(width, height, header_height, zoom)
	var/list/canvas = geometry["canvas"]
	var/list/offset = geometry["offset"]
	var/list/size = geometry["size"]
	var/right = offset[1] + size[1] - 1
	var/top = offset[2] + size[2] - 1
	var/icon/ghost = icon('icons/blanks/32x32.dmi', "nothing")
	ghost.Crop(1, 1, canvas[1], canvas[2])
	// A 1px outline around a fill at about 35% alpha.
	ghost.DrawBox("#8fffaf", offset[1], offset[2], right, top)
	ghost.DrawBox(null, offset[1] + 1, offset[2] + 1, right - 1, top - 1)
	ghost.DrawBox("#3fbf5f59", offset[1] + 1, offset[2] + 1, right - 1, top - 1)
	// reposition() assigns the pointer on every layout. A resource file is the cheapest pointer to assign, and it reads back.
	var/pointer = fcopy_rsc(ghost)
	GLOB.grid_inventory_panel_ghosts[size_key] = pointer
	grid_inventory_trim_cache(GLOB.grid_inventory_panel_ghosts, GRID_INVENTORY_GHOST_CACHE_SIZE)
	return pointer
