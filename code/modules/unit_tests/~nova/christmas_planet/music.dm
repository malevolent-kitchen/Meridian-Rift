/// The boss owns the transitions. A playlist must not outrun a missed final volley.
/datum/unit_test/christmas_music/Run()
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(run_loc_floor_bottom_left)
	TEST_ASSERT(gate, "No entrance to the winter village.")
	allocated += gate
	var/turf/arrival = gate.linked.loc
	var/turf/center = locate(arrival.x + 1, arrival.y + 29, arrival.z)
	var/obj/structure/christmas_snow_anomaly/giant = locate() in center
	TEST_ASSERT(giant, "The arena has no boss.")
	var/datum/item_music_source/christmas_planet/stream = giant.stream
	var/datum/item_music_mixer/mixer = GLOB.item_music_mixer
	var/datum/item_music_source/ambient/background = giant.breeze.ambience
	TEST_ASSERT(background, "The village has no ambience channel.")
	// The reservation can have been loaded by another test with its own catalog.
	background.stop_track()
	COOLDOWN_RESET(background, start_cooldown)
	COOLDOWN_RESET(stream, start_cooldown)
	var/list/song = list("url" = "https://media.example.org/ambient.ogg", "duration_ds" = 600)
	TEST_ASSERT(background.start_track(giant.breeze, song), "The village loop did not start.")
	mixer.process()
	var/turf/lodge = locate(arrival.x + 41, arrival.y + 20, arrival.z)
	TEST_ASSERT(SSspatial_grid.get_cell_of(lodge) in mixer.cells, "The distant guesthouse is outside the mixer search.")
	var/datum/item_music_listener/visitor = new
	var/datum/item_music_listener/rider = new
	var/arrival_time = background.started_at
	var/list/intro = json_decode(url_decode(visitor.update(mixer.sources, lodge, 80, arrival_time)))
	TEST_ASSERT_EQUAL(intro["payload"]["personal"], "start", "The village must start at the beginning for each visitor.")
	var/list/village = intro["payload"]["snowMusic"]
	TEST_ASSERT(village && village["part"] == 0 && village["session"] == background.session_id && length(village) == 2, "Wrong village cue.")
	TEST_ASSERT(rider.update(mixer.sources, center, 80, arrival_time), "The sleeping clearing was silent.")
	TEST_ASSERT_EQUAL(rider.current_id, background.playback_id, "The sleeping clearing missed the village ambience.")
	TEST_ASSERT_NULL(rider.update(mixer.sources, arrival, 80, arrival_time), "Crossing the village restarted the song.")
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

	// Let riders hear the score for three tiles past the drifts, even in a shared grid cell.
	var/now = stream.started_at + 1 SECONDS
	var/turf/corner = locate(center.x + 9, center.y + 9, center.z)
	var/turf/fringe = locate(center.x + 12, center.y, center.z)
	var/turf/beyond = locate(center.x + 13, center.y, center.z)
	var/list/score_cells = stream.listener_cells()
	TEST_ASSERT(SSspatial_grid.get_cell_of(fringe) in score_cells, "The edge of the clearing missed the score.")
	TEST_ASSERT(!(SSspatial_grid.get_cell_of(lodge) in score_cells), "The boss score scanned the distant lodge.")
	var/list/battle = json_decode(url_decode(rider.update(mixer.sources, center, 80, now)))
	TEST_ASSERT_NULL(battle["payload"]["personal"], "The boss score lost its shared clock.")
	TEST_ASSERT_EQUAL(battle["payload"]["volume"], 0.1, "Wrong boss volume.")
	var/list/opening = battle["payload"]["snowMusic"]
	TEST_ASSERT(opening && opening["part"] == 1 && opening["session"] == session, "Wrong opening cue.")
	TEST_ASSERT_EQUAL(opening["nextUrl"], second["url"], "The standby was not the second recording.")
	TEST_ASSERT_EQUAL(opening["warmAt"], 103.63, "The standby missed the last phrase.")
	TEST_ASSERT_EQUAL(rider.current_id, stream.playback_id, "The boss failed to replace the loop.")
	TEST_ASSERT_NULL(rider.update(mixer.sources, corner, 80, now), "The score changed at the corner of the clearing.")
	var/area/christmas_planet/woods = GLOB.areas_by_type[/area/christmas_planet]
	for(var/obj/structure/powder_bank/rim/bank in woods.landings)
		TEST_ASSERT_NULL(rider.update(mixer.sources, bank.loc, 80, now + 1 SECONDS), "Landing in a rim drift interrupted the score.")
	TEST_ASSERT_NULL(rider.update(mixer.sources, fringe, 80, now + 1 SECONDS), "The score cut off just past the drifts.")
	TEST_ASSERT_NULL(visitor.update(mixer.sources, beyond, 80, now), "The score carried too far past the drifts.")
	var/list/resume = json_decode(url_decode(rider.update(mixer.sources, beyond, 80, now + 1 SECONDS)))
	TEST_ASSERT_EQUAL(resume["payload"]["url"], song["url"], "Leaving the clearing kept the score.")
	TEST_ASSERT_EQUAL(resume["payload"]["volume"], 0.06, "Leaving the clearing restored the wrong ambient volume.")
	TEST_ASSERT_EQUAL(resume["payload"]["personal"], "resume", "Leaving the clearing discarded the visitor's playhead.")
	TEST_ASSERT_EQUAL(resume["payload"]["snowMusic"]["session"], background.session_id, "Leaving the clearing changed the village session.")
	TEST_ASSERT_EQUAL(resume["payload"]["offset"], 0, "The server imposed a shared offset on personal ambience.")
	TEST_ASSERT(rider.update(mixer.sources, center, 80, now + 2 SECONDS), "Returning missed the score.")
	TEST_ASSERT_EQUAL(rider.current_id, stream.playback_id, "The loop followed a rider back into battle.")
	var/list/exit_message = json_decode(url_decode(visitor.update(mixer.sources, run_loc_floor_bottom_left, 80, now)))
	TEST_ASSERT_EQUAL(exit_message["payload"]["id"], 0, "Village music escaped through the rift.")

	var/list/reenter = json_decode(url_decode(visitor.update(mixer.sources, lodge, 80, now + 2 SECONDS)))
	TEST_ASSERT_EQUAL(reenter["payload"]["personal"], "start", "Leaving the village kept an old playhead.")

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
	var/list/retry = json_decode(url_decode(rider.update(mixer.sources, center, 80, now + 4 SECONDS)))
	var/list/repeated = retry["payload"]["snowMusic"]
	TEST_ASSERT(retry["payload"]["id"] == stream.playback_id && retry["payload"]["url"] == first["url"], "The retry did not issue a fresh start for the same recording.")
	TEST_ASSERT(repeated["session"] == session && repeated["part"] == 1, "The retry changed encounters or recordings.")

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
	var/list/finale = message["payload"]["snowMusic"]
	TEST_ASSERT(finale && finale["part"] == 2 && finale["session"] == session && length(finale) == 2, "The second recording had the wrong cue or another standby.")
	TEST_ASSERT_EQUAL(message["payload"]["volume"], 0.125, "A late arrival at the corner heard the wrong score volume.")
	TEST_ASSERT(abs(message["payload"]["offset"] - 5.2) < 0.2, "The late listener missed the current cue.")
	var/second_id = stream.playback_id
	giant.phase = 3
	giant.snow = 6
	giant.begin_breath(world.time, FALSE)
	TEST_ASSERT_EQUAL(stream.playback_id, second_id, "The third phase restarted the second recording.")
	TEST_ASSERT_NULL(late.update(mixer.sources, corner, 100, REALTIMEOFDAY + 7 SECONDS), "The third phase sent an unnecessary start.")
	giant.begin_breath(world.time, TRUE)
	TEST_ASSERT(stream.playback_id != second_id && abs(REALTIMEOFDAY - stream.started_at - 95.20 SECONDS) < 2, "A third-phase miss sought to the wrong phrase.")
	giant.finish()
	var/obj/structure/christmas_snowman/tiny = locate() in center
	TEST_ASSERT(tiny && stream.track == second, "The reveal cut off the last notes.")
	tiny.startle()
	tiny.settle()
	TEST_ASSERT(!stream.track && !(stream in mixer.sources), "The score continued after the snowman settled.")
	TEST_ASSERT(rider.update(mixer.sources, center, 80, now + 6 SECONDS), "The clearing stayed silent after the reveal.")
	TEST_ASSERT_EQUAL(rider.current_id, background.playback_id, "The reveal did not return to the village loop.")
	giant.reset_clearing()
	TEST_ASSERT(QDELETED(tiny) && !giant.snowman && giant.alpha, "Reset left the snowman or hid the sleeping drift.")

	COOLDOWN_RESET(stream, start_cooldown)
	TEST_ASSERT(stream.start_score(giant, ids), "Could not start another encounter.")
	mixer.stop_all()
	TEST_ASSERT(!background.track, "An admin stop left the village loop playing.")
	giant.phase = 1
	giant.begin_breath(world.time, TRUE)
	TEST_ASSERT(!stream.track, "A retry restarted music after an admin stop.")
	COOLDOWN_RESET(stream, start_cooldown)
	TEST_ASSERT(stream.start_score(giant, ids), "Could not start the empty-clearing check.")
	giant.abandoned = world.time
	giant.advance(list())
	TEST_ASSERT(!stream.track && !(stream in mixer.sources), "Abandoning the clearing held the mixer slot.")
