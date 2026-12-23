/// Only finite fronts run a pipe step. Pool members keep their effects, state and last open sides for
/// door surges.
/obj/effect/abstract/liquid_turf
	var/list/out_flux
	var/flow_dir = NONE
	var/flow_speed = LIQUID_FLOW_STILL
	var/flow_falling = FALSE
	var/surge_until = 0
	var/still_steps = 0
	var/hold_steps = 0
	var/open_sides = NONE
	var/new_openings = NONE
	var/flow_revision = 0

/obj/effect/abstract/liquid_turf/proc/start_flow()
	SSliquids.fronts[src] = TRUE
	SSliquids.add_active_turf(my_turf)
	flow_revision++
	still_steps = 0

/obj/effect/abstract/liquid_turf/proc/end_flow()
	SSliquids.fronts -= src
	clear_current()
	still_steps = 0
	hold_steps = 0
	flow_revision++

/// Closing a side or joining a pool can stop a current without another front update.
/obj/effect/abstract/liquid_turf/proc/clear_current()
	var/was_moving = flow_speed
	out_flux = null
	flow_dir = NONE
	flow_speed = LIQUID_FLOW_STILL
	flow_falling = FALSE
	if(was_moving && depth_step && LIQUID_HAS_WAVES(surface_class) && !QDELETED(src))
		update_icon(UPDATE_OVERLAYS)

/// A new effect on this turf must start without the previous impulse.
/obj/effect/abstract/liquid_turf/proc/forget_flow()
	SSliquids.high_shores -= my_turf
	SSliquids.invalidate_pressure(TRUE)
	for(var/turf/next as anything in my_turf.atmos_adjacent_turfs)
		if(next.liquids?.out_flux)
			next.liquids.out_flux -= my_turf
	out_flux = null

/obj/effect/abstract/liquid_turf/proc/isolate_mix()
	if(my_turf.lgroup)
		my_turf.lgroup.isolate()
	else if(mix?.holders)
		mix.separate(src)

/// Use actual air paths after the door moves. Both sides receive the signal, even when the path closes.
/obj/effect/abstract/liquid_turf/proc/read_sides(initializing = FALSE)
	var/current = NONE
	var/source_head = LIQUID_HEIGHT_CONSIDER_FULL_TILE
	for(var/turf/next as anything in my_turf.atmos_adjacent_turfs)
		if(IS_LIQUID_SIDE(my_turf, next))
			current |= get_dir(my_turf, next)
			if(next.liquids?.immutable)
				source_head = max(source_head, next.liquids.get_head(next))
		else if(GET_TURF_BELOW(my_turf) == next)
			current |= DOWN
		else if(GET_TURF_ABOVE(my_turf) == next)
			current |= UP
	var/strength = min(source_head - LIQUID_HEIGHT_CONSIDER_FULL_TILE, LIQUID_PRESSURE_MAX)
	var/old_strength = SSliquids.high_shores[my_turf] || 0
	if(strength != old_strength)
		if(strength)
			SSliquids.high_shores[my_turf] = strength
		else
			SSliquids.high_shores -= my_turf
		SSliquids.invalidate_pressure(strength < old_strength)
	if(!initializing && current != open_sides)
		SSliquids.invalidate_pressure(open_sides & ~current)
		flow_revision++
		new_openings = (new_openings | (current & ~open_sides)) & current
		if(open_sides & ~current)
			clear_current()
			get_mix()?.queue_disconnect()
	// A duplicate notice must preserve border order during a pressure scan.
	if(current != open_sides)
		open_sides = current
		my_turf.lgroup?.track_border(my_turf)

/// One contact represents one location. Several contacts can share a reservoir. Discard stale
/// reservations after a pause or turf change.
/datum/liquid_contact
	parent_type = /datum/liquid_transfer_cell
	var/turf/tile
	var/tile_type
	var/obj/effect/abstract/liquid_turf/liquid
	var/datum/liquid_group/pool
	var/pool_revision
	var/revision
	/// The inherited balance changes during commit. Keep the original depth for the advancing crest.
	var/starting_volume
	/// Only a pooled contact needs a separate cell, shared by every opening into that pool.
	var/datum/liquid_transfer_cell/reservoir
	var/list/moved
	var/x_flow = 0
	var/y_flow = 0
	var/throughput = 0
	var/falling = FALSE
	var/has_port = FALSE

