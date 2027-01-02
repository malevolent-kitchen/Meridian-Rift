#ifdef DOGMOS_IN_PROCESS
GLOBAL_DATUM_INIT(gas_data, /datum/gas_data, new)

/// The engine reads gas properties from one instance of each registered gas.
/datum/gas_data
	/// Gas type path -> gas datum instance. Dogmos iterates the values of this list.
	var/list/datums = list()
	/// Gas overlays indexed by ID and visible state.
	var/list/overlays = list()

/datum/gas_data/New()
	. = ..()
	for(var/datum/gas/gas_path as anything in subtypesof(/datum/gas))
		datums[gas_path] = new gas_path

/** Flattens DM's reaction groups into Dogmos' unique, reverse-ordered priorities.
 * Arguments:
 * * priority_reactions - the grouped reaction table from init_gas_reactions().
 */
/proc/init_dogmos_reactions(list/priority_reactions)
	var/list/by_group = list(list(), list(), list(), list())
	for(var/gas_id in priority_reactions)
		var/list/reaction_set = priority_reactions[gas_id]
		if(!reaction_set)
			continue
		for(var/group in 1 to length(reaction_set))
			by_group[group] += reaction_set[group]

	var/list/flattened = list()
	for(var/group in 1 to length(by_group))
		flattened += by_group[group]

	for(var/i in 1 to length(flattened))
		flattened[i] = new /datum/dogmos_reaction(flattened[i], length(flattened) - i + 1)

	return flattened

/**
 * Converts a reaction's requirements list into the keys Dogmos expects.
 *
 * Gas type paths become gas id strings, and "MIN_TEMP" becomes "TEMP". Everything else, including
 * "MAX_TEMP", passes through untouched.
 *
 * Arguments:
 * * requirements - a /datum/gas_reaction requirements list.
 */
/proc/translate_reaction_requirements(list/requirements)
	if(!length(requirements))
		return null

	var/list/meta_gas_id = GLOB.meta_gas_info[META_GAS_ID]
	var/list/translated = list()
	for(var/requirement, value in requirements)
		if(ispath(requirement))
			var/gas_id = meta_gas_id[requirement]
			if(!gas_id)
				CRASH("Reaction requirement [requirement] has no registered gas id.")
			translated[gas_id] = value
			continue
		if(requirement == "MIN_TEMP")
			translated["TEMP"] = value
			continue
		translated[requirement] = value

	return translated

/** Allows startup configuration to exclude a reaction entirely. */
/datum/gas_reaction/proc/dogmos_registration_enabled()
	return TRUE

/// The native registry reads id, priority and min_requirements and calls react by name.
/datum/dogmos_reaction
	var/datum/gas_reaction/standard/reaction
	var/id
	var/priority
	var/list/min_requirements

/datum/dogmos_reaction/New(datum/gas_reaction/standard/reaction, priority)
	src.reaction = reaction
	id = reaction.id
	src.priority = priority
	min_requirements = translate_reaction_requirements(reaction.requirements)

/// Dogmos selects candidates once. Like stock, keep the original temperature test
/// but check remaining gas if an earlier reaction has already changed the mixture.
/datum/dogmos_reaction/proc/react(datum/gas_mixture/air, datum/holder)
	if(length(air.reaction_results))
		for(var/gas, minimum in reaction.requirements)
			if(ispath(gas) && air.get_moles(gas) < minimum)
				return NO_REACTION
	return reaction.react(air, holder)

/proc/dogmos_aphelion_plasmafire_finish(datum/gas_mixture/air, datum/holder, fire_amount, temperature)
	air.reaction_results[/datum/gas_reaction/standard/plasmafire] = fire_amount
	var/turf/open/location = holder
	if(istype(location) && temperature > FIRE_MINIMUM_TEMPERATURE_TO_EXIST)
		location.hotspot_expose(temperature, CELL_VOLUME)

/proc/dogmos_aphelion_h2fire_finish(datum/gas_mixture/air, datum/holder, burned_fuel, temperature)
	air.reaction_results[/datum/gas_reaction/standard/h2fire] = burned_fuel
	var/turf/open/location = holder
	if(istype(location) && temperature > FIRE_MINIMUM_TEMPERATURE_TO_EXIST)
		location.hotspot_expose(temperature, CELL_VOLUME)

/proc/dogmos_aphelion_tritfire_finish(datum/gas_mixture/air, datum/holder, burned_fuel, energy_released, volume, temperature)
	air.reaction_results[/datum/gas_reaction/standard/tritfire] = burned_fuel
	var/turf/open/location
	if(istype(holder, /datum/pipeline))
		var/datum/pipeline/pipenet = holder
		location = pick(pipenet.members)
	else if(isatom(holder))
		location = holder

	if(location && burned_fuel > TRITIUM_RADIATION_MINIMUM_MOLES && energy_released > TRITIUM_RADIATION_RELEASE_THRESHOLD * (volume / CELL_VOLUME) ** ATMOS_RADIATION_VOLUME_EXP && prob(10))
		radiation_pulse(location, max_range = min(sqrt(burned_fuel) / TRITIUM_RADIATION_RANGE_DIVISOR, GAS_REACTION_MAXIMUM_RADIATION_PULSE_RANGE), threshold = TRITIUM_RADIATION_THRESHOLD)

	if(istype(location) && temperature > FIRE_MINIMUM_TEMPERATURE_TO_EXIST)
		location.hotspot_expose(temperature, CELL_VOLUME)

/proc/dogmos_aphelion_freonfire_finish(datum/gas_mixture/air, datum/holder, fire_amount, original_temperature, temperature)
	air.reaction_results[/datum/gas_reaction/standard/freonfire] = fire_amount
	if(original_temperature < HOT_ICE_FORMATION_MAXIMUM_TEMPERATURE && original_temperature > HOT_ICE_FORMATION_MINIMUM_TEMPERATURE && prob(HOT_ICE_FORMATION_PROB) && isturf(holder))
		new /obj/item/stack/sheet/hot_ice(holder)
	var/turf/open/location = holder
	if(istype(location) && temperature < FREON_MAXIMUM_BURN_TEMPERATURE)
		location.hotspot_expose(temperature, CELL_VOLUME)

/** Refreshes an exhausted effect only after its turf's current reaction produced fire.
 * Ordinary hotspot_expose calls intentionally leave an existing hotspot alone.
 * Without this handoff, process() deletes a zero-volume effect from the previous
 * cycle even when diffusion has replenished the turf and combustion has resumed.
 * This reads actual reaction output; it does not react a second sample or add fuel.
 */
/obj/effect/hotspot/proc/refresh_exhausted_fire(datum/gas_mixture/reacted_air)
	if(volume > 1)
		return
	var/current_fire_volume = 0
	for(var/reaction in SSair.hotspot_reactions)
		current_fire_volume += reacted_air.reaction_results[reaction] * FIRE_GROWTH_RATE
	if(current_fire_volume <= 1)
		return
	volume = current_fire_volume
	temperature = reacted_air.return_temperature()

/datum/hot_group
	/// Largest group recorded before merging or extinguishing.
	var/peak_size = 0
#endif
