/// Measure the TOUCH dose before the mob reacts to each reagent.
/datum/unit_test/liquid_pool/contamination
	var/dose = 0
	var/exposures = 0

/datum/unit_test/liquid_pool/contamination/proc/record_dose(atom/target, list/reagents, datum/reagents/source, methods)
	SIGNAL_HANDLER
	if(methods & TOUCH)
		for(var/datum/reagent/consumable/milk/tracer in reagents)
			dose = reagents[tracer]
			exposures++
	return COMPONENT_NO_EXPOSE_REAGENTS

/datum/unit_test/liquid_pool/contamination/Run()
	var/turf/tile = run_loc_floor_bottom_left
	var/turf/far = get_step(tile, EAST)
	var/list/tiles = list(tile, far)
	isolate(tiles)
	var/datum/liquid_group/pool = fill(tiles, list(/datum/reagent/water = 180, /datum/reagent/consumable/milk = 20))
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	var/datum/status_effect/water_affected/contact = user.has_status_effect(/datum/status_effect/water_affected)
	TEST_ASSERT_NOTNULL(contact, "The wader was missing the contact effect")
	RegisterSignal(user, COMSIG_ATOM_EXPOSE_REAGENTS, PROC_REF(record_dose))
	contact.tick(1)
	TEST_ASSERT(abs(dose - 3.6) < 0.001, "Ten percent at waist depth should give a 3.6 u dose, got [dose]")

	// Decrease the concentration from 10% to 8% in the same depth band.
	far.add_liquid(/datum/reagent/water, 100, no_react = TRUE)
	pool.share()
	contact.tick(1)
	TEST_ASSERT(abs(dose - 2.88) < 0.001, "Diluting the far tile did not change contact on the near one")
	user.set_body_position(LYING_DOWN)
	contact.tick(1)
	TEST_ASSERT(abs(dose - 4.8) < 0.001, "Lying down did not apply the full submerged dose")
	ADD_TRAIT(user, TRAIT_MOB_ELEVATED, TRAIT_GENERIC)
	contact.tick(1)
	REMOVE_TRAIT(user, TRAIT_MOB_ELEVATED, TRAIT_GENERIC)
	TEST_ASSERT_EQUAL(exposures, 3, "An elevated mob was exposed or a touch was skipped")
	TEST_ASSERT_EQUAL(pool.mix.volume, 500, "Simulating contact consumed water")
	check_inventory(tiles, 500)

/// Only contact with the water reagent extinguishes the mob.
/datum/unit_test/liquid_pool/extinguish/Run()
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	var/turf/tile = run_loc_floor_bottom_left
	user.set_fire_stacks(10)
	user.ignite_mob()
	TEST_ASSERT(user.on_fire, "The test subject was never lit")
	tile.add_liquid(/datum/reagent/water, 79, no_react = TRUE)
	TEST_ASSERT(user.on_fire && !user.has_status_effect(/datum/status_effect/water_affected), "A puddle put out the fire")
	tile.add_liquid(/datum/reagent/water, 1, no_react = TRUE)
	var/datum/status_effect/water_affected/contact = user.has_status_effect(/datum/status_effect/water_affected)
	TEST_ASSERT_NOTNULL(contact, "Ankle-deep water missed the burning wader")
	contact.tick(1)
	TEST_ASSERT(!user.on_fire && user.has_status_effect(/datum/status_effect/fire_handler/wet_stacks), "Water contact did not extinguish and wet the mob")
	TEST_ASSERT_EQUAL(tile.liquids.get_volume(), 80, "Wetting a mob removed liquid from the floor")

/// Read the actual shared emitter. Swapping colours must not tint another mob or stack animations.
/datum/unit_test/liquid_pool/drips/proc/drop_color(mob/living/wader)
	var/tint
	for(var/obj/effect/abstract/shared_particle_holder/holder in wader.vis_contents)
		if(istype(holder.particles, /particles/droplets))
			TEST_ASSERT_NULL(tint, "The wader has more than one droplet emitter")
			tint = lowertext(holder.particles.color)
	return tint

