/datum/unit_test/spacevine_carbon_recycling
	normal_floor_required = TRUE

/datum/unit_test/spacevine_carbon_recycling/Run()
	var/obj/structure/spacevine/vine = allocate(/obj/structure/spacevine)
	var/datum/spacevine_mutation/carbon_recycling/recycling = allocate(/datum/spacevine_mutation/carbon_recycling)
	var/datum/gas_mixture/air = run_loc_floor_bottom_left.return_air()
	var/initial_co2 = GAS_MUTATION_REMOVAL_MULTIPLIER + 0.25
	air.copy_from(SSair.parse_gas_string("co2=[initial_co2];n2=5;TEMP=280"))

	recycling.process_mutation(vine)
	TEST_ASSERT_EQUAL(length(air.moles), 2, "A new vine should not release gas before it grows.")

	vine.growth_stage = 1
	recycling.process_mutation(vine)
	TEST_ASSERT_EQUAL(air.moles[/datum/gas/oxygen], GAS_MUTATION_REMOVAL_MULTIPLIER, "The vine should release oxygen.")
	TEST_ASSERT_EQUAL(air.moles_archive[/datum/gas/oxygen], GAS_MUTATION_REMOVAL_MULTIPLIER, "New oxygen should be available for air sharing.")
	TEST_ASSERT(air.temperature > 280 && air.temperature < 296, "The released oxygen should mix with the room air.")
	TEST_ASSERT_EQUAL(air.moles[/datum/gas/carbon_dioxide], 0.25, "The vine should leave excess CO2 in the air.")
	TEST_ASSERT_EQUAL(air.moles[/datum/gas/nitrogen], 5, "The vine should leave nitrogen alone.")
	TEST_ASSERT_EQUAL(length(air.moles), 3, "The vine added an unknown gas.")

	recycling.process_mutation(vine)
	TEST_ASSERT_EQUAL(air.moles[/datum/gas/oxygen], initial_co2, "The vine should only replace the remaining CO2.")
	TEST_ASSERT_NULL(air.moles[/datum/gas/carbon_dioxide], "The vine should use up the last of the CO2.")
	recycling.process_mutation(vine)
	TEST_ASSERT_EQUAL(air.total_moles(), initial_co2 + 5, "Recycling must conserve gas even after the CO2 runs out.")

/datum/unit_test/unknown_gas_id/Run()
	var/gas_string = "o2=2;unknown=9;n2=3;TEMP=310"
	var/datum/gas_mixture/mix = SSair.parse_gas_string(gas_string)
	TEST_ASSERT_EQUAL(length(mix.moles), 2, "An unknown gas ID created an extra gas.")
	TEST_ASSERT_EQUAL(mix.moles[/datum/gas/oxygen], 2, "The parser lost oxygen.")
	TEST_ASSERT_EQUAL(mix.moles[/datum/gas/nitrogen], 3, "The parser lost nitrogen.")
	TEST_ASSERT_EQUAL(mix.temperature, 310, "The parser lost the temperature.")
	mix.moles.Cut()
	mix = SSair.parse_gas_string(gas_string)
	TEST_ASSERT_EQUAL(mix.total_moles(), 5, "The cached mixture should contain only valid gases.")

	var/datum/gas_mixture/immutable/planetary/planet = new
	planet.parse_string_immutable(gas_string)
	planet.garbage_collect()
	TEST_ASSERT_EQUAL(length(planet.moles), 2, "An unknown gas ID survived a planetary reset.")
	TEST_ASSERT_EQUAL(planet.total_moles(), 5, "The planet has the wrong number of moles.")
	TEST_ASSERT_EQUAL(planet.temperature, 310, "The planet lost its temperature.")
