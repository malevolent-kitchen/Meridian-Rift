/// A pipe heats one tile in a shared pool. The pool must keep the heat from the gas after the next
/// update.
/datum/unit_test/liquid_pipe_heat/Run()
	var/turf/first = run_loc_floor_bottom_left
	var/turf/second = get_step(first, EAST)
	first.add_liquid(/datum/reagent/water, 200, no_react = TRUE, chem_temp = 300)
	second.add_liquid(/datum/reagent/water, 200, no_react = TRUE, chem_temp = 300)
	var/datum/liquid_group/pool = new
	pool.add_to_group(first)
	pool.add_to_group(second)
	pool.share()
	pool.dirty = FALSE

	var/datum/pipeline/pipe = allocate(__IMPLIED_TYPE__)
	pipe.air = new(100)
	pipe.air.assert_gas(/datum/gas/nitrogen)
	pipe.air.moles[/datum/gas/nitrogen] = 50
	pipe.air.temperature = 400
	pipe.temperature_interact(first, pipe.air.volume, 1)
	var/heat = (400 - pipe.air.temperature) * pipe.air.heat_capacity()
	TEST_ASSERT(heat > 0, "The pipe did not transfer any heat")
	TEST_ASSERT(pool.dirty, "The pipe did not schedule the new temperature for sharing")
	pool.share()
	var/expected = 300 + heat / (400 * REAGENT_HEAT_CAPACITY)
	TEST_ASSERT(abs(first.liquids.get_temperature() - expected) < 0.001, "The first tile was [first.liquids.get_temperature()] K after sharing, expected [expected] K")
	TEST_ASSERT_EQUAL(second.liquids.get_temperature(), first.liquids.get_temperature(), "The other half of the pool did not warm up")

/datum/unit_test/liquid_pipe_heat/Destroy()
	var/turf/second = get_step(run_loc_floor_bottom_left, EAST)
	qdel(run_loc_floor_bottom_left.liquids, TRUE)
	qdel(second.liquids, TRUE)
	return ..()

/// The plushie adds a drink at room temperature. It does not expose the floor or replace the liquid.
/datum/unit_test/liquid_plush_spill
	var/exposures = 0

/datum/unit_test/liquid_plush_spill/Run()
	var/turf/tile = run_loc_floor_bottom_left
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	user.mind_initialize()
	user.mind.set_level(/datum/skill/gaming, SKILL_LEVEL_LEGENDARY, silent = TRUE)
	RegisterSignal(tile, COMSIG_ATOM_EXPOSE_REAGENTS, PROC_REF(on_exposure))
	var/obj/item/toy/plush/nova/donator/zapp/first = EASY_ALLOCATE()
	first.attack_self(user)
	var/obj/effect/abstract/liquid_turf/drink = tile.liquids
	TEST_ASSERT_NOTNULL(drink, "The drink was not attached to the floor")
	TEST_ASSERT_EQUAL(drink.get_volume(), 10, "The drink should spill 10 u")
	TEST_ASSERT(abs(drink.get_temperature() - T20C) < 0.001, "The initial drink was not at room temperature")

	tile.add_liquid(/datum/reagent/water, 20, no_react = TRUE, chem_temp = T20C + 20)
	var/obj/item/toy/plush/nova/donator/zapp/second = EASY_ALLOCATE()
	second.attack_self(user)
	TEST_ASSERT_EQUAL(tile.liquids, drink, "The second drink replaced the pool")
	var/list/amounts = drink.get_reagent_amounts()
	TEST_ASSERT_EQUAL(amounts[/datum/reagent/consumable/pwr_game], 20, "The second drink was lost")
	TEST_ASSERT_EQUAL(amounts[/datum/reagent/water], 20, "The water was lost")
	TEST_ASSERT(abs(drink.get_temperature() - (T20C + 10)) < 0.001, "The water and drink did not exchange heat by volume")
	TEST_ASSERT_EQUAL(exposures, 0, "The drink triggered a turf exposure")

/datum/unit_test/liquid_plush_spill/proc/on_exposure()
	SIGNAL_HANDLER
	exposures++
	return COMPONENT_NO_EXPOSE_REAGENTS

/datum/unit_test/liquid_plush_spill/Destroy()
	qdel(run_loc_floor_bottom_left.liquids, TRUE)
	return ..()

/// A sample must stay independent of the mixture. A dry floor must let mobs move at full speed.
/datum/unit_test/liquid_drain_sample
	parent_type = /datum/unit_test/liquid_pool

/datum/unit_test/liquid_drain_sample/Run()
	var/turf/tile = run_loc_floor_bottom_left
	tile.add_liquid_list(list(/datum/reagent/water = 80, /datum/reagent/consumable/milk = 20), no_react = TRUE, chem_temp = 320)
	var/obj/effect/abstract/liquid_turf/pool = tile.liquids
	var/list/snapshot = pool.get_reagent_amounts()
	snapshot.Cut()
	TEST_ASSERT_EQUAL(pool.reagents_to_text(), "water and milk", "Editing a sample changed the live reagents or their order")
	var/datum/reagents/filtered = pool.simulate_reagents_threshold(21)
	var/filtered_volume = filtered.total_volume
	qdel(filtered)
	TEST_ASSERT_EQUAL(filtered_volume, 80, "The exposure threshold must filter each reagent independently")
	TEST_ASSERT_EQUAL(pool.get_volume(), 100, "Simulating a sample consumed liquid")

	var/mob/living/carbon/human/consistent/wader = allocate(__IMPLIED_TYPE__, get_step(tile, EAST))
	// A previous spill can make this floor slippery. A fall here causes the mob to swallow another 4 u.
	wader.set_move_intent(MOVE_INTENT_WALK)
	wader.forceMove(tile)
	TEST_ASSERT_EQUAL(pool.get_volume(), 100, "Entering the pool consumed part of the sample")
	var/datum/status_effect/water_affected/wading = wader.has_status_effect(/datum/status_effect/water_affected)
	TEST_ASSERT_NOTNULL(wading, "The ankle-deep pool should slow the occupant")
	var/datum/reagents/sample = pool.take_reagents_flat(25)
	var/water = sample.get_reagent_amount(/datum/reagent/water)
	var/milk = sample.get_reagent_amount(/datum/reagent/consumable/milk)
	var/temperature = sample.chem_temp
	qdel(sample)
	TEST_ASSERT_EQUAL(water, 20, "A scoop must keep the water fraction")
	TEST_ASSERT_EQUAL(milk, 5, "A scoop must keep the milk fraction")
	TEST_ASSERT_EQUAL(temperature, 320, "A scoop must retain the liquid temperature")
	TEST_ASSERT_EQUAL(pool.get_volume(), 75, "The scoop did not remove its own volume")
	TEST_ASSERT_EQUAL(pool.liquid_state, LIQUID_STATE_PUDDLE, "The scoop left an ankle-deep state")
	var/list/tiles = list(tile)
	isolate(tiles)
	allocate(/obj/structure/drain, tile)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(pool.get_volume(), 68.75, "The first drain step should take 6.25 u")
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(pool.get_volume(), 62.8125, "The second drain step must use the remaining volume")
	pool.remove_volume(100)
	TEST_ASSERT_NULL(tile.liquids, "Overdrawing a finite puddle must dry the floor")
	TEST_ASSERT(!wader.has_status_effect(/datum/status_effect/water_affected), "The stationary occupant stayed slowed on dry ground")

/// A sample from the shared ocean cannot change its owner, volume or temperature.
/datum/unit_test/liquid_immutable_sample/Run()
	var/turf/tile = run_loc_floor_bottom_left
	var/obj/effect/abstract/liquid_turf/immutable/ocean/ocean = SSliquids.get_immutable(/obj/effect/abstract/liquid_turf/immutable/ocean, tile)
	var/datum/reagents/sample = ocean.take_reagents_flat(50)
	var/units = sample.total_volume
	var/temperature = sample.chem_temp
	qdel(sample)
	ocean.add_heat(600 * REAGENT_HEAT_CAPACITY)
	ocean.remove_volume(700)
	TEST_ASSERT_EQUAL(units, 50, "Taking from an ocean did not give the requested sample")
	TEST_ASSERT_EQUAL(temperature, ocean.starting_temp, "Ocean water warmed up in the sample")
	TEST_ASSERT_EQUAL(ocean.get_volume(), 600, "Sampling or draining depleted the shared ocean")
	TEST_ASSERT_EQUAL(ocean.get_temperature(), ocean.starting_temp, "The ocean absorbed a local heat change")
	TEST_ASSERT_EQUAL(ocean.get_head(tile), 60, "The shared ocean read the wrong surface height")

/// The floor pump uses local depth for regulation and includes obstructions in its upper limit.
/datum/unit_test/liquid_pump_head/Run()
	var/turf/tile = run_loc_floor_bottom_left
	var/obj/machinery/plumbing/floor_pump/output/pump = allocate(__IMPLIED_TYPE__, get_step(tile, EAST))
	tile.add_liquid(/datum/reagent/water, 300, no_react = TRUE)
	pump.height_regulator = 31
	TEST_ASSERT(pump.should_pump(tile), "A flat tile should admit water below the regulator")
	var/obj/structure/table/reinforced/table = EASY_ALLOCATE()
	TEST_ASSERT_EQUAL(tile.liquids.get_depth(), 30, "A raised floor changed the liquid depth")
	TEST_ASSERT_EQUAL(tile.liquids.get_head(), 50, "The table should raise the water surface by 20")
	TEST_ASSERT(pump.should_regulator_permit(tile), "The local regulator counted the table height")
	TEST_ASSERT(!pump.should_pump(tile), "The pump ignored the absolute ceiling")
	qdel(table)
	TEST_ASSERT(pump.should_pump(tile), "Removing the obstruction did not reopen the outlet")

/datum/unit_test/liquid_pump_head/Destroy()
	qdel(run_loc_floor_bottom_left.liquids, TRUE)
	return ..()

/// Below 10 u, a single tile can have a fractional depth. The shallow limit still applies.
/datum/unit_test/liquid_scoop_threshold/Run()
	var/turf/tile = run_loc_floor_bottom_left
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	var/obj/item/reagent_containers/cup/beaker/beaker = EASY_ALLOCATE()
	for(var/units in list(5, 10, 11))
		tile.add_liquid(/datum/reagent/water, units, no_react = TRUE)
		beaker.attack_liquids_turf(tile, user, tile.liquids)
		if(units <= 10)
			TEST_ASSERT_EQUAL(beaker.reagents.total_volume, 0, "The beaker scooped a [units] u puddle")
		else
			TEST_ASSERT(beaker.reagents.total_volume > 0, "The beaker could not scoop above the limit")
		qdel(tile.liquids, TRUE)

/datum/unit_test/liquid_scoop_threshold/Destroy()
	qdel(run_loc_floor_bottom_left.liquids, TRUE)
	return ..()

/// The test framework leaves liquid effects in the room. Remove the effects and exposure, then clear the
/// edge queue after adjacent tiles disappear.
/proc/clear_liquid_test_tiles(list/tiles)
	for(var/turf/open/tile as anything in tiles)
		if(tile.liquids?.immutable)
			tile.liquids.remove_turf(tile)
		else if(tile.liquids)
			qdel(tile.liquids, TRUE)
			tile.ClearWet()
	for(var/turf/tile as anything in tiles)
		if(tile.lgroup)
			qdel(tile.lgroup)
		SSliquids.remove_active_turf(tile)

/// Run the effects, ownership changes and consumer code directly. The master controller does not need to
/// advance.
/datum/unit_test/liquid_pool
	abstract_type = /datum/unit_test/liquid_pool
	/// These dry tiles temporarily block flow in the test room.
	var/list/walls
	/// The multilevel tests use reserved decks outside the test room.
	var/datum/turf_reservation/decks
	/// A test can replace one cached level. The map traits stay the same.
	var/z_level
	var/old_level

/datum/unit_test/liquid_pool/Destroy()
	var/list/room = block(run_loc_floor_bottom_left, run_loc_floor_top_right)
	if(decks)
		room += decks.reserved_turfs
	clear_liquid_test_tiles(room)
	if(z_level)
		SSliquids.ocean_level_by_z[z_level] = old_level
	for(var/turf/wall as anything in walls)
		wall.blocks_air = FALSE
	for(var/turf/wall as anything in walls)
		wall.immediate_calculate_adjacent_turfs()
	. = ..()
	if(decks)
		// The transparency code needs the links to the lower deck until cleanup ends.
		for(var/turf/open/openspace/hole in decks.reserved_turfs)
			hole.ChangeTurf(/turf/open/indestructible)
		QDEL_NULL(decks)
	// A windoor can add its old position to the queue when it disappears.
	for(var/turf/tile as anything in room)
		SSliquids.remove_active_turf(tile)

