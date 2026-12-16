/obj/machinery/modular_computer/preset/engineering/post_machine_initialize()
	. = ..()
	prepare_power_decks(z)

/obj/machinery/computer/monitor/post_machine_initialize()
	. = ..()
	prepare_power_decks(z)

/// Warm the shared minimaps once so the first viewer does not have to build every deck.
/proc/prepare_power_decks(console_z)
	set waitfor = FALSE
	/// Only the first station console needs to wait for the shuttles and prepare the decks.
	var/static/started = FALSE
	if(started || !is_station_level(console_z))
		return
	started = TRUE
	// Docked shuttles must have their baseturfs before the tactical map can exclude them.
	UNTIL(SSshuttle.initialized)
	for(var/z in SSmapping.levels_by_trait(ZTRAIT_STATION))
		CHECK_TICK
		var/datum/minimap/map = get_minimap_for_z(z)
		map.power_floor_data()

/datum/minimap
	/// One station floor plan per minimap, shared by every console.
	var/list/power_floor

/// Send one pixel per tile. The HUD's enlarged map would waste bandwidth.
/datum/minimap/proc/power_floor_data()
	if(!power_floor)
		var/icon/floor_plan = icon(base_map)
		floor_plan.Scale(base_map.Width() / MINIMAP_PIXEL_MULTIPLIER, base_map.Height() / MINIMAP_PIXEL_MULTIPLIER)
		power_floor = list(
			"z" = z,
			"x" = min_x,
			"y" = min_y,
			"width" = floor_plan.Width(),
			"height" = floor_plan.Height(),
			"image" = icon2base64(floor_plan),
		)
	return power_floor

/// Each pixel stores the union of cable directions for this grid at one tile.
/datum/power_meter/proc/cable_overlays(datum/powernet/network)
	if(wiring)
		return wiring

	var/alist/links = alist()
	for(var/obj/structure/cable/cable as anything in network.cables)
		if(!is_station_level(cable.z))
			continue
		var/turf/position = get_turf(cable)
		var/area/room = position.loc
		if(position.skip_minimap_rendering || room.skip_minimap_rendering || isshuttleturf(position))
			continue
		links[position] |= cable.linked_dirs & ALL_CARDINALS

	// One sparse PNG per deck compresses long cable runs without sending thousands of coordinates.
	var/alist/layers = alist()
	for(var/turf/position, directions in links)
		var/icon/layer = layers[position.z]
		if(!layer)
			layer = icon('icons/ui_icons/minimap/minimap.dmi')
			layers[position.z] = layer
		layer.DrawBox(rgb(directions, 0, 0), position.x, position.y)

	wiring = list()
	for(var/z, current_layer in layers)
		var/icon/layer = current_layer
		var/datum/minimap/map = get_minimap_for_z(z)
		var/list/floor_plan = map.power_floor_data()
		layer.Crop(map.min_x, map.min_y, map.min_x + floor_plan["width"] - 1, map.min_y + floor_plan["height"] - 1)
		wiring["[z]"] = icon2base64(layer)
	return wiring

/// Keep static positions and names out of live packets.
/datum/power_meter/proc/layout(datum/powernet/network, include_map)
	var/list/areas = new/list(length(controllers))
	var/index = 0
	for(var/obj/machinery/power/apc/controller as anything in controllers)
		areas[++index] = list(controller.area?.name || controller.name, controller.x, controller.y, controller.z, controller.area?.tacmap_color)
	return list(
		"id" = id,
		"history" = history,
		"areas" = areas,
		"sources" = source_pins || list(),
		"wires" = include_map ? cable_overlays(network) : list(),
	)

/// The crystal marks its collectors. Other groups use their centre tile.
/datum/power_meter/proc/add_source(obj/machinery/power/source, list/members, obj/machinery/power/supermatter_crystal/engine)
	var/label = istype(source, /obj/machinery/power/turbine/core_rotor) ? "Gas turbine" : source.name
	var/sprite = initial(source.icon)
	var/state = initial(source.icon_state)
	var/x = source.x
	var/y = source.y
	if(members)
		LAZYSET(sources, source, members)
		if(istype(source, /obj/machinery/power/energy_accumulator))
			label = "Supermatter Engine"
			sprite = /obj/machinery/power/supermatter_crystal::icon
			state = /obj/machinery/power/supermatter_crystal::icon_state
		else
			label = "RB-MK2 Reactor"
		if(engine)
			x = engine.x
			y = engine.y
		else
			x = 0
			y = 0
			for(var/obj/machinery/power/device as anything in members)
				x += device.x
				y += device.y
			x = round(x / length(members), 1)
			y = round(y / length(members), 1)
	else
		LAZYADD(sources, source)
	LAZYADD(source_pins, list(list(label, x, y, source.z, get_area_name(source), "[sprite]", state, source.dir)))

/// Grid IDs identify both ends of a SMES even when several banks run in parallel.
/obj/machinery/power/smes/proc/monitor_layout()
	var/datum/powernet/input = input_grid()
	return list(
		"name" = get_area_name(src) || name,
		"x" = x,
		"y" = y,
		"z" = z,
		"input" = input?.meter?.id,
		"output" = powernet?.meter?.id,
	)
