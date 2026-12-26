/// Soft drifts tile across the ground without repeating at every step.
/turf/open/misc/snow/actually_safe/christmas_planet
	icon = 'modular_aphelion/modules/christmas_planet/icons/snow.dmi'
	icon_state = "snow-0-0"
	// Cover any blade strokes that extend past the pond at a skater's feet.
	layer = MID_TURF_LAYER

/turf/open/misc/snow/actually_safe/christmas_planet/Initialize(mapload)
	icon_state = "snow-[x % 8]-[y % 8]"
	return ..()

/// The shovel still yields snow, but the village sits on a bottomless snowfield.
/turf/open/misc/snow/actually_safe/christmas_planet/ScrapeAway(amount, flags)
	return src

/// The clearings support wooden floors without a metal foundation.
/turf/open/misc/snow/actually_safe/christmas_planet/packed
	baseturfs = /turf/open/misc/snow/actually_safe/christmas_planet/packed
	name = "packed snow"
	desc = "This snow is packed tight here."

/turf/open/misc/snow/actually_safe/christmas_planet/packed/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	. = ..()
	if((. & ITEM_INTERACT_ANY_BLOCKER) || !istype(tool, /obj/item/stack/tile/wood))
		return
	var/obj/item/stack/tile/wood/tiles = tool
	var/floor_type = tiles.turf_type
	if(!tiles.use(1))
		return ITEM_INTERACT_BLOCKING
	playsound(src, 'sound/items/weapons/genhit.ogg', 50, TRUE)
	place_on_top(floor_type, flags = CHANGETURF_INHERIT_AIR)
	return ITEM_INTERACT_SUCCESS

/// Only snowbanks shed loose powder here. Suppress Vinde's per-tile snow sprites.
/turf/open/misc/snow/actually_safe/christmas_planet/wind_surface()
	. = ..()
	if(. == "snow")
		return null

/// Vinde's gust uses eight shades. Map their green
/// channel from the snowbank's blue shadows up to white without the ochre.
/proc/christmas_wind_tint()
	return list(
		0, 0, 0, 0,
		0.95, 0.70, 0.40, 0,
		0, 0, 0, 0,
		0, 0, 0, 1,
		0.23, 0.46, 0.70, 0,
	)

/// Preserve loose deposits on top of either surface.
/turf/open/misc/snow/actually_safe/christmas_planet/wind_tint(material = wind_surface())
	return material ? ..() : christmas_wind_tint()

/turf/open/floor/christmas_lake/wind_tint(material = wind_surface())
	return material ? ..() : christmas_wind_tint()

/// The game world's ambient occlusion adds a dark outline to every grain.
/// Keep the wide plume in terrain lighting without casting a solid shadow.
/obj/effect/temp_visual/wind_dust/proc/blow_powder(turf/ground)
	particles.color = "#effaff99"
	SET_PLANE_EXPLICIT(src, MASSIVE_OBJ_PLANE, ground)

/turf/open/misc/snow/actually_safe/christmas_planet/style_wind_dust(obj/effect/temp_visual/wind_dust/cloud, material)
	if(!material)
		cloud.blow_powder(src)

/turf/open/floor/christmas_lake/style_wind_dust(obj/effect/temp_visual/wind_dust/cloud, material)
	if(!material)
		cloud.blow_powder(src)

/// The same client-side wind controls as ash storms, confined to outdoor patches up to seven by five tiles.
/particles/weather/christmas_snow
	icon = 'icons/effects/particles/generic.dmi'
	icon_state = list("dot" = 5, "curl" = 2, "cross" = 1)
	color = "#e5f6ff"
	width = 224
	height = 160
	count = 72
	spawning = 1.5
	min_spawn = 1.5
	max_spawn = 2.5
	wind_strength = 1.25
	lifespan = 4 SECONDS
	position = generator(GEN_BOX, list(-112, -20, 0), list(112, 88, 0))
	velocity = generator(GEN_BOX, list(-0.4, -2.5, 0), list(0.6, -1.4, 0))
	drift = generator(GEN_BOX, list(-0.18, -0.07, 0), list(0.18, 0.07, 0))
	gravity = list(0.04, -0.33)
	friction = 0.18
	spin = generator(GEN_NUM, -8, 8)
	/// Keep the original fall rate as the wind changes direction.
	var/fall_gravity

