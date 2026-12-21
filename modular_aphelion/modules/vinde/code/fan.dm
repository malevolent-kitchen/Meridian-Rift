/// Maximum pressure rise across the impeller, in kPa.
#define FAN_PRESSURE_RISE 4

/// This index maps each tile in a fan current to the fans that move air through it.
GLOBAL_LIST_EMPTY(vinde_currents)

/// A powered axial fan. Its grille passes air, but keeps objects out of the impeller.
/obj/machinery/ventilation_fan
	name = "ventilation fan"
	desc = "A reversible duct fan behind a steel grille."
	icon = 'modular_aphelion/modules/vinde/icons/fan.dmi'
	icon_state = "stopped"
	density = TRUE
	can_atmos_pass = ATMOS_PASS_YES
	power_channel = AREA_USAGE_ENVIRON
	use_power = ACTIVE_POWER_USE
	active_power_usage = BASE_MACHINE_ACTIVE_CONSUMPTION
	idle_power_usage = BASE_MACHINE_IDLE_CONSUMPTION
	processing_flags = NONE
	/// The switch keeps its position through a power failure.
	var/switched_on = TRUE
	/// This limit sets the exhaust range in tiles at full flow. Suction reaches half that distance.
	var/jet_range = 6
	/// Each tile maps to the direction bits for the exits that carry air from it.
	var/list/current
	/// This list gives the fraction of the jet that reaches each tile after a fork. Tiles without an entry get full flow.
	var/list/shares
	/// This fraction of the rated air volume passed through the fan on the last atmos tick.
	var/flow = 0
	/// This cooldown keeps the fan sound pulses at least 2.4 seconds apart.
	COOLDOWN_DECLARE(sound_cooldown)

/// A long-throw installation for branching tunnels.
/obj/machinery/ventilation_fan/ducted
	name = "ducted ventilation fan"
	jet_range = 16

/obj/machinery/ventilation_fan/Initialize(mapload)
	. = ..()
	update_fan()

/obj/machinery/ventilation_fan/Destroy(force)
	set_current(null)
	SSair.stop_processing_machine(src)
	return ..()

/obj/machinery/ventilation_fan/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change)
	set_current(null)
	return ..()

/obj/machinery/ventilation_fan/setDir(newdir)
	if(newdir != dir)
		set_current(null)
	return ..()

/obj/machinery/ventilation_fan/examine(mob/user)
	. = ..()
	. += span_notice("The outlet faces [dir2text(dir)]. Click to switch it [switched_on ? "off" : "on"]. Alt-click to reverse the flow.")

/obj/machinery/ventilation_fan/interact(mob/user)
	. = ..()
	if(.)
		return
	switched_on = !switched_on
	update_fan()
	balloon_alert(user, switched_on ? "fan on" : "fan off")

/obj/machinery/ventilation_fan/click_alt(mob/user)
	if(!can_interact(user))
		return CLICK_ACTION_BLOCKING
	setDir(REVERSE_DIR(dir))
	add_fingerprint(user)
	balloon_alert(user, "blowing [dir2text(dir)]")
	return CLICK_ACTION_SUCCESS

/obj/machinery/ventilation_fan/on_set_is_operational(old_value)
	. = ..()
	update_fan()

/obj/machinery/ventilation_fan/proc/update_fan()
	update_use_power(switched_on ? ACTIVE_POWER_USE : IDLE_POWER_USE)
	if(is_operational && switched_on)
		SSair.start_processing_machine(src)
	else
		set_current(null)
		SSair.stop_processing_machine(src)
	update_appearance(UPDATE_ICON_STATE)

/obj/machinery/ventilation_fan/update_icon_state()
	icon_state = (is_operational && switched_on) ? "running" : "stopped"
	return ..()

/obj/machinery/ventilation_fan/process_atmos(seconds_per_tick)
	flow = pump_air(seconds_per_tick)
	if(!flow)
		set_current(null)
		return
	trace_current()
	var/strength = clamp(round(6 * flow), 1, 3)
	if(COOLDOWN_FINISHED(src, sound_cooldown))
		var/turf/open/housing = loc
		housing.wind_sound(dir, strength, "fan")
		COOLDOWN_START(src, sound_cooldown, 2.4 SECONDS)
	for(var/turf/open/floor as anything in current)
		if(!length(floor.contents))
			continue
		var/heading = current[floor]
		var/share = shares?[floor] || 1
		if(ISDIAGONALDIR(heading))
			// Fog and plants feel the sum of the branches. Loose sheets choose one.
			share /= bit_count(heading)
			heading &= ~REVERSE_DIR(heading)
		floor.apply_draft(heading, max(1, round(strength * share, 1)), motion = "fan")

