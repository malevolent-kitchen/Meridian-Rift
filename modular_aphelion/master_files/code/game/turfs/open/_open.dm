#ifdef DOGMOS_IN_PROCESS
/turf/open/Initalize_Atmos(time, defer_dogmos_adjacency = FALSE)
	register_dogmos_air()
	return ..()
#endif
