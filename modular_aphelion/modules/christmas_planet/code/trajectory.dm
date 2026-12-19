// Paths use tiles east and south of the anomaly, with positive clockwise angles.
// Time on a path is in deciseconds, like world.time.
#define CHRISTMAS_SHOT_STEPS 145
#define CHRISTMAS_SHOT_STEP (0.01 SECONDS)

/obj/effect/christmas_spinner
	/// The one-shot sprite rises, settles and spins up before the branches can hit.
	var/rooted_until
	/// Each fir starts its own path, including the one that joins in phase three.
	var/orbit = 0
	/// Center of the moving branches, before rounding to a turf.
	var/vector/position
	/// Future positions sampled lazily and shared by every rider this tick.
	var/list/future = list()

/obj/structure/christmas_snow_anomaly/proc/plant_tree()
	var/index = length(trees) + 1
	var/vector/start = tree_at(index, 0)
	var/obj/effect/christmas_spinner/tree = new(locate(x + round(start.x, 1), y - round(start.y, 1), z))
	trees += tree
	christmas_anchor(tree, x + start.x, y - start.y)
	tree.set_spin(index % 2 ? 1 : -1, FALSE)
	tree.icon_state = "rise"
	tree.rooted_until = world.time + 3.8 SECONDS

/// Integrate a linear acceleration over the first second of travel. Use the
/// same clock for the trunk, the client frames and the next server update.
/obj/effect/christmas_spinner/proc/travel_time(now)
	var/age = max(0, now - rooted_until)
	return age < 1 SECONDS ? age * age / (2 SECONDS) : age - 0.5 SECONDS

/obj/structure/christmas_snow_anomaly/proc/tree_speed()
	return TODEGREES(phase == 1 ? 0.32 : phase == 2 ? 0.42 : 0.51) / (1 SECONDS)

/obj/structure/christmas_snow_anomaly/proc/tree_at(index, travel)
	if(index == 3)
		return vector(6.7 * cos(TODEGREES(0.6) - travel), 4.9 * sin(TODEGREES(1.2) - 2 * travel))
	var/angle = travel + (index - 1) * 180
	var/radius = 6.35 + 1.5 * sin(2 * travel + (index - 1) * TODEGREES(0.85))
	if(phase > 1)
		radius -= 2.45 * max(0, cos(3 * travel + (index - 1) * 180))
	return vector(radius * cos(angle), radius * sin(angle))

/obj/structure/christmas_snow_anomaly/proc/move_trees()
	var/speed = tree_speed()
	// Sample the sharp inward turns at the fir sprite's 20 fps.
	var/frames = ceil(SSfastprocess.wait / (0.05 SECONDS))
	var/frame_time = SSfastprocess.wait / frames
	for(var/i in 1 to length(trees))
		var/obj/effect/christmas_spinner/tree = trees[i]
		if(world.time < tree.rooted_until)
			continue
		if(!tree.position)
			tree.icon_state = "whirl"
		var/travel = tree.travel_time(world.time)
		var/elapsed = travel - tree.travel_time(last_step)
		tree.orbit += elapsed * speed
		tree.set_spin(i % 2 ? 1 : -1, stage == "spin")
		tree.future.Cut()
		var/vector/point = tree_at(i, tree.orbit)
		tree.position = point
		christmas_anchor(tree, x + point.x, y - point.y)
		if(elapsed)
			var/obj/effect/temp_visual/christmas_track/track = new(tree.loc)
			track.pixel_w = tree.pixel_w
			track.pixel_z = tree.pixel_z
		for(var/frame in 1 to frames)
			var/lead = tree.travel_time(world.time + frame * frame_time) - travel
			var/vector/ahead = tree_at(i, tree.orbit + lead * speed)
			var/px = round((x + ahead.x - tree.x) * ICON_SIZE_X, 1)
			var/py = round((y - ahead.y - tree.y) * ICON_SIZE_Y, 1)
			if(frame == 1)
				animate(tree, pixel_w = px, pixel_z = py, time = frame_time)
			else
				animate(pixel_w = px, pixel_z = py, time = frame_time)
	last_step = world.time

/// Keep the server on the current tile while the client glides to the next
/// sample. Rebase both ends on that tile, including when the anchor changes.
/proc/christmas_anchor(atom/movable/part, px, py)
	var/turf/anchor = locate(round(px, 1), round(py, 1), part.z)
	if(part.loc != anchor)
		part.forceMove(anchor)
	part.pixel_w = round((px - anchor.x) * ICON_SIZE_X, 1)
	part.pixel_z = round((py - anchor.y) * ICON_SIZE_Y, 1)

