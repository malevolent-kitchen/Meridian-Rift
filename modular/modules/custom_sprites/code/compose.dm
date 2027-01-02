/**
 * Whole-body markings previews composed from the canvas, instead of drawing the painted body.
 *
 * Paint sits at known layers: body paint at BODYPARTS_LAYER, hand paint at the hands' BODYPARTS_HIGH_LAYER and a body
 * part's paint over each layer of its art, as custom_sprite_body_map() lists them. The body without that paint is cut at
 * those layers once per resource rebuild. A preview is those slices with the canvas pixels of each layer between them, drawn
 * run by run. The canvas already shows the paint the game shows, one region per pixel, but for the few where a part is
 * see-through and more than one region's shows. So a preview costs no walk, and a view whose paint didn't change keeps its
 * picture. Soon after the rebuild the slices are drawn into a file, and previews read none of the body's sprites either.
 *
 * Bodies whose paint doesn't sit on those layers alone (a taur) or shows through their limbs (a slimeperson), and drafts a
 * save would change (a region over its colour limit), keep drawing the painted body.
 *
 * A composed preview's glow, for the window's lights-off view, is composed the same way: the slices' own emissive
 * overlays, with the canvas between them as its paint shows on the emissive plane; see glow.dm.
 */
/datum/custom_sprite_editor/markings
	/// Whether the current previews are composed from slices rather than flattened.
	var/preview_composed = FALSE
	/// The look the slices are cut from: the body without the paint the canvas shows, captured once per rebuild.
	var/mutable_appearance/paintless_look
	/// The guide appearance of the rebuild paintless_look was captured for.
	var/mutable_appearance/paintless_for
	/// The body map the slices are cut for.
	var/datum/custom_sprite_body_map/slices_map
	/// Every region's pixels as paintless_look was captured. The body parts the canvas leaves out wear theirs in it.
	var/list/slices_ground
	/// Every region's glow settings then.
	var/list/slices_emissive
	/// The paint those slices already cover, as find_covered_paint() lists it.
	var/list/covered_paint
	/// Direction -> each slice of paintless_look as an iconforge recipe: under the lowest paint, between each two layers of it and over the highest. Null for an empty slice.
	var/list/slice_recipes
	/// The files those and the glow's slices are drawn in, by name.
	var/list/slice_files = list()
	/// The slices that still have to be drawn into theirs, by the same names: direction -> their recipes.
	var/list/unfiled_slices = list()
	/// Direction -> the canvas pixels its composed preview was drawn from.
	var/list/composed_frames = list()
	/// Every region's pixels under the canvas as those previews were drawn.
	var/list/composed_ground
	/// Direction -> iconforge recipes of paintless_look's emissive overlays, cut as slice_recipes are, null for an empty slice.
	var/list/glow_slice_recipes
	/// Whether anything in paintless_look glows, rather than only blocking glow.
	var/glow_slices_lit = FALSE
	/// The paintless look glow_slice_recipes were cut from.
	var/mutable_appearance/glow_slices_for

/// The character thumbnail can show floating paint without changing the authoritative draft. Markings have one layer.
/datum/custom_sprite_editor/markings/proc/preview_frames()
	return selection_frames || workspace.layers[1]["data"]

/// Whether previews can be composed right now, rather than flattened from the painted body.
/datum/custom_sprite_editor/markings/proc/can_compose_previews()
	if(!resources_ready || !guide_appearance || (CUSTOM_MARKING_ZONE_TAUR in region_zones))
		return FALSE
	// A tinted or translucent body tints the paint along with everything else when flattened.
	if(preview_body.color || preview_body.alpha < 255)
		return FALSE
	// Paint shows through a see-through limb and its parts, and the body map only knows how opaque their art is.
	for(var/obj/item/bodypart/limb as anything in preview_body.bodyparts)
		if(limb.alpha < 255)
			return FALSE
	// Only a canvas over the shared colour limit can hold a region a save would refuse, and those previews show the saved paint.
	return length(workspace.palette) <= CUSTOM_SPRITE_MAX_COLORS

