/// The door has just become passable and LINDA has rebuilt the edges on its turf.
/obj/machinery/door/proc/opening_draft(mob/opener)
	var/turf/open/threshold = loc
	if(!istype(threshold) || density || !threshold.atmos_adjacent_turfs)
		return

	// Prefer the pressure gradient. In a balanced room the opening itself makes a short puff.
	var/from_opener = opener ? get_dir(opener, src) : NONE
	var/direction = NONE
	var/strongest = 0
	for(var/axis in list(NORTH, EAST))
		var/turf/open/front = get_step(threshold, axis)
		var/turf/open/back = get_step(threshold, REVERSE_DIR(axis))
		if(!threshold.atmos_adjacent_turfs[front] || !threshold.atmos_adjacent_turfs[back])
			continue
		var/front_pressure = front.air.return_pressure()
		var/back_pressure = back.air.return_pressure()
		if(max(front_pressure, back_pressure) < ONE_ATMOSPHERE * 0.05)
			continue
		var/difference = back_pressure - front_pressure
		if(abs(difference) > max(strongest, 0.1))
			strongest = abs(difference)
			direction = difference > 0 ? axis : REVERSE_DIR(axis)
		else if(!strongest)
			var/approach = from_opener & (axis | REVERSE_DIR(axis))
			if(approach)
				direction = approach
			else if(!direction)
				direction = pick(axis, REVERSE_DIR(axis))

	if(!direction)
		return
	if(strongest < 2)
		threshold.blow_draft(direction, 2, 1)
		return

	threshold.wind_sound(direction, strongest >= 12 ? 3 : strongest >= 5 ? 2 : 1, "door")
	// A pressure front can lift dust even when the room contains no loose paper.
	var/turf/open/outlet = get_step(threshold, direction)
	if(!(locate(/obj/effect/temp_visual/wind_dust) in range(1, outlet)))
		new /obj/effect/temp_visual/wind_dust(outlet, direction)
	// Let spacewind handle displacement at large drops. Never transfer gas here.
	if(strongest >= 25)
		return

	// Jet speed grows with the square root of the pressure drop. Only the
	// downstream lip of the doorway sheds a pair of eddies.
	var/force = 0.54 + 0.1 * sqrt(strongest)
	var/turf/open/intake = get_step(threshold, REVERSE_DIR(direction))
	intake.receive_gust(threshold, direction, force * 0.87, 0)
	var/turf/open/current = threshold
	for(var/distance in 0 to 4)
		current.receive_gust(threshold, direction, force * (1 - 0.18 * max(0, distance - 1)), distance * 0.1)
		var/turf/open/next = get_step(current, direction)
		if(!current.atmos_adjacent_turfs?[next])
			break
		current = next
	for(var/side in list(-1, 1))
		var/turf/open/edge = get_step(outlet, turn(direction, -90 * side))
		if(outlet.atmos_adjacent_turfs?[edge])
			edge.receive_gust(threshold, direction, force, 0.14, side)

/// One pulse shared by the loose objects on a tile. Each flight keeps its own time.
/datum/door_gust
	/// The door tile marks the start of the air path for the pressure pulse.
	var/turf/open/source
	/// The jet direction on the east-west axis is positive toward the east.
	var/axis_x
	/// The jet direction on the north-south axis is positive toward the south.
	var/axis_y
	/// The local pressure drop and travel distance set this strength factor for the pulse.
	var/power
	/// The pulse takes this many seconds to reach the tile.
	var/delay
	/// Each leader maps to the sheets that wait on the floor until the pulse arrives.
	var/list/groups
	/// The jet uses zero at its center, minus one on its left and one on its right.
	var/side

/turf/open/proc/receive_gust(turf/open/source, direction, power, delay, side = 0)
	if(!length(contents))
		return
	var/datum/door_gust/gust = new
	gust.source = source
	var/list/offset = dir2offset(direction)
	gust.axis_x = offset[1]
	gust.axis_y = -offset[2]
	gust.power = power
	gust.delay = delay
	gust.side = side
	// Fixed scenery on the flanks leans into the jet as the eddy forms.
	var/heading = side ? turn(direction, 90 * side) : direction
	apply_draft(heading, power >= 0.74 ? 3 : power >= 0.5 ? 2 : 1, gust = gust)

/// A door gives each sheet along a straight, gas-connected lane one impulse.
/turf/open/proc/blow_draft(direction, reach, suction)
	var/turf/open/current = src
	for(var/distance in 0 to reach)
		current.apply_draft(direction, min(3, reach, reach + 1 - distance))
		var/turf/open/next = get_step(current, direction)
		if(!LAZYACCESS(current.atmos_adjacent_turfs, next))
			break
		current = next

	current = src
	for(var/distance in 1 to suction)
		var/turf/open/next = get_step(current, REVERSE_DIR(direction))
		if(!LAZYACCESS(current.atmos_adjacent_turfs, next))
			break
		next.apply_draft(direction, suction + 2 - distance)
		current = next

