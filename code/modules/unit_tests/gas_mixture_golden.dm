/// The same ordinary caller must work in both atmos builds.
/datum/unit_test/gas_mixture_caller/Run()
	var/datum/gas_mixture/sample = allocate(/datum/gas_mixture)
	sample.volume = 100
	sample.temperature = 300
	sample.temperature += 2
	sample.set_gas(/datum/gas/oxygen, 4)
	sample.moles[/datum/gas/oxygen] += 3
	TEST_ASSERT_EQUAL(sample.volume, 100, "The volume write was lost.")
	TEST_ASSERT_EQUAL(sample.temperature, 302, "The temperature change was lost.")
	TEST_ASSERT_EQUAL(sample.moles[/datum/gas/oxygen], 7, "The oxygen change was lost.")
	var/datum/gas_mixture/output = allocate(/datum/gas_mixture)
	TEST_ASSERT(!sample.pump_gas_to(output, ONE_ATMOSPHERE, /datum/gas/carbon_dioxide), "The pump transferred an absent gas.")
	TEST_ASSERT_EQUAL(output.total_moles(), 0, "A selective pump transferred other gases.")

/// Read a real member declared in another file. Both key and value must survive conversion.
/datum/unit_test/gas_mixture_member/Run()
	var/obj/item/tank/tank = allocate(/obj/item/tank)
	tank.air_contents.assert_gas(/datum/gas/oxygen)
	tank.air_contents.moles[/datum/gas/oxygen] = 7
	tank.air_contents.temperature = max(
		tank.air_contents.temperature,
		350)
	var/oxygen
	for(var/gas_id, amount in tank.air_contents.moles)
		if(gas_id == /datum/gas/oxygen)
			oxygen = amount
	TEST_ASSERT_EQUAL(oxygen, 7, "The loop lost the oxygen amount.")
	TEST_ASSERT(tank.air_contents.return_temperature() >= 350, "The tank lost its temperature change.")

/// Builds a standard-atmosphere mixture: O2 + N2 at T20C in one cell's worth of volume.
/datum/unit_test/proc/allocate_standard_mix()
	var/datum/gas_mixture/mix = allocate(/datum/gas_mixture)
	mix.volume = CELL_VOLUME
	mix.set_gas(/datum/gas/oxygen, MOLES_O2STANDARD)
	mix.set_gas(/datum/gas/nitrogen, MOLES_N2STANDARD)
	mix.set_temperature(T20C)
	return mix

/// Pressure, heat capacity and thermal energy follow from the gas laws and the gas metadata.
/datum/unit_test/gas_mixture_golden_state

/datum/unit_test/gas_mixture_golden_state/Run()
	var/datum/gas_mixture/mix = allocate_standard_mix()

	TEST_ASSERT_EQUAL(round(mix.total_moles(), 0.01), round(MOLES_CELLSTANDARD, 0.01), "A standard mix should hold exactly MOLES_CELLSTANDARD")

	// PV = nRT, the definition return_pressure() implements.
	var/expected_pressure = MOLES_CELLSTANDARD * R_IDEAL_GAS_EQUATION * T20C / CELL_VOLUME
	TEST_ASSERT_EQUAL(round(mix.return_pressure(), 0.01), round(expected_pressure, 0.01), "A standard mix at T20C should sit at one atmosphere")

	// Heat capacity is the mole-weighted sum of each gas's specific heat.
	var/list/specific_heats = GLOB.meta_gas_info[META_GAS_SPECIFIC_HEAT]
	var/expected_capacity = MOLES_O2STANDARD * specific_heats[/datum/gas/oxygen] + MOLES_N2STANDARD * specific_heats[/datum/gas/nitrogen]
	TEST_ASSERT_EQUAL(round(mix.heat_capacity(), 0.01), round(expected_capacity, 0.01), "Heat capacity should be the mole-weighted sum of specific heats")

	TEST_ASSERT_EQUAL(round(mix.thermal_energy(), 0.01), round(expected_capacity * T20C, 0.01), "Thermal energy should be heat capacity times temperature")

	// The turf subtype floors heat capacity for vacuums; the base type does not.
	var/datum/gas_mixture/turf/empty_turf_mix = allocate(/datum/gas_mixture/turf)
	TEST_ASSERT_EQUAL(empty_turf_mix.heat_capacity(), HEAT_CAPACITY_VACUUM, "An empty turf mixture should floor at HEAT_CAPACITY_VACUUM")

	var/datum/gas_mixture/empty_mix = allocate(/datum/gas_mixture)
	TEST_ASSERT_EQUAL(empty_mix.heat_capacity(), 0, "An empty non-turf mixture should have no heat capacity")