/// Whether the slices are still the body's: cut from this rebuild's look for the canvas's own map, with the draft's paint on the parts the canvas leaves out.
/datum/custom_sprite_editor/markings/proc/slices_current()
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	if(paintless_for != guide_appearance || slices_map != canvas.body_map)
		return FALSE
	if(slices_ground == canvas.ground && slices_emissive == canvas.emissive)
		return TRUE
	for(var/zone, views in canvas.ground)
		if((zone in region_zones) || !custom_marking_part_zone(zone))
			continue
		if(views != slices_ground[zone] || json_encode(slices_emissive[zone]) != json_encode(canvas.emissive[zone]))
			return FALSE
	slices_ground = canvas.ground
	slices_emissive = canvas.emissive
	return TRUE

/**
 * Refreshes composed previews. Only views whose canvas pixels changed are drawn again.
 *
 * Returns FALSE when previews can't be composed, so the painted body has to be flattened instead.
 */
/datum/custom_sprite_editor/markings/proc/refresh_composed_previews(push)
	if(!can_compose_previews())
		preview_composed = FALSE
		return FALSE
	// The window no longer shows the last flattened look, so that one is drawn again if it comes back.
	preview_hash = null
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	if(!preview_composed || !slices_current() || composed_ground != canvas.ground)
		preview_composed = TRUE
		composed_frames = list()
		composed_ground = canvas.ground
	update_restorable()
	var/list/frames = preview_frames()
	var/changed = FALSE
	for(var/direction in GLOB.custom_style_directions)
		if(composed_frames[direction] != json_encode(frames[direction]))
			stale_previews[direction] = TRUE
			changed = TRUE
	if(changed)
		render_preview(visible_direction)
		if(push)
			push()
	return TRUE

/// Composed previews come from the slices and the canvas; otherwise the painted body is drawn. New slices are drawn into their files in the next fire, and the other views whose paint changed from those.
/datum/custom_sprite_editor/markings/render_preview(direction)
	if(!preview_composed || !resources_ready)
		return ..()
	if(stale_previews[direction] || !preview_urls[direction])
		draw_previews(list(direction))
	if(length(stale_previews) || length(unfiled_slices))
		request_other_views()
	return TRUE

/// A composed preview's views are made of its slices and the canvas.
/datum/custom_sprite_editor/markings/preview_recipe(view)
	return preview_composed ? composed_recipe(view) : ..()

/// Notes the canvas pixels composed views were drawn from.
/datum/custom_sprite_editor/markings/draw_previews(list/views)
	..()
	if(!preview_composed)
		return
	var/list/frames = preview_frames()
	for(var/view in views)
		if(!stale_previews[view])
			composed_frames[view] = json_encode(frames[view])

/// A composed preview's glow is composed too: its slices' glows with the canvas's between them, or null when nothing in the view glows.
/datum/custom_sprite_editor/markings/glow_recipe(view)
	if(!preview_composed || !resources_ready)
		return ..()
	var/list/cut = view_glow_slice_recipes()[view]
	var/list/paint = paint_recipes(preview_frames()[view], view, glow = TRUE)
	return glow_slices_lit || paint["glows"] ? stacked_recipe(cut, paint["layers"]) : null

/// Every view's glow slices as recipes, cut where the preview's slices are, the first time a glow is composed after each rebuild.
/datum/custom_sprite_editor/markings/proc/view_glow_slice_recipes()
	// Captures this rebuild's paintless look, if nothing has yet.
	view_slice_recipes()
	if(glow_slices_for == paintless_look && glow_slice_recipes)
		return glow_slice_recipes
	glow_slices_for = paintless_look
	glow_slices_lit = emissive_branches_lit(emissive_branches(paintless_look))
	var/list/cuts = list()
	for(var/list/bounds as anything in slice_bounds())
		var/mutable_appearance/holder = emissive_holder(emissive_branches(paintless_look, bounds[1], bounds[2]), paintless_look)
		cuts += list(holder ? custom_sprite_view_recipes(holder, workspace.width, workspace.height) : list())
	glow_slice_recipes = slices_by_view(cuts, "glow_slices")
	return glow_slice_recipes

/// One view of the preview as an iconforge recipe: its slices with the canvas pixels between them. The lowest slice, with the body's own icon, is always there, so this is never null.
/datum/custom_sprite_editor/markings/proc/composed_recipe(direction)
	return stacked_recipe(view_slice_recipes()[direction], paint_recipes(preview_frames()[direction], direction)["layers"])

