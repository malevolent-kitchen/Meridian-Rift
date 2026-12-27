/// For making sure that snouts with the (Top) suffix have their gear layered correctly
/// Also handles hiding the ear slot properly after equipping a hat
/obj/item/clothing/head/visual_equipped(mob/living/carbon/human/user, slot)
	. = ..()
	if(!istype(user))
		return
	if(slot & ITEM_SLOT_HEAD)
		if(user.ears && (flags_inv & HIDEEARS))
			user.update_worn_ears()
		if(!(user.bodyshape & BODYSHAPE_ALT_FACEWEAR_LAYER))
			return
		if(!isnull(alternate_worn_layer) && alternate_worn_layer < BODY_FRONT_LAYER) // if the alternate worn layer was already lower than snouts then leave it be
			return

		alternate_worn_layer = ABOVE_BODY_FRONT_HEAD_LAYER
		user.update_worn_head()

/obj/item/clothing/head/dropped(mob/living/carbon/human/user)
	alternate_worn_layer = initial(alternate_worn_layer)
	return ..()

//Re-adds HIDESNOUT to whatever needs it, and marks them NONE so they don't look for muzzled sprites
//TODO - this needs a better method, can we do this as a SQUISH thing like digitigrade?
/obj/item/clothing/head/helmet/space/changeling
	flags_inv = HIDEMASK|HIDEEARS|HIDEEYES|HIDEFACE|HIDEHAIR|HIDEFACIALHAIR|HIDESNOUT
	supports_variations_flags = NONE
	worn_icon_muzzled = null
