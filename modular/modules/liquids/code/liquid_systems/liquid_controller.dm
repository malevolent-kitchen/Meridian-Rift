SUBSYSTEM_DEF(liquids)
	name = "Liquid Turfs"
	wait = LIQUID_STEP_INTERVAL
	// Time the next step from enqueue. A long transfer already spent part of the interval.
	ss_flags = SS_NO_INIT
	current_tick_budget = 45
	runlevels = RUNLEVEL_GAME | RUNLEVEL_POSTGAME

	/// Show the debug color of each pool at its next share.
	var/liquid_debug_colors = FALSE
	/// The count includes inactive pools. It holds no references to them.
	var/pool_count = 0
	var/list/active_turfs = list()
	/// Active fronts and new connections between separate sources of liquid.
	var/list/fronts = list()
	var/list/cut_mixes = list()
	var/datum/liquid_flow_step/current_flow
	/// Each exchange uses one snapshot. Momentum requires consecutive samples in the same direction.
	var/list/currentrun_drift
	var/drift_step = 1
	var/volume_discarded = 0
	var/external_in = 0
	var/external_out = 0
	var/list/ports = list()
	/// Only these pools need more flow samples.
	var/list/funnel_pools = list()

	/// Only pools that need a share enter this queue.
	var/list/active_groups = list()
	var/list/currentrun_groups = list()
	/// Separate queues hold partial searches, floor updates and visual changes.
	var/list/split_groups = list()
	var/list/repaint_queue = list()
	var/list/visual_queue = list()

	/// Number of full tiles with refraction at each plane offset.
	var/alist/refracting_tiles = alist()

	/// A shared ocean effect can span decks with different sea levels.
	var/list/ocean_level_by_z = list()

	var/list/evaporation_pools = list()
	var/list/currentrun_evaporation_pools = list()
	var/list/currentrun_evaporation_members = list()
	var/evaporation_counter = 0 //Only process evaporation on intervals

	var/list/processing_fire = list()
	var/fire_counter = 0 //Only process fires on intervals
	/// Turfs the fire run in progress still has to burn. A big fire's run spans several ticks.
	var/list/currentrun_fire = list()

	/// Burning 2x2 blocks: each block's bottom-left turf to the burning liquid holding the block's light.
	var/list/fire_block_lights = list()
	/// Blocks whose fire changed since the last light pass, as bottom-left turfs.
	var/list/dirty_fire_blocks = list()
	/// TRUE while the fire run burns tiles in this tick. Hosts going out then hand their lights over when the run stops for the tick.
	var/in_fire_run = FALSE
	/// Blocks whose light host went out while the fire run burnt tiles in this tick.
	var/list/fire_run_handovers = list()
	/// Dirty blocks the light pass in progress has yet to check for a start or stop of burning.
	var/list/currentrun_dirty_fire_blocks = list()
	/// Blocks the light pass in progress has yet to light.
	var/list/currentrun_fire_blocks = list()
	/// Blocks that burnt when a light pass last checked them. A block's neighbours relight only when it starts or stops burning.
	var/list/burning_fire_blocks = list()
	/// Flames holders of tiles that stopped burning, for the next tiles that catch.
	var/list/fire_flame_pool = list()
	/// Emissive copies of the flames, kept the same way.
	var/list/fire_glow_pool = list()
	/// Smoke holders, kept the same way.
	var/list/fire_smoke_pool = list()

	// format: list[path, list[str, instance]]
	var/list/singleton_immutables = list()

	var/run_type = SSLIQUIDS_RUN_TYPE_EDGES

	/// Alpha of a clear liquid pool at each liquid state, puddle to full tile.
	var/list/clear_alpha_by_state = list(70, 100, 125, 145, 160)

