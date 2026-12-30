/// Updating the next projection's rate must leave the empty pad drawing idle power.
/datum/unit_test/holopad_idle_draw/Run()
	var/area/room = get_area(run_loc_floor_bottom_left)
	var/obj/machinery/holopad/pad = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/speaker = EASY_ALLOCATE()
	var/obj/effect/overlay/holo_pad_hologram/hologram = EASY_ALLOCATE()
	var/baseline = room.energy_usage[AREA_USAGE_STATIC_EQUIP]
	pad.set_holo(speaker, hologram)
	var/active = room.energy_usage[AREA_USAGE_STATIC_EQUIP]
	pad.clear_holo(speaker)
	TEST_ASSERT(active > baseline, "The holopad did not start a projection.")
	TEST_ASSERT_EQUAL(room.energy_usage[AREA_USAGE_STATIC_EQUIP], baseline, "Ending the projection lost the pad's idle draw.")

/// Reassigning a lit floor to another powered area transfers the draw even when its appearance does not change.
/datum/unit_test/circuit_floor_power_transfer/Run()
	var/turf/place = get_step(run_loc_floor_bottom_left, NORTH)
	var/original = place.type
	var/area/room = get_area(place)
	var/area/destination = GLOB.areas_by_type[/area/centcom/central_command_areas/supplypod/supplypod_temp_holding]
	var/start = room.energy_usage[AREA_USAGE_STATIC_LIGHT]
	var/before = destination.energy_usage[AREA_USAGE_STATIC_LIGHT]
	var/turf/open/floor/circuit/tile = place.ChangeTurf(/turf/open/floor/circuit)
	var/draw = room.energy_usage[AREA_USAGE_STATIC_LIGHT] - start
	set_turf_to_area(tile, destination)
	var/old_draw = room.energy_usage[AREA_USAGE_STATIC_LIGHT] - start
	var/new_draw = destination.energy_usage[AREA_USAGE_STATIC_LIGHT] - before
	set_turf_to_area(tile, room)
	tile.ChangeTurf(original)
	TEST_ASSERT(draw > 0, "The circuit floor did not light up.")
	TEST_ASSERT_EQUAL(old_draw, 0, "The previous area still powers the circuit floor.")
	TEST_ASSERT_EQUAL(new_draw, draw, "The destination did not pick up the circuit floor's draw.")
	TEST_ASSERT_EQUAL(room.energy_usage[AREA_USAGE_STATIC_LIGHT] - start, 0, "The original area retained a charge after replacement.")
	TEST_ASSERT_EQUAL(destination.energy_usage[AREA_USAGE_STATIC_LIGHT] - before, 0, "The destination retained a charge after replacement.")

/// Reassigning a lit fixture moves its charge. Deleting it releases that charge.
/datum/unit_test/light_fixture_power_transfer/Run()
	var/turf/place = get_step(run_loc_floor_bottom_left, NORTH)
	var/area/room = get_area(place)
	var/area/destination = GLOB.areas_by_type[/area/centcom/central_command_areas/supplypod/supplypod_temp_holding]
	var/start = room.energy_usage[AREA_USAGE_STATIC_LIGHT]
	var/before = destination.energy_usage[AREA_USAGE_STATIC_LIGHT]
	var/obj/machinery/light/floor/transport/lamp = allocate(__IMPLIED_TYPE__, place)
	lamp.set_on(TRUE)
	// Start at full brightness so entering the area cannot trigger a random bulb burnout.
	lamp.set_light(lamp.brightness, lamp.bulb_power, lamp.bulb_colour)
	var/draw = room.energy_usage[AREA_USAGE_STATIC_LIGHT] - start
	set_turf_to_area(place, destination)
	var/old_draw = room.energy_usage[AREA_USAGE_STATIC_LIGHT] - start
	var/new_draw = destination.energy_usage[AREA_USAGE_STATIC_LIGHT] - before
	lamp.moveToNullspace()
	var/unplaced_draw = lamp.static_power_used
	lamp.forceMove(place)
	var/restored_draw = destination.energy_usage[AREA_USAGE_STATIC_LIGHT] - before
	qdel(lamp)
	set_turf_to_area(place, room)
	TEST_ASSERT(draw > 0, "The light did not draw power.")
	TEST_ASSERT_EQUAL(old_draw, 0, "The previous area still powers the light.")
	TEST_ASSERT_EQUAL(new_draw, draw, "The destination did not pick up the light's draw.")
	TEST_ASSERT_EQUAL(unplaced_draw, 0, "A light outside the map should have no draw.")
	TEST_ASSERT_EQUAL(restored_draw, draw, "Returning the light did not restore its draw.")
	TEST_ASSERT_EQUAL(destination.energy_usage[AREA_USAGE_STATIC_LIGHT] - before, 0, "The deleted light left a charge behind.")
