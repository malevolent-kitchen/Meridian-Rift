/datum/unit_test/item_music_catalog/Run()
	var/digest = repeat_string(64, "a")
	var/list/track = list("title" = "Example", "sha256" = digest, "duration_ds" = 235)
	var/list/config_data = list("base_url" = "https://media.example.org/music/", "tracks" = list(track))
	var/list/songs = parse_item_music_catalog(json_encode(config_data))
	TEST_ASSERT_EQUAL(length(songs), 1, "Expected one catalog entry")
	TEST_ASSERT_EQUAL(songs["Example"]["url"], "https://media.example.org/music/[digest].ogg", "Unexpected file URL")
	TEST_ASSERT_EQUAL(songs["Example"]["duration_ds"], 235, "Expected the duration in deciseconds")

	TEST_ASSERT_EQUAL(length(parse_item_music_catalog("bad json")), 0, "Accepted broken JSON")
	config_data["tracks"] = list(track, track)
	TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data))), 0, "Accepted duplicate tracks")
	config_data["tracks"] = list(track)
	config_data["base_url"] = "http://media.example.org/"
	TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data))), 0, "Accepted an HTTP origin")
	config_data["base_url"] = "https://bad..host/"
	TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data))), 0, "Accepted an empty hostname label")
	config_data["base_url"] = "https://-/"
	TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data))), 0, "Accepted a hyphen as a hostname")
	config_data["base_url"] = "https://media.example.org/"
	track["title"] = ascii2text(127925)
	TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data))), 0, "TGUI removes the entire title")
	track["title"] = "   "
	TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data))), 0, "Accepted a blank title")
	track["title"] = "Example"
	track["duration_ds"] = 0
	TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data))), 0, "Accepted a zero duration")
	track["duration_ds"] = 4 HOURS
	TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data))), 1, "Rejected a four-hour track")
	track["duration_ds"]++
	TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data))), 0, "Accepted a track over four hours")
	track["duration_ds"] = 10
	var/list/extra = list("title" = "Extended", "id" = "extended", "sha256" = repeat_string(64, "b"), "duration_ds" = 2 HOURS)
	config_data["long_tracks"] = list(extra)
	var/list/ids = list()
	songs = parse_item_music_catalog(json_encode(config_data), ids)
	TEST_ASSERT(length(songs) == 2 && ids["extended"] == songs["Extended"], "The extended catalog lost a song")
	for(var/mode in list("personal", "shared"))
		extra["ambient_mode"] = mode
		parse_item_music_catalog(json_encode(config_data), ids)
		TEST_ASSERT_EQUAL(ids["extended"]["ambient_mode"], mode, "Lost the ambient mode")
	extra["ambient_mode"] = "typo"
	TEST_ASSERT(!length(parse_item_music_catalog(json_encode(config_data), ids)) && !length(ids), "Accepted an invalid ambient mode")
	extra -= "ambient_mode"
	extra["duration_ds"] = 4 HOURS + 1
	TEST_ASSERT(!length(parse_item_music_catalog(json_encode(config_data), ids)) && !length(ids), "An invalid long track left a partial catalog")
	config_data -= "long_tracks"
	track["sha256"] = "../[digest]"
	TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data))), 0, "Accepted a path instead of a digest")

/// Display titles and scripted IDs are separate namespaces. Both refer to the same song.
/datum/unit_test/item_music_track_ids/Run()
	var/list/first = list("title" = "Opening", "id" = "scene_1", "sha256" = repeat_string(64, "a"), "duration_ds" = 235)
	var/list/second = list("title" = "scene_1", "sha256" = repeat_string(64, "b"), "duration_ds" = 600)
	var/list/config_data = list("base_url" = "https://media.example.org/music/", "tracks" = list(first, second))
	var/list/ids = list()
	var/list/songs = parse_item_music_catalog(json_encode(config_data), ids)
	TEST_ASSERT_EQUAL(length(songs), 2, "A track without an ID disappeared from the menu")
	TEST_ASSERT_EQUAL(length(ids), 1, "The ID index must contain only mapped tracks")
	TEST_ASSERT(ids["scene_1"] == songs["Opening"], "A matching display title overrode the ID")
	TEST_ASSERT_NULL(ids["Opening"], "A display title became a scripted ID")
	TEST_ASSERT_NULL(songs["Opening"]["id"], "The private ID leaked into the menu entry")

	first["title"] = "Replacement"
	first["sha256"] = repeat_string(64, "c")
	config_data["tracks"] = list(second, first)
	var/list/replacement_ids = list()
	var/list/replacements = parse_item_music_catalog(json_encode(config_data), replacement_ids)
	TEST_ASSERT(replacement_ids["scene_1"] == replacements["Replacement"], "A rename or reorder changed the ID")
	TEST_ASSERT(replacement_ids["scene_1"]["url"] != ids["scene_1"]["url"], "The replacement kept the old URL")

	config_data["tracks"] = list(first, second)
	for(var/invalid in list("scene_1", "", "Upper", "9track", "two words", "a/b", "end\n", repeat_string(65, "a"), 1, null))
		second["id"] = invalid
		var/list/rejected_ids = list()
		TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data), rejected_ids)), 0, "Accepted an invalid or duplicate ID")
		TEST_ASSERT_EQUAL(length(rejected_ids), 0, "A rejected catalog left a playable ID")
	second["id"] = repeat_string(64, "b")
	var/list/boundary_ids = list()
	TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data), boundary_ids)), 2, "Rejected a 64-character ID")
	TEST_ASSERT_EQUAL(length(boundary_ids), 2, "The valid ID index is incomplete")