/obj/structure/christmas_snow_anomaly/proc/tree_near(mob/living/player)
	for(var/obj/effect/christmas_spinner/tree as anything in trees)
		if(!tree.position)
			continue
		var/dx = player.x - x - tree.position.x
		var/dy = y - player.y - tree.position.y
		if(dx * dx + dy * dy < 0.96 * 0.96)
			return tree

/obj/effect/christmas_whirl
	name = "low whirlwind"
	desc = "Round and round..."
	icon = 'modular_aphelion/modules/christmas_planet/icons/whirl.dmi'
	icon_state = "vortex"
	pixel_x = -48
	pixel_y = -24
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = BELOW_MOB_LAYER
	plane = ABOVE_LIGHTING_PLANE
	blocks_emissive = EMISSIVE_BLOCK_NONE
	/// Exact center relative to the anomaly.
	var/vector/position
	/// Clockwise for +1, counterclockwise for -1.
	var/spin
	/// Riders already in orbit keep their turn after the funnel disappears.
	var/spent = FALSE

/obj/effect/christmas_whirl/Initialize(mapload)
	. = ..()
	var/mutable_appearance/streamers = mutable_appearance('modular_aphelion/modules/christmas_planet/icons/streamers.dmi', "curl")
	// Draw at the foot of the funnel. The parent mirrors both for reverse spins.
	streamers.pixel_y = -28
	add_overlay(streamers)

/// Keep the circling flakes attached through clothing changes and wind rides.
/obj/effect/overlay/christmas_powder
	icon = 'modular_aphelion/modules/christmas_planet/icons/snow_wake.dmi'
	icon_state = "powder"
	pixel_x = -16
	pixel_y = -16
	vis_flags = VIS_INHERIT_PLANE
	layer = ABOVE_ALL_MOB_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/obj/structure/christmas_snow_anomaly/proc/set_powder(mob/living/player, enabled = TRUE)
	var/obj/effect/overlay/christmas_powder/flakes = powder[player]
	if(enabled)
		if(!flakes)
			flakes = new
			powder[player] = flakes
			player.vis_contents += flakes
	else if(flakes)
		powder -= player
		player.vis_contents -= flakes
		qdel(flakes)

/obj/structure/christmas_snow_anomaly/proc/clear_powder()
	for(var/mob/living/player as anything in powder)
		set_powder(player, FALSE)

/obj/effect/temp_visual/christmas_rebound
	icon = 'modular_aphelion/modules/christmas_planet/icons/snow_wake.dmi'
	icon_state = "burst"
	pixel_x = -16
	pixel_y = -16
	layer = ABOVE_ALL_MOB_LAYER
	randomdir = FALSE
	duration = 0.5 SECONDS

/obj/effect/temp_visual/christmas_rebound/Initialize(mapload, vector/point, height)
	. = ..()
	if(!point)
		return INITIALIZE_HINT_QDEL
	pixel_x += round((point.x - round(point.x, 1)) * ICON_SIZE_X, 1)
	pixel_y += round(height - (point.y - round(point.y, 1)) * ICON_SIZE_Y, 1)

/obj/structure/christmas_snow_anomaly/proc/start_whirls()
	var/count = max(3, required_hits)
	for(var/i in 0 to count - 1)
		var/angle = dir2angle(heading) - 90 + i * 360 / count
		var/radius = 4.6 + 0.35 * sin(TODEGREES(attempt + i))
		var/vector/point = vector(radius * cos(angle), radius * sin(angle))
		var/obj/effect/christmas_whirl/whirl = new(locate(x + round(point.x, 1), y - round(point.y, 1), z))
		whirl.position = point
		whirl.spin = sign(rotation) * (i % 2 ? 1 : -1)
		whirl.transform = matrix().Scale(whirl.spin, 0.72)
		whirl.pixel_x += round((point.x - round(point.x, 1)) * ICON_SIZE_X, 1)
		whirl.pixel_y -= round((point.y - round(point.y, 1)) * ICON_SIZE_Y, 1)
		whirls += whirl

