// MODULAR ADDITIONS AND REMOVALS

//Base Nodes
/datum/techweb_node/atmos/New()
	unlocked_designs += list(
		/datum/design/vox_gas_filter,
		/datum/design/vaporizer,
	)
	return ..()

/datum/techweb_node/fusion/New()
	unlocked_designs += list(
		/datum/design/engine_goggles_prescription,
	)
	return ..()

/datum/techweb_node/exp_tools/New()
	unlocked_designs += list(
		/datum/design/board/cell_charger_multi,
	)
	. = ..()
	var/static/list/science_tools = list(
		/datum/design/jawsoflife/science,
		/datum/design/handdrill/science,
	)
	unlocked_designs += science_tools
