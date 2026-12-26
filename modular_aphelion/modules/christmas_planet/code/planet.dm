/// A single shared winter village. Nothing is reserved until someone opens a rift.
/datum/lazy_template/christmas_planet
	key = "christmas_planet"
	map_name = "christmas_planet"
	turf_reservation_type = /datum/turf_reservation/christmas_planet

/area/christmas_planet
	name = "Christmas Planet"
	icon_state = "away"
	requires_power = FALSE
	default_gravity = STANDARD_GRAVITY
	base_lighting_alpha = 195
	base_lighting_color = "#aacdfc"
	outdoors = TRUE
	ambient_buzz = null
	ambience_index = null

/// Stop any station sound already playing, including for visitors carried across the rift.
/area/christmas_planet/Entered(atom/movable/arrived, area/old_area)
	. = ..()
	if(istype(old_area, /area/christmas_planet))
		return
	for(var/mob/visitor as anything in arrived.important_recursive_contents?[RECURSIVE_CONTENTS_CLIENT_MOBS])
		if(visitor.ambience_tracked_area != src)
			visitor.update_ambience_area(src)
		visitor.stop_sound_channel(CHANNEL_AMBIENCE)

/area/christmas_planet/lodge
	name = "Baking Lodge"
	icon_state = "lounge"
	outdoors = FALSE
	base_lighting_alpha = 150
	base_lighting_color = "#ffdfba"

/area/christmas_planet/clearing
	name = "North Clearing"
	icon_state = "yellow"

/area/christmas_planet/spring
	name = "Christmas Hot Spring"

/proc/award_christmas_visitors(achievement_type)
	for(var/mob/visitor in GLOB.player_list)
		if(istype(get_area(visitor), /area/christmas_planet))
			visitor.client?.give_award(achievement_type, visitor)

/// The village has a single station entrance, even when approached from the other side.
GLOBAL_DATUM(christmas_entrance, /obj/effect/portal/wind_rift/christmas_planet)

/// Feed the draft into normal skin/core heat exchange. Clothing, alerts, mood and
/// recovery all use the usual species code. No gas is replaced or pumped into the station.
/mob/living/carbon/human/get_temperature(datum/gas_mixture/environment)
	. = ..()
	if(stat == DEAD || . > T20C + 5)
		return
	// A rider is still exposed while carried by the wind.
	if(!isturf(loc) && !istype(loc, /obj/effect/christmas_lift) && !istype(loc, /obj/effect/christmas_flight))
		return
	var/area/christmas_planet/village = get_area(src)
	if(istype(village))
		if(!village.outdoors || istype(village, /area/christmas_planet/spring))
			return
	else if(!GLOB.christmas_entrance?.in_draft(src))
		return

	var/limit = christmas_cold_limit()
	if(isnull(limit))
		return
	// Let skin chill below the warning threshold, but limit the initial shock
	// for cold-sensitive species and ease off as the core approaches danger.
	// Cold-blooded visitors have no metabolic recovery.
	var/safe_range = (get_body_temp_normal() - limit) / 2
	var/heat_reserve = HAS_TRAIT(src, TRAIT_COLD_BLOODED) ? 0 : max(coretemperature - limit, 0)
	return min(., max(T0C - 22, limit - min(safe_range, 6 * heat_reserve)))

/// Keep the draft and snow impacts clear of the species' core damage threshold.
/mob/living/carbon/human/proc/christmas_cold_limit()
	if(HAS_TRAIT(src, TRAIT_RESISTCOLD) || HAS_TRAIT(src, TRAIT_HYPOTHERMIC) || HAS_TRAIT(src, TRAIT_STASIS))
		return null
	return get_body_temp_cold_damage_limit() + (HAS_TRAIT(src, TRAIT_HULK) ? BODYTEMP_HULK_COLD_DAMAGE_LIMIT_MODIFIER : 0)

/// Direct hits briefly slow the victim. Repeated hits refresh one modifier.
/mob/living/proc/apply_christmas_chill(duration = 3 SECONDS)
	apply_status_effect(/datum/status_effect/christmas_chill, duration)