/// One view's slices with the paint of each layer between them, as a recipe, or null when all of it is empty.
/datum/custom_sprite_editor/markings/proc/stacked_recipe(list/slices, list/paint)
	var/list/blends = list()
	for(var/index in 1 to length(slices))
		if(slices[index])
			blends += custom_sprite_blend_transform(slices[index])
		if(index <= length(paint))
			blends += custom_sprite_runs_transform(paint[index], workspace.width, workspace.height)
	return custom_sprite_blank_recipe(blends, workspace.width, workspace.height)

/// The layers each slice holds, list(low, high] each, lowest first: cut at every layer the canvas's paint draws on.
/datum/custom_sprite_editor/markings/proc/slice_bounds()
	. = list()
	var/low = -INFINITY
	for(var/layer in slices_map.layers)
		. += list(list(low, layer))
		low = layer
	. += list(list(low, INFINITY))

/// Turns recipes by slice and then by view into view -> a recipe for each slice, which wait to be drawn into the file of this name.
/datum/custom_sprite_editor/markings/proc/slices_by_view(list/cuts, name)
	. = list()
	for(var/view in GLOB.custom_sprite_view_facings)
		var/list/slices = list()
		for(var/list/cut as anything in cuts)
			slices += cut[view]
		.[view] = slices
	unfiled_slices[name] = .

/// New slices are drawn into their files here, so the rebuild they're from doesn't pay for it, and one that's soon followed by another never does. The views it left are composed from the files.
/datum/custom_sprite_editor/markings/draw_waiting_views()
	for(var/name, recipes in unfiled_slices)
		file_slices(name, recipes)
	unfiled_slices = list()
	..()
	if(preview_composed && length(stale_previews))
		draw_previews(stale_previews.Copy())

/**
 * Draws the slices of one of slices_by_view()'s lists into one file, and has their recipes take them from there.
 *
 * iconforge lets go of everything every two seconds in a round, and the preview after that would have to read each sprite
 * file of the body again.
 */
/datum/custom_sprite_editor/markings/proc/file_slices(name, list/recipes)
	var/list/pictures = list()
	for(var/view, slices in recipes)
		for(var/index in 1 to length(slices))
			if(slices[index])
				pictures += "\"[view]_[index]\":[slices[index]]"
	if(!length(pictures))
		return
	// iconforge may still hold the last file, so this one has another name.
	var/static/files_drawn = 0
	var/path = custom_sprite_draw_file("[picture_name]_[name][++files_drawn]", "{[jointext(pictures, ",")]}", dmi = TRUE)
	if(!path)
		return
	for(var/view, slices in recipes)
		for(var/index in 1 to length(slices))
			if(slices[index])
				slices[index] = custom_sprite_icon_recipe(path, "[view]_[index]")
	if(slice_files[name])
		fdel(slice_files[name])
	slice_files[name] = path

/// Every view's slices as recipes, from one walk per slice, the first time a preview is composed after each rebuild.
/datum/custom_sprite_editor/markings/proc/view_slice_recipes()
	if(!slices_current())
		var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
		paintless_look = capture_paintless_look()
		paintless_for = guide_appearance
		slices_map = canvas.body_map
		slices_ground = canvas.ground
		slices_emissive = canvas.emissive
		covered_paint = find_covered_paint()
		slice_recipes = null
		unfiled_slices = list()
	if(slice_recipes)
		return slice_recipes
	var/list/cuts = list()
	for(var/list/bounds as anything in slice_bounds())
		var/mutable_appearance/slice = slice_look(bounds[1], bounds[2])
		cuts += list(slice ? custom_sprite_view_recipes(slice, workspace.width, workspace.height) : list())
	slice_recipes = slices_by_view(cuts, "slices")
	return slice_recipes