/// Open only the selected cells. Calculate air paths again so the door can close them.
/datum/unit_test/liquid_pool/proc/isolate(list/tiles)
	walls = block(run_loc_floor_bottom_left, run_loc_floor_top_right) - tiles
	for(var/turf/wall as anything in walls)
		wall.blocks_air = TRUE
	for(var/turf/tile as anything in tiles)
		tile.immediate_calculate_adjacent_turfs()

/// Wait a limited time for all tiles to join one pool. Two active fronts can both have a null group.
/datum/unit_test/liquid_pool/proc/settle(list/tiles)
	var/turf/first = tiles[1]
	for(var/iteration in 1 to 64)
		SSliquids.run_cycle_now(tiles)
		if(length(first.lgroup?.members) == length(tiles))
			return first.lgroup

/// Count each share once, even if several active effects use the same mixture.
/datum/unit_test/liquid_pool/proc/check_inventory(list/tiles, expected, discarded = 0)
	var/list/totals = list()
	var/held = 0
	for(var/turf/tile as anything in tiles)
		if(!tile.liquids)
			continue
		var/units = tile.liquids.get_volume()
		TEST_ASSERT(units > 0, "A wet tile at [AREACOORD(tile)] holds [units] u")
		totals[tile.liquids.get_mix()] += units
		held += units
	for(var/datum/liquid_mix/mix, units in totals)
		TEST_ASSERT(abs(mix.volume - units) < 0.01, "The mixture owns [mix.volume] u but its holders have [units] u")
	TEST_ASSERT(abs(held + discarded - expected) < 0.01, "Found [held] u and discarded [discarded] u, expected [expected] u")

/datum/unit_test/liquid_pool/proc/fill(list/tiles, list/amounts)
	var/datum/liquid_group/pool = new
	for(var/turf/tile as anything in tiles)
		tile.add_liquid_list(amounts, no_react = TRUE)
		pool.add_to_group(tile)
	pool.share()
	return pool

/// A windoor blocks the only wet path. Air still has a path across the dry floor.
/datum/unit_test/liquid_pool/split/Run()
	var/turf/left = run_loc_floor_bottom_left
	var/turf/right = get_step(left, EAST)
	var/list/tiles = list(left, right)
	var/datum/liquid_group/first = fill(list(left), list(/datum/reagent/water = 70))
	right.add_liquid(/datum/reagent/blood, 30, no_react = TRUE, chem_temp = 330, blood_color = "#00ffaa")
	var/datum/liquid_group/second = new
	second.add_to_group(right)
	second.share()
	first.merge_group(second)
	TEST_ASSERT(QDELETED(second), "The absorbed group survived the merge")
	TEST_ASSERT_NULL(left.liquids.mix, "A settled member kept its own mix")
	TEST_ASSERT_EQUAL(left.liquids.get_mix(), right.liquids.get_mix(), "Merged tiles still own different mixtures")
	TEST_ASSERT(abs(first.mix.fractions[/datum/reagent/blood] - 0.3) < 0.0001, "Unexpected blood fraction")
	TEST_ASSERT_EQUAL(first.mix.volume, 100, "Merging changed the total volume")
	TEST_ASSERT_EQUAL(right.liquids.get_temperature(), 309, "The merge did not conserve thermal energy")
	var/obj/machinery/door/window/door = allocate(__IMPLIED_TYPE__, left, EAST)
	door.set_density(TRUE)
	left.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(!left.atmos_adjacent_turfs?[right], "The windoor did not close")
	TEST_ASSERT_NOTEQUAL(left.lgroup, right.lgroup, "The cut was bypassed over dry floor")
	TEST_ASSERT_NOTEQUAL(left.liquids.get_mix(), right.liquids.get_mix(), "The split only separated the group list")
	left.add_liquid(/datum/reagent/toxin/plasma, 20, no_react = TRUE)
	left.lgroup.share()
	var/list/isolated = right.liquids.get_reagent_amounts()
	TEST_ASSERT_NULL(isolated[/datum/reagent/toxin/plasma], "Dye crossed the closed door")
	TEST_ASSERT(abs(isolated[/datum/reagent/blood] - 15) < 0.001, "The far side lost blood after the split")
	TEST_ASSERT_EQUAL(right.liquids.get_temperature(), 309, "The isolated half exchanged heat")
	TEST_ASSERT_EQUAL(left.lgroup.mix.volume + right.lgroup.mix.volume, 120, "The split or pour lost mass")
	isolate(tiles)
	door.set_density(FALSE)
	left.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(left.atmos_adjacent_turfs?[right], "The windoor did not reopen")
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(right.liquids.get_volume() > 50, "The higher side did not flow through the reopened door")
	TEST_ASSERT_EQUAL(left.liquids.get_mix(), right.liquids.get_mix(), "The reopened sides did not exchange chemistry")
	TEST_ASSERT_NOTNULL(settle(tiles), "The opened passage did not rejoin the pool")
	var/total = 0
	for(var/turf/member as anything in left.lgroup.members)
		TEST_ASSERT_EQUAL(member.liquids.get_mix(), left.lgroup.mix, "A newly wet tile kept separate chemistry")
		total += member.liquids.get_volume()
	TEST_ASSERT(abs(total - 120) < 0.01, "Growth after reopening lost mass")

/// A cut at the bridge separates each branch. Repeated withdrawals from deep water only lower the
/// surface.
/datum/unit_test/liquid_pool/mop/Run()
	var/turf/left = run_loc_floor_bottom_left
	var/turf/middle = get_step(left, EAST)
	var/turf/right = get_step(middle, EAST)
	var/turf/top = get_step(middle, NORTH)
	fill(list(left, middle, right, top), list(/datum/reagent/water = 5))
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	var/obj/item/mop/mop = EASY_ALLOCATE()
	mop.attack_liquids_turf(middle, user, middle.liquids)
	TEST_ASSERT_EQUAL(mop.reagents.total_volume, 5, "The mop took more than the wiped tile")
	TEST_ASSERT_NULL(middle.liquids, "A shallow puddle refilled under the mop")
	TEST_ASSERT(left.lgroup != right.lgroup && top.lgroup != left.lgroup && right.lgroup != top.lgroup, "The dry bridge left two branches connected")
	TEST_ASSERT_EQUAL(left.lgroup.mix.volume + right.lgroup.mix.volume + top.lgroup.mix.volume, 15, "The branches did not keep their water")
	middle.add_liquid(/datum/reagent/water, 195, no_react = TRUE)
	left.lgroup.add_to_group(middle)
	left.lgroup.share()
	mop.attack_liquids_turf(middle, user, middle.liquids)
	TEST_ASSERT_EQUAL(mop.reagents.total_volume, mop.reagents.maximum_volume, "The mop did not fill")
	TEST_ASSERT_EQUAL(left.liquids.get_volume(), middle.liquids.get_volume(), "The deep pool did not refill the wiped tile")
	TEST_ASSERT_EQUAL(left.lgroup.mix.volume + mop.reagents.total_volume, 205, "The second wipe lost mass")

/// A spill reacts only on the tile where it lands. Include both the old and the new water.
/datum/unit_test/liquid_pool/spill/Run()
	var/turf/first = run_loc_floor_bottom_left
	var/turf/second = get_step(first, EAST)
	var/datum/liquid_group/pool = fill(list(first, second), list(/datum/reagent/water = 10))
	first.add_liquid_list(list(/datum/reagent/water = 10, /datum/reagent/consumable/flour = 30))
	var/dough_count = 0
	for(var/obj/item/food/dough/product in first)
		dough_count++
		qdel(product)
	TEST_ASSERT_EQUAL(dough_count, 2, "The two portions of water did not react together")
	TEST_ASSERT_EQUAL(pool.mix.volume, 10, "The other tile's water should be untouched")
	TEST_ASSERT_EQUAL(first.liquids.get_volume(), 5, "The leftover water was not redistributed")
	TEST_ASSERT_EQUAL(second.liquids.get_volume(), 5, "The other tile still holds its old share")
	TEST_ASSERT_NULL(first.reagents, "The temporary reaction holder leaked onto the turf")
	first.add_liquid(/datum/reagent/water, 10, chem_temp = 340)
	TEST_ASSERT_EQUAL(pool.mix.temperature, 320, "The single-reagent path lost the landing temperature")

/// A proportional transfer must preserve every component, blood color and heat.
/datum/unit_test/liquid_pool/transfer/Run()
	var/turf/first = run_loc_floor_bottom_left
	var/turf/second = get_step(first, EAST)
	var/turf/third = get_step(second, EAST)
	var/turf/fourth = get_step(third, EAST)
	var/datum/liquid_group/donor = fill(list(first, second), list(/datum/reagent/water = 75, /datum/reagent/blood = 25))
	var/datum/liquid_group/receiver = fill(list(third, fourth), list(/datum/reagent/water = 30))
	second.liquids.add_heat(200 * REAGENT_HEAT_CAPACITY * 20)
	second.liquids.transfer_to(third, 0.4)
	TEST_ASSERT_EQUAL(donor.mix.volume, 160, "The source pool did not pay the transfer")
	TEST_ASSERT_EQUAL(receiver.mix.volume, 100, "The destination pool did not receive the transfer")
	TEST_ASSERT_EQUAL(fourth.liquids.get_temperature(), 308, "The receiver lost the transferred heat")
	var/list/amounts = fourth.liquids.get_reagent_amounts()
	TEST_ASSERT(abs(amounts[/datum/reagent/blood] - 5) < 0.001, "The transfer altered the reagent ratio")
	var/datum/reagents/sample = fourth.liquids.take_reagents_flat(20)
	var/datum/reagent/blood/blood = sample.has_reagent(/datum/reagent/blood)
	var/taken_color = blood?.color
	qdel(sample)
	TEST_ASSERT_EQUAL(taken_color, second.liquids.get_blood_color(), "A scoop forgot the blood colour")
	second.liquids.transfer_to(third, 1)
	TEST_ASSERT_NULL(second.liquids, "A complete fall left a second copy behind")
	TEST_ASSERT_EQUAL(donor.mix.volume, 80, "A fall debited more than one tile")
	TEST_ASSERT_EQUAL(receiver.mix.volume, 160, "The fall or scoop changed the remaining inventory")
	TEST_ASSERT_EQUAL(first.liquids.get_volume() + third.liquids.get_volume() + fourth.liquids.get_volume(), 240, "Tile volumes no longer match the owners")

/// Dissolved alcohol burns from the shared supply. Dilution at one corner extinguishes the opposite
/// corner.
/datum/unit_test/liquid_pool/fire/Run()
	var/turf/first = run_loc_floor_bottom_left
	var/turf/last = locate(first.x + 2, first.y + 2, first.z)
	var/datum/liquid_group/pool = fill(block(first, last), list(/datum/reagent/consumable/ethanol = 30))
	first.liquids.fire_act(1000, 125)
	last.liquids.fire_act(1000, 125)
	first.liquids.process_fire()
	TEST_ASSERT_EQUAL(pool.mix.volume, 270 - LIQUID_FIRE_BURNRATE_VOLATILE, "Burning spent the wrong amount of fuel")
	TEST_ASSERT(last.liquids.fire_state, "The far corner was not burning")
	first.add_liquid(/datum/reagent/water, 405, no_react = TRUE)
	last.liquids.process_fire()
	TEST_ASSERT_EQUAL(last.liquids.fire_state, LIQUID_FIRE_STATE_NONE, "Water on the near corner did not put out the far corner")
	TEST_ASSERT_EQUAL(pool.mix.volume, 675 - LIQUID_FIRE_BURNRATE_VOLATILE, "The smothered tile burnt extra fuel")

/// When the last fraction burns, the pool and its effects must disappear together.
/datum/unit_test/liquid_pool/burnout/Run()
	var/turf/first = run_loc_floor_bottom_left
	var/turf/second = get_step(first, EAST)
	var/datum/liquid_group/pool = fill(list(first, second), list(/datum/reagent/fuel = 1, /datum/reagent/consumable/ethanol = 2))
	first.liquids.fire_act(1000, 125)
	second.liquids.fire_act(1000, 125)
	for(var/iteration in 1 to 16)
		first.liquids?.process_fire()
		second.liquids?.process_fire()
		if(QDELETED(pool))
			break
	TEST_ASSERT(QDELETED(pool) && !first.liquids && !second.liquids, "A trace of fuel left the pool burning indefinitely")
	TEST_ASSERT(!SSliquids.processing_fire[first] && !SSliquids.processing_fire[second], "The dry tiles stayed on the fire queue")

