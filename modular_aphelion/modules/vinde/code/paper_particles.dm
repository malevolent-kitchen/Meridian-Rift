/// Each companion has a stable anchor for the handoff back to its original decal.
/datum/component/wind_flight
	/// Each sprite in this list gives the landing offset for the passenger at the same index.
	var/list/motes

/// One lazy sprite per occupied slot and shape, including the exact torn masks.
/datum/component/wind_flight/proc/attach_paper_particles()
	/// Flights share one sprite for each combination of nine positions and twelve torn masks.
	var/static/list/sprites[108]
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
		var/index = slot * 12 + sheet.paper_shape
		if(!sprites[index])
			sprites[index] = new /obj/effect/abstract/wind_scrap(null, slot, sheet)
		motes[i] = sprites[index]
	leader.vis_contents += motes

/datum/component/wind_flight/proc/detach_paper_particles()
	var/obj/leader = parent
	leader.vis_contents -= motes
	motes = null

/// Keep the leader's translation and glide, but fold each scrap on its own axis.
/obj/effect/abstract/wind_scrap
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
	// Rock the off-center cutouts around their landing anchors.
	for(var/frame in 0 to 20)
		var/angle = phase + hand * frame * 18
		var/fold = cos(3 * angle + bearing)
		var/matrix/pose = turn(matrix(1, 0.96 + 0.04 * fold, MATRIX_SCALE), 6 * sin(angle + bearing))
		if(!frame)
			transform = pose
		else if(frame == 1)
			animate(src, transform = pose, time = beat, loop = -1, flags = ANIMATION_LINEAR_TRANSFORM)
		else
			animate(transform = pose, time = beat, flags = ANIMATION_LINEAR_TRANSFORM)
