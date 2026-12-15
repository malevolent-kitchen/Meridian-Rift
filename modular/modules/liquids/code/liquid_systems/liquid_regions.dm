/// Map spawners and admin verbs reject regions above this size before any pool changes.
#define LIQUID_REGION_LIMIT 512

/// Without a level, follow wet tiles only. A floor at or above the target level blocks the flood.
/datum/controller/subsystem/liquids/proc/region_tile(turf/tile, level)
	if(!isopenturf(tile) || is_space_or_openspace(tile) || tile.blocks_air || tile.liquids?.immutable)
		return FALSE
	return isnull(level) ? !!tile.liquids : tile.liquid_height < level

/datum/controller/subsystem/liquids/proc/liquid_region(turf/seed, level, max_tiles)
	if(max_tiles < 1 || !region_tile(seed, level))
		return
	var/list/tiles = list()
	var/list/pools = list()
	tiles[seed] = TRUE
	var/index = 1
	while(index <= length(tiles))
		var/turf/tile = tiles[index++]
		if(tile.lgroup)
			pools[tile.lgroup]++
		for(var/turf/next as anything in tile.atmos_adjacent_turfs)
			if(tiles[next] || !IS_LIQUID_SIDE(tile, next) || !region_tile(next, level))
				continue
			if(length(tiles) >= max_tiles)
				return
			tiles[next] = TRUE

	// A door can divide a pool between rooms. Wait for the split to finish.
	for(var/datum/liquid_group/pool, count in pools)
		if(pool.split || length(pool.members) != count)
			return
	return tiles

/// Raise one connected region to an absolute level. Preserve the volume and heat of water already there.
/datum/controller/subsystem/liquids/proc/flood_region(turf/seed, level, max_tiles = LIQUID_REGION_LIMIT)
	if(!isnum(level) || level > LIQUID_HEIGHT_CONSIDER_FULL_TILE)
		return 0
	var/list/tiles = liquid_region(seed, level, max_tiles)
	if(!length(tiles))
		return 0

	var/top_up = 0
	for(var/turf/tile as anything in tiles)
		if(!tile.liquids)
			continue
		var/datum/liquid_mix/mix = tile.liquids.get_mix()
		var/needed = (level - tile.liquid_height) * LIQUID_HEIGHT_DIVISOR - tile.liquids.get_volume()
		if(needed < 0 || mix.fractions[/datum/reagent/water] != 1)
			return 0
		top_up += needed

	var/datum/liquid_group/pool
	for(var/turf/tile as anything in tiles)
		if(tile.lgroup)
			if(pool && pool != tile.lgroup)
				pool.merge_group(tile.lgroup)
			// The larger pool survives a merge.
			pool = tile.lgroup
			continue
		if(!tile.liquids)
			tile.add_liquid(/datum/reagent/water, (level - tile.liquid_height) * LIQUID_HEIGHT_DIVISOR, no_react = TRUE, chem_temp = T20C)
		if(!pool)
			pool = new
		pool.add_to_group(tile)
	if(top_up)
		pool.isolate()
		pool.mix.blend_in(list(/datum/reagent/water = top_up), T20C)
		pool.mark_dirty()
	pool.share()
	return length(tiles)

/datum/controller/subsystem/liquids/proc/drain_region(turf/seed, max_tiles = LIQUID_REGION_LIMIT)
	var/list/tiles = liquid_region(seed, null, max_tiles)
	for(var/turf/tile as anything in tiles)
		if(tile.lgroup)
			tile.lgroup.dry_out()
		else if(tile.liquids)
			qdel(tile.liquids, TRUE)
	return length(tiles)

#undef LIQUID_REGION_LIMIT
