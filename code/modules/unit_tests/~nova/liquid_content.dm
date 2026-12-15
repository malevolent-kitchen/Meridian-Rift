/datum/unit_test/liquid_pool/standing_water/Run()
	var/turf/deck = run_loc_floor_bottom_left
	var/turf/shelf = get_step(deck, EAST)
	var/turf/ledge = get_step(shelf, EAST)
	var/turf/hall = get_step(ledge, EAST)
	var/turf/sea = get_step(deck, NORTH)
	isolate(list(deck, shelf, ledge, hall, sea))
	shelf.liquid_height = 7
	ledge.liquid_height = LIQUID_WAIST_LEVEL_HEIGHT
	var/obj/effect/abstract/liquid_turf/ocean = SSliquids.get_immutable(/obj/effect/abstract/liquid_turf/immutable/ocean, sea)
	ocean.add_turf(sea)

	TEST_ASSERT_EQUAL(SSliquids.flood_region(deck, 19, 1), 0, "An oversized flood succeeded")
	TEST_ASSERT_NULL(deck.liquids, "A failed flood left water at the origin")
	var/obj/effect/spawner/liquids_spawner/region/spawner = new(deck)
	TEST_ASSERT_NULL(deck.liquids, "The region spawner also poured a single tile")
	spawner.fill_region()
	TEST_ASSERT(QDELETED(spawner), "The region spawner stayed on the map")
	TEST_ASSERT(deck.lgroup && deck.lgroup == shelf.lgroup, "The new pool did not settle at once")
	TEST_ASSERT_EQUAL(deck.liquids.get_volume(), 190, "The low floor missed its level")
	TEST_ASSERT_EQUAL(shelf.liquids.get_volume(), 120, "The shelf had the same depth as the floor")
	TEST_ASSERT(!ledge.liquids && !hall.liquids, "Water crossed a dry ledge")
	TEST_ASSERT_EQUAL(SSliquids.drain_region(deck, 1), 0, "An oversized drain removed part of a pool")
	TEST_ASSERT_EQUAL(SSliquids.flood_region(deck, 18), 0, "A flood removed water")
	TEST_ASSERT_EQUAL(SSliquids.flood_region(deck, 19), 2, "A repeat fill did not find the pool")
	check_inventory(list(deck, shelf), 310)

	hall.add_liquid(/datum/reagent/blood, 20, no_react = TRUE)
	TEST_ASSERT_EQUAL(SSliquids.flood_region(deck, 22), 0, "A flood replaced a chemical spill")
	TEST_ASSERT_NULL(ledge.liquids, "A refused flood crossed the ledge")
	TEST_ASSERT_EQUAL(SSliquids.drain_region(hall), 1, "A drain crossed a dry tile")
	new /obj/effect/spawner/liquids_spawner/puddle(hall)
	TEST_ASSERT_EQUAL(hall.liquids?.get_volume(), ONE_LIQUIDS_HEIGHT, "The original spawner stopped working")
	TEST_ASSERT_EQUAL(SSliquids.flood_region(deck, 22), 4, "The higher level did not reach the hall")
	TEST_ASSERT_EQUAL(hall.lgroup, deck.lgroup, "The old spill stayed separate")
	TEST_ASSERT_EQUAL(ledge.liquids.get_volume(), 30, "The high floor got the wrong depth")
	check_inventory(list(deck, shelf, ledge, hall), 620)
	TEST_ASSERT_EQUAL(SSliquids.drain_region(hall), 4, "The drain missed connected water")
	TEST_ASSERT(!deck.liquids && !shelf.liquids && !ledge.liquids && !hall.liquids, "The drain left a wet effect")
	TEST_ASSERT_EQUAL(sea.liquids, ocean, "A region tool changed the ocean")
	shelf.liquid_height = initial(shelf.liquid_height)
	ledge.liquid_height = initial(ledge.liquid_height)

/datum/unit_test/liquid_pool/water_main
	priority = TEST_LONGER + 3