/// Powdered riders can also take a running start off a passing branch.
/obj/structure/christmas_snow_anomaly/proc/catch_wind(mob/living/player, obj/effect/christmas_spinner/tree)
	if(stage != "spin" || !(player in powder) || !isturf(player.loc))
		return FALSE
	var/vector/point = vector(player.x - x, y - player.y)
	var/obj/effect/christmas_whirl/caught
	if(!tree)
		for(var/obj/effect/christmas_whirl/whirl as anything in whirls)
			if(whirl.spent)
				continue
			var/vector/delta = point - whirl.position
			if(delta.size < 1.42)
				caught = whirl
				break
		if(!caught)
			return FALSE
	var/obj/effect/christmas_lift/ride = new(player.loc, player, src, caught, tree)
	return !QDELETED(ride)

/// A shot stores only the launch, each bank and the final point. The z
/// component of each node is the time of contact relative to release.
/datum/christmas_shot
	var/list/nodes = list()
	var/finish = "out"
	var/obj/effect/christmas_whirl/destination
	var/segment = 1

/// The leading branch kicks slightly outward from its tangent.
/proc/christmas_bat(index, vector/delta)
	var/angle = arctan(delta.x, delta.y) + (index % 2 ? 1 : -1) * TODEGREES(1.28)
	return vector(15 * cos(angle), 15 * sin(angle))

/// Sample collisions every hundredth of a second, even on slow server ticks.
/// A tree can only bat us again after we clear its branches.
/obj/structure/christmas_snow_anomaly/proc/trace_shot(vector/start, vector/velocity, obj/effect/christmas_whirl/from, last_tree = 0)
	var/datum/christmas_shot/shot = new
	var/px = start.x
	var/py = start.y
	var/elapsed = 0
	shot.nodes += vector(px, py, elapsed)
	// Allow another five pixels at the shell's edge, including on bank shots.
	var/core = 1.7 - (phase - 1) * 0.12
	var/rate = tree_speed()
	var/vector/step_delta = velocity * (CHRISTMAS_SHOT_STEP / (1 SECONDS))
	for(var/sample in 1 to CHRISTMAS_SHOT_STEPS)
		px += step_delta.x
		py += step_delta.y
		elapsed = sample * CHRISTMAS_SHOT_STEP
		if(px * px + py * py <= core * core)
			shot.finish = "hit"
			break
		if(max(abs(px), abs(py)) >= 9.25)
			break
		for(var/obj/effect/christmas_whirl/whirl as anything in whirls)
			if(whirl == from || whirl.spent)
				continue
			var/wx = px - whirl.position.x
			var/wy = py - whirl.position.y
			if(wx * wx + wy * wy <= 1.31 * 1.31)
				shot.finish = "catch"
				shot.destination = whirl
				break
		if(shot.destination)
			break
		for(var/i in 1 to length(trees))
			var/obj/effect/christmas_spinner/tree = trees[i]
			if(!length(tree.future))
				tree.future.len = CHRISTMAS_SHOT_STEPS
			if(!tree.future[sample])
				tree.future[sample] = tree_at(i, tree.orbit + rate * elapsed)
			var/vector/branch = tree.future[sample]
			var/dx = px - branch.x
			var/dy = py - branch.y
			if(dx * dx + dy * dy > 1.23 * 1.23)
				if(last_tree == i)
					last_tree = 0
				continue
			if(last_tree == i)
				continue
			shot.nodes += vector(px, py, elapsed)
			step_delta = christmas_bat(i, vector(dx, dy)) * (CHRISTMAS_SHOT_STEP / (1 SECONDS))
			last_tree = i
			from = null
			break
	shot.nodes += vector(px, py, elapsed)
	return shot

/// Lead the branch by the travel time to contact. This uses the same moving
/// targets as a rider without taking a seat, registering a launch or scoring.
/obj/structure/christmas_snow_anomaly/proc/pitch_snow(index)
	var/obj/effect/christmas_spinner/fir = trees[index]
	var/vector/tree = tree_at(index, fir.orbit + tree_speed() * 0.32 SECONDS)
	var/angle = arctan(-tree.x, -tree.y) - (index % 2 ? 1 : -1) * TODEGREES(1.28)
	var/vector/offset = vector(cos(angle), sin(angle))
	var/datum/christmas_shot/path = trace_shot(tree + offset * 4.25, offset * -9.5, null)
	example = new(loc, path)