#ifdef DOGMOS_IN_PROCESS
	var/list/gas_ids = mix.__get_gases()
	var/list/gas_paths = mix.get_gases()
	TEST_ASSERT_EQUAL(length(gas_paths), 2, "Standard air should enumerate exactly two gas typepaths")
	TEST_ASSERT(/datum/gas/oxygen in gas_paths, "Gas enumeration must include oxygen")
	TEST_ASSERT(/datum/gas/nitrogen in gas_paths, "Gas enumeration must include nitrogen")
	for(var/index in 1 to length(gas_ids))
		TEST_ASSERT(istext(gas_ids[index]), "A separate raw enumeration must retain string identifiers")
		TEST_ASSERT_EQUAL(gas_string_id(gas_paths[index]), gas_ids[index], "Gas typepath conversion must preserve native order")
	gas_paths.Cut()
	TEST_ASSERT_EQUAL(length(mix.get_gases()), 2, "Mutating a returned list must not change later enumerations")
	TEST_ASSERT_EQUAL(length(empty_mix.get_gases()), 0, "Vacuum must enumerate an empty list")
	// Meridian gases have no legacy burnability metadata; exercise both exported queries and their argument fallback.
	for(var/immutable in list(FALSE, TRUE))
		if(immutable)
			mix.mark_immutable()
		TEST_ASSERT_EQUAL(mix.get_fuel_amount(), 0, "An omitted fuel-query temperature should use current state")
		TEST_ASSERT_EQUAL(mix.get_oxidation_power(), 0, "An omitted oxidizer-query temperature should use current state")
		for(var/temperature in list(null, "not a temperature", -1, 1000))
			TEST_ASSERT_EQUAL(mix.get_fuel_amount(temperature), 0, "A hypothetical fuel query should accept the existing argument contract")
			TEST_ASSERT_EQUAL(mix.get_oxidation_power(temperature), 0, "A hypothetical oxidizer query should accept the existing argument contract")
		TEST_ASSERT_EQUAL(mix.return_temperature(), T20C, "Burnability queries must not change stored temperature")
		TEST_ASSERT_EQUAL(round(mix.total_moles(), 0.01), round(MOLES_CELLSTANDARD, 0.01), "Burnability queries must not change stored moles")
		TEST_ASSERT_EQUAL(mix.is_immutable(), immutable, "Burnability queries must not change immutability")
#endif

/// merge() conserves both matter and energy.
/datum/unit_test/gas_mixture_golden_merge

/datum/unit_test/gas_mixture_golden_merge/Run()
	var/datum/gas_mixture/receiver = allocate_standard_mix()
	var/datum/gas_mixture/source = allocate(/datum/gas_mixture)
	source.volume = CELL_VOLUME
	source.set_gas(/datum/gas/plasma, 50)
	source.set_temperature(1000)

	var/before = receiver.total_moles() + source.total_moles()
	var/energy = receiver.thermal_energy() + source.thermal_energy()
	var/moles = source.total_moles()

	TEST_ASSERT(receiver.merge(source), "merge() should report success when given a mixture")

	TEST_ASSERT_EQUAL(round(receiver.total_moles(), 0.01), round(before, 0.01), "merge() should conserve total moles")
	TEST_ASSERT_EQUAL(round(receiver.thermal_energy(), 0.01), round(energy, 0.01), "merge() should conserve thermal energy")
	TEST_ASSERT_EQUAL(round(receiver.moles[/datum/gas/plasma], 0.01), 50, "merge() should transfer the giver's plasma")
	TEST_ASSERT_EQUAL(round(source.total_moles(), 0.01), round(moles, 0.01), "merge() must not modify the giver")

	TEST_ASSERT(!receiver.merge(null), "merge(null) should report failure rather than runtime")

