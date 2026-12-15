/// The obstruction stays with the table, even if the table leaves a shared puddle.
/datum/unit_test/liquid_moving_table/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/end = get_step(start, EAST)
	var/initial_start = start.liquid_height
	var/initial_end = end.liquid_height
	start.add_liquid(/datum/reagent/water, 40, no_react = TRUE)
	end.add_liquid(/datum/reagent/water, 40, no_react = TRUE)
	var/obj/structure/table/reinforced/table = allocate(/obj/structure/table/reinforced, start)
	TEST_ASSERT_EQUAL(start.liquid_height, initial_start + 20, "The table should raise the starting floor")
	var/datum/liquid_group/puddle = new
	puddle.add_to_group(end)
	table.forceMove(end)
	TEST_ASSERT_EQUAL(start.liquid_height, initial_start, "Moving the table left a blockage behind")
	TEST_ASSERT_EQUAL(end.liquid_height, initial_end + 20, "The table should raise the destination floor")
	TEST_ASSERT_NULL(end.lgroup, "The raised tile stayed in its old group")
	table.forceMove(start)
	TEST_ASSERT_EQUAL(end.liquid_height, initial_end, "Moving back left a blockage behind")
	qdel(table)
	TEST_ASSERT_EQUAL(start.liquid_height, initial_start, "Deleting the table left a blockage behind")

/datum/unit_test/liquid_moving_table/Destroy()
	var/turf/end = get_step(run_loc_floor_bottom_left, EAST)
	qdel(run_loc_floor_bottom_left.liquids, TRUE)
	qdel(end.liquids, TRUE)
	return ..()

/// The floor stays dry after a zero dose or a reaction that converts the entire spill to dough.
/datum/unit_test/liquid_empty_spill/Run()
	var/turf/tile = run_loc_floor_bottom_left
	tile.add_liquid_list(list())
	if(tile.liquids)
		TEST_FAIL("An empty list created a liquid effect")
		qdel(tile.liquids, TRUE)
	for(var/as_list in list(FALSE, TRUE))
		if(as_list)
			tile.add_liquid_list(list(/datum/reagent/water = 10, /datum/reagent/consumable/flour = 15))
		else
			tile.add_liquid(/datum/reagent/water, 10, no_react = TRUE)
			tile.add_liquid(/datum/reagent/consumable/flour, 15)
		var/obj/item/food/dough/result = locate() in tile
		TEST_ASSERT_NOTNULL(result, "The spill must have reacted into dough")
		qdel(result)
		if(tile.liquids)
			TEST_FAIL("A fully consumed spill left a liquid effect (list input [as_list])")
			qdel(tile.liquids, TRUE)

	tile.add_liquid_list(list(/datum/reagent/water = 20, /datum/reagent/consumable/flour = 15))
	TEST_ASSERT_EQUAL(tile.liquids?.get_volume(), 10, "A partial reaction should leave the remaining water")

/datum/unit_test/liquid_empty_spill/Destroy()
	qdel(run_loc_floor_bottom_left.liquids, TRUE)
	return ..()

/// An ocean tile can have a pending update when its liquid changes.
/datum/unit_test/liquid_shared_ocean/Run()
	var/turf/tile = run_loc_floor_bottom_left
	var/turf/other = get_step(tile, EAST)
	var/obj/effect/abstract/liquid_turf/immutable/ocean/water = SSliquids.get_immutable(/obj/effect/abstract/liquid_turf/immutable/ocean, tile)
	SSliquids.add_active_turf(tile)
	water.add_turf(tile)
	water.add_turf(other)
	// Repeated callbacks for the same ocean tile must add only one task to the edge queue.
	SSliquids.add_active_turf(tile)
	var/list/room = block(run_loc_floor_bottom_left, run_loc_floor_top_right)
	SSliquids.run_cycle_now(room)
	var/grouped = !isnull(tile.lgroup)
	water.remove_turf(tile)
	var/other_intact = other.liquids == water && (water in other.vis_contents)
	water.remove_turf(other)
	TEST_ASSERT(!grouped, "A queued update treated shared water as a finite puddle")
	TEST_ASSERT(other_intact, "Removing one ocean tile affected its neighbour")

/datum/unit_test/liquid_shared_ocean/Destroy()
	// The breach can also wet adjacent dry tiles.
	clear_liquid_test_tiles(block(run_loc_floor_bottom_left, run_loc_floor_top_right))
	return ..()

/// A new ocean floor can reuse the same ocean effect. No single turf owns that effect.
/datum/unit_test/liquid_ocean_replacement/Run()
	var/turf/tile = get_step(run_loc_floor_bottom_left, NORTH)
	var/old_turf_type = tile.type
	var/old_baseturfs = tile.baseturfs
	tile.ChangeTurf(/turf/open/misc/ocean)
	var/obj/effect/abstract/liquid_turf/ocean = tile.liquids
	tile.ChangeTurf(/turf/open/misc/ocean/rock)
	var/attached = tile.liquids == ocean && (ocean in tile.vis_contents) && SSliquids.active_turfs[tile]
	tile.ChangeTurf(old_turf_type, old_baseturfs, CHANGETURF_INHERIT_AIR)
	var/obj/effect/abstract/liquid_turf/pool = tile.liquids
	var/converted = pool && !pool.immutable && pool.my_turf == tile && pool.get_volume() == ocean.get_volume()
	if(pool?.immutable)
		pool.remove_turf(tile)
	else
		qdel(pool, TRUE)
	TEST_ASSERT(attached, "Reinitializing the same ocean dropped its shared appearance or tick")
	TEST_ASSERT_NULL(ocean.my_turf, "The ocean singleton acquired a tile owner")
	TEST_ASSERT(converted, "An inheriting floor should get its own copy of the water")

/// Use the landing callback with a wet deck and a different ocean floor below it.
/datum/unit_test/liquid_shuttle_landing/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/end = get_step(start, EAST)
	var/old_baseturfs = start.baseturfs
	var/new_baseturfs = end.baseturfs
	start.baseturfs = list(/turf/open/space, /turf/baseturf_skipover/shuttle)
	start.add_liquid(/datum/reagent/water, 160, no_react = TRUE)
	var/obj/effect/abstract/liquid_turf/pool = start.liquids
	end.ChangeTurf(/turf/open/misc/ocean)
	var/obj/effect/abstract/liquid_turf/ocean = end.liquids
	start.onShuttleMove(end, list(), EAST)
	end.lateShuttleMove(start)
	start.baseturfs = old_baseturfs
	end.baseturfs = new_baseturfs
	var/moved = end.liquids == pool && pool.my_turf == end && !start.liquids && pool.get_volume() == 160
	var/detached = end.liquids != ocean && !(ocean in end.vis_contents)
	qdel(pool, TRUE)
	TEST_ASSERT(moved, "Landing on ocean lost the deck's water")
	TEST_ASSERT(detached, "The ocean remained attached under the deck")
