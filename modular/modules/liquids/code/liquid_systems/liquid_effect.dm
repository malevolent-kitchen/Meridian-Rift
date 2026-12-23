#define LIQUID_SURFACES_DMI 'modular/modules/liquids/icons/obj/effects/liquid_surfaces.dmi'
#define LIQUID_FIRE_DMI 'modular/modules/liquids/icons/obj/effects/liquid_fire.dmi'
#define LIQUID_MASKS_DMI 'modular/modules/liquids/icons/obj/effects/liquid_masks.dmi'

#define LIQUID_WATER_DMI 'modular/modules/liquids/icons/obj/effects/water_motion.dmi'
/// Limit the combinations of shore masks, neighboring depths and current directions retained across floods.
#define WATER_LAYER_CACHE_LIMIT 4096
/// First visible pixels are one unit above these depths.
#define WATER_RIPPLE_START 6
#define WATER_FLOW_START 8
/// Length of the lamp streak, excluding the tile under the fixture.
#define WATER_REFLECTION_RANGE 4
/// With both bottom corners filled, the shore never enters the lower half of the tile.
#define WATER_SOUTH_HALF (SOUTH_JUNCTION | SOUTHWEST_JUNCTION | SOUTHEAST_JUNCTION | EAST_JUNCTION | WEST_JUNCTION)

/obj/effect/abstract/liquid_turf
	name = "liquid"
	icon = 'modular/modules/liquids/icons/obj/effects/liquid.dmi'
	icon_state = "water-0"
	base_icon_state = "water"
	anchored = TRUE
	plane = FLOOR_PLANE
	layer = ABOVE_OPEN_TURF_LAYER
	appearance_flags = TILE_BOUND
	// No compile-time color: init would make it an atom colour, and that adds KEEP_TOGETHER, which tints the surface overlays.

	//For being on fire
	light_range = 0
	light_power = 1
	light_color = LIGHT_COLOR_FIRE

	smoothing_flags = SMOOTH_BITMASK
	smoothing_groups = SMOOTH_GROUP_WATER
	canSmoothWith = SMOOTH_GROUP_WATER + SMOOTH_GROUP_WINDOW_FULLTILE + SMOOTH_GROUP_WALLS

	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	/// Splash effects use the last visible height. Use get_depth() for the current level.
	var/height = 1
	var/turf/my_turf
	var/liquid_state = LIQUID_STATE_PUDDLE
	/// Last published surface depth in reagent units. Zero before publication and on shared oceans.
	var/depth_step = 0
	/// Mixture color for the animated contact line. Water uses the sprite's own color.
	var/line_color
	/// Plane offset of the last displacement slice, or null if no slice exists.
	var/refraction_offset
	/// Cached light streak for this tile, rebuilt when the local lighting changes.
	var/mutable_appearance/water_reflection
	/// Open sides and their last displayed depths, only for unpooled shallow water.
	var/water_edges
	/// A new wet tile receives one dose after all transfers finish.
	var/pending_exposure = FALSE
	/// A state change forces a new overlay even if the tint stays the same.
	var/pending_redraw = FALSE
	var/immutable = FALSE
	/// Isolated effects and oceans own their mixtures. Pool members use my_turf.lgroup.
	var/datum/liquid_mix/mix
	/// The LIQUID_SURFACE_* look this pool draws, from get_liquid_surface().
	var/surface_class = LIQUID_SURFACE_CLEAR
	/// The marks this pool draws over its surface ("grit", "chunks" or "bumps"), or null.
	var/surface_detail

	var/fire_state = LIQUID_FIRE_STATE_NONE
	/// How far east of this tile the light it holds for its fire light block sits, in tiles.
	var/fire_light_x = 0
	/// How far north of this tile the light it holds for its fire light block sits, in tiles.
	var/fire_light_y = 0
	/// The flames while this tile burns, in vis_contents.
	var/obj/effect/abstract/liquid_fire/fire_flames
	/// The flames' emissive copy, in vis_contents. It always shows the flames' icon_state.
	var/obj/effect/abstract/liquid_fire/fire_glow
	/// Smoke over the flames, in vis_contents from the end of the ignite.
	var/obj/effect/abstract/liquid_fire/fire_smoke
	/// The fire loop (1 to 5) per world tile, read as [(y % 8) + 1][(x % 8) + 1], so neighbours burn out of step.
	var/static/list/fire_loop_table = list(
		list(2, 1, 5, 2, 4, 3, 5, 1),
		list(3, 4, 3, 1, 5, 1, 2, 4),
		list(1, 5, 2, 4, 2, 4, 3, 5),
		list(4, 3, 1, 5, 3, 5, 1, 2),
		list(5, 2, 4, 2, 1, 2, 4, 3),
		list(4, 3, 1, 3, 5, 3, 1, 2),
		list(1, 2, 5, 4, 2, 4, 5, 3),
		list(5, 4, 3, 1, 5, 1, 2, 4),
	)

	var/no_effects = FALSE

	/// State-specific message chunks for examine_turf()
	var/static/list/liquid_state_messages = list(
		"[LIQUID_STATE_PUDDLE]" = "a puddle of $",
		"[LIQUID_STATE_ANKLES]" = "$ going [span_warning("up to your ankles")]",
		"[LIQUID_STATE_WAIST]" = "$ going [span_warning("up to your waist")]",
		"[LIQUID_STATE_SHOULDERS]" = "$ going [span_warning("up to your shoulders")]",
		"[LIQUID_STATE_FULLTILE]" = "$ going [span_danger("over your head")]",
	)

/obj/effect/abstract/liquid_turf/onShuttleMove(turf/newT, turf/oldT, list/movement_force, move_dir, obj/docking_port/stationary/old_dock, obj/docking_port/mobile/moving_dock)
	return

/**
 * Updates fire_state from this liquid's mix.
 *
 * Arguments:
 * - hotspotted: TRUE when something is igniting us, so a liquid that isn't burning yet can catch.
 *
 * Returns:
 * - TRUE: The liquid is burning.
 * - FALSE: It isn't, and any fire it had is out.
 */
/obj/effect/abstract/liquid_turf/proc/check_fire(hotspotted = FALSE)
	var/new_state = get_fire_state(hotspotted)
	if(fire_state != new_state)
		set_fire_state(new_state)
	return new_state != LIQUID_FIRE_STATE_NONE

/// Sets the fire state and its flames, and queues the tile's fire light block, which SSliquids lights.
/obj/effect/abstract/liquid_turf/proc/set_fire_state(new_state)
	fire_state = new_state
	if(my_turf)
		if(fire_state)
			SSliquids.mark_fire_block(my_turf)
		else
			SSliquids.release_fire_light(src)
	update_fire_visuals()

/// Returns the fire art's tier for fire_state: "small", "medium" or "big", or null while the liquid isn't burning.
/obj/effect/abstract/liquid_turf/proc/get_fire_tier()
	switch(fire_state)
		if(LIQUID_FIRE_STATE_SMALL, LIQUID_FIRE_STATE_MILD)
			return "small"
		if(LIQUID_FIRE_STATE_MEDIUM)
			return "medium"
		if(LIQUID_FIRE_STATE_HUGE, LIQUID_FIRE_STATE_INFERNO)
			return "big"

/**
 * Sets the light this liquid holds for its fire light block, and refreshes it only when something changed.
 *
 * Arguments:
 * - range: The light's range.
 * - power: The light's power.
 * - light_x: Where the light sits, in tiles east of this tile.
 * - light_y: Where the light sits, in tiles north of this tile.
 */
/obj/effect/abstract/liquid_turf/proc/set_fire_light(range, power, light_x, light_y)
	if(light && light_range == range && light_power == power && fire_light_x == light_x && fire_light_y == light_y)
		return
	fire_light_x = light_x
	fire_light_y = light_y
	// set_light() ends in update_light(), the only call that makes the light read get_light_offset() again.
	set_light(range, power)

/obj/effect/abstract/liquid_turf/get_light_offset()
	// A light sits at minus its offset.
	return list(-fire_light_x, -fire_light_y)

/// Returns this tile's fire loop, 1 to 5, from fire_loop_table.
/obj/effect/abstract/liquid_turf/proc/get_fire_loop()
	return fire_loop_table[(y % 8) + 1][(x % 8) + 1]

/**
 * Shows this tile's fire as fire_state asks: lights it, swaps its tier, or puts it out.
 *
 * The flames, their emissive copy and the smoke are holders in vis_contents, so a tier change only swaps their
 * icon_states and never rebuilds the liquid's overlays. Every looping state runs on one clock per client, so a
 * swapped loop keeps time.
 */
/obj/effect/abstract/liquid_turf/proc/update_fire_visuals()
	if(no_effects)
		return
	var/tier = get_fire_tier()
	if(!tier)
		clear_fire_visuals()
		return
	var/loop = get_fire_loop()
	if(!fire_flames)
		ignite_fire_visuals(tier, loop)
		return
	fire_flames.icon_state = "fire_[tier]_A[loop]"
	fire_glow.icon_state = fire_flames.icon_state
	if(fire_smoke)
		fire_smoke.icon_state = "smoke_[tier]_A[loop]"

/**
 * Lights this tile's fire: makes the flames and their emissive copy, plays the ignite once on both, and starts the
 * smoke when the ignite ends.
 *
 * The ignite is a flick, which the server times, so a client that first sees the tile mid-ignite sees the rest of it
 * and then the loop. NEVER show the ignite through icon_state: each client would start it over at first sight.
 *
 * Arguments:
 * - tier: The fire art's tier, from get_fire_tier().
 * - loop: This tile's fire loop, from get_fire_loop().
 */