/datum/liquid_contact/proc/valid()
	if(!tile || tile.type != tile_type || tile.liquid_height != floor_height || tile.liquids != liquid || tile.lgroup != pool)
		return FALSE
	if(liquid && (QDELETED(liquid) || liquid.flow_revision != revision))
		return FALSE
	return !pool || (!pool.split && pool.revision == pool_revision)

/datum/liquid_contact/proc/stock()
	RETURN_TYPE(/datum/liquid_stock)
	if(pool)
		return pool.get_stock()
	var/datum/liquid_mix/mix = liquid.mix
	return mix.holders?[liquid] || mix

/// A one-way transfer changes both the local stock and the shared supply.
/datum/liquid_contact/proc/withdraw(amount)
	var/datum/liquid_mix/mix = liquid.get_mix()
	if(mix.holders)
		stock().adjust_volume(-amount)
	mix.remove_volume(amount)

/datum/liquid_contact/proc/receive(list/dose, temperature, blood_color, amount)
	var/datum/liquid_mix/mix = liquid ? liquid.get_mix() : new /datum/liquid_mix
	if(mix.holders)
		stock().adjust_volume(amount)
	mix.blend_in(dose, temperature, blood_color, amount)
	if(!liquid)
		wet(mix)

/// Initialize sets the full initial volume before it sends signals to devices on the turf.
/datum/liquid_contact/proc/wet(datum/liquid_mix/mix, datum/owner, amount)
	liquid = new(tile, TRUE, mix, owner, amount)
	if(!QDELETED(liquid))
		revision = liquid.flow_revision
		liquid.pending_exposure = TRUE

/datum/liquid_contact/proc/record(turf/other, amount, vertical)
	if(pool)
		pool.record_opening(tile, -amount)
		pool.mark_dirty()
		return
	if(liquid.immutable)
		return
	throughput += abs(amount)
	if(!other)
		// A local inlet or outlet has no horizontal direction.
		return
	if(vertical)
		if(amount > 0)
			falling = TRUE
		else if(GET_TURF_BELOW(tile) == other)
			// The upper tile owns the flow history. A fall from above cannot replace that history or
			// create a second waterfall below.
			if(!moved)
				moved = list()
			moved[other] = amount
		return
	if(!moved)
		moved = list()
	moved[other] = amount
	x_flow += (other.x - tile.x) * amount
	y_flow += (other.y - tile.y) * amount

/datum/liquid_transfer
	var/datum/liquid_port/port
	var/datum/liquid_contact/source
	var/datum/liquid_contact/target
	var/vertical = FALSE
	var/surge = FALSE

/// All proposals use one snapshot, even when several falls compete. Each cursor keeps its position across
/// a pause.
/datum/liquid_flow_step
	parent_type = /datum/liquid_transfer_step
	var/phase = SSLIQUIDS_RUN_TYPE_EDGES
	var/batch_size = 0
	var/list/edges
	var/list/region
	var/list/fronts
	/// Each dry target has one entry, even if several immutable sources supply it.
	var/list/inlets = list()
	var/pressure_revision
	var/list/ports
	/// Use the index for lookups. Publish contacts in the order of the first visit, even after a pause.
	var/alist/contacts = alist()
	var/list/ordered_contacts = list()
	/// Each movable maps to its original contact. Movement starts after all fronts publish their results.
	var/list/drifters = list()
	var/list/pools = list()
	var/index = 1
	/// Adjacent lanes across a broad wave often have the exact same two heads and momentum.
	/// Share only the signed solution. Each opening still owns its own reservation.
	var/wave_floor
	var/wave_from
	var/wave_to
	var/wave_history
	var/wave_flux

/datum/liquid_flow_step/New(list/region)
	src.region = region
	if(region)
		edges = region & SSliquids.active_turfs
		SSliquids.active_turfs -= region
	else
		edges = SSliquids.active_turfs
		SSliquids.active_turfs = list()

