/obj/item/bodypart
	/// The species whose worn offsets this limb carries, for a limb drawn in that species' shape whoever made it - see [/datum/species/proc/add_worn_offsets]
	var/datum/species/worn_offsets_species
	/// Set on our limbs whose types name them, which keep that name - tg names every other limb for its limb_id and zone, as "robotic left arm"
	var/keeps_type_name = FALSE
	/// Set on our limbs whose limb_id does not read as words - tg's name starts with this instead, as "vox primalis left arm" for vox_primalis
	var/prefix

/obj/item/bodypart/chest
	/// The offset datum for our accessory overlay.
	var/datum/worn_feature_offset/worn_accessory_offset

/obj/item/bodypart/chest/Destroy(force)
	QDEL_NULL(worn_accessory_offset)
	return ..()

/obj/item/bodypart/head
	///Override of the eyes icon file, used for Vox and maybe more in the future - The future is now, with Teshari using it too
	var/eyes_icon

/// The preview changes heads in place, so the eyes do not get another on_bodypart_insert().
/obj/item/bodypart/head/proc/set_eyes_icon(new_icon)
	if(eyes_icon == new_icon)
		return
	eyes_icon = new_icon
	var/obj/item/organ/eyes/eyes = locate() in src
	eyes?.update_eye_icon(eyes_icon)

/// A head can supply ordinary eyes without having sprites for specialized eyes, such as a moth's.
/obj/item/organ/eyes/proc/update_eye_icon(head_icon)
	if(head_icon && icon_exists(head_icon, "[eye_icon_state]_l") && icon_exists(head_icon, "[eye_icon_state]_r"))
		eye_icon = head_icon
	else
		eye_icon = initial(eye_icon)

/obj/item/organ/eyes/on_bodypart_insert(obj/item/bodypart/head/limb, movement_flags)
	if(istype(limb) && limb.eyes_icon)
		update_eye_icon(limb.eyes_icon)
	return ..()

/obj/item/organ/eyes/on_bodypart_remove(obj/item/bodypart/head/limb, movement_flags)
	if(istype(limb) && limb.eyes_icon)
		eye_icon = initial(eye_icon)
	return ..()
