// NEW NODES

/datum/techweb_node/adv_vision
	display_name = "Combat Cybernetic Eyes"
	description = "Military grade combat implants to improve vision."
	prerequisite_nodes = list(/datum/techweb_node/cyber/combat_implants, /datum/techweb_node/alien/surgery)
	unlocked_designs = list(
		/datum/design/cyberimp_thermals,
		/datum/design/cyberimp_xray,
		/datum/design/cyberimp_thermals/moth,
		/datum/design/cyberimp_xray/moth,
	)
	research_costs = list(TECHWEB_POINT_TYPE_GENERIC = TECHWEB_TIER_2_POINTS)
	announce_channels = list(RADIO_CHANNEL_SCIENCE, RADIO_CHANNEL_MEDICAL)

/datum/techweb_node/borg_shapeshifter
	display_name = "Illegal Cyborg Addition"
	description = "Some sort of experimental tool that was once used by an rival company."
	prerequisite_nodes = list(/datum/techweb_node/syndicate_basic)
	unlocked_designs = list(/datum/design/borg_shapeshifter_module)
	research_costs = list(TECHWEB_POINT_TYPE_GENERIC = TECHWEB_TIER_3_POINTS)

/datum/techweb_node/android_chassis
	node_flags = parent_type::node_flags | TECHWEB_NODE_STARTER
	display_name = "Android Technology"
	description = "Shiny parts for your shiny friends!"
	prerequisite_nodes = list(/datum/techweb_node/robotics)
	unlocked_designs = list(
		/datum/design/synth_head,
		/datum/design/synth_chest,
		/datum/design/synth_l_arm,
		/datum/design/synth_r_arm,
		/datum/design/synth_l_leg,
		/datum/design/synth_r_leg,
		/datum/design/synth_l_d_leg,
		/datum/design/synth_r_d_leg,
		/datum/design/synth_diy,
	)

/datum/techweb_node/android_organs
	node_flags = parent_type::node_flags | TECHWEB_NODE_STARTER
	display_name = "Android Organs"
	description = "Internal Mechanisms for Synthetics and IPC's."
	prerequisite_nodes = list(/datum/techweb_node/robotics)
	unlocked_designs = list(
		/datum/design/synth_posi,
		/datum/design/synth_eyes,
		/datum/design/synth_tongue,
		/datum/design/synth_liver,
		/datum/design/synth_heatsink,
		/datum/design/synth_stomach,
		/datum/design/synth_charger,
		/datum/design/synth_ears,
		/datum/design/synth_heart,
	)

// Linter stuff
/datum/techweb_node/error_node
	nova_starting_node = FALSE

// Nova stuff
/datum/techweb_node/adv_vision
	nova_starting_node = FALSE

/datum/techweb_node/borg_shapeshifter
	nova_starting_node = FALSE

// bepis stuff
/datum/techweb_node/light_apps
	nova_starting_node = FALSE

/datum/techweb_node/extreme_office
	nova_starting_node = FALSE

/datum/techweb_node/spec_eng
	nova_starting_node = FALSE

/datum/techweb_node/aus_security
	nova_starting_node = FALSE

/datum/techweb_node/interrogation
	nova_starting_node = FALSE

/datum/techweb_node/sticky_advanced
	nova_starting_node = FALSE

/datum/techweb_node/tackle_advanced
	nova_starting_node = FALSE

/datum/techweb_node/mod_experimental
	nova_starting_node = FALSE

/datum/techweb_node/posisphere
	nova_starting_node = FALSE

/datum/techweb_node/donk_shell
	nova_starting_node = FALSE

// Tarkon
/datum/techweb_node/tarkon
	nova_starting_node = FALSE

/datum/techweb_node/tarkonturret
	nova_starting_node = FALSE
