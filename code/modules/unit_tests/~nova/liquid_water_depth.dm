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
	TEST_ASSERT_NULL(water_layer(water, GAME_PLANE, ABOVE_MOB_LAYER), "A fixed stripe still crosses gliding mobs")
	var/mutable_appearance/shallow_band = water_layer(water, GAME_PLANE, BELOW_MOB_LAYER)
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
	var/mutable_appearance/deeper_band = water_layer(water, GAME_PLANE, BELOW_MOB_LAYER)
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

	// A trace of another reagent must not bring back the tiled depth sprites.
	second.add_liquid(/datum/reagent/consumable/ethanol, 10, no_react = TRUE)
	var/obj/effect/abstract/liquid_turf/mixed = second.liquids
	TEST_ASSERT_EQUAL(mixed.surface_class, LIQUID_SURFACE_CLEAR, "The test mixture must stay clear")
	TEST_ASSERT_EQUAL(mixed.liquid_state, LIQUID_STATE_ANKLES, "The mixture should still be ankle deep")
	TEST_ASSERT_EQUAL(mixed.blend_mode, BLEND_ADD, "The clear pool lost its depth tint")
	TEST_ASSERT_EQUAL(mixed.icon, water.icon, "Clear water reverted to the old surface")
	TEST_ASSERT_NULL(water_layer(mixed, GAME_PLANE, ABOVE_MOB_LAYER), "The mixture gained a fixed stripe")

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

/// Commit and publication can land on different client frames, with smoothing in between.
/datum/unit_test/liquid_pool/deferred_water/Run()
	var/turf/source = run_loc_floor_bottom_left
	var/turf/edge = get_step(source, EAST)
	var/list/tiles = list(source, edge)
	isolate(tiles)
	source.add_liquid(/datum/reagent/water, 160, no_react = TRUE)
	var/datum/liquid_flow_step/flow = new(tiles)
	flow.advance(INFINITY, prepare_only = TRUE)
	flow.advance(1)
	TEST_ASSERT_EQUAL(flow.phase, SSLIQUIDS_RUN_TYPE_PUBLISH, "The transfer did not pause before publication")
	var/obj/effect/abstract/liquid_turf/water = edge.liquids
	TEST_ASSERT_NOTNULL(water, "The front did not reach the dry tile")
	TEST_ASSERT_EQUAL(water.alpha, 0, "The untinted puddle is visible before publication")
	water.set_smoothed_icon_state(WEST_JUNCTION)
	TEST_ASSERT_EQUAL(water.alpha, 0, "Smoothing exposed the untinted puddle")
	for(var/overlay as anything in water.overlays)
		var/mutable_appearance/part = new(overlay)
		TEST_ASSERT(!findtext(part.icon_state, "lip-"), "Smoothing exposed the lip before the water")
	flow.advance(INFINITY)
	TEST_ASSERT(water.alpha && water.color, "The advancing water stayed hidden after publication")
	TEST_ASSERT(water.get_filter("water_front"), "The first visible frame lost its moving shore")
	clear_liquid_test_tiles(tiles)
	source.add_liquid(/datum/reagent/consumable/milk, 160, no_react = TRUE)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(edge.liquids?.get_filter("water_front"), "An opaque spill lost its moving edge")
	TEST_ASSERT_NULL(locate(/obj/effect/abstract/water_crest) in edge.liquids.vis_contents, "Milk has a water crest")

/// A transfer can replace the mixture without changing either the height or the surface class.
/datum/unit_test/liquid_pool/clear_exchange/Run()
	var/turf/tile = run_loc_floor_bottom_left
	tile.add_liquid(/datum/reagent/consumable/ethanol, 120, no_react = TRUE)
	var/obj/effect/abstract/liquid_turf/liquid = tile.liquids
	var/datum/liquid_mix/mix = liquid.get_mix()
	mix.remove_amounts(list(/datum/reagent/consumable/ethanol = 100))
	mix.blend_in(list(/datum/reagent/water = 100), T20C)
	var/datum/liquid_contact/point = new
	point.starting_volume = 120
	liquid.publish_flow(point)
	TEST_ASSERT_EQUAL(liquid.blend_mode, BLEND_ADD, "A level exchange retained the previous reagent's tint")

/// A battery can still illuminate a corner after the tube itself goes dark.
/datum/unit_test/liquid_pool/water_lamp/Run()
	var/turf/floor = get_step(run_loc_floor_bottom_left, EAST)
	var/obj/machinery/light/lamp = EASY_ALLOCATE()
	lamp.status = LIGHT_OK
	lamp.setDir(WEST)
	lamp.on = TRUE
	lamp.set_light(lamp.brightness, lamp.bulb_power, lamp.bulb_colour)
	lamp.light.update_corners()
	floor.add_liquid(/datum/reagent/water, 160, no_react = TRUE)
	TEST_ASSERT_NOTNULL(floor.liquids.water_reflection, "The powered tube did not reflect")
	lamp.set_on(FALSE)
	TEST_ASSERT(lamp.low_power_mode && lamp.light, "The fixture did not switch to its battery")
	TEST_ASSERT_NULL(floor.liquids.water_reflection, "The old reflection survived the switch to emergency power")
	lamp.set_on(TRUE)
	TEST_ASSERT_NOTNULL(floor.liquids.water_reflection, "A quick restart did not restore the reflection")
	lamp.set_on(FALSE)
	lamp.use_emergency_power()
	lamp.light.update_corners()
	floor.liquids.refresh_water_reflection()
	TEST_ASSERT_NULL(floor.liquids.water_reflection, "The backup light produced a new reflection")
	lamp.set_on(TRUE)
	floor.liquids.set_smoothed_icon_state(ALL_SMOOTHING_JUNCTIONS)
	floor.add_liquid(/datum/reagent/consumable/ethanol, 200, no_react = TRUE)
	TEST_ASSERT_NOTNULL(floor.liquids.water_reflection, "A transparent mixture lost the powered light")
	TEST_ASSERT_NOTNULL(floor.liquids.refraction_offset, "A transparent mixture lost its displacement map")
	floor.add_liquid(/datum/reagent/consumable/milk, 400, no_react = TRUE)
	TEST_ASSERT_NULL(floor.liquids.water_reflection, "Milk reflected the lamp")
	TEST_ASSERT_NULL(floor.liquids.refraction_offset, "Milk distorted the floor")