/datum/unit_test/liquid_pool/drips/Run()
	var/turf/dry = run_loc_floor_bottom_left
	var/turf/blood = get_step(dry, EAST)
	var/turf/milk = get_step(blood, NORTH)
	var/turf/water = get_step(dry, NORTH)
	blood.add_liquid(/datum/reagent/blood, 120, no_react = TRUE, blood_color = "#20ec9a")
	milk.add_liquid(/datum/reagent/consumable/milk, 120, no_react = TRUE)
	water.add_liquid(/datum/reagent/water, 120, no_react = TRUE)
	var/mob/living/carbon/human/consistent/wader = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/other = EASY_ALLOCATE()
	other.set_wet_stacks(12)
	var/blue = drop_color(other)
	TEST_ASSERT_NOTNULL(blue, "Ordinary wetness should still drip")
	wader.forceMove(blood)
	TEST_ASSERT_EQUAL(drop_color(wader), "#20ec9a", "Dry wader missed the blood type's colour")
	TEST_ASSERT(!wader.has_status_effect(/datum/status_effect/fire_handler/wet_stacks), "Blood gave the wader water's fire protection")
	wader.set_wet_stacks(12)
	wader.forceMove(dry)
	wader.adjust_wet_stacks(-1)
	TEST_ASSERT_EQUAL(drop_color(wader), "#20ec9a", "Leaving the pool or drying reset the tint")
	ADD_TRAIT(wader, TRAIT_MOB_ELEVATED, TRAIT_GENERIC)
	wader.forceMove(milk)
	TEST_ASSERT_EQUAL(drop_color(wader), "#20ec9a", "Passing above milk changed the drips")
	REMOVE_TRAIT(wader, TRAIT_MOB_ELEVATED, TRAIT_GENERIC)
	TEST_ASSERT_EQUAL(drop_color(wader), lowertext(milk.liquids.get_mix().look.color), "The previous tint survived landing in milk")
	milk.add_liquid(/datum/reagent/blood, 20, no_react = TRUE)
	TEST_ASSERT_EQUAL(drop_color(wader), lowertext(milk.liquids.get_mix().look.color), "The drips missed a colour change under the wader")
	TEST_ASSERT_EQUAL(drop_color(other), blue, "Changing one wader's colour recoloured another")
	wader.forceMove(water)
	TEST_ASSERT_EQUAL(drop_color(wader), blue, "Fresh water failed to rinse off the previous tint")
	var/turf/puddle = get_step(milk, EAST)
	puddle.add_liquid(/datum/reagent/blood, 10, no_react = TRUE)
	wader.set_move_intent(MOVE_INTENT_WALK)
	wader.forceMove(puddle)
	TEST_ASSERT_EQUAL(drop_color(wader), lowertext(puddle.liquids.get_mix().look.color), "A shallow puddle missed existing drips")
	wader.forceMove(dry)
	wader.set_wet_stacks(0)
	TEST_ASSERT_NULL(drop_color(wader), "Drying left coloured droplets behind")
	wader.forceMove(puddle)
	TEST_ASSERT_NULL(drop_color(wader), "A shallow puddle soaked a dry mob")
	wader.forceMove(blood)
	wader.forceMove(dry)
	var/datum/status_effect/liquid_drips/trail = wader.has_status_effect(/datum/status_effect/liquid_drips)
	TEST_ASSERT_EQUAL(trail?.duration, 4 SECONDS, "Blood should drip briefly without wet stacks")
	trail.remove_duration(3)
	wader.forceMove(milk)
	TEST_ASSERT_EQUAL(trail.duration, STATUS_EFFECT_PERMANENT, "The old drying timer survived re-entry")
	wader.forceMove(dry)
	TEST_ASSERT(trail.remove_duration(4), "Cosmetic drips never expired")
	TEST_ASSERT_NULL(drop_color(wader), "An expired drip left its particle holder on the mob")
	other.adjust_wet_stacks(-9)
	TEST_ASSERT_NULL(drop_color(other), "Ordinary wetness kept dripping below the visual threshold")

/// Fuel burns on the surface of a flooded deck. The soluble control stops.
/datum/unit_test/liquid_pool/film/Run()
	var/turf/first = run_loc_floor_bottom_left
	var/turf/last = locate(first.x + 2, first.y + 2, first.z)
	var/list/tiles = block(first, last)
	var/datum/liquid_group/pool = fill(tiles, list(/datum/reagent/fuel = 30))
	first.liquids.fire_act(1000, 125)
	last.liquids.fire_act(1000, 125)
	first.liquids.process_fire()
	first.add_liquid(/datum/reagent/water, 405, no_react = TRUE)
	last.liquids.process_fire()
	TEST_ASSERT(last.liquids.fire_state, "Floating fuel went out when the far corner flooded")
	var/list/remaining = pool.mix.get_amounts(pool.mix.volume)
	TEST_ASSERT(abs(remaining[/datum/reagent/fuel] - (270 - 2 * LIQUID_FIRE_BURNRATE_VOLATILE)) < 0.001, "The slick burnt the wrong amount")
	TEST_ASSERT(abs(remaining[/datum/reagent/water] - 405) < 0.001, "Burning consumed the water underneath")
	check_inventory(tiles, 675 - 2 * LIQUID_FIRE_BURNRATE_VOLATILE)