/obj/effect/temp_visual/christmas_example
	name = "loose snow"
	icon = 'modular_aphelion/modules/christmas_planet/icons/bank_example.dmi'
	icon_state = "snowball"
	layer = ABOVE_MOB_LAYER
	randomdir = FALSE
	var/obj/effect/overlay/christmas_shade/shade

/obj/effect/temp_visual/christmas_example/Initialize(mapload, datum/christmas_shot/path)
	if(!path)
		..()
		return INITIALIZE_HINT_QDEL
	var/vector/end = path.nodes[length(path.nodes)]
	duration = end.z
	. = ..()
	shade = new(loc)
	var/previous = 0
	for(var/vector/point as anything in path.nodes)
		var/px = round(point.x * ICON_SIZE_X, 1)
		var/py = -round(point.y * ICON_SIZE_Y, 1)
		var/step_time = point.z - previous
		var/chain = previous ? ANIMATION_CONTINUE : ANIMATION_END_NOW
		animate(src, pixel_w = px, pixel_z = py + 24, time = step_time, flags = chain)
		animate(shade, pixel_w = px, pixel_z = py, time = step_time, flags = chain)
		previous = point.z

/obj/effect/temp_visual/christmas_example/Destroy()
	QDEL_NULL(shade)
	return ..()

/// A separate ground mark shows where the rider will land.
/obj/effect/overlay/christmas_shade
	icon = 'modular_aphelion/modules/christmas_planet/icons/bank_example.dmi'
	icon_state = "shade"
	layer = BELOW_MOB_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	animate_movement = NO_STEPS
	anchored = TRUE
	blocks_emissive = EMISSIVE_BLOCK_NONE

/// The carrier owns all visual offsets. Dropping out of the wind never
/// changes the rider's speed, posture or transform.
/obj/effect/christmas_lift
	name = "rising snow"
	anchored = TRUE
	animate_movement = NO_STEPS
	layer = ABOVE_MOB_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	movement_type = FLOATING
	var/obj/structure/christmas_snow_anomaly/target
	var/mob/living/rider
	var/obj/effect/overlay/christmas_shade/shade
	/// The current orbit or the source of the last launch, including tree banks.
	var/obj/effect/christmas_whirl/whirl
	/// All passengers share the same moving turf. Steering only shifts their sprites.
	var/obj/effect/temp_visual/wind_vortex/column/christmas_planet/column
	var/next_steer = 0
	/// Releasing uses the same shot that lit the core.
	var/datum/christmas_shot/shot
	var/launched = FALSE
	var/links = 0
	var/angle
	/// Start of this orbit or flight.
	var/started
	var/last_update
	/// Only this rider sees the core open when their shot would hit.
	var/image/core_glow
	var/client/viewer

/obj/effect/christmas_lift/Initialize(mapload, mob/living/player, obj/structure/christmas_snow_anomaly/giant, obj/effect/christmas_whirl/caught, obj/effect/christmas_spinner/tree, obj/effect/temp_visual/wind_vortex/column/christmas_planet/column)
	. = ..()
	if(!player || !giant || !player.forceMove(src) || player.loc != src)
		return INITIALIZE_HINT_QDEL
	target = giant
	target.lifts += src
	rider = player
	shade = new(loc)
	shade.pixel_y = -12
	shade.transform = matrix().Scale(1.5)
	vis_contents += rider
	var/vector/point = vector(x - giant.x, giant.y - y)
	if(tree)
		var/index = giant.trees.Find(tree)
		shot = giant.trace_shot(point, christmas_bat(index, point - tree.position), null, index)
		rebound(point, 0)
		launch()
	else if(caught)
		capture(caught, point, world.time)
	else
		src.column = column
		target.set_powder(player)
		started = world.time
		soar(started)

/// Keep input on its own animation track, within half a tile of the wind.
/// Project diagonal and tangential movement onto the rim so riders can turn
/// there without ever moving the column, its pickup zone or other riders.
/obj/effect/christmas_lift/relaymove(mob/living/user, direction)
	if(user != rider || QDELETED(column) || world.time < next_steer || user.incapacitated || !(direction in GLOB.alldirs))
		return FALSE
	var/bearing = dir2angle(direction)
	var/vector/offset = vector(pixel_x + round(8 * sin(bearing), 1), pixel_y + round(8 * cos(bearing), 1))
	var/radius = ICON_SIZE_X / 2
	if(offset.size > radius)
		offset *= radius / offset.size
	// Round toward the center to keep integer pixels inside the circle.
	var/px = sign(offset.x) * round(abs(offset.x))
	var/py = sign(offset.y) * round(abs(offset.y))
	if(px == pixel_x && py == pixel_y)
		return FALSE
	next_steer = world.time + 0.1 SECONDS
	rider.setDir(direction)
	steer(px, py)
	return TRUE

