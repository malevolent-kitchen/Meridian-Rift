/// Restore the selected style after the hood action resets the sprite.
/obj/item/clothing/proc/restore_hood_style()
	if(!base_icon_state)
		return
	var/datum/component/toggle_attached_clothing/hood_control = GetComponent(/datum/component/toggle_attached_clothing)
	icon_state = "[base_icon_state][hood_control?.currently_deployed ? hood_control.parent_icon_state_suffix : ""]"
	worn_icon_state = icon_state

/// A wig can display the hood while the hood itself stays inside the garment.
/datum/component/toggle_attached_clothing/proc/update_deployed_slot()
	var/obj/item/garment = parent
	if(currently_deployed && ismob(garment.loc))
		var/mob/wearer = garment.loc
		wearer.update_clothing(equipped_slot)

/// Give the hood the same colors as its garment.
/obj/item/clothing/proc/sync_hood_colors(obj/item/hood)
	var/datum/component/toggle_attached_clothing/hood_control = GetComponent(/datum/component/toggle_attached_clothing)
	if(!hood)
		hood = hood_control?.deployable
	if(!hood?.greyscale_colors || !greyscale_colors)
		return
	var/colors = garment_style_colors(hood.greyscale_colors, greyscale_colors)
	if(colors != hood.greyscale_colors)
		hood.set_greyscale(colors)
		hood_control?.update_deployed_slot()

/// The hood of this suit uses the style and colors of the suit.
/obj/item/clothing/suit/hooded/styled
	abstract_type = /obj/item/clothing/suit/hooded/styled

/obj/item/clothing/suit/hooded/styled/update_greyscale()
	. = ..()
	sync_hood_colors()

/obj/item/clothing/suit/hooded/styled/on_hood_created(obj/item/clothing/head/hooded/created_hood)
	. = ..()
	sync_hood_colors(created_hood)

/obj/item/clothing/suit/hooded/styled/update_slot_icon()
	restore_hood_style()
	return ..()
