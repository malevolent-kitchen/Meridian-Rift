/// Exercise real flight batches without depending on sleeps or the subsystem's next tick.
/datum/unit_test/proc/advance_wind_flight(obj/debris, batches = 25)
	var/datum/component/wind_flight/flight = debris.GetComponent(/datum/component/wind_flight)
	for(var/i in 1 to batches)
		if(QDELETED(flight))
			break
		flight.process(0.2)

/// An ordinary, pressure-balanced airlock should displace nearby loose papers once.
/datum/unit_test/vinde_door/Run()
	var/turf/open/threshold = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, threshold)
	var/turf/open/inside = get_step(threshold, NORTH)
	var/obj/item/paper/sheet = allocate(/obj/item/paper, inside)
	var/obj/item/paper/pinned = allocate(/obj/item/paper, inside)
	pinned.set_anchored(TRUE)
	var/obj/item/storage/box/box = allocate(/obj/item/storage/box, inside)
	var/obj/item/paper/filed = allocate(/obj/item/paper, box)
	var/mob/living/carbon/human/consistent/opener = allocate(/mob/living/carbon/human/consistent, get_step(threshold, SOUTH))
	door.open(opener = opener)
	advance_wind_flight(sheet)
	TEST_ASSERT_EQUAL(sheet.loc, get_step(inside, NORTH), "Opening the airlock did not push the loose paper downwind.")
	TEST_ASSERT_EQUAL(pinned.loc, inside, "A fixed sheet blew away.")
	TEST_ASSERT_EQUAL(filed.loc, box, "Wind removed paper from a container.")

/// A real pressure gradient wins over the direction of the opener. A closed airlock stops the lane.
/datum/unit_test/vinde_pressure/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/east = get_step(center, EAST)
	var/turf/open/west = get_step(center, WEST)
	var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, center)
	var/mob/living/carbon/human/consistent/opener = allocate(/mob/living/carbon/human/consistent, west)
	var/obj/item/paper/sheet = allocate(/obj/item/paper, center)
	// The far edge of the random placement range must still travel just one tile.
	sheet.pixel_x = -9
	var/obj/item/trash/chips/wrapper = allocate(/obj/item/trash/chips, east)
	west.blow_draft(EAST, 4, 0)
	TEST_ASSERT(wrapper.loc == east && !wrapper.GetComponent(/datum/component/wind_flight), "A draft passed through a closed airlock.")
	door.set_density(FALSE)
	door.air_update_turf(TRUE, FALSE)
	var/datum/gas_mixture/removed = west.remove_air(west.air.total_moles() * 0.05)
	door.opening_draft(opener)
	west.assume_air(removed)
	advance_wind_flight(sheet)
	advance_wind_flight(wrapper)
	TEST_ASSERT_EQUAL(sheet.loc, west, "The higher-pressure room should have pushed the sheet towards the opener.")
	TEST_ASSERT(sheet.pixel_x == -9 && !sheet.pixel_w && !sheet.pixel_z, "The pressure puff left the page off its resting pose.")
	TEST_ASSERT_EQUAL(wrapper.loc, center, "The intake did not draw the wrapper along with the current.")

/// Compare launch speeds in both directions and the handoff to spacewind.
/datum/unit_test/vinde_release/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, center)
	door.set_density(FALSE)
	door.air_update_turf(TRUE, FALSE)
	var/weak_speed
	var/strong_speed
	for(var/drop in list(5, 20, -20, 35))
		var/turf/open/low = get_step(center, drop > 0 ? EAST : WEST)
		var/turf/open/high = get_step(center, drop > 0 ? WEST : EAST)
		var/datum/gas_mixture/removed = low.remove_air(low.air.total_moles() * abs(drop) / low.air.return_pressure())
		var/low_moles = low.air.total_moles()
		var/high_moles = high.air.total_moles()
		var/obj/item/paper/sheet = allocate(/obj/item/paper, center)
		door.opening_draft()
		TEST_ASSERT_EQUAL(low.air.total_moles(), low_moles, "The gust added gas to the outlet.")
		TEST_ASSERT_EQUAL(high.air.total_moles(), high_moles, "The gust took gas from the intake.")
		low.assume_air(removed)
		var/datum/component/wind_flight/flight = sheet.GetComponent(/datum/component/wind_flight)
		if(drop == 35)
			TEST_ASSERT_NULL(flight, "A large drop launched a second flight alongside spacewind.")
		else
			TEST_ASSERT_NOTNULL(flight, "Pressure failed to lift the sheet.")
			switch(drop)
				if(5)
					weak_speed = flight.vx
				if(20)
					strong_speed = flight.vx
					TEST_ASSERT(weak_speed > 0 && strong_speed > weak_speed, "More pressure did not increase the launch speed.")
				if(-20)
					TEST_ASSERT(abs(flight.vx + strong_speed) < 0.01, "Mirroring the pressure drop did not mirror the impulse.")
		qdel(sheet)

/// A pair of identical scraps on opposite sides of the mouth should curl in // @mod WAS: /// A pair of identical sheets on opposite sides of the mouth should curl in
/// towards the jet, ride it forward and then roll out in opposite directions.
/datum/unit_test/vinde_eddy/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 1, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/outlet = get_step(center, EAST)
	var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, center)
	door.set_density(FALSE)
	door.air_update_turf(TRUE, FALSE)
	/* // @mod REMOVAL START
	var/obj/item/paper/upper = allocate(/obj/item/paper, get_step(outlet, NORTH))
	var/obj/item/paper/lower = allocate(/obj/item/paper, get_step(outlet, SOUTH))
	for(var/obj/sheet as anything in list(upper, lower))
		sheet.pixel_x = 0
		sheet.pixel_y = 0
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	var/obj/effect/decal/cleanable/litter/scrap/upper = allocate(/obj/effect/decal/cleanable/litter/scrap, get_step(outlet, NORTH), 0)
	var/obj/effect/decal/cleanable/litter/scrap/lower = allocate(/obj/effect/decal/cleanable/litter/scrap, get_step(outlet, SOUTH), 0)
	upper.mass = 1
	lower.mass = 1
	// @mod ADDITION END
	var/obj/item/paper/untouched = allocate(/obj/item/paper, get_step(upper, NORTH))
	var/datum/gas_mixture/removed = outlet.remove_air(outlet.air.total_moles() * 0.2)
	door.opening_draft()
	outlet.assume_air(removed)
	var/datum/component/wind_flight/north = upper.GetComponent(/datum/component/wind_flight)
	var/datum/component/wind_flight/south = lower.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(north && south, "The pressure front missed one or both shoulders.")
	/* // @mod REMOVAL START
	north.seed = 0
	south.seed = 0
	*/ // @mod REMOVAL END
	TEST_ASSERT_NULL(untouched.GetComponent(/datum/component/wind_flight), "The eddy spread across the room.")
	north.process(0.2)
	south.process(0.2)
	TEST_ASSERT(north.vy > 0 && south.vy < 0 && north.height > 0, "The eddies never drew the sheets inward.")
	north.process(0.2)
	south.process(0.2)
	TEST_ASSERT(north.vx > 0 && south.vx > 0 && north.spin * south.spin < 0, "The eddies failed to roll downstream.")
	north.process(0.2)
	south.process(0.2)
	TEST_ASSERT(north.vy < 0 && south.vy > 0, "Neither sheet curled back out.")
	TEST_ASSERT(abs(north.vy + south.vy) < 0.01 && abs(north.vx - south.vx) < 0.01, "The two sides of a symmetric jet drifted apart.")
	advance_wind_flight(upper)
	advance_wind_flight(lower)
	TEST_ASSERT(QDELETED(north) && QDELETED(south), "A transient eddy kept a sheet processing.")

/// A second door closes before the pulse reaches the far sheet.
/datum/unit_test/vinde_front/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 1, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/outlet = get_step(center, EAST)
	var/turf/open/beyond = get_step(get_step(outlet, EAST), EAST)
	var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, center)
	var/obj/machinery/door/airlock/public/gate = allocate(/obj/machinery/door/airlock/public, get_step(outlet, EAST))
	door.set_density(FALSE)
	door.air_update_turf(TRUE, FALSE)
	gate.set_density(FALSE)
	gate.air_update_turf(TRUE, FALSE)
	var/obj/item/paper/sheet = allocate(/obj/item/paper, beyond)
	var/obj/item/paper/nearby = allocate(/obj/item/paper, outlet)
	var/obj/effect/decal/cleanable/litter/sheltered = allocate(/obj/effect/decal/cleanable/litter, beyond)
	// @mod ADDITION START
	var/list/scraps = list()
	for(var/i in 1 to 40)
		var/obj/piece = allocate(/obj/effect/decal/cleanable/litter/scrap, beyond, i % 17)
		piece.pixel_x = i % 11
		piece.pixel_y = i % 7
		scraps += piece
	// @mod ADDITION END
	var/obj/effect/decal/cleanable/litter/pile = allocate(/obj/effect/decal/cleanable/litter, outlet)
	pile.pixel_x = 0
	var/original = sheltered.icon_state
	/* // @mod REMOVAL START
	restore_atmos()
	var/datum/gas_mixture/removed = outlet.remove_air(outlet.air.total_moles() * 20 / outlet.air.return_pressure())
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	var/datum/gas_mixture/removed = outlet.remove_air(outlet.air.total_moles() * 0.2)
	// @mod ADDITION END
	door.opening_draft()
	outlet.assume_air(removed)
	var/datum/component/wind_flight/near_flight = nearby.GetComponent(/datum/component/wind_flight)
	var/datum/component/wind_flight/far_flight = sheet.GetComponent(/datum/component/wind_flight)
	/* // @mod REMOVAL START
	TEST_ASSERT_NOTNULL(near_flight, "The opening did not launch a pressure wave at the outlet.")
	TEST_ASSERT_NOTNULL(far_flight, "The pressure wave did not reach the sheet beyond the open gate.")
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	TEST_ASSERT(near_flight && far_flight, "The open passage did not receive the pressure wave.")
	for(var/obj/piece as anything in scraps)
		TEST_ASSERT(piece.loc == beyond, "A decorative scrap left the floor before the pressure front arrived.")
	// @mod ADDITION END
	TEST_ASSERT(pile.icon_state, "The pile came apart before the gust arrived.")
	advance_wind_flight(pile, 1)
	var/list/pieces = list()
	for(var/obj/effect/decal/cleanable/litter/piece in outlet)
		var/datum/component/wind_flight/part = piece.GetComponent(/datum/component/wind_flight)
		TEST_ASSERT(!piece.icon_state && part?.vz > 0, "A sheet missed the passing gust.")
		pieces += piece
	TEST_ASSERT_EQUAL(length(pieces), 2, "The pressure front failed to peel off exactly one sheet.")
	near_flight.process(0.2)
	far_flight.process(0.2)
	TEST_ASSERT(near_flight.height > 0 && !far_flight.height && !far_flight.vx, "The front struck every tile simultaneously.")
	gate.set_density(TRUE)
	gate.air_update_turf(TRUE, TRUE)
	far_flight.process(0.2)
	TEST_ASSERT(!far_flight.height && !far_flight.vx, "The delayed gust travelled through a closed gate.")
	advance_wind_flight(sheet)
	TEST_ASSERT(sheet.loc == beyond && QDELETED(far_flight), "The interrupted pulse never finished.")
	advance_wind_flight(sheltered)
	TEST_ASSERT(sheltered.loc == beyond && sheltered.icon_state == original, "A shielded pile split or moved.")
	// @mod ADDITION START
	for(var/i in 1 to length(scraps))
		var/obj/piece = scraps[i]
		advance_wind_flight(piece)
		TEST_ASSERT(piece.loc == beyond && piece.pixel_x == i % 11 && piece.pixel_y == i % 7, "A stopped pressure wave rearranged sheltered scraps.")
	// @mod ADDITION END
	for(var/obj/effect/decal/cleanable/litter/piece as anything in pieces)
		advance_wind_flight(piece)
		TEST_ASSERT(!piece.GetComponent(/datum/component/wind_flight) && !piece.pixel_z, "A separated piece did not settle.")
// @mod ADDITION START

/// The 17-sheet demonstration keeps its full solver. A larger cast shares motion
/// only among stock decorative sheets and returns every original on landing.
/datum/unit_test/vinde_groups/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/list/sheets = list()
	for(var/i in 1 to 17)
		sheets += allocate(/obj/effect/decal/cleanable/litter/scrap, center, i % 17)
	center.launch_wind("draw", 1, FALSE)
	for(var/obj/piece as anything in sheets)
		TEST_ASSERT(piece.loc == center && piece.GetComponent(/datum/component/wind_flight), "The small cast lost an independent flight.")
		advance_wind_flight(piece)
	for(var/i in 18 to 100)
		sheets += allocate(/obj/effect/decal/cleanable/litter/scrap, center, i % 17)
	var/obj/item/paper/page = allocate(/obj/item/paper, center)
	var/obj/effect/decal/cleanable/litter/cardboard/carton = allocate(/obj/effect/decal/cleanable/litter/cardboard, center)
	center.launch_wind("vortex", 2, FALSE)
	var/list/leaders = list()
	var/count = 0
	for(var/obj/piece as anything in sheets)
		var/datum/component/wind_flight/flight = piece.GetComponent(/datum/component/wind_flight)
		if(!flight)
			TEST_ASSERT(piece.loc in sheets, "A decorative sheet was neither flying nor accounted for.")
			continue
		leaders += piece
		count += 1 + length(flight.passengers)
		TEST_ASSERT(length(flight.passengers) <= 9 && length(flight.motes) == length(flight.passengers), "The visible particle count changed.")
		for(var/i in 1 to length(flight.motes))
			var/obj/mote = flight.motes[i]
			var/obj/passenger = flight.passengers[i]
			TEST_ASSERT(passenger.loc == piece && (mote in piece.vis_contents) && mote.icon == passenger.icon && mote.icon_state == passenger.icon_state, "A passenger lost its matching paper shape.")
	TEST_ASSERT(count == 100 && length(leaders) >= 17 && length(leaders) < 30, "Unexpected number of trajectories in a dense pile.")
	TEST_ASSERT(page.loc == center && page.GetComponent(/datum/component/wind_flight) && carton.loc == center && carton.GetComponent(/datum/component/wind_flight), "A real item or heavy decal was packed away.")
	center.launch_wind("draw", 2, FALSE)
	for(var/obj/piece as anything in leaders)
		advance_wind_flight(piece)
	advance_wind_flight(page)
	advance_wind_flight(carton)
	for(var/obj/piece as anything in sheets)
		TEST_ASSERT(!QDELETED(piece) && isturf(piece.loc) && !length(piece.contents) && !piece.GetComponent(/datum/component/wind_flight), "Recasting lost a sheet or left a flight behind.")
		TEST_ASSERT(abs(piece.pixel_x) <= 15 && abs(piece.pixel_y) <= 15 && !length(piece.vis_contents), "A landing left an invalid offset or visual child.")
	var/obj/piece = sheets[2]
	piece.wash(CLEAN_TYPE_LIGHT_DECAL)
	TEST_ASSERT(QDELETED(piece), "The restored decal stopped being cleanable.")
// @mod ADDITION END

/// Litter is neutral and nonmergeable. A scored mess still merges and
/// contributes exactly once to the area's beauty.
/datum/unit_test/vinde_cleanables/Run()
	var/turf/open/floor = run_loc_floor_bottom_left
	var/area/room = floor.loc
	var/original = room.totalbeauty
	var/obj/effect/decal/cleanable/litter/one = allocate(/obj/effect/decal/cleanable/litter, floor)
	var/obj/effect/decal/cleanable/litter/two = allocate(/obj/effect/decal/cleanable/litter, floor)
	TEST_ASSERT(!QDELETED(one) && !QDELETED(two) && !HAS_TRAIT(one, TRAIT_AREA_SENSITIVE), "Neutral litter merged or registered an area listener.")
	var/obj/effect/decal/cleanable/generic/mess = allocate(/obj/effect/decal/cleanable/generic, floor)
	new /obj/effect/decal/cleanable/generic(floor)
	var/beauty_with_mess = room.totalbeauty
	TEST_ASSERT_EQUAL(beauty_with_mess, original + mess.beauty, "A normal cleanable failed to score or merged twice.")
	mess.RemoveElement(/datum/element/beauty, mess.beauty)
	TEST_ASSERT_EQUAL(room.totalbeauty, beauty_with_mess - mess.beauty, "Removing the beauty element failed to undo its score.")
	TEST_ASSERT(!HAS_TRAIT_FROM(mess, TRAIT_AREA_SENSITIVE, BEAUTY_ELEMENT_TRAIT), "The initializer registered more than one beauty element.")

/// A split group has two mass classes. Its particles use the actual masks of
/// the original six piles, and a recast must not subdivide any of them.
/datum/unit_test/vinde_split_groups/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/list/pieces = list()
	for(var/i in 1 to 60)
		var/obj/effect/decal/cleanable/litter/pile = allocate(/obj/effect/decal/cleanable/litter, center)
		pile.icon_state = "paper[i % 6 + 1]"
		pieces[pile] = TRUE
	center.launch_wind("vortex", 2, FALSE) // @mod WAS: center.launch_wind("gust", 2, 0, EAST)
	var/list/leaders = list()
	var/list/shapes = list()
	for(var/obj/effect/decal/cleanable/litter/leader in center)
		var/datum/component/wind_flight/flight = leader.GetComponent(/datum/component/wind_flight)
		TEST_ASSERT(flight && !leader.icon_state && flight.shadow, "A split lost its flight or shadow.")
		leaders += leader
		pieces[leader] = TRUE
		for(var/i in 1 to length(flight.passengers))
			var/obj/effect/decal/cleanable/litter/part = flight.passengers[i]
			var/obj/mote = flight.motes[i]
			TEST_ASSERT(part.loc == leader && part.wind_height == leader.wind_height, "A lighter sheet rode inside a heavier base.")
			TEST_ASSERT(mote.icon == part.icon && mote.icon_state == part.icon_state && (mote in leader.vis_contents), "A particle used the wrong torn mask.")
			// @mod ADDITION START
			var/matrix/pose = mote.transform
			TEST_ASSERT(pose.a > 0.99 && pose.e > 0.91 && !pose.c && !pose.f, "An off-center torn mask swung away from its landing anchor.")
			// @mod ADDITION END
			shapes[part.icon] = TRUE
			pieces[part] = TRUE
	TEST_ASSERT(length(shapes) == 12 && length(pieces) == 120, "The two halves did not preserve all six piles.")
	/* // @mod REMOVAL START
	TEST_ASSERT(length(leaders) >= 34 && length(leaders) < length(pieces), "The two lift profiles lost their independent paths.")
	center.launch_wind("gust", 2, 180, WEST)
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	TEST_ASSERT(length(leaders) >= 34 && length(leaders) < 120, "The two lift profiles lost their independent paths.")
	center.launch_wind("draw", 2, FALSE)
	// @mod ADDITION END
	for(var/obj/leader as anything in leaders)
		advance_wind_flight(leader)
	for(var/obj/effect/decal/cleanable/litter/part as anything in pieces)
		TEST_ASSERT(!QDELETED(part) && isturf(part.loc) && !length(part.contents) && !length(part.vis_contents), "A recast lost a torn piece.")
		part.wash(CLEAN_TYPE_LIGHT_DECAL)
		TEST_ASSERT(QDELETED(part), "A torn piece stopped being cleanable.")
	TEST_ASSERT(!(locate(/obj/effect/decal/cleanable/litter) in center), "A recast left extra scraps.")

/// Intact passengers of a delayed pressure wave must stay put when the
/// connection closes. On the next wave every stack splits exactly once.
/datum/unit_test/vinde_split_wave/Run()
	var/turf/open/source = run_loc_floor_bottom_left
	var/turf/open/threshold = get_step(source, EAST)
	var/turf/open/outlet = get_step(threshold, EAST)
	var/list/piles = list()
	for(var/i in 1 to 50)
		piles += allocate(/obj/effect/decal/cleanable/litter, outlet)
	outlet.receive_gust(source, EAST, 0.8, 0.2)
	var/obj/machinery/door/airlock/public/gate = allocate(/obj/machinery/door/airlock/public, threshold)
	for(var/obj/pile as anything in piles)
		advance_wind_flight(pile)
		TEST_ASSERT(pile.loc == outlet && pile.icon_state && !length(pile.contents), "A blocked front split a waiting pile.")
	gate.set_density(FALSE)
	gate.air_update_turf(TRUE, FALSE)
	outlet.receive_gust(source, EAST, 0.8, 0.1)
	for(var/obj/pile as anything in piles)
		advance_wind_flight(pile, 1)
	var/count = 0
	var/packed = 0
	for(var/obj/effect/decal/cleanable/litter/part in outlet.contents.Copy())
		var/datum/component/wind_flight/flight = part.GetComponent(/datum/component/wind_flight)
		TEST_ASSERT(flight && !part.icon_state, "An unobstructed front left an intact pile behind.")
		count++
		packed += length(flight.passengers)
		qdel(flight)
	TEST_ASSERT(count + packed == 100 && packed, "The wave missed or duplicated one of its sheets.") // @mod WAS: TEST_ASSERT(count + packed == 2 * length(piles) && packed, "The wave missed or duplicated one of its sheets.")

/* // @mod REMOVAL START
/// Pressure must reach every pile before they group. Moving or cleaning a
/// member in flight must leave the remaining pieces on the last legal turf.
*/ // @mod REMOVAL END
// @mod ADDITION START
/// A full decorative group uses one loop until the first departure. Hidden
/// decals must never contribute a shadow, passenger or new half.
/datum/unit_test/vinde_flutter/Run()
	var/turf/open/start = run_loc_floor_bottom_left
	var/turf/open/elsewhere = get_step(start, EAST)
	var/obj/effect/decal/cleanable/litter/hidden = allocate(/obj/effect/decal/cleanable/litter, start)
	hidden.invisibility = INVISIBILITY_ABSTRACT
	var/obj/effect/decal/cleanable/litter/scrap/clear = allocate(/obj/effect/decal/cleanable/litter/scrap, start)
	clear.alpha = 0
	var/list/sheets = list()
	for(var/i in 1 to 180)
		sheets += allocate(/obj/effect/decal/cleanable/litter/scrap, start, i % 17)
	start.launch_wind("vortex", 1, FALSE)
	TEST_ASSERT(hidden.icon_state && !hidden.GetComponent(/datum/component/wind_flight), "An invisible pile split or produced a shadow.")
	TEST_ASSERT(clear.loc == start && !clear.GetComponent(/datum/component/wind_flight), "An invisible scrap entered a group.")
	var/obj/leader = sheets[1]
	var/datum/component/wind_flight/flight = leader.GetComponent(/datum/component/wind_flight)
	var/obj/loop = flight?.bundle
	TEST_ASSERT(loop && length(flight.passengers) == 9 && length(flight.motes) == 9, "Full decorative group lost its loop or anchors.")
	TEST_ASSERT((loop in leader.vis_contents) && length(leader.vis_contents) == 2 && (loop.icon_state in icon_states(loop.icon)), "The airborne loop was missing or drawn twice.")
	var/obj/piece = flight.passengers[4]
	var/obj/anchor = flight.motes[4]
	piece.forceMove(elsewhere)
	TEST_ASSERT(!flight.bundle && !(loop in leader.vis_contents) && !(anchor in leader.vis_contents), "Removing a sheet left a duplicate behind.")
	TEST_ASSERT(length(flight.motes) == 8 && length(leader.vis_contents) == 9, "The remaining sheets lost their shadows or individual sprites.")
	for(var/obj/mote as anything in flight.motes)
		TEST_ASSERT(mote in leader.vis_contents, "A surviving sheet failed to unfold.")
	start.launch_wind("draw", 0, FALSE)
	for(var/obj/sheet as anything in sheets)
		advance_wind_flight(sheet)
	for(var/obj/sheet as anything in sheets)
		TEST_ASSERT(isturf(sheet.loc) && !length(sheet.contents) && !length(sheet.vis_contents), "A bundle left a passenger or visual behind.")
	TEST_ASSERT(piece.loc == elsewhere, "A departed passenger returned to its old group.")

