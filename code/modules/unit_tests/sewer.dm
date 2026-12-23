// @mod ADDITION START - Load the same template available to mappers.
/datum/unit_test/liquid_pool/sewer/Run()
	var/datum/map_template/template = SSmapping.map_templates["sewer_junction.dmm"]
	TEST_ASSERT_NOTNULL(template, "Sewer junction is missing from Map Template - Place")
	decks = SSmapping.request_turf_block_reservation(template.width, template.height, 1)
	TEST_ASSERT_NOTNULL(decks, "Could not reserve the sewer test room")
	var/turf/origin = decks.bottom_left_turfs[1]
	TEST_ASSERT(template.load(origin), "Could not load the sewer junction")
	var/list/tiles = decks.reserved_turfs
	var/obj/structure/sewer_pipe/valve/inlet
	var/obj/structure/sewer_pipe/valve/outlet/outlet
	var/obj/structure/liquid_pump/sewer/pump
	var/obj/structure/sewer_controls/cabinet
	var/obj/structure/mineral_door/sewer/old/door
	var/obj/structure/mineral_door/sewer/prison/bars
	var/obj/effect/spawner/liquids_spawner/region/spawner
	for(var/turf/tile as anything in tiles)
		// The front band must cover each standing prop's base. Flat debris belongs beneath the liquid.
		for(var/obj/structure/fluff/sewer/prop in tile)
			if(istype(prop, /obj/structure/fluff/sewer/barrel) || istype(prop, /obj/structure/fluff/sewer/trash_bags) || istype(prop, /obj/structure/fluff/sewer/pallet_stack))
				TEST_ASSERT(prop.layer > TABLE_LAYER + 0.05 && prop.layer < BELOW_MOB_LAYER, "[prop.type] is outside the waterline layers")
		for(var/obj/effect/decal/sewer/pallet/pallet in tile)
			TEST_ASSERT(pallet.layer < ABOVE_OPEN_TURF_LAYER, "The flat pallet should be on the floor")
		var/obj/structure/sewer_pipe/valve/valve = locate() in tile
		if(istype(valve, /obj/structure/sewer_pipe/valve/outlet))
			outlet = valve
		else if(valve?.type == /obj/structure/sewer_pipe/valve)
			inlet = valve
		pump ||= locate(/obj/structure/liquid_pump/sewer) in tile
		cabinet ||= locate(/obj/structure/sewer_controls) in tile
		door ||= locate(/obj/structure/mineral_door/sewer/old) in tile
		bars ||= locate(/obj/structure/mineral_door/sewer/prison) in tile
		spawner ||= locate(/obj/effect/spawner/liquids_spawner/region) in tile
	TEST_ASSERT(inlet && outlet, "The junction needs an inlet and an outlet")
	TEST_ASSERT(cabinet && pump && door && bars, "The cabinet, pump or a service bay door is missing")
	var/turf/bed = inlet.loc
	var/turf/ledge = get_step(bed, NORTH)
	var/turf/walkway = get_step(ledge, NORTH)
	// Template.load has restored air adjacency. Dispatch the mapped spawner just
	// as the standing_water test does, independently of the master controller.
	if(!bed.liquids)
		TEST_ASSERT_NOTNULL(spawner, "The template needs a standing water spawner")
		spawner.fill_region()
	TEST_ASSERT_EQUAL(bed.liquids?.get_volume(), 220, "Expected a waist-deep channel")
	TEST_ASSERT_EQUAL(ledge.liquids?.get_volume(), 80, "Expected an ankle-deep ledge")
	TEST_ASSERT_NULL(walkway.liquids, "The service walk flooded at startup")
	var/turf/drain_tile = outlet.loc
	TEST_ASSERT(bed.lgroup && bed.lgroup == drain_tile.lgroup, "The inlet and outlet must share one pool")
	TEST_ASSERT_NULL(cabinet.select_cycle("Fill"), "Could not start the dry fill")
	TEST_ASSERT(inlet.port && !outlet.port && !bed.liquids, "Fill must start on a dry bed with one open valve")
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(bed.liquids?.get_volume(), 100, "The first fill step should supply only the inlet tile")
	TEST_ASSERT_NULL(cabinet.select_cycle("Valves"), "Could not start both valves")
	TEST_ASSERT(inlet.port && outlet.port && bed.liquids?.get_volume() == 220, "Circulation must start at normal depth")
	SSliquids.prepare_flow(tiles)
	TEST_ASSERT_EQUAL(cabinet.steps_left, 365, "Reserving water used an entire cycle step")
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(cabinet.steps_left, 364, "The pair of valves should consume one completed step")
	cabinet.select_cycle("Stop")
	TEST_ASSERT(!inlet.port && !outlet.port && bed.liquids, "Stop must close the pair without draining the room")
	TEST_ASSERT(!cabinet.select_cycle("Valves"), "Could not restart both wheels")
	inlet.close_valve()
	inlet.open_valve()
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(!cabinet.cycle && inlet.port && !outlet.port, "A manual override must preserve the new connection and stop the paired wheel")
	TEST_ASSERT_NULL(cabinet.select_cycle("Doors"), "Could not prime the bay flush")
	var/turf/west = get_step(door, SOUTH)
	var/turf/east = get_step(bars, SOUTH)
	var/obj/structure/sewer_pipe/valve/flush/west_feed = locate() in get_step(door, NORTH)
	var/obj/structure/sewer_pipe/valve/flush/east_feed = locate() in get_step(bars, NORTH)
	TEST_ASSERT(west_feed?.port && east_feed?.port && !inlet.port && !outlet.port, "The door cycle must use the bay feeds")
	for(var/step in 1 to 30)
		SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(!west.liquids && east.liquids && bars.density, "Only the barred bay should take water during the wash")
	TEST_ASSERT(west_feed.port && east_feed.port && door.isSwitchingStates, "The wash must continue while the solid door swings open")
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(!west_feed.port && !east_feed.port && !cabinet.cycle, "The final charge must stop both flush inlets")
	sleep(1 SECONDS + 1)
	for(var/step in 1 to 12)
		SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(door.door_opened && west.liquids && bars.density, "Opening the solid door did not start the surge")
	TEST_ASSERT_NULL(cabinet.select_cycle("Flood"), "Could not set the flood preset")
	TEST_ASSERT_EQUAL(walkway.liquids?.get_volume(), 90, "Flood must cover the walk to ankle depth")
	TEST_ASSERT_NULL(cabinet.select_cycle("Deep"), "Could not set the deep preset")
	TEST_ASSERT_EQUAL(walkway.liquids?.get_volume(), 300, "The deep preset must reach the shoulders")
	TEST_ASSERT_NULL(cabinet.select_cycle("Normal"), "Could not reset after a surge")
	TEST_ASSERT(!west.liquids && !east.liquids && door.density && bed.liquids?.get_volume() == 220, "Reset left trapped water or an open door")
	var/initial_volume = bed.lgroup.mix.volume
	var/mob/living/carbon/human/consistent/worker = allocate(__IMPLIED_TYPE__, ledge)
	inlet.attack_hand(worker)
	TEST_ASSERT_NOTNULL(inlet.port, "Could not open the inlet")
	TEST_ASSERT_EQUAL(inlet.icon_state, "inlet_open", "The open inlet must show its indicator")
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(bed.lgroup.get_stock().volume, initial_volume + 100, "Inlet did not add 100 units")
	inlet.attack_hand(worker)
	TEST_ASSERT_NULL(inlet.port, "Closing the inlet left a source")
	TEST_ASSERT_EQUAL(inlet.icon_state, "inlet", "Closing the inlet left its indicator lit")
	worker.set_move_intent(MOVE_INTENT_WALK)
	worker.forceMove(get_step(drain_tile, NORTH))
	outlet.attack_hand(worker)
	TEST_ASSERT_NOTNULL(outlet.port, "Could not open the outlet")
	TEST_ASSERT_EQUAL(outlet.icon_state, "outlet_open", "The open outlet must show its indicator")
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(bed.lgroup.get_stock().volume, initial_volume, "Outlet did not remove 100 units")
	outlet.attack_hand(worker)
	TEST_ASSERT_NULL(outlet.port, "Closing the outlet left a drain")

	pump.attack_hand(worker)
	pump.process()
	var/intake = pump.reagents.total_volume
	TEST_ASSERT(intake > 0 && pump.icon_state == "gen", "The pump failed to siphon water")
	TEST_ASSERT_EQUAL(bed.lgroup.get_stock().volume + intake, initial_volume, "Siphoning lost water")
	pump.click_alt(worker)
	pump.process()
	pump.attack_hand(worker)
	TEST_ASSERT_EQUAL(pump.icon_state, "gen_off", "The stopped pump still looks active")
	TEST_ASSERT(pump.reagents.total_volume < intake, "Reversing the pump did not empty any of its tank")
	// Compare the two reservoirs directly. Summing fractional per-tile shares accumulates rounding error.
	TEST_ASSERT(abs(bed.lgroup.get_stock().volume + pump.reagents.total_volume - initial_volume) < 0.01, "Reversing the pump lost water")

	// The bars stop people while leaving the east bay connected to the water.
	var/list/region = SSliquids.liquid_region(bed, 9, 512)
	TEST_ASSERT(!(west in region), "Water could enter the sealed bay")
	TEST_ASSERT(bars.density && (east in region), "The closed grate must stop people and pass water")
	door.Open()
	TEST_ASSERT(west in SSliquids.liquid_region(bed, 9, 512), "Opening the door did not admit water")
	door.Close()
	TEST_ASSERT(!(west in SSliquids.liquid_region(bed, 9, 512)), "Closing the door did not seal the bay")
	bars.Open()
	TEST_ASSERT(east in SSliquids.liquid_region(bed, 9, 512), "Opening the bars cut off the bay")
	bars.Close()
	TEST_ASSERT(bars.density && !bars.opacity, "Closing the barred door made it opaque")
	TEST_ASSERT_EQUAL(SSliquids.flood_region(bed, 9), 233, "A flood with both doors closed must reach the east bay only")
	TEST_ASSERT(east.liquids && abs(east.liquids.get_volume() - 90) < 0.001, "The closed grate stopped the flood")
	TEST_ASSERT_NULL(west.liquids, "The utility door leaked")

	TEST_ASSERT(!cabinet.select_cycle("Dry"), "The cabinet could not drain the room")
	TEST_ASSERT(!bed.liquids && !east.liquids, "Dry left water in the channel or the bay")
	bed.add_liquid(/datum/reagent/water, 20, no_react = TRUE)
	bed.add_liquid(/datum/reagent/consumable/ethanol, 10, no_react = TRUE)
	var/obj/effect/abstract/liquid_turf/mixture = bed.liquids
	TEST_ASSERT(cabinet.select_cycle("Dry"), "The cabinet must refuse to drain mixed reagents")
	TEST_ASSERT_EQUAL(bed.liquids, mixture, "The rejected reset removed the mixture")
	TEST_ASSERT(outlet.open_valve(), "Could not reopen the dry drain")
	var/datum/liquid_port/drain = outlet.port
	qdel(outlet)
	TEST_ASSERT(QDELETED(drain) && !SSliquids.ports[drain], "Removing the valve left a drain")

