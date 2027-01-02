#ifdef DOGMOS_IN_PROCESS
/** Dogmos scheduling state and bounded active-turf helpers owned by SSair. */
/datum/controller/subsystem/air
	/// Native turf pass including post-processing and planet exchange. Included in cost_turfs.
	var/cost_fdm = 0
	/// Cost of Dogmos' post_process() pass.
	var/cost_post_process = 0
	/// Cost of Dogmos' Katmos equalization pass.
	var/cost_equalize = 0
	/// Pipenets that performed reconciliation during the most recently started pipenet pass.
	var/dogmos_pipenets_reconciled = 0
	/// Candidate mixture references visited by those pipenet reconciliations.
	var/dogmos_pipenet_mixtures_reconciled = 0
	/// Maximum FDM iterations per Dogmos processing call.
	var/share_max_steps = 4
	/// Whether the Katmos pressure equalizer runs after FDM.
	var/equalize_enabled = TRUE
	/// Whether space-adjacent heat loss uses blackbody radiation instead of the gameplay sink.
	var/realistic_space_radiation = TRUE
	/// Sole owner of bounded diagnostics, pin membership and diagnostic policy.
	var/datum/dogmos_diagnostics/diagnostics = new
	/// Fraction shared with planetary atmosphere per FDM cycle.
	var/planet_share_ratio = 0.125
	/// Turfs last flagged as low pressure by Dogmos.
	var/low_pressure_turfs = 0
	/// Turfs last flagged as high pressure by Dogmos.
	var/high_pressure_turfs = 0
	/// Pressure delta at which Dogmos considers a group converged.
	var/excited_group_pressure_goal = 0.5
	/// Turfs processed by the last excited-group pass.
	var/num_group_turfs_processed = 0
	/// Maximum turfs touched by one Katmos equalization pass.
	var/equalize_hard_turf_limit = 2000
	/// Turfs processed by the last Katmos equalization pass.
	var/num_equalize_processed = 0
	/// Entries already visited in the current pass over the fixed snapshot.
	var/dogmos_active_cursor = 0
	/// The native call runs exactly once between exposure and settlement.
	var/dogmos_native_dispatched = FALSE
	/// Turfs that reacted during this active phase and must remain active for another evaluation.
	var/list/dogmos_reacted_turfs = list()
	/// Fixed initial active set, retained through maintenance, native stages and visual refresh.
	var/list/dogmos_visual_refresh_batch = list()
	/// Flat, uniquely-prioritised view of gas_reactions. Read by Dogmos; see init_dogmos_reactions().
	var/list/dogmos_reactions = list()

/// Heat submissions can be deferred while the worker is busy.
/datum/controller/subsystem
	var/resume_after = 0

/datum/controller/subsystem/air/proc/pause_until_next_tick()
	resume_after = world.time + world.tick_lag
	return pause()

/// Exposure and settlement can change the live list. Advance before any callbacks.
/datum/controller/subsystem/air/proc/walk_active_turfs()
	var/list/snapshot = dogmos_visual_refresh_batch
	while(dogmos_active_cursor < length(snapshot))
		if(MC_TICK_CHECK)
			return
		var/turf/open/active_turf = snapshot[++dogmos_active_cursor]
		if(QDELETED(active_turf) || !isopenturf(active_turf) || !active_turf.air)
			remove_from_active(active_turf)
		else if(active_turf.excited)
			active_turf.current_cycle = times_fired
			active_turf.temperature_expose(active_turf.air, active_turf.air.return_temperature())
			if(!QDELETED(active_turf) && isopenturf(active_turf) && active_turf.air)
				// Wake differing neighbors before diffusion. Reactions can still prevent retirement.
				__turf_settled(active_turf)

/datum/controller/subsystem/air/proc/refresh_dogmos_visuals()
	var/list/snapshot = dogmos_visual_refresh_batch
	while(dogmos_active_cursor < length(snapshot))
		if(MC_TICK_CHECK)
			return
		var/turf/open/active_turf = snapshot[++dogmos_active_cursor]
		if(QDELETED(active_turf) || !isopenturf(active_turf) || !active_turf.air)
			continue
		if(active_turf.excited && __turf_settled(active_turf) && !dogmos_reacted_turfs[active_turf])
			remove_from_active(active_turf)
		active_turf.update_visuals()
		diagnostics.check_kennel_reaction_of_interest(active_turf)
	dogmos_visual_refresh_batch.Cut()
	dogmos_reacted_turfs.Cut()

/obj/machinery/airalarm
	/// The active thresholds at the last sample, independent of manual alarms and resets.
	var/list/dogmos_alerts

// Native mixing can change a sleeping turf without producing COMSIG_TURF_EXPOSE.
/obj/machinery/airalarm/process()
	if(my_area)
		check_danger(environment = get_enviroment(), polling = TRUE)
	return ..()

/obj/machinery/atmospherics/components/unary/vent_scrubber
	processing_flags = START_PROCESSING_ON_INIT

/obj/machinery/atmospherics/components/unary/vent_scrubber/process()
	if(on && nodes[1])
		atmos_conditions_changed()

/obj/machinery/door/firedoor
	/// Remember which sides have been safe, even if another door in the row clears a hazard.
	var/dogmos_safe_sides = NONE

/obj/machinery/door/firedoor/proc/dogmos_record_safe_side(turf/side)
	if(get_dist(src, side) > 1)
		return
	var/direction = get_dir(src, side)
	if(!direction || (direction in GLOB.cardinals))
		dogmos_safe_sides |= 1 << direction

/obj/machinery/door/firedoor/proc/dogmos_check_sides()
	var/static/list/directions = list(NONE, NORTH, SOUTH, EAST, WEST)
	for(var/direction in directions)
		var/turf/open/side = direction ? get_step(src, direction) : loc
		var/side_bit = 1 << direction
		if(!istype(side))
			dogmos_safe_sides &= ~side_bit
			continue
		if(!side.air || !(side.flags_1 & INITIALIZED_1) || !TURF_SHARES(side) || (side in issue_turfs))
			continue
		if(!check_atmos(side))
			dogmos_safe_sides |= side_bit
		else if(dogmos_safe_sides & side_bit)
			process_results(side)

/obj/machinery/door/firedoor/process()
	dogmos_check_sides()
	if(length(issue_turfs))
		for(var/turf/problem as anything in issue_turfs.Copy())
			process_results(problem)
#endif