/mob/living/carbon/human/apply_christmas_chill(duration = 3 SECONDS)
	..()
	var/limit = christmas_cold_limit()
	if(!isnull(limit))
		adjust_bodytemperature(-5, min_temp = limit + 5, use_insulation = TRUE)

/datum/status_effect/christmas_chill
	id = "christmas_chill"
	status_type = STATUS_EFFECT_REFRESH
	tick_interval = STATUS_EFFECT_NO_TICK
	alert_type = null

/datum/movespeed_modifier/status_effect/christmas_chill
	multiplicative_slowdown = 0.5

/datum/status_effect/christmas_chill/on_apply(set_duration)
	duration = set_duration
	owner.add_movespeed_modifier(/datum/movespeed_modifier/status_effect/christmas_chill)
	RegisterSignal(owner, COMSIG_MOVABLE_Z_CHANGED, PROC_REF(thaw))
	return TRUE

/datum/status_effect/christmas_chill/proc/thaw()
	SIGNAL_HANDLER
	qdel(src)

/datum/status_effect/christmas_chill/refresh(effect, set_duration)
	duration = max(duration, set_duration)

/datum/status_effect/christmas_chill/on_remove()
	owner.remove_movespeed_modifier(/datum/movespeed_modifier/status_effect/christmas_chill)

/// The village's soft wood breaks more easily, including logs left by felling a pine.
/obj/item/grown/log/tree/Initialize(mapload, obj/item/seeds/new_seed)
	. = ..()
	if(istype(get_area(src), /area/christmas_planet))
		modify_max_integrity(30)

/// The distant scenery is visible through the whole drop, but the ridge is solid.
/turf/closed/indestructible/christmas_valley
	name = "valley overlook"
	desc = "Don't fall over!"
	icon = 'modular_aphelion/modules/christmas_planet/icons/valley.dmi'
	icon_state = "ridge-0-0"
	opacity = FALSE

/// Light only the sky above the mountain silhouette. The foreground still takes local light.
/turf/closed/indestructible/christmas_valley/sky/Initialize(mapload)
	. = ..()
	add_overlay(emissive_appearance('modular_aphelion/modules/christmas_planet/icons/valley_sky.dmi', icon_state, src, effect_type = EMISSIVE_NO_BLOOM))

/// The last row fades to black and closes line of sight at the reservation boundary.
/turf/closed/indestructible/christmas_valley/sky/edge
	opacity = TRUE

/obj/structure/christmas_waypost
	name = "candy cane trail marker"
	desc = "It's a big candy cane!"
	icon = 'modular_aphelion/modules/christmas_planet/icons/trail.dmi'
	icon_state = "bell"
	pixel_x = -16
	pixel_y = -6
	anchored = TRUE
	density = FALSE

/obj/structure/fireplace/christmas_planet
	fuel_added = 2 HOURS

/obj/structure/fireplace/christmas_planet/Initialize(mapload)
	. = ..()
	ignite()

/// Keep the starting flame and light level. An infinite timer falls outside the fireplace's visual ranges.
/obj/structure/fireplace/christmas_planet/process(seconds_per_tick)
	flame_expiry_timer = world.time + initial(fuel_added)
	return ..()

/obj/structure/christmas_lantern
	name = "festive lantern"
	desc = "Looks like someone has tied a sprig of fir to the post. How festive!"
	icon = 'modular_aphelion/modules/christmas_planet/icons/winter.dmi'
	icon_state = "post"
	pixel_x = -16
	pixel_y = -6
	anchored = TRUE
	density = FALSE
	light_range = 4
	light_power = 0.86
	light_color = "#ffbd62"

/obj/structure/christmas_lantern/Initialize(mapload)
	. = ..()
	update_appearance(UPDATE_OVERLAYS)

/obj/structure/christmas_lantern/update_overlays()
	. = ..()
	. += emissive_appearance(icon, "post_e", src)

/// Offset from the first socket to its partner in map tiles. Unpaired lamps have no cable.
/obj/structure/christmas_lantern/strung
	/// Distance east to the other post.
	var/x_offset = 7
	/// Height difference on the map, in tiles north.
	var/y_offset = 0

