/obj/item
	/// Whether a grid panel may straighten this item's art when it is drawn on a diagonal; see get_storage_art_turn().
	var/storage_art_straighten = TRUE

/// Straightenings of diagonal sprites, keyed "[icon file]|[icon state]": each a /datum/grid_inventory_straightening,
/// pending or made. See grid_inventory_straightening().
GLOBAL_LIST_EMPTY(grid_inventory_straightened)

/// One sprite's straightening by RotSprite, which a background job makes; see grid_inventory_straighten_sprite().
/datum/grid_inventory_straightening
	/// The straightened art as a resource file, on an even canvas, once made.
	var/art
	/// The box around the straightened art's visible pixels, as list(x1, y1, x2, y2), once made.
	var/list/bounds
	/// Weak references to the displays that drew the sprite unstraightened while the art was being made. Each draws it
	/// again once it is ready; see /atom/movable/screen/grid_inventory_art/proc/straightened_art_ready().
	var/list/waiting = list()

/**
 * Returns the clockwise turn, in degrees, that a grid panel gives this item's art to stand it upright: the turn
 * grid_inventory_straighten_turn() gives its sprite, or 0 when the item is never straightened. Clothing, an item drawn
 * with its dedicated storage art, an item whose inventory appearance has overlays, which would not turn with it, an item
 * drawn with a runtime-generated icon, and a type with storage_art_straighten off are never straightened.
 */
/obj/item/proc/get_storage_art_turn()
	if(isclothing(src) || !storage_art_straighten || (storage_inventory_icon && can_use_storage_inventory_art()) || length(get_storage_inventory_overlays()))
		return 0
	return grid_inventory_straighten_turn(icon, icon_state)

/**
 * Returns whether a type's weight-class default footprint lies long side down: whether the visible pixels of its art,
 * as the type sets it, are wider than they are tall. Art drawn on a diagonal stands, since a panel straightens it
 * upright, unless the type is never straightened; see get_storage_art_turn(). A type whose art cannot be measured
 * stands, as every default footprint did before. Worked out once per type, from its own sprite facing south, so changing
 * an instance's art never reshapes it. See /obj/item/proc/get_storage_footprint().
 *
 * Arguments:
 * - item_type: An /obj/item type.
 */
/proc/grid_inventory_lies_flat(obj/item/item_type)
	var/static/list/lying = list()
	. = lying[item_type]
	if(!isnull(.))
		return
	var/icon_file = initial(item_type.icon)
	var/icon_state = initial(item_type.icon_state)
	var/list/bounds = grid_inventory_visible_bounds(icon_file, icon_state)
	. = FALSE
	if(bounds && bounds[3] - bounds[1] > bounds[4] - bounds[2])
		. = !initial(item_type.storage_art_straighten) || ispath(item_type, /obj/item/clothing) || !grid_inventory_straighten_turn(icon_file, icon_state)
	lying[item_type] = .

/**
 * Returns the clockwise turn, in degrees, that stands a sprite's long axis upright: -45 for art drawn along a "/"
 * diagonal, 45 for art drawn along a "\" one, and 0 for anything else.
 *
 * A sprite is diagonal when the principal axis of its visible pixels lies within 20 degrees of 45 either way, and its
 * elongation, the square root of the ratio of the variances along and across that axis, is at least 1.8. It measures the
 * first frame of the state the map draws, facing south, and caches the verdict per file and state. A runtime-generated
 * icon has no file to cache it by and is never straightened, so it gets 0.
 *
 * Arguments:
 * - icon_file: An icon file.
 * - icon_state: The state to measure.
 */