/obj/effect/abstract/liquid_turf/proc/ignite_fire_visuals(tier, loop)
	PRIVATE_PROC(TRUE)

	var/flame_state = "fire_[tier]_A[loop]"
	// Holders come from SSliquids' pools, so a reused one gets every var a new one is given here.
	fire_flames = SSliquids.take_fire_holder(SSliquids.fire_flame_pool)
	SET_PLANE_EXPLICIT(fire_flames, GAME_PLANE, src)
	fire_flames.icon_state = flame_state
	fire_glow = SSliquids.take_fire_holder(SSliquids.fire_glow_pool)
	// Its layer is the flames', so whatever draws over the flames also blocks their glow.
	fire_glow.appearance = emissive_appearance(LIQUID_FIRE_DMI, flame_state, src, BELOW_MOB_LAYER, appearance_flags = RESET_ALPHA)
	fire_glow.pixel_w = LIQUID_FIRE_PIXEL_OFFSET
	fire_glow.pixel_z = LIQUID_FIRE_PIXEL_OFFSET
	fire_glow.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	set_fire_masks()
	vis_contents += fire_flames
	vis_contents += fire_glow
	var/ignite_state = "ignite_[tier]_A[loop]"
	flick(ignite_state, fire_flames)
	flick(ignite_state, fire_glow)
	addtimer(CALLBACK(src, PROC_REF(start_fire_smoke)), LIQUID_FIRE_IGNITE_TIME, TIMER_UNIQUE | TIMER_OVERRIDE)

/// Adds the smoke over this tile's flames when their ignite ends, so no puff floats over flames still growing.
/obj/effect/abstract/liquid_turf/proc/start_fire_smoke()
	if(!fire_flames || fire_smoke)
		return
	fire_smoke = SSliquids.take_fire_holder(SSliquids.fire_smoke_pool)
	SET_PLANE_EXPLICIT(fire_smoke, GAME_PLANE, src)
	fire_smoke.layer = BELOW_MOB_LAYER + 0.01
	fire_smoke.icon_state = "smoke_[get_fire_tier()]_A[get_fire_loop()]"
	set_smoke_mask(smoothing_junction || NONE)
	vis_contents += fire_smoke

/**
 * Clips this tile's flames and their copy by its junction's "flame-[junction]" mask, and its smoke by "smoke-[junction]".
 *
 * A fully opaque mask leaves them unfiltered (get_clip_filter()), so the fire art must keep the exact-art RULE in the
 * art contract above update_overlays().
 */
/obj/effect/abstract/liquid_turf/proc/set_fire_masks()
	PRIVATE_PROC(TRUE)

	var/junction = smoothing_junction || NONE
	var/flame_mask = get_clip_filter(LIQUID_MASKS_DMI, "flame-[junction]")
	fire_flames.filters = flame_mask
	fire_glow.filters = flame_mask
	if(fire_smoke)
		set_smoke_mask(junction)

/**
 * Clips this tile's smoke by its junction's "smoke-[junction]" mask.
 *
 * Arguments:
 * - junction: This tile's smoothing junction, NONE for a lone puddle.
 */
/obj/effect/abstract/liquid_turf/proc/set_smoke_mask(junction)
	PRIVATE_PROC(TRUE)

	fire_smoke.filters = get_clip_filter(LIQUID_MASKS_DMI, "smoke-[junction]")

/// Takes this tile's fire holders off it and gives them back to SSliquids' pools.
/obj/effect/abstract/liquid_turf/proc/clear_fire_visuals()
	PRIVATE_PROC(TRUE)

	if(fire_flames)
		vis_contents -= fire_flames
		SSliquids.keep_fire_holder(fire_flames, SSliquids.fire_flame_pool)
		fire_flames = null
	if(fire_glow)
		vis_contents -= fire_glow
		SSliquids.keep_fire_holder(fire_glow, SSliquids.fire_glow_pool)
		fire_glow = null
	if(fire_smoke)
		vis_contents -= fire_smoke
		SSliquids.keep_fire_holder(fire_smoke, SSliquids.fire_smoke_pool)
		fire_smoke = null

/**
 * Returns the fire state this liquid's mix supports.
 *
 * Dissolved fuel must exceed REQUIRED_FIRE_FLAMMABLE_SHARE. A surface film uses its own concentration.
 * Both require more than REQUIRED_FIRE_POWER_PER_UNIT. Larger fires also require enough fuel
 * (LIQUID_FIRE_UNITS_*) and enough power per unit (LIQUID_FIRE_POWER_*). As fuel burns, the fire shrinks.
 *
 * Arguments:
 * - hotspotted: TRUE when something is igniting us. Without it, a liquid that isn't burning stays out.
 *
 * Returns:
 * - A LIQUID_FIRE_STATE_* define, LIQUID_FIRE_STATE_NONE when the liquid won't burn.
 */
/obj/effect/abstract/liquid_turf/proc/get_fire_state(hotspotted = FALSE)
	if(!hotspotted && !fire_state)
		return LIQUID_FIRE_STATE_NONE
	var/datum/liquid_mix/fuel = get_mix()
	if(!fuel.film && fuel.flammable_share <= REQUIRED_FIRE_FLAMMABLE_SHARE)
		return LIQUID_FIRE_STATE_NONE
	var/flammable_units = surface_volume(fuel) * fuel.flammable_share
	if(fuel.film && hotspotted && flammable_units < CHEMICAL_QUANTISATION_LEVEL)
		return LIQUID_FIRE_STATE_NONE
	var/power_per_unit = fuel.fire_power_per_unit
	if(power_per_unit <= REQUIRED_FIRE_POWER_PER_UNIT)
		return LIQUID_FIRE_STATE_NONE
	if(power_per_unit >= LIQUID_FIRE_POWER_INFERNO && flammable_units >= LIQUID_FIRE_UNITS_INFERNO)
		return LIQUID_FIRE_STATE_INFERNO
	if(power_per_unit >= LIQUID_FIRE_POWER_HUGE && flammable_units >= LIQUID_FIRE_UNITS_HUGE)
		return LIQUID_FIRE_STATE_HUGE
	if(power_per_unit >= LIQUID_FIRE_POWER_MEDIUM && flammable_units >= LIQUID_FIRE_UNITS_MEDIUM)
		return LIQUID_FIRE_STATE_MEDIUM
	if(power_per_unit >= LIQUID_FIRE_POWER_MILD && flammable_units >= LIQUID_FIRE_UNITS_MILD)
		return LIQUID_FIRE_STATE_MILD
	return LIQUID_FIRE_STATE_SMALL

/// A slick has the same thickness across all wet tiles, even above shallow ledges.
/obj/effect/abstract/liquid_turf/proc/surface_volume(datum/liquid_mix/fuel)
	PRIVATE_PROC(TRUE)
	var/datum/liquid_group/pool = my_turf?.lgroup
	if(fuel.film && pool)
		return pool.get_stock().volume / length(pool.members)
	return get_volume()

/// Returns the temperature this liquid's fire exposes its tile and everything on it to.
/obj/effect/abstract/liquid_turf/proc/get_fire_temperature()
	switch(fire_state)
		if(LIQUID_FIRE_STATE_HUGE)
			return LIQUID_FIRE_TEMPERATURE_HUGE
		if(LIQUID_FIRE_STATE_INFERNO)
			return LIQUID_FIRE_TEMPERATURE_INFERNO
	return (T20C + 50) + (50 * fire_state)

/obj/effect/abstract/liquid_turf/extinguish()
	. = ..()
	if(fire_state)
		set_fire_state(LIQUID_FIRE_STATE_NONE)

/**
 * Runs one fire run on this tile: spreads the fire, burns its fuel and heats the tile.
 *
 * Each flammable reagent uses up its liquid_fire_burnrate, then the fire state follows what's left.
 * So the fire steps down as it burns out, and leaves processing once it's out.
 */
/obj/effect/abstract/liquid_turf/proc/process_fire()
	if(my_turf.lgroup?.split)
		my_turf.lgroup.resolve_split()
	if(!fire_state || !check_fire())
		SSliquids.processing_fire -= my_turf
		return
	//Try spreading
	for(var/turf/adjacent_turf as anything in my_turf.atmos_adjacent_turfs)
		var/obj/effect/abstract/liquid_turf/neighbour = adjacent_turf.liquids
		if(neighbour && !neighbour.fire_state && neighbour.check_fire(TRUE))
			SSliquids.processing_fire[adjacent_turf] = TRUE
	// Each fire consumes at most the local share of each fuel.
	isolate_mix()
	var/datum/liquid_mix/fuel = get_mix()
	var/units = surface_volume(fuel)
	var/energy = 0
	var/pure = length(fuel.fractions) == 1
	var/list/burnt = pure ? null : list()
	var/list/exposed = fuel.film || fuel.fractions
	for(var/reagent_type, fraction in exposed)
		var/datum/reagent/reagent_path = reagent_type
		var/power = initial(reagent_path.liquid_fire_power)
		if(power)
			var/consumed = min(initial(reagent_path.liquid_fire_burnrate), fraction * units)
			// Without a cutoff, a thin film on a shared pool can approach zero indefinitely.
			if(fuel.film && fraction * fuel.volume - consumed < CHEMICAL_QUANTISATION_LEVEL)
				consumed = fraction * fuel.volume
			energy += consumed * power
			if(pure)
				// The composition and color of a single fuel stay constant as it burns.
				fuel.remove_volume(consumed)
			else
				burnt[reagent_type] = consumed
	var/all_fuel = pure || length(burnt) == length(fuel.fractions)
	if(!pure)
		fuel.remove_amounts(burnt)

	var/fire_temperature = get_fire_temperature()
	var/turf/open/floor = my_turf
	if(istype(floor))
		floor.heat_from_liquid_fire(energy * LIQUID_FIRE_HEAT, fire_temperature)
	my_turf.hotspot_expose(fire_temperature, 125)
	for(var/atom/content as anything in my_turf.contents)
		if(!QDELETED(content))
			content.fire_act(fire_temperature, 125)

	// Each fractional withdrawal from a shared pool leaves some fuel.
	if(!fuel.volume || (all_fuel && fuel.volume < CHEMICAL_QUANTISATION_LEVEL))
		if(my_turf.lgroup)
			my_turf.lgroup.dry_out()
		else
			qdel(src, TRUE)
		return
	update_from_reagents()
	if(!check_fire())
		SSliquids.processing_fire -= my_turf

