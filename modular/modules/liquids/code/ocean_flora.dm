/obj/structure/flora/ocean
	icon = 'modular/modules/liquids/icons/obj/flora/ocean_flora.dmi'
	var/random_variants = 0

/obj/structure/flora/ocean/Initialize(mapload)
	. = ..()
	if(random_variants)
		icon_state = "[icon_state][rand(1,random_variants)]"

/obj/structure/flora/ocean/glowweed
	name = "glow weed"
	icon_state = "glowweed"
	desc = "A plant with glowing bulbs at the end of it."
	random_variants = 3
	light_color = LIGHT_COLOR_CYAN
	light_range = 1.5

/obj/structure/flora/ocean/seaweed
	name = "sea weed"
	icon_state = "seaweed"
	desc = "Just your regular seaweed."
	random_variants = 5

/obj/structure/flora/ocean/longseaweed
	name ="sea weed"
	icon_state = "longseaweed"
	desc = "Less so regular seaweed. This one is very long."
	random_variants = 4

/obj/structure/flora/ocean/coral
	name = "coral"
	icon_state = "coral"
	desc = "Beautiful coral."
	random_variants = 3
	density = TRUE

/obj/effect/spawner/liquids_spawner
	name = "Liquids Spawner (Water, Waist-Deep)"
	icon = 'modular/modules/liquids/icons/obj/effects/liquid.dmi'
	icon_state = "spawner"
	color = "#AAAAAA77"
	var/reagent_list = list(/datum/reagent/water = ONE_LIQUIDS_HEIGHT*LIQUID_WAIST_LEVEL_HEIGHT)
	var/temp = T20C

/obj/effect/spawner/liquids_spawner/Initialize(mapload)
	. = ..()

	if(isturf(loc))
		return place_liquid(loc)

/obj/effect/spawner/liquids_spawner/proc/place_liquid(turf/tile)
	tile.add_liquid_list(reagent_list, FALSE, temp)
	return INITIALIZE_HINT_QDEL

/obj/effect/spawner/liquids_spawner/region
	name = "Standing water (connected region)"
	/// Surface height above deck level. Raised floors receive less water.
	var/level = LIQUID_WAIST_LEVEL_HEIGHT

/obj/effect/spawner/liquids_spawner/region/place_liquid(turf/tile)
	if(!SSair.initialized)
		RegisterSignal(SSair, COMSIG_SUBSYSTEM_POST_INITIALIZE, PROC_REF(fill_region))
	else
		// Map templates restore air paths after LateInitialize.
		addtimer(CALLBACK(src, PROC_REF(fill_region)), 1)
	return INITIALIZE_HINT_NORMAL

/obj/effect/spawner/liquids_spawner/region/proc/fill_region()
	SIGNAL_HANDLER
	if(!SSliquids.flood_region(loc, level))
		log_mapping("Standing water at [AREACOORD(src)] could not fill its region to level [level].")
	qdel(src)

/obj/effect/spawner/liquids_spawner/region/Destroy(force)
	UnregisterSignal(SSair, COMSIG_SUBSYSTEM_POST_INITIALIZE)
	return ..()

/obj/effect/spawner/liquids_spawner/puddle
	name = "Liquids Spawner (Water, Puddle)"
	reagent_list = list(/datum/reagent/water = ONE_LIQUIDS_HEIGHT)

/obj/effect/spawner/liquids_spawner/ankles
	name = "Liquids Spawner (Water, Ankle-Deep)"
	reagent_list = list(/datum/reagent/water = ONE_LIQUIDS_HEIGHT*LIQUID_ANKLES_LEVEL_HEIGHT)

/obj/effect/spawner/liquids_spawner/shoulders
	name = "Liquids Spawner (Water, Shoulder-Deep)"
	reagent_list = list(/datum/reagent/water = ONE_LIQUIDS_HEIGHT*LIQUID_SHOULDERS_LEVEL_HEIGHT)

/obj/effect/spawner/liquids_spawner/fulltile
	name = "Liquids Spawner (Water, Fulltile)"
	reagent_list = list(/datum/reagent/water = ONE_LIQUIDS_HEIGHT*LIQUID_FULLTILE_LEVEL_HEIGHT)
