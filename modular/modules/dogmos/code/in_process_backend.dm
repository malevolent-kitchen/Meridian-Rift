#ifdef DOGMOS_IN_PROCESS
/** Adopts the existing native arena; controller recovery must not initialize it twice. */
/datum/controller/subsystem/dogmos/Recover()
	ss_flags |= SS_NO_INIT
	initialized = SSdogmos.initialized
	gases_registered = SSdogmos.gases_registered
	panics_at_startup = SSdogmos.panics_at_startup
	mixture_fusion_enabled = SSdogmos.mixture_fusion_enabled
	SSdogmos.gases_registered = FALSE
	populate_gas_data_overlays()

/** Main-thread reaction callback, including public mixture signals and retirement protection. */
/turf/open/proc/dogmos_react()
	if(QDELETED(src) || !air)
		return
	var/obj/effect/hotspot/previous_hotspot = active_hotspot
	. = air.react(src)
	if((. & (REACTING | VOLATILE_REACTION)) && !QDELETED(src) && isopenturf(src) && air)
		SSair.dogmos_reacted_turfs[src] = TRUE
		// A previous exposure may have exhausted the hotspot before diffusion
		// supplied new fuel. Keep the same effect when this cycle burned again.
		if((. & REACTING) && previous_hotspot && active_hotspot == previous_hotspot && !QDELETED(previous_hotspot) && previous_hotspot.volume <= 1)
			previous_hotspot.refresh_exhausted_fire(air)

/obj/machinery
	/// Stable text identity for frequent Kennel cost samples; never owns another datum.
	var/dogmos_kennel_cost_ref

/** Samples the DreamDaemon host directly. */
/proc/dogmos_process_metrics_snapshot()
	return json_decode(dogmos_in_process_metrics())

/** Reconciles unique native mixtures in one call, preserving gas, energy and member volumes. */
/proc/dogmos_reconcile_pipeline_mixtures(list/datum/gas_mixture/gas_mixture_list)
	equalize_all_gases_in_list(gas_mixture_list)
#endif