/obj/structure/christmas_lantern/strung/Initialize(mapload)
	. = ..()
	if(istype(get_area(src), /area/christmas_planet))
		return INITIALIZE_HINT_LATELOAD

/obj/structure/christmas_lantern/strung/LateInitialize()
	var/obj/structure/christmas_lantern/other = locate() in locate(x + x_offset, y + y_offset, z)
	if(!other)
		stack_trace("Unpaired holiday lights at [COORD(src)]")
		return
	var/turf/center = locate(x + round(x_offset / 2), y + round(y_offset / 2), z)
	new /obj/effect/christmas_lights(center, src, other)

/// One bowed wire and one emissive mask per span, even on the long side of the pond.
/obj/effect/christmas_lights
	name = "festive lights"
	icon = 'modular_aphelion/modules/christmas_planet/icons/garlands.dmi'
	icon_state = "short"
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = ABOVE_MOB_LAYER
	blocks_emissive = EMISSIVE_BLOCK_NONE

/obj/effect/christmas_lights/Initialize(mapload, obj/structure/christmas_lantern/start, obj/structure/christmas_lantern/end)
	. = ..()
	if(!start || !end)
		return INITIALIZE_HINT_QDEL
	for(var/obj/structure/christmas_lantern/lamp in list(start, end))
		RegisterSignals(lamp, list(COMSIG_QDELETING, COMSIG_MOVABLE_MOVED), PROC_REF(detach))
	// The two sockets lie on the horizontal centerline of the 448x96 sprite.
	// Keep the midpoint on the half tile for odd spans.
	pixel_x = -208 + ((start.x + end.x) / 2 - x) * ICON_SIZE_X
	pixel_y = -16 + ((start.y + end.y) / 2 - y) * ICON_SIZE_Y
	var/width = (end.x - start.x) > 10 ? 14 : 7
	icon_state = width == 14 ? "long" : "short"
	// Keep the visible ends of the wire when its midpoint leaves view.
	appearance_flags &= ~(TILE_BOUND | PIXEL_SCALE)
	transform = matrix((end.x - start.x) / width, 0, 0, (end.y - start.y) / width, 1, 0)
	update_appearance(UPDATE_OVERLAYS)
	var/area/christmas_planet/woods = get_area(src)
	LAZYADD(woods.cables, src)

/obj/effect/christmas_lights/proc/detach()
	SIGNAL_HANDLER
	qdel(src)

/obj/effect/christmas_lights/Destroy(force)
	var/area/christmas_planet/woods = get_area(src)
	if(istype(woods))
		LAZYREMOVE(woods.cables, src)
	return ..()

/obj/effect/christmas_lights/update_overlays()
	. = ..()
	. += emissive_appearance(icon, "[icon_state]_e", src)

/// The sockets sit at local y = 0. Shear and lift only the hanging wire.
/// The same damped swing works on both the gust and its release. Every new
/// impulse replaces the previous animation, including any unfinished recoil.
/obj/effect/christmas_lights/proc/bend_in_wind(wind)
	var/matrix/rest = transform
	var/matrix/target = matrix(rest)
	var/depth = icon_state == "long" ? 30 : 21
	target.b = -4 * wind / depth
	target.e = 1 - 2 * abs(wind) / depth
	var/matrix/sway = matrix(target)
	sway.b += 0.25 * (target.b - rest.b)
	sway.e += 0.18 * (target.e - rest.e)
	var/matrix/recoil = matrix(target)
	recoil.b -= 0.15 * (target.b - rest.b)
	recoil.e -= 0.22 * (target.e - rest.e)
	animate(src, transform = sway, time = wind ? 0.55 SECONDS : 0.45 SECONDS, easing = SINE_EASING | EASE_OUT, flags = ANIMATION_LINEAR_TRANSFORM)
	animate(transform = recoil, time = 0.35 SECONDS, easing = SINE_EASING, flags = ANIMATION_LINEAR_TRANSFORM)
	animate(transform = target, time = 0.3 SECONDS, easing = SINE_EASING, flags = ANIMATION_LINEAR_TRANSFORM)

/// The length checked at round start must match the snow deposited when the rift opens.
#define CHRISTMAS_SNOW_REACH 4

