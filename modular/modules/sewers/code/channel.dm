/area/misc/sewer
	name = "Sewer junction"
	icon = 'modular/modules/sewers/icons/areas.dmi'
	icon_state = "sewer"
	requires_power = FALSE
	default_gravity = STANDARD_GRAVITY
	sound_environment = SOUND_ENVIRONMENT_SEWER_PIPE
	ambience_index = AMBIENCE_MAINT
	base_lighting_color = "#a8c4cc"
	base_lighting_alpha = 95

/turf/open/floor/plating/sewer
	name = "canal walkway"
	icon = 'modular/modules/sewers/icons/floors.dmi'
	icon_state = "canal1"
	base_icon_state = "canal"
	footstep = FOOTSTEP_FLOOR
	/// Numbered variants share a prefix. Keep the chosen state after repairs.
	var/variants = 3
	/// Mappers may pin a numbered floor. Unspecified tiles keep their random variation.
	var/variant

/turf/open/floor/plating/sewer/Initialize(mapload)
	. = ..()
	if(variants && icon_state == initial(icon_state))
		icon_state = "[base_icon_state][variant || rand(1, variants)]"
	base_icon_state = icon_state

/turf/open/floor/plating/sewer/tiles
	name = "tiled canal walkway"
	icon_state = "canal_plating1"
	base_icon_state = "canal_plating"
	variants = 4

/turf/open/floor/plating/sewer/lining
	name = "concrete canal lining"
	icon_state = "canal_concrete"
	variants = 0

// The dark silt stays on the bed when the water drains. SSliquids owns all immersion and movement effects.
/turf/open/floor/plating/sewer/channel
	name = "silted channel"
	icon_state = "shit"
	variants = 0
	liquid_height = -30
	turf_height = -30

/turf/open/floor/plating/sewer/channel/ledge
	name = "channel ledge"
	icon_state = "shit_border"
	liquid_height = -16
	turf_height = -16

// Stains are cosmetic. The mixture in a channel determines its actual hazards.
/turf/open/floor/plating/sewer/channel/stained
	name = "discolored channel"
	icon_state = "acid"

/turf/open/floor/plating/sewer/channel/stained/red
	icon_state = "blood"

/turf/open/floor/plating/sewer/concrete
	name = "concrete"
	icon_state = "concrete1"
	base_icon_state = "concrete"
	variants = 4

/turf/open/floor/plating/sewer/paving
	name = "worn paving"
	icon_state = "sidewalk_poor1"
	base_icon_state = "sidewalk_poor"

/turf/open/floor/plating/sewer/paving/plain
	name = "paving"
	icon_state = "sidewalk1"
	base_icon_state = "sidewalk"

/turf/open/floor/plating/sewer/paving/old
	name = "old paving"
	icon_state = "sidewalk_old1"
	variants = 0

/turf/open/floor/plating/sewer/paving/old/Initialize(mapload)
	// These four pieces form a continuous 64x64 slab.
	icon_state = "sidewalk_old[1 + (x % 2) + 2 * !(y % 2)]"
	return ..()

/turf/open/floor/plating/sewer/rough
	name = "rough stone"
	icon_state = "rough"
	variants = 0

/turf/open/floor/plating/sewer/cave
	name = "cave floor"
	icon_state = "cave1"
	base_icon_state = "cave"
	variants = 7

/turf/open/floor/plating/sewer/stone
	name = "stone paving"
	icon_state = "stone1"
	base_icon_state = "stone"
	variants = 8

/turf/open/floor/plating/sewer/ceramic
	name = "ceramic tile"
	icon_state = "toilet1"
	base_icon_state = "toilet"
	variants = 9

/turf/open/floor/plating/sewer/ceramic/checkered
	icon_state = "bacotell1"
	base_icon_state = "bacotell"
	variants = 4

/turf/open/floor/plating/sewer/ceramic/circle
	icon_state = "circle_large"
	variants = 0

/turf/open/floor/plating/sewer/boardwalk
	name = "wooden walkway"
	icon_state = "wood1"
	base_icon_state = "wood"
	variants = 12
	footstep = FOOTSTEP_WOOD

/turf/open/floor/plating/sewer/boardwalk/herringbone
	icon_state = "woodd1"
	base_icon_state = "woodd"

/turf/open/floor/plating/sewer/boardwalk/old
	icon_state = "wood_smooth_old"
	variants = 0

/turf/open/floor/plating/sewer/dirt
	name = "packed earth"
	icon_state = "dirt"
	footstep = FOOTSTEP_SAND
	variants = 0

/turf/open/floor/plating/sewer/dirt/alt
	icon_state = "dirt_alt"

/turf/open/floor/plating/sewer/dirt/rails
	name = "buried rails"
	icon_state = "dirt_rails"

/turf/open/floor/plating/sewer/grate
	name = "iron grate"
	icon_state = "lattice_new"
	footstep = FOOTSTEP_CATWALK
	variants = 0

/turf/open/floor/plating/sewer/grate/dirty
	icon_state = "lattice_new_dirt"

/obj/structure/lattice/sewer
	name = "channel grating"
	icon = 'modular/modules/sewers/icons/floors.dmi'
	icon_state = "lattice_grate"
	base_icon_state = "lattice_grate"
	smoothing_flags = NONE
	smoothing_groups = null
	canSmoothWith = null

/obj/effect/turf_decal/sewer
	name = "curb"
	icon = 'modular/modules/sewers/icons/edges.dmi'
	icon_state = "border"

/obj/effect/turf_decal/sewer/inverse
	icon_state = "border_inverse"

/obj/effect/turf_decal/sewer/corner
	icon_state = "border_corner"

/obj/effect/turf_decal/sewer/corner/inverse
	icon_state = "border_corner_inverse"

/obj/effect/turf_decal/sewer/end
	icon_state = "border_end"

/obj/effect/turf_decal/sewer/gutter
	name = "gutter"
	icon_state = "stock"

/obj/effect/turf_decal/sewer/support
	name = "brick support"
	icon_state = "support"

/obj/effect/turf_decal/sewer/flesh
	name = "fleshy growth"
	icon = 'modular/modules/sewers/icons/floors.dmi'
	icon_state = "tzimisce_floor"

/// A single plume covers an eight by eight tile area.
/obj/effect/sewer_mist
	name = "sewer mist"
	icon = 'modular/modules/sewers/icons/fog.dmi'
	icon_state = "fog"
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	plane = GAME_PLANE
	layer = ABOVE_ALL_MOB_LAYER
	pixel_w = -112
	pixel_z = -112
	alpha = 16

/obj/effect/sewer_mist/Initialize(mapload)
	. = ..()
	animate(src, pixel_x = 32, alpha = 6, time = 12 SECONDS, loop = -1)
	animate(pixel_x = 0, alpha = initial(alpha), time = 12 SECONDS)
