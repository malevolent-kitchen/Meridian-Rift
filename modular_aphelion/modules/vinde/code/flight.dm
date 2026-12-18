// Screen coordinates match The Crossing. Positive Y is south, height is up.
// Integrate at 120 Hz in batches. Interpolate up to four poses per fast process tick.
#define WIND_DT (1 / 120)
#define WIND_GRAVITY 136
#define WIND_AIR_DRAG 0.99004983 // exp(-1.2 / 120)
#define WIND_GROUND_DRAG 0.93941306 // exp(-7.5 / 120)
// The remaining ground steps form a geometric series, starting at v * drag * dt.
#define WIND_SKID (WIND_DT * WIND_GROUND_DRAG / (1 - WIND_GROUND_DRAG))

/// A short-lived flight shared by all wind powers. A second cast changes the forces
/// on the current sheet, preserving its momentum, spin, height and floor position.
/datum/component/wind_flight
	dupe_mode = COMPONENT_DUPE_UNIQUE
	/// The sheet carries this shadow sprite at floor height until the flight ends.
	var/obj/effect/abstract/wind_shadow/shadow
	/// This base transform excludes the fold and the turn that the flight adds to the sheet.
	var/matrix/rest
	/// The flight restores the original pixel_w offset in pixels when the sheet stops.
	var/rest_w
	/// This original vertical offset uses pixels above the floor. The floor layer reverses the sign of pixel_z.
	var/rest_z
	/// The sheet returns to this layer when it reaches the floor.
	var/rest_layer
	/// This original plane number excludes the offset for the map level.
	var/rest_plane
	/// The flight restores the original PIXEL_SCALE flag after the last pose.
	var/rest_sampling
	/// The offset in pixels from the tile center increases toward the east.
	var/offset_x
	/// The offset in pixels from the tile center increases toward the south.
	var/offset_y
	/// This distance in pixels separates the sheet from its shadow on the floor.
	var/height = 0
	/// Eastward velocity is positive and uses pixels per second.
	var/vx = 0
	/// Southward velocity is positive and uses pixels per second.
	var/vy = 0
	/// Upward velocity is positive and uses pixels per second.
	var/vz = 0
	/// This angle in radians turns the sheet in the plane of the screen.
	var/roll = 0
	/// This angle in radians controls how far the sheet folds during flight.
	var/tilt = 0
	/// This angular velocity in radians per second drives the turn and the fold.
	var/spin = 0
	/// This relative mass sets the lift and the orbit radius. A standard sheet has a mass of one.
	var/mass = 1
	/// The inverse square root of the mass scales the effect of a draft on the sheet.
	var/response
	/// This value gives each sheet a repeatable flutter pattern and a choice of branch at a fork.
	var/seed
	/// This value selects the force for the current wind action. A sheet without an action can still coast.
	var/mode
	/// The action uses the time in seconds since the last cast to vary its force.
	var/age = 0
	/// The start time of the cast in seconds sets the phase of the orbit.
	var/phase
	/// The wind action uses this map X coordinate in tiles as its center.
	var/focus_x
	/// The wind action uses this map Y coordinate in tiles as its center.
	var/focus_y
	/// Outward flow uses one. Inward flow uses minus one to reverse the initial push or the orbit.
	var/flow
	/// This wind effect steers the sheet until it escapes or another cast takes control.
	var/obj/effect/temp_visual/wind_vortex/tornado
	/// The horizontal component of the wind direction is positive toward the east.
	var/axis_x
	/// The vertical component of the wind direction on the screen is positive toward the south.
	var/axis_y
	/// This speed in pixels per second sets the initial push from Gust before the mass correction.
	var/impulse
	/// When this flag is set, the same gust front cannot strike the sheet again.
	var/exposed
	/// The first two entries give the local fan current along the screen axes. The third gives its strength.
	var/list/airflow
	/// This time in seconds scales with fan strength. A new cast keeps the same flutter phase.
	var/air_time = 0
	/// A door can apply this pressure pulse without a change to the active wind action.
	var/datum/door_gust/gust
	/// This time in seconds is negative until the pressure pulse reaches the sheet.
	var/gust_age
	/// The flight sets this flag for its own tile changes so that an external move can still interrupt it.
	var/stepping = FALSE
	/// This flag ends the flight on the next tick unless a new draft moves the sheet.
	var/landed = FALSE
	/// This value sets the number of client animation intervals per 200 ms of flight.
	var/detail = 0

