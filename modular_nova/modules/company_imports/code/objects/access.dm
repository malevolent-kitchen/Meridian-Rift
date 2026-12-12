/proc/get_gun_permit_iconstate(obj/item/id_holder)
	var/obj/item/card/id/id_card = id_holder.GetID()

	if(!id_card)
		return null
	if(ACCESS_WEAPONS in id_card.GetAccess())
		return "hud_permit"
	return null