/// The first contact records the balance and capacity of each floor. No other outlet can reserve that
/// capacity again.
/datum/liquid_flow_step/proc/contact(turf/tile)
	RETURN_TYPE(/datum/liquid_contact)
	var/datum/liquid_contact/point = contacts[tile]
	if(point)
		return point
	var/obj/effect/abstract/liquid_turf/liquid = tile.liquids
	var/datum/liquid_group/pool = tile.lgroup
	point = new((liquid && !pool) ? liquid.get_volume() : 0, tile.liquid_height)
	contacts[tile] = point
	ordered_contacts += point
	point.tile = tile
	point.tile_type = tile.type
	point.liquid = liquid
	point.revision = liquid?.flow_revision
	if(!pool)
		point.starting_volume = point.volume
		if(liquid?.immutable)
			point.unlimited = TRUE
			point.surface_units = liquid.get_head(tile) * LIQUID_HEIGHT_DIVISOR
			point.capacity = INFINITY
			point.ceiling = INFINITY
		return point
	point.pool = pool
	point.pool_revision = pool.revision
	point.reservoir = pools[pool]
	if(!point.reservoir)
		var/datum/liquid_stock/stock = pool.get_stock()
		var/datum/liquid_transfer_cell/reservoir = new(stock.volume)
		reservoir.surface_units = liquid.get_head() * LIQUID_HEIGHT_DIVISOR
		reservoir.capacity = 0
		reservoir.ceiling = 0
		for(var/datum/liquid_floor/bucket as anything in pool.sorted_floors)
			var/height = LIQUID_HEIGHT_CONSIDER_FULL_TILE - bucket.elevation
			var/area_units = length(bucket.tiles) * LIQUID_HEIGHT_DIVISOR
			reservoir.ceiling += max(0, height) * area_units
			reservoir.capacity += max(0, height + LIQUID_OVERFILL_HEAD) * area_units
		pools[pool] = reservoir
		point.reservoir = reservoir
	return point

/// A dry tile or an active neighbor cannot form an empty pool. A stable edge becomes active only at an
/// outlet or a new inlet.
/datum/liquid_flow_step/proc/check_edge(turf/tile)
	var/datum/liquid_group/pool = tile.lgroup
	if(!pool)
		if(tile.liquids?.immutable)
			for(var/turf/neighbour as anything in tile.atmos_adjacent_turfs)
				if(!neighbour.liquids && IS_LIQUID_SIDE(tile, neighbour))
					inlets[neighbour] = TRUE
		else if(!tile.liquids)
			for(var/turf/neighbour as anything in tile.atmos_adjacent_turfs)
				if(neighbour.liquids?.immutable)
					inlets[tile] = TRUE
				else if(neighbour.lgroup)
					check_edge(neighbour)
		return
	if(pool.split || !tile.liquids.get_volume())
		return
	var/level = pool.get_level()
	var/head = tile.liquids.get_head()
	// A sealed face can carry pressure even if every open neighbor belongs to this pool.
	var/is_border = (tile.liquids.open_sides & ALL_CARDINALS) != ALL_CARDINALS
	for(var/turf/next as anything in tile.atmos_adjacent_turfs)
		if(next.lgroup == pool)
			continue
		is_border = TRUE
		if(next.lgroup?.split)
			continue
		var/obj/effect/abstract/liquid_turf/other = next.liquids
		if(!IS_LIQUID_SIDE(tile, next))
			if(GET_TURF_BELOW(tile) == next)
				if(!other || other.immutable || other.get_head(next) < LIQUID_HEIGHT_CONSIDER_FULL_TILE || next.lgroup?.pressure > tile.liquids.get_depth() + LIQUID_SETTLE_HEAD)
					pool.remove_from_group(tile)
					return
			if(GET_TURF_ABOVE(tile) == next)
				if(next.lgroup && (level < LIQUID_HEIGHT_CONSIDER_FULL_TILE || pool.pressure > other.get_depth() + LIQUID_SETTLE_HEAD))
					next.lgroup.remove_from_group(next)
				else if(!other && pool.pressure_immutable)
					inlets[next] = TRUE
			continue
		if(!other)
			if(!istype(next, /turf/open/space) && head > next.liquid_height && tile.liquids.get_depth() > LIQUID_SPREAD_MIN_DEPTH)
				if(pool.pressure_immutable)
					inlets[next] = TRUE
					continue
				pool.remove_from_group(tile)
				return
			continue
		if(!other.get_volume())
			continue
		if(next.lgroup)
			if((pool.pressure && pool.pressure == next.lgroup.pressure) || abs(level - next.lgroup.get_level()) <= LIQUID_SETTLE_HEAD)
				pool.merge_group(next.lgroup)
				SSliquids.add_active_turf(tile)
				return
			// Keep the side under pressure in the reservoir. If both sides separate, the first surge
			// loses its pressure head.
			if(!next.lgroup.pressure_immutable)
				next.lgroup.remove_from_group(next)
			if(pool.pressure_immutable)
				continue
		else if(other.immutable)
			if(other.matches_shore(next, level))
				continue
		else if(pool.pressure_immutable || !(tile.liquids.new_openings & get_dir(tile, next)))
			// A front beside still water uses the whole reservoir as one endpoint.
			continue
		pool.remove_from_group(tile)
		return
	if(!is_border)
		pool.borders -= tile