/// Add only the heat from this tile. SSair distributes heat through its excited groups and keeps sealed
/// rooms separate.
/turf/open/proc/heat_from_liquid_fire(joules, flame_temperature)
	if(!air || air.temperature >= flame_temperature || istype(air, /datum/gas_mixture/immutable))
		return
	// The turf version of heat_capacity() returns a positive value even in a vacuum.
	var/capacity = values_dot(air.moles, GAS_META[META_GAS_SPECIFIC_HEAT])
	if(capacity <= MINIMUM_HEAT_CAPACITY)
		return
	air.temperature = min(flame_temperature, air.temperature + joules / capacity)
	SSair.add_to_active(src)

/// The tile dries if all its liquid evaporates. A mixture leaves its residue in the pool.
/obj/effect/abstract/liquid_turf/proc/process_evaporation()
	if(my_turf?.lgroup?.split)
		my_turf.lgroup.resolve_split()
	var/datum/liquid_group/pool = my_turf?.lgroup
	if(!pool || !pool.mix.evaporating_share || !pool.is_puddle())
		return
	var/units = get_volume()
	if(!units)
		return
	var/list/evaporated = list()
	for(var/reagent_type, fraction in pool.mix.fractions)
		var/datum/reagent/reagent_path = reagent_type
		if(initial(reagent_path.evaporates))
			evaporated[reagent_type] = units * fraction
	// The sum of fractions can differ slightly from one even if every reagent evaporates.
	if(length(evaporated) == length(pool.mix.fractions))
		qdel(src, TRUE)
		return
	pool.isolate()
	pool.mix.remove_amounts(evaporated)
	pool.mark_dirty()

/obj/effect/abstract/liquid_turf/forceMove(atom/destination, no_tp=FALSE, harderforce = FALSE)
	if(harderforce)
		. = ..()

/// Objects get a shore-clipped inset below mobs. A wader carries the same line through
/// a glide, so the next tile's inset cannot sweep across their head.
/obj/effect/abstract/liquid_turf/proc/water_contact(junction, mob/living/wader)
	if(!depth_step)
		return
	var/static/list/lines = list()
	var/level = waterline_pixels(depth_step)
	// The line can crest one pixel above its level. Reuse the unfiltered
	// appearance only while the entire animation fits in the covered half.
	if(!wader && level <= 15 && (junction & WATER_SOUTH_HALF) == WATER_SOUTH_HALF)
		junction = ALL_SMOOTHING_JUNCTIONS
	var/key = wader ? "mob:[wader.body_position]:[level]:[line_color]" : "[GET_TURF_PLANE_OFFSET(src)]:[junction]:[level]:[line_color]"
	if(lines[key])
		return lines[key]
	var/state = "level[level]_bottom"
	var/mutable_appearance/contact
	if(wader)
		// A prone human rotates the whole KEEP_TOGETHER group, including its insets.
		var/flags = RESET_TRANSFORM
		if(wader.body_position == LYING_DOWN)
			flags |= KEEP_APART
		contact = mutable_appearance(LIQUID_WATER_DMI, state, appearance_flags = flags)
	else
		contact = mutable_appearance(LIQUID_WATER_DMI, state, BELOW_MOB_LAYER, src, GAME_PLANE, appearance_flags = RESET_COLOR | RESET_ALPHA)
		if(junction != ALL_SMOOTHING_JUNCTIONS)
			contact.filters = get_alpha_filter(icon, "[base_icon_state]-[junction]")
	contact.blend_mode = BLEND_INSET_OVERLAY
	if(line_color)
		// The blue channel shades the submerged pixels. The crest has a bright red channel.
		var/list/rgb = rgb2num(line_color)
		contact.color = list(1, 1, 1, 0, 0, 0, rgb[1] / 255, rgb[2] / 255, rgb[3] / 255)
	if(length(lines) >= WATER_LAYER_CACHE_LIMIT)
		lines.Cut()
	lines[key] = contact.appearance
	return lines[key]

/// All interior tiles use the same sixteen displacement sprites per plane.
/obj/effect/abstract/liquid_turf/proc/water_refraction()
	PRIVATE_PROC(TRUE)
	var/static/list/slices = list()
	var/state = "disp_[3 - (y % 4)]_[x % 4]"
	var/key = "[refraction_offset]:[state]"
	if(slices[key])
		return slices[key]
	var/mutable_appearance/ripples = mutable_appearance(
		'modular/modules/liquids/icons/obj/effects/water_refraction.dmi',
		state, FLOAT_LAYER, src, WATER_REFRACTION_PLANE, 255, RESET_COLOR | RESET_ALPHA,
	)
	ripples.blend_mode = BLEND_OVERLAY
	slices[key] = ripples.appearance
	return slices[key]

/// Match the original sprites at ankles (8 px), waist (16), shoulders (23) and full immersion (32).
/obj/effect/abstract/liquid_turf/proc/waterline_pixels(step)
	PRIVATE_PROC(TRUE)
	if(step < 80)
		return max(1, round(step / LIQUID_HEIGHT_DIVISOR))
	if(step <= 290)
		return 8 + round((step - 80) / 14 + 0.5)
	return min(32, 23 + round((step - 290) * 0.09))

/**
 * Sets the pool's LIQUID_STATE_* depth.
 *
 * Arguments:
 * - new_state: The new depth.
 * - redraw: FALSE leaves the overlays for the caller to redraw.
 */
/obj/effect/abstract/liquid_turf/proc/set_new_liquid_state(new_state, redraw = TRUE)
	liquid_state = new_state
	if(!isnull(my_turf))
		my_turf.liquids_change(new_state)
	if(redraw)
		update_icon(UPDATE_OVERLAYS)

/*
 * LIQUID ART CONTRACT
 * Replacement art drops in by keeping these names, with no new plumbing:
 * - Base: "[base_icon_state]-[junction]" bitmask smoothing states in liquid.dmi, one light grey at full alpha.
 * - Finite liquids use the animated level*_bottom inset. Shared oceans keep the stage sprites.
 * - Clear water adds light to the floor. Other liquids use the mixture color times LIQUID_COLOR_FACTOR_*.
 *   SSliquids.get_pool_alpha() uses depth and opacity. The inset takes the original mixture color.
 * - Surface, in liquid_surfaces.dmi, in its own colour and alpha over the base, by the pool's surface_class:
 *   - one edge piece per tile, "<edge>-[junction]": bank (clear, blood), opaque, oil (oil, fuel), mirror, tar;
 *   - up to two texture slices "<texture>_<row>_<column>", world-anchored (column = x % grid,
 *     row = (grid - 1) - (y % grid)) and clipped to the base by an alpha filter: sheen_oil (oil), sheen_fuel under
 *     "fuel_weight-[junction]" (fuel), mirror (mirror), tone (opaque, tar) and the reagent's detail (grit,
 *     chunks, bumps). A lone puddle (junction 0) takes a fixed sheen or mirror slice. make_surface_texture() holds
 *     the grids and the lone slices.
 * - RULE: the fire, tone, grit and chunks art must keep every partly clear pixel at 0 or 255 per colour channel, at
 *   its mask's size. Only then does a fully opaque mask's filter change nothing, so get_clip_filter() drops it. A
 *   filter draws other soft colours a level off, so art that breaks the rule comes off exact_textures (the fire goes
 *   back to get_alpha_filter()). The other slices keep their filter, with one approved exception: a weight mask of
 *   one alpha (fuel's "fuel_weight-255", inside a pool) becomes the sheen slice's own alpha, up to a level off
 *   the filter. Weight masks that vary over the tile, on a pool's edge, keep their filter.
 * - Fire, in liquid_fire.dmi, untinted and at full alpha, as vis_contents holders (update_fire_visuals()): 48x48 at
 *   LIQUID_FIRE_PIXEL_OFFSET, below mobs on the game plane. Flames "fire_<tier>_A<loop>" and their emissive copy are
 *   clipped by "flame-[junction]", the smoke "smoke_<tier>_A<loop>" over them by "smoke-[junction]" (liquid_masks.dmi).
 *   The tier is small, medium or big from fire_state, the loop 1 to 5 from fire_loop_table. A tile that catches flicks
 *   the one-shot "ignite_<tier>_A<loop>" on the flames and their copy, and its smoke starts when the ignite ends.
 */