/// Called by the Christmas holiday once the station and its atmos connections are ready.
/proc/spawn_christmas_rift()
	if(GLOB.christmas_entrance || !check_holidays(CHRISTMAS))
		return
	var/turf/open/floor/entry = find_christmas_rift_site()
	if(!entry || !open_christmas_planet(entry))
		message_admins("Christmas Planet could not open a station rift on [SSmapping.current_map.map_name].")

/// Rank halls on the same deck as auxiliary tools, then primary tools. If neither
/// has a usable hall, search the remaining decks from the station center out.
/proc/find_christmas_rift_site()
	var/list/halls = get_areas(/area/station/hallway)
	var/list/levels = SSmapping.levels_by_trait(ZTRAIT_STATION)
	for(var/storage_type in list(/area/station/commons/storage/tools, /area/station/commons/storage/primary, null))
		var/turf/open/floor/best
		var/best_distance = INFINITY
		for(var/level in levels)
			var/center_x = world.maxx / 2
			var/center_y = world.maxy / 2
			if(storage_type)
				var/list/storage = get_area_turfs(storage_type, level)
				if(!length(storage))
					continue
				center_x = 0
				center_y = 0
				for(var/turf/tile as anything in storage)
					center_x += tile.x
					center_y += tile.y
				center_x /= length(storage)
				center_y /= length(storage)

			for(var/area/station/hallway/hall as anything in halls)
				if(hall.area_flags & (NOTELEPORT | LOCAL_TELEPORT))
					continue
				for(var/turf/open/floor/entry in hall.get_turfs_by_zlevel(level))
					var/distance = (entry.x - center_x) ** 2 + (entry.y - center_y) ** 2
					if(distance > best_distance)
						continue
					// Break ties by position, independent of map load order.
					if(distance == best_distance)
						if(entry.z > best.z || (entry.z == best.z && entry.y > best.y))
							continue
						if(entry.z == best.z && entry.y == best.y && entry.x >= best.x)
							continue
					if(!can_place_christmas_rift(entry))
						continue
					best = entry
					best_distance = distance
		if(best)
			return best

/// Keep doorways clear even when open. A stool can otherwise look like free floor.
/proc/christmas_rift_clear_floor(turf/open/floor/tile)
	if(!istype(tile) || !istype(tile.loc, /area/station/hallway) || tile.is_blocked_turf(exclude_mobs = TRUE))
		return FALSE
	return !(locate(/obj/machinery/door) in tile) && !(locate(/obj/structure/chair) in tile) && !(locate(/obj/effect/portal) in tile)

/proc/can_place_christmas_rift(turf/open/floor/entry)
	if(!christmas_rift_clear_floor(entry) || HAS_TRAIT(entry, TRAIT_NO_TELEPORT) || entry.is_transition_turf())
		return FALSE
	for(var/direction in GLOB.cardinals)
		if(locate(/obj/machinery/door/airlock) in get_step(entry, direction))
			return FALSE

	var/turf/open/floor/ground = entry
	for(var/i in 1 to CHRISTMAS_SNOW_REACH)
		var/turf/open/floor/next = get_step(ground, EAST)
		if(!christmas_rift_clear_floor(next))
			return FALSE
		// Round-start decay can replace flooring before the queued air update runs.
		if(!ground.atmos_adjacent_turfs?[next])
			ground.immediate_calculate_adjacent_turfs()
			if(!ground.atmos_adjacent_turfs?[next])
				return FALSE
		ground = next

	// The open rift is dense. Leave a walkable detour around it on at least one side.
	for(var/side in list(NORTH, SOUTH))
		var/turf/beside = get_step(entry, side)
		if(christmas_rift_clear_floor(beside) && christmas_rift_clear_floor(get_step(beside, WEST)) && christmas_rift_clear_floor(get_step(beside, EAST)))
			return TRUE
	return FALSE

