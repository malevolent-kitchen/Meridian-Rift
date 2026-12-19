/// Known rays from the opening south whirlwind at zero tree travel. Keep
/// tree movement in the prediction even though this test never sleeps.
/datum/unit_test/christmas_trajectory/Run()
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(run_loc_floor_bottom_left)
	TEST_ASSERT(gate, "No entrance to the winter village.")
	allocated += gate
	var/turf/arrival = gate.linked.loc
	var/turf/center = locate(arrival.x + 1, arrival.y + 29, arrival.z)
	var/obj/structure/christmas_snow_anomaly/giant = locate() in center
	TEST_ASSERT(giant && !giant.phase, "Missing dormant anomaly.")
	var/mob/living/player = allocate(/mob/living/carbon/human/consistent, get_step(center, SOUTH))
	giant.attack_hand(player)
	giant.update_players(list(player))
	giant.call_updrafts()
	var/obj/effect/temp_visual/wind_vortex/column/christmas_planet/column = giant.columns[1]
	// The lazy reservation has not had an atmos tick yet.
	for(var/turf/open/foot in range(2, column))
		foot.immediate_calculate_adjacent_turfs()
	player.forceMove(column.loc)
	var/count = length(player.vis_contents)
	var/obj/effect/christmas_lift/ride = new(player.loc, player, giant, null, null, column)
	TEST_ASSERT(ride in giant.lifts, "The updraft didn't register its rider.")
	TEST_ASSERT(player.get_temperature(ride.loc.return_air()) < T0C, "The updraft sheltered its rider from the cold.")
	var/obj/effect/overlay/christmas_powder/flakes = giant.powder[player]
	TEST_ASSERT(flakes && (flakes in player.vis_contents), "The circling snow did not attach to the rider.")
	var/atom/movable/screen/christmas_meter/meter = allocate(/atom/movable/screen/christmas_meter)
	meter.show(player)
	giant.meters[player] = meter
	meter.refresh(giant)
	TEST_ASSERT(meter.icon_state == "layers6" && !meter.maptext, "The updraft should show only the six shell segments.")
	giant.set_powder(player)
	TEST_ASSERT(length(giant.powder) == 1 && (player in giant.powder), "Picking up powder twice should leave one charge.")
	TEST_ASSERT(giant.powder[player] == flakes && length(player.vis_contents) == count + 1, "Picking up powder twice duplicated the effect.")
	var/turf/start = ride.loc
	column.drift(0.2, 4 SECONDS)
	ride.advance(world.time + 0.4 SECONDS)
	var/obj/effect/overlay/christmas_shade/shadow = ride.shade
	TEST_ASSERT(shadow.loc == ride.loc && ride.pixel_z - shadow.pixel_z > 30, "The rider's shadow left the ground.")
	TEST_ASSERT(ride.loc == column.loc && ride.loc != start, "The rising wind left its rider behind.")
	TEST_ASSERT(ride.pixel_z - column.pixel_z >= 74 && ride.pixel_w == column.pixel_w, "The rider did not stay above the crown of the updraft.")
	TEST_ASSERT(shadow.pixel_w == column.pixel_w && shadow.pixel_z == column.pixel_z, "The rider's shadow drifted away from the wind.")
	start = ride.loc
	TEST_ASSERT(ride.relaymove(player, NORTH), "Steering in the updraft failed.")
	TEST_ASSERT(ride.loc == start && column.loc == start && player.loc == ride && ride.pixel_y > 0, "Steering moved the updraft or detached the rider.")
	TEST_ASSERT(!length(shadow.overlays), "Steering duplicated the updraft on the shadow.")
	TEST_ASSERT(!ride.relaymove(player, NORTH), "Steering could take multiple steps in a tick.")
	ride.next_steer = 0
	TEST_ASSERT(ride.relaymove(player, NORTH), "Could not reach the rim.")
	ride.next_steer = 0
	TEST_ASSERT(!ride.relaymove(player, NORTH) && ride.pixel_y == ICON_SIZE_Y / 2, "Repeated input escaped the rim.")
	TEST_ASSERT(ride.relaymove(player, EAST) && ride.pixel_x > 0, "Could not move along the rim.")
	ride.next_steer = 0
	TEST_ASSERT(ride.relaymove(player, NORTHWEST), "Could not steer diagonally along the rim.")
	TEST_ASSERT(ride.pixel_x ** 2 + ride.pixel_y ** 2 <= (ICON_SIZE_X / 2) ** 2, "Diagonal steering escaped the wind.")
	var/offset_x = ride.pixel_x
	var/offset_y = ride.pixel_y
	column.drift(0.4, 4 SECONDS)
	ride.advance(world.time + 0.6 SECONDS)
	TEST_ASSERT(column.loc != start && ride.loc == column.loc && shadow.loc == ride.loc, "The steered rider lost the wind at a tile boundary.")
	TEST_ASSERT(ride.pixel_x == offset_x && ride.pixel_y == offset_y && shadow.pixel_x == offset_x && shadow.pixel_y == offset_y - 12, "The wind reset steering or lost the shadow.")
	TEST_ASSERT(ride.pixel_w == column.pixel_w && shadow.pixel_w == column.pixel_w && shadow.pixel_z == column.pixel_z && ride.pixel_z - shadow.pixel_z >= 74, "Steering lost the sub-tile glide.")
	start = ride.loc
	QDEL_LIST(giant.columns)
	giant.stage = "slam"
	giant.shockwave(list(player))
	ride.advance(world.time + 0.8 SECONDS)
	TEST_ASSERT(player.loc == ride && ride.loc == start && !ride.column, "Steering cost the rider slam protection.")
	ride.next_steer = 0
	TEST_ASSERT(!ride.relaymove(player, EAST) && !ride.pixel_x && !ride.pixel_y, "The rider could steer after the updraft disappeared.")
	qdel(ride)
	TEST_ASSERT(QDELETED(shadow), "A rider's shadow remained after landing.")
	giant.clear_powder()
	TEST_ASSERT(!length(giant.powder) && QDELETED(flakes) && length(player.vis_contents) == count, "Powder remained after clearing.")
	giant.stage = "spin"
	giant.scale_volley(list(player), opening = TRUE)
	var/datum/christmas_shot/graze = giant.trace_shot(vector(-3, 1.65), vector(13, 0))
	var/datum/christmas_shot/wide = giant.trace_shot(vector(-3, 1.8), vector(13, 0))
	TEST_ASSERT(graze.finish == "hit" && wide.finish != "hit", "A slight graze should count without pulling wide shots into the core.")
	for(var/obj/effect/christmas_spinner/pine as anything in giant.trees)
		pine.rooted_until = world.time
	giant.move_trees()
	giant.start_whirls()
	giant.pitch_snow(1)
	TEST_ASSERT(giant.example?.shade && !length(giant.hits) && !length(giant.lifts), "The demonstration snowball was missing or acted like a rider.")
	var/obj/effect/christmas_whirl/south = giant.whirls[1]
	TEST_ASSERT_EQUAL(south.loc, get_ranged_target_turf(giant, SOUTH, 5), "Wrong starting whirlwind.")
	player.forceMove(south.loc)
	TEST_ASSERT(!giant.catch_wind(player), "A rider without powder was lifted.")
	giant.set_powder(player)
	TEST_ASSERT(giant.catch_wind(player), "The low whirlwind failed to take a rider.")
	ride = player.loc
	TEST_ASSERT(!ride.relaymove(player, NORTH), "Air steering escaped a low whirlwind.")
	var/turf/blocked = ride.ground_at(ride.orbit_position())
	var/obj/structure/table/obstacle = allocate(/obj/structure/table/wood, blocked)
	qdel(ride)
	TEST_ASSERT(isturf(player.loc) && get_dist(player, blocked) == 1, "Dropping out of orbit put the rider inside an obstacle.")
	qdel(obstacle)
	player.forceMove(south.loc)
	TEST_ASSERT(giant.catch_wind(player), "Couldn't remount after a blocked landing.")
	ride = player.loc
	ride.angle = 0
	ride.aim_shot(0)
	TEST_ASSERT_EQUAL(ride.shot.finish, "out", "The outward shot should miss.")
	ride.orbit_step(0.2, 0.2, TRUE)
	var/slowed = ride.angle
	ride.angle = 0
	ride.aim_shot(0)
	ride.orbit_step(0.2, 0.2, FALSE)
	TEST_ASSERT(slowed > 0 && slowed < ride.angle / 2, "Holding Shift failed to slow the orbit.")

	giant.phase = 3
	giant.move_trees()
	ride.angle = 166
	ride.aim_shot(3)
	TEST_ASSERT(ride.shot.finish != "hit", "The rider started inside the firing arc.")
	var/visible_x = ride.pixel_w
	var/visible_y = ride.shade.pixel_z
	ride.orbit_step(3.2, 0.2, FALSE)
	TEST_ASSERT_EQUAL(ride.shot.finish, "hit", "One fastprocess tick skipped the late-phase firing arc.")
	var/vector/release = ride.shot.nodes[1]
	TEST_ASSERT_EQUAL(visible_x, round((giant.x - ride.x + release.x) * ICON_SIZE_X, 1), "The cue led the rider horizontally.")
	TEST_ASSERT_EQUAL(visible_y, round((giant.y - ride.y - release.y) * ICON_SIZE_Y, 1), "The cue led the rider vertically.")
	giant.phase = 1
	giant.move_trees()

	ride.angle = 157
	ride.aim_shot(0)
	var/datum/christmas_shot/path = ride.shot
	TEST_ASSERT_EQUAL(path.finish, "catch", "Expected a transfer to the northwest.")
	TEST_ASSERT(ride.launch() && ride.shot == path, "Release changed the transfer path.")
	TEST_ASSERT(!ride.launch(), "A launched rider fired twice.")
	ride.advance(world.time + 1 SECONDS)
	TEST_ASSERT(ride.whirl == giant.whirls[2] && !ride.launched && ride.links == 1, "Lost the transfer or failed to rearm.")
	TEST_ASSERT(!length(giant.hits) && (player in giant.powder) && !south.spent, "A transfer scored or spent powder or wind.")
	ride.angle = 105
	ride.aim_shot(0)
	TEST_ASSERT_EQUAL(ride.shot.finish, "hit", "No direct route after the transfer.")
	ride.launch()
	player.forceMove(south.loc)
	TEST_ASSERT(!ride.rider && !length(giant.lifts) && !length(giant.hits), "An interrupted shot stayed registered.")
	TEST_ASSERT(!SSspatial_grid.untracked_movable_error(player), "Leaving a shot left a stale hearing cell.")

	TEST_ASSERT(giant.catch_wind(player), "Could not remount after an interruption.")
	ride = player.loc
	ride.angle = 0
	ride.aim_shot(0)
	TEST_ASSERT_EQUAL(ride.shot.finish, "out", "The outward shot should miss.")
	ride.launch()
	ride.advance(world.time + 1 SECONDS)
	var/obj/effect/christmas_flight/flight = player.loc
	TEST_ASSERT(istype(flight) && !length(giant.hits) && !south.spent, "A wide shot spent the wind or missed the bank.")
	flight.advance(flight.started + 0.85 SECONDS)
	flight.return_at = world.time
	TEST_ASSERT(flight.try_return(player), "Could not bounce back for another shot.")
	flight.advance(flight.started + 0.85 SECONDS)
	player.forceMove(south.loc)
	TEST_ASSERT(giant.catch_wind(player), "The same rider could not retry the same whirlwind after missing.")
	ride = player.loc
	ride.angle = 257
	ride.aim_shot(0)
	path = ride.shot
	TEST_ASSERT_EQUAL(length(path.nodes), 3, "The moving eastern pine failed to intercept the rider.")
	TEST_ASSERT_EQUAL(path.finish, "hit", "A bank off the eastern pine should reach the core.")
	TEST_ASSERT(!giant.practice && giant.required_hits == 1, "A solo rider should be able to win a normal encounter.")
	meter.refresh(giant)
	TEST_ASSERT_EQUAL(meter.icon_state, "layers6", "A bank shot before release should leave the shell intact.")
	var/initial_w = player.pixel_w
	var/initial_z = player.pixel_z
	ride.launch()
	ride.advance(world.time + 0.7 SECONDS)
	TEST_ASSERT(ride.shot == path && path.segment == 2 && !length(giant.hits) && !south.spent, "The bank was skipped or scored early.")
	ride.advance(world.time + 1 SECONDS)
	TEST_ASSERT((player in giant.hits) && !(player in giant.powder) && isturf(player.loc), "The bank shot did not land and score.")
	TEST_ASSERT(player.pixel_w == initial_w && player.pixel_z == initial_z, "The impact arc shifted the rider's sprite after landing.")
	TEST_ASSERT(giant.snow == 5 && giant.icon_state == "ice", "A solo hit must close the core and break one layer.")
	TEST_ASSERT_EQUAL(length(giant.snowballs), 1, "A successful ram should trigger one retaliation.")
	var/obj/effect/christmas_snowball/counter = giant.snowballs[1]
	TEST_ASSERT(counter.spot.loc == player.loc, "The retaliation missed the recoil landing tile.")
	counter.launch_at = world.time - counter.travel
	giant.deadline = world.time + 2 SECONDS
	giant.advance(list(player))
	TEST_ASSERT(QDELETED(counter) && player.has_status_effect(/datum/status_effect/christmas_chill), "The retaliation never hit during the launch window.")
	giant.shoves.Cut()
	meter.refresh(giant)
	TEST_ASSERT(meter.icon_state == "layers5" && !meter.maptext, "One segment should disappear after a solo hit.")

	giant.hits.Cut()
	giant.set_powder(player)
	player.forceMove(south.loc)
	TEST_ASSERT(south.spent && !giant.catch_wind(player), "A scoring bank left its whirlwind usable.")
	var/obj/effect/christmas_whirl/northwest = giant.whirls[2]
	TEST_ASSERT(!northwest.spent, "The hit spent a different whirlwind.")
	giant.tree_grace -= player
	var/obj/effect/christmas_spinner/tree = giant.trees[1]
	player.forceMove(tree.loc)
	TEST_ASSERT(giant.tree_contact(player), "A powdered rider walked through a tree.")
	ride = player.loc
	TEST_ASSERT(istype(ride) && ride.launched && !ride.whirl, "The tree failed to bat a powdered rider.")
	player.forceMove(south.loc)
	TEST_ASSERT(!SSspatial_grid.untracked_movable_error(player), "Leaving a tree rebound left a stale hearing cell.")
	QDEL_LIST(giant.whirls)
	giant.start_whirls()
	south = giant.whirls[1]
	player.forceMove(south.loc)
	TEST_ASSERT(giant.catch_wind(player), "Could not remount for a last-second bank.")
	ride = player.loc
	ride.angle = 257
	ride.aim_shot(0)
	giant.spin_repeats = 2
	giant.round_end = world.time + 0.5 SECONDS
	giant.deadline = world.time
	TEST_ASSERT(ride.launch(), "Could not release a late shot.")
	giant.next_stage(list(player))
	TEST_ASSERT(giant.deadline > giant.round_end && !length(giant.whirls), "Late bank lost its landing time or extended the wind.")
	ride.advance(giant.deadline)
	TEST_ASSERT(player in giant.hits, "A late bank failed to score in recovery.")

	giant.hits.Cut()
	giant.stage = "spin"
	giant.start_whirls()
	south = giant.whirls[1]
	player.forceMove(south.loc)
	giant.set_powder(player)
	TEST_ASSERT(giant.catch_wind(player), "Could not remount for a late transfer.")
	ride = player.loc
	ride.angle = 157
	ride.aim_shot(0)
	ride.launch()
	giant.stage = "recover"
	QDEL_LIST(giant.whirls)
	ride.advance(world.time + 1 SECONDS)
	TEST_ASSERT(istype(player.loc, /obj/effect/christmas_flight) && !length(giant.hits), "A vanished whirlwind retained or scored a rider.")
	giant.finish()
	TEST_ASSERT(QDELETED(meter) && !length(giant.meters), "The shell meter survived the reveal.")
	var/obj/structure/christmas_snowman/tiny = locate() in center
	TEST_ASSERT(tiny && (player in tiny.winners), "A solo win must still qualify for the medal.")
	allocated += tiny
	giant.reset_clearing()
	TEST_ASSERT(isturf(player.loc) && !length(giant.lifts), "Reset stranded a rider.")