/proc/grid_inventory_straighten_turn(icon_file, icon_state)
	var/file_key = grid_inventory_icon_key(icon_file)
	if(!file_key)
		return 0
	var/static/list/turns = list()
	var/key = "[file_key]|[icon_state]"
	. = turns[key]
	if(!isnull(.))
		return
	. = 0
	var/list/bounds = grid_inventory_visible_bounds(icon_file, icon_state)
	if(bounds)
		var/icon/frame = icon(icon_file, grid_inventory_drawn_state(icon_file, icon_state), SOUTH, 1)
		var/list/points_x = list()
		var/list/points_y = list()
		for(var/y in bounds[2] to bounds[4])
			for(var/x in bounds[1] to bounds[3])
				if(frame.GetPixel(x, y))
					points_x += x
					points_y += y
		var/count = length(points_x)
		var/mean_x = 0
		var/mean_y = 0
		for(var/index in 1 to count)
			mean_x += points_x[index]
			mean_y += points_y[index]
		mean_x /= count
		mean_y /= count
		// Second moments about the mean; their common scale cancels out of the angle and the ratio below.
		var/spread_xx = 0
		var/spread_yy = 0
		var/spread_xy = 0
		for(var/index in 1 to count)
			var/offset_x = points_x[index] - mean_x
			var/offset_y = points_y[index] - mean_y
			spread_xx += offset_x * offset_x
			spread_yy += offset_y * offset_y
			spread_xy += offset_x * offset_y
		// The principal axis, anticlockwise from east with y up, and the variances along and across it.
		var/angle = arctan(spread_xx - spread_yy, 2 * spread_xy) / 2
		var/half_sum = (spread_xx + spread_yy) / 2
		var/half_gap = sqrt(((spread_xx - spread_yy) / 2) ** 2 + spread_xy ** 2)
		if(abs(abs(angle) - 45) <= 20 && half_sum + half_gap >= 1.8 ** 2 * (half_sum - half_gap))
			. = angle > 0 ? -45 : 45
	turns[key] = .

/**
 * Returns a diagonal sprite's straightening, queueing it on the first request: a background job straightens the sprite
 * on the next tick, so no request ever waits for it; see grid_inventory_straighten_sprite(). Straightenings are kept per
 * sprite for the round. Null for a sprite that is not straightened; see grid_inventory_straighten_turn().
 *
 * Arguments:
 * - icon_file: An icon file.
 * - icon_state: The sprite's state.
 */
/proc/grid_inventory_straightening(icon_file, icon_state)
	var/turn = grid_inventory_straighten_turn(icon_file, icon_state)
	if(!turn)
		return null
	var/key = "[icon_file]|[icon_state]"
	var/datum/grid_inventory_straightening/straightening = GLOB.grid_inventory_straightened[key]
	if(!straightening)
		straightening = new
		GLOB.grid_inventory_straightened[key] = straightening
		addtimer(CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(grid_inventory_straighten_sprite), straightening, icon_file, icon_state, turn), 0)
	return straightening

/**
 * Returns a sprite straightened by RotSprite, as a resource file on an even canvas, or null until its background job has
 * made it; see grid_inventory_straightening(). The first request queues the job and returns at once, so a panel draws
 * the sprite's own art meanwhile.
 *
 * Arguments:
 * - icon_file: An icon file whose sprite grid_inventory_straighten_turn() straightens.
 * - icon_state: The state to straighten.
 */
/proc/grid_inventory_straightened_art(icon_file, icon_state)
	var/datum/grid_inventory_straightening/straightening = grid_inventory_straightening(icon_file, icon_state)
	return straightening?.art

/**
 * Straightens a sprite by RotSprite in the background, keeps the art with its visible bounds, then draws again every
 * display that drew the sprite unstraightened meanwhile. It yields with CHECK_TICK, so it never stalls a tick. A 32x32
 * sprite takes about 20 ms of work, once per round.
 *
 * Arguments:
 * - straightening: The sprite's straightening, which receives the art.
 * - icon_file, icon_state: The sprite.
 * - turn: The clockwise turn that stands it upright, from grid_inventory_straighten_turn().
 */
/proc/grid_inventory_straighten_sprite(datum/grid_inventory_straightening/straightening, icon_file, icon_state, turn)
	var/icon/straightened = grid_inventory_rotsprite(icon(icon_file, grid_inventory_drawn_state(icon_file, icon_state), SOUTH, 1), turn)
	straightening.bounds = grid_inventory_frame_bounds(straightened)
	straightening.art = fcopy_rsc(straightened)
	for(var/datum/weakref/waiting_ref as anything in straightening.waiting)
		var/atom/movable/screen/grid_inventory_art/display = waiting_ref.resolve()
		display?.straightened_art_ready()
	straightening.waiting = null

