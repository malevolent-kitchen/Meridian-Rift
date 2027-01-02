/// Bounded cache of paint clipped to bodyparts and their split leg layers, and of taur silhouettes.
GLOBAL_LIST_EMPTY(custom_sprite_limb_icons)

/// A blank in every editable direction, including bald hairstyles without an icon state.
/// Insert() alone leaves an empty icon reporting 0x0, so seed its dimensions from the blank.
/proc/custom_sprite_blank_icon(width = 32, height = 32)
	var/icon/blank = icon('icons/blanks/32x32.dmi', "nothing")
	if(width != 32 || height != 32)
		blank.Crop(1, 1, width, height)
	var/icon/result = icon(blank)
	for(var/direction in GLOB.cardinals)
		result.Insert(blank, "", direction)
	return result

/**
 * Clip in body coordinates before flattening can expand a wide or offset overlay's origin. A tall
 * canvas reaches above the tile, and `shift_x` and `shift_z` move the whole window the way a lifted
 * hairstyle moves the paint drawn over it.
 */
/proc/custom_sprite_flat_icon(image/appearance, direction, width = 32, height = 32, shift_x = 0, shift_z = 0)
	var/margin = (width - 32) / 2
	return getFlatIcon(appearance, defdir = direction, no_anim = TRUE, clip_bounds = list(1 - margin + shift_x, 1 + shift_z, 32 + margin + shift_x, height + shift_z))

/// Where the editors' pictures are drawn. tmp/ is cleared every round.
#define CUSTOM_SPRITE_PICTURE_DIR "tmp/custom_sprite_pictures/"
/// How many letters of recipes count as a character preview's drawing; see iconforge_drawn(). iconforge keeps up to 2 bytes for each.
#define CUSTOM_SPRITE_DRAWING_LETTERS 60000

/// The editors' views as custom_sprite_view_recipes() draws them, in GLOB.cardinals order, which their pictures are published in.
GLOBAL_LIST_INIT(custom_sprite_view_facings, list("1" = NORTH, "2" = SOUTH, "4" = EAST, "8" = WEST))

/**
 * A look in custom_sprite_flat_icon()'s window, facing each of the editors' views, from one universal icon walk:
 * view -> iconforge recipe. custom_sprite_draw_recipes() draws them.
 */
/proc/custom_sprite_view_recipes(image/appearance, width = 32, height = 32, shift_x = 0, shift_z = 0)
	var/datum/universal_icon/flat = get_flat_uni_icon(appearance, UP, grow = TRUE)
	// The window's corners from the look's own lower left pixel, then from where the grown canvas starts.
	var/margin = (width - 32) / 2
	var/flat_x1 = isnull(flat.flat_x1) ? 1 : flat.flat_x1
	var/flat_y1 = isnull(flat.flat_y1) ? 1 : flat.flat_y1
	flat.crop(2 - margin + shift_x - flat_x1, 2 + shift_z - flat_y1, 33 + margin + shift_x - flat_x1, 1 + height + shift_z - flat_y1)
	return uni_icon_facings_json(flat, GLOB.custom_sprite_view_facings)

/**
 * Draws recipes with iconforge, a picture each, on the main thread: a few tenths of a millisecond per picture,
 * where getFlatIcon() takes several for one view of a body. Each PNG goes to `publish`, a data URL of it when
 * there's none. Returns view -> what publish made of it.
 *
 * With a `name`, the files are kept where custom_sprite_picture_path() says, each drawing under the name
 * overwriting the last: making and deleting a file costs more than drawing the picture. Their owner deletes them
 * with custom_sprite_forget_pictures(). Without one, each file is deleted once published.
 */
/proc/custom_sprite_draw_recipes(list/recipes, datum/callback/publish, name)
	. = list()
	var/static/drawn = 0
	var/kept = !!name
	if(!kept)
		name = "picture[++drawn]"
	for(var/view, recipe in recipes)
		var/path = custom_sprite_draw_file("[name]_[view]", "{\"[view]\":[recipe]}")
		if(!path)
			continue
		.[view] = publish ? publish.Invoke(path) : custom_sprite_picture_url(path)
		if(!kept)
			fdel(path)

