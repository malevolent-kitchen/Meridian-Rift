#define ITEM_MUSIC_RANGE 12

/// Shared mixer for devices and area music. It runs only during playback.
GLOBAL_DATUM_INIT(item_music_mixer, /datum/item_music_mixer, new)

/datum/item_music_mixer
	/// The mixer keeps only active sources. Each panel owns its listener.
	var/list/datum/item_music_source/sources = list()
	/// Highest session ID assigned this round. Stop Sounds uses it as a cutoff.
	var/last_id = 0
	/// A change to a source can affect a stationary listener.
	var/revision = 0
	/// Unique spatial cells that intersect the active sources.
	var/list/datum/spatial_grid_cell/cells = list()
	/// Track changes invalidate listener choices but do not change the search area.
	var/cells_dirty = TRUE
	/// The panels that need a stop if they leave the search area on the next pass.
	var/list/datum/tgui_panel/audience = list()

/datum/item_music_mixer/proc/stop_all()
	for(var/datum/item_music_source/source as anything in sources)
		source.stop_track()

/datum/item_music_mixer/process(seconds_per_tick)
	var/now = REALTIMEOFDAY
	for(var/datum/item_music_source/source as anything in sources)
		var/turf/position = get_turf(source.device)
		if(!position)
			source.stop_track()
			continue
		if(!source.personal && now - source.started_at >= source.track["duration_ds"])
			source.advance_playlist(now)
			if(!source.track)
				continue
		if(position != source.source_turf)
			source.source_turf = position
			source.area_cells = null
			cells_dirty = TRUE
			revision++

	// Cache cell boundaries. Read the current occupants even if the sources stay still.
	if(cells_dirty)
		cells.Cut()
		for(var/datum/item_music_source/source as anything in sources)
			cells |= source.listener_cells()
		cells_dirty = FALSE

	// The usual case has one device. Reject the outer parts of its cells before reading preferences.
	var/datum/item_music_source/only_source = length(sources) == 1 ? sources[1] : null
	var/turf/center = only_source?.area_type ? null : only_source?.source_turf
	var/list/heard = list()
	for(var/datum/spatial_grid_cell/cell as anything in cells)
		for(var/mob/listener as anything in cell.client_contents)
			var/client/player = listener.client
			var/datum/tgui_panel/panel = player?.tgui_panel
			if(!panel || isnewplayer(listener) || HAS_TRAIT(listener, TRAIT_DEAF))
				continue
			var/turf/position = get_turf(listener)
			var/datum/item_music_listener/delivery = panel.item_music
			if(center && !delivery?.current_id && get_dist(position, center) > ITEM_MUSIC_RANGE)
				continue
			var/preference = player.prefs?.read_preference(/datum/preference/numeric/volume/sound_jukebox)
			if(!preference)
				continue
			if(!delivery || delivery.last_turf != position || delivery.last_revision != revision || delivery.last_preference != preference)
				if(!panel.is_ready())
					continue
				if(!delivery)
					delivery = new
					panel.item_music = delivery
				// Retry a delayed start even if the player stops at the range boundary.
				delivery.last_revision = now < delivery.next_start ? null : revision
				delivery.last_turf = position
				delivery.last_preference = preference
				var/message = delivery.update(sources, position, preference, now)
				if(message)
					panel.window.send_raw_message(message)
			if(delivery.current_id || delivery.personal_id)
				heard += panel

	// A listener can leave all cells in one move, or stay still while the device moves.
	audience -= heard
	for(var/datum/tgui_panel/panel as anything in audience)
		if(panel?.item_music?.current_id || panel?.item_music?.personal_id)
			panel.window.send_raw_message(panel.item_music.stop())
	audience = heard
	if(!length(sources))
		return PROCESS_KILL

/// A reserved map has known bounds. Use its grid cells without walking every turf on the map.
/datum/item_music_source/proc/listener_cells()
	if(!area_type || area_radius)
		return SSspatial_grid.get_cells_in_range(source_turf, area_radius || ITEM_MUSIC_RANGE)
	if(area_cells)
		return area_cells
	var/datum/turf_reservation/reservation = SSmapping.get_reservation_from_turf(source_turf)
	if(reservation)
		for(var/turf/corner as anything in reservation.bottom_left_turfs)
			if(corner.z == source_turf.z)
				var/half_width = round(reservation.width / 2)
				var/half_height = round(reservation.height / 2)
				var/turf/center = locate(corner.x + half_width, corner.y + half_height, corner.z)
				area_cells = SSspatial_grid.get_cells_in_bounds(center, half_width, half_height)
				return area_cells

	// Ordinary mapped areas can be disjoint. Only collect their occupied cells.
	area_cells = list()
	for(var/area/region as anything in get_areas(area_type))
		for(var/turf/tile as anything in region.get_turfs_by_zlevel(source_turf.z))
			area_cells |= SSspatial_grid.get_cell_of(tile)
	return area_cells

/// Panel delivery state for local music, independent of the admin audio player.
/datum/tgui_panel/var/datum/item_music_listener/item_music

