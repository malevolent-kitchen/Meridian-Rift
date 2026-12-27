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

/// A pair of identical sheets on opposite sides of the mouth should curl in
/// towards the jet, ride it forward and then roll out in opposite directions.
/datum/unit_test/vinde_eddy/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 1, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/outlet = get_step(center, EAST)
	var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, center)
	door.set_density(FALSE)
	door.air_update_turf(TRUE, FALSE)
	var/obj/item/paper/upper = allocate(/obj/item/paper, get_step(outlet, NORTH))
	var/obj/item/paper/lower = allocate(/obj/item/paper, get_step(outlet, SOUTH))
	for(var/obj/sheet as anything in list(upper, lower))
		sheet.pixel_x = 0
		sheet.pixel_y = 0
	var/obj/item/paper/untouched = allocate(/obj/item/paper, get_step(upper, NORTH))
	var/datum/gas_mixture/removed = outlet.remove_air(outlet.air.total_moles() * 0.2)
	door.opening_draft()
	outlet.assume_air(removed)
	var/datum/component/wind_flight/north = upper.GetComponent(/datum/component/wind_flight)
	var/datum/component/wind_flight/south = lower.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(north && south, "The pressure front missed one or both shoulders.")
	north.seed = 0
	south.seed = 0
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
	var/obj/effect/decal/cleanable/litter/pile = allocate(/obj/effect/decal/cleanable/litter, outlet)
	pile.pixel_x = 0
	var/original = sheltered.icon_state
	restore_atmos()
	var/datum/gas_mixture/removed = outlet.remove_air(outlet.air.total_moles() * 20 / outlet.air.return_pressure())
	door.opening_draft()
	outlet.assume_air(removed)
	var/datum/component/wind_flight/near_flight = nearby.GetComponent(/datum/component/wind_flight)
	var/datum/component/wind_flight/far_flight = sheet.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT_NOTNULL(near_flight, "The opening did not launch a pressure wave at the outlet.")
	TEST_ASSERT_NOTNULL(far_flight, "The pressure wave did not reach the sheet beyond the open gate.")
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
	for(var/obj/effect/decal/cleanable/litter/piece as anything in pieces)
		advance_wind_flight(piece)
		TEST_ASSERT(!piece.GetComponent(/datum/component/wind_flight) && !piece.pixel_z, "A separated piece did not settle.")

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
	center.launch_wind("gust", 2, 0, EAST)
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
			shapes[part.icon] = TRUE
			pieces[part] = TRUE
	TEST_ASSERT(length(shapes) == 12 && length(pieces) == 120, "The two halves did not preserve all six piles.")
	TEST_ASSERT(length(leaders) >= 34 && length(leaders) < length(pieces), "The two lift profiles lost their independent paths.")
	center.launch_wind("gust", 2, 180, WEST)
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
	TEST_ASSERT(count + packed == 2 * length(piles) && packed, "The wave missed or duplicated one of its sheets.")

/// Pressure must reach every pile before they group. Moving or cleaning a
/// member in flight must leave the remaining pieces on the last legal turf.
/datum/unit_test/vinde_group_cleanup/Run()
	var/turf/open/start = run_loc_floor_bottom_left
	var/turf/open/elsewhere = get_step(start, EAST)
	var/list/piles = list()
	for(var/i in 1 to 90)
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
	for(var/obj/piece as anything in piles)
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
	var/datum/component/wind_flight/pile_flight = scraps.GetComponent(/datum/component/wind_flight)
	var/pile_velocity = pile_flight?.vx
	start.high_pressure_movements()
	start.pressure_direction = old_direction
	start.pressure_difference = old_difference
	TEST_ASSERT(flight && velocity > 0 && flight.vx == velocity && sheet.loc == start, "Spacewind skipped the flight or applied two impulses in one air cycle.")
	TEST_ASSERT(scraps.loc == start && pile_flight, "The pile took an immediate step.")
	TEST_ASSERT(pile_velocity > 0 && pile_flight.vx == pile_velocity, "Pressure hit the pile twice in one cycle.")
	var/pieces = 0
	for(var/obj/effect/decal/cleanable/litter/piece in start)
		pieces++
	TEST_ASSERT_EQUAL(pieces, 2, "Pressure should peel exactly one sheet off the pile.")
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

