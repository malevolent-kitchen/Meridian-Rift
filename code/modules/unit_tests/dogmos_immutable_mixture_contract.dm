#ifdef DOGMOS_IN_PROCESS
/**
 * Verifies that Dogmos preserves the inherited immutable gas-mixture contract.
 */

/// A direct immutable mixture is finalized during construction and rejects mutation.
/datum/unit_test/dogmos_immutable_mixture_contract

/datum/unit_test/dogmos_immutable_mixture_contract/Run()
	var/datum/gas_mixture/immutable/immutable_mix = allocate(/datum/gas_mixture/immutable)
	var/original_temperature = immutable_mix.return_temperature()
	var/original_heat_capacity = immutable_mix.heat_capacity()
	var/datum/gas_mixture/giver = allocate(/datum/gas_mixture)
	giver.set_moles(/datum/gas/oxygen, 100)
	giver.set_temperature(T20C)

	TEST_ASSERT(immutable_mix.is_immutable(), "A direct /datum/gas_mixture/immutable must be immutable after New().")
	TEST_ASSERT(!immutable_mix.merge(giver), "An immutable mixture must reject merge().")
	immutable_mix.copy_from(giver)
	immutable_mix.set_moles(/datum/gas/oxygen, 50)
	immutable_mix.set_temperature(T20C)
	immutable_mix.set_min_heat_capacity(100)
	TEST_ASSERT_EQUAL(immutable_mix.react(null), NO_REACTION, "An immutable mixture must reject reactions.")

	TEST_ASSERT_EQUAL(immutable_mix.total_moles(), 0, "An immutable mixture must reject gas writes and copy_from().")
	TEST_ASSERT_EQUAL(immutable_mix.return_temperature(), original_temperature, "An immutable mixture must reject temperature writes.")
	TEST_ASSERT_EQUAL(immutable_mix.heat_capacity(), original_heat_capacity, "An immutable mixture must reject heat-capacity writes.")

	var/datum/gas_mixture/immutable/planetary/temperate = allocate(/datum/gas_mixture/immutable/planetary)
	temperate.parse_string_immutable("o2=2;n2=3")
	TEST_ASSERT_EQUAL(temperate.total_moles(), 5, "A planetary mixture lost its gas when TEMP was omitted.")
	TEST_ASSERT_EQUAL(temperate.return_temperature(), T20C, "Missing TEMP must use the same default as parse_gas_string().")

	var/datum/gas_mixture/immutable/planetary/planet = allocate(/datum/gas_mixture/immutable/planetary)
	planet.parse_string_immutable("o2=20;n2=80;TEMP=260")
	var/datum/gas_mixture/breath = planet.remove(planet.total_moles() * BREATH_PERCENTAGE)
	var/datum/gas_mixture/fraction = planet.remove_ratio(0.25)
	TEST_ASSERT_EQUAL(round(breath.get_moles(/datum/gas/oxygen), 0.0001), round(20 * BREATH_PERCENTAGE, 0.0001), "An icecat breath must sample only the requested fraction of the atmosphere.")
	TEST_ASSERT_EQUAL(fraction.get_moles(/datum/gas/nitrogen), 20, "A fractional sample must retain the source composition.")
	TEST_ASSERT_EQUAL(breath.return_temperature(), 260, "A breath must retain the source temperature.")
	TEST_ASSERT_EQUAL(planet.total_moles(), 100, "Sampling a planet must not drain its atmosphere.")
#endif