/// A playlist shares validated tracks. Playback state belongs to each device.
/datum/unit_test/item_music_playlist/Run()
	var/list/first = list("title" = "One", "id" = "one", "sha256" = repeat_string(64, "a"), "duration_ds" = 30)
	var/list/second = list("title" = "Two", "id" = "two", "sha256" = repeat_string(64, "b"), "duration_ds" = 50)
	var/list/sequence = list("id" = "set_1", "title" = "Small set", "tracks" = list("one", "two", "two"))
	var/list/config_data = list("base_url" = "https://media.example.org/music/", "tracks" = list(first, second), "playlists" = list(sequence))
	var/list/ids = list()
	var/list/menu = parse_item_music_catalog(json_encode(config_data), ids)
	TEST_ASSERT_EQUAL(length(menu), 3, "The playlist was missing from the menu")
	TEST_ASSERT(ids["set_1"] == menu["Small set"], "The scripted playlist differs from the menu selection")
	var/list/order = ids["set_1"]["tracks"]
	TEST_ASSERT(order[1] == ids["one"] && order[2] == ids["two"] && order[3] == ids["two"], "Wrong track order or repeats")

	var/obj/item/streaming_radio/radio = allocate(/obj/item/streaming_radio, run_loc_floor_bottom_left)
	var/obj/item/streaming_radio/other = allocate(/obj/item/streaming_radio, run_loc_floor_bottom_left)
	var/datum/item_music_source/channel = radio.stream
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	TEST_ASSERT(channel.start_track(radio, ids["set_1"]), "Playlist failed to start")
	TEST_ASSERT(other.stream.start_track(other, ids["set_1"]), "A second device could not start the same playlist")
	var/original_id = channel.playback_id
	var/list/sources = list(channel)
	var/datum/item_music_listener/listener = new
	var/datum/item_music_listener/muted = new
	muted.suppress_through = mixer.last_id
	var/turf/origin = get_turf(radio)
	var/now = REALTIMEOFDAY
	TEST_ASSERT(listener.update(sources, origin, 100, now), "First track was silent")
	listener.update(sources, origin, 50, now + 1)
	var/datum/item_music_listener/throttled = new
	throttled.update(sources, origin, 100, now)
	channel.started_at = now - 35
	mixer.process()
	TEST_ASSERT(channel.track == ids["two"] && other.stream.track == ids["one"], "One player's progress affected the other")
	TEST_ASSERT_EQUAL(channel.started_at, now - 5, "A late tick moved the scheduled start")
	TEST_ASSERT_EQUAL(length(mixer.sources), 2, "Transition changed the number of sources")
	TEST_ASSERT(channel.playback_id != original_id, "The new track reused a panel ID")
	TEST_ASSERT_NULL(muted.update(sources, origin, 100, now + 12), "Stop Sounds did not cover the playlist")
	// An equally close competitor comes first in the cell on this pass.
	var/list/overlap = list(other.stream, channel)
	var/list/start = json_decode(url_decode(listener.update(overlap, origin, 100, now + 12)))
	TEST_ASSERT_EQUAL(start["payload"]["id"], channel.playback_id, "A tie switched devices between tracks")
	var/list/quiet = json_decode(url_decode(channel.start_message(now + 12, 1)))
	TEST_ASSERT_EQUAL(quiet["payload"]["volume"], 0.01, "Another listener inherited the first gain")
	TEST_ASSERT_EQUAL(quiet["payload"]["url"], start["payload"]["url"], "The cached recording changed with volume")
	TEST_ASSERT_EQUAL(quiet["payload"]["offset"], start["payload"]["offset"], "The cached offset changed with volume")
	TEST_ASSERT_EQUAL(length(start["payload"]), 4, "A radio sent encounter fields")
	var/list/stop = json_decode(url_decode(throttled.update(sources, origin, 100, now + 1)))
	TEST_ASSERT_EQUAL(stop["payload"]["id"], 0, "A transition bypassed the listener download limit")
	TEST_ASSERT(throttled.update(sources, origin, 100, now + 10), "The listener could not rejoin after the throttle")
	TEST_ASSERT_EQUAL(start["payload"]["url"], ids["two"]["url"], "Sent a stale start packet")
	TEST_ASSERT_EQUAL(start["payload"]["offset"], 1.7, "Wrong late join offset")
	var/list/gain = json_decode(url_decode(listener.update(sources, origin, 50, now + 13)))
	TEST_ASSERT_EQUAL(gain["payload"]["id"], channel.playback_id, "Sent the previous track's volume packet")
	TEST_ASSERT_EQUAL(length(gain["payload"]), 2, "A gain update sent start fields")
	var/second_id = channel.playback_id
	channel.started_at = now - 51
	mixer.process()
	TEST_ASSERT(channel.track == ids["two"] && channel.playback_id != second_id, "A repeated track did not restart")
	TEST_ASSERT_NULL(muted.update(sources, origin, 100, now + 24), "A repeat bypassed mute")
	other.stream.started_at = now - 82
	mixer.process()
	TEST_ASSERT_EQUAL(other.stream.playlist_index, 3, "A delayed tick failed to skip an expired song")
	other.stream.stop_track()
	TEST_ASSERT(!other.stream.playlist && !other.stream.start_track(other, ids["one"]), "Stop kept the queue or bypassed cooldown")
	channel.started_at = now - 50
	mixer.process()
	TEST_ASSERT(!channel.track && !channel.playlist && !length(mixer.sources), "The playlist did not finish cleanly")

	for(var/list/bad_order as anything in list(list(), list("missing"), list("set_1"), list(1), new /list(257)))
		sequence["tracks"] = bad_order
		var/list/rejected_ids = list()
		TEST_ASSERT(!length(parse_item_music_catalog(json_encode(config_data), rejected_ids)) && !length(rejected_ids), "Accepted an invalid playlist")
	sequence["tracks"] = list("one")
	sequence["id"] = "two"
	TEST_ASSERT(!length(parse_item_music_catalog(json_encode(config_data))), "Playlist shadowed a track ID")
	sequence["id"] = "set_1"
	sequence["title"] = "One"
	TEST_ASSERT(!length(parse_item_music_catalog(json_encode(config_data))), "Playlist shadowed a menu title")
	sequence["title"] = "Small set"
	config_data["playlists"] = list(sequence, list("id" = "nested", "title" = "Nested", "tracks" = list("set_1")))
	TEST_ASSERT(!length(parse_item_music_catalog(json_encode(config_data))), "Accepted a nested playlist")