/// A high sea can hold the rim full. A lower sea also accepts outflow.
/obj/effect/abstract/liquid_turf/proc/matches_shore(turf/tile, level)
	var/head = get_head(tile)
	if(head > LIQUID_HEIGHT_CONSIDER_FULL_TILE)
		return level >= LIQUID_HEIGHT_CONSIDER_FULL_TILE
	return abs(head - level) <= LIQUID_SETTLE_HEAD

/// Create the effect only when liquid arrives. Each wet front owns its contacts, even the DOWN slot of a
/// column that rises.
/datum/liquid_flow_step/proc/visit_inlet(turf/tile)
	if(tile.liquids || istype(tile, /turf/open/space))
		return
	for(var/turf/next as anything in tile.atmos_adjacent_turfs)
		if(next.lgroup?.split)
			continue
		if(IS_LIQUID_SIDE(tile, next))
			if((next.liquids?.immutable || next.lgroup?.pressure_immutable) && next.liquids.get_head(next) > tile.liquid_height)
				propose(contact(next), contact(tile), FALSE)
		else if(next.lgroup?.pressure_immutable && GET_TURF_BELOW(tile) == next)
			propose(contact(tile), contact(next), TRUE)

/datum/liquid_flow_step/proc/visit(obj/effect/abstract/liquid_turf/front)
	if(QDELETED(front) || !front.mix || front.immutable)
		return
	var/turf/tile = front.my_turf
	var/list/by_tile = contacts
	var/datum/liquid_contact/here = by_tile[tile] || contact(tile)
	var/obj/effect/abstract/liquid_turf/left = here.liquid
	// The air graph has only cardinal and vertical links. A reserved shaft can share this z level.
	var/vertical_sides = front.open_sides & (UP | DOWN)
	var/from_z = tile.z
	var/depth
	for(var/turf/next as anything in tile.atmos_adjacent_turfs)
		var/datum/liquid_group/pool = next.lgroup
		if(pool?.split)
			continue
		if(from_z != next.z || (vertical_sides && !IS_LIQUID_SIDE(tile, next)))
			if(GET_TURF_BELOW(tile) == next)
				propose(here, by_tile[next] || contact(next), TRUE)
			continue
		var/obj/effect/abstract/liquid_turf/other = next.liquids
		if(!other)
			// A visit cannot yield or transfer water between sides. Read the live depth once,
			// even when the contact was taken before a pause.
			if(isnull(depth))
				depth = front.get_depth()
			if(istype(next, /turf/open/space) || depth <= LIQUID_SPREAD_MIN_DEPTH || depth + tile.liquid_height <= next.liquid_height)
				continue
		else if(!pool && !other.immutable && (get_dir(tile, next) & (WEST|SOUTH)))
			continue
		var/datum/liquid_contact/there = by_tile[next] || contact(next)
		var/obj/effect/abstract/liquid_turf/right = there.liquid
		// A wave can move along a corridor without flowing sideways. Only momentum through
		// this particular edge matters. Preserve both contacts for publication and settling.
		if(left?.mix && left.mix == right?.mix && here.floor_height == there.floor_height && here.volume == there.volume)
			if(!left.out_flux && !right.out_flux)
				continue
			if(!left.new_openings && !right.new_openings && !left.out_flux?[next] && !right.out_flux?[tile])
				continue
		propose(here, there, FALSE)