/// A plain test floor, outside the sewer area and without a cabinet or valve.
/datum/unit_test/liquid_pool/water_motion/Run()
	var/turf/bed = run_loc_floor_bottom_left
	var/turf/bend = get_step(bed, EAST)
	var/turf/exit_tile = get_step(bend, NORTH)
	var/list/tiles = list(bed, bend, exit_tile)
	isolate(tiles)
	bed.add_liquid(/datum/reagent/water, 320, no_react = TRUE)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(bend.liquids?.get_filter("water_front"), "The first spread should reveal the floor from the west")
	var/obj/effect/abstract/water_crest/edge = locate() in bend.liquids.vis_contents
	TEST_ASSERT_EQUAL(edge?.dir, EAST, "The leading line must travel with the new film")
	TEST_ASSERT_EQUAL(motion_overlay(bend.liquids, "flow")?.dir, EAST, "Flow did not travel along the first leg")
	for(var/step in 1 to 3)
		SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(exit_tile.liquids && motion_overlay(exit_tile.liquids, "flow")?.dir == NORTH, "The front did not turn the corner")
	clear_liquid_test_tiles(tiles)
	TEST_ASSERT(QDELETED(edge), "The moving crest survived draining the corner")

	// A thin film fans out in two directions on level ground. A raised floor
	// must keep its sharp edge even while water crosses it.
	bed.add_liquid(/datum/reagent/water, 2, no_react = TRUE)
	exit_tile.add_liquid(/datum/reagent/water, 2, no_react = TRUE)
	bend.add_liquid(/datum/reagent/water, 25, no_react = TRUE)
	bed.liquids.set_smoothed_icon_state(EAST_JUNCTION)
	TEST_ASSERT(motion_overlay(bend.liquids, "blend-[WEST]") && motion_overlay(bend.liquids, "blend-[NORTH]"), "The new film should thin toward both exits")
	TEST_ASSERT(motion_overlay(bed.liquids, "blend-[EAST]"), "The shallow side lost the incoming tint")
	TEST_ASSERT(bed.liquids.alpha < bend.liquids.alpha, "A trickle should be clearer than the deeper source")
	// Late in the spread the depths differ by fewer than eight units.
	bed.add_liquid(/datum/reagent/water, 11, no_react = TRUE)
	bend.liquids.remove_volume(5)
	TEST_ASSERT_EQUAL(bed.liquids.depth_step, 13, "A thin film should keep single-unit shading")
	var/mutable_appearance/west_ramp = motion_overlay(bend.liquids, "blend-[WEST]")
	var/mutable_appearance/north_ramp = motion_overlay(bend.liquids, "blend-[NORTH]")
	TEST_ASSERT(west_ramp && north_ramp && west_ramp.alpha > 0 && west_ramp.alpha < north_ramp.alpha, "The weaker side must still blend independently")
	// A solid south half contains the shallow line. West and north still reach exposed pixels.
	bend.liquids.set_smoothed_icon_state(SOUTH_JUNCTION | WEST_JUNCTION | EAST_JUNCTION | SOUTHWEST_JUNCTION | SOUTHEAST_JUNCTION)
	TEST_ASSERT_EQUAL(length(motion_overlay(bend.liquids, "level2_bottom").filters), 0, "Clipped a fully covered waterline")
	TEST_ASSERT(length(motion_overlay(bend.liquids, "blend-[WEST]").filters), "An exposed tint lost its clip")
	bend.liquids.set_smoothed_icon_state(NORTH_JUNCTION | WEST_JUNCTION | EAST_JUNCTION | NORTHWEST_JUNCTION | NORTHEAST_JUNCTION)
	TEST_ASSERT_EQUAL(length(motion_overlay(bend.liquids, "blend-[NORTH]").filters), 0, "Clipped a fully covered north tint")
	TEST_ASSERT(length(motion_overlay(bend.liquids, "level2_bottom").filters), "The waterline leaked across the open south edge")
	// The drain stays at 20 u while a neighboring film fills, levels out and recedes.
	var/datum/liquid_contact/point = new
	point.starting_volume = 20
	point.throughput = 2
	point.has_port = TRUE
	bed.add_liquid(/datum/reagent/water, 1, no_react = TRUE)
	bend.liquids.publish_flow(point)
	TEST_ASSERT_EQUAL(motion_overlay(bend.liquids, "blend-[WEST]")?.alpha, west_ramp.alpha - 1, "A one-unit rise left the old edge on a steady drain")
	TEST_ASSERT_EQUAL(motion_overlay(bend.liquids, "blend-[NORTH]")?.alpha, north_ramp.alpha, "A westward change affected the north edge")
	bed.add_liquid(/datum/reagent/water, 6, no_react = TRUE)
	bend.liquids.publish_flow(point)
	TEST_ASSERT_NULL(motion_overlay(bend.liquids, "blend-[WEST]"), "Level water retained a seam")
	bed.liquids.remove_volume(7)
	bend.liquids.publish_flow(point)
	TEST_ASSERT_EQUAL(motion_overlay(bend.liquids, "blend-[WEST]")?.alpha, west_ramp.alpha, "The receding film did not restore its original edge")
	var/old_height = exit_tile.liquid_height
	exit_tile.liquid_height++
	bend.liquids.set_smoothed_icon_state(WEST_JUNCTION | NORTH_JUNCTION)
	exit_tile.liquid_height = old_height
	TEST_ASSERT(motion_overlay(bend.liquids, "blend-[WEST]") && !motion_overlay(bend.liquids, "blend-[NORTH]"), "A raised edge smeared into the lower floor")
	clear_liquid_test_tiles(tiles)

	// A very thin film may already carry a current. Only submit visible layers.
	bed.add_liquid(/datum/reagent/water, 6, no_react = TRUE)
	var/obj/effect/abstract/liquid_turf/water = bed.liquids
	point = new
	point.has_port = TRUE
	point.x_flow = 80
	water.publish_flow(point)
	TEST_ASSERT_NULL(motion_overlay(water, "ripple_"), "An invisible ripple was drawn at six units")
	bed.add_liquid(/datum/reagent/water, 1, no_react = TRUE)
	TEST_ASSERT(motion_overlay(water, "ripple_")?.alpha > 0, "Lost the first visible ripple")
	bed.add_liquid(/datum/reagent/water, 1, no_react = TRUE)
	TEST_ASSERT_NULL(motion_overlay(water, "flow"), "An invisible current was drawn at eight units")
	bed.add_liquid(/datum/reagent/water, 1, no_react = TRUE)
	TEST_ASSERT(motion_overlay(water, "flow")?.alpha > 0, "Lost the first visible current")
	point.x_flow = 0
	water.publish_flow(point)

	// Follow a shallow wave into a steady current, then turn it at constant depth.
	bed.add_liquid(/datum/reagent/water, 11, no_react = TRUE)
	TEST_ASSERT_EQUAL(water.icon, 'modular/modules/liquids/icons/obj/effects/water_motion.dmi', "Missing animated shore on an ordinary floor")
	TEST_ASSERT_EQUAL(water.liquid_state, LIQUID_STATE_PUDDLE, "A tinted puddle should still be shallow")
	TEST_ASSERT(motion_overlay(water, "level2_bottom"), "The leading film should have a shallow waterline")
	var/mutable_appearance/ripple = motion_overlay(water, "ripple_")
	var/mutable_appearance/film = motion_overlay(water, "water-")
	bed.add_liquid(/datum/reagent/water, 1, no_react = TRUE)
	TEST_ASSERT(motion_overlay(water, "level2_bottom"), "A one-unit rise moved the waterline too soon")
	TEST_ASSERT(motion_overlay(water, "ripple_")?.alpha > ripple.alpha, "The ripple strength did not follow the film")
	TEST_ASSERT_NOTEQUAL(motion_overlay(water, "water-")?.color, film.color, "The absorption shade did not follow the film")
	water.remove_volume(1)
	TEST_ASSERT_EQUAL(motion_overlay(water, "water-")?.color, film.color, "The restored film lost its original shade")
	point = new
	point.x_flow = 20
	point.starting_volume = 19
	water.publish_flow(point)
	TEST_ASSERT_NULL(locate(/obj/effect/temp_visual/liquid_splash/wave) in bed, "Slow seepage threw spray")
	point.starting_volume = 0
	water.publish_flow(point)
	var/obj/effect/temp_visual/liquid_splash/wave/spray = locate() in bed
	TEST_ASSERT(spray?.icon_state == "splash3" && spray.dir == EAST, "A sudden surge needs a directional splash")
	bed.add_liquid(/datum/reagent/water, 180, no_react = TRUE)
	point.has_port = TRUE
	point.x_flow = 80
	water.publish_flow(point)
	TEST_ASSERT(motion_overlay(water, "ripple_"), "A current must retain its underlying ripples")
	var/mutable_appearance/streak = motion_overlay(water, "flow")
	TEST_ASSERT_EQUAL(streak?.dir, EAST, "Missing eastbound current")
	TEST_ASSERT(findtext(streak.icon_state, "flow2_") == 1, "Fast flow needs the fast animation")
	point.x_flow = -16
	water.publish_flow(point)
	streak = motion_overlay(water, "flow")
	TEST_ASSERT_EQUAL(streak?.dir, WEST, "Changing direction at the same depth left the old streak")
	TEST_ASSERT(findtext(streak.icon_state, "flow1_") == 1, "Slow flow needs the slow animation")
	point.x_flow = 0
	water.publish_flow(point)
	TEST_ASSERT(motion_overlay(water, "ripple_") && !motion_overlay(water, "flow"), "Stopped flow left a moving streak")
	TEST_ASSERT(motion_overlay(water, "level17_bottom"), "Expected a 17 px waterline at 200 u")
	bed.add_liquid(/datum/reagent/water, 40, no_react = TRUE)
	TEST_ASSERT(motion_overlay(water, "level19_bottom"), "The waterline must rise within the waist band")
	bed.add_liquid(/datum/reagent/water, 60, no_react = TRUE)
	TEST_ASSERT_EQUAL(water.alpha, 216, "Easing must preserve the final 300 u tint")
	bed.add_liquid(/datum/reagent/consumable/ethanol, 10, no_react = TRUE)
	TEST_ASSERT(motion_overlay(water, "ripple_"), "A small addition to clear water erased its animation")
	bed.add_liquid(/datum/reagent/consumable/milk, 500, no_react = TRUE)
	TEST_ASSERT(!motion_overlay(water, "ripple_") && !water.get_filter("water_front"), "An opaque liquid kept the clear surface")
	TEST_ASSERT_NULL(locate(/obj/effect/abstract/water_crest) in water.vis_contents, "The opaque mixture kept the advancing crest")
	TEST_ASSERT_EQUAL(water.icon, initial(water.icon), "The opaque mixture kept the clear shore masks")
	clear_liquid_test_tiles(tiles)

	bed.add_liquid(/datum/reagent/blood, 120, no_react = TRUE)
	var/obj/effect/abstract/liquid_turf/blood = bed.liquids
	point = new
	point.has_port = TRUE
	point.x_flow = 80
	blood.publish_flow(point)
	TEST_ASSERT(motion_overlay(blood, "ripple_") && motion_overlay(blood, "flow"), "Flowing blood lost its waves")
	blood.clear_current()
	TEST_ASSERT_NULL(motion_overlay(blood, "flow"), "The blood current kept moving after the flow stopped")
	TEST_ASSERT(motion_overlay(blood, "ripple_"), "Settled blood lost its ripples")

/datum/unit_test/liquid_pool/water_motion/proc/motion_overlay(obj/effect/abstract/liquid_turf/water, prefix)
	RETURN_TYPE(/mutable_appearance)
	for(var/overlay as anything in water.overlays)
		var/mutable_appearance/part = new(overlay)
		// The emissive blocker uses the same water-* state as the absorption layer.
		if(part.plane == MUTATE_PLANE(EMISSIVE_PLANE, water))
			continue
		if(part.icon == 'modular/modules/liquids/icons/obj/effects/water_motion.dmi' && findtext(part.icon_state, prefix) == 1)
			return part
// @mod ADDITION END
