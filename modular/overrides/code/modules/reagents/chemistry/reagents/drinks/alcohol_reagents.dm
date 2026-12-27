// Numbing effects
/datum/reagent/consumable/ethanol/drunken_espatier/New(list/data)
	metabolized_traits += list(TRAIT_ANALGESIA) // adding it this way so that should upstream ever add their own metabolized_traits, we don't override them
	return ..()