/obj/effect/christmas_lift/proc/steer(px, py)
	animate(src, pixel_x = px, pixel_y = py, time = 0.1 SECONDS, flags = ANIMATION_PARALLEL, tag = "christmas_steer")
	animate(shade, pixel_x = px, pixel_y = py - 12, time = 0.1 SECONDS, flags = ANIMATION_PARALLEL, tag = "christmas_steer")

/// A faded column still protects its passengers until touchdown.
/obj/effect/christmas_lift/proc/soar(now)
	// Start from the same endpoint as the column without interrupting steering.
	animate(src, tag = "christmas_glide")
	animate(shade, tag = "christmas_glide")
	if(column)
		var/turf/open/next = column.loc
		var/turf/open/ground = loc
		if(QDELETED(column) || !istype(ground) || (next != ground && (!ground.wind_path_to(next) || next.is_blocked_turf(exclude_mobs = TRUE))))
			column = null
			steer(0, 0)
		else
			anchor(next)
	var/interval = SSfastprocess.wait / 2
	var/drift_x = column?.pixel_w || 0
	var/drift_y = column?.pixel_z || 0
	var/mid_x = (pixel_w + drift_x) / 2
	var/mid_y = (shade.pixel_z + drift_y) / 2
	animate(shade, pixel_w = drift_x, pixel_z = drift_y, time = SSfastprocess.wait, tag = "christmas_glide")
	for(var/step in 1 to 2)
		var/at = now + step * interval
		var/age = at - started
		var/rise = min(1, age / (0.35 SECONDS))
		if(target.stage == "slam")
			rise *= clamp((target.deadline - at) / (0.35 SECONDS), 0, 1)
		var/turn_angle = target.rotation * age * 0.7
		// The funnel is 76 pixels tall. Keep the boots at its crown.
		var/height = rise * (79 + 3 * sin(turn_angle) + 2 * sin(2 * turn_angle))
		var/matrix/lean = turn(matrix(), 22 * rise * sin(turn_angle))
		if(step == 1)
			animate(src, pixel_w = round(mid_x, 1), pixel_z = round(mid_y + height, 1), transform = lean, time = interval, tag = "christmas_glide")
		else
			animate(pixel_w = drift_x, pixel_z = round(drift_y + height, 1), transform = lean, time = interval)

/obj/effect/christmas_lift/proc/capture(obj/effect/christmas_whirl/caught, vector/point, now)
	if(launched)
		links++
		rebound(point, 18)
	playsound(src, 'modular_aphelion/modules/christmas_planet/sound/whirl_catch.ogg', 32, TRUE, extrarange = SHORT_RANGE_SOUND_EXTRARANGE)
	launched = FALSE
	whirl = caught
	anchor(caught.loc)
	angle = arctan(point.x - whirl.position.x, point.y - whirl.position.y)
	started = now
	last_update = now
	aim_shot(0)

/obj/effect/christmas_lift/proc/orbit_position(bearing = angle)
	var/radius = 1.14 + 0.12 * min(2, links)
	return whirl.position + vector(cos(bearing), sin(bearing)) * radius

/obj/effect/christmas_lift/proc/aim_shot(age, brake = FALSE)
	var/vector/point = orbit_position()
	var/speed = whirl.spin * min(18, 10.5 + 2.3 * min(1, age) + 2 * links)
	shot = target.trace_shot(point, vector(-sin(angle), cos(angle)) * speed, whirl)
	show_core(shot.finish == "hit" && length(target.hits) < target.required_hits ? rider.client : null)

	// The glow and release use the position reached now. Animate ahead to the next
	// sample so the rider doesn't trail the cue by an entire processing tick.
	var/interval = SSfastprocess.wait / (1 SECONDS)
	var/ahead = orbit_angle(age + interval, interval, brake)
	var/midpoint = (angle + ahead) / 2
	fly_to(orbit_position(midpoint), 14 + 3 * sin(2 * midpoint), 25 * cos(midpoint) * whirl.spin, SSfastprocess.wait / 2)
	fly_to(orbit_position(ahead), 14 + 3 * sin(2 * ahead), 25 * cos(ahead) * whirl.spin, SSfastprocess.wait / 2, ANIMATION_CONTINUE)

