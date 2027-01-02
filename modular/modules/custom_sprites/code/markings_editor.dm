/**
 * The whole-body markings editor in character setup.
 *
 * One canvas covers every region of the body. Each pixel belongs to one region, and saving writes
 * each changed region into its own per-limb drawing, exactly as the per-limb editors stored them.
 * Regions nobody edited aren't written at all.
 */
/datum/custom_sprite_editor/markings
	/// Zone -> each region's drawing as saved when the draft opened or was last saved.
	var/list/saved_drawings
	/// Zone -> decoded pixels of saved_drawings, reused read-only by every split.
	var/list/saved_pixels
	/// Zone -> native marking records as saved, for regions that have native markings.
	var/list/saved_markings
	/// The immutable markings snapshot whose rows the window is showing.
	var/list/rows_context
	var/list/marking_rows
	/// Direction -> row strings naming the region that owns each pixel, as the canvas shows the body now.
	var/list/region_map
	/// Regions in draw order. A region map character N means region_zones[N].
	var/list/region_zones
	/// The region that region-specific actions act on.
	var/selected_zone
	/// Bumped when character setup moves the selection, so the open window follows.
	var/focus_revision = 0
	/// region_results() for the draft state in results_revision.
	var/list/results_cache
	/// Which draft state results_cache belongs to.
	var/results_revision
	/// locked_regions() as apply_region_locks() last worked it out, which the canvas enforces.
	var/list/lock_reasons
	/// Whether the canvas shows a penis erect, which has a drawing of its own.
	var/erect = FALSE
	/// Whether the preview body had body parts to hide at the last rebuild.
	var/has_parts = FALSE

/datum/custom_sprite_editor/markings/New(datum/preferences/preferences, focus_zone)
	// Start the way character setup is already previewing the character.
	erect = context != "salon" && (preferences.preview_pref in list(PREVIEW_PREF_UNDERWEAR_AROUSED, PREVIEW_PREF_NAKED_AROUSED))
	..(preferences, "markings")
	focus_region(focus_zone)

/// The canvas is composed from every region's save instead of one package.
/datum/custom_sprite_editor/markings/initial_package()
	return list()

/datum/custom_sprite_editor/markings/create_workspace(list/package)
	load_saved_state()
	var/list/size = custom_sprite_markings_canvas(preview_body)
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = new(null, list(), null, null, size[1], size[2])
	canvas.tint = "#ffffff"
	canvas.markings_context = list()
	canvas.emissive = list()
	pose_preview_body()
	canvas.show_map(body_map(canvas), saved_pixels.Copy())
	add_regions(canvas)
	return canvas

/// Gives the regions the canvas shows that are new to the draft their saved emission and base markings.
/datum/custom_sprite_editor/markings/proc/add_regions(datum/sprite_editor_workspace/custom_sprite/regions/canvas)
	var/list/emissive = canvas.emissive.Copy()
	var/list/markings = canvas.markings_context.Copy()
	for(var/zone in canvas.region_zones)
		emissive[zone] ||= custom_sprite_emissive_settings(saved_drawings[zone]?["emissive"])
		if(!(zone in markings) && (zone in saved_markings))
			markings[zone] = custom_style_copy_markings(saved_markings[zone])
	canvas.emissive = emissive
	canvas.markings_context = markings

/// Reads what every region is measured against: the reference for spotting changes.
/datum/custom_sprite_editor/markings/proc/load_saved_state()
	var/list/references = reference_packages()
	saved_drawings = list()
	saved_pixels = list()
	for(var/zone, reference in references)
		var/list/drawing = reference["drawing"]
		if(!drawing)
			continue
		saved_drawings[zone] = deep_copy_list(drawing)
		saved_pixels[zone] = custom_sprite_zone_pixels(zone, drawing)
	saved_markings = list()
	for(var/zone in GLOB.body_markings_per_limb)
		saved_markings[zone] = custom_style_copy_markings(references[zone]?["markings"])
	results_cache = null

/**
 * Context hook: zone -> the package each region is measured against, for every marking zone.
 *
 * Character setup measures against the character's saved drawings and base markings.
 */
/datum/custom_sprite_editor/markings/proc/reference_packages()
	preferences.load_custom_sprites()
	. = list()
	for(var/zone in GLOB.custom_marking_zone_labels)
		.[zone] = preferences.custom_style_saved_package("markings", zone)

/// Context hook: zone -> why that region can't be changed right now. Character setup locks nothing.
/datum/custom_sprite_editor/markings/proc/locked_regions()
	return list()

/// How the canvas shows the body now, as CUSTOM_SPRITE_* flags.
/datum/custom_sprite_editor/markings/proc/exposure()
	return (hide_parts ? CUSTOM_SPRITE_PARTS_HIDDEN : NONE) | (hide_underwear ? CUSTOM_SPRITE_UNDERWEAR_HIDDEN : NONE) | (erect ? CUSTOM_SPRITE_ERECT : NONE)

