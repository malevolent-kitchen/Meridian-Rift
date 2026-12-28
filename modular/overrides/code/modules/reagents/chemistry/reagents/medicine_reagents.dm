// Changeling balancing
// Allowing us to cure husks created by changeling without a brain transplant. Requires slightly more reagents to cure than a normal husk
/datum/reagent/medicine/rezadone/expose_mob(mob/living/carbon/exposed_mob, methods=TOUCH, reac_volume, show_message = TRUE)
	. = ..()
	if(!istype(exposed_mob))
		return
	if(HAS_TRAIT_FROM(exposed_mob, TRAIT_HUSK, CHANGELING_DRAIN))
		var/current_volume = exposed_mob.reagents.get_reagent_amount(/datum/reagent/medicine/rezadone)

		if(methods & TOUCH)
			current_volume += reac_volume

		if(current_volume >= REZADONE_LING_UNHUSK_AMOUNT)
			exposed_mob.cure_husk(CHANGELING_DRAIN)
			exposed_mob.visible_message(span_nicegreen("A rubbery liquid coats [exposed_mob]'s tissues. [exposed_mob] looks a lot healthier!"))
		else if (show_message)
			exposed_mob.visible_message(span_boldnotice("A rubbery liquid partially coats [exposed_mob]'s tissues... It seems more is required to fully unhusk!"))
