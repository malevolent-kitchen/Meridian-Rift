/datum/techweb_node/office_equip/New()
	unlocked_designs += list(
		/datum/design/board/gbp_machine,
		/datum/design/pen,
		/datum/design/d2,
		/datum/design/d4,
		/datum/design/d6,
		/datum/design/d8,
		/datum/design/d10,
		/datum/design/d00,
		/datum/design/d12,
		/datum/design/d20,
		/datum/design/d100,
		/datum/design/fudge,
	)
	return ..()

////////////////////////Computer tech////////////////////////

/datum/techweb_node/consoles/New()
	unlocked_designs += list(
		/datum/design/nif_service_tools,
		/datum/design/id/visitor,
	)
	return ..()
