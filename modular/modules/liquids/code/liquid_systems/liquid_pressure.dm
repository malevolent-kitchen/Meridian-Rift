/// Only wet finite shores transmit pressure. A stable pool acts as one node even across an active rim.
/datum/controller/subsystem/liquids
	/// Each wet shore maps to the greatest excess head at an open side.
	var/list/high_shores = list()
	var/list/pressurized_pools = list()
	/// A full front transmits head across an active rim. It also supplies pressure on the opposite face
	/// of a pane.
	var/list/pressurized_fronts
	var/pressure_dirty = FALSE
	var/pressure_revision = 0
	var/datum/liquid_pressure_scan/pressure_scan

/datum/controller/subsystem/liquids/proc/invalidate_pressure(cut = FALSE)
	if(!length(high_shores) && !length(pressurized_pools) && !length(pressurized_fronts) && !length(pressure_windows) && !pressure_scan)
		return
	if(cut)
		pressure_revision++
	pressure_dirty = TRUE
	pressure_scan = null

/// A change to a shared ocean can affect the source even if the air paths stay the same.
/obj/effect/abstract/liquid_turf/proc/refresh_shore(turf/tile)
	for(var/turf/next as anything in tile.atmos_adjacent_turfs)
		if(next.liquids && !next.liquids.immutable && IS_LIQUID_SIDE(tile, next))
			next.liquids.read_sides()
			if(next.liquids.out_flux)
				next.liquids.out_flux -= tile
			SSliquids.add_active_turf(next)

/datum/liquid_group
	var/pressure = 0
	var/pressure_immutable = FALSE
	/// Members with a closed face, an open edge outside the pool or a shaft above.
	var/list/borders = list()

/datum/liquid_group/proc/track_border(turf/tile)
	if((tile.liquids.open_sides & ALL_CARDINALS) != ALL_CARDINALS || (tile.liquids.open_sides & UP))
		borders[tile] = TRUE
		return
	for(var/turf/next as anything in tile.atmos_adjacent_turfs)
		if(next.lgroup != src && IS_LIQUID_SIDE(tile, next))
			borders[tile] = TRUE
			return
	borders -= tile

/// A full front transmits head and stores none. Follow horizontal edges only. Each queue entry holds a
/// pool or one front. After a pause, resume at the next edge. A stronger path can replace a weaker one.
/datum/liquid_pressure_scan
	var/list/pending = list()
	var/list/fronts = list()
	var/list/reached = list()
	var/list/windows = list()
	var/source_index = 1
	var/previous_index = 1
	var/datum/liquid_group/current
	var/border_index
	var/strength

/datum/liquid_pressure_scan/proc/reach(turf/tile, incoming)
	var/datum/liquid_group/pool = tile.lgroup
	var/datum/node = pool || tile
	var/list/seen = pool ? reached : fronts
	if(seen[node] >= incoming || !tile.liquids || tile.liquids.immutable || pool?.split)
		return
	var/head = pool ? pool.get_level() : tile.liquids.get_head()
	if(head < LIQUID_HEIGHT_CONSIDER_FULL_TILE || (pool && !pool.units_at(tile)))
		return
	seen[node] = incoming
	pending[node] = incoming

/datum/liquid_pressure_scan/proc/advance()
	var/list/shores = SSliquids.high_shores
	if(source_index <= length(shores))
		var/turf/source = shores[source_index++]
		reach(source, shores[source])
		return FALSE
	var/turf/tile
	if(!current)
		if(length(pending))
			var/datum/node = pending[length(pending)]
			strength = pending[node]
			pending.len--
			if(isturf(node))
				tile = node
			else
				current = node
		else
			// After the search, wake the borders of pools that lost sea pressure and pools that gained
			// it. Either operation can pause.
			if(previous_index > length(SSliquids.pressurized_pools))
				return TRUE
			current = SSliquids.pressurized_pools[previous_index++]
			if(reached[current])
				current = null
				return FALSE
			strength = 0
		if(current)
			border_index = length(current.borders)
	if(current)
		if(!border_index)
			current = null
			return FALSE
		tile = current.borders[border_index--]
		// Add edges to the queue during the search. Each edge waits for the complete result, even after a
		// pause.
		if(current.pressure != strength)
			SSliquids.add_active_turf(tile)
		if(!strength || !current.units_at(tile))
			return FALSE
		if((tile.liquids.open_sides & ALL_CARDINALS) != ALL_CARDINALS)
			SSliquids.collect_pressure_windows(tile, windows)
	for(var/turf/next as anything in tile.atmos_adjacent_turfs)
		if((!current || next.lgroup != current) && IS_LIQUID_SIDE(tile, next))
			reach(next, strength)
	return FALSE

/// Repeat the search only after a surface or connection changes. Keep the last complete result during a
/// pause. A cut cancels any pending rise.
/datum/controller/subsystem/liquids/proc/run_pressure(tick_checked = FALSE, budget = INFINITY)
	if(!pressure_dirty)
		return TRUE
	if(!pressure_scan)
		pressure_scan = new
	while(!pressure_scan.advance())
		if(--budget <= 0 || (tick_checked && MC_TICK_CHECK))
			return FALSE
	var/list/reached = pressure_scan.reached
	for(var/datum/liquid_group/pool as anything in pressurized_pools)
		if(!reached[pool])
			pool.pressure = 0
			pool.pressure_immutable = FALSE
	for(var/datum/liquid_group/pool, strength in reached)
		pool.pressure = strength
		pool.pressure_immutable = TRUE
	pressurized_pools = reached
	pressurized_fronts = pressure_scan.fronts
	pressure_windows = pressure_scan.windows
	pressure_scan = null
	pressure_dirty = FALSE
	return TRUE
