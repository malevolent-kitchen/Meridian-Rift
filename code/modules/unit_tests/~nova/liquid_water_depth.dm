/// Water changes shade between gameplay thresholds. A pool must show the same tint after a share, a
/// withdrawal or a change in composition.
/datum/unit_test/liquid_water_depth

/// Current and lamp overlays can follow the displacement map in the appearance.
/datum/unit_test/liquid_water_depth/proc/water_layer(obj/effect/abstract/liquid_turf/water, plane, layer)
	for(var/overlay as anything in water.overlays)
		var/mutable_appearance/part = new(overlay)
		if(part.plane == MUTATE_PLANE(plane, water) && (isnull(layer) || part.layer == layer))
			return part

/datum/unit_test/liquid_water_depth/Run()
	var/turf/first = run_loc_floor_bottom_left
	var/turf/second = get_step(first, EAST)
	first.add_liquid(/datum/reagent/water, 120, no_react = TRUE)
	var/obj/effect/abstract/liquid_turf/water = first.liquids
	TEST_ASSERT_EQUAL(water.liquid_state, LIQUID_STATE_ANKLES, "120 u should be ankle deep")
	TEST_ASSERT_EQUAL(water.blend_mode, BLEND_ADD, "Clear water must preserve the underlying floor")
	TEST_ASSERT_NULL(water_layer(water, GAME_PLANE, TABLE_LAYER + 0.05), "An extra band is painting across empty floor")
	var/shallow_color = water.color
	var/mutable_appearance/shallow_band = water_layer(water, GAME_PLANE, ABOVE_MOB_LAYER)
	TEST_ASSERT_EQUAL(shallow_band?.icon_state, "level11_bottom", "Incorrect 120 u waterline")

	// A share changes the tint of both tiles. Each remains at ankle depth.
	second.add_liquid(/datum/reagent/water, 140, no_react = TRUE)
	var/datum/liquid_group/pool = new
	pool.add_to_group(first)
	pool.add_to_group(second)
	pool.share()
	TEST_ASSERT_EQUAL(water.liquid_state, LIQUID_STATE_ANKLES, "A shade change moved the gameplay threshold")
	TEST_ASSERT_NOTEQUAL(water.color, shallow_color, "Sharing left the pale tint on the first tile")
	TEST_ASSERT_EQUAL(second.liquids.color, water.color, "Tiles in the same pool disagree on depth")
	var/mutable_appearance/deeper_band = water_layer(water, GAME_PLANE, ABOVE_MOB_LAYER)
	TEST_ASSERT_EQUAL(deeper_band?.icon_state, "level12_bottom", "The waterline should rise one pixel within ankle depth")
	TEST_ASSERT_EQUAL(deeper_band.alpha, shallow_band.alpha, "The deeper band changed the tint strength")
	TEST_ASSERT_EQUAL(deeper_band.blend_mode, BLEND_INSET_OVERLAY, "The contact line must be clipped to standing objects")

	// Use a plane group for the first and last slices. Include offset zero.
	var/datum/plane_master_group/hudless/planes = allocate(/datum/plane_master_group/hudless)
	var/atom/movable/screen/plane_master/floor/floor_plane = planes.plane_masters[MUTATE_PLANE(FLOOR_PLANE, first)]
	var/offset = GET_TURF_PLANE_OFFSET(first)
	var/previous_count = SSliquids.refracting_tiles[offset] || 0
	floor_plane.set_water_refraction(TRUE)
	water.set_smoothed_icon_state(ALL_SMOOTHING_JUNCTIONS)
	var/mutable_appearance/map_slice = water_layer(water, WATER_REFRACTION_PLANE)
	TEST_ASSERT_NOTNULL(map_slice, "Missing refraction behind the animated surface")
	TEST_ASSERT_EQUAL(map_slice.plane, MUTATE_PLANE(WATER_REFRACTION_PLANE, first), "The map must follow the water's z offset")
	TEST_ASSERT_EQUAL(map_slice.blend_mode, BLEND_OVERLAY, "The displacement map inherited the pool tint")
	TEST_ASSERT_EQUAL(SSliquids.refracting_tiles[offset], previous_count + 1, "An interior tile should provide one slice")
	TEST_ASSERT_NOTNULL(floor_plane.get_filter("water_refraction"), "The first slice didn't enable the floor filter")
	floor_plane.set_water_refraction(FALSE)
	TEST_ASSERT_NULL(floor_plane.get_filter("water_refraction"), "Turning off refraction left the filter behind")
	floor_plane.set_water_refraction(TRUE)
	TEST_ASSERT_NOTNULL(floor_plane.get_filter("water_refraction"), "Turning on refraction over existing water didn't attach the filter")

	pool.remove_from_group(first)
	pool.remove_from_group(second)
	var/datum/reagents/scoop = water.take_reagents_flat(10)
	qdel(scoop)
	TEST_ASSERT_EQUAL(water.color, shallow_color, "Scooping across the shade boundary left the darker tint")
	water.remove_volume(60)
	TEST_ASSERT_EQUAL(water.liquid_state, LIQUID_STATE_PUDDLE, "60 u should be a puddle")
	TEST_ASSERT_EQUAL(water.blend_mode, BLEND_ADD, "Shallow clear water should also preserve the floor")
	TEST_ASSERT_EQUAL(water.depth_step, 60, "The puddle kept the deep water tint")
	TEST_ASSERT(water.alpha < shallow_band.alpha, "The puddle is too opaque")

	TEST_ASSERT_EQUAL(SSliquids.refracting_tiles[offset], previous_count, "Draining the pool left a displacement slice behind")
	if(!previous_count)
		TEST_ASSERT_NULL(floor_plane.get_filter("water_refraction"), "The last slice left the floor filter active")

	// The water stays clear and at ankle depth. Neither state nor surface changes can force a redraw.
	second.add_liquid(/datum/reagent/consumable/ethanol, 10, no_react = TRUE)
	var/obj/effect/abstract/liquid_turf/mixed = second.liquids
	TEST_ASSERT_EQUAL(mixed.surface_class, LIQUID_SURFACE_CLEAR, "The test mixture must stay clear")
	TEST_ASSERT_EQUAL(mixed.liquid_state, LIQUID_STATE_ANKLES, "The mixture should still be ankle deep")
	TEST_ASSERT_EQUAL(mixed.blend_mode, initial(mixed.blend_mode), "The mixture kept the deep water blend")
	TEST_ASSERT_EQUAL(mixed.alpha, SSliquids.get_pool_alpha(LIQUID_STATE_ANKLES, mixed.get_mix().look.opacity), "The mixture kept the deep water alpha")
	var/mutable_appearance/mixed_band = water_layer(mixed, GAME_PLANE, ABOVE_MOB_LAYER)
	TEST_ASSERT(islist(mixed_band.color), "The mixture kept pure water's tint")

	first.add_liquid(/datum/reagent/water, 100, no_react = TRUE)
	TEST_ASSERT_EQUAL(SSliquids.refracting_tiles[offset], previous_count + 1, "Refilling the pool lost the displacement map")

	// At 190 u the waterline moves. The tint and refraction must stay continuous through this transition.
	var/last_alpha = water.alpha
	for(var/volume in 165 to 215 step 5)
		first.add_liquid(/datum/reagent/water, 5, no_react = TRUE)
		TEST_ASSERT_EQUAL(water.liquid_state, volume < 190 ? LIQUID_STATE_ANKLES : LIQUID_STATE_WAIST, "Tint shifted the waterline at [volume] u")
		TEST_ASSERT(water.alpha > last_alpha && water.alpha - last_alpha <= 3, "Uneven water opacity at [volume] u")
		TEST_ASSERT_EQUAL(SSliquids.refracting_tiles[offset], previous_count + 1, "Waterline changed the refraction count")
		last_alpha = water.alpha
	qdel(water, TRUE)
	TEST_ASSERT_EQUAL(SSliquids.refracting_tiles[offset], previous_count, "Deleting the water left a displacement slice behind")

/datum/unit_test/liquid_water_depth/Destroy()
	var/turf/second = get_step(run_loc_floor_bottom_left, EAST)
	qdel(run_loc_floor_bottom_left.liquids, TRUE)
	qdel(second.liquids, TRUE)
	return ..()
