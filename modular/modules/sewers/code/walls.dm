#define SEWER_WALL_FRILL_CULL_JUNCTIONS (NORTH_JUNCTION | EAST_JUNCTION | WEST_JUNCTION | NORTHEAST_JUNCTION | NORTHWEST_JUNCTION)

/turf/closed/wall/sewer
	name = "old brick wall"
	desc = "A thick wall of old bricks."
	icon = 'modular/modules/sewers/icons/walls/brick_old/wall.dmi'
	icon_state = "wall-0"
	base_icon_state = "wall"
	/// Art for the upper half of the wall, drawn on the turf to the north.
	var/frill_icon = 'modular/modules/sewers/icons/walls/brick_old/frill.dmi'

/turf/closed/wall/sewer/rock
	name = "rock wall"
	desc = "A rough expanse of solid rock."
	icon = 'modular/modules/sewers/icons/walls/rock/wall.dmi'
	frill_icon = 'modular/modules/sewers/icons/walls/rock/frill.dmi'

/turf/closed/wall/sewer/junk
	name = "junk brick wall"
	desc = "A wall of dirty, mismatched bricks."
	icon = 'modular/modules/sewers/icons/walls/junk/wall.dmi'
	frill_icon = 'modular/modules/sewers/icons/walls/junk/frill.dmi'

/turf/closed/wall/sewer/junk/alt
	icon = 'modular/modules/sewers/icons/walls/junk_alt/wall.dmi'
	frill_icon = 'modular/modules/sewers/icons/walls/junk_alt/frill.dmi'

/turf/closed/wall/sewer/rustbad
	name = "rusty wall"
	desc = "A wall of heavily rusted metal."
	icon = 'modular/modules/sewers/icons/walls/rustbad/wall.dmi'
	frill_icon = 'modular/modules/sewers/icons/walls/rustbad/frill.dmi'

/turf/closed/wall/sewer/brick
	name = "brick wall"
	desc = "A thick wall of bricks."
	icon = 'modular/modules/sewers/icons/walls/brick/wall.dmi'
	frill_icon = 'modular/modules/sewers/icons/walls/brick/frill.dmi'

/turf/closed/wall/sewer/metal
	name = "metal wall"
	desc = "A thick wall of metal."
	icon = 'modular/modules/sewers/icons/walls/metal/wall.dmi'
	frill_icon = 'modular/modules/sewers/icons/walls/metal/frill.dmi'

/turf/closed/wall/sewer/bar
	name = "dark brick wall"
	desc = "A thick wall of dark bricks."
	icon = 'modular/modules/sewers/icons/walls/bar/wall.dmi'
	frill_icon = 'modular/modules/sewers/icons/walls/bar/frill.dmi'

/turf/closed/wall/sewer/rich_old
	name = "old decorative brick wall"
	desc = "A wall of old, decorative brickwork."
	icon = 'modular/modules/sewers/icons/walls/rich_old/wall.dmi'
	frill_icon = 'modular/modules/sewers/icons/walls/rich_old/frill.dmi'

/turf/closed/wall/sewer/market
	name = "concrete wall"
	desc = "A thick wall of concrete."
	icon = 'modular/modules/sewers/icons/walls/market/wall.dmi'
	frill_icon = 'modular/modules/sewers/icons/walls/market/frill.dmi'

/turf/closed/wall/sewer/default
	icon = 'modular/modules/sewers/icons/walls/default/wall.dmi'
	frill_icon = 'modular/modules/sewers/icons/walls/default/frill.dmi'
	// The legacy wall and its frill have cardinal states only.
	smoothing_flags = SMOOTH_BITMASK | SMOOTH_BITMASK_CARDINALS

/turf/closed/wall/sewer/painted
	name = "painted brick wall"
	desc = "A wall of painted bricks."
	icon = 'modular/modules/sewers/icons/walls/painted/wall.dmi'
	frill_icon = 'modular/modules/sewers/icons/walls/painted/frill.dmi'

/turf/closed/wall/sewer/set_smoothed_icon_state(new_junction)
	var/old_junction = smoothing_junction
	. = ..()
	if(isnull(old_junction) || old_junction != new_junction)
		update_appearance(UPDATE_OVERLAYS)

/turf/closed/wall/sewer/update_overlays()
	. = ..()
	// Interior walls have no visible upper face.
	if((smoothing_junction & SEWER_WALL_FRILL_CULL_JUNCTIONS) == SEWER_WALL_FRILL_CULL_JUNCTIONS || y == world.maxy)
		return
	var/mutable_appearance/frill = mutable_appearance(frill_icon, icon_state, ABOVE_ALL_MOB_LAYER, src, plane = GAME_PLANE)
	frill.pixel_z = ICON_SIZE_Y
	frill.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	. += frill

#undef SEWER_WALL_FRILL_CULL_JUNCTIONS