/// A moved or deleted sheet cannot leave a ghost particle, swallow the rest
/// of a group or carry it through a teleport.
// @mod ADDITION END
/datum/unit_test/vinde_group_cleanup/Run()
	var/turf/open/start = run_loc_floor_bottom_left
	var/turf/open/elsewhere = get_step(start, EAST)
	var/list/sheets = list() // @mod WAS: var/list/piles = list()
	for(var/i in 1 to 90)
		/* // @mod REMOVAL START
		piles += allocate(/obj/effect/decal/cleanable/litter, start)
	var/old_direction = start.pressure_direction
	var/old_difference = start.pressure_difference
	start.pressure_direction = EAST
	start.pressure_difference = 35
	start.high_pressure_movements()
	start.pressure_direction = old_direction
	start.pressure_difference = old_difference

	// Splitting creates a second set of decals, including sheets inside the leaders.
	allocated |= start.get_all_contents_type(/obj/effect/decal/cleanable/litter)
	for(var/obj/pile as anything in piles)
		TEST_ASSERT_EQUAL(pile.last_high_pressure_movement_air_cycle, SSair.times_fired, "Pressure skipped an original pile.")
	var/obj/first = piles[1]
		*/ // @mod REMOVAL END
		// @mod ADDITION START
		sheets += allocate(/obj/effect/decal/cleanable/litter/scrap, start, i % 17)
	start.apply_draft(EAST, 3)
	var/obj/first = sheets[1]
		// @mod ADDITION END
	var/datum/component/wind_flight/flight = first.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(length(flight?.passengers) >= 4, "The draft did not lift a group.")
	var/obj/removed = flight.passengers[1]
	var/obj/deleted = flight.passengers[2]
	var/obj/carried = flight.passengers[3]
	var/obj/shifted = flight.passengers[4]
	var/obj/visual = flight.motes[1]
	removed.forceMove(elsewhere)
	shifted.abstract_move(elsewhere)
	qdel(deleted)
	TEST_ASSERT(!(visual in first.vis_contents) && !flight.passengers.Find(removed) && !flight.passengers.Find(deleted), "A departed passenger still has a particle.")
	TEST_ASSERT(!flight.passengers.Find(shifted) && length(flight.motes) == length(flight.passengers), "An abstract move left an airborne duplicate.")
	first.forceMove(elsewhere)
	TEST_ASSERT(QDELETED(flight) && carried.loc == start && removed.loc == elsewhere && QDELETED(deleted), "A teleport moved or revived the wrong scraps.")
	var/cleaned = FALSE
	for(var/obj/piece as anything in sheets) // @mod WAS: for(var/obj/piece as anything in piles)
		if(QDELETED(piece))
			continue
		var/datum/component/wind_flight/active = piece.GetComponent(/datum/component/wind_flight)
		if(!cleaned && length(active?.passengers))
			var/obj/survivor = active.passengers[1]
			qdel(piece)
			TEST_ASSERT(!QDELETED(survivor) && survivor.loc == start, "Deleting a leader deleted its passengers.")
			cleaned = TRUE
		else if(active)
			qdel(active)
	TEST_ASSERT(cleaned, "No second group was available to test deletion.")
// @mod ADDITION START

/// LINDA signals every anchored scrap once. The group uses ordinary movement
/// and cannot cross an airlock that closes after launch.
/datum/unit_test/vinde_group_pressure/Run()
	var/turf/open/start = run_loc_floor_bottom_left
	var/turf/open/exit = get_step(start, EAST)
	var/list/sheets = list()
	for(var/i in 1 to 60)
		sheets += allocate(/obj/effect/decal/cleanable/litter/scrap, start, i % 17)
	var/old_direction = start.pressure_direction
	var/old_difference = start.pressure_difference
	start.pressure_direction = EAST
	start.pressure_difference = 35
	start.high_pressure_movements()
	var/obj/first = sheets[1]
	var/datum/component/wind_flight/flight = first.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(length(flight?.passengers), "The pressure cycle missed the group.")
	var/speed = flight.vx
	start.high_pressure_movements()
	start.pressure_direction = old_direction
	start.pressure_difference = old_difference
	TEST_ASSERT(speed > 0 && flight.vx == speed, "Pressure hit the group twice in one cycle.")
	allocate(/obj/machinery/door/airlock/public, exit)
	for(var/obj/piece as anything in sheets)
		TEST_ASSERT_EQUAL(piece.last_high_pressure_movement_air_cycle, SSair.times_fired, "LINDA missed an original decal.")
		advance_wind_flight(piece)
	for(var/obj/piece as anything in sheets)
		TEST_ASSERT(piece.loc == start && !piece.GetComponent(/datum/component/wind_flight), "A returning particle crossed a closed airlock.")
// @mod ADDITION END

/// A real LINDA push should still move ordinary paper, and reach only opted-in anchored decals.
/datum/unit_test/vinde_spacewind/Run()
	var/turf/open/start = run_loc_floor_bottom_left
	var/turf/open/east = get_step(start, EAST)
	var/obj/item/paper/sheet = allocate(/obj/item/paper, start)
	sheet.pixel_x = 0
	var/obj/item/paper/resistant = allocate(/obj/item/paper, start)
	resistant.move_resist = INFINITY
	var/obj/item/pen/pen = allocate(/obj/item/pen, start)
	pen.pressure_resistance = 0
	pen.move_resist = 0
	var/obj/effect/decal/cleanable/litter/scraps = allocate(/obj/effect/decal/cleanable/litter, start)
	scraps.pixel_x = 0
	var/obj/effect/decal/cleanable/dirt/stain = allocate(/obj/effect/decal/cleanable/dirt, start)
	var/old_direction = start.pressure_direction
	var/old_difference = start.pressure_difference
	start.pressure_direction = EAST
	start.pressure_difference = 35
	start.high_pressure_movements()
	var/datum/component/wind_flight/flight = sheet.GetComponent(/datum/component/wind_flight)
	var/velocity = flight?.vx
	/* // @mod REMOVAL START
	var/datum/component/wind_flight/pile_flight = scraps.GetComponent(/datum/component/wind_flight)
	var/pile_velocity = pile_flight?.vx
	*/ // @mod REMOVAL END
	start.high_pressure_movements()
	start.pressure_direction = old_direction
	start.pressure_difference = old_difference
	TEST_ASSERT(flight && velocity > 0 && flight.vx == velocity && sheet.loc == start, "Spacewind skipped the flight or applied two impulses in one air cycle.")
	/* // @mod REMOVAL START
	TEST_ASSERT(scraps.loc == start && pile_flight, "The pile took an immediate step.")
	TEST_ASSERT(pile_velocity > 0 && pile_flight.vx == pile_velocity, "Pressure hit the pile twice in one cycle.")
	var/pieces = 0
	for(var/obj/effect/decal/cleanable/litter/piece in start)
		pieces++
	TEST_ASSERT_EQUAL(pieces, 2, "Pressure should peel exactly one sheet off the pile.")
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	TEST_ASSERT(scraps.loc == start && scraps.GetComponent(/datum/component/wind_flight), "The pile took an immediate step.")
	// @mod ADDITION END
	TEST_ASSERT_EQUAL(pen.loc, east, "Ordinary objects lost their immediate LINDA step.")
	TEST_ASSERT_NULL(resistant.GetComponent(/datum/component/wind_flight), "The flight bypassed movement resistance.")
	advance_wind_flight(sheet)
	advance_wind_flight(scraps)
	TEST_ASSERT_EQUAL(sheet.loc, east, "Spacewind failed to move loose paper.")
	TEST_ASSERT_EQUAL(scraps.loc, east, "Anchored paper litter missed the spacewind signal.")
	TEST_ASSERT_EQUAL(stain.loc, start, "An unrelated anchored decal was moved.")
	sheet.experience_pressure_difference(35, WEST)
	allocate(/obj/machinery/door/airlock/public, start)
	advance_wind_flight(sheet)
	TEST_ASSERT_EQUAL(sheet.loc, east, "The pressure front crossed a door closed after the push.")

/// A single gust breaks up the pile, leaving slower cardboard behind.
/datum/unit_test/vinde_litter/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/obj/effect/decal/cleanable/litter/first = allocate(/obj/effect/decal/cleanable/litter, center)
	var/obj/effect/decal/cleanable/litter/second = allocate(/obj/effect/decal/cleanable/litter, center)
	var/obj/effect/decal/cleanable/litter/cardboard/box = allocate(/obj/effect/decal/cleanable/litter/cardboard, center)
	var/obj/effect/decal/cleanable/dirt/dirt = allocate(/obj/effect/decal/cleanable/dirt, center)
	center.blow_draft(EAST, 2, 0)
	// Snapshot the two newly detached sheets before advancing any of the four flights.
	for(var/obj/effect/decal/cleanable/litter/debris in center.contents.Copy())
		advance_wind_flight(debris)
	TEST_ASSERT(!QDELETED(first) && !QDELETED(second), "Loose litter merged or vanished.")
	TEST_ASSERT_NOTEQUAL(first.loc, second.loc, "The pile moved as a rigid stack.")
	TEST_ASSERT_EQUAL(get_dist(first, center), 1, "A single puff swept a scrap through multiple tiles.")
	TEST_ASSERT_EQUAL(get_dist(second, center), 1, "The second scrap stayed behind.")
	TEST_ASSERT_EQUAL(dirt.loc, center, "A surface stain moved with the litter.")
	TEST_ASSERT_EQUAL(box.loc, center, "A light puff lifted cardboard.")
	TEST_ASSERT(locate(/obj/effect/temp_visual/wind_dust) in center, "Disturbing the pile raised no dust.")
	var/pieces = 0
	for(var/obj/effect/decal/cleanable/litter/piece in range(2, center))
		if(piece == box)
			continue
		pieces++
		TEST_ASSERT_EQUAL(get_dist(piece, center), 1, "A detached sheet moved twice or never left the pile.")
		TEST_ASSERT(!piece.icon_state && piece.pixel_w == 0 && piece.pixel_z == 0, "A sheet did not settle correctly.")
		TEST_ASSERT(piece.transform.a == 1 && piece.transform.e == 1, "The paper stayed folded after landing.")
	TEST_ASSERT_EQUAL(pieces, 4, "Each of the two piles should have split once.")
	first.wash(CLEAN_TYPE_LIGHT_DECAL)
	TEST_ASSERT(QDELETED(first), "Scattered litter cannot be cleaned.")

/* // @mod REMOVAL START
/// A door opening must change the momentum of an already airborne sheet.
/// Moving the sheet by any other means ends the flight.
*/ // @mod REMOVAL END
// @mod ADDITION START
/// Check both the machine's actual gas transfer and the draft downstream of its outlet.
/datum/unit_test/vinde_fan/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/intake = get_step(center, WEST)
	var/turf/open/outlet = get_step(center, EAST)
	var/obj/machinery/ventilation_fan/fan = allocate(/obj/machinery/ventilation_fan, center)
	fan.setDir(EAST)
	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent, get_step(center, NORTH))
	click_wrapper(operator, fan)
	TEST_ASSERT(!fan.switched_on && !fan.atmos_processing, "Clicking a powered fan did not stop it.")
	fan.interact(operator)
	TEST_ASSERT(fan.switched_on && fan.atmos_processing, "Switching the fan back on failed.")
	var/obj/item/paper/sheet = allocate(/obj/item/paper, outlet)
	var/start_in = intake.air.total_moles()
	var/start_out = outlet.air.total_moles()
	fan.process_atmos(0.5)
	TEST_ASSERT(intake.air.total_moles() < start_in && outlet.air.total_moles() > start_out, "The fan did not transfer air.")
	TEST_ASSERT(abs(intake.air.total_moles() + outlet.air.total_moles() - start_in - start_out) < 0.001, "The fan created or lost gas.")
	var/datum/component/wind_flight/flight = sheet.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT_NOTNULL(flight, "The fan did not start a flight.")
	advance_wind_flight(sheet, 3)
	TEST_ASSERT_EQUAL(sheet.loc, get_step(outlet, EAST), "The exhaust failed to move paper.")
	var/obj/item/paper/pinned = allocate(/obj/item/paper, outlet)
	pinned.pixel_x = 0
	fan.process_atmos(0.1)
	advance_wind_flight(pinned, 1)
	var/datum/component/wind_flight/interrupted = pinned.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT_NOTNULL(interrupted, "The second sheet never lifted.")
	var/obj/effect/abstract/wind_shadow/shadow = interrupted.shadow
	pinned.set_anchored(TRUE)
	advance_wind_flight(pinned, 1)
	TEST_ASSERT(pinned.loc == outlet && QDELETED(interrupted) && QDELETED(shadow), "Pinning a moving page left it in flight.")
	operator.base_click_alt(fan)
	TEST_ASSERT_EQUAL(fan.dir, WEST, "Alt-click failed to reverse the fan.")
	TEST_ASSERT(!fan.current, "A reversed fan left its old jet running.")
	fan.process_atmos(0.5)
	TEST_ASSERT_EQUAL(sheet.GetComponent(/datum/component/wind_flight), flight, "Reversal restarted the flight.")
	advance_wind_flight(sheet, 5)
	TEST_ASSERT_EQUAL(sheet.loc, outlet, "The sheet did not follow the reversed intake.")
	fan.set_machine_stat(fan.machine_stat | NOPOWER)
	var/stopped = intake.air.total_moles()
	fan.process_atmos(0.5)
	TEST_ASSERT_EQUAL(intake.air.total_moles(), stopped, "An unpowered fan transferred air.")
	TEST_ASSERT(!fan.atmos_processing, "Power loss left the fan running.")
	fan.set_machine_stat(fan.machine_stat & ~NOPOWER)
	TEST_ASSERT(fan.atmos_processing, "The fan did not resume on power restoration.")
	var/datum/gas_mixture/packet = outlet.remove_air(outlet.air.total_moles() * 0.1)
	var/low_pressure = outlet.air.total_moles()
	fan.process_atmos(0.5)
	var/after_stall = outlet.air.total_moles()
	outlet.assume_air(packet)
	TEST_ASSERT_EQUAL(low_pressure, after_stall, "The fan exceeded its rated pressure rise.")
	TEST_ASSERT(!fan.current, "A stalled fan kept pushing sheets.")
	// The fan is reversed. At low flow the inlet has no suction tile to report its own closure.
	fan.process_atmos(4)
	TEST_ASSERT(fan.current?[intake] && !fan.current[outlet], "Expected a weak exhaust without a suction path.")
	stopped = intake.air.total_moles()
	allocate(/obj/machinery/door/airlock/public, outlet)
	TEST_ASSERT(!GLOB.vinde_currents[intake], "Closing the inlet left a weak exhaust live until the next atmos tick.")
	fan.process_atmos(0.5)
	TEST_ASSERT_EQUAL(intake.air.total_moles(), stopped, "The fan pumped through a closed airlock.")