/**
 * Returns the alpha for a liquid pool.
 *
 * A clear pool takes its depth's entry in clear_alpha_by_state, so deeper liquid reads stronger.
 * Opacity blends that toward 255, so a fully opaque mix hides the floor at any depth.
 *
 * Arguments:
 * - liquid_state: The pool's LIQUID_STATE_* depth. Null counts as a puddle.
 * - opacity: Volume-weighted liquid_opacity of the pool's reagents, 0 to 1.
 */
/datum/controller/subsystem/liquids/proc/get_pool_alpha(liquid_state, opacity)
	var/clear_alpha = clear_alpha_by_state[liquid_state || LIQUID_STATE_PUDDLE]
	return round(clear_alpha + (255 - clear_alpha) * opacity, 1)

/// A fresh film starts at the palest shade. Keep a chemical slick's shallow surface intact.
/datum/controller/subsystem/liquids/proc/get_water_depth_step(datum/liquid_reagent_look/look, volume)
	if(!look.water_base || liquid_debug_colors || volume <= 0)
		return 0
	if(look.surface_class != LIQUID_SURFACE_CLEAR && volume < LIQUID_ANKLES_LEVEL_HEIGHT * LIQUID_HEIGHT_DIVISOR)
		return 0
	return LIQUID_WATER_VOLUME_STEP(volume)

/// Zero is a valid map level. Use the default only if the trait is absent or nonnumeric.
/datum/controller/subsystem/liquids/proc/get_ocean_level(z, default_level)
	if(length(ocean_level_by_z) < z)
		ocean_level_by_z.len = z
	if(isnull(ocean_level_by_z[z]))
		var/level = SSmapping.level_trait(z, ZTRAIT_LIQUID_OCEAN_LEVEL)
		ocean_level_by_z[z] = isnum(level) ? level : default_level
	return ocean_level_by_z[z]

/datum/controller/subsystem/liquids/proc/get_immutable(type, turf/reference_turf)
	if(isnull(singleton_immutables[type]))
		singleton_immutables[type] = list()

	var/offset = GET_TURF_PLANE_OFFSET(reference_turf)

	if(!("[offset]" in singleton_immutables[type]))
		var/obj/effect/abstract/liquid_turf/immutable/new_one = new type(null, offset)
		singleton_immutables[type]["[offset]"] = new_one

	return singleton_immutables[type]["[offset]"]


/datum/controller/subsystem/liquids/stat_entry(msg)
	var/edges = active_turfs.len
	if(current_flow?.phase == SSLIQUIDS_RUN_TYPE_EDGES)
		edges += length(current_flow.edges) - current_flow.index + 1
	var/jobs = split_groups.len + cut_mixes.len + repaint_queue.len + !!pressure_scan
	msg += "F:[fronts.len]|P:[pool_count]|E:[edges]|J:[jobs]|V:[visual_queue.len]|PF:[processing_fire.len]"
	msg += "|Phase:[current_flow?.phase || run_type]|Batch:[current_flow?.batch_size || 0]/[LIQUID_FRONT_BATCH]"
	msg += "|Ports:[ports.len]|FP:[funnel_pools.len]|AG:[active_groups.len]|S:[split_groups.len]|R:[repaint_queue.len]|PR:[pressurized_pools.len]|EQ:[evaporation_pools.len]"
	return ..()


/// Include paused work in the interval and keep postponed cycles one full step apart.
/datum/controller/subsystem/liquids/update_nextfire(reset_time = FALSE)
	if(reset_time)
		return ..()
	next_fire = (queued_time || world.time) + wait