/// A single emitter stays on the same point of the seam through both width changes.
/// The rift's eye is 26 pixels above the tile, the streaks leave it ten pixels lower.
/particles/weather/christmas_snow/spill
	width = 320
	height = 128
	bound2 = list(160, 64, 64)
	count = 40
	spawning = 0.4
	min_spawn = 0.4
	max_spawn = 2
	lifespan = 2 SECONDS
	fadein = 0.2 SECONDS
	position = generator(GEN_BOX, list(2, -16, 0), list(8, -4, 0))
	velocity = generator(GEN_BOX, list(1, -0.35, 0), list(3, 0.35, 0))
	gravity = list(0.08, -0.13)
	friction = 0.06

/// Powder starts at (7, 40) on the 160x64 sheet. Align it with the flakes at (+5, +16).
/obj/effect/abstract/rift_strand/powder
	icon = 'modular_aphelion/modules/christmas_planet/icons/powder.dmi'
	icon_state = "powder"
	pixel_x = 62
	pixel_y = 30
	alpha = 0

/// Each floor sprite continues the same windblown patch on the preceding tile.
/obj/effect/decal/christmas_snow
	name = "dusting of snow"
	icon = 'modular_aphelion/modules/christmas_planet/icons/dusting.dmi'
	icon_state = "snow-1"
	alpha = 0
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	blocks_emissive = EMISSIVE_BLOCK_NONE

/// A fine spray rolls off the crest and settles within a few tiles.
/particles/weather/christmas_snow/powder
	width = 192
	height = 64
	icon_state = list("dot" = 6, "curl" = 1)
	color = "#effaff"
	count = 24
	spawning = 0
	min_spawn = 0
	max_spawn = 2
	wind_strength = 1.6
	lifespan = 1.2 SECONDS
	fadein = 0.2 SECONDS
	fade = 0.7 SECONDS
	position = generator(GEN_BOX, list(-18, -9, 0), list(18, -3, 0))
	velocity = generator(GEN_BOX, list(-0.5, 0.2, 0), list(0.5, 2, 0))
	gravity = list(0, -0.24)

/datum/turf_reservation/christmas_planet
	// Dismantling the lodge or a cabin should uncover buildable snow.
	turf_type = /turf/open/misc/snow/actually_safe/christmas_planet/packed
	var/list/snow_patches = list()

/obj/effect/abstract/christmas_snow
	name = "powder snow"
	invisibility = 0
	// A visible emitter can span hidden tiles. Apply the terrain visibility
	// mask after drawing the flakes so they cannot shine through walls.
	plane = ABOVE_GAME_PLANE
	blocks_emissive = EMISSIVE_BLOCK_NONE
	icon_state = MAP_SWITCH("", "x2")
	icon = MAP_SWITCH(null, 'icons/effects/landmarks_static.dmi')
	layer = ABOVE_MOB_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	// Map on the west edge. Reduce pixel_w to trim the east side or raise pixel_z to trim the south side.
	pixel_w = 96

/obj/effect/abstract/christmas_snow/Initialize(mapload)
	. = ..()
	particles = new /particles/weather/christmas_snow
	particles.width = ICON_SIZE_X + 2 * pixel_w
	particles.height -= 2 * pixel_z
	var/datum/turf_reservation/christmas_planet/village = SSmapping.get_reservation_from_turf(loc)
	if(istype(village))
		village.snow_patches += src

/obj/effect/abstract/christmas_snow/Destroy(force)
	var/datum/turf_reservation/christmas_planet/village = SSmapping.get_reservation_from_turf(loc)
	if(istype(village))
		village.snow_patches -= src
	return ..()

/// One Vinde clock for the entire village. The marker sits at its center.
/obj/effect/abstract/wind_breeze/christmas_planet
	/// Outdoor emitters shared with this reservation.
	var/list/patches
	/// The clearing takes over gust timing only while the encounter is running.
	var/obj/structure/christmas_snow_anomaly/giant
	/// One ambient source covers the entire village, including the indoor areas.
	var/datum/item_music_source/ambient/ambience

/datum/item_music_source/ambient/christmas_planet/panel_volume(volume)
	return ..() * 0.25

/datum/item_music_source/ambient/christmas_planet/add_start_fields(list/start)
	start["snowMusic"] = list("part" = 0, "session" = session_id)

