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
	track["duration_ds"] = 10
	track["sha256"] = "../[digest]"
	TEST_ASSERT_EQUAL(length(parse_item_music_catalog(json_encode(config_data))), 0, "Accepted a path instead of a digest")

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
	COOLDOWN_RESET(first.stream, start_cooldown)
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
	COOLDOWN_RESET(box.stream, start_cooldown)
	TEST_ASSERT(box.play_tape(user), "The tape could not play again")
	box.stream.started_at -= 600
	mixer.process()
	TEST_ASSERT(!box.active && !box.music_particles && box.tapedeck == tape, "Expiry did not reset the controls")
	COOLDOWN_RESET(box.stream, start_cooldown)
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
	COOLDOWN_RESET(box.stream, start_cooldown)
	TEST_ASSERT(box.play_tape(user), "The reinserted tape did not play")
	var/list/recording = tape.recording
	qdel(tape)
	TEST_ASSERT(!box.active && !box.tapedeck && !box.music_particles && !length(mixer.sources), "Deleted tape left playback active")
	var/obj/item/music_tape/server/replacement = allocate(/obj/item/music_tape/server, run_loc_floor_bottom_left)
	replacement.recording = recording
	TEST_ASSERT(user.put_in_hands(replacement), "The user could not hold the replacement")
	TEST_ASSERT_EQUAL(box.item_interaction(user, replacement), ITEM_INTERACT_SUCCESS, "Could not insert the replacement")
	COOLDOWN_RESET(box.stream, start_cooldown)
	TEST_ASSERT(box.play_tape(user), "The replacement did not play")
	qdel(box)
	TEST_ASSERT_EQUAL(length(mixer.sources), 0, "Destroyed boombox left playback active")