/datum/controller/subsystem/liquids/fire(resumed = FALSE)
	// Only burn_fire_run() sets it, for the tiles it burns; a runtime there must not leave it set.
	in_fire_run = FALSE
	if(!run_splits(TRUE))
		return
	if(run_type == SSLIQUIDS_RUN_TYPE_EDGES)
		if(!current_flow)
			// After a pause, complete the transfer with the original pressure snapshot.
			if(!run_pressure(TRUE))
				return
			current_flow = new
		// The master controller can change the time budget within the same tick.
		while(!current_flow.advance_batch(TICK_DELTA_TO_MS(Master.current_ticklimit - TICK_USAGE)))
			if(MC_TICK_CHECK)
				return
		currentrun_drift = current_flow.drifters
		current_flow = null
		resumed = FALSE
		run_type = SSLIQUIDS_RUN_TYPE_GROUPS
	if(run_type == SSLIQUIDS_RUN_TYPE_GROUPS)
		if(!resumed)
			currentrun_groups = active_groups.Copy()
		while(length(currentrun_groups))
			var/datum/liquid_group/pool = currentrun_groups[length(currentrun_groups)]
			currentrun_groups.len--
			if(active_groups[pool] && !pool.split)
				pool.share(TRUE)
			if(MC_TICK_CHECK)
				return
		resumed = FALSE
		run_type = SSLIQUIDS_RUN_TYPE_POOL_JOBS
	if(run_type == SSLIQUIDS_RUN_TYPE_POOL_JOBS)
		if(!run_pool_jobs(TRUE))
			return
		run_type = SSLIQUIDS_RUN_TYPE_WINDOWS
	if(run_type == SSLIQUIDS_RUN_TYPE_WINDOWS)
		if(!run_window_pressure(TRUE))
			return
		run_type = SSLIQUIDS_RUN_TYPE_CURRENTS
	if(run_type == SSLIQUIDS_RUN_TYPE_CURRENTS)
		if(!run_currents(currentrun_drift, TRUE))
			return
		currentrun_drift = null
		run_type = SSLIQUIDS_RUN_TYPE_ELECTRICITY
	if(run_type == SSLIQUIDS_RUN_TYPE_ELECTRICITY)
		if(!run_electricity(TRUE))
			return
		resumed = FALSE
		run_type = SSLIQUIDS_RUN_TYPE_EVAPORATION

	if(run_type == SSLIQUIDS_RUN_TYPE_EVAPORATION)
		if(!resumed)
			evaporation_counter++
			if(evaporation_counter >= REQUIRED_EVAPORATION_PROCESSES)
				evaporation_counter = 0
				currentrun_evaporation_pools = evaporation_pools.Copy()
		while(length(currentrun_evaporation_pools) || length(currentrun_evaporation_members))
			if(length(currentrun_evaporation_members))
				var/turf/member = currentrun_evaporation_members[length(currentrun_evaporation_members)]
				currentrun_evaporation_members.len--
				if(evaporation_pools[member.lgroup] && prob(EVAPORATION_CHANCE))
					member.liquids.process_evaporation()
			else
				var/datum/liquid_group/pool = currentrun_evaporation_pools[length(currentrun_evaporation_pools)]
				currentrun_evaporation_pools.len--
				if(evaporation_pools[pool])
					currentrun_evaporation_members = pool.members.Copy()
			if(MC_TICK_CHECK)
				return
		resumed = FALSE
		run_type = SSLIQUIDS_RUN_TYPE_FIRE

	if(run_type == SSLIQUIDS_RUN_TYPE_FIRE)
		// A resumed fire carries on the run it stopped, without counting towards the next one.
		if(!resumed)
			fire_counter++
			if(fire_counter >= REQUIRED_FIRE_PROCESSES)
				fire_counter = 0
				currentrun_fire = processing_fire.Copy()
		if(length(currentrun_fire) && !burn_fire_run())
			return
		resumed = FALSE
		run_type = SSLIQUIDS_RUN_TYPE_FIRE_LIGHTS

	if(run_type == SSLIQUIDS_RUN_TYPE_FIRE_LIGHTS)
		// Tick checked: a pass that runs out of tick carries on next fire.
		if(!update_fire_lights(TRUE))
			return
		run_type = SSLIQUIDS_RUN_TYPE_EDGES

