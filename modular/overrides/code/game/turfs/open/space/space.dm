#ifdef DOGMOS_IN_PROCESS
/** Registers a touched space turf as an immutable Dogmos graph boundary. */
/turf/open/space/register_dogmos_air(remove_uninitialized)
	// A boundary registration omits the heat graph, so retire any previous floor first.
	if(remove_uninitialized)
		update_air_ref(DOGMOS_SIMULATION_REMOVE)
	if(isnull(dogmos_registration_generation))
		mark_dogmos_turf_replacement(initial_registration = TRUE)
	if(!air)
		// Map loading can reach this before the shared space mixture exists.
		return
	// Space shares one immutable mixture, so Rust registers it as a boundary only.
	update_air_ref(DOGMOS_SIMULATION_SPACE_BOUNDARY)
	dogmos_registered_mixture_slot = air._extools_pointer_gasmixture
	dogmos_registered_mixture_generation = dogmos_registration_generation

/** Ensures a touched space turf has a gas-graph boundary before adjacency updates. */
/turf/open/space/sync_dogmos_adjacency()
	if(!dogmos_air_registration_is_current(register_space_boundary = TRUE))
		register_dogmos_air()
	__update_auxtools_turf_adjacency_info(world.maxx, world.maxy)
#endif
