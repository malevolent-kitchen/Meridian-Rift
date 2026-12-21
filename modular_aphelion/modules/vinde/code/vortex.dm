/// A standalone whirlwind and the aimed Vortex use the same four-second flight.
/obj/effect/temp_visual/wind_vortex
	name = "whirlwind"
	icon = 'modular_aphelion/modules/vinde/icons/wind.dmi'
	icon_state = "vortex"
	// The foot of the funnel is 28 pixels above the bottom of its canvas.
	pixel_x = -48
	pixel_y = -12
	blocks_emissive = EMISSIVE_BLOCK_NONE
	duration = 4 SECONDS
	randomdir = FALSE
	/// This flag makes the vortex turn clockwise when true.
	var/clockwise = TRUE
	/// The current records each flight here to prevent a second pickup after another cast takes control.
	var/list/riders
	/// When the current ends, this action releases the click controls and starts its cooldown.
	var/datum/action/cooldown/wind/controller
	/// Each update adds one to this counter. The funnel moves on odd counts and the column sweeps on even counts.
	var/beat = 0
	/// The horizontal speed of the eye is in pixels per second. East is positive.
	var/drift_x = 0
	/// The vertical speed of the eye is in pixels per second. South is positive.
	var/drift_y = 0

/obj/effect/temp_visual/wind_vortex/Initialize(mapload, clockwise = TRUE, kinetic = FALSE, heading = NONE)
	. = ..()
	var/turf/open/center = loc
	if(!istype(center))
		return INITIALIZE_HINT_QDEL
	color = center.wind_tint()
	src.clockwise = clockwise
	if(!clockwise)
		transform = matrix(-1, 0, 0, 0, 1, 0)
	if(kinetic)
		alpha = 235
	if(heading)
		setDir(heading)
	spin_up(center)

/obj/effect/temp_visual/wind_vortex/proc/spin_up(turf/open/center)
	center.wind_sound(NONE, 3, "vortex")
	center.launch_wind("vortex", 3, !clockwise)

/obj/effect/temp_visual/wind_vortex/Destroy(force)
	if(riders)
		STOP_PROCESSING(SSfastprocess, src)
		release_sheets()
	return ..()

/obj/effect/temp_visual/wind_vortex/proc/maintained(turf/open/center)
	if(!istype(center))
		return FALSE
	if(!controller)
		return TRUE
	var/turf/open/source = controller.owner?.loc
	return istype(source) && controller.IsAvailable() && get_dist(source, center) <= 7 && source.wind_path_to(center)

/obj/effect/temp_visual/wind_vortex/proc/release_sheets()
	for(var/datum/component/wind_flight/flight as anything in riders)
		if(QDELETED(flight) || flight.tornado != src)
			continue
		flight.tornado = null
		// Keep the tangential velocity, spin and height for a natural release.
		flight.mode = null
	riders = null
	if(controller)
		var/datum/action/cooldown/wind/action = controller
		controller = null
		action.current = null
		if(action.owner?.click_intercept == action)
			action.unset_click_ability(action.owner, refund_cooldown = FALSE)
		if(!QDELETED(action))
			action.StartCooldown()

/// The first eight tile crossings occupy the rising and sustained part of the
/// funnel. Its last frames fade while the released scraps coast to the floor.
/obj/effect/temp_visual/wind_vortex/tornado
	name = "travelling tornado"
	dir = EAST
	appearance_flags = LONG_GLIDE
	/// Tempest visits these tiles in order. An empty list holds the eye still.
	var/list/route

/obj/effect/temp_visual/wind_vortex/tornado/spin_up(turf/open/center)
	riders = list()
	center.launch_wind("vortex", 2, !clockwise, storm = src)
	START_PROCESSING(SSfastprocess, src)

/obj/effect/temp_visual/wind_vortex/tornado/tempest
	name = "tempest"
	icon = 'modular_aphelion/modules/vinde/icons/channels.dmi'
	icon_state = "tempest"
	pixel_x = -32
	pixel_y = -8

/obj/effect/temp_visual/wind_vortex/tornado/tempest/proc/steer(turf/open/aim)
	var/turf/open/eye = loc
	if(!istype(eye) || !eye.wind_path_to(aim))
		return FALSE
	route = get_line(eye, aim)
	route.Cut(1, 2)
	return TRUE

