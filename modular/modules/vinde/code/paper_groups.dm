/// Leave an ordinary handful (including the 17-sheet focus demo) completely
/// independent. A crowded cast can share trajectories, never across a tile edge.
#define WIND_FREE_SHEETS 17
#define WIND_GROUP_SIZE 10

/// Keep the different lift profiles separate. An intact stack must wait until
/// its pressure front arrives before either half can leave the floor.
/proc/group_wind_scraps(list/targets, split = FALSE)
	if(length(targets) <= WIND_FREE_SHEETS)
		return
	var/list/kinds
	for(var/obj/effect/decal/cleanable/litter/sheet in targets)
		var/kind
		if(sheet.type == /obj/effect/decal/cleanable/litter/scrap)
			kind = "scrap"
		else if(sheet.type == /obj/effect/decal/cleanable/litter)
			if(sheet.paper_shape)
				kind = sheet.wind_height == 52 ? "loose" : "base"
			else if(split && sheet.icon_state)
				kind = "pile"
		if(!kind || !isturf(sheet.loc) || length(sheet.contents))
			continue
		if(!sheet.catches_wind() || sheet.GetComponent(/datum/component/wind_flight) || QDELETED(sheet))
			continue
		LAZYADDASSOCLIST(kinds, kind, sheet)
	var/list/groups
	for(var/kind in kinds)
		var/list/sheets = kinds[kind]
		if(length(sheets) > WIND_FREE_SHEETS)
			LAZYINITLIST(groups)
			pack_wind_scraps(sheets, groups)
	return groups

/proc/pack_wind_scraps(list/sheets, list/groups)
	// Keep at least one handful of independent flight paths. Neighbors in the
	// same quarter of a tile make the smallest jump when the current takes hold.
	var/count = length(sheets)
	var/size = min(WIND_GROUP_SIZE, CEILING(count / WIND_FREE_SHEETS, 1))
	var/list/tiles
	for(var/obj/sheet as anything in sheets)
		LAZYADDASSOCLIST(tiles, sheet.loc, sheet)
	for(var/turf/open/floor as anything in tiles)
		var/list/local = tiles[floor]
		if(length(local) < 2)
			continue
		var/list/leaders = new(4)
		for(var/obj/sheet as anything in local)
			var/section = 1 + (sheet.pixel_x > 0) + 2 * (sheet.pixel_y > 0)
			var/obj/leader = leaders[section]
			if(!leader)
				leaders[section] = sheet
				continue
			LAZYADDASSOCLIST(groups, leader, sheet)
			if(--count == WIND_FREE_SHEETS)
				return
			if(length(groups[leader]) == size - 1)
				leaders[section] = null

/datum/component/wind_flight
	/// The leader carries these original decals until it releases them on the last tile of the flight.
	var/list/passengers

/datum/component/wind_flight/proc/gather_scraps(list/sheets)
	var/obj/effect/decal/cleanable/litter/leader = parent
	for(var/obj/effect/decal/cleanable/litter/sheet as anything in sheets)
		// A second current may already have taken a delayed wave's passengers.
		if(QDELETED(sheet) || !sheet.paper_shape || sheet.loc != leader.loc || sheet.GetComponent(/datum/component/wind_flight) || !sheet.catches_wind())
			continue
		sheet.forceMove(leader)
		if(sheet.loc == leader && !QDELETED(sheet))
			LAZYADD(passengers, sheet)
	if(!length(passengers))
		return
	attach_paper_particles()
	RegisterSignal(leader, COMSIG_ATOM_ABSTRACT_EXITED, PROC_REF(on_scrap_exit))

/// A removed or cleaned passenger must not reappear at touchdown.
/datum/component/wind_flight/proc/on_scrap_exit(obj/leader, atom/movable/leaving)
	SIGNAL_HANDLER
	if(leaving.loc == leader)
		return
	var/index = passengers.Find(leaving)
	if(!index)
		return
	if(!bundle)
		leader.vis_contents -= motes[index]
	motes.Cut(index, index + 1)
	passengers.Cut(index, index + 1)
	if(bundle)
		// A single departure breaks the nine-piece loop. Retain the exact
		// remaining sprites, including their original landing anchors.
		leader.vis_contents -= bundle
		bundle = null
		leader.vis_contents += motes

/// Restore the very same decals. Each stays on the flight's last legal turf.
/// On a normal skid, use the visible anchors at the beginning of the batch.
/// Only pieces beyond the edge need to move while the carrier finishes.
/datum/component/wind_flight/proc/release_scraps(turf/floor, list/pose)
	var/obj/leader = parent
	UnregisterSignal(leader, COMSIG_ATOM_ABSTRACT_EXITED)
	var/anchor_x = rest_w + round(pose ? pose[1] : offset_x, 1)
	var/anchor_y = rest_z + round(pose ? pose[2] : -offset_y, 1)
	for(var/i in 1 to length(passengers))
		var/obj/effect/decal/cleanable/litter/sheet = passengers[i]
		if(QDELETED(sheet) || sheet.loc != leader)
			continue
		var/obj/mote = motes[i]
		// The child inherited the carrier's offsets. Its decal has its own.
		var/x = anchor_x + mote.pixel_x - sheet.pixel_w
		var/y = anchor_y + mote.pixel_y + (sheet.layer >= TOPDOWN_LAYER ? sheet.pixel_z : -sheet.pixel_z)
		var/px = clamp(x, -15, 15)
		var/py = clamp(y, -15, 15)
		sheet.pixel_x = px
		sheet.pixel_y = py
		sheet.forceMove(floor)
		if(pose && !QDELETED(sheet) && sheet.loc == floor && (px != x || py != y))
			animate(sheet, pixel_x = x, pixel_y = y, time = 0)
			animate(pixel_x = px, pixel_y = py, time = 0.2 SECONDS, easing = SINE_EASING)
	detach_paper_particles()
	passengers = null

#undef WIND_GROUP_SIZE
#undef WIND_FREE_SHEETS
