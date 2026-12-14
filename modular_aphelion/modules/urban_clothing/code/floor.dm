/// Use the floor sprite when the garment is on a turf.
/datum/element/urban_floor_sprite/Attach(obj/item/clothing/garment)
	. = ..()
	if(!istype(garment))
		return ELEMENT_INCOMPATIBLE
	RegisterSignal(garment, COMSIG_MOVABLE_MOVED, PROC_REF(on_moved))
	RegisterSignal(garment, COMSIG_OBJ_RESKIN, PROC_REF(refresh))
	refresh(garment)

/datum/element/urban_floor_sprite/Detach(obj/item/clothing/garment)
	UnregisterSignal(garment, list(COMSIG_MOVABLE_MOVED, COMSIG_OBJ_RESKIN))
	return ..()

/**
 * Change the sprite only when a garment moves to or from a turf.
 *
 * Arguments:
 * * garment - The item that moved.
 * * old_loc - The location of the item before the move.
 */
/datum/element/urban_floor_sprite/proc/on_moved(obj/item/clothing/garment, atom/old_loc)
	SIGNAL_HANDLER
	if(isturf(old_loc) != isturf(garment.loc))
		refresh(garment)

/**
 * Select the inventory or floor sprite. Keep the current state of the zipper or hood.
 *
 * Arguments:
 * * garment - The item that moved or changed its style.
 */
/datum/element/urban_floor_sprite/proc/refresh(obj/item/clothing/garment)
	SIGNAL_HANDLER
	// The zip uses base_icon_state for both directions of the toggle.
	var/base = replacetextEx(garment.base_icon_state || INITIAL_ICON_STATE(garment), "floor_", "")
	garment.base_icon_state = isturf(garment.loc) ? "floor_[base]" : base
	if(istype(garment, /obj/item/clothing/suit/hooded))
		garment.restore_hood_style()
		return
	var/datum/component/toggle_icon/zip = garment.GetComponent(/datum/component/toggle_icon)
	garment.icon_state = zip?.toggled ? "[garment.base_icon_state]_t" : garment.base_icon_state