/// Trigger evaporation directly to bypass the random 30% chance.
/datum/unit_test/liquid_pool/evaporation/Run()
	var/turf/first = run_loc_floor_bottom_left
	var/turf/second = get_step(first, EAST)
	var/datum/liquid_group/pool = fill(list(first, second), list(/datum/reagent/water = 5))
	TEST_ASSERT(SSliquids.evaporation_pools[pool], "A sleeping puddle was never queued for evaporation")
	first.liquids.process_evaporation()
	TEST_ASSERT_NULL(first.liquids, "Pure water did not dry on the selected tile")
	TEST_ASSERT_EQUAL(pool.mix.volume, 5, "Drying one tile depleted the other")
	second.liquids.process_evaporation()
	TEST_ASSERT(QDELETED(pool) && !SSliquids.evaporation_pools[pool], "Drying the last tile retained the pool")
	pool = fill(list(first), list(/datum/reagent/water = 2, /datum/reagent/consumable/sap = 4, /datum/reagent/consumable/syrup = 1))
	first.liquids.process_evaporation()
	TEST_ASSERT(QDELETED(pool) && !first.liquids, "A fully evaporating blend left a zero-volume holder")
	var/turf/third = get_step(second, EAST)
	pool = fill(list(first, second, third), list(/datum/reagent/water = 5))
	second.liquids.process_evaporation()
	TEST_ASSERT_NOTEQUAL(first.lgroup, third.lgroup, "Drying a bridge left a disconnected pool")
	TEST_ASSERT(SSliquids.evaporation_pools[first.lgroup] && SSliquids.evaporation_pools[third.lgroup], "A separated side missed the rest of the evaporation pass")
	first.liquids.process_evaporation()
	third.liquids.process_evaporation()
	pool = fill(list(first, second), list(/datum/reagent/water = 5, /datum/reagent/blood = 5))
	var/blood_color = pool.mix.blood_color
	first.liquids.process_evaporation()
	pool.share()
	TEST_ASSERT_EQUAL(pool.mix.volume, 15, "Mixed evaporation must consume only one tile's water")
	TEST_ASSERT_EQUAL(first.liquids.get_volume(), 7.5, "The mixed residue did not level out")
	var/list/amounts = second.liquids.get_reagent_amounts()
	TEST_ASSERT(abs(amounts[/datum/reagent/blood] - 5) < 0.001, "Evaporation consumed blood")
	TEST_ASSERT_EQUAL(second.liquids.get_blood_color(), blood_color, "Evaporation changed the surviving blood colour")
	// A breach can add a large volume between the pool update and evaporation.
	first.add_liquid(/datum/reagent/water, 600, no_react = TRUE)
	first.liquids.process_evaporation()
	TEST_ASSERT_EQUAL(pool.mix.volume, 615, "Evaporation used the old puddle state after a late inflow")
	pool.share()
	TEST_ASSERT(!SSliquids.evaporation_pools[pool], "The deepened pool stayed on the evaporation queue")

/** T4. A surface at level 35 covers the deck and a ledge 30 units above it. */
/datum/unit_test/liquid_pool/raised_floor/Run()
	var/turf/deck = run_loc_floor_bottom_left
	var/turf/ledge = get_step(deck, EAST)
	ledge.liquid_height = 30
	var/datum/liquid_group/pool = fill(list(deck, ledge), list(/datum/reagent/water = 200))
	TEST_ASSERT_EQUAL(deck.liquids.get_volume(), 350, "The deck did not receive the deeper share")
	TEST_ASSERT_EQUAL(ledge.liquids.get_volume(), 50, "The raised floor held more than a puddle")
	TEST_ASSERT_EQUAL(deck.liquids.get_head(), ledge.liquids.get_head(), "The water surface is not level")
	TEST_ASSERT_EQUAL(deck.liquids.liquid_state, LIQUID_STATE_SHOULDERS, "The deck should be shoulder deep")
	TEST_ASSERT_EQUAL(ledge.liquids.liquid_state, LIQUID_STATE_PUDDLE, "The ledge used absolute water height")
	TEST_ASSERT_EQUAL(deck.liquids.depth_step, 350, "The tint missed the deep end")
	TEST_ASSERT_EQUAL(ledge.liquids.depth_step, 50, "The shallow tint must use the ledge depth")
	deck.liquids.remove_volume(100)
	pool.share()
	TEST_ASSERT_NULL(ledge.liquids, "At the exact floor boundary the ledge should dry")
	TEST_ASSERT_EQUAL(deck.liquids.get_volume(), 300, "The dry ledge took water with it")

/datum/unit_test/liquid_pool/raised_floor/Destroy()
	var/turf/ledge = get_step(run_loc_floor_bottom_left, EAST)
	qdel(ledge.liquids, TRUE)
	ledge.liquid_height = initial(ledge.liquid_height)
	return ..()

/// The lower basin fills first. Water must cross the sill to reach the deck again.
/datum/unit_test/liquid_pool/deep_end/Run()
	var/turf/basin = run_loc_floor_bottom_left
	var/turf/deck = get_step(basin, EAST)
	var/list/tiles = list(basin, deck)
	isolate(tiles)
	basin.liquid_height = -30
	fill(list(basin), list(/datum/reagent/water = 300))
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NULL(deck.liquids, "A surface flush with the lip spilled over it")
	basin.add_liquid(/datum/reagent/water, 10, no_react = TRUE)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NOTNULL(deck.liquids, "Water above the lip did not wet the raised shore")
	basin.add_liquid(/datum/reagent/water, 90, no_react = TRUE)
	var/datum/liquid_group/pool = settle(tiles)
	TEST_ASSERT_NOTNULL(pool, "The deck did not join the deeper basin")
	TEST_ASSERT_EQUAL(basin.liquids.get_head(), deck.liquids.get_head(), "The deep end has a different surface")
	TEST_ASSERT(abs(basin.liquids.get_volume() - deck.liquids.get_volume() - 300) < 0.001, "Floor difference was lost")
	var/obj/effect/abstract/liquid_turf/original = deck.liquids
	var/share = original.get_volume()
	pool.remove_from_group(deck)
	TEST_ASSERT_EQUAL(deck.liquids, original, "Leaving the pool replaced the liquid effect")
	TEST_ASSERT_EQUAL(original.get_volume(), share, "The detached ledge took an average share")
	TEST_ASSERT(abs(pool.mix.volume + share - 400) < 0.001, "The detached tile lost water")
	var/datum/liquid_group/other = new
	other.add_to_group(deck)
	pool.merge_group(other)
	pool.share()
	TEST_ASSERT_EQUAL(pool.mix.volume, 400, "Rejoining the ledge changed the inventory")

/datum/unit_test/liquid_pool/deep_end/Destroy()
	var/turf/basin = run_loc_floor_bottom_left
	qdel(basin.liquids, TRUE)
	basin.liquid_height = initial(basin.liquid_height)
	return ..()

/// One wet bridge connects two rooms of ten tiles each. The signal budget expires before either search
/// ends. A pour must complete the split.
/datum/unit_test/liquid_pool/interrupted_cut/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/bridge = locate(start.x + 2, start.y + 2, start.z)
	var/turf/right = get_step(bridge, EAST)
	var/list/tiles = block(start, locate(start.x + 1, start.y + 4, start.z))
	tiles += block(locate(start.x + 3, start.y, start.z), locate(start.x + 4, start.y + 4, start.z))
	tiles += bridge
	var/datum/liquid_group/pool = fill(tiles, list(/datum/reagent/water = 10))
	qdel(bridge.liquids, TRUE)
	TEST_ASSERT(SSliquids.split_groups[pool], "The long cut did not pause")
	start.add_liquid(/datum/reagent/toxin/plasma, 20, no_react = TRUE)
	TEST_ASSERT(!SSliquids.split_groups[pool], "The pour left a pending topology change")
	TEST_ASSERT_NOTEQUAL(start.lgroup, right.lgroup, "The cut did not isolate the two rooms")
	TEST_ASSERT_EQUAL(right.lgroup.mix.volume, 100, "A late pour crossed a dry bridge")
	TEST_ASSERT_EQUAL(start.lgroup.mix.volume, 120, "The pouring room lost liquid")
	TEST_ASSERT_NULL(right.liquids.get_mix().fractions[/datum/reagent/toxin/plasma], "Dye leaked across the cut")

/// The raised tile and outlet must stay with the smaller room when the windoor closes. The next merge
/// must preserve their contents.
/datum/unit_test/liquid_pool/split_floors/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/ledge = get_step(start, EAST)
	var/turf/end = locate(start.x + 4, start.y, start.z)
	var/list/tiles = block(start, end)
	isolate(tiles)
	ledge.liquid_height = 10
	var/datum/liquid_group/pool = fill(tiles, list(/datum/reagent/water = 200))
	pool.record_opening(ledge, -4)
	var/obj/machinery/door/window/door = allocate(__IMPLIED_TYPE__, ledge, EAST)
	door.set_density(TRUE)
	ledge.immediate_calculate_adjacent_turfs()
	TEST_ASSERT_NOTEQUAL(ledge.lgroup, pool, "The smaller room did not split away")
	TEST_ASSERT_EQUAL(ledge.lgroup, start.lgroup, "The ledge split from its own room")
	TEST_ASSERT_EQUAL(ledge.lgroup.mix.volume, 340, "The small room took an average share")
	TEST_ASSERT_EQUAL(pool.mix.volume, 660, "The large room lost water across the ledge")
	TEST_ASSERT_EQUAL(length(pool.sorted_floors), 1, "An empty floor stayed on the original pool")
	TEST_ASSERT_EQUAL(ledge.lgroup.openings?[ledge], -4, "The opening was lost during the cut")
	door.set_density(FALSE)
	ledge.immediate_calculate_adjacent_turfs()
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(ledge.lgroup, pool, "The matching surfaces did not rejoin")
	TEST_ASSERT_EQUAL(ledge.liquids.get_volume(), 120, "The merge forgot the raised floor")
	TEST_ASSERT_EQUAL(pool.openings?[ledge], -4, "The merge lost the opening")
	check_inventory(tiles, 1000)

/datum/unit_test/liquid_pool/split_floors/Destroy()
	var/turf/ledge = get_step(run_loc_floor_bottom_left, EAST)
	qdel(ledge.liquids, TRUE)
	ledge.liquid_height = initial(ledge.liquid_height)
	return ..()

/// A later edit replaces a partial repaint. A deleted effect cannot repaint its replacement or prevent
/// the next threshold update.
/datum/unit_test/liquid_pool/repaint/Run()
	var/turf/first = run_loc_floor_bottom_left
	var/turf/second = get_step(first, EAST)
	var/datum/liquid_group/pool = fill(list(first, second), list(/datum/reagent/water = 185))
	TEST_ASSERT_EQUAL(first.liquids.liquid_state, LIQUID_STATE_ANKLES, "Sharing rounded 185 u up to waist depth")
	first.add_liquid(/datum/reagent/water, 10, no_react = TRUE)
	pool.share(TRUE)
	TEST_ASSERT(!SSliquids.run_pool_jobs(FALSE, 1), "The repaint ignored its budget")
	TEST_ASSERT_EQUAL(first.liquids.get_depth(), 19, "The live depth waited for a visual update")
	first.add_liquid(/datum/reagent/water, 20, no_react = TRUE)
	pool.share(TRUE)
	SSliquids.run_pool_jobs(FALSE, 2)
	qdel(second.liquids, TRUE)
	second.add_liquid(/datum/reagent/water, 40, no_react = TRUE)
	SSliquids.run_pool_jobs()
	TEST_ASSERT_EQUAL(first.liquids.liquid_state, LIQUID_STATE_WAIST, "The gameplay update was lost")
	TEST_ASSERT_EQUAL(first.liquids.depth_step, 200, "An earlier tint won over the last edit")
	TEST_ASSERT_EQUAL(second.liquids.depth_step, 40, "An old repaint reached a replacement tile")

/// A split and merge must preserve fractions below the precision of a large flood volume.
/datum/unit_test/liquid_pool/carry/Run()
	var/datum/liquid_mix/stock = new
	stock.blend_in(list(/datum/reagent/water = 2500000), T20C)
	for(var/i in 1 to 32)
		stock.remove_volume(0.03125)
	TEST_ASSERT_EQUAL(stock.volume, 2499999, "Small debits were rounded out of a large flood")
	var/datum/liquid_mix/piece = stock.copy_for(1200000, 0.03125)
	TEST_ASSERT_EQUAL(piece.volume_carry, 0.03125, "The split rounded off a partial dose")
	piece.merge_from(stock)
	TEST_ASSERT_EQUAL(piece.whole_volume, 2499999, "The merged owner gained a unit")
	TEST_ASSERT_EQUAL(piece.volume_carry, 0, "Merging left a phantom partial dose")
	qdel(piece)