/obj/effect/abstract/wind_breeze/christmas_planet/Initialize(mapload)
	. = ..()
	return INITIALIZE_HINT_LATELOAD

/obj/effect/abstract/wind_breeze/christmas_planet/LateInitialize()
	// Include the trail east of the pond without reaching into a neighboring reservation.
	var/datum/turf_reservation/christmas_planet/village = SSmapping.get_reservation_from_turf(loc)
	if(istype(village))
		patches = village.snow_patches
		ambience = new /datum/item_music_source/ambient/christmas_planet(/area/christmas_planet, personal_by_default = TRUE)
		ambience.start_by_id(src, "christmas_ambient")
	// The weather marker sits twelve tiles south of the clearing's center.
	var/turf/center = get_ranged_target_turf(src, NORTH, 12)
	if(istype(center.loc, /area/christmas_planet/clearing))
		giant = new(center, src)

/obj/effect/abstract/wind_breeze/christmas_planet/Destroy(force)
	ambience?.stop_track()
	QDEL_NULL(giant)
	return ..()

/obj/effect/abstract/wind_breeze/christmas_planet/proc/nearby_snow(list/viewers)
	var/list/nearby
	for(var/mob/player as anything in viewers)
		var/turf/center = get_turf(player)
		if(!istype(center?.loc, /area/christmas_planet))
			continue
		for(var/obj/effect/abstract/christmas_snow/patch as anything in patches)
			if(abs(patch.x + patch.pixel_w / ICON_SIZE_X - center.x) <= 13 && abs(patch.y + patch.pixel_z / ICON_SIZE_Y - center.y) <= 12)
				LAZYOR(nearby, patch)
	return nearby

/obj/effect/abstract/wind_breeze/christmas_planet/sweep(reverse = FALSE, strength = 1, turf/open/origin = loc)
	if(giant?.phase)
		return
	var/list/nearby = nearby_snow(SSmobs.clients_by_zlevel[z])
	if(!length(nearby))
		return
	// Give all visible flakes a common direction. Limit physical fronts (and sounds)
	// independently of the number of spectators sharing the view.
	if(strength)
		blow_snow(nearby, reverse ? -strength : strength, gust_duration = 1.3 SECONDS)
	var/wind_clip = strength ? 'modular_aphelion/modules/christmas_planet/sound/pine_gust.ogg' : 'modular_aphelion/modules/christmas_planet/sound/pine_breeze.ogg'
	for(var/i in 1 to min(3, length(nearby)))
		var/obj/effect/abstract/christmas_snow/patch = pick_n_take(nearby)
		..(reverse, strength, patch.loc, wind_clip)

/// The village alternates east and west. The clearing can push in all eight
/// directions. Zero restores the gentle snowfall between gusts.
/obj/effect/abstract/wind_breeze/christmas_planet/proc/blow_snow(list/nearby, wind, direction, gust_duration)
	if(!length(nearby))
		return
	var/area/christmas_planet/woods = get_area(src)
	var/severity = abs(wind) / 2
	var/list/offset = dir2offset(direction || (wind < 0 ? WEST : EAST))
	if(direction)
		new /obj/effect/temp_visual/christmas_crosswind(giant.loc, direction, severity)
	if(gust_duration)
		addtimer(CALLBACK(src, PROC_REF(blow_snow), nearby.Copy(), 0), gust_duration, TIMER_DELETE_ME)
	for(var/obj/effect/christmas_lights/cable as anything in woods.cables)
		cable.bend_in_wind(abs(wind) * offset[1])
	for(var/obj/structure/powder_bank/bank as anything in woods.landings)
		var/particles/weather/christmas_snow/drift = bank.particles
		drift.catch_wind(severity, offset)
	for(var/obj/effect/abstract/christmas_snow/patch as anything in nearby)
		if(QDELETED(patch))
			continue
		var/particles/weather/christmas_snow/weather = patch.particles
		weather.catch_wind(wind ? severity : 0.032, offset)

/particles/weather/christmas_snow/proc/catch_wind(severity, list/offset)
	if(isnull(fall_gravity))
		fall_gravity = gravity[2]
	animate_severity(severity, offset[1])
	gravity[2] = fall_gravity + wind_strength * severity * offset[2]

