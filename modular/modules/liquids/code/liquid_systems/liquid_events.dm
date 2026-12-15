/// Both events require an admin trigger. A breach permanently removes one hull wall.
/datum/round_event_control/burst_water_main
	name = "Burst Water Main"
	description = "A water main floods maintenance for five minutes unless the crew fixes it with a wrench and a welder."
	typepath = /datum/round_event/burst_water_main
	category = EVENT_CATEGORY_ENGINEERING
	weight = 0
	max_occurrences = 0

/datum/round_event/burst_water_main
	end_when = 150
	fakeable = FALSE
	/// The air pipe marks the repair site. Its gas network stays intact.
	var/obj/machinery/atmospherics/pipe/pipe
	var/datum/liquid_port/leak
	var/required_tool = TOOL_WRENCH

/datum/round_event/burst_water_main/setup()
	var/list/locations = GLOB.generic_maintenance_landmarks.Copy()
	while(length(locations))
		var/turf/center = get_turf(pick_n_take(locations))
		if(!is_station_level(center.z) || !istype(center.loc, /area/station/maintenance))
			continue
		pipe = pipe_near(center)
		if(pipe)
			return

	// Some maps have no exposed pipes near a landmark.
	locations = get_area_turfs(/area/station/maintenance, subtypes = TRUE)
	shuffle_inplace(locations)
	for(var/turf/open/tile in locations)
		if(!is_station_level(tile.z))
			continue
		for(var/obj/machinery/atmospherics/pipe/candidate in tile)
			if(can_leak(candidate))
				pipe = candidate
				return

/datum/round_event/burst_water_main/proc/pipe_near(turf/center)
	for(var/obj/machinery/atmospherics/pipe/candidate in range(3, center))
		if(get_area(candidate) == center.loc && can_leak(candidate))
			return candidate

/datum/round_event/burst_water_main/proc/can_leak(obj/machinery/atmospherics/pipe/candidate)
	if(QDELETED(candidate) || candidate.invisibility || !candidate.alpha || !candidate.mouse_opacity || HAS_TRAIT(candidate, TRAIT_UNDERFLOOR) || candidate.IsObscured())
		return FALSE
	if(!SSliquids.region_tile(candidate.loc, LIQUID_HEIGHT_CONSIDER_FULL_TILE))
		return FALSE
	for(var/datum/round_event/burst_water_main/other in SSevents.running)
		if(other != src && other.pipe == candidate)
			return FALSE
	return TRUE

/datum/round_event/burst_water_main/start()
	if(!can_leak(pipe))
		message_admins("Burst Water Main cancelled. No exposed maintenance pipe was available.")
		end_when = 0
		return
	leak = new(pipe.loc, 50)
	pipe.add_filter("burst_water_main", 1, outline_filter(1, COLOR_CYAN))
	RegisterSignal(pipe, COMSIG_ATOM_EXAMINE, PROC_REF(examine_pipe))
	RegisterSignals(pipe, list(COMSIG_QDELETING, COMSIG_MOVABLE_MOVED), PROC_REF(lost_pipe))
	RegisterSignals(pipe, list(COMSIG_ATOM_TOOL_ACT(TOOL_WRENCH), COMSIG_ATOM_TOOL_ACT(TOOL_WELDER)), PROC_REF(repair_pipe))
	playsound(pipe, 'sound/effects/bigsplash.ogg', 70, TRUE)
	message_admins("Water main burst at [ADMIN_VERBOSEJMP(pipe)].")

/datum/round_event/burst_water_main/announce(fake)
	if(leak)
		priority_announce("A water main burst in [get_area(pipe)]. Find the air pipe marked in cyan. Tighten the valve with a wrench, then seal the leak with a welder.", "[command_name()] Engineering Division")

/datum/round_event/burst_water_main/proc/examine_pipe(obj/machinery/source, mob/user, list/examine_list)
	SIGNAL_HANDLER
	if(required_tool == TOOL_WRENCH)
		examine_list += span_warning("Water sprays from a broken main beside this pipe. Tighten its valve with a wrench.")
	else
		examine_list += span_warning("The valve is tight. Seal the water main with a welder.")

