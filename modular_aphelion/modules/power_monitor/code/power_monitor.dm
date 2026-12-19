/// Both consoles use the cable under the host, or the room APC if there is no cable.
/proc/power_monitor_network(atom/host)
	var/turf/position = get_turf(host)
	if(!position)
		return null
	var/obj/structure/cable/cable = locate() in position
	if(cable)
		return cable.powernet
	var/area/room = position.loc
	var/obj/machinery/power/apc/controller = room.apc
	if(controller && controller.terminal?.master == controller)
		return controller.terminal.powernet

/// Collect the grids in display order, starting at the console. Include both ends
/// of each SMES so downstream consoles can see the same system as Engineering.
/proc/power_monitor_version(turf/position, datum/powernet/local_network, list/networks, list/storage)
	var/list/versions = list(position?.x, position?.y, position?.z)
	if(local_network)
		networks += local_network

	// Walk by index because each grid can add more grids to the queue.
	for(var/index = 1, index <= length(networks), index++)
		var/datum/powernet/network = networks[index]
		var/datum/power_meter/meter = network.get_meter()
		versions += meter.id
		for(var/obj/machinery/power/smes/bank as anything in meter.storage)
			if(storage)
				storage |= bank
			var/datum/powernet/other = bank.powernet
			if(other == network)
				other = bank.terminal?.master == bank ? bank.terminal.powernet : null
			if(other)
				networks |= other
	return jointext(versions, "-")

/// The two console types share the same TGUI refresh rules.
/datum/power_monitor
	/// Host coordinates and grid IDs in the last layout sent to every open window.
	var/version
	/// Whether the current layout includes station floor plans.
	VAR_PRIVATE/has_decks = FALSE
	/// A wiring change can reuse the floor plans already in the window.
	VAR_PRIVATE/reuse_decks = FALSE

/// New windows and manual refreshes need the entire floor plan.
/datum/power_monitor/proc/layout(atom/host)
	var/list/payload = power_monitor_data(host, include_layout = TRUE, include_decks = !reuse_decks)
	var/layout_version = payload["powerLayout"]["version"]
	if(isnull(version) || !length(host.open_uis))
		version = layout_version
		has_decks = !!length(payload["powerDecks"])
	else if(version != layout_version)
		// NTOS can reopen the program in an existing window before the next machinery tick.
		version = "pending"
		has_decks = FALSE
	return payload

/// Keep history running with no viewers. Only the foreground program can refresh windows.
/datum/power_monitor/proc/update_grid(atom/host, active = TRUE)
	var/datum/powernet/local_network = power_monitor_network(host)
	var/connected = !!local_network
	var/has_viewers = active && length(host.open_uis)
	// One console can keep the entire connected system recording for this tick.
	if(!has_viewers && (!connected || (local_network.meter?.id && local_network.meter.last_read == world.time)))
		return connected
	var/turf/position = get_turf(host)
	var/new_version = power_monitor_version(position, local_network, list())
	if(!has_viewers || version == new_version)
		return connected
	// TGUI drops full updates sent before a window is ready.
	for(var/datum/tgui/viewer as anything in host.open_uis)
		if(!viewer.initialized && !viewer.closing)
			return connected
	version = new_version
	var/show_decks = connected && is_station_level(position.z)
	reuse_decks = has_decks && show_decks
	has_decks = show_decks
	host.update_static_data_for_all_viewers()
	reuse_decks = FALSE
	return connected

/// Live rows use the same order as the pins in the matching static layout.
/proc/power_monitor_data(atom/host, include_layout = FALSE, include_decks = TRUE)
	var/turf/position = get_turf(host)
	var/list/networks = list()
	var/list/storage = list()
	var/version = power_monitor_version(position, power_monitor_network(position), networks, storage)
	var/list/grids = new/list(length(networks))
	var/list/banks = new/list(length(storage))
	var/on_station = include_layout && length(networks) && is_station_level(position.z)

	var/watts_per_joule = energy_to_power(1)
	var/index = 0
	for(var/datum/powernet/network as anything in networks)
		var/datum/power_meter/meter = network.meter
		grids[++index] = include_layout ? meter.layout(network, on_station) : meter.readings(network, watts_per_joule)

	index = 0
	for(var/obj/machinery/power/smes/bank as anything in storage)
		banks[++index] = include_layout ? bank.monitor_layout() : bank.monitor_readings(watts_per_joule)

	var/list/result = list("version" = version, "grids" = grids, "banks" = banks)
	if(!include_layout)
		return list("powerReadings" = result)

	result["origin"] = list(position?.x, position?.y, position?.z)
	if(!include_decks)
		return list("powerLayout" = result)
	var/list/decks = list()
	if(on_station)
		for(var/z in SSmapping.levels_by_trait(ZTRAIT_STATION))
			var/datum/minimap/map = get_minimap_for_z(z)
			decks += list(map.power_floor_data())
	return list("powerLayout" = result, "powerDecks" = decks)

/// Use the same representative sprites in AmpCheck and the console. Live values belong to the row.
/datum/asset/spritesheet_batched/power_monitor
	name = "power_monitor"

/datum/asset/spritesheet_batched/power_monitor/create_spritesheets()
	var/datum/universal_icon/junction = get_display_icon_for(/obj/structure/cable)
	junction.blend_icon(get_display_icon_for(/obj/machinery/power/terminal), ICON_OVERLAY)
	insert_icon("Grid", junction)
	insert_icon("SMES", get_display_icon_for(/obj/machinery/power/smes))

	var/datum/universal_icon/controller = get_display_icon_for(/obj/machinery/power/apc)
	for(var/state in list(
		"apcox-1",
		"apco3-[APC_FULLY_CHARGED]",
		"apco0-[APC_CHANNEL_AUTO_ON]",
		"apco1-[APC_CHANNEL_AUTO_ON]",
		"apco2-[APC_CHANNEL_AUTO_ON]",
	))
		controller.blend_icon(uni_icon(controller.icon_file, state, frame = 1), ICON_OVERLAY)
	insert_icon("APC", controller)

/obj/machinery/computer/monitor/ui_assets(mob/user)
	return list(get_asset_datum(/datum/asset/spritesheet_batched/power_monitor))

/datum/computer_file/program/power_monitor/ui_assets(mob/user)
	return list(get_asset_datum(/datum/asset/spritesheet_batched/power_monitor))