/// A door opening must change the momentum of an already airborne scrap.
// @mod ADDITION END
/datum/unit_test/vinde_handoff/Run()
	var/turf/open/outlet = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/threshold = get_step(outlet, WEST)
	var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, threshold)
	var/mob/living/carbon/human/consistent/opener = allocate(/mob/living/carbon/human/consistent, get_step(threshold, WEST))
	/* // @mod REMOVAL START
	var/obj/item/paper/sheet = allocate(/obj/item/paper, outlet)
	sheet.pixel_x = 0
	sheet.pixel_y = 0
	allocate(/obj/effect/temp_visual/wind_vortex/column, outlet)
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	var/obj/effect/decal/cleanable/litter/scrap/sheet = allocate(/obj/effect/decal/cleanable/litter/scrap, outlet, 1)
	sheet.mass = 1
	TEST_ASSERT(outlet.cast_wind("vortex", outlet), "The vortex failed to start.")
	// @mod ADDITION END
	var/datum/component/wind_flight/flight = sheet.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT_NOTNULL(flight, "Vortex did not attach a flight to the sheet.") // @mod WAS: TEST_ASSERT_NOTNULL(flight, "The column did not attach a flight to the sheet.")
	flight.process(0.2)
	var/height = flight.height
	var/velocity = flight.vx
	var/obj/effect/abstract/wind_shadow/shadow = flight.shadow
	TEST_ASSERT(height > 0 && sheet.loc == outlet, "The vortex did not lift the sheet over the outlet.") // @mod WAS: TEST_ASSERT(height > 0 && sheet.loc == outlet, "The column did not lift the sheet over the outlet.")
	door.set_density(FALSE)
	door.air_update_turf(TRUE, FALSE)
	door.opening_draft(opener)
	TEST_ASSERT(sheet.GetComponent(/datum/component/wind_flight) == flight && flight.shadow == shadow, "The door replaced the active flight or shadow.")
	/* // @mod REMOVAL START
	TEST_ASSERT(flight.vx > velocity && flight.height == height, "The opening door missed the airborne sheet or reset its height.")
	sheet.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT(QDELETED(flight) && QDELETED(shadow), "A moved sheet kept a stale flight.")
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	TEST_ASSERT(flight.vx > velocity && flight.height == height, "The opening door missed the airborne scrap or reset its height.")

/// The only connected route from the fan outlet turns north through an airlock.
/datum/unit_test/vinde_tunnel/Run()
	var/turf/open/outlet = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 1, run_loc_floor_bottom_left.z)
	var/turf/open/bend = get_step(outlet, EAST)
	var/turf/open/gate = get_step(bend, NORTH)
	var/turf/open/beyond = get_step(gate, NORTH)
	var/obj/machinery/ventilation_fan/fan = allocate(/obj/machinery/ventilation_fan, get_step(outlet, WEST))
	fan.setDir(EAST)
	allocate(/obj/machinery/door/airlock/public, get_step(bend, EAST))
	var/obj/machinery/door/airlock/public/fork = allocate(/obj/machinery/door/airlock/public, get_step(bend, SOUTH))
	var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, gate)
	var/obj/item/paper/page = allocate(/obj/item/paper, beyond)
	fan.process_atmos(0.25)
	TEST_ASSERT(page.loc == beyond && !page.GetComponent(/datum/component/wind_flight), "The fan blew through a closed airlock.")
	door.set_density(FALSE)
	door.air_update_turf(TRUE, FALSE)
	fan.process_atmos(0.25)
	var/datum/component/wind_flight/flight = page.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT_NOTNULL(flight, "The fan failed to send air around a single open bend.")
	flight.process(0.2)
	TEST_ASSERT(page.y > beyond.y || flight.vy < 0, "The outgoing current kept its heading after the bend.")

	// A current can take the same sheet straight out of a vortex and turn it up the passage.
	fan.set_machine_stat(fan.machine_stat | NOPOWER)
	var/obj/effect/decal/cleanable/litter/scrap/sheet = allocate(/obj/effect/decal/cleanable/litter/scrap, outlet, 1)
	sheet.mass = 1
	TEST_ASSERT(outlet.cast_wind("vortex", outlet), "Vortex failed to lift the scrap.")
	var/datum/component/wind_flight/carried = sheet.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT_NOTNULL(carried, "The vortex left the scrap on the ground.")
	carried.phase = 0
	carried.process(0.2)
	var/obj/effect/abstract/wind_shadow/shadow = carried.shadow
	TEST_ASSERT(carried.height > 0, "The sheet did not lift before the fan restarted.")
	fan.set_machine_stat(fan.machine_stat & ~NOPOWER)
	fan.process_atmos(0.25)
	advance_wind_flight(sheet, 5)
	TEST_ASSERT(sheet.y >= gate.y && sheet.x == gate.x, "The current failed to steer a moving scrap around the bend.")
	TEST_ASSERT(sheet.GetComponent(/datum/component/wind_flight) == carried && carried.shadow == shadow, "The bend restarted the flight or shadow.")
	door.set_density(TRUE)
	door.air_update_turf(TRUE, FALSE)
	TEST_ASSERT(!GLOB.vinde_currents[beyond], "Closing the door left a live current beyond the seal.")
	advance_wind_flight(sheet)
	TEST_ASSERT(QDELETED(carried) && QDELETED(shadow), "The scrap never settled after the air stopped.")

	door.set_density(FALSE)
	door.air_update_turf(TRUE, FALSE)
	fork.set_density(FALSE)
	fork.air_update_turf(TRUE, FALSE)
	fan.process_atmos(0.25)
	TEST_ASSERT(fan.current?[outlet] && fan.current[gate], "Opening a second arm cut the airflow to the first.")

/// A fork divides one fan's force. Individual sheets commit to one arm and return under suction.
/datum/unit_test/vinde_junction/Run()
	var/turf/open/outlet = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/junction = get_step(outlet, EAST)
	var/turf/open/upper = get_step(junction, NORTH)
	var/turf/open/lower = get_step(junction, SOUTH)
	var/obj/machinery/ventilation_fan/fan = allocate(/obj/machinery/ventilation_fan, get_step(outlet, WEST))
	fan.setDir(EAST)
	allocate(/obj/machinery/door/airlock/public, get_step(junction, EAST))
	var/obj/machinery/door/airlock/public/gate = allocate(/obj/machinery/door/airlock/public, upper)
	gate.set_density(FALSE)
	gate.air_update_turf(TRUE, FALSE)

	var/list/sheets = list()
	for(var/i in 0 to 16)
		var/obj/effect/decal/cleanable/litter/scrap/sheet = allocate(/obj/effect/decal/cleanable/litter/scrap, outlet, i)
		sheet.mass = 1
		sheet.roll = 0
		sheets += sheet
	fan.process_atmos(0.25)
	var/list/upper_flow = upper.current_for(sheets[1])
	var/list/lower_flow = lower.current_for(sheets[1])
	TEST_ASSERT(upper_flow && lower_flow, "The fan missed one or both arms of the fork.")
	TEST_ASSERT_EQUAL(upper_flow[2], -fan.flow / 2, "The north arm did not receive half the exhaust.")
	TEST_ASSERT_EQUAL(lower_flow[2], fan.flow / 2, "The south arm did not receive half the exhaust.")
	var/northbound = 0
	for(var/obj/effect/decal/cleanable/litter/scrap/sheet as anything in sheets)
		advance_wind_flight(sheet, 7)
		TEST_ASSERT(sheet.x == junction.x && sheet.y != junction.y, "A sheet stalled at the fork or escaped through its wall.")
		if(sheet.y > junction.y)
			northbound++
	TEST_ASSERT(northbound && northbound < length(sheets), "The entire pile chose the same arm.")

	fan.setDir(WEST)
	fan.process_atmos(0.25)
	upper_flow = upper.current_for(sheets[1])
	lower_flow = lower.current_for(sheets[1])
	TEST_ASSERT(upper_flow && upper_flow[2] > 0 && lower_flow && lower_flow[2] < 0, "Reversing the fan did not draw both arms back into the junction.")
	var/moles = outlet.air.total_moles()
	gate.set_density(TRUE)
	gate.air_update_turf(TRUE, TRUE)
	TEST_ASSERT(!GLOB.vinde_currents[upper], "The sealed arm kept its suction.")
	TEST_ASSERT_EQUAL(outlet.air.total_moles(), moles, "Retracing a sealed branch pumped a second gas packet.")
	lower_flow = lower.current_for(sheets[1])
	TEST_ASSERT(lower_flow && lower_flow[2] == -fan.flow, "The open arm lost suction when its neighbor closed.")
	fan.process_atmos(0.25)
	lower_flow = lower.current_for(sheets[1])
	TEST_ASSERT(lower_flow && lower_flow[2] == -fan.flow, "The remaining arm did not recover full suction.")
	fan.set_machine_stat(fan.machine_stat | NOPOWER)
	TEST_ASSERT(!GLOB.vinde_currents[lower] && !GLOB.vinde_currents[junction], "Shutting down left a branch registered.")

/// An open room carries a straight jet. Enclosing a side passage makes a distinct branch.
/datum/unit_test/vinde_side_duct/Run()
	var/turf/open/outlet = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/junction = get_step(outlet, EAST)
	var/turf/open/side = get_step(junction, NORTH)
	var/obj/machinery/ventilation_fan/fan = allocate(/obj/machinery/ventilation_fan, get_step(outlet, WEST))
	fan.setDir(EAST)
	var/obj/item/paper/page = allocate(/obj/item/paper, side)
	fan.process_atmos(0.25)
	TEST_ASSERT(!side.current_for(page) && !page.GetComponent(/datum/component/wind_flight), "A straight jet filled the room sideways.")
	allocate(/obj/machinery/door/airlock/public, get_step(junction, SOUTH))
	allocate(/obj/machinery/door/airlock/public, get_step(side, WEST))
	allocate(/obj/machinery/door/airlock/public, get_step(side, EAST))
	fan.process_atmos(0.25)
	var/list/branch = side.current_for(page)
	TEST_ASSERT(branch && branch[2] == -fan.flow / 2, "A side duct did not receive its share of the through flow.")
	// The exit is another fork. A page near the leading edge can already be
	// in the next arm after one second, so check when it reaches the exit.
	var/turf/open/exit_tile = get_step(side, NORTH)
	for(var/batch in 1 to 5)
		advance_wind_flight(page, 1)
		if(page.loc == exit_tile)
			break
	TEST_ASSERT_EQUAL(page.loc, exit_tile, "The side duct did not carry the page.")

/// A grille passes air, but a sheet starting at the fork must take the clear arm.
/datum/unit_test/vinde_grille/Run()
	var/turf/open/outlet = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/junction = get_step(outlet, EAST)
	var/obj/machinery/ventilation_fan/fan = allocate(/obj/machinery/ventilation_fan, get_step(outlet, WEST))
	fan.setDir(EAST)
	allocate(/obj/machinery/door/airlock/public, get_step(junction, EAST))
	var/obj/machinery/ventilation_fan/grille = allocate(/obj/machinery/ventilation_fan, get_step(junction, NORTH))
	grille.set_machine_stat(grille.machine_stat | NOPOWER)
	var/obj/effect/decal/cleanable/litter/scrap/sheet = allocate(/obj/effect/decal/cleanable/litter/scrap, junction, 0)
	sheet.mass = 1
	fan.process_atmos(0.25)
	TEST_ASSERT(fan.current?[grille.loc], "The grille stopped the air as well as the paper.")
	var/turf/open/north_arm = grille.loc
	var/turf/open/south_arm = get_step(junction, SOUTH)
	for(var/i in 1 to 100)
		allocate(/obj/effect/decal/cleanable/litter/scrap, north_arm, i % 17)
		allocate(/obj/effect/decal/cleanable/litter/scrap, south_arm, i % 17)
	TEST_ASSERT(north_arm.blocks_wind_scrap(sheet) && !south_arm.blocks_wind_scrap(sheet), "A pile blocked an open arm or concealed a grille.")
	advance_wind_flight(sheet, 5)
	TEST_ASSERT_EQUAL(sheet.loc, get_step(junction, SOUTH), "A blocked first choice stranded the scrap at the fork.")
	allocate(/obj/machinery/door/airlock/public, south_arm)
	TEST_ASSERT(south_arm.blocks_wind_scrap(sheet), "A previously open exit missed a new door in a dense pile.")

/// Equal-weight scraps starting together should fan out across the passage after a turn.
/datum/unit_test/vinde_drift/Run()
	var/turf/open/outlet = locate(run_loc_floor_bottom_left.x + 1, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/bend = get_step(outlet, NORTH)
	var/obj/machinery/ventilation_fan/fan = allocate(/obj/machinery/ventilation_fan, get_step(outlet, SOUTH))
	fan.setDir(NORTH)
	allocate(/obj/machinery/door/airlock/public, get_step(bend, NORTH))
	allocate(/obj/machinery/door/airlock/public, get_step(bend, WEST))
	var/list/sheets = list()
	for(var/i in 1 to 7)
		var/obj/effect/decal/cleanable/litter/scrap/sheet = allocate(/obj/effect/decal/cleanable/litter/scrap, outlet, i)
		sheet.mass = 1
		sheet.roll = 0
		sheets += sheet

	fan.process_atmos(0.25)
	var/list/offsets = list()
	for(var/obj/effect/decal/cleanable/litter/scrap/sheet as anything in sheets)
		advance_wind_flight(sheet, 5)
		var/datum/component/wind_flight/flight = sheet.GetComponent(/datum/component/wind_flight)
		TEST_ASSERT_NOTNULL(flight, "A sheet dropped out of the current before rounding the bend.")
		TEST_ASSERT(sheet.x > bend.x && sheet.y == bend.y, "A sheet missed the turn or drifted out of the passage.")
		offsets += flight.offset_y
	var/spread = max(offsets) - min(offsets)
	TEST_ASSERT(spread >= ICON_SIZE_Y / 4, "The fan compressed seven scraps into a [spread] pixel strip.")

/// Opposing outlets share the same tile. Switching or removing one must leave the other live.
/datum/unit_test/vinde_opposition/Run()
	var/turf/open/meeting = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	// Turn two parallel inlets towards each other so neither grille touches the meeting tile.
	var/turf/open/west = get_step(meeting, WEST)
	var/turf/open/east = get_step(meeting, EAST)
	allocate(/obj/machinery/door/airlock/public, get_step(west, NORTH))
	allocate(/obj/machinery/door/airlock/public, get_step(west, WEST))
	allocate(/obj/machinery/door/airlock/public, get_step(east, NORTH))
	allocate(/obj/machinery/door/airlock/public, get_step(east, EAST))
	var/obj/machinery/ventilation_fan/left = allocate(/obj/machinery/ventilation_fan, get_step(west, SOUTH))
	var/obj/machinery/ventilation_fan/right = allocate(/obj/machinery/ventilation_fan, get_step(east, SOUTH))
	left.setDir(NORTH)
	right.setDir(NORTH)
	var/obj/item/paper/page = allocate(/obj/item/paper, meeting)
	left.process_atmos(0.25)
	right.process_atmos(0.25)
	TEST_ASSERT_EQUAL(length(GLOB.vinde_currents[meeting]), 2, "One fan overwrote the opposing outlet.")
	var/datum/component/wind_flight/flight = page.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT_NOTNULL(flight, "Neither fan reached the paper.")
	flight.process(0.2)
	TEST_ASSERT(page.loc == meeting && abs(flight.vx) + abs(flight.vy) < 0.1, "Equal and opposite fans produced drift.")
	qdel(left)
	TEST_ASSERT_EQUAL(length(GLOB.vinde_currents[meeting]), 1, "Removing one fan removed both currents or left a stale one.")
	right.process_atmos(0.25)
	advance_wind_flight(page, 3)
	TEST_ASSERT(page.x < meeting.x, "The remaining fan never took over the paper.")
	right.set_machine_stat(right.machine_stat | NOPOWER)
	TEST_ASSERT(!GLOB.vinde_currents[meeting], "An unpowered fan left a current registered.")
	advance_wind_flight(page)
	TEST_ASSERT(!page.GetComponent(/datum/component/wind_flight), "The sheet kept flying after shutdown.")
	// @mod ADDITION END

/// Every intermediate lean moves continuously from the roots to the tip, without vertical motion.
/datum/unit_test/vinde_pine/Run()
	var/obj/structure/flora/tree/pine/tree = allocate(/obj/structure/flora/tree/pine)
	// The test room is indoors. Exercise the late startup path used outside as well.
	tree.LateInitialize()
	var/height = get_icon_dimensions(tree.icon)["height"]
	for(var/lean in list(-2, -0.25, 0.5, 2))
		var/matrix/pose = tree.wind_lean(lean)
		TEST_ASSERT(abs(pose.c - pose.b * height * 0.4) < 0.001, "The roots drifted.")
		TEST_ASSERT(abs(pose.c + pose.b * height * 0.5 - lean) < 0.001, "The tip snapped to a different offset.")
		TEST_ASSERT(pose.a == 1 && pose.d == 0 && pose.e == 1 && pose.f == 0, "The tree rotated or changed size.")
	tree.bend_in_wind(WEST, 2)
	TEST_ASSERT(!(tree.appearance_flags & PIXEL_SCALE), "Point sampling would snap rows as the tree bends.")
	TEST_ASSERT_EQUAL(tree.transform.b, 0, "A gust left a permanent lean.")
	TEST_ASSERT_EQUAL(tree.icon, initial(tree.icon), "The pine did not settle back to its original sprite.")

/// Both detached pieces reconstruct the original without holes, duplicate pixels or blank scraps.
/datum/unit_test/vinde_scraps/Run()
	var/obj/effect/decal/cleanable/litter/pile = allocate(/obj/effect/decal/cleanable/litter)
	for(var/state in pile.random_icon_states)
		pile.icon_state = state
		var/icon/original = icon(pile.icon, state)
		var/list/parts = pile.split_paper()
		var/icon/base = parts[1]
		var/icon/sheet = parts[2]
		var/base_pixels = 0
		var/sheet_pixels = 0
		for(var/x in 1 to 32)
			for(var/y in 1 to 32)
				var/a = base.GetPixel(x, y)
				var/b = sheet.GetPixel(x, y)
				base_pixels += !!a
				sheet_pixels += !!b
				TEST_ASSERT(!(a && b), "[state] duplicated a pixel at ([x], [y]).")
				TEST_ASSERT_EQUAL(a || b, original.GetPixel(x, y), "[state] lost a pixel at ([x], [y]).")
		TEST_ASSERT(base_pixels && sheet_pixels, "[state] produced an invisible scrap.")

/* // @mod REMOVAL START
/// A column lifts both halves of a pile and restores the original pose on
/// release. It never takes back a sheet that a gust has carried off.
*/ // @mod REMOVAL END
// @mod ADDITION START
/// A manual swirl applies one tangential impulse, respecting the entire corner.
/datum/unit_test/vinde_vortex/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/north = get_step(center, NORTH)
	var/turf/open/corner = get_step(north, EAST)
	var/obj/item/paper/page = allocate(/obj/item/paper, north)
	page.pixel_x = 0
	page.pixel_y = 0
	center.swirl_draft()
	var/datum/component/wind_flight/flight = page.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(flight && flight.vx > 0 && page.loc == north, "A swirl skipped the flight or jumped the sheet.")
	advance_wind_flight(page)
	TEST_ASSERT_EQUAL(page.loc, corner, "The sheet missed the first corner.")
	center.swirl_draft(clockwise = FALSE)
	advance_wind_flight(page)
	TEST_ASSERT_EQUAL(page.loc, north, "Reversing the swirl did not reverse travel.")
	allocate(/obj/machinery/door/airlock/public, corner)
	center.swirl_draft()
	TEST_ASSERT_NULL(page.GetComponent(/datum/component/wind_flight), "The current crossed a closed door.")
	allocate(/obj/effect/decal/cleanable/litter, get_step(center, SOUTH))
	for(var/step in 1 to 8)
		center.swirl_draft()
	var/count = 0
	for(var/obj/effect/decal/cleanable/litter/scrap in range(2, center))
		count++
		scrap.wash(CLEAN_TYPE_LIGHT_DECAL)
		TEST_ASSERT(QDELETED(scrap), "A separated scrap failed to wash away.")
	TEST_ASSERT_EQUAL(count, 2, "Repeated pulses lost or duplicated a sheet.")

