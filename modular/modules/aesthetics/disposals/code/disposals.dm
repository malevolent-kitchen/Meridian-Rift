/obj/machinery/disposal/bin
	icon = 'modular/modules/aesthetics/disposals/icons/disposals.dmi'

/datum/asset/spritesheet_batched/pipes/create_spritesheets()
	. = ..()
	// Overwritten to have our own pipe sprites in it.
	insert_all_icons("", 'modular/modules/aesthetics/disposals/icons/disposals.dmi', GLOB.alldirs)