/// Only the rider whose shot will connect sees the gold core.
/obj/effect/christmas_lift/proc/show_core(client/recipient)
	if(viewer == recipient)
		return
	if(viewer)
		viewer.images -= core_glow
	viewer = recipient
	if(!viewer)
		core_glow = null
		return
	core_glow = image(icon = target.icon, loc = target, icon_state = "open")
	core_glow.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	viewer.images += core_glow

/// Slow through the inward firing arc and grant extra time on a bank shot.
/obj/effect/christmas_lift/proc/orbit_pace(bearing)
	if(length(shot.nodes) > 2)
		return shot.finish == "hit" ? 0.27 : 0.66
	var/vector/point = orbit_position(bearing)
	if(whirl.spin * (point.x * sin(bearing) - point.y * cos(bearing)) <= 0)
		return 1
	return abs(point.x * cos(bearing) + point.y * sin(bearing)) < 0.36 * point.size ? 0.57 : 1

/obj/effect/christmas_lift/proc/orbit_angle(age, elapsed, brake)
	// At full speed one fastprocess tick can skip the entire firing arc.
	// Sample the slowdown at 20 Hz, but trace only once per update.
	var/steps = clamp(ceil(elapsed * 20), 1, 8)
	var/speed = 2.35 + (target.phase - 1) * 0.3 + min(1.3, age * 0.52) + 0.22 * links
	var/turn_step = TODEGREES(elapsed * whirl.spin * speed / steps)
	var/bearing = angle
	for(var/i in 1 to steps)
		bearing += turn_step * min(brake ? 0.31 : 1, orbit_pace(bearing))
	return bearing

/obj/effect/christmas_lift/proc/orbit_step(age, elapsed, brake)
	angle = orbit_angle(age, elapsed, brake)
	aim_shot(age, brake)

/obj/effect/christmas_lift/proc/ground_at(vector/point)
	return locate(target.x + round(point.x, 1), target.y - round(point.y, 1), target.z)

/obj/effect/christmas_lift/proc/rebound(vector/point, height)
	new /obj/effect/temp_visual/christmas_rebound(ground_at(point), point, height)

/// Preserve the previous client endpoint across turf changes. Both the wind
/// and its passengers glide from there, even if the next tick arrives late.
/proc/christmas_rebase(atom/movable/part, turf/next)
	if(next == part.loc)
		return
	part.pixel_w += (part.x - next.x) * ICON_SIZE_X
	part.pixel_z += (part.y - next.y) * ICON_SIZE_Y
	part.forceMove(next)

/obj/effect/christmas_lift/proc/anchor(turf/next)
	christmas_rebase(shade, next)
	christmas_rebase(src, next)

/obj/effect/christmas_lift/proc/fly_to(vector/point, height, tilt, interval, flags = ANIMATION_END_NOW)
	var/dx = round((target.x - x + point.x) * ICON_SIZE_X, 1)
	var/dy = round((target.y - y - point.y) * ICON_SIZE_Y + height, 1)
	animate(src, pixel_w = dx, pixel_z = dy, transform = turn(matrix(), tilt), time = interval, flags = flags)
	animate(shade, pixel_w = dx, pixel_z = round(dy - height, 1), time = interval, flags = flags)

/// Animate ahead to the next fastprocess tick, preserving every bank between
/// ticks. The authoritative segment advances only after actual contact.
/obj/effect/christmas_lift/proc/animate_shot(elapsed)
	var/vector/end = shot.nodes[length(shot.nodes)]
	var/stop = min(end.z, elapsed + SSfastprocess.wait)
	var/segment = shot.segment
	var/at = elapsed
	while(at < stop)
		var/vector/start = shot.nodes[segment]
		var/vector/next = shot.nodes[segment + 1]
		var/sample = min(at + 0.1 SECONDS, next.z, stop)
		var/vector/point = start + (next - start) * ((sample - start.z) / (next.z - start.z))
		var/height = 18 + 16 * sin(180 * sample / end.z)
		fly_to(point, height, sample * 360 * 1.65 / (1 SECONDS), sample - at, at == elapsed ? ANIMATION_END_NOW : ANIMATION_CONTINUE)
		at = sample
		if(at >= next.z)
			segment++

