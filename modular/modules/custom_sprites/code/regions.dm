/**
 * The marking regions this body can be painted on right now, in draw order.
 *
 * Limbs follow the body's own render order (`get_all_limbs()`, as `update_body_parts()` draws them).
 * Each hand comes straight after its arm, because hand paint draws above arm paint on that limb.
 * A visible taur comes last of these; its native layers sort it in front of or behind the rest when the
 * map is composed. Missing limbs, stumps and invisible taur legs have no region, and a hand only
 * exists through its arm. With `parts`, every body part that takes paint and shows now follows.
 */
/proc/custom_sprite_present_regions(mob/living/carbon/human/body, parts = FALSE)
	RETURN_TYPE(/list)
	. = list()
	for(var/zone in body.get_all_limbs())
		var/obj/item/bodypart/limb = body.get_bodypart(zone)
		if(!limb || IS_STUMP(limb) || (limb.bodyshape & BODYSHAPE_TAUR) || !(zone in GLOB.custom_marking_zone_labels))
			continue
		. += zone
		if(limb.aux_zone && GLOB.custom_marking_hand_arms[limb.aux_zone] == zone)
			. += limb.aux_zone
	var/datum/bodypart_overlay/mutant/taur_body/taur = custom_sprite_taur_overlay(body)
	var/obj/item/bodypart/chest = body.get_bodypart(BODY_ZONE_CHEST)
	if(taur && chest && taur.can_draw_on_bodypart(chest, body))
		. += CUSTOM_MARKING_ZONE_TAUR
	if(!parts)
		return
	for(var/datum/bodypart_overlay/mutant/part, limb in custom_sprite_body_parts(body))
		if(part.shows_custom_paint(limb, body))
			. |= part.custom_marking_zone()

/// More ID colors than one map needs: a limb region takes one, a body part one for each layer it draws on.
#define CUSTOM_SPRITE_REGION_COLORS 128

/**
 * ID color N of a region map. Regions paint nothing else, so a pixel of this color is unambiguous.
 *
 * The colors spiral over a sphere, so a blend of two or more regions at a soft edge falls inside it
 * and never reads as another region.
 */
/proc/custom_sprite_region_color(index)
	var/level = 1 - (2 * index - 1) / CUSTOM_SPRITE_REGION_COLORS
	var/radius = sqrt(1 - level * level)
	var/angle = index * 137.508
	return LOWER_TEXT(rgb(round(128 + 100 * radius * cos(angle), 1), round(128 + 100 * radius * sin(angle), 1), round(128 + 100 * level, 1)))

#undef CUSTOM_SPRITE_REGION_COLORS

/// A solid drawing of region N's ID color across one editing mask, or null when the mask is empty.
/proc/custom_sprite_region_id_drawing(index, list/mask, width)
	var/list/directions = list()
	for(var/direction, rows in mask)
		var/grid = jointext(rows, "")
		if(findtext(grid, "1"))
			directions[direction] = custom_sprite_encode_grid(grid, 1, width * 32)
	return length(directions) ? list("version" = custom_sprite_version(width, 1), "palette" = list(custom_sprite_region_color(index)), "tint" = null, "dirs" = directions, "emissive" = custom_sprite_emissive_settings(FALSE)) : null

/// Which region owns each canvas pixel, in every view: the `regions` of a custom_sprite_body_map().
/proc/custom_sprite_region_map(mob/living/carbon/human/body, list/zones, width = 32)
	RETURN_TYPE(/list)
	return custom_sprite_body_map(body, zones, width).regions

/**
 * Which region owns each canvas pixel, in every view, and the layer that region's paint draws on there.
 *
 * custom_sprite_body_map() makes one for each geometry and shares it, so none ever changes.
 */
/datum/custom_sprite_body_map
	/// Names the geometry, and so the whole map.
	var/key
	/// The canvas's width.
	var/width
	/// The canvas's height.
	var/height
	/// The regions, in draw order.
	var/list/zones
	/// Direction -> `height` row strings of `width` characters: "0" for no region, custom_sprite_index_char(N) for zones[N].
	var/list/regions = list()
	/// The layers the regions' paint draws on, lowest first. The taur body's is INFINITY: its paint rides its own top layers, and nothing covers it.
	var/list/layers = list()
	/// Direction -> row strings like `regions`, with custom_sprite_index_char(N) for layers[N].
	var/list/depths = list()
	/// Direction -> the row-major positions, in order, of the pixels where a body part lets something show through, whichever region owns them. Null for a view without any.
	var/list/sheer = list()
	/// Direction -> pixel_stack() of each of those pixels.
	var/list/stacks = list()
	/// custom_sprite_region_mask() of `regions` with none locked.
	var/list/mask
	/// custom_sprite_mask_bounds() of that.
	var/list/bounds