/// A freestanding funnel shares the spell's continuous orbit and restores the original pose.
// @mod ADDITION END
/datum/unit_test/vinde_landing/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/obj/effect/decal/cleanable/litter/pile = allocate(/obj/effect/decal/cleanable/litter, center)
	pile.pixel_w = 2
	pile.pixel_z = -3
	var/old_plane = pile.plane
	var/old_layer = pile.layer
	var/obj/effect/temp_visual/wind_vortex/storm = allocate(/obj/effect/temp_visual/wind_vortex, center, FALSE) // @mod WAS: var/obj/effect/temp_visual/wind_vortex/column/storm = allocate(/obj/effect/temp_visual/wind_vortex/column, center)
	var/obj/effect/decal/cleanable/litter/sheet
	for(var/obj/effect/decal/cleanable/litter/piece in center)
		if(piece != pile)
			sheet = piece
	/* // @mod REMOVAL START
	TEST_ASSERT(sheet && sheet.wind_height > pile.wind_height, "The column did not separate a lighter sheet.")
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	TEST_ASSERT(sheet && sheet.wind_height > pile.wind_height, "The orbit did not separate a lighter sheet.")
	TEST_ASSERT(storm.transform.a == -1, "The counterclockwise dust animation was not mirrored.")
	// @mod ADDITION END
	var/datum/component/wind_flight/flight = pile.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(flight && flight.mode == "vortex" && flight.flow < 0, "The paper missed the counterclockwise orbit.") // @mod WAS: TEST_ASSERT(flight && flight.mode == "updraft" && flight.column == storm, "The paper missed the column.")
	var/obj/effect/abstract/wind_shadow/shadow = flight.shadow
	advance_wind_flight(pile, 5)
	/* // @mod REMOVAL START
	advance_wind_flight(sheet, 5)
	*/ // @mod REMOVAL END
	TEST_ASSERT(PLANE_TO_TRUE(pile.plane) == GAME_PLANE && PLANE_TO_TRUE(sheet.plane) == GAME_PLANE && pile.layer == ABOVE_MOB_LAYER, "A flying decal was hidden behind the floor.")
	TEST_ASSERT(shadow.vis_flags & VIS_INHERIT_PLANE, "The sheet and shadow were on different map levels.")
	/* // @mod REMOVAL START
	TEST_ASSERT(flight.height > 0 && flight.shadow == shadow, "The sheet fell out of the column.")
	var/datum/component/wind_flight/carried = sheet.GetComponent(/datum/component/wind_flight)
	carried.catch_wind("gust", center, 0)
	storm.process(0.2)
	storm.process(0.2)
	TEST_ASSERT(!carried.column && carried.mode == "gust", "The column took a sheet back from a competing gust.")
	TEST_ASSERT(flight.column == storm, "The column dropped a sheet within reach.")
	qdel(storm)
	TEST_ASSERT(!flight.column && !flight.mode && flight.height > 0, "Ending the column did not release the airborne sheet.")
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	TEST_ASSERT(flight.height > 0 && flight.shadow == shadow, "The sheet landed between turns.")
	// @mod ADDITION END
	advance_wind_flight(pile)
	advance_wind_flight(sheet)
	/* // @mod REMOVAL START
	TEST_ASSERT(QDELETED(flight) && QDELETED(shadow) && !sheet.GetComponent(/datum/component/wind_flight), "The column left a flight or shadow processing.")
	TEST_ASSERT(pile.pixel_w == 2 && pile.pixel_z == -3, "The flight lost the original offsets.")
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	TEST_ASSERT(QDELETED(flight) && QDELETED(shadow) && !sheet.GetComponent(/datum/component/wind_flight), "The funnel left a flight or shadow processing.")
	TEST_ASSERT(pile.pixel_w == 2 && pile.pixel_z == -3, "The orbit lost the original offsets.")
	// @mod ADDITION END
	TEST_ASSERT(pile.plane == old_plane && pile.layer == old_layer, "The landed decal did not return to the floor plane.")
	TEST_ASSERT(pile.transform.a == 1 && pile.transform.e == 1, "An orbit permanently changed the paper's transform.") // @mod WAS: TEST_ASSERT(pile.transform.a == 1 && pile.transform.e == 1, "The flight permanently changed the paper's transform.")

/* // @mod REMOVAL START
/// A litter decal keeps its custom offsets through a flight. A second impulse
/// can still lift it, and retiring the flight must be visually inert.
*/ // @mod REMOVAL END
// @mod ADDITION START
/// A rebound can still rise. Once the sheet is down, the offset ink on a
/// rotating cutout must not leave a dark ellipse beside it during the skid.
/datum/unit_test/vinde_touchdown/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/north = get_step(center, NORTH)
	var/turf/open/east = get_step(center, EAST)
	allocate(/obj/machinery/door/airlock/public, north)
	allocate(/obj/effect/temp_visual/rift_rampart, east)
	center.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(!center.atmos_adjacent_turfs?[north] && center.atmos_adjacent_turfs?[east], "The fixture needs a sealed edge and a solid obstacle which passes air.")
	var/obj/effect/decal/cleanable/litter/scrap/leader = allocate(/obj/effect/decal/cleanable/litter/scrap, center, 3)
	var/obj/effect/decal/cleanable/litter/scrap/passenger = allocate(/obj/effect/decal/cleanable/litter/scrap, center, 4)
	leader.mass = 1
	leader.roll = 0
	leader.pixel_y = 15
	var/obj/item/paper/page = allocate(/obj/item/paper, center)
	page.pixel_x = 15
	page.pixel_y = 0
	page.pixel_z = -3
	for(var/obj/paper as anything in list(leader, page))
		var/datum/component/wind_flight/flight = paper.AddComponent(/datum/component/wind_flight)
		if(paper == leader)
			flight.gather_scraps(list(passenger))
		var/obj/effect/abstract/wind_shadow/shadow = flight.shadow
		TEST_ASSERT(!shadow.alpha, "Waiting for lift cast a ground shadow.")
		for(var/impact in 1 to 2)
			flight.push_draft(paper == leader ? NORTH : EAST, 3)
			flight.process(0.2)
			TEST_ASSERT(paper.loc == center && (paper == leader ? flight.vy > 0 : flight.vx < 0), "Impact [impact] failed to rebound on the legal floor.")
			TEST_ASSERT(flight.height > 4 && flight.vz > 0 && shadow.alpha > 0, "The collision erased a genuinely rising shadow.")
			flight.process(0.2)
			TEST_ASSERT(flight.vz < 0 && shadow.alpha > 0, "A blocked sheet stayed up or lost its depth while falling.")
			advance_wind_flight(paper, 2)
			TEST_ASSERT(!flight.height && !flight.vz && abs(flight.spin) > 0.1 && !flight.landed, "The fixture missed the spinning ground contact.")
			TEST_ASSERT(!shadow.alpha && flight.shadow == shadow, "A shadow stayed visible through the skid after impact [impact].")
		advance_wind_flight(paper)
		TEST_ASSERT(QDELETED(shadow) && QDELETED(flight) && !length(paper.vis_contents), "A grounded sheet retained a visual child.")
	TEST_ASSERT(page.loc == center && page.pixel_x == 15 && page.pixel_z == -3, "Touchdown lost the item's resting offsets.")
	TEST_ASSERT(passenger.loc == center && !length(leader.contents), "An interrupted group lost its passenger.")

	// Unobstructed low lift uses the same fade, independent of any collision.
	var/datum/component/wind_flight/drift = page.AddComponent(/datum/component/wind_flight)
	drift.push_draft(SOUTH, 1)
	drift.process(0.2)
	TEST_ASSERT(drift.height > 0 && drift.height < 4 && drift.shadow.alpha > 0 && drift.shadow.alpha < 50, "A low flutter missed the contact fade.")
	drift.process(0.2)
	TEST_ASSERT(!drift.height && !drift.shadow.alpha, "Open-floor contact left a shadow.")
	advance_wind_flight(page)

	var/obj/effect/decal/cleanable/litter/scrap/struck = allocate(/obj/effect/decal/cleanable/litter/scrap, center, 3)
	struck.mass = 1
	struck.roll = 0
	struck.pixel_x = 15
	struck.pixel_y = 0
	var/datum/component/wind_flight/gust = struck.AddComponent(/datum/component/wind_flight)
	gust.catch_wind("gust", center, 0, FALSE, FALSE)
	gust.process(0.2)
	TEST_ASSERT(gust.exposed && struck.loc == center && gust.vx < 0 && gust.vz > 0 && gust.shadow.alpha, "Gust failed to rebound with lift at a solid edge.")
	advance_wind_flight(struck, 3)
	TEST_ASSERT(!gust.height && !gust.shadow.alpha && struck.loc == center, "Gust left a ground shadow after rebounding.")
	advance_wind_flight(struck)
	TEST_ASSERT(QDELETED(gust), "The stopped Gust never finished.")