/// Silence every current session for this player, even when two sources overlap.
/datum/tgui_panel/proc/silence_item_music()
	if(!length(GLOB.item_music_mixer.sources) && !item_music?.current_id)
		return
	if(!item_music)
		item_music = new
	item_music.suppress_through = GLOB.item_music_mixer.last_id
	if(item_music.current_id || item_music.personal_id)
		window.send_raw_message(item_music.stop())

/// Delivery state belongs to the panel. Never hold a mob or source reference.
/datum/item_music_listener
	/// Selection that wins close distance comparisons across playlist transitions.
	var/current_session = 0
	/// Track that the panel receives. Zero means silence.
	var/current_id = 0
	/// The panel keeps the playhead. Only resume a loop heard during this visit.
	var/personal_id = 0
	/// Last volume sent to the panel, in whole percent.
	var/last_volume = 0
	/// Earliest wall clock time in deciseconds for a new download.
	var/next_start = 0
	/// Ignore sessions up to this ID after a personal Stop Sounds command.
	var/suppress_through = 0
	/// Send the full track URL and offset on the next eligible start.
	var/resync = FALSE
	/// Listener position at the last distance calculation.
	var/turf/last_turf
	/// Source revision at the last calculation. Null forces a new calculation.
	var/last_revision
	/// Jukebox volume at the last calculation, in percent.
	var/last_preference

/// A reload needs the URL again. Telemetry can repeat ready on a live page.
/// Keep the ID so the next pass can still stop that page.
/datum/item_music_listener/proc/panel_ready()
	resync = TRUE
	last_revision = null

/// A forced exit can bypass the position check. Invalidate it so reentry can start at the same turf.
/datum/item_music_listener/proc/stop(suspend = FALSE)
	if(!current_id && !personal_id)
		return
	current_id = 0
	current_session = 0
	last_revision = null
	if(suspend && personal_id)
		// A rapid source change may need silence until the download throttle expires.
		var/static/pause_packet = TGUI_CREATE_MESSAGE("audio/itemMusic", list("id" = 0, "suspend" = TRUE))
		return pause_packet
	personal_id = 0
	/// All panels use the same stop packet.
	var/static/stop_packet = TGUI_CREATE_MESSAGE("audio/itemMusic", list("id" = 0))
	return stop_packet

/// Return a serialized TGUI packet only when the listener's state changes.
/datum/item_music_listener/proc/update(list/sources, turf/listener, preference, now)
	if(!current_id && !personal_id && now < next_start)
		return
	var/datum/item_music_source/ambient/background
	var/datum/item_music_source/nearest
	var/datum/item_music_source/encounter
	var/best_distance = ITEM_MUSIC_RANGE + 1
	var/datum/item_music_source/current
	var/current_distance
	if(preference && listener)
		for(var/datum/item_music_source/source as anything in sources)
			var/turf/origin = source.source_turf
			if(origin.z != listener.z || source.session_id <= suppress_through)
				continue
			if(source.area_type)
				if(source.area_radius && get_dist(listener, origin) > source.area_radius)
					continue
				if(!istype(listener.loc, source.area_type) || SSmapping.get_reservation_from_turf(listener) != SSmapping.get_reservation_from_turf(origin))
					continue
				if(istype(source, /datum/item_music_source/ambient))
					background = source
					continue
				// The encounter wins even over a radio carried by this listener.
				encounter = source
				if(!personal_id || background)
					break
				// The encounter may have started before the personal source.
				continue
			// BYOND returns -1 for two references to the same turf.
			var/distance = listener == origin ? 0 : get_dist(listener, origin)
			if(distance > ITEM_MUSIC_RANGE)
				continue
			if(distance < best_distance)
				nearest = source
				best_distance = distance
			if(source.session_id == current_session)
				current = source
				current_distance = distance

	// Keep a still-audible winner on ties or while another start is throttled.
	if(encounter)
		nearest = encounter
		best_distance = 0
	else if(current && (current_distance <= best_distance + 1 || now < next_start))
		nearest = current
		best_distance = current_distance
	if(!nearest && background)
		nearest = background
		best_distance = 0
	if(!nearest)
		return stop()
	if(personal_id && background?.playback_id != personal_id)
		personal_id = 0
	if(nearest.playback_id != current_id && now < next_start)
		if(current_id)
			return stop(suspend = TRUE)
		return

	var/volume = ceil(preference * (ITEM_MUSIC_RANGE + 1 - best_distance) / (2 * (ITEM_MUSIC_RANGE + 1)))
	if(nearest.playback_id == current_id && (!resync || now < next_start))
		if(last_volume == volume)
			return
		last_volume = volume
		// Encode each volume once per song.
		if(!nearest.gain_packets[volume])
			nearest.gain_packets[volume] = TGUI_CREATE_MESSAGE("audio/itemMusic", list("id" = current_id, "volume" = nearest.panel_volume(volume)))
		return nearest.gain_packets[volume]
	resync = FALSE
	next_start = now + 1 SECONDS
	current_session = nearest.session_id
	current_id = nearest.playback_id
	last_volume = volume
	if(nearest.personal)
		var/resume = personal_id == current_id
		personal_id = current_id
		return nearest.start_message(now, volume, resume)
	return nearest.start_message(now, volume)

#undef ITEM_MUSIC_RANGE