/// An obstruction displaces water. The total dose stays the same.
/datum/unit_test/liquid_pool/displacement/Run()
	var/turf/deck = run_loc_floor_bottom_left
	var/turf/raised = get_step(deck, EAST)
	var/datum/liquid_group/pool = fill(list(deck, raised), list(/datum/reagent/water = 150))
	var/obj/effect/abstract/liquid_turf/same = raised.liquids
	var/obj/structure/table/reinforced/table = allocate(__IMPLIED_TYPE__, raised)
	pool.share()
	TEST_ASSERT_EQUAL(raised.liquids, same, "The new obstruction replaced a wet tile")
	TEST_ASSERT_EQUAL(deck.liquids.get_volume(), 250, "The obstruction failed to displace water")
	TEST_ASSERT_EQUAL(raised.liquids.get_volume(), 50, "The table incorrectly added to the water depth")
	TEST_ASSERT_EQUAL(raised.liquids.liquid_state, LIQUID_STATE_PUDDLE, "The table should only be wet on top")
	qdel(table)
	pool.share()
	TEST_ASSERT_EQUAL(deck.liquids.get_volume(), 150, "Removing the obstruction lost displaced water")
	TEST_ASSERT_EQUAL(raised.liquids.get_volume(), 150, "The old floor bucket survived table removal")
	TEST_ASSERT_EQUAL(length(pool.sorted_floors), 1, "The empty floor was not retired")

/// A floor change during a pause cancels the old request to remove the water.
/datum/unit_test/liquid_pool/refill/Run()
	var/turf/deck = run_loc_floor_bottom_left
	var/turf/raised = get_step(deck, EAST)
	var/datum/liquid_group/pool = fill(list(deck, raised), list(/datum/reagent/water = 150))
	var/obj/structure/table/reinforced/table = allocate(__IMPLIED_TYPE__, raised)
	pool.share()
	var/obj/effect/abstract/liquid_turf/same = raised.liquids
	deck.liquids.remove_volume(100)
	pool.share(TRUE)
	deck.add_liquid(/datum/reagent/water, 200, no_react = TRUE)
	SSliquids.run_pool_jobs()
	pool.share()
	TEST_ASSERT_EQUAL(raised.liquids, same, "A late refill was lost to a stale dry job")
	TEST_ASSERT_EQUAL(raised.liquids.get_volume(), 100, "The ledge did not refill")
	TEST_ASSERT_EQUAL(deck.liquids.get_volume(), 300, "The deck lost the refill")
	TEST_ASSERT(!SSliquids.evaporation_pools[pool], "A shallow ledge exposed the entire pool to evaporation")
	qdel(table)

/// Only changes at gameplay thresholds notify occupants. Color can change between thresholds.
/datum/unit_test/liquid_pool/signals
	var/list/states = list()
	var/wet_on_clear = FALSE

/datum/unit_test/liquid_pool/signals/proc/track(turf/tile, state)
	SIGNAL_HANDLER
	states += state
	if(!state && tile.liquids)
		wet_on_clear = TRUE

/datum/unit_test/liquid_pool/signals/Run()
	var/turf/first = run_loc_floor_bottom_left
	var/turf/second = get_step(first, EAST)
	var/datum/liquid_group/pool = fill(list(first, second), list(/datum/reagent/water = 160))
	RegisterSignal(second, COMSIG_TURF_LIQUIDS_CHANGE, PROC_REF(track))
	for(var/units in 165 to 215 step 5)
		first.add_liquid(/datum/reagent/water, 10, no_react = TRUE)
		pool.share()
		TEST_ASSERT_EQUAL(second.liquids.depth_step, units, "The remote shore missed a 5 u tint")
		TEST_ASSERT_EQUAL(length(states), units >= 190 ? 1 : 0, "A tint sent a state notification at [units] u")
	TEST_ASSERT_EQUAL(states[1], LIQUID_STATE_WAIST, "The state signal did not carry the new waterline")
	// A decrease from 218 u to 217 u crosses the midpoint between the 220 u and 215 u shades.
	first.add_liquid(/datum/reagent/water, 6, no_react = TRUE)
	pool.share()
	TEST_ASSERT_EQUAL(second.liquids.depth_step, 220, "The rising surface missed the next shade")
	first.liquids.remove_volume(2)
	pool.share()
	TEST_ASSERT_EQUAL(second.liquids.depth_step, 215, "The falling surface skipped a tint change")
	// Lower the surface and restore the last height within the same shade.
	SSliquids.remove_active_turf(second)
	first.liquids.remove_volume(2)
	pool.share(TRUE)
	TEST_ASSERT_NULL(SSliquids.repaint_queue[pool.members[second]], "A one-unit drop queued the entire floor")
	TEST_ASSERT_EQUAL(second.liquids.get_volume(), 216, "The remote share did not recede")
	first.add_liquid(/datum/reagent/water, 2, no_react = TRUE)
	pool.share()
	TEST_ASSERT(SSliquids.active_turfs[second], "The returning waterline skipped the shore check")
	qdel(second.liquids, TRUE)
	TEST_ASSERT_EQUAL(length(states), 2, "Deletion did not send exactly one dry state")
	TEST_ASSERT_EQUAL(states[2], 0, "Drying left a wet state")
	TEST_ASSERT(!wet_on_clear, "The dry state arrived before the turf reference cleared")

/// The two sides of a raised corner have the same surface level.
/datum/unit_test/liquid_pool/level_merge/Run()
	var/turf/step_tile = run_loc_floor_bottom_left
	var/turf/deck = get_step(step_tile, EAST)
	var/turf/basin = get_step(step_tile, NORTH)
	var/list/tiles = list(step_tile, deck, basin, get_step(deck, NORTH))
	isolate(tiles)
	step_tile.liquid_height = 30
	basin.liquid_height = -30
	var/datum/liquid_group/upper = fill(list(step_tile), list(/datum/reagent/water = 50))
	var/datum/liquid_group/lower = fill(list(deck, basin, get_step(deck, NORTH)), list(/datum/reagent/water = 450))
	var/obj/effect/abstract/liquid_turf/water = step_tile.liquids
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(QDELETED(upper), "The larger pool did not absorb the raised tile")
	lower.share()
	TEST_ASSERT_EQUAL(step_tile.lgroup, lower, "Equal surfaces did not merge across a step")
	TEST_ASSERT_EQUAL(step_tile.liquids, water, "Merging changed the effect object")
	TEST_ASSERT_EQUAL(water.get_depth(), 5, "The wet step took an average share")
	TEST_ASSERT_EQUAL(lower.mix.volume, 1400, "The merge did not conserve water")
	TEST_ASSERT_EQUAL(basin.liquids.get_depth(), 65, "The basin lost its extra depth")

/datum/unit_test/liquid_pool/level_merge/Destroy()
	var/turf/step_tile = run_loc_floor_bottom_left
	var/turf/basin = get_step(step_tile, NORTH)
	for(var/turf/tile as anything in list(step_tile, basin))
		qdel(tile.liquids, TRUE)
		tile.liquid_height = initial(tile.liquid_height)
	return ..()

/// Water crosses a wet step until the surface levels agree.
/datum/unit_test/liquid_pool/unequal/Run()
	var/turf/upper = run_loc_floor_bottom_left
	var/turf/east = get_step(upper, EAST)
	var/turf/north = get_step(upper, NORTH)
	var/list/tiles = list(upper, east, north, get_step(east, NORTH))
	isolate(tiles)
	upper.liquid_height = 30
	fill(list(upper), list(/datum/reagent/water = 100))
	fill(list(east, north, get_step(east, NORTH)), list(/datum/reagent/water = 300))
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NULL(upper.lgroup, "Unequal surfaces merged in one step")
	TEST_ASSERT(upper.liquids.get_head() < 40 && east.liquids.get_head() > 30, "The wet step did not balance downhill")
	check_inventory(tiles, 1000)

/datum/unit_test/liquid_pool/unequal/Destroy()
	var/turf/upper = run_loc_floor_bottom_left
	qdel(upper.liquids, TRUE)
	upper.liquid_height = initial(upper.liquid_height)
	return ..()

/// Gas changes do not move water. Opening a path from the dry side must still wake the ocean.
/datum/unit_test/liquid_pool/air_updates/Run()
	var/turf/shore = run_loc_floor_bottom_left
	var/turf/deck = get_step(shore, EAST)
	var/list/tiles = list(shore, deck)
	isolate(tiles)
	set_ocean_level(shore, 35)
	var/obj/machinery/door/window/door = allocate(__IMPLIED_TYPE__, shore, EAST)
	door.set_density(TRUE)
	shore.immediate_calculate_adjacent_turfs()
	var/obj/effect/abstract/liquid_turf/ocean = SSliquids.get_immutable(/obj/effect/abstract/liquid_turf/immutable/ocean, shore)
	ocean.add_turf(shore)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NULL(deck.liquids, "The closed door did not hold the water back")

	deck.air_update_turf()
	shore.air_update_turf()
	TEST_ASSERT(!SSliquids.active_turfs[deck], "A gas update queued the dry floor")
	TEST_ASSERT(!SSliquids.active_turfs[shore], "A gas update woke the ocean")

	door.set_density(FALSE)
	deck.air_update_turf(update = TRUE)
	TEST_ASSERT(SSliquids.active_turfs[shore], "Opening the door from the dry side left the ocean asleep")
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(deck.liquids?.get_volume(), 35, "The newly opened path did not admit water")

/// If two pools merge first, their shared tile stops checking edges until the next step.
/// The newly opened exit must still let water through this step.
/datum/unit_test/liquid_pool/merge_exit/Run()
	var/turf/corner = run_loc_floor_bottom_left
	var/turf/other = get_step(corner, NORTH)
	var/turf/exit = get_step(corner, EAST)
	var/list/tiles = list(corner, other, exit)
	isolate(tiles)
	var/obj/machinery/door/window/connector = allocate(__IMPLIED_TYPE__, other, SOUTH)
	var/obj/machinery/door/window/outlet = allocate(__IMPLIED_TYPE__, exit, WEST)
	connector.set_density(TRUE)
	outlet.set_density(TRUE)
	corner.immediate_calculate_adjacent_turfs()
	fill(list(corner), list(/datum/reagent/water = 300))
	fill(list(other), list(/datum/reagent/water = 300))
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NULL(exit.liquids, "The closed outlet leaked")
	TEST_ASSERT_NOTEQUAL(corner.lgroup, other.lgroup, "The pools merged through the closed door")

	connector.set_density(FALSE)
	other.air_update_turf(update = TRUE)
	outlet.set_density(FALSE)
	exit.air_update_turf(update = TRUE)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(exit.liquids?.get_volume() > 0, "Merging the pools delayed flow through the new exit")
	check_inventory(tiles, 600)

/// T5. Open the only exit of a full room. A fast current must flow east through the door.
/datum/unit_test/liquid_pool/door_surge/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/entry = get_step(start, EAST)
	var/turf/exit = get_step(entry, EAST)
	var/list/tiles = list(start, entry, exit, get_step(exit, EAST))
	isolate(tiles)
	var/obj/machinery/door/window/door = allocate(__IMPLIED_TYPE__, entry, EAST)
	door.set_density(TRUE)
	entry.immediate_calculate_adjacent_turfs()
	fill(list(start, entry), list(/datum/reagent/water = 500))
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NULL(exit.liquids, "The dry room flooded through a closed windoor")
	TEST_ASSERT_EQUAL(entry.liquids.flow_speed, LIQUID_FLOW_STILL, "The sealed pool was flowing")

	door.set_density(FALSE)
	entry.immediate_calculate_adjacent_turfs()
	for(var/iteration in 1 to 2)
		SSliquids.run_cycle_now(tiles)
		if(entry.liquids.flow_speed == LIQUID_FLOW_FAST)
			break
	TEST_ASSERT_EQUAL(entry.liquids.flow_speed, LIQUID_FLOW_FAST, "The door did not surge within two cycles")
	TEST_ASSERT_EQUAL(entry.liquids.flow_dir, EAST, "The surge pointed back into the full room")
	TEST_ASSERT_EQUAL(exit.liquids?.flow_dir, EAST, "The receiving tile did not show the incoming current")
	check_inventory(tiles, 1000)

/// T6. A human at rest can breathe in water at shoulder depth. A pour across the pool raises the water
/// above the head.
/datum/unit_test/liquid_settled_drowning
	parent_type = /datum/unit_test/liquid_pool
	var/datum/gas_mixture/turf/saved_air

/datum/unit_test/liquid_settled_drowning/Destroy()
	var/turf/open/occupied = run_loc_floor_bottom_left
	if(saved_air)
		occupied.air = saved_air
	return ..()