/obj/proc/catches_wind()
	/// This type cache lists the litter, paper and wrappers that wind can lift.
	var/static/list/light_objects = typecacheof(list(
		/obj/effect/decal/cleanable/litter,
		/obj/item/paper,
		/obj/item/newspaper,
		/obj/item/trash/boritos,
		/obj/item/trash/candy,
		/obj/item/trash/cheesie,
		/obj/item/trash/chips,
		/obj/item/trash/energybar,
		/obj/item/trash/shrimp_chips,
	))
	// A hidden object must not produce a visible shadow, split or passenger.
	return light_objects[type] && !invisibility && alpha && !(vis_flags & VIS_HIDE) && !pulledby && !throwing && (istype(src, /obj/effect/decal/cleanable/litter) || (!anchored && move_resist != INFINITY))

/// Snapshot before splitting piles so a new sheet receives only one impulse.
/turf/open/proc/apply_draft(direction, strength, list/targets = contents.Copy(), motion = "puff", datum/door_gust/gust)
	var/side = 0
	var/list/groups = group_wind_scraps(targets, strength >= 2)
	if(gust && groups)
		gust.groups = groups
		if(gust.delay)
			for(var/obj/leader as anything in groups)
				targets -= groups[leader]
		groups = null
	for(var/obj/target in targets)
		if(QDELETED(target) || target.loc != src)
			continue
		// Opposite branches have no net direction for fixed scenery or a dust plume.
		if(direction && istype(target, /obj/effect/realistic_fog))
			var/obj/effect/realistic_fog/fog = target
			fog.catch_draft(direction, strength)
			continue
		if(direction && istype(target, /obj/structure/flora))
			var/obj/structure/flora/plant = target
			plant.bend_in_wind(direction, strength)
			continue
		if(!target.catches_wind())
			// An occupied duct can lift grit even with no paper to raise a plume.
			// The outdoor front has its own one-cluster-per-row budget.
			if(motion == "fan" && direction && strength >= 2 && istype(target, /obj/effect/decal/cleanable) && dirt_decal_materials()[target.type])
				lift_wind_debris(direction, strength)
			continue
		if(motion == "breeze" || motion == "fan")
			var/datum/component/wind_flight/flight = target.GetComponent(/datum/component/wind_flight)
			// A passing front must not hit the same sheet again. Active sheets
			// sample all fans themselves, unless a stronger jet can now split a pile.
			if(flight)
				var/can_split = strength >= 2 && target.type == /obj/effect/decal/cleanable/litter && target.icon_state
				if(motion == "breeze" || (!flight.landed && !can_split))
					continue
			if(motion == "fan" && !current_for(target))
				continue
		if(gust)
			target.ride_draft(direction, strength, direction, motion = motion, gust = gust, companions = groups?[target])
			continue
		// The first sheet follows the current. Trailing scraps peel off to alternate sides.
		// One plume spans several neighboring tiles. Avoid repeating it on every pile.
		if(direction && motion != "swirl" && motion != "spacewind" && !side && strength >= 2 && !(locate(/obj/effect/temp_visual/wind_dust) in range(1, src)))
			new /obj/effect/temp_visual/wind_dust(src, direction)
		var/travel = direction
		if(motion == "puff" && side && LAZYACCESS(atmos_adjacent_turfs, get_step(src, turn(direction, side))))
			travel = turn(direction, side)
		side = side ? -side : pick(90, -90)
		target.ride_draft(travel, strength, direction, motion, companions = groups?[target])

/// Fans wake resting sheets. Their force is sampled during flight, never once per machine pulse.
/obj/proc/ride_draft(direction, strength, wind_direction, motion = "puff", datum/door_gust/gust, list/companions)
	var/datum/component/wind_flight/flight = GetComponent(/datum/component/wind_flight)
	if(!flight)
		flight = AddComponent(/datum/component/wind_flight)
	flight.landed = FALSE
	if(companions)
		flight.gather_scraps(companions)
	if(gust)
		flight.gust = gust
		flight.gust_age = -gust.delay
		if(!gust.delay)
			flight.push_gust()
	else if(motion != "fan")
		flight.push_draft(direction, strength)

/// LINDA has already checked the pressure, resistance, force and veto signals.
/// Only loose, eligible objects fly. Other movables keep the normal immediate step.
/atom/movable/proc/move_in_spacewind(direction)
	var/obj/debris = src
	if(istype(debris) && istype(loc, /turf/open) && (direction in GLOB.cardinals) && debris.catches_wind())
		debris.ride_draft(direction, 3, direction, "spacewind")
		return
	step(src, direction)
