#define POWER_HISTORY_LENGTH 60
#define POWER_SAMPLE_INTERVAL (5 SECONDS)

/datum/powernet
	/// Created only when a console can reach this grid.
	var/datum/power_meter/meter

/// Keep recording while a console is connected, even if its window is closed.
/datum/powernet/proc/get_meter()
	if(!meter)
		meter = new
	if(!meter.id)
		meter.refresh(src)
	meter.last_read = world.time
	return meter

/// The meter belongs to a grid. Consoles share its history and device order.
/datum/power_meter
	/// Unique layout ID. A null ID means the next reader must refresh it.
	var/id
	/// Last time a console could reach this grid, including background programs.
	var/last_read
	/// Next graph sample time, also used to identify duplicate samples in TGUI.
	var/next_sample = 0
	/// Up to 60 supply and draw pairs in watts, oldest first.
	var/list/history = list()
	/// Supply and draw from the last completed machinery tick.
	VAR_PRIVATE/list/power
	/// APCs in display order. Null until the grid's devices have been scanned.
	VAR_PRIVATE/list/controllers
	/// SMES connected to this grid on either side.
	var/list/storage
	/// Each source maps to its component generators, or null for a single generator.
	VAR_PRIVATE/list/sources
	/// Source positions and labels in the same order as the generation readings.
	VAR_PRIVATE/list/source_pins
	/// Energy entering newavail this tick, by generator. Each buffer is allocated on its first contribution.
	var/list/generating
	/// Energy now available for loads, by generator.
	VAR_PRIVATE/list/supplying
	/// Energy supplied during the last completed tick, by generator.
	VAR_PRIVATE/list/output
	/// Last output after refunds, keyed by the SMES feeding this grid.
	var/list/settled_outputs
	/// Cable overlays by station level, built when the first viewer opens the map.
	VAR_PRIVATE/list/wiring
	/// One live packet shared by every viewer in the same world tick.
	VAR_PRIVATE/list/cached_readings
	/// World time when the live packet was built.
	VAR_PRIVATE/read_at

/// A cable edit can change the diagram without changing any connected machines.
/datum/power_meter/proc/wiring_changed()
	wiring = null
	id = null

/// Drop device references on disconnect. An unrelated change must preserve the last delivery.
/datum/power_meter/proc/devices_changed(obj/machinery/power/removed)
	if(removed)
		LAZYREMOVE(generating, removed)
		LAZYREMOVE(supplying, removed)
		LAZYREMOVE(output, removed)
		LAZYREMOVE(settled_outputs, removed)
	controllers = null
	storage = null
	sources = null
	source_pins = null
	cached_readings = null
	id = null

/// Rebuild the device order after a connection changes, keeping this grid's graph.
/datum/power_meter/proc/refresh(datum/powernet/network)
	/// Shared across grids so a replacement grid cannot reuse a window's layout ID.
	var/static/next_id = 0
	id = ++next_id
	if(controllers)
		return

	/// All meters use the same generator types. Coils and reactor arrays need separate grouping.
	var/static/list/generators = typecacheof(list(
		/obj/machinery/power/solar,
		/obj/machinery/power/port_gen,
		/obj/machinery/power/rtg,
		/obj/machinery/power/thermoelectric_generator,
		/obj/machinery/power/turbine/core_rotor,
		/obj/machinery/power/rbmk2,
		/obj/machinery/power/stirling_generator,
		/obj/machinery/power/colony_wind_turbine,
		/obj/machinery/power/micro_reactor,
		/obj/machinery/power/crystal,
	))
	controllers = list()
	var/list/collectors
	var/list/reactors
	for(var/obj/machinery/power/device as anything in network.nodes)
		if(istype(device, /obj/machinery/power/terminal))
			var/obj/machinery/power/terminal/terminal = device
			if(istype(terminal.master, /obj/machinery/power/apc))
				var/obj/machinery/power/apc/controller = terminal.master
				if(controller.terminal == terminal)
					controllers += controller
			else if(istype(terminal.master, /obj/machinery/power/smes))
				var/obj/machinery/power/smes/bank = terminal.master
				if(bank.terminal == terminal)
					LAZYOR(storage, bank)
		else if(istype(device, /obj/machinery/power/smes))
			LAZYOR(storage, device)
			if(isnull(settled_outputs?[device]))
				LAZYSET(settled_outputs, device, 0)
		else if(istype(device, /obj/machinery/power/energy_accumulator))
			var/obj/machinery/power/energy_accumulator/accumulator = device
			if(!accumulator.wants_powernet)
				continue
			if(istype(get_area(device), /area/station/engineering/supermatter/engine))
				LAZYADD(collectors, device)
			else
				add_source(device)
		else if(istype(device, /obj/machinery/power/rbmk2) && istype(get_area(device), /area/station/engineering/rbmk2/chamber))
			LAZYADD(reactors, device)
		else if(generators[device.type])
			add_source(device)
	if(collectors)
		group_collectors(collectors)
	if(reactors)
		group_reactors(reactors)