/// remove() and remove_ratio() split a mixture without creating or destroying matter.
/datum/unit_test/gas_mixture_golden_remove

/datum/unit_test/gas_mixture_golden_remove/Run()
	var/datum/gas_mixture/source = allocate_standard_mix()
	var/before = source.total_moles()

	var/datum/gas_mixture/removed = source.remove(10)
	TEST_ASSERT_NOTNULL(removed, "remove() should return a mixture when there is gas to take")
	TEST_ASSERT_EQUAL(round(removed.total_moles(), 0.01), 10, "remove(10) should take exactly 10 moles")
	TEST_ASSERT_EQUAL(round(source.total_moles() + removed.total_moles(), 0.01), round(before, 0.01), "remove() should conserve total moles")
	TEST_ASSERT_EQUAL(round(removed.return_temperature(), 0.01), round(source.return_temperature(), 0.01), "Removed gas should keep the source temperature")

	// Ratios split proportionally, and the removed portion is a genuinely separate mixture.
	var/datum/gas_mixture/half = source.remove_ratio(0.5)
	TEST_ASSERT_EQUAL(round(half.total_moles(), 0.01), round(source.total_moles(), 0.01), "remove_ratio(0.5) should split the mixture evenly")

	// Over-removal clamps rather than going negative.
	var/datum/gas_mixture/result = source.remove(1e9)
	TEST_ASSERT_EQUAL(round(source.total_moles(), 0.01), 0, "Removing more than exists should empty the mixture")
	TEST_ASSERT(result.total_moles() > 0, "Over-removal should still return the gas that was there")

	// The two zero cases differ in shape, and callers depend on that difference.
	var/datum/gas_mixture/empty = allocate(/datum/gas_mixture)
	TEST_ASSERT_NULL(empty.remove(1), "An empty tank cannot supply gas.")
	TEST_ASSERT_NULL(empty.remove(0), "remove(0) returns null")
	TEST_ASSERT_NOTNULL(empty.remove_ratio(0), "remove_ratio(0) returns an empty mixture, not null")

/// copy_from() and equalize-style operations reproduce state faithfully.
/datum/unit_test/gas_mixture_golden_copy

/datum/unit_test/gas_mixture_golden_copy/Run()
	var/datum/gas_mixture/source = allocate_standard_mix()
	var/datum/gas_mixture/target = allocate(/datum/gas_mixture)
	target.volume = CELL_VOLUME

	target.copy_from(source)
	TEST_ASSERT_EQUAL(round(target.total_moles(), 0.01), round(source.total_moles(), 0.01), "copy_from() should reproduce the mole count")
	TEST_ASSERT_EQUAL(round(target.return_temperature(), 0.01), round(source.return_temperature(), 0.01), "copy_from() should reproduce the temperature")
	TEST_ASSERT_EQUAL(round(target.return_pressure(), 0.01), round(source.return_pressure(), 0.01), "An equal-volume copy should read the same pressure")

	// A copy is independent of its source.
	target.adjust_gas(/datum/gas/oxygen, 100)
	TEST_ASSERT(target.total_moles() > source.total_moles(), "Modifying a copy must not affect the original")

#ifdef DOGMOS_IN_PROCESS
	var/list/members = list(source, target)
	var/list/neighbors = list(target)
	var/before = refcount(source)
	var/refs = refcount(target)
	for(var/iteration in 1 to 20)
		dogmos_reconcile_pipeline_mixtures(members)
		source.__settlement_batch(neighbors)
	TEST_ASSERT_EQUAL(refcount(source), before, "Native batch operations retained the source mixture.")
	TEST_ASSERT_EQUAL(refcount(target), refs, "Native batch operations retained a member mixture.")

/** Pipeline reconciliation conserves gas and energy across distinct mixtures, including vacuum. */
/datum/unit_test/gas_mixture_golden_pipeline

