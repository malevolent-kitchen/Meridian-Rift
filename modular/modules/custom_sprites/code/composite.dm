/// Where a canvas pixel falls in one region's own drawing, which may be narrower or lower than the canvas. 0 when outside it.
/proc/custom_sprite_region_position(zone, x, y, width, height = 32)
	var/zone_width = custom_marking_zone_width(zone)
	var/zone_x = x - (width - zone_width) / 2
	var/zone_y = y - (height - custom_marking_zone_height(zone))
	return (zone_x < 0 || zone_x >= zone_width || zone_y < 0) ? 0 : zone_y * zone_width + zone_x + 1

/// Which region owns the canvas pixel at one position of a region's own drawing, the other way round from custom_sprite_region_position(). Null when none does, or the canvas doesn't reach it.
/proc/custom_sprite_position_owner(zone, position, list/rows, list/zones, width, height = 32)
	var/zone_width = custom_marking_zone_width(zone)
	var/x = (position - 1) % zone_width + (width - zone_width) / 2
	var/y = floor((position - 1) / zone_width) + height - custom_marking_zone_height(zone)
	return (x < 0 || x >= width || y < 0) ? null : custom_sprite_region_owner(rows, zones, x, y)

/// One view without paint, as custom_sprite_drawing_pixels() gives it. Shared, so never written to.
/proc/custom_sprite_blank_pixels(count)
	RETURN_TYPE(/list)
	var/static/list/blanks = list()
	var/list/blank = blanks["[count]"]
	if(!blank)
		blank = new /list(count)
		blanks["[count]"] = blank
	return blank

/**
 * One drawing's pixels as colors, row-major from the top left.
 *
 * An explicit tint is baked in, so the colors are what the game shows. A drawing with fewer rows
 * sits at the bottom. A drawing of the wrong width for its zone, or no drawing at all, reads as
 * empty.
 *
 * Returns direction -> list of width * height entries: "#rrggbb", or null for transparent. Views may
 * be shared, so they are never written to.
 */
/proc/custom_sprite_drawing_pixels(list/drawing, width = 32, height = 32)
	RETURN_TYPE(/list)
	. = list()
	var/list/palette = drawing?["palette"]
	var/tint = drawing?["tint"]
	var/list/colors = list()
	for(var/color in palette)
		colors += tint && tint != "#ffffff" ? custom_sprite_tint_color(color, tint) : color
	var/drawn_height = custom_sprite_height(drawing)
	var/usable = drawing && custom_sprite_width(drawing) == width && drawn_height <= height
	var/count = width * drawn_height
	var/above = width * (height - drawn_height)
	var/list/index_values = custom_sprite_index_values()
	for(var/direction in GLOB.custom_style_directions)
		var/grid = usable ? custom_sprite_decode_grid(drawing["dirs"][direction], length(palette), count) : null
		if(!grid)
			.[direction] = custom_sprite_blank_pixels(width * height)
			continue
		var/list/pixels = new /list(width * height)
		for(var/position = 1; position <= count;)
			var/character = copytext(grid, position, position + 1)
			var/run = spantext(grid, character, position)
			var/index = index_values[character]
			if(index > 0)
				for(var/offset in position to position + run - 1)
					pixels[above + offset] = colors[index]
			position += run
		.[direction] = pixels

/// One zone's custom_sprite_drawing_pixels(), at the size of its drawing. Without a drawing it has no paint.
/proc/custom_sprite_zone_pixels(zone, list/drawing)
	RETURN_TYPE(/list)
	return custom_sprite_drawing_pixels(drawing, custom_marking_zone_width(zone), custom_marking_zone_height(zone))

/// Every zone's pixels, for the zones a canvas shows, what shares a limb with them, and any other zone that has a drawing.
/proc/custom_sprite_zones_pixels(list/drawings, list/zones)
	RETURN_TYPE(/list)
	. = list()
	var/list/wanted = zones.Copy()
	for(var/zone in zones)
		var/partner = custom_marking_partner(zone)
		if(partner)
			wanted |= partner
	for(var/zone in drawings)
		wanted |= zone
	for(var/zone in wanted)
		.[zone] = custom_sprite_zone_pixels(zone, drawings?[zone])

/// One region's pixels in one view, copied on first write, since views may be shared.
/proc/custom_sprite_private_view(list/pixels, list/private, zone, direction)
	RETURN_TYPE(/list)
	var/key = "[zone]|[direction]"
	if(!private[key])
		var/list/views = pixels[zone]
		views = views.Copy()
		var/list/view = views[direction]
		views[direction] = view.Copy()
		pixels[zone] = views
		private[key] = TRUE
	return pixels[zone][direction]

