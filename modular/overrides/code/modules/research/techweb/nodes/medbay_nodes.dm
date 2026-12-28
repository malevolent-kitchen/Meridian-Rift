/datum/techweb_node/medbay_equip/New()
	unlocked_designs += list(
		/datum/design/hypovial,
		/datum/design/surgical_gown,
		/datum/design/anesthetic_machine,
		/datum/design/smartdartgun,
		/datum/design/cone_of_shame,
		/datum/design/defibrillator,
		/datum/design/medkit,
	)
	return ..()

/////////////////////////Biotech/////////////////////////

/datum/techweb_node/medbay_equip_adv/New()
	make_requirements_optional()
	unlocked_designs += list(
		/datum/design/hypokit/deluxe,
		/datum/design/hypomkii/piercing,
		/datum/design/board/self_actualization_device,
		/datum/design/monkey_helmet,
		/datum/design/medicell/brute2,
		/datum/design/medicell/burn2,
		/datum/design/medicell/toxin2,
		/datum/design/medicell/oxy2,
		/datum/design/medicell/utility/relocation,
		/datum/design/medicell/utility/temp,
		/datum/design/medicell/utility/body,
		/datum/design/medicell/utility/clot,
	)
	return ..()

/datum/techweb_node/chem_synthesis/New()
	unlocked_designs += list(
		/datum/design/hypokit,
		/datum/design/hypomkii,
		/datum/design/hypovial/large,
		/datum/design/medipen/atropine,
		/datum/design/medipen/epinephrine,
		/datum/design/medipen/oxandrolone,
		/datum/design/medipen/penacid,
		/datum/design/medipen/salacid,
		/datum/design/medipen/salbutamol,
		/datum/design/medipen/universal,
		/datum/design/medipen/universal_lowpressure,
		/datum/design/plumbing_eng,
	)
	return ..()
