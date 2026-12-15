/// All members at one elevation share a local volume and appearance.
/datum/liquid_floor
	var/elevation
	var/list/tiles = list()
	var/units = 0
	var/drawn_units
	var/datum/liquid_reagent_look/look
	var/state
	var/water_step = 0
	var/tint
	var/pool_alpha
	var/list/repaint
	/// A visible slice can accept a new tint in one pass over its effects.
	var/shade_only = FALSE

/// A pool has one surface and one mixture across all floor heights.
/datum/liquid_group
	/// Each turf maps to a floor by its previous elevation. A table can move before this lookup.
	var/list/members = list()
	var/alist/floors = alist()
	var/list/sorted_floors = list()
	var/datum/liquid_mix/mix
	var/color
	var/dirty = FALSE
	/// Null from the last edit until the first request for the new surface.
	var/level
	var/datum/liquid_split/split
	/// A change to the footprint cancels earlier offers.
	var/revision = 0

/datum/liquid_group/New()
	SSliquids.pool_count++
	color = "#[random_short_color()]"

/datum/liquid_group/proc/mark_dirty()
	level = null
	// The last shore can disappear while a pressure scan visits old borders.
	if(length(SSliquids.high_shores) || SSliquids.pressure_scan)
		SSliquids.invalidate_pressure()
	if(!dirty)
		dirty = TRUE
		SSliquids.active_groups[src] = TRUE

/// Use the physical surface for equilibrium and pressure, independent of the head at an outlet.
/datum/liquid_group/proc/get_level()
	if(isnull(level))
		solve_level()
	return level

/datum/liquid_group/proc/get_stock()
	RETURN_TYPE(/datum/liquid_stock)
	return mix.holders?[src] || mix

/datum/liquid_group/proc/isolate()
	if(mix?.holders)
		mix.separate(src)

/// Fill the lowest floor first. At each ledge, raise only the wet area. Keep the volume in reagent units
/// until the final division.
/datum/liquid_group/proc/solve_level()
	var/count = 0
	var/datum/liquid_stock/stock = mix.holders?[src] || mix
	var/remaining = stock.volume
	var/base = 0
	for(var/datum/liquid_floor/bucket as anything in sorted_floors)
		var/cost = (bucket.elevation - base) * LIQUID_HEIGHT_DIVISOR * count
		if(remaining <= cost && count)
			break
		remaining -= cost
		base = bucket.elevation
		count += length(bucket.tiles)
	var/extra = remaining / count
	level = base + extra / LIQUID_HEIGHT_DIVISOR
	for(var/datum/liquid_floor/bucket as anything in sorted_floors)
		bucket.units = max(0, extra + (base - bucket.elevation) * LIQUID_HEIGHT_DIVISOR)

/datum/liquid_group/proc/units_at(turf/tile)
	if(length(sorted_floors) == 1)
		var/datum/liquid_stock/stock = mix.holders?[src] || mix
		return stock.volume / length(members)
	if(isnull(level))
		solve_level()
	var/datum/liquid_floor/bucket = members[tile]
	return bucket.units

/datum/liquid_group/proc/floor_at(elevation)
	RETURN_TYPE(/datum/liquid_floor)
	var/datum/liquid_floor/bucket = floors[elevation]
	if(!bucket)
		bucket = new
		bucket.elevation = elevation
		floors[bucket.elevation] = bucket
		var/index = 1
		for(var/datum/liquid_floor/existing as anything in sorted_floors)
			if(existing.elevation > bucket.elevation)
				break
			index++
		sorted_floors.Insert(index, bucket)
	return bucket

/datum/liquid_group/proc/remove_floor(datum/liquid_floor/bucket)
	floors -= bucket.elevation
	sorted_floors -= bucket
	SSliquids.repaint_queue -= bucket

/datum/liquid_group/proc/insert_member(turf/tile)
	revision++
	var/datum/liquid_floor/bucket = floor_at(tile.liquid_height)
	bucket.tiles[tile] = TRUE
	bucket.drawn_units = null
	members[tile] = bucket
	tile.lgroup = src
	track_border(tile)

/datum/liquid_group/proc/unlink_member(turf/tile)
	revision++
	var/datum/liquid_floor/bucket = members[tile]
	bucket.tiles -= tile
	if(!length(bucket.tiles))
		remove_floor(bucket)
	members -= tile
	borders -= tile
	for(var/turf/next as anything in tile.atmos_adjacent_turfs)
		if(next.lgroup == src)
			borders[next] = TRUE
	if(openings)
		openings -= tile
	tile.lgroup = null

/// A front and a pool transfer their stock to the same owner when they join this pool.
/datum/liquid_group/proc/absorb(datum/owner, datum/liquid_mix/incoming)
	if(!mix)
		mix = incoming
	else if(mix.holders || incoming.holders)
		mix = mix.connect(src, owner, incoming)
	else
		mix.merge_from(incoming)
		return
	mix.fold(owner, src)