/// Fast foreground flakes cross the entire clearing, even between the
/// small outdoor weather patches. The bright tips point along the shove.
/particles/christmas_crosswind
	icon = 'modular_aphelion/modules/christmas_planet/icons/snow_wind.dmi'
	icon_state = list("flake" = 3, "short" = 3, "long" = 2)
	// Keep the tapered streaks readable against the snow at normal zoom.
	scale = list(2, 2)
	width = 896
	height = 768
	position = generator(GEN_BOX, list(-448, -384, 0), list(448, 384, 0))
	count = 280
	spawning = 38
	lifespan = 0.7 SECONDS
	fadein = 0.1 SECONDS
	fade = 0.3 SECONDS
	friction = 0.08
	drift = generator(GEN_BOX, list(-0.9, -0.9, 0), list(0.9, 0.9, 0))

/obj/effect/temp_visual/christmas_crosswind
	name = "blowing snow"
	plane = ABOVE_GAME_PLANE
	blocks_emissive = EMISSIVE_BLOCK_NONE
	duration = 1.55 SECONDS
	randomdir = FALSE

/obj/effect/temp_visual/christmas_crosswind/Initialize(mapload, direction, severity)
	. = ..()
	var/list/offset = dir2offset(direction)
	var/dx = offset[1] * severity
	var/dy = offset[2] * severity
	particles = new /particles/christmas_crosswind
	particles.rotation = dir2angle(direction) - 90
	particles.velocity = generator(GEN_VECTOR, list(32 * dx, 32 * dy), list(58 * dx, 58 * dy))
	animate(src, alpha = 0, time = duration, easing = QUAD_EASING | EASE_IN)

/obj/effect/temp_visual/christmas_crosswind/Destroy(force)
	QDEL_NULL(particles)
	return ..()

/obj/structure/powder_bank
	name = "snowbank"
	desc = "Deep enough to cushion even the most undignified landing."
	icon = 'modular_aphelion/modules/christmas_planet/icons/winter.dmi'
	icon_state = "drift"
	pixel_x = -16
	pixel_y = -8
	anchored = TRUE
	density = FALSE
	layer = BELOW_MOB_LAYER

/obj/structure/powder_bank/Initialize(mapload)
	icon_state = pick("drift", "drift_tracks")
	. = ..()
	// The clearing and the woods share the village weather controller.
	var/area/christmas_planet/woods = GLOB.areas_by_type[/area/christmas_planet]
	if(woods && istype(get_area(src), /area/christmas_planet))
		particles = new /particles/weather/christmas_snow/powder
		LAZYADD(woods.landings, src)

/obj/structure/powder_bank/Destroy(force)
	var/area/christmas_planet/woods = GLOB.areas_by_type[/area/christmas_planet]
	if(woods)
		LAZYREMOVE(woods.landings, src)
	return ..()

/obj/structure/powder_bank/attack_hand(mob/living/user, list/modifiers)
	. = ..()
	if(. || !istype(user) || !user.can_perform_action(src))
		return
	var/obj/effect/abstract/wind_breeze/christmas_planet/breeze = locate() in range(26, src)
	if(breeze)
		var/turf/landing = get_ranged_target_turf(breeze, NORTH, 3)
		if(istype(landing.loc, /area/christmas_planet/clearing) && !landing.is_blocked_turf())
			return christmas_fling(user, landing)

// The rider's own flight handles input. Passersby can't use these as shortcuts.
/obj/structure/powder_bank/rim/attack_hand(mob/living/user, list/modifiers)
	return TRUE

/area/christmas_planet
	/// Soft landings registered by this instance of the outdoor map.
	var/list/landings
	/// Each span shares the same gust as the powder.
	var/list/cables

/obj/structure/christmas_snow_anomaly
	/// Includes riders waiting in a drift on the rim of the clearing.
	var/list/bank_flights = list()
	/// Time until each returning rider can collide with another tree.
	var/list/tree_grace = list()

/obj/structure/christmas_snow_anomaly/proc/tree_safe(mob/living/player)
	return tree_grace[player] > world.time

