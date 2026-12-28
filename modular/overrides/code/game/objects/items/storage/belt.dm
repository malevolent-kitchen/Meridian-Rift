/// the storage type for storage rigs gained from the loadout
/datum/storage/loadout_belt
	max_specific_storage = WEIGHT_CLASS_SMALL
	max_slots = 7

/datum/storage/loadout_belt/New(atom/parent, max_slots, max_specific_storage, max_total_storage)
	. = ..()
	//Has size exceptions for some larger items in toolbelts & mining webbing
	set_holdable(exception_hold_list = list(
		/obj/item/construction, //RCD, RLD, RTD
		/obj/item/inducer,
		/obj/item/pickaxe/mini, //Despite being Mini, it's NORMAL (not SMALL). The base pickaxe is BULKY.
		/obj/item/pipe_painter,
		/obj/item/plunger,
		/obj/item/resonator,
		/obj/item/shovel,
		/obj/item/stack/ore,
		/obj/item/stack/sheet/animalhide,
		/obj/item/stack/sheet/bone,
		/obj/item/stack/sheet/sinew,
		/obj/item/storage/bag/ore,
	))

// CE's roundstart toolbelt, with T2 tools
/obj/item/storage/belt/utility/chief/full/PopulateContents()
	SSwardrobe.provide_type(/obj/item/screwdriver/power, src)
	SSwardrobe.provide_type(/obj/item/crowbar/power, src)
	SSwardrobe.provide_type(/obj/item/weldingtool/experimental, src)
	SSwardrobe.provide_type(/obj/item/multitool, src)
	SSwardrobe.provide_type(/obj/item/stack/cable_coil, src)
	SSwardrobe.provide_type(/obj/item/extinguisher/mini, src)
	SSwardrobe.provide_type(/obj/item/analyzer/ranged, src)

/obj/item/storage/belt/utility/chief/full/get_types_to_preload()
	var/list/to_preload = list()
	to_preload += /obj/item/screwdriver/power
	to_preload += /obj/item/crowbar/power
	to_preload += /obj/item/weldingtool/electric
	to_preload += /obj/item/multitool
	to_preload += /obj/item/stack/cable_coil
	to_preload += /obj/item/extinguisher/mini
	to_preload += /obj/item/analyzer/ranged
	return to_preload