/datum/liquid_group/proc/add_to_group(turf/tile)
	var/obj/effect/abstract/liquid_turf/liquid = tile.liquids
	absorb(liquid, liquid.mix)
	liquid.mix = null
	liquid.end_flow()
	insert_member(tile)
	mark_dirty()

/// A table displaces water into the rest of the pool. An isolated spill stays on its tile.
/datum/liquid_group/proc/floor_changed(turf/tile)
	if(length(members) == 1)
		remove_from_group(tile)
		return
	unlink_member(tile)
	insert_member(tile)
	mark_dirty()
	if(!units_at(tile))
		qdel(tile.liquids, TRUE)

/// A tile that moves takes its share. A tile that disappears releases that share once.
/datum/liquid_group/proc/remove_from_group(turf/tile, discard = FALSE)
	var/units = units_at(tile)
	unlink_member(tile)
	if(discard)
		mix.queue_disconnect()
		isolate()
		mix.remove_volume(units)
	else
		var/obj/effect/abstract/liquid_turf/liquid = tile.liquids
		if(length(members))
			if(mix.holders)
				mix.extend(src, liquid, units)
				liquid.mix = mix
			else
				liquid.mix = mix.copy_for(units)
		else
			liquid.mix = mix
			mix.fold(src, liquid)
			mix = null
		liquid.start_flow()
	if(!length(members))
		qdel(src)
		return
	mark_dirty()
	queue_cut(tile)

/// Move the entire connected section. Change only the owner and floor references on each tile. A split or
/// merge creates no new air path.
/datum/liquid_group/proc/adopt_floor(list/tiles, elevation)
	revision++
	var/datum/liquid_floor/bucket = floor_at(elevation)
	bucket.drawn_units = null
	bucket.tiles += tiles
	for(var/turf/member as anything in tiles)
		members[member] = bucket
		member.lgroup = src

/// Move only the smaller set of members. Old floor snapshots must no longer redraw them.
/datum/liquid_group/proc/merge_group(datum/liquid_group/other)
	if(length(members) < length(other.members))
		return other.merge_group(src)
	absorb(other, other.mix)
	other.mix = null
	for(var/datum/liquid_floor/bucket as anything in other.sorted_floors)
		adopt_floor(bucket.tiles, bucket.elevation)
	borders += other.borders
	for(var/turf/tile, units in other.openings)
		record_opening(tile, units)
	other.members.Cut()
	qdel(other)
	mark_dirty()

/// Remove all effects together when no share remains.
/datum/liquid_group/proc/dry_out()
	isolate()
	for(var/turf/member as anything in members)
		member.lgroup = null
		qdel(member.liquids, TRUE)
	members.Cut()
	qdel(src)

/datum/liquid_group/Destroy()
	SSliquids.pool_count--
	isolate()
	SSliquids.active_groups -= src
	SSliquids.funnel_pools -= src
	SSliquids.evaporation_pools -= src
	SSliquids.split_groups -= src
	SSliquids.pressurized_pools -= src
	SSliquids.invalidate_pressure(TRUE)
	borders.Cut()
	split = null
	for(var/datum/liquid_floor/bucket as anything in sorted_floors)
		SSliquids.repaint_queue -= bucket
	// After explicit cleanup, the wet effects can still hold liquid independently.
	if(length(members))
		solve_level()
		var/remaining = length(members)
		for(var/turf/member as anything in members)
			var/datum/liquid_floor/bucket = members[member]
			var/units = bucket.units
			member.lgroup = null
			if(--remaining)
				member.liquids.mix = mix.copy_for(units)
			else
				member.liquids.mix = mix
				mix = null
			member.liquids.start_flow()
		members.Cut()
	floors.Cut()
	sorted_floors.Cut()
	QDEL_NULL(mix)
	return ..()

/// A cut can leave four branches. Compare two seeds at a time. Each search advances one tile per turn
/// until the paths meet or the smaller search ends.
/datum/liquid_split
	var/list/seeds = list()
	var/list/first
	var/list/second
	var/index

/datum/liquid_group/proc/queue_cut(turf/tile)
	var/list/sides = list()
	if(tile.lgroup == src)
		sides[tile] = TRUE
	for(var/direction in GLOB.cardinals)
		var/turf/side = get_step(tile, direction)
		if(side?.lgroup == src && (tile.lgroup != src || !tile.atmos_adjacent_turfs?[side]))
			sides[side] = TRUE
	if(!split)
		if(length(sides) < 2)
			return
		split = new
		SSliquids.split_groups[src] = TRUE
	else
		// Old paths can disappear. Examine each unresolved endpoint again.
		split.first = null
		split.second = null
		split.seeds -= tile
	for(var/turf/side as anything in sides)
		split.seeds[side] = TRUE
	// Resolve small cuts in the signal handler. SSliquids resumes long searches.
	resolve_split(8)

/datum/liquid_split/proc/grow(list/seen, list/opposite)
	var/turf/current = seen[index]
	for(var/turf/next as anything in current.atmos_adjacent_turfs)
		if(next.lgroup != current.lgroup || seen[next] || !IS_LIQUID_SIDE(current, next))
			continue
		if(opposite[next])
			return TRUE
		seen[next] = TRUE
	return FALSE