/**
 * The map of a body's regions, cached by the geometry that produced it.
 *
 * Every region's pixels are filled with an ID color. A limb, a hand and the taur body go through their
 * real overlay type, so the hand/arm layering, the leg split and the taur's native layers all apply as
 * they do in game. A hand counts only its own pixels: its drawing may also paint the arm rows just above
 * it, but those stay the arm's, so the arm's region runs its whole length. A body part's own images are
 * recolored. The images are composed in draw order (by layer, then region order) and the result is read
 * once per view. A blended pixel goes to the region that dominates it. Where a part reaches past the
 * drawing its zone saves, the pixel has no region.
 *
 * Arguments:
 * - body: The body whose limbs, taur organ and parts define the regions.
 * - zones: The regions to map, from custom_sprite_present_regions().
 * - width, height: The canvas size.
 */
/proc/custom_sprite_body_map(mob/living/carbon/human/body, list/zones, width = 32, height = 32)
	RETURN_TYPE(/datum/custom_sprite_body_map)
	// Bounded cache of maps.
	var/static/list/maps = list()
	var/list/part_images = custom_sprite_part_images(body, zones)
	var/list/geometry = list(width, height, zones, custom_sprite_part_images_key(part_images))
	// Each zone's mask by its key, which names what it's drawn from: the masks themselves are whole pictures.
	for(var/zone in zones)
		if(!custom_marking_part_zone(zone))
			geometry += custom_sprite_body_draw_mask_key(body, zone, custom_marking_zone_width(zone), FALSE)
	var/datum/bodypart_overlay/mutant/taur_body/taur = custom_sprite_taur_overlay(body)
	var/obj/item/bodypart/chest = body.get_bodypart(BODY_ZONE_CHEST)
	if(taur && chest)
		geometry += list(custom_sprite_taur_key(taur, chest))
	var/key = md5(json_encode(geometry))
	return maps[key] || custom_sprite_cache_put(maps, key, new /datum/custom_sprite_body_map(key, body, zones, part_images, width, height))

/datum/custom_sprite_body_map/New(key, mob/living/carbon/human/body, list/zones, list/part_images, width, height)
	src.key = key
	src.zones = zones.Copy()
	src.width = width
	src.height = height
	// ID color -> list("region" = its number, "layer" = the layer its paint draws on, "part" = its zone, for a body part's).
	var/list/owners = list()
	// Stable draw order: lower layers first, then region order within a layer.
	read_images(sort_list(limb_images(body, owners) + recolored_part_images(part_images, owners), GLOBAL_PROC_REF(cmp_custom_sprite_region_layer)), owners)
	mask = custom_sprite_region_mask(regions)
	bounds = custom_sprite_mask_bounds(mask, width)

/// The limbs', hands' and taur body's pixels in their ID colors, an image_entry() for each image they draw. Adds the colors to `owners`.
/datum/custom_sprite_body_map/proc/limb_images(mob/living/carbon/human/body, list/owners)
	. = list()
	for(var/index in 1 to length(zones))
		var/zone = zones[index]
		if(custom_marking_part_zone(zone))
			continue
		var/obj/item/bodypart/limb = body.get_bodypart(custom_marking_zone_limb(zone))
		var/zone_width = custom_marking_zone_width(zone)
		var/list/drawing = limb && custom_sprite_region_id_drawing(index, custom_sprite_body_draw_mask(body, zone, zone_width, wrist = FALSE), zone_width)
		if(!drawing)
			continue
		var/color = custom_sprite_region_color(index)
		owners[color] = list("region" = index, "layer" = zone == CUSTOM_MARKING_ZONE_TAUR ? INFINITY : (GLOB.custom_marking_hand_arms[zone] ? -BODYPARTS_HIGH_LAYER : -BODYPARTS_LAYER))
		var/overlay_type = custom_marking_zone_overlay_type(zone)
		var/datum/bodypart_overlay/custom_marking/scratch = new overlay_type
		scratch.blocks_emissive = EMISSIVE_BLOCK_NONE
		scratch.cache_icons = FALSE
		scratch.set_drawing(drawing, limb)
		for(var/image/part as anything in scratch.get_all_overlays(limb))
			if(PLANE_TO_TRUE(part.plane) != EMISSIVE_PLANE)
				. += list(image_entry(part, index, icon(part.icon, part.icon_state), color))
		qdel(scratch)

