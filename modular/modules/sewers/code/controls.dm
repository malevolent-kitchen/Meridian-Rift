// The cabinet in sewer_junction.dmm sets the initial water level. From then on only
// the valve ports, door air paths and the ordinary liquid subsystem move water.
/obj/structure/sewer_controls
	name = "sewer junction controls"
	desc = "A wash cycle selector and a pair of valve switches. Examine it to check the current cycle."
	icon = 'modular/modules/sewers/icons/machinery.dmi'
	icon_state = "sstation"
	anchored = TRUE
	density = TRUE
	/// Each value is the exact connection the cabinet opened. Never close a hand-reopened wheel.
	var/list/connections = list()
	/// The solid door swings open during the last second of the wash.
	var/obj/structure/mineral_door/sewer/old/release_door
	var/cycle
	var/steps_left = 0
	var/resetting = FALSE

/obj/structure/sewer_controls/examine(mob/user)
	. = ..()
	if(cycle)
		. += span_notice("[cycle] has [steps_left] liquid steps left. Select Stop to let the current settle.")
	else
		. += span_notice("Select Fill for the west inlet, Valves for circulation, or Doors to flush the service bays.")

/obj/structure/sewer_controls/attack_ghost(mob/user)
	if(check_rights_for(user.client, R_DEBUG))
		return interact(user)
	return ..()

/obj/structure/sewer_controls/interact(mob/user)
	var/choice = tgui_input_list(user, "Each start resets the room and shuts both doors. Stop leaves the water where it is.", "Sewer junction", list(
		"Fill", "Valves", "Doors", "Stop", "Dry", "Normal", "Flood", "Deep",
	))
	if(!choice || QDELETED(src) || QDELETED(user))
		return
	if(isobserver(user) ? !check_rights_for(user.client, R_DEBUG) : !user.can_perform_action(src, FORBID_TELEKINESIS_REACH))
		return
	var/problem = select_cycle(choice)
	if(problem)
		to_chat(user, span_warning(problem))
	else
		to_chat(user, span_notice("Junction controls set to [choice]."))
	return TRUE

