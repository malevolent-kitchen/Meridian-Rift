/obj/item/reagent_containers/cup/soup_pot/material
	icon = 'modular_nova/modules/primitive_cooking_additions/icons/cookware.dmi'
	material_flags = MATERIAL_EFFECTS | MATERIAL_ADD_PREFIX | MATERIAL_COLOR | MATERIAL_AFFECT_STATISTICS

// A few random preset types as well

/obj/item/reagent_containers/cup/soup_pot/material/fake_copper
	custom_materials = list(/datum/material/copporcitite=SHEET_MATERIAL_AMOUNT)

/obj/item/reagent_containers/cup/soup_pot/material/fake_brass
	custom_materials = list(/datum/material/brussite=SHEET_MATERIAL_AMOUNT)

/obj/item/reagent_containers/cup/soup_pot/material/fake_tin
	custom_materials = list(/datum/material/tinumium=SHEET_MATERIAL_AMOUNT)

// Oven Trays
/obj/item/plate/oven_tray/material
	desc = "Time to bake hardtack!"
	icon = 'modular_nova/modules/primitive_cooking_additions/icons/cookware.dmi'
	material_flags = MATERIAL_EFFECTS | MATERIAL_ADD_PREFIX | MATERIAL_COLOR | MATERIAL_AFFECT_STATISTICS
	fragile = FALSE
	// APHELION EDIT ADDITION START - Keep material colours and filters on the oven tray.
	/// Only undo the appearance flags this tray added to each item.
	var/list/plating_flags = list()

/obj/item/plate/oven_tray/material/AddToPlate(obj/item/item_to_plate)
	var/added_flags = (RESET_COLOR | KEEP_APART) & ~item_to_plate.appearance_flags
	plating_flags[item_to_plate] = added_flags
	item_to_plate.appearance_flags |= added_flags
	return ..()

/obj/item/plate/oven_tray/material/ItemRemovedFromPlate(obj/item/removed_item)
	removed_item.appearance_flags &= ~plating_flags[removed_item]
	plating_flags -= removed_item
	return ..()
// APHELION EDIT ADDITION END

// A few random preset types as well

/obj/item/plate/oven_tray/material/fake_copper
	custom_materials = list(/datum/material/copporcitite=SHEET_MATERIAL_AMOUNT)

/obj/item/plate/oven_tray/material/fake_brass
	custom_materials = list(/datum/material/brussite=SHEET_MATERIAL_AMOUNT)

/obj/item/plate/oven_tray/material/fake_tin
	custom_materials = list(/datum/material/tinumium=SHEET_MATERIAL_AMOUNT)