/**
 * Has iconforge draw pictures of one size into one file.
 *
 * Arguments:
 * - name: The file's name, without the size and the ending it gets.
 * - pictures: Each picture's name and recipe, as json.
 * - dmi: Whether it's an icon file other recipes take the pictures from, rather than a PNG.
 *
 * Returns the file's path, or null when it couldn't be drawn.
 */
/proc/custom_sprite_draw_file(name, pictures, dmi = FALSE)
	var/result = rustg_iconforge_generate(CUSTOM_SPRITE_PICTURE_DIR, name, pictures, FALSE, dmi, TRUE)
	iconforge_drawn(length(pictures) / CUSTOM_SPRITE_DRAWING_LETTERS)
	var/list/output = findtext(result, "{", 1, 2) ? json_decode(result) : null
	var/list/sizes = output?["sizes"]
	if(length(sizes) != 1)
		stack_trace("A custom sprite picture couldn't be drawn: [output?["error"] || result]")
		return null
	if(output["error"])
		log_asset("Custom sprite picture: [output["error"]]")
	return "[CUSTOM_SPRITE_PICTURE_DIR][name]_[sizes[1]].[dmi ? "dmi" : "png"]"

/// Where custom_sprite_draw_recipes() keeps the picture of one view drawn under a name; `size` is "[width]x[height]".
/proc/custom_sprite_picture_path(name, view, size)
	return "[CUSTOM_SPRITE_PICTURE_DIR][name]_[view]_[size].png"

/// Deletes the pictures kept under a name, and under any name it begins.
/proc/custom_sprite_forget_pictures(name)
	var/prefix = "[name]_"
	var/prefix_end = length(prefix) + 1
	for(var/file in flist(CUSTOM_SPRITE_PICTURE_DIR))
		if(findtext(file, prefix, 1, prefix_end))
			fdel("[CUSTOM_SPRITE_PICTURE_DIR][file]")

/// A drawn PNG as the data URL a window shows.
/proc/custom_sprite_picture_url(path)
	return "data:image/png;base64,[rustg_hash_file(RUSTG_HASH_BASE64, path)]"

/// A drawn PNG as a native icon, for reading its pixels.
/proc/custom_sprite_picture_icon(path)
	return icon(file(path))

#undef CUSTOM_SPRITE_PICTURE_DIR
#undef CUSTOM_SPRITE_DRAWING_LETTERS

/**
 * Where a body's hair, and custom hair painted over it, are drawn from the tile, as list(x, z) pixels.
 * A hairstyle drawn above the head, such as Afro (Huge), lifts both, as the species' hair offset does.
 * `style` names a hairstyle other than the body's own.
 */
/proc/custom_sprite_hair_lift(mob/living/carbon/human/body, style)
	var/datum/sprite_accessory/hair/hairstyle = SSaccessories.hairstyles_list[style || body.hairstyle]
	var/list/lift = list(0, hairstyle?.y_offset || 0)
	var/list/offsets = body.dna?.species?.offset_features
	if(LAZYFIND(offsets, OFFSET_HAIR))
		lift[1] += offsets[OFFSET_HAIR][INDEX_W]
		lift[2] += offsets[OFFSET_HAIR][INDEX_Z]
	return lift

/// A copy of a 32-row icon grown to `height` rows, its top row repeated upward, so hair masks and gradients carry on over tall paint.
/proc/custom_sprite_extend_up(icon/source, height)
	var/icon/result = icon(source)
	var/source_height = result.Height()
	if(height <= source_height)
		return result
	var/icon/top_row = icon(source)
	top_row.Crop(1, source_height, result.Width(), source_height)
	result.Crop(1, 1, result.Width(), height)
	for(var/y in source_height + 1 to height)
		result.Blend(top_row, ICON_OVERLAY, 1, y)
	return result

/// Keep runtime caches bounded. Callers treat cached icons/lists as immutable.
/proc/custom_sprite_cache_put(list/cache, key, value, limit = 256)
	if(length(cache) >= limit && !(key in cache))
		cache.Cut(1, 2)
	cache[key] = value
	return value

