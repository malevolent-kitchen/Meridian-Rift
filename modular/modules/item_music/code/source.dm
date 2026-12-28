/// One playback channel per device. The channel keeps the start limit between songs.
/datum/item_music_source
	/// The device that emits the current track. A stopped channel has no device.
	var/obj/device
	/// Stop Sounds suppresses the complete selection, including later tracks.
	var/session_id = 0
	/// Shared, read-only sequence of entries. Each device owns its position.
	var/list/playlist
	var/playlist_index = 0
	/// Each track needs a distinct panel ID, even on consecutive repeats.
	var/playback_id = 0
	/// The current entry from the server catalog.
	var/list/track
	/// A personal ambient loop runs on each panel, independent of the source clock.
	var/personal = FALSE
	/// Volume packets for this session, indexed by volume from 1 to 50.
	var/list/gain_packets
	/// Start packets for listeners at the same offset, indexed by volume.
	var/list/start_packets
	/// Encoded shared start for this instant. Only the listener gain varies.
	var/start_template
	/// Wall clock time in deciseconds for the cached start packets.
	var/start_packet_time
	/// Wall clock time in deciseconds when the track started.
	var/started_at
	/// Device position on the last mixer pass, including nested containers.
	var/turf/source_turf
	/// A mapped area and its subtypes on this level. Null keeps the usual positional sound.
	var/area_type
	/// Optional tile radius for a score covering only part of a mapped area.
	var/area_radius
	/// Cached for a fixed anchor so a moving radio never rescans a mapped area.
	var/list/area_cells
	/// The earliest game time when this device can start another track.
	COOLDOWN_DECLARE(playback_start_cooldown)

/// Scripted playback uses the same channel, limits and listener routing as a manual selection.
/datum/item_music_source/proc/start_by_id(obj/player, music_id)
	return start_track(player, item_music_by_id(music_id))

/// Start a catalog entry only if the device has a position and a channel is available.
/datum/item_music_source/proc/start_track(obj/player, list/selection)
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	if(!selection || track || !COOLDOWN_FINISHED(src, playback_start_cooldown))
		return FALSE
	// Area music leaves all four portable slots available, even during an encounter.
	if(!area_type && length(mixer.sources) >= 4)
		var/portable_count = 0
		for(var/datum/item_music_source/other as anything in mixer.sources)
			if(!other.area_type && ++portable_count >= 4)
				return FALSE
	source_turf = get_turf(player)
	if(!source_turf)
		return FALSE
	device = player
	playlist = selection["tracks"]
	playlist_index = playlist ? 1 : 0
	begin_track(playlist ? playlist[1] : selection, REALTIMEOFDAY)
	session_id = playback_id
	mixer.sources += src
	mixer.cells_dirty = TRUE
	START_PROCESSING(SSfastprocess, mixer)
	COOLDOWN_START(src, playback_start_cooldown, 10 SECONDS)
	return TRUE

/// A transition keeps the device, mixer slot, manual cooldown and personal mute.
/datum/item_music_source/proc/begin_track(list/song, start_time)
	track = song
	started_at = start_time
	gain_packets = new /list(50)
	start_packets = null
	start_template = null
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	playback_id = ++mixer.last_id
	mixer.revision++

/// Advance from the scheduled end so a late mixer tick cannot accumulate drift.
/datum/item_music_source/proc/advance_playlist(now)
	var/next_start = started_at + track["duration_ds"]
	while(playlist_index < length(playlist))
		playlist_index++
		var/list/song = playlist[playlist_index]
		if(now < next_start + song["duration_ds"])
			begin_track(song, next_start)
			return
		next_start += song["duration_ds"]
	stop_track()

/// Release all session data before the device resets its controls.
/datum/item_music_source/proc/stop_track()
	if(!track)
		return
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	mixer.sources -= src
	mixer.cells_dirty = TRUE
	mixer.revision++
	var/obj/player = device
	device = null
	track = null
	playlist = null
	playlist_index = 0
	session_id = 0
	gain_packets = null
	start_packets = null
	start_template = null
	source_turf = null
	area_cells = null
	if(!QDELING(player))
		player.on_item_music_end()

/// Reset the device after a stop, expiry or loss of position.
/obj/proc/on_item_music_end()
	update_appearance(UPDATE_ICON_STATE)

/// Scale only the value sent to the panel. Cache indices stay in whole percentages.
/datum/item_music_source/proc/panel_volume(volume)
	return volume / 100

/// Scripted sources can supply panel cues once per cached start.
/datum/item_music_source/proc/add_start_fields(list/start)
	return

/// Shared starts are valid for one instant. Personal starts and resumes stay cached until stop.
/datum/item_music_source/proc/start_message(now, volume, resume = FALSE)
	if(!start_packets || (!personal && start_packet_time != now))
		start_packet_time = now
		start_packets = new /list(personal ? 100 : 50)
		start_template = null
	var/index = volume + (resume ? 50 : 0)
	if(start_packets[index])
		return start_packets[index]

	// Encode long catalog URLs and cues once across all listener volumes.
	// Match a complete JSON string so a URL containing the same text is safe.
	var/static/gain_token = url_encode(json_encode("listener_gain"))
	if(!start_template)
		var/list/start = list(
			"id" = playback_id,
			"url" = track["url"],
			"offset" = personal ? 0 : max(0, now - started_at) / 10,
			"volume" = personal ? panel_volume(volume) : "listener_gain",
		)
		add_start_fields(start)
		if(personal)
			start["personal"] = resume ? "resume" : "start"
			start_packets[index] = TGUI_CREATE_MESSAGE("audio/itemMusic", start)
			return start_packets[index]
		start_template = TGUI_CREATE_MESSAGE("audio/itemMusic", start)
	start_packets[index] = replacetextEx(start_template, gain_token, json_encode(panel_volume(volume)))
	return start_packets[index]

/// Area ambience is the fallback beneath nearby devices and area-specific encounter music.
/datum/item_music_source/ambient
	/// Duration of one full cycle, including repeated entries.
	var/cycle_duration
	/// Default for a single track when its catalog entry has no ambient_mode.
	var/personal_by_default

/datum/item_music_source/ambient/New(target_area, personal_by_default = FALSE)
	..()
	area_type = target_area
	src.personal_by_default = personal_by_default

/datum/item_music_source/ambient/panel_volume(volume)
	return ..() * 0.6

/datum/item_music_source/ambient/start_track(obj/player, list/selection)
	if(!ispath(area_type, /area) || !..())
		return FALSE
	// Ordered playlists keep their shared transitions. The panel only needs one URL.
	var/mode = selection["ambient_mode"]
	personal = !playlist && (isnull(mode) ? personal_by_default : mode == "personal")
	cycle_duration = 0
	if(playlist)
		for(var/list/song as anything in playlist)
			cycle_duration += song["duration_ds"]
	else
		cycle_duration = track["duration_ds"]
	return TRUE

/// Skip whole cycles in constant time. A delayed tick sends only the song audible now.
/datum/item_music_source/ambient/advance_playlist(now)
	var/elapsed = (now - started_at) % cycle_duration
	var/list/song = track
	while(elapsed >= song["duration_ds"])
		elapsed -= song["duration_ds"]
		playlist_index = playlist_index % length(playlist) + 1
		song = playlist[playlist_index]
	begin_track(song, now - elapsed)