/// Validate the entire template before draining even one puddle. Two nearby copies
/// can share an area, so scope the controls to the 27 by 15 room around (12, 13).
/obj/structure/sewer_controls/proc/select_cycle(choice)
	if(resetting)
		return "The doors are still closing."
	if(choice == "Stop")
		stop_cycle()
		return
	var/static/list/levels = list("Fill" = -30, "Valves" = -8, "Doors" = 0, "Dry" = -30, "Normal" = -8, "Flood" = 9, "Deep" = 30)
	if(!(choice in levels))
		return "Unknown setting."
	var/turf/corner = locate(x - 11, y - 12, z)
	var/turf/opposite = locate(x + 15, y + 2, z)
	if(!corner || !opposite || !istype(get_area(src), /area/misc/sewer))
		return "The cabinet is outside the junction."
	var/list/room = block(corner, opposite)
	var/obj/structure/sewer_pipe/valve/inlet
	var/obj/structure/sewer_pipe/valve/outlet/outlet
	var/obj/structure/mineral_door/sewer/old/door
	var/obj/structure/mineral_door/sewer/prison/bars
	var/obj/structure/liquid_pump/sewer/pump
	for(var/turf/tile as anything in room)
		if(istype(tile, /turf/closed/wall/sewer))
			continue
		if(!istype(tile, /turf/open/floor/plating/sewer) || tile.x == corner.x || tile.x == opposite.x || tile.y == corner.y || tile.y == opposite.y)
			return "The junction is no longer sealed."
		if(tile.liquids && (tile.liquids.immutable || tile.liquids.get_mix().fractions[/datum/reagent/water] != 1))
			return "The room must contain only fresh water."
		if(tile.lgroup?.split)
			return "Wait for the water to separate."
		var/obj/structure/sewer_pipe/valve/valve = locate() in tile
		if(valve?.type == /obj/structure/sewer_pipe/valve)
			inlet = valve
		else if(istype(valve, /obj/structure/sewer_pipe/valve/outlet))
			outlet = valve
		door ||= locate(/obj/structure/mineral_door/sewer/old) in tile
		bars ||= locate(/obj/structure/mineral_door/sewer/prison) in tile
		pump ||= locate(/obj/structure/liquid_pump/sewer) in tile
	if(!inlet || !outlet || !door?.anchored || !bars?.anchored || !pump?.anchored)
		return "A valve, door or pump needs attention."
	var/obj/structure/sewer_pipe/valve/flush/west = locate() in get_step(door, NORTH)
	var/obj/structure/sewer_pipe/valve/flush/east = locate() in get_step(bars, NORTH)
	if(!west || !east)
		return "Both bay feeds must be in place."
	if(door.isSwitchingStates || bars.isSwitchingStates || (locate(/mob/living) in door.loc) || (locate(/mob/living) in bars.loc))
		return "Clear both doorways and wait for the doors to stop."

	stop_cycle()
	for(var/obj/structure/sewer_pipe/valve/valve as anything in list(inlet, outlet, west, east))
		if(valve.port)
			valve.close_valve()
	if(pump.turned_on)
		pump.toggle_working()
	// Drain before closing the doors so a wet threshold cannot trap part of a pool.
	for(var/turf/open/tile in room)
		if(tile.liquids && !SSliquids.drain_region(tile, length(room)))
			return "The water is still settling."
	resetting = TRUE
	door.Close()
	bars.Close()
	resetting = FALSE
	if(QDELETED(src) || !door?.density || !bars?.density)
		return "The doors could not close."
	var/level = levels[choice]
	if(level > -30 && !SSliquids.flood_region(inlet.loc, level, length(room)))
		return "The channel could not be primed."

	switch(choice)
		if("Fill")
			return start_cycle(choice, 725, list(inlet))
		if("Valves")
			return start_cycle(choice, 365, list(inlet, outlet))
		if("Doors")
			// Build head for 30 seconds and keep feeding during the one-second opening.
			return start_cycle(choice, 31, list(east, west), door)

/obj/structure/sewer_controls/proc/start_cycle(choice, steps, list/valves, obj/structure/mineral_door/sewer/old/door)
	for(var/obj/structure/sewer_pipe/valve/valve as anything in valves)
		if(!valve.open_valve())
			stop_cycle()
			return "A valve is blocked."
		connections[valve] = valve.port
	cycle = choice
	steps_left = steps
	release_door = door
	RegisterSignal(SSliquids, COMSIG_LIQUID_PORTS_FINISHED, PROC_REF(on_step))

/// Wait for both ports to publish before stopping either one. A partial step or
/// a snapshot taken before the valves opened does not count against the cycle.
/obj/structure/sewer_controls/proc/on_step(datum/controller/subsystem/liquids/source, datum/liquid_flow_step/step)
	SIGNAL_HANDLER
	for(var/obj/structure/sewer_pipe/valve/valve as anything in connections)
		var/datum/liquid_port/port = connections[valve]
		if(QDELETED(valve) || valve.port != port)
			stop_cycle()
			return
		if(!step.ports[port] || (step.region && !(port.tile in step.region)))
			return
	steps_left--
	if(!steps_left)
		stop_cycle()
		return
	var/obj/structure/mineral_door/sewer/old/door = release_door
	if(steps_left == 1 && !QDELETED(door) && door.anchored && !door.door_opened && !door.isSwitchingStates)
		INVOKE_ASYNC(door, TYPE_PROC_REF(/obj/structure/mineral_door, Open))

/obj/structure/sewer_controls/proc/stop_cycle()
	if(cycle)
		UnregisterSignal(SSliquids, COMSIG_LIQUID_PORTS_FINISHED)
	for(var/obj/structure/sewer_pipe/valve/valve as anything in connections)
		if(!QDELETED(valve) && valve.port == connections[valve])
			valve.close_valve()
	connections.Cut()
	cycle = null
	steps_left = 0
	release_door = null

/obj/structure/sewer_controls/Destroy()
	stop_cycle()
	return ..()