/// Sample the most frequent opaque shades from all four authored directions.
/proc/custom_sprite_sample_palette(icon_file, icon_state)
	// Bounded cache of palettes sampled from existing sprites.
	var/static/list/palettes = list()
	var/key = "[icon_file]|[icon_state]"
	var/list/cached = palettes[key]
	if(cached)
		return cached.Copy()
	var/list/counts = list()
	if(icon_file && icon_exists(icon_file, icon_state))
		var/icon/source = icon(icon_file, icon_state)
		for(var/direction in GLOB.cardinals)
			for(var/y in 1 to min(32, source.Height()))
				for(var/x in 1 to min(32, source.Width()))
					var/pixel = source.GetPixel(x, y, "", direction)
					if(!pixel)
						continue
					var/list/channels = split_color(pixel)
					if(channels[4] < 128)
						continue
					var/color = LOWER_TEXT(rgb(channels[1], channels[2], channels[3]))
					counts[color]++
	var/list/palette = list()
	while(length(counts) && length(palette) < 15)
		var/most_frequent
		for(var/color, count in counts)
			if(isnull(most_frequent) || count > counts[most_frequent])
				most_frequent = color
		palette += most_frequent
		counts -= most_frequent
	if(!length(palette))
		palette = list("#ffffff", "#d8d8d8", "#b0b0b0")
	custom_sprite_cache_put(palettes, key, palette)
	return palette.Copy()

/// Match the Custom palette's frontend multiplication and nearest-integer channel rounding.
/proc/custom_sprite_tint_color(color, tint)
	if(!tint)
		return color
	var/list/color_rgb = rgb2num(color)
	var/list/tint_rgb = rgb2num(tint)
	return rgb(round(color_rgb[1] * tint_rgb[1] / 255 + 0.5), round(color_rgb[2] * tint_rgb[2] / 255 + 0.5), round(color_rgb[3] * tint_rgb[3] / 255 + 0.5))

/// A sampled shade multiplied by a colour's channels, exactly as painted hair shades have always been built. Not
/// custom_sprite_tint_color(): that rounds as the window does, and recolours match paint by these exact values.
/proc/custom_sprite_shade(shade, list/tint_rgb)
	var/list/shade_rgb = rgb2num(shade)
	return rgb(shade_rgb[1] * tint_rgb[1] / 255, shade_rgb[2] * tint_rgb[2] / 255, shade_rgb[3] * tint_rgb[3] / 255)

/// Bake effective hair color into source shades; gradients already supply their own RGB.
/proc/custom_sprite_sample_hair_palette(datum/sprite_accessory/hair/hairstyle, obj/item/bodypart/head/head, target = "hair")
	var/list/palette = custom_sprite_sample_palette(hairstyle?.icon, hairstyle?.icon_state)
	if(!head)
		return palette
	var/list/hair_rgb = rgb2num(target == "facial_hair" ? head.facial_hair_color : head.get_rendered_hair_color())
	var/list/shades = palette
	palette = list()
	for(var/shade in shades)
		palette |= custom_sprite_shade(shade, hair_rgb)
	var/gradient_key = custom_style_gradient_key(target)
	var/gradient_style = head.get_hair_gradient_style(gradient_key)
	if(gradient_style == SPRITE_ACCESSORY_NONE || !custom_style_hair_gradients(target)[gradient_style])
		return palette
	var/gradient_color = custom_sprite_color(head.get_hair_gradient_color(gradient_key))
	if(gradient_color)
		palette |= gradient_color
	return palette

/// The hairstyle's shades tinted by a hair look's color, in sampling order and without merging.
/// Palettes dedupe these; recolors need the positions to line up between two looks.
/proc/custom_style_hair_shades(list/hair, target = "hair")
	var/datum/sprite_accessory/hair/hairstyle = custom_style_hair_accessories(target)[hair?["style"]]
	var/list/hair_rgb = rgb2num(custom_sprite_color(hair?["color"]) || "#000000")
	var/list/shades = list()
	for(var/shade in custom_sprite_sample_palette(hairstyle?.icon, hairstyle?.icon_state))
		shades += custom_sprite_shade(shade, hair_rgb)
	return shades

