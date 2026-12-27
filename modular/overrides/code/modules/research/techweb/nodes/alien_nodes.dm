////////////////////////Alien technology////////////////////////

/datum/techweb_node/alien/surgery/New()
	unlocked_designs += list(
		/datum/design/alienbloodfilter,
		/datum/design/alienbonesetter,
		/datum/design/hypomkii/deluxe,
		/datum/design/medicell/brute3,
		/datum/design/medicell/burn3,
		/datum/design/medicell/oxy3,
		/datum/design/medicell/toxin3,
	)
	return ..()

// Alien Stuff
/datum/techweb_node/alien
	nova_starting_node = FALSE
