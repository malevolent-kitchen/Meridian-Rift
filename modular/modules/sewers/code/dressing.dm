// Crimson Grid set dressing. Icon states can be set directly in the map.

/obj/effect/decal/cleanable/sewer
	abstract_type = /obj/effect/decal/cleanable/sewer
	icon = 'modular/modules/sewers/icons/dressing/trash.dmi'
	layer = BELOW_CATWALK_LAYER
	clean_type = CLEAN_TYPE_HARD_DECAL
	mergeable_decal = FALSE

/obj/effect/decal/cleanable/sewer/trash
	name = "trash"
	icon_state = "trash1"

/obj/effect/decal/cleanable/sewer/trash/big
	icon_state = "bigtrash1"

/obj/effect/decal/cleanable/sewer/litter
	name = "litter"
	icon_state = "paper1"

/obj/effect/decal/cleanable/sewer/cardboard
	name = "discarded cardboard"
	icon_state = "cardboard1"

/obj/effect/decal/fakelattice/sewer
	density = FALSE

/obj/effect/decal/sewer
	abstract_type = /obj/effect/decal/sewer

/obj/effect/decal/sewer/pallet
	name = "wooden pallet"
	icon = 'modular/modules/sewers/icons/dressing/pallet.dmi'
	icon_state = "under1"
	layer = BELOW_CATWALK_LAYER

/obj/effect/decal/sewer/graffiti
	name = "graffiti"
	icon = 'modular/modules/sewers/icons/dressing/graffiti.dmi'
	icon_state = "graffiti1"
	plane = GAME_PLANE
	layer = WALL_OBJ_LAYER
	pixel_z = 32

/obj/effect/decal/sewer/graffiti/large
	icon = 'modular/modules/sewers/icons/dressing/graffiti_large.dmi'
	pixel_w = -16

/obj/effect/decal/sewer/facing
	name = "stone facing"
	icon = 'modular/modules/sewers/icons/dressing/wallpaper.dmi'
	icon_state = "wallpaper-stone"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	plane = GAME_PLANE
	layer = ABOVE_NORMAL_TURF_LAYER
	pixel_z = 32

/obj/effect/decal/sewer/facing/low
	icon_state = "wallpaper-stone_low"

/obj/effect/decal/sewer/facing/striped
	name = "striped wallpaper"
	icon_state = "wallpaper-stripe"

/obj/effect/decal/sewer/wall_shadow
	name = "wall shadow"
	icon = 'modular/modules/sewers/icons/dressing/wall_shadow.dmi'
	icon_state = "shadow"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/obj/effect/decal/sewer/wall_shadow/NeverShouldHaveComeHere(turf/here_turf)
	return FALSE

/obj/effect/decal/sewer/wall_shadow/low
	icon_state = "shadow_low"

/obj/structure/fluff/sewer
	abstract_type = /obj/structure/fluff/sewer
	deconstructible = FALSE
	// Grounded props sit between the back and front of the liquid's depth band.
	layer = BELOW_OBJ_LAYER

/obj/structure/fluff/sewer/trash_bags
	name = "pile of trash bags"
	desc = "A pile of tied-off bags full of rubbish."
	icon = 'modular/modules/sewers/icons/dressing/trash.dmi'
	icon_state = "garbage3"
	density = TRUE

/obj/structure/fluff/sewer/dumpster
	name = "dumpster"
	desc = "A metal container for rubbish."
	icon = 'modular/modules/sewers/icons/dressing/dumpster.dmi'
	icon_state = "garbage"
	density = TRUE

/obj/structure/fluff/sewer/dumpster/open
	icon_state = "garbageopen"

/obj/structure/fluff/sewer/barrel
	name = "barrel"
	desc = "A metal drum for storing liquids."
	icon = 'modular/modules/sewers/icons/dressing/barrels.dmi'
	icon_state = "barrel1"
	density = TRUE

/obj/structure/fluff/sewer/barrel/plural
	name = "barrels"
	gender = PLURAL
	desc = "A group of metal drums."
	icon_state = "barrels1"

/obj/structure/fluff/sewer/barrel/rusty
	name = "rusty barrels"
	gender = PLURAL
	desc = "Several metal drums mottled with rust."
	icon_state = "rustybarrels1"

/obj/structure/fluff/sewer/pallet_stack
	name = "stack of wooden pallets"
	desc = "A stack of weathered shipping pallets."
	icon = 'modular/modules/sewers/icons/dressing/pallet_stack.dmi'
	icon_state = "pallets1"
	density = TRUE

/obj/structure/fluff/sewer/manhole
	name = "manhole"
	desc = "A heavy cover set into the floor."
	icon = 'modular/modules/sewers/icons/dressing/access.dmi'
	icon_state = "manhole_closed"
	plane = FLOOR_PLANE
	layer = BELOW_CATWALK_LAYER

/obj/structure/fluff/sewer/manhole/open
	desc = "An uncovered access opening."
	icon_state = "manhole_open"

/obj/structure/fluff/sewer/manhole/open/uncovered
	icon_state = "manhole_hole"

/obj/structure/fluff/sewer/manhole/hatch
	name = "access hatch"
	icon_state = "hatch_closed"

/obj/structure/fluff/sewer/manhole/hatch/open
	icon_state = "hatch_open"
	desc = "An open hatch over a dark shaft."

/obj/structure/fluff/sewer/ladder
	name = "access ladder"
	desc = "Metal rungs leading up into the ceiling."
	icon = 'modular/modules/sewers/icons/dressing/access.dmi'
	icon_state = "ladder10"