/// The paint a region shows at a canvas pixel where nothing covers it, or null. A hand's paint is over its arm's on both of them.
/proc/custom_sprite_region_paint(list/pixels, zone, direction, x, y, width, height)
	var/partner = custom_marking_partner(zone)
	for(var/painted in (GLOB.custom_marking_hand_arms[partner] == zone) ? list(partner, zone) : list(zone, partner))
		var/position = painted && custom_sprite_region_position(painted, x, y, width, height)
		. = position && pixels[painted]?[direction][position]
		if(.)
			return

/// Whether two sets of one region's pixels show the same in every view.
/proc/custom_sprite_same_pixels(list/pixels, list/other)
	for(var/direction, view in pixels)
		// Mostly the same list on both sides, which costs far less to see than equal ones do.
		if(view != other[direction] && !(view ~= other[direction]))
			return FALSE
	return TRUE

/**
 * Builds the whole-body canvas from each region's pixels.
 *
 * Each pixel shows its owner's paint. An arm and its hand share one limb and hand paint draws
 * above arm paint, so at a pixel either of them owns the hand's paint wins and the arm's shows
 * where the hand has none. Paint hidden under a different limb or a body part isn't shown, as in game.
 *
 * Arguments:
 * - pixels: zone -> custom_sprite_drawing_pixels(), for every zone and its arm or hand.
 * - region_map, zones: A custom_sprite_body_map()'s regions and zones.
 * - width, height: The canvas size.
 *
 * Returns direction -> `height` rows of `width` "#rrggbbaa" colors, the workspace frame format.
 */
/proc/custom_sprite_compose_pixels(list/pixels, list/region_map, list/zones, width, height = 32)
	RETURN_TYPE(/list)
	. = list()
	for(var/direction in GLOB.custom_style_directions)
		// Region character -> list(the pixels on top, those showing through them or null, first column, end column, first row).
		var/list/sources = list()
		for(var/index in 1 to length(zones))
			var/zone = zones[index]
			var/partner = custom_marking_partner(zone)
			var/top = GLOB.custom_marking_hand_arms[partner] == zone ? partner : zone
			var/zone_width = custom_marking_zone_width(zone)
			var/left = (width - zone_width) / 2
			sources[custom_sprite_index_char(index)] = list(pixels[top]?[direction], partner ? pixels[top == zone ? partner : zone]?[direction] : null, left, left + zone_width, height - custom_marking_zone_height(zone))
		var/list/frame = list()
		for(var/y in 0 to height - 1)
			var/region_row = region_map[direction][y + 1]
			var/list/row = list()
			for(var/x = 0; x < width;)
				var/region = copytext(region_row, x + 1, x + 2)
				var/stop = x + spantext(region_row, region, x + 1)
				var/list/source = sources[region]
				var/list/shown = source?[1]
				var/list/under = source?[2]
				// The position of this row's column 0 in the region's own pixels.
				var/start = source ? (y - source[5]) * (source[4] - source[3]) - source[3] + 1 : 0
				for(var/column in x to stop - 1)
					var/color
					if(shown && column >= source[3] && column < source[4] && y >= source[5])
						color = shown[start + column] || under?[start + column]
					row += color ? "[color]ff" : "#00000000"
				x = stop
			frame += list(row)
		.[direction] = frame

/**
 * Every region's pixels once the canvas is split back into them.
 *
 * A pixel is edited when the canvas differs from the baseline. An edited pixel goes to its owner, and
 * leaves the owner's arm/hand partner so the old paint can't show through. Every other pixel, including
 * stranded paint and paint hidden under a different limb or a body part, stays as `ground` has it.
 *
 * Arguments:
 * - frames: direction -> the canvas now.
 * - baseline: direction -> the canvas as it was composed from `ground`.
 * - ground: zone -> custom_sprite_drawing_pixels(), as custom_sprite_zones_pixels() gathers them.
 * - region_map, zones, width, height: The map the canvas was built with.
 *
 * Returns zone -> pixels for every zone in `ground`. A view nothing was painted in is the same list as in `ground`.
 */