/**
 * Maps painted hair shades from one base hair look to another.
 *
 * Only a recolor of the same hairstyle maps: different hairstyles have their own shades, so their
 * paint keeps the colors it was drawn with. Shades that collapse onto one color under the old look
 * are ambiguous and left alone, as are the account's saved custom colors.
 *
 * Returns list(old color = new color), or null when nothing should move.
 */
/proc/custom_style_hair_color_map(list/old_hair, list/new_hair, list/protected_colors, target = "hair")
	if(!old_hair || !new_hair || old_hair["style"] != new_hair["style"])
		return null
	var/list/map = list()
	var/list/ambiguous = list()
	var/list/old_shades = custom_style_hair_shades(old_hair, target)
	var/list/new_shades = custom_style_hair_shades(new_hair, target)
	for(var/index in 1 to min(length(old_shades), length(new_shades)))
		var/painted = old_shades[index]
		var/recolored = new_shades[index]
		if(map[painted] && map[painted] != recolored)
			ambiguous |= painted
		map[painted] = recolored
	var/gradient_style = old_hair["gradient_style"]
	if(gradient_style == new_hair["gradient_style"] && gradient_style != SPRITE_ACCESSORY_NONE && old_hair["gradient_color"] != new_hair["gradient_color"])
		map[old_hair["gradient_color"]] = new_hair["gradient_color"]
	for(var/color in ambiguous + protected_colors)
		map -= color
	// Identity candidates also establish ambiguity, but have no work left once it is resolved.
	for(var/color in map.Copy())
		if(map[color] == color)
			map -= color
	return length(map) ? map : null

/// Paints a drawing into a workspace's frames, centred on a wider canvas and at the bottom of a taller one.
/proc/custom_sprite_hydrate(datum/sprite_editor_workspace/workspace, list/drawing, layer = 1, list/views = drawing?["dirs"])
	if(!drawing)
		return
	var/list/palette = drawing["palette"]
	var/width = custom_sprite_width(drawing)
	var/height = custom_sprite_height(drawing)
	// Centered on a wider canvas; at the bottom of a taller one, where the body is.
	var/offset_x = (workspace.width - width) / 2
	var/offset_y = workspace.height - height
	// Grid character -> pixel value, worked out once rather than for every pixel.
	var/list/pixel_values = list()
	for(var/character, index in custom_sprite_index_values())
		if(index > length(palette))
			break
		pixel_values[character] = index ? "[palette[index]]ff" : "#00000000"
	for(var/direction, encoded in views)
		var/grid = custom_sprite_decode_grid(encoded, length(palette), width * height)
		if(!grid)
			continue
		var/list/frame = workspace.layers[layer]["data"][direction]
		for(var/y in 1 to height)
			var/list/row = frame[y + offset_y]
			var/position = (y - 1) * width
			for(var/x in 1 to width)
				row[x + offset_x] = pixel_values[copytext(grid, position + x, position + x + 1)]

/// Called by debounced previews and appearance rendering, never by the per-stroke UI payload. Throwaway drawings skip the cache.
/proc/custom_sprite_paint_icon(list/drawing, cache = TRUE)
	// Bounded cache of decoded drawing icons shared by appearance renderers.
	var/static/list/paint_icons = list()
	if(!drawing)
		return null
	var/key = custom_sprite_pixel_hash(drawing)
	var/icon/cached = paint_icons[key]
	if(cached)
		return cached
	var/list/palette = drawing["palette"]
	var/width = custom_sprite_width(drawing)
	var/height = custom_sprite_height(drawing)
	var/icon/paint = custom_sprite_blank_icon(width, height)
	for(var/direction in GLOB.cardinals)
		var/grid = custom_sprite_decode_grid(drawing["dirs"]["[direction]"], length(palette), width * height)
		if(!grid)
			continue
		var/icon/frame = icon(paint, "", direction)
		// Paint opaque horizontal runs directly, without an editor workspace or temporary files.
		for(var/y in 0 to height - 1)
			var/row = copytext(grid, y * width + 1, (y + 1) * width + 1)
			for(var/x = 1; x <= width;)
				var/pixel = copytext(row, x, x + 1)
				var/run = spantext(row, pixel, x)
				if(pixel != "0")
					var/index = findtextEx(CUSTOM_SPRITE_INDEX_ALPHABET, pixel) - 1
					frame.DrawBox(palette[index], x, height - y, x + run - 1, height - y)
				x += run
		paint.Insert(frame, "", direction)
	return cache ? custom_sprite_cache_put(paint_icons, key, paint) : paint