/obj/effect/christmas_lift/proc/launch()
	if(!shot || launched || target.stage != "spin" || rider.stat != STABLE || rider.incapacitated)
		return FALSE
	show_core(null)
	launched = TRUE
	started = world.time
	animate_shot(0)
	playsound(src, 'modular_aphelion/modules/christmas_planet/sound/whirl_launch.ogg', 45, TRUE, falloff_distance = 2)
	return TRUE

/obj/effect/christmas_lift/proc/advance(now = world.time)
	if(QDELETED(rider) || rider.loc != src || rider.stat != STABLE || QDELETED(target))
		qdel(src)
		return
	var/elapsed = now - started
	if(whirl && !launched)
		if(now > last_update)
			orbit_step(elapsed / (1 SECONDS), (now - last_update) / (1 SECONDS), rider.client?.keys_held["Shift"])
			last_update = now
		return
	if(!launched)
		soar(now)
		return
	var/vector/end = shot.nodes[length(shot.nodes)]
	while(shot.segment < length(shot.nodes) - 1)
		var/vector/bank = shot.nodes[shot.segment + 1]
		if(elapsed < bank.z)
			break
		shot.segment++
		rebound(bank, 18 + 16 * sin(180 * bank.z / end.z))
	// Match the recovery deadline exactly. Subtracting started can round a hit down.
	if(now < started + end.z)
		var/vector/start = shot.nodes[shot.segment]
		var/vector/next = shot.nodes[shot.segment + 1]
		var/fraction = (elapsed - start.z) / (next.z - start.z)
		anchor(ground_at(start + (next - start) * fraction))
		animate_shot(elapsed)
		return
	if(shot.finish == "catch" && target.stage == "spin" && !QDELETED(shot.destination) && !shot.destination.spent)
		capture(shot.destination, end, now)
		return
	if(shot.finish == "hit")
		rebound(end, 18)
		recoil(end)
		return
	anchor(ground_at(end))
	var/mob/living/player = rider
	var/obj/structure/christmas_snow_anomaly/giant = target
	qdel(src)
	christmas_fling(player, encounter = giant)

/// Hand movement back immediately. An additive arc from the point of impact
/// to the landing tile leaves the rider's own transform and offsets intact.
/obj/effect/christmas_lift/proc/recoil(vector/end)
	var/angle_out = arctan(end.x, end.y)
	var/turf/landing = target.landing_turf(ground_at(vector(3.5 * cos(angle_out), 3.5 * sin(angle_out))))
	var/mob/living/player = rider
	var/dx = round((target.x - landing.x + end.x) * ICON_SIZE_X, 1)
	var/dy = round((target.y - landing.y - end.y) * ICON_SIZE_Y + 18, 1)
	anchor(landing)
	target.impact(src)
	qdel(src)
	animate(player, pixel_w = dx, pixel_z = dy, time = 0, flags = ANIMATION_PARALLEL | ANIMATION_RELATIVE)
	var/last_x = dx
	var/last_y = dy
	for(var/step in 1 to 5)
		var/progress = step / 5
		var/px = round(dx * (1 - progress), 1)
		var/py = round(dy * (1 - progress) + 22 * sin(progress * 180), 1)
		animate(player, pixel_w = px - last_x, pixel_z = py - last_y, time = 0.11 SECONDS, flags = ANIMATION_CONTINUE | ANIMATION_RELATIVE)
		last_x = px
		last_y = py

/obj/effect/christmas_lift/Exited(atom/movable/gone, direction)
	. = ..()
	if(gone == rider)
		vis_contents -= gone
		if(!QDELETED(src))
			// Moved() still needs our turf to remove the rider from the old grid cell.
			show_core(null)
			target.lifts -= src
			rider = null
			QDEL_IN(src, 0)

/obj/effect/christmas_lift/Destroy()
	show_core(null)
	QDEL_NULL(shade)
	if(rider?.loc == src)
		var/turf/landing = whirl && !launched ? ground_at(orbit_position()) : loc
		rider.forceMove(target.landing_turf(landing))
	if(target)
		target.lifts -= src
	rider = null
	target = null
	shot = null
	whirl = null
	column = null
	return ..()

#undef CHRISTMAS_SHOT_STEP
#undef CHRISTMAS_SHOT_STEPS