/// A door opening must change the momentum of an already airborne sheet.
/// Moving the sheet by any other means ends the flight.
/datum/unit_test/vinde_handoff/Run()
	var/turf/open/outlet = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/threshold = get_step(outlet, WEST)
	var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, threshold)
	var/mob/living/carbon/human/consistent/opener = allocate(/mob/living/carbon/human/consistent, get_step(threshold, WEST))
	var/obj/item/paper/sheet = allocate(/obj/item/paper, outlet)
	sheet.pixel_x = 0
	sheet.pixel_y = 0
	allocate(/obj/effect/temp_visual/wind_vortex/column, outlet)
	var/datum/component/wind_flight/flight = sheet.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT_NOTNULL(flight, "The column did not attach a flight to the sheet.")
	flight.process(0.2)
	var/height = flight.height
	var/velocity = flight.vx
	var/obj/effect/abstract/wind_shadow/shadow = flight.shadow
	TEST_ASSERT(height > 0 && sheet.loc == outlet, "The column did not lift the sheet over the outlet.")
	door.set_density(FALSE)
	door.air_update_turf(TRUE, FALSE)
	door.opening_draft(opener)
	TEST_ASSERT(sheet.GetComponent(/datum/component/wind_flight) == flight && flight.shadow == shadow, "The door replaced the active flight or shadow.")
	TEST_ASSERT(flight.vx > velocity && flight.height == height, "The opening door missed the airborne sheet or reset its height.")
	sheet.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT(QDELETED(flight) && QDELETED(shadow), "A moved sheet kept a stale flight.")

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

/// A column lifts both halves of a pile and restores the original pose on
/// release. It never takes back a sheet that a gust has carried off.
/datum/unit_test/vinde_landing/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/obj/effect/decal/cleanable/litter/pile = allocate(/obj/effect/decal/cleanable/litter, center)
	pile.pixel_w = 2
	pile.pixel_z = -3
	var/old_plane = pile.plane
	var/old_layer = pile.layer
	var/obj/effect/temp_visual/wind_vortex/column/storm = allocate(/obj/effect/temp_visual/wind_vortex/column, center)
	var/obj/effect/decal/cleanable/litter/sheet
	for(var/obj/effect/decal/cleanable/litter/piece in center)
		if(piece != pile)
			sheet = piece
	TEST_ASSERT(sheet && sheet.wind_height > pile.wind_height, "The column did not separate a lighter sheet.")
	var/datum/component/wind_flight/flight = pile.GetComponent(/datum/component/wind_flight)
	TEST_ASSERT(flight && flight.mode == "updraft" && flight.column == storm, "The paper missed the column.")
	var/obj/effect/abstract/wind_shadow/shadow = flight.shadow
	advance_wind_flight(pile, 5)
	advance_wind_flight(sheet, 5)
	TEST_ASSERT(PLANE_TO_TRUE(pile.plane) == GAME_PLANE && PLANE_TO_TRUE(sheet.plane) == GAME_PLANE && pile.layer == ABOVE_MOB_LAYER, "A flying decal was hidden behind the floor.")
	TEST_ASSERT(shadow.vis_flags & VIS_INHERIT_PLANE, "The sheet and shadow were on different map levels.")
	TEST_ASSERT(flight.height > 0 && flight.shadow == shadow, "The sheet fell out of the column.")
	var/datum/component/wind_flight/carried = sheet.GetComponent(/datum/component/wind_flight)
	carried.catch_wind("gust", center, 0)
	storm.process(0.2)
	storm.process(0.2)
	TEST_ASSERT(!carried.column && carried.mode == "gust", "The column took a sheet back from a competing gust.")
	TEST_ASSERT(flight.column == storm, "The column dropped a sheet within reach.")
	qdel(storm)
	TEST_ASSERT(!flight.column && !flight.mode && flight.height > 0, "Ending the column did not release the airborne sheet.")
	advance_wind_flight(pile)
	advance_wind_flight(sheet)
	TEST_ASSERT(QDELETED(flight) && QDELETED(shadow) && !sheet.GetComponent(/datum/component/wind_flight), "The column left a flight or shadow processing.")
	TEST_ASSERT(pile.pixel_w == 2 && pile.pixel_z == -3, "The flight lost the original offsets.")
	TEST_ASSERT(pile.plane == old_plane && pile.layer == old_layer, "The landed decal did not return to the floor plane.")
	TEST_ASSERT(pile.transform.a == 1 && pile.transform.e == 1, "The flight permanently changed the paper's transform.")

