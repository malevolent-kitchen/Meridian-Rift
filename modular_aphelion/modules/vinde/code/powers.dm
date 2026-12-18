/// An opt-in way to try the wind actions. Learning them can Grant() the same actions directly.
/obj/item/wind_focus
	name = "wind focus"
	desc = "A hollow shard from the lip of a rift. It hums against your palm."
	icon = 'modular_aphelion/modules/vinde/icons/kinetic.dmi'
	icon_state = "focus"
	w_class = WEIGHT_CLASS_SMALL
	action_slots = ITEM_SLOT_HANDS
	actions_types = list(
		/datum/action/cooldown/wind/draw,
		/datum/action/cooldown/wind/gust,
		/datum/action/cooldown/wind/vortex,
		/datum/action/cooldown/wind/wall,
		/datum/action/cooldown/wind/updraft,
		/datum/action/cooldown/wind/tempest,
	)

/datum/action/cooldown/wind
	button_icon = 'modular_aphelion/modules/vinde/icons/kinetic.dmi'
	background_icon_state = "bg_default"
	overlay_icon_state = "bg_default_border"
	check_flags = AB_CHECK_CONSCIOUS | AB_CHECK_INCAPACITATED | AB_CHECK_HANDS_BLOCKED
	click_to_activate = TRUE
	cooldown_time = 1 SECONDS
	/// This action controls the current until the caster releases it or the current ends.
	var/obj/effect/temp_visual/wind_vortex/current

/datum/action/cooldown/wind/draw
	name = "Draw"
	desc = "Gather loose material into a falling pile at the point you choose."
	button_icon_state = "draw"

/datum/action/cooldown/wind/gust
	name = "Gust"
	desc = "Send a widening gust toward a point. An adjacent open rift supplies a stronger current."
	button_icon_state = "gust"

/datum/action/cooldown/wind/vortex
	name = "Vortex"
	desc = "Lift light debris into a turning column. The return side of a rift reverses its spin."
	button_icon_state = "vortex"
	cooldown_time = 4 SECONDS

/datum/action/cooldown/wind/wall
	name = "Wind Wall"
	desc = "Raise a five-tile crosswind at a point, blowing to your right. Click the action again to release it."
	button_icon = 'modular_aphelion/modules/vinde/icons/wind_actions.dmi'
	button_icon_state = "wall"
	unset_after_click = FALSE
	cooldown_time = 2 SECONDS

/datum/action/cooldown/wind/updraft
	name = "Updraft"
	desc = "Hold loose material aloft around a point. Click the action again to let it fall."
	button_icon = 'modular_aphelion/modules/vinde/icons/wind_actions.dmi'
	button_icon_state = "updraft"
	unset_after_click = FALSE
	cooldown_time = 2 SECONDS

/datum/action/cooldown/wind/tempest
	name = "Tempest"
	desc = "Guide a moving funnel toward a point. Click another tile to steer, or the action to release."
	button_icon = 'modular_aphelion/modules/vinde/icons/wind_actions.dmi'
	button_icon_state = "tempest"
	unset_after_click = FALSE
	cooldown_time = 4 SECONDS

/datum/action/cooldown/wind/unset_click_ability(mob/on_who, refund_cooldown = TRUE)
	. = ..()
	if(current)
		qdel(current)

/datum/action/cooldown/wind/Remove(mob/removed_from)
	if(current)
		qdel(current)
	return ..()

/datum/action/cooldown/wind/Activate(atom/target)
	if(!IsAvailable())
		return FALSE
	var/turf/open/source = owner.loc
	var/turf/open/aim = get_turf(target)
	if(!istype(source) || !istype(aim) || !(aim in view(7, owner)))
		return FALSE
	if(current)
		var/obj/effect/temp_visual/wind_vortex/tornado/tempest/storm = current
		if(!istype(storm) || !source.wind_path_to(aim))
			return FALSE
		return storm.steer(aim)
	var/obj/effect/portal/wind_rift/gate
	for(var/obj/effect/portal/wind_rift/nearby in view(1, source))
		if(source.wind_path_to(nearby.loc))
			gate = nearby
			source = nearby.loc
			break
	var/result = source.cast_wind(button_icon_state, aim, gate?.inward, gate?.window && !gate.narrow && !gate.transitioning, immediate = TRUE)
	if(!result)
		owner.balloon_alert(owner, "no clear air path")
		return FALSE
	if(unset_after_click)
		StartCooldown()
	else
		current = result
		current.controller = src
	return TRUE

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

