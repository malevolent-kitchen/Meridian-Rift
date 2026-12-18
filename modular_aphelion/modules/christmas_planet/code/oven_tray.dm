/obj/item/plate/oven_tray/Initialize(mapload)
	. = ..()
	create_storage(max_slots = max_items, storage_type = /datum/storage/bag/tray/oven)

/obj/item/plate/oven_tray/examine(mob/user)
	. = ..()
	. += span_notice("Click items to gather them onto the tray. Click a table or rack to set them down.")

/// Hand placement and baking already call AddToPlate. Only new storage insertions need plating here.
/datum/storage/bag/tray/oven/attempt_insert(obj/item/to_insert, mob/user, override, force, messages)
	. = ..()
	if(!. || to_insert.loc != parent)
		return
	var/obj/item/plate/oven_tray/tray = parent
	to_insert.pixel_x = rand(-tray.max_x_offset, tray.max_x_offset)
	to_insert.pixel_y = rand(-tray.max_height_offset, tray.max_height_offset)
	tray.AddToPlate(to_insert)

/obj/item/plate/oven_tray/interact_with_atom(atom/target, mob/living/user, list/modifiers)
	if(!istype(target, /obj/structure/rack) || !length(contents) || user.combat_mode)
		return ..()
	atom_storage.remove_all(target.drop_location())
	user.visible_message(span_notice("[user] empties [src] on [target]."))
	return ITEM_INTERACT_SUCCESS
