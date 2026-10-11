/datum/atmosphere
	var/gas_string
	var/id

	var/list/base_gases // A list of gases to always have
	var/list/normal_gases // A list of allowed gases:base_amount
	var/list/restricted_gases // A list of allowed gases like normal_gases but each can only be selected a maximum of one time
	var/restricted_chance = 10 // Chance per iteration to take from restricted gases

	var/minimum_pressure
	var/maximum_pressure

	var/minimum_temp
	var/maximum_temp

/datum/atmosphere/New()
	generate_gas_string()

/datum/atmosphere/proc/generate_gas_string()
	var/list/spicy_gas = restricted_gases.Copy()
	var/target_pressure = rand(minimum_pressure, maximum_pressure)
	var/pressure_scalar = target_pressure / maximum_pressure

	if(HAS_TRAIT(SSstation, STATION_TRAIT_UNNATURAL_ATMOSPHERE))
		restricted_chance = restricted_chance + 40

	// First let's set up the gasmix and base gases for this template
	// We make the string from a gasmix in this proc because gases need to calculate their pressure
	var/datum/gas_mixture/gasmix = new
	/* // @mod REMOVAL START - DOGMOS
	gasmix.temperature = rand(minimum_temp, maximum_temp)
	var/list/cached_moles = gasmix.moles
	*/ // @mod REMOVAL END
	gasmix.set_temperature(rand(minimum_temp, maximum_temp)) // @mod ADDITION - DOGMOS
	for(var/i in base_gases)
		gasmix.set_moles(i, base_gases[i]) // @mod WAS - DOGMOS: cached_moles[i] = base_gases[i]

	// Now let the random choices begin
	var/datum/gas/gastype
	var/amount
	while(gasmix.return_pressure() < target_pressure)
		if(!prob(restricted_chance) || !length(spicy_gas))
			gastype = pick(normal_gases)
			amount = normal_gases[gastype]
		else
			gastype = pick(spicy_gas)
			amount = spicy_gas[gastype]
			spicy_gas -= gastype //You can only pick each restricted gas once

		amount *= rand(50, 200) / 100 // Randomly modifes the amount from half to double the base for some variety
		amount *= pressure_scalar // If we pick a really small target pressure we want roughly the same mix but less of it all
		amount = CEILING(amount, 0.1)

		gasmix.adjust_moles(gastype, amount) // @mod WAS - DOGMOS: cached_moles[gastype] += amount

	// Ensure that minimum_pressure is actually a hard lower limit
	target_pressure = clamp(target_pressure, minimum_pressure + (gasmix.get_moles(gastype) * 0.1), maximum_pressure) // @mod WAS - DOGMOS: target_pressure = clamp(target_pressure, minimum_pressure + (cached_moles[gastype] * 0.1), maximum_pressure)

	// That last one put us over the limit, remove some of it
	while(gasmix.return_pressure() > target_pressure)
		/* // @mod REMOVAL START - DOGMOS
		cached_moles[gastype] -= cached_moles[gastype] * 0.1
	cached_moles[gastype] = FLOOR(cached_moles[gastype], 0.1)
	gasmix.garbage_collect()
		*/ // @mod REMOVAL END
		// @mod ADDITION START - DOGMOS
		gasmix.adjust_moles(gastype, -gasmix.get_moles(gastype) * 0.1)
	gasmix.set_moles(gastype, FLOOR(gasmix.get_moles(gastype), 0.1))
		// @mod ADDITION END

	// Now finally lets make that string
	var/list/gas_string_builder = list()
	var/list/cached_gas_id = GAS_META[META_GAS_ID]
	for(var/gas_id, gas_amount in gasmix.get_moles_list()) // @mod WAS - DOGMOS: for(var/gas_id, gas_amount in cached_moles)
		gas_string_builder += "[cached_gas_id[gas_id]]=[gas_amount]"
	gas_string_builder += "TEMP=[gasmix.return_temperature()]" // @mod WAS - DOGMOS: gas_string_builder += "TEMP=[gasmix.temperature]"
	gas_string = gas_string_builder.Join(";")
