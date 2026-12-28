/datum/techweb_node/material_processing/New()
	unlocked_designs += list(
		/datum/design/spaceship_plates,
		/datum/design/spaceship_glass,
	)
	return ..()

/datum/techweb_node/mining/New()
	unlocked_designs += list(
		/datum/design/mesons_prescription,
		/datum/design/bsc_nt,
		/datum/design/board/lrm,
	)
	return ..()