/// A litter decal keeps its custom offsets through a flight. A second impulse
/// can still lift it, and retiring the flight must be visually inert.
/datum/unit_test/vinde_skid/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	allocate(/obj/machinery/door/airlock/public, get_step(center, NORTH))
	center.immediate_calculate_adjacent_turfs()
	var/obj/effect/decal/cleanable/litter/newsprint/sheet = allocate(/obj/effect/decal/cleanable/litter/newsprint, center)
	sheet.pixel_y = -12
	sheet.pixel_w = 2
	sheet.pixel_z = -3
	var/plane = sheet.plane
	var/layer = sheet.layer
	var/datum/component/wind_flight/flight = sheet.AddComponent(/datum/component/wind_flight)
	flight.push_draft(NORTH, 3)
	for(var/pass in 1 to 2)
		flight.process(0.2)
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
	flight.process(0.2)
	TEST_ASSERT(QDELETED(flight) && sheet.pixel_x == x && sheet.pixel_y == y && sheet.pixel_w == 2 && sheet.pixel_z == -3, "Cleanup moved a resting sheet.")
	TEST_ASSERT(sheet.transform.a == 1 && !sheet.transform.b && !length(sheet.vis_contents), "Cleanup left a turn or a shadow behind.")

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

/datum/unit_test/vinde_fog/Run()
	var/turf/open/ground = run_loc_floor_bottom_left
	var/obj/effect/realistic_fog/dense/fog = allocate(/obj/effect/realistic_fog/dense, ground)
	var/obj/effect/temp_visual/wind_dust/dust = allocate(/obj/effect/temp_visual/wind_dust, ground, EAST)
	TEST_ASSERT(fog.alpha >= fog.alpha_lower && fog.alpha <= fog.alpha_upper, "Fog density is out of bounds.")
	TEST_ASSERT(dust.particles.velocity[1] > 0, "Dust is not moving with the wind.")
	TEST_ASSERT("gust" in icon_states(dust.icon), "The gust animation is missing.")
	TEST_ASSERT_NULL(ground.wind_tint(), "A clean floor changed the original dust palette.")
	var/obj/effect/decal/cleanable/dirt/dust/deposit = allocate(/obj/effect/decal/cleanable/dirt/dust, ground)
	var/obj/effect/temp_visual/wind_dust/tinted = allocate(/obj/effect/temp_visual/wind_dust, ground, EAST)
	var/list/warm = tinted.color
	TEST_ASSERT(islist(warm) && warm[5] > warm[7], "The gust did not pick up the warm dust tint.")
	// BYOND folds the gust's randomized alpha into element 16 of its color matrix.
	TEST_ASSERT(tinted.alpha >= 155 && tinted.alpha <= 215, "Tinting changed the gust's opacity range.")
	var/obj/effect/decal/cleanable/rubble/stone = allocate(/obj/effect/decal/cleanable/rubble, ground)
	var/list/cool = ground.wind_tint()
	TEST_ASSERT(islist(cool) && cool[7] > cool[5], "Rubble did not override the fine dust with a cooler stone tint.")
	TEST_ASSERT_EQUAL(cool[16], 1, "The surface tint changed the opacity.")
	qdel(stone)
	qdel(deposit)
	TEST_ASSERT_NULL(ground.wind_tint(), "Cleaning left a stale tint on the tile.")
	ground.apply_draft(EAST, 3)
	TEST_ASSERT_EQUAL(fog.loc, ground, "A draft displaced the fog's anchor.")
	TEST_ASSERT_EQUAL(fog.pixel_w, initial(fog.pixel_w), "Fog did not settle back after the gust.")
	TEST_ASSERT_EQUAL(fog.mouse_opacity, MOUSE_OPACITY_TRANSPARENT, "Fog blocks clicks.")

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
	TEST_ASSERT(!entry.pixel_x && !entry.pixel_y && entry.transform.c == -48 && entry.transform.f == -22, "Keep placement in the transform so the mask and rim share their origin.")
	var/obj/effect/abstract/rift_strand/edge = entry.edge
	TEST_ASSERT(!(edge.vis_flags & VIS_INHERIT_ID), "The glow widened the portal's click target.")
	TEST_ASSERT(!(entry.core.vis_flags & VIS_INHERIT_ID) && length(entry.core.overlays), "The streaks should stay on the non-interactive core.")
	TEST_ASSERT(edge.icon_state == "rim" && edge.color == entry.light_color, "The rim and light do not match.")
	TEST_ASSERT(!entry.color && !window.color && !(window.appearance_flags & KEEP_APART), "The view inherited the tint or detached from the rim.")
	TEST_ASSERT_EQUAL(entry.core.icon_state, "rim-light", "The open rim lost its highlight.")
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
	entry.change_width(TRUE)
	var/finish = entry.transition_timer
	TEST_ASSERT(finish, "Narrowing the seam started no width change.")
	qdel(entry)
	TEST_ASSERT(QDELETED(other) && QDELETED(window) && QDELETED(edge), "The linked visuals survived deletion of their partner.")
	TEST_ASSERT(!timeleft(finish), "Deleting one mouth left a delayed transition.")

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
	var/obj/one = allocate(/obj/effect/decal/cleanable/litter/newsprint, east)
	var/obj/two = allocate(/obj/effect/decal/cleanable/litter/newsprint, east)
	var/datum/component/wind_flight/test_eye/near = one.AddComponent(/datum/component/wind_flight/test_eye)
	var/datum/component/wind_flight/test_eye/moving = two.AddComponent(/datum/component/wind_flight/test_eye)
	moving.seed = near.seed
	near.catch_wind("updraft", center, 0)
	moving.catch_wind("updraft", center, 0)
	var/list/distances = list(1, 5, 6, 5, 4, 8, 14, 15, 14, 12, INFINITY, 2)
	var/list/expected = list(4, 4, 2, 2, 4, 2, 2, 1, 1, 2, 1, 4)
	for(var/i in 1 to length(distances))
		moving.distance = distances[i]
		near.process(0.2)
		moving.process(0.2)
		TEST_ASSERT(near.detail == 4 && moving.detail == expected[i], "Unexpected detail after camera step [i].")
		TEST_ASSERT(one.loc == two.loc && near.offset_x == moving.offset_x && near.offset_y == moving.offset_y && near.height == moving.height && near.roll == moving.roll, "A detail transition changed the flight.")
		TEST_ASSERT(one.pixel_w == two.pixel_w && one.pixel_z == two.pixel_z && one.transform.a == two.transform.a && near.shadow.pixel_z == moving.shadow.pixel_z, "The final displayed poses diverged.")
	near.mode = null
	moving.mode = null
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
		TEST_ASSERT(start.cast_gust(get_step(start, NORTH)), "An environmental cast was dropped.")
	TEST_ASSERT(start.cast_gust(behind), "The last cast was refused on an open path.")
	var/count = 0
	for(var/obj/effect/temp_visual/wind_current/gust in start)
		count++
	TEST_ASSERT_EQUAL(count, 3, "The simultaneous launch did not stagger.")
	allocate(/obj/machinery/door/airlock/public, middle)
	var/obj/item/paper/page = allocate(/obj/item/paper, behind)
	sleep(1 SECONDS)
	count = 0
	for(var/obj/effect/temp_visual/wind_current/gust in start)
		count++
	TEST_ASSERT_EQUAL(count, 11, "A delayed launch was lost, duplicated or sent through a newly closed door.")
	TEST_ASSERT(!page.GetComponent(/datum/component/wind_flight), "A queued cast crossed a newly closed door.")