/// Context hook: the custom_sprite_body_map() the canvas shows now, with the body's parts or without them. Character setup's follows the preview body.
/datum/custom_sprite_editor/markings/proc/body_map(datum/sprite_editor_workspace/custom_sprite/regions/canvas)
	RETURN_TYPE(/datum/custom_sprite_body_map)
	return custom_sprite_body_map(preview_body, custom_sprite_present_regions(preview_body, parts = !hide_parts), canvas.width, canvas.height)

/// Every region this draft holds, whether or not the canvas shows it now, such as hidden parts and both drawings of a penis.
/datum/custom_sprite_editor/markings/proc/body_zones()
	return preview_body ? custom_sprite_body_zones(preview_body) : region_zones

/datum/custom_sprite_editor/markings/can_hide_parts()
	return has_parts

/// Whether the canvas can switch between a penis's two drawings. The salon draws on what the recipient shows.
/datum/custom_sprite_editor/markings/proc/can_show_erect()
	var/obj/item/organ/genital/penis/penis = preview_body?.get_organ_slot(ORGAN_SLOT_PENIS)
	return context != "salon" && penis && !penis.uses_taur_mode()

/// Stands the preview body as the canvas shows it, for the redraw that follows.
/datum/custom_sprite_editor/markings/proc/pose_preview_body()
	if(can_hide_underwear())
		preview_body.underwear_visibility = hide_underwear ? UNDERWEAR_HIDE_ALL : NONE
	if(can_show_erect())
		var/obj/item/organ/genital/penis/penis = preview_body.get_organ_slot(ORGAN_SLOT_PENIS)
		penis.aroused = erect ? AROUSAL_FULL : AROUSAL_NONE
		penis.update_sprite_suffix()

/datum/custom_sprite_editor/markings/update_draw_area()
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	has_parts = !!length(custom_sprite_body_parts(preview_body))
	canvas.exposure = exposure()
	canvas.show_map(body_map(canvas))
	fit_regions()

/// The canvas went back to how it showed the body when a history step was made: the window's buttons follow, and its guides once they're drawn.
/datum/custom_sprite_editor/markings/proc/follow_canvas()
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	hide_parts = !!(canvas.exposure & CUSTOM_SPRITE_PARTS_HIDDEN)
	hide_underwear = !!(canvas.exposure & CUSTOM_SPRITE_UNDERWEAR_HIDDEN)
	erect = !!(canvas.exposure & CUSTOM_SPRITE_ERECT)
	fit_regions()
	unlocked_bounds = deep_copy_list(workspace.draw_bounds)
	sync_locked_views(push = FALSE)
	refresh_custom_palette()
	request_rebuild(reuse_body = TRUE)

/// Fits everything that goes by region to the map the canvas shows: the drawable area, the locks and the selection.
/datum/custom_sprite_editor/markings/proc/fit_regions()
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	if(region_map != canvas.region_map)
		region_map = canvas.region_map
		region_zones = canvas.region_zones
		static_dirty = TRUE
		results_cache = null
		clear_selection_preview()
		keep_selection_shown()
	add_regions(canvas)
	// Bounds cover every region, locked or not; the mask decides what can be painted.
	canvas.draw_bounds = deep_copy_list(canvas.body_map.bounds)
	canvas.locked = null
	apply_region_locks()

/// Moves the selection off a region the canvas no longer shows: from a body part to its other drawing, or else to the limb it's on.
/datum/custom_sprite_editor/markings/proc/keep_selection_shown()
	if(!selected_zone || !preview_body || (selected_zone in region_zones))
		return
	var/list/nearest = list()
	for(var/datum/bodypart_overlay/mutant/part, limb in custom_sprite_body_parts(preview_body))
		var/list/part_zones = part.custom_marking_zones()
		if(selected_zone in part_zones)
			var/obj/item/bodypart/carrier = limb
			nearest += part_zones + carrier.body_zone
	nearest += BODY_ZONE_CHEST
	nearest += region_zones
	nearest &= region_zones
	selected_zone = length(nearest) ? nearest[1] : null
	focus_revision++

/**
 * Keeps locked regions out of the paintable mask, so the canvas shades them and every tool refuses them.
 *
 * Locks can change while the window is open, such as when clothing goes on, so this also runs
 * whenever the view locks are synced.
 *
 * Returns TRUE when the locks changed.
 */
/datum/custom_sprite_editor/markings/proc/apply_region_locks()
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	var/list/reasons = locked_regions()
	lock_reasons = reasons
	var/list/locked = list()
	for(var/index in 1 to length(region_zones))
		if(reasons[region_zones[index]])
			locked += custom_sprite_index_char(index)
	if(canvas.locked && compare_list(canvas.locked, locked))
		return FALSE
	canvas.locked = locked
	clear_selection_preview(schedule = TRUE)
	canvas.draw_mask = length(locked) ? custom_sprite_region_mask(region_map, locked) : canvas.body_map.mask
	return TRUE

