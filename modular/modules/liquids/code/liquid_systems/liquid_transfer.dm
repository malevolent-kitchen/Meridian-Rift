/// Each opening into one pool must use the same finite holder for the transfer pass.
/datum/liquid_transfer_cell
	var/volume
	/// A sample specifies composition only. It cannot limit the supply from a shared ocean.
	var/unlimited = FALSE
	var/floor_height
	/// Rate sources stop at this level. Other flows can use the extra space above it.
	var/ceiling
	var/capacity
	/// A reservoir uses its calculated surface as the head at each outlet.
	var/surface_units

/datum/liquid_transfer_cell/New(starting_volume, floor_height = 0)
	volume = starting_volume
	src.floor_height = floor_height
	ceiling = max(0, LIQUID_HEIGHT_CONSIDER_FULL_TILE - floor_height) * LIQUID_HEIGHT_DIVISOR
	// Keep the 5% allowance exact. In DM, 50 times 1.05 can round the shared limit down.
	capacity = max(0, LIQUID_HEIGHT_CONSIDER_FULL_TILE + LIQUID_OVERFILL_HEAD - floor_height) * LIQUID_HEIGHT_DIVISOR

/// Signed proposal between two fronts. Only a positive difference in depth can wet a dry shore.
/datum/liquid_transfer_cell/proc/horizontal_flux(datum/liquid_transfer_cell/other, last_flux = 0, step_seconds = 1, pipe_cap = LIQUID_PIPE_CAP)
	var/first_head = isnull(surface_units) ? floor_height * LIQUID_HEIGHT_DIVISOR + volume : surface_units
	var/other_surface = other.surface_units
	var/other_volume = other.volume
	var/second_head = isnull(other_surface) ? other.floor_height * LIQUID_HEIGHT_DIVISOR + other_volume : other_surface
	var/difference = first_head - second_head
	if(!other_volume && (volume <= LIQUID_HEIGHT_DIVISOR || difference <= 0))
		return 0
	if(!volume && (other_volume <= LIQUID_HEIGHT_DIVISOR || difference >= 0))
		return 0
	var/flux = LIQUID_PIPE_DAMP * last_flux + LIQUID_PIPE_GAIN * difference
	var/cap = pipe_cap * step_seconds
	// Only the donor's share can limit a signed proposal. A pool shares its supply at reservation.
	if(flux > 0)
		return isnull(surface_units) ? min(flux, cap, volume * LIQUID_PIPE_MAX_SHARE) : min(flux, cap)
	return isnull(other_surface) ? max(flux, -cap, -other_volume * LIQUID_PIPE_MAX_SHARE) : max(flux, -cap)

/// The upper cell owns this edge. Only pressure from an immutable source below can reverse a fall.
/datum/liquid_transfer_cell/proc/vertical_flux(datum/liquid_transfer_cell/below, immutable_pressure = 0, step_seconds = 1, last_flux = 0)
	if(below.volume < below.ceiling)
		return min(volume * LIQUID_FALL_SHARE, LIQUID_FALL_CAP * step_seconds)
	if(immutable_pressure <= 0)
		return 0
	var/difference = volume - immutable_pressure * LIQUID_HEIGHT_DIVISOR
	// Positive values indicate a fall. They cannot delay the next rise or move water beyond equilibrium.
	var/flux = LIQUID_PIPE_DAMP * min(last_flux, 0) + LIQUID_PIPE_GAIN * difference
	return min(0, max(flux, difference, -LIQUID_PIPE_CAP * step_seconds))

/// One request in one direction. If the reservation expires, the donor keeps the liquid.
/datum/liquid_transfer
	var/datum/liquid_transfer_cell/donor
	var/datum/liquid_transfer_cell/receiver
	var/requested
	var/rate_source
	var/offer = 0
	var/moved = 0

/datum/liquid_transfer/proc/cancel()
	requested = 0
	offer = 0
	moved = 0

/// A batch of transfers uses one snapshot. Each debit and its credit form one operation.
/datum/liquid_transfer_step
	var/list/transfers = list()
	var/next_transfer = 0
	var/reserve_index = 1
	var/offer_index = 1
	var/receiver_index = 1
	var/scale_index = 1
	var/list/demand = list()
	var/list/incoming = list()
	var/list/from_ports = list()
	/// A free-flowing wave can accept every request at once. Only contested cells and rate sources need scaling.
	var/needs_scaling = FALSE