/// The full group must change back to real sheets during the skid. A second
/// impulse can still lift the carrier, and retiring it must be visually inert.
// @mod ADDITION END
/datum/unit_test/vinde_skid/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	allocate(/obj/machinery/door/airlock/public, get_step(center, NORTH))
	center.immediate_calculate_adjacent_turfs()
	/* // @mod REMOVAL START
	var/obj/effect/decal/cleanable/litter/newsprint/sheet = allocate(/obj/effect/decal/cleanable/litter/newsprint, center)
	sheet.pixel_y = -12
	sheet.pixel_w = 2
	sheet.pixel_z = -3
	var/plane = sheet.plane
	var/layer = sheet.layer
	var/datum/component/wind_flight/flight = sheet.AddComponent(/datum/component/wind_flight)
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	var/obj/effect/decal/cleanable/litter/scrap/leader = allocate(/obj/effect/decal/cleanable/litter/scrap, center, 3)
	leader.mass = 1
	leader.pixel_y = -12
	leader.pixel_w = 2
	leader.pixel_z = -3
	var/plane = leader.plane
	var/layer = leader.layer
	var/list/sheets = list()
	for(var/i in 1 to 9)
		var/obj/sheet = allocate(/obj/effect/decal/cleanable/litter/scrap, center, i)
		sheet.pixel_w = -1
		sheet.pixel_z = -2
		sheets += sheet
	var/datum/component/wind_flight/flight = leader.AddComponent(/datum/component/wind_flight)
	flight.gather_scraps(sheets)
	// @mod ADDITION END
	flight.push_draft(NORTH, 3)
	/* // @mod REMOVAL START
	for(var/pass in 1 to 2)
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	advance_wind_flight(leader, 4)
	TEST_ASSERT(flight.bundle && !flight.height && flight.vy > 0, "The bundle did not survive the impact and descent.")
	var/list/anchors = flight.motes
	var/x = leader.pixel_x + leader.pixel_w
	var/y = leader.pixel_y + leader.pixel_z
	TEST_ASSERT(y == -round(flight.offset_y, 1) + 3, "Lift reversed the carrier's custom floor offset.")
	flight.process(0.2)
	TEST_ASSERT(!flight.landed && !flight.passengers && !flight.bundle && !length(leader.contents), "The bundle kept fluttering past the skid.")
	TEST_ASSERT(leader.plane == plane && leader.layer == layer && !flight.shadow.alpha, "Grounded paper stayed in front of the wall.")
	TEST_ASSERT(leader.pixel_w == 2 && leader.pixel_z == -3 && leader.pixel_y - leader.pixel_z == y, "The floor mirrored the airborne shift before cleanup.")
	for(var/i in 1 to length(sheets))
		var/obj/sheet = sheets[i]
		var/obj/mote = anchors[i]
		TEST_ASSERT(sheet.pixel_w == -1 && sheet.pixel_z == -2, "A passenger lost its custom offsets.")
		TEST_ASSERT(sheet.loc == center && sheet.pixel_x + sheet.pixel_w == x + mote.pixel_x && sheet.pixel_y == clamp(y + mote.pixel_y + sheet.pixel_z, -15, 15), "A passenger missed its final legal anchor.")
	flight.catch_wind("opening", center, 0, FALSE, FALSE)
	flight.process(0.2)
	TEST_ASSERT(flight.height && flight.shadow.alpha && PLANE_TO_TRUE(leader.plane) == GAME_PLANE && leader.layer == ABOVE_MOB_LAYER, "A second cast failed to lift the skidding paper.")
	for(var/i in 1 to 12)
		if(flight.landed)
			break
	// @mod ADDITION END
		flight.process(0.2)
	/* // @mod REMOVAL START
		TEST_ASSERT(flight.height && flight.shadow.alpha && PLANE_TO_TRUE(sheet.plane) == GAME_PLANE && sheet.layer == ABOVE_MOB_LAYER, "Push [pass] failed to lift the paper.")
		for(var/i in 1 to 25)
			if(flight.landed)
				break
			flight.process(0.2)
		TEST_ASSERT(flight.landed && sheet.loc == center, "The paper crossed a closed door or never came to rest.")
		TEST_ASSERT(sheet.plane == plane && sheet.layer == layer && !flight.shadow.alpha, "Grounded paper stayed in front of the wall.")
		TEST_ASSERT(sheet.pixel_w == 2 && sheet.pixel_z == -3, "The paper lost its custom offsets.")
		if(pass == 1)
			flight.landed = FALSE
			flight.push_draft(NORTH, 3)
	var/x = sheet.pixel_x
	var/y = sheet.pixel_y
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	TEST_ASSERT(flight.landed && leader.plane == plane && leader.layer == layer, "The last batch still drew the carrier above the floor.")
	x = leader.pixel_x + leader.pixel_w
	y = leader.pixel_y - leader.pixel_z
	var/matrix/pose = leader.transform
	// @mod ADDITION END
	flight.process(0.2)
	/* // @mod REMOVAL START
	TEST_ASSERT(QDELETED(flight) && sheet.pixel_x == x && sheet.pixel_y == y && sheet.pixel_w == 2 && sheet.pixel_z == -3, "Cleanup moved a resting sheet.")
	TEST_ASSERT(sheet.transform.a == 1 && !sheet.transform.b && !length(sheet.vis_contents), "Cleanup left a turn or a shadow behind.")
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	TEST_ASSERT(QDELETED(flight) && leader.pixel_x + leader.pixel_w == x && leader.pixel_y - leader.pixel_z == y && leader.pixel_w == 2 && leader.pixel_z == -3, "Cleanup moved a resting scrap.")
	TEST_ASSERT(leader.transform.a == pose.a && leader.transform.b == pose.b && !length(leader.vis_contents), "Cleanup changed a resting scrap's roll or retained a visual.")
	// @mod ADDITION END

/// Low speed alone does not mean a real page has reached its rest pose.
/// The same turn limit keeps the off-center ink of torn masks from whipping around.
/datum/unit_test/vinde_rest_pose/Run()
	var/turf/open/center = run_loc_floor_bottom_left
	var/obj/item/paper/page = allocate(/obj/item/paper, center)
	page.pixel_y = -12
	page.pixel_z = -3
	var/obj/effect/decal/cleanable/litter/pile = allocate(/obj/effect/decal/cleanable/litter, center)
	var/obj/torn = pile.separate_sheet()
	for(var/obj/sheet as anything in list(page, torn))
		var/datum/component/wind_flight/flight = sheet.AddComponent(/datum/component/wind_flight)
		flight.offset_y = -15
		flight.roll = 2.5
		flight.process(0.2)
		TEST_ASSERT(!flight.landed && flight.roll >= 1.49 && flight.roll < 2.5, "A stalled sheet snapped flat on contact.")
		if(sheet == page)
			TEST_ASSERT(flight.offset_y > -15 && flight.offset_y < 0, "A page crossed most of a tile in its first return batch.")
		else
			TEST_ASSERT(sheet.pixel_y == 15 && !sheet.pixel_z, "A grounded fragment kept its game-plane shift.")
		for(var/i in 1 to 8)
			if(flight.landed)
				break
			flight.process(0.2)
		TEST_ASSERT(flight.landed && sheet.transform.a == 1 && !sheet.transform.b, "The final batch left a residual rotation.")
		if(sheet == page)
			TEST_ASSERT(page.pixel_z == -3 && page.pixel_y == -12, "The final batch missed the original item pivot.")
		flight.process(0.2)
		TEST_ASSERT(QDELETED(flight) && !length(sheet.vis_contents), "The return left a flight active.")

/// Exercise the two directions of a breeze and a door closing between rows.
/datum/unit_test/vinde_breeze/Run()
	var/turf/open/origin = locate(run_loc_floor_bottom_left.x, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/next = get_step(origin, EAST)
	var/turf/open/end = get_step(get_step(get_step(next, EAST), EAST), EAST)
	var/obj/effect/abstract/wind_breeze/source = allocate(/obj/effect/abstract/wind_breeze, origin)
	var/obj/item/paper/first = allocate(/obj/item/paper, origin)
	var/obj/item/paper/second = allocate(/obj/item/paper, next)
	var/obj/item/paper/last = allocate(/obj/item/paper, end)
	source.sweep(FALSE, 2)
	TEST_ASSERT_NULL(first.GetComponent(/datum/component/wind_flight), "The outdoor breeze propagated indoors.")
	var/area/room = origin.loc
	var/was_outdoors = room.outdoors
	room.outdoors = TRUE
	source.sweep(FALSE, 2)
	var/datum/component/wind_flight/front = first.GetComponent(/datum/component/wind_flight)
	var/early = second.GetComponent(/datum/component/wind_flight)
	source.sweep(TRUE, 2)
	var/datum/component/wind_flight/back = last.GetComponent(/datum/component/wind_flight)
	allocate(/obj/machinery/door/airlock/public, next)
	source.advance_front(list(origin), EAST, 2, 0)
	room.outdoors = was_outdoors
	TEST_ASSERT(front && front.vx > 0 && back && back.vx < 0, "Reversing the breeze missed one end of the strip.")
	TEST_ASSERT(!early && !second.GetComponent(/datum/component/wind_flight), "The front arrived early or went through a closed door.")

// @mod ADDITION START
/// A travelling funnel gathers new sheets once, respects recasts and releases at a wall.
/datum/unit_test/vinde_tornado/Run()
	var/turf/open/start = locate(run_loc_floor_bottom_left.x, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/next = get_step(start, EAST)
	var/turf/open/far = get_step(get_step(next, EAST), EAST)
	var/turf/open/stop = get_step(far, EAST)
	allocate(/obj/machinery/door/airlock/public, stop)
	var/obj/item/paper/beyond = allocate(/obj/item/paper, stop)
	var/obj/effect/decal/cleanable/litter/scrap/early = allocate(/obj/effect/decal/cleanable/litter/scrap, next, 3)
	var/obj/effect/decal/cleanable/litter/scrap/late = allocate(/obj/effect/decal/cleanable/litter/scrap, far, 6)
	var/obj/effect/temp_visual/wind_vortex/tornado/storm = allocate(/obj/effect/temp_visual/wind_vortex/tornado, start)
	var/datum/component/wind_flight/carried = early.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(carried && carried.tornado == storm && !late.GetComponent(/datum/component/wind_flight), "The funnel did not respect its pickup radius.")
	advance_wind_flight(early, 1)
	storm.process(0.2)
	TEST_ASSERT(storm.loc == next && carried.age > 0 && carried.focus_x > start.x && carried.focus_x < next.x, "Travel restarted the orbit or jumped its focus.")
	TEST_ASSERT(locate(/obj/effect/temp_visual/wind_dust) in next, "The tornado raised no dust.")
	var/datum/component/wind_flight/caught = late.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(caught && caught.tornado == storm, "The advancing column missed a new sheet.")
	carried.catch_wind("draw", next, 0, FALSE, FALSE)
	for(var/i in 2 to 7)
		advance_wind_flight(late, 1)
		storm.process(0.2)
	TEST_ASSERT(storm.loc == far && !beyond.GetComponent(/datum/component/wind_flight), "The tornado crossed a sealed edge.")
	TEST_ASSERT(!carried.tornado && carried.mode == "draw", "The tornado reclaimed a sheet from a competing cast.")
	TEST_ASSERT(!caught.tornado && !caught.mode && caught.height > 0, "Stopping the funnel did not release the airborne sheet.")
	advance_wind_flight(late)
	TEST_ASSERT(QDELETED(caught), "The released scrap did not settle.")

// @mod ADDITION END
/datum/unit_test/vinde_fog/Run()
	var/turf/open/ground = run_loc_floor_bottom_left
	var/obj/effect/realistic_fog/dense/fog = allocate(/obj/effect/realistic_fog/dense, ground)
	var/obj/effect/temp_visual/wind_dust/dust = allocate(/obj/effect/temp_visual/wind_dust, ground, EAST)
	TEST_ASSERT(fog.alpha >= fog.alpha_lower && fog.alpha <= fog.alpha_upper, "Fog density is out of bounds.")
	TEST_ASSERT(dust.particles.velocity[1] > 0, "Dust is not moving with the wind.")
	TEST_ASSERT("vortex" in icon_states(dust.icon), "The funnel animation is missing.") // @mod ADDITION
	TEST_ASSERT("gust" in icon_states(dust.icon), "The gust animation is missing.")
	TEST_ASSERT_NULL(ground.wind_tint(), "A clean floor changed the original dust palette.")
	var/obj/effect/decal/cleanable/dirt/dust/deposit = allocate(/obj/effect/decal/cleanable/dirt/dust, ground)
	var/obj/effect/temp_visual/wind_dust/tinted = allocate(/obj/effect/temp_visual/wind_dust, ground, EAST)
	var/list/warm = tinted.color
	TEST_ASSERT(islist(warm) && warm[5] > warm[7], "The gust did not pick up the warm dust tint.")
	// BYOND folds the gust's randomized alpha into element 16 of its color matrix.
	TEST_ASSERT(tinted.alpha >= 155 && tinted.alpha <= 215, "Tinting changed the gust's opacity range.")
	var/obj/effect/decal/cleanable/rubble/stone = allocate(/obj/effect/decal/cleanable/rubble, ground)
	/* // @mod REMOVAL START
	var/list/cool = ground.wind_tint()
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	var/obj/effect/temp_visual/wind_vortex/storm = allocate(/obj/effect/temp_visual/wind_vortex, ground)
	var/list/cool = storm.color
	// @mod ADDITION END
	TEST_ASSERT(islist(cool) && cool[7] > cool[5], "Rubble did not override the fine dust with a cooler stone tint.")
	TEST_ASSERT_EQUAL(cool[16], 1, "Tinting the vortex changed its opacity.") // @mod WAS: TEST_ASSERT_EQUAL(cool[16], 1, "The surface tint changed the opacity.")
	qdel(stone)
	qdel(deposit)
	TEST_ASSERT_NULL(ground.wind_tint(), "Cleaning left a stale tint on the tile.")
	ground.apply_draft(EAST, 3)
	TEST_ASSERT_EQUAL(fog.loc, ground, "A draft displaced the fog's anchor.")
	TEST_ASSERT_EQUAL(fog.pixel_w, initial(fog.pixel_w), "Fog did not settle back after the gust.")
	TEST_ASSERT_EQUAL(fog.mouse_opacity, MOUSE_OPACITY_TRANSPARENT, "Fog blocks clicks.")
	// @mod ADDITION START
	var/area/room = ground.loc
	var/list/patches = room.fog_setup()
	TEST_ASSERT(length(patches) && !(fog in patches), "Area fog failed to preserve the mapped patch.")
	TEST_ASSERT_EQUAL(length(room.fog_setup()), 0, "Reapplying area fog duplicated patches.")
	QDEL_LIST(patches)
	TEST_ASSERT(!QDELETED(fog), "Clearing area fog deleted a mapped patch.")
	// @mod ADDITION END

/// Worn sprites use negative layers for their order relative to the body.
/datum/unit_test/vinde_rift_clothes/Run()
	var/obj/effect/abstract/rift_view/window = allocate(/obj/effect/abstract/rift_view)
	var/mob/living/carbon/human/visitor = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	// Simulate a late body rebuild with the clothing already equipped.
	visitor.overlays = list(
		mutable_appearance(icon_state = "uniform", layer = -UNIFORM_LAYER),
		mutable_appearance(icon_state = "underwear", layer = -UNDER_UNIFORM_LAYER),
		mutable_appearance(icon_state = "body", layer = -BODYPARTS_LAYER),
	)
	window.display(visitor.loc)
	var/image/picture = window.overlays[1]
	for(var/image/subject as anything in picture.overlays)
		if(length(subject.overlays) != 3)
			continue
		var/list/order = list()
		for(var/image/part as anything in subject.overlays)
			order += part.icon_state
		if("uniform" in order)
			TEST_ASSERT_EQUAL(jointext(order, ","), "body,underwear,uniform", "The body obscured clothes in the rift.")
			return
	TEST_FAIL("The rift lost the visitor's worn layers.")

/// A window samples the same tile as travel, without exposing remote atoms as click targets.
/datum/unit_test/vinde_rift/proc/layers(obj/effect/abstract/rift_view/window)
	var/image/picture = window.overlays[1]
	return picture.overlays

/datum/unit_test/vinde_rift/Run()
	var/turf/near = run_loc_floor_bottom_left
	var/turf/far = locate(near.x + 3, near.y + 3, near.z)
	var/list/pair = create_portal_pair(near, far, 0, newtype = /obj/effect/portal/wind_rift)
	TEST_ASSERT_EQUAL(length(pair), 2, "The test pair failed to link.")
	var/obj/effect/portal/wind_rift/entry = pair[1]
	var/obj/effect/portal/wind_rift/other = pair[2]
	var/obj/effect/abstract/rift_view/window = entry.window
	TEST_ASSERT(entry.transitioning && other.transitioning && !entry.density && !other.density, "The first opening skipped the widening animation.")
	entry.finish_transition()
	other.finish_transition()
	TEST_ASSERT_EQUAL(entry.get_link_target_turf(), far, "The rift points at the wrong exit.")
	TEST_ASSERT_EQUAL(other.get_link_target_turf(), near, "The return rift points at the wrong exit.")
	TEST_ASSERT(window && (window in entry.vis_contents) && (entry.core in entry.vis_contents) && (entry.edge in entry.vis_contents) && length(entry.vis_contents) == 3, "Only local visuals belong in the rift.")
	TEST_ASSERT((window.vis_flags & VIS_INHERIT_ID) && !length(window.vis_contents), "A remote click target escaped into the rift.")
	var/image/picture = window.overlays[1]
	TEST_ASSERT(picture.blend_mode == BLEND_INSET_OVERLAY && window.icon_state == "rim-mask", "The scene lost its animated silhouette.")
	TEST_ASSERT_EQUAL(entry.light_color, "#62ff98", "A new rift should glow green.") // @mod ADDITION
	TEST_ASSERT(!entry.pixel_x && !entry.pixel_y && entry.transform.c == -48 && entry.transform.f == -22, "Keep placement in the transform so the mask and rim share their origin.")
	entry.set_rift_tint("#ff8833") // @mod ADDITION
	var/obj/effect/abstract/rift_strand/edge = entry.edge
	TEST_ASSERT(!(edge.vis_flags & VIS_INHERIT_ID), "The glow widened the portal's click target.")
	TEST_ASSERT(!(entry.core.vis_flags & VIS_INHERIT_ID) && length(entry.core.overlays), "The streaks should stay on the non-interactive core.")
	TEST_ASSERT(edge.icon_state == "rim" && edge.color == "#ff8833" && entry.light_color == edge.color, "The rim and light did not change together.") // @mod WAS: TEST_ASSERT(edge.icon_state == "rim" && edge.color == entry.light_color, "The rim and light do not match.")
	TEST_ASSERT(!entry.color && !window.color && !(window.appearance_flags & KEEP_APART), "The view inherited the tint or detached from the rim.")
	TEST_ASSERT(!entry.inward && other.inward && entry.core.icon_state == "rim-light", "The two ends lost their direction or highlight.") // @mod WAS: TEST_ASSERT_EQUAL(entry.core.icon_state, "rim-light", "The open rim lost its highlight.")
	var/count = length(layers(window))
	TEST_ASSERT(count >= 9, "The window is missing destination tiles.")
	TEST_ASSERT(!window.display(far), "An unchanged view was rebuilt.")
	var/obj/item/paper/sheet = allocate(/obj/item/paper, near)
	TEST_ASSERT(entry.teleport(sheet) && sheet.loc == far, "The traveler missed the displayed turf.")
	TEST_ASSERT(window.display(far), "The traveler did not appear in the window.")
	TEST_ASSERT_EQUAL(length(layers(window)), count + 1, "The arriving sheet should appear exactly once.")
	sheet.forceMove(get_step(far, NORTH))
	TEST_ASSERT(window.display(far), "Movement within the view failed to refresh the window.")
	for(var/image/layer as anything in layers(window))
		TEST_ASSERT(layer.plane == FLOAT_PLANE && !(layer.appearance_flags & KEEP_APART), "A remote layer escaped the mask.")
		TEST_ASSERT(layer.icon != entry.icon, "A portal appeared recursively in its partner.")
	sheet.invisibility = INVISIBILITY_ABSTRACT
	window.display(far)
	TEST_ASSERT_EQUAL(length(layers(window)), count, "The window revealed a hidden sheet.")
	sheet.invisibility = 0
	ADD_TRAIT(sheet, TRAIT_INVISIBLE_TO_CAMERA, TRAIT_SOURCE_UNIT_TESTS)
	window.display(far)
	TEST_ASSERT_EQUAL(length(layers(window)), count, "The window revealed a camera-hidden sheet.")
	REMOVE_TRAIT(sheet, TRAIT_INVISIBLE_TO_CAMERA, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(other.teleport(sheet) && sheet.loc == near, "Return travel missed the entry.")
	entry.change_width(TRUE)
	TEST_ASSERT(!entry.teleport(sheet) && !entry.density && window.icon_state == "closing-mask" && edge.icon_state == "closing", "The exit and narrowing seam disagree.")
	entry.finish_transition()
	TEST_ASSERT(!entry.teleport(sheet) && window.icon_state == "crack-mask", "A crack allowed passage.")
	entry.change_width(FALSE)
	TEST_ASSERT(!entry.teleport(sheet) && window.icon_state == "opening-mask" && entry.core.icon_state == "opening-light", "The seam opened before it finished widening.")
	entry.finish_transition()
	TEST_ASSERT(entry.density && window.icon_state == "rim-mask", "A widened rift failed to reopen.")
	/* // @mod REMOVAL START
	entry.change_width(TRUE)
	var/finish = entry.transition_timer
	TEST_ASSERT(finish, "Narrowing the seam started no width change.")
	*/ // @mod REMOVAL END
	qdel(entry)
	TEST_ASSERT(QDELETED(other) && QDELETED(window) && QDELETED(edge), "The linked visuals survived deletion of their partner.")
	/* // @mod REMOVAL START
	TEST_ASSERT(!timeleft(finish), "Deleting one mouth left a delayed transition.")
	*/ // @mod REMOVAL END
	// @mod ADDITION START

	// Exercise the map link path separately. A loose crack should never open onto nullspace.
	entry = allocate(/obj/effect/portal/wind_rift, near)
	other = allocate(/obj/effect/portal/wind_rift, far)
	entry.rift_id = "vinde unit test"
	entry.LateInitialize()
	edge = entry.edge
	TEST_ASSERT(!entry.window && !entry.density && edge.icon_state == "crack", "An unmatched crack opened.")
	other.rift_id = entry.rift_id
	other.LateInitialize()
	TEST_ASSERT(entry.window && other.window && entry.linked == other && other.linked == entry, "Mapped rifts failed to pair.")
	entry.finish_transition()
	other.finish_transition()
	TEST_ASSERT(entry.density && other.density, "The linked rifts cannot receive bumps.")
	qdel(other)
	TEST_ASSERT(QDELETED(entry), "The return end did not close its partner.")

/// Mapping either the intake or the exhaust first must give the same pair.
/// A mapped leak starts narrow, with no ordinary opening pulse or travel.
/datum/unit_test/vinde_rift_mapping/Run()
	var/turf/open/near = run_loc_floor_bottom_left
	var/turf/open/far = locate(near.x, near.y + 3, near.z)
	var/obj/item/paper/page = allocate(/obj/item/paper, near)
	for(var/reverse in list(FALSE, TRUE))
		var/obj/effect/portal/wind_rift/entry = allocate(/obj/effect/portal/wind_rift, reverse ? far : near)
		var/obj/effect/portal/wind_rift/other = allocate(/obj/effect/portal/wind_rift, reverse ? near : far)
		var/turf/open/outlet = get_step(entry, EAST)
		entry.rift_id = "mapped rift current"
		other.rift_id = entry.rift_id
		// The second case explicitly reverses the map-position tie break.
		other.inward = reverse
		var/obj/effect/portal/wind_rift/first = reverse ? other : entry
		first.rift_mode = "leak"
		first.LateInitialize()
		TEST_ASSERT(entry.linked == other && other.linked == entry && !entry.inward && other.inward, "Link order reversed the mapped current.")
		TEST_ASSERT(entry.rift_mode == "leak" && other.rift_mode == "leak" && entry.ambient && !other.ambient, "One-sided mode failed to reach the controller.")
		TEST_ASSERT(entry.narrow && other.narrow && !entry.vent_timer && !other.vent_timer && entry.window.icon_state == "crack-mask", "A mapped leak opened on load.")
		TEST_ASSERT(!entry.teleport(page) && !other.teleport(page, TRUE) && page.loc == near, "A narrow rift allowed travel.")
		var/before = outlet.air.total_moles()
		entry.flow_until = world.time
		entry.next_pulse = world.time
		entry.process(0.2)
		TEST_ASSERT(outlet.air.total_moles() == before && entry.rift_mode == "leak", "An ambient seam kept pumping or lost its visual mode.")
		qdel(first)
		TEST_ASSERT(QDELETED(entry) && QDELETED(other), "A mapped partner outlived its pair.")

/// The two mouth edges, packet limit, pressure reserve and paired clock apply
/// even with no visible clients. Force only the deadline, never the transfer.
/datum/unit_test/vinde_rift_exchange/Run()
	var/turf/open/near = run_loc_floor_bottom_left
	var/turf/open/far = locate(near.x, near.y + 3, near.z)
	var/turf/open/outlet = get_step(near, EAST)
	var/turf/open/intake = get_step(far, EAST)
	var/datum/gas_mixture/ambient = SSair.parse_gas_string(OPENTURF_DEFAULT_ATMOS)
	outlet.copy_air(ambient)
	intake.copy_air(ambient)
	near.immediate_calculate_adjacent_turfs()
	far.immediate_calculate_adjacent_turfs()
	var/list/pair = create_portal_pair(near, far, 0, newtype = /obj/effect/portal/wind_rift)
	var/obj/effect/portal/wind_rift/gate = pair[1]
	var/obj/effect/portal/wind_rift/other = pair[2]
	var/obj/item/paper/page = allocate(/obj/item/paper, outlet)
	TEST_ASSERT(other.set_rift_mode("leak") && !gate.vent_timer && !other.vent_timer, "Switching to a crack left an opening pulse armed.")
	gate.finish_transition()
	other.finish_transition()
	var/start = intake.air.return_pressure()
	var/total = intake.air.total_moles() + outlet.air.total_moles()
	gate.process(0.2)
	TEST_ASSERT_EQUAL(intake.air.return_pressure(), start, "A leak fired early.")
	gate.next_pulse = world.time
	gate.process(0.2)
	var/drop = start - intake.air.return_pressure()
	var/datum/component/wind_flight/flight = page.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(drop > 0 && drop <= 0.101 && flight && !flight.vx && flight.vz > 0, "A hairline leak missed its lip, displaced a page or exceeded the packet cap.")
	TEST_ASSERT(gate.next_pulse == world.time + 2.8 SECONDS && (locate(/obj/effect/temp_visual/rift_breath) in outlet), "The leak lost its visual beat.")
	var/after = intake.air.total_moles()
	other.process(0.2)
	gate.process(0.2)
	TEST_ASSERT_EQUAL(intake.air.total_moles(), after, "A pair pumped twice in one interval.")
	qdel(flight)
	TEST_ASSERT(gate.set_rift_mode("steady"), "The steady current was refused.")
	gate.finish_transition()
	other.finish_transition()
	start = intake.air.return_pressure()
	gate.next_pulse = world.time
	gate.process(0.2)
	drop = start - intake.air.return_pressure()
	flight = page.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(drop > 0.3 && drop <= 0.401 && flight?.vx > 0 && gate.next_pulse == world.time + 1 SECONDS, "Steady flow missed the page, cadence or gas cap.")
	TEST_ASSERT(abs(intake.air.total_moles() + outlet.air.total_moles() - total) < 0.001, "A repeated exchange changed the number of moles.")
	qdel(flight)
	for(var/turf/open/lip as anything in list(intake, outlet))
		var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, lip)
		lip.immediate_calculate_adjacent_turfs()
		after = intake.air.total_moles()
		gate.next_pulse = world.time
		gate.process(0.2)
		TEST_ASSERT(intake.air.total_moles() == after && !page.GetComponent(/datum/component/wind_flight), "A blocked mouth transferred air or stirred the other end.")
		door.set_density(FALSE)
		door.air_update_turf(TRUE, FALSE)
		qdel(door)
	outlet.copy_air(ambient)
	intake.remove_air(intake.air.total_moles() * 0.05)
	after = intake.air.total_moles()
	gate.next_pulse = world.time
	gate.process(0.2)
	TEST_ASSERT_EQUAL(intake.air.total_moles(), after, "The outlet accepted flow against excessive backpressure.")
	intake.remove_air(intake.air.total_moles() * 0.3)
	outlet.remove_air(outlet.air.total_moles() * 0.5)
	after = intake.air.total_moles()
	gate.next_pulse = world.time
	gate.process(0.2)
	TEST_ASSERT_EQUAL(intake.air.total_moles(), after, "The current depleted a low-pressure intake.")
	gate.flow_until = world.time
	gate.process(0.2)
	TEST_ASSERT(gate.rift_mode == "normal" && other.rift_mode == "normal" && !gate.next_pulse && gate.density, "A timed current failed to return the open pair to manual control.")
	qdel(gate)
	outlet.copy_air(ambient)
	intake.copy_air(ambient)

/// During a widening, switching either end to a leak or deleting it must
/// disarm the pending exchange and the old travel deadline.
/datum/unit_test/vinde_rift_interrupt/Run()
	var/turf/open/near = run_loc_floor_bottom_left
	var/turf/open/far = locate(near.x, near.y + 3, near.z)
	var/turf/open/intake = get_step(far, EAST)
	var/turf/open/outlet = get_step(near, EAST)
	var/datum/gas_mixture/ambient = SSair.parse_gas_string(OPENTURF_DEFAULT_ATMOS)
	intake.copy_air(ambient)
	outlet.copy_air(ambient)
	near.immediate_calculate_adjacent_turfs()
	far.immediate_calculate_adjacent_turfs()
	var/obj/item/paper/page = allocate(/obj/item/paper, near)
	for(var/reverse in list(FALSE, TRUE))
		var/list/pair = create_portal_pair(near, far, 0, newtype = /obj/effect/portal/wind_rift)
		var/obj/effect/portal/wind_rift/gate = pair[1]
		var/obj/effect/portal/wind_rift/other = pair[2]
		var/obj/effect/portal/wind_rift/control = reverse ? other : gate
		TEST_ASSERT(control.set_rift_mode("unstable"), "One end could not switch the pair.")
		gate.finish_transition()
		other.finish_transition()
		gate.next_pulse = world.time
		gate.process(0.2)
		var/pulse = gate.vent_timer
		var/finish = other.transition_timer
		TEST_ASSERT(pulse && finish && gate.transitioning && other.transitioning && !gate.teleport(page), "The unstable opening failed to gate travel.")
		var/before = intake.air.total_moles()
		control.set_rift_mode("leak")
		gate.vent()
		TEST_ASSERT(!timeleft(pulse) && !timeleft(finish) && intake.air.total_moles() == before, "Interrupted opening retained a stale timer or pumped air.")
		gate.finish_transition()
		other.finish_transition()
		control.set_rift_mode("unstable")
		gate.next_pulse = world.time
		gate.process(0.2)
		if(!reverse)
			gate.vent()
			var/after = intake.air.total_moles()
			gate.vent()
			TEST_ASSERT(after < before && intake.air.total_moles() == after, "The unstable opening skipped or duplicated its packet.")
			gate.finish_transition()
			other.finish_transition()
			TEST_ASSERT(gate.teleport(page) && page.loc == far, "An open unstable seam refused a crossing.")
			page.forceMove(near)
			gate.next_pulse = world.time
			gate.process(0.2)
			TEST_ASSERT(gate.narrow && other.narrow && !gate.teleport(page), "The closing seam still accepted travelers.")
			gate.finish_transition()
			other.finish_transition()
			gate.next_pulse = world.time
			gate.process(0.2)
		pulse = gate.vent_timer
		finish = gate.transition_timer
		qdel(control)
		TEST_ASSERT(QDELETED(gate) && QDELETED(other) && !timeleft(pulse) && !timeleft(finish), "Deleting one mouth left a partner or delayed transition.")
	intake.copy_air(ambient)
	outlet.copy_air(ambient)
	// @mod ADDITION END