/// Raw limb geometry, using exactly the state selection in get_limb_icon().
/proc/custom_sprite_limb_state(obj/item/bodypart/limb, auxiliary = FALSE)
	if(auxiliary)
		return "[limb.limb_id]_[limb.aux_zone]"
	var/state = "[limb.limb_id]_[limb.body_zone]"
	if(limb.is_dimorphic)
		state += "_[limb.limb_gender]"
	if(limb.bodyshape & BODYSHAPE_DIGITIGRADE)
		state += "_[ICON_KEY_DIGI]"
	return state

/// The icon file this limb draws from: its greyscale sheet when it should draw greyscale, else its static one.
/obj/item/bodypart/proc/custom_sprite_icon_file()
	return should_draw_greyscale && icon_greyscale ? icon_greyscale : icon_static

/// White RGB and original alpha: multiplying by this clips without darkening the paint.
/proc/custom_sprite_silhouette(obj/item/bodypart/limb, auxiliary = FALSE)
	var/icon_file = limb.custom_sprite_icon_file()
	var/state = custom_sprite_limb_state(limb, auxiliary)
	if(!icon_file || !icon_exists(icon_file, state))
		return icon('icons/blanks/32x32.dmi', "nothing")
	var/icon/mask = icon(icon_file, state)
	mask.MapColors(0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,1, 1,1,1,0)
	return mask

/// Inclusive bounds in the editor's top-left coordinate system.
/proc/custom_sprite_icon_bounds(icon/source, direction)
	var/width = source.Width()
	var/height = source.Height()
	var/min_x = width
	var/min_y = height
	var/max_x = -1
	var/max_y = -1
	for(var/y in 0 to height - 1)
		for(var/x in 0 to width - 1)
			if(!source.GetPixel(x + 1, height - y, "", direction))
				continue
			min_x = min(min_x, x)
			min_y = min(min_y, y)
			max_x = max(max_x, x)
			max_y = max(max_y, y)
	return max_x < 0 ? null : list(min_x, min_y, max_x, max_y)

/// Full canvas for hair and facial hair; per-view locks are applied separately.
/proc/custom_sprite_canvas_bounds(width = 32, height = 32)
	. = list()
	for(var/direction in GLOB.cardinals)
		.["[direction]"] = list(0, 0, width - 1, height - 1)

/// The taur organ owns its visible body; its two leg placeholders have no paintable pixels.
/proc/custom_sprite_taur_overlay(mob/living/carbon/human/body)
	var/obj/item/organ/taur_body/organ = body?.get_organ_slot(ORGAN_SLOT_EXTERNAL_TAUR)
	return organ?.bodypart_overlay

/**
 * Returns the taur body's render key without its dirt's entries (DIRT_PRIVATE_KEY). Paint is clipped to the body's own
 * images, which dirt leaves alone.
 */
/proc/custom_sprite_taur_key(datum/bodypart_overlay/mutant/taur_body/taur, obj/item/bodypart/chest)
	. = list()
	for(var/entry in taur.icon_render_key(chest))
		// the emissive entries are numbers
		if(!istext(entry) || !findtextEx(entry, DIRT_PRIVATE_KEY))
			. += entry