/// The preview body as previews show it, wearing the draft's base markings and none of its custom paint but what the canvas leaves out: the paint of body parts it doesn't show.
/datum/custom_sprite_editor/markings/proc/capture_paintless_look()
	// An import or restoration preview may have left its own base markings on the body.
	apply_draft_base_markings()
	var/list/hidden = list()
	for(var/obj/item/bodypart/limb as anything in preview_body.bodyparts)
		for(var/datum/bodypart_overlay/custom_marking/marking in LAZYCOPY(limb.bodypart_overlays))
			hidden[marking] = limb
			limb.remove_bodypart_overlay(marking, FALSE)
	var/list/left_out = list()
	if(hide_parts)
		for(var/zone, result in region_results())
			if(!(zone in region_zones) && custom_marking_part_zone(zone))
				// One too colorful to save shows its saved paint, as in every preview.
				left_out[zone] = custom_sprite_appearance_drawing(result["error"] ? saved_drawings[zone] : result["drawing"], emissives_allowed())
	var/repaint = length(hidden)
	for(var/datum/bodypart_overlay/mutant/part as anything in custom_sprite_body_parts(preview_body))
		repaint |= part.set_custom_paint(left_out)
	if(repaint)
		preview_body.update_body_parts()
	. = custom_sprite_preview_appearance(preview_body, render_overlays())
	for(var/datum/bodypart_overlay/overlay, limb in hidden)
		var/obj/item/bodypart/owner = limb
		owner.add_bodypart_overlay(overlay, FALSE)
	if(length(hidden))
		preview_body.update_body_parts()

/// paintless_look with only its overlays layered in (low, high], or null when that leaves nothing. Only the lowest slice has the body's own icon and underlays.
/datum/custom_sprite_editor/markings/proc/slice_look(low, high)
	var/mutable_appearance/slice = new(paintless_look)
	slice.overlays = list()
	if(low != -INFINITY)
		slice.underlays = list()
		slice.icon = null
		slice.icon_state = null
	for(var/mutable_appearance/overlay as anything in paintless_look.overlays)
		if(overlay.layer > low && overlay.layer <= high)
			slice.overlays += overlay
	return (low == -INFINITY || length(slice.overlays)) ? slice : null

/// The limb a region's paint is drawn with: a body part's is the one it's on.
/datum/custom_sprite_editor/markings/proc/region_limb(zone)
	RETURN_TYPE(/obj/item/bodypart)
	if(custom_marking_part_zone(zone))
		return custom_sprite_zone_organ(preview_body, zone)?.bodypart_owner
	return preview_body.get_bodypart(custom_marking_zone_limb(zone))

/**
 * Finds the paint a slice already covers. Something the canvas doesn't show can be drawn over a part on the part's own
 * layer, as a tail is that was put on after the wings. That layer's slice has both, and the layer's paint goes on top of the
 * slice, so the paint under the tail has to be left out.
 *
 * Returns the characters of what covers, the region and the layer, as the view's rows have them, in one text -> TRUE.
 */
/datum/custom_sprite_editor/markings/proc/find_covered_paint()
	. = list()
	for(var/index in 1 to length(cover_looks))
		var/list/look = cover_looks[index]
		for(var/zone in look["over"])
			var/region = region_zones.Find(zone)
			for(var/mutable_appearance/image as anything in look["images"])
				var/layer = slices_map.layers.Find(image.layer)
				if(region && layer)
					.["[custom_sprite_index_char(index)][custom_sprite_index_char(region)][custom_sprite_index_char(layer)]"] = TRUE

/**
 * One view's canvas pixels as runs of one color. Paint takes its limb's marking opacity, as in game.
 *
 * With `glow`, the paint is drawn as the emissive plane holds it instead: red, as bright as the paint is opaque, where
 * its region glows in this view, and black where it only blocks.
 *
 * Returns list("layers" = for each layer of the canvas's map, the custom_sprite_run_transform()s of its paint, "glows" =
 * whether any of the paint glows).
 */
