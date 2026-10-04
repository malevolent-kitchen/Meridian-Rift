#define CONDO_PREVIEW_MAX_PX 480
#define CONDO_PREVIEW_CACHE_DIR "data/condo_previews/"

/datum/asset/simple/condo_previews

/proc/condo_preview_asset_name(mappath)
	if(!mappath)
		return null
	var/list/path_parts = splittext("[mappath]", "/")
	return "condo_[replacetext(path_parts[length(path_parts)], ".dmm", "")].png"

/proc/condo_skip_turf(turf/check)
	return isspaceturf(check) || isopenspaceturf(check) || istype(check, /turf/cordon)

/proc/condo_flat_render(datum/turf_reservation/condo/room)
	var/turf/bottom_left = room.bottom_left_turfs[1]
	if(!bottom_left)
		return null
	var/min_x = bottom_left.x
	var/min_y = bottom_left.y
	var/icon/result = icon('icons/blanks/96x96.dmi', "nothing")
	result.Scale(room.width * ICON_SIZE_X, room.height * ICON_SIZE_Y)
	var/list/movables = list()
	for(var/turf/room_turf as anything in room.reserved_turfs)
		if(condo_skip_turf(room_turf))
			continue
		var/icon/floor_icon = getFlatIcon(room_turf, no_anim = TRUE)
		if(floor_icon)
			result.Blend(floor_icon, ICON_OVERLAY, (room_turf.x - min_x) * ICON_SIZE_X, (room_turf.y - min_y) * ICON_SIZE_Y)
		for(var/atom/movable/thing in room_turf)
			if(thing.invisibility)
				continue
			movables += thing
		CHECK_TICK
	sortTim(movables, GLOBAL_PROC_REF(cmp_atom_layer_asc))
	for(var/atom/movable/thing as anything in movables)
		var/icon/thing_icon = getFlatIcon(thing, no_anim = TRUE)
		if(thing_icon)
			result.Blend(thing_icon, ICON_OVERLAY, (thing.x - min_x) * ICON_SIZE_X + thing.pixel_x + thing.step_x, (thing.y - min_y) * ICON_SIZE_Y + thing.pixel_y + thing.step_y)
		CHECK_TICK
	result.Blend("#000", ICON_UNDERLAY)
	var/longest = max(result.Width(), result.Height())
	if(longest > CONDO_PREVIEW_MAX_PX)
		var/scale = CONDO_PREVIEW_MAX_PX / longest
		result.Scale(round(result.Width() * scale), round(result.Height() * scale))
	return result

/datum/controller/subsystem/condos/proc/prerender_previews()
	var/datum/asset/simple/condo_previews/preview_assets = get_asset_datum(/datum/asset/simple/condo_previews)
	for(var/interior_name in condo_templates)
		// @mod ADDITION START - RUNTIME_OWNERSHIP
		if(previews_shutting_down)
			return
		// @mod ADDITION END
		var/datum/map_template/condo/chosen = condo_templates[interior_name]
		var/icon/photo = load_or_render_preview(chosen)
		if(photo)
			var/asset_name = condo_preview_asset_name(chosen.mappath)
			preview_assets.assets[asset_name] = SSassets.transport.register_asset(asset_name, fcopy_rsc(photo))
		CHECK_TICK
	// A client can cache an incomplete list of preview URLs.
	preview_assets.cached_serialized_url_mappings = null

/datum/controller/subsystem/condos/proc/load_or_render_preview(datum/map_template/condo/chosen)
	var/hash = rustg_hash_file(RUSTG_HASH_MD5, chosen.mappath)
	if(!hash)
		return photograph_interior(chosen)
	var/list/path_parts = splittext("[chosen.mappath]", "/")
	var/base = replacetext(path_parts[length(path_parts)], ".dmm", "")
	var/cache_path = "[CONDO_PREVIEW_CACHE_DIR][base]-[hash].dmi"
	if(fexists(cache_path))
		return icon(cache_path)
	var/icon/photo = photograph_interior(chosen)
	if(photo)
		fcopy(photo, cache_path)
	return photo

/// Loads one interior into a temp reservation, flattens it to an icon, frees the room.
/datum/controller/subsystem/condos/proc/render_interior(datum/map_template/condo/chosen) // @mod WAS - RUNTIME_OWNERSHIP: /datum/controller/subsystem/condos/proc/photograph_interior(datum/map_template/condo/chosen)
	var/datum/turf_reservation/condo/room = SSmapping.request_turf_block_reservation(chosen.width, chosen.height, 1, reservation_type = /datum/turf_reservation/condo)
	if(!room)
		return null

	var/datum/turf_reservation/condo/room = SSmapping.request_turf_block_reservation(chosen.width, chosen.height, 1, reservation_type = /datum/turf_reservation/condo)
	var/turf/bottom_left = room?.bottom_left_turfs[1]
	if(previews_shutting_down || !bottom_left)
		qdel(room)
		return null

	// A reservation can finish after shutdown. Count only previews that have a room.
	active_preview_renders++
	var/exception/failure
	try
		if(chosen.force_condo_area)
			chosen.load(bottom_left)
			condo_force_areas(room)
		else
			// Use a separate template so real rooms keep their bluespace exits.
			var/datum/map_template/preview = new(chosen.mappath, chosen.name, TRUE)
			var/list/models = preview.cached_map.build_cache()
			for(var/key in models)
				var/list/members = models[key][1]
				if(ispath(members[length(members) - 1], /turf/open/space))
					members[length(members)] = /area/template_noop
			preview.load(bottom_left)
		. = condo_flat_render(room)
	catch(var/exception/error)
		failure = error
	qdel(room)
	active_preview_renders--
	if(failure)
		throw failure
	if(previews_shutting_down)
		return null

#undef CONDO_PREVIEW_MAX_PX
#undef CONDO_PREVIEW_CACHE_DIR