/obj/structure/fluff/sewer/grate
	name = "large grate"
	desc = "A grate set into the floor."
	icon = 'modular/modules/sewers/icons/dressing/grate.dmi'
	icon_state = "grate"
	plane = FLOOR_PLANE
	layer = BELOW_CATWALK_LAYER

/obj/structure/fluff/sewer/grate/rusty
	icon_state = "grate-rust"

/obj/structure/fluff/sewer/grate/round
	icon_state = "grate_round"

/obj/structure/fluff/sewer/grate/round/rusty
	icon_state = "grate_round-rust"

/obj/structure/fluff/sewer/grate/drain
	name = "drain"
	icon_state = "grate_small"

/obj/structure/fluff/sewer/grate/drain/rusty
	icon_state = "grate_small-rust"

/obj/structure/fluff/sewer/fence
	name = "metal fence"
	desc = "A section of metal fencing."
	icon = 'modular/modules/sewers/icons/dressing/fence.dmi'
	icon_state = "fence"
	layer = ABOVE_ALL_MOB_LAYER
	density = TRUE

/obj/structure/fluff/sewer/fence/corner
	icon_state = "fence_corner"

/obj/structure/fluff/sewer/fence/tall
	icon = 'modular/modules/sewers/icons/dressing/fence_tall.dmi'

/obj/structure/fluff/sewer/fence/tall/corner
	icon_state = "fence_corner"

/obj/structure/fluff/sewer/rock
	name = "rock"
	desc = "A piece of the surrounding rock."
	icon = 'modular/modules/sewers/icons/dressing/rocks.dmi'
	icon_state = "rock1"

/obj/structure/fluff/sewer/rock/large
	icon = 'modular/modules/sewers/icons/dressing/cave.dmi'
	pixel_w = -16
	density = TRUE

/obj/structure/fluff/sewer/rock/large/stalagmite
	name = "stalagmite"
	desc = "Minerals have built up under a slow drip."
	icon_state = "stalagmite1"

/obj/structure/fluff/sewer/low_wall
	name = "low brick wall"
	desc = "A short barrier of laid brick."
	icon = 'modular/modules/sewers/icons/dressing/low_wall.dmi'
	icon_state = "wall-0"
	base_icon_state = "wall"
	smoothing_flags = SMOOTH_BITMASK | SMOOTH_OBJ
	smoothing_groups = SMOOTH_GROUP_PLATFORMS_STONE
	canSmoothWith = SMOOTH_GROUP_PLATFORMS_STONE
	density = TRUE

/obj/structure/fluff/sewer/low_wall/old
	icon = 'modular/modules/sewers/icons/dressing/low_wall_old.dmi'

/obj/structure/fluff/sewer/low_wall/junk
	icon = 'modular/modules/sewers/icons/dressing/low_wall_junk.dmi'

/obj/structure/fluff/sewer/low_wall/junk/alt
	icon = 'modular/modules/sewers/icons/dressing/low_wall_junk_alt.dmi'

/obj/structure/fluff/sewer/low_wall/bar
	icon = 'modular/modules/sewers/icons/dressing/low_wall_bar.dmi'

/obj/structure/mineral_door/sewer
	name = "metal door"
	desc = "A heavy door with a mechanical latch."
	icon = 'modular/modules/sewers/icons/dressing/doors.dmi'
	icon_state = "door-1"
	pixel_w = -16
	flags_1 = IGNORE_TURF_PIXEL_OFFSET_1
	openSound = 'sound/machines/door/door_open.ogg'
	closeSound = 'sound/machines/door/door_close.ogg'

// The standard door restores opacity when closing or anchoring. Keep bars and windows clear.
/obj/structure/mineral_door/sewer/set_opacity(new_opacity)
	return ..(new_opacity && initial(opacity))

/obj/structure/mineral_door/sewer/old
	name = "old utility door"
	desc = "A weathered utility door with a vent."
	icon_state = "old-1"

/obj/structure/mineral_door/sewer/prison
	name = "barred door"
	desc = "Water can flow between the bars even when the door is shut."
	icon_state = "prison-1"
	opacity = FALSE
	can_atmos_pass = ATMOS_PASS_YES

/obj/structure/mineral_door/sewer/reinforced
	name = "reinforced door"
	desc = "A heavy, reinforced metal door."
	icon_state = "reinf-1"
	max_integrity = 350

/obj/structure/mineral_door/sewer/simple
	name = "green service door"
	desc = "A plain metal service door."
	icon_state = "cam-1"

/obj/structure/mineral_door/sewer/wood
	name = "wooden door"
	desc = "A plain, paneled wooden door."
	icon_state = "wood-1"
	openSound = 'sound/effects/doorcreaky.ogg'
	closeSound = 'sound/effects/doorcreaky.ogg'
	sheetType = /obj/item/stack/sheet/mineral/wood
	resistance_flags = FLAMMABLE

/obj/structure/mineral_door/sewer/wood/old
	name = "old wooden door"
	desc = "The green paint is peeling off the wooden panels."
	icon_state = "oldwood-1"

/obj/structure/mineral_door/sewer/glass
	name = "metal door with glass panes"
	desc = "A metal door with a pair of glass panes."
	icon_state = "glass_blue-1"
	opacity = FALSE

/obj/structure/mineral_door/sewer/wood_glass
	parent_type = /obj/structure/mineral_door/sewer/wood
	name = "wooden door with glass panes"
	desc = "A wooden door with a pair of glass panes."
	icon_state = "glass-1"
	opacity = FALSE