/**
 * Returns a sprite turned by RotSprite, a turn that keeps pixel art crisp where a plain turn zippers thin lines, on a
 * canvas one and a half times its longer side, rounded up to even, so the turned sprite's ends always fit and its centre
 * lies on a pixel corner.
 *
 * Scale2x scales the sprite up eight times in three passes, following its edges instead of blurring them, and one pass
 * turns it and samples it back down: each output pixel takes the scaled-up pixel under its centre. Only the first
 * Scale2x pass runs in full. A four-times pixel is worked out when a sample first needs it and kept, and an eight-times
 * pixel only at its sample, which is about 20 ms for a 32x32 sprite instead of 50 ms. Yields with CHECK_TICK.
 *
 * Arguments:
 * - frame: The sprite, a single frame.
 * - turn: The clockwise turn, in degrees.
 */
/proc/grid_inventory_rotsprite(icon/frame, turn)
	var/width = frame.Width()
	var/height = frame.Height()
	// Colours in rows from the top, each "#rrggbb", "#rrggbbaa" or null for transparent.
	var/list/pixels = new /list(width * height)
	var/index = 1
	for(var/row in 0 to height - 1)
		for(var/x in 1 to width)
			pixels[index++] = frame.GetPixel(x, height - row)
		CHECK_TICK
	var/list/twice = grid_inventory_scale2x(pixels, width, height)
	var/width2 = width * 2
	var/height2 = height * 2
	var/width4 = width * 4
	var/height4 = height * 4
	var/height8 = height * 8
	var/list/four_times = new /list(width4 * height4)
	var/canvas = 2 * ceil(max(width, height) * 3 / 4)
	var/list/turned = new /list(canvas * canvas)
	var/cos_turn = cos(turn)
	var/sin_turn = sin(turn)
	var/half = canvas / 2
	for(var/y in 0 to canvas - 1)
		var/ry = y + 0.5 - half
		for(var/x in 0 to canvas - 1)
			var/rx = x + 0.5 - half
			// The point under this pixel's centre, turned back onto the sprite, with y up from its bottom-left corner.
			var/u = width / 2 + cos_turn * rx - sin_turn * ry
			var/v = height / 2 + sin_turn * rx + cos_turn * ry
			if(u < 0 || u >= width || v < 0 || v >= height)
				continue
			// The eight-times pixel there, from the top-left, and the four-times pixel it quarters.
			var/big_x = floor(u * 8)
			var/big_y = height8 - 1 - floor(v * 8)
			var/x4 = big_x >> 1
			var/y4 = big_y >> 1
			var/centre = grid_inventory_rotsprite_pixel(four_times, twice, width2, height2, x4, y4)
			var/above = y4 > 0 ? grid_inventory_rotsprite_pixel(four_times, twice, width2, height2, x4, y4 - 1) : null
			var/below = y4 < height4 - 1 ? grid_inventory_rotsprite_pixel(four_times, twice, width2, height2, x4, y4 + 1) : null
			var/left = x4 > 0 ? grid_inventory_rotsprite_pixel(four_times, twice, width2, height2, x4 - 1, y4) : null
			var/right = x4 < width4 - 1 ? grid_inventory_rotsprite_pixel(four_times, twice, width2, height2, x4 + 1, y4) : null
			var/colour = centre
			if(big_y & 1)
				if(big_x & 1)
					if(right == below && right != above && below != left)
						colour = below
				else if(below == left && below != right && left != above)
					colour = left
			else if(big_x & 1)
				if(above == right && above != left && right != below)
					colour = right
			else if(left == above && left != below && above != right)
				colour = above
			turned[(canvas - 1 - y) * canvas + x + 1] = colour
		CHECK_TICK
	var/icon/result = icon('icons/blanks/32x32.dmi', "nothing")
	result.Crop(1, 1, canvas, canvas)
	index = 1
	for(var/row in 0 to canvas - 1)
		for(var/x in 1 to canvas)
			var/colour = turned[index++]
			if(colour)
				result.DrawBox(colour, x, canvas - row)
		CHECK_TICK
	return result