/// Resolve cuts before the next exchange. An edge change restarts the search so the saved path cannot
/// cross a new wall.
/datum/controller/subsystem/liquids/proc/run_splits(tick_checked = FALSE)
	while(length(split_groups))
		var/datum/liquid_group/pool = split_groups[length(split_groups)]
		pool.resolve_split(16)
		if(tick_checked && MC_TICK_CHECK)
			return FALSE
	return TRUE

/// After a pause, the floor keeps the rest of its members. A new change replaces the snapshot. The draw
/// queue keeps one entry per effect.
/datum/controller/subsystem/liquids/proc/run_pool_jobs(tick_checked = FALSE, budget = INFINITY)
	while(length(repaint_queue))
		var/datum/liquid_floor/bucket = repaint_queue[length(repaint_queue)]
		var/datum/liquid_group/pool = repaint_queue[bucket]
		var/list/remaining = bucket.repaint
		var/index = length(remaining)
		var/depth = bucket.drawn_units / LIQUID_HEIGHT_DIVISOR
		var/step = bucket.water_step
		var/shade = bucket.shade_only ? liquid_water_tint(step, bucket.look.surface_class) : null
		while(index)
			var/turf/member = remaining[index--]
			if(pool.members[member] == bucket)
				var/obj/effect/abstract/liquid_turf/liquid = member.liquids
				// A refill after a small loss can restore the last visible height exactly.
				if(depth && (shade || liquid.height != depth) && !active_turfs[member])
					add_active_turf(member)
				if(!depth)
					// New water can reach a ledge before the dry pass resumes.
					if(!pool.units_at(member))
						qdel(liquid, TRUE)
				else if(shade && liquid.depth_step && !liquid.pending_redraw && abs(depth - liquid.height) <= WATER_HEIGH_DIFFERENCE_DELTA_SPLASH)
					// A single tint lookup serves the whole floor. Fine waterlines can move within a depth band.
					liquid.height = depth
					if(liquid.depth_step != step)
						var/moved = liquid.apply_water_tint(shade, step)
						liquid.depth_step = step
						if(moved)
							liquid.update_icon(UPDATE_OVERLAYS)
				else
					if(liquid.height != depth)
						liquid.set_height(depth)
					if(liquid.liquid_state != bucket.state)
						liquid.pending_redraw = TRUE
						liquid.set_new_liquid_state(bucket.state, FALSE)
					if(!QDELETED(liquid) && member.lgroup == pool)
						visual_queue[liquid] = bucket
						if(liquid.pending_exposure)
							liquid.pending_exposure = FALSE
							liquid.pending_redraw = TRUE
							liquid.ExposeMyTurf()
			if(--budget <= 0 || (tick_checked && MC_TICK_CHECK))
				remaining.len = index
				return FALSE
		repaint_queue -= bucket
		bucket.repaint = null

	while(length(visual_queue))
		var/obj/effect/abstract/liquid_turf/liquid = visual_queue[length(visual_queue)]
		var/datum/liquid_floor/bucket = visual_queue[liquid]
		visual_queue.len--
		if(!QDELETED(liquid) && liquid.my_turf.lgroup?.members[liquid.my_turf] == bucket)
			var/datum/liquid_reagent_look/look = bucket.look
			if(liquid.set_surface(look.surface_class, look.surface_detail, bucket.tint, bucket.pool_alpha, bucket.water_step, FALSE) || liquid.pending_redraw)
				liquid.pending_redraw = FALSE
				liquid.update_icon(UPDATE_OVERLAYS)
		if(--budget <= 0 || (tick_checked && MC_TICK_CHECK))
			return FALSE
	return run_pressure(tick_checked, budget)

/**
 * Burns the fire run's tiles, as many as the tick allows.
 *
 * Hosts going out meanwhile hand their block lights over once per block: here when the run stops for the tick, in the
 * light pass right after the run when it ends.
 *
 * Returns:
 * - TRUE: The run is done.
 * - FALSE: It stopped for the tick and carries on next fire.
 */