/// Snapshots taken 48 fixed steps into the original prototype with a 0.85-mass sheet.
/datum/unit_test/vinde_motion/Run()
	var/turf/open/center = locate(run_loc_floor_bottom_left.x + 2, run_loc_floor_bottom_left.y + 2, run_loc_floor_bottom_left.z)
	var/turf/open/east = get_step(center, EAST)
	var/obj/sheet = allocate(/obj/effect/decal/cleanable/litter/newsprint, east)
	var/datum/component/wind_flight/flight = sheet.AddComponent(/datum/component/wind_flight)
	flight.mass = 0.85
	flight.seed = 3
	flight.catch_wind("gust", center, 0)
	flight.process(0.2)
	flight.process(0.2)
	var/dx = (sheet.x - east.x) * 32 + flight.offset_x
	var/dy = (east.y - sheet.y) * 32 + flight.offset_y
	TEST_ASSERT(abs(dx - 27.122) < 0.1 && abs(dy - 6.444) < 0.1, "The gust drifted to [dx], [dy] after 0.4s.")
	TEST_ASSERT(abs(flight.height - 7.103) < 0.1 && abs(flight.roll - 2.173) < 0.02, "The gust lost the prototype's height or spin.")
	var/obj/effect/abstract/wind_shadow/shadow = flight.shadow
	TEST_ASSERT(shadow && isnull(shadow.loc) && (shadow in sheet.vis_contents), "The shadow became a separate world object.")
	TEST_ASSERT(shadow.alpha < 92 && abs(shadow.pixel_z + flight.height) < 1 && (shadow.appearance_flags & RESET_TRANSFORM), "The shadow rose or rotated with the paper.")
	advance_wind_flight(sheet)
	TEST_ASSERT(QDELETED(flight) && QDELETED(shadow), "The gust failed to retire the flight and its shadow.")
	TEST_ASSERT(!QDELETED(sheet) && isturf(sheet.loc) && !sheet.pixel_z && !sheet.pixel_w && !length(sheet.vis_contents), "The sheet did not settle as a cleanable decal.")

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
	ground.lift_wind_debris(EAST, 2)
	var/obj/effect/temp_visual/wind_debris/wake = locate() in ground
	TEST_ASSERT(wake && findtext(wake.icon_state, "ash") == 1, "A gust needed paper in order to stir loose ash.")
	qdel(wake)
	qdel(ash)
	TEST_ASSERT_NULL(ground.lift_wind_debris(EAST, 1), "A bare floor retained a stale deposit.")
	var/list/states = icon_states('modular/features/vinde/icons/debris.dmi') // @mod WAS: var/list/states = icon_states('modular_aphelion/modules/vinde/icons/debris.dmi')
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
	TEST_ASSERT_EQUAL(center.wind_voice(EAST, 2, "door"), 'modular/features/vinde/sound/whistle.ogg', "The pressure wave missed the one-tile throat.")
	TEST_ASSERT_EQUAL(center.wind_voice(NORTH, 2, "door"), 'modular/features/vinde/sound/release.ogg', "A blocked axis whistled.")
	// @mod ADDITION END
	gate.set_density(FALSE)
	gate.air_update_turf(TRUE, FALSE)
	TEST_ASSERT(center.wind_path_to(side), "Air never reached the open side passage.")
	TEST_ASSERT_EQUAL(center.wind_voice(EAST, 2, "door"), 'modular/features/vinde/sound/release.ogg', "The open passage retained a pressure whistle.") // @mod WAS: TEST_ASSERT_EQUAL(center.wind_voice(EAST, 2, "door"), 'modular_aphelion/modules/vinde/sound/release.ogg', "The open passage retained a pressure whistle.")
	TEST_ASSERT(center.wind_voice(EAST, 1, "breeze") != center.wind_voice(EAST, 2, "breeze"), "Outdoor gusts used the quiet breeze.")