/// Rebuilding the route at a newly closed door must not pump a second gas packet.
/obj/machinery/ventilation_fan/proc/trace_current()
	var/list/path = list()
	// Watch both ports even when backpressure eliminates the suction lane.
	path[loc] = dir
	shares = null
	trace_port(path, dir, max(1, round(jet_range * flow)))
	trace_port(path, REVERSE_DIR(dir), round(jet_range * flow * 0.5), suction = TRUE)
	set_current(path)

/obj/machinery/ventilation_fan/proc/pump_air(seconds_per_tick)
	var/turf/open/housing = loc
	if(!istype(housing) || !is_operational || !switched_on)
		return
	var/turf/open/intake = get_step(housing, REVERSE_DIR(dir))
	var/turf/open/outlet = get_step(housing, dir)
	if(!LAZYACCESS(housing.atmos_adjacent_turfs, intake) || !LAZYACCESS(housing.atmos_adjacent_turfs, outlet))
		return

	// Moving a packet lowers inlet pressure and raises outlet pressure. Cap the transfer
	// by both the available head and the volume swept by the blades this tick.
	var/inlet_pressure = intake.air.return_pressure()
	var/head = FAN_PRESSURE_RISE + inlet_pressure - outlet.air.return_pressure()
	if(head <= 0 || inlet_pressure < 1)
		return
	var/swept_fraction = 0.02 * seconds_per_tick
	var/fraction = min(swept_fraction, head / (2 * inlet_pressure))
	if(fraction <= 0)
		return
	var/datum/gas_mixture/packet = intake.remove_air(intake.air.total_moles() * fraction)
	if(!packet?.total_moles())
		return
	outlet.assume_air(packet)
	return fraction / swept_fraction

/// In a room the jet stays straight. A side passage off a through duct has
/// walls on both sides of its mouth. At a blockage, follow the open turns
/// unless both simply run along the flat wall of a room.
/obj/machinery/ventilation_fan/proc/duct_exits(turf/open/floor, direction)
	var/forward = floor.atmos_adjacent_turfs?[get_step(floor, direction)]
	var/exits = forward ? direction : NONE
	var/flat_wall = TRUE
	/// The fan uses these angles in degrees to find ducts on each side of the jet.
	var/static/list/turns = list(90, -90)
	for(var/angle in turns)
		var/side = turn(direction, angle)
		var/turf/open/arm = get_step(floor, side)
		if(!floor.atmos_adjacent_turfs?[arm])
			continue
		var/ahead = arm.atmos_adjacent_turfs?[get_step(arm, direction)]
		var/behind = arm.atmos_adjacent_turfs?[get_step(arm, REVERSE_DIR(direction))]
		if(forward && (ahead || behind))
			return direction
		if(ahead || !behind)
			flat_wall = FALSE
		exits |= side
	if(!forward && flat_wall && ISDIAGONALDIR(exits))
		return NONE
	return exits

/// Walk a layer at a time so the shortest route claims a tile, even in a loop.
/// On the inlet side the same tree merges toward the grille along incoming edges.
/obj/machinery/ventilation_fan/proc/trace_port(list/path, direction, reach, suction = FALSE)
	var/list/queue = list()
	queue[get_step(src, direction)] = direction
	var/cursor = 1
	for(var/distance in 1 to reach)
		var/end = length(queue)
		while(cursor <= end)
			var/turf/open/floor = queue[cursor++]
			if(path[floor])
				continue
			var/incoming = queue[floor]
			var/exits = duct_exits(floor, incoming)
			var/previous = length(queue)
			for(var/heading in GLOB.cardinals)
				if(!(exits & heading))
					continue
				var/turf/next = get_step(floor, heading)
				if(path[next] || queue[next])
					exits &= ~heading
				else if(distance < reach)
					queue[next] = heading
			if(suction)
				path[floor] = REVERSE_DIR(incoming)
			else if(exits)
				path[floor] = exits
			else
				LAZYREMOVE(shares, floor)
			// Divide the incoming share only among newly reached tiles.
			var/branches = length(queue) - previous
			if(branches && (branches > 1 || shares?[floor]))
				var/share = (shares?[floor] || 1) / branches
				for(var/i in previous + 1 to length(queue))
					LAZYSET(shares, queue[i], share)
		if(cursor > length(queue))
			break

