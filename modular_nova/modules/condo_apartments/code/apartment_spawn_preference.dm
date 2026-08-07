/// Relocates this character into their owned apartment shortly after spawning, instead of staying at their normal
/// job spawn point. Opt-in, not automatic - see apartment_relocation_queue.dm's try_enqueue_condo_relocation().
/datum/preference/toggle/spawn_in_apartment
	category = PREFERENCE_CATEGORY_NON_CONTEXTUAL
	savefile_key = "spawn_in_apartment"
	savefile_identifier = PREFERENCE_CHARACTER
	default_value = FALSE

/datum/preference/toggle/spawn_in_apartment/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return
