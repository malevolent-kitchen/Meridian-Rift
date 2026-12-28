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

/// Both the head and the eye state can change while the eyes stay attached.
/obj/item/organ/eyes/generate_body_overlay(obj/item/bodypart/head/my_head)
	eye_icon = icon_exists(my_head?.eyes_icon, "[eye_icon_state]_l") ? my_head.eyes_icon : initial(eye_icon)
	return ..()