/datum/unit_test/liquid_pool/water_main/Run()
	var/turf/tile = run_loc_floor_bottom_left
	isolate(list(tile))
	var/underfloor_accessibility = tile.underfloor_accessibility
	tile.underfloor_accessibility = UNDERFLOOR_INTERACTABLE
	var/obj/machinery/atmospherics/pipe/smart/simple/pipe = allocate(__IMPLIED_TYPE__, tile)
	tile.underfloor_accessibility = underfloor_accessibility
	var/datum/round_event/burst_water_main/burst = allocate(__IMPLIED_TYPE__, FALSE)
	pipe.invisibility = INVISIBILITY_MAXIMUM
	TEST_ASSERT_NULL(burst.pipe_near(tile), "The event picked a hidden pipe")
	pipe.invisibility = 0
	ADD_TRAIT(pipe, TRAIT_UNDERFLOOR, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT_NULL(burst.pipe_near(tile), "The event picked a visible pipe below a cover")
	REMOVE_TRAIT(pipe, TRAIT_UNDERFLOOR, TRAIT_SOURCE_UNIT_TESTS)
	burst.pipe = burst.pipe_near(tile)
	TEST_ASSERT_EQUAL(burst.pipe, pipe, "The event missed an exposed maintenance pipe")
	burst.start()
	var/datum/liquid_port/port = burst.leak
	TEST_ASSERT(SSliquids.ports[port], "The main did not register a source")
	SSliquids.run_cycle_now(list(tile))
	TEST_ASSERT_EQUAL(tile.liquids?.get_volume(), port.rate * LIQUID_STEP_SECONDS, "The main did not supply its rated volume")

	var/mob/living/carbon/human/consistent/engineer = allocate(__IMPLIED_TYPE__, tile)
	var/obj/item/wrench/wrench = allocate(__IMPLIED_TYPE__, tile)
	var/obj/item/weldingtool/welder = allocate(__IMPLIED_TYPE__, tile)
	wrench.toolspeed = 0
	welder.toolspeed = 0
	welder.set_welding(TRUE)
	var/fuel = welder.get_fuel()
	SEND_SIGNAL(pipe, COMSIG_ATOM_TOOL_ACT(TOOL_WELDER), engineer, welder)
	TEST_ASSERT_EQUAL(burst.required_tool, TOOL_WRENCH, "A welder bypassed the valve")
	TEST_ASSERT_EQUAL(SEND_SIGNAL(pipe, COMSIG_ATOM_TOOL_ACT(TOOL_WRENCH), engineer, wrench), ITEM_INTERACT_BLOCKING, "The repair also tried to remove the gas pipe")
	TEST_ASSERT(burst.required_tool == TOOL_WELDER && !burst.repair_pending(pipe, TOOL_WRENCH), "The valve accepted a second repair")
	TEST_ASSERT(SSliquids.ports[port], "A wrench alone stopped the leak")
	SEND_SIGNAL(pipe, COMSIG_ATOM_TOOL_ACT(TOOL_WELDER), engineer, welder)
	TEST_ASSERT_EQUAL(welder.get_fuel(), fuel - 1, "The repair used the wrong amount of fuel")
	TEST_ASSERT(QDELETED(port) && !SSliquids.ports[port] && !(burst in SSevents.running), "The repair left a live source")
	TEST_ASSERT(!SEND_SIGNAL(pipe, COMSIG_ATOM_TOOL_ACT(TOOL_WRENCH), engineer, wrench), "The repair blocked later pipe work")

	var/datum/round_event/burst_water_main/timeout = allocate(__IMPLIED_TYPE__)
	timeout.pipe = pipe
	timeout.start()
	timeout.activeFor = timeout.end_when
	timeout.process()
	TEST_ASSERT_NULL(timeout.leak, "The timed event left water on")
	var/datum/round_event/burst_water_main/removed = allocate(__IMPLIED_TYPE__, FALSE)
	removed.pipe = pipe
	removed.start()
	qdel(pipe)
	TEST_ASSERT_NULL(removed.leak, "The source survived its pipe")

/datum/unit_test/liquid_pool/ocean_hull
	priority = TEST_LONGER + 3

/datum/unit_test/liquid_pool/ocean_hull/Run()
	var/turf/shore = run_loc_floor_bottom_left
	var/turf/frame = get_step(shore, EAST)
	var/turf/room = get_step(frame, EAST)
	var/list/tiles = list(shore, frame, room)
	isolate(tiles)
	var/old_turf_type = frame.type
	var/old_baseturfs = frame.baseturfs
	var/datum/round_event/ocean_hull_breach/breach = allocate(__IMPLIED_TYPE__, FALSE)
	breach.hull = frame.ChangeTurf(/turf/closed/wall, flags = CHANGETURF_RECALC_ADJACENT)
	var/dry = breach.inlet(breach.hull)
	set_ocean_level(shore, 0)
	var/obj/effect/abstract/liquid_turf/ocean = SSliquids.get_immutable(/obj/effect/abstract/liquid_turf/immutable/ocean, shore)
	ocean.add_turf(shore)
	var/low = breach.inlet(breach.hull)
	SSliquids.ocean_level_by_z[shore.z] = 80
	var/target = breach.inlet(breach.hull)
	breach.start()
	breach.kill()
	var/open = istype(frame, /turf/open/floor/plating) && shore.atmos_adjacent_turfs?[frame] && frame.atmos_adjacent_turfs?[room]
	for(var/step in 1 to 4)
		SSliquids.run_cycle_now(tiles)
	var/volume = room.liquids?.get_volume()
	clear_liquid_test_tiles(tiles)
	frame.ChangeTurf(old_turf_type, old_baseturfs, CHANGETURF_RECALC_ADJACENT)
	TEST_ASSERT(!dry && !low, "The event picked a dry wall or a sea below deck")
	TEST_ASSERT_EQUAL(target, room, "The event missed a wall between the sea and a lower room")
	TEST_ASSERT(open, "The breach left a closed air edge")
	TEST_ASSERT(volume > 0, "The ocean did not flood the room")