/datum/client_interface/item_music
	/// TGUI stores the test panel window here until the test releases it.
	var/list/tgui_windows = list()

/// Decode the same URL-encoded packet that the panel receives.
/datum/unit_test/item_music_routing/proc/decode_message(packet)
	if(!istext(packet))
		TEST_FAIL("Expected an encoded item music packet")
		return list()
	var/list/message = json_decode(url_decode(packet))
	TEST_ASSERT_EQUAL(message["type"], "audio/itemMusic", "Wrong TGUI event")
	return message["payload"]

/datum/unit_test/item_music_routing/Run()
	var/obj/item/streaming_radio/first = allocate(/obj/item/streaming_radio, run_loc_floor_bottom_left)
	var/obj/item/streaming_radio/second = allocate(/obj/item/streaming_radio, get_step(run_loc_floor_bottom_left, EAST))
	var/list/song = list("url" = "https://media.example.org/test.ogg", "duration_ds" = 600)
	TEST_ASSERT(first.stream.start_track(first, song), "Failed to start the first radio")
	TEST_ASSERT(second.stream.start_track(second, song), "Failed to start the second radio")
	var/turf/origin = get_turf(first)
	var/turf/edge = locate(origin.x + 12, origin.y, origin.z)
	var/turf/outside = locate(origin.x + 13, origin.y, origin.z)
	TEST_ASSERT(outside, "The test requires 13 tiles to the east")
	var/list/sources = list(first.stream)
	var/datum/item_music_listener/listener = new
	var/now = first.stream.started_at + 50
	TEST_ASSERT_NULL(listener.update(sources, outside, 100, now), "Started outside range")
	var/list/message = decode_message(listener.update(sources, edge, 100, now))
	TEST_ASSERT_EQUAL(message["offset"], 5, "Late entry started at the wrong time")
	TEST_ASSERT_NULL(listener.update(sources, edge, 100, now), "Stationary update sent data")
	message = decode_message(listener.update(sources, outside, 100, now + 2))
	TEST_ASSERT_EQUAL(message["id"], 0, "Range exit did not stop immediately")
	for(var/step_time in 3 to 9)
		TEST_ASSERT_NULL(listener.update(sources, step_time % 2 ? edge : outside, 100, now + step_time), "Range oscillation restarted too soon")
	message = decode_message(listener.update(sources, origin, 100, now + 10))
	TEST_ASSERT_EQUAL(message["offset"], 6, "Reentry did not use the latest time")
	TEST_ASSERT_EQUAL(message["volume"], 0.5, "Incorrect maximum volume")
	message = decode_message(listener.update(sources, origin, 50, now + 12))
	TEST_ASSERT_EQUAL(message["volume"], 0.25, "Ignored jukebox volume")
	TEST_ASSERT_NULL(message["url"], "Gain change restarted the track")
	var/datum/item_music_listener/other = new
	var/list/late = decode_message(other.update(sources, origin, 100, now + 10))
	TEST_ASSERT_EQUAL(late["offset"], 6, "Shared start has the wrong offset")
	late = decode_message(other.update(sources, origin, 50, now + 12))
	TEST_ASSERT_EQUAL(late["volume"], message["volume"], "Cached volume differs between players")
	var/datum/item_music_listener/latest = new
	late = decode_message(latest.update(sources, origin, 100, now + 20))
	TEST_ASSERT_EQUAL(late["offset"], 7, "A later player received an old start")
	sources += second.stream
	message = decode_message(listener.update(sources, get_turf(second), 100, now + 20))
	TEST_ASSERT_EQUAL(message["id"], first.stream.playback_id, "A one-tile advantage restarted the music")
	first.stream.stop_track()
	sources -= first.stream
	message = decode_message(listener.update(sources, origin, 100, now + 22))
	TEST_ASSERT_EQUAL(message["id"], second.stream.playback_id, "Did not switch to the other source")
	TEST_ASSERT_EQUAL(message["url"], song["url"], "A new start of the same URL must replace playback")
	message = decode_message(listener.update(sources, origin, 0, now + 23))
	TEST_ASSERT_EQUAL(message["id"], 0, "Mute did not stop immediately")
	TEST_ASSERT_NULL(listener.update(sources, origin, 0, now + 34), "Sent a redundant stop")
	listener.suppress_through = second.stream.playback_id
	TEST_ASSERT_NULL(listener.update(sources, origin, 100, now + 36), "Stop Sounds was undone")
	second.stream.stop_track()
	TEST_ASSERT(!second.stream.start_track(second, song), "Stop bypassed the restart cooldown")
	var/obj/item/streaming_radio/third = allocate(/obj/item/streaming_radio, origin)
	TEST_ASSERT(third.stream.start_track(third, song), "Could not start a later session")
	sources = list(third.stream)
	message = decode_message(listener.update(sources, origin, 100, now + 40))
	TEST_ASSERT_EQUAL(message["id"], third.stream.playback_id, "Suppression leaked to a new session")
	listener.panel_ready()
	message = decode_message(listener.update(sources, origin, 100, now + 54))
	TEST_ASSERT_EQUAL(message["url"], song["url"], "Panel reload lost the active track")
	listener.panel_ready() // Telemetry can repeat ready on a page that is already playing.
	TEST_ASSERT_NULL(listener.update(sources, origin, 100, now + 55), "Duplicate ready bypassed throttling")
	var/turf/other_level = locate(origin.x, origin.y, origin.z == 1 ? 2 : 1)
	TEST_ASSERT_NOTNULL(other_level, "A different Z is required")
	message = decode_message(listener.update(sources, other_level, 100, now + 56))
	TEST_ASSERT_EQUAL(message["id"], 0, "Duplicate ready lost the stop on Z change")
	third.stream.stop_track()
	COOLDOWN_RESET(first.stream, playback_start_cooldown)
	TEST_ASSERT(first.stream.start_track(first, song), "Radio did not restart after cooldown")
	sources = list(first.stream)
	TEST_ASSERT_NULL(listener.update(sources, origin, 100, now + 63), "Radio restart bypassed the listener limit")
	message = decode_message(listener.update(sources, origin, 100, now + 64))
	TEST_ASSERT_EQUAL(message["id"], first.stream.playback_id, "The restart reused an old session")
	message = decode_message(listener.update(sources, origin, 50, now + 66))
	TEST_ASSERT_EQUAL(message["id"], first.stream.playback_id, "The gain packet belongs to the previous session")

	// A player can leave all cells while TGUI loads. Use the real window queue for the final stop.
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	var/datum/client_interface/item_music/account = allocate(/datum/client_interface/item_music)
	var/datum/tgui_panel/panel = new(account, "item_music")
	panel.item_music = listener
	listener.last_revision = mixer.revision
	listener.last_turf = origin
	mixer.audience += panel
	mixer.process()
	mixer.process()
	var/list/queue = panel.window.message_queue
	panel.window.unsubscribe(panel)
	panel.window.client = null
	account.tgui_windows.Cut()
	TEST_ASSERT_EQUAL(length(queue), 1, "A listener who left all cells needs a single stop")
	message = decode_message(queue[1])
	TEST_ASSERT_EQUAL(message["id"], 0, "The last packet did not stop playback")
	TEST_ASSERT_NULL(listener.last_revision, "The same turf is still cached after a forced stop")
	message = decode_message(listener.update(sources, origin, 50, now + 80))
	TEST_ASSERT_EQUAL(message["url"], song["url"], "A return to the same turf did not restart playback")
	first.stream.stop_track()

