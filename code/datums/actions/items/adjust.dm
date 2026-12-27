/datum/action/item_action/adjust
	name = "Adjust Item"

/datum/action/item_action/adjust/New(Target)
	..()
	/* APHELION EDIT REMOVAL START
	var/obj/item/item_target = target
	name = "Adjust [item_target.name]"
	*/ // APHELION EDIT REMOVAL END
	// APHELION EDIT ADDITION START
	RegisterSignals(target, list(
		SIGNAL_ADDTRAIT(TRAIT_HAS_LABEL),
		SIGNAL_REMOVETRAIT(TRAIT_HAS_LABEL),
		SIGNAL_ADDTRAIT(TRAIT_WAS_RENAMED),
		SIGNAL_REMOVETRAIT(TRAIT_WAS_RENAMED),
	), PROC_REF(refresh_name))
	refresh_name(target)

/datum/action/item_action/adjust/proc/refresh_name(obj/item/source)
	SIGNAL_HANDLER
	name = "Adjust [source.name]"
	build_all_button_icons(UPDATE_BUTTON_NAME)
// APHELION EDIT ADDITION END

/datum/action/item_action/adjust/do_effect(trigger_flags)
	if(!isclothing(target))
		CRASH("adjust_visor action attempted to trigger on a non-clothing atom [target] ([target?.type]) owned by [owner] ([owner?.type]!")
	var/obj/item/clothing/as_clothing = target
	as_clothing.adjust_visor(owner)
	return TRUE

/datum/action/item_action/adjust_style
	name = "Adjust Item Style"

/datum/action/item_action/adjust_style/New(Target)
	..()
	var/obj/item/item_target = target
	name = "Adjust [item_target.name]'s Style"

/datum/action/item_action/adjust_visor
	name = "Adjust Visor"

/datum/action/item_action/adjust_visor/New(Target)
	..()
	var/obj/item/item_target = target
	name = "Adjust [item_target.name] Visor"