/// Actions and the precisely timed rift pulse start immediately. Defer the
/// whole environmental effect together so sound, art and motion stay in sync.
/turf/open/proc/cast_wind(kind, turf/open/aim, inward = FALSE, wide = FALSE, immediate = FALSE)
	if(!wind_path_to(aim))
		return FALSE
	if(!immediate && (kind == "vortex" || kind == "draw" || (kind == "gust" && src != aim)))
		var/delay = wind_start_delay()
		if(delay)
			// Check the path again and collect only what is still on the floor.
			addtimer(CALLBACK(src, PROC_REF(cast_wind), kind, aim, inward, wide, TRUE), delay, TIMER_DELETE_ME)
			return TRUE
	var/turf/open/focus = aim
	var/bearing = 0
	var/reach = 3
	switch(kind)
		if("gust")
			if(src == aim)
				return FALSE
			focus = src
			reach = 7
			bearing = arctan(aim.x - x, y - aim.y)
			new /obj/effect/temp_visual/wind_current/gust(src, bearing, inward)
		if("draw")
			new /obj/effect/temp_visual/wind_current(aim, 0, inward)
		if("vortex")
			new /obj/effect/temp_visual/wind_vortex(aim, !inward, TRUE)
			return TRUE
		if("wall")
			if(src == aim)
				return FALSE
			// Snap perpendicular to the dominant axis. A diagonal tie favors the vertical approach.
			var/approach = get_dir(src, aim) & (abs(aim.x - x) > abs(aim.y - y) ? (EAST|WEST) : (NORTH|SOUTH))
			return new /obj/effect/temp_visual/wind_vortex/column/wall(aim, !inward, TRUE, turn(approach, inward ? 90 : -90))
		if("updraft")
			return new /obj/effect/temp_visual/wind_vortex/column(aim, !inward, TRUE)
		if("tempest")
			if(src == aim)
				return FALSE
			var/obj/effect/temp_visual/wind_vortex/tornado/tempest/storm = new(src, !inward, TRUE)
			storm.steer(aim)
			return storm
		if("opening")
			focus = src
			reach = 2
		else
			return FALSE
	focus.wind_sound(get_dir(src, aim), wide ? 3 : 2, kind)
	focus.launch_wind(kind, reach, inward, bearing, get_dir(src, aim), wide)
	return TRUE

/// A cast and a travelling funnel share the same pickup rules. Test the air path
/// once per occupied tile and let a moving eye release any sheets left behind.
/turf/open/proc/launch_wind(kind, reach, inward, bearing = 0, heading = NONE, wide = FALSE, obj/effect/temp_visual/wind_vortex/storm)
	var/axis_x = cos(bearing)
	var/axis_y = sin(bearing)
	var/list/targets = list()
	var/list/connected = list()
	for(var/obj/thing in range(reach, src))
		var/turf/open/floor = thing.loc
		if(!istype(floor))
			continue
		if(kind == "wall" && ((heading & (EAST|WEST)) ? floor.y != y : floor.x != x))
			continue
		if(kind == "opening" || kind == "gust")
			// The large fog sprite is centered on its anchor, even as its texture drifts.
			var/patch = istype(thing, /obj/effect/realistic_fog)
			var/dx = (floor.x - x) * ICON_SIZE_X + (patch ? 0 : thing.pixel_x + thing.pixel_w)
			var/dy = (y - floor.y) * ICON_SIZE_Y - (patch ? 0 : thing.pixel_y)
			if(kind == "opening" && (dx < -13 || dx >= 67 || abs(dy) >= 21))
				continue
			var/distance = dx * axis_x + dy * axis_y
			if(kind == "gust" && (distance < -13 || distance > 220 || abs(dy * axis_x - dx * axis_y) >= 25 + 0.3 * distance))
				continue
		if(!thing.catches_wind() && !istype(thing, /obj/structure/flora) && !istype(thing, /obj/effect/realistic_fog))
			continue
		if(isnull(connected[floor]))
			connected[floor] = wind_path_to(floor)
		if(!connected[floor])
			continue
		var/direction = get_dir(src, floor)
		switch(kind)
			if("draw", "updraft")
				direction = REVERSE_DIR(direction)
			if("opening")
				direction = inward ? WEST : EAST
			if("gust", "wall")
				direction = heading
			if("vortex")
				direction = turn(direction, inward ? 90 : -90)
		if(istype(thing, /obj/structure/flora))
			var/obj/structure/flora/plant = thing
			plant.bend_in_wind(direction || EAST, 3)
		else if(istype(thing, /obj/effect/realistic_fog))
			var/obj/effect/realistic_fog/fog = thing
			fog.catch_draft(direction || EAST, 3)
		else
			// The first push can strike the obstruction. Later sweeps must
			// leave every settled piece there until the lane opens again.
			if(kind == "wall" && storm?.beat)
				var/turf/open/next = get_step(floor, heading)
				if(!floor.atmos_adjacent_turfs?[next] || next.blocks_wind_scrap(thing))
					continue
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
		var/datum/component/wind_flight/flight = thing.GetComponent(/datum/component/wind_flight)
		if(!flight)
			flight = thing.AddComponent(/datum/component/wind_flight)
		if(storm && (flight.tornado || storm.riders[flight]))
			continue
		flight.catch_wind(kind, src, bearing, inward, wide)
		if(groups?[thing])
			flight.gather_scraps(groups[thing])
		if(storm)
			flight.tornado = storm
			storm.riders[flight] = TRUE
	return connected

/// The visible fronts are sampled from the original streaks at 20 fps.
/obj/effect/temp_visual/wind_current
	icon = 'modular_aphelion/modules/vinde/icons/currents.dmi'
	icon_state = "draw"
	pixel_x = -104
	pixel_y = -40
	duration = 1.55 SECONDS
	randomdir = FALSE
	blocks_emissive = EMISSIVE_BLOCK_NONE

/obj/effect/temp_visual/wind_current/Initialize(mapload, bearing = 0, inward = FALSE)
	. = ..()
	color = inward ? "#ffd5a9" : "#b7ecff"

/obj/effect/temp_visual/wind_current/gust
	icon_state = "gust"
	duration = 1.94 SECONDS

/obj/effect/temp_visual/wind_current/gust/Initialize(mapload, bearing = 0, inward = FALSE)
	. = ..()
	transform = turn(matrix(), bearing)
	pixel_x += round(116 * cos(bearing))
	pixel_y -= round(116 * sin(bearing))
	for(var/i in 0 to 3)
		if(i)
			addtimer(CALLBACK(src, PROC_REF(plume), bearing, i), 1.9 * i)
		else
			plume(bearing, i)

/obj/effect/temp_visual/wind_current/gust/proc/plume(bearing, index)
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