/datum/unit_test/liquid_settled_drowning/Run()
	var/turf/open/occupied = run_loc_floor_bottom_left
	var/turf/source = get_step(occupied, EAST)
	var/list/tiles = list(occupied, source)
	isolate(tiles)
	var/mob/living/carbon/human/consistent/wader = allocate(__IMPLIED_TYPE__, occupied)
	var/datum/liquid_group/pool = fill(tiles, list(/datum/reagent/water = 380))
	var/obj/effect/abstract/liquid_turf/water = occupied.liquids
	TEST_ASSERT_EQUAL(water.liquid_state, LIQUID_STATE_SHOULDERS, "The initial pool should leave the head above water")
	saved_air = occupied.air
	occupied.air = SSair.parse_gas_string(OPENTURF_DEFAULT_ATMOS, /datum/gas_mixture/turf)
	wader.breathe()
	TEST_ASSERT(!wader.failed_last_breath, "The standing human could not breathe above shoulder-deep water")
	var/before = wader.get_oxy_loss()
	source.add_liquid(/datum/reagent/water, 40, no_react = TRUE)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(occupied.lgroup, pool, "The occupant's pool did not stay settled")
	TEST_ASSERT_EQUAL(occupied.liquids, water, "The rising water replaced the occupied effect")
	TEST_ASSERT_EQUAL(water.liquid_state, LIQUID_STATE_FULLTILE, "The remote pour did not submerge the occupant")
	TEST_ASSERT_EQUAL(wader.loc, occupied, "The occupant moved during the rise")
	TEST_ASSERT_EQUAL(wader.body_position, STANDING_UP, "The occupant fell before trying to breathe")
	TEST_ASSERT_NULL(wader.internal, "The submerged occupant had an air supply")
	var/datum/status_effect/water_affected/wading = wader.has_status_effect(/datum/status_effect/water_affected)
	TEST_ASSERT_EQUAL(wading?.breath_hold_until, world.time + LIQUID_BREATH_HOLD_TIME, "The remote pour did not start the breath hold")
	wader.breathe()
	TEST_ASSERT(!wader.failed_last_breath && wader.get_oxy_loss() == before, "The remote pour caused immediate suffocation")
	wading.breath_hold_until = world.time
	wader.breathe()
	TEST_ASSERT(wader.failed_last_breath && wader.get_oxy_loss() > before, "A standing human breathed through a full tile")

/// A short time budget must pause proposals and preserve the snapshot. No transfer can occur yet.
/datum/unit_test/liquid_pool/front_budget/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/list/tiles = list(start, get_step(start, EAST))
	isolate(tiles)
	SSliquids.run_cycle_now(tiles)
	for(var/turf/tile as anything in tiles)
		tile.add_liquid(/datum/reagent/water, tile == start ? 300 : 100, no_react = TRUE)
		SSliquids.remove_active_turf(tile)
	var/datum/liquid_flow_step/flow = new(tiles)
	TEST_ASSERT(!flow.advance_batch(0), "An exhausted allocation ran the whole step")
	TEST_ASSERT_EQUAL(flow.phase, SSLIQUIDS_RUN_TYPE_PROPOSE, "The interrupted proposal pass changed phase")
	TEST_ASSERT_EQUAL(flow.index, 2, "A minimal allocation should visit just the first front")
	TEST_ASSERT_EQUAL(start.liquids.get_volume(), 300, "A proposal paid before reservation")
	var/datum/liquid_contact/first = flow.contacts[start]
	for(var/iteration in 1 to 64)
		flow.advance_batch(0)
		if(flow.phase == SSLIQUIDS_RUN_TYPE_COMMIT)
			break
	TEST_ASSERT_EQUAL(flow.phase, SSLIQUIDS_RUN_TYPE_COMMIT, "The last reservation spent the commit's budget too")
	TEST_ASSERT_EQUAL(start.liquids.get_volume(), 300, "A reservation changed the donor before commit")
	// A local chemistry change can separate the holders while the transfer is paused.
	var/turf/neighbor = tiles[2]
	neighbor.liquids.isolate_mix()
	TEST_ASSERT_NOTEQUAL(start.liquids.mix, neighbor.liquids.mix, "The pause did not separate the stocks")
	TEST_ASSERT(!flow.advance_batch(0), "Committing one transfer should not publish the contacts")
	TEST_ASSERT_EQUAL(flow.phase, SSLIQUIDS_RUN_TYPE_PUBLISH, "The last debit lost its publication cursor")
	TEST_ASSERT_EQUAL(flow.index, 1, "The commit also published its first contact")
	TEST_ASSERT_EQUAL(start.liquids.get_volume(), 280, "The donor should pay its neighbour once")
	TEST_ASSERT_EQUAL(neighbor.liquids.get_volume(), 120, "The reconnected receiver lost its share")
	TEST_ASSERT_EQUAL(start.liquids.mix, neighbor.liquids.mix, "The payment did not reconnect the mixture")
	for(var/iteration in 1 to 64)
		if(flow.advance_batch(2 * LIQUID_FRONT_COST_MS))
			break
	TEST_ASSERT_EQUAL(flow.phase, SSLIQUIDS_RUN_TYPE_FUNNELS, "The interrupted pass did not finish")
	TEST_ASSERT_EQUAL(flow.contacts[start], first, "A resumed pass replaced its earlier snapshot")
	TEST_ASSERT_EQUAL(length(flow.ordered_contacts), 2, "A repeated visit queued a second publication")
	TEST_ASSERT_EQUAL(flow.ordered_contacts[1], first, "The source lost its place across a pause")
	TEST_ASSERT_EQUAL(flow.ordered_contacts[2], flow.contacts[tiles[2]], "The receiver lost its original snapshot")
	TEST_ASSERT_EQUAL(start.liquids.flow_dir, EAST, "The paid transfer was not published")
	check_inventory(tiles, 400)

/// Equal-height lanes can share a solution without sharing momentum or an invalidated endpoint.
/datum/unit_test/liquid_pool/parallel_currents/Run()
	var/turf/lower_west = run_loc_floor_bottom_left
	var/turf/middle_west = get_step(lower_west, NORTH)
	var/turf/upper_west = get_step(middle_west, NORTH)
	var/turf/lower_east = get_step(lower_west, EAST)
	var/turf/middle_east = get_step(middle_west, EAST)
	var/turf/upper_east = get_step(upper_west, EAST)
	var/list/tiles = list(lower_west, lower_east, middle_west, middle_east, upper_west, upper_east)
	isolate(tiles)
	for(var/turf/tile as anything in tiles)
		tile.add_liquid(/datum/reagent/water, 200, no_react = TRUE)
	SSliquids.run_cycle_now(tiles)
	// Two identical eastbound currents, a reverse one, and a lateral impulse recorded only by its receiver.
	lower_west.liquids.out_flux = list()
	lower_west.liquids.out_flux[lower_east] = 20
	middle_west.liquids.out_flux = list()
	middle_west.liquids.out_flux[middle_east] = 20
	upper_west.liquids.out_flux = list()
	upper_west.liquids.out_flux[upper_east] = -10
	upper_west.liquids.out_flux[middle_west] = -5
	SSliquids.prepare_flow(tiles)
	TEST_ASSERT_EQUAL(length(SSliquids.test_flow.transfers), 4, "A transverse current was lost or duplicated")
	// Only the first lane goes stale between reservation and payment.
	lower_east.liquids.start_flow()
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(lower_west.liquids.get_volume(), 200, "The stale lane charged its donor")
	TEST_ASSERT_EQUAL(lower_east.liquids.get_volume(), 200, "The stale lane copied its neighbor's receipt")
	TEST_ASSERT_EQUAL(middle_west.liquids.get_volume(), 185, "The lateral impulse did not debit the middle lane")
	TEST_ASSERT_EQUAL(middle_east.liquids.get_volume(), 212, "One stale lane stopped the wave")
	TEST_ASSERT_EQUAL(upper_west.liquids.get_volume(), 209, "The reverse current did not combine with the lateral one")
	TEST_ASSERT_EQUAL(upper_east.liquids.get_volume(), 194, "The reverse current copied the eastbound impulse")
	check_inventory(tiles, 1200)

/// T8. The four sides of a nearly full tile must reserve capacity before any donor supplies liquid.
/datum/unit_test/liquid_pool/inflow/Run()
	var/turf/center = get_step(run_loc_floor_bottom_left, NORTHEAST)
	var/list/donors = list()
	for(var/direction in GLOB.cardinals)
		donors += get_step(center, direction)
	var/list/tiles = donors + center
	isolate(tiles)
	for(var/reversed in list(FALSE, TRUE))
		if(reversed)
			reverse_range(tiles)
		for(var/turf/tile as anything in tiles)
			tile.add_liquid(/datum/reagent/water, tile == center ? 520 : 720, no_react = TRUE)
		SSliquids.run_cycle_now(tiles)
		TEST_ASSERT_EQUAL(center.liquids.get_volume(), 525, "The receiver missed its capacity (reversed [reversed])")
		for(var/turf/donor as anything in donors)
			TEST_ASSERT_EQUAL(donor.liquids.get_volume(), 718.75, "A donor lost more or less than 1.25 u (reversed [reversed])")
		check_inventory(tiles, 3400)
		clear_liquid_test_tiles(tiles)

/// T8. Pause after the solver makes proposals. Close an active edge, then replace a receiver on a
/// separate pass.
/datum/unit_test/liquid_pool/stale_edge/Run()
	var/turf/left = run_loc_floor_bottom_left
	var/turf/right = get_step(left, EAST)
	var/list/tiles = list(left, right)
	isolate(tiles)
	var/obj/machinery/door/window/door = allocate(__IMPLIED_TYPE__, left, EAST)
	door.set_density(FALSE)
	left.immediate_calculate_adjacent_turfs()
	left.add_liquid(/datum/reagent/water, 300, no_react = TRUE)
	right.add_liquid(/datum/reagent/water, 100, no_react = TRUE)
	SSliquids.run_cycle_now(tiles)
	var/before = left.liquids.get_volume()
	TEST_ASSERT(before < 300 && before > 200, "The test pipe did not start flowing")
	SSliquids.prepare_flow(tiles)
	door.set_density(TRUE)
	left.immediate_calculate_adjacent_turfs()
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(left.liquids.get_volume(), before, "A closed edge still debited the donor")
	TEST_ASSERT_EQUAL(left.liquids.flow_speed, LIQUID_FLOW_STILL, "A cancelled proposal produced a current")
	check_inventory(tiles, 400)

	// The two heads are equal. Flow after the door opens again indicates stale momentum.
	right.add_liquid(/datum/reagent/water, before - right.liquids.get_volume(), no_react = TRUE)
	door.set_density(FALSE)
	left.immediate_calculate_adjacent_turfs()
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(right.liquids.get_volume(), before, "Reopening the level pair replayed the old flux")
	TEST_ASSERT_EQUAL(left.liquids.flow_dir, NONE, "The reopened still pipe kept a direction")

	left.add_liquid(/datum/reagent/water, 100, no_react = TRUE)
	SSliquids.prepare_flow(tiles)
	var/obj/effect/abstract/liquid_turf/old = right.liquids
	right.ChangeTurf(right.type, right.baseturfs, CHANGETURF_FORCEOP)
	right.immediate_calculate_adjacent_turfs()
	right.add_liquid(/datum/reagent/water, 25, no_react = TRUE)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(QDELETED(old), "The turf replacement did not retire the original receiver")
	TEST_ASSERT_EQUAL(right.liquids.get_volume(), 25, "A reservation survived receiver replacement")
	TEST_ASSERT_EQUAL(left.liquids.get_volume(), before + 100, "Replacing the receiver lost the donor's water")
	check_inventory(tiles, before + 125)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(right.liquids.get_volume() > 25, "The new receiver never accepted a fresh proposal")
	check_inventory(tiles, before + 125)

	// A new effect on the same turf sends no door or air update to the donor.
	var/level_units = left.liquids.get_volume()
	qdel(right.liquids, TRUE)
	right.add_liquid(/datum/reagent/water, level_units, no_react = TRUE)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(left.liquids.get_volume(), level_units, "The old receiver's momentum survived replacement")
	TEST_ASSERT_EQUAL(right.liquids.get_volume(), level_units, "A fresh, level receiver inherited a current")

