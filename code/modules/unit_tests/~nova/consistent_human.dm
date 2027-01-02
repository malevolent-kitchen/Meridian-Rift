/// A leaked person tells which test made it.
/mob/living/carbon/human/consistent
	/// The unit test that was running when this person was made.
	var/made_in_test

/mob/living/carbon/human/consistent/setup_human_dna()
	. = ..()
	made_in_test = GLOB.current_test?.type

/mob/living/carbon/human/consistent/dump_harddel_info()
	if(harddel_deets_dumped)
		return
	harddel_deets_dumped = TRUE
	return "Made in [made_in_test || "no test"]."