/// The same for the body parts, whose ID colors follow the regions' own: one for each layer a part draws on.
/datum/custom_sprite_body_map/proc/recolored_part_images(list/part_images, list/owners)
	. = list()
	// "zone|layer" -> ID color.
	var/list/colors = list()
	for(var/mutable_appearance/image, zone in part_images)
		var/surface = "[zone]|[image.layer]"
		var/color = colors[surface]
		if(!color)
			color = custom_sprite_region_color(length(zones) + length(colors) + 1)
			colors[surface] = color
			owners[color] = list("region" = zones.Find(zone), "layer" = image.layer, "part" = zone)
		// Art that moves is read in its first frame.
		var/icon/shape = icon(image.icon, image.icon_state, frame = 1)
		shape.MapColors("#000000", "#000000", "#000000", color)
		. += list(image_entry(image, zones.Find(zone), shape, color))

/// One image in its place on the canvas, as custom_sprite_region_fallback() takes it, followed by its ID color.
/datum/custom_sprite_body_map/proc/image_entry(image/drawn, region, icon/shape, color)
	return list(drawn.layer, region, 1 + (width - 32) / 2 + drawn.pixel_x + drawn.pixel_w, 1 + drawn.pixel_y + drawn.pixel_z, shape, color)

/// Composes the images, lowest first, and reads each pixel's region and layer off the result.
/datum/custom_sprite_body_map/proc/read_images(list/images, list/owners)
	var/icon/composite = custom_sprite_blank_icon(width, height)
	for(var/list/entry as anything in images)
		composite.Blend(entry[5], ICON_OVERLAY, entry[3], entry[4])
	for(var/_color, owner in owners)
		layers |= owner["layer"]
	sortTim(layers, GLOBAL_PROC_REF(cmp_numeric_asc))
	// ID color -> its region's and its layer's characters.
	var/list/region_marks = list()
	var/list/depth_marks = list()
	var/any_part = FALSE
	for(var/color, owner in owners)
		region_marks[color] = custom_sprite_index_char(owner["region"])
		depth_marks[color] = custom_sprite_index_char(layers.Find(owner["layer"]))
		any_part ||= !!owner["part"]
	for(var/direction in GLOB.cardinals)
		var/list/region_rows = list()
		var/list/depth_rows = list()
		var/list/see_through
		var/list/see_through_stacks
		for(var/y in 0 to height - 1)
			var/list/region_row = list()
			var/list/depth_row = list()
			for(var/x in 0 to width - 1)
				var/pixel = composite.GetPixel(x + 1, height - y, "", direction)
				var/color = pixel && LOWER_TEXT(copytext(pixel, 1, 8))
				var/blended = pixel && !region_marks[color]
				if(blended)
					color = custom_sprite_region_fallback(images, x, y, direction, height)?[6]
				var/part_zone = color && owners[color]["part"]
				if(!color || (part_zone && !custom_sprite_region_position(part_zone, x, y, width, height)))
					region_row += "0"
					depth_row += "0"
					continue
				region_row += region_marks[color]
				depth_row += depth_marks[color]
				if(blended ? any_part : part_zone && length(pixel) > 7)
					LAZYADD(see_through, y * width + x + 1)
					LAZYADD(see_through_stacks, pixel_stack(images, owners, x, y, direction))
			region_rows += jointext(region_row, "")
			depth_rows += jointext(depth_row, "")
		regions["[direction]"] = region_rows
		depths["[direction]"] = depth_rows
		sheer["[direction]"] = see_through
		stacks["[direction]"] = see_through_stacks