/// Group coils on this circuit by the nearest main crystal in their chamber.
/datum/power_meter/proc/group_collectors(list/collectors)
	var/list/crystals = SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/power/supermatter_crystal)
	var/list/by_engine = list()
	for(var/obj/machinery/power/collector as anything in collectors)
		var/area/chamber = get_area(collector)
		var/obj/machinery/power/supermatter_crystal/nearest
		for(var/obj/machinery/power/supermatter_crystal/crystal as anything in crystals)
			if(!crystal.is_main_engine || crystal.z != collector.z || get_area(crystal) != chamber)
				continue
			if(!nearest || get_dist(collector, crystal) < get_dist(collector, nearest))
				nearest = crystal
		// The collection circuit can remain in place after its crystal is gone.
		var/key = nearest || "[REF(chamber)]-[collector.z]"
		LAZYADD(by_engine[key], collector)
	for(var/engine, members in by_engine)
		add_source(members[1], members, istype(engine, /obj/machinery/power/supermatter_crystal) ? engine : null)

/// Separate reactor arrays can share a chamber and grid. Only adjacent sections form a unit.
/datum/power_meter/proc/group_reactors(list/reactors)
	while(length(reactors))
		var/obj/machinery/power/rbmk2/first = reactors[length(reactors)]
		reactors.len--
		var/area/chamber = get_area(first)
		var/list/array = list(first)
		for(var/index = 1, index <= length(array), index++)
			var/obj/machinery/power/rbmk2/unit = array[index]
			for(var/obj/machinery/power/rbmk2/other as anything in reactors)
				if(other.z != unit.z || abs(other.x - unit.x) + abs(other.y - unit.y) != 1 || get_area(other) != chamber)
					continue
				array += other
				reactors -= other
		add_source(first, array)

/// Capture supply and draw before reset replaces them with next tick's values.
/datum/power_meter/proc/finish_tick(datum/powernet/network)
	if(world.time > last_read + POWER_HISTORY_LENGTH * POWER_SAMPLE_INTERVAL)
		network.meter = null
		return

	// The next SMES process overwrites output_used with a fresh offer.
	for(var/obj/machinery/power/smes/bank as anything in settled_outputs)
		settled_outputs[bank] = bank.output_used

	// Generation enters newavail one tick before it can serve loads.
	var/list/previous = output
	output = supplying
	supplying = generating
	generating = previous
	LAZYCLEARLIST(generating)
	cached_readings = null
	power = list(round(energy_to_power(network.avail)), round(energy_to_power(network.load)))
	if(world.time < next_sample)
		return

	next_sample = world.time + POWER_SAMPLE_INTERVAL
	if(length(history) >= POWER_HISTORY_LENGTH)
		history.Cut(1, 2)
	history += list(power)

/// APC states are live. Generator totals correspond to the same tick as supply and draw.
/datum/power_meter/proc/readings(datum/powernet/network, watts_per_joule = energy_to_power(1))
	if(cached_readings && read_at == world.time)
		return cached_readings

	var/list/areas = new/list(length(controllers))
	var/index = 0
	for(var/obj/machinery/power/apc/controller as anything in controllers)
		// Four two-bit modes keep the frequent packet small without losing manual channel settings.
		var/modes = controller.charging | (controller.equipment << 2) | (controller.lighting << 4) | (controller.environ << 6)
		var/obj/item/stock_parts/power_store/cell = controller.cell
		// Calling percent() for every APC nearly doubles the time to build these rows.
		var/capacity = cell?.maxcharge
		var/percent = capacity ? round(100 * cell.charge / capacity, 1) : 0
		areas[++index] = list(percent, round(controller.lastused_total * watts_per_joule), modes)

	var/list/generation = new/list(length(sources))
	index = 0
	for(var/obj/machinery/power/source, members in sources)
		var/joules = 0
		if(members)
			for(var/obj/machinery/power/device as anything in members)
				joules += output?[device]
		else
			joules = output?[source] || 0
		generation[++index] = round(joules * watts_per_joule)
	read_at = world.time
	cached_readings = list(
		"sample" = next_sample,
		"samplePower" = length(history) ? history[length(history)] : null,
		"power" = power || list(round(energy_to_power(network.avail)), round(energy_to_power(network.load))),
		"areas" = areas,
		"generation" = generation,
	)
	return cached_readings

/// Rotating a SMES can leave a terminal connected to the grid but owned by another machine.
/obj/machinery/power/smes/proc/input_grid()
	if(terminal?.master == src)
		return terminal.powernet

/// Read the installed cells because damage can reduce capacity between part replacements.
/obj/machinery/power/smes/proc/monitor_readings(watts_per_joule = energy_to_power(1))
	var/stored = 0
	var/capacity = 0
	for(var/obj/item/stock_parts/power_store/cell in component_parts)
		stored += cell.charge
		capacity += cell.maxcharge
	var/discharge = powernet?.meter?.settled_outputs?[src]
	return list(
		capacity ? round(100 * (stored / capacity), 1) : 0,
		input_grid() ? round(input_used * watts_per_joule) : 0,
		round((discharge || 0) * watts_per_joule),
	)

/// Reassigning an existing terminal changes the grid even if the cables stay in place.
/obj/machinery/power/terminal/proc/set_master(obj/machinery/power/owner)
	if(master == owner)
		return
	master = owner
	powernet?.meter?.devices_changed()

#undef POWER_SAMPLE_INTERVAL
#undef POWER_HISTORY_LENGTH
