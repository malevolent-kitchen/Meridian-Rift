/// A second consumer must never copy a cache whose first builder has only published an unfinished list.
/// Both fixtures use the real parser, cache builders, copy(), and their existing scheduler yield boundary.
/datum/unit_test/apartment_map_cache_publication
	abstract_type = /datum/unit_test/apartment_map_cache_publication
	var/map_source
	var/first_build_done = FALSE
	var/list/first_build_result

/datum/unit_test/apartment_map_cache_publication/proc/run_first_cache_build(datum/parsed_map/parsed)
	first_build_result = parsed.build_cache(FALSE)
	first_build_done = TRUE

/datum/unit_test/apartment_map_cache_publication/Run()
	var/datum/parsed_map/parsed = new(map_source)
	// INVOKE_ASYNC runs immediately until its first sleep. Force precisely that production CHECK_TICK,
	// then restore the global limit before this test can yield or perform assertions.
	var/original_tick_limit = Master.current_ticklimit
	Master.current_ticklimit = -1
	INVOKE_ASYNC(src, PROC_REF(run_first_cache_build), parsed)
	Master.current_ticklimit = original_tick_limit
	var/first_was_suspended = !first_build_done
	var/datum/parsed_map/copied = parsed.copy()
	var/list/copied_first = copied.modelCache["aa"]
	var/list/copied_second = copied.modelCache["bb"]
	var/copy_is_complete = length(copied.modelCache) == 2 \
		&& islist(copied_first) && islist(copied_second) \
		&& deep_compare_list(copied_first[1], list(/turf/open/floor/plating, /area/space)) \
		&& deep_compare_list(copied_second[1], list(/turf/closed/wall, /area/space))
	// Drain the original worker before either a regression assertion or cleanup can return from this test.
	var/deadline = world.time + 5 SECONDS
	UNTIL(first_build_done || world.time >= deadline)
	var/first_is_complete = first_build_done && length(first_build_result) == 2 \
		&& islist(first_build_result["aa"]) && islist(first_build_result["bb"])
	qdel(copied)
	qdel(parsed)
	TEST_ASSERT(first_was_suspended, "The first real cache builder must yield before the overlapping copy starts.")
	TEST_ASSERT(first_is_complete, "The original cache builder must finish before the fixture retires.")
	TEST_ASSERT(copy_is_complete, "A consumer copying during another cache build must receive both complete models, never the builder's partial publication.")

/datum/unit_test/apartment_tgm_cache_publication_is_atomic
	parent_type = /datum/unit_test/apartment_map_cache_publication
	map_source = "\"aa\" = (\n/turf/open/floor/plating,\n/area/space)\n\"bb\" = (\n/turf/closed/wall,\n/area/space)\n(1,1,1) = {\"\naa\nbb\n\"}\n"

/datum/unit_test/apartment_dmm_cache_publication_is_atomic
	parent_type = /datum/unit_test/apartment_map_cache_publication
	map_source = "\"aa\" = (/turf/open/floor/plating,/area/space)\n\"bb\" = (/turf/closed/wall,/area/space)\n(1,1,1) = {\"\naabb\n\"}\n"

/// A yielding New() must not lend its regex cursor to another parse of the same real map.
/datum/unit_test/apartment_parser_overlap
	abstract_type = /datum/unit_test/apartment_parser_overlap
	var/map_path
	var/expected_models
	var/expected_grids
	var/datum/parsed_map/first_parse
	var/first_parse_done = FALSE

/datum/unit_test/apartment_parser_overlap/proc/run_first_parse()
	first_parse = new(file(map_path))
	first_parse_done = TRUE

/datum/unit_test/apartment_parser_overlap/Run()
	// Pause only the first parser at its first real CHECK_TICK. Restore the global
	// limit immediately, before the second parser or the test itself can yield.
	var/original_tick_limit = Master.current_ticklimit
	Master.current_ticklimit = -1
	INVOKE_ASYNC(src, PROC_REF(run_first_parse))
	Master.current_ticklimit = original_tick_limit
	var/first_was_suspended = !first_parse_done
	var/datum/parsed_map/second_parse = new(file(map_path))
	var/second_is_complete = length(second_parse.grid_models) == expected_models \
		&& length(second_parse.gridSets) == expected_grids && length(second_parse.parsed_bounds) == 6
	var/deadline = world.time + 5 SECONDS
	UNTIL(first_parse_done || world.time >= deadline)
	var/first_is_complete = first_parse_done && length(first_parse.grid_models) == expected_models \
		&& length(first_parse.gridSets) == expected_grids && length(first_parse.parsed_bounds) == 6
	for(var/datum/parsed_map/parsed as anything in list(first_parse, second_parse))
		if(!parsed)
			continue
		parsed.bounds ||= list()
		parsed.parsed_bounds ||= list()
		qdel(parsed)
	TEST_ASSERT(first_was_suspended, "The first real map constructor must yield before starting the second constructor.")
	TEST_ASSERT(first_is_complete, "The first parse of [map_path] must resume with every model and grid intact.")
	TEST_ASSERT(second_is_complete, "The overlapping parse of [map_path] must start at its own first model, not another parser's cursor.")

/datum/unit_test/apartment_parser_overlap_vacant_penthouse
	parent_type = /datum/unit_test/apartment_parser_overlap
	map_path = "modular_nova/modules/condo_apartments/_maps/megabuilding_vacant_penthouse.dmm"
	expected_models = 38
	expected_grids = 37

/datum/unit_test/apartment_parser_overlap_furnished_penthouse
	parent_type = /datum/unit_test/apartment_parser_overlap
	map_path = "modular_nova/modules/condo_apartments/_maps/megabuilding_penthouse.dmm"
	expected_models = 7
	expected_grids = 37

/datum/unit_test/apartment_parser_overlap_small_unit
	parent_type = /datum/unit_test/apartment_parser_overlap
	map_path = "modular_nova/modules/condo_apartments/_maps/district_vacant_unit.dmm"
	expected_models = 3
	expected_grids = 15