/datum/unit_test/item_music_lifetime/Run()
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	var/list/song = list("url" = "https://media.example.org/test.ogg", "duration_ds" = 600)
	var/list/radios = list()
	for(var/i in 1 to 5)
		var/obj/item/streaming_radio/radio = allocate(/obj/item/streaming_radio, run_loc_floor_bottom_left)
		radios += radio
		TEST_ASSERT_EQUAL(radio.stream.start_track(radio, song), i <= 4, "Wrong source cap at radio [i]")
	var/obj/item/streaming_radio/expired = radios[1]
	expired.stream.started_at -= 600
	var/obj/item/streaming_radio/removed = radios[2]
	qdel(removed)
	var/obj/item/streaming_radio/nowhere = radios[3]
	nowhere.moveToNullspace()
	var/obj/item/streaming_radio/carried = radios[4]
	var/obj/item/storage/backpack/bag = allocate(/obj/item/storage/backpack, run_loc_floor_bottom_left)
	carried.forceMove(bag)
	bag.forceMove(get_step(run_loc_floor_bottom_left, NORTH))
	mixer.process()
	TEST_ASSERT_EQUAL(carried.stream.source_turf, get_turf(bag), "Music did not follow its container")
	TEST_ASSERT_EQUAL(length(mixer.sources), 1, "Expired, deleted or nullspace radio remained")
	TEST_ASSERT(SSspatial_grid.get_cell_of(bag) in mixer.cells, "The carrier is outside the search cells")
	var/datum/spatial_grid_cell/old_cell = SSspatial_grid.get_cell_of(bag)
	var/turf/distant = locate(bag.x + 35, bag.y, bag.z)
	TEST_ASSERT_NOTNULL(distant, "The test requires 35 tiles to the east")
	bag.forceMove(distant)
	mixer.process()
	TEST_ASSERT(!(old_cell in mixer.cells), "A distant move retained the old search cell")
	TEST_ASSERT(SSspatial_grid.get_cell_of(bag) in mixer.cells, "A distant move lost the new search cell")
	mixer.stop_all()
	TEST_ASSERT_EQUAL(mixer.process(), PROCESS_KILL, "The mixer did not stop after the last radio")
	TEST_ASSERT(!length(mixer.cells) && !length(mixer.audience), "An idle mixer kept cells or panels")