/datum/liquid_flow_step/proc/propose(datum/liquid_contact/a, datum/liquid_contact/b, vertical)
	var/datum/liquid_transfer_cell/first_cell = a.reservoir || a
	var/datum/liquid_transfer_cell/second_cell = b.reservoir || b
	if(first_cell == second_cell || !a.valid() || !b.valid())
		return
	var/obj/effect/abstract/liquid_turf/left = a.liquid
	var/obj/effect/abstract/liquid_turf/right = b.liquid
	var/flux
	var/surge = FALSE
	if(vertical)
		var/pressure = b.pool?.pressure_immutable ? b.pool.pressure : 0
		flux = first_cell.vertical_flux(second_cell, pressure, LIQUID_STEP_SECONDS, left?.out_flux?[b.tile] || 0)
	else
		var/breach = left.immutable || right?.immutable
		if(right && !breach)
			var/datum/liquid_mix/first = left.mix || a.pool.mix
			var/datum/liquid_mix/second = right.mix || b.pool.mix
			if(first != second)
				first.connect(a.pool || left, b.pool || right, second)
				b.pool?.mark_dirty()
		var/history = left.out_flux?[b.tile] || -(right?.out_flux?[a.tile] || 0)
		if((left.new_openings && (left.new_openings & get_dir(a.tile, b.tile))) || (right?.new_openings && (right.new_openings & get_dir(b.tile, a.tile))))
			var/difference = left.get_head(a.tile) - (right ? right.get_head(b.tile) : b.floor_height)
			var/cap = LIQUID_PIPE_CAP * LIQUID_STEP_SECONDS
			history = clamp(LIQUID_SURGE_GAIN * difference * LIQUID_HEIGHT_DIVISOR, -cap, cap)
			surge = TRUE
		if(!breach && !a.pool && !b.pool && a.floor_height == b.floor_height)
			if(wave_from == a.volume && wave_to == b.volume && wave_floor == a.floor_height && wave_history == history)
				flux = wave_flux
			else
				wave_floor = a.floor_height
				wave_from = a.volume
				wave_to = b.volume
				wave_history = history
				flux = first_cell.horizontal_flux(second_cell, history, LIQUID_STEP_SECONDS)
				wave_flux = flux
		else
			flux = first_cell.horizontal_flux(second_cell, history, LIQUID_STEP_SECONDS, breach ? LIQUID_BREACH_CAP : LIQUID_PIPE_CAP)
	if(!flux)
		return
	var/datum/liquid_transfer/edge = request(first_cell, second_cell, flux)
	edge.source = flux > 0 ? a : b
	edge.target = flux > 0 ? b : a
	edge.vertical = vertical
	edge.surge = surge

/// After a pause, examine both endpoints again. Rejected liquid stays at its source and adds no impulse
/// or visible motion.
/datum/liquid_flow_step/book(datum/liquid_transfer/transfer, amount)
	var/datum/liquid_contact/source = transfer.source
	var/datum/liquid_contact/target = transfer.target
	if(!source || !target)
		return book_port(transfer, amount)
	// A seal anywhere on the pressure path stops a rise, even if the direct air path between decks stays
	// open.
	var/vertical = transfer.vertical
	var/rising = vertical && source.pool
	var/lost_pressure = rising && (pressure_revision != SSliquids.pressure_revision || !source.pool.pressure_immutable)
	var/turf/origin = source.tile
	var/turf/destination = target.tile
	if(lost_pressure || !source.valid() || !target.valid() || !origin.atmos_adjacent_turfs?[destination] || !destination.atmos_adjacent_turfs?[origin])
		SSliquids.add_active_turf(origin)
		SSliquids.add_active_turf(destination)
		return 0
	var/obj/effect/abstract/liquid_turf/giver = source.liquid
	var/obj/effect/abstract/liquid_turf/receiver = target.liquid
	var/datum/liquid_mix/mix = giver.mix || source.pool.mix
	var/datum/from = source.pool || giver
	var/datum/liquid_stock/supply
	var/datum/liquid_stock/recipient
	var/datum/liquid_mix/other_mix
	var/datum/into
	if(!giver.immutable)
		supply = mix.holders?[from] || mix
		var/available = supply.volume
		// A manual withdrawal during a pause can empty the column. The snapshot also deducts earlier
		// transfers from the shared reservoir.
		if(rising && available < transfer.donor.ceiling && available < transfer.donor.volume)
			SSliquids.add_active_turf(origin)
			return 0
		amount = min(amount, available)
	if(receiver && !receiver.immutable)
		other_mix = receiver.mix || target.pool.mix
		into = target.pool || receiver
		recipient = other_mix.holders?[into] || other_mix
		amount = min(amount, transfer.receiver.capacity - recipient.volume)
	if(amount <= 0)
		return 0

	if(!vertical && !giver.immutable && !receiver?.immutable)
		if(!receiver)
			target.wet(mix, from, amount)
			receiver = target.liquid
		else
			// Most neighbors already connected during proposal. Only a merge can replace
			// the local stocks between checking capacity and paying this transfer.
			if(mix != other_mix)
				mix = mix.connect(from, into, other_mix)
				supply = mix.holders[from]
				recipient = mix.holders[into]
			supply.adjust_volume(-amount)
			recipient.adjust_volume(amount)
	else
		// A vertical pipe carries a proportional dose in one direction. Shared oceans keep their own
		// supply.
		var/list/dose = mix.get_amounts(amount)
		if(giver.immutable)
			SSliquids.external_in += amount
		else
			source.withdraw(amount)
		if(receiver?.immutable)
			SSliquids.volume_discarded += amount
		else
			target.receive(dose, mix.temperature, mix.blood_color, amount)
			receiver = target.liquid

	if(!QDELETED(receiver))
		if(transfer.surge && !receiver.immutable)
			receiver.surge_until = world.time + 2 SECONDS
		target.record(origin, -amount, vertical)
	source.record(destination, amount, vertical)
	return amount

