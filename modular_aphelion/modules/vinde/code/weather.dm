/// Place at the upwind end of an outdoor strip. The prevailing breeze moves
/// foliage, fog and loose grains. Only the occasional gust can lift an item.
/obj/effect/abstract/wind_breeze
	name = "outdoor breeze"
	icon = 'icons/effects/landmarks_static.dmi'
	icon_state = "x2"
	dir = EAST
	anchored = TRUE
	invisibility = INVISIBILITY_ABSTRACT
	blocks_emissive = EMISSIVE_BLOCK_NONE
	/// This counter sets the number of light passes before the next gust.
	var/lulls = 0

/obj/effect/abstract/wind_breeze/Initialize(mapload)
	. = ..()
	addtimer(CALLBACK(src, PROC_REF(next_gust)), rand(1, 3) SECONDS)

/obj/effect/abstract/wind_breeze/proc/next_gust()
	if(lulls)
		lulls--
		sweep(strength = 0)
	else
		lulls = rand(2, 3)
		sweep(reverse = prob(35), strength = prob(35) ? 2 : 1)
	addtimer(CALLBACK(src, PROC_REF(next_gust)), rand(28, 32))

/// Only an air-connected outdoor neighbor can carry a gust into the next row.
/obj/effect/abstract/wind_breeze/proc/neighbor(turf/open/ground, heading)
	var/turf/open/next = get_step(ground, heading)
	if(!ground.atmos_adjacent_turfs?[next])
		return
	var/area/region = next.loc
	if(region.outdoors && next.air?.return_pressure() > 5)
		return next

/// On a reversal the front begins at the far end of the same strip.
/obj/effect/abstract/wind_breeze/proc/sweep(reverse = FALSE, strength = 1, turf/open/origin = loc, sound_file)
	if(!istype(origin) || !(dir in GLOB.cardinals))
		return
	var/area/region = origin.loc
	if(!region.outdoors || origin.air?.return_pressure() <= 5)
		return
	var/reach = 6
	if(reverse)
		reach = 0
		while(reach < 6)
			var/turf/open/next = neighbor(origin, dir)
			if(!next)
				break
			origin = next
			reach++
	var/list/front = list(origin)
	for(var/angle in list(90, -90))
		var/turf/open/edge = origin
		for(var/i in 1 to 2)
			edge = neighbor(edge, turn(dir, angle))
			if(!edge)
				break
			front += edge
	var/heading = reverse ? REVERSE_DIR(dir) : dir
	origin.wind_sound(heading, min(strength + 1, 3), "breeze", sound_file)
	advance_front(front, heading, strength, reach, TRUE)

/// A lull takes twice as long to cross a row. A closing door cuts only its lane.
/obj/effect/abstract/wind_breeze/proc/advance_front(list/front, heading, strength, remaining, first = FALSE)
	var/list/next_front = list()
	var/turf/open/sample
	var/material
	for(var/turf/open/previous in front)
		var/turf/open/ground = first ? previous : neighbor(previous, heading)
		if(!ground)
			continue
		if(strength)
			if(length(ground.contents))
				ground.apply_draft(heading, strength, motion = "breeze")
		else
			// Avoid collecting paper or creating flight components in a lull.
			for(var/obj/structure/flora/plant in ground)
				plant.bend_in_wind(heading, 0)
			for(var/obj/effect/realistic_fog/fog in ground)
				fog.catch_draft(heading, 0)
		// At most one cluster per row. Prefer deposits to the grass below.
		if(!material || material == "leaf")
			var/surface = ground.wind_surface()
			if(surface && (!sample || surface != "leaf" || prob(35)))
				material = surface
				sample = ground
		if(remaining)
			next_front += ground
	sample?.lift_wind_debris(heading, strength, material)
	if(length(next_front))
		addtimer(CALLBACK(src, PROC_REF(advance_front), next_front, heading, strength, remaining - 1), strength ? 0.2 SECONDS : 0.4 SECONDS)