/// T9. Two flows meet on a dry tile. The total connected volume determines the mixture, even if the
/// currents cancel.
/datum/unit_test/liquid_pool/mixing/Run()
	var/turf/left = run_loc_floor_bottom_left
	var/turf/middle = get_step(left, EAST)
	var/turf/right = get_step(middle, EAST)
	var/list/tiles = list(left, middle, right)
	isolate(tiles)
	var/obj/machinery/door/window/door = allocate(__IMPLIED_TYPE__, left, EAST)
	for(var/blood_units in list(100, 300))
		door.set_density(FALSE)
		left.immediate_calculate_adjacent_turfs()
		left.add_liquid(/datum/reagent/water, 300, no_react = TRUE, chem_temp = 300)
		right.add_liquid(/datum/reagent/blood, blood_units, no_react = TRUE, chem_temp = 340, blood_color = "#00ffaa")
		SSliquids.run_cycle_now(tiles)
		var/total = 300 + blood_units
		TEST_ASSERT_EQUAL(middle.liquids?.get_volume(), total * 0.1, "The dry tile missed a simultaneous inflow")
		var/datum/liquid_mix/mix = middle.liquids.get_mix()
		TEST_ASSERT_EQUAL(left.liquids.get_mix(), mix, "The first donor remained separate")
		TEST_ASSERT_EQUAL(right.liquids.get_mix(), mix, "The second donor remained separate")
		TEST_ASSERT(abs(mix.fractions[/datum/reagent/water] * mix.volume - 300) < 0.001, "The merge changed the water inventory")
		TEST_ASSERT(abs(mix.fractions[/datum/reagent/blood] * mix.volume - blood_units) < 0.001, "The merge changed the blood inventory")
		TEST_ASSERT_EQUAL(middle.liquids.get_temperature(), blood_units == 100 ? 310 : 320, "The merge did not weight heat by volume")
		TEST_ASSERT_EQUAL(middle.liquids.flow_dir, blood_units == 100 ? EAST : NONE, "Opposite inflows gave the wrong direction")
		TEST_ASSERT_EQUAL(middle.liquids.flow_speed, blood_units == 100 ? LIQUID_FLOW_SLOW : LIQUID_FLOW_STILL, "The speed ignored cancellation")
		check_inventory(tiles, total)

		door.set_density(TRUE)
		left.immediate_calculate_adjacent_turfs()
		SSliquids.run_cycle_now(tiles)
		TEST_ASSERT_NOTEQUAL(left.liquids.get_mix(), right.liquids.get_mix(), "Closing the only wet bridge left a shared mix")
		left.add_liquid(/datum/reagent/toxin/plasma, 20, no_react = TRUE)
		SSliquids.run_cycle_now(tiles)
		var/list/isolated = right.liquids.get_reagent_amounts()
		TEST_ASSERT_NULL(isolated[/datum/reagent/toxin/plasma], "Plasma crossed the closed windoor")
		TEST_ASSERT_EQUAL(right.liquids.get_temperature(), blood_units == 100 ? 310 : 320, "The cut side exchanged heat")
		door.set_density(FALSE)
		left.immediate_calculate_adjacent_turfs()
		SSliquids.run_cycle_now(tiles)
		TEST_ASSERT_EQUAL(left.liquids.get_mix(), right.liquids.get_mix(), "The fronts stayed chemically disconnected after reopening")
		mix = right.liquids.get_mix()
		TEST_ASSERT(abs(mix.fractions[/datum/reagent/toxin/plasma] * mix.volume - 20) < 0.001, "The rejoined component lost dye")
		check_inventory(tiles, total + 20)
		clear_liquid_test_tiles(tiles)

/// Open space needs the floor below during Initialize(), before ChangeTurf restores the reservation
/// flags.
/turf/open/openspace/liquid_test
	turf_flags = parent_type::turf_flags | RESERVATION_TURF

/// The atmosphere subsystem can run between deck reservations. Set all vertical links together, then
/// calculate the test edges again.
/datum/turf_reservation/liquid_test/calculate_turf_bounds_information(turf/target)
	if(length(bottom_left_turfs) == z_size)
		return ..()

/// The reserved decks use the same physical z level and keep the map traits. A normal floor cannot infer
/// DOWN from zAirIn() here. Link the open spaces above a sealed floor. The third deck supplies an
/// intermediate tile for the waterfall test.
/datum/unit_test/liquid_pool/proc/linked_room(include_corners)
	decks = SSmapping.request_turf_block_reservation(3, 3, z_size = include_corners ? 3 : 4, reservation_type = /datum/turf_reservation/liquid_test, turf_type_override = /turf/open/indestructible)
	if(!decks)
		return
	var/turf/upper = get_step(decks.bottom_left_turfs[1], NORTHEAST)
	var/turf/lower = GET_TURF_BELOW(upper)
	if(!lower || GET_TURF_ABOVE(lower) != upper)
		return
	lower.ChangeTurf(/turf/open/openspace/liquid_test)
	upper.ChangeTurf(/turf/open/openspace/liquid_test)
	var/list/tiles = list(lower, upper)
	var/list/directions = include_corners ? GLOB.alldirs : GLOB.cardinals
	for(var/direction in directions)
		tiles += get_step(lower, direction)
	for(var/turf/tile as anything in decks.reserved_turfs)
		if(!(tile in tiles))
			tile.blocks_air = TRUE
	for(var/turf/tile as anything in tiles)
		tile.immediate_calculate_adjacent_turfs()
	if(length(upper.atmos_adjacent_turfs) != 1 || !upper.atmos_adjacent_turfs[lower] || !lower.atmos_adjacent_turfs?[upper])
		return
	return tiles

/datum/unit_test/liquid_pool/proc/set_ocean_level(turf/tile, level)
	z_level = tile.z
	old_level = SSliquids.get_ocean_level(z_level, /obj/effect/abstract/liquid_turf/immutable/ocean::default_level)
	SSliquids.ocean_level_by_z[z_level] = level

/// Two sides of a dry cell face the same sea. Give each side one reversible pipe. A later pour must drain
/// through both pipes.
/datum/unit_test/liquid_pool/breach/Run()
	var/turf/west = run_loc_floor_bottom_left
	var/turf/deck = get_step(west, EAST)
	var/turf/east = get_step(deck, EAST)
	var/list/tiles = list(west, deck, east)
	isolate(tiles)
	set_ocean_level(west, 35)
	var/obj/effect/abstract/liquid_turf/ocean = SSliquids.get_immutable(/obj/effect/abstract/liquid_turf/immutable/ocean/warm, west)
	var/obj/effect/abstract/liquid_turf/canal = SSliquids.get_immutable(/obj/effect/abstract/liquid_turf/immutable/canal, west)
	TEST_ASSERT_EQUAL(canal.get_head(west), -20, "The canal inherited the ocean's level")
	ocean.add_turf(west)
	ocean.add_turf(east)
	SSliquids.add_active_turf(deck)
	var/starting_input = SSliquids.external_in
	var/starting_loss = SSliquids.volume_discarded
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(deck.liquids?.get_volume(), 70, "The two sides should each have supplied 35 u")
	TEST_ASSERT_EQUAL(deck.liquids.get_temperature(), ocean.get_temperature(), "The warm breach lost its temperature")
	for(var/iteration in 1 to 80)
		SSliquids.run_cycle_now(tiles)
		if(deck.lgroup)
			break
	TEST_ASSERT_NOTNULL(deck.lgroup, "A low sea kept its shore moving")
	TEST_ASSERT(abs(deck.liquids.get_head() - 35) <= LIQUID_SETTLE_HEAD, "The low breach did not stop at sea level")
	TEST_ASSERT(!deck.lgroup.pressure_immutable, "A sea below the ceiling pressurized its shore")
	var/loss_before_pour = SSliquids.volume_discarded
	deck.add_liquid(/datum/reagent/water, 80, no_react = TRUE)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(SSliquids.volume_discarded > loss_before_pour, "A lower sea did not take water back")
	TEST_ASSERT_EQUAL(ocean.get_volume(), 600, "Breach exchange changed the singleton sample")
	check_inventory(list(deck), 80 + SSliquids.external_in - starting_input, SSliquids.volume_discarded - starting_loss)

/// When the door opens, the effective head must apply even if the receiver acts first. The full rim then
/// reaches equilibrium with the sea.
/datum/unit_test/liquid_pool/pressure_door/Run()
	var/turf/shore = run_loc_floor_bottom_left
	var/turf/room = get_step(shore, EAST)
	var/turf/hall = get_step(room, EAST)
	var/list/tiles = list(hall, room, shore)
	isolate(tiles)
	set_ocean_level(shore, 80)
	var/obj/effect/abstract/liquid_turf/ocean = SSliquids.get_immutable(/obj/effect/abstract/liquid_turf/immutable/ocean, shore)
	var/obj/machinery/door/window/door = allocate(__IMPLIED_TYPE__, room, EAST)
	door.set_density(TRUE)
	room.immediate_calculate_adjacent_turfs()
	ocean.add_turf(shore)
	fill(list(room), list(/datum/reagent/water = 510))
	fill(list(hall), list(/datum/reagent/water = 390))
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(room.liquids.get_head(), 80, "The full room did not pressurize before opening the door")
	door.set_density(FALSE)
	room.immediate_calculate_adjacent_turfs()
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(hall.liquids.get_volume(), 490, "The door surge lost the pressure head before the transfer")
	check_inventory(list(room, hall), 900)
	clear_liquid_test_tiles(list(room, hall))
	fill(list(room), list(/datum/reagent/water = 510))
	hall.add_liquid(/datum/reagent/water, 525, no_react = TRUE)
	for(var/iteration in 1 to 8)
		SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NOTNULL(room.lgroup, "The full room did not settle")
	TEST_ASSERT_EQUAL(hall.lgroup, room.lgroup, "A full rim kept trying to receive more water")
	check_inventory(list(room, hall), 1035)

/// A pause isolates both rooms from sea pressure. The other path stays open, so the search must preserve
/// ownership.
/datum/unit_test/liquid_pool/pressure_detour/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/bridge = locate(start.x + 2, start.y, start.z)
	var/turf/shore = locate(bridge.x, start.y + 2, start.z)
	var/turf/detour = locate(bridge.x, start.y + 4, start.z)
	var/list/wet = block(start, locate(start.x + 1, start.y + 4, start.z))
	wet += block(locate(start.x + 3, start.y, start.z), locate(start.x + 4, start.y + 4, start.z))
	wet += list(bridge, detour)
	isolate(wet + shore)
	// Force the west search around the corner before it can go north.
	var/turf/west = get_step(bridge, WEST)
	var/obj/machinery/door/window/door = allocate(__IMPLIED_TYPE__, west, NORTH)
	door.set_density(TRUE)
	west.immediate_calculate_adjacent_turfs()
	set_ocean_level(shore, 80)
	var/obj/effect/abstract/liquid_turf/ocean = SSliquids.get_immutable(/obj/effect/abstract/liquid_turf/immutable/ocean, shore)
	ocean.add_turf(shore)
	var/datum/liquid_group/pool = fill(wet, list(/datum/reagent/water = 525))
	TEST_ASSERT_EQUAL(pool.pressure, 30, "The connected loop did not pressurize")
	qdel(bridge.liquids, TRUE)
	TEST_ASSERT(pool.split, "The detour search did not pause")
	SSliquids.run_pressure()
	TEST_ASSERT(!pool.pressure_immutable, "A pending split transmitted pressure")
	SSliquids.run_splits()
	SSliquids.run_pressure()
	TEST_ASSERT_EQUAL(length(pool.members), 21, "The open detour did not keep both rooms connected")
	TEST_ASSERT_EQUAL(pool.pressure, 30, "The surviving route did not restore pressure")
	check_inventory(wet, 21 * 525)

	// Pause the border pass after a pressure loss. When the sea reconnects, discard the partial result.
	ocean.remove_turf(shore)
	TEST_ASSERT(!SSliquids.run_pressure(budget = 1), "The disconnected border ignored the work budget")
	TEST_ASSERT_EQUAL(pool.pressure, 30, "An unfinished pass changed the published head")
	ocean.add_turf(shore)
	SSliquids.run_pressure()
	TEST_ASSERT_EQUAL(pool.pressure, 30, "The stale loss of pressure survived a reconnection")
	ocean.remove_turf(shore)
	for(var/turf/tile as anything in pool.borders)
		SSliquids.remove_active_turf(tile)
	SSliquids.run_pressure()
	TEST_ASSERT_EQUAL(pool.pressure, 0, "A disconnected pool retained pressure")
	for(var/turf/tile as anything in pool.borders)
		TEST_ASSERT(SSliquids.active_turfs[tile], "The disconnected pool missed a border wakeup")

/// T3. The high sea raises a column. The column stays full after the breach closes until its base loses
/// support. A stalled source supplies no pressure.
/datum/unit_test/liquid_pool/rising/Run()
	var/list/tiles = linked_room(FALSE)
	TEST_ASSERT_NOTNULL(tiles, "Could not open the rising shaft")
	var/turf/lower = tiles[1]
	var/turf/upper = tiles[2]
	var/turf/shore = get_step(lower, EAST)
	for(var/turf/side as anything in tiles.Copy(3))
		if(side != shore)
			side.blocks_air = TRUE
	tiles = list(lower, upper, shore)
	lower.immediate_calculate_adjacent_turfs()
	set_ocean_level(shore, 80)
	var/obj/effect/abstract/liquid_turf/ocean = SSliquids.get_immutable(/obj/effect/abstract/liquid_turf/immutable/ocean, shore)
	ocean.add_turf(shore)
	var/starting_input = SSliquids.external_in
	var/starting_loss = SSliquids.volume_discarded
	var/list/column = list(lower, upper)
	for(var/iteration in 1 to 400)
		SSliquids.run_cycle_now(tiles)
		check_inventory(column, SSliquids.external_in - starting_input, SSliquids.volume_discarded - starting_loss)
		if(!succeeded)
			return
		if(upper.lgroup && lower.lgroup?.pressure_immutable && upper.liquids.get_depth() >= 25)
			break
	TEST_ASSERT(upper.liquids?.get_depth() >= 25, "The connected breach only raised [upper.liquids?.get_depth()] on the upper deck")
	TEST_ASSERT(lower.lgroup?.pressure_immutable, "The full room lost its ocean connection")
	TEST_ASSERT_EQUAL(lower.liquids.get_head(), 80, "The pressurized pool did not expose the source head")
	TEST_ASSERT(upper.liquids.get_depth() <= 30 + LIQUID_SETTLE_HEAD, "The rise exceeded the source head")
	TEST_ASSERT(!upper.liquids.flow_falling, "Rising water was marked as a waterfall")
	var/held = upper.liquids.get_volume()
	ocean.remove_turf(shore)
	shore.blocks_air = TRUE
	lower.immediate_calculate_adjacent_turfs()
	SSliquids.run_cycle_now(column)
	TEST_ASSERT(!lower.lgroup?.pressure_immutable, "The removed source still gave the room pressure")
	TEST_ASSERT_EQUAL(upper.liquids.get_volume(), held, "The upper water moved despite a sealed, full deck below")
	lower.liquids.remove_volume(100)
	for(var/iteration in 1 to 2)
		SSliquids.run_cycle_now(column)
	TEST_ASSERT(upper.liquids.get_volume() < held, "The upper water did not fall when the lower room drained")

	clear_liquid_test_tiles(column)
	var/datum/liquid_port/source = allocate(__IMPLIED_TYPE__, lower, 100)
	for(var/iteration in 1 to 20)
		SSliquids.run_cycle_now(column)
		TEST_ASSERT_NULL(upper.liquids, "A rate source lifted water through the shaft")
	TEST_ASSERT_EQUAL(lower.liquids?.get_volume(), 500, "The source did not stop at the ceiling")
	TEST_ASSERT_NOTNULL(lower.lgroup, "The stalled source kept the room awake")
	TEST_ASSERT(!lower.lgroup.pressure_immutable && !lower.lgroup.pressure, "A rate source pressurized a sealed room")
	qdel(source)