/// Zone -> why it's locked, as the canvas enforces it. Worked out afresh only while the canvas isn't built.
/datum/custom_sprite_editor/markings/proc/current_locks()
	return resources_ready ? lock_reasons : locked_regions()

/datum/custom_sprite_editor/markings/sync_locked_views(push = TRUE)
	// First what the artist may see, which locks regions too.
	var/views_changed = ..(FALSE)
	var/regions_changed = resources_ready && apply_region_locks()
	if(push && (regions_changed || views_changed))
		push()
	return regions_changed || views_changed

/datum/custom_sprite_editor/markings/apply_draft_base_markings()
	pose_preview_body()
	for(var/zone, entries in workspace.markings_context)
		custom_style_apply_base_markings(preview_body, zone, entries, emissives_allowed())
	preview_body.update_body()

/// Captured before anything is taken off for the guide: paint is covered whether or not the guide shows what covers it.
/datum/custom_sprite_editor/markings/capture_covers()
	var/list/key = list()
	var/hidden_underwear = preview_body.underwear_visibility
	if(can_hide_underwear())
		preview_body.underwear_visibility = NONE
	cover_looks = custom_sprite_cover_looks(preview_body, key, context == "salon" ? session?.recipient() : null, parts = !hide_parts)
	preview_body.underwear_visibility = hidden_underwear
	cover_key = json_encode(key)

/datum/custom_sprite_editor/markings/cover_rows_for(direction)
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	return custom_sprite_cover_rows(cover_looks, direction, canvas.body_map, cover_key, unlocked_bounds?[direction])

/**
 * Selects a region from outside the window, such as a limb's Custom button.
 *
 * A region this body doesn't have, or one that's locked, keeps the current selection and says why.
 * With nothing usable selected, the torso is picked, or else the first region that isn't locked.
 * When every region is locked one is still selected, so the window can name it and say why.
 */
/datum/custom_sprite_editor/markings/proc/focus_region(zone)
	var/list/locked = locked_regions()
	if((zone in region_zones) && !(zone in locked))
		selected_zone = zone
	else
		if(zone in locked)
			notify(locked[zone])
		else if(zone in GLOB.custom_marking_zone_labels)
			notify("This body has no [LOWER_TEXT(GLOB.custom_marking_zone_labels[zone])] right now.")
		if(!(selected_zone in region_zones) || (selected_zone in locked))
			var/list/available = region_zones - locked
			if(!length(available))
				available = region_zones
			selected_zone = (BODY_ZONE_CHEST in available) ? BODY_ZONE_CHEST : (length(available) ? available[1] : null)
	focus_revision++
	push()

/**
 * What saving would write for every region right now, cached per draft state.
 *
 * Returns zone -> list("drawing", "markings", "changed", "error"). `markings` is null for regions
 * without native markings, such as the taur.
 */
/datum/custom_sprite_editor/markings/proc/region_results(list/preview_frames)
	var/revision = "[draft_revision]|[save_revision]|[length(workspace.undo_stack)]|[length(workspace.redo_stack)]"
	if(!preview_frames && results_cache && results_revision == revision)
		return results_cache
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	. = list()
	for(var/zone, entry in custom_sprite_zone_results(canvas.draft_pixels(preview_frames), saved_drawings, saved_pixels))
		var/list/drawing = entry["drawing"]
		var/changed = entry["changed"]
		var/list/emissive = workspace.emissive[zone]
		if(drawing && emissive && json_encode(custom_sprite_emissive_settings(drawing["emissive"])) != json_encode(emissive))
			drawing = drawing.Copy()
			drawing["emissive"] = emissive.Copy()
			changed = TRUE
		var/list/markings = workspace.markings_context[zone]
		if(!isnull(markings) && json_encode(markings) != json_encode(saved_markings[zone]))
			changed = TRUE
		.[zone] = list("drawing" = drawing, "markings" = markings, "changed" = changed, "error" = entry["error"])
	if(!preview_frames)
		results_cache = .
		results_revision = revision

/// One region's would-be-saved package.
/datum/custom_sprite_editor/markings/proc/region_package(zone, list/results)
	return custom_style_package("markings", zone, results[zone]?["drawing"], null, results[zone]?["markings"])

/// The would-be-saved package of every region this body has, zone -> package, as a whole-body export holds them.
/datum/custom_sprite_editor/markings/proc/body_packages()
	. = list()
	var/list/results = region_results()
	for(var/zone in body_zones())
		.[zone] = region_package(zone, results)

/datum/custom_sprite_editor/markings/current_package()
	return region_package(selected_zone, region_results())