/// The fuel film has the same thickness at the deep end and above a raised ledge.
/datum/unit_test/liquid_pool/film_depth/Run()
	var/turf/basin = run_loc_floor_bottom_left
	var/turf/deck = get_step(basin, EAST)
	var/list/tiles = list(basin, deck)
	isolate(tiles)
	basin.liquid_height = -20
	var/datum/liquid_group/pool = fill(tiles, list(/datum/reagent/water = 195, /datum/reagent/fuel = 5))
	TEST_ASSERT_EQUAL(basin.liquids.get_volume(), 300, "Unexpected deep end")
	TEST_ASSERT_EQUAL(deck.liquids.get_volume(), 100, "Unexpected ledge")
	for(var/turf/tile as anything in tiles)
		TEST_ASSERT_EQUAL(tile.liquids.get_fire_state(TRUE), LIQUID_FIRE_STATE_MEDIUM, "The floor depth changed the thickness of the slick")
		TEST_ASSERT_EQUAL(tile.liquids.surface_class, LIQUID_SURFACE_FUEL, "Water hid the fuel sheen")
		TEST_ASSERT(tile.liquids.depth_step, "A film disabled the underlying depth tint")
	pool.remove_from_group(deck)
	var/list/sample = deck.liquids.get_reagent_amounts(40)
	TEST_ASSERT(abs(sample[/datum/reagent/fuel] - 1) < 0.001 && abs(sample[/datum/reagent/water] - 39) < 0.001, "Sampling double-counted the film")
	deck.liquids.remove_volume(40)
	deck.liquids.fire_act(1000, 125)
	deck.liquids.process_fire()
	TEST_ASSERT(!deck.liquids.get_mix().film && !deck.liquids.fire_state, "The detached slick failed to burn out")
	TEST_ASSERT_EQUAL(deck.liquids.surface_class, LIQUID_SURFACE_CLEAR, "Burnt film left a sheen")
	TEST_ASSERT(pool.mix.film && basin.liquids.surface_class == LIQUID_SURFACE_FUEL, "Burning the detached slick removed fuel across the cut")
	check_inventory(tiles, 358.5)

/datum/unit_test/liquid_pool/film_depth/Destroy()
	var/turf/basin = run_loc_floor_bottom_left
	qdel(basin.liquids, TRUE)
	basin.liquid_height = initial(basin.liquid_height)
	return ..()

/// When the film becomes too thin, the fire must stop and the water must change color within the same
/// depth band.
/datum/unit_test/liquid_pool/film_burnout/Run()
	var/turf/first = run_loc_floor_bottom_left
	var/turf/second = get_step(first, EAST)
	var/list/tiles = list(first, second)
	isolate(tiles)
	var/datum/liquid_group/pool = fill(tiles, list(/datum/reagent/water = 200))
	first.add_liquid(/datum/reagent/fuel/oil, 1, no_react = TRUE)
	pool.share()
	TEST_ASSERT_EQUAL(second.liquids.surface_class, LIQUID_SURFACE_OIL, "The sheen did not reach the far tile")
	first.liquids.fire_act(1000, 125)
	for(var/i in 1 to 24)
		for(var/turf/tile as anything in tiles)
			if(tile.liquids.fire_state)
				tile.liquids.process_fire()
		if(!first.liquids.fire_state && !second.liquids.fire_state)
			break
	pool.share()
	TEST_ASSERT_NULL(pool.mix.film, "A residual fraction kept the slick burning")
	for(var/turf/tile as anything in tiles)
		TEST_ASSERT(!tile.liquids.fire_state && !SSliquids.processing_fire[tile], "Burnt film stayed on the fire queue")
		TEST_ASSERT_EQUAL(tile.liquids.surface_class, LIQUID_SURFACE_CLEAR, "The clean water retained the oil sheen")
		TEST_ASSERT_EQUAL(tile.liquids.depth_step, 200, "Water lost its original depth tint")
	check_inventory(tiles, 400)