/datum/component/wind_flight/Initialize()
	var/obj/paper = parent
	if(!istype(paper) || !istype(paper.loc, /turf/open))
		return COMPONENT_INCOMPATIBLE
	rest = paper.transform
	rest_w = paper.pixel_w
	rest_layer = paper.layer
	// Store the rendered height. TOPDOWN_LAYER draws positive pixel_z down.
	rest_z = rest_layer >= TOPDOWN_LAYER ? -paper.pixel_z : paper.pixel_z
	rest_plane = PLANE_TO_TRUE(paper.plane)
	rest_sampling = paper.appearance_flags & PIXEL_SCALE
	paper.appearance_flags &= ~PIXEL_SCALE
	offset_x = paper.pixel_x
	offset_y = -paper.pixel_y
	seed = rand(0, 16)
	if(istype(paper, /obj/effect/decal/cleanable/litter/scrap))
		var/obj/effect/decal/cleanable/litter/scrap/sheet = paper
		mass = sheet.mass
		seed = sheet.sequence
		roll = sheet.roll
		rest = matrix(0.8 + 0.16 * mass, 0.95, MATRIX_SCALE)
	else if(istype(paper, /obj/effect/decal/cleanable/litter/cardboard))
		mass = 2.8
	else if(istype(paper, /obj/effect/decal/cleanable/litter))
		var/obj/effect/decal/cleanable/litter/pile = paper
		mass = clamp(36 / pile.wind_height, 0.58, 1.35)
	response = 1 / sqrt(mass)
	// A shadow is a visual child, never a second movable in the collision path.
	shadow = new
	shadow.transform = matrix((4 + mass * 2) / 6, 1, MATRIX_SCALE)
	shadow.pixel_w = -rest_w
	shadow.pixel_z = -rest_z
	paper.vis_contents += shadow
	set_depth(paper, TRUE)
	RegisterSignal(paper, COMSIG_MOVABLE_MOVED, PROC_REF(on_moved))
	START_PROCESSING(SSfastprocess, src)

/// Drop back behind walls and foliage during the skid, not a tick after
/// everything has stopped. A new impulse can lift the same flight again.
/datum/component/wind_flight/proc/set_depth(obj/paper, airborne)
	var/plane = airborne ? GAME_PLANE : rest_plane
	var/layer = airborne ? ABOVE_MOB_LAYER : rest_layer
	if(paper.layer == layer && PLANE_TO_TRUE(paper.plane) == plane)
		return
	SET_PLANE_IMPLICIT(paper, plane)
	paper.layer = layer
	if(airborne && rest_z && rest_layer >= TOPDOWN_LAYER)
		paper.pixel_z = rest_z

/// A pickup, teleport or other external move takes the object out of the current.
/datum/component/wind_flight/proc/on_moved(obj/paper, atom/old_loc)
	SIGNAL_HANDLER
	if(!stepping)
		if(passengers && isturf(old_loc))
			release_scraps(old_loc)
		qdel(src)

/datum/component/wind_flight/Destroy(force)
	STOP_PROCESSING(SSfastprocess, src)
	var/obj/paper = parent
	if(passengers)
		release_scraps(get_turf(paper))
	if(rest && !QDELETED(paper))
		paper.vis_contents -= shadow
		paper.appearance_flags |= rest_sampling
		if(istype(paper, /obj/effect/decal/cleanable/litter))
			paper.pixel_x = round(offset_x, 1)
			paper.pixel_y = -round(offset_y, 1)
		if(istype(paper, /obj/effect/decal/cleanable/litter/scrap))
			var/obj/effect/decal/cleanable/litter/scrap/sheet = paper
			sheet.roll = roll
			rest = turn(rest, TODEGREES(roll))
		set_depth(paper, FALSE)
		animate(paper, pixel_w = rest_w, pixel_z = rest_layer >= TOPDOWN_LAYER ? -rest_z : rest_z, transform = rest, time = 0, flags = ANIMATION_END_NOW)
	QDEL_NULL(shadow)
	return ..()

