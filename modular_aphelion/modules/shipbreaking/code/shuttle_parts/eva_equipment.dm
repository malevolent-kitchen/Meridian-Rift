/obj/structure/railing/eva_handhold
	name = "EVA handrail"
	desc = "Basic handrailing meant to keep idiots like you from floating off into space."
	icon = 'modular_aphelion/modules/shipbreaking/icons/ship_items.dmi'
	icon_state = "eva_rail"
	max_integrity = 50

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/railing/eva_handhold, 17)

/// Holds a free emergency EVA suit
/obj/machinery/suit_storage_unit/industrial/personal_shuttle
	mask_type = /obj/item/clothing/mask/gas/glass
	mod_type = /obj/item/mod/control/pre_equipped/engineering
	storage_type = /obj/item/tank/internals/oxygen/red

/obj/machinery/suit_storage_unit/industrial/personal_shuttle/heavy
	storage_type = /obj/item/tank/internals/oxygen/yellow