/obj/effect/abstract/liquid_turf/update_overlays()
	. = ..()

	// Smoothing can run before the first tint. Don't add an untinted lip with RESET_ALPHA.
	if(no_effects || !alpha)
		return

	var/motion_sheet = depth_step && LIQUID_HAS_WAVES(surface_class) && !immutable ? LIQUID_WATER_DMI : null
	var/base_sheet = motion_sheet || initial(icon)
	if(icon != base_sheet)
		icon = base_sheet
		if(motion_sheet)
			refresh_water_reflection(FALSE)
		else
			water_reflection = null
			water_edges = null
	var/junction = smoothing_junction || NONE
	if(depth_step)
		. += water_contact(junction)
	else if(immutable && liquid_state > LIQUID_STATE_PUDDLE)
		var/stage = "stage[liquid_state - LIQUID_STATE_PUDDLE]"
		. += mutable_appearance('modular/modules/liquids/icons/obj/effects/liquid_overlays.dmi', "[stage]_bottom", ABOVE_MOB_LAYER, src, GAME_PLANE)
		if(liquid_state < LIQUID_STATE_FULLTILE)
			. += mutable_appearance('modular/modules/liquids/icons/obj/effects/liquid_overlays.dmi', "[stage]_top", TABLE_LAYER + 0.05, src, GAME_PLANE)

	// Keep refraction inside the pool. Each partial shore tile needs its own filter to clip the map.
	if(motion_sheet && liquid_state > LIQUID_STATE_PUDDLE && junction == ALL_SMOOTHING_JUNCTIONS)
		set_refraction_offset(GET_TURF_PLANE_OFFSET(src))
		. += water_refraction()
	else if(!isnull(refraction_offset))
		set_refraction_offset(null)

	switch(surface_class)
		if(LIQUID_SURFACE_CLEAR, LIQUID_SURFACE_BLOOD)
			if(motion_sheet)
				if(blend_mode == BLEND_ADD)
					add_water_shading(., junction)
				// Caustics continue under the travelling crests. Both grids line up in world coordinates.
				if(depth_step > WATER_RIPPLE_START)
					. += water_motion(junction, FALSE)
				if(flow_speed && depth_step > WATER_FLOW_START)
					. += water_motion(junction, TRUE)
				if(water_reflection)
					. += water_highlights(junction)
				if(junction != ALL_SMOOTHING_JUNCTIONS)
					. += water_bank(junction)
			else
				. += make_surface_piece("lip-[junction]")
		if(LIQUID_SURFACE_OIL)
			. += make_surface_piece("oil-[junction]")
			. += make_surface_texture("sheen_oil", junction)
		if(LIQUID_SURFACE_FUEL)
			// Fuel takes oil's lit rim, and its sheen thins out toward the middle.
			. += make_surface_piece("oil-[junction]")
			. += make_surface_texture("sheen_fuel", junction, "fuel_weight-[junction]")
		if(LIQUID_SURFACE_MIRROR)
			// The reflection lies under the bead's rim.
			. += make_surface_texture("mirror", junction)
			. += make_surface_piece("mirror-[junction]")
		if(LIQUID_SURFACE_OPAQUE, LIQUID_SURFACE_TAR)
			. += make_surface_piece("[surface_class == LIQUID_SURFACE_TAR ? "tar" : "opaque"]-[junction]")
			. += make_surface_texture("tone", junction)
			if(surface_detail)
				. += make_surface_texture(surface_detail, junction)

/// Switching to the battery can leave the old beam in place until the next machinery tick.
/// Recheck only the tiles along the tube's streak, including the one under it.
/obj/machinery/light/proc/refresh_water_reflections()
	var/turf/tile = get_turf(src)
	var/direction = REVERSE_DIR(dir)
	for(var/distance in 0 to WATER_REFLECTION_RANGE)
		if(!tile)
			break
		tile.liquids?.refresh_water_reflection()
		tile = get_step(tile, direction)

/// Only a lit tube casts a streak. A backup cell can still light the corner with the tube off.
/obj/effect/abstract/liquid_turf/proc/refresh_water_reflection(redraw = TRUE)
	if(icon != LIQUID_WATER_DMI)
		return
	var/datum/light_source/nearest
	var/distance = WATER_REFLECTION_RANGE + 1
	for(var/datum/light_source/beam as anything in my_turf.lighting_corner_NE?.affecting)
		var/obj/machinery/light/lamp = beam.source_atom
		if(!istype(lamp) || !lamp.on || lamp.z != z || (lamp.x != x && lamp.y != y))
			continue
		var/range_to_lamp = get_dist(src, lamp)
		if(range_to_lamp >= distance || (range_to_lamp && get_dir(src, lamp) != lamp.dir))
			continue
		distance = range_to_lamp
		nearest = beam
	if(nearest)
		var/state = "glint_[distance]"
		var/direction = REVERSE_DIR(nearest.source_atom.dir)
		if(water_reflection?.icon_state == state && water_reflection.dir == direction && water_reflection.color == nearest.light_color)
			return
		var/mutable_appearance/glint = mutable_appearance(LIQUID_WATER_DMI, state, appearance_flags = RESET_COLOR | RESET_ALPHA)
		glint.blend_mode = BLEND_ADD
		glint.color = nearest.light_color
		water_reflection = make_mutable_appearance_directional(glint, direction)
	else if(water_reflection)
		water_reflection = null
	else
		return
	if(redraw)
		update_icon(UPDATE_OVERLAYS)

/// The lamp's streak and its emissive copy change together. Keep the plane and the lamp color in the key.
/obj/effect/abstract/liquid_turf/proc/water_highlights(junction)
	PRIVATE_PROC(TRUE)
	var/static/list/highlights = list()
	var/opacity = min(255, round(depth_step * 255 / 25))
	var/key = "[GET_TURF_PLANE_OFFSET(src)]:[junction]:[water_reflection.icon_state]:[water_reflection.dir]:[water_reflection.color]:[opacity]"
	if(highlights[key])
		return highlights[key]
	var/mutable_appearance/glint = new(water_reflection)
	glint.alpha = opacity
	if(junction != ALL_SMOOTHING_JUNCTIONS)
		glint.filters = get_alpha_filter(icon, "[base_icon_state]-[junction]")
	var/mutable_appearance/glow = emissive_appearance(icon, glint.icon_state, src, alpha = round(opacity * 0.6), appearance_flags = RESET_ALPHA)
	glow.blend_mode = BLEND_OVERLAY
	glow.filters = glint.filters
	glow = make_mutable_appearance_directional(glow, glint.dir)
	if(length(highlights) >= WATER_LAYER_CACHE_LIMIT)
		highlights.Cut()
	highlights[key] = list(glint.appearance, glow.appearance)
	return highlights[key]

/// The bank reaches full strength at 26 units, independent of the current.
/obj/effect/abstract/liquid_turf/proc/water_bank(junction)
	PRIVATE_PROC(TRUE)
	var/static/alist/banks = alist()
	var/opacity = min(255, depth_step * 10)
	var/key = (opacity << 8) | junction
	if(banks[key])
		return banks[key]
	var/mutable_appearance/bank = mutable_appearance(LIQUID_WATER_DMI, "bank-[junction]", appearance_flags = RESET_COLOR | RESET_ALPHA)
	bank.alpha = opacity
	bank.blend_mode = BLEND_OVERLAY
	banks[key] = bank.appearance
	return banks[key]

/// Ease the tint across a shallow front. Read committed volumes, as the neighboring
/// tile may not have published its new appearance yet. Keep ledges and doors sharp.
/obj/effect/abstract/liquid_turf/proc/add_water_shading(list/layers, junction)
	PRIVATE_PROC(TRUE)
	// The additive base supplies scattered light. This pass softens the contrast
	// of the floor underneath, with the same eased opacity as the base.
	var/static/alist/shades = alist()
	var/key = (depth_step << 8) | junction
	if(!shades[key])
		var/mutable_appearance/absorption = mutable_appearance(LIQUID_WATER_DMI, "water-[junction]", appearance_flags = RESET_COLOR)
		absorption.blend_mode = BLEND_MULTIPLY
		absorption.color = rgb_gradient(depth_step, 1, "#16272a", 20, "#1f424a", 32, "#23545e", 50, "#286d7c", 82, "#2997b3", 215, "#2485a5", 365, "#156b90", 580, "#12547b")
		shades[key] = absorption.appearance
	layers += shades[key]
	water_edges = mix && liquid_state == LIQUID_STATE_PUDDLE ? water_blends(layers, junction) : null

/// With no destination list, just check the sides of a steady trickle for changes.
/obj/effect/abstract/liquid_turf/proc/water_blends(list/layers, junction)
	PRIVATE_PROC(TRUE)
	// Fade each half-tile independently. A weak lateral current can share a
	// corner with a much deeper inflow. Never borrow the strongest side's tint.
	var/static/list/edges = list()
	// Each blend sprite occupies exactly one half of the tile. The opposite
	// bank can animate freely without clipping any pixels on a covered side.
	var/static/alist/covered_half = alist(
		NORTH = NORTH_JUNCTION | NORTHWEST_JUNCTION | NORTHEAST_JUNCTION | EAST_JUNCTION | WEST_JUNCTION,
		SOUTH = WATER_SOUTH_HALF,
		EAST = EAST_JUNCTION | NORTHEAST_JUNCTION | SOUTHEAST_JUNCTION | NORTH_JUNCTION | SOUTH_JUNCTION,
		WEST = WEST_JUNCTION | NORTHWEST_JUNCTION | SOUTHWEST_JUNCTION | NORTH_JUNCTION | SOUTH_JUNCTION,
	)
	var/turf/origin = my_turf
	var/floor_height = origin.liquid_height
	var/floor_z = origin.z
	var/list/stocks = mix.holders
	var/datum/liquid_reagent_look/shared_look = mix.look
	var/clear_mix = shared_look.water_base && shared_look.surface_class == LIQUID_SURFACE_CLEAR && !SSliquids.liquid_debug_colors
	for(var/turf/next as anything in origin.atmos_adjacent_turfs)
		var/obj/effect/abstract/liquid_turf/other = next.liquids
		// Atmos adjacency contains only cardinal and vertical neighbors.
		if(!other || other.immutable || next.liquid_height != floor_height || next.z != floor_z)
			continue
		// Connected fronts already have the neighbor's live share. Pools hold
		// their stock under the group, so they still need the per-turf lookup.
		var/datum/liquid_stock/stock = stocks?[other]
		var/neighbor
		if(stock && clear_mix)
			var/units = stock.volume
			neighbor = units > 0 ? LIQUID_WATER_VOLUME_STEP(units) : 0
		else
			var/datum/liquid_reagent_look/look = other.get_mix().look
			if(!look.water_base || look.surface_class != LIQUID_SURFACE_CLEAR)
				continue
			neighbor = SSliquids.get_water_depth_step(look, other.get_volume())
		var/delta = neighbor - depth_step
		if(!delta)
			continue
		var/direction = get_dir(origin, next)
		. += "[direction]:[neighbor],"
		if(!layers)
			continue
		var/clip = junction
		if(clip != ALL_SMOOTHING_JUNCTIONS)
			var/half = covered_half[direction]
			if((clip & half) == half)
				clip = ALL_SMOOTHING_JUNCTIONS
		var/edge_key = "[clip]:[direction]:[depth_step]:[neighbor]"
		var/cached = edges[edge_key]
		if(cached)
			layers += cached
			continue
		var/mutable_appearance/edge = mutable_appearance(LIQUID_WATER_DMI, "blend-[direction]", appearance_flags = RESET_COLOR | RESET_ALPHA)
		edge.blend_mode = BLEND_OVERLAY
		var/midpoint = (depth_step + neighbor) / 2
		if(delta > 0)
			edge.color = rgb_gradient(midpoint, 12, "#105f76", 22, "#095779", 40, "#287fa4")
		else
			edge.color = rgb_gradient(midpoint, 12, "#ac4b31", 22, "#a74e32", 40, "#85422e")
		edge.alpha = min(52, max(1, round(abs(delta) * clamp((depth_step + midpoint) / 34, 0.25, 1))))
		if(clip != ALL_SMOOTHING_JUNCTIONS)
			edge.filters = get_alpha_filter(icon, "water-[clip]")
		if(length(edges) >= WATER_LAYER_CACHE_LIMIT)
			edges.Cut()
		edges[edge_key] = edge.appearance
		layers += edges[edge_key]