/**
 * Returns one pass of Scale2x over a sprite, as a list twice as wide and twice as tall in the same layout. Each pixel
 * becomes four: a corner takes a neighbour's colour when the two neighbours touching it agree and the other two differ
 * from them, and the pixel's own colour otherwise. Outside the sprite counts as transparent. Yields with CHECK_TICK.
 *
 * Arguments:
 * - pixels: The sprite's colours, in rows from the top.
 * - width, height: The sprite's size in pixels.
 */
/proc/grid_inventory_scale2x(list/pixels, width, height)
	var/out_width = width * 2
	var/list/scaled = new /list(out_width * height * 2)
	for(var/y in 0 to height - 1)
		var/row = y * width
		for(var/x in 0 to width - 1)
			var/centre = pixels[row + x + 1]
			var/above = y > 0 ? pixels[row - width + x + 1] : null
			var/below = y < height - 1 ? pixels[row + width + x + 1] : null
			var/left = x > 0 ? pixels[row + x] : null
			var/right = x < width - 1 ? pixels[row + x + 2] : null
			var/top_left = centre
			var/top_right = centre
			var/bottom_left = centre
			var/bottom_right = centre
			if(left == above && left != below && above != right)
				top_left = above
			if(above == right && above != left && right != below)
				top_right = right
			if(below == left && below != right && left != above)
				bottom_left = left
			if(right == below && right != above && below != left)
				bottom_right = below
			var/corner = 2 * y * out_width + 2 * x + 1
			scaled[corner] = top_left
			scaled[corner + 1] = top_right
			scaled[corner + out_width] = bottom_left
			scaled[corner + out_width + 1] = bottom_right
		CHECK_TICK
	return scaled

/**
 * Returns one pixel of a Scale2x pass over a sprite, without scaling the rest; see grid_inventory_scale2x().
 *
 * Arguments:
 * - pixels: The sprite's colours, in rows from the top.
 * - width, height: The sprite's size in pixels.
 * - x, y: The scaled pixel, counted from 0 at the top-left.
 */
/proc/grid_inventory_scale2x_pixel(list/pixels, width, height, x, y)
	var/source_x = x >> 1
	var/source_y = y >> 1
	var/row = source_y * width
	var/centre = pixels[row + source_x + 1]
	var/above = source_y > 0 ? pixels[row - width + source_x + 1] : null
	var/below = source_y < height - 1 ? pixels[row + width + source_x + 1] : null
	var/left = source_x > 0 ? pixels[row + source_x] : null
	var/right = source_x < width - 1 ? pixels[row + source_x + 2] : null
	if(y & 1)
		if(x & 1)
			if(right == below && right != above && below != left)
				return below
		else if(below == left && below != right && left != above)
			return left
	else if(x & 1)
		if(above == right && above != left && right != below)
			return right
	else if(left == above && left != below && above != right)
		return above
	return centre

/**
 * Returns a pixel of a sprite scaled four times by Scale2x, working it out from the twice-scaled sprite the first time
 * and keeping it; see grid_inventory_rotsprite().
 *
 * Arguments:
 * - four_times: The kept four-times pixels, in rows from the top, with "" for transparent and null for not yet worked out.
 * - twice: The twice-scaled sprite's colours, in rows from the top.
 * - width2, height2: The twice-scaled sprite's size in pixels.
 * - x, y: The four-times pixel, counted from 0 at the top-left.
 */
/proc/grid_inventory_rotsprite_pixel(list/four_times, list/twice, width2, height2, x, y)
	var/index = y * width2 * 2 + x + 1
	var/colour = four_times[index]
	if(isnull(colour))
		colour = grid_inventory_scale2x_pixel(twice, width2, height2, x, y) || ""
		four_times[index] = colour
	return colour || null
