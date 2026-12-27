/datum/techweb_node/augmentation/New()
	unlocked_designs += list(
		/datum/design/affection_module,
	)
	return ..()

/datum/techweb_node/cyber/cyber_organs/New()
	unlocked_designs += list(
		/datum/design/cybernetic_tongue,
		/datum/design/cybernetic_tongue/lizard,
	)
	return ..()

// Modularly removes x-ray and thermals from here, it's in adv_vision instead
/datum/techweb_node/cyber/cyber_organs_adv/New()
	unlocked_designs -= list(
		/datum/design/cyberimp_thermals,
		/datum/design/cyberimp_xray,
		/datum/design/cyberimp_thermals/moth,
		/datum/design/cyberimp_xray/moth,
	)
	return ..()

/datum/techweb_node/passive_implants/New()
	unlocked_designs += list(
		/datum/design/soulcatcher_device,
		/datum/design/rsd_interface,
		/datum/design/surgery/implant_phylactery,
		/datum/design/surgery/implant_phylactery/mechanic,
	)
	return ..()

/datum/techweb_node/borg_utility/New()
	unlocked_designs += list(
		/datum/design/borg_upgrade_clamp,
		/datum/design/borg_wirebrush,
		/datum/design/borg_upgrade_shrink,
		/datum/design/borg_upgrade_cargo_apparatus,
		/datum/design/borgteleporter,
	)
	return ..()

/datum/techweb_node/borg_engi/New()
	unlocked_designs += list(
		/datum/design/advanced_materials,
		/datum/design/borg_upgrade_welding,
		/datum/design/rld,
		/datum/design/borg_upgrade_brped,
	)
	return ..()

/datum/techweb_node/borg_medical/New()
	unlocked_designs += list(
		/datum/design/borg_upgrade_surgicaltools,
		/datum/design/borg_upgrade_autopsyscanner,
		/datum/design/borg_upgrade_chemistrygripper,
	)
	return ..()
