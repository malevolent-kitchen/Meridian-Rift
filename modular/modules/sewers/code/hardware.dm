// Use the source generator cabinet as the housing for Meridian's powered-on and idle pump states.
/obj/structure/liquid_pump/sewer
	name = "channel pump"
	desc = "A sump pump with an internal tank. Alt-click to reverse its flow."
	icon = 'modular/modules/sewers/icons/machinery.dmi'
	icon_state = "gen_off"
	anchored = TRUE

/obj/structure/liquid_pump/sewer/update_icon()
	. = ..()
	icon_state = turned_on ? "gen" : "gen_off"

/obj/structure/railing/sewer
	name = "rusty guardrail"
	desc = "A corroded railing along a service walk."
	icon = 'modular/modules/sewers/icons/railings.dmi'
	icon_state = "railings_sewer"

/obj/structure/railing/sewer/industrial
	name = "industrial guardrail"
	icon_state = "indus_full"

/obj/structure/railing/sewer/metal
	name = "metal guardrail"
	icon_state = "civ_full"

/obj/structure/fluff/sewer/transformer
	name = "transformer cabinet"
	desc = "An old substation cabinet. Its dials are hard to read."
	icon = 'modular/modules/sewers/icons/machinery.dmi'
	icon_state = "sstation"
	density = TRUE

/obj/structure/fluff/sewer/fusebox
	name = "fuse box"
	desc = "An electrical service panel with a faded warning label."
	icon = 'modular/modules/sewers/icons/machinery.dmi'
	icon_state = "fusebox"
	layer = SIGN_LAYER
	pixel_y = 32

/obj/structure/fluff/sewer/sprinkler
	name = "sprinkler head"
	desc = "A ceiling nozzle on a disused water line."
	icon = 'modular/modules/sewers/icons/sprinkler.dmi'
	icon_state = "sprinkler"
	layer = ABOVE_ALL_MOB_LAYER
	pixel_y = 8

/obj/structure/fluff/sewer/tank
	name = "storage tank"
	desc = "An empty tank, disconnected from the mains."
	icon = 'modular/modules/sewers/icons/tank.dmi'
	icon_state = "largetank_pipe"
	pixel_w = -16
	density = TRUE

/obj/structure/fluff/sewer/tank/horizontal
	icon = 'modular/modules/sewers/icons/tank_large.dmi'
	icon_state = "big_tank"
	pixel_w = -32

/obj/structure/fluff/sewer/fire_barrel
	name = "burn barrel"
	desc = "A rusted barrel lined with charred paper."
	icon = 'modular/modules/sewers/icons/fire_barrel.dmi'
	icon_state = "fire_barrel"
	density = TRUE
