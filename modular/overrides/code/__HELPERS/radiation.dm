/// Returns TRUE if the mob has radiation that heal_radiation() can treat
/mob/living/carbon/proc/has_treatable_radiation()
	if(HAS_TRAIT(src, TRAIT_IRRADIATED))
		return TRUE
	// Organs can stay irradiated after the mob stops glowing, but heal_radiation() can't treat failed or non-organic ones
	for(var/obj/item/organ/organ as anything in organs)
		if(HAS_TRAIT(organ, TRAIT_IRRADIATED) && IS_ORGANIC_ORGAN(organ) && !(organ.organ_flags & ORGAN_FAILING))
			return TRUE
	return FALSE
