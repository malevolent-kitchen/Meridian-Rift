/// Signed volume through one pool tile. Opposite transfers at one outlet cancel before the solver
/// calculates the range of the current.
/datum/liquid_group
	var/list/openings
	var/funnel_countdown

/datum/liquid_group/proc/record_opening(turf/tile, units)
	if(!openings)
		openings = list()
		funnel_countdown = LIQUID_FUNNEL_INTERVAL
		SSliquids.funnel_pools[src] = TRUE
	openings[tile] += units

/// Average several steps, then divide the flow across each wider section. A current can travel farther in
/// a narrow corridor than in a room.
/datum/liquid_funnel
	var/flow_per_second
	var/list/ring = list()
	var/list/next_ring
	var/index = 1
	var/list/seen = list()
	var/rings_left = LIQUID_FUNNEL_MAX_RINGS
	var/tiles_left = LIQUID_FUNNEL_MAX_TILES

/datum/liquid_funnel/New(turf/opening, flow_per_second)
	src.flow_per_second = flow_per_second
	ring[opening] = opening.liquids
	seen[opening] = opening.liquids

/// Keep the expected effect at each location. If the first tile splits a corridor, follow the pool on
/// each side.
/datum/liquid_funnel/proc/advance_ring(limit = INFINITY)
	// Measure the full cross section once, even if this tick can process only part of it.
	if(index == 1)
		if(!length(ring) || !rings_left || length(ring) > tiles_left || flow_per_second < length(ring) * LIQUID_FLOW_SLOW_ON)
			return TRUE
		next_ring = list()
	while(index <= length(ring))
		if(limit-- <= 0)
			return FALSE
		var/turf/tile = ring[index++]
		var/obj/effect/abstract/liquid_turf/liquid = ring[tile]
		var/datum/liquid_group/pool = tile.lgroup
		if(!pool || tile.liquids != liquid || !pool.units_at(tile))
			continue
		var/obj/effect/abstract/liquid_turf/parent = seen[tile]
		if(parent != liquid && (QDELETED(parent) || !tile.atmos_adjacent_turfs?[parent.my_turf]))
			continue
		for(var/turf/next as anything in tile.atmos_adjacent_turfs)
			if(next.lgroup == pool && !seen[next] && IS_LIQUID_SIDE(tile, next))
				seen[next] = liquid
				next_ring[next] = next.liquids
		pool.remove_from_group(tile)
		liquid.hold_steps = LIQUID_FUNNEL_HOLD_STEPS
		// The effect left the pool after publication. The next pool repaint excludes it.
		liquid.update_from_reagents()
		tiles_left--
	ring = next_ring
	next_ring = null
	index = 1
	rings_left--
	return !length(ring)

/datum/liquid_flow_step
	var/list/funnel_pools
	var/datum/liquid_group/funnel_pool
	var/list/openings
	var/datum/liquid_funnel/funnel

/// Remove each sample once at the end of its interval. New changes during a pause start the next
/// interval.
/datum/liquid_flow_step/proc/run_funnels(limit)
	while(length(funnel_pools) || length(openings) || funnel)
		if(limit <= 0)
			return FALSE
		if(funnel)
			var/visits = min(limit, length(funnel.ring) - funnel.index + 1)
			if(funnel.advance_ring(visits))
				funnel = null
			limit -= visits
			continue
		limit--
		if(length(openings))
			var/turf/tile = openings[length(openings)]
			var/rate = abs(openings[tile]) / (LIQUID_FUNNEL_INTERVAL * LIQUID_STEP_SECONDS)
			openings.len--
			if(rate >= LIQUID_FLOW_SLOW_ON && tile.lgroup == funnel_pool)
				funnel = new(tile, rate)
			continue
		funnel_pool = funnel_pools[length(funnel_pools)]
		funnel_pools.len--
		if(!SSliquids.funnel_pools[funnel_pool] || funnel_pool.split || (region && !(funnel_pool.members[1] in region)))
			continue
		if(--funnel_pool.funnel_countdown)
			continue
		SSliquids.funnel_pools -= funnel_pool
		openings = funnel_pool.openings
		funnel_pool.openings = null
	return TRUE
