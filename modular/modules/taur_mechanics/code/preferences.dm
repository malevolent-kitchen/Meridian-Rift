/// Whether a taur body of this kind can carry a saddle.
/datum/sprite_accessory/taur/proc/can_wear_saddle()
	var/obj/item/organ/taur_body/body = organ_type
	return factual && initial(body.can_use_saddle)

/// Whether these preferences give the character a taur body that can carry a saddle.
/datum/preferences/proc/can_wear_saddle()
	if (!has_taur_body())
		return FALSE
	var/datum/sprite_accessory/taur/taur = SSaccessories.sprite_accessories[FEATURE_TAUR][read_preference(/datum/preference/choiced/mutant_choice/taur)]
	return taur.can_wear_saddle()

/// Tells the page which taurs can wear saddlebags, as it only offers them to those.
/datum/preference/choiced/backpack/compile_constant_data()
	var/list/data = ..()
	var/list/saddle_taurs = list()
	for (var/name, accessory in SSaccessories.sprite_accessories[FEATURE_TAUR])
		var/datum/sprite_accessory/taur/taur = accessory
		if (taur.can_wear_saddle())
			saddle_taurs += name
	data["taurs"] = list(SADDLEBAGS = saddle_taurs)
	return data

/// A character who can't wear the saddlebags they picked gets the department backpack. The pick is kept for when they can.
/datum/preference/choiced/backpack/compile_ui_data(mob/user, value)
	if (value == SADDLEBAGS && !user?.client?.prefs.can_wear_saddle())
		return DBACKPACK
	return ..()

/datum/preference/choiced/backpack/create_random_value(datum/preferences/preferences)
	return pick(preferences.can_wear_saddle() ? get_choices() : get_choices() - SADDLEBAGS)

/datum/preference/toggle/naga_soles
	category = PREFERENCE_CATEGORY_SECONDARY_FEATURES
	savefile_key = "naga_sole"
	savefile_identifier = PREFERENCE_CHARACTER
	priority = PREFERENCE_PRIORITY_BODYPARTS + 0.1
	default_value = FALSE

/datum/preference/toggle/naga_soles/is_accessible(datum/preferences/preferences)
	if (!..())
		return FALSE

	var/datum/sprite_accessory/taur_mode = SSaccessories.sprite_accessories[FEATURE_TAUR][preferences.read_preference(/datum/preference/choiced/mutant_choice/taur)]
	return (istype(taur_mode, /datum/sprite_accessory/taur/naga) || istype(taur_mode, /datum/sprite_accessory/taur/synthliz/synthnaga))

/datum/preference/toggle/naga_soles/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	if (value)
		return
	var/obj/item/organ/taur_body/taur_body = target.get_organ_slot(ORGAN_SLOT_EXTERNAL_TAUR)
	if (taur_body?.hardened_soles)
		taur_body.add_hardened_soles(target)