/// Supply a camera distance without attaching a client to the unit test room.
/datum/component/wind_flight/test_eye
	/// The test uses this distance in tiles between the camera and the sheet.
	var/distance = 0

/datum/component/wind_flight/test_eye/sample_count(range)
	return ..(distance)

/// Crossing either detail boundary must preserve every physical substep and
/// the endpoint seen by the rift, including the floor shadow.
/datum/unit_test/vinde_detail/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/east = get_step(center, EAST)
	TEST_ASSERT_EQUAL(center.nearest_wind_eye(list()), INFINITY, "An empty room reported a close viewer.")
	TEST_ASSERT_EQUAL(center.nearest_wind_eye(list(east, center)), 0, "The closer of two eyes lost priority.")
	TEST_ASSERT_EQUAL(center.nearest_wind_eye(list(center, east)), 0, "Camera order changed the detail level.")
	TEST_ASSERT_EQUAL(center.nearest_wind_eye(list(east)), 1, "A departing eye kept control of the scene.")
	/* // @mod REMOVAL START
	var/obj/one = allocate(/obj/effect/decal/cleanable/litter/newsprint, east)
	var/obj/two = allocate(/obj/effect/decal/cleanable/litter/newsprint, east)
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	var/obj/effect/decal/cleanable/litter/scrap/one = allocate(/obj/effect/decal/cleanable/litter/scrap, east, 3)
	var/obj/effect/decal/cleanable/litter/scrap/two = allocate(/obj/effect/decal/cleanable/litter/scrap, east, 3)
	two.mass = one.mass
	two.roll = one.roll
	// @mod ADDITION END
	var/datum/component/wind_flight/test_eye/near = one.AddComponent(/datum/component/wind_flight/test_eye)
	var/datum/component/wind_flight/test_eye/moving = two.AddComponent(/datum/component/wind_flight/test_eye)
	/* // @mod REMOVAL START
	moving.seed = near.seed
	near.catch_wind("updraft", center, 0)
	moving.catch_wind("updraft", center, 0)
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	near.catch_wind("vortex", center, 0, FALSE, FALSE)
	moving.catch_wind("vortex", center, 0, FALSE, FALSE)
	// @mod ADDITION END
	var/list/distances = list(1, 5, 6, 5, 4, 8, 14, 15, 14, 12, INFINITY, 2)
	var/list/expected = list(4, 4, 2, 2, 4, 2, 2, 1, 1, 2, 1, 4)
	for(var/i in 1 to length(distances))
		moving.distance = distances[i]
		near.process(0.2)
		moving.process(0.2)
		TEST_ASSERT(near.detail == 4 && moving.detail == expected[i], "Unexpected detail after camera step [i].")
		TEST_ASSERT(one.loc == two.loc && near.offset_x == moving.offset_x && near.offset_y == moving.offset_y && near.height == moving.height && near.roll == moving.roll, "A detail transition changed the flight.")
		TEST_ASSERT(one.pixel_w == two.pixel_w && one.pixel_z == two.pixel_z && one.transform.a == two.transform.a && near.shadow.pixel_z == moving.shadow.pixel_z, "The final displayed poses diverged.")
	/* // @mod REMOVAL START
	near.mode = null
	moving.mode = null
	*/ // @mod REMOVAL END
	advance_wind_flight(one)
	advance_wind_flight(two)
	TEST_ASSERT(QDELETED(near) && QDELETED(moving) && !length(one.vis_contents) && !length(two.vis_contents), "Changing views leaked a flight or shadow.")

/// A burst of environmental sources spreads out, then checks the air path
/// again before touching a newly shielded sheet.
/datum/unit_test/vinde_stagger/Run()
	var/turf/open/start = run_loc_floor_bottom_left
	var/turf/open/middle = get_step(start, EAST)
	var/turf/open/behind = get_step(middle, EAST)
	sleep(4 * world.tick_lag)
	for(var/i in 1 to 11)
		/* // @mod REMOVAL START
		TEST_ASSERT(start.cast_gust(get_step(start, NORTH)), "An environmental cast was dropped.")
	TEST_ASSERT(start.cast_gust(behind), "The last cast was refused on an open path.")
		*/ // @mod REMOVAL END
		// @mod ADDITION START
		TEST_ASSERT(start.cast_wind("vortex", start), "An environmental cast was dropped.")
	TEST_ASSERT(start.cast_wind("vortex", behind), "The last cast was refused on an open path.")
		// @mod ADDITION END
	var/count = 0
	for(var/obj/effect/temp_visual/wind_vortex/column in start) // @mod WAS: for(var/obj/effect/temp_visual/wind_current/gust in start)
		count++
	TEST_ASSERT_EQUAL(count, 3, "The simultaneous launch did not stagger.")
	allocate(/obj/machinery/door/airlock/public, middle)
	var/obj/item/paper/page = allocate(/obj/item/paper, behind)
	sleep(1 SECONDS)
	count = 0
	for(var/obj/effect/temp_visual/wind_vortex/column in start) // @mod WAS: for(var/obj/effect/temp_visual/wind_current/gust in start)
		count++
	/* // @mod REMOVAL START
	TEST_ASSERT_EQUAL(count, 11, "A delayed launch was lost, duplicated or sent through a newly closed door.")
	TEST_ASSERT(!page.GetComponent(/datum/component/wind_flight), "A queued cast crossed a newly closed door.")
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	TEST_ASSERT_EQUAL(count, 11, "A delayed launch was lost or duplicated.")
	TEST_ASSERT(!(locate(/obj/effect/temp_visual/wind_vortex) in behind) && !page.GetComponent(/datum/component/wind_flight), "A queued cast crossed a newly closed door.")
	// @mod ADDITION END

/// Snapshots taken 48 fixed steps into the original prototype with a 0.85-mass sheet.
/datum/unit_test/vinde_motion/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/east = get_step(center, EAST)
	/* // @mod REMOVAL START
	var/obj/sheet = allocate(/obj/effect/decal/cleanable/litter/newsprint, east)
	var/datum/component/wind_flight/flight = sheet.AddComponent(/datum/component/wind_flight)
	flight.mass = 0.85
	flight.seed = 3
	flight.catch_wind("gust", center, 0)
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	var/list/reference = list(
		"opening" = list(25.053, 0.677, 8.658, 2.255),
		"draw" = list(-21.102, 0, 18.353, 1.6),
		"gust" = list(27.122, 6.444, 7.103, 2.173),
		"vortex" = list(-6.742, 6.827, 15.074, 0.933),
	)
	for(var/mode in reference)
		var/obj/effect/decal/cleanable/litter/scrap/sheet = allocate(/obj/effect/decal/cleanable/litter/scrap, east, 3)
		sheet.mass = 0.85
		sheet.roll = 0
		var/datum/component/wind_flight/flight = sheet.AddComponent(/datum/component/wind_flight)
		flight.catch_wind(mode, center, 0, FALSE, FALSE)
		flight.phase = 0
		flight.process(0.2)
		flight.process(0.2)
		var/list/sample = reference[mode]
		var/dx = (sheet.x - east.x) * 32 + flight.offset_x
		var/dy = (east.y - sheet.y) * 32 + flight.offset_y
		TEST_ASSERT(abs(dx - sample[1]) < 0.1 && abs(dy - sample[2]) < 0.1, "[mode] drifted to [dx], [dy] after 0.4s.")
		TEST_ASSERT(abs(flight.height - sample[3]) < 0.1 && abs(flight.roll - sample[4]) < 0.02, "[mode] lost the prototype's height or spin.")
		var/obj/effect/abstract/wind_shadow/shadow = flight.shadow
		TEST_ASSERT(shadow && isnull(shadow.loc) && (shadow in sheet.vis_contents), "The shadow became a separate world object.")
		TEST_ASSERT(shadow.alpha < 92 && abs(shadow.pixel_z + flight.height) < 1 && (shadow.appearance_flags & RESET_TRANSFORM), "The shadow rose or rotated with the paper.")
		advance_wind_flight(sheet)
		TEST_ASSERT(QDELETED(flight) && QDELETED(shadow), "[mode] failed to retire the flight and its shadow.")
		TEST_ASSERT(!QDELETED(sheet) && isturf(sheet.loc) && !sheet.pixel_z && !sheet.pixel_w && !length(sheet.vis_contents), "The scrap did not settle as a cleanable decal.")
		qdel(sheet)

/// The world should receive one real, conservative pulse and a new cast should
/// take over the existing flight without cancelling its height or velocity.
/datum/unit_test/vinde_opening/Run()
	var/turf/open/near = locate(run_loc_floor_bottom_left.x + 1, run_loc_floor_bottom_left.y + 1, run_loc_floor_bottom_left.z)
	var/turf/open/far = locate(near.x, near.y + 3, near.z)
	var/turf/open/outlet = get_step(near, EAST)
	var/turf/open/intake = get_step(far, EAST)
	var/obj/effect/decal/cleanable/litter/scrap/sheet = allocate(/obj/effect/decal/cleanable/litter/scrap, outlet, 2)
	var/list/pair = create_portal_pair(near, far, 0, newtype = /obj/effect/portal/wind_rift)
	var/obj/effect/portal/wind_rift/rift = pair[1]
	var/before_in = intake.air.total_moles()
	var/before_out = outlet.air.total_moles()
	rift.vent()
	rift.finish_transition()
	var/datum/component/wind_flight/flight = sheet.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(flight && flight.vx > 0 && flight.vz > 0, "Widening the rift failed to lift a scrap.")
	TEST_ASSERT(outlet.air.total_moles() > before_out && intake.air.total_moles() < before_in, "No air crossed the rift.")
	TEST_ASSERT(abs(intake.air.total_moles() + outlet.air.total_moles() - before_in - before_out) < 0.001, "The rift created or lost air.")
	var/after = outlet.air.total_moles()
	rift.vent()
	TEST_ASSERT_EQUAL(outlet.air.total_moles(), after, "An open rift pumped twice.")
	// @mod ADDITION END
	flight.process(0.2)
	// @mod ADDITION START
	var/altitude = flight.height
	TEST_ASSERT(near.cast_wind("vortex", outlet), "Vortex failed to form.")
	TEST_ASSERT(flight == sheet.GetComponent(/datum/component/wind_flight) && flight.height == altitude && flight.mode == "vortex", "Retargeting reset the flight.")
	var/obj/effect/abstract/wind_shadow/shadow = flight.shadow
	sheet.forceMove(far)
	TEST_ASSERT(QDELETED(flight) && QDELETED(shadow), "A moved decal kept a stale flight.")
	qdel(rift)

/// Check the aimed actions, actual door boundaries, fragment conservation and pickup.
/datum/unit_test/vinde_powers/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/west = get_step(center, WEST)
	var/turf/open/east = get_step(center, EAST)
	var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, center)
	var/obj/item/paper/page = allocate(/obj/item/paper, east)
	TEST_ASSERT(!west.cast_wind("gust", east) && !page.GetComponent(/datum/component/wind_flight), "A closed door let a gust through.")
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, west)
	door.open(opener = user)
	TEST_ASSERT(west.wind_path_to(east) && (east in view(7, user)), "The open airlock must pass both air and sight.")
	page.forceMove(east)
	var/obj/effect/decal/cleanable/litter/pile = allocate(/obj/effect/decal/cleanable/litter, west)
	var/obj/item/wind_focus/focus = allocate(/obj/item/wind_focus, west)
	user.put_in_hands(focus)
	var/datum/action/cooldown/wind/gust/gust = locate() in user.actions
	var/datum/action/cooldown/wind/draw/draw = locate() in user.actions
	var/datum/action/cooldown/wind/vortex/vortex = locate() in user.actions
	TEST_ASSERT(gust && draw && vortex && length(focus.actions) == 6, "The focus didn't grant all six actions.")
	TEST_ASSERT(gust.Activate(east), "Gust failed on an open path.")
	var/datum/component/wind_flight/flight = page.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(flight && !flight.exposed, "The front instantly struck a distant page.")
	// @mod ADDITION END
	flight.process(0.2)
	/* // @mod REMOVAL START
	var/dx = (sheet.x - east.x) * 32 + flight.offset_x
	var/dy = (east.y - sheet.y) * 32 + flight.offset_y
	TEST_ASSERT(abs(dx - 27.122) < 0.1 && abs(dy - 6.444) < 0.1, "The gust drifted to [dx], [dy] after 0.4s.")
	TEST_ASSERT(abs(flight.height - 7.103) < 0.1 && abs(flight.roll - 2.173) < 0.02, "The gust lost the prototype's height or spin.")
	var/obj/effect/abstract/wind_shadow/shadow = flight.shadow
	TEST_ASSERT(shadow && isnull(shadow.loc) && (shadow in sheet.vis_contents), "The shadow became a separate world object.")
	TEST_ASSERT(shadow.alpha < 92 && abs(shadow.pixel_z + flight.height) < 1 && (shadow.appearance_flags & RESET_TRANSFORM), "The shadow rose or rotated with the paper.")
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	TEST_ASSERT(!flight.exposed, "The front travelled faster than the streaks.")
	flight.process(0.2)
	TEST_ASSERT(flight.exposed && flight.height > 0, "The front missed a loose sheet.")
	TEST_ASSERT(!pile.icon_state && draw.Activate(center), "Draw failed or the pile remained intact.")
	var/count = 0
	for(var/obj/effect/decal/cleanable/litter/piece in west)
		count++
	TEST_ASSERT_EQUAL(count, 2, "A repeated cast duplicated or lost a fragment.")
	var/obj/item/storage/box/box = allocate(/obj/item/storage/box, east)
	page.forceMove(box)
	TEST_ASSERT(QDELETED(flight) && !page.pixel_w && !page.pixel_z && page.layer == initial(page.layer), "Storing airborne paper left it in flight.")
	TEST_ASSERT(vortex.Activate(center) && page.loc == box, "The vortex reached into a container.")

/// A crosswind should carry a sheet into a solid edge once, then let it fall.
/datum/unit_test/vinde_wall_stop/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/east = get_step(center, EAST)
	var/turf/open/south = get_step(center, SOUTH)
	var/obj/effect/temp_visual/rift_rampart/blocker = allocate(/obj/effect/temp_visual/rift_rampart, east)
	center.immediate_calculate_adjacent_turfs()
	var/obj/effect/decal/cleanable/litter/scrap/sheet = allocate(/obj/effect/decal/cleanable/litter/scrap, center, 3)
	sheet.mass = 1
	sheet.pixel_x = 15
	var/obj/effect/temp_visual/wind_vortex/column/wall/wall = south.cast_wind("wall", center)
	var/datum/component/wind_flight/flight = sheet.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(wall?.dir == EAST && flight?.tornado == wall, "The initial crosswind failed to catch a sheet at the edge.")
	flight.process(0.2)
	TEST_ASSERT(!flight.tornado && !flight.mode && !wall.riders[flight] && flight.vx < 0 && sheet.loc == center, "Wind Wall pinned a rider to the end of its lane.")
	for(var/i in 1 to 10)
		advance_wind_flight(sheet, 1)
		wall.process(0.2)
		TEST_ASSERT(!length(wall.riders), "The crosswind kept lifting a sheet against a closed edge.")
	TEST_ASSERT(QDELETED(flight) && !length(sheet.vis_contents) && sheet.loc == center, "The released rider never settled.")
	qdel(blocker)
	wall.process(0.2)
	wall.process(0.2)
	flight = sheet.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(flight?.tornado == wall, "Wind Wall failed to catch a sheet after its lane reopened.")
	advance_wind_flight(sheet, 2)
	TEST_ASSERT(sheet.loc == east, "The reacquired sheet did not travel through the reopened lane.")
	qdel(wall)
	// @mod ADDITION END
	advance_wind_flight(sheet)
/* // @mod REMOVAL START
	TEST_ASSERT(QDELETED(flight) && QDELETED(shadow), "The gust failed to retire the flight and its shadow.")
	TEST_ASSERT(!QDELETED(sheet) && isturf(sheet.loc) && !sheet.pixel_z && !sheet.pixel_w && !length(sheet.vis_contents), "The sheet did not settle as a cleanable decal.")
*/ // @mod REMOVAL END
// @mod ADDITION START

/// A closing door clips the two downstream sections. The two upstream
/// sections keep catching newcomers until the caster lets go.
/datum/unit_test/vinde_wall/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/east = get_step(center, EAST)
	var/turf/open/west = get_step(center, WEST)
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, get_step(center, SOUTH))
	var/obj/item/wind_focus/focus = allocate(/obj/item/wind_focus, user.loc)
	user.put_in_hands(focus)
	var/datum/action/cooldown/wind/wall/action = locate() in user.actions
	var/obj/item/paper/page = allocate(/obj/item/paper, center)
	var/obj/item/paper/outside = allocate(/obj/item/paper, get_step(center, NORTH))
	TEST_ASSERT(action?.Trigger(user) && !action.InterceptClickOn(user, null, user.loc) && !action.next_use_time, "Wind Wall accepted an aim without a direction or charged for it.")
	TEST_ASSERT(action.InterceptClickOn(user, null, center), "Wind Wall failed on a clear strip.")
	var/obj/effect/temp_visual/wind_vortex/column/wall/wall = action.current
	TEST_ASSERT(wall?.dir == EAST && length(wall.overlays) == 4 && user.click_intercept == action, "The wall did not span five tiles to the right.")
	var/datum/component/wind_flight/flight = page.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(flight?.mode == "wall" && !outside.GetComponent(/datum/component/wind_flight), "A crosswind missed its lane.")
	flight.process(0.2)
	TEST_ASSERT(flight.vx > 0 && flight.height > 0, "A crosswind had no lateral lift.")
	allocate(/obj/machinery/door/airlock/public, east)
	var/obj/item/paper/behind = allocate(/obj/item/paper, get_step(east, EAST))
	var/obj/item/paper/late = allocate(/obj/item/paper, west)
	wall.process(0.2)
	wall.process(0.2)
	TEST_ASSERT(length(wall.overlays) == 2 && !behind.GetComponent(/datum/component/wind_flight), "The wall reached through a closed airlock.")
	TEST_ASSERT(late.GetComponent(/datum/component/wind_flight), "The wall missed a newcomer on the open side.")
	user.dropItemToGround(focus)
	TEST_ASSERT(QDELETED(wall) && !action.owner && !action.current && !user.click_intercept && !flight.tornado && !flight.mode, "Dropping the focus left a crosswind active.")
	user.put_in_hands(focus)
	TEST_ASSERT(!action.IsAvailable() && action.next_use_time == world.time + action.cooldown_time, "Re-equipping the focus skipped the wall cooldown.")

