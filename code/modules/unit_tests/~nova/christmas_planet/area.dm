/// Dropped food is protected only while it is in the winter village.
/datum/unit_test/christmas_food_storage/Run()
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(run_loc_floor_bottom_left)
	allocated += gate
	var/obj/item/food/cookie/food = allocate(/obj/item/food/cookie, gate.linked.loc)
	var/datum/component/germ_sensitive/germs = food.GetComponent(/datum/component/germ_sensitive)
	TEST_ASSERT(germs && !germs.timer_id, "A cookie on snow started collecting germs.")
	food.forceMove(run_loc_floor_top_right)
	TEST_ASSERT(germs.timer_id, "Taking the cookie home did not restore floor exposure.")
	food.forceMove(gate.linked.loc)
	TEST_ASSERT_NULL(germs.timer_id, "Returning to the village did not cancel floor exposure.")

/datum/unit_test/christmas_forest/Run()
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(run_loc_floor_bottom_left)
	allocated += gate
	var/turf/snow = get_step(gate.linked, NORTH)
	TEST_ASSERT(istype(snow, /turf/open/misc/snow/actually_safe/christmas_planet), "Missing snow beside the entrance.")
	var/pressure = snow.return_air().return_pressure()
	var/mob/living/carbon/human/visitor = allocate(/mob/living/carbon/human/consistent, gate.linked.loc)
	var/obj/item/shovel/shovel = allocate(/obj/item/shovel, visitor)
	for(var/i in 1 to 5)
		SEND_SIGNAL(snow, COMSIG_ATOM_TOOL_ACT(TOOL_SHOVEL), visitor, shovel)
		TEST_ASSERT(istype(snow, /turf/open/misc/snow/actually_safe/christmas_planet), "Dig [i] exposed [snow.type] under the village.")
		TEST_ASSERT_EQUAL(snow.return_air().return_pressure(), pressure, "Digging changed the air pressure.")
		var/obj/item/stack/sheet/mineral/snow/pile = locate() in snow
		TEST_ASSERT(pile, "Digging stopped producing snow.")
		qdel(pile)
	for(var/obj/item/food/bait/worm/worm in snow)
		qdel(worm)
	var/obj/structure/flora/tree/pine/pine = allocate(/obj/structure/flora/tree/pine, snow)
	var/obj/structure/flora/tree/pine/ordinary = allocate(/obj/structure/flora/tree/pine, run_loc_floor_top_right)
	pine.take_damage(75)
	ordinary.take_damage(75)
	TEST_ASSERT(QDELETED(pine) && !QDELETED(ordinary), "Only village trees should break this easily.")
	var/obj/structure/flora/tree/stump/stump = locate() in snow
	TEST_ASSERT(stump && (locate(/obj/item/grown/log/tree) in snow), "Felling a pine should leave a stump and logs.")
	stump.take_damage(30)
	TEST_ASSERT(QDELETED(stump), "The village stump was too tough.")
	for(var/obj/item/grown/log/tree/wood in snow)
		wood.take_damage(30)
		TEST_ASSERT(QDELETED(wood), "A village log was too tough.")

/datum/unit_test/christmas_cabins/Run()
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(run_loc_floor_bottom_left)
	allocated += gate
	var/turf/arrival = gate.linked.loc
	var/mob/living/carbon/human/visitor = allocate(/mob/living/carbon/human/consistent, arrival)
	var/obj/item/stack/tile/wood/tiles = allocate(/obj/item/stack/tile/wood, visitor, 3)
	var/obj/item/stack/sheet/mineral/wood/planks = allocate(/obj/item/stack/sheet/mineral/wood, visitor, 10)
	var/datum/element/uses_girder_wall_recipes/walls = SSdcs.GetElement(list(/datum/element/uses_girder_wall_recipes))
	visitor.put_in_hands(tiles)
	for(var/list/offset as anything in list(list(-10, -15), list(14, -16), list(40, -15)))
		var/turf/center = locate(arrival.x + offset[1], arrival.y + offset[2], arrival.z)
		for(var/turf/site in block(locate(center.x - 4, center.y - 3, center.z), locate(center.x + 4, center.y + 3, center.z)))
			TEST_ASSERT(istype(site, /turf/open/misc/snow/actually_safe/christmas_planet/packed) && !site.is_blocked_turf(), "Cabin site obstructed at [COORD(site)].")
		visitor.forceMove(center)
		center.item_interaction(visitor, tiles)
		TEST_ASSERT(istype(visitor.loc, /turf/open/floor/wood), "Couldn't lay a wooden floor for a cabin.")
		visitor.forceMove(arrival)
		var/obj/structure/barricade/wooden/frame = allocate(/obj/structure/barricade/wooden, center)
		var/datum/girder_wall_recipe/wall = walls.get_main_recipe(frame, planks)
		TEST_ASSERT(wall?.wall_type == /turf/closed/wall/mineral/wood/nonmetal && walls.check_recipe(frame, visitor, wall), "Cabin floor rejected a wooden wall.")
		qdel(frame)
		center.place_on_top(wall.wall_type)
		center.ScrapeAway(2, CHANGETURF_INHERIT_AIR)
		TEST_ASSERT(istype(center, /turf/open/misc/snow/actually_safe/christmas_planet/packed), "Removing a cabin exposed [center.type].")

/datum/unit_test/christmas_foundation/Run()
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(run_loc_floor_bottom_left)
	allocated += gate
	var/datum/turf_reservation/village = SSmapping.get_reservation_from_turf(gate.linked.loc)
	var/turf/corner = village.bottom_left_turfs[1]
	corner.ScrapeAway()
	TEST_ASSERT(istype(corner, /turf/closed/indestructible), "Stripping the boundary exposed the outside of the reservation.")
	for(var/turf/tile as anything in village.reserved_turfs)
		var/base = islist(tile.baseturfs) ? tile.baseturfs[1] : tile.baseturfs
		TEST_ASSERT(ispath(base, /turf/open/misc/snow/actually_safe/christmas_planet), "Unsafe foundation [base] at [COORD(tile)].")
	var/turf/snow = locate(/turf/open/misc/snow/actually_safe/christmas_planet/packed) in village.reserved_turfs
	TEST_ASSERT_NOTNULL(snow, "Missing the cabin clearings.")
	for(var/path in list(/turf/open/space, /turf/open/openspace, /turf/baseturf_bottom))
		snow.place_on_top(/turf/open/floor/wood, CHANGETURF_INHERIT_AIR)
		snow.ChangeTurf(path, path)
		TEST_ASSERT(istype(snow, /turf/open/misc/snow/actually_safe/christmas_planet/packed), "A direct change to [path] exposed [snow.type].")

/// Each station must have room for the full plume, even if the preferred lane is obstructed.
/datum/unit_test/maptest_christmas_rift
	test_flags = UNIT_TEST_MAP_TEST

/datum/unit_test/maptest_christmas_rift/Run()
	if(SSmapping.current_map.map_path == "map_files/debug")
		return
	var/turf/entry = find_christmas_rift_site()
	TEST_ASSERT_NOTNULL(entry, "No station hallway has room for the Christmas rift.")
	TEST_ASSERT_EQUAL(find_christmas_rift_site(), entry, "Repeated searches chose different halls.")
	TEST_ASSERT(is_station_level(entry.z) && istype(entry.loc, /area/station/hallway), "Rift outside a station hall.")
	// Simulate a floor replaced after atmos initialization but before the next air tick.
	var/turf/first = get_step(entry, EAST)
	entry.atmos_adjacent_turfs -= first
	first.atmos_adjacent_turfs -= entry
	var/turf/pending_air = find_christmas_rift_site()
	entry.immediate_calculate_adjacent_turfs()
	TEST_ASSERT_EQUAL(pending_air, entry, "A pending air update displaced the entrance.")

	var/turf/last = get_ranged_target_turf(entry, EAST, 4)
	var/obj/structure/barricade/wooden/blocker = allocate(/obj/structure/barricade/wooden, last)
	var/turf/alternate = find_christmas_rift_site()
	TEST_ASSERT(alternate && alternate != entry, "Blocking the fourth snow tile did not select another site.")
	qdel(blocker)
	TEST_ASSERT_EQUAL(find_christmas_rift_site(), entry, "Removing the obstruction did not restore the preferred site.")

	if(GLOB.christmas_entrance)
		return
	var/list/previous_holidays = GLOB.holidays
	var/previous_setting = CONFIG_GET(flag/allow_holidays)
	GLOB.holidays = list()
	GLOB.holidays[FESTIVE_SEASON] = allocate(/datum/holiday/festive_season)
	CONFIG_SET(flag/allow_holidays, TRUE)
	spawn_christmas_rift()
	GLOB.holidays[CHRISTMAS] = allocate(/datum/holiday/xmas)
	CONFIG_SET(flag/allow_holidays, FALSE)
	spawn_christmas_rift()
	var/early_gate = GLOB.christmas_entrance
	CONFIG_SET(flag/allow_holidays, TRUE)
	spawn_christmas_rift()
	CONFIG_SET(flag/allow_holidays, previous_setting)
	GLOB.holidays = previous_holidays
	var/obj/effect/portal/wind_rift/christmas_planet/gate = GLOB.christmas_entrance
	allocated += gate
	TEST_ASSERT_NULL(early_gate, "A rift opened outside Christmas or with holidays disabled.")
	TEST_ASSERT_NOTNULL(gate, "Christmas did not open a station rift.")
	TEST_ASSERT_EQUAL(gate.loc, entry, "The Christmas rift missed the selected hall.")
	TEST_ASSERT_EQUAL(gate.linked?.linked, gate, "The Christmas rift did not link back to the station.")

/datum/unit_test/christmas_rift_throw/Run()
	var/turf/entry = run_loc_floor_bottom_left
	var/obj/effect/portal/wind_rift/christmas_planet/gate = open_christmas_planet(entry)
	allocated += gate
	var/obj/effect/portal/wind_rift/exit = gate.linked
	exit.finish_transition()
	gate.change_width(FALSE)
	gate.finish_transition()
	var/obj/item/paper/sheet = allocate(/obj/item/paper, get_step(entry, NORTH))
	sheet.throw_at(gate, 3, 2)
	TEST_ASSERT(sheet.z == gate.linked.z && get_dist(sheet, gate.linked) == 1, "The thrown item did not land clear of the exit.")

/// Load the real reserved map and exercise its two-way connection, including cleanup.
/datum/unit_test/christmas_planet
	normal_floor_required = TRUE

