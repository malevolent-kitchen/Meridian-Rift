/// Whatever draws static power is paid for by the area it is in, for as long as it exists
/datum/unit_test/static_power_transfer/Run()
	var/turf/place = get_step(run_loc_floor_bottom_left, NORTH)
	var/original_type = place.type
	var/area/room = get_area(place)
	var/area/destination = GLOB.areas_by_type[/area/centcom/central_command_areas/supplypod/supplypod_temp_holding]
	var/list/room_start = room.energy_usage.Copy()
	var/list/destination_start = destination.energy_usage.Copy()

	var/obj/machinery/holopad/pad = allocate(/obj/machinery/holopad)
	// The pad is idle, so what it would use while active has no effect yet
	pad.update_mode_power_usage(ACTIVE_POWER_USE, pad.active_power_usage * 2)
	place = place.ChangeTurf(/turf/open/floor/circuit)
	var/obj/machinery/light/floor/transport/lamp = allocate(/obj/machinery/light/floor/transport, place)
	lamp.set_on(TRUE)
	// Start at full brightness, a light that changes on the way over can burn out
	lamp.set_light(lamp.brightness, lamp.bulb_power, lamp.bulb_colour)
	var/list/room_powered = room.energy_usage.Copy()

	set_turf_to_area(place, destination)
	var/list/room_moved = room.energy_usage.Copy()
	var/list/destination_moved = destination.energy_usage.Copy()
	qdel(lamp)
	qdel(pad)
	place = place.ChangeTurf(original_type)
	var/list/destination_end = destination.energy_usage.Copy()
	set_turf_to_area(place, room)

	TEST_ASSERT(room_powered[AREA_USAGE_STATIC_EQUIP] > room_start[AREA_USAGE_STATIC_EQUIP], "The idle holopad draws no power.")
	TEST_ASSERT_EQUAL(room.energy_usage[AREA_USAGE_STATIC_EQUIP] - room_start[AREA_USAGE_STATIC_EQUIP], 0, "The room is paying for a holopad that is gone.")
	var/draw = room_powered[AREA_USAGE_STATIC_LIGHT] - room_start[AREA_USAGE_STATIC_LIGHT]
	TEST_ASSERT(draw > 0, "The light and the floor draw no power.")
	TEST_ASSERT_EQUAL(room_moved[AREA_USAGE_STATIC_LIGHT] - room_start[AREA_USAGE_STATIC_LIGHT], 0, "The old area is still paying for the light or the floor.")
	TEST_ASSERT_EQUAL(destination_moved[AREA_USAGE_STATIC_LIGHT] - destination_start[AREA_USAGE_STATIC_LIGHT], draw, "The new area is not paying for the light and the floor.")
	TEST_ASSERT_EQUAL(destination_end[AREA_USAGE_STATIC_LIGHT] - destination_start[AREA_USAGE_STATIC_LIGHT], 0, "The new area is paying for a light or a floor that is gone.")