/// A wall or door can occupy a landing tile while a rider is airborne. Riders can share a tile.
/obj/structure/christmas_snow_anomaly/proc/landing_turf(turf/preferred)
	if(!preferred.is_blocked_turf(exclude_mobs = TRUE))
		return preferred
	var/turf/nearby = find_obstruction_free_location(1, preferred, /area/christmas_planet/clearing)
	return nearby || find_obstruction_free_location(9, src, /area/christmas_planet/clearing) || loc

/// Village banks send riders to the clearing. The encounter uses the nearest unobstructed rim bank.
/proc/christmas_fling(mob/living/rider, turf/return_to, obj/structure/christmas_snow_anomaly/encounter)
	if(!isturf(rider.loc) || rider.buckled || rider.anchored || rider.throwing || rider.incapacitated)
		return FALSE
	var/area/christmas_planet/woods = get_area(rider)
	if(!istype(woods) || !woods.outdoors)
		return FALSE
	var/turf/destination = return_to
	if(encounter)
		var/area/christmas_planet/outside = GLOB.areas_by_type[/area/christmas_planet]
		var/closest = INFINITY
		for(var/obj/structure/powder_bank/rim/bank in outside?.landings)
			var/turf/open/misc/snow/actually_safe/landing = bank.loc
			if(!istype(landing) || landing.z != rider.z || landing.is_blocked_turf(source_atom = rider))
				continue
			var/distance = get_dist_euclidean(rider, landing)
			if(distance < closest)
				destination = landing
				closest = distance
	if(!destination)
		return FALSE
	new /obj/effect/christmas_flight(rider.loc, rider, destination, encounter)
	return istype(rider.loc, /obj/effect/christmas_flight)

/obj/effect/christmas_flight
	name = "swirling snow"
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = ABOVE_MOB_LAYER
	movement_type = FLOATING
	/// Return here if the landing is obstructed or the flight is interrupted.
	var/turf/open/origin
	/// A clear snowbank chosen before liftoff.
	var/turf/destination
	/// The only passenger. All animation stays on this carrier.
	var/mob/living/rider
	/// Null for village bank and chute flights.
	var/obj/structure/christmas_snow_anomaly/encounter
	/// Absolute takeoff time keeps the arc in sync with its animation.
	var/started
	/// Set on landing, cleared when the rider leaves the drift.
	var/return_at
	/// The rider is springing out of the bank.
	var/returning = FALSE
	/// Height in pixels of the short spinning flight. Village banks use the long route instead.
	var/arc_height = 0

/obj/effect/christmas_flight/Initialize(mapload, mob/living/passenger, turf/landing, obj/structure/christmas_snow_anomaly/storm)
	. = ..()
	origin = loc
	destination = landing
	if(!passenger || !destination || !istype(origin))
		return INITIALIZE_HINT_QDEL
	if(!passenger.forceMove(src) || passenger.loc != src)
		return INITIALIZE_HINT_QDEL
	rider = passenger
	vis_contents += rider
	encounter = storm
	if(encounter)
		arc_height = 64
		encounter.bank_flights += src
		encounter.set_powder(rider, FALSE)
	take_off()

/// The normal relay would complain about being buckled while the rider is in flight.
/obj/effect/christmas_flight/relaymove(mob/living/user, direction)
	return FALSE

/obj/effect/christmas_flight/proc/take_off()
	started = world.time
	var/turf/open/ground = loc
	if(istype(ground))
		ground.wind_sound(EAST, 3, "breeze", 'modular_aphelion/modules/christmas_planet/sound/pine_gust.ogg')
		ground.lift_wind_debris(EAST, 2, "snow")
	if(arc_height)
		var/start_angle = returning ? 180 : 0
		// Move the rider and rotate on the same client timeline. Relocate the carrier once at touchdown.
		var/dx = (destination.x - x) * ICON_SIZE_X
		var/dy = (destination.y - y) * ICON_SIZE_Y
		animate(src, pixel_x = dx * 0.15, pixel_y = dy * 0.15, transform = turn(matrix(), start_angle + 135), pixel_z = arc_height * 0.75, time = 0.21 SECONDS)
		animate(pixel_x = dx * 0.5, pixel_y = dy * 0.5, transform = turn(matrix(), start_angle + 270), pixel_z = arc_height, time = 0.21 SECONDS)
		animate(pixel_x = dx * 0.85, pixel_y = dy * 0.85, transform = turn(matrix(), start_angle + 405), pixel_z = arc_height * 0.75, time = 0.21 SECONDS)
		animate(pixel_x = dx, pixel_y = dy, transform = turn(matrix(), start_angle + 540), pixel_z = returning ? 0 : 12, time = 0.22 SECONDS)
		addtimer(CALLBACK(src, PROC_REF(advance)), 0.85 SECONDS, TIMER_DELETE_ME)
		return
	else
		animate(src, transform = turn(matrix(), 120), pixel_z = 56, time = 0.5 SECONDS, easing = SINE_EASING | EASE_OUT)
		animate(transform = turn(matrix(), 240), pixel_z = 56, time = 0.5 SECONDS)
		animate(transform = matrix(), pixel_z = 0, time = 0.5 SECONDS, easing = SINE_EASING | EASE_IN)
	addtimer(CALLBACK(src, PROC_REF(advance)), 1, TIMER_DELETE_ME)