/// Native taur geometry in its centered 64 by 32 frame, shared by editing and rendering.
/proc/custom_sprite_taur_silhouette(mob/living/carbon/human/body, layer_index)
	var/datum/bodypart_overlay/mutant/taur_body/taur = custom_sprite_taur_overlay(body)
	var/obj/item/bodypart/chest = body.get_bodypart(BODY_ZONE_CHEST)
	if(!taur?.sprite_datum || !chest)
		return custom_sprite_blank_icon(CUSTOM_SPRITE_TAUR_WIDTH)
	var/key = "taur-silhouette|[json_encode(custom_sprite_taur_key(taur, chest))]|[chest.limb_gender]|[layer_index]"
	var/icon/cached = GLOB.custom_sprite_limb_icons[key]
	if(cached)
		return cached
	var/icon/silhouette = custom_sprite_blank_icon(CUSTOM_SPRITE_TAUR_WIDTH)
	for(var/native_layer, layer_value in taur.custom_sprite_layers())
		if(!isnull(layer_index) && native_layer != layer_index)
			continue
		for(var/image/part as anything in taur.get_images(chest, native_layer, -layer_value))
			var/icon/shape = icon(part.icon, part.icon_state)
			shape.MapColors(0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,1, 1,1,1,0)
			silhouette.Blend(shape, ICON_OVERLAY, part.pixel_x + part.pixel_w + 17, part.pixel_y + part.pixel_z + 1)
	return custom_sprite_cache_put(GLOB.custom_sprite_limb_icons, key, silhouette)

/// Arm rows above a hand's top edge that hand paint may still cover.
#define CUSTOM_SPRITE_HAND_ARM_ROWS 3

/// A hand's own pixels plus, with `wrist`, a short band of the arm just above them, so hand paint can't climb the arm.
/proc/custom_sprite_hand_silhouette(obj/item/bodypart/limb, wrist = TRUE)
	var/icon/result = custom_sprite_blank_icon()
	if(!limb.aux_zone)
		return result
	var/icon/hand = custom_sprite_silhouette(limb, TRUE)
	var/icon/arm = custom_sprite_silhouette(limb)
	for(var/direction in GLOB.cardinals)
		var/icon/frame = icon(hand, dir = direction)
		var/list/hand_bounds = wrist ? custom_sprite_icon_bounds(hand, direction) : null
		if(hand_bounds)
			var/icon/arm_frame = icon(arm, dir = direction)
			// Editor rows count down from the top; icon rows count up from the bottom.
			var/highest_row = 32 - max(0, hand_bounds[2] - CUSTOM_SPRITE_HAND_ARM_ROWS)
			if(highest_row < 32)
				arm_frame.DrawBox(null, 1, highest_row + 1, 32, 32)
			frame.Blend(arm_frame, ICON_OVERLAY)
		result.Insert(frame, "", direction)
	return result

#undef CUSTOM_SPRITE_HAND_ARM_ROWS

/// Compose geometry in the canvas frame without stretching or changing the body's origin. `wrist` gives a hand its wrist band.
/proc/custom_sprite_body_silhouette(mob/living/carbon/human/body, body_zone, width = 32, wrist = TRUE)
	var/icon/silhouette = custom_sprite_blank_icon(width)
	var/offset_x = (width - 32) / 2
	var/limb_zone = GLOB.custom_marking_hand_arms[body_zone] || body_zone
	for(var/obj/item/bodypart/limb as anything in body.bodyparts)
		if(limb.body_zone != limb_zone || limb.bodyshape & BODYSHAPE_TAUR || IS_STUMP(limb))
			continue
		if(limb_zone != body_zone)
			silhouette.Blend(custom_sprite_hand_silhouette(limb, wrist), ICON_OVERLAY, offset_x + 1, 1)
			continue
		silhouette.Blend(custom_sprite_silhouette(limb), ICON_OVERLAY, offset_x + 1, 1)
		if(limb.aux_zone)
			silhouette.Blend(custom_sprite_silhouette(limb, TRUE), ICON_OVERLAY, offset_x + 1, 1)
	if(body_zone == CUSTOM_MARKING_ZONE_TAUR)
		silhouette.Blend(custom_sprite_taur_silhouette(body), ICON_OVERLAY, offset_x - 15, 1)
	return silhouette

/// Each view's paintable area padded by one pixel, from row-string masks.
/proc/custom_sprite_mask_bounds(list/mask, width = 32)
	. = list()
	for(var/direction, rows in mask)
		var/height = length(rows)
		var/list/box = list(width, height, -1, -1)
		for(var/y in 1 to height)
			var/first = findtext(rows[y], "1")
			if(first)
				box = list(min(box[1], first - 1), min(box[2], y - 1), max(box[3], findlasttext(rows[y], "1") - 1), y - 1)
		.[direction] = box[3] < 0 ? null : list(max(0, box[1] - 1), max(0, box[2] - 1), min(width - 1, box[3] + 1), min(height - 1, box[4] + 1))