/proc/custom_sprite_split_pixels(list/frames, list/baseline, list/ground, list/region_map, list/zones, width, height = 32)
	RETURN_TYPE(/list)
	var/list/pixels = ground.Copy()
	var/list/private = list()
	for(var/direction in GLOB.custom_style_directions)
		var/list/rows = region_map[direction]
		var/list/frame = frames[direction]
		var/list/base = baseline[direction]
		for(var/y in 1 to height)
			var/list/frame_row = frame[y]
			var/list/base_row = base[y]
			if(frame_row ~= base_row)
				continue
			for(var/x in 1 to width)
				var/now = frame_row[x]
				if(now == base_row[x])
					continue
				var/owner = custom_sprite_region_owner(rows, zones, x - 1, y - 1)
				if(!owner)
					continue
				var/color = endswith(now, "00") ? null : LOWER_TEXT(copytext(now, 1, 8))
				for(var/target in list(owner, custom_marking_partner(owner)))
					if(!target || !pixels[target])
						continue
					var/value = target == owner ? color : null
					var/position = custom_sprite_region_position(target, x - 1, y - 1, width, height)
					if(!position || pixels[target][direction][position] == value)
						continue
					var/list/view = custom_sprite_private_view(pixels, private, target, direction)
					view[position] = value
	return pixels

/**
 * What each region would save for its pixels.
 *
 * Arguments:
 * - pixels: zone -> custom_sprite_drawing_pixels() as they are now.
 * - drawings: zone -> saved drawing, or null.
 * - saved_pixels: zone -> custom_sprite_drawing_pixels() of `drawings`. A zone missing here has none.
 *
 * Returns zone -> list("drawing" = drawing or null, "changed" = TRUE/FALSE, "error" = text or null) for
 * every zone in `pixels`. An unchanged zone returns its saved drawing itself.
 */
/proc/custom_sprite_zone_results(list/pixels, list/drawings, list/saved_pixels)
	RETURN_TYPE(/list)
	. = list()
	for(var/zone, zone_pixels in pixels)
		var/list/saved = drawings?[zone]
		var/changed = !custom_sprite_same_pixels(zone_pixels, saved_pixels[zone] || custom_sprite_zone_pixels(zone))
		var/list/encoded = changed ? custom_sprite_pixels_drawing(zone_pixels, custom_marking_zone_width(zone), saved?["emissive"], custom_marking_zone_height(zone)) : list("drawing" = saved)
		.[zone] = list("drawing" = encoded["drawing"], "changed" = changed, "error" = encoded["error"] ? "There are more than [CUSTOM_SPRITE_MAX_COLORS] colors on the [LOWER_TEXT(GLOB.custom_marking_zone_labels[zone])]." : null)

/**
 * Encodes one region's pixels as a canonical, literal-color drawing. A tall region's drawing keeps 32 rows while
 * nothing is painted above them.
 *
 * Returns list("drawing" = drawing, or null when nothing is painted), or list("error" = TRUE)
 * when the region would need more than CUSTOM_SPRITE_MAX_COLORS colors.
 */
/proc/custom_sprite_pixels_drawing(list/pixels, width, emissive, height = 32)
	var/list/palette = list()
	// Color -> its character in the grids.
	var/list/characters = list()
	var/list/grids = list()
	// The highest row with paint decides the height.
	var/above = width * (height - 32)
	var/tall = FALSE
	for(var/direction in GLOB.custom_style_directions)
		var/list/cells = list()
		var/painted = FALSE
		for(var/color in pixels[direction])
			if(!color)
				cells += "0"
				continue
			var/character = characters[color]
			if(!character)
				if(length(palette) >= CUSTOM_SPRITE_MAX_COLORS)
					return list("error" = TRUE)
				palette += color
				character = copytext(CUSTOM_SPRITE_INDEX_ALPHABET, length(palette) + 1, length(palette) + 2)
				characters[color] = character
			tall ||= length(cells) < above
			cells += character
			painted = TRUE
		if(painted)
			grids[direction] = jointext(cells, "")
	if(!length(grids))
		return list("drawing" = null)
	var/saved_height = tall ? height : 32
	var/list/directions = list()
	for(var/direction, grid in grids)
		directions[direction] = custom_sprite_encode_grid(copytext(grid, width * (height - saved_height) + 1), length(palette), width * saved_height)
	// Tall drawings always name their filter, as custom_sprite_validate() has them.
	return list("drawing" = list("version" = custom_sprite_version(width, length(palette), saved_height), "palette" = palette, "tint" = tall ? "#ffffff" : null, "dirs" = directions, "emissive" = custom_sprite_emissive_settings(emissive)))