/datum/component/wind_flight/proc/catch_wind(kind, turf/focus, bearing, inward, wide)
	tornado = null
	mode = kind
	focus_x = focus.x
	focus_y = focus.y
	axis_x = cos(bearing)
	axis_y = sin(bearing)
	flow = inward ? -1 : 1
	impulse = wide ? 147 : 107
	phase = world.time * 0.1
	age = 0
	landed = FALSE
	exposed = FALSE
	if(mode == "opening")
		vx += flow * 71 / mass
		vy += 16 * sin(TODEGREES(seed))
		vz += 42 / mass
		spin += flow * 6
		exposed = TRUE
	else if(mode == "draw")
		vz = 39 / mass
		spin = (seed % 2 ? 4 : -4)
		exposed = TRUE

/// A puff adds momentum without restarting a cast or changing the current pose.
/// A weak gust ruffles cardboard but cannot carry it off the floor.
/datum/component/wind_flight/proc/push_draft(direction, strength)
	// Even a light sheet should travel about one tile on a door opening.
	var/kick = min(1.09, response)
	var/list/offset = dir2offset(direction)
	if(strength > (mass > 2 ? 2 : 1))
		var/speed = (strength >= 3 ? 76 : 68) * kick
		vx += offset[1] * speed
		vy -= offset[2] * speed
	vz += (strength >= 3 ? 49 : strength == 2 ? 41 : 22) * kick
	spin += (direction & (EAST|NORTH) ? 1 : -1) * strength * 2 * kick

/// A pressure wave reaches the next tile every tenth of a second. Check the
/// path at contact too, since a door may have shut while the front travelled.
/datum/component/wind_flight/proc/push_gust()
	var/datum/door_gust/pulse = gust
	gust = null
	if(pulse.delay)
		var/obj/paper = parent
		if(pulse.side)
			var/turf/open/door = pulse.source
			var/turf/open/lip = locate(door.x + pulse.axis_x, door.y - pulse.axis_y, door.z)
			if(!door.atmos_adjacent_turfs?[lip] || !lip.atmos_adjacent_turfs?[paper.loc])
				return
		else if(!pulse.source.wind_path_to(paper.loc))
			return

	var/obj/effect/decal/cleanable/litter/pile = parent
	var/list/companions = pulse.groups?[pile]
	if(pulse.power >= 0.5 && pile.type == /obj/effect/decal/cleanable/litter && pile.icon_state)
		var/list/loose = companions ? list() : null
		var/obj/sheet = pile.separate_sheet(companions, loose)
		if(sheet)
			var/datum/component/wind_flight/detached = sheet.AddComponent(/datum/component/wind_flight)
			if(length(loose))
				detached.gather_scraps(loose)
			detached.apply_gust(pulse)
	if(companions)
		gather_scraps(companions)
	apply_gust(pulse)

/datum/component/wind_flight/proc/apply_gust(datum/door_gust/pulse)
	var/kick = pulse.power * min(1.2, response)
	vz += 58 * kick
	spin += (pulse.side || (seed % 2 ? 1 : -1)) * 7 * kick
	if(pulse.power < (mass > 2 ? 0.74 : 0.5))
		return
	if(pulse.side)
		// Pull towards the fast middle of the jet before peeling away from it.
		gust = pulse
		gust_age = 0
		vx += pulse.axis_y * pulse.side * 48 * kick
		vy -= pulse.axis_x * pulse.side * 48 * kick
		return
	var/spread = max(0, pulse.power - 0.57) * 50 * sin(TODEGREES(seed * 4))
	vx += pulse.axis_x * 100 * kick - pulse.axis_y * spread
	vy += pulse.axis_y * 100 * kick + pulse.axis_x * spread