/// The client loops the animation. Only the solver changes its direction and speed.
/obj/effect/abstract/liquid_turf/proc/water_motion(junction, moving)
	PRIVATE_PROC(TRUE)
	var/static/list/slices = list()
	var/state = moving ? "flow[flow_speed]_[2 - y % 3]_[x % 3]" : "ripple_[3 - y % 4]_[x % 4]"
	var/opacity
	if(moving)
		opacity = round(255 * min((depth_step - WATER_FLOW_START) / 50, 1))
	else
		opacity = round((flow_speed ? 209 : 255) * min((depth_step - WATER_RIPPLE_START) / 74, 1))
	var/key = "[junction]:[state]:[opacity]:[moving ? flow_dir : NONE]"
	if(slices[key])
		return slices[key]
	var/mutable_appearance/surface = mutable_appearance(LIQUID_WATER_DMI, state, appearance_flags = RESET_COLOR | RESET_ALPHA)
	surface.alpha = opacity
	surface.blend_mode = BLEND_OVERLAY
	if(junction != ALL_SMOOTHING_JUNCTIONS)
		surface.filters = get_alpha_filter(icon, "[base_icon_state]-[junction]")
	if(moving)
		surface = make_mutable_appearance_directional(surface, flow_dir)
	if(length(slices) >= WATER_LAYER_CACHE_LIMIT)
		slices.Cut()
	slices[key] = surface.appearance
	return slices[key]

#undef WATER_LAYER_CACHE_LIMIT
#undef WATER_RIPPLE_START
#undef WATER_FLOW_START
#undef WATER_SOUTH_HALF

/// Returns a liquid_surfaces.dmi state as an overlay in its own colour and alpha.
/obj/effect/abstract/liquid_turf/proc/make_surface_piece(piece_state)
	PRIVATE_PROC(TRUE)

	// Float plane and layer draw it with the liquid, plane offset included. On FLOOR_PLANE it would need a TOPDOWN layer.
	return mutable_appearance(LIQUID_SURFACES_DMI, piece_state, FLOAT_LAYER, null, FLOAT_PLANE, 255, RESET_COLOR|RESET_ALPHA)

/**
 * Returns this tile's slice of a world-anchored surface texture, clipped to the pool by an alpha filter.
 *
 * A fully opaque mask leaves tone, grit and chunks slices unfiltered (get_clip_filter()), and a weight mask of one
 * alpha becomes the slice's own alpha.
 *
 * Arguments:
 * - texture: The slices' state prefix in liquid_surfaces.dmi.
 * - junction: This tile's smoothing junction. A lone puddle (0) takes the texture's fixed slice, when it has one.
 * - mask_state: A liquid_surfaces.dmi weight state to clip by. Null clips by this tile's base state.
 */
/obj/effect/abstract/liquid_turf/proc/make_surface_texture(texture, junction, mask_state)
	PRIVATE_PROC(TRUE)

	var/static/list/grids = list("sheen_oil" = 3, "sheen_fuel" = 6, "mirror" = 6, "tone" = 6, "bumps" = 3, "grit" = 3, "chunks" = 3)
	// The (row, column) a lone puddle shows: its world slice could hold anything from no sheen to all sheen.
	var/static/list/lone_slices = list("sheen_oil" = list(0, 1), "sheen_fuel" = list(5, 5), "mirror" = list(3, 2))
	// RULE (art contract): these textures keep every partly clear pixel at 0 or 255 per channel, at the mask's size.
	// A texture whose art breaks it comes off this list, or its slices draw a level off where the filter is skipped.
	var/static/list/exact_textures = list("tone" = TRUE, "grit" = TRUE, "chunks" = TRUE)
	var/list/lone_slice = junction ? null : lone_slices[texture]
	var/mutable_appearance/slice
	if(lone_slice)
		slice = make_surface_piece("[texture]_[lone_slice[1]]_[lone_slice[2]]")
	else
		var/grid = grids[texture]
		slice = make_surface_piece("[texture]_[(grid - 1) - (y % grid)]_[x % grid]")
	if(mask_state)
		slice.filters = get_clip_filter(LIQUID_SURFACES_DMI, mask_state, slice)
	else
		var/base_mask = "[base_icon_state]-[junction]"
		slice.filters = exact_textures[texture] ? get_clip_filter(icon, base_mask) : get_alpha_filter(icon, base_mask)
	return slice

/// Returns the one alpha every pixel has, or null as soon as two pixels differ.
/obj/effect/abstract/liquid_turf/proc/get_mask_alpha(icon/mask)
	var/width = mask.Width()
	var/height = mask.Height()
	for(var/pixel_y in 1 to height)
		for(var/pixel_x in 1 to width)
			// GetPixel gives null for a clear pixel, and alpha digits only for a partly clear one.
			var/pixel = mask.GetPixel(pixel_x, pixel_y)
			var/pixel_alpha = pixel ? (length(pixel) > 7 ? hex2num(copytext(pixel, 8, 10)) : 255) : 0
			if(isnull(.))
				. = pixel_alpha
			else if(pixel_alpha != .)
				return null

/**
 * Cache the finished clip, either a shared filter or a uniform alpha. Only exact art can skip an opaque
 * mask (see the art contract). A fuel weight mask can also set the sheen's alpha directly.
 */
/obj/effect/abstract/liquid_turf/proc/get_clip_filter(icon_file, mask_state, mutable_appearance/weight_slice)
	var/static/list/clips = list()
	var/key = "[mask_state]|\ref[icon_file]"
	. = clips[key]
	if(isnull(.))
		var/icon/mask = icon(icon_file, mask_state)
		. = get_mask_alpha(mask)
		if(isnull(.))
			. = get_alpha_filter(icon_file, mask_state, mask)
		clips[key] = .
	if(isnum(.))
		if(weight_slice)
			weight_slice.alpha = .
		else if(. != 255)
			return get_alpha_filter(icon_file, mask_state)
		return null

/// Always returns a filter, even with an opaque mask. Reuse the icon if the caller just scanned it.
/obj/effect/abstract/liquid_turf/proc/get_alpha_filter(icon_file, mask_state, icon/mask)
	var/static/list/alpha_filters = list()
	var/key = "[mask_state]|\ref[icon_file]"
	. = alpha_filters[key]
	if(!.)
		. = filter(type = "alpha", icon = mask || icon(icon_file, mask_state))
		alpha_filters[key] = .

/obj/effect/abstract/liquid_turf/set_smoothed_icon_state(new_junction)
	. = ..()
	// The edge piece, the texture clips and the fire masks follow the junction; before the first smoothing they drew 0.
	if((. || NONE) != (new_junction || NONE))
		update_icon(UPDATE_OVERLAYS)
		if(fire_flames)
			set_fire_masks()

/// Volume on this tile in reagent units. An ocean returns its nominal sample size.
/obj/effect/abstract/liquid_turf/proc/get_volume()
	if(mix)
		var/datum/liquid_stock/stock = mix.holders?[src] || mix
		return stock.volume
	return my_turf.lgroup.units_at(my_turf)

/obj/effect/abstract/liquid_turf/proc/get_mix()
	RETURN_TYPE(/datum/liquid_mix)
	return mix || my_turf.lgroup.mix

/// Gameplay and transfers use the current local share, even during a pause in the repaint.
/obj/effect/abstract/liquid_turf/proc/get_depth()
	return get_volume() / LIQUID_HEIGHT_DIVISOR

/// Surface height above the deck. Specify the turf because an ocean can span many turfs.
/obj/effect/abstract/liquid_turf/proc/get_head(turf/at = my_turf)
	if(mix)
		return get_depth() + at?.liquid_height
	// A rounded local depth gives an incorrect surface above a negative floor.
	var/datum/liquid_group/pool = my_turf.lgroup
	var/level = pool.get_level()
	return pool.pressure && level >= LIQUID_HEIGHT_CONSIDER_FULL_TILE ? LIQUID_HEIGHT_CONSIDER_FULL_TILE + pool.pressure : level

