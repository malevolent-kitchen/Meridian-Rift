// Immutable mixtures are read-only after construction. Planetary mixtures defer finalization until
// their mapper string has populated the gas contents.

/datum/gas_mixture/immutable
	var/initial_temperature
	/// Whether construction must wait for a parser to populate the mixture.
	var/defer_immutable_finalization = FALSE

/datum/gas_mixture/immutable/New(volume)
	. = ..()
	if(!isnull(initial_temperature))
		set_temperature(initial_temperature)
	if(!defer_immutable_finalization)
		mark_immutable()

/datum/gas_mixture/immutable/space
	initial_temperature = TCMB

/datum/gas_mixture/immutable/space/heat_capacity()
	return HEAT_CAPACITY_VACUUM

/datum/gas_mixture/immutable/space/remove()
	return new type

/datum/gas_mixture/immutable/space/remove_ratio()
	return new type

/datum/gas_mixture/immutable/planetary
	initial_temperature = T20C
	defer_immutable_finalization = TRUE

/datum/gas_mixture/immutable/planetary/proc/parse_string_immutable(gas_string)
	gas_string = SSair.preprocess_gas_string(gas_string)

	var/list/gas = params2list(gas_string)
	if(gas["TEMP"])
		initial_temperature = text2num(gas["TEMP"])
		gas -= "TEMP"
	for(var/id, value in gas)
		var/path = gas_id2path(id)
		if(path)
			set_moles(path, text2num(value))
	set_temperature(initial_temperature)
	mark_immutable()
