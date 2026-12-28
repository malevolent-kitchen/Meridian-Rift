// modsuit stuff
/datum/techweb_node/mod_security/New()
	unlocked_designs += list(
		/datum/design/mod_plating/security,
		/datum/design/module/mod_tether_grounded,
	)
	return ..()

/datum/techweb_node/mod_equip/New()
	unlocked_designs += list(
		/datum/design/module/retract_plates,
		/datum/design/module/magnetic_deploy,
	)
	return ..()