/// Saves every changed region in one write. Untouched regions aren't written.
/datum/custom_sprite_editor/markings/save_drawing()
	var/list/results = region_results()
	var/list/packages = list()
	var/list/rotate_keys = list()
	var/list/rotations = workspace.unsaved_rotations()
	for(var/zone, result in results)
		if(!result["changed"])
			continue
		if(result["error"])
			save_error = "[result["error"]] Your drawing is kept in this session. Press Ctrl+S to retry."
			push()
			return FALSE
		packages += list(region_package(zone, results))
		if(zone in rotations)
			rotate_keys += custom_style_key("markings", zone)
	if(length(packages))
		var/error = preferences.commit_custom_styles(packages, slot, rotate_keys)
		if(error)
			save_error = "[error] Your drawing is kept in this session. Press Ctrl+S to retry."
			push()
			return FALSE
	mark_saved()
	update_restorable()
	save_error = null
	save_revision++
	return TRUE

/// The saved canvas becomes the reference for the next save.
/datum/custom_sprite_editor/markings/proc/mark_saved()
	load_saved_state()
	workspace.mark_saved()

/datum/custom_sprite_editor/markings/refresh_preview(push = TRUE)
	preview_timer = null
	if(closing || !resources_ready)
		return
	apply_selection_preview()
	if(refresh_composed_previews(push))
		return
	var/list/results = region_results(selection_frames)
	update_restorable()
	var/new_hash = md5(json_encode(results))
	if(preview_hash == new_hash)
		return
	adopt_preview(capture_region_previews(results), new_hash, push)

/// Puts exactly what saving would write on the preview body and captures its look. A region too colorful to save shows its saved paint.
/datum/custom_sprite_editor/markings/proc/capture_region_previews(list/results)
	var/list/shown = results.Copy()
	for(var/zone, entry_untyped in results)
		var/list/entry = entry_untyped
		if(entry["error"])
			entry = entry.Copy()
			entry["drawing"] = saved_drawings[zone]
			shown[zone] = entry
	custom_sprite_apply_region_results(preview_body, shown, emissives_allowed())
	return custom_sprite_preview_appearance(preview_body, render_overlays())

/// All four views' data URLs of the preview body wearing these results, for import and restore previews.
/datum/custom_sprite_editor/markings/proc/render_region_previews(list/results)
	return custom_sprite_render_views(capture_region_previews(results), max(workspace.width, custom_sprite_preview_width(preview_body)), CALLBACK(src, PROC_REF(publish_picture)), workspace.height, "[picture_name]_candidate")

/// Puts every region's drawing and base markings on a body, then redraws it once.
/proc/custom_sprite_apply_region_results(mob/living/carbon/human/body, list/results, allow_emissives)
	body.AddComponent(/datum/component/custom_sprite_appearance)
	for(var/zone, result in results)
		if(!isnull(result["markings"]))
			custom_style_apply_base_markings(body, zone, result["markings"], allow_emissives)
		var/list/drawing = custom_sprite_appearance_drawing(result["drawing"], allow_emissives)
		if(drawing)
			LAZYSET(body.dna.custom_limb_markings, zone, drawing)
		else
			LAZYREMOVE(body.dna.custom_limb_markings, zone)
		var/obj/item/bodypart/limb = body.get_bodypart(custom_marking_zone_limb(zone))
		limb?.apply_custom_marking(drawing, custom_marking_zone_overlay_type(zone))
	body.sync_custom_part_paint(results)
	body.update_body()

/datum/custom_sprite_editor/markings/ui_static_data(mob/user)
	. = ..()
	// The window makes the mask from the regions and lockedRegions.
	. -= "drawMask"
	.["markingSheetsKey"] = marking_sheets_key()
	if(needs_static("labels", "all"))
		.["regionLabels"] = GLOB.custom_marking_zone_labels
		.["maxBaseMarkings"] = MAXIMUM_MARKINGS_PER_LIMB
		.["emissive"] = custom_sprite_emissive_settings(FALSE)
	if(needs_static("markings", "[preview_body?.dna.species.id]|[offers_mismatched_markings()]"))
		var/list/choices = list()
		for(var/zone in GLOB.custom_marking_zone_labels)
			if(zone in GLOB.body_markings_per_limb)
				choices[zone] = marking_choices(zone)
		.["regionMarkingChoices"] = choices
		.["markingIconIds"] = custom_sprite_marking_icon_ids()
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	if(needs_static("regions", canvas.body_map.key))
		.["regions"] = region_map
		.["regionZones"] = region_zones

