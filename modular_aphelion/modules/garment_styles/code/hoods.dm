/// Restore the selected style after the hood action resets the sprite.
/obj/item/clothing/proc/restore_hood_style()
	if(!base_icon_state)
		return
	var/datum/component/toggle_attached_clothing/hood_control = GetComponent(/datum/component/toggle_attached_clothing)
	icon_state = "[base_icon_state][hood_control?.currently_deployed ? hood_control.parent_icon_state_suffix : ""]"
	worn_icon_state = icon_state

/// Give the hood the same colors as its garment.
/obj/item/clothing/proc/sync_hood_colors()
	var/datum/component/toggle_attached_clothing/hood_control = GetComponent(/datum/component/toggle_attached_clothing)
	var/obj/item/hood_type = hood_control?.deployable_type
	if(!hood_control?.deployable || !hood_type::greyscale_colors || !greyscale_colors)
		return
	hood_control.deployable.set_greyscale(garment_style_colors(hood_type, greyscale_colors))
	hood_control.deployable.update_slot_icon()

/// The hood of this suit uses the style and colors of the suit.
/obj/item/clothing/suit/hooded/styled
	abstract_type = /obj/item/clothing/suit/hooded/styled

/obj/item/clothing/suit/hooded/styled/update_greyscale()
	. = ..()
	sync_hood_colors()

/obj/item/clothing/suit/hooded/styled/on_hood_created(obj/item/clothing/head/hooded/created_hood)
	. = ..()
	sync_hood_colors()

/obj/item/clothing/suit/hooded/styled/update_slot_icon()
	restore_hood_style()
	return ..()
