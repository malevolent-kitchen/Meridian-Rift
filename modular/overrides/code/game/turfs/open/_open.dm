#ifdef DOGMOS_IN_PROCESS
/turf/open
	/// The last result list already recorded by Kennel.
	var/list/kennel_last_reaction_results

/turf/open/Initalize_Atmos(time, defer_dogmos_adjacency = FALSE)
	register_dogmos_air()
	return ..()
#endif
