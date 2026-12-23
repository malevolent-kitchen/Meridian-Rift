/// Adapted from Crimson Grid's modular_darkpack/modules/weather/code/effects.dm.
/// Each patch is a single sprite. Its drift and opacity loop entirely on the client.
/obj/effect/realistic_fog
	name = "fog"
	icon = 'modular_aphelion/modules/vinde/icons/fog.dmi'
	icon_state = MAP_SWITCH("fog", "helper")
	alpha = 0
	plane = GAME_PLANE
	layer = SPACEVINE_LAYER
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	appearance_flags = LONG_GLIDE
	blocks_emissive = EMISSIVE_BLOCK_NONE
	pixel_w = -112
	pixel_z = -112
	/// This value sets the minimum opacity at each end of the drift on a scale from 0 to 255.
	var/alpha_lower = 5
	/// This value sets the maximum opacity at each end of the drift on a scale from 0 to 255.
	var/alpha_upper = 21
	/// This distance in pixels limits the spread of the fog near walls, windows, doors and map edges.
	var/clearance

/obj/effect/realistic_fog/dense
	alpha_lower = 10
	alpha_upper = 40

/obj/effect/realistic_fog/dense/strong
	name = "very dense fog"
	alpha_lower = 20
	alpha_upper = 80

/obj/effect/realistic_fog/dense/extreme
	name = "extremely dense fog"
	alpha_lower = 60
	alpha_upper = 252

/obj/effect/realistic_fog/Initialize(mapload, open_air = FALSE)
	. = ..()
	var/turf/center = get_turf(src)
	if(!center)
		return INITIALIZE_HINT_QDEL
	if(open_air)
		layer = EDGED_TURF_LOWER_LAYER
		start_full_drift()
		return
	clearance = measure_clearance(center)
	start_drift()

/obj/effect/realistic_fog/proc/measure_clearance(turf/center)
	// Reserve room for rotation, drift and gust together. Even open doors
	// count here, since they can shut at any time during the idle animation.
	var/reach = min(5, center.x - 1, world.maxx - center.x, center.y - 1, world.maxy - center.y)
	for(var/turf/tile as anything in RANGE_TURFS(reach, center))
		var/distance = get_dist(tile, center)
		if(!distance || distance > reach)
			continue
		if(tile.density || (locate(/obj/machinery/door) in tile) || (locate(/obj/structure/window) in tile))
			reach = distance - 1
			if(!reach)
				break
	return (reach + 0.5) * ICON_SIZE_X

/obj/effect/realistic_fog/proc/start_full_drift()
	animate(src, pixel_x = rand(-96, 96), pixel_y = rand(-96, 96), transform = turn(matrix(), rand(0, 360)), alpha = rand(alpha_lower, alpha_upper), time = rand(10, 20) SECONDS, loop = -1)
	animate(pixel_x = 0, pixel_y = 0, transform = null, alpha = rand(alpha_lower, alpha_upper), time = rand(10, 20) SECONDS)

/obj/effect/realistic_fog/proc/start_drift()
	var/matrix/rest = matrix() * (clearance * 0.68 / 128)
	transform = rest
	var/matrix/drift = turn(matrix() * (clearance * 0.58 / 128), rand(-18, 18))
	drift.c = clearance * rand(-10, 10) * 0.01
	drift.f = clearance * rand(-10, 10) * 0.01
	animate(src, alpha = rand(alpha_lower, alpha_upper), transform = drift, time = rand(10, 20) SECONDS, easing = SINE_EASING, loop = -1, flags = ANIMATION_LINEAR_TRANSFORM)
	animate(transform = rest, alpha = rand(alpha_lower, alpha_upper), time = rand(10, 20) SECONDS, easing = SINE_EASING, flags = ANIMATION_LINEAR_TRANSFORM)

/// Deflect along a wall if possible. A dead end shelters the mist.
/obj/effect/realistic_fog/proc/catch_draft(direction, strength)
	var/turf/open/ground = loc
	if(!istype(ground) || !direction)
		return
	if(!ground.wind_path_to(get_step(ground, direction)))
		var/side = turn(direction, 90)
		if(!ground.wind_path_to(get_step(ground, side)))
			side = REVERSE_DIR(side)
			if(!ground.wind_path_to(get_step(ground, side)))
				return
		direction = side
	var/list/offset = dir2offset(direction)
	// Open-air patches only need clearance when a gust first reaches them.
	if(isnull(clearance))
		clearance = measure_clearance(ground)
	var/distance = clearance * (0.04 + 0.03 * min(strength, 3))
	var/matrix/rest = transform
	var/matrix/pose = matrix(rest)
	pose.c += offset[1] * distance
	pose.f += offset[2] * distance
	var/tint = ground.wind_hue()
	var/rest_color = color
	animate(src, transform = pose, color = tint ? BlendRGB("#ffffff", tint, 0.35) : rest_color, time = strength ? 0.7 SECONDS : 1.1 SECONDS, easing = SINE_EASING, flags = ANIMATION_LINEAR_TRANSFORM | ANIMATION_PARALLEL, tag = "wind_fog")
	animate(transform = rest, color = rest_color, time = 1.6 SECONDS, easing = SINE_EASING, flags = ANIMATION_LINEAR_TRANSFORM)
	return direction

/// Optional area coverage. Only patches created by this call belong to the returned list.
/// Pass a spacing of one for the original density, or qdel the returned patches to clear it.
/// Open-air fog uses staggered rows and full-size drift. Only use it where fog can cross the edges.
/area/proc/fog_setup(spacing = 2, open_air = FALSE)
	var/list/patches = list()
	spacing = max(1, round(spacing))
	for(var/turf/open/floor in get_turfs_from_all_zlevels())
		if(floor.y % spacing)
			continue
		var/offset = open_air && (floor.y % (2 * spacing)) ? round(spacing / 2) : 0
		if(floor.x % spacing != offset || (locate(/obj/effect/realistic_fog) in floor))
			continue
		patches += new /obj/effect/realistic_fog(floor, open_air)
		CHECK_TICK
	return patches
