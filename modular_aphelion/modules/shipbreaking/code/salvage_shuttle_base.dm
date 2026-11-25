#define SALVAGE_SHUTTLE_STRINGS "aphelion/salvage_shuttle.json"

#define SALVAGE_SHUTTLE_OLDEST_PRODUCED (1990 + STATION_YEAR_OFFSET)
#define SALVAGE_SHUTTLE_NEWEST_PRODUCED (2004 + STATION_YEAR_OFFSET)
#define SALVAGE_SHUTTLE_LATEST_USED (2025 + STATION_YEAR_OFFSET)

/// Percent chance per open floor turf to spawn a dust decal when a salvage ship loads.
#define SALVAGE_CONDITION_DUST_CHANCE 14
/// Percent chance per open floor turf to spawn an ash decal when a salvage ship loads.
#define SALVAGE_CONDITION_ASH_CHANCE 5
/// Percent chance per open floor turf to spawn a cobweb decal when a salvage ship loads.
#define SALVAGE_CONDITION_COBWEB_CHANCE 3
/// Percent chance per light fixture to arrive dead (broken or burned out) on a salvage ship.
#define SALVAGE_CONDITION_LIGHT_DEAD_CHANCE 30
/// Share of dead lights that burn out instead of smashing.
#define SALVAGE_CONDITION_LIGHT_BURNED_SHARE 35
/// Percent chance per wall turf to arrive rusted on a salvage ship.
#define SALVAGE_CONDITION_WALL_RUST_CHANCE 40
/// Percent chance per open floor turf to arrive rusted while keeping its tile.
#define SALVAGE_CONDITION_FLOOR_RUST_CHANCE 20
/// Percent chance per ship to leave a dried-blood-and-remains cluster behind.
#define SALVAGE_CONDITION_REMAINS_CHANCE 40

/datum/map_template/shuttle/salvage_scrap
	name = "DEBUG: Salvage Shuttle Basetype"
	description = "Surely there would be a ship here."
	shuttle_id = "shuttle_salvage_scrap"
	port_id = "salvage"
	prefix = "_maps/shuttles/nova/salvage/"
	who_can_purchase = null
	width = 35
	height = 24
	/// Is this ship going to show up in the random ships from the salvage controller?
	var/shows_up_as_salvage = TRUE
	/// The name of the ship before it got abandoned, randomized if null
	var/prior_name = null
	/// A general ship class, similarly shaped ships should have the same class to help players
	var/ship_class = "UNKNOWN"
	/// What the ship was doing before it got abandoned, tells players what to expect inside the ship
	var/prior_usage = "BEING BROKEN"
	/// Overridden by prior_owner_type if set, subtypes of datums in this list will be picked randomly for a shuttle owner
	var/list/random_owner_types = list()
	/// Type of the owner the ship had before it was salvage, randomized if null
	var/datum/shipbreaking_owner/prior_owner_type = null
	/// Operation date, "(year) to (year)", randomized if empty
	var/prior_date = null
	/// What kind of hazards the crews could expect to be in the ship, unknown by default
	var/list/ship_hazards = list()

/**
 * Rolls this load's ship name, prior owner and operating dates, keeping any the ship type sets.
 */
/datum/map_template/shuttle/salvage_scrap/proc/roll_history()
	prior_name = initial(prior_name) || pick_list_replacements(SALVAGE_SHUTTLE_STRINGS, "ship_name")
	prior_owner_type = initial(prior_owner_type)
	if(!prior_owner_type)
		var/list/random_owner_subtypes = list()
		for(var/datum/shipbreaking_owner/past_owner_type as anything in random_owner_types)
			random_owner_subtypes += subtypesof(past_owner_type)
		prior_owner_type = pick(random_owner_subtypes)
	prior_date = initial(prior_date) || "[rand(SALVAGE_SHUTTLE_OLDEST_PRODUCED, SALVAGE_SHUTTLE_NEWEST_PRODUCED)] to [rand(SALVAGE_SHUTTLE_NEWEST_PRODUCED, SALVAGE_SHUTTLE_LATEST_USED)]"

/**
 * Paints the ship in its prior owner's colours, then wears it down: scatters dust, ash and cobweb
 * decals across open floors, rusts a share of walls and floors, kills a share of light fixtures, and
 * rarely leaves a dried-blood-and-remains cluster behind. Call once after the ship docks.
 *
 * Arguments:
 * - shuttle_areas: assoc list of the areas the docked ship holds.
 */