/datum/round_event/burst_water_main/proc/repair_pipe(obj/machinery/source, mob/living/user, obj/item/tool)
	SIGNAL_HANDLER
	if(tool.tool_behaviour != required_tool)
		source.balloon_alert(user, required_tool == TOOL_WRENCH ? "wrench the valve first!" : "needs a welder!")
	else
		INVOKE_ASYNC(src, PROC_REF(use_repair_tool), source, user, tool)
	return ITEM_INTERACT_BLOCKING

/// Another engineer can finish the same step while the tool is in use.
/datum/round_event/burst_water_main/proc/repair_pending(obj/machinery/source, step)
	return source == pipe && required_tool == step

/datum/round_event/burst_water_main/proc/use_repair_tool(obj/machinery/source, mob/living/user, obj/item/tool)
	var/step = tool.tool_behaviour
	var/fuel = step == TOOL_WELDER ? 1 : 0
	if(!tool.tool_start_check(user, fuel))
		return
	if(!tool.use_tool(source, user, 3 SECONDS, amount = fuel, volume = 50, extra_checks = CALLBACK(src, PROC_REF(repair_pending), source, step)))
		return
	if(step == TOOL_WRENCH)
		required_tool = TOOL_WELDER
		source.balloon_alert(user, "valve tight, weld the seam!")
		return
	source.balloon_alert(user, "water main sealed")
	kill()

/datum/round_event/burst_water_main/proc/lost_pipe()
	SIGNAL_HANDLER
	kill()

/// A global event cancellation skips end(). Release the source on every exit.
/datum/round_event/burst_water_main/kill()
	processing = FALSE
	if(leak)
		UnregisterSignal(pipe, list(COMSIG_QDELETING, COMSIG_MOVABLE_MOVED, COMSIG_ATOM_EXAMINE, COMSIG_ATOM_TOOL_ACT(TOOL_WRENCH), COMSIG_ATOM_TOOL_ACT(TOOL_WELDER)))
		if(!QDELETED(pipe))
			pipe.remove_filter("burst_water_main")
		QDEL_NULL(leak)
	pipe = null
	return ..()

/datum/round_event/burst_water_main/Destroy()
	kill()
	return ..()

/datum/round_event_control/ocean_hull_breach
	name = "Ocean Hull Breach"
	description = "Opens one station wall between the ocean and a lower deck. The crew must seal the breach to stop the flood."
	typepath = /datum/round_event/ocean_hull_breach
	category = EVENT_CATEGORY_ENGINEERING
	weight = 0
	max_occurrences = 0

/datum/round_event/ocean_hull_breach
	fakeable = FALSE
	var/turf/closed/wall/hull
	var/turf/interior

/datum/round_event/ocean_hull_breach/setup()
	var/list/candidates = list()
	for(var/turf/closed/wall/wall in GLOB.station_turfs)
		var/turf/room = inlet(wall)
		if(istype(room?.loc, /area/station))
			candidates += wall
	if(length(candidates))
		hull = pick(candidates)

/// The new floor must admit water from the sea and lead into a lower room.
/datum/round_event/ocean_hull_breach/proc/inlet(turf/closed/wall/wall)
	if(!istype(wall))
		return
	for(var/direction in GLOB.cardinals)
		var/turf/sea = get_step(wall, direction)
		if(!istype(sea?.liquids, /obj/effect/abstract/liquid_turf/immutable/ocean))
			continue
		var/turf/room = get_step(wall, REVERSE_DIR(direction))
		var/head = sea.liquids.get_head(sea)
		if(head <= 0 || !SSliquids.region_tile(room, head) || room.liquids?.get_head(room) >= head)
			continue
		return room

/datum/round_event/ocean_hull_breach/start()
	interior = inlet(hull)
	if(!interior)
		message_admins("Ocean Hull Breach cancelled. No station wall separates a lower room from the sea.")
		return
	var/turf/opening = hull.ChangeTurf(/turf/open/floor/plating, flags = CHANGETURF_RECALC_ADJACENT)
	playsound(opening, 'sound/effects/bigsplash.ogg', 80, TRUE)
	message_admins("Ocean hull breach at [ADMIN_VERBOSEJMP(opening)].")

/datum/round_event/ocean_hull_breach/announce(fake)
	if(interior)
		priority_announce("Hull breach in [get_area(interior)]. Seal the opening to stop the flood. Evacuate low decks.", "[command_name()] Engineering Division")
