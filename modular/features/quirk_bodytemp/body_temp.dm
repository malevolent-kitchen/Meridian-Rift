/datum/quirk/bodytemp
	name = "Abnormal body temperature"
	desc = "Your body temperature is strange compared to your baseline species, being offset a certain amount above or below. This is not recommended to take with coldblooded species. \
		The quirk ranges from -40 to +70, due to how you are delivered to the station taking this at extreme amounts may result in minor burns."
	value = 0
	gain_text = span_danger("Your body temperature is feeling off.")
	lose_text = span_notice("Your body temperature is feeling right.")
	medical_record_text = "Patient's body has an abnormal temperature for their species."
	icon = FA_ICON_THERMOMETER_HALF
	/// Temperature offset in kelvins. A transfer can happen without a connected client.
	var/bodytemp_modifier

/datum/quirk_constant_data/bodytemp
	associated_typepath = /datum/quirk/bodytemp
	customization_options = list(
		/datum/preference/numeric/bodytemp_customization/bodytemp,
	)

/datum/preference/numeric/bodytemp_customization
	abstract_type = /datum/preference/numeric/bodytemp_customization
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_identifier = PREFERENCE_CHARACTER
	minimum = -40 //Plasmamen
	maximum = 70 //Skrell
	should_update_preview = FALSE

/datum/preference/numeric/bodytemp_customization/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return FALSE

/datum/preference/numeric/bodytemp_customization/create_default_value()
	return 20

/datum/preference/numeric/bodytemp_customization/bodytemp
	savefile_key = "bodytemp"

/datum/quirk/bodytemp/add(client/client_source)
	. = ..()
	if(isnull(bodytemp_modifier))
		bodytemp_modifier = client_source?.prefs?.read_preference(/datum/preference/numeric/bodytemp_customization/bodytemp) || 0
	shift_temperature(bodytemp_modifier)

/datum/quirk/bodytemp/remove()
	. = ..()
	if(!QDELETED(quirk_holder))
		shift_temperature(-bodytemp_modifier)

/datum/quirk/bodytemp/proc/shift_temperature(offset)
	if(!offset)
		return
	var/mob/living/carbon/human/user = quirk_holder
	user.dna.species.shift_temperature_limits(offset)
	user.bodytemperature = max(0, user.bodytemperature + offset)
	user.adjust_coretemperature(offset)

/datum/species/proc/shift_temperature_limits(offset)
	bodytemp_normal += offset
	bodytemp_heat_damage_limit += offset
	bodytemp_cold_damage_limit += offset

/// Transfer body temperature quirks before the new species builds its body.
/datum/species/proc/transfer_temperature_quirks(mob/living/carbon/human/body, datum/species/old_species, pref_load)
	var/old_normal = old_species.properly_gained ? old_species.bodytemp_normal : BODYTEMP_NORMAL
	// A temporary transformation can restore the same species datum later.
	for(var/datum/quirk/bodytemp/quirk in body.quirks)
		old_species.shift_temperature_limits(-quirk.bodytemp_modifier)
		shift_temperature_limits(quirk.bodytemp_modifier)

	var/at_old_normal = body.coretemperature == old_normal && body.bodytemperature == old_normal
	if(bodytemp_normal != old_normal && (pref_load || at_old_normal))
		body.bodytemperature = bodytemp_normal
		body.set_coretemperature(bodytemp_normal)