/// The primer keeps the cooldown across lessons. Loose sheets finish falling
/// independently, but a page taken by another cast keeps its new trajectory.
/datum/unit_test/vinde_updraft/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/east = get_step(center, EAST)
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, get_step(center, WEST))
	var/obj/item/rift_primer/book = allocate(/obj/item/rift_primer, user.loc)
	user.put_in_hands(book)
	var/datum/action/cooldown/wind/updraft/action = locate() in user.actions
	var/obj/item/paper/page = allocate(/obj/item/paper, center)
	var/obj/effect/decal/cleanable/litter/scrap/sheet = allocate(/obj/effect/decal/cleanable/litter/scrap, east, 2)
	TEST_ASSERT(action?.Trigger(user) && action.InterceptClickOn(user, null, center), "The wind lesson failed to raise a column.")
	var/obj/effect/temp_visual/wind_vortex/column/column = action.current
	var/datum/component/wind_flight/held = sheet.GetComponent(/datum/component/wind_flight)
	var/datum/component/wind_flight/taken = page.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(held?.tornado == column && taken?.tornado == column, "Updraft missed a sheet in its footprint.")
	for(var/i in 1 to 10)
		held.process(0.2)
		taken.process(0.2)
		column.process(0.2)
	TEST_ASSERT(held.height > 20 && taken.height > 20 && held.mode == "updraft", "Sheets did not stay suspended.")
	TEST_ASSERT(held.shadow.alpha && taken.shadow.alpha, "Suspended cutouts and items lost their depth cues.")
	taken.catch_wind("draw", center, 0, FALSE, FALSE)
	column.process(0.2)
	column.process(0.2)
	TEST_ASSERT(!taken.tornado && taken.mode == "draw", "A later pulse reclaimed a sheet from Draw.")
	book.attune("Earth")
	TEST_ASSERT(QDELETED(column) && QDELETED(action) && !held.mode && held.height > 0 && !user.click_intercept, "Turning the page failed to release the column.")
	book.attune("Wind")
	action = locate() in user.actions
	TEST_ASSERT(action && !action.IsAvailable() && !action.Activate(center), "Reopening the wind lesson bypassed the cooldown.")
	advance_wind_flight(sheet)
	TEST_ASSERT(QDELETED(held) && !length(sheet.vis_contents) && isturf(sheet.loc), "A released sheet failed to settle.")

/// Steering changes a single traveller's next leg, never its lifetime or ownership.
/datum/unit_test/vinde_tempest/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/east = get_step(center, EAST)
	var/turf/open/north = get_step(east, NORTH)
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, center)
	var/obj/item/wind_focus/focus = allocate(/obj/item/wind_focus, center)
	user.put_in_hands(focus)
	var/datum/action/cooldown/wind/tempest/action = locate() in user.actions
	TEST_ASSERT(action?.Trigger(user) && action.InterceptClickOn(user, null, get_step(east, EAST)), "The traveller failed to start.")
	var/obj/effect/temp_visual/wind_vortex/tornado/tempest/storm = action.current
	storm.process(0.2)
	TEST_ASSERT(storm.loc == east && action.InterceptClickOn(user, null, north) && action.current == storm && storm.beat == 1, "Steering replaced the traveller or reset its clock.")
	storm.process(0.2)
	storm.process(0.2)
	TEST_ASSERT(storm.loc == north, "The traveller missed its new heading.")
	allocate(/obj/machinery/door/airlock/public, east)
	TEST_ASSERT(!action.InterceptClickOn(user, null, east) && action.current == storm, "The eye accepted a sealed destination.")
	storm.process(0.2)
	storm.process(0.2)
	TEST_ASSERT(storm.loc == north && !storm.drift_x && !storm.drift_y, "The traveller overshot its waypoint.")
	TEST_ASSERT(action.Trigger(user) && !user.click_intercept && QDELETED(storm) && !action.IsAvailable(), "Clicking the action again failed to release the traveller.")
	var/datum/action/cooldown/wind/updraft/lift = locate() in user.actions
	TEST_ASSERT(lift.Activate(center), "Unable to start a second technique.")
	var/obj/effect/temp_visual/wind_vortex/column/column = lift.current
	ADD_TRAIT(user, TRAIT_INCAPACITATED, TRAIT_SOURCE_UNIT_TESTS)
	column.process(0.2)
	REMOVE_TRAIT(user, TRAIT_INCAPACITATED, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(QDELETED(column) && !lift.current && !lift.IsAvailable(), "Incapacitation left a maintained action active.")

/// Run the full clearing together, including the five centered paper cutouts.
/datum/unit_test/vinde_scatter/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	new /obj/effect/spawner/wind_scraps(center)
	var/list/sheets = list()
	var/list/sprites = list()
	for(var/obj/effect/decal/cleanable/litter/scrap/piece in range(2, center))
		sheets += piece
		sprites |= piece.icon_state
		TEST_ASSERT(abs(piece.pixel_x) <= 16 && abs(piece.pixel_y) <= 16, "A scrap was assigned to the wrong turf.")
	TEST_ASSERT_EQUAL(length(sheets), 17, "The clearing lost some of its paper.")
	TEST_ASSERT_EQUAL(length(sprites), 5, "The clearing should contain all five shapes.")
	center.cast_wind("vortex", center)
	for(var/obj/effect/decal/cleanable/litter/scrap/piece as anything in sheets)
		var/datum/component/wind_flight/flight = piece.GetComponent(/datum/component/wind_flight)
		TEST_ASSERT_NOTNULL(flight, "The vortex missed a sheet.")
		for(var/i in 1 to 25)
			if(QDELETED(flight))
				break
			flight.process(0.2)
			TEST_ASSERT(abs(piece.transform.a) <= 1.01 && abs(piece.transform.b) <= 1.01 && abs(piece.transform.d) <= 1.01 && abs(piece.transform.e) <= 1.01, "A sheet exceeded its original scale.")
		TEST_ASSERT(QDELETED(flight) && !QDELETED(piece) && isturf(piece.loc), "A piece didn't resettle.")

/// Actions belong to the held primer. Changing pages must retire the old action.
/// Keep costs and cooldowns off failed invocations.
/datum/unit_test/vinde_primer
	normal_floor_required = TRUE

/datum/unit_test/vinde_primer/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/east = get_step(center, EAST)
	// The normal-floor fixture queues its air links. These tests cast before the atmos tick.
	east.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(center.wind_path_to(east), "Test floor is missing its air connection.")
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, center)
	var/obj/item/rift_primer/book = allocate(/obj/item/rift_primer, center)
	user.put_in_hands(book)
	var/datum/action/cooldown/wind/gust/gust = locate() in user.actions
	TEST_ASSERT(gust && length(book.actions) == 6, "A new primer should teach all six wind techniques.")
	book.attune("Telekinesis")
	var/datum/action/cooldown/rift_art/guide/guide = locate() in user.actions
	TEST_ASSERT(QDELETED(gust) && guide && length(book.actions) == 1, "Switching disciplines left the wrong actions granted.")
	var/obj/item/paper/page = allocate(/obj/item/paper, get_step(east, EAST))
	page.anchored = TRUE
	TEST_ASSERT(!guide.Activate(page) && !guide.Activate(book), "Guide could move a fixed or carried item.")
	page.anchored = FALSE
	TEST_ASSERT(guide.Activate(page) && page.loc == east, "Guide skipped the first step.")
	sleep(0.8 SECONDS)
	TEST_ASSERT(page.loc == center && !page.GetComponent(/datum/component/rift_guide), "Guide failed to release the page at the reader.")
	book.attune("Earth")
	var/datum/action/cooldown/rift_art/stone/raise = locate() in user.actions
	TEST_ASSERT(!raise.Activate(east), "Rampart made stone out of thin air.")
	var/obj/item/stack/sheet/mineral/sandstone/stone = allocate(/obj/item/stack/sheet/mineral/sandstone, center, 2)
	user.put_in_hands(stone)
	TEST_ASSERT(!raise.Activate(center) && stone.amount == 2, "An occupied target cost a sheet.")
	TEST_ASSERT(raise.Activate(east), "Rampart refused a clear floor.")
	TEST_ASSERT(stone.amount == 1 && east.is_blocked_turf(), "Rampart should raise one sheet into a barrier.")
	user.dropItemToGround(book)
	TEST_ASSERT(!raise.owner, "Dropping the book left its action granted.")

/// Guide must keep real item movement, including pickups and obstacles during a glide.
/datum/unit_test/vinde_guide
	normal_floor_required = TRUE

/datum/unit_test/vinde_guide/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/near = get_step(center, EAST)
	var/turf/open/middle = get_step(near, EAST)
	var/turf/open/third = get_step(middle, EAST)
	var/turf/open/far = get_step(third, EAST)
	for(var/turf/open/ground in block(center, far))
		ground.immediate_calculate_adjacent_turfs()
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, center)
	var/obj/item/rift_primer/book = allocate(/obj/item/rift_primer, center)
	user.put_in_hands(book)
	book.attune("Telekinesis")
	var/datum/action/cooldown/rift_art/guide/guide = locate() in user.actions
	var/obj/item/stock_parts/power_store/cell/cell = allocate(/obj/item/stock_parts/power_store/cell, far)
	cell.set_glide_size(11)
	cell.alpha = 0
	TEST_ASSERT(!guide.Activate(cell), "Guide located a fully transparent item.")
	cell.alpha = 255
	cell.invisibility = INVISIBILITY_ABSTRACT
	TEST_ASSERT(!guide.Activate(cell), "Guide located an invisible item.")
	cell.invisibility = 0
	cell.vis_flags |= VIS_HIDE
	TEST_ASSERT(!guide.Activate(cell) && !guide.next_use_time, "Guide revealed a hidden item or spent cooldown.")
	cell.vis_flags &= ~VIS_HIDE
	var/obj/effect/temp_visual/rift_rampart/wall = allocate(/obj/effect/temp_visual/rift_rampart, third)
	TEST_ASSERT(!guide.Activate(cell) && cell.loc == far && cell.glide_size == 11, "Guide bypassed normal collision or changed a blocked item's glide.")
	qdel(wall)
	TEST_ASSERT(guide.Trigger(user) && guide.InterceptClickOn(user, null, cell) && cell.loc == third, "The click did not advance exactly one step.")
	var/datum/component/rift_guide/pull = cell.GetComponent(/datum/component/rift_guide)
	var/obj/effect/temp_visual/rift_stream/guide/beam = pull?.beam
	TEST_ASSERT(beam && !guide.IsAvailable(), "Guide failed to attach a tether and start its cooldown.")
	guide.ResetCooldown()
	TEST_ASSERT(!guide.Activate(cell) && cell.GetComponent(/datum/component/rift_guide) == pull, "Two concurrent pulls shared the same item.")
	sleep(1.2 SECONDS)
	TEST_ASSERT(cell.loc == near && cell.glide_size == 11 && QDELETED(pull) && QDELETED(beam), "Guide must stop after three steps and restore the original speed.")
	cell.forceMove(far)
	TEST_ASSERT(guide.Activate(cell), "Unable to test an interrupted glide.")
	user.put_in_hands(cell)
	TEST_ASSERT(cell.loc == user && !cell.GetComponent(/datum/component/rift_guide) && cell.glide_size == 11, "Picking up the cell left the tether or changed its speed.")
	user.dropItemToGround(cell)
	cell.forceMove(far)
	guide.ResetCooldown()
	TEST_ASSERT(guide.Activate(cell), "Unable to test a page change during Guide.")
	book.attune("Water")
	TEST_ASSERT(!cell.GetComponent(/datum/component/rift_guide) && cell.glide_size == 11, "A turned page left an active glide.")
	book.attune("Telekinesis")
	guide = locate() in user.actions
	guide.ResetCooldown()
	cell.forceMove(far)
	TEST_ASSERT(guide.Activate(cell), "Unable to test a door closing during Guide.")
	allocate(/obj/machinery/door/airlock/public/glass, middle)
	middle.immediate_calculate_adjacent_turfs()
	sleep(0.5 SECONDS)
	TEST_ASSERT(cell.loc == third && !cell.GetComponent(/datum/component/rift_guide) && cell.glide_size == 11, "A closed door failed to break the tether.")

/// Gather brings existing water to an open cup. Rime spends it on the return trip.
/datum/unit_test/vinde_water
	normal_floor_required = TRUE

/datum/unit_test/vinde_water/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/east = get_step(center, EAST)
	east.immediate_calculate_adjacent_turfs()
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, center)
	var/obj/item/rift_primer/book = allocate(/obj/item/rift_primer, center)
	user.put_in_hands(book)
	book.attune("Water")
	var/datum/action/cooldown/rift_art/gather/gather = locate() in user.actions
	var/datum/action/cooldown/rift_art/rime/rime = locate() in user.actions
	TEST_ASSERT(gather && rime && length(book.actions) == 2, "Water needs a gathering and a freezing action.")
	var/obj/item/reagent_containers/cup/beaker/cup = allocate(/obj/item/reagent_containers/cup/beaker, center)
	var/obj/item/reagent_containers/cup/beaker/pool = allocate(/obj/item/reagent_containers/cup/beaker, east)
	user.put_in_hands(cup)
	TEST_ASSERT(!gather.Activate(pool), "An empty source supplied water.")
	pool.reagents.add_reagent(/datum/reagent/water, 15)
	pool.forceMove(book)
	TEST_ASSERT(!gather.Activate(pool), "Gather reached inside another item.")
	pool.forceMove(east)
	pool.invisibility = INVISIBILITY_ABSTRACT
	TEST_ASSERT(!gather.Activate(pool), "Gather revealed a hidden source.")
	pool.invisibility = 0
	pool.reagents.flags &= ~DRAINABLE
	TEST_ASSERT(!gather.Activate(pool), "Gather drained a closed source.")
	pool.reagents.flags |= DRAINABLE
	pool.reagents.add_reagent(/datum/reagent/consumable/sugar, 1)
	TEST_ASSERT(!gather.Activate(pool), "Gather filtered a mixture.")
	pool.reagents.remove_reagent(/datum/reagent/consumable/sugar, 1)
	cup.reagents.flags &= ~REFILLABLE
	TEST_ASSERT(!gather.Activate(pool), "Gather filled a closed cup.")
	cup.reagents.flags |= REFILLABLE
	cup.reagents.add_reagent(/datum/reagent/consumable/sugar, 1)
	TEST_ASSERT(!gather.Activate(pool), "Gather mixed the water with another chemical.")
	cup.reagents.clear_reagents()
	var/obj/machinery/door/airlock/public/glass/gate = allocate(/obj/machinery/door/airlock/public/glass, east)
	center.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(!gather.Activate(pool) && !cup.reagents.total_volume && pool.reagents.total_volume == 15, "A failed cast moved water.")
	TEST_ASSERT(!gather.next_use_time, "An invalid target spent the cooldown.")
	gate.set_density(FALSE)
	gate.air_update_turf(TRUE, FALSE)
	TEST_ASSERT(gather.Activate(pool) && pool.reagents.total_volume == 5 && cup.reagents.total_volume == 10, "Gather must transfer at most ten units.")
	var/obj/effect/temp_visual/rift_stream/water/wave = locate() in east
	TEST_ASSERT(wave && wave.icon_state == "gather" && abs(wave.transform.a * 48 + wave.transform.c + ICON_SIZE_X) < 0.01, "The wave should travel from the source to the cup.")
	var/expiry = gather.next_use_time
	book.attune("Earth")
	book.attune("Water")
	gather = locate() in user.actions
	rime = locate() in user.actions
	TEST_ASSERT(expiry > world.time && expiry == gather.next_use_time, "Turning a page bypassed Gather's cooldown.")
	TEST_ASSERT(rime.Activate(east) && cup.reagents.total_volume == 5 && east.GetComponent(/datum/component/wet_floor), "Rime didn't freeze the gathered water.")
	var/obj/effect/temp_visual/rift_cast/water/ice = locate() in east
	TEST_ASSERT(ice && ice.icon_state == "rime", "The frost missed the frozen tile.")
	east.ClearWet()
	var/obj/structure/reagent_dispensers/watertank/tank = allocate(/obj/structure/reagent_dispensers/watertank, east)
	var/before = tank.reagents.total_volume
	gather.ResetCooldown()
	cup.reagents.add_reagent(/datum/reagent/water, cup.reagents.maximum_volume - 7)
	TEST_ASSERT(gather.Activate(tank) && cup.reagents.holder_full() && tank.reagents.total_volume == before - 2, "Gather over-drew the tank or ignored the cup's free volume.")
	gather.ResetCooldown()
	TEST_ASSERT(!gather.Activate(tank) && tank.reagents.total_volume == before - 2, "A full cup still drained the tank.")
	user.dropItemToGround(book)
	TEST_ASSERT(!gather.Activate(tank) && !rime.Activate(east), "A dropped book still cast water spells.")

/// The sandstone itself stays solid through the collapse, with an open air path.
/datum/unit_test/vinde_rampart
	normal_floor_required = TRUE

/datum/unit_test/vinde_rampart/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/west = get_step(center, WEST)
	var/turf/open/east = get_step(center, EAST)
	var/turf/open/beyond = get_step(east, EAST)
	allocate(/obj/machinery/door/airlock/public/glass, east)
	center.immediate_calculate_adjacent_turfs()
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, center)
	var/obj/item/rift_primer/book = allocate(/obj/item/rift_primer, center)
	user.put_in_hands(book)
	book.attune("Earth")
	var/datum/action/cooldown/rift_art/stone/raise = locate() in user.actions
	var/obj/item/stack/sheet/mineral/sandstone/stone = allocate(/obj/item/stack/sheet/mineral/sandstone, center, 2)
	user.put_in_hands(stone)
	TEST_ASSERT((beyond in view(5, user)) && !raise.Activate(beyond) && stone.amount == 2, "Rampart passed through a closed window.")
	TEST_ASSERT(raise.Activate(west) && stone.amount == 1, "An open floor should cost one brick.")
	var/obj/effect/temp_visual/rift_rampart/wall = locate() in west
	var/obj/effect/temp_visual/rift_stream/stone/stream = locate() in center
	TEST_ASSERT(wall && stream && wall.anchored && !wall.CanPass(user, EAST), "The raised stone did not stop normal movement.")
	west.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(center.wind_path_to(west), "A rampart sealed the air path.")
	TEST_ASSERT_EQUAL(timeleft(wall.timerid), 12 SECONDS, "The barrier should stand for twelve seconds.")
	raise.ResetCooldown()
	TEST_ASSERT(!raise.Activate(west) && stone.amount == 1, "A second barrier stacked onto the first.")
	wall.crumble()
	TEST_ASSERT(wall.icon_state == "crumble" && west.is_blocked_turf(), "The floor opened before the visible collapse finished.")
	var/expiry = wall.timerid
	qdel(wall)
	TEST_ASSERT(!west.is_blocked_turf() && !timeleft(expiry), "Removing the barrier left collision or a stale timer.")

/// Bridge discharges a real cell through one visible, open path.
/datum/unit_test/vinde_bridge
	normal_floor_required = TRUE