/// Net flow controls appearance and movement. Total flow keeps a tile active even if opposite currents
/// cancel each other.
/obj/effect/abstract/liquid_turf/proc/publish_flow(datum/liquid_contact/point)
	var/previous_dir = flow_dir
	var/previous_speed = flow_speed
	out_flux = point.moved
	new_openings = NONE
	flow_falling = point.falling
	var/speed = sqrt(point.x_flow ** 2 + point.y_flow ** 2) / (2 * LIQUID_STEP_SECONDS)
	if(speed >= (flow_speed == LIQUID_FLOW_FAST ? LIQUID_FLOW_FAST_OFF : LIQUID_FLOW_FAST_ON))
		flow_speed = LIQUID_FLOW_FAST
	else if(speed >= (flow_speed == LIQUID_FLOW_STILL ? LIQUID_FLOW_SLOW_ON : LIQUID_FLOW_SLOW_OFF))
		flow_speed = LIQUID_FLOW_SLOW
	else
		flow_speed = LIQUID_FLOW_STILL
	if(flow_speed)
		var/angle = delta_to_angle(point.x_flow, point.y_flow)
		if(!flow_dir || abs(((angle - dir2angle(flow_dir) + 540) % 360) - 180) > 22.5 + LIQUID_FLOW_DIR_MARGIN)
			flow_dir = angle2dir(angle)
	else
		flow_dir = NONE

	var/units = get_volume()
	if(!units || (units < LIQUID_DRY_VOLUME && !flow_speed))
		SSliquids.volume_discarded += units
		qdel(src, TRUE)
		return
	// A steady trickle can keep its own depth while its neighbors fill.
	var/repaint_current = depth_step && LIQUID_HAS_WAVES(surface_class) && (flow_dir != previous_dir || flow_speed != previous_speed)
	var/check_edges = blend_mode == BLEND_ADD && liquid_state == LIQUID_STATE_PUDDLE && point.throughput
	// Only the water palette is determined by depth alone. An exchange can change a reagent's
	// tint at the same depth, and a repaint can pause after the height changes.
	if(repaint_current || check_edges || pending_exposure || pending_redraw || !depth_step || line_color || surface_class != mix.look.surface_class || height != units / LIQUID_HEIGHT_DIVISOR || depth_step != SSliquids.get_water_depth_step(mix.look, units))
		update_from_reagents(pending_exposure || repaint_current, check_edges, units)
	if(point.starting_volume < 25 && units > point.starting_volume && !point.has_port && (point.x_flow || point.y_flow))
		animate_front(point, units - point.starting_volume)
	if(pending_exposure)
		pending_exposure = FALSE
		ExposeMyTurf()
		if(QDELETED(src))
			return
	if(hold_steps)
		hold_steps--
		return
	if(point.has_port || flow_speed || flow_falling || point.throughput >= LIQUID_FLOW_SLOW_OFF * LIQUID_STEP_SECONDS)
		still_steps = 0
		return
	if(++still_steps >= LIQUID_SETTLE_STEPS)
		try_settle()