/// Counter-rotating eddies on the two shoulders of the jet. Gradually release
/// the sheet so its remaining momentum, gravity and the floor finish the arc.
/datum/component/wind_flight/proc/turn_in_eddy()
	var/fraction = gust_age / (0.69 + 0.07 * sin(TODEGREES(seed * 3.9)))
	if(fraction >= 1)
		gust = null
		return
	var/speed = 118 * gust.power * min(response, 1.2)
	var/forward = speed * sin(300 * fraction)
	var/across = -gust.side * speed * cos(300 * fraction)
	var/drag = WIND_DT * 14 * response * (1 - fraction * fraction)
	vx += (gust.axis_x * forward - gust.axis_y * across - vx) * drag
	vy += (gust.axis_y * forward + gust.axis_x * across - vy) * drag

/// The moving front only strikes once. Draw is a damped spring. A vortex
/// simultaneously steers toward a mass-dependent orbit and a moving lift target.
/datum/component/wind_flight/proc/integrate(dx, dy)
	age += WIND_DT
	if(gust)
		var/waiting = gust_age < 0
		gust_age += WIND_DT
		if(waiting && gust_age >= 0)
			push_gust()
		else if(!waiting)
			turn_in_eddy()
	var/suspended = FALSE
	switch(mode)
		if("draw")
			if(age < 1.25)
				var/strength = (1 + cos(180 * clamp((age - 0.78) / 0.47, 0, 1))) / 2
				vx += (-dx * 18 - vx * 5.3) * strength * WIND_DT
				vy += (-dy * 1.25 * 15 - vy * 5.1) * strength * WIND_DT
				suspended = TRUE
		if("gust")
			if(!exposed && age < 1.45)
				var/distance = dx * axis_x + dy * axis_y
				var/slip = dy * axis_x - dx * axis_y
				if(distance >= -13 && age * 229 >= distance && abs(slip) < 25 + 0.3 * distance)
					var/spread = sin(TODEGREES(seed * 17 + 0.4)) * 33
					vx += impulse / mass * axis_x - spread * axis_y
					vy += impulse / mass * axis_y * 0.65 + spread * axis_x
					vz = 52 / mass + 16 * cos(TODEGREES(seed))
					spin = spread * 0.29
					exposed = TRUE
		if("updraft", "wall")
			// A rising column rocks each sheet about its own resting point.
			// A crosswind carries the same flutter along a horizontal jet.
			var/flutter = sin(TODEGREES(seed + age * 4))
			var/lift = (45 + 6 * flutter) * response
			var/speed = 0
			if(mode == "wall")
				lift *= 0.42
				speed = 84 * response
			var/drag = 8 * WIND_DT * response
			vx += (axis_x * speed + 12 * flutter - vx) * drag
			vy += (axis_y * speed + 9 * cos(TODEGREES(seed + age * 3)) - vy) * drag
			vz += ((lift - height) * 29 - vz * 7) * WIND_DT
			spin += ((seed % 2 ? 1 : -1) * (3 + flutter) * response - spin) * drag
			suspended = TRUE
		if("vortex")
			if(age < 3.64)
				dy *= 1.25
				if(!dx && !dy)
					dx = 0.5
				var/radius = sqrt(dx * dx + dy * dy) + 0.1
				var/speed = (1 - cos(180 * min(age / 0.55, 1))) * (1 + cos(180 * clamp((age - 2.83) / 0.86, 0, 1))) / 4
				var/orbit = 14 + 17 * mass + 6 * sin(TODEGREES(seed + (phase + age) * 4))
				var/angular = flow * (3 + 1.3 / mass) * speed
				var/radial = clamp((orbit - radius) * 4, -195, 98)
				// A competing jet weakens the orbit. Once carried clear of the
				// column the sheet is free, even if the current ends immediately.
				var/grip = airflow ? 1 - airflow[3] : 1
				if(airflow && radius > orbit + 24)
					mode = null
				// Orbit in the moving air mass so the eye does not outrun its riders.
				vx += ((dx * radial - dy * angular * orbit) / radius + tornado?.drift_x - vx) * WIND_DT * 10 * grip
				vy += ((dy * radial + dx * angular * orbit) * 0.8 / radius + tornado?.drift_y - vy) * WIND_DT * 10 * grip
				var/lift = (55 / mass + 9 * sin(TODEGREES(seed * 12 + age * 5))) * speed
				vz += ((lift - height) * 29 - vz * 7) * WIND_DT * grip
				spin += (angular * 1.5 - spin) * grip
				suspended = TRUE
	if(airflow)
		var/jet_x = airflow[1]
		var/jet_y = airflow[2]
		var/strength = airflow[3]
		air_time += strength * WIND_DT
		var/flutter = sin(TODEGREES(seed + air_time * 6))
		// A slower eddy and the sheet's flutter shift its path by up to ten pixels.
		// Project onto the normal so crossing a straight tile keeps the same offset.
		var/sway = 8 * sin(TODEGREES(seed * 4 + air_time * 3)) + 2 * flutter
		var/across = jet_x * offset_y - jet_y * offset_x
		var/steer = (strength * sway - across) / 19
		// Rotate the jet without adding speed. At a bend the remaining sideways
		// momentum also rolls the sheet into the turn as it catches the new current.
		var/speed = 76 * response / sqrt(1 + steer * steer)
		var/drag = 10 * response * WIND_DT
		var/bank = (jet_y * vx - jet_x * vy) / ICON_SIZE_X
		vx += ((jet_x - jet_y * steer) * speed - vx) * drag
		vy += ((jet_y + jet_x * steer) * speed - vy) * drag
		var/lift = (17 + 5 * flutter) * strength / mass
		vz += ((lift - height) * 29 - vz * 7) * WIND_DT
		var/tumble = (seed % 2 ? 1 : -1) * (5 + flutter) * response * strength
		spin += (tumble + bank - spin) * drag
		suspended = TRUE
	if(!suspended)
		var/drag = height > 0 ? WIND_AIR_DRAG : WIND_GROUND_DRAG
		vx *= drag
		vy *= drag
		vz -= WIND_GRAVITY * WIND_DT
		if(height < 0.1)
			spin *= drag
	offset_x += vx * WIND_DT
	offset_y += vy * WIND_DT
	height += vz * WIND_DT
	if(height < 0)
		height = 0
		vz = 0
	tilt += WIND_DT * spin * 1.4
	roll += WIND_DT * spin
	// Loose cutouts keep their roll. Torn masks can be a long way off
	// their pivot, so ease into a bounded turn as the last fold opens.
	if(!suspended && height < 4 && vz <= 0 && !istype(parent, /obj/effect/decal/cleanable/litter/scrap))
		var/angle = round(roll, TORADIANS(360)) - roll
		roll += clamp(angle * 12, -5, 5) * (1 - height / 4) * WIND_DT
		// A blocked item can be almost a whole tile from its original
		// offset. Blend the skid into its return without a sudden reversal.
		var/speed = abs(vx) + abs(vy)
		if(!height && isitem(parent) && speed < 14)
			var/obj/item/page = parent
			var/across = page.pixel_x - offset_x
			var/along = -page.pixel_y - offset_y
			var/factor = min(12, 72 / max(1, abs(across) + abs(along))) * min(1, (14 - speed) / 7) * WIND_DT
			offset_x += across * factor
			offset_y += along * factor