/datum/controller/subsystem/liquids/proc/burn_fire_run()
	PRIVATE_PROC(TRUE)

	var/list/currentrun_fire = src.currentrun_fire
	in_fire_run = TRUE
	while(length(currentrun_fire))
		var/turf/tile = currentrun_fire[length(currentrun_fire)]
		currentrun_fire.len--
		// A tile that went out or lost its liquid since the run began has left processing_fire.
		if(processing_fire[tile])
			tile.liquids.process_fire()
		if(MC_TICK_CHECK)
			in_fire_run = FALSE
			// No block that still burns waits in the dark for the next tick.
			hand_over_fire_lights(list())
			return FALSE
	in_fire_run = FALSE
	return TRUE

/**
 * Gives each block whose light host went out during the fire run a new host, from what burns on it now.
 *
 * Arguments:
 * - burning_by_block: The get_fire_block_burning() results to reuse and add to.
 *
 * Returns the blocks it worked out, as an assoc list.
 */
/datum/controller/subsystem/liquids/proc/hand_over_fire_lights(list/burning_by_block)
	. = fire_run_handovers
	if(!length(.))
		return
	fire_run_handovers = list()
	for(var/turf/block as anything in .)
		update_fire_block(block, burning_by_block)

/datum/controller/subsystem/liquids/Recover()
	liquid_debug_colors = SSliquids.liquid_debug_colors
	pool_count = SSliquids.pool_count
	active_turfs = SSliquids.active_turfs
	fronts = SSliquids.fronts
	cut_mixes = SSliquids.cut_mixes
	current_flow = SSliquids.current_flow
	currentrun_drift = SSliquids.currentrun_drift
	power_tiles = SSliquids.power_tiles
	waders = SSliquids.waders
	currentrun_power = SSliquids.currentrun_power
	drift_step = SSliquids.drift_step
	volume_discarded = SSliquids.volume_discarded
	external_in = SSliquids.external_in
	external_out = SSliquids.external_out
	ports = SSliquids.ports
	funnel_pools = SSliquids.funnel_pools
	active_groups = SSliquids.active_groups
	currentrun_groups = SSliquids.currentrun_groups
	split_groups = SSliquids.split_groups
	repaint_queue = SSliquids.repaint_queue
	visual_queue = SSliquids.visual_queue
	refracting_tiles = SSliquids.refracting_tiles
	ocean_level_by_z = SSliquids.ocean_level_by_z
	high_shores = SSliquids.high_shores
	pressurized_pools = SSliquids.pressurized_pools
	pressurized_fronts = SSliquids.pressurized_fronts
	pressure_windows = SSliquids.pressure_windows
	currentrun_windows = SSliquids.currentrun_windows
	pressure_revision = SSliquids.pressure_revision
	pressure_dirty = TRUE
	evaporation_pools = SSliquids.evaporation_pools
	currentrun_evaporation_pools = SSliquids.currentrun_evaporation_pools
	currentrun_evaporation_members = SSliquids.currentrun_evaporation_members
	evaporation_counter = SSliquids.evaporation_counter
	processing_fire = SSliquids.processing_fire
	fire_counter = SSliquids.fire_counter
	singleton_immutables = SSliquids.singleton_immutables
	run_type = SSliquids.run_type
	currentrun_fire = SSliquids.currentrun_fire
	fire_block_lights = SSliquids.fire_block_lights
	dirty_fire_blocks = SSliquids.dirty_fire_blocks
	fire_run_handovers = SSliquids.fire_run_handovers
	currentrun_dirty_fire_blocks = SSliquids.currentrun_dirty_fire_blocks
	currentrun_fire_blocks = SSliquids.currentrun_fire_blocks
	burning_fire_blocks = SSliquids.burning_fire_blocks
	fire_flame_pool = SSliquids.fire_flame_pool
	fire_glow_pool = SSliquids.fire_glow_pool
	fire_smoke_pool = SSliquids.fire_smoke_pool
	// in_fire_run stays FALSE: the new subsystem is not inside a fire run.