/**
 * What custom_sprite_body_draw_mask() draws a zone's silhouette from, as text: the canvas, the zone, and the icons and
 * states of the limbs that draw it. The same key draws the same mask, so it stands for the mask's rows in other keys.
 */
/proc/custom_sprite_body_draw_mask_key(mob/living/carbon/human/body, body_zone, width = 32, wrist = TRUE)
	var/list/geometry = list(width, body_zone, wrist)
	var/limb_zone = GLOB.custom_marking_hand_arms[body_zone] || body_zone
	for(var/obj/item/bodypart/limb as anything in body.bodyparts)
		if(limb.body_zone != limb_zone || limb.bodyshape & BODYSHAPE_TAUR || IS_STUMP(limb))
			continue
		geometry += list(limb.custom_sprite_icon_file(), custom_sprite_limb_state(limb), limb.aux_zone)
	if(body_zone == CUSTOM_MARKING_ZONE_TAUR)
		var/datum/bodypart_overlay/mutant/taur_body/taur = custom_sprite_taur_overlay(body)
		var/obj/item/bodypart/chest = body.get_bodypart(BODY_ZONE_CHEST)
		if(taur && chest)
			geometry += list(custom_sprite_taur_key(taur, chest), chest.limb_gender)
	return json_encode(geometry)

/// Row strings keep the wire payload small and test the same silhouette used by rendering. `wrist` gives a hand its wrist band.
/proc/custom_sprite_body_draw_mask(mob/living/carbon/human/body, body_zone, width = 32, wrist = TRUE)
	// Bounded cache of directional limb silhouettes used by editing masks.
	var/static/list/limb_masks = list()
	var/key = custom_sprite_body_draw_mask_key(body, body_zone, width, wrist)
	if(limb_masks[key])
		return limb_masks[key]
	return custom_sprite_cache_put(limb_masks, key, custom_sprite_icon_rows(custom_sprite_body_silhouette(body, body_zone, width, wrist), width))

/**
 * Each view of a 32-row icon as row strings from the top, `width` characters each: "0" where it's
 * clear and "1" where it has a pixel. With `ids` (colour -> region character) a pixel reads as its
 * colour's region instead, and a blend as the region custom_sprite_region_fallback() finds in `ordered`.
 */
/proc/custom_sprite_icon_rows(icon/source, width, list/ids, list/ordered)
	. = list()
	for(var/direction in GLOB.cardinals)
		var/list/rows = list()
		for(var/y in 0 to 31)
			var/list/row = list()
			for(var/x in 0 to width - 1)
				var/pixel = source.GetPixel(x + 1, 32 - y, "", direction)
				row += pixel ? (ids ? (ids[LOWER_TEXT(copytext(pixel, 1, 8))] || "[custom_sprite_region_fallback(ordered, x, y, direction)?[2] || 0]") : "1") : "0"
			rows += jointext(row, "")
		.["[direction]"] = rows

/**
 * One view of the cover looks as rows of marks: "0" where nothing covers the canvas's paint, else the
 * mark of the topmost look that does (custom_sprite_index_char(N) for looks[N]). Each pixel is judged
 * against the layer its own region's paint draws on, so a horn over a snout covers the snout's paint
 * and not the paint of anything over it. On that layer itself, a look covers the parts drawn before it.
 * Pixels no region owns stay clear.
 *
 * Arguments:
 * - looks: From custom_sprite_cover_looks(), lowest first.
 * - direction: The view.
 * - body_map: The canvas's custom_sprite_body_map().
 * - cache_key: From custom_sprite_cover_looks(), so the same looks reuse their rows across rebuilds and editors.
 * - bounds: 0-based, inclusive x0, y0, x1, y1: the drawable box pixel reads keep to. Outside it is clear.
 */