/datum/custom_sprite_editor/markings/proc/paint_recipes(list/frame, direction, glow = FALSE)
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	var/datum/custom_sprite_body_map/map = canvas.body_map
	var/list/rows = map.regions[direction]
	var/list/depth_rows = map.depths[direction]
	// What covers each pixel, if the slices already cover any paint.
	var/list/covers = length(covered_paint) ? (cover_rows[direction] || cover_rows_for(direction)) : null
	// Region character -> its paint_look(), for the regions with paint in this view.
	var/list/looks = list()
	var/list/runs = list()
	for(var/_layer in map.layers)
		runs += list(list())
	if(length(map.sheer[direction]))
		frame = draw_sheer_paint(frame, direction, covers, runs, looks, glow)
	// No region reaches past these.
	var/list/bounds = map.bounds[direction] || list(0, 0, -1, -1)
	var/right = bounds[3]
	for(var/y in bounds[2] to bounds[4])
		var/list/row = frame[y + 1]
		var/region_row = rows[y + 1]
		var/depth_row = depth_rows[y + 1]
		// The run of one colour on one layer along the row, and where it started.
		var/start = 0
		var/run_color
		var/run_depth
		// The last painted pixel and its color, which the next one mostly shares.
		var/last_cell
		var/last_region
		var/last_color
		for(var/x in bounds[1] to right + 1)
			var/color
			var/depth
			var/cell = x <= right ? row[x + 1] : "#00000000"
			var/region = cell == "#00000000" ? "0" : copytext(region_row, x + 1, x + 2)
			if(region != "0")
				depth = copytext(depth_row, x + 1, x + 2)
				if(cell != last_cell || region != last_region)
					looks[region] ||= paint_look(region_zones[text2num(region, 36)], direction, glow)
					var/list/look = looks[region]
					last_color = "[look["color"] || copytext(cell, 1, 8)][look["end"]]"
					last_cell = cell
					last_region = region
				if(!covers || !covered_paint["[copytext(covers[y + 1], x + 1, x + 2)][region][depth]"])
					color = last_color
			if(color == run_color && depth == run_depth)
				continue
			if(run_color)
				var/list/layer_runs = runs[text2num(run_depth, 36)]
				layer_runs += custom_sprite_run_transform(run_color, start + 1, canvas.height - y, x - start)
			start = x
			run_color = color
			run_depth = depth
	var/glows = FALSE
	for(var/_region, look in looks)
		glows ||= look["glows"]
	return list("layers" = runs, "glows" = glows)

/**
 * How a region's paint is drawn in one view. On the emissive plane it's as custom_sprite_emissive_mask() makes it: a
 * glow's opacity dims its red, and a blocker is black at its own.
 *
 * Returns list("color" = the color all of it takes, or null for each pixel's own, "opacity" = 0 to 1, "end" = that as the
 * end of a color, "glows" = TRUE/FALSE).
 */
/datum/custom_sprite_editor/markings/proc/paint_look(zone, direction, glow)
	var/limb_alpha = region_limb(zone)?.markings_alpha
	if(isnull(limb_alpha))
		limb_alpha = 255
	if(glow && emissives_allowed() && workspace.emissive[zone]?[direction])
		return list("color" = "#[num2hex(limb_alpha, 2)]0000", "opacity" = 1, "end" = "", "glows" = TRUE)
	return list("color" = glow ? "#000000" : null, "opacity" = limb_alpha / 255, "end" = limb_alpha < 255 ? num2hex(limb_alpha, 2) : "", "glows" = FALSE)

/**
 * Adds the pixels where a body part is see-through to the runs. Each region with paint there shows it, on its own layer and
 * as opaque as pixel_stack() has it: the canvas holds its owner's, and can't change the others'.
 *
 * Returns the view's rows without those pixels.
 */
/datum/custom_sprite_editor/markings/proc/draw_sheer_paint(list/frame, direction, list/covers, list/runs, list/looks, glow)
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	var/datum/custom_sprite_body_map/map = canvas.body_map
	var/list/rest = frame.Copy()
	var/list/row
	var/row_number
	var/list/positions = map.sheer[direction]
	for(var/index in 1 to length(positions))
		var/x = (positions[index] - 1) % canvas.width
		var/y = floor((positions[index] - 1) / canvas.width)
		if(row_number != y + 1)
			row_number = y + 1
			row = rest[row_number]
			row = row.Copy()
			rest[row_number] = row
		var/cell = row[x + 1]
		row[x + 1] = "#00000000"
		var/owner = canvas.region_at(x, y, direction)
		var/mark = covers && copytext(covers[y + 1], x + 1, x + 2)
		var/stack = map.stacks[direction][index]
		// The last paint drawn here.
		var/drawn_layer
		var/drawn_color
		var/drawn_opacity
		for(var/at in 1 to length(stack) step 4)
			var/region = copytext(stack, at, at + 1)
			var/zone = region_zones[text2num(region, 36)]
			var/layer = copytext(stack, at + 1, at + 2)
			if(mark && covered_paint["[mark][region][layer]"])
				continue
			// The canvas has its owner's paint, the ground every other region's.
			var/color
			if(region != owner)
				color = custom_sprite_region_paint(canvas.ground, zone, direction, x, y, canvas.width, canvas.height)
			else if(cell != "#00000000")
				color = copytext(cell, 1, 8)
			if(!color)
				continue
			looks[region] ||= paint_look(zone, direction, glow)
			var/list/look = looks[region]
			// A part's own blocker already covers its paint, as see-through as this.
			if(glow && !look["glows"] && custom_marking_part_zone(zone))
				continue
			color = look["color"] || color
			var/opacity = look["opacity"] * hex2num(copytext(stack, at + 2, at + 4)) / 255
			if(!opacity)
				continue
			var/list/layer_runs = runs[text2num(layer, 36)]
			// iconforge mixes two see-through colors another way than the game, so two parts' paint on one layer is mixed here.
			if(layer == drawn_layer)
				var/below = drawn_opacity * (1 - opacity)
				color = BlendRGB(drawn_color, color, opacity / (opacity + below))
				opacity += below
				layer_runs.len--
			layer_runs += custom_sprite_run_transform("[color][num2hex(round(255 * opacity, 1), 2)]", x + 1, canvas.height - y, 1)
			drawn_layer = layer
			drawn_color = color
			drawn_opacity = opacity
	return rest

