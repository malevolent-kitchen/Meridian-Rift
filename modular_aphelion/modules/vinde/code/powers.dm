/// Direct, open air path. Diagonals must have an open route around the corner.
/turf/open/proc/wind_path_to(turf/open/end)
	if(!istype(end) || z != end.z)
		return FALSE
	if(src == end)
		return TRUE
	var/turf/open/previous = src
	for(var/turf/next as anything in get_line(src, end))
		if(next == src)
			continue
		if(!istype(next, /turf/open))
			return FALSE
		if(previous.x != next.x && previous.y != next.y)
			if(!TURFS_CAN_SHARE(previous, next))
				return FALSE
		else if(!LAZYACCESS(previous.atmos_adjacent_turfs, next))
			return FALSE
		previous = next
	return TRUE

/// Spread environmental bursts over four ticks, three starts at a time.
/// Repeat the spread for overflow so it cannot all pile up on the last tick.
/proc/wind_start_delay()
	/// This start time in deciseconds applies to the next group of environmental effects.
	var/static/next = 0
	/// This counter assigns up to three effects to each start time.
	var/static/count = 0
	if(next < world.time)
		next = world.time
		count = 0
	if(++count > 3)
		next += world.tick_lag
		if(next > world.time + 3 * world.tick_lag)
			next = world.time
		count = 1
	return next - world.time

/// Send a widening gust from this turf toward another. Defer the whole
/// effect together so sound, art and motion stay in sync.
/turf/open/proc/cast_gust(turf/open/aim, immediate = FALSE)
	if(src == aim || !wind_path_to(aim))
		return FALSE
	if(!immediate)
		var/delay = wind_start_delay()
		if(delay)
			// Check the path again and collect only what is still on the floor.
			addtimer(CALLBACK(src, PROC_REF(cast_gust), aim, TRUE), delay, TIMER_DELETE_ME)
			return TRUE
	var/bearing = arctan(aim.x - x, y - aim.y)
	var/heading = get_dir(src, aim)
	new /obj/effect/temp_visual/wind_current(src, bearing)
	wind_sound(heading, 2, "gust")
	launch_wind("gust", 7, bearing, heading)
	return TRUE

/// A gust and a column share the same pickup rules. Test the air path
/// once per occupied tile.
/turf/open/proc/launch_wind(kind, reach, bearing = 0, heading = NONE, obj/effect/temp_visual/wind_vortex/column/column)
	var/axis_x = cos(bearing)
	var/axis_y = sin(bearing)
	var/list/targets = list()
	var/list/connected = list()
	for(var/obj/thing in range(reach, src))
		var/turf/open/floor = thing.loc
		if(!istype(floor))
			continue
		if(kind == "gust")
			// The large fog sprite is centered on its anchor, even as its texture drifts.
			var/patch = istype(thing, /obj/effect/realistic_fog)
			var/dx = (floor.x - x) * ICON_SIZE_X + (patch ? 0 : thing.pixel_x + thing.pixel_w)
			var/dy = (y - floor.y) * ICON_SIZE_Y - (patch ? 0 : thing.pixel_y)
			var/distance = dx * axis_x + dy * axis_y
			if(distance < -13 || distance > 220 || abs(dy * axis_x - dx * axis_y) >= 25 + 0.3 * distance)
				continue
		if(!thing.catches_wind() && !istype(thing, /obj/structure/flora) && !istype(thing, /obj/effect/realistic_fog))
			continue
		if(isnull(connected[floor]))
			connected[floor] = wind_path_to(floor)
		if(!connected[floor])
			continue
		var/direction = kind == "gust" ? heading : REVERSE_DIR(get_dir(src, floor))
		if(istype(thing, /obj/structure/flora))
			var/obj/structure/flora/plant = thing
			plant.bend_in_wind(direction || EAST, 3)
		else if(istype(thing, /obj/effect/realistic_fog))
			var/obj/effect/realistic_fog/fog = thing
			fog.catch_draft(direction || EAST, 3)
		else
			targets += thing

	// Finish collecting before splitting any piles so new sheets enter exactly once.
	for(var/obj/effect/decal/cleanable/litter/pile in targets)
		if(pile.type == /obj/effect/decal/cleanable/litter && pile.icon_state)
			var/obj/sheet = pile.separate_sheet()
			if(sheet)
				targets += sheet
	var/list/groups = group_wind_scraps(targets)
	for(var/obj/thing as anything in targets)
		if(!isturf(thing.loc))
			continue
		var/datum/component/wind_flight/flight = thing.LoadComponent(/datum/component/wind_flight)
		if(column && (flight.column || column.riders[flight]))
			continue
		flight.catch_wind(kind, src, bearing)
		if(groups?[thing])
			flight.gather_scraps(groups[thing])
		if(column)
			flight.column = column
			column.riders[flight] = TRUE
	return connected

/// The visible front is sampled from the original streaks at 20 fps.
/obj/effect/temp_visual/wind_current
	icon = 'modular_aphelion/modules/vinde/icons/currents.dmi'
	icon_state = "gust"
	pixel_x = -104
	pixel_y = -40
	duration = 1.94 SECONDS
	randomdir = FALSE
	blocks_emissive = EMISSIVE_BLOCK_NONE
	color = "#b7ecff"

/obj/effect/temp_visual/wind_current/Initialize(mapload, bearing = 0)
	. = ..()
	transform = turn(matrix(), bearing)
	pixel_x += round(116 * cos(bearing))
	pixel_y -= round(116 * sin(bearing))
	for(var/i in 0 to 3)
		if(i)
			addtimer(CALLBACK(src, PROC_REF(plume), bearing, i), 1.9 * i)
		else
			plume(bearing, i)

/obj/effect/temp_visual/wind_current/proc/plume(bearing, index)
	var/distance = 16 + 45 * index
	var/dx = round(distance * cos(bearing))
	var/dy = -round(distance * sin(bearing))
	var/turf/open/source = loc
	var/turf/open/ground = locate(x + round(dx / 32, 1), y + round(dy / 32, 1), z)
	if(!istype(source) || !source.wind_path_to(ground))
		return
	var/obj/effect/temp_visual/wind_dust/cloud = new(ground, angle2dir(bearing + 90))
	cloud.pixel_x += dx - (ground.x - x) * ICON_SIZE_X
	cloud.pixel_y += dy - (ground.y - y) * ICON_SIZE_Y
	cloud.alpha = round(255 * (0.81 - index * 0.09))
	cloud.transform = turn(matrix(), bearing + TODEGREES(0.08 * sin(TODEGREES(index * 13))))