/datum/custom_sprite_editor/markings/ui_data(mob/user)
	. = ..()
	// Region emission lives in regionEmissive; the all-off view flags are static data.
	. -= "emissive"
	.["selectedZone"] = selected_zone
	.["focusRevision"] = focus_revision
	.["regionEmissive"] = workspace.emissive
	// Strokes come back with this, so one drawn while the canvas showed the body another way is refused.
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	.["exposure"] = canvas.exposure
	// One of the body's buttons was pressed and the canvas still shows it the old way, so it takes no paint.
	.["bodyChanging"] = canvas.exposure != exposure()
	.["canShowErect"] = can_show_erect() && !!length(region_zones & list(ORGAN_SLOT_PENIS, CUSTOM_MARKING_ZONE_PENIS_ERECT))
	.["erect"] = erect
	.["lockedRegions"] = current_locks()
	if(rows_context != workspace.markings_context)
		rows_context = workspace.markings_context
		marking_rows = list()
		for(var/zone in rows_context)
			marking_rows[zone] = region_marking_rows(zone)
	.["regionMarkings"] = marking_rows
	if(candidate)
		var/list/names = list()
		for(var/zone in candidate["regions"])
			names += GLOB.custom_marking_zone_labels[zone]
		var/list/shown = .["candidate"]
		shown["regions"] = names
		shown["skipped"] = candidate["skipped"]
	.["paletteNotice"] = palette_notice()

/**
 * Explains colors the window can't take: a region over its own limit first, then a canvas over the shared one.
 *
 * Only a canvas over the shared limit can hold a region over its own, so ordinary strokes skip the check.
 */
/datum/custom_sprite_editor/markings/proc/palette_notice()
	if(length(workspace.palette) <= CUSTOM_SPRITE_MAX_COLORS)
		return null
	for(var/_zone, result in region_results())
		if(result["error"])
			return "[result["error"]] You can't save or export until some are gone."
	return "Your markings already use more than [CUSTOM_SPRITE_MAX_COLORS] colors between them, so new colors can't be added until some are gone."

/// Whether regions may take markings meant for other species. The salon follows the recipient's preference, since the markings land on their character.
/datum/custom_sprite_editor/markings/proc/offers_mismatched_markings()
	var/datum/preferences/owner = context == "salon" ? GLOB.preferences_datums[session?.recipient_ckey] : preferences
	return owner?.read_preference(/datum/preference/toggle/allow_mismatched_parts)

/// The base markings a region may take, as character setup offers them.
/datum/custom_sprite_editor/markings/proc/marking_choices(zone)
	return body_markings_of_zone_for_species(zone, preview_body?.dna.species.id, offers_mismatched_markings())

/// A region's native markings in layer order, as its Base markings section shows them. A locked marking's colour is its own.
/datum/custom_sprite_editor/markings/proc/region_marking_rows(zone)
	. = list()
	var/index = 0
	for(var/list/entry as anything in workspace.markings_context[zone])
		index++
		var/datum/body_marking/marking = GLOB.body_markings[entry["name"]]
		. += list(list("index" = index, "name" = entry["name"], "color" = entry["color"], "locked" = marking?.color_mode == MARKING_COLOR_LOCKED))

/**
 * Returns the marking a region's rows already wear that keeps another off it: one of its exclusion group. The preview and saving
 * set a region through set_zone_from_list(), which drops the second marking of a group, so the editor refuses it first.
 *
 * Arguments:
 * - entries: the region's marking records, in order.
 * - name: the marking that would go on.
 * - ignore_index: the row that marking would replace, or is itself, whose own marking doesn't count.
 *
 * Returns:
 * - text: the name of the marking in the way, or null.
 */
/proc/custom_style_marking_conflict(list/entries, name, ignore_index)
	var/datum/body_marking/marking = GLOB.body_markings[name]
	var/group = marking?.exclusion_group
	if(!group)
		return null
	var/index = 0
	for(var/list/entry as anything in entries)
		index++
		if(index == ignore_index)
			continue
		var/datum/body_marking/worn = GLOB.body_markings[entry["name"]]
		if(worn?.exclusion_group == group)
			return entry["name"]