/// Add one request per open edge. A source has a finite supply for this step.
/datum/liquid_transfer_step/proc/request(datum/liquid_transfer_cell/first, datum/liquid_transfer_cell/second, units, rate_source = FALSE)
	if(!units || first == second)
		return
	if(next_transfer || reserve_index > 1)
		CRASH("Cannot add a transfer while committing reserved water")
	var/datum/liquid_transfer/transfer = new
	transfer.donor = units > 0 ? first : second
	transfer.receiver = units > 0 ? second : first
	transfer.requested = abs(units)
	transfer.rate_source = rate_source
	// Reserve space for sources first. A fall cannot use their share below the ceiling.
	if(rate_source)
		transfers.Insert(1, transfer)
	else
		transfers += transfer
	return transfer

/// Apply the donor limit to all exits together. Then divide the available space at each receiver.
/datum/liquid_transfer_step/proc/reserve(limit = INFINITY)
	if(next_transfer)
		CRASH("Cannot replace a partially committed liquid transfer step")
	while(reserve_index <= length(transfers))
		if(limit-- <= 0)
			return FALSE
		var/datum/liquid_transfer/transfer = transfers[reserve_index++]
		transfer.moved = 0
		var/datum/liquid_transfer_cell/donor = transfer.donor
		var/datum/liquid_transfer_cell/receiver = transfer.receiver
		if(QDELETED(donor) || QDELETED(receiver))
			transfer.cancel()
			continue
		var/units = transfer.requested
		demand[donor] += units
		if(needs_scaling)
			continue
		incoming[receiver] += units
		if(transfer.rate_source || (!donor.unlimited && demand[donor] > donor.volume) || incoming[receiver] > receiver.capacity - receiver.volume)
			// A later edge can contest an earlier offer. Rebuild the incoming totals after limiting donors.
			needs_scaling = TRUE
			incoming.Cut()
			continue
		transfer.offer = units

	if(!needs_scaling)
		next_transfer = 1
		return TRUE

	while(offer_index <= length(transfers))
		if(limit-- <= 0)
			return FALSE
		var/datum/liquid_transfer/transfer = transfers[offer_index++]
		if(!transfer.requested)
			continue
		var/datum/liquid_transfer_cell/donor = transfer.donor
		transfer.offer = donor.unlimited ? transfer.requested : transfer.requested * min(1, donor.volume / demand[donor])
		incoming[transfer.receiver] += transfer.offer
		if(transfer.rate_source)
			from_ports[transfer.receiver] += transfer.offer

	// Scale the source subtotal first. Then divide the total available space.
	while(receiver_index <= length(incoming))
		if(limit-- <= 0)
			return FALSE
		var/datum/liquid_transfer_cell/receiver = incoming[receiver_index++]
		var/ports = from_ports[receiver] || 0
		var/admitted = min(ports, max(0, receiver.ceiling - receiver.volume))
		var/combined = incoming[receiver] - ports + admitted
		incoming[receiver] = combined > 0 ? min(1, max(0, receiver.capacity - receiver.volume) / combined) : 0
		if(ports)
			from_ports[receiver] = admitted / ports

	while(scale_index <= length(transfers))
		if(limit-- <= 0)
			return FALSE
		var/datum/liquid_transfer/transfer = transfers[scale_index++]
		if(!transfer.offer)
			continue
		transfer.offer *= incoming[transfer.receiver]
		if(transfer.rate_source)
			transfer.offer *= from_ports[transfer.receiver]
	next_transfer = 1
	return TRUE

/// The live pass also examines occupancy and updates both chemical holders.
/datum/liquid_transfer_step/proc/book(datum/liquid_transfer/transfer, amount)
	return amount

/// Return TRUE at completion. A pause, a closed edge or an external change cannot separate a debit from
/// its credit.
/datum/liquid_transfer_step/proc/commit(limit = INFINITY)
	if(!next_transfer)
		return TRUE
	while(next_transfer <= length(transfers))
		if(limit <= 0)
			return FALSE
		limit--
		var/datum/liquid_transfer/transfer = transfers[next_transfer++]
		var/datum/liquid_transfer_cell/donor = transfer.donor
		var/datum/liquid_transfer_cell/receiver = transfer.receiver
		if(!transfer.offer || QDELETED(donor) || QDELETED(receiver))
			continue
		var/cap = transfer.rate_source ? receiver.ceiling : receiver.capacity
		var/amount = min(transfer.offer, donor.unlimited ? INFINITY : donor.volume, cap - receiver.volume)
		if(amount <= 0)
			continue
		amount = book(transfer, amount)
		if(amount <= 0)
			continue
		if(!donor.unlimited)
			donor.volume -= amount
		if(!receiver.unlimited)
			receiver.volume += amount
		transfer.moved = amount
	next_transfer = 0
	reserve_index = 1
	offer_index = 1
	receiver_index = 1
	scale_index = 1
	needs_scaling = FALSE
	demand.Cut()
	incoming.Cut()
	from_ports.Cut()
	return TRUE
