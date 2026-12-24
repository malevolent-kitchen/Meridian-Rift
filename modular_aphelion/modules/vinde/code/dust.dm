/// The texture carries the rolling dust front. Sparse live grains break up repeated gusts.
/obj/effect/temp_visual/wind_dust
	name = "dust"
	icon = 'modular_aphelion/modules/vinde/icons/wind.dmi'
	icon_state = "gust"
	pixel_x = -48
	pixel_y = -48
	duration = 1.2 SECONDS
	randomdir = FALSE
	appearance_flags = LONG_GLIDE
	blocks_emissive = EMISSIVE_BLOCK_NONE

/obj/effect/temp_visual/wind_dust/Initialize(mapload, direction = EAST)
	. = ..()
	var/turf/ground = get_turf(src)
	var/material = ground?.wind_surface()
	color = ground?.wind_tint(material)
	if(material)
		ground.lift_wind_debris(direction, 2, material)
	var/list/offset = dir2offset(direction)
	alpha = rand(155, 215)
	transform = turn(matrix() * (rand(8, 11) * 0.1), dir2angle(direction) - 90 + rand(-10, 10))
	particles = new /particles/wind_dust
	ground?.style_wind_dust(src, material)
	particles.velocity = list(offset[1] * 3, offset[2] * 3 + 1.4)

/obj/effect/temp_visual/wind_dust/Destroy(force)
	QDEL_NULL(particles)
	return ..()

/particles/wind_dust
	width = 96
	height = 96
	count = 7
	spawning = 7
	lifespan = 1.2 SECONDS
	fadein = 0.1 SECONDS
	fade = 0.9 SECONDS
	color = "#e7d1ac99"
	position = generator(GEN_BOX, list(-10, -8, 0), list(10, 6, 0))
	drift = generator(GEN_VECTOR, list(-0.26, -0.15), list(0.26, 0.22))
	gravity = list(0, -0.24)
	friction = 0.06

/// A surface can change the airborne grains independently of the plume texture.
/turf/proc/style_wind_dust(obj/effect/temp_visual/wind_dust/cloud, material)
	return

/// A loose deposit sits on top of the terrain. Sampling at pickup also means
/// that cleaning away the deposit changes the very next front.
/turf/proc/wind_surface()
	if(locate(/obj/effect/decal/cleanable/rubble) in src)
		return "grit"
	var/material = dirt_underfoot_material(src)
	if(material)
		return material
	if(istype(src, /turf/open/misc/snow) || istype(src, /turf/open/misc/asteroid/snow) || istype(src, /turf/open/floor/plating/snowed))
		return "snow"
	if(istype(src, /turf/open/misc/ashplanet/ash))
		return DIRT_MATERIAL_ASH
	if(istype(src, /turf/open/misc/beach/sand) || istype(src, /turf/open/floor/iron/sand))
		return DIRT_MATERIAL_DUST
	if(istype(src, /turf/open/misc/dirt))
		return DIRT_MATERIAL_MUD
	if(istype(src, /turf/open/misc/grass))
		return "leaf"
	for(var/obj/structure/flora/plant in src)
		if(plant.flora_flags & FLORA_HERBAL)
			return "leaf"

/// A native one-shot follows the same air front as the scenery. Keep every
/// cluster inside its source tile so even a closing door stops the next row.
/turf/proc/lift_wind_debris(direction, strength, material = wind_surface())
	if(!direction || !(material in list("leaf", "snow", "grit", DIRT_MATERIAL_ASH, DIRT_MATERIAL_DUST)))
		return
	if(locate(/obj/effect/temp_visual/wind_debris) in src)
		return
	return new /obj/effect/temp_visual/wind_debris(src, direction, material, strength)

/obj/effect/temp_visual/wind_debris
	name = "windblown debris"
	icon = 'modular_aphelion/modules/vinde/icons/debris.dmi'
	icon_state = "leaf1"
	randomdir = FALSE
	blocks_emissive = EMISSIVE_BLOCK_NONE
	appearance_flags = LONG_GLIDE
	duration = 2.8 SECONDS

/obj/effect/temp_visual/wind_debris/Initialize(mapload, direction = EAST, material = "leaf", strength = 0)
	if(strength)
		duration = 1.4 SECONDS
	. = ..()
	icon_state = "[material][rand(1, 2)][strength ? "_gust" : ""]"
	// Mirror westerlies instead of turning the shadows upside down.
	if(direction == WEST)
		transform = matrix(-1, 1, MATRIX_SCALE)
	else if(direction != EAST)
		transform = turn(matrix(), dir2angle(direction) - 90)

/// The local color also tints mist when wind mixes a deposit into it.
/turf/proc/wind_hue(material = wind_surface())
	if(!material)
		return
	switch(material)
		if("grit")
			// Clothing treats rubble as dust. In the air we want the cooler stone tone.
			return "#999EA6"
		if("snow")
			return "#BED8EF"
		if("leaf")
			return "#ADC57F"
	var/datum/dirt_material/source = dirt_material(material)
	return source.tints[DIRT_ROLE_FILM][1]

/// Preserve the authored alpha and some warmth in the highlights.
/turf/proc/wind_tint(material = wind_surface())
	var/tint = wind_hue(material)
	if(!tint)
		return
	var/list/channels = rgb2num(tint)
	var/list/result = color_matrix_saturation(0.1)
	for(var/i in 1 to 3)
		// Leave a quarter of the luminance even in the darkest mud.
		var/gain = 0.25 + channels[i] / 220
		result[i] *= gain
		result[i + 4] *= gain
		result[i + 8] *= gain
	return result
