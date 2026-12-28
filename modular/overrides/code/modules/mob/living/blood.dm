// This is the additional code to handle blood originating from monkeys, to make it so
// there's a way to track if blood was extracted from a monkey or not.
/mob/living/carbon/get_blood_data()
	. = ..()
	.[MONKEY_ORIGINS] = ismonkey(src)
