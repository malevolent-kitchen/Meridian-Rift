/datum/controller/subsystem/machines
	/// Keep the same set of SMES across machinery subsystem pauses.
	VAR_PRIVATE/list/charging_smes

/datum/powernet
	/// Joules protected from routine APC charging this tick. Real loads may still spend them.
	var/smes_reserve = 0
	/// Match the original 100 J threshold for returning excess energy.
	var/const/minimum_smes_refund = 100
	/// Output offers in joules, recorded only if a refund is possible.
	var/list/smes_offers
	/// Estimated demand per bank before other storage has finished charging.
	VAR_PRIVATE/projected_output_share

/obj/machinery/power/smes
	/// Joules actually drawn from the input terminal this tick.
	var/input_used = 0
	/// Charge level shown on the most recent overlay.
	VAR_PRIVATE/displayed_charge
	/// Output state before discharge. Input settles later in the same tick.
	VAR_PRIVATE/previous_outputting

/// Leave up to half the surplus for SMES. An APC restoring environmental service
/// can still spend half of that reserve.
/datum/controller/subsystem/machines/proc/reserve_smes_charge(list/units)
	for(var/obj/machinery/power/smes/unit as anything in units)
		var/datum/powernet/grid = unit.terminal?.powernet
		if(!grid)
			continue
		var/limit = (grid.avail - grid.load) * 0.5
		if(grid.smes_reserve < limit)
			grid.smes_reserve = min(limit, grid.smes_reserve + unit.input_demand())

/// Recheck terminal connections and charge after machinery has run. The subsystem
/// can pause between reserving energy and distributing it.
/datum/controller/subsystem/machines/proc/distribute_smes_charge(list/units)
	var/list/requests_by_grid
	for(var/obj/machinery/power/smes/unit as anything in units)
		if(QDELETED(unit))
			continue
		unit.input_available = unit.input_attempt && unit.is_operational && unit.terminal ? unit.terminal.surplus() : 0
		var/request = unit.input_available > 0 ? unit.input_demand(TRUE) : 0
		if(!request)
			unit.accept_input(0)
			continue
		LAZYINITLIST(requests_by_grid)
		LAZYSET(requests_by_grid[unit.terminal.powernet], unit, request)

	for(var/datum/powernet/grid, requests in requests_by_grid)
		grid.charge_smes(requests)

/// Cap each grant against the remaining supply, including single-precision rounding.
/datum/powernet/proc/charge_smes(list/requests)
	var/available = avail - load
	var/share = values_sum(requests) <= available ? available : smes_share_limit(requests, available)
	for(var/obj/machinery/power/smes/unit, request in requests)
		if(QDELETED(unit) || unit.terminal?.powernet != src)
			continue
		var/grant = min(request, share, max(0, avail - load))
		var/overdraft = load + grant - avail
		if(overdraft > 0)
			grant = max(0, grant - overdraft)
		unit.accept_input(grant)

/// Split energy equally. When a smaller request is satisfied, divide its unused
/// portion among those still waiting. Each pass removes at least one request.
/proc/smes_share_limit(list/requests, available)
	if(available <= 0)
		return 0
	var/pending = length(requests)
	if(pending <= 1)
		return available
	var/share = available / pending
	while(pending > 1)
		var/remaining = available
		var/waiting = 0
		for(var/unit, request in requests)
			if(request <= share)
				remaining -= request
			else
				waiting++
		if(!waiting || waiting >= pending)
			break
		pending = waiting
		share = remaining / waiting

	return share

/// Share demand left after generation. Splitting refunds evenly could refund
/// a small bank's entire contribution while larger banks carry the load.
/datum/powernet/proc/smes_output_share(excess)
	var/total = 0
	for(var/obj/machinery/power/smes/unit, offer in smes_offers)
		if(QDELETED(unit) || unit.powernet != src || !unit.is_operational || !unit.outputting)
			smes_offers -= unit
			continue
		total += offer
	if(excess <= minimum_smes_refund)
		return total
	return smes_share_limit(smes_offers, total - excess)

/// Leave room for expected refunds so an idle branch does not bill its source.
/datum/powernet/proc/expected_smes_refund(obj/machinery/power/smes/unit)
	if(isnull(projected_output_share))
		projected_output_share = smes_output_share(avail - load)
	return max(0, smes_offers[unit] - projected_output_share)

/// Other branches may have spent the projected refund. Settle against the final load.
/datum/powernet/proc/restore_smes_charge()
	var/share = smes_output_share(netexcess)
	for(var/obj/machinery/power/smes/unit as anything in smes_offers)
		unit.restore(share)
	smes_offers = null
	projected_output_share = null

/// A portable connector can be empty and damage can reduce a cell's capacity.
/obj/machinery/power/smes/proc/input_demand(after_output = FALSE)
	if(!is_operational || !input_attempt || !(datum_flags & DF_ISPROCESSING) || terminal?.master != src)
		return 0
	if(powernet == terminal.powernet && output_attempt && output_level > 0)
		return 0
	var/limit = power_to_energy(min(input_level, input_level_max))
	if(limit <= 0)
		return 0
	var/space = 0
	if(after_output && output_used && powernet?.smes_offers)
		space -= powernet.expected_smes_refund(src)
	for(var/obj/item/stock_parts/power_store/cell in component_parts)
		space += cell.maxcharge - cell.charge
		if(space >= limit)
			return limit
	return max(0, space)

/// Infinite cells cannot use a share of the grid's energy.
/obj/machinery/power/smes/magical/input_demand(after_output = FALSE)
	return 0

/// Bill the terminal only for energy the cells accepted.
/obj/machinery/power/smes/proc/accept_input(amount)
	var/previously_charging = inputting
	input_used = amount > 0 ? adjust_charge(amount) : 0
	inputting = input_used > 0
	if(inputting)
		terminal.add_load(input_used)
	if(!is_operational)
		return
	var/mode_changed = previously_charging != inputting || previous_outputting != outputting
	// Show mode changes immediately, but wait for an outstanding refund before comparing charge levels.
	var/check_level = (input_used || output_used) && !powernet?.smes_offers?[src]
	if(mode_changed || (check_level && displayed_charge != chargedisplay()))
		update_appearance(UPDATE_OVERLAYS)