/obj/effect/abstract/liquid_turf/immutable/get_head(turf/at)
	return default_level

/obj/effect/abstract/liquid_turf/immutable/ocean/get_head(turf/at)
	return at ? SSliquids.get_ocean_level(at.z, default_level) : default_level

/obj/effect/abstract/liquid_turf/proc/get_temperature()
	return get_mix().temperature

/obj/effect/abstract/liquid_turf/proc/get_blood_color()
	return get_mix().blood_color

/// Return an independent list of reagent quantities. The caller can limit the result to one proportional
/// sample.
/obj/effect/abstract/liquid_turf/proc/get_reagent_amounts(units)
	var/available = get_volume()
	return get_mix().get_amounts(isnull(units) ? available : min(units, available))

/// A pipe heats one tile. The whole pool shares the heat.
/obj/effect/abstract/liquid_turf/proc/add_heat(joules)
	if(immutable || !joules)
		return
	if(my_turf.lgroup?.split)
		my_turf.lgroup.resolve_split()
	isolate_mix()
	var/datum/liquid_mix/owner = get_mix()
	if(owner.volume)
		owner.temperature += joules / (owner.volume * REAGENT_HEAT_CAPACITY)
		my_turf.lgroup?.mark_dirty()

/// A mop can dry one shallow tile. Deeper water fills the gap and lowers the entire pool.
/obj/effect/abstract/liquid_turf/proc/remove_volume(units)
	if(immutable || units <= 0)
		return
	if(my_turf.lgroup?.split)
		my_turf.lgroup.resolve_split()
	isolate_mix()
	var/available = get_volume()
	var/datum/liquid_mix/owner = get_mix()
	units = min(units, available)
	if(units >= owner.volume || (units == available && available <= LIQUID_SPREAD_MIN_DEPTH * LIQUID_HEIGHT_DIVISOR))
		qdel(src, TRUE)
		return
	my_turf.lgroup?.record_opening(my_turf, -units)
	owner.remove_volume(units)
	update_from_reagents()

/// Transfer one proportional sample. A full fall empties the source tile at any depth.
/obj/effect/abstract/liquid_turf/proc/transfer_to(turf/target, fraction)
	var/datum/liquid_mix/owner = get_mix()
	var/units = get_volume() * fraction
	var/list/amounts = owner.get_amounts(units)
	var/temperature = owner.temperature
	var/blood_color = owner.blood_color
	if(fraction == 1)
		qdel(src, TRUE)
	else
		remove_volume(units)
	target.add_liquid_list(amounts, TRUE, temperature, blood_color)

/// Take the sample before the last withdrawal to preserve its temperature.
/obj/effect/abstract/liquid_turf/proc/take_reagents_flat(flat_amount)
	var/datum/reagents/sample = simulate_reagents_flat(flat_amount)
	remove_volume(flat_amount)
	return sample

/// Apply the exposure threshold to each reagent separately.
/obj/effect/abstract/liquid_turf/proc/simulate_reagents_threshold(amount_threshold)
	var/list/amounts = get_reagent_amounts()
	for(var/reagent_type, volume in amounts)
		if(volume < amount_threshold)
			amounts -= reagent_type
	return make_sample(amounts)

/// Return a sample and keep the tile contents intact.
/obj/effect/abstract/liquid_turf/proc/simulate_reagents_flat(flat_amount)
	return make_sample(get_reagent_amounts(flat_amount))

/obj/effect/abstract/liquid_turf/proc/make_sample(list/amounts)
	PRIVATE_PROC(TRUE)
	var/datum/reagents/sample = new(max(10000, get_volume()))
	sample.add_noreact_reagent_list(amounts)
	sample.chem_temp = get_temperature()
	if(amounts[/datum/reagent/blood])
		var/datum/reagent/blood/blood = sample.has_reagent(/datum/reagent/blood)
		if(blood)
			blood.color = get_blood_color()
	return sample

/obj/effect/abstract/liquid_turf/fire_act(temperature, volume)
	if(!fire_state && check_fire(TRUE))
		SSliquids.processing_fire[my_turf] = TRUE

/// BYOND applies the alpha from the RGBA value and preserves the displacement map.
/proc/liquid_water_tint(water_step, surface_class)
	// Steps are positive. Reserve the negative keys for chemical films over water.
	var/static/alist/palette = alist()
	var/key = surface_class == LIQUID_SURFACE_CLEAR ? water_step : -water_step
	var/tint = palette[key]
	if(!tint)
		tint = rgb_gradient(water_step, \
			1, "#43c2d708", 20, "#39b8d235", 50, "#2eb5d156", \
			80, "#1fafd36e", 100, "#22add27d", 125, "#21a8ce91", 160, "#1ba0c8a7", \
			185, "#199bc4b2", 215, "#1a98c1be", 265, "#128cb8cf", 315, "#0b80aedc", \
			365, "#0876a6e6", 445, "#05699af0", 505, "#036193f5", 580, "#03588afa")
		if(surface_class == LIQUID_SURFACE_CLEAR && water_step < 80)
			tint = rgb_gradient(water_step, 1, "#1b759001", 10, "#1c8eb009", 15, "#15718c13", 20, "#12627a21", 30, "#11647c3c", 32, "#11657d42", 50, "#0f617756", 80, "#0f62756e")
		else if(surface_class == LIQUID_SURFACE_CLEAR)
			// Scatter before absorption. Compensate for the light lost in the second pass.
			var/scatter = rgb_gradient(water_step, 80, "#0f6275", 125, "#105564", 160, "#12515e", 215, "#16515e", 315, "#20565d", 445, "#316463", 580, "#46746c")
			tint = "[scatter][copytext(tint, 8)]"
		palette[key] = tint
	return tint

/// Ease the tint on the client. Shallow waves also change strength before ankle depth.
/obj/effect/abstract/liquid_turf/proc/apply_water_tint(tint, step)
	if(!depth_step)
		color = tint
		var/target_alpha = alpha
		alpha = 0
		animate(src, alpha = target_alpha, time = LIQUID_STEP_INTERVAL * 0.65, easing = SINE_EASING, tag = "water_tint")
		return TRUE
	animate(src, color = tint, time = LIQUID_STEP_INTERVAL * 0.7, easing = SINE_EASING, tag = "water_tint")
	return min(step, depth_step) < 80 || waterline_pixels(step) != waterline_pixels(depth_step)

/**
 * Apply the tint to one tile or a pool. Only an overlay change requires a redraw.
 * A water-based slick uses the original multiply pass. Clear water preserves floor detail.
 */
/obj/effect/abstract/liquid_turf/proc/set_surface(datum/liquid_reagent_look/look, mixed_color, pool_alpha, water_step, redraw = TRUE)
	var/new_class = look.surface_class
	var/new_detail = look.surface_detail
	if(depth_step && surface_class == LIQUID_SURFACE_CLEAR && new_class != LIQUID_SURFACE_CLEAR && get_filter("water_front"))
		end_water_front()
	var/step = water_step || LIQUID_WATER_VOLUME_STEP(height * LIQUID_HEIGHT_DIVISOR)
	if(water_step)
		var/moved = FALSE
		var/blend = new_class == LIQUID_SURFACE_CLEAR ? BLEND_ADD : BLEND_MULTIPLY
		if(depth_step && blend != blend_mode)
			animate(src, tag = "water_tint")
			color = liquid_water_tint(water_step, new_class)
			moved = TRUE
		else if(depth_step != water_step)
			moved = apply_water_tint(liquid_water_tint(water_step, new_class), water_step)
		if(!moved && depth_step && surface_class == new_class && surface_detail == new_detail)
			// The caller also redraws the bands if the gameplay state changes.
			depth_step = water_step
			return FALSE
		blend_mode = blend
		line_color = null
	else
		if(blend_mode != initial(blend_mode))
			animate(src, tag = "water_tint")
			blend_mode = initial(blend_mode)
			water_edges = null
		// Set alpha after color because a color can supply its own alpha.
		color = mixed_color
		alpha = pool_alpha
		if(depth_step == step && line_color == look.color && surface_class == new_class && surface_detail == new_detail)
			return FALSE
		line_color = look.color
	depth_step = step
	surface_class = new_class
	surface_detail = new_detail
	if(redraw)
		update_icon(UPDATE_OVERLAYS)
	return TRUE

/// Pool members share one redraw pass. An isolated tile updates immediately.
/obj/effect/abstract/liquid_turf/proc/update_from_reagents(force_redraw = FALSE, check_edges = FALSE, units)
	if(my_turf.lgroup)
		my_turf.lgroup.mark_dirty()
		return
	if(isnull(units))
		units = get_volume()
	var/state_changed = calculate_height(FALSE, units / LIQUID_HEIGHT_DIVISOR)
	if(state_changed)
		// Entering another depth band can trigger turf signals.
		units = get_volume()
	var/datum/liquid_reagent_look/look = mix.look
	var/water_step = SSliquids.get_water_depth_step(look, units)
	var/pool_alpha = SSliquids.get_pool_alpha(liquid_state, look.opacity)
	if(set_surface(look, look.scaled_color, pool_alpha, water_step, FALSE) || state_changed || force_redraw || (check_edges && water_edges != water_blends()))
		update_icon(UPDATE_OVERLAYS)

/**
 * Sets the liquid's height from its volume, and its depth from that height.
 *
 * Arguments:
 * - redraw: FALSE leaves a changed depth for the caller to redraw.
 * - new_height: The live depth if the caller already sampled this tile.
 *
 * Returns:
 * - TRUE: The depth changed.
 */