/// Exercise both playback paths with the same controls and a real tape transfer.
/datum/unit_test/item_music_tape/Run()
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	var/obj/item/boombox/box = allocate(/obj/item/boombox, run_loc_floor_bottom_left)
	var/obj/item/music_tape/server/tape = allocate(/obj/item/music_tape/server, run_loc_floor_bottom_left)
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	TEST_ASSERT_NULL(tape.song_inside, "A server tape created a native sound")
	TEST_ASSERT(user.put_in_hands(tape), "The user could not hold the tape")
	ADD_TRAIT(tape, TRAIT_NODROP, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT_EQUAL(box.item_interaction(user, tape), ITEM_INTERACT_BLOCKING, "The box accepted a stuck tape")
	TEST_ASSERT(!box.tapedeck && user.is_holding(tape), "Failed insertion changed the tape location")
	REMOVE_TRAIT(tape, TRAIT_NODROP, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT_EQUAL(box.item_interaction(user, tape), ITEM_INTERACT_SUCCESS, "Could not insert the tape")
	TEST_ASSERT(!box.play_tape(user), "A blank tape started playback")
	TEST_ASSERT_NULL(box.music_particles, "A blank tape created particles")
	tape.recording = list("title" = "Test", "url" = "https://media.example.org/test.ogg", "duration_ds" = 600)
	TEST_ASSERT(box.play_tape(user), "The selected track did not start")
	TEST_ASSERT(!box.play_tape(user), "A stale menu started another session")
	TEST_ASSERT_EQUAL(length(mixer.sources), 1, "Expected one source")
	TEST_ASSERT_EQUAL(box.stream.device, box, "The boombox must emit the music")
	TEST_ASSERT(box.active && box.music_particles && !box.boombox_audio, "Incorrect server playback state")
	box.stop_music(user)
	TEST_ASSERT(!box.active && !box.music_particles && !length(mixer.sources), "Stop left a stream or particles")
	TEST_ASSERT(!box.play_tape(user), "The boombox ignored the restart limit")
	COOLDOWN_RESET(box.stream, playback_start_cooldown)
	TEST_ASSERT(box.play_tape(user), "The tape could not play again")
	box.stream.started_at -= 600
	mixer.process()
	TEST_ASSERT(!box.active && !box.music_particles && box.tapedeck == tape, "Expiry did not reset the controls")
	COOLDOWN_RESET(box.stream, playback_start_cooldown)
	TEST_ASSERT(box.play_tape(user), "The tape could not play after expiry")
	tape.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT(!box.active && !box.tapedeck && !length(mixer.sources), "The music continued after tape removal")
	var/obj/item/music_tape/ordinary = allocate(/obj/item/music_tape, run_loc_floor_bottom_left)
	TEST_ASSERT(user.put_in_hands(ordinary), "The user could not hold the ordinary tape")
	TEST_ASSERT_EQUAL(box.item_interaction(user, ordinary), ITEM_INTERACT_SUCCESS, "Could not insert the ordinary tape")
	TEST_ASSERT(box.play_tape(user), "The ordinary tape did not play")
	TEST_ASSERT_EQUAL(box.boombox_audio, ordinary.song_inside, "The ordinary tape lost its sound")
	TEST_ASSERT_EQUAL(length(mixer.sources), 0, "The ordinary tape used a stream")
	box.stop_music(user)
	TEST_ASSERT(!box.active && !box.boombox_audio && !box.music_particles, "The ordinary tape did not stop")
	ordinary.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT(user.put_in_hands(tape), "The user could not hold the tape again")
	TEST_ASSERT_EQUAL(box.item_interaction(user, tape), ITEM_INTERACT_SUCCESS, "Could not reinsert the tape")
	COOLDOWN_RESET(box.stream, playback_start_cooldown)
	TEST_ASSERT(box.play_tape(user), "The reinserted tape did not play")
	var/list/recording = tape.recording
	qdel(tape)
	TEST_ASSERT(!box.active && !box.tapedeck && !box.music_particles && !length(mixer.sources), "Deleted tape left playback active")
	var/obj/item/music_tape/server/replacement = allocate(/obj/item/music_tape/server, run_loc_floor_bottom_left)
	replacement.recording = recording
	TEST_ASSERT(user.put_in_hands(replacement), "The user could not hold the replacement")
	TEST_ASSERT_EQUAL(box.item_interaction(user, replacement), ITEM_INTERACT_SUCCESS, "Could not insert the replacement")
	COOLDOWN_RESET(box.stream, playback_start_cooldown)
	TEST_ASSERT(box.play_tape(user), "The replacement did not play")
	qdel(box)
	TEST_ASSERT_EQUAL(length(mixer.sources), 0, "Destroyed boombox left playback active")

/// Repeats keep a single session. A listener joins the current song, even after a delayed tick.
/datum/unit_test/item_music_ambient/Run()
	var/turf/center = run_loc_floor_bottom_left
	var/area/region = center.loc
	var/obj/item/streaming_radio/anchor = allocate(/obj/item/streaming_radio, center)
	var/datum/item_music_source/ambient/background = new(region.type)
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	var/list/first = list("url" = "https://media.example.org/first.ogg", "duration_ds" = 30)
	var/list/second = list("url" = "https://media.example.org/second.ogg", "duration_ds" = 50)
	TEST_ASSERT(!background.start_track(anchor, null), "A missing entry started a loop")
	TEST_ASSERT(background.start_track(anchor, first), "Single track failed to start")
	mixer.process()
	TEST_ASSERT(SSspatial_grid.get_cell_of(center) in mixer.cells, "Missing the anchor's mapped area")
	var/list/original_cells = background.area_cells
	var/session = background.session_id
	var/now = background.started_at
	background.advance_playlist(now + 95)
	TEST_ASSERT(background.track == first && background.started_at == now + 90, "A single song failed to wrap")
	TEST_ASSERT(background.session_id == session && background.playback_id != session, "Replay lost the session or reused a packet ID")
	TEST_ASSERT_EQUAL(background.listener_cells(), original_cells, "A repeat rebuilt the map search")
	background.stop_track()
	TEST_ASSERT_NULL(background.area_cells, "The stopped loop kept its grid cells")
	COOLDOWN_RESET(background, playback_start_cooldown)
	TEST_ASSERT(background.start_track(anchor, list("tracks" = list(first, second, first))), "Playlist failed to start")
	session = background.session_id
	now = background.started_at
	background.advance_playlist(now + 30)
	TEST_ASSERT(background.track == second && background.started_at == now + 30, "The second song missed its boundary")
	background.advance_playlist(now + 110 * 9 + 12)
	TEST_ASSERT(background.playlist_index == 1 && background.started_at == now + 110 * 9, "Skipping cycles shifted the playlist")
	var/datum/item_music_listener/listener = new
	var/list/start = json_decode(url_decode(listener.update(mixer.sources, center, 100, now + 110 * 9 + 12)))
	TEST_ASSERT_EQUAL(start["payload"]["offset"], 1.2, "Late arrival restarted the loop")
	TEST_ASSERT_EQUAL(start["payload"]["volume"], 0.3, "Ambient playback should use 60% of the usual volume")
	var/list/gain = json_decode(url_decode(listener.update(mixer.sources, center, 50, now + 110 * 9 + 13)))
	TEST_ASSERT_EQUAL(gain["payload"]["volume"], 0.15, "A volume change lost the ambient reduction")
	TEST_ASSERT_NULL(gain["payload"]["url"], "Changing ambient volume restarted the song")
	gain = json_decode(url_decode(listener.update(mixer.sources, center, 1, now + 110 * 9 + 14)))
	TEST_ASSERT_EQUAL(gain["payload"]["volume"], 0.006, "Quiet ambience rounded to a whole percent")
	var/datum/item_music_listener/muted = new
	muted.suppress_through = mixer.last_id
	background.advance_playlist(now + 110 * 10)
	TEST_ASSERT_EQUAL(background.session_id, session, "Looping opened a new session")
	start = json_decode(url_decode(listener.update(mixer.sources, center, 50, now + 110 * 10)))
	TEST_ASSERT_EQUAL(start["payload"]["volume"], 0.15, "The loop restarted at the wrong volume")
	TEST_ASSERT_NULL(muted.update(mixer.sources, center, 100, now + 110 * 10), "Looping undid Stop Sounds")
	background.stop_track()

/// The client owns a personal playhead. Only the current visit can resume it.
/datum/unit_test/item_music_personal/Run()
	var/turf/center = run_loc_floor_bottom_left
	var/area/region = center.loc
	var/obj/item/streaming_radio/anchor = allocate(/obj/item/streaming_radio, center)
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	var/datum/item_music_source/ambient/background = new(region.type)
	var/list/song = list("url" = "https://media.example.org/loop.ogg", "duration_ds" = 300, "ambient_mode" = "personal")
	TEST_ASSERT(background.start_track(anchor, song) && background.personal, "Catalog did not opt in to personal timing")
	var/session = background.session_id
	var/revision = mixer.revision
	background.started_at -= 93 SECONDS
	mixer.process()
	TEST_ASSERT(background.playback_id == session && mixer.revision == revision, "The server restarted a client loop")
	var/now = REALTIMEOFDAY
	var/datum/item_music_listener/early = new
	var/datum/item_music_listener/late = new
	var/first = early.update(mixer.sources, center, 100, now)
	var/list/start = json_decode(url_decode(first))
	TEST_ASSERT_EQUAL(start["payload"]["personal"], "start", "New listener resumed another visit")
	TEST_ASSERT_EQUAL(length(start["payload"]), 5, "An ordinary ambient loop sent encounter fields")
	TEST_ASSERT_EQUAL(start["payload"]["offset"], 0, "A new listener skipped the intro")
	TEST_ASSERT_EQUAL(late.update(mixer.sources, center, 100, now + 17 SECONDS), first, "A late listener joined the server clock")
	TEST_ASSERT_NULL(early.update(mixer.sources, center, 100, now + 2), "Moving within the area restarted playback")
	TEST_ASSERT(anchor.stream.start_track(anchor, song) && !anchor.stream.personal, "A catalog option changed a portable device")
	var/list/pause = json_decode(url_decode(early.update(mixer.sources, center, 100, now + 3)))
	TEST_ASSERT(pause["payload"]["suspend"] && !early.current_id, "A throttled switch lost the playhead")
	var/list/radio = json_decode(url_decode(early.update(mixer.sources, center, 100, now + 10)))
	TEST_ASSERT_NULL(radio["payload"]["personal"], "A portable source started a local loop")
	anchor.stream.stop_track()
	var/list/resume = json_decode(url_decode(early.update(mixer.sources, center, 100, now + 20)))
	TEST_ASSERT_EQUAL(resume["payload"]["personal"], "resume", "The radio reset the listener")
	TEST_ASSERT_EQUAL(resume["payload"]["id"], session, "Interruption changed the loop ID")
	early.stop()
	TEST_ASSERT_EQUAL(early.update(mixer.sources, center, 100, now + 30), first, "A new visit reused a resume packet")
	background.stop_track()
	var/datum/item_music_source/ambient/opt_in = new(region.type, personal_by_default = TRUE)
	song["ambient_mode"] = "shared"
	TEST_ASSERT(opt_in.start_track(anchor, song) && !opt_in.personal, "A shared override did not take priority")
	opt_in.stop_track()
	COOLDOWN_RESET(opt_in, playback_start_cooldown)
	TEST_ASSERT(opt_in.start_track(anchor, list("tracks" = list(song, song))) && !opt_in.personal, "An ordered playlist stopped advancing")
	opt_in.stop_track()

/// An area score takes precedence over portable players, which themselves replace ambience.
/datum/unit_test/item_music_priority/Run()
	var/turf/center = run_loc_floor_bottom_left
	var/area/region = center.loc
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	var/obj/item/streaming_radio/anchor = allocate(/obj/item/streaming_radio, center)
	var/list/song = list("url" = "https://media.example.org/music.ogg", "duration_ds" = 600)
	var/datum/item_music_source/ambient/background = new(region.type)
	TEST_ASSERT(background.start_track(anchor, song), "No background")
	var/datum/item_music_listener/listener = new
	var/now = background.started_at
	TEST_ASSERT(listener.update(mixer.sources, center, 100, now), "Area was silent")
	var/obj/item/streaming_radio/first
	for(var/index in 1 to 5)
		var/obj/item/streaming_radio/radio = allocate(/obj/item/streaming_radio, center)
		if(index == 1)
			first = radio
		TEST_ASSERT_EQUAL(radio.stream.start_track(radio, song), index <= 4, "Area music changed the portable limit")
	listener.update(mixer.sources, center, 100, now + 10)
	TEST_ASSERT_EQUAL(listener.current_id, first.stream.playback_id, "A nearby device did not replace ambience")
	var/datum/item_music_source/score = new
	score.area_type = region.type
	TEST_ASSERT(score.start_track(anchor, song), "Portable players blocked the area score")
	listener.update(mixer.sources, center, 100, now + 11)
	TEST_ASSERT(!listener.current_id, "The previous selection continued under a pending score")
	listener.update(mixer.sources, center, 100, now + 20)
	TEST_ASSERT_EQUAL(listener.current_id, score.playback_id, "A carried device drowned out the area score")
	score.stop_track()
	listener.update(mixer.sources, center, 100, now + 30)
	TEST_ASSERT_EQUAL(listener.current_id, first.stream.playback_id, "The area score did not release its listener")
	mixer.stop_all()
	TEST_ASSERT(!length(mixer.sources) && !background.track, "An admin stop left a loop behind")
	TEST_ASSERT_EQUAL(mixer.process(), PROCESS_KILL, "The mixer did not go idle")