/// Check the actual boundary before each crossing, even for a diagonal or
/// a sheet travelling more than one tile in a batch. Rebound on a blocked edge.
/datum/component/wind_flight/proc/cross_edge(direction)
	var/obj/paper = parent
	var/turf/open/here = paper.loc
	var/turf/open/next = get_step(here, direction)
	if(LAZYACCESS(here.atmos_adjacent_turfs, next))
		stepping = TRUE
		paper.Move(next, direction, update_dir = FALSE)
		stepping = FALSE
		if(QDELETED(paper) || paper.loc != here && paper.loc != next)
			if(passengers)
				release_scraps(here)
			qdel(src)
			return FALSE
		if(paper.loc == next)
			airflow = next.current_for(paper)
	// A crosswind cannot keep lifting against a solid end stop. Release on
	// the forward hit only, retaining the normal rebound and fall below.
	if(paper.loc != next && mode == "wall" && direction == tornado?.dir)
		tornado.riders -= src
		tornado = null
		mode = null
	if(direction & (EAST|WEST))
		if(paper.loc == next)
			offset_x -= (next.x - here.x) * ICON_SIZE_X
		else
			vx *= -0.22
			offset_x = clamp(offset_x, -15, 15)
	else if(paper.loc == next)
		offset_y += (next.y - here.y) * ICON_SIZE_Y
	else
		vy *= -0.25
		offset_y = clamp(offset_y, -15, 15)
	return TRUE