/obj/effect/abstract/liquid_turf/proc/calculate_height(redraw = TRUE, new_height = get_depth())
	if(!immutable)
		var/was_full = height + my_turf.liquid_height >= LIQUID_HEIGHT_CONSIDER_FULL_TILE
		var/full = new_height + my_turf.liquid_height >= LIQUID_HEIGHT_CONSIDER_FULL_TILE
		if(was_full != full)
			SSliquids.invalidate_pressure(was_full)
			// Wake the pool above this column when it loses support.
			if(was_full && (open_sides & UP))
				var/turf/above = GET_TURF_ABOVE(my_turf)
				if(above?.lgroup)
					SSliquids.add_active_turf(above)
	set_height(new_height)
	var/new_state = liquid_state_for_height(new_height)
	if(new_state == liquid_state)
		return FALSE
	set_new_liquid_state(new_state, redraw)
	if(redraw && !immutable)
		alpha = SSliquids.get_pool_alpha(liquid_state, get_mix().look.opacity)
	return TRUE

/// Returns the LIQUID_STATE_* depth for a liquid height, fractions included, from a puddle up to a full tile.
/proc/liquid_state_for_height(state_height)
	if(state_height < LIQUID_ANKLES_LEVEL_HEIGHT)
		return LIQUID_STATE_PUDDLE
	if(state_height < LIQUID_WAIST_LEVEL_HEIGHT)
		return LIQUID_STATE_ANKLES
	if(state_height < LIQUID_SHOULDERS_LEVEL_HEIGHT)
		return LIQUID_STATE_WAIST
	if(state_height < LIQUID_FULLTILE_LEVEL_HEIGHT)
		return LIQUID_STATE_SHOULDERS
	return LIQUID_STATE_FULLTILE

/obj/effect/abstract/liquid_turf/proc/set_height(new_height)
	var/prev_height = height
	height = new_height
	if(abs(height - prev_height) > WATER_HEIGH_DIFFERENCE_DELTA_SPLASH)
		//Splash
		if(prob(WATER_HEIGH_DIFFERENCE_SOUND_CHANCE))
			var/sound_to_play = pick(list(
				'modular/modules/liquids/sound/effects/water_wade1.ogg',
				'modular/modules/liquids/sound/effects/water_wade2.ogg',
				'modular/modules/liquids/sound/effects/water_wade3.ogg',
				'modular/modules/liquids/sound/effects/water_wade4.ogg'
				))
			playsound(my_turf, sound_to_play, 60, 0)
		var/obj/splashy = new /obj/effect/temp_visual/liquid_splash(my_turf)
		// The mix itself: color carries the base art's class factor.
		splashy.color = get_mix().look.color
		// A newly wet tile can splash before its first tint is published.
		splashy.alpha = depth_step ? SSliquids.get_pool_alpha(liquid_state, get_mix().look.opacity) : (alpha || initial(alpha))

/obj/effect/abstract/liquid_turf/immutable/set_height(new_height)
	height = new_height

/obj/effect/abstract/liquid_turf/proc/movable_entered(datum/source, atom/movable/AM)
	SIGNAL_HANDLER
	var/turf/T = source
	if(isobserver(AM))
		return //ghosts, camera eyes, etc. don't make water splashy splashy
	// Puddles and shared oceans have no moving waterline to retint an existing drip.
	if((liquid_state < LIQUID_STATE_ANKLES || immutable) && isliving(AM))
		var/mob/living/wader = AM
		var/datum/status_effect/liquid_drips/drips = wader.has_status_effect(/datum/status_effect/liquid_drips)
		if(drips && wader.touching_liquid())
			drips.set_tint(get_mix().look)
	if(liquid_state >= LIQUID_STATE_ANKLES)
		if(prob(30))
			var/sound_to_play = pick(list(
				'modular/modules/liquids/sound/effects/water_wade1.ogg',
				'modular/modules/liquids/sound/effects/water_wade2.ogg',
				'modular/modules/liquids/sound/effects/water_wade3.ogg',
				'modular/modules/liquids/sound/effects/water_wade4.ogg'
				))
			playsound(T, sound_to_play, 50, 0)
		occupant_entered(T, AM)
	else if (isliving(AM))
		var/mob/living/L = AM
		if(prob(7) && !(L.movement_type & FLYING))
			L.slip(1 SECONDS, T, NO_SLIP_WHEN_WALKING, 2 SECONDS, TRUE)
	if(fire_state)
		AM.fire_act(get_fire_temperature(), 125)

/// A new object on a wet tile gets no Entered() call. Use the same contact rules for both paths.
/obj/effect/abstract/liquid_turf/proc/occupant_entered(turf/tile, atom/occupant)
	SIGNAL_HANDLER
	if(liquid_state < LIQUID_STATE_ANKLES)
		return
	if(isitem(occupant))
		var/obj/item/item = occupant
		item.enter_liquid(tile)
	else if(isliving(occupant) && occupant.loc == tile && (!immutable || iscarbon(occupant)))
		var/mob/living/wader = occupant
		// Moved() keeps the effect with its owner, even on dry land.
		if(!wader.has_status_effect(/datum/status_effect/water_affected))
			wader.apply_status_effect(/datum/status_effect/water_affected)
	else if(!immutable && (istype(occupant, /obj/structure/cable) || istype(occupant, /obj/machinery/power) || istype(occupant, /obj/machinery/door/airlock)))
		tile.refresh_liquid_power()

/obj/effect/abstract/liquid_turf/proc/mob_fall(datum/source, mob/M)
	SIGNAL_HANDLER
	var/turf/T = source
	if(liquid_state >= LIQUID_STATE_ANKLES && T.has_gravity(T))
		playsound(T, 'modular/modules/liquids/sound/effects/splash.ogg', 50, 0)
		if(iscarbon(M))
			var/mob/living/carbon/falling_carbon = M

			// No point in giving reagents to the deceased. It can cause some runtimes.
			if(falling_carbon.stat >= DEAD)
				return

			var/obj/item/clothing/mask/wear_mask = falling_carbon.get_item_by_slot(ITEM_SLOT_MASK)
			// The fall signal precedes the change in posture. At waist depth or above, head immersion
			// controls the breath timer and any liquid intake.
			var/protected = (wear_mask?.flags_cover & MASKCOVERSMOUTH) || falling_carbon.internal || falling_carbon.external
			if(liquid_state >= LIQUID_STATE_WAIST || protected || HAS_TRAIT(falling_carbon, TRAIT_NOBREATH) || HAS_TRAIT(falling_carbon, TRAIT_NODROWN))
				to_chat(falling_carbon, span_userdanger("You fall in the [reagents_to_text()]!"))
			else
				var/datum/reagents/tempr = take_reagents_flat(CHOKE_REAGENTS_INGEST_ON_FALL_AMOUNT)
				tempr.trans_to(falling_carbon, tempr.total_volume, methods = INGEST)
				qdel(tempr)
				falling_carbon.adjust_oxy_loss(5)
				//C.emote("cough")
				INVOKE_ASYNC(falling_carbon, TYPE_PROC_REF(/mob, emote), "cough")
				to_chat(falling_carbon, span_userdanger("You fall in and swallow some [reagents_to_text()]!"))
		else
			to_chat(M, span_userdanger("You fall in the [reagents_to_text()]!"))

/**
 * Hooks the liquid to its turf, draws it and queues its smoothing.
 *
 * Arguments:
 * - draw_later: TRUE when the caller fills the new liquid and draws it once at the end; FALSE draws it now, empty.
 */
/obj/effect/abstract/liquid_turf/Initialize(mapload, draw_later = FALSE, datum/liquid_mix/initial_mix, datum/source_owner, incoming)
	. = ..()
	if(!SSliquids)
		CRASH("Liquid Turf created with the liquids sybsystem not yet initialized!")
	// A transfer can yield between creating the tile and publishing its surface.
	// set_surface supplies the first alpha together with the tint.
	if(draw_later)
		alpha = 0
	if(!immutable)
		my_turf = loc
		mix = initial_mix
		my_turf.liquids = src
		if(source_owner)
			mix.extend(source_owner, src, incoming)
		read_sides(TRUE)
		watch_turf(my_turf)
		start_flow()
		my_turf.set_fuel_pool_under_liquid(TRUE)

		SEND_SIGNAL(my_turf, COMSIG_TURF_LIQUIDS_CREATION, src)

	if(!draw_later)
		update_icon(UPDATE_OVERLAYS)
	if(z)
		QUEUE_SMOOTH(src)
		QUEUE_SMOOTH_NEIGHBORS(src)

/obj/effect/abstract/liquid_turf/proc/watch_turf(turf/tile)
	RegisterSignal(tile, COMSIG_ATOM_ENTERED, PROC_REF(movable_entered))
	RegisterSignal(tile, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON, PROC_REF(occupant_entered))
	RegisterSignal(tile, COMSIG_TURF_MOB_FALL, PROC_REF(mob_fall))
	RegisterSignal(tile, COMSIG_TURF_CALCULATED_ADJACENT_ATMOS, PROC_REF(adjacency_changed))
	if(!immutable)
		RegisterSignal(tile, COMSIG_ATOM_EXAMINE, PROC_REF(examine_turf))

/obj/effect/abstract/liquid_turf/proc/unwatch_turf(turf/tile)
	var/static/list/signals = list(
		COMSIG_ATOM_ENTERED,
		COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON,
		COMSIG_TURF_MOB_FALL,
		COMSIG_TURF_CALCULATED_ADJACENT_ATMOS,
		COMSIG_ATOM_EXAMINE,
	)
	UnregisterSignal(tile, signals)

/// Release the old location before this finite effect moves or disappears.
/obj/effect/abstract/liquid_turf/proc/clear_turf()
	my_turf.liquids = null
	my_turf.liquids_change(0)
	my_turf.set_fuel_pool_under_liquid(FALSE)
	if(fire_state)
		SSliquids.release_fire_light(src)

