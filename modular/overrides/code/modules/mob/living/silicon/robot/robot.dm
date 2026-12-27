/mob/living/silicon/robot/Initialize(mapload)
	. = ..()
	qdel(mob_examine_panel)
	mob_examine_panel = new /datum/examine_panel/cyborg(src)
	// Intentionally set like this, because people have different lore for their cyborgs, and there's no real non-invasive way to print posibrains that match.
	RegisterSignal(src, COMSIG_MOB_MIND_TRANSFERRED_INTO, PROC_REF(on_mob_mind_transferred_into))
	AddComponent(/datum/component/interactable)
