/// Loaded only on demand. The existing lazy template loader reuses one reserved block.
/datum/lazy_template/wind_lab
	key = "vinde_wind_lab"
	map_name = "wind_lab"

/// Call after map initialization. Camera offsets are relative to the central crossroads.
/proc/load_wind_lab()
	var/datum/turf_reservation/lab = SSmapping.lazy_load_template(/datum/lazy_template/wind_lab::key)
	var/turf/start = lab.bottom_left_turfs[1]
	var/turf/center = locate(start.x + 14, start.y + 10, start.z)
	if(IsAdminAdvancedProcCall())
		to_chat(usr, span_notice("Wind laboratory [ADMIN_COORDJMP(center)]"))
	return center

/area/misc/testroom/wind_lab
	name = "Wind laboratory"

/area/misc/testroom/wind_lab/pressure
	name = "Pressure chamber"

/area/misc/testroom/wind_lab/garden
	name = "Wind garden"
	outdoors = TRUE

/// Each control owns a bounded batch. A reset leaves other players' items alone.
/obj/machinery/button/wind_lab
	name = "reload scraps"
	desc = "Press to replace the loose scraps for this experiment."
	skin = "-warning"
	dir = WEST
	pixel_x = -24
	/// The button keeps weak references to its scraps so a reset removes only those scraps.
	var/list/datum/weakref/samples = list()
	/// The button shares a five-second cooldown between refills and gusts.
	COOLDOWN_DECLARE(reload)

/obj/machinery/button/wind_lab/post_machine_initialize()
	. = ..()
	if(istype(get_area(src), /area/misc/testroom/wind_lab))
		refill()

/obj/machinery/button/wind_lab/add_context(atom/source, list/context, obj/item/held_item, mob/living/user)
	. = ..()
	if(!panel_open)
		context[SCREENTIP_CONTEXT_ALT_LMB] = "Load 100 scraps"
		return CONTEXTUAL_SCREENTIP_SET

/obj/machinery/button/wind_lab/click_alt(mob/user)
	if(panel_open || !can_interact(user))
		return CLICK_ACTION_BLOCKING
	add_fingerprint(user)
	return attempt_press(user, dense = TRUE) ? CLICK_ACTION_SUCCESS : CLICK_ACTION_BLOCKING

/obj/machinery/button/wind_lab/attempt_press(mob/user, require_id_check = TRUE, dense = FALSE)
	if(!COOLDOWN_FINISHED(src, reload) || !..(user, require_id_check))
		return FALSE
	if(!refill(dense))
		balloon_alert(user, "close the chamber first")
		return FALSE
	COOLDOWN_START(src, reload, 5 SECONDS)
	return TRUE

/obj/machinery/button/wind_lab/proc/refill(dense = FALSE)
	for(var/datum/weakref/sample as anything in samples)
		qdel(sample.resolve())
	samples.Cut()
	return TRUE

/// Convert a pixel position relative to a local origin to a tile and sub-tile offset.
/obj/machinery/button/wind_lab/proc/place_scrap(turf/origin, index, dx, dy)
	var/turf/place = locate(origin.x + round(dx / ICON_SIZE_X, 1), origin.y + round(dy / ICON_SIZE_Y, 1), origin.z)
	var/obj/effect/decal/cleanable/litter/scrap/piece = new(place, index)
	piece.pixel_x = dx - (place.x - origin.x) * ICON_SIZE_X
	piece.pixel_y = dy - (place.y - origin.y) * ICON_SIZE_Y
	samples += WEAKREF(piece)
	return piece

/// Keep the entire stress test in one pickup tile, at 100 distinct offsets.
/obj/machinery/button/wind_lab/proc/load_pile(turf/origin)
	for(var/i in 0 to 99)
		place_scrap(origin, i % 17, (i * 11) % 25 - 12, (i * 5) % 19 - 9)
	return TRUE

/obj/machinery/button/wind_lab/spill
	name = "recharge pressure chamber"
	desc = "Close both chamber doors, then press to reset the air and scraps. Open the glass partition to release the jet."

/obj/machinery/button/wind_lab/spill/refill(dense = FALSE)
	var/area/misc/testroom/wind_lab/pressure/chamber = get_area(src)
	if(!istype(chamber))
		return FALSE
	var/turf/threshold = locate(x - 1, y + 1, z)
	var/list/chamber_turfs = chamber.get_turfs_by_zlevel(z)
	for(var/turf/open/floor in chamber_turfs)
		for(var/obj/machinery/door/airlock/door in floor)
			if(!door.density || door.operating)
				return FALSE
	// At 293.15 K a 20.53 mol difference gives a 20 kPa drop across the partition.
	var/datum/gas_mixture/charge = SSair.parse_gas_string(GAS_O2 + "=26.34;" + GAS_N2 + "=98.19;TEMP=293.15")
	var/datum/gas_mixture/ambient = SSair.parse_gas_string(OPENTURF_DEFAULT_ATMOS)
	for(var/turf/open/floor in chamber_turfs)
		floor.copy_air(floor.x < threshold.x ? charge : ambient)
		floor.air_update_turf(FALSE, FALSE)

	. = ..()
	if(dense)
		return load_pile(get_step(threshold, EAST))
	/// Each pair gives the offsets in pixels from the threshold of the pressure chamber.
	var/static/list/offsets = list(
		list(-43, 7), list(-37, -6), list(-27, 0), list(-24, 11), list(-21, -10),
		list(-13, 7), list(-8, -9), list(0, 0), list(6, 12), list(12, -5),
		list(22, 7), list(29, -6), list(38, 2), list(22, 28), list(33, 35), list(42, 23),
		list(22, -28), list(33, -35), list(42, -23), list(54, 7), list(67, -11),
	)
	for(var/i in 1 to length(offsets))
		var/obj/effect/decal/cleanable/litter/scrap/piece = place_scrap(threshold, i - 1, offsets[i][1], offsets[i][2])
		piece.mass = 0.65 + (i * 7 % 13) * 0.045
		piece.roll = i * 2.137
		piece.transform = turn(matrix(0.8 + 0.16 * piece.mass, 0.95, MATRIX_SCALE), TODEGREES(piece.roll))

