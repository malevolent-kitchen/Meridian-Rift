/datum/reagent/space_cleaner/sterilizine/expose_turf(turf/exposed_turf, reac_volume)
	. = ..()
	// sterilize miasma into oxygen in sufficient concentrations
	if(reac_volume < 1)
		return

	if(!istype(exposed_turf, /turf/open))
		return

	var/turf/open/open_exposed_turf = exposed_turf
	var/datum/gas_mixture/turf/air = open_exposed_turf.air
	/* // @mod REMOVAL START - DOGMOS
	air.assert_gases(/datum/gas/miasma, /datum/gas/oxygen)
	var/list/moles = air.moles
	var/miasma_moles = moles[/datum/gas/miasma]
	*/ // @mod REMOVAL END
	var/miasma_moles = air.get_moles(/datum/gas/miasma) // @mod ADDITION - DOGMOS

	if(!miasma_moles)
		return

	/* // @mod REMOVAL START - DOGMOS
	moles[/datum/gas/miasma] -= miasma_moles
	moles[/datum/gas/oxygen] += miasma_moles
	air.garbage_collect()
	*/ // @mod REMOVAL END
	// @mod ADDITION START - DOGMOS
	air.adjust_moles(/datum/gas/miasma, -miasma_moles)
	air.adjust_moles(/datum/gas/oxygen, miasma_moles)
	// @mod ADDITION END
	exposed_turf.air_update_turf(FALSE, FALSE)

/datum/reagent/blood/on_merge(list/mix_data)
	. = ..()
	if(data && mix_data)
		data[MONKEY_ORIGINS] = data[MONKEY_ORIGINS] || mix_data[MONKEY_ORIGINS]
