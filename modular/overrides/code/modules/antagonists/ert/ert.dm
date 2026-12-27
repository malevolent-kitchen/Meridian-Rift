/// Teams without a title on their ID go by their role, like "Rifleman Smith"
/datum/antagonist/ert/equipERT()
	. = ..()
	if(!random_names || !ishuman(owner.current))
		return

	var/mob/living/carbon/human/member = owner.current
	var/obj/item/card/id/worn_id = member.wear_id?.GetID()
	if(!worn_id || worn_id.chosen_honorific)
		return

	worn_id.registered_name = member.real_name
	worn_id.chosen_honorific = role
	worn_id.honorific_position = rip_and_tear ? HONORIFIC_POSITION_FIRST_FULL : HONORIFIC_POSITION_LAST // commando names only work in full
	worn_id.update_label()