/datum/custom_sprite_editor/markings/editor_act(action, list/params, datum/tgui/ui)
	var/static/list/region_actions = list("selectRegion", "setEmissive", "clear", "setBaseMarking", "addBaseMarking", "removeBaseMarking", "pickBaseMarkingColor")
	if(action in list("exportStyle", "restorePrevious"))
		return prompt_action(action, ui.user)
	// The window sends its own update once the sheets' art has arrived.
	if(action == "markingSheets")
		send_marking_sheets(ui, params["have"])
		return FALSE
	if(action == "toggleErect")
		if(!can_show_erect())
			return FALSE
		erect = !erect
		request_rebuild(reuse_body = TRUE)
		return TRUE
	if(!(action in region_actions))
		return null
	var/zone = params["zone"]
	// The server's selection decides which region these act on; a window out of step is refused, and so is a locked region.
	if(!(zone in region_zones) || (zone in current_locks()) || (action != "selectRegion" && zone != selected_zone))
		return FALSE
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	switch(action)
		if("selectRegion")
			selected_zone = zone
			// The window already shows its own selection.
			return FALSE
		if("setEmissive")
			var/direction = params["dir"]
			var/enabled = params["enabled"]
			var/list/current = canvas.emissive[zone]
			if(!current || !istext(direction) || !(direction in current) || !isnum(enabled) || !(enabled in list(TRUE, FALSE)) || (enabled && !emissives_allowed()))
				return FALSE
			if(current[direction] == enabled)
				return TRUE
			var/list/emissive = canvas.emissive.Copy()
			emissive[zone] = current.Copy()
			emissive[zone][direction] = enabled
			canvas.emissive = emissive
			// The paint glows or blocks differently now, though a composed preview's pixels stay as they are.
			glow_urls = list()
			if(lights_off)
				draw_glows(list(visible_direction))
				request_other_views()
		if("clear")
			if(!canvas.clear_region(params["dir"], zone))
				return FALSE
		if("setBaseMarking")
			var/name = params["name"]
			if(!isnum(params["index"]) || !istext(name) || !(name in marking_choices(zone)) || custom_style_marking_data(canvas.markings_context[zone])[name])
				return FALSE
			// Another row wearing a marking of its exclusion group keeps it off, as saving would drop it; the window says why.
			var/in_the_way = custom_style_marking_conflict(canvas.markings_context[zone], name, params["index"])
			if(in_the_way)
				transfer_error = "[name] can't be worn with [in_the_way], which the [LOWER_TEXT(GLOB.custom_marking_zone_labels[zone])] already wears."
				return TRUE
			// A renamed row keeps its colour, unless its new marking is locked: that starts in its own colour, as in character setup.
			var/datum/body_marking/marking = GLOB.body_markings[name]
			return write_region_marking(zone, params["index"], name, marking.color_mode == MARKING_COLOR_LOCKED ? default_marking_color(name) : null)
		if("addBaseMarking")
			var/list/markings = custom_style_marking_data(canvas.markings_context[zone])
			if(!(zone in canvas.markings_context) || length(markings) >= MAXIMUM_MARKINGS_PER_LIMB)
				return FALSE
			var/list/choices = marking_choices(zone) - markings
			if(!length(choices))
				return FALSE
			// One picked from a sheet goes on as it is, unless a worn marking's exclusion group keeps it off.
			var/picked = params["name"]
			if(!isnull(picked))
				if(!istext(picked) || !(picked in choices))
					return FALSE
				var/in_the_way = custom_style_marking_conflict(canvas.markings_context[zone], picked)
				if(in_the_way)
					transfer_error = "[picked] can't be worn with [in_the_way], which the [LOWER_TEXT(GLOB.custom_marking_zone_labels[zone])] already wears."
					return TRUE
				return write_region_marking(zone, null, picked, default_marking_color(picked))
			// The first choice no worn marking's exclusion group keeps off, as saving would drop it; the window says why if none is.
			for(var/name in choices)
				if(!custom_style_marking_conflict(canvas.markings_context[zone], name))
					return write_region_marking(zone, null, name, default_marking_color(name))
			transfer_error = "Every other marking the [LOWER_TEXT(GLOB.custom_marking_zone_labels[zone])] can take can't be worn with one it already wears."
			return TRUE
		if("removeBaseMarking")
			if(!isnum(params["index"]))
				return FALSE
			return write_region_marking(zone, params["index"], null, null)
		if("pickBaseMarkingColor")
			var/index = params["index"]
			var/list/entries = canvas.markings_context[zone]
			if(!isnum(index) || index < 1 || index > length(entries))
				return FALSE
			var/list/entry = entries[index]
			// A locked marking keeps its colour, as in character setup.
			var/datum/body_marking/marking = GLOB.body_markings[entry["name"]]
			if(marking?.color_mode == MARKING_COLOR_LOCKED)
				return FALSE
			var/color = tgui_color_picker(ui.user, "Choose a color for [entry["name"]].", "Limb markings", entry["color"])
			if(!can_edit(ui.user) || !custom_sprite_color(color))
				return FALSE
			// The list may have changed while the picker was open.
			entries = canvas.markings_context[zone]
			if(index > length(entries) || entries[index]["name"] != entry["name"])
				return FALSE
			return write_region_marking(zone, index, entry["name"], custom_sprite_color(color))
	draft_edited()
	return TRUE

/// Rewrites one region's native markings as an undoable draft change.
/datum/custom_sprite_editor/markings/proc/write_region_marking(zone, index, name, color)
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	var/list/context = canvas.markings_context
	// Checked afresh: the colour picker may have waited while the region was covered.
	if(!(zone in context) || (zone in locked_regions()))
		return FALSE
	var/list/entries = custom_style_rewrite_markings(context[zone], index, name, color)
	if(isnull(entries))
		return FALSE
	var/list/new_context = list()
	for(var/region, region_markings in context)
		new_context[region] = custom_style_copy_markings(region_markings)
	new_context[zone] = entries
	canvas.replace_zones(null, "Change base markings", new_context)
	draft_changed()
	// The palette keeps its sampled shades until the rebuild samples the new look.
	refresh_custom_palette()
	request_rebuild()
	return TRUE