/**
 * Returns a fire holder from a pool, or a new one when the pool has none released before this tick. The caller sets
 * everything a holder shows.
 *
 * A holder released this tick is never handed out: until the tick ends, a client can draw its new look at its old tile.
 * Pools are in release order, so only the newest and the oldest need checking.
 *
 * Arguments:
 * - pool: fire_flame_pool, fire_glow_pool or fire_smoke_pool.
 */
/datum/controller/subsystem/liquids/proc/take_fire_holder(list/pool)
	RETURN_TYPE(/obj/effect/abstract/liquid_fire)
	var/count = length(pool)
	if(count)
		var/obj/effect/abstract/liquid_fire/holder = pool[count]
		if(holder.released_at != world.time)
			pool.len--
			return holder
		holder = pool[1]
		if(holder.released_at != world.time)
			pool.Cut(1, 2)
			return holder
	return new /obj/effect/abstract/liquid_fire(null)

/**
 * Keeps a fire holder that left its tile for reuse, stamped with the time it left, or deletes it when its pool is full.
 *
 * Arguments:
 * - holder: The holder, already out of its liquid's vis_contents.
 * - pool: The pool of its kind.
 */
/datum/controller/subsystem/liquids/proc/keep_fire_holder(obj/effect/abstract/liquid_fire/holder, list/pool)
	if(length(pool) >= LIQUID_FIRE_HOLDER_POOL_SIZE)
		qdel(holder)
		return
	holder.released_at = world.time
	pool += holder

/**
 * Returns the bottom-left turf of the 2x2 fire light block holding a turf.
 *
 * Blocks are world-aligned per z and start on odd x and y (1-2, 3-4, ...), so a block's bottom-left turf always exists.
 *
 * Arguments:
 * - tile: Any turf.
 */
/datum/controller/subsystem/liquids/proc/get_fire_block(turf/tile)
	RETURN_TYPE(/turf)
	return locate(tile.x - !(tile.x % 2), tile.y - !(tile.y % 2), tile.z)

/// Queues the fire light block holding a turf for the next light pass.
/datum/controller/subsystem/liquids/proc/mark_fire_block(turf/tile)
	dirty_fire_blocks[get_fire_block(tile)] = TRUE

/**
 * Takes the block light off a liquid, if it holds one, hands it to another burning tile of the block, and queues the
 * block so the next light pass updates its neighbours.
 *
 * Call it when a burning liquid stops burning, leaves its turf or is deleted, and only once the block scan can no longer
 * see it there: after its fire_state is NONE, or after its turf's liquids is cleared. Inside the fire run the hand-over
 * waits until the run stops for the tick, so a pool burning out at once is relit one block at a time, not once per tile.
 *
 * Arguments:
 * - liquid: A liquid on a turf.
 */
/datum/controller/subsystem/liquids/proc/release_fire_light(obj/effect/abstract/liquid_turf/liquid)
	var/turf/block = get_fire_block(liquid.my_turf)
	dirty_fire_blocks[block] = TRUE
	if(fire_block_lights[block] != liquid)
		return
	fire_block_lights -= block
	liquid.set_light(0)
	if(in_fire_run)
		fire_run_handovers[block] = TRUE
	else
		update_fire_block(block, list())

/**
 * Relights the fire light blocks queued since the last pass, and the 8 neighbours of each that started or stopped
 * burning, whose power depends on how many blocks around them burn. Blocks whose host went out in the fire run get
 * their new host first.
 *
 * Every block is worked out at most once per call, from what burns on it now, however often its tiles changed. So a pass
 * does at most nine blocks of work per queued block, and blocks queued while it runs wait for the next pass.
 *
 * Arguments:
 * - tick_checked: TRUE in fire(), where the pass stops when the tick runs out and carries on next fire. FALSE runs a
 *   stopped pass and everything queued to the end now.
 *
 * Returns:
 * - TRUE: The pass is done.
 * - FALSE: It stopped for the tick.
 */
