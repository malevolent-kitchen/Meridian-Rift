/// At large mole counts the absolute pressure tolerance rounds away in DM floats.
/datum/unit_test/dogmos_pressure_boundary

/datum/unit_test/dogmos_pressure_boundary/Run()
	var/datum/gas_mixture/air = allocate(/datum/gas_mixture)
	// x * (x - 2**23) has an exact positive root at the lower bound.
	TEST_ASSERT_EQUAL(air.gas_pressure_quadratic(1, -8388608, 0, 8388608, 8389632), 8388608, "The quadratic solver must accept an exact boundary root.")
	TEST_ASSERT_EQUAL(air.gas_pressure_approximate(1, -8388608, 0, 8388608, 8389632), 8388608, "The fallback solver must accept an exact boundary root.")
	TEST_ASSERT_EQUAL(air.gas_pressure_quadratic(1, -3, -4, 0, 4), 4, "The upper boundary is inclusive too.")
	TEST_ASSERT_EQUAL(air.gas_pressure_quadratic(1, -3, -4, 0, 5), 4, "Ordinary interior roots must be unchanged.")

#ifdef DOGMOS_IN_PROCESS
/// Cold fire must stop below the terminal temperature, even with leftover fuel.
/datum/unit_test/dogmos_cold_fire_spread
	parent_type = /datum/unit_test/dogmos_hotspot_reignition
	/// Restrict this synchronous fixture to a single ordinary neighboring test turf.
	var/list/original_adjacency

/datum/unit_test/dogmos_cold_fire_spread/Run()
	fire_turf = run_loc_floor_bottom_left
	original_air = allocate(/datum/gas_mixture, CELL_VOLUME)
	original_air.copy_from(fire_turf.air)
	original_reaction_results = fire_turf.air.reaction_results
	original_reacted = SSair.dogmos_reacted_turfs[fire_turf]
	original_excited = fire_turf.excited
	original_adjacency = fire_turf.atmos_adjacent_turfs
	var/turf/open/neighbor = get_step(fire_turf, EAST)
	TEST_ASSERT(istype(neighbor) && !neighbor.active_hotspot, "Cold-fire fixture needs a clear adjacent turf.")
	TEST_ASSERT(neighbor.air.get_moles(/datum/gas/freon) < 0.5, "Neighbor must not sustain a cold hotspot.")
	fire_turf.atmos_adjacent_turfs = list(neighbor)
	fire_turf.air.clear()
	fire_turf.air.set_moles(/datum/gas/freon, 100)
	fire_turf.air.set_moles(/datum/gas/oxygen, 100)
	fire_turf.air.set_temperature(150)
	fire_turf.hotspot_expose(150, CELL_VOLUME)
	var/obj/effect/hotspot/cold_hotspot = fire_turf.active_hotspot
	TEST_ASSERT_NOTNULL(cold_hotspot, "Failed to create the cold hotspot.")
	cold_hotspot.just_spawned = FALSE
	cold_hotspot.volume = CELL_VOLUME
	fire_turf.air.reaction_results = list(/datum/gas_reaction/standard/freonfire = 1)
	fire_turf.air.set_temperature(TCMB)
	cold_hotspot.process()
	TEST_ASSERT(QDELETED(cold_hotspot), "Residual reaction results kept a sub-terminal hotspot alive.")
	fire_turf.hotspot_expose(TCMB, CELL_VOLUME)
	TEST_ASSERT_NULL(fire_turf.active_hotspot, "Sub-terminal freon must not ignite.")
	TEST_ASSERT_EQUAL(fire_turf.air.return_temperature(), TCMB, "Spreading must not heat or cool the source mixture.")
	TEST_ASSERT(!neighbor.active_hotspot, "A neighbor without freon must not sustain cold fire.")

/datum/unit_test/dogmos_cold_fire_spread/Destroy()
	if(fire_turf)
		fire_turf.atmos_adjacent_turfs = original_adjacency
	original_adjacency = null
	return ..()
#endif