/datum/unit_test/gas_mixture_golden_pipeline/Run()
	var/datum/gas_mixture/first = allocate(/datum/gas_mixture)
	var/datum/gas_mixture/second = allocate(/datum/gas_mixture)
	var/datum/gas_mixture/empty = allocate(/datum/gas_mixture)
	first.set_volume(100)
	second.set_volume(300)
	empty.set_volume(400)
	first.set_temperature(300)
	second.set_temperature(600)
	first.set_moles(/datum/gas/oxygen, 4)
	second.set_moles(/datum/gas/nitrogen, 12)
	var/expected_energy = first.thermal_energy() + second.thermal_energy()
	var/expected_temperature = expected_energy / (first.heat_capacity() + second.heat_capacity())
	var/list/datum/gas_mixture/mixtures = list(first, second, empty)

	// A repeated reference must not count its gas or volume a second time.
	dogmos_reconcile_pipeline_mixtures(list(first, second, empty, first))
	TEST_ASSERT_EQUAL(first.return_volume(), 100, "Pipeline reconciliation should preserve the first mixture's volume")
	TEST_ASSERT_EQUAL(second.return_volume(), 300, "Pipeline reconciliation should preserve the second mixture's volume")
	TEST_ASSERT_EQUAL(empty.return_volume(), 400, "Pipeline reconciliation should preserve the vacuum member's volume")
	for(var/datum/gas_mixture/mixture as anything in mixtures)
		var/fraction = mixture.return_volume() / 800
		TEST_ASSERT_EQUAL(round(mixture.get_moles(/datum/gas/oxygen), 0.01), 4 * fraction, "Pipeline oxygen should follow each mixture's volume fraction")
		TEST_ASSERT_EQUAL(round(mixture.get_moles(/datum/gas/nitrogen), 0.01), 12 * fraction, "Pipeline nitrogen should follow each mixture's volume fraction")
		TEST_ASSERT_EQUAL(round(mixture.return_temperature(), 0.01), round(expected_temperature, 0.01), "Pipeline members should reach the energy-weighted temperature")
	TEST_ASSERT_EQUAL(round(first.thermal_energy() + second.thermal_energy() + empty.thermal_energy(), 0.01), round(expected_energy, 0.01), "Pipeline reconciliation should conserve total thermal energy")

/// Reaction gating: hypernoblium suppresses reactions outright before any of them run.
/datum/unit_test/gas_mixture_golden_reactions

/datum/unit_test/gas_mixture_golden_reactions/Run()
	var/datum/gas_mixture/inert = allocate_standard_mix()
	TEST_ASSERT_EQUAL(inert.react(null), NO_REACTION, "A standard air mix at room temperature should not react")

	var/datum/gas_mixture/empty_mix = allocate(/datum/gas_mixture)
	TEST_ASSERT_EQUAL(empty_mix.react(null), NO_REACTION, "An empty mixture should not react")

	// Hypernoblium above the oppression threshold stops everything, including reactions that would
	// otherwise fire. This check happens before any reaction is considered.
	var/datum/gas_mixture/oppressed = allocate(/datum/gas_mixture)
	oppressed.set_volume(CELL_VOLUME)
	oppressed.set_moles(/datum/gas/hypernoblium, REACTION_OPPRESSION_THRESHOLD + 1)
	oppressed.set_moles(/datum/gas/plasma, 100)
	oppressed.set_moles(/datum/gas/oxygen, 100)
	oppressed.set_temperature(FIRE_MINIMUM_TEMPERATURE_TO_EXIST + 100)
	TEST_ASSERT_EQUAL(oppressed.react(null), STOP_REACTIONS, "Hypernoblium above the oppression threshold should stop all reactions")
	TEST_ASSERT_EQUAL(oppressed.__react(null), STOP_REACTIONS, "Dogmos' direct reaction hook must enforce Hypernoblium oppression")
#endif