/// Advanced ProcCall with zero arguments opens the station end on the caller's tile.
/proc/open_christmas_planet(turf/open/entry = get_turf(usr))
	if(!istype(entry) || istype(entry.loc, /area/christmas_planet))
		return
	var/datum/turf_reservation/reservation = SSmapping.lazy_load_template(/datum/lazy_template/christmas_planet::key)
	var/turf/start = reservation.bottom_left_turfs[1]
	// The snow between the two lanterns at (27, 24) in the template.
	var/turf/open/arrival = locate(start.x + 26, start.y + 23, start.z)
	var/obj/effect/portal/wind_rift/christmas_planet/portal = locate() in arrival
	if(!portal)
		if(!is_valid_teleport_turf(arrival, entry.loc) || !is_valid_teleport_turf(entry, arrival.loc) || (locate(/obj/effect/portal) in entry))
			return
		var/list/pair = create_portal_pair(entry, arrival, 0, newtype = /obj/effect/portal/wind_rift/christmas_planet)
		portal = pair[2]
		GLOB.christmas_entrance = portal.linked
	if(IsAdminAdvancedProcCall())
		var/turf/return_turf = get_turf(portal.linked)
		to_chat(usr, span_notice("Christmas Planet [ADMIN_COORDJMP(arrival)] · Return rift [ADMIN_COORDJMP(return_turf)]"))
	return portal.linked

/obj/effect/portal/wind_rift/christmas_planet
	name = "mysterious rift"
	desc = "What is this?? You can just barely make out something on the other side..."
	light_color = COLOR_WHITE
	// Bluespace interference would scatter travelers outside the village reservation.
	teleport_channel = TELEPORT_CHANNEL_FREE
	/// The station's powder fades independently of the rim and the loose flakes.
	var/obj/effect/abstract/rift_strand/powder/trail
	/// Start of the current width change, used to accelerate or ease the flakes.
	var/start_time
	/// Air through the crack gives way to a fuller wind as the station mouth opens.
	var/datum/sound_token/crack_hiss
	var/datum/sound_token/open_wind

/obj/effect/portal/wind_rift/christmas_planet/Initialize(mapload)
	inward = istype(get_area(src), /area/christmas_planet)
	narrow = !inward
	. = ..()
	// The shadowless holiday edge shares Vinde's mask and core timings.
	edge.icon = 'modular_aphelion/modules/christmas_planet/icons/ribbon.dmi'

/obj/effect/portal/wind_rift/christmas_planet/Destroy(force)
	if(GLOB.christmas_entrance == src)
		GLOB.christmas_entrance = null
	return ..()

/obj/effect/portal/wind_rift/christmas_planet/examine(mob/user)
	return list("<i>[desc]</i>")

/// Throws end on impact, before Bumped teleports the item. Let it emerge clear of the return portal.
/obj/effect/portal/wind_rift/christmas_planet/teleport(atom/movable/moving, force = FALSE)
	var/direction = get_dir(moving, src)
	. = ..()
	if(!. || !isitem(moving) || moving.anchored || moving.loc != linked?.loc)
		return
	for(var/way in list(direction, EAST, WEST, NORTH, SOUTH))
		var/turf/open/landing = get_step(moving, way)
		if(istype(landing) && !landing.is_blocked_turf() && !(locate(/obj/effect/portal) in landing) && moving.Move(landing, way))
			break

/obj/effect/portal/wind_rift/christmas_planet/process(seconds_per_tick)
	. = ..()
	if(!inward && window && linked)
		update_proximity(SSmobs.clients_by_zlevel[z], SSmobs.clients_by_zlevel[linked.z])
		if(viewed || transitioning || !narrow)
			update_snow()

/// Only the station mouth changes. A returning skater can also wake it from the village.
/obj/effect/portal/wind_rift/christmas_planet/proc/update_proximity(list/nearby, list/remote)
	var/obj/effect/portal/wind_rift/christmas_planet/other = linked
	if(has_visitor(nearby) || other.has_visitor(remote))
		next_pulse = world.time + 3 SECONDS
		if(narrow && !transitioning)
			change_width(FALSE)
	else if(!narrow && !transitioning && world.time >= next_pulse)
		change_width(TRUE)

/obj/effect/portal/wind_rift/christmas_planet/proc/has_visitor(list/viewers)
	for(var/mob/living/visitor in viewers)
		if(visitor.stat != DEAD && in_draft(visitor))
			return TRUE
	return FALSE