/datum/map_template/shuttle/salvage_scrap/proc/apply_abandoned_condition(list/shuttle_areas)
	var/static/list/primary_colour_types = typecacheof(list(
		/obj/structure/shuttle_decoration/wall_plate/nanocarbon/diagonal/primary_colour,
		/obj/structure/shuttle_decoration/wall_plate/nanocarbon/primary_colour,
		/turf/closed/wall/mineral/nanocarbon/nodiagonal/primary_colour,
		/turf/closed/wall/mineral/nanocarbon/primary_colour,
		/turf/open/floor/plating/nanocarbon/exterior/primary_colour,
	))
	var/static/list/secondary_colour_types = typecacheof(list(
		/obj/structure/shuttle_decoration/wall_plate/nanocarbon/diagonal/secondary_colour,
		/obj/structure/shuttle_decoration/wall_plate/nanocarbon/secondary_colour,
		/turf/closed/wall/mineral/nanocarbon/nodiagonal/secondary_colour,
		/turf/closed/wall/mineral/nanocarbon/secondary_colour,
		/turf/open/floor/plating/nanocarbon/exterior/secondary_colour,
	))
	var/datum/shipbreaking_owner/owner_type = prior_owner_type
	var/primary_colour = owner_type::ship_primary_colour
	var/secondary_colour = owner_type::ship_secondary_colour
	var/list/turf/open/floor/ship_floors = list()
	for(var/area/shuttle_area as anything in shuttle_areas)
		for(var/list/zlevel_turfs as anything in shuttle_area.get_zlevel_turf_lists())
			for(var/turf/ship_turf as anything in zlevel_turfs)
				for(var/atom/ship_part as anything in ship_turf.contents + ship_turf)
					if(primary_colour_types[ship_part.type])
						ship_part.color = primary_colour
					else if(secondary_colour_types[ship_part.type])
						ship_part.color = secondary_colour
				if(iswallturf(ship_turf))
					if(prob(SALVAGE_CONDITION_WALL_RUST_CHANCE))
						ship_turf.rust_turf()
					continue
				if(!isfloorturf(ship_turf))
					continue
				ship_floors += ship_turf
				if(prob(SALVAGE_CONDITION_FLOOR_RUST_CHANCE))
					ship_turf.AddElement(/datum/element/rust)
				if(prob(SALVAGE_CONDITION_DUST_CHANCE))
					new /obj/effect/decal/cleanable/dirt/dust(ship_turf)
				if(prob(SALVAGE_CONDITION_ASH_CHANCE))
					new /obj/effect/decal/cleanable/ash(ship_turf)
				if(prob(SALVAGE_CONDITION_COBWEB_CHANCE))
					var/obj/effect/decal/cleanable/cobweb/cobweb_type = pick(/obj/effect/decal/cleanable/cobweb, /obj/effect/decal/cleanable/cobweb/cobweb2)
					new cobweb_type(ship_turf)
				for(var/obj/machinery/light/ship_light in ship_turf)
					if(!prob(SALVAGE_CONDITION_LIGHT_DEAD_CHANCE))
						continue
					if(prob(SALVAGE_CONDITION_LIGHT_BURNED_SHARE))
						ship_light.burn_out()
					else
						ship_light.break_light_tube(skip_sound_and_sparks = TRUE)
	if(!length(ship_floors))
		return
	if(prob(SALVAGE_CONDITION_REMAINS_CHANCE))
		var/turf/open/floor/remains_turf = pick(ship_floors)
		new /obj/effect/decal/cleanable/blood/old(remains_turf)
		new /obj/effect/decal/remains/human(remains_turf)

/obj/docking_port/mobile/salvage
	name = "salvaged shuttle"
	shuttle_id = "shuttle_salvage_scrap"
	callTime = 15 SECONDS
	rechargeTime = 30 SECONDS
	prearrivalTime = 10 SECONDS
	preferred_direction = EAST
	dir = NORTH
	port_direction = EAST
	movement_force = list(
		"KNOCKDOWN" = 2,
		"THROW" = 0,
	)

/**
 * Checks the ship for anything that must not be deleted with it, such as living things or the nuke and its disk.
 *
 * Returns:
 * - boolean: TRUE when nothing aboard stops the ship being cleared.
 */
/obj/docking_port/mobile/salvage/proc/check_blacklist()
	var/static/list/removal_blacklist = typecacheof(list(
		/mob/living,
		/obj/effect/mob_spawn,
		/obj/item/disk/nuclear,
		/obj/item/hilbertshotel,
		/obj/machinery/nuclearbomb,
		/obj/narsie,
		/obj/structure/blob,
		/obj/structure/guardian_beacon,
		/obj/tear_in_reality,
	))
	for(var/area/shuttle_area as anything in shuttle_areas)
		for (var/list/zlevel_turfs as anything in shuttle_area.get_zlevel_turf_lists())
			for(var/turf/shuttle_turf as anything in zlevel_turfs)
				for(var/atom/passenger in shuttle_turf.get_all_contents())
					if((is_type_in_typecache(passenger, removal_blacklist) || HAS_TRAIT(passenger, TRAIT_BANNED_FROM_CARGO_SHUTTLE)) && !istype(passenger, /obj/docking_port))
						return FALSE
	return TRUE

/area/shuttle/salvaged_shuttle
	name = "Shuttle Salvage"
	requires_power = TRUE
	always_unpowered = FALSE
	power_equip = FALSE
	power_light = FALSE
	power_environ = TRUE
	power_apc_charge = FALSE
	default_gravity = ZERO_GRAVITY
	area_flags = NO_GRAVITY
	area_limited_icon_smoothing = /area/shuttle/salvaged_shuttle

#undef SALVAGE_SHUTTLE_STRINGS
#undef SALVAGE_SHUTTLE_OLDEST_PRODUCED
#undef SALVAGE_SHUTTLE_NEWEST_PRODUCED
#undef SALVAGE_SHUTTLE_LATEST_USED
#undef SALVAGE_CONDITION_DUST_CHANCE
#undef SALVAGE_CONDITION_ASH_CHANCE
#undef SALVAGE_CONDITION_COBWEB_CHANCE
#undef SALVAGE_CONDITION_LIGHT_DEAD_CHANCE
#undef SALVAGE_CONDITION_LIGHT_BURNED_SHARE
#undef SALVAGE_CONDITION_WALL_RUST_CHANCE
#undef SALVAGE_CONDITION_FLOOR_RUST_CHANCE
#undef SALVAGE_CONDITION_REMAINS_CHANCE
