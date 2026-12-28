// Cybernetic cat ears - special case - need a unique version for each inner color.
/datum/bodypart_overlay/mutant/cat_ears/cybernetic/icon_render_key(obj/item/bodypart/limb)
	. = ..()
	. += inner_color