/**
 * Export and Restore ask whether they mean the whole body or the selected region. Sleeps.
 *
 * Returns TRUE when the window should update.
 */
/datum/custom_sprite_editor/markings/proc/prompt_action(action, mob/user)
	var/zone = selected_zone
	var/label = GLOB.custom_marking_zone_labels[zone]
	if(action == "exportStyle")
		var/choice = tgui_alert(user, "Export the whole body, or just the [LOWER_TEXT(label)]?", "Export style", list("Whole body", label, "Cancel"))
		if(!can_edit(user) || !choice || choice == "Cancel")
			return FALSE
		transfer_notice = null
		transfer_error = export_problem(choice == "Whole body" ? body_zones() : list(zone))
		if(transfer_error)
			return TRUE
		if(choice == "Whole body")
			transfer_error = custom_style_send_body(user.client, body_packages())
		else
			transfer_error = custom_style_send(user.client, region_package(zone, region_results()))
		if(!transfer_error)
			notify("Style exported.")
		return TRUE
	var/list/previous = restorable_regions()
	if(!length(previous))
		return FALSE
	var/list/choices = list("Whole body")
	if(previous[zone])
		choices += label
	choices += "Cancel"
	var/choice = tgui_alert(user, "Restore the whole body's previous saved style, or just the [LOWER_TEXT(label)]?", "Restore previous saved style", choices)
	if(!can_edit(user) || !choice || choice == "Cancel")
		return FALSE
	// The draft may have moved on while the prompt was open.
	previous = restorable_regions()
	if(choice != "Whole body")
		var/list/single = list()
		if(previous[zone])
			single[zone] = previous[zone]
		previous = single
	if(!length(previous))
		return FALSE
	show_region_candidate(previous, "restore")
	return TRUE

/// Why these regions can't be exported right now, or null.
/datum/custom_sprite_editor/markings/proc/export_problem(list/zones)
	var/list/results = region_results()
	for(var/zone in zones)
		var/error = results[zone]?["error"]
		if(error)
			return "[error] Remove some before exporting."

/// Each region's previous saved style that differs from what it would save now.
/datum/custom_sprite_editor/markings/proc/restorable_regions()
	. = list()
	var/list/previous = list()
	for(var/zone in body_zones())
		var/list/package = preferences.custom_style_previous_package("markings", zone)
		if(package)
			previous[zone] = package
	// Most bodies have none, and working out what every region would save isn't free.
	if(!length(previous))
		return
	var/list/results = region_results()
	for(var/zone, package in previous)
		if(!custom_style_matches(package, region_package(zone, results)))
			.[zone] = package

/datum/custom_sprite_editor/markings/update_restorable()
	can_restore_previous = length(restorable_regions()) > 0

/// A whole-body file previews its regions; a single-region file its own; a drawing-only file goes into the selected region.
/datum/custom_sprite_editor/markings/preview_received(list/result)
	var/list/regions = result["body"]
	if(!regions)
		var/list/package = result["package"]
		if(result["legacy"])
			var/list/drawing = package["drawing"]
			var/width = custom_marking_zone_width(selected_zone)
			// Old files are 32 wide; the taur region centres them, as its single-zone editor did.
			if(drawing && custom_sprite_width(drawing) < width)
				drawing = custom_sprite_resize_drawing(drawing, width)
			package = custom_style_package("markings", selected_zone, drawing, null)
		if(package["target"] != "markings")
			transfer_error = "That style is for [package["target"] == "facial_hair" ? "facial hair" : "hair"], not markings."
			return FALSE
		regions = list()
		regions[package["zone"]] = package
	return show_region_candidate(regions, "import")

/**
 * Previews regions from an import or restoration before they replace anything.
 *
 * Regions this body doesn't have, and regions that are locked, are skipped and named in the
 * preview with the reason. Nothing in the draft changes until the candidate is confirmed.
 *
 * Returns TRUE when a preview is waiting for confirmation; otherwise transfer_error says why.
 */
