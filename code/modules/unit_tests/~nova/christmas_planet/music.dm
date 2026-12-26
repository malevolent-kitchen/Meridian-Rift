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
	COOLDOWN_RESET(background, playback_start_cooldown)
	COOLDOWN_RESET(stream, playback_start_cooldown)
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
	var/list/third = list("url" = "https://media.example.org/three.ogg", "duration_ds" = 960)
	var/list/ids = list("boss_phase_1" = first, "boss_phase_2" = second, "boss_phase_3" = third)
	TEST_ASSERT(!stream.start_score(giant, ids), "Individual recordings played without a playlist.")
	ids["boss_battle"] = list("tracks" = list(second, first))
	TEST_ASSERT(!stream.start_score(giant, ids), "A reversed playlist played against the cue sheet.")
	ids["boss_battle"] = list("tracks" = list(first, second))
	TEST_ASSERT(stream.start_score(giant, ids), "The boss playlist did not start.")
	TEST_ASSERT_EQUAL(length(ids["boss_battle"]["tracks"]), 2, "Starting the encounter changed the shared catalog.")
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
	TEST_ASSERT_EQUAL(opening["warmAt"], 41.61, "A three-volley opening can end before the second track is ready.")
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

	// Retry a volley twice and then repeat the round, without replacing the audio.
	giant.phase = 1
	giant.snow = 0.5
	giant.abandoned = world.time + 20 SECONDS
	giant.begin_breath(world.time - 22.89 SECONDS)
	TEST_ASSERT(abs(giant.round_end - world.time) < 0.1 && stream.playback_id == session, "The switch cue shifted or a normal round restarted playback.")
	giant.stage = "spin"
	giant.spin_repeats = 0
	giant.stage_start = world.time - 4 SECONDS
	giant.deadline = world.time
	var/opening_start = stream.started_at
	for(var/repeat in 1 to 2)
		giant.next_stage(list())
		TEST_ASSERT(giant.spin_repeats == repeat && abs(giant.round_end - world.time - repeat * 4 SECONDS) < 0.1, "The extra launch window changed.")
		TEST_ASSERT(stream.playback_id == session && stream.started_at == opening_start, "A missed launch rewound the recording.")
		TEST_ASSERT_NULL(rider.update(mixer.sources, center, 80, now + repeat * 4 SECONDS), "A missed launch interrupted a listener.")

	// The panel loops at the actual file boundary, even during a long fight.
	stream.started_at -= first["duration_ds"] * 2
	mixer.process()
	TEST_ASSERT(stream.track == first && stream.playback_id == session, "The mixer changed tracks before the volley resolved.")
	giant.stage = "recover"
	giant.deadline = world.time
	giant.round_end = world.time
	giant.advance(list())
	TEST_ASSERT(abs(giant.round_end - world.time - 22.89 SECONDS) < 0.1, "The sixth round did not repeat on schedule.")
	TEST_ASSERT(stream.track == first && stream.playback_id == session, "A failed round restarted the music.")
	TEST_ASSERT_NULL(muted.update(mixer.sources, center, 100, REALTIMEOFDAY), "A retry undid Stop Sounds.")
	TEST_ASSERT_NULL(rider.update(mixer.sources, center, 80, now + 12 SECONDS), "A failed round interrupted playback.")

	// Succeed on the retry, with the server a tick late.
	giant.stage = "recover"
	giant.snow = 0
	giant.round_end = world.time - 2
	giant.deadline = giant.round_end
	giant.advance(list())
	TEST_ASSERT(giant.phase == 2 && stream.track == second && stream.session_id == session, "The second recording needs the original session.")
	TEST_ASSERT_NULL(muted.update(mixer.sources, center, 100, REALTIMEOFDAY), "The second recording undid Stop Sounds.")
	var/datum/item_music_listener/late = new
	var/list/message = json_decode(url_decode(late.update(mixer.sources, corner, 100, REALTIMEOFDAY + 5 SECONDS)))
	TEST_ASSERT_EQUAL(message["payload"]["url"], second["url"], "The late listener got the wrong song.")
	var/list/middle = message["payload"]["snowMusic"]
	TEST_ASSERT(middle && middle["part"] == 2 && middle["session"] == session, "The second recording had the wrong cue.")
	TEST_ASSERT_EQUAL(middle["nextUrl"], third["url"], "The third track did not preload during phase two.")
	TEST_ASSERT_EQUAL(middle["warmAt"], 32, "The standby missed the third phrase of phase two.")
	TEST_ASSERT_EQUAL(message["payload"]["volume"], 0.125, "A late arrival at the corner heard the wrong score volume.")
	TEST_ASSERT(abs(message["payload"]["offset"] - 5.2) < 0.2, "The late listener missed the current cue.")
	var/second_id = stream.playback_id
	giant.stage = "recover"
	giant.snow = 0
	giant.round_end = world.time - 2
	giant.deadline = giant.round_end
	giant.advance(list())
	TEST_ASSERT_EQUAL(giant.phase, 3, "The second shell did not break.")
	TEST_ASSERT(stream.playback_id != second_id && stream.track == third && stream.session_id == session, "Phase three needs its own recording in the same encounter.")
	TEST_ASSERT_NULL(muted.update(mixer.sources, center, 100, REALTIMEOFDAY), "The third recording undid Stop Sounds.")
	message = json_decode(url_decode(late.update(mixer.sources, corner, 100, REALTIMEOFDAY + 7 SECONDS)))
	var/list/finale = message["payload"]["snowMusic"]
	TEST_ASSERT(finale && finale["part"] == 3 && finale["session"] == session && length(finale) == 2, "The final recording had the wrong cue or another standby.")
	TEST_ASSERT_EQUAL(message["payload"]["url"], third["url"], "The listener missed the third recording.")
	TEST_ASSERT(abs(message["payload"]["offset"] - 7.2) < 0.2, "The third recording lost the scheduled phase change.")
	var/third_id = stream.playback_id
	var/third_start = stream.started_at
	TEST_ASSERT(giant.stage == "freeze" && giant.stage_start == giant.round_end, "The ice and recording started on different beats.")
	TEST_ASSERT_EQUAL(giant.freeze_started_at, third_start, "The recording and ice used different start times.")
	giant.freeze_started_at = REALTIMEOFDAY - giant.freeze_release
	giant.advance(list())
	TEST_ASSERT(giant.stage == "sweep" && stream.playback_id == third_id && stream.started_at == third_start, "The first attack restarted the intro.")
	giant.stage = "spin"
	giant.spin_repeats = 0
	giant.stage_start = world.time - 4 SECONDS
	giant.deadline = world.time
	giant.next_stage(list())
	TEST_ASSERT_EQUAL(giant.deadline, world.time + 2 SECONDS, "The shorter launch retry changed.")
	giant.stage = "recover"
	giant.next_stage(list())
	TEST_ASSERT(stream.playback_id == third_id && stream.started_at == third_start, "A third-phase miss rewound the music.")
	TEST_ASSERT_NULL(late.update(mixer.sources, corner, 100, REALTIMEOFDAY + 10 SECONDS), "A third-phase retry sent a playback change.")
	giant.finish()
	var/obj/structure/christmas_snowman/tiny = locate() in center
	TEST_ASSERT(tiny && stream.track == third, "The reveal cut off the last notes.")
	tiny.startle()
	tiny.settle()
	TEST_ASSERT(!stream.track && !(stream in mixer.sources), "The score continued after the snowman settled.")
	TEST_ASSERT(rider.update(mixer.sources, center, 80, now + 6 SECONDS), "The clearing stayed silent after the reveal.")
	TEST_ASSERT_EQUAL(rider.current_id, background.playback_id, "The reveal did not return to the village loop.")
	giant.reset_clearing()
	TEST_ASSERT(QDELETED(tiny) && !giant.snowman && giant.alpha, "Reset left the snowman or hid the sleeping drift.")

	COOLDOWN_RESET(stream, playback_start_cooldown)
	TEST_ASSERT(stream.start_score(giant, ids), "Could not start another encounter.")
	mixer.stop_all()
	TEST_ASSERT(!background.track, "An admin stop left the village loop playing.")
	giant.phase = 1
	giant.snow = 0
	giant.stage = "recover"
	giant.next_stage(list())
	TEST_ASSERT(giant.phase == 2 && !stream.track, "A phase change restarted music after an admin stop.")
	// Existing catalogs can still play the second recording through the last shell.
	ids -= "boss_phase_3"
	COOLDOWN_RESET(stream, playback_start_cooldown)
	TEST_ASSERT(stream.start_score(giant, ids), "The original two-recording catalog stopped working.")
	giant.phase = 1
	giant.snow = 0
	giant.stage = "recover"
	giant.round_end = world.time
	giant.next_stage(list())
	second_id = stream.playback_id
	message = json_decode(url_decode(stream.start_message(stream.started_at, 50)))
	TEST_ASSERT_EQUAL(length(message["payload"]["snowMusic"]), 2, "A missing third recording queued a standby.")
	giant.snow = 0
	giant.stage = "recover"
	giant.round_end = world.time
	giant.next_stage(list())
	TEST_ASSERT(giant.phase == 3 && stream.track == second && stream.playback_id == second_id, "The two-recording fallback interrupted the second loop.")
	giant.abandoned = world.time
	giant.advance(list())
	TEST_ASSERT(!stream.track && !(stream in mixer.sources), "Abandoning the clearing held the mixer slot.")
