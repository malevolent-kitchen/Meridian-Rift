/datum/techweb_node/sec_equip/New()
	unlocked_designs += list(
		/datum/design/nifsoft_remover,
		/datum/design/nif_detective_tools,

	)
	return ..()

/////////////////////////weaponry tech/////////////////////////

/datum/techweb_node/basic_arms/New()
	unlocked_designs += list(
		/datum/design/kineticballs,
		/datum/design/pepperballs,
		/datum/design/mag_nt20,
		/datum/design/mag_katyusha,
		/datum/design/board/ammo_workbench,
	)
	return ..()

/datum/techweb_node/riot_supression/New()
	unlocked_designs += list(
		/datum/design/ammo_workbench_module_gimmick,
		/datum/design/pin_standard,
	)
	return ..()

/datum/techweb_node/electric_weapons/New()
	unlocked_designs += list(
		/datum/design/medigun_speedkit,
	)
	return ..()

/datum/techweb_node/exotic_ammo/New()
	unlocked_designs += list(
		/datum/design/c38_haywire,
		/datum/design/c38_haywire_mag,
		/datum/design/ammo_workbench_module_niche,
		/datum/design/shotgun_dart_pen,
		/datum/design/shotgun_frangible_slug,
	)
	return ..()