/obj/machinery/button/wind_lab/duct
	dir = EAST
	pixel_x = 24
	desc = "Press to reload the fan outlet. Click the fan to start it and Alt-click to reverse. The upper switch controls both north shutters."

/obj/machinery/button/wind_lab/duct/refill(dense = FALSE)
	. = ..()
	var/turf/outlet = locate(x + 2, y + 1, z)
	if(dense)
		return load_pile(outlet)
	for(var/i in 0 to 16)
		place_scrap(outlet, i, (i * 3) % 13 - 6, (i * 11) % 17 - 8)

/obj/machinery/button/wind_lab/cyclone
	name = "start wind tunnel"
	desc = "Press to lay fresh scraps and launch a tornado east across the garden. Ctrl-click for a westward gust through the snow, dust, stone chips and ash."

/obj/machinery/button/wind_lab/cyclone/add_context(atom/source, list/context, obj/item/held_item, mob/living/user)
	. = ..()
	if(!panel_open)
		context[SCREENTIP_CONTEXT_CTRL_LMB] = "Blow a westward gust"
		return CONTEXTUAL_SCREENTIP_SET

/obj/machinery/button/wind_lab/cyclone/click_ctrl(mob/user)
	if(panel_open || !can_interact(user) || !COOLDOWN_FINISHED(src, reload))
		return CLICK_ACTION_BLOCKING
	var/obj/effect/abstract/wind_breeze/breeze = locate() in get_step(src, NORTH)
	if(!breeze)
		return CLICK_ACTION_BLOCKING
	add_fingerprint(user)
	COOLDOWN_START(src, reload, 5 SECONDS)
	breeze.sweep(reverse = TRUE, strength = 2)
	return CLICK_ACTION_SUCCESS

/obj/machinery/button/wind_lab/cyclone/refill(dense = FALSE)
	. = ..()
	var/turf/start = get_step(src, NORTH)
	if(dense)
		return load_pile(get_step(start, EAST))
	for(var/i in 0 to 16)
		place_scrap(start, i, 24 + i * 15, (i * 37) % 81 - 40)

/obj/machinery/button/wind_lab/cyclone/attempt_press(mob/user, require_id_check = TRUE, dense = FALSE)
	. = ..()
	if(.)
		var/obj/effect/temp_visual/wind_vortex/tornado/column = new(get_step(src, NORTH))
		column.setDir(EAST)

/obj/machinery/button/wind_lab/rift
	desc = "Press to replenish the east side of the rift. Ctrl-click to cycle through a hairline leak, unstable opening, steady wind and manual control. Each experiment lasts 24 seconds. Alt-click the seam to take back control."
	/// The button can change the rift mode once every 1.5 seconds.
	COOLDOWN_DECLARE(mode_cooldown)

/obj/machinery/button/wind_lab/rift/add_context(atom/source, list/context, obj/item/held_item, mob/living/user)
	. = ..()
	if(!panel_open)
		context[SCREENTIP_CONTEXT_CTRL_LMB] = "Cycle rift mode"
		return CONTEXTUAL_SCREENTIP_SET

/obj/machinery/button/wind_lab/rift/click_ctrl(mob/user)
	if(panel_open || !can_interact(user) || !COOLDOWN_FINISHED(src, mode_cooldown))
		return CLICK_ACTION_BLOCKING
	var/obj/effect/portal/wind_rift/gate = locate() in locate(x + 3, y, z)
	if(!gate || gate.transitioning)
		return CLICK_ACTION_BLOCKING
	var/mode = "normal"
	switch(gate.rift_mode)
		if("normal")
			mode = "leak"
		if("leak")
			mode = "unstable"
		if("unstable")
			mode = "steady"
	if(!gate.set_rift_mode(mode))
		return CLICK_ACTION_BLOCKING
	add_fingerprint(user)
	COOLDOWN_START(src, mode_cooldown, 1.5 SECONDS)
	balloon_alert(user, mode == "normal" ? "manual control" : "[mode] for 24 seconds")
	return CLICK_ACTION_SUCCESS

/obj/machinery/button/wind_lab/rift/refill(dense = FALSE)
	. = ..()
	var/turf/focus = locate(x + 5, y, z)
	if(dense)
		return load_pile(get_step(focus, WEST))
	for(var/i in 0 to 16)
		place_scrap(focus, i, (i * 31) % 97 - 41, (i * 17) % 41 - 20)