/obj/effect/abstract/liquid_turf/Destroy(force)
	if(force && !immutable)
		if(get_filter("water_front"))
			end_water_front()
		if(!isnull(refraction_offset))
			set_refraction_offset(null)
		unwatch_turf(my_turf)
		if(my_turf.lgroup && my_turf.liquids == src)
			my_turf.lgroup.remove_from_group(my_turf, discard = TRUE)
		forget_flow()
		end_flow()
		if(mix?.holders)
			mix.queue_disconnect()
			mix.separate(src)
		QDEL_NULL(mix)
		if(SSliquids.processing_fire[my_turf])
			SSliquids.processing_fire -= my_turf
		clear_fire_visuals()
		// The loss of this tile can expose a new shore.
		SSliquids.add_active_turf(my_turf)
		clear_turf()
		my_turf = null
		QUEUE_SMOOTH_NEIGHBORS(src)
	else if(!force)
		return QDEL_HINT_LETMELIVE
	return ..()

/obj/effect/abstract/liquid_turf/immutable/Destroy(force)
	if(force)
		stack_trace("Something tried to hard destroy an immutable liquid.")
	return ..()

//Exposes my turf with simulated reagents
/obj/effect/abstract/liquid_turf/proc/ExposeMyTurf()
	var/datum/reagents/tempr = simulate_reagents_threshold(LIQUID_REAGENT_THRESHOLD_TURF_EXPOSURE)
	if(tempr.total_volume > 0)
		tempr.expose(my_turf, TOUCH, tempr.total_volume)
	qdel(tempr)

/obj/effect/abstract/liquid_turf/proc/ChangeToNewTurf(turf/NewT)
	if(NewT.liquids)
		stack_trace("Liquids tried to change to a new turf, that already had liquids on it!")

	unwatch_turf(my_turf)
	if(SSliquids.active_turfs[my_turf])
		SSliquids.active_turfs -= my_turf
		SSliquids.active_turfs[NewT] = TRUE
	if(SSliquids.processing_fire[my_turf])
		SSliquids.processing_fire -= my_turf
		SSliquids.processing_fire[NewT] = TRUE
	forget_flow()
	clear_turf()
	my_turf = NewT
	NewT.liquids = src
	flow_revision++
	get_mix().queue_disconnect()
	read_sides(TRUE)
	SSliquids.add_active_turf(NewT)
	NewT.liquids_change(liquid_state)
	NewT.set_fuel_pool_under_liquid(TRUE)
	loc = NewT
	if(depth_step)
		update_icon(UPDATE_OVERLAYS)
	if(fire_state)
		SSliquids.mark_fire_block(my_turf)
	watch_turf(my_turf)

/// Connections can change outside air_update_turf(), even on the far side of a door that closes.
/obj/effect/abstract/liquid_turf/proc/adjacency_changed(turf/tile)
	SIGNAL_HANDLER
	if(!immutable)
		read_sides()
		tile.refresh_liquid_power()
		tile.lgroup?.queue_cut(tile)
		// A new pane behind a second seal can leave all open sides unchanged.
		if(tile.lgroup && (open_sides & ALL_CARDINALS) != ALL_CARDINALS)
			if(tile.lgroup.pressure && !SSliquids.pressure_dirty)
				SSliquids.collect_pressure_windows(tile, SSliquids.pressure_windows)
			if(SSliquids.pressure_scan?.reached[tile.lgroup])
				SSliquids.collect_pressure_windows(tile, SSliquids.pressure_scan.windows)
	SSliquids.add_active_turf(tile)

/**
 * Handles COMSIG_ATOM_EXAMINE for the turf.
 *
 * Adds reagent info to examine text.
 * Arguments:
 * * source - the turf we're peekin at
 * * examiner - the user
 * * examine_text - the examine list
 *  */
/obj/effect/abstract/liquid_turf/proc/examine_turf(turf/source, mob/examiner, list/examine_list)
	SIGNAL_HANDLER

	var/list/amounts = get_reagent_amounts()
	// This should always have reagents if this effect object exists, but as a sanity check...
	if(!length(amounts))
		return

	var/liquid_state_template = liquid_state_messages["[liquid_state]"]

	if(examiner.can_see_reagents())
		if(length(amounts) == 1)
			// Single reagent text.
			var/datum/reagent/reagent_type = amounts[1]
			var/reagent_name = initial(reagent_type.name)
			var/volume = round(amounts[reagent_type], 0.01)

			examine_list += span_notice("There is [replacetext(liquid_state_template, "$", "[volume] units of [reagent_name]")] here.")
		else
			// Show each individual reagent
			examine_list += "There is [replacetext(liquid_state_template, "$", "the following")] here:"

			for(var/datum/reagent/reagent_type as anything in amounts)
				var/reagent_name = initial(reagent_type.name)
				var/volume = round(amounts[reagent_type], 0.01)
				examine_list += "&bull; [volume] units of [reagent_name]"

		examine_list += span_notice("The solution has a temperature of [get_temperature()]K.[EXAMINE_SECTION_BREAK]")
		return

	// Otherwise, just show the total volume
	examine_list += span_notice("There is [replacetext(liquid_state_template, "$", "liquid")] here.[EXAMINE_SECTION_BREAK]")

/**
 * Creates a string of the reagents that make up this liquid.
 *
 * Puts the reagent(s) that make up the liquid into string form e.g. "plasma" or "plasma and water", or 'plasma, milk, and water' depending on how many reagents there are.
 *
 * Returns the reagents list string or a generic "liquid" if there are no reagents somehow
 *  */
/obj/effect/abstract/liquid_turf/proc/reagents_to_text()
	var/names = type_english_list(get_reagent_amounts(), nothing_text = "liquid", final_comma_text = ",")
	return LOWER_TEXT(names)

/obj/effect/temp_visual/liquid_splash
	icon = 'modular/modules/liquids/icons/obj/effects/splash.dmi'
	icon_state = "splash"
	layer = FLY_LAYER
	randomdir = FALSE

/obj/effect/temp_visual/liquid_splash/wave
	duration = 0.8 SECONDS

/obj/effect/temp_visual/liquid_splash/wave/Initialize(mapload, sheet, strength, direction)
	icon = sheet
	icon_state = "splash[strength]"
	setDir(direction)
	. = ..()
	flick(icon_state, src)

/// A thin lip stays visible even on a film too shallow to throw spray.
/obj/effect/abstract/water_crest
	icon = LIQUID_WATER_DMI
	plane = FLOOR_PLANE
	layer = TOPDOWN_WATER_LEVEL_LAYER
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	appearance_flags = RESET_COLOR | RESET_ALPHA
	blend_mode = BLEND_ADD
	blocks_emissive = EMISSIVE_BLOCK_NONE
	vis_flags = NONE

/// One piece of a burning tile's fire in the liquid's vis_contents: the flames, their emissive copy or the smoke.
/obj/effect/abstract/liquid_fire
	name = "liquid fire"
	icon = LIQUID_FIRE_DMI
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = BELOW_MOB_LAYER
	appearance_flags = RESET_COLOR | RESET_ALPHA
	// An effect's generic blocker would black out the fire's own glow.
	blocks_emissive = EMISSIVE_BLOCK_NONE
	pixel_w = LIQUID_FIRE_PIXEL_OFFSET
	pixel_z = LIQUID_FIRE_PIXEL_OFFSET
	/// The world.time this holder last went back to an SSliquids pool. It isn't taken again in that tick.
	var/released_at

/obj/effect/abstract/liquid_turf/immutable
	immutable = TRUE
	/// Absolute water level. The sample volume in the shared mixture does not determine this value.
	var/default_level = 60
	var/list/starting_mixture = list(/datum/reagent/water = 600)
	var/starting_temp = T20C

/// Shared ocean effects use one reference per turf.
/obj/effect/abstract/liquid_turf/proc/add_turf(turf/T)
	T.lgroup?.remove_from_group(T)
	T.liquids = src
	T.liquids_change(liquid_state)
	T.vis_contents += src
	SSliquids.add_active_turf(T)
	refresh_shore(T)
	watch_turf(T)

/obj/effect/abstract/liquid_turf/proc/remove_turf(turf/T)
	T.liquids = null
	refresh_shore(T)
	T.liquids_change(0)
	T.vis_contents -= src
	unwatch_turf(T)
	SSliquids.add_active_turf(T)

/obj/effect/abstract/liquid_turf/immutable/ocean
	smoothing_flags = NONE
	icon_state = "ocean"
	base_icon_state = "ocean"
	layer = FLY_LAYER
	plane = ABOVE_GAME_PLANE
	starting_temp = T20C-150
	no_effects = TRUE
	vis_flags = NONE

/obj/effect/abstract/liquid_turf/immutable/ocean/warm
	starting_temp = T20C+20

/obj/effect/abstract/liquid_turf/immutable/Initialize(mapload, plane_offset)
	// Only mapload goes up: the parent's second argument is draw_later.
	. = ..(mapload)
	SET_PLANE_W_SCALAR(src, initial(plane), plane_offset)
	mix = new
	mix.blend_in(starting_mixture, starting_temp)
	calculate_height()
	color = mix.look.color
	// Set alpha last. Ocean art uses the alpha of the reagent colors.
	var/alpha_volume = 0
	for(var/reagent_type, volume in starting_mixture)
		var/datum/reagent/reagent_path = reagent_type
		var/list/channels = rgb2num(initial(reagent_path.color))
		alpha_volume += (length(channels) > 3 ? channels[4] : 255) * volume
	alpha = round(alpha_volume / mix.volume, 1)

#undef LIQUID_SURFACES_DMI
#undef LIQUID_FIRE_DMI
#undef LIQUID_MASKS_DMI
#undef LIQUID_WATER_DMI
#undef WATER_REFLECTION_RANGE
