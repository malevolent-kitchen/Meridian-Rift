#ifdef DOGMOS_IN_PROCESS
/** Verifies adjacency flags and heat-graph refresh on a real multi-turf layout. */
/datum/unit_test/dogmos_turf_adjacency_sync

/datum/unit_test/dogmos_turf_adjacency_sync/Run()
	var/turf/open/floor = run_loc_floor_bottom_left
	TEST_ASSERT(istype(floor), "The unit test run location is not an open turf - this test needs one.")

	floor.immediate_calculate_adjacent_turfs()

	TEST_ASSERT(islist(floor.atmos_adjacent_turfs) && length(floor.atmos_adjacent_turfs), \
		"A station floor has no atmos_adjacent_turfs after a rebuild - this test needs at least one real open neighbor to check anything.")

	for(var/turf/neighbor as anything in floor.atmos_adjacent_turfs)
		var/flag_value = floor.atmos_adjacent_turfs[neighbor]
		TEST_ASSERT(flag_value == TRUE || flag_value == DOGMOS_ADJACENT_FIRELOCK, "Every connected edge must be visible to DM callers.")

	var/turf/open/middle = get_step(floor, EAST)
	var/turf/open/farther = get_step(middle, EAST)
	TEST_ASSERT(istype(middle) && istype(farther), "The room traversal regression needs three adjacent open turfs.")
	middle.immediate_calculate_adjacent_turfs()
	farther.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(floor in middle.atmos_adjacent_turfs, "The traversal fixture needs a registered reverse edge.")
	TEST_ASSERT_EQUAL(middle.atmos_adjacent_turfs[floor], TRUE, "The traversal fixture must exercise an ordinary edge.")
	TEST_ASSERT(TURFS_CAN_SHARE(floor, middle), "A registered adjacent turf was treated as disconnected by TURFS_CAN_SHARE.")
	TEST_ASSERT(floor.wind_path_to(middle), "VINDE missed a direct atmos connection.")
	var/list/room = detect_room(floor)
	TEST_ASSERT(farther in room, "Room detection did not traverse beyond the origin's immediate neighbors.")

	var/turf/open/north = get_step(floor, NORTH)
	var/turf/open/diagonal = get_step(floor, NORTHEAST)
	TEST_ASSERT(istype(north) && istype(diagonal), "The diagonal regression needs an open two-by-two square.")
	north.immediate_calculate_adjacent_turfs()
	diagonal.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(north in floor.atmos_adjacent_turfs, "The diagonal fixture needs both cardinal routes from the origin.")
	TEST_ASSERT(middle in diagonal.atmos_adjacent_turfs, "The diagonal fixture needs a connected east route.")
	TEST_ASSERT(north in diagonal.atmos_adjacent_turfs, "The diagonal fixture needs a connected north route.")
	TEST_ASSERT_EQUAL(diagonal.atmos_adjacent_turfs[middle], TRUE, "The first diagonal route must exercise an ordinary edge.")
	TEST_ASSERT_EQUAL(diagonal.atmos_adjacent_turfs[north], TRUE, "The second diagonal route must exercise an ordinary edge.")
	TEST_ASSERT(!(diagonal in floor.get_atmos_adjacent_turfs()), "Cardinal-only adjacency unexpectedly included a diagonal.")
	TEST_ASSERT(diagonal in floor.get_atmos_adjacent_turfs(alldir = TRUE), "Diagonal adjacency discarded connected edges.")

	// Remove one route only for this synchronous lookup, restoring the real graph before asserting.
	var/list/original_diagonal_adjacency = diagonal.atmos_adjacent_turfs
	diagonal.atmos_adjacent_turfs = original_diagonal_adjacency.Copy()
	diagonal.atmos_adjacent_turfs -= north
	var/list/one_diagonal_route = floor.get_atmos_adjacent_turfs(alldir = TRUE)
	diagonal.atmos_adjacent_turfs = original_diagonal_adjacency
	TEST_ASSERT(!(diagonal in one_diagonal_route), "Diagonal adjacency accepted only one route from the diagonal turf.")

	var/list/original_floor_adjacency = floor.atmos_adjacent_turfs
	floor.atmos_adjacent_turfs = original_floor_adjacency.Copy()
	floor.atmos_adjacent_turfs -= north
	var/list/one_origin_route = floor.get_atmos_adjacent_turfs(alldir = TRUE)
	floor.atmos_adjacent_turfs = original_floor_adjacency
	TEST_ASSERT(!(diagonal in one_origin_route), "Diagonal adjacency accepted only one route from the origin turf.")

	TEST_ASSERT_EQUAL(floor.conductivity_blocked_directions & (UP | DOWN), UP | DOWN, "A floor must not conduct heat to another z-level.")
	TEST_ASSERT_EQUAL(floor.conductivity_blocked_directions & ALL_CARDINALS, ALL_CARDINALS & ~floor.conductivity_directions(), "The floor has stale cardinal heat edges.")

	TEST_ASSERT(dogmos_wait_for_stage_boundary(), "Native adjacency work did not settle before deferred initialization.")
	TEST_ASSERT(!isnull(middle.dogmos_heat_temperature()), "The omitted neighbor must initially have a native heat node.")
	var/original_conductivity = middle.thermal_conductivity
	var/original_middle_cycle = middle.current_cycle
	var/original_floor_cycle = floor.current_cycle
	var/original_excited = floor.excited
	middle.thermal_conductivity = 0
	middle.current_cycle = 0
	floor.Initalize_Atmos(-1, defer_dogmos_adjacency = TRUE)
	var/source_registered = floor.dogmos_air_registration_is_current()
	var/omitted_neighbor_updated = isnull(middle.dogmos_heat_temperature())
	floor.sync_dogmos_adjacency()
	var/reciprocal = (middle in floor.atmos_adjacent_turfs) && (floor in middle.atmos_adjacent_turfs)
	var/ordinary_edges = floor.atmos_adjacent_turfs[middle] == TRUE && middle.atmos_adjacent_turfs[floor] == TRUE
	var/masks_current = (floor.conductivity_blocked_directions & (UP | DOWN)) == (UP | DOWN) && (floor.conductivity_blocked_directions & ALL_CARDINALS) == (ALL_CARDINALS & ~floor.conductivity_directions())
	// Restore before asserting so a failed regression leaves no stale fixture metadata behind.
	middle.thermal_conductivity = original_conductivity
	middle.current_cycle = original_middle_cycle
	floor.current_cycle = original_floor_cycle
	floor.excited = original_excited
	floor.immediate_calculate_adjacent_turfs()
	var/runtime_neighbor_restored = !isnull(middle.dogmos_heat_temperature())
	dogmos_restore_fixture_scheduling()
	TEST_ASSERT(source_registered, "Deferred initialization lost the source's initial native registration.")
	TEST_ASSERT(omitted_neighbor_updated, "Deferred initialization skipped a changed neighbor outside its final sweep.")
	TEST_ASSERT(reciprocal && ordinary_edges && masks_current, "Deferred initialization did not retain reciprocal adjacency and current conductivity masks.")
	TEST_ASSERT(runtime_neighbor_restored, "The ordinary runtime rebuild did not restore the omitted neighbor's heat node.")
#endif