/// A blank picture with these iconforge transforms applied in order, as a recipe, or null for none.
/proc/custom_sprite_blank_recipe(list/transforms, width = 32, height = 32)
	if(!length(transforms))
		return null
	if(width != 32 || height != 32)
		transforms = list("{\"type\":\"[RUSTG_ICONFORGE_CROP]\",\"x1\":1,\"y1\":1,\"x2\":[width],\"y2\":[height]}") + transforms
	return custom_sprite_icon_recipe("icons/blanks/32x32.dmi", "nothing", jointext(transforms, ","))

/// An icon file's state as a recipe, with iconforge transforms applied to it.
/proc/custom_sprite_icon_recipe(file, state, transforms = "")
	return "{\"icon_file\":\"[file]\",\"icon_state\":\"[state]\",\"dir\":null,\"frame\":null,\"transform\":\[[transforms]\]}"

/// The iconforge transform that draws a recipe's picture over another.
/proc/custom_sprite_blend_transform(recipe)
	return "{\"type\":\"[RUSTG_ICONFORGE_BLEND_ICON]\",\"icon\":[recipe],\"blend_mode\":[ICON_OVERLAY],\"x\":1,\"y\":1}"

/**
 * The iconforge transform that draws a run of pixels of one color, from the left one at x and y.
 *
 * It blends on a picture of just the run, which iconforge keeps for the next one of that color and length. Filling a box
 * in the picture itself takes it many times longer: that goes over every pixel there is, on all cores.
 */
/proc/custom_sprite_run_transform(color, x, y, length)
	return "{\"type\":\"[RUSTG_ICONFORGE_BLEND_ICON]\",\"icon\":{\"icon_file\":\"icons/blanks/32x32.dmi\",\"icon_state\":\"nothing\",\"transform\":\[{\"type\":\"[RUSTG_ICONFORGE_CROP]\",\"x1\":1,\"y1\":1,\"x2\":[length],\"y2\":1},{\"type\":\"[RUSTG_ICONFORGE_DRAW_BOX]\",\"color\":\"[color]\",\"x1\":1,\"y1\":1,\"x2\":[length],\"y2\":1}\]},\"blend_mode\":[ICON_OVERLAY],\"x\":[x],\"y\":[y]}"

/**
 * The transform that draws a picture of all these runs over another, in pieces: added to a recipe's transforms, which
 * custom_sprite_blank_recipe() joins with commas, they become that one transform.
 *
 * So all of a recipe is joined only once. BYOND goes through a text each time it's put into another one, which takes it
 * milliseconds with hundreds of runs.
 */
/proc/custom_sprite_runs_transform(list/runs, width = 32, height = 32)
	if(!length(runs))
		return list()
	var/list/ends = splittext(custom_sprite_blend_transform(custom_sprite_blank_recipe(list("|"), width, height)), "|")
	var/list/pieces = runs.Copy()
	pieces[1] = "[ends[1]][pieces[1]]"
	pieces[length(pieces)] += ends[2]
	return pieces