/**
 * Everything whose paint can show at one pixel, lowest first, as text: for each its region's character, its layer's, and
 * how opaque its paint is there in two hex digits, since a part's paint is as opaque as the art it's cut to.
 *
 * A preview draws a layer's paint over all of that layer's art. So what has another part's art over it on its own layer
 * counts only for what that lets through.
 */
/datum/custom_sprite_body_map/proc/pixel_stack(list/images, list/owners, x, y, direction)
	// ID color -> how opaque its art is, from the top down to the first that hides the rest.
	var/list/opacities = list()
	for(var/position = length(images); position >= 1; position--)
		var/list/entry = images[position]
		var/alpha = custom_sprite_entry_alpha(entry, x, y, direction, height)
		if(!alpha)
			continue
		opacities[entry[6]] = 1 - (1 - opacities[entry[6]]) * (1 - alpha)
		if(alpha == 1)
			break
	// Layer -> how much the art above lets through on it.
	var/list/showing = list()
	. = ""
	for(var/color, opacity in opacities)
		var/list/owner = owners[color]
		var/layer = custom_sprite_index_char(layers.Find(owner["layer"]))
		var/shown = isnull(showing[layer]) ? 1 : showing[layer]
		. = "[custom_sprite_index_char(owner["region"])][layer][num2hex(round(255 * opacity * shown, 1), 2)][.]"
		showing[layer] = shown * (1 - opacity)

/// Orders custom_sprite_body_map()'s images by layer, lowest first. sort_list() is stable, so region order holds within a layer.
/proc/cmp_custom_sprite_region_layer(list/a, list/b)
	return a[1] - b[1]

/**
 * The image of the region that dominates one blended pixel, as its entry, or null when none reaches it.
 *
 * Images composite from the top down, so each one's share of the pixel is its alpha times what the
 * images above it left showing. A tie goes to the higher image. Of the region's images, the topmost is
 * returned.
 *
 * Arguments:
 * - ordered: The composed images, lowest first, list(layer, region number, x, y, shape) each, with x and y where the
 * shape's lower left pixel sits on the canvas. Anything after those comes back with the entry.
 * - x, y: The pixel, 0-based from the top left.
 * - direction: The view.
 * - height: The canvas height.
 */
/proc/custom_sprite_region_fallback(list/ordered, x, y, direction, height = 32)
	RETURN_TYPE(/list)
	var/list/shares = list()
	var/list/topmost = list()
	var/showing = 1
	for(var/position = length(ordered); position >= 1 && showing > 0; position--)
		var/list/entry = ordered[position]
		var/alpha = custom_sprite_entry_alpha(entry, x, y, direction, height)
		if(!alpha)
			continue
		var/region = "[entry[2]]"
		shares[region] += alpha * showing
		topmost[region] ||= entry
		showing *= 1 - alpha
	var/best = 0
	for(var/region, share in shares)
		if(share > best)
			best = share
			. = topmost[region]

/// How opaque one composed image is at a canvas pixel, 0 to 1. See custom_sprite_region_fallback().
/proc/custom_sprite_entry_alpha(list/entry, x, y, direction, height)
	var/icon/shape = entry[5]
	var/image_x = x + 2 - entry[3]
	var/image_y = height + 1 - y - entry[4]
	if(image_x < 1 || image_y < 1 || image_x > shape.Width() || image_y > shape.Height())
		return 0
	var/pixel = shape.GetPixel(image_x, image_y, "", direction)
	if(!pixel)
		return 0
	return length(pixel) > 7 ? hex2num(copytext(pixel, 8)) / 255 : 1

/// The region owning a canvas pixel (0-based), or null.
/proc/custom_sprite_region_owner(list/rows, list/zones, x, y)
	var/index = text2num(copytext(rows[y + 1], x + 1, x + 2), 36)
	return index ? zones[index] : null

/// The paintable mask of a region map: every pixel an unlocked region owns. `locked` holds region characters.
/proc/custom_sprite_region_mask(list/region_map, list/locked)
	var/static/regex/owned = regex(@"[1-9a-z]", "g")
	var/regex/locked_regions = length(locked) ? regex("\[[jointext(locked, "")]\]", "g") : null
	. = list()
	for(var/direction, map_rows in region_map)
		var/list/rows = list()
		for(var/row in map_rows)
			rows += owned.Replace(locked_regions ? locked_regions.Replace(row, "0") : row, "1")
		.[direction] = rows