/// Resolve pending cuts before a pour, a scoop or a fire changes the pool. The change must stay on this
/// side of a closed door.
/datum/liquid_group/proc/resolve_split(budget = INFINITY)
	while(length(split.seeds) > 1)
		if(!split.first)
			split.first = list()
			split.second = list()
			split.first[split.seeds[1]] = TRUE
			split.second[split.seeds[2]] = TRUE
			split.index = 1

		if(split.grow(split.first, split.second) || split.grow(split.second, split.first))
			split.seeds -= split.seeds[2]
			split.first = null
		else
			split.index++
			if(split.index > min(length(split.first), length(split.second)))
				var/list/component = split.index > length(split.first) ? split.first : split.second
				split_off(component)
				split.first = null
		if(--budget <= 0 && length(split.seeds) > 1)
			return FALSE
	split = null
	SSliquids.split_groups -= src
	// A pressure pass can skip this pool during a pause. Repeat the pass even if another path keeps all
	// members together.
	SSliquids.invalidate_pressure()
	return TRUE

/// Move one complete section in a single operation. Use the same local shares for both totals.
/datum/liquid_group/proc/split_off(list/component)
	mix.queue_disconnect()
	isolate()
	if(isnull(level))
		solve_level()
	var/datum/liquid_group/piece = new
	var/whole = 0
	var/carry = 0
	revision++
	split.seeds -= component
	piece.borders = component & borders
	borders -= component
	members -= component
	if(openings)
		for(var/turf/opening as anything in openings & component)
			piece.record_opening(opening, openings[opening])
		openings -= component

	// No open edge joins the two sections after a cut. Each shore stays with its section. No new search
	// is necessary.
	var/flat = length(sorted_floors) == 1
	for(var/datum/liquid_floor/bucket as anything in sorted_floors.Copy())
		var/list/moved = flat ? component : (component & bucket.tiles)
		if(!length(moved))
			continue
		var/integer = round(bucket.units)
		whole += integer * length(moved)
		carry += (bucket.units - integer) * length(moved)
		piece.adopt_floor(moved, bucket.elevation)
		bucket.tiles -= moved
		if(!length(bucket.tiles))
			remove_floor(bucket)
	piece.mix = mix.copy_for(whole, carry)
	if(SSliquids.evaporation_pools[src])
		SSliquids.evaporation_pools[piece] = TRUE
	piece.mark_dirty()
	mark_dirty()

/// A pool can evaporate only if its deepest tile is a puddle.
/datum/liquid_group/proc/is_puddle()
	if(isnull(level))
		solve_level()
	var/datum/liquid_floor/lowest = sorted_floors[1]
	return lowest.units < LIQUID_ANKLES_LEVEL_HEIGHT * LIQUID_HEIGHT_DIVISOR

/// A manual share completes the same work as several subsystem ticks.
/datum/liquid_group/proc/share(deferred = FALSE)
	dirty = FALSE
	SSliquids.active_groups -= src
	if(isnull(level))
		solve_level()
	if(mix.evaporating_share && is_puddle())
		SSliquids.evaporation_pools[src] = TRUE
	else
		SSliquids.evaporation_pools -= src

	var/datum/liquid_reagent_look/look = mix.look
	var/tint = SSliquids.liquid_debug_colors ? color : look?.scaled_color
	for(var/datum/liquid_floor/bucket as anything in sorted_floors)
		var/same_look = !isnull(bucket.drawn_units) && bucket.look == look && bucket.tint == tint
		if(same_look && bucket.drawn_units == bucket.units)
			continue
		bucket.shade_only = FALSE
		if(bucket.units > 0)
			var/state = liquid_state_for_height(bucket.units / LIQUID_HEIGHT_DIVISOR)
			var/step = !SSliquids.liquid_debug_colors && look.water_base ? SSliquids.get_water_depth_step(state, bucket.units) : 0
			bucket.shade_only = step && bucket.water_step && state == bucket.state && same_look && !bucket.repaint
			// A surface that falls below the ceiling cannot wet a new shore or restart a fall. Keep the
			// exact level without a full floor update at each step.
			if(same_look && bucket.shade_only && step == bucket.water_step && step < LIQUID_WATER_MAX_STEP && bucket.units < bucket.drawn_units)
				if(bucket.drawn_units < (LIQUID_HEIGHT_CONSIDER_FULL_TILE - bucket.elevation) * LIQUID_HEIGHT_DIVISOR)
					bucket.drawn_units = bucket.units
					continue
			bucket.state = state
			bucket.pool_alpha = SSliquids.get_pool_alpha(state, look.opacity)
			bucket.water_step = step
		bucket.drawn_units = bucket.units
		bucket.look = look
		bucket.tint = tint
		bucket.repaint = bucket.tiles.Copy()
		SSliquids.repaint_queue[bucket] = src
	if(!deferred)
		SSliquids.run_pool_jobs()