/datum/controller/subsystem/liquids/proc/update_fire_lights(tick_checked = FALSE)
	var/list/pass_dirty = currentrun_dirty_fire_blocks
	var/list/pass_blocks = currentrun_fire_blocks
	if(!length(dirty_fire_blocks) && !length(pass_dirty) && !length(pass_blocks) && !length(fire_run_handovers))
		return TRUE
	// A new pass takes the queue; outside fire() the queue joins any pass that stopped for the tick.
	if(!tick_checked || !(length(pass_dirty) || length(pass_blocks)))
		if(length(pass_dirty))
			for(var/turf/dirty_block as anything in dirty_fire_blocks)
				pass_dirty[dirty_block] = TRUE
		else
			pass_dirty = dirty_fire_blocks
			currentrun_dirty_fire_blocks = pass_dirty
		dirty_fire_blocks = list()
	// Scans are reused only within one tick: fire states can change between ticks.
	var/list/burning_by_block = list()
	// The fire run's hand-overs come first, before the pass can stop for the tick. This tick needs no second look at them.
	var/list/handed_over = hand_over_fire_lights(burning_by_block)
	while(length(pass_dirty))
		var/turf/dirty_block = pass_dirty[length(pass_dirty)]
		pass_dirty.len--
		if(!handed_over[dirty_block])
			pass_blocks[dirty_block] = TRUE
		var/burning = length(get_fire_block_burning(dirty_block, burning_by_block)) > 0
		if(burning != !!burning_fire_blocks[dirty_block])
			if(burning)
				burning_fire_blocks[dirty_block] = TRUE
			else
				burning_fire_blocks -= dirty_block
			for(var/column in -1 to 1)
				for(var/row in -1 to 1)
					var/turf/neighbour = locate(dirty_block.x + column * 2, dirty_block.y + row * 2, dirty_block.z)
					if(neighbour && !handed_over[neighbour])
						pass_blocks[neighbour] = TRUE
		if(tick_checked && MC_TICK_CHECK)
			return FALSE
	while(length(pass_blocks))
		var/turf/block = pass_blocks[length(pass_blocks)]
		pass_blocks.len--
		update_fire_block(block, burning_by_block)
		if(tick_checked && MC_TICK_CHECK)
			break
	return !length(pass_blocks)

/**
 * Gives a fire light block one light, on the burning liquid nearest the centre of its burning tiles, or no light when
 * nothing on it burns.
 *
 * The light sits at that centre. Its range and power follow the block's largest flames, and its power is shared out
 * with every burning block around it.
 *
 * Arguments:
 * - block: The block's bottom-left turf.
 * - burning_by_block: The pass's get_fire_block_burning() results so far, filled in as blocks are read.
 */
