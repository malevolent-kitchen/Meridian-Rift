/// One playback channel per device. The channel keeps the start limit between songs.
/datum/item_music_source
	/// The device that emits the current track. A stopped channel has no device.
	var/obj/item/device
	/// Unique session number, even if the device repeats the same song.
	var/playback_id = 0
	/// The current entry from the server catalog.
	var/list/track
	/// Volume packets for this session, indexed by volume from 1 to 50.
	var/list/gain_packets
	/// Start packets for listeners at the same offset, indexed by volume.
	var/list/start_packets
	/// Wall clock time in deciseconds for the cached start packets.
	var/start_packet_time
	/// Wall clock time in deciseconds when the track started.
	var/started_at
	/// Device position on the last mixer pass, including nested containers.
	var/turf/source_turf
	/// The earliest game time when this device can start another track.
	COOLDOWN_DECLARE(start_cooldown)

/// Start a catalog entry only if the device has a position and a channel is available.
/datum/item_music_source/proc/start_track(obj/item/player, list/song)
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	if(track || !COOLDOWN_FINISHED(src, start_cooldown) || length(mixer.sources) >= 4)
		return FALSE
	source_turf = get_turf(player)
	if(!source_turf)
		return FALSE
	device = player
	track = song
	gain_packets = new /list(50)
	started_at = REALTIMEOFDAY
	playback_id = ++mixer.last_id
	mixer.sources += src
	mixer.revision++
	START_PROCESSING(SSfastprocess, mixer)
	COOLDOWN_START(src, start_cooldown, 10 SECONDS)
	return TRUE

/// Release all session data before the device resets its controls.
/datum/item_music_source/proc/stop_track()
	if(!track)
		return
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	mixer.sources -= src
	mixer.revision++
	var/obj/item/player = device
	device = null
	track = null
	gain_packets = null
	start_packets = null
	source_turf = null
	if(!QDELING(player))
		player.on_item_music_end()

/// Reset the device after a stop, expiry or loss of position.
/obj/item/proc/on_item_music_end()
	update_appearance(UPDATE_ICON_STATE)

/// Listeners at the same volume can share a start only at the same offset.
/datum/item_music_source/proc/start_message(now, volume)
	if(!start_packets || start_packet_time != now)
		start_packet_time = now
		start_packets = new /list(50)
	if(!start_packets[volume])
		var/list/start = list(
			"id" = playback_id,
			"url" = track["url"],
			"offset" = max(0, now - started_at) / 10,
			"volume" = volume / 100,
		)
		start_packets[volume] = TGUI_CREATE_MESSAGE("audio/itemMusic", start)
	return start_packets[volume]