/// Earlier reactions can leave a later reaction without enough gas.
/datum/unit_test/gas_mixture_reaction_requirements/Run()
	var/turf/open/floor = run_loc_floor_bottom_left
	TEST_ASSERT_NULL(floor.GetComponent(/datum/component/wet_floor), "Condensation needs a dry test floor.")
	// Anti-noblium converts up to one mole before condensation runs.
	for(var/vapor in list(MOLES_GAS_VISIBLE, 1 + MOLES_GAS_VISIBLE / 2, 1 + MOLES_GAS_VISIBLE))
		var/datum/gas_mixture/sample = allocate(/datum/gas_mixture)
		sample.set_gas(/datum/gas/antinoblium, ANTINOBLIUM_CONVERSION_DIVISOR)
		sample.set_gas(/datum/gas/water_vapor, vapor)
		sample.set_temperature(210)
		sample.react(floor)
		var/wet = !isnull(floor.GetComponent(/datum/component/wet_floor))
		if(wet)
			floor.ClearWet()
		var/should_condense = vapor >= 1 + MOLES_GAS_VISIBLE
		TEST_ASSERT_EQUAL(sample.reaction_results[/datum/gas_reaction/standard/antinoblium_replication], min(vapor, 1), "Anti-noblium did not consume the expected vapor.")
		TEST_ASSERT_EQUAL(wet, should_condense, "Floor wetness did not match the remaining vapor for [vapor] initial moles.")
		TEST_ASSERT_EQUAL(sample.reaction_results[/datum/gas_reaction/standard/water_vapor], should_condense ? MOLES_GAS_VISIBLE : null, "Condensation spent the wrong amount for [vapor] initial moles.")

	// Converting 98% of each gas leaves 0.005 mol, below every post-formation minimum.
	var/datum/gas_mixture/hot = allocate(/datum/gas_mixture)
	hot.set_gas(/datum/gas/antinoblium, ANTINOBLIUM_CONVERSION_DIVISOR * 0.98)
	for(var/gas in list(/datum/gas/miasma, /datum/gas/nitrous_oxide, /datum/gas/zauker, /datum/gas/nitrogen))
		hot.set_gas(gas, 0.25)
	hot.set_temperature(2000)
	hot.react(null)
	TEST_ASSERT(hot.reaction_results[/datum/gas_reaction/standard/antinoblium_replication] > 0, "Anti-noblium did not consume the hot gases.")
	TEST_ASSERT_EQUAL(length(hot.reaction_results), 1, "Sterilization or decomposition ran below its gas minimum.")

	var/datum/gas_mixture/cold = allocate(/datum/gas_mixture)
	cold.set_gas(/datum/gas/proto_nitrate, 1)
	cold.set_gas(/datum/gas/tritium, MINIMUM_MOLE_COUNT)
	cold.set_gas(/datum/gas/carbon_dioxide, 0.1)
	cold.set_gas(/datum/gas/oxygen, 1)
	cold.set_temperature(260)
	cold.react(null)
	TEST_ASSERT(cold.reaction_results[/datum/gas_reaction/standard/proto_nitrate_tritium_response] > 0, "Proto-nitrate did not consume tritium.")
	TEST_ASSERT_NULL(cold.reaction_results[/datum/gas_reaction/standard/pluox_formation], "Pluoxium formed below the tritium minimum.")

/// Connector deconstruction must release its gas exactly once, including during a network rebuild.
/datum/unit_test/air_connector_deconstruction/Run()
	var/turf/open/site = run_loc_floor_bottom_left
	var/datum/gas_mixture/local_air = site.air
	var/initial_tritium = local_air.moles[/datum/gas/tritium] || 0
	var/obj/machinery/cryo_cell/cell = allocate(/obj/machinery/cryo_cell, site)
	var/obj/machinery/atmospherics/pipe/smart/pipe = allocate(/obj/machinery/atmospherics/pipe/smart, get_step(site, EAST))
	var/obj/machinery/atmospherics/components/unary/port = cell.internal_connector.gas_connector
	port.nodes[1] = pipe
	pipe.nodes[1] = port
	var/datum/gas_mixture/port_air = port.airs[1]
	port_air.set_gas(/datum/gas/tritium, 1)
	cell.deconstruct()
	TEST_ASSERT_EQUAL(local_air.moles[/datum/gas/tritium], initial_tritium + 1, "A disconnected cryo port did not vent into the room.")

	var/obj/machinery/nebula_shielding/radiation/shield = allocate(/obj/machinery/nebula_shielding/radiation, site)
	port_air = shield.tritium_output.gas_connector.airs[1]
	port_air.set_gas(/datum/gas/tritium, 1)
	shield.deconstruct()
	TEST_ASSERT_EQUAL(local_air.moles[/datum/gas/tritium], initial_tritium + 2, "The shield and connector vented the same tritium twice.")