/// Look at the rendered overlays so a stationary tile cannot substitute for the wader's own line.
/datum/unit_test/liquid_pool/waterline/proc/contact_line(mob/living/wader)
	for(var/overlay as anything in wader.overlays)
		var/mutable_appearance/part = new(overlay)
		if(part.blend_mode == BLEND_INSET_OVERLAY && findtext(part.icon_state, "level") == 1)
			return part.icon_state

/datum/unit_test/liquid_pool/waterline/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/next = get_step(start, NORTH)
	var/mob/living/carbon/human/consistent/wader = EASY_ALLOCATE()
	start.add_liquid(/datum/reagent/water, 120, no_react = TRUE)
	TEST_ASSERT_EQUAL(contact_line(wader), "level11_bottom", "The wader has no moving waterline")
	start.add_liquid(/datum/reagent/water, 20, no_react = TRUE)
	TEST_ASSERT_EQUAL(contact_line(wader), "level12_bottom", "A rise within the same depth band missed the wader")
	next.add_liquid(/datum/reagent/water, 200, no_react = TRUE)
	wader.Move(next, NORTH)
	TEST_ASSERT_EQUAL(contact_line(wader), "level17_bottom", "The wader kept the previous tile's waterline")
	ADD_TRAIT(wader, TRAIT_MOB_ELEVATED, TRAIT_GENERIC)
	TEST_ASSERT_NULL(contact_line(wader), "The waterline followed the wader above the water")
	REMOVE_TRAIT(wader, TRAIT_MOB_ELEVATED, TRAIT_GENERIC)
	TEST_ASSERT_EQUAL(contact_line(wader), "level17_bottom", "Landing in water lost the waterline")
	next.add_liquid(/datum/reagent/consumable/ethanol, 10, no_react = TRUE)
	TEST_ASSERT_EQUAL(contact_line(wader), "level17_bottom", "A clear mixture lost its moving waterline")
	wader.forceMove(start)
	qdel(start.liquids, TRUE)
	TEST_ASSERT_NULL(contact_line(wader), "Draining the tile left the waterline behind")
	for(var/reagent in list(/datum/reagent/consumable/ethanol, /datum/reagent/blood, /datum/reagent/consumable/milk, /datum/reagent/fuel, /datum/reagent/fuel/oil, /datum/reagent/mercury, /datum/reagent/drug/maint/tar))
		start.add_liquid(reagent, 120, no_react = TRUE)
		var/obj/effect/abstract/liquid_turf/liquid = start.liquids
		liquid.set_smoothed_icon_state(ALL_SMOOTHING_JUNCTIONS)
		TEST_ASSERT_EQUAL(contact_line(wader), "level11_bottom", "[reagent] has no moving contact line")
		TEST_ASSERT_EQUAL(!isnull(liquid.refraction_offset), reagent == /datum/reagent/consumable/ethanol || reagent == /datum/reagent/blood, "Wrong refraction for [reagent]")
		for(var/overlay as anything in liquid.overlays)
			var/mutable_appearance/part = new(overlay)
			TEST_ASSERT(findtext(part.icon_state, "stage") != 1, "[reagent] still paints a fixed depth band")
		start.add_liquid(reagent, 20, no_react = TRUE)
		TEST_ASSERT_EQUAL(contact_line(wader), "level12_bottom", "[reagent] did not rise within ankle depth")
		qdel(liquid, TRUE)

/datum/unit_test/liquid_pool/blood_surface/Run()
	var/turf/floor = get_step(run_loc_floor_bottom_left, EAST)
	var/obj/machinery/light/lamp = EASY_ALLOCATE()
	lamp.status = LIGHT_OK
	lamp.setDir(WEST)
	lamp.on = TRUE
	lamp.set_light(lamp.brightness, lamp.bulb_power, lamp.bulb_colour)
	lamp.light.update_corners()
	floor.add_liquid(/datum/reagent/blood, 160, no_react = TRUE, blood_color = "#20ec9a")
	var/obj/effect/abstract/liquid_turf/blood = floor.liquids
	blood.set_smoothed_icon_state(ALL_SMOOTHING_JUNCTIONS)
	TEST_ASSERT_EQUAL(blood.surface_class, LIQUID_SURFACE_BLOOD, "Blood lost its own palette")
	TEST_ASSERT(blood.alpha < 255 && blood.alpha > SSliquids.get_pool_alpha(blood.liquid_state, 0), "Blood must show less floor than water and more than milk")
	TEST_ASSERT_NOTNULL(blood.water_reflection, "Blood did not catch the lamp")
	TEST_ASSERT_NOTNULL(blood.refraction_offset, "Blood did not distort the floor")
	lamp.set_on(FALSE)
	TEST_ASSERT_NULL(blood.water_reflection, "Blood kept the unpowered lamp's reflection")
	lamp.set_on(TRUE)
	floor.add_liquid(/datum/reagent/consumable/milk, 300, no_react = TRUE)
	TEST_ASSERT_NULL(blood.water_reflection, "The lamp reflected in cloudy liquid")
	TEST_ASSERT_NULL(blood.refraction_offset, "Cloudy liquid kept the distortion")