/datum/custom_sprite_editor/markings/proc/show_region_candidate(list/regions, source)
	var/list/usable = list()
	var/list/skipped = list()
	var/list/body_zones = body_zones()
	var/list/locked = locked_regions()
	var/only_locked = TRUE
	for(var/zone, package in regions)
		var/label = GLOB.custom_marking_zone_labels[zone] || zone
		if(!(zone in body_zones))
			skipped += "[label] (not on this body)"
			only_locked = FALSE
		else if(zone in locked)
			skipped += "[label] (not available right now)"
		else
			usable[zone] = custom_style_copy_package(package)
	if(!length(usable))
		transfer_error = length(skipped) && only_locked ? "None of that style's regions can be changed right now." : "That style has no regions this body has."
		return FALSE
	var/problem = region_candidate_problem(usable)
	if(problem)
		transfer_error = problem
		return FALSE
	candidate = list("regions" = usable, "skipped" = skipped, "source" = source, "revision" = draft_revision, "summary" = null, "previews" = null)
	candidate["previews"] = candidate_cache[candidate_key()]
	if(isnull(candidate["previews"]))
		request_candidate()
	return TRUE

/// A whole-body candidate is keyed by every region it would set and the body it's drawn on.
/datum/custom_sprite_editor/markings/candidate_key()
	return json_encode(list(md5(json_encode(candidate_results(candidate["regions"]))), REF(preview_body), resources_markings, exposure()))

/datum/custom_sprite_editor/markings/candidate_previews()
	return render_region_previews(candidate_results(candidate["regions"]))

/// Why candidate regions can't replace their parts of this draft, or null.
/datum/custom_sprite_editor/markings/proc/region_candidate_problem(list/regions)
	if(!resources_ready)
		return "The preview isn't available right now."
	for(var/zone, reason in locked_regions())
		if(zone in regions)
			return reason
	for(var/zone, package in regions)
		var/label = LOWER_TEXT(GLOB.custom_marking_zone_labels[zone])
		var/list/drawing = package["drawing"]
		if(custom_style_has_emission(drawing) && !emissives_allowed())
			return "There's glowing paint on the [label], but emissive appearance is disabled for this character."
		if(!emissives_allowed())
			for(var/list/entry as anything in package["markings"])
				if(entry["emissive"])
					return "The [label] has glowing base markings, but emissive appearance is disabled for this character."
		// Saving would drop the second marking of an exclusion group, so a style holding two is refused.
		var/list/package_markings = package["markings"]
		var/index = 0
		for(var/list/entry as anything in package_markings)
			index++
			var/in_the_way = custom_style_marking_conflict(package_markings, entry["name"], index)
			if(in_the_way)
				return "The [label] has [entry["name"]] and [in_the_way], which can't be worn together."
		if(drawing && !custom_marking_zone_fits(zone, drawing))
			return "The [label] drawing is the wrong size for that region."
		// A body part shows whatever of its paint its art has room for, as it does when its style changes.
		if(custom_marking_part_zone(zone))
			continue
		var/outside = custom_style_paint_outside(drawing, null, custom_sprite_body_draw_mask(preview_body, zone, custom_marking_zone_width(zone)))
		if(outside)
			return "The [outside] view has paint outside the [label]."
	return null

/// What every region would hold with a candidate applied.
/datum/custom_sprite_editor/markings/proc/candidate_results(list/regions)
	. = list()
	var/list/results = region_results()
	for(var/zone, entry_untyped in results)
		var/list/entry = entry_untyped
		.[zone] = entry.Copy()
	for(var/zone, package in regions)
		var/list/entry = .[zone] || list()
		entry["drawing"] = package["drawing"]
		if(!isnull(package["markings"]))
			entry["markings"] = package["markings"]
		.[zone] = entry

/// Replaces the confirmed regions as one undoable action.
/datum/custom_sprite_editor/markings/apply_candidate()
	if(!candidate)
		return FALSE
	var/list/regions = candidate["regions"]
	var/source = candidate["source"]
	if(candidate["revision"] != draft_revision)
		candidate = null
		transfer_error = "The drawing changed after the preview. Import the style again."
		return FALSE
	candidate = null
	transfer_error = region_candidate_problem(regions)
	if(transfer_error)
		return FALSE
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = workspace
	var/list/new_markings = list()
	for(var/zone, entries in canvas.markings_context)
		new_markings[zone] = custom_style_copy_markings(regions[zone]?["markings"] || entries)
	var/list/new_emissive = canvas.emissive.Copy()
	// A confirmed region replaces the old one outright, paint other limbs and parts cover included.
	var/list/new_pixels = list()
	for(var/zone, package in regions)
		new_emissive[zone] = custom_sprite_emissive_settings(package["drawing"]?["emissive"])
		new_pixels[zone] = custom_sprite_zone_pixels(zone, package["drawing"])
	var/list/before = canvas.last_transaction()
	canvas.replace_zones(new_pixels, source == "restore" ? "Restore saved style" : "Import style", new_markings, new_emissive)
	var/list/applied = canvas.last_transaction()
	// Saving keeps each replaced style as the previous one, unless the import is undone first.
	if(applied != before)
		applied["rotate"] = assoc_to_keys(regions)
	refresh_custom_palette()
	request_rebuild()
	notify(source == "restore" ? "Previous saved style restored. Save to keep it." : "Style imported.")
	return TRUE