/// T3. One active front separates the breach from a stable column. Close the outer windoor after
/// reservation. Keep the shaft open.
/datum/unit_test/liquid_pool/pressure_cut/Run()
	var/list/tiles = linked_room(TRUE)
	TEST_ASSERT_NOTNULL(tiles, "Could not open the pressure test shaft")
	var/turf/lower = tiles[1]
	var/turf/upper = tiles[2]
	var/turf/rim = get_step(lower, EAST)
	var/turf/shore = get_step(rim, NORTH)
	for(var/turf/side as anything in tiles.Copy(3))
		if(side != rim && side != shore)
			side.blocks_air = TRUE
	tiles = list(lower, upper, rim, shore)
	var/obj/machinery/door/window/door = allocate(__IMPLIED_TYPE__, rim, NORTH)
	door.set_density(FALSE)
	for(var/turf/tile as anything in tiles)
		tile.immediate_calculate_adjacent_turfs()
	set_ocean_level(shore, 80)
	var/obj/effect/abstract/liquid_turf/ocean = SSliquids.get_immutable(/obj/effect/abstract/liquid_turf/immutable/ocean, shore)
	ocean.add_turf(shore)
	rim.add_liquid(/datum/reagent/water, 525, no_react = TRUE)
	var/datum/liquid_group/pool = fill(list(lower), list(/datum/reagent/water = 525))
	SSliquids.prepare_flow(tiles)
	var/rise = 0
	for(var/datum/liquid_transfer/transfer as anything in SSliquids.test_flow.transfers)
		if(transfer.vertical && transfer.target.tile == upper)
			rise += transfer.offer
	door.set_density(TRUE)
	rim.immediate_calculate_adjacent_turfs()
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(rise, 30, "The full front did not transmit the ocean pressure, or scheduled the rise twice")
	TEST_ASSERT(!rim.atmos_adjacent_turfs?[shore] && lower.atmos_adjacent_turfs?[upper], "The windoor closed the wrong connection")
	TEST_ASSERT_NULL(upper.liquids, "A stale pressure reservation filled the upper deck")
	TEST_ASSERT(!pool.pressure_immutable && !pool.pressure, "The isolated pool kept the ocean pressure")
	check_inventory(list(rim, lower), 1050)
	door.set_density(FALSE)
	rim.immediate_calculate_adjacent_turfs()
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(upper.liquids?.get_volume(), 30, "Reopening the breach did not admit one fresh rise")
	TEST_ASSERT(!upper.liquids.flow_falling, "The first rise was reported as a fall")
	check_inventory(list(rim, lower, upper), 1050)

/// T1. A cut separates rooms of six and three tiles. Pour water down the shaft after the pools stabilize.
/datum/unit_test/liquid_pool/conservation/Run()
	var/list/tiles = linked_room(TRUE)
	TEST_ASSERT_NOTNULL(tiles, "Could not link the reserved decks through open space")
	var/turf/landing = tiles[1]
	var/turf/shaft = tiles[2]
	var/turf/other = get_step(landing, EAST)
	for(var/direction in list(NORTH, SOUTH))
		var/turf/side = get_step(landing, direction)
		var/obj/machinery/door/window/partition = allocate(__IMPLIED_TYPE__, side, EAST)
		partition.set_density(TRUE)
		side.immediate_calculate_adjacent_turfs()
	var/obj/machinery/door/window/door = allocate(__IMPLIED_TYPE__, landing, EAST)
	door.set_density(FALSE)
	landing.immediate_calculate_adjacent_turfs()
	var/discard_start = SSliquids.volume_discarded
	landing.add_liquid(/datum/reagent/water, 3000, no_react = TRUE)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NOTNULL(other.liquids, "The initial pour did not cross the open door")
	check_inventory(tiles, 3000, SSliquids.volume_discarded - discard_start)
	var/crossed = other.liquids.get_volume()
	door.set_density(TRUE)
	landing.immediate_calculate_adjacent_turfs()
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NOTEQUAL(other.liquids.get_mix(), landing.liquids.get_mix(), "A mid-flow cut left one chemical inventory")
	TEST_ASSERT(abs(other.liquids.get_mix().volume - crossed) < 0.01, "The closed room exchanged liquid")
	check_inventory(tiles, 3000, SSliquids.volume_discarded - discard_start)
	door.set_density(FALSE)
	landing.immediate_calculate_adjacent_turfs()

	for(var/expected in list(3000, 3500))
		if(expected == 3500)
			shaft.add_liquid(/datum/reagent/water, 500, no_react = TRUE)
			SSliquids.run_cycle_now(tiles)
			TEST_ASSERT(shaft.liquids?.flow_falling, "The upper tile did not report the actual fall")
			TEST_ASSERT_EQUAL(shaft.liquids.get_volume(), 500 - LIQUID_FALL_CAP * LIQUID_STEP_SECONDS, "The first fall exceeded or missed its cap")
			check_inventory(tiles, expected, SSliquids.volume_discarded - discard_start)
		for(var/iteration in 1 to 256)
			SSliquids.run_cycle_now(tiles)
			check_inventory(tiles, expected, SSliquids.volume_discarded - discard_start)
			if(!succeeded)
				return
			if(!shaft.liquids && length(landing.lgroup?.members) == 9)
				break
		TEST_ASSERT_NULL(shaft.liquids, "The open shaft held a residual front at [expected] u")
		TEST_ASSERT_EQUAL(length(landing.lgroup?.members), 9, "The two rooms did not settle into one pool at [expected] u")
		TEST_ASSERT_EQUAL(other.lgroup, landing.lgroup, "The opened rooms did not rejoin")
		TEST_ASSERT_EQUAL(landing.liquids.flow_speed, LIQUID_FLOW_STILL, "A settled tile retained a current")

/// T8. A fall can enter a tile at 495 u. Five offers of 60 u must share the last 30 u equally.
/datum/unit_test/liquid_pool/fall/Run()
	var/list/tiles = linked_room(FALSE)
	TEST_ASSERT_NOTNULL(tiles, "The shaft did not have a reciprocal atmospheric connection")
	var/turf/lower = tiles[1]
	var/turf/upper = tiles[2]
	var/list/donors = tiles.Copy(3)
	for(var/reversed in list(FALSE, TRUE))
		if(reversed)
			reverse_range(tiles)
		for(var/turf/tile as anything in tiles)
			var/units = tile == lower ? 495 : (tile == upper ? 120 : 1095)
			tile.add_liquid(/datum/reagent/water, units, no_react = TRUE)
		SSliquids.run_cycle_now(tiles)
		TEST_ASSERT_EQUAL(lower.liquids.get_volume(), 525, "The fall bypassed the lateral reservations")
		TEST_ASSERT_EQUAL(upper.liquids.get_volume(), 114, "The falling donor did not pay exactly 6 u")
		TEST_ASSERT(upper.liquids.flow_falling, "The accepted fall was not reported")
		for(var/turf/donor as anything in donors)
			TEST_ASSERT_EQUAL(donor.liquids.get_volume(), 1089, "A horizontal donor did not pay exactly 6 u")
		check_inventory(tiles, 4995)
		SSliquids.run_cycle_now(tiles)
		TEST_ASSERT_EQUAL(upper.liquids.get_volume(), 114, "A full receiver kept drawing water from above")
		TEST_ASSERT(!upper.liquids.flow_falling, "A blocked fall retained its waterfall state")
		check_inventory(tiles, 4995)
		clear_liquid_test_tiles(tiles)

	for(var/turf/donor as anything in donors)
		donor.blocks_air = TRUE
	lower.immediate_calculate_adjacent_turfs()
	// The lower front can drop below the ceiling while the upper pool sleeps.
	var/list/column = list(lower, upper)
	fill(list(upper), list(/datum/reagent/water = 120))
	lower.add_liquid(/datum/reagent/water, 500, no_react = TRUE)
	SSliquids.run_cycle_now(column)
	TEST_ASSERT_NOTNULL(upper.lgroup, "A full column woke the upper pool")
	lower.liquids.remove_volume(100)
	SSliquids.run_cycle_now(column)
	TEST_ASSERT_EQUAL(upper.liquids.get_volume(), 60, "A lowered column did not restart the fall")
	check_inventory(column, 520)
	clear_liquid_test_tiles(column)

	// Visit the intermediate tile first. Later inflow must preserve the volume that already fell.
	var/turf/bottom = GET_TURF_BELOW(lower)
	TEST_ASSERT_NOTNULL(bottom, "Missing third deck under the waterfall")
	bottom.ChangeTurf(/turf/open/openspace/liquid_test)
	lower.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(lower.atmos_adjacent_turfs?[bottom] && bottom.atmos_adjacent_turfs?[lower], "The third deck did not open")
	var/list/cascade = list(lower, upper, bottom)
	lower.add_liquid(/datum/reagent/blood, 100, no_react = TRUE)
	upper.add_liquid(/datum/reagent/water, 120, no_react = TRUE)
	SSliquids.run_cycle_now(cascade)
	TEST_ASSERT_EQUAL(bottom.liquids?.get_volume(), 50, "The middle tile spent water from the current step")
	TEST_ASSERT_EQUAL(lower.liquids.get_volume(), 110, "The middle tile missed its simultaneous inflow or fall")
	TEST_ASSERT(upper.liquids.flow_falling && lower.liquids.flow_falling, "Incoming water cleared the outgoing waterfall")
	TEST_ASSERT(!bottom.liquids.flow_falling, "The bottom deck mistook an inflow for a fall")
	var/list/top_sample = upper.liquids.get_reagent_amounts()
	TEST_ASSERT_NULL(top_sample[/datum/reagent/blood], "A fall carried dye back up to its source")
	check_inventory(cascade, 220)

/// A welded drain ignores new water. Update its port when the weld breaks, the tile dries or water
/// returns.
/datum/unit_test/liquid_pool/drain/Run()
	var/turf/tile = run_loc_floor_bottom_left
	var/list/tiles = list(tile, get_step(tile, EAST))
	isolate(tiles)
	var/obj/structure/drain/drain = EASY_ALLOCATE()
	TEST_ASSERT_NULL(drain.port, "A dry drain registered a sink")
	drain.set_welded(TRUE)
	tile.add_liquid(/datum/reagent/water, 2, no_react = TRUE)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NULL(drain.port, "A spill activated a welded drain")
	TEST_ASSERT_EQUAL(tile.liquids?.get_volume(), 2, "Water escaped through a welded drain")

	var/outflow = SSliquids.external_out
	drain.set_welded(FALSE)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NULL(tile.liquids, "Unwelding did not drain the existing puddle")
	TEST_ASSERT_NULL(drain.port, "The empty floor kept its sink")
	TEST_ASSERT_EQUAL(SSliquids.external_out - outflow, 2, "The drain counted more than the remaining water")

	var/datum/liquid_group/pool = fill(tiles, list(/datum/reagent/water = 100))
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(pool.get_stock().volume, 192.5, "The refilled drain must charge 7.5 u once, based on its local share")
	TEST_ASSERT_EQUAL(tile.lgroup, pool, "The first drain step broke up a settled pool")

	SSliquids.prepare_flow(tiles)
	drain.set_welded(TRUE)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NULL(drain.port, "Welding left the sink attached")
	TEST_ASSERT_EQUAL(pool.get_stock().volume, 192.5, "Welding did not cancel the reserved outflow")

	drain.set_welded(FALSE)
	var/datum/liquid_port/port = drain.port
	TEST_ASSERT(port in SSliquids.ports, "The wet drain did not register again")
	SSliquids.prepare_flow(tiles)
	qdel(drain)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(!(port in SSliquids.ports), "The deleted drain left a registered port")
	TEST_ASSERT_EQUAL(SSliquids.external_out - outflow, 9.5, "A cancelled drain was charged")
	check_inventory(tiles, 192.5)

