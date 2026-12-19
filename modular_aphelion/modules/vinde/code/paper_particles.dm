/// Each companion has a stable anchor for the handoff back to its original decal.
/datum/component/wind_flight
	/// Each sprite in this list gives the landing offset for the passenger at the same index.
	var/list/motes
	/// A full group uses this single animated sprite for all nine companions.
	var/obj/effect/abstract/wind_scrap/bundle

/// One lazy sprite per occupied slot and shape, including the exact torn masks.
/datum/component/wind_flight/proc/attach_paper_particles()
	/// Flights share one sprite for each combination of nine positions and seventeen paper shapes.
	var/static/list/sprites[153]
	var/obj/leader = parent
	var/occupied = NONE
	motes = new /list(length(passengers))
	for(var/i in 1 to length(passengers))
		var/obj/effect/decal/cleanable/litter/sheet = passengers[i]
		// Match the original bearing. Spread already overlapping sheets apart.
		var/dx = sheet.pixel_x - leader.pixel_x
		var/dy = sheet.pixel_y - leader.pixel_y
		var/slot = (seed + i * 4) % 9
		if(abs(dx) + abs(dy) > 2)
			slot = round((arctan(dx, dy) + 360) / 40, 1) % 9
		// Visit neighbors alternately on either side, nearest first.
		for(var/stride in 1 to 8)
			if(!(occupied & (1 << slot)))
				break
			slot = (slot + 9 + (stride % 2 ? stride : -stride)) % 9
		occupied |= 1 << slot
		var/index = slot * 17 + sheet.paper_shape
		if(!sprites[index])
			sprites[index] = new /obj/effect/abstract/wind_scrap(null, slot, sheet)
		motes[i] = sprites[index]
	// Only full decorative groups overlap enough to share the baked flutter.
	// Keep all exact anchors for touchdown and any midair interruption.
	if(length(motes) == 9 && leader.type == /obj/effect/decal/cleanable/litter/scrap)
		/// Full groups share these twelve animation loops to reduce the number of sprites per flight.
		var/static/list/loops[12]
		var/index = 1 + abs(seed + leader.pixel_x + 3 * leader.pixel_y) % 12
		if(!loops[index])
			var/obj/effect/abstract/wind_scrap/cluster = new
			cluster.icon = 'modular_aphelion/modules/vinde/icons/flutter.dmi'
			cluster.icon_state = "flutter[index]"
			cluster.pixel_x = -8
			cluster.pixel_y = -8
			loops[index] = cluster
		bundle = loops[index]
		leader.vis_contents += bundle
	else
		leader.vis_contents += motes

/datum/component/wind_flight/proc/detach_paper_particles()
	var/obj/leader = parent
	if(bundle)
		leader.vis_contents -= bundle
		bundle = null
	else
		leader.vis_contents -= motes
	motes = null

/// Keep the leader's translation and glide, but fold each scrap on its own axis.
/obj/effect/abstract/wind_scrap
	icon = 'modular_aphelion/modules/vinde/icons/kinetic.dmi'
	icon_state = "sheet1"
	appearance_flags = KEEP_APART | RESET_TRANSFORM | RESET_COLOR
	vis_flags = VIS_INHERIT_PLANE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = ABOVE_MOB_LAYER
	blocks_emissive = EMISSIVE_BLOCK_NONE

/obj/effect/abstract/wind_scrap/Initialize(mapload, slot = 0, obj/effect/decal/cleanable/litter/sheet)
	. = ..()
	if(!sheet)
		return
	icon = sheet.icon
	icon_state = sheet.icon_state
	var/shape = (sheet.paper_shape - 1) % 5 + 1
	var/bearing = slot * 40 + (shape - 3) * 4
	pixel_x = round(9 * cos(bearing), 1)
	pixel_y = round(6 * sin(bearing), 1)
	var/hand = (slot + shape) % 2 ? 1 : -1
	var/phase = rand(0, 359)
	var/beat = rand(65, 108) * 0.01
	// The client interpolates one closed loop. Torn masks retain the original
	// 32px canvas, so a full turn would swing the ink around empty space and
	// then jump back to the anchor at touchdown. Let those pieces rock instead.
	for(var/frame in 0 to 20)
		var/angle = phase + hand * frame * 18
		var/fold = cos(3 * angle + bearing)
		var/matrix/pose
		if(sheet.paper_shape > 5)
			pose = turn(matrix(1, 0.96 + 0.04 * fold, MATRIX_SCALE), 6 * sin(angle + bearing))
		else
			pose = turn(matrix(0.95, 0.69 + 0.28 * fold, MATRIX_SCALE), angle + 6 * sin(2 * angle + bearing))
			pose.c = 2.4 * sin(angle + bearing)
			pose.f = 1.8 * cos(2 * angle + shape * 72)
		if(!frame)
			transform = pose
		else if(frame == 1)
			animate(src, transform = pose, time = beat, loop = -1, flags = ANIMATION_LINEAR_TRANSFORM)
		else
			animate(transform = pose, time = beat, flags = ANIMATION_LINEAR_TRANSFORM)
