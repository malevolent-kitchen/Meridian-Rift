/// A positive port supplies a mixture in units per second. A negative port removes local liquid. Only
/// completed transfers consume the supply.
/datum/liquid_port
	var/turf/tile
	var/rate
	/// Extra fraction of local water that the drain requests each second.
	var/drain_fraction = 0
	var/remaining
	var/list/source_fractions
	var/source_temperature
	var/blood_color

/datum/liquid_port/New(turf/tile, rate, list/source_fractions, remaining, source_temperature = T20C, blood_color)
	src.tile = tile
	src.rate = rate
	src.remaining = remaining
	if(rate > 0)
		src.source_fractions = source_fractions?.Copy() || list(/datum/reagent/water = 1)
		src.source_temperature = source_temperature
		src.blood_color = blood_color
	if(isnull(remaining) || remaining > 0)
		SSliquids.ports[src] = TRUE

/datum/liquid_port/Destroy()
	SSliquids.ports -= src
	tile = null
	return ..()

/// Ports and pipes share one snapshot and the same limits at the receiver. The external endpoint gets a
/// new allowance each step.
/datum/liquid_flow_step/proc/visit_port(datum/liquid_port/port)
	if(!SSliquids.ports[port])
		return
	var/turf/tile = port.tile
	if(tile.liquids?.immutable || tile.lgroup?.split || (region && !(tile in region)))
		return
	var/supplying = port.rate > 0
	if(!supplying && !tile.liquids)
		return
	var/units = abs(port.rate)
	if(port.drain_fraction)
		units += port.drain_fraction * tile.liquids.get_volume()
	units *= LIQUID_STEP_SECONDS
	if(!isnull(port.remaining))
		units = min(units, port.remaining)
	if(units <= 0)
		return

	var/datum/liquid_contact/point = contact(tile)
	var/datum/liquid_transfer_cell/cell = point.reservoir || point
	// A blocked inlet cannot drive a current. Let the full room reach equilibrium.
	if(supplying && cell.volume >= cell.ceiling)
		return
	point.has_port = TRUE
	var/datum/liquid_transfer_cell/outside = new(supplying ? units : 0)
	var/datum/liquid_transfer/transfer
	if(supplying)
		transfer = request(outside, cell, units, rate_source = TRUE)
		transfer.target = point
	else
		outside.capacity = INFINITY
		transfer = request(cell, outside, units)
		transfer.source = point
	transfer.port = port

/// A drain loses its reservation after a weld, a move or deletion. A source can fill only to the ceiling,
/// even after an external change.
/datum/liquid_flow_step/proc/book_port(datum/liquid_transfer/transfer, amount)
	var/datum/liquid_port/port = transfer.port
	var/datum/liquid_contact/point = transfer.target || transfer.source
	if(!SSliquids.ports[port] || port.tile != point.tile || !point.valid())
		return 0
	if(!isnull(port.remaining))
		amount = min(amount, port.remaining)
	if(point.liquid)
		var/available = point.stock().volume
		amount = min(amount, transfer.rate_source ? transfer.receiver.ceiling - available : available)
	if(amount <= 0)
		return 0
	if(!isnull(port.remaining))
		port.remaining -= amount
		if(!port.remaining)
			SSliquids.ports -= port
	if(transfer.rate_source)
		var/list/dose = list()
		for(var/reagent_type, fraction in port.source_fractions)
			dose[reagent_type] = fraction * amount
		SSliquids.external_in += amount
		point.receive(dose, port.source_temperature, port.blood_color, amount)
	else
		point.withdraw(amount)
		SSliquids.external_out += amount
	if(!QDELETED(point.liquid))
		point.record(null, transfer.rate_source ? -amount : amount, FALSE)
	SEND_SIGNAL(port, COMSIG_LIQUID_PORT_TRANSFER, amount)
	return amount