/datum/unit_test/christmas_planet/Run()
	var/turf/open/entry = run_loc_floor_bottom_left
	// The replacement floors need air connections before the first atmos tick.
	var/turf/open/ground = entry
	for(var/i in 1 to 4)
		ground = get_step(ground, EAST)
		ground.immediate_calculate_adjacent_turfs()
	var/obj/effect/portal/wind_rift/christmas_planet/gate = open_christmas_planet(entry)
	TEST_ASSERT(gate, "Could not open the winter village.")
	allocated += gate
	var/obj/effect/portal/wind_rift/christmas_planet/other = gate.linked
	TEST_ASSERT_EQUAL(open_christmas_planet(get_step(entry, EAST)), gate, "The village must have a single return point.")
	TEST_ASSERT(gate.narrow && !gate.transitioning && !other.narrow, "The unattended station mouth should start narrow.")
	TEST_ASSERT(!gate.vent_timer && !other.vent_timer, "A passive rift scheduled a blast.")
	other.finish_transition()
	var/particles/weather/christmas_snow/spill/snow = gate.particles
	var/obj/effect/abstract/rift_strand/trail = gate.trail
	TEST_ASSERT(istype(snow) && snow.spawning > 0, "The station crack should leak a few flakes.")
	ground = get_step(entry, EAST)
	TEST_ASSERT(trail && !trail.alpha && !(locate(/obj/effect/decal/christmas_snow) in ground), "The idle crack started with a full plume or settled snow.")
	TEST_ASSERT(!other.particles && !other.trail, "The village end should not spray snow.")
	var/datum/sound_token/hiss = gate.crack_hiss
	var/datum/sound_token/wind = gate.open_wind
	TEST_ASSERT(hiss?.repeating && wind?.repeating && !other.open_wind, "Only the station mouth should loop the draft.")
	TEST_ASSERT(hiss.falloff_distance >= 3 && wind.falloff_distance >= 3, "The draft faded within the opening zone.")
	var/idle_volume = wind.volume
	TEST_ASSERT(hiss.volume > idle_volume, "The wind drowned out the narrow crack.")
	var/strength = snow.gravity[1]
	var/count = snow.spawning
	TEST_ASSERT(gate.edge.icon == 'modular_aphelion/modules/christmas_planet/icons/ribbon.dmi' && other.edge.icon == gate.edge.icon, "Both ends should use the holiday rim.")
	TEST_ASSERT_EQUAL(gate.edge.icon_state, "crack", "The narrow station seam should show the crack.")
	var/mob/dead/observer/ghost = allocate(/mob/dead/observer)
	ghost.forceMove(entry)
	var/mob/living/carbon/human/consistent/visitor = allocate(/mob/living/carbon/human/consistent, get_ranged_target_turf(entry, EAST, 4))
	gate.update_proximity(list(ghost, visitor), list())
	TEST_ASSERT(gate.narrow && !gate.teleport(visitor), "A spectator or distant visitor opened the seam.")
	TEST_ASSERT(visitor.get_temperature(visitor.loc.return_air()) > T0C, "The rift draft reached a fourth tile.")
	var/mob/living/carbon/human/consistent/bystander = allocate(/mob/living/carbon/human/consistent, get_step(entry, NORTH))
	var/temperature = entry.return_air().temperature
	var/obj/machinery/door/airlock/public/door = allocate(/obj/machinery/door/airlock/public, get_step(ground, EAST))
	ground.immediate_calculate_adjacent_turfs()
	visitor.forceMove(get_ranged_target_turf(entry, EAST, 3))
	gate.update_proximity(list(visitor, bystander), list())
	TEST_ASSERT(visitor.get_temperature(visitor.loc.return_air()) < T0C - 15, "The station draft missed the third tile.")
	var/obj/item/clothing/suit/hooded/wintercoat/coat = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(visitor.equip_to_slot_if_possible(coat, ITEM_SLOT_OCLOTHING), "Could not put on the winter coat.")
	for(var/i in 1 to 60)
		bystander.dna.species.handle_body_temperature(bystander, SSMOBS_DT)
		visitor.dna.species.handle_body_temperature(visitor, SSMOBS_DT)
	TEST_ASSERT(visitor.bodytemperature > bystander.bodytemperature && !visitor.mob_mood.has_mood_of_category("cold"), "The station draft ignored a winter coat.")
	qdel(coat)
	TEST_ASSERT(bystander.bodytemperature < bystander.get_body_temp_cold_damage_limit(), "The draft never chilled exposed skin.")
	TEST_ASSERT(bystander.has_alert(ALERT_TEMPERATURE) && bystander.mob_mood.has_mood_of_category("cold"), "Missing the normal cold warning or moodlet.")
	TEST_ASSERT(bystander.coretemperature >= bystander.get_body_temp_cold_damage_limit() && !bystander.get_fire_loss(), "Prolonged exposure caused hypothermia.")
	TEST_ASSERT(!bystander.has_movespeed_modifier(/datum/movespeed_modifier/status_effect/christmas_chill), "The draft counted as a direct hit.")
	TEST_ASSERT_EQUAL(entry.return_air().temperature, temperature, "The rift cooled the station atmosphere.")
	bystander.forceMove(get_ranged_target_turf(entry, NORTH, 4))
	for(var/i in 1 to 30)
		bystander.dna.species.handle_body_temperature(bystander, SSMOBS_DT)
	TEST_ASSERT(!bystander.has_alert(ALERT_TEMPERATURE) && !bystander.mob_mood.has_mood_of_category("cold"), "The visitor did not recover outside the draft.")
	TEST_ASSERT(!gate.narrow && gate.transitioning && !gate.vent_timer, "A nearby visitor should gently open the seam.")
	TEST_ASSERT(!gate.teleport(visitor), "Travel should wait for the animation.")
	TEST_ASSERT_EQUAL(gate.edge.icon_state, "opening", "The station seam skipped the opening animation.")
	TEST_ASSERT(gate.particles == snow && snow.gravity[1] > strength, "The opening should accelerate the existing leak.")
	var/rate = snow.spawning
	gate.start_time -= 0.5 SECONDS
	gate.update_snow()
	TEST_ASSERT(snow.spawning > rate && snow.spawning < snow.max_spawn, "The leak should strengthen gradually as the rim opens.")
	var/opening_volume = wind.volume
	gate.finish_transition()
	TEST_ASSERT(idle_volume < opening_volume && opening_volume < wind.volume && hiss.volume < wind.volume, "The wind did not build as the rift opened.")
	TEST_ASSERT(gate.particles == snow && snow.spawning > count, "The same emitter should release more flakes when open.")
	TEST_ASSERT(gate.trail == trail && trail.alpha && (trail in gate.vis_contents), "Opening lost the powder plume.")
	TEST_ASSERT(gate.edge.icon_state == "rim" && other.edge.icon_state == "rim", "Both ends should show the open rim.")
	visitor.forceMove(entry)
	var/obj/effect/decal/christmas_snow/first = locate() in ground
	TEST_ASSERT(first && !(locate(/obj/effect/decal/christmas_snow) in get_step(door, EAST)), "The floor dusting should stop before a closed door.")
	ground = door.loc
	qdel(door)
	ground.immediate_calculate_adjacent_turfs()
	gate.update_snow()
	ground = entry
	for(var/i in 1 to 4)
		ground = get_step(ground, EAST)
		var/obj/effect/decal/christmas_snow/deposit = locate() in ground
		TEST_ASSERT(deposit && deposit.icon_state == "snow-[i]", "The dusting should taper across consecutive floor tiles.")
		TEST_ASSERT(deposit.icon_state in icon_states(deposit.icon), "Missing floor snow artwork.")
	var/obj/effect/decal/christmas_snow/last = locate() in ground
	TEST_ASSERT(gate.teleport(visitor), "Could not enter the village.")
	var/turf/open/arrival = other.loc
	TEST_ASSERT_EQUAL(visitor.loc, arrival, "The visitor arrived on the wrong side.")
	TEST_ASSERT(visitor.get_temperature(arrival.return_air()) < T0C - 15, "The village was missing its cold air.")
	TEST_ASSERT(istype(arrival, /turf/open/misc/snow/actually_safe), "The arrival point must have normal air.")
	gate.update_proximity(list(), list())
	TEST_ASSERT(!gate.narrow, "The approach grace period disappeared.")
	gate.next_pulse = world.time
	gate.update_proximity(list(), list())
	TEST_ASSERT(gate.narrow && gate.transitioning && !other.narrow, "An unattended station entrance stayed open.")
	TEST_ASSERT_EQUAL(gate.edge.icon_state, "closing", "The station seam skipped the closing animation.")
	gate.finish_transition()
	TEST_ASSERT(gate.particles == snow && snow.spawning == count && snow.gravity[1] == strength, "Closing did not restore the original leak.")
	TEST_ASSERT(gate.trail == trail && !trail.alpha, "Closing should fade the powder out in place.")
	TEST_ASSERT(gate.open_wind == wind && wind.volume == idle_volume && hiss.volume > idle_volume, "Closing should restore the quiet leak without restarting the loop.")
	TEST_ASSERT_EQUAL(gate.edge.icon_state, "crack", "The station seam should return to the narrow crack.")
	gate.start_time -= 1 MINUTES
	gate.update_snow()
	TEST_ASSERT(!QDELETED(first) && !QDELETED(last) && first.alpha && last.alpha, "The floor snow melted after closing.")
	ground = get_step(entry, EAST)
	allocate(/obj/machinery/door/airlock/public, get_step(ground, EAST))
	ground.immediate_calculate_adjacent_turfs()
	gate.update_proximity(list(), list(visitor))
	TEST_ASSERT(!gate.narrow && gate.transitioning && !gate.vent_timer, "An approaching traveler could not wake the return route.")
	gate.finish_transition()
	TEST_ASSERT(snow.bound2[1] < 1.5 * ICON_SIZE_X && !QDELETED(last), "A closed door should stop fresh spray without removing settled snow.")
	for(var/obj/effect/decal/christmas_snow/patch in ground)
		TEST_ASSERT_EQUAL(patch, first, "Reopening the rift stacked snow on an existing patch.")
	TEST_ASSERT(other.teleport(visitor), "Could not return to the station.")
	TEST_ASSERT_EQUAL(visitor.loc, entry, "The rift has no way home.")
	TEST_ASSERT(visitor.get_temperature(entry.return_air()) < T0C, "A returning visitor escaped the station draft.")
	var/turf/place = locate(arrival.x - 12, arrival.y + 13, arrival.z)
	var/obj/structure/fireplace/christmas_planet/fire = locate() in place
	var/area/room = place.loc
	TEST_ASSERT(fire?.lit && !room.outdoors, "The lodge must be sheltered with a lit fire.")
	fire.flame_expiry_timer -= 3 HOURS
	fire.process(SSOBJ_DT)
	TEST_ASSERT(fire.lit && fire.light_range > 0, "The lodge fire went dark after its starting fuel ran out.")
	for(var/area/christmas_planet/region in GLOB.areas)
		TEST_ASSERT(!region.ambient_buzz && !length(region.ambientsounds), "Station ambience leaked into [region].")
	var/area/christmas_planet/outside = arrival.loc
	var/span_count = length(outside.cables)
	var/obj/structure/christmas_lantern/lamp = new(arrival)
	var/obj/structure/christmas_lantern/east_post = locate() in locate(arrival.x + 1, arrival.y - 1, arrival.z)
	var/obj/effect/christmas_lights/test_strand = new(arrival, lamp, east_post)
	TEST_ASSERT(test_strand in outside.cables, "A fresh span was not registered.")
	TEST_ASSERT(!(test_strand.appearance_flags & TILE_BOUND), "The whole strand disappears when its midpoint leaves view.")
	qdel(lamp)
	TEST_ASSERT(QDELETED(test_strand) && length(outside.cables) == span_count, "A deleted post left a floating cable.")
	TEST_ASSERT_EQUAL(length(outside.landings), 24, "Expected twelve village banks and twelve around the clearing.")
	for(var/obj/structure/powder_bank/bank as anything in outside.landings)
		var/turf/open/land = bank.loc
		TEST_ASSERT(!land.is_blocked_turf(), "A snowbank is obstructed at [COORD(land)].")
	var/turf/center = locate(arrival.x + 1, arrival.y + 29, arrival.z)
	TEST_ASSERT(istype(center.loc, /area/christmas_planet/clearing), "Could not find the arena.")
	var/turf/source = locate(arrival.x + 1, arrival.y + 17, arrival.z)
	var/obj/effect/abstract/wind_breeze/christmas_planet/breeze = locate() in source
	TEST_ASSERT_EQUAL(length(breeze?.patches), 163, "The wind did not find every outdoor patch.")
	var/turf/hearth = locate(arrival.x + 41, arrival.y + 20, arrival.z)
	var/obj/structure/fireplace/christmas_planet/guest_fire = locate() in hearth
	TEST_ASSERT(guest_fire?.lit && istype(hearth.loc, /area/christmas_planet/lodge/guesthouse), "Snowbell Lodge needs a lit hearth.")
	var/obj/structure/closet/crate/wooden/decorations = locate() in get_ranged_target_turf(hearth, WEST, 2)
	var/obj/structure/closet/crate/wooden/outfits = locate() in get_ranged_target_turf(hearth, EAST, 2)
	TEST_ASSERT(decorations && !(locate(/obj/item/mistletoe) in decorations) && (locate(/obj/item/snowman_decorations) in decorations), "The decorations crate should have snowman kits and no mistletoe.")
	TEST_ASSERT(outfits?.opened && (locate(/obj/item/clothing/suit/hooded/wintercoat/nova/christmas) in outfits.loc) && (locate(/obj/item/clothing/shoes/winterboots/christmas) in outfits.loc), "The outfits crate should start open and stocked.")
	// The sleigh trail crosses the approach to the porch. Keep both paths open.
	for(var/dx in 29 to 35)
		var/turf/approach = locate(arrival.x + dx, arrival.y + 17, arrival.z)
		TEST_ASSERT(!approach.is_blocked_turf(), "The Snowbell porch path is blocked at [COORD(approach)].")
	var/obj/item/snowman_decorations/kit = locate() in locate(arrival.x + 20, arrival.y + 16, arrival.z)
	TEST_ASSERT_NOTNULL(kit, "Missing the garden dressing kit.")
	var/obj/item/stack/sheet/mineral/snow/blocks = locate() in get_step(kit, NORTH)
	TEST_ASSERT(blocks?.amount >= 20, "The garden needs snow for four sculptures.")
	bystander.forceMove(get_step(kit, EAST))
	var/obj/item/stack/sheet/mineral/snow/handful = blocks.split_stack(5)
	bystander.put_in_hands(handful)
	for(var/datum/stack_recipe/recipe in handful.recipes)
		if(recipe.result_type == /obj/structure/statue/snow/snowman)
			handful.make_item(bystander, recipe)
			break
	var/obj/structure/statue/snow/snowman/figure = locate() in bystander.loc
	TEST_ASSERT_NOTNULL(figure, "Couldn't build a snowman in the garden.")
	allocated += figure
	for(var/outfit in list("caroler", "reindeer", "cat", "king", "snowman"))
		kit.interact_with_atom(figure, bystander)
		TEST_ASSERT_EQUAL(figure.icon_state, outfit, "The dressing kit skipped an outfit.")
	TEST_ASSERT_EQUAL(figure.icon, initial(figure.icon), "Removing the outfit did not restore the snowman.")
	for(var/turf/open/indoors in list(get_step(fire, SOUTH), get_step(hearth, SOUTH)))
		bystander.forceMove(indoors)
		TEST_ASSERT(abs(bystander.get_temperature(indoors.return_air()) - T20C) < 1, "Expected room temperature in [indoors.loc].")
	bystander.forceMove(locate(arrival.x + 34, arrival.y + 7, arrival.z))
	TEST_ASSERT(bystander.get_temperature(bystander.loc.return_air()) > T0C, "The spring deck was cold.")
	bystander.forceMove(center)
	TEST_ASSERT(bystander.get_temperature(center.return_air()) < T0C, "The clearing should feel cold.")
	var/bodytemperature = bystander.bodytemperature
	bystander.apply_christmas_chill(1 SECONDS)
	var/datum/status_effect/christmas_chill/chill = bystander.has_status_effect(/datum/status_effect/christmas_chill)
	TEST_ASSERT(chill && !chill.linked_alert && bystander.has_movespeed_modifier(/datum/movespeed_modifier/status_effect/christmas_chill), "A direct hit should slow without a separate alert.")
	TEST_ASSERT(bystander.bodytemperature < bodytemperature, "A direct hit did not chill exposed skin.")
	bodytemperature = bystander.bodytemperature
	ADD_TRAIT(bystander, TRAIT_RESISTCOLD, TRAIT_SOURCE_UNIT_TESTS)
	bystander.apply_christmas_chill()
	REMOVE_TRAIT(bystander, TRAIT_RESISTCOLD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT_EQUAL(bystander.bodytemperature, bodytemperature, "A repeat hit ignored cold resistance.")
	TEST_ASSERT_EQUAL(chill.duration, 3 SECONDS, "A repeat hit should refresh the existing chill.")
	chill.process(3)
	TEST_ASSERT(QDELETED(chill) && !bystander.has_movespeed_modifier(/datum/movespeed_modifier/status_effect/christmas_chill), "The direct hit left a permanent slowdown.")
	bystander.metabolism_efficiency = 0.8
	for(var/i in 1 to 60)
		bystander.dna.species.handle_body_temperature(bystander, SSMOBS_DT)
	TEST_ASSERT(bystander.mob_mood.has_mood_of_category("cold") && !bystander.get_fire_loss(), "The clearing should chill a hungry visitor without causing burns.")
	bystander.forceMove(locate(arrival.x + 32, arrival.y + 6, arrival.z))
	for(var/i in 1 to 30)
		bystander.dna.species.handle_body_temperature(bystander, SSMOBS_DT)
	TEST_ASSERT(!bystander.mob_mood.has_mood_of_category("cold"), "A visitor sitting in the hot spring still felt cold.")
	bystander.forceMove(get_step(entry, NORTH))
	// The painted rail must stop even a flying visitor. Only the far edge blocks sight.
	var/mob/living/carbon/human/consistent/flyer = allocate(/mob/living/carbon/human/consistent)
	ADD_TRAIT(flyer, TRAIT_MOVE_FLYING, TRAIT_SOURCE_UNIT_TESTS)
	for(var/dx in list(11, 51))
		var/turf/lookout = locate(arrival.x + dx, arrival.y + 49, arrival.z)
		flyer.forceMove(lookout)
		var/turf/rail = get_step(lookout, NORTH)
		TEST_ASSERT(istype(rail, /turf/closed/indestructible/christmas_valley) && !rail.opacity && (flyer.movement_type & FLYING), "Missing an open view from the overlook.")
		TEST_ASSERT(!flyer.Move(rail, NORTH) && flyer.loc == lookout, "A visitor flew through the lookout rail.")
		var/turf/sky = get_ranged_target_turf(lookout, NORTH, 6)
		TEST_ASSERT(istype(sky, /turf/closed/indestructible/christmas_valley/sky/edge) && sky.opacity && sky.density, "The sky must seal the map boundary.")
	qdel(flyer)
	for(var/side in list(-1, 1))
		for(var/row in list(7, 13, 19, 33, 39, 45))
			var/turf/threshold = locate(arrival.x + 47 + side * 2, arrival.y + row - 9, arrival.z)
			var/obj/structure/mineral_door/wood/christmas_planet/room_door = locate() in threshold
			TEST_ASSERT(room_door && room_door.dir == (side < 0 ? WEST : EAST), "A room is missing its inside latch at [COORD(threshold)].")
			var/turf/inside = get_step(room_door, room_door.dir)
			var/turf/hallway = get_step(room_door, turn(room_door.dir, 180))
			TEST_ASSERT(!inside.is_blocked_turf(), "The room entry is obstructed at [COORD(inside)].")
			var/turf/room_center = get_ranged_target_turf(threshold, room_door.dir, 3)
			if(side == 1 && row == 33)
				TEST_ASSERT(istype(inside.loc, /area/christmas_planet/lodge/guesthouse/bathroom), "Missing the lodge bathroom.")
				var/list/fixtures = range(3, room_center)
				TEST_ASSERT((locate(/obj/structure/toilet) in fixtures) && (locate(/obj/structure/sink) in fixtures) && (locate(/obj/machinery/shower) in fixtures), "The lodge bathroom is missing a fixture.")
			else
				var/obj/structure/bed/oversized/double/bed = locate() in range(2, room_center)
				TEST_ASSERT(istype(inside.loc, /area/christmas_planet/lodge/guesthouse/bedroom) && bed?.max_buckled_mobs >= 2, "Missing a double room at [COORD(threshold)].")
			bystander.forceMove(inside)
			TEST_ASSERT(bystander.get_temperature(inside.return_air()) > T0C, "A guest room was frosty.")
			TEST_ASSERT(hallway.loc == hearth.loc && !hallway.is_blocked_turf(), "Guests cannot reach [COORD(threshold)] from the hall.")
	bystander.forceMove(get_step(entry, NORTH))
	TEST_ASSERT_NULL(breeze.nearby_snow(list()), "Empty village should not have active weather.")
	TEST_ASSERT_NULL(breeze.nearby_snow(list(visitor)), "Station visitors triggered weather at a distance.")
	visitor.forceMove(center)
	var/list/nearby = breeze.nearby_snow(list(visitor))
	TEST_ASSERT(length(nearby) && length(nearby) <= 20, "The clearing should update only local snow.")
	var/obj/structure/powder_bank/gust_bank = outside.landings[1]
	var/obj/effect/abstract/christmas_snow/snow_patch = nearby[1]
	TEST_ASSERT_EQUAL(PLANE_TO_TRUE(snow_patch.plane), ABOVE_GAME_PLANE, "Snowflakes bypassed terrain visibility.")
	TEST_ASSERT_EQUAL(/obj/effect/temp_visual/christmas_crosswind::plane, ABOVE_GAME_PLANE, "Blowing snow bypassed terrain visibility.")
	TEST_ASSERT_NULL(arrival.wind_surface(), "Loose powder should only lift from banks.")
	TEST_ASSERT(!gust_bank.particles.spawning, "The snowbank sheds powder without a gust.")
	breeze.blow_snow(nearby, -2)
	TEST_ASSERT(snow_patch.particles.gravity[1] < 0 && gust_bank.particles.gravity[1] < 0 && gust_bank.particles.spawning, "Snow did not follow a westward gust.")
	breeze.blow_snow(nearby, 1)
	TEST_ASSERT(snow_patch.particles.gravity[1] > 0 && gust_bank.particles.gravity[1] > 0, "The powder did not reverse with the flakes.")
	breeze.blow_snow(nearby, 0)
	TEST_ASSERT(!gust_bank.particles.spawning && snow_patch.particles.spawning, "Only the airborne snow should continue after a gust.")
	var/normal_fall = snow_patch.particles.gravity[2]
	breeze.blow_snow(nearby, 2, NORTH)
	TEST_ASSERT(snow_patch.particles.gravity[2] > normal_fall, "A north gust failed to blow the flakes north.")
	breeze.blow_snow(nearby, 0)
	TEST_ASSERT_EQUAL(snow_patch.particles.gravity[2], normal_fall, "Vertical wind did not return to gentle snowfall.")
	var/obj/effect/abstract/christmas_snow/extra = allocate(/obj/effect/abstract/christmas_snow, snow_patch.loc)
	var/list/gust = breeze.nearby_snow(list(visitor))
	TEST_ASSERT(extra in gust, "New snow missed the next gust.")
	qdel(extra)
	TEST_ASSERT(!(extra in breeze.patches), "A deleted snow emitter stayed in the weather list.")
	breeze.blow_snow(gust, 0)
	var/health = visitor.health
	var/turf/destination = get_ranged_target_turf(breeze, NORTH, 3)
	TEST_ASSERT(christmas_fling(visitor, destination), "The first flight failed to start.")
	qdel(visitor.loc)
	TEST_ASSERT_EQUAL(visitor.loc, center, "An interrupted flight stranded the visitor.")
	TEST_ASSERT(christmas_fling(visitor, destination), "The flight back to the clearing failed to start.")
	var/obj/effect/christmas_flight/flight = visitor.loc
	flight.advance(flight.started + 1.5 SECONDS)
	TEST_ASSERT_EQUAL(visitor.loc, destination, "The visitor missed the clearing entrance.")
	TEST_ASSERT_EQUAL(visitor.health, health, "The soft landing caused damage.")
	gate.update_proximity(list(bystander), list())
	TEST_ASSERT(bystander.get_temperature(bystander.loc.return_air()) < T0C, "The returning visitor missed the station draft.")
	qdel(gate)
	TEST_ASSERT(bystander.get_temperature(bystander.loc.return_air()) > T0C, "The station stayed cold after rift removal.")
	TEST_ASSERT(visitor.get_temperature(visitor.loc.return_air()) < T0C, "Removing the rift thawed the village.")
	TEST_ASSERT(QDELETED(trail) && !QDELETED(first) && !QDELETED(last), "Removing the rift should clear only airborne snow.")
	TEST_ASSERT(QDELETED(hiss) && QDELETED(wind), "The draft outlived the rift.")
	TEST_ASSERT(QDELETED(other), "A stranded portal remains on the map.")

/datum/unit_test/christmas_banks/Run()
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(run_loc_floor_bottom_left)
	TEST_ASSERT(gate, "No entrance to the village.")
	allocated += gate
	var/turf/arrival = gate.linked.loc
	var/turf/center = locate(arrival.x + 1, arrival.y + 29, arrival.z)
	var/obj/structure/christmas_snow_anomaly/storm = locate() in center
	var/mob/living/carbon/human/consistent/rider = allocate(/mob/living/carbon/human/consistent, center)
	var/health = rider.health
	for(var/list/offset as anything in list(list(7, 7), list(10, 3), list(3, 10)))
		for(var/east in list(-1, 1))
			for(var/north in list(-1, 1))
				var/dx = east * offset[1]
				var/dy = north * offset[2]
				var/turf/bank = locate(center.x + dx, center.y + dy, center.z)
				TEST_ASSERT(locate(/obj/structure/powder_bank/rim) in bank, "Missing drift at [dx], [dy].")
				rider.forceMove(get_step_towards(bank, center))
				TEST_ASSERT(christmas_fling(rider, encounter = storm), "Failed to launch toward [dx], [dy].")
				var/obj/effect/christmas_flight/flight = rider.loc
				TEST_ASSERT_EQUAL(flight.destination, bank, "Flight missed the nearest drift.")
				flight.advance(flight.started + 0.85 SECONDS)
				TEST_ASSERT(flight.loc == bank && rider.loc == flight && !(rider in storm.powder), "Rider did not land in the drift.")
				flight.try_return(rider)
				TEST_ASSERT(!flight.returning, "Skipped the one-second wait in the snow.")
				flight.return_at = world.time
				TEST_ASSERT(flight.try_return(rider) && flight.returning, "Rider couldn't escape the drift.")
				flight.advance(flight.started + 0.85 SECONDS)
				TEST_ASSERT_EQUAL(rider.loc, locate(center.x + round(dx * 0.7, 1), center.y + round(dy * 0.7, 1), center.z), "Wrong side on return from [dx], [dy].")
				TEST_ASSERT((rider in storm.powder) && storm.tree_safe(rider) && !length(storm.bank_flights), "Missing powder, grace or carrier cleanup.")
	var/turf/start = get_ranged_target_turf(storm, EAST, 8)
	rider.forceMove(start)
	TEST_ASSERT(christmas_fling(rider, encounter = storm), "No flight for obstruction check.")
	var/obj/effect/christmas_flight/blocked = rider.loc
	var/turf/obstacle = blocked.destination
	allocate(/obj/machinery/door/airlock/public, obstacle)
	blocked.advance(blocked.started + 0.85 SECONDS)
	TEST_ASSERT_EQUAL(rider.loc, start, "A blocked destination stranded the rider.")
	TEST_ASSERT(christmas_fling(rider, encounter = storm), "An obstructed bank prevented all flights.")
	var/obj/effect/christmas_flight/alternate = rider.loc
	TEST_ASSERT_NOTEQUAL(alternate.destination, obstacle, "Selected an obstructed bank.")
	alternate.advance(alternate.started + 0.85 SECONDS)
	rider.forceMove(center)
	TEST_ASSERT(!alternate.rider && !length(storm.bank_flights), "Forced movement left a registered carrier.")
	TEST_ASSERT(!SSspatial_grid.untracked_movable_error(rider), "Leaving a drift left a stale hearing cell.")
	var/obj/effect/christmas_flight/trapped = new(center, rider, get_ranged_target_turf(center, NORTHEAST, 7), storm)
	trapped.advance(trapped.started + 0.85 SECONDS)
	trapped.return_at = world.time
	for(var/turf/tile in range(1, get_ranged_target_turf(center, NORTHEAST, 5)))
		allocate(/obj/structure/table/wood, tile)
	TEST_ASSERT(trapped.try_return(rider) && rider.loc == center && !length(storm.bank_flights), "Blocked return tiles trapped the rider in a drift.")
	storm.set_powder(rider)
	RegisterSignal(rider, COMSIG_MOVABLE_MOVED, PROC_REF(interrupt_boarding))
	TEST_ASSERT(!christmas_fling(rider, encounter = storm) && !length(storm.bank_flights) && (rider in storm.powder), "Interrupted boarding left a flight or spent powder.")
	TEST_ASSERT_EQUAL(rider.health, health, "A drift injured a rider.")
	storm.reset_clearing()

/datum/unit_test/christmas_banks/proc/interrupt_boarding(mob/living/rider, atom/old_loc)
	SIGNAL_HANDLER
	UnregisterSignal(rider, COMSIG_MOVABLE_MOVED)
	rider.forceMove(old_loc)

/datum/unit_test/christmas_skating/Run()
	var/turf/open/entry = run_loc_floor_bottom_left
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(entry)
	TEST_ASSERT(gate, "The winter rift is unavailable.")
	allocated += gate
	var/turf/arrival = gate.linked.loc
	// The first southern tile has ice to its northwest, even though its west side is snow.
	var/turf/open/floor/christmas_lake/edge = locate(arrival.x + 8, arrival.y, arrival.z)
	edge.smooth_icon()
	TEST_ASSERT_EQUAL(edge.smoothing_junction, NORTH_JUNCTION | EAST_JUNCTION | NORTHEAST_JUNCTION | NORTHWEST_JUNCTION, "Stepped shore lost its diagonal.")
	TEST_ASSERT(edge.icon_state in icon_states(edge.icon), "Missing a shoreline sprite.")
	TEST_ASSERT("bank-[edge.smoothing_junction]" in icon_states(edge.icon), "Missing the snow texture mask.")
	var/turf/open/bank = get_step(edge, SOUTH)
	TEST_ASSERT(istype(bank, /turf/open/misc/snow/actually_safe/christmas_planet), "Missing the snowy bank.")
	var/turf/start = locate(arrival.x + 8, arrival.y + 5, arrival.z)
	// A real slip should keep moving a fallen visitor without starting the blade loop.
	for(var/intent in list(MOVE_INTENT_RUN, MOVE_INTENT_WALK))
		var/mob/living/carbon/human/visitor = allocate(/mob/living/carbon/human/consistent, bank)
		visitor.set_move_intent(intent)
		TEST_ASSERT(visitor.Move(edge, NORTH), "Could not step onto the pond.")
		TEST_ASSERT(visitor.IsKnockdown() && visitor.body_position == LYING_DOWN, "A visitor without skates stayed upright in [intent] mode.")
		TEST_ASSERT_NULL(visitor.GetComponent(/datum/component/pond_glide), "The skating timer competed with the slip.")
		TEST_ASSERT(!HAS_TRAIT(visitor, TRAIT_SILENT_FOOTSTEPS), "Bare feet lost their normal footsteps on ice.")
		var/datum/move_loop/slide = GLOB.move_manager.processing_on(visitor, SSmovement)
		var/turf/expected = edge
		for(var/step_number in 1 to 2)
			TEST_ASSERT(!QDELETED(slide), "The slip stopped before step [step_number].")
			expected = get_step(expected, NORTH)
			slide.process()
			TEST_ASSERT(visitor.loc == expected && visitor.body_position == LYING_DOWN, "The fallen visitor did not keep sliding.")
		TEST_ASSERT(!(locate(/obj/effect/temp_visual/skate_mark) in edge), "Bare feet cut blade marks.")
		qdel(visitor)

	var/mob/living/carbon/human/consistent/skater = allocate(/mob/living/carbon/human/consistent, start)
	var/turf/next = get_step(start, EAST)
	var/obj/structure/skate_rack/rack = locate() in locate(arrival.x - 4, arrival.y + 4, arrival.z)
	TEST_ASSERT_NOTNULL(rack, "Missing the lodge skate rack.")
	var/mob/living/carbon/human/guest = allocate(/mob/living/carbon/human/consistent, get_step(rack, SOUTH))
	guest.ckey = "christmasskater"
	rack.attack_hand(guest)
	var/obj/item/clothing/shoes/ice_skates/loaner_skates = guest.get_active_held_item()
	TEST_ASSERT(istype(loaner_skates), "The rack did not give the guest skates.")
	TEST_ASSERT((loaner_skates.supports_variations_flags & CLOTHING_DIGITIGRADE_VARIATION) && loaner_skates.worn_icon_digi != loaner_skates.worn_icon && (loaner_skates.worn_icon_state in icon_states(loaner_skates.worn_icon_digi)), "The skates need dedicated digitigrade art.")
	for(var/skate_sheet in list(loaner_skates.worn_icon, loaner_skates.worn_icon_digi))
		for(var/direction in GLOB.cardinals)
			var/icon/runner_frame = icon(skate_sheet, loaner_skates.worn_icon_state, direction)
			// x=12, y=33 relative to the 32px mob, two rows below the usual soles.
			TEST_ASSERT(runner_frame.GetPixel(29, 15), "No blade below the soles in [skate_sheet] facing [direction].")
	guest.dropItemToGround(loaner_skates)
	rack.attack_hand(guest)
	TEST_ASSERT_NULL(guest.get_active_held_item(), "One guest took a second pair.")
	guest.ckey = "christmasvisitor"
	rack.attack_hand(guest)
	TEST_ASSERT(istype(guest.get_active_held_item(), /obj/item/clothing/shoes/ice_skates), "A second guest could not get skates.")
	guest.ckey = null
	rack.borrowers -= list("christmasskater", "christmasvisitor")
	allocated += loaner_skates
	loaner_skates.forceMove(start)
	TEST_ASSERT(skater.equip_to_slot_if_possible(loaner_skates, ITEM_SLOT_FEET), "Could not put on skates.")
	TEST_ASSERT(skater.Move(next, EAST), "The skater could not move.")
	TEST_ASSERT(!skater.IsKnockdown(), "Skates failed to protect their wearer.")
	var/datum/component/pond_glide/glide = skater.GetComponent(/datum/component/pond_glide)
	TEST_ASSERT(glide && (locate(/obj/effect/temp_visual/skate_mark) in next), "First stride left no marks.")
	TEST_ASSERT(HAS_TRAIT(skater, TRAIT_SILENT_FOOTSTEPS), "The first skating stride played a footstep.")
	var/stride_delay = max(world.tick_lag, skater.cached_multiplicative_slowdown)
	var/stride_time = CEILING(stride_delay, world.tick_lag)
	TEST_ASSERT_EQUAL(timeleft(glide.timer), stride_time, "Coasting should begin as the stride finishes.")
	var/datum/sound_token/blades = glide.blades
	TEST_ASSERT(blades?.sound.repeat && blades.source == skater, "The blade loop did not start on the skater.")
	var/obj/effect/temp_visual/skate_mark/first_cut = locate() in start
	TEST_ASSERT(first_cut && first_cut.icon_state == "track-0-[EAST]", "The first cut should start at the skater's feet.")
	TEST_ASSERT_EQUAL(glide.last.icon_state, "track-[WEST]-0", "The landing cut extended beyond the blades.")
	advance(glide)
	TEST_ASSERT_EQUAL(skater.loc, get_step(next, EAST), "The skater did not coast.")
	TEST_ASSERT(HAS_TRAIT(skater, TRAIT_SILENT_FOOTSTEPS), "Coasting played a footstep.")
	var/obj/effect/temp_visual/skate_mark/blade_track = locate() in next
	TEST_ASSERT_EQUAL(blade_track.icon_state, "track-[WEST]-[EAST]", "The two strokes did not join.")
	TEST_ASSERT(LOW_FLOOR_LAYER < blade_track.layer && blade_track.layer < edge.layer && blade_track.layer < bank.layer, "Blade strokes must sit between the ice and the shore.")
	TEST_ASSERT_EQUAL(blade_track.pixel_y, -21, "The stroke is no longer at the skater's feet.")
	blade_track = glide.last
	var/old_timer = glide.timer
	TEST_ASSERT(skater.Move(get_step(skater, NORTH), NORTH), "Could not turn north.")
	TEST_ASSERT(!timeleft(old_timer) && timeleft(glide.timer) == stride_time, "Steering failed to replace the coast with a fresh stride.")
	TEST_ASSERT_EQUAL(blade_track.icon_state, "track-[WEST]-[NORTH]", "The bend did not connect to both neighbors.")
	blade_track = glide.last
	var/turf/provisional = get_step(skater, NORTH)
	TEST_ASSERT(skater.Move(get_step(skater, NORTHEAST), NORTHEAST), "Could not turn northeast.")
	TEST_ASSERT(!(locate(/obj/effect/temp_visual/skate_mark) in provisional), "A diagonal left a second track on the intermediate tile.")
	TEST_ASSERT_EQUAL(blade_track.icon_state, "track-[SOUTH]-[NORTHEAST]", "A diagonal left a square corner.")
	TEST_ASSERT_EQUAL(glide.heading, NORTHEAST, "The glide lost its diagonal direction.")
	TEST_ASSERT_EQUAL(glide.blades, blades, "Coasting or turning restarted the blade loop.")
	TEST_ASSERT_EQUAL(glide.last.icon_state, "track-[SOUTHWEST]-0", "A fresh track ran ahead of the skates.")
	TEST_ASSERT_EQUAL(timeleft(glide.timer), FLOOR(stride_delay * sqrt(2), world.tick_lag), "A diagonal should last as long as a normal diagonal stride.")
	old_timer = glide.timer
	var/turf/stop = skater.loc
	skater.set_move_intent(MOVE_INTENT_WALK)
	skater.set_move_intent(MOVE_INTENT_RUN)
	TEST_ASSERT(skater.loc == stop && !timeleft(old_timer) && QDELETED(glide), "A quick walk toggle did not cancel momentum immediately.")
	TEST_ASSERT(!HAS_TRAIT(skater, TRAIT_SILENT_FOOTSTEPS), "Braking left footsteps muted.")
	TEST_ASSERT(QDELETED(blades), "Braking left the blade loop playing.")

	// A pull interrupts the glide during MOVED, before the blade sound's movement detector runs.
	skater.forceMove(start)
	TEST_ASSERT(skater.Move(next, EAST), "Could not start skating before the pull.")
	glide = skater.GetComponent(/datum/component/pond_glide)
	blades = glide?.blades
	TEST_ASSERT_NOTNULL(blades, "The skater needs an active blade loop before the pull.")
	guest.forceMove(get_step(next, NORTH))
	guest.start_pulling(skater)
	TEST_ASSERT_EQUAL(skater.pulledby, guest, "The guest could not pull the skater.")
	TEST_ASSERT(skater.Move(start, WEST), "Could not step while being pulled.")
	TEST_ASSERT(QDELETED(glide) && QDELETED(blades), "The interrupted glide left the blade loop running.")
	TEST_ASSERT(!HAS_TRAIT(skater, TRAIT_SILENT_FOOTSTEPS), "The interrupted glide left footsteps muted.")
	guest.stop_pulling()

	skater.forceMove(start)
	TEST_ASSERT(skater.Move(next, EAST), "Could not start a full glide.")
	glide = skater.GetComponent(/datum/component/pond_glide)
	var/initial_speed = skater.glide_size
	var/previous_delay = timeleft(glide.timer)
	for(var/step_number in 1 to 3)
		var/turf/expected = get_step(skater, EAST)
		advance(glide)
		TEST_ASSERT_EQUAL(skater.loc, expected, "Coast [step_number] did not travel exactly one tile.")
		var/delay = timeleft(glide.timer)
		TEST_ASSERT(delay > previous_delay, "Coast [step_number] did not slow down.")
		TEST_ASSERT_EQUAL(skater.glide_size, round(DELAY_TO_GLIDE_SIZE(delay), 1), "Coast [step_number] animation did not fill its timer.")
		previous_delay = delay
	stop = skater.loc
	advance(glide)
	TEST_ASSERT(QDELETED(glide) && skater.loc == stop && skater.glide_size == initial_speed, "Coasting failed to stop cleanly after three tiles.")
	skater.forceMove(locate(arrival.x + 16, arrival.y + 5, arrival.z))
	next = get_step(skater, EAST)
	skater.Move(next, EAST)
	glide = skater.GetComponent(/datum/component/pond_glide)
	TEST_ASSERT(glide, "A new stride did not restart skating.")
	advance(glide)
	TEST_ASSERT_EQUAL(skater.loc, next, "Momentum crossed the shore.")
	TEST_ASSERT(!skater.GetComponent(/datum/component/pond_glide), "The shore did not end coasting.")
	skater.forceMove(bank)
	TEST_ASSERT(skater.Move(edge, NORTH) && HAS_TRAIT(skater, TRAIT_SILENT_FOOTSTEPS), "Skates played a footstep on entry.")
	glide = skater.GetComponent(/datum/component/pond_glide)
	blades = glide.blades
	TEST_ASSERT_NOTNULL(blades, "Stepping onto ice did not start the blade loop.")
	TEST_ASSERT(skater.Move(bank, SOUTH) && !HAS_TRAIT(skater, TRAIT_SILENT_FOOTSTEPS), "Skates muted footsteps on the snowy bank.")
	TEST_ASSERT(QDELETED(blades), "The blade loop followed the skater onto snow.")

	TEST_ASSERT(skater.Move(edge, NORTH), "Could not return to the ice.")
	glide = skater.GetComponent(/datum/component/pond_glide)
	blades = glide.blades
	var/obj/item/clothing/shoes/ice_skates/spare = allocate(/obj/item/clothing/shoes/ice_skates)
	skater.put_in_hands(spare)
	skater.dropItemToGround(spare)
	TEST_ASSERT(!QDELETED(glide), "Dropping spare skates interrupted the worn pair.")
	skater.dropItemToGround(loaner_skates)
	TEST_ASSERT(QDELETED(glide) && QDELETED(blades) && !HAS_TRAIT(skater, TRAIT_SILENT_FOOTSTEPS), "Removing skates left the rider coasting.")

/// Fire the next step synchronously without leaving a second callback queued.
/datum/unit_test/christmas_skating/proc/advance(datum/component/pond_glide/glide)
	deltimer(glide.timer)
	glide.glide()

/// Use the actual reservation with a disposable encounter so failed assertions
/// cannot leave the shared boss running or visitors frozen in later tests.
/datum/unit_test/christmas_freeze/Run()
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(run_loc_floor_bottom_left)
	TEST_ASSERT(gate, "No entrance to the winter village.")
	allocated += gate
	var/turf/arrival = gate.linked.loc
	var/turf/center = locate(arrival.x + 1, arrival.y + 29, arrival.z)
	var/obj/structure/christmas_snow_anomaly/dormant = locate() in center
	TEST_ASSERT(dormant && !dormant.phase, "Missing dormant anomaly.")
	var/obj/structure/christmas_snow_anomaly/giant = allocate(/obj/structure/christmas_snow_anomaly, center, dormant.breeze)
	var/obj/effect/christmas_snowflake/etching = giant.etching
	var/turf/start = get_step(center, SOUTH)
	var/mob/living/runner = allocate(/mob/living/carbon/human/consistent, start)
	var/mob/living/skater = allocate(/mob/living/carbon/human/consistent, get_step(center, NORTH))
	var/obj/item/clothing/shoes/ice_skates/skates = allocate(/obj/item/clothing/shoes/ice_skates, skater.loc)
	TEST_ASSERT(skater.equip_to_slot_if_possible(skates, ITEM_SLOT_FEET), "Could not equip the skater.")
	var/list/players = list(runner, skater)
	var/health = runner.health
	giant.throw_snowballs(players)
	giant.push_player(runner, EAST, 2)
	break_shell(giant, players)
	TEST_ASSERT(giant.phase == 3 && giant.stage == "freeze" && giant.icon != initial(giant.icon), "The anomaly skipped its spinning rise.")
	var/obj/effect/christmas_ice_light/frost_light = giant.ice_sheet?.frost_light
	TEST_ASSERT(frost_light && frost_light.loc == center && PLANE_TO_TRUE(frost_light.plane) == LIGHTING_PLANE, "The clearing did not light up with the freeze.")
	TEST_ASSERT(!frost_light.mouse_opacity && !(frost_light.appearance_flags & TILE_BOUND), "The light can intercept clicks or vanish at the edge of view.")
	TEST_ASSERT_EQUAL(giant.deadline, world.time - 2 + 5.3 SECONDS, "A late tick moved the release off the recording.")
	TEST_ASSERT(!length(giant.shoves) && !length(giant.snowballs) && runner.loc == start, "A retaliation continued into the freeze.")
	var/obj/effect/overlay/christmas_ice_prison/crystal = giant.prisons[runner]
	TEST_ASSERT(crystal && crystal.icon_state == "freeze" && (crystal in runner.vis_contents), "The ice crystal did not form around the rider.")
	TEST_ASSERT(HAS_TRAIT_FROM(runner, TRAIT_IMMOBILIZED, REF(giant)) && !(runner.mobility_flags & MOBILITY_MOVE), "The frozen rider could still steer.")
	TEST_ASSERT(!runner.Move(get_step(start, EAST), EAST), "A pull could drag the rider out of the crystal.")
	TEST_ASSERT(HAS_TRAIT_FROM(skater, TRAIT_IMMOBILIZED, REF(giant)), "Skates let a rider skip the opening freeze.")

	// The outer drifts are part of the fight even though they remain snowy.
	skater.forceMove(locate(center.x + 3, center.y + 10, center.z))
	TEST_ASSERT(skater in giant.prisons, "A rider in a rim drift escaped the freeze.")
	// A forced departure frees the rider without clearing an unrelated immobilization.
	ADD_TRAIT(skater, TRAIT_IMMOBILIZED, TRAIT_SOURCE_UNIT_TESTS)
	skater.forceMove(get_ranged_target_turf(center, SOUTH, 11))
	TEST_ASSERT(!(skater in giant.prisons) && !HAS_TRAIT_FROM(skater, TRAIT_IMMOBILIZED, REF(giant)) && HAS_TRAIT_FROM(skater, TRAIT_IMMOBILIZED, TRAIT_SOURCE_UNIT_TESTS), "Leaving the clearing removed the wrong movement lock.")
	REMOVE_TRAIT(skater, TRAIT_IMMOBILIZED, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(stride(skater, EAST), "A rider taken outside was trapped until the next process tick.")
	skater.forceMove(get_step(center, NORTH))
	seek(giant, players, 3.9 SECONDS)
	var/obj/effect/overlay/christmas_ice_prison/returning = giant.prisons[skater]
	TEST_ASSERT(crystal.icon_state == "freeze" && returning?.icon_state == "held", "The ice cracked early or a late arrival replayed its growth.")
	var/icon/held = icon(returning.icon, returning.icon_state)
	var/list/center_pixel = rgb2num(held.GetPixel(40, 40))
	TEST_ASSERT(length(center_pixel) == 4 && center_pixel[4] > 0 && center_pixel[4] < 255, "The crystal must leave the rider visible through the ice.")
	seek(giant, players, 4 SECONDS)
	TEST_ASSERT(crystal.icon_state == "crack" && returning.icon_state == "crack", "The ice missed the four-second snap.")
	SEND_SIGNAL(skater, COMSIG_MOB_LOGOUT)
	TEST_ASSERT(QDELETED(returning) && !HAS_TRAIT(skater, TRAIT_IMMOBILIZED), "Logout left a rider frozen.")
	giant.advance(players)
	returning = giant.prisons[skater]
	TEST_ASSERT_EQUAL(returning?.icon_state, "crack", "A reconnect missed the current crack.")
	seek(giant, players, 4.8 SECONDS)
	TEST_ASSERT_EQUAL(crystal.icon_state, "shatter", "The crystal missed the crash.")
	TEST_ASSERT(!length(crystal.overlays) && !length(returning.overlays), "An intact ice mask still covered the riders after shattering.")
	seek(giant, players, 5.2 SECONDS)
	TEST_ASSERT(HAS_TRAIT(runner, TRAIT_IMMOBILIZED) && !giant.can_ride(runner), "A rider could move before 5.3 seconds.")
	seek(giant, players, 5.3 SECONDS)
	TEST_ASSERT(giant.stage == "sweep" && giant.stage_start == world.time && giant.icon == initial(giant.icon), "The first attack missed the release.")
	TEST_ASSERT(!length(giant.prisons) && QDELETED(crystal) && QDELETED(returning) && (runner.mobility_flags & MOBILITY_MOVE) && giant.tree_safe(runner), "A rider stayed frozen or was exposed to a passing tree on release.")

	// The circle reaches the sides of the 19-tile clearing and leaves the corners snowy.
	var/obj/effect/christmas_frozen_clearing/ice = giant.ice_sheet
	TEST_ASSERT(ice && ice.loc == center && !(ice.appearance_flags & TILE_BOUND), "The sheet vanishes when the center leaves view.")
	TEST_ASSERT(giant.etching == etching && etching.loc == center && ice.plane == etching.plane && ice.layer < etching.layer, "The ice covered or replaced the snowflake.")
	TEST_ASSERT(ice.frost_light == frost_light && frost_light.icon == ice.icon && frost_light.icon_state == ice.icon_state, "The light changed or lost its circular mask on release.")
	TEST_ASSERT(frost_light.pixel_x == ice.pixel_x && frost_light.pixel_y == ice.pixel_y, "The light missed the edge of the ice.")
	var/icon/sheet = icon(ice.icon, ice.icon_state)
	for(var/turf/tile in range(10, center))
		var/px = (tile.x - center.x) * ICON_SIZE_X - ice.pixel_x + 17
		var/py = (tile.y - center.y) * ICON_SIZE_Y - ice.pixel_y + 17
		var/on_ice = get_dist_euclidean(center, tile) <= 9.5
		TEST_ASSERT_EQUAL(!!sheet.GetPixel(px, py), on_ice, "The ice sprite missed the circular outline at [COORD(tile)].")
		TEST_ASSERT_EQUAL(!!ice.covers(tile), on_ice, "The slippery surface disagrees with the ice at [COORD(tile)].")

	// Trigger the post-client-move signal only on voluntary strides.
	skater.set_move_intent(MOVE_INTENT_RUN)
	TEST_ASSERT(stride(skater, EAST) && !(skater in giant.coasts), "The skater lost traction at a run.")
	runner.set_move_intent(MOVE_INTENT_WALK)
	TEST_ASSERT(stride(runner, WEST) && !(runner in giant.coasts), "Walking on the dusted ice started a slide.")
	runner.set_move_intent(MOVE_INTENT_RUN)
	TEST_ASSERT(stride(runner, EAST) && timeleft(giant.coasts[runner]), "A running stride had no momentum.")
	deltimer(giant.coasts[runner])
	giant.coast(runner, start, EAST)
	TEST_ASSERT(runner.loc == get_step(start, EAST) && !(runner in giant.coasts), "A runner should coast exactly one extra tile.")
	TEST_ASSERT(!runner.IsKnockdown() && runner.body_position != LYING_DOWN && runner.health == health, "The clearing's ice injured or floored a rider.")
	TEST_ASSERT(stride(runner, WEST) && timeleft(giant.coasts[runner]), "The runner could not turn back.")
	skater.forceMove(get_step(start, WEST))
	deltimer(giant.coasts[runner])
	giant.coast(runner, start, WEST)
	TEST_ASSERT_EQUAL(runner.loc, start, "A coast crossed a new obstruction.")

	// A brief interruption must cancel the queued step even if it ends before the timer.
	TEST_ASSERT(stride(runner, EAST) && timeleft(giant.coasts[runner]), "Missing stride before braking.")
	var/pending = giant.coasts[runner]
	runner.set_move_intent(MOVE_INTENT_WALK)
	runner.set_move_intent(MOVE_INTENT_RUN)
	TEST_ASSERT(!timeleft(pending) && !(runner in giant.coasts), "A quick walk toggle left momentum.")
	TEST_ASSERT(stride(runner, WEST) && timeleft(giant.coasts[runner]), "Missing stride before a pull.")
	skater.start_pulling(runner)
	TEST_ASSERT_EQUAL(runner.pulledby, skater, "Could not interrupt the runner with a pull.")
	skater.stop_pulling()
	TEST_ASSERT(!(runner in giant.coasts), "A released rider kept sliding.")
	TEST_ASSERT(stride(runner, EAST) && timeleft(giant.coasts[runner]), "Missing stride before logout.")
	SEND_SIGNAL(runner, COMSIG_MOB_LOGOUT)
	TEST_ASSERT(!(runner in giant.coasts), "Logout left a pending slide.")
	giant.update_players(players)
	TEST_ASSERT(stride(runner, EAST) && timeleft(giant.coasts[runner]), "The rider could not slide after reconnecting.")
	var/turf/stop = runner.loc
	var/obj/item/clothing/shoes/ice_skates/spare = allocate(/obj/item/clothing/shoes/ice_skates, stop)
	TEST_ASSERT(runner.equip_to_slot_if_possible(spare, ITEM_SLOT_FEET), "Could not put on skates during a slide.")
	deltimer(giant.coasts[runner])
	giant.coast(runner, stop, EAST)
	TEST_ASSERT_EQUAL(runner.loc, stop, "A pending step ignored newly equipped skates.")
	runner.dropItemToGround(spare)

	// A diagonal stride can put both endpoints on ice but take a cardinal step through snow.
	runner.forceMove(locate(center.x + 7, center.y + 6, center.z))
	TEST_ASSERT(stride(runner, NORTHWEST) && timeleft(giant.coasts[runner]), "Missing diagonal stride near the rim.")
	stop = runner.loc
	deltimer(giant.coasts[runner])
	giant.coast(runner, stop, NORTHWEST)
	TEST_ASSERT_EQUAL(runner.loc, stop, "A diagonal coast cut across the snowy rim.")
	runner.forceMove(start)
	TEST_ASSERT(stride(runner, NORTHEAST) && timeleft(giant.coasts[runner]), "Missing diagonal stride on clear ice.")
	stop = runner.loc
	deltimer(giant.coasts[runner])
	giant.coast(runner, stop, NORTHEAST)
	TEST_ASSERT_EQUAL(runner.loc, get_step(stop, NORTHEAST), "An unobstructed diagonal coast stopped short.")

	// Both tiles are still in the arena. Only the inner one has ice.
	var/turf/edge = locate(center.x + 8, center.y + 4, center.z)
	runner.forceMove(get_step(edge, WEST))
	TEST_ASSERT(stride(runner, EAST), "Could not run to the edge of the ice.")
	if(runner in giant.coasts)
		deltimer(giant.coasts[runner])
		giant.coast(runner, edge, EAST)
	TEST_ASSERT_EQUAL(runner.loc, edge, "Momentum carried a rider onto the snow.")
	TEST_ASSERT(stride(runner, EAST) && !(runner in giant.coasts), "Running off the circle started a slide.")
	TEST_ASSERT(stride(runner, WEST) && !(runner in giant.coasts), "The snowy approach gave a rider momentum.")
	TEST_ASSERT(stride(runner, WEST), "The rider could not run before the thaw.")
	pending = giant.coasts[runner]
	TEST_ASSERT(timeleft(pending), "No momentum to cancel at victory.")
	giant.finish()
	TEST_ASSERT(!giant.ice_sheet && !QDELETED(ice) && !timeleft(pending) && !length(giant.coasts), "Victory must stop sliding while the ice melts.")
	TEST_ASSERT(!QDELETED(frost_light), "The light should fade with the ice on victory.")
	allocated += ice
	giant.reset_clearing()

	// An abort removes the sheet immediately and late cues cannot revive it.
	break_shell(giant, players)
	ice = giant.ice_sheet
	TEST_ASSERT(ice && length(giant.prisons) == 2, "A new encounter skipped the freeze.")
	frost_light = ice.frost_light
	giant.reset_clearing()
	giant.advance_freeze()
	TEST_ASSERT(QDELETED(frost_light), "Reset left the clearing tinted blue.")
	TEST_ASSERT(QDELETED(ice) && !length(giant.prisons) && !HAS_TRAIT(runner, TRAIT_IMMOBILIZED), "Reset left ice or a frozen rider.")
	TEST_ASSERT(giant.icon_state == "drift" && !giant.pixel_z && giant.transform.a == 1 && !giant.transform.b && !length(giant.managed_vis_overlays), "Reset left a floating or spinning boss.")
	TEST_ASSERT(giant.etching == etching && etching.loc == center && stride(runner, WEST) && !length(giant.coasts), "The clearing did not return to snow.")

	// The last rider hits on the recovery deadline. Include a stationary rim
	// spectator before the next process tick, even though the shell was intact.
	giant.phase = 2
	giant.stage = "recover"
	giant.snow = 1
	giant.round_end = world.time
	giant.deadline = world.time
	skater.forceMove(locate(center.x + 3, center.y + 10, center.z))
	var/obj/effect/christmas_lift/ride = new(start, runner, giant)
	ride.shot = giant.trace_shot(vector(0, 3), vector(0, -12), null)
	ride.launched = TRUE
	ride.started = world.time - 1 SECONDS
	var/list/visitors = SSmobs.clients_by_zlevel[center.z]
	visitors += players
	giant.process(SSfastprocess.wait / (1 SECONDS))
	visitors -= players
	TEST_ASSERT(giant.stage == "freeze" && (runner in giant.prisons) && (skater in giant.prisons), "The last hit left a rider or rim spectator free.")
	giant.reset_clearing()

/datum/unit_test/christmas_freeze/proc/break_shell(obj/structure/christmas_snow_anomaly/giant, list/players)
	giant.phase = 2
	giant.stage = "recover"
	giant.snow = 0
	giant.round_end = world.time - 2
	giant.deadline = giant.round_end
	giant.advance(players)

/datum/unit_test/christmas_freeze/proc/seek(obj/structure/christmas_snow_anomaly/giant, list/players, elapsed)
	// Hold game time still while the recording crosses each cue.
	giant.freeze_started_at = REALTIMEOFDAY - elapsed
	giant.advance(players)

/datum/unit_test/christmas_freeze/proc/stride(mob/living/player, direction)
	var/turf/old = player.loc
	var/old_dir = player.dir
	if(!player.Move(get_step(old, direction), direction))
		return FALSE
	SEND_SIGNAL(player, COMSIG_MOB_CLIENT_MOVED, direction, old_dir, old)
	return TRUE

/// Drive the encounter without a client or sleeps. A tornado only protects
/// riders. A separate low current and a timed release produce the impact.
/datum/unit_test/christmas_snow_anomaly/Run()
	var/obj/structure/christmas_snowman/orphan = allocate(/obj/structure/christmas_snowman, run_loc_floor_bottom_left)
	TEST_ASSERT(QDELETED(orphan), "A snowman without a snow anomaly started the victory sequence.")
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(run_loc_floor_bottom_left)
	TEST_ASSERT(gate, "No entrance to the winter village.")
	allocated += gate
	var/turf/arrival = gate.linked.loc
	var/turf/open/center = locate(arrival.x + 1, arrival.y + 29, arrival.z)
	var/obj/structure/christmas_snow_anomaly/giant = locate() in center
	TEST_ASSERT(giant && !giant.phase, "The clearing must start with a sleeping giant.")
	// Establish immediate air paths on the freshly loaded reservation.
	for(var/turf/open/ground in range(9, center))
		ground.immediate_calculate_adjacent_turfs()
	var/list/click = list(LEFT_CLICK = "1")
	var/turf/near = get_step(center, NORTH)
	var/turf/far = get_ranged_target_turf(center, NORTH, 5)
	var/mob/living/first = allocate(/mob/living/carbon/human/consistent, near)
	var/health = first.health
	giant.attack_hand(first)
	TEST_ASSERT_EQUAL(giant.phase, 1, "Could not start the encounter.")
	TEST_ASSERT_EQUAL(giant.icon_state, "rise", "The drift skipped its opening animation.")
	giant.finish_rise(giant.stage_start)
	TEST_ASSERT(giant.icon == initial(giant.icon) && giant.icon_state == "ice", "The rise did not return to the anomaly sheet.")
	TEST_ASSERT_EQUAL(length(giant.managed_vis_overlays), 2, "Missing an orbit around the shell.")
	for(var/obj/effect/overlay/vis/orbit as anything in giant.managed_vis_overlays)
		TEST_ASSERT(!orbit.mouse_opacity && !(orbit.vis_flags & VIS_INHERIT_ID), "Orbiting flakes caught clicks outside the anomaly.")
	giant.pose()
	TEST_ASSERT_EQUAL(giant.icon_state, "ice", "The shell replayed the rise during a sweep.")
	giant.advance(list(first))
	TEST_ASSERT_EQUAL(length(giant.snowballs), 1, "Missing opening snowball.")
	var/obj/effect/christmas_snowball/ball = giant.snowballs[1]
	var/obj/effect/christmas_target/mark = ball.spot
	first.forceMove(far)
	giant.advance_snowballs(ball.launch_at + ball.travel)
	TEST_ASSERT(QDELETED(mark) && !length(giant.snowballs) && !length(giant.shoves) && !first.has_status_effect(/datum/status_effect/christmas_chill), "The snowball tracked a dodging rider or left a shadow.")
	giant.throw_snowballs(list(first))
	ball = giant.snowballs[1]
	first.forceMove(get_ranged_target_turf(center, NORTH, 3))
	giant.advance_snowballs(ball.launch_at)
	TEST_ASSERT(!length(giant.shoves), "The windup hit the rider.")
	giant.advance_snowballs(ball.launch_at + ball.travel)
	TEST_ASSERT(first.has_status_effect(/datum/status_effect/christmas_chill) && !first.IsKnockdown(), "An intercepted snowball should chill without flooring the rider.")
	giant.advance_shoves()
	giant.advance_shoves()
	TEST_ASSERT(first.loc == far && !length(giant.shoves) && first.health == health, "The intercepted snowball should push two tiles without injury.")
	first.remove_status_effect(/datum/status_effect/christmas_chill)
	first.forceMove(get_ranged_target_turf(center, EAST, 6))
	giant.throw_snowballs(list(first))
	ball = giant.snowballs[1]
	giant.advance_snowballs(ball.launch_at + ball.travel / 2)
	var/turf/under_ball = ball.path[ball.checked]
	under_ball.place_on_top(/turf/closed/wall)
	giant.advance_snowballs(ball.launch_at + ball.travel)
	under_ball.ScrapeAway()
	under_ball.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(QDELETED(ball) && !length(giant.shoves), "A wall built mid-flight failed to stop the snowball.")
	first.forceMove(near)
	giant.attack_hand(first)
	for(var/tick in 1 to 4)
		giant.advance(list(first))
		TEST_ASSERT_EQUAL(first.loc, get_ranged_target_turf(near, NORTH, tick), "A punch skipped a wind step at tick [tick].")
	TEST_ASSERT_EQUAL(first.loc, far, "The wind did not repel a punch four tiles.")
	first.forceMove(near)
	var/obj/item/wrench/tool = allocate(/obj/item/wrench, near)
	giant.attackby(tool, first, list(), list())
	for(var/tick in 1 to 4)
		giant.advance(list(first))
	TEST_ASSERT_EQUAL(first.loc, far, "A melee weapon bypassed the wind.")
	first.forceMove(near)
	tool.throw_at(giant, 1, 2, first, quickstart = FALSE)
	tool.throwing.tick()
	TEST_ASSERT(!tool.throwing && tool.loc == near && first.loc == near, "Only the incoming wrench should rebound.")
	TEST_ASSERT(!length(giant.hits) && giant.snow == 6, "A ground attack scored.")
	// Both riders move on the same tick. A rider can still steer and block another's path.
	var/mob/living/second = allocate(/mob/living/carbon/human/consistent, get_step(center, SOUTH))
	var/list/pair = list(first, second)
	giant.push_player(first, EAST, 3)
	giant.push_player(second, EAST, 3)
	giant.advance(pair)
	TEST_ASSERT(first.loc == get_step(near, EAST) && second.loc == get_step(center, SOUTHEAST), "A gust didn't move both riders exactly once.")
	TEST_ASSERT(SEND_SIGNAL(first, COMSIG_MOB_CLIENT_PRE_LIVING_MOVE, near, WEST) & COMSIG_MOB_CLIENT_BLOCK_PRE_LIVING_MOVE, "Running into a gust could undo its last step.")
	TEST_ASSERT(!(SEND_SIGNAL(first, COMSIG_MOB_CLIENT_PRE_LIVING_MOVE, get_step(first, SOUTH), SOUTH) & COMSIG_MOB_CLIENT_BLOCK_PRE_LIVING_MOVE), "A gust blocked sideways movement.")
	TEST_ASSERT(first.Move(get_step(first, SOUTH), SOUTH), "The gust prevented steering.")
	var/turf/blocked = first.loc
	second.forceMove(get_step(first, EAST))
	giant.advance(list(first))
	TEST_ASSERT(first.loc == blocked && !length(giant.shoves), "Wind ignored a new obstacle or retained a departed rider.")
	TEST_ASSERT(!(SEND_SIGNAL(first, COMSIG_MOB_CLIENT_PRE_LIVING_MOVE, get_step(first, WEST), WEST) & COMSIG_MOB_CLIENT_BLOCK_PRE_LIVING_MOVE), "Movement stayed blocked after the gust stopped.")
	second.forceMove(arrival)
	var/obj/effect/christmas_spinner/tree = giant.trees[1]
	TEST_ASSERT(!tree.position, "The emerging tree should not strike riders.")
	tree.rooted_until = world.time
	giant.move_trees()
	first.forceMove(get_ranged_target_turf(tree, WEST, 2))
	giant.push_player(first, EAST, 4)
	giant.advance(list(first))
	giant.advance(list(first))
	var/obj/effect/christmas_flight/flight = first.loc
	TEST_ASSERT(istype(flight) && !length(giant.shoves), "The spinning tree missed a rider passing through its branches.")
	flight.advance(flight.started + 0.85 SECONDS)
	flight.return_at = world.time
	SEND_SIGNAL(first, COMSIG_MOB_CLICKON, center, click)
	TEST_ASSERT(flight.returning, "The rider could not click to leave a drift.")
	giant.advance(list())
	TEST_ASSERT(isturf(first.loc) && !length(giant.bank_flights), "A disconnected visitor remained in flight.")
	giant.advance(list(first))
	first.forceMove(near)
	giant.set_powder(first)
	giant.falls += new /obj/effect/christmas_fall(get_ranged_target_turf(center, NORTH, 3), 1)
	giant.falls += new /obj/effect/christmas_fall(center, 1)
	giant.ice_blast(first)
	for(var/tick in 1 to 5)
		giant.advance(list(first))
		TEST_ASSERT_EQUAL(first.loc, get_ranged_target_turf(near, NORTH, tick), "A glancing ice blast skipped step [tick].")
	TEST_ASSERT_EQUAL(first.loc, get_ranged_target_turf(center, NORTH, 6), "Only the nearest burst should push, away from its shadow.")
	TEST_ASSERT((first in giant.powder) && !first.IsKnockdown() && !first.has_status_effect(/datum/status_effect/christmas_chill), "A glancing gust applied the effects of a direct hit.")
	giant.stage = "spin"
	first.forceMove(center)
	giant.ice_blast(first)
	TEST_ASSERT(first.IsKnockdown() && first.has_status_effect(/datum/status_effect/christmas_chill), "The icicle failed to knock down and chill its target.")
	for(var/tick in 1 to 5)
		giant.advance(list(first))
		TEST_ASSERT(!(first in giant.powder), "A direct hit immediately replenished powder.")
	TEST_ASSERT_EQUAL(get_dist(center, first), 5, "A direct hit should push five tiles.")
	first.SetKnockdown(0)
	first.remove_status_effect(/datum/status_effect/christmas_chill)
	first.forceMove(get_ranged_target_turf(center, SOUTH, 4))
	giant.ice_blast(first)
	for(var/tick in 1 to 4)
		giant.advance(list(first))
		TEST_ASSERT_EQUAL(first.loc, get_ranged_target_turf(center, SOUTH, 4 + tick), "The outer gust skipped step [tick].")
	first.forceMove(far)
	giant.ice_blast(first)
	for(var/tick in 1 to 4)
		giant.advance(list(first))
	flight = first.loc
	TEST_ASSERT(istype(flight) && (flight in giant.bank_flights) && !length(giant.shoves), "An outward icicle gust stopped short of a bank.")
	TEST_ASSERT(locate(/obj/structure/powder_bank/rim) in flight.destination, "Ice wind used a village bank.")
	qdel(flight)
	first.forceMove(locate(center.x + 3, center.y - 4, center.z))
	giant.ice_blast(first)
	TEST_ASSERT(!length(giant.shoves), "An icicle blew a rider beyond its circular radius.")
	giant.start_whirls()
	first.forceMove(get_ranged_target_turf(center, SOUTH, 3))
	giant.set_powder(first)
	giant.ice_blast(first)
	giant.advance(list(first))
	var/obj/effect/christmas_lift/caught = first.loc
	TEST_ASSERT(istype(caught) && caught.whirl == giant.whirls[1] && !length(giant.shoves), "A glancing blast overshot the first whirlwind.")
	qdel(caught)
	giant.push_player(first, NORTH, 3)
	giant.throw_snowballs(list(first))
	ball = giant.snowballs[1]
	mark = ball.spot
	giant.abandoned = world.time
	giant.advance(list())
	TEST_ASSERT(QDELETED(ball) && QDELETED(mark) && !length(giant.snowballs), "Reset left an active volley.")
	TEST_ASSERT(!giant.phase && !length(giant.falls) && !length(giant.shoves) && !length(giant.listeners) && !giant.snowman, "Empty arena reset left hazards or awarded victory.")

	first.forceMove(near)
	giant.attack_hand(first)
	var/list/crew = pair.Copy()
	var/atom/movable/screen/christmas_meter/meter = allocate(/atom/movable/screen/christmas_meter)
	meter.show(first)
	var/list/shell_states = icon_states(meter.icon)
	var/mob/living/spectator = allocate(/mob/living/carbon/human/consistent, get_ranged_target_turf(center, SOUTH, 12))
	var/mob/living/distant = allocate(/mob/living/carbon/human/consistent, get_ranged_target_turf(center, SOUTH, 13))
	for(var/i in 3 to 9)
		crew += allocate(/mob/living/carbon/human/consistent, center)
	var/list/volleys = list(
		0, 1, 2, 3, 1, 4, // Miss once, then send four riders at the last half-layer.
		2, 2, 2, 2,
		5, 7, 9,
	)
	var/list/damage_by_hit = list(1, 0.5, 0.5)
	var/scoring_impacts = 0
	for(var/attempt in 1 to length(volleys))
		var/count = volleys[attempt]
		var/list/players = crew.Copy(1, max(count, 1) + 1)
		var/remaining = giant.snow
		var/retaliations = 0
		var/heading = giant.heading
		TEST_ASSERT_EQUAL(giant.stage, "sweep", "Expected a crosswind on round [attempt].")
		meter.refresh(giant)
		TEST_ASSERT_EQUAL(meter.icon_state, "layers[giant.snow]", "Wrong shell at the start of round [attempt].")
		TEST_ASSERT_EQUAL(length(giant.trees), giant.phase == 3 ? 3 : 2, "Wrong tree count.")
		for(var/mob/living/member as anything in players)
			member.forceMove(center)
		giant.deadline = world.time
		giant.advance(players)
		TEST_ASSERT_EQUAL(giant.stage, "raise", "No warning ahead of the slam.")
		TEST_ASSERT_EQUAL(length(giant.columns), giant.phase == 1 ? 4 : 3, "Wrong number of moving tornadoes.")
		// Use the northernmost column to stay clear of both trees flanking the center.
		var/obj/effect/temp_visual/wind_vortex/column/christmas_planet/column
		for(var/obj/effect/temp_visual/wind_vortex/column/christmas_planet/option as anything in giant.columns)
			if(!column || option.y > column.y)
				column = option
		TEST_ASSERT(column.start != column.destination, "The updraft was stationary.")
		for(var/mob/living/member as anything in players)
			member.forceMove(column.loc)
		giant.advance(players)
		TEST_ASSERT_EQUAL(length(giant.lifts), length(players), "Missing a passenger on [attempt].")
		var/obj/effect/christmas_lift/ride = first.loc
		SEND_SIGNAL(first, COMSIG_MOB_CLICKON, giant, click)
		TEST_ASSERT(!ride.launched && !ride.whirl, "An updraft became a launcher.")
		giant.stage_start = world.time - 1
		giant.deadline = world.time
		giant.advance(players)
		TEST_ASSERT_EQUAL(giant.stage, "slam", "Missing shockwave.")
		giant.deadline = world.time
		giant.advance(players)
		TEST_ASSERT_EQUAL(giant.stage, "scatter", "Missing icicle volley.")
		TEST_ASSERT(isturf(first.loc) && length(giant.falls) <= (giant.phase == 1 ? 1 : 3), "The same landing produced multiple icicles.")
		var/obj/effect/christmas_fall/marked = giant.falls[1]
		var/turf/shadow = first.loc
		for(var/mob/living/member as anything in players)
			member.forceMove(center)
		giant.deadline = world.time
		giant.advance(players)
		TEST_ASSERT_EQUAL(marked.loc, shadow, "An icicle followed a rider.")
		TEST_ASSERT_EQUAL(giant.stage, "spin", "Missing launch window.")
		TEST_ASSERT_EQUAL(length(giant.whirls), count >= 7 ? 4 : 3, "Wrong number of launch points.")
		TEST_ASSERT_EQUAL(giant.deadline, giant.round_end - (giant.phase == 1 ? 0.5 : 1.5) SECONDS, "Wrong launch window.")
		if(giant.phase > 1)
			var/window = giant.deadline - giant.stage_start
			var/end = giant.deadline
			giant.next_stage(players)
			TEST_ASSERT(giant.stage == "spin" && abs(giant.deadline - end - window / 2) < 0.1, "Later volleys should give riders another half passage.")
		var/obj/effect/christmas_whirl/whirl
		for(var/obj/effect/christmas_whirl/option as anything in giant.whirls)
			if(!whirl || option.y > whirl.y)
				whirl = option
		for(var/mob/living/member as anything in players)
			member.forceMove(whirl.loc)
		giant.advance(players)
		if(!count)
			ride = first.loc
			TEST_ASSERT(istype(ride), "The first rider missed the low whirlwind.")
			SEND_SIGNAL(first, COMSIG_MOB_KEYDOWN, "Space")
			giant.advance(list())
			TEST_ASSERT(QDELETED(ride) && isturf(first.loc) && !length(giant.hits) && !whirl.spent, "A disconnected flight survived, scored or spent a whirlwind.")
			first.forceMove(shadow)
			giant.advance(players)
			TEST_ASSERT(first in giant.powder, "The fallen pile did not replenish powder.")
		for(var/index in 1 to count)
			var/mob/living/member = players[index]
			ride = member.loc
			TEST_ASSERT(istype(ride) && ride.whirl == whirl && !ride.launched, "A rider missed the low wind.")
			for(var/tick in 1 to 50)
				if(ride.shot?.finish == "hit")
					break
				ride.advance(world.time + tick)
			TEST_ASSERT_EQUAL(ride.shot?.finish, "hit", "No scoring trajectory on [attempt].")
			giant.impact(ride)
			TEST_ASSERT(!(member in giant.hits), "An unlaunched preview scored.")
			TEST_ASSERT_EQUAL(giant.soft_cry_next, scoring_impacts % 2, "A preview or new volley changed the next cry.")
			if(member == first)
				SEND_SIGNAL(member, COMSIG_MOB_KEYDOWN, "Space")
			else
				SEND_SIGNAL(member, COMSIG_MOB_CLICKON, center, click)
			TEST_ASSERT(ride.launched, "The launch input did not register.")
			SEND_SIGNAL(member, COMSIG_MOB_CLICKON, giant, click)
			if(count == 2)
				giant.impact(ride)
				giant.impact(ride)
			ride.advance(world.time + 1.5 SECONDS)
			TEST_ASSERT(whirl.spent && whirl.invisibility == INVISIBILITY_ABSTRACT, "A hit left the launch point open.")
			if(remaining && index <= length(damage_by_hit))
				remaining = max(0, remaining - damage_by_hit[index])
				retaliations++
				scoring_impacts++
			TEST_ASSERT_EQUAL(giant.snow, remaining, "Wrong shell damage on hit [index] of round [attempt].")
			TEST_ASSERT_EQUAL(giant.soft_cry_next, scoring_impacts % 2, "Only scoring impacts should alternate the cry.")
		if(giant.phase == 3)
			TEST_ASSERT_EQUAL(!!giant.ice_sheet, !!remaining, "The ice should melt on the final scoring hit.")
		TEST_ASSERT_EQUAL(length(giant.hits), count, "Each player must get just one impact.")
		TEST_ASSERT_EQUAL(length(giant.snowballs), giant.alpha ? retaliations : 0, "Only scoring hits should trigger retaliation.")
		TEST_ASSERT_EQUAL(giant.core_open(), (count < 3 && remaining > 0), "The aim cue disagrees with the damage limit.")
		meter.refresh(giant)
		TEST_ASSERT(meter.icon_state == "layers[giant.snow]" && (meter.icon_state in shell_states), "Wrong or missing shell sprite after round [attempt].")
		if(!count)
			var/start = giant.stage_start
			var/window = giant.deadline - start
			giant.next_stage(players)
			giant.next_stage(players)
			TEST_ASSERT(giant.stage == "spin" && (whirl in giant.whirls) && length(giant.hits) == count, "The learning window reset the volley.")
			TEST_ASSERT(abs(giant.deadline - start - 3 * window) < 0.1, "The first phase should allow three launch passages.")
		giant.deadline = world.time
		giant.advance(players)
		TEST_ASSERT_EQUAL(giant.stage, "recover", "A late launch has no time to land.")
		TEST_ASSERT(!length(giant.whirls), "A whirlwind survived the launch window.")
		giant.deadline = world.time
		var/list/visitors = SSmobs.clients_by_zlevel[center.z]
		visitors += list(spectator, distant)
		giant.advance(players)
		visitors -= list(spectator, distant)
		if(giant.stage == "freeze")
			giant.freeze_started_at = REALTIMEOFDAY - giant.freeze_release
			giant.advance(players)
		TEST_ASSERT(isturf(first.loc), "A rider was stranded in the air.")
		if(!count)
			TEST_ASSERT(giant.snow == 6 && giant.heading != heading && !length(giant.hits), "A miss should restart the same phrase with new winds.")
	var/list/cone_targets = list()
	var/list/missing_flavors = list(/obj/item/food/snowcones/lime, /obj/item/food/snowcones/red, /obj/item/food/snowcones)
	for(var/obj/item/food/snowcones/cone in center)
		allocated += cone
		TEST_ASSERT(cone.throwing?.gentle && cone.throwing.target_turf != center, "Each snowcone should fly harmlessly away from the shell.")
		cone_targets |= cone.throwing.target_turf
		missing_flavors -= cone.type
	TEST_ASSERT_EQUAL(length(cone_targets), 10, "The final hit should scatter ten snowcones in different directions.")
	TEST_ASSERT(!length(missing_flavors), "The burst should include lime, cherry and flavorless snowcones.")
	var/obj/structure/christmas_snowman/tiny = locate() in center
	TEST_ASSERT(tiny && !giant.phase && !length(giant.trees) && !length(giant.lifts) && !length(giant.listeners), "The giant didn't leave a tiny snowman and clear its hazards.")
	TEST_ASSERT_EQUAL("[tiny.transform]", "[matrix()]", "The snowman should appear upright at his original pixel size.")
	TEST_ASSERT(!length(giant.whirls) && !length(giant.falls), "Hazards remained registered after reset.")
	TEST_ASSERT(!length(crew - tiny.winners) && (spectator in tiny.winners) && !(distant in tiny.winners), "The reveal should reward riders and spectators through the twelfth tile.")
	tiny.settle()
	TEST_ASSERT(tiny.anchored && length(tiny.winners), "A premature callback awarded the medal.")
	tiny.startle()
	TEST_ASSERT(tiny.icon_state == "up" && (locate(/obj/effect/temp_visual/christmas_surprise) in center), "The snowman didn't react to the reveal.")
	tiny.settle()
	TEST_ASSERT_NULL(tiny.winners, "The same riders could earn the medal twice.")
	tiny.settle()
	TEST_ASSERT(tiny.ready && tiny.anchored && tiny.icon_state == "small", "The snowman should be ready for a hug.")
	TEST_ASSERT_EQUAL("[tiny.transform]", "[matrix().Turn(LYING_ANGLE_EAST)]", "The snowman should fall onto his side without stretching.")
	first.forceMove(near)
	giant.attack_hand(first)
	TEST_ASSERT(!giant.phase && !giant.alpha && giant.snowman == tiny, "The sleeping drift woke up during the snowman visit.")
	tiny.attack_hand(first)
	TEST_ASSERT(first.is_holding_item_of_type(/obj/item/toy/snowball), "A hug didn't give the rider a snowball.")
	tiny.coalesce()
	TEST_ASSERT(!tiny.ready && giant.alpha && !giant.phase, "The sleeping drift didn't return as the snowman melted.")
	qdel(tiny)
	TEST_ASSERT(!giant.snowman && giant.icon_state == "drift", "The snowman prevented the next encounter.")
	giant.attack_hand(first)
	TEST_ASSERT_EQUAL(giant.phase, 1, "Couldn't restart the encounter after the snowman left.")
	TEST_ASSERT_EQUAL(first.health, health, "The dance caused damage.")

	giant.practice = TRUE
	giant.finish()
	TEST_ASSERT(giant.snowman && !length(giant.snowman.winners), "Practice awarded medal eligibility.")
	giant.practice = FALSE
	giant.reset_clearing()