/// Reveal the new film from the incoming side. Slower seepage takes longer to
/// cross the tile. The client moves the mask while the solver keeps the full volume.
/obj/effect/abstract/liquid_turf/proc/animate_front(datum/liquid_contact/point, gain)
	PRIVATE_PROC(TRUE)
	var/direction = flow_dir || angle2dir(delta_to_angle(point.x_flow, point.y_flow))
	var/speed = gain / LIQUID_STEP_SECONDS
	if(!point.starting_volume && !point.falling)
		var/static/icon/front = icon('modular/modules/liquids/icons/obj/effects/water_front.dmi', "advance")
		var/start_x = direction & EAST ? -48 : (direction & WEST ? 48 : 0)
		var/start_y = direction & NORTH ? -48 : (direction & SOUTH ? 48 : 0)
		// These lengths are shared with the non-looping advancing crest sprites.
		var/duration = speed >= 20 ? 7 : (speed >= 8 ? 12 : (speed >= 3 ? 18 : 27))
		add_filter("water_front", 1, alpha_mask_filter(start_x, start_y, front))
		transition_filter("water_front", list("x" = 0, "y" = 0), duration, SINE_EASING)
		addtimer(CALLBACK(src, PROC_REF(end_water_front)), duration, TIMER_UNIQUE | TIMER_OVERRIDE)
		if(surface_class != LIQUID_SURFACE_CLEAR)
			return
		var/obj/effect/abstract/water_crest/crest = new(null)
		crest.plane = plane
		crest.setDir(direction)
		vis_contents += crest
		flick("advance[duration]", crest)

	// set_height() already splashes on large jumps.
	if(surface_class != LIQUID_SURFACE_CLEAR || gain > WATER_HEIGH_DIFFERENCE_DELTA_SPLASH * LIQUID_HEIGHT_DIVISOR)
		return
	if(speed < 2 || (speed < 8 && point.starting_volume >= 3))
		return
	var/strength = speed >= 20 ? 3 : (speed >= 8 ? 2 : 1)
	new /obj/effect/temp_visual/liquid_splash/wave(my_turf, icon, strength, direction)

/// Both the mask and the leading line belong to the water. Neither can outlive a spill.
/obj/effect/abstract/liquid_turf/proc/end_water_front()
	remove_filter("water_front")
	var/obj/effect/abstract/water_crest/crest = locate() in vis_contents
	if(crest)
		vis_contents -= crest
		qdel(crest)

/// A still front can join a compatible pool or form one with still neighbors. Exclude drain paths and
/// active falls.
/obj/effect/abstract/liquid_turf/proc/try_settle()
	var/datum/liquid_group/target
	var/head = get_head()
	for(var/turf/next as anything in my_turf.atmos_adjacent_turfs)
		var/obj/effect/abstract/liquid_turf/other = next.liquids
		if(!IS_LIQUID_SIDE(my_turf, next))
			if(GET_TURF_BELOW(my_turf) == next)
				if(!other || other.immutable || other.get_head(next) < LIQUID_HEIGHT_CONSIDER_FULL_TILE || next.lgroup?.pressure > get_depth() + LIQUID_SETTLE_HEAD)
					return
			continue
		if(!other)
			if(!istype(next, /turf/open/space) && get_depth() > LIQUID_SPREAD_MIN_DEPTH && head > next.liquid_height)
				return
			continue
		if(other.immutable)
			if(!other.matches_shore(next, head))
				return
			continue
		var/level = next.lgroup ? next.lgroup.get_level() : other.get_head()
		if(other.flow_speed || other.flow_falling || next.lgroup?.split)
			return
		// A rim at the upper limit cannot receive more water.
		if(abs(level - head) > LIQUID_SETTLE_HEAD && !(next.lgroup?.pressure_immutable && head >= LIQUID_HEIGHT_CONSIDER_FULL_TILE))
			return
		if(next.lgroup && (!target || length(next.lgroup.members) > length(target.members)))
			target = next.lgroup
	if(!target)
		target = new
	target.add_to_group(my_turf)
	SSliquids.add_active_turf(my_turf)