/datum/unit_test/vinde_bridge/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/west = get_step(center, WEST)
	west.immediate_calculate_adjacent_turfs()
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, center)
	var/obj/item/rift_primer/book = allocate(/obj/item/rift_primer, center)
	user.put_in_hands(book)
	book.attune("Electricity")
	var/datum/action/cooldown/rift_art/bridge/bridge = locate() in user.actions
	var/obj/item/stock_parts/power_store/cell/supply = allocate(/obj/item/stock_parts/power_store/cell, center)
	var/obj/item/stock_parts/power_store/cell/receiver = allocate(/obj/item/stock_parts/power_store/cell, west)
	supply.charge = 233
	receiver.charge = 0
	TEST_ASSERT(!bridge.Activate(receiver), "Bridge borrowed a supply lying on the floor.")
	var/obj/item/stock_parts/power_store/cell/infinite/unlimited = allocate(/obj/item/stock_parts/power_store/cell/infinite, center)
	user.put_in_hands(unlimited)
	TEST_ASSERT(!bridge.Activate(receiver), "An infinite cell created free charge.")
	user.dropItemToGround(unlimited)
	user.put_in_hands(supply)
	receiver.forceMove(book)
	TEST_ASSERT(!bridge.Activate(receiver), "Bridge charged a contained cell.")
	receiver.forceMove(west)
	receiver.invisibility = INVISIBILITY_ABSTRACT
	TEST_ASSERT(!bridge.Activate(receiver), "Bridge revealed a hidden cell.")
	receiver.invisibility = 0
	receiver.anchored = TRUE
	TEST_ASSERT(!bridge.Activate(receiver), "Bridge charged a fixed cell.")
	receiver.anchored = FALSE
	var/obj/machinery/door/airlock/public/glass/gate = allocate(/obj/machinery/door/airlock/public/glass, west)
	center.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(!bridge.Activate(receiver) && !bridge.next_use_time, "A sealed path cost a cooldown.")
	TEST_ASSERT(supply.charge == 233 && !receiver.charge, "An invalid connection moved charge.")
	gate.set_density(FALSE)
	gate.air_update_turf(TRUE, FALSE)
	TEST_ASSERT(bridge.Activate(receiver) && supply.charge == 33 && receiver.charge == 200, "The 200 J transfer did not balance.")
	var/obj/effect/temp_visual/rift_stream/bridge/arc = locate() in center
	var/obj/effect/temp_visual/rift_cast/bridge/glint = locate() in west
	TEST_ASSERT(arc && glint && abs(arc.transform.a * 48 + arc.transform.c + ICON_SIZE_X) < 0.01, "The arc and glint missed the receiving cell.")
	bridge.ResetCooldown()
	receiver.forceMove(center)
	TEST_ASSERT(bridge.Activate(receiver) && !supply.charge && receiver.charge == 233, "The last 33 J did not reach a cell at the caster's feet.")
	bridge.ResetCooldown()
	TEST_ASSERT(!bridge.Activate(receiver) && receiver.charge == 233, "An empty cell supplied charge.")

/// The plume marks transferred thermal energy. It must not ignite the landing site.
/datum/unit_test/vinde_fire
	normal_floor_required = TRUE

/datum/unit_test/vinde_fire/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/north = get_step(center, NORTH)
	var/obj/machinery/door/airlock/public/glass/gate = allocate(/obj/machinery/door/airlock/public/glass, north)
	center.immediate_calculate_adjacent_turfs()
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, center)
	var/obj/item/rift_primer/book = allocate(/obj/item/rift_primer, center)
	user.put_in_hands(book)
	book.attune("Fire")
	var/datum/action/cooldown/rift_art/heat/heat = locate() in user.actions
	var/before = center.GetTemperature()
	var/after = north.GetTemperature()
	TEST_ASSERT((north in view(5, user)) && !heat.Activate(north), "A visible but sealed target accepted heat.")
	TEST_ASSERT(center.GetTemperature() == before && north.GetTemperature() == after, "A failed cast moved heat through the glass.")
	gate.set_density(FALSE)
	gate.air_update_turf(TRUE, FALSE)
	center.TakeTemperature(T0C - before)
	TEST_ASSERT(!heat.Activate(north), "Carry Heat drew warmth from freezing air.")
	center.TakeTemperature(2)
	north.TakeTemperature(T0C + 80 - after)
	TEST_ASSERT(!heat.Activate(north) && !heat.next_use_time, "A saturated target cost heat or cooldown.")
	TEST_ASSERT(!(locate(/obj/effect/temp_visual/rift_cast/heat) in north), "A failed cast spawned a flare.")
	north.TakeTemperature(-0.5)
	TEST_ASSERT(heat.Activate(north) && heat.next_use_time > world.time, "A cool pocket should accept the heat it has room for.")
	var/taken = (T0C + 2 - center.GetTemperature()) * center.GetHeatCapacity()
	var/given = (north.GetTemperature() - T0C - 79.5) * north.GetHeatCapacity()
	TEST_ASSERT(taken > 0 && abs(taken - given) < 1 && center.GetTemperature() >= T0C && north.GetTemperature() <= T0C + 80, "The temperature caps lost thermal energy.")
	var/obj/effect/temp_visual/rift_stream/jet = locate() in center
	var/obj/effect/temp_visual/rift_cast/heat/flare = locate() in north
	TEST_ASSERT(jet && abs(jet.transform.d * 48 + jet.transform.f - ICON_SIZE_Y) < 0.01, "The northbound jet missed the tile.")
	TEST_ASSERT(flare && flare.icon_state == "ember" && !north.active_hotspot, "The receiving tile needs a transient flare without fire.")
	center.TakeTemperature(before - center.GetTemperature())
	north.TakeTemperature(after - north.GetTemperature())

/// Keep transfers measurable on both sides of the cast.
/datum/unit_test/vinde_elements
	normal_floor_required = TRUE

/datum/unit_test/vinde_elements/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/east = get_step(center, EAST)
	east.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(center.wind_path_to(east), "Test floor is missing its air connection.")
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, center)
	var/obj/item/rift_primer/book = allocate(/obj/item/rift_primer, center)
	user.put_in_hands(book)
	book.attune("Fire")
	var/datum/action/cooldown/rift_art/heat/heat = locate() in user.actions
	var/before = center.GetTemperature()
	var/after = east.GetTemperature()
	TEST_ASSERT(!heat.Activate(center) && heat.Activate(east), "Carry Heat needs two different turfs.")
	var/obj/effect/temp_visual/rift_stream/flame = locate() in center
	TEST_ASSERT(flame && flame.icon_state == "ember" && abs(flame.transform.a * 48 + flame.transform.c - ICON_SIZE_X) < 0.01, "The fire stream missed its target.")
	qdel(flame)
	var/taken = (before - center.GetTemperature()) * center.GetHeatCapacity()
	var/given = (east.GetTemperature() - after) * east.GetHeatCapacity()
	TEST_ASSERT(taken > 0 && taken < 10001 && abs(taken - given) < 1, "Heat transfer did not balance. Took [taken] J and gave [given] J.")
	center.TakeTemperature(before - center.GetTemperature())
	east.TakeTemperature(after - east.GetTemperature())
	book.attune("Electricity")
	var/datum/action/cooldown/rift_art/bridge/bridge = locate() in user.actions
	var/obj/item/stock_parts/power_store/cell/supply = allocate(/obj/item/stock_parts/power_store/cell, center)
	var/obj/item/stock_parts/power_store/cell/receiver = allocate(/obj/item/stock_parts/power_store/cell, east)
	user.put_in_hands(supply)
	supply.charge = 500
	receiver.charge = receiver.maxcharge
	TEST_ASSERT(!bridge.Activate(receiver) && supply.charge == 500, "A full receiver consumed charge.")
	receiver.charge -= 100
	TEST_ASSERT(bridge.Activate(receiver) && supply.charge == 400 && receiver.charge == receiver.maxcharge, "Bridge didn't respect the receiver's free capacity.")
	user.dropItemToGround(supply)
	book.attune("Water")
	var/datum/action/cooldown/rift_art/rime/rime = locate() in user.actions
	var/obj/item/reagent_containers/cup/beaker/cup = allocate(/obj/item/reagent_containers/cup/beaker, center)
	user.put_in_hands(cup)
	TEST_ASSERT(!rime.Activate(east), "An empty beaker made ice.")
	cup.reagents.add_reagent(/datum/reagent/water, 10)
	TEST_ASSERT(rime.Activate(east), "Rime refused an open beaker of water.")
	var/obj/effect/temp_visual/rift_stream/water/wave = locate() in center
	TEST_ASSERT(wave && wave.icon_state == "rime", "The water stream did not start at the caster.")
	TEST_ASSERT(east.GetComponent(/datum/component/wet_floor) && cup.reagents.total_volume == 5, "Rime must freeze five units of water.")
	east.ClearWet()

/// Favors persist per patron and the toll must actually leave the world.
/datum/unit_test/vinde_pacts
	normal_floor_required = TRUE

/datum/unit_test/vinde_pacts/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/east = get_step(center, EAST)
	east.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(center.wind_path_to(east), "Test floor is missing its air connection.")
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, center)
	var/obj/item/rift_primer/book = allocate(/obj/item/rift_primer, center)
	user.put_in_hands(book)
	book.attune("The Hollow Choir")
	var/datum/action/cooldown/rift_art/refrain/choir = locate() in user.actions
	TEST_ASSERT(choir.Activate(east) && choir.Activate(east) && !choir.Activate(east), "The Choir should answer exactly twice.")
	book.attune("The Cinder Saint")
	var/datum/action/cooldown/rift_art/mercy/saint = locate() in user.actions
	TEST_ASSERT(!saint.Activate(user) && book.favors[book.lesson] == 2, "A failed petition consumed a favor.")
	user.adjust_fire_stacks(5)
	user.ignite_mob()
	TEST_ASSERT(saint.Activate(user) && !user.on_fire && book.favors[book.lesson] == 1, "Reprieve should extinguish the reader.")
	book.attune("The Hollow Choir")
	TEST_ASSERT(!book.favors[book.lesson] && book.click_alt(user) == CLICK_ACTION_BLOCKING, "Changing patrons or renewing away from a rift restored favors.")
	allocate(/obj/effect/portal/wind_rift, get_step(center, WEST))
	TEST_ASSERT(book.click_alt(user) == CLICK_ACTION_BLOCKING, "The Choir accepted an empty floor.")
	var/obj/effect/decal/cleanable/litter/scrap/scrap = allocate(/obj/effect/decal/cleanable/litter/scrap, center)
	TEST_ASSERT(book.click_alt(user) == CLICK_ACTION_SUCCESS && QDELETED(scrap) && book.favors[book.lesson] == 2, "The offering didn't renew the Choir.")
	book.attune("The Cinder Saint")
	var/temperature = center.GetTemperature()
	TEST_ASSERT(book.click_alt(user) == CLICK_ACTION_SUCCESS && center.GetTemperature() == temperature - 3, "The Saint did not collect warmth.")
	center.TakeTemperature(3)
	book.attune("The Ferryman")
	var/datum/action/cooldown/rift_art/passage/ferry = locate() in user.actions
	TEST_ASSERT(!ferry.Activate(center) && ferry.Activate(east), "Passage requires a different, open floor.")
	TEST_ASSERT(user.loc == east && book.favors[book.lesson] == 1, "Passage did not take one favor for a crossing.")
	user.forceMove(center)
	var/obj/item/reagent_containers/cup/beaker/cup = allocate(/obj/item/reagent_containers/cup/beaker, center)
	user.put_in_hands(cup)
	cup.reagents.add_reagent(/datum/reagent/water, 5)
	TEST_ASSERT(book.click_alt(user) == CLICK_ACTION_SUCCESS && !cup.reagents.total_volume && book.favors[book.lesson] == 2, "The Ferryman did not collect water.")
// @mod ADDITION END

/// The prevailing breeze works without lifting paper. Its advance uses the live air connection.
/datum/unit_test/vinde_prevailing/Run()
	var/turf/open/ground = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/next = get_step(ground, EAST)
	// The test room may have just replaced its floors. Populate the air edges
	// synchronously before comparing the open and closed configurations.
	ground.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(ground.wind_path_to(next), "The test lane started with no air connection.")
	var/obj/effect/abstract/wind_breeze/breeze = allocate(/obj/effect/abstract/wind_breeze, ground)
	var/obj/item/paper/page = allocate(/obj/item/paper, ground)
	allocate(/obj/effect/decal/cleanable/ash, ground)
	allocate(/obj/effect/decal/cleanable/dirt/dust, next)
	var/area/room = ground.loc
	var/was_outdoors = room.outdoors
	room.outdoors = TRUE
	breeze.sweep(strength = 0)
	allocate(/obj/machinery/door/airlock/public, next)
	breeze.advance_front(list(ground), EAST, 0, 0)
	room.outdoors = was_outdoors
	var/obj/effect/temp_visual/wind_debris/ash = locate() in ground
	TEST_ASSERT(ash && findtext(ash.icon_state, "ash") == 1 && ash.duration == 2.8 SECONDS, "The background flow did not lift ash.")
	TEST_ASSERT(!page.GetComponent(/datum/component/wind_flight), "A lull picked up a real page.")
	TEST_ASSERT(!(locate(/obj/effect/temp_visual/wind_debris) in next), "The outdoor front animated dust behind a closed door.")
	TEST_ASSERT_NULL(ground.lift_wind_debris(EAST, 2), "Overlapping gusts stacked two debris clouds on the same turf.")

/// The source is sampled again after cleaning. The matching piles remain usable.
/datum/unit_test/vinde_debris/Run()
	var/turf/open/ground = run_loc_floor_bottom_left
	var/obj/effect/decal/cleanable/ash/ash = allocate(/obj/effect/decal/cleanable/ash, ground)
	var/obj/effect/decal/cleanable/rubble/stone = allocate(/obj/effect/decal/cleanable/rubble, ground)
	TEST_ASSERT_EQUAL(ground.wind_surface(), "grit", "Rubble did not override the fine material.")
	qdel(stone)
	TEST_ASSERT_EQUAL(ground.wind_surface(), DIRT_MATERIAL_ASH, "Removing the rubble did not expose the ash.")
	ground.apply_draft(EAST, 2, motion = "fan") // @mod WAS: ground.lift_wind_debris(EAST, 2)
	var/obj/effect/temp_visual/wind_debris/wake = locate() in ground
	TEST_ASSERT(wake && findtext(wake.icon_state, "ash") == 1, "A fan needed paper in order to stir loose ash.") // @mod WAS: TEST_ASSERT(wake && findtext(wake.icon_state, "ash") == 1, "A gust needed paper in order to stir loose ash.")
	qdel(wake)
	qdel(ash)
	TEST_ASSERT_NULL(ground.lift_wind_debris(EAST, 1), "A bare floor retained a stale deposit.")
	var/list/states = icon_states('modular/modules/vinde/icons/debris.dmi') // @mod WAS: var/list/states = icon_states('modular_aphelion/modules/vinde/icons/debris.dmi')
	for(var/material in list("leaf", "snow", "grit", DIRT_MATERIAL_DUST, DIRT_MATERIAL_ASH))
		for(var/i in 1 to 2)
			TEST_ASSERT(("[material][i]" in states) && ("[material][i]_gust" in states), "Missing the [material] drift or gust animation.")
		var/obj/effect/temp_visual/wind_debris/cluster = ground.lift_wind_debris(WEST, 2, material)
		TEST_ASSERT(cluster && (cluster.icon_state in states) && cluster.duration == 1.4 SECONDS, "A gust did not select the faster [material] motion.")
		TEST_ASSERT(cluster.transform.a == -1 && cluster.transform.e == 1 && !cluster.mouse_opacity, "Westward [material] was inverted or blocked interaction.")
		qdel(cluster)

/// The anchor stays fixed. An airlock redirects only the current gust.
/datum/unit_test/vinde_mist/Run()
	var/turf/open/ground = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, get_step(ground, EAST))
	allocate(/obj/machinery/door/airlock/public, get_step(ground, SOUTH))
	ground.immediate_calculate_adjacent_turfs()
	var/obj/effect/realistic_fog/dense/fog = allocate(/obj/effect/realistic_fog/dense, ground)
	TEST_ASSERT_EQUAL(fog.clearance, ICON_SIZE_X / 2, "The fog ignored the adjacent partition.")
	TEST_ASSERT_EQUAL(fog.catch_draft(EAST, 3), NORTH, "Mist did not follow its only open shoulder.")
	allocate(/obj/machinery/door/airlock/public, get_step(ground, NORTH))
	TEST_ASSERT_NULL(fog.catch_draft(EAST, 3), "A dead end admitted the mist.")
	door.set_density(FALSE)
	door.air_update_turf(TRUE, FALSE)
	TEST_ASSERT_EQUAL(fog.catch_draft(EAST, 3), EAST, "The open door kept sheltering the mist.")
	TEST_ASSERT(fog.loc == ground && !fog.transform.c && !fog.transform.f, "The gust left a permanent displacement.")

/// A closed glass wall can pass light while blocking the direct air path.
/// Opening one side relieves the whistle, even though the axis stays open.
/datum/unit_test/vinde_wind_sound/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/side = get_step(center, NORTH)
	var/obj/machinery/door/airlock/public/glass/gate = allocate(/obj/machinery/door/airlock/public/glass, side)
	allocate(/obj/machinery/door/airlock/public/glass, get_step(center, SOUTH))
	center.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(!center.wind_path_to(side), "Wind noise crossed a sealed glass airlock.")
	/* // @mod REMOVAL START
	TEST_ASSERT_EQUAL(center.wind_voice(EAST, 2, "door"), 'modular_aphelion/modules/vinde/sound/whistle.ogg', "The pressure wave missed the one-tile throat.")
	TEST_ASSERT_EQUAL(center.wind_voice(NORTH, 2, "door"), 'modular_aphelion/modules/vinde/sound/release.ogg', "A blocked axis whistled.")
	*/ // @mod REMOVAL END
	// @mod ADDITION START
	TEST_ASSERT_EQUAL(center.wind_voice(EAST, 2, "door"), 'modular/modules/vinde/sound/whistle.ogg', "The pressure wave missed the one-tile throat.")
	TEST_ASSERT_EQUAL(center.wind_voice(WEST, 2, "fan"), 'modular/modules/vinde/sound/duct.ogg', "Reversed flow missed the duct resonance.")
	TEST_ASSERT_EQUAL(center.wind_voice(NORTH, 2, "door"), 'modular/modules/vinde/sound/release.ogg', "A blocked axis whistled.")
	// @mod ADDITION END
	gate.set_density(FALSE)
	gate.air_update_turf(TRUE, FALSE)
	TEST_ASSERT(center.wind_path_to(side), "Air never reached the open side passage.")
	TEST_ASSERT_EQUAL(center.wind_voice(EAST, 2, "door"), 'modular/modules/vinde/sound/release.ogg', "The open passage retained a pressure whistle.") // @mod WAS: TEST_ASSERT_EQUAL(center.wind_voice(EAST, 2, "door"), 'modular_aphelion/modules/vinde/sound/release.ogg', "The open passage retained a pressure whistle.")
	TEST_ASSERT_EQUAL(center.wind_voice(WEST, 2, "fan"), 'modular/modules/vinde/sound/fan.ogg', "The fan retained its duct resonance.") // @mod ADDITION
	TEST_ASSERT(center.wind_voice(EAST, 1, "breeze") != center.wind_voice(EAST, 2, "breeze"), "Outdoor gusts used the quiet breeze.")
// @mod ADDITION START

/datum/unit_test/vinde_fan_sound/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/obj/machinery/ventilation_fan/fan = allocate(/obj/machinery/ventilation_fan, center)
	fan.setDir(EAST)
	var/obj/machinery/door/airlock/public/gate = allocate(/obj/machinery/door/airlock/public, get_step(center, EAST))
	center.immediate_calculate_adjacent_turfs()
	fan.process_atmos(0.25)
	TEST_ASSERT(!COOLDOWN_STARTED(fan, sound_cooldown), "The blocked fan played its running sound.")
	gate.set_density(FALSE)
	gate.air_update_turf(TRUE, FALSE)
	fan.process_atmos(0.25)
	TEST_ASSERT(!COOLDOWN_FINISHED(fan, sound_cooldown), "The pumping fan did not start its sound cooldown.")
	COOLDOWN_START(fan, sound_cooldown, 1 SECONDS)
	fan.process_atmos(0.25)
	TEST_ASSERT_EQUAL(COOLDOWN_TIMELEFT(fan, sound_cooldown), 1 SECONDS, "An atmos tick restarted the sound too soon.")
// @mod ADDITION END