/// Update only changed memberships. A stationary fan keeps its index and signals.
/obj/machinery/ventilation_fan/proc/set_current(list/path)
	for(var/turf/floor as anything in current)
		if(path?[floor])
			continue
		UnregisterSignal(floor, COMSIG_TURF_CALCULATED_ADJACENT_ATMOS)
		GLOB.vinde_currents[floor] -= src
		ASSOC_UNSETEMPTY(GLOB.vinde_currents, floor)
	for(var/turf/floor as anything in path)
		if(current?[floor])
			continue
		RegisterSignal(floor, COMSIG_TURF_CALCULATED_ADJACENT_ATMOS, PROC_REF(check_current))
		LAZYADD(GLOB.vinde_currents[floor], src)
	current = path
	if(!path)
		shares = null

/// A newly sealed edge must stop driving sheets beyond it between atmos ticks.
/obj/machinery/ventilation_fan/proc/check_current(turf/floor)
	SIGNAL_HANDLER
	if(floor == loc)
		if(!floor.atmos_adjacent_turfs?[get_step(floor, dir)] || !floor.atmos_adjacent_turfs?[get_step(floor, REVERSE_DIR(dir))])
			set_current(null)
		return
	var/exits = current[floor]
	for(var/heading in GLOB.cardinals)
		if((exits & heading) && !floor.atmos_adjacent_turfs?[get_step(floor, heading)])
			trace_current()
			return

/// BYOND 516's live contents iterator slows down on very crowded tiles.
/// A snapshot can prove an exit clear without caching a stale movement result.
/// Leave solid objects and their CanPass hooks to the normal turf check.
/turf/proc/blocks_wind_scrap(obj/paper)
	var/count = length(contents)
	if(!count || density)
		return density
	if(count < 100)
		return is_blocked_turf(source_atom = paper)
	for(var/atom/movable/obstacle as anything in contents.Copy())
		if(obstacle.density)
			return is_blocked_turf(source_atom = paper)
	return FALSE

/// Use a different digit of the same seed at successive forks. A grille can pass
/// the jet but block the preferred arm, in which case take a passable arm instead.
/turf/open/proc/wind_branch(obj/paper, exits, index)
	var/turf/choice
	for(var/heading in GLOB.cardinals)
		if(!(exits & heading))
			continue
		var/turf/arm = get_step(src, heading)
		if(!arm.blocks_wind_scrap(paper))
			choice = arm
			if(index <= 0)
				break
		index--
	return choice

/// Sum competing jets before they act on a sheet. A grille can transmit the
/// current to the far side while letting debris settle against the near side.
/turf/open/proc/current_for(obj/paper)
	var/list/fans = GLOB.vinde_currents[src]
	if(!fans)
		return
	var/dx = 0
	var/dy = 0
	for(var/obj/machinery/ventilation_fan/fan as anything in fans)
		var/heading = fan.current[src]
		var/share = fan.shares?[src] || 1
		var/turf/next
		if(ISDIAGONALDIR(heading))
			var/datum/component/wind_flight/flight = paper.GetComponent(/datum/component/wind_flight)
			var/seed = flight?.seed
			if(!flight && istype(paper, /obj/effect/decal/cleanable/litter/scrap))
				var/obj/effect/decal/cleanable/litter/scrap/sheet = paper
				seed = sheet.sequence
			var/branches = bit_count(heading)
			next = wind_branch(paper, heading, round(seed * share) % branches)
			if(!next)
				continue
			share /= branches
		else
			next = get_step(src, heading)
		dx += (next.x - x) * fan.flow * share
		dy += (y - next.y) * fan.flow * share
	if(dx)
		var/turf/across = get_step(src, dx > 0 ? EAST : WEST)
		if(across.blocks_wind_scrap(paper))
			dx = 0
	if(dy)
		var/turf/along = get_step(src, dy > 0 ? SOUTH : NORTH)
		if(along.blocks_wind_scrap(paper))
			dy = 0
	var/speed = sqrt(dx * dx + dy * dy)
	if(speed < (istype(paper, /obj/effect/decal/cleanable/litter/cardboard) ? 0.5 : 0.1))
		return
	// Screen coordinates, in fractions of a full-strength jet.
	var/scale = min(1, 1.5 / speed)
	return list(dx * scale, dy * scale, min(speed, 1))

#undef FAN_PRESSURE_RISE