/// A finite source must wake a dry tile, supply its last partial dose and stop.
/datum/unit_test/liquid_pool/source/Run()
	var/turf/tile = run_loc_floor_bottom_left
	var/list/tiles = list(tile)
	isolate(tiles)
	var/inflow = SSliquids.external_in
	var/blood_color = rgb(0, 255, 170)
	var/list/fractions = list(/datum/reagent/water = 0.75, /datum/reagent/blood = 0.25)
	var/datum/liquid_port/source = allocate(__IMPLIED_TYPE__, tile, 20, fractions, 28, 320, blood_color)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(tile.liquids?.get_volume(), 20, "A dry source missed or repeated its first dose")
	TEST_ASSERT_EQUAL(source.remaining, 8, "The source did not pay for the first dose")
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(tile.liquids.get_volume(), 28, "The last dose exceeded or missed the remaining supply")
	TEST_ASSERT_EQUAL(source.remaining, 0, "The finite source did not empty")
	TEST_ASSERT(!(source in SSliquids.ports), "An empty source stayed active")
	var/list/amounts = tile.liquids.get_reagent_amounts()
	TEST_ASSERT_EQUAL(amounts[/datum/reagent/blood], 7, "The source changed its blood fraction")
	TEST_ASSERT_EQUAL(tile.liquids.get_blood_color(), blood_color, "The source lost its blood colour")
	TEST_ASSERT_EQUAL(tile.liquids.get_temperature(), 320, "The source lost its temperature")
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_EQUAL(SSliquids.external_in - inflow, 28, "The counted inflow differed from the finite supply")
	check_inventory(tiles, 28)

/// T8. The source has room for 5 u below the ceiling. This offer and a fall of 60 u compete for 30 u.
/datum/unit_test/liquid_pool/source_fall/Run()
	var/list/tiles = linked_room(FALSE)
	TEST_ASSERT_NOTNULL(tiles, "Could not link the two decks")
	var/turf/lower = tiles[1]
	var/turf/upper = tiles[2]
	for(var/turf/side as anything in tiles.Copy(3))
		side.blocks_air = TRUE
	tiles.Cut(3)
	lower.immediate_calculate_adjacent_turfs()
	for(var/reversed in list(FALSE, TRUE))
		if(reversed)
			reverse_range(tiles)
		for(var/turf/tile as anything in tiles)
			tile.add_liquid(/datum/reagent/water, tile == lower ? 495 : 120, no_react = TRUE)
		var/datum/liquid_port/source = allocate(__IMPLIED_TYPE__, lower, 20, list(/datum/reagent/blood = 1), 20)
		SSliquids.run_cycle_now(tiles)
		var/list/amounts = lower.liquids.get_reagent_amounts()
		TEST_ASSERT(abs(amounts[/datum/reagent/blood] - 30 / 13) < 0.001, "The source bypassed receiver scaling (reversed [reversed])")
		TEST_ASSERT(abs(20 - source.remaining - 30 / 13) < 0.001, "The source paid for rejected liquid (reversed [reversed])")
		TEST_ASSERT(abs(120 - upper.liquids.get_volume() - 360 / 13) < 0.001, "The fall lost its share of the space (reversed [reversed])")
		TEST_ASSERT(abs(lower.liquids.get_volume() - 525) < 0.001, "The two inflows missed the shared capacity")
		check_inventory(tiles, 615 + 30 / 13)
		var/remaining = source.remaining
		SSliquids.run_cycle_now(tiles)
		TEST_ASSERT_EQUAL(source.remaining, remaining, "A full tile kept drawing from the source")
		qdel(source)
		clear_liquid_test_tiles(tiles)

/// The pump reports only the dose that fits. A floor reaction cannot change that dose.
/datum/unit_test/liquid_pool/pump_flow/Run()
	var/turf/first = run_loc_floor_bottom_left
	var/turf/second = get_step(first, EAST)
	var/list/tiles = list(first, second)
	isolate(tiles)
	var/datum/liquid_group/pool = fill(tiles, list(/datum/reagent/water = 100))
	var/obj/structure/liquid_pump/portable = EASY_ALLOCATE()
	portable.reagents.maximum_volume = 10
	portable.process()
	TEST_ASSERT_EQUAL(portable.reagents.total_volume, 10, "The portable pump did not fill its tank")
	TEST_ASSERT_EQUAL(pool.openings?[first], -10, "The portable pump should count only the sample that fit in its tank")
	portable.spewing_mode = TRUE
	portable.process()
	TEST_ASSERT_EQUAL(portable.reagents.total_volume, 0, "The portable pump did not return its sample")
	TEST_ASSERT_EQUAL(pool.openings?[first] || 0, 0, "Equal intake and discharge left a net flow")
	check_inventory(tiles, 200)

	var/obj/machinery/plumbing/floor_pump/input/intake = EASY_ALLOCATE()
	intake.reagents.maximum_volume = 10
	intake.pump_turf(first, 1, 1)
	TEST_ASSERT_EQUAL(intake.reagents.total_volume, 10, "The floor pump did not fill its buffer")
	TEST_ASSERT_EQUAL(pool.openings?[first], -10, "The floor pump counted more than it took")
	var/obj/machinery/plumbing/floor_pump/output/outlet = allocate(__IMPLIED_TYPE__, second)
	outlet.reagents.add_reagent(/datum/reagent/consumable/flour, 15)
	outlet.pump_turf(second, 1, 1)
	TEST_ASSERT_EQUAL(pool.openings?[second], 15, "The outlet should report all the flour delivered before it reacted")
	TEST_ASSERT_NOTNULL(locate(/obj/item/food/dough) in second, "The flour did not react with 10 u of water")
	SSliquids.run_cycle_now(tiles)
	check_inventory(tiles, 180)

/// The sink becomes active at ankle depth on step four. The weak inlet stays in the pool.
/datum/unit_test/liquid_pool/funnel/Run()
	var/list/tiles = block(run_loc_floor_bottom_left, run_loc_floor_top_right)
	var/turf/center = get_step(get_step(run_loc_floor_bottom_left, NORTHEAST), NORTHEAST)
	var/turf/corner = run_loc_floor_top_right
	var/datum/liquid_group/pool = fill(tiles, list(/datum/reagent/water = 81))
	allocate(/datum/liquid_port, center, -9)
	allocate(/datum/liquid_port, corner, 2, list(/datum/reagent/water = 1))
	// A loss of 7 u per step across 25 tiles leaves 80.16 u per tile. The next step reduces this to 79.88
	// u.
	for(var/iteration in 1 to (LIQUID_FUNNEL_INTERVAL - 1))
		SSliquids.run_cycle_now(tiles)
		TEST_ASSERT(!SSliquids.active_turfs[corner], "An unchanged tint woke the far corner while the water receded")
		TEST_ASSERT(abs(corner.liquids.get_volume() - (81 - iteration * 7 / 25)) < 0.001, "A skipped repaint hid the actual level")
	TEST_ASSERT_EQUAL(center.lgroup, pool, "The sink left the pool before the sampling interval ended")
	TEST_ASSERT_EQUAL(center.liquids.liquid_state, LIQUID_STATE_ANKLES, "The sink crossed ankle depth too soon")
	TEST_ASSERT_EQUAL(corner.liquids.liquid_state, LIQUID_STATE_ANKLES, "The far side crossed ankle depth too soon")
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT_NULL(center.lgroup, "The sink never became a moving front")
	TEST_ASSERT_EQUAL(corner.lgroup, pool, "A weak inlet woke the far side of the room")
	TEST_ASSERT_EQUAL(center.liquids.liquid_state, LIQUID_STATE_PUDDLE, "The new front missed the waterline change on the erosion step")
	TEST_ASSERT_EQUAL(corner.liquids.liquid_state, LIQUID_STATE_PUDDLE, "The settled tiles missed the waterline change")
	var/remaining = length(tiles) * 81 - 7 * LIQUID_FUNNEL_INTERVAL
	check_inventory(tiles, remaining)
	SSliquids.run_cycle_now(tiles)
	TEST_ASSERT(center.liquids.get_volume() < corner.liquids.get_volume(), "The entire pool still drained as one flat surface")
	check_inventory(tiles, remaining - 7)

/// A strong drain wakes four adjacent tiles. Pause after one item. A door closure or a replacement must
/// cancel obsolete work on this ring.
/datum/unit_test/liquid_pool/funnel_budget/Run()
	var/turf/center = get_step(run_loc_floor_bottom_left, NORTHEAST)
	var/list/tiles = list(center)
	for(var/direction in GLOB.cardinals)
		tiles += get_step(center, direction)
	isolate(tiles)
	fill(tiles, list(/datum/reagent/water = 100))
	allocate(/datum/liquid_port, center, -20)
	for(var/iteration in 1 to (LIQUID_FUNNEL_INTERVAL - 1))
		SSliquids.run_cycle_now(tiles)
	var/datum/liquid_flow_step/flow = new(tiles)
	for(var/iteration in 1 to 64)
		flow.advance_batch(0)
		if(!center.lgroup)
			break
	TEST_ASSERT_EQUAL(length(flow.funnel?.ring), 4, "The drain did not reach all four sides")
	var/turf/first = flow.funnel.ring[1]
	var/turf/closed = flow.funnel.ring[2]
	var/turf/replaced = flow.funnel.ring[3]
	var/turf/last = flow.funnel.ring[4]
	TEST_ASSERT(!flow.advance_batch(0), "One visit consumed the entire ring")
	TEST_ASSERT_NULL(first.lgroup, "The first arm stayed settled")
	TEST_ASSERT_NOTNULL(closed.lgroup, "The next arm exceeded the budget")
	var/obj/machinery/door/window/door = allocate(__IMPLIED_TYPE__, center, get_dir(center, closed))
	door.set_density(TRUE)
	center.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(!center.atmos_adjacent_turfs?[closed], "The door did not close the queued side")
	qdel(replaced.liquids, TRUE)
	fill(list(replaced), list(/datum/reagent/water = 84))
	TEST_ASSERT(!flow.advance_batch(2 * LIQUID_FRONT_COST_MS), "The remaining arm did not wait for its turn")
	TEST_ASSERT_EQUAL(flow.funnel.index, 4, "Invalidated arms did not spend their visits")
	TEST_ASSERT_NOTNULL(closed.lgroup, "The paused ring crossed a closed door")
	TEST_ASSERT_NOTNULL(replaced.lgroup, "The paused ring detached a replacement effect")
	qdel(center.liquids, TRUE)
	fill(list(center), list(/datum/reagent/water = 84))
	flow.advance_batch(0)
	TEST_ASSERT_NOTNULL(last.lgroup, "The last arm followed a replaced source")
	check_inventory(tiles, 420)

/// A flow of 9 u/s reaches four tiles along a corridor. The far corner of a room stays still at that
/// rate.
/datum/unit_test/liquid_pool/corridor/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/beyond = get_step(start, EAST)
	var/turf/last = locate(run_loc_floor_top_right.x, start.y, start.z)
	var/list/tiles = block(start, last)
	isolate(tiles)
	var/obj/machinery/door/window/door = allocate(__IMPLIED_TYPE__, start, EAST)
	door.set_density(FALSE)
	start.immediate_calculate_adjacent_turfs()
	TEST_ASSERT(beyond.atmos_adjacent_turfs?[start], "The corridor did not open")
	for(var/interrupted in list(FALSE, TRUE))
		var/datum/liquid_group/pool = fill(tiles, list(/datum/reagent/water = 100))
		var/datum/liquid_funnel/funnel = allocate(__IMPLIED_TYPE__, start, 9)
		TEST_ASSERT(!funnel.advance_ring(), "The funnel did not queue the next tile")
		TEST_ASSERT_NULL(start.lgroup, "The opening stayed settled")
		if(interrupted)
			door.set_density(TRUE)
			start.immediate_calculate_adjacent_turfs()
			TEST_ASSERT(!beyond.atmos_adjacent_turfs?[start], "The windoor did not block the queued edge")
		for(var/iteration in 2 to length(tiles))
			if(funnel.advance_ring())
				break
		for(var/turf/tile as anything in block(beyond, last))
			if(interrupted)
				TEST_ASSERT_EQUAL(tile.lgroup, pool, "The paused funnel crossed the closed windoor")
			else
				TEST_ASSERT(SSliquids.fronts[tile.liquids], "The open corridor stayed settled at [AREACOORD(tile)]")
		check_inventory(tiles, 100 * length(tiles))
		clear_liquid_test_tiles(tiles)