/// Only a hint for interpolation density. BYOND still decides what is visible.
/// Cache camera positions once per active tick, then one distance per occupied
/// turf. Keep no client or mob references, including when a camera disconnects.
/turf/open/proc/wind_eye_distance()
	/// This world time in deciseconds marks the tick of the last camera sample.
	var/static/last_check = -1
	/// The flights share these camera tiles for one tick. The list stores no client references.
	var/static/list/eyes
	/// Each tile maps to its distance in tiles from the nearest camera on the same level for this tick.
	var/static/list/distances
	if(last_check != world.time)
		last_check = world.time
		distances = list()
		eyes = list()
		for(var/client/viewer as anything in GLOB.clients)
			var/turf/center = get_turf(viewer.eye)
			if(center)
				eyes += center
	if(!length(eyes))
		return INFINITY
	var/distance = distances[src]
	if(isnull(distance))
		distance = nearest_wind_eye(eyes)
		distances[src] = distance
	return distance

/turf/open/proc/nearest_wind_eye(list/eyes)
	. = INFINITY
	for(var/turf/center as anything in eyes)
		if(center.z != z)
			continue
		// BYOND returns -1 from get_dist() for two references to the same turf.
		if(center == src)
			return 0
		. = min(., get_dist(src, center))

/// Stay in the same band while a sheet or camera straddles a boundary.
/// The last pose is identical at every level, including a remote rift view.
/datum/component/wind_flight/proc/sample_count(distance)
	if(distance <= (detail == 4 ? 5 : 4))
		detail = 4
	else if(distance <= (detail >= 2 ? 14 : 12))
		detail = 2
	else
		detail = 1
	return detail

/datum/component/wind_flight/process(seconds_per_tick)
	var/obj/paper = parent
	if(landed || QDELETED(paper) || !istype(paper.loc, /turf/open) || !paper.catches_wind())
		qdel(src)
		return
	var/start_x = paper.x
	var/start_y = paper.y
	var/turf/open/floor = paper.loc
	airflow = floor.current_for(paper)
	// Pickable items keep the original high-resolution glide at any distance.
	var/frames = isitem(paper) ? 4 : sample_count(floor.wind_eye_distance())
	var/substeps = 24 / frames
	var/interval = 0.2 SECONDS / frames
	var/list/poses = new(frames + 1)
	for(var/frame in 0 to frames)
		if(frame)
			for(var/substep in 1 to substeps)
				integrate((paper.x - focus_x) * ICON_SIZE_X + offset_x, (focus_y - paper.y) * ICON_SIZE_Y + offset_y)
				if(abs(offset_x) >= 16 && !cross_edge(offset_x > 0 ? EAST : WEST))
					return
				if(abs(offset_y) >= 16 && !cross_edge(offset_y > 0 ? SOUTH : NORTH))
					return
		var/fold = 1 - 0.83 * min(1, height / 10) * abs(sin(TODEGREES(tilt)))
		var/matrix/pose = turn(rest * matrix(1, fold, MATRIX_SCALE), TODEGREES(roll))
		poses[frame + 1] = list((paper.x - start_x) * ICON_SIZE_X + offset_x, (paper.y - start_y) * ICON_SIZE_Y - offset_y, height, pose)

	var/dx = (start_x - paper.x) * ICON_SIZE_X
	var/dy = (start_y - paper.y) * ICON_SIZE_Y
	if(!poses[1][3])
		set_depth(paper, height > 0 || dx || dy)
		if(!height && !dx && !dy)
			landed = settle_pose(paper, poses[1], poses[frames + 1])

	var/glide_time = (paper.animate_movement && paper.glide_size) ? world.tick_lag * ICON_SIZE_X / paper.glide_size : 0
	// These are absolute poses. A named track would compose its change with
	// the last batch's folded transform and magnify edge-on pieces.
	for(var/i in 1 to length(poses))
		var/list/pose = poses[i]
		// On the floor, finish the skid directly in map coordinates.
		// Carrying a game-plane pixel_z across the depth change mirrors it.
		if(paper.layer >= TOPDOWN_LAYER)
			var/x = round(pose[1], 1)
			var/y = round(pose[2], 1)
			if(i == 1)
				animate(paper, pixel_x = x, pixel_y = y, pixel_w = rest_w, pixel_z = -rest_z, transform = pose[4], time = 0, flags = ANIMATION_END_NOW)
			else
				animate(pixel_x = x, pixel_y = y, transform = pose[4], time = interval, flags = ANIMATION_LINEAR_TRANSFORM)
			continue
		var/glide = glide_time ? min(1, (i - 1) * interval / glide_time) : 1
		var/px = rest_w + round(pose[1] + dx * glide, 1) - paper.pixel_x
		var/py = rest_z + round(pose[2] + dy * glide + pose[3], 1) - paper.pixel_y
		if(i == 1)
			animate(paper, pixel_w = px, pixel_z = py, transform = pose[4], time = 0, flags = ANIMATION_END_NOW)
		else
			animate(pixel_w = px, pixel_z = py, transform = pose[4], time = interval, flags = ANIMATION_LINEAR_TRANSFORM)

	// The child inherits translation and glide. Fade out over the last four
	// pixels of lift: a grounded sheet can still skid or spin for several poses.
	for(var/i in 1 to length(poses))
		var/list/pose = poses[i]
		var/lift = round(pose[3], 1)
		var/opacity = round(92 * min(1, lift / 4) / (1 + pose[3] / 26))
		var/drop = -rest_z - lift
		if(i == 1)
			animate(shadow, pixel_z = drop, alpha = opacity, time = 0, flags = ANIMATION_END_NOW)
		else
			animate(pixel_z = drop, alpha = opacity, time = interval)

