/// Play a single cosmetic cast between fixed turf centers. The caller chooses the hit atom.
/// A whip aimed at a dense object or wall sprays back from the near face of its tile.
/proc/play_water_art(atom/caster, atom/target, art = "whip")
	if(QDELETED(caster) || QDELETED(target))
		return
	var/turf/origin = get_turf(caster)
	var/turf/impact = get_turf(target)
	if(!origin || !impact || origin.z != impact.z)
		return

	var/travel_state
	switch(art)
		if("whip", "breaker", "lance", "siphon", "scythe")
			travel_state = art
		if("undertow", "guard", "spring", "spire", "prison", "hail", "halo", "strings", "rose", "pulse")
			return new /obj/effect/temp_visual/water_art(impact, art)
		else
			return

	var/dx = (impact.x - origin.x) * ICON_SIZE_X
	var/dy = (impact.y - origin.y) * ICON_SIZE_Y
	var/offset_x = 0
	var/offset_y = 0
	var/angle = delta_to_angle(dx, dy) - 90
	if(origin != impact)
		if(art == "whip" && target.density && !ismob(target))
			art = "ricochet"
			var/edge_distance = 0.5 / max(abs(impact.x - origin.x), abs(impact.y - origin.y))
			offset_x = -round(dx * edge_distance, 1)
			offset_y = -round(dy * edge_distance, 1)
			dx += offset_x
			dy += offset_y

		// The horizontal strip has its two anchors 48 pixels either side of center.
		var/obj/effect/temp_visual/water_art/travel/ribbon = new(origin, travel_state)
		ribbon.pixel_x += round(dx / 2, 1)
		ribbon.pixel_y += round(dy / 2, 1)
		ribbon.transform = matrix().Scale(sqrt(dx * dx + dy * dy) / 96, 1).Turn(angle)

	var/obj/effect/temp_visual/water_art/hit = new(impact, art)
	if(art == "ricochet")
		hit.pixel_x += offset_x
		hit.pixel_y += offset_y
		hit.transform = matrix().Turn(angle)
	return hit

/obj/effect/temp_visual/water_art
	name = "water art"
	icon = 'modular/modules/water_arts/icons/contact.dmi'
	icon_state = "whip"
	pixel_x = -32
	pixel_y = -32
	randomdir = FALSE
	appearance_flags = PIXEL_SCALE
	blocks_emissive = EMISSIVE_BLOCK_NONE
	layer = ABOVE_ALL_MOB_LAYER
	// Both sheets run once for 19 frames at 60 ms, ending on a clear frame.
	duration = 1.2 SECONDS

/obj/effect/temp_visual/water_art/Initialize(mapload, art)
	if(art)
		icon_state = art
	return ..()

/obj/effect/temp_visual/water_art/travel
	icon = 'modular/modules/water_arts/icons/travel.dmi'
	pixel_x = -64
	layer = ABOVE_MOB_LAYER