/obj/effect/temp_visual/wind_vortex/tornado/process(seconds_per_tick)
	var/turf/open/eye = loc
	if(++beat > 16 || !maintained(eye))
		release_sheets()
		if(route)
			animate(src, alpha = 0, time = 0.5 SECONDS)
		return PROCESS_KILL

	var/list/connected
	if(beat % 2)
		var/turf/open/next
		if(route)
			next = length(route) ? route[1] : eye
			if(length(route))
				route.Cut(1, 2)
				setDir(get_dir(eye, next))
		else
			next = get_step(eye, dir)
		if(next != eye && (!eye.wind_path_to(next) || !Move(next, dir, DELAY_TO_GLIDE_SIZE(0.4 SECONDS))))
			release_sheets()
			animate(src, alpha = 0, time = 0.5 SECONDS)
			return PROCESS_KILL
		drift_x = (next.x - eye.x) * ICON_SIZE_X / 0.4
		drift_y = (eye.y - next.y) * ICON_SIZE_Y / 0.4
		eye = next
		// Two shorter swells follow the moving eye instead of leaving a howl at the start.
		if(beat % 8 == 1)
			eye.wind_sound(dir, 3, "gust")
		connected = eye.launch_wind("vortex", 2, !clockwise, storm = src)
		var/list/tint = eye.wind_tint()
		if(tint || color)
			animate(src, color = tint, time = 0.4 SECONDS)
		if(beat % 4 == 1 && !(locate(/obj/effect/temp_visual/wind_dust) in range(1, eye)))
			new /obj/effect/temp_visual/wind_dust(eye, REVERSE_DIR(dir))

	// Aim at the midpoint of the next 0.2s flight batch during each tile glide.
	var/remaining = beat % 2 ? 0.3 : 0.1
	for(var/datum/component/wind_flight/flight as anything in riders)
		if(QDELETED(flight) || flight.tornado != src)
			continue
		var/obj/paper = flight.parent
		if(flight.mode != "vortex" || (connected && !connected[paper.loc]))
			flight.tornado = null
			if(flight.mode == "vortex")
				flight.mode = null
			continue
		flight.focus_x = x - remaining * drift_x / ICON_SIZE_X
		flight.focus_y = y + remaining * drift_y / ICON_SIZE_Y

/// A stationary column repeatedly catches new material. It releases an
/// existing flight as soon as a wall or another current takes it out of reach.
/obj/effect/temp_visual/wind_vortex/column
	name = "updraft"
	icon = 'modular_aphelion/modules/vinde/icons/channels.dmi'
	icon_state = "updraft"
	pixel_x = -32
	pixel_y = -8

/obj/effect/temp_visual/wind_vortex/column/spin_up(turf/open/center)
	riders = list()
	color = clockwise ? "#b7ecff" : "#ffd5a9"
	center.wind_sound(dir, 3, icon_state == "updraft" ? "draw" : "gust")
	sweep(center)
	alpha = 0
	animate(src, alpha = 235, time = 0.25 SECONDS)
	animate(time = duration - 0.65 SECONDS)
	animate(alpha = 0, time = 0.4 SECONDS)
	START_PROCESSING(SSfastprocess, src)

/obj/effect/temp_visual/wind_vortex/column/process(seconds_per_tick)
	var/turf/open/center = loc
	if(!maintained(center))
		qdel(src)
		return
	if(++beat % 2)
		return
	var/list/connected = sweep(center)
	for(var/datum/component/wind_flight/flight as anything in riders)
		if(QDELETED(flight) || flight.tornado != src)
			continue
		var/obj/paper = flight.parent
		if(connected[paper.loc])
			continue
		flight.tornado = null
		flight.mode = null

/obj/effect/temp_visual/wind_vortex/column/proc/sweep(turf/open/center)
	center.lift_wind_debris(NORTH, 2)
	return center.launch_wind("updraft", 1, !clockwise, storm = src)

/// Five slices of one continuous animation. Each wing ends at the first
/// closed connection, just like the physical pickup lane.
/obj/effect/temp_visual/wind_vortex/column/wall
	name = "wind wall"
	icon = 'modular_aphelion/modules/vinde/icons/wind_actions.dmi'
	icon_state = "wall3"
	pixel_x = 0
	pixel_y = 0
	/// Each slot holds the overlay for one tile of Wind Wall. The center tile uses the base sprite.
	var/list/sections[5]

/obj/effect/temp_visual/wind_vortex/column/wall/sweep(turf/open/center)
	var/bearing = dir2angle(dir) - 90
	if(!beat)
		transform = turn(matrix(), bearing)
		new /obj/effect/temp_visual/wind_dust(center, dir)
	for(var/i in 1 to 5)
		if(i == 3)
			center.lift_wind_debris(dir, 2)
			continue
		var/turf/open/ground = get_ranged_target_turf(center, i > 3 ? dir : REVERSE_DIR(dir), abs(i - 3))
		if(!istype(ground) || get_dist(center, ground) != abs(i - 3) || !center.wind_path_to(ground))
			if(sections[i])
				cut_overlay(sections[i])
				sections[i] = null
			continue
		if(!sections[i])
			var/mutable_appearance/strip = mutable_appearance(icon, "wall[i]")
			strip.pixel_x = (i - 3) * ICON_SIZE_X
			add_overlay(strip)
			sections[i] = strip
		ground.lift_wind_debris(dir, 2)
	return center.launch_wind("wall", 2, !clockwise, bearing, dir, storm = src)

/// Give the eight neighbors a single tangential impulse. A quarter-turn needs
/// both open spokes and both edges around its corner. A wall breaks the ring.
/turf/open/proc/swirl_draft(clockwise = TRUE)
	for(var/direction in GLOB.cardinals)
		var/tangent = turn(direction, clockwise ? -90 : 90)
		var/turf/open/edge = get_step(src, direction)
		var/turf/open/next = get_step(src, tangent)
		if(!LAZYACCESS(atmos_adjacent_turfs, edge) || !LAZYACCESS(atmos_adjacent_turfs, next))
			continue
		var/turf/open/corner = get_step(edge, tangent)
		if(!LAZYACCESS(edge.atmos_adjacent_turfs, corner) || !LAZYACCESS(next.atmos_adjacent_turfs, corner))
			continue
		// Flight batches run later. No sheet crosses into another quadrant during this pass.
		edge.apply_draft(tangent, 3, motion = "swirl")
		corner.apply_draft(REVERSE_DIR(direction), 3, motion = "swirl")