/// Only fuel reaches the surface of the slick. Soluble alcohol stays in the water.
/datum/unit_test/liquid_pool/film_mixture/Run()
	var/turf/tile = run_loc_floor_bottom_left
	var/datum/liquid_group/pool = fill(list(tile), list(/datum/reagent/water = 180, /datum/reagent/consumable/ethanol = 10, /datum/reagent/drug/maint/tar = 8, /datum/reagent/fuel/oil = 2))
	TEST_ASSERT_EQUAL(tile.liquids.surface_class, LIQUID_SURFACE_TAR, "The dominant floating class was not drawn")
	tile.liquids.fire_act(1000, 125)
	tile.liquids.process_fire()
	var/list/remaining = pool.mix.get_amounts(pool.mix.volume)
	TEST_ASSERT(abs(remaining[/datum/reagent/consumable/ethanol] - 10) < 0.001, "Surface fire consumed dissolved alcohol")
	TEST_ASSERT(abs(remaining[/datum/reagent/drug/maint/tar] - (8 - LIQUID_FIRE_BURNRATE_TAR)) < 0.001, "The tar was not spent at its own rate")
	TEST_ASSERT(abs(remaining[/datum/reagent/fuel/oil] - (2 - LIQUID_FIRE_BURNRATE_HEAVY)) < 0.001, "The oil was not spent at its own rate")

/// Liquid fire heats ordinary air even if the air contains no fuel gas.
/datum/unit_test/liquid_pool/fire_heat
	var/list/saved_air = list()

/datum/unit_test/liquid_pool/fire_heat/Destroy()
	for(var/turf/open/tile as anything in saved_air)
		SSair.remove_from_active(tile)
		tile.air = saved_air[tile]
		SSair.add_to_active(tile)
	return ..()

/datum/unit_test/liquid_pool/fire_heat/Run()
	var/turf/open/source = run_loc_floor_bottom_left
	var/turf/open/next = get_step(source, EAST)
	var/turf/open/sealed = get_step(source, NORTH)
	isolate(list(source, next))
	for(var/turf/open/tile as anything in list(source, next, sealed))
		saved_air[tile] = tile.air
		tile.air = SSair.parse_gas_string(OPENTURF_DEFAULT_ATMOS, /datum/gas_mixture/turf)
		SSair.remove_from_active(tile)

	var/datum/gas_mixture/air = source.air
	var/initial_temperature = air.temperature
	var/moles = air.total_moles()
	source.add_liquid(/datum/reagent/fuel, 30, no_react = TRUE)
	source.liquids.fire_act(1000, 125)
	TEST_ASSERT_EQUAL(air.temperature, initial_temperature, "Ignition created heat before any fuel burned")
	source.liquids.process_fire()
	var/expected = LIQUID_FIRE_HEAT * LIQUID_FIRE_BURNRATE_VOLATILE * /datum/reagent/fuel::liquid_fire_power
	TEST_ASSERT(abs((air.temperature - initial_temperature) * air.heat_capacity() - expected) < 1, "A full burn did not heat air in proportion to the fuel spent")
	TEST_ASSERT(source.excited && !source.active_hotspot, "A normal air cell should wake without a gas fire")
	TEST_ASSERT_EQUAL(air.total_moles(), moles, "Heating changed gas inventory")
	TEST_ASSERT_EQUAL(next.air.temperature, initial_temperature, "Liquid heat reached a neighbour before atmos ran")
	source.process_cell(SSair.times_fired + 1)
	TEST_ASSERT(next.air.temperature > initial_temperature, "Atmos did not spread heat to the connected tile")
	TEST_ASSERT(source.excited_group && source.excited_group == next.excited_group, "Atmos did not group the hot room")
	TEST_ASSERT_EQUAL(sealed.air.temperature, initial_temperature, "Heat jumped through an air seal")

	air.temperature = LIQUID_FIRE_TEMPERATURE_INFERNO - 1
	source.liquids.process_fire()
	TEST_ASSERT_EQUAL(air.temperature, LIQUID_FIRE_TEMPERATURE_INFERNO, "Heating exceeded flame temperature")
	air.temperature += 100
	source.liquids.process_fire()
	TEST_ASSERT_EQUAL(air.temperature, LIQUID_FIRE_TEMPERATURE_INFERNO + 100, "A cooler flame chilled the room")
	air.moles.Cut()
	air.temperature = initial_temperature
	source.liquids.process_fire()
	TEST_ASSERT_EQUAL(air.temperature, initial_temperature, "A vacuum absorbed heat")
	TEST_ASSERT(!length(air.moles), "A liquid fire generated gas in a vacuum")
