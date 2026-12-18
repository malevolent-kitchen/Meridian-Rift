/// The boss owns the transitions. A playlist must not outrun a missed final volley.
/datum/unit_test/peppermint_music/Run()
	var/turf/center = run_loc_floor_bottom_left
	var/obj/effect/abstract/wind_breeze/hollow/weather = allocate(/obj/effect/abstract/wind_breeze/hollow, center)
	var/obj/structure/hollow_squall/giant = allocate(/obj/structure/hollow_squall, center, weather)
	var/datum/item_music_source/peppermint/stream = giant.stream
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	var/list/first = list("url" = "https://media.example.org/one.ogg", "duration_ds" = 1266)
	var/list/second = list("url" = "https://media.example.org/two.ogg", "duration_ds" = 1822)
	var/list/ids = list("boss_phase_1" = first, "boss_phase_2" = second)
	TEST_ASSERT(!stream.start_score(giant, ids), "Individual recordings played without a playlist.")
	ids["boss_battle"] = list("tracks" = list(second, first))
	TEST_ASSERT(!stream.start_score(giant, ids), "A reversed playlist played against the cue sheet.")
	ids["boss_battle"] = list("tracks" = list(first, second))
	TEST_ASSERT(stream.start_score(giant, ids), "The boss playlist did not start.")
	TEST_ASSERT(stream.track == first && stream.device == giant, "The opening recording or emitter was wrong.")
	var/session = stream.session_id
	var/datum/item_music_listener/muted = new
	muted.suppress_through = mixer.last_id

	// The 19x19 clearing includes the diagonal corners. Only the last three tiles fade.
	var/datum/item_music_listener/rider = new
	var/now = stream.started_at
	var/turf/corner = locate(center.x + 9, center.y + 9, center.z)
	TEST_ASSERT(rider.update(mixer.sources, center, 80, now), "The center was silent.")
	TEST_ASSERT_NULL(rider.update(mixer.sources, corner, 80, now), "The score changed at the corner of the clearing.")
	for(var/distance in 10 to 12)
		var/turf/beyond = locate(center.x + distance, center.y, center.z)
		var/list/gain = json_decode(url_decode(rider.update(mixer.sources, beyond, 80, now)))
		TEST_ASSERT_EQUAL(gain["payload"]["volume"], (13 - distance) / 10, "Unexpected fade at [distance] tiles.")
		TEST_ASSERT_NULL(gain["payload"]["url"], "Moving outside the clearing restarted playback.")

	// Let the mixer see the file end before the fight processes its last recovery tick.
	giant.phase = 1
	giant.snow = 1
	giant.abandoned = world.time + 20 SECONDS
	giant.music_epoch = world.time - 126.52 SECONDS
	giant.begin_breath(world.time - 22.89 SECONDS, FALSE)
	TEST_ASSERT(abs(giant.round_end - world.time) < 0.1 && stream.playback_id == session, "The switch cue shifted or a normal phrase restarted playback.")
	stream.started_at -= first["duration_ds"]
	mixer.process()
	TEST_ASSERT(stream.track == first && stream.playback_id == session, "The mixer changed tracks before the volley resolved.")
	giant.stage = "recover"
	giant.deadline = world.time
	giant.advance(list())
	TEST_ASSERT(stream.track == first && stream.playback_id != session, "Missing the last volley did not seek back into the first recording.")
	TEST_ASSERT(abs(REALTIMEOFDAY - stream.started_at - 103.63 SECONDS) < 2, "The retry missed the start of the sixth phrase.")
	TEST_ASSERT_NULL(muted.update(mixer.sources, center, 100, REALTIMEOFDAY), "A retry undid Stop Sounds.")

	// Succeed on the retry, with the server a tick late.
	giant.stage = "recover"
	giant.snow = 0
	giant.hits = new /list(giant.required_hits)
	giant.round_end = world.time - 2
	giant.deadline = giant.round_end
	giant.advance(list())
	TEST_ASSERT(giant.phase == 2 && stream.track == second && stream.session_id == session, "The second recording needs the original session.")
	TEST_ASSERT_NULL(muted.update(mixer.sources, center, 100, REALTIMEOFDAY), "The second recording undid Stop Sounds.")
	var/datum/item_music_listener/late = new
	var/list/message = json_decode(url_decode(late.update(mixer.sources, corner, 100, REALTIMEOFDAY + 5 SECONDS)))
	TEST_ASSERT_EQUAL(message["payload"]["url"], second["url"], "The late listener got the wrong song.")
	TEST_ASSERT_EQUAL(message["payload"]["volume"], 0.5, "A late arrival at the corner missed full volume.")
	TEST_ASSERT(abs(message["payload"]["offset"] - 5.2) < 0.2, "The late listener missed the current cue.")
	var/second_id = stream.playback_id
	giant.phase = 3
	giant.snow = 6
	giant.begin_breath(world.time, FALSE)
	TEST_ASSERT_EQUAL(stream.playback_id, second_id, "The third phase restarted the second recording.")
	giant.begin_breath(world.time, TRUE)
	TEST_ASSERT(stream.playback_id != second_id && abs(REALTIMEOFDAY - stream.started_at - 95.20 SECONDS) < 2, "A third-phase miss sought to the wrong phrase.")
	giant.finish()
	var/obj/structure/hollow_snowman/tiny = locate() in center
	TEST_ASSERT(tiny && stream.track == second, "The reveal cut off the last notes.")
	tiny.startle()
	tiny.settle()
	TEST_ASSERT(!stream.track && !(stream in mixer.sources), "The score continued after the snowman settled.")
	giant.reset_clearing()
	TEST_ASSERT(QDELETED(tiny) && !giant.snowman && giant.alpha, "Reset left the snowman or hid the sleeping drift.")

	COOLDOWN_RESET(stream, start_cooldown)
	TEST_ASSERT(stream.start_score(giant, ids), "Could not start another encounter.")
	mixer.stop_all()
	giant.phase = 1
	giant.begin_breath(world.time, TRUE)
	TEST_ASSERT(!stream.track, "A retry restarted music after an admin stop.")
	COOLDOWN_RESET(stream, start_cooldown)
	TEST_ASSERT(stream.start_score(giant, ids), "Could not start the empty-clearing check.")
	giant.abandoned = world.time
	giant.advance(list())
	TEST_ASSERT(!stream.track && !(stream in mixer.sources), "Abandoning the clearing held the mixer slot.")