/// Hand back the passengers during the last skid. Once the batch is over
/// there is less than one pixel of travel left on this same legal tile.
/datum/component/wind_flight/proc/settle_pose(obj/paper, list/first, list/last)
	if(gust || airflow || tornado || mode == "vortex" && age < 3.64 || mode == "gust" && !exposed && age < 1.45)
		return FALSE
	var/speed = abs(vx) + abs(vy)
	var/stopped = speed < 1 && abs(spin) < 0.1
	if(passengers)
		if(!stopped && (speed * WIND_SKID >= 1 || abs(offset_x + vx * WIND_SKID) >= 16 || abs(offset_y + vy * WIND_SKID) >= 16))
			return FALSE
		release_scraps(paper.loc, first)
	if(!stopped)
		return FALSE
	// A stalled page can still be turning flat or returning to its pivot.
	// Animate the exact resting pose so cleanup has no residual motion.
	if(!istype(paper, /obj/effect/decal/cleanable/litter/scrap))
		var/angle = round(roll, TORADIANS(360))
		if(abs(roll - angle) > 0.01)
			return FALSE
		roll = angle
		last[4] = rest
	if(istype(paper, /obj/effect/decal/cleanable/litter))
		last[1] = round(offset_x, 1)
		last[2] = -round(offset_y, 1)
	else
		if(abs(offset_x - paper.pixel_x) >= 0.5 || abs(offset_y + paper.pixel_y) >= 0.5)
			return FALSE
		offset_x = paper.pixel_x
		offset_y = -paper.pixel_y
		last[1] = paper.pixel_x
		last[2] = paper.pixel_y
	return TRUE

/obj/effect/abstract/wind_shadow
	icon = 'modular_aphelion/modules/vinde/icons/kinetic.dmi'
	icon_state = "shadow"
	alpha = 0
	layer = BELOW_OBJ_LAYER
	vis_flags = VIS_INHERIT_PLANE
	appearance_flags = RESET_TRANSFORM | RESET_COLOR | RESET_ALPHA
	blocks_emissive = EMISSIVE_BLOCK_NONE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

#undef WIND_DT
#undef WIND_GRAVITY
#undef WIND_AIR_DRAG
#undef WIND_GROUND_DRAG
#undef WIND_SKID