/proc/custom_sprite_cover_rows(list/looks, direction, datum/custom_sprite_body_map/body_map, cache_key, list/bounds)
	// Bounded cache of flattened cover rows, keyed by the looks that made them and the map they cover.
	var/static/list/cover_masks = list()
	var/key = cache_key ? "[cache_key]|[body_map.key]|[direction]|[json_encode(bounds)]" : null
	if(key && cover_masks[key])
		return cover_masks[key]
	var/width = body_map.width
	var/height = body_map.height
	var/list/layers = body_map.layers
	var/list/depth_rows = body_map.depths[direction]
	var/list/box = bounds || list(0, 0, width - 1, height - 1)
	var/list/marks = list()
	marks.len = width * height
	// Every owned pixel's column, row and layer number, so nothing else is read.
	var/list/owned = list()
	for(var/y in box[2] to box[4])
		var/depth_row = depth_rows[y + 1]
		for(var/x in box[1] to box[3])
			var/depth = text2num(copytext(depth_row, x + 1, x + 2), 36)
			if(depth)
				owned += list(x, y, depth)
	// From the lowest paint up, and each look from the lowest up, so the last mark on a pixel names the look on top.
	for(var/level in 1 to length(layers))
		var/layer = layers[level]
		var/next_layer = level < length(layers) ? layers[level + 1] : INFINITY
		for(var/index in 1 to length(looks))
			var/list/look = looks[index]
			var/mark = custom_sprite_index_char(index)
			var/list/over = look["over"]
			// First what it draws on this layer, over the parts drawn before it, then what it draws above.
			for(var/same_layer in length(over) ? list(TRUE, FALSE) : list(FALSE))
				var/mutable_appearance/cover
				for(var/mutable_appearance/image as anything in look["images"])
					if(same_layer ? image.layer == layer : (image.layer > layer && image.layer <= next_layer))
						cover ||= new
						cover.overlays += image
				// Nothing to flatten comes back as no icon at all.
				var/icon/flat = cover && custom_sprite_flat_icon(cover, text2num(direction), width, height)
				if(!flat)
					continue
				for(var/position in 1 to length(owned) step 3)
					var/x = owned[position]
					var/y = owned[position + 1]
					var/depth = owned[position + 2]
					if(same_layer ? (depth != level || !(custom_sprite_region_owner(body_map.regions[direction], body_map.zones, x, y) in over)) : depth > level)
						continue
					if(flat.GetPixel(x + 1, height - y))
						marks[y * width + x + 1] = mark
	var/list/rows = list()
	for(var/y in 0 to height - 1)
		var/list/row = marks.Copy(y * width + 1, (y + 1) * width + 1)
		for(var/x in 1 to width)
			row[x] ||= "0"
		rows += jointext(row, "")
	return key ? custom_sprite_cache_put(cover_masks, key, rows) : rows

/// The character that names item N of a list in row strings, such as a look in cover rows or a region in a body map: 1 to 9, then a to z.
/proc/custom_sprite_index_char(index)
	return copytext("123456789abcdefghijklmnopqrstuvwxyz", index, index + 1)

/// The looks' labels in mark order, for the window's tooltip.
/proc/custom_sprite_cover_labels(list/looks)
	. = list()
	for(var/list/look as anything in looks)
		. += look["label"]

/// Which looks, in mark order, are worn items (1) rather than parts of the body (0), for the window's tooltip.
/proc/custom_sprite_cover_worn(list/looks)
	. = list()
	for(var/list/look as anything in looks)
		. += look["worn"] ? 1 : 0

/// Nova's character preview backgrounds as tiles for the custom editors' background swatches.
/proc/custom_sprite_background_tiles()
	var/static/list/tiles
	if(tiles)
		return tiles
	tiles = list()
	for(var/name in GLOB.background_state_options)
		var/icon/tile = icon('modular/modules/character_preview_background/icons/background_32x32.dmi', name, SOUTH)
		var/icon/wide = icon(tile)
		wide.Crop(1, 1, CUSTOM_SPRITE_TAUR_WIDTH, 32)
		wide.Blend(tile, ICON_OVERLAY, 33, 1)
		tiles += list(list("name" = name, "url" = "data:image/png;base64,[icon2base64(tile)]", "wideUrl" = "data:image/png;base64,[icon2base64(wide)]"))
	return tiles