/// Visit at least one front after each pause. Stop at the time limit.
/datum/liquid_flow_step/proc/advance_batch(remaining_ms)
	batch_size = clamp(round(remaining_ms / LIQUID_FRONT_COST_MS), 1, LIQUID_FRONT_BATCH)
	return advance(batch_size)

/// Use one snapshot to reserve capacity, transfer liquid and publish results. Interruption tests use
/// prepare_only to stop after reservation.
/datum/liquid_flow_step/proc/advance(limit, prepare_only = FALSE)
	if(phase == SSLIQUIDS_RUN_TYPE_EDGES)
		while(index <= length(edges))
			if(limit-- <= 0)
				return FALSE
			check_edge(edges[index++])
		// A cut invalidates the mixture even if the cells have equal surface levels.
		while(length(SSliquids.cut_mixes))
			if(limit-- <= 0)
				return FALSE
			var/datum/liquid_mix/mix = SSliquids.cut_mixes[length(SSliquids.cut_mixes)]
			if(mix.holders)
				mix.separate(mix.holders[length(mix.holders)])
			else
				SSliquids.cut_mixes -= mix
		// The pressure, reservation and transfer passes each use a copy of the time budget. Read the
		// clock between passes.
		if(SSliquids.pressure_dirty)
			if(limit <= 0 || !SSliquids.run_pressure(budget = limit))
				return FALSE
			if(limit != INFINITY)
				return FALSE
		pressure_revision = SSliquids.pressure_revision
		if(region)
			// Keep the test order and use the same activation rules as the game.
			fronts = list()
			for(var/turf/tile as anything in region)
				if(tile.liquids && SSliquids.fronts[tile.liquids])
					fronts += tile.liquids
		else
			fronts = SSliquids.fronts.Copy()
		ports = SSliquids.ports.Copy()
		index = 1
		phase = SSLIQUIDS_RUN_TYPE_PROPOSE
	if(phase == SSLIQUIDS_RUN_TYPE_PROPOSE)
		while(index <= length(fronts))
			if(limit-- <= 0)
				return FALSE
			visit(fronts[index++])
		while(index <= length(fronts) + length(inlets))
			if(limit-- <= 0)
				return FALSE
			visit_inlet(inlets[index++ - length(fronts)])
		while(index <= length(fronts) + length(inlets) + length(ports))
			if(limit-- <= 0)
				return FALSE
			visit_port(ports[index++ - length(fronts) - length(inlets)])
		phase = SSLIQUIDS_RUN_TYPE_RESERVE
	if(phase == SSLIQUIDS_RUN_TYPE_RESERVE)
		if(!reserve(limit))
			return FALSE
		phase = SSLIQUIDS_RUN_TYPE_COMMIT
		if(prepare_only)
			return TRUE
		if(limit != INFINITY && length(transfers))
			return FALSE
	if(phase == SSLIQUIDS_RUN_TYPE_COMMIT)
		if(!commit(limit))
			return FALSE
		index = 1
		phase = SSLIQUIDS_RUN_TYPE_PUBLISH
		if(limit != INFINITY && length(transfers))
			return FALSE
	if(phase == SSLIQUIDS_RUN_TYPE_PUBLISH)
		while(index <= length(ordered_contacts))
			if(limit-- <= 0)
				return FALSE
			var/datum/liquid_contact/point = ordered_contacts[index++]
			if(!point.liquid || point.liquid.immutable || !point.valid())
				continue
			if(point.pool)
				point.liquid.new_openings = NONE
			else
				point.liquid.publish_flow(point)
				if(point.liquid.flow_speed && point.liquid.liquid_state >= LIQUID_STATE_ANKLES)
					collect_drifters(point)
		funnel_pools = SSliquids.funnel_pools.Copy()
		phase = SSLIQUIDS_RUN_TYPE_FUNNELS
	if(!run_funnels(limit))
		return FALSE
	if(ports)
		SEND_SIGNAL(SSliquids, COMSIG_LIQUID_PORTS_FINISHED, src)
		ports = null
	return TRUE
