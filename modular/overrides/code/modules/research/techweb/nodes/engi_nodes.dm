/datum/techweb_node/construction/New()
	unlocked_designs += list(
		/datum/design/polarizer,
		/datum/design/airbag,
	)
	return ..()

/////////////////////////EMP tech/////////////////////////

/datum/techweb_node/energy_manipulation/New()
	unlocked_designs += list(
		/datum/design/medicell/utility/gown,
		/datum/design/medicell/utility/bed,
		/datum/design/tray_goggles_prescription,
	)
	return ..()

/datum/techweb_node/hud/New()
	unlocked_designs += list(
		/datum/design/health_hud_prescription,
		/datum/design/security_hud_prescription,
		/datum/design/diagnostic_hud_prescription,
		/datum/design/science_hud_prescription,
		/datum/design/health_hud_aviator,
		/datum/design/security_hud_aviator,
		/datum/design/diagnostic_hud_aviator,
		/datum/design/meson_hud_aviator,
		/datum/design/science_hud_aviator,
		/datum/design/health_hud_projector,
		/datum/design/security_hud_projector,
		/datum/design/diagnostic_hud_projector,
		/datum/design/meson_hud_projector,
		/datum/design/science_hud_projector,
		/datum/design/permit_hud,
		/datum/design/nifsoft_money_sense,
		/datum/design/nif_hud_kit,
		/datum/design/nifsoft_hud/science,
		/datum/design/nifsoft_hud/meson,
		/datum/design/nifsoft_hud/medical,
		/datum/design/nifsoft_hud/security,
		/datum/design/nifsoft_hud/diagnostic,
		/datum/design/nifsoft_hud/cargo,
	)
	return ..()

/////////////////////////engineering tech/////////////////////////

/datum/techweb_node/parts_upg/New()
	unlocked_designs += list(
		/datum/design/nif_general_tools,
	)
	return ..()