/obj/effect/portal/wind_rift/christmas_planet/proc/in_draft(mob/living/visitor)
	return visitor.z == z && get_dist(src, visitor) <= 3

/// Keep the original flakes in flight. The denser ribbon follows their acceleration.
/obj/effect/portal/wind_rift/christmas_planet/sync_rift()
	..()
	if(!window || inward)
		return
	if(!trail)
		trail = new
		vis_contents += trail
		particles = new /particles/weather/christmas_snow/spill
		// Keep the draft audible throughout the three-tile opening zone.
		crack_hiss = new(src, 'modular_aphelion/modules/christmas_planet/sound/rift_crack.ogg', _range = 6, _volume = 22, _falloff_distance = 3, _falloff_exponent = 1, _repeating = TRUE)
		open_wind = new(src, 'modular_aphelion/modules/christmas_planet/sound/rift_wind.ogg', _range = 7, _volume = 5, _falloff_distance = 3, _falloff_exponent = 1, _repeating = TRUE)
	if(transitioning)
		start_time = world.time
		animate(trail, alpha = narrow ? 0 : 255, delay = narrow ? 0 : 0.15 SECONDS, time = 0.7 SECONDS, easing = SINE_EASING)
	update_snow()

/// Keep Vinde's light streaks in place under the powder as the mouth widens.
/obj/effect/portal/wind_rift/christmas_planet/current_appearance()
	var/mutable_appearance/current = ..()
	if(!inward)
		current.icon_state = "out"
		if(particles && particles.bound2[1] < ICON_SIZE_X)
			current.alpha = 0
	return current

/// Follow the opening on Vinde's existing clock. Give the original flakes a head
/// start before the heavier snowfall catches up, even on the first frame.
/obj/effect/portal/wind_rift/christmas_planet/proc/update_snow()
	var/particles/weather/christmas_snow/spill/drift = particles
	if(!drift)
		return
	var/elapsed = world.time - start_time
	var/progress = transitioning ? min(1, 0.25 + elapsed / (1 SECONDS)) : 1
	var/strength = narrow ? 1 - progress : progress
	var/rate = LERP(drift.min_spawn, drift.max_spawn, strength)
	if(drift.spawning != rate)
		drift.spawning = rate
		drift.gravity = list(LERP(0.08, 0.64, sqrt(strength)), -0.13)
		crack_hiss.set_volume(LERP(22, 5, strength))
		open_wind.set_volume(LERP(5, 43, strength))

	// A closed door stops the spray. Snow already on the floor stays there
	// through later openings and even removal of the rift.
	var/turf/open/ground = loc
	var/reach = 0
	for(var/i in 1 to CHRISTMAS_SNOW_REACH)
		var/turf/open/floor/next = get_step(ground, EAST)
		if(!istype(next) || !ground.atmos_adjacent_turfs?[next] || next.is_blocked_turf(exclude_mobs = TRUE))
			break
		if(!narrow && !(locate(/obj/effect/decal/christmas_snow) in next))
			var/obj/effect/decal/christmas_snow/patch = new(next)
			patch.icon_state = "snow-[i]"
			animate(patch, alpha = 255, delay = i * 0.35 SECONDS, time = 2 SECONDS, easing = SINE_EASING)
		ground = next
		reach = i

	// Stop loose flakes before the far edge. Shorten the powder around its
	// source, 73 pixels left of the sprite center, without moving the source.
	var/limit = (reach + 0.5) * ICON_SIZE_X - 2
	if(drift.bound2[1] != limit)
		drift.bound2 = list(limit, 64, 64)
		var/scale = (limit - 5) / 148
		trail.transform = matrix(scale, 0, 73 * (scale - 1), 0, 1, 0)
		core.overlays = list(current_appearance())

/obj/effect/portal/wind_rift/christmas_planet/close_view()
	QDEL_NULL(crack_hiss)
	QDEL_NULL(open_wind)
	QDEL_NULL(trail)
	QDEL_NULL(particles)
	return ..()

#undef CHRISTMAS_SNOW_REACH