/datum/controller/subsystem/liquids/proc/update_fire_block(turf/block, list/burning_by_block)
	var/list/burning = get_fire_block_burning(block, burning_by_block)
	var/obj/effect/abstract/liquid_turf/old_host = fire_block_lights[block]
	if(!length(burning))
		if(old_host)
			fire_block_lights -= block
			old_host.set_light(0)
		return
	var/obj/effect/abstract/liquid_turf/fiercest = burning[1]
	var/centre_x = 0
	var/centre_y = 0
	for(var/obj/effect/abstract/liquid_turf/liquid as anything in burning)
		centre_x += liquid.x
		centre_y += liquid.y
		if(liquid.fire_state > fiercest.fire_state)
			fiercest = liquid
	centre_x /= length(burning)
	centre_y /= length(burning)

	// The host keeps the light unless a tile sits nearer the centre, so the light doesn't hop between equal tiles.
	var/obj/effect/abstract/liquid_turf/host = (old_host in burning) ? old_host : null
	var/host_distance = host ? (host.x - centre_x) ** 2 + (host.y - centre_y) ** 2 : INFINITY
	for(var/obj/effect/abstract/liquid_turf/liquid as anything in burning)
		var/distance = (liquid.x - centre_x) ** 2 + (liquid.y - centre_y) ** 2
		if(distance < host_distance - 0.01)
			host = liquid
			host_distance = distance
	if(host != old_host)
		old_host?.set_light(0)
		fire_block_lights[block] = host

	var/neighbours = 0
	for(var/column in -1 to 1)
		for(var/row in -1 to 1)
			if(!(column || row))
				continue
			var/turf/neighbour = locate(block.x + column * 2, block.y + row * 2, block.z)
			if(!neighbour)
				continue
			// A scan this pass already made is read straight from the memo.
			var/list/neighbour_burning = burning_by_block[neighbour] || get_fire_block_burning(neighbour, burning_by_block)
			if(length(neighbour_burning))
				neighbours++
	var/range = LIQUID_FIRE_BLOCK_RANGE_SMALL
	var/power_share = LIQUID_FIRE_BLOCK_POWER_SMALL
	switch(fiercest.get_fire_tier())
		if("big")
			range = LIQUID_FIRE_BLOCK_RANGE_BIG
			power_share = LIQUID_FIRE_BLOCK_POWER_BIG
		if("medium")
			range = LIQUID_FIRE_BLOCK_RANGE_MEDIUM
			power_share = LIQUID_FIRE_BLOCK_POWER_MEDIUM
	var/power = LIQUID_FIRE_BLOCK_POWER * power_share / (1 + LIQUID_FIRE_BLOCK_SHARE * neighbours)
	host.set_fire_light(range, power, centre_x - host.x, centre_y - host.y)

/**
 * Returns the burning liquids on a fire light block's tiles.
 *
 * Arguments:
 * - block: The block's bottom-left turf. Null, for a block off the map, has none.
 * - burning_by_block: Earlier results to reuse and add to, by block. Only valid while no fire state changes.
 */
/datum/controller/subsystem/liquids/proc/get_fire_block_burning(turf/block, list/burning_by_block = list())
	RETURN_TYPE(/list)
	if(!block)
		return list()
	. = burning_by_block[block]
	if(.)
		return
	. = list()
	for(var/column in 0 to 1)
		for(var/row in 0 to 1)
			var/turf/tile = locate(block.x + column, block.y + row, block.z)
			var/obj/effect/abstract/liquid_turf/liquid = tile?.liquids
			if(liquid?.fire_state && !liquid.immutable)
				. += liquid
	burning_by_block[block] = .

/datum/controller/subsystem/liquids/proc/add_active_turf(turf/T)
	if(can_fire && !active_turfs[T])
		active_turfs[T] = TRUE

/datum/controller/subsystem/liquids/proc/remove_active_turf(turf/T)
	active_turfs -= T

ADMIN_VERB(toggle_liquid_debug, R_DEBUG, "Liquid Groups Color Debug", "Liquid Groups Color Debug.", ADMIN_CATEGORY_DEBUG)
	SSliquids.liquid_debug_colors = !SSliquids.liquid_debug_colors

#if defined(UNIT_TESTS) || defined(SPACEMAN_DMM)
/// Advance a sealed room. Leave other fires, oceans and the pending snapshot alone.
/datum/controller/subsystem/liquids
	var/datum/liquid_flow_step/test_flow

/datum/controller/subsystem/liquids/proc/prepare_flow(list/region)
	run_splits()
	run_pressure()
	test_flow = new(region)
	test_flow.advance(INFINITY, TRUE)

/datum/controller/subsystem/liquids/proc/run_cycle_now(list/region)
	run_splits()
	if(!test_flow)
		run_pressure()
		test_flow = new(region)
	test_flow.advance(INFINITY)
	var/list/drifters = test_flow.drifters
	test_flow = null
	run_splits()
	for(var/turf/tile as anything in region)
		if(tile.lgroup?.dirty)
			tile.lgroup.share(TRUE)
	run_pool_jobs()
	run_window_pressure()
	run_currents(drifters)
#endif