/obj/effect/christmas_flight/proc/advance(now = world.time)
	if(QDELETED(rider) || rider.loc != src || !istype(destination, /turf/open/misc/snow/actually_safe))
		qdel(src)
		return
	var/fraction = (now - started) / (arc_height ? 0.85 SECONDS : 1.5 SECONDS)
	if(fraction < 1)
		if(arc_height)
			addtimer(CALLBACK(src, PROC_REF(advance)), 1 TICKS, TIMER_DELETE_ME)
			return
		forceMove(locate(round(origin.x + fraction * (destination.x - origin.x), 1), round(origin.y + fraction * (destination.y - origin.y), 1), origin.z))
		addtimer(CALLBACK(src, PROC_REF(advance)), 1, TIMER_DELETE_ME)
		return
	if(destination.is_blocked_turf(exclude_mobs = !encounter && !rider.density))
		qdel(src)
		return
	destination.lift_wind_debris(EAST, 2, "snow")
	new /obj/effect/temp_visual/christmas_puff(destination)
	if(encounter && !returning)
		animate(src)
		pixel_x = 0
		pixel_y = 0
		forceMove(destination)
		return_at = now + 1 SECONDS
		// The packed bank springs up as soon as the rider can bounce back.
		animate(src, pixel_z = 4, time = 0.8 SECONDS, easing = SINE_EASING | EASE_OUT)
		animate(pixel_z = 19, time = 0.2 SECONDS, easing = QUAD_EASING | EASE_OUT)
		animate(pixel_z = 12, time = 0.2 SECONDS, easing = SINE_EASING)
		return
	var/mob/living/passenger = rider
	rider = null
	passenger.forceMove(destination)
	if(passenger.loc == destination)
		if(encounter)
			encounter.set_powder(passenger)
			encounter.tree_grace[passenger] = world.time + 0.55 SECONDS
		else if(arc_height)
			passenger.Knockdown(1.5 SECONDS)
	qdel(src)

/obj/effect/christmas_flight/proc/try_return(mob/living/player)
	if(player != rider || player.loc != src || !encounter)
		return FALSE
	if(!return_at || world.time < return_at)
		return TRUE
	var/turf/aim = locate(encounter.x + round((x - encounter.x) * 0.7, 1), encounter.y + round((y - encounter.y) * 0.7, 1), z)
	var/turf/landing = aim
	if(!istype(aim, /turf/open/misc/snow/actually_safe) || aim.is_blocked_turf())
		landing = null
		for(var/turf/open/misc/snow/actually_safe/nearby in orange(1, aim))
			if(nearby.loc == encounter.loc.loc && !nearby.is_blocked_turf())
				landing = nearby
				break
	if(!landing)
		qdel(src)
		return TRUE
	return_at = null
	returning = TRUE
	destination = landing
	take_off()
	return TRUE

/obj/effect/christmas_flight/Exited(atom/movable/gone, direction)
	. = ..()
	vis_contents -= gone
	if(gone == rider && !QDELETED(src))
		// Keep the old turf available until the passenger finishes Moved().
		if(encounter)
			encounter.bank_flights -= src
		rider = null
		QDEL_IN(src, 0)

/obj/effect/christmas_flight/Destroy(force)
	if(encounter)
		encounter.bank_flights -= src
	if(rider?.loc == src)
		rider.forceMove(encounter ? encounter.landing_turf(origin) : origin)
	encounter = null
	rider = null
	origin = null
	destination = null
	return ..()
