/// A pile consists of separate cleanables so a draft can break it up, even on a single turf.
/obj/effect/spawner/random/trash/litter
	name = "scattered papers"
	spawn_loot_count = 3
	spawn_loot_split = TRUE
	spawn_loot_split_pixel_offsets = 4
	loot = list(
		/obj/effect/decal/cleanable/litter = 5,
		/obj/effect/decal/cleanable/litter/newsprint = 3,
		/obj/effect/decal/cleanable/litter/cardboard = 1,
	)

/obj/effect/decal/cleanable/litter
	name = "paper scraps"
	desc = "Loose sheets covered in faded print."
	icon = 'modular_aphelion/modules/vinde/icons/trash.dmi'
	icon_state = "paper1"
	random_icon_states = list("paper1", "paper2", "paper3", "paper4", "paper5", "paper6")
	mergeable_decal = FALSE
	// A single explicit flight path also works for a piece created and moved in the same tick.
	animate_movement = NO_STEPS
	appearance_flags = LONG_GLIDE
	/// This reference height in pixels sets the lift profile of the litter. Higher values give lighter pieces.
	var/wind_height = 32
	/// This key selects one of five loose shapes or one of twelve masks from six torn piles.
	var/paper_shape

/obj/effect/decal/cleanable/litter/Initialize(mapload)
	. = ..()
	if(. != INITIALIZE_HINT_QDEL)
		RegisterSignal(src, COMSIG_MOVABLE_RESISTED_SPACEWIND, PROC_REF(on_spacewind))

/// Floor decals stay anchored for normal interactions. Spacewind signals anchored objects separately.
/obj/effect/decal/cleanable/litter/proc/on_spacewind(datum/source, difference, direction)
	SIGNAL_HANDLER
	if(difference < 5 || !(direction in GLOB.cardinals) || !istype(loc, /turf/open) || !catches_wind())
		return
	last_high_pressure_movement_air_cycle = SSair.times_fired
	// Wait until LINDA has signalled every decal before moving any into a group.
	if(type == /obj/effect/decal/cleanable/litter/scrap || type == /obj/effect/decal/cleanable/litter)
		return COMPONENT_WIND_DEBRIS
	ride_draft(direction, 3, direction, "spacewind")

/// Peel off a visible sheet on the first gust. Both pieces use the original tile canvas
/// and offsets. Their new icon states are empty, so a fan can never subdivide them again.
/obj/effect/decal/cleanable/litter/ride_draft(direction, strength, wind_direction, motion = "puff", datum/door_gust/gust, list/companions)
	var/turf/open/origin = loc
	// Pressure fronts split the pile at contact, after checking the path again.
	if(!gust && strength >= 2 && type == /obj/effect/decal/cleanable/litter && icon_state)
		var/list/loose = companions ? list() : null
		var/obj/effect/decal/cleanable/litter/scrap = separate_sheet(companions, loose)
		if(scrap)
			var/side = turn(wind_direction, pick(-90, 90))
			if(motion != "puff" || direction != wind_direction)
				side = wind_direction
			else if(!LAZYACCESS(origin.atmos_adjacent_turfs, get_step(origin, side)))
				side = REVERSE_DIR(side)

			scrap.ride_draft(side, strength, wind_direction, motion, companions = loose)
	return ..()

/obj/effect/decal/cleanable/litter/proc/separate_sheet(list/companions, list/loose)
	if(!icon_state || type != /obj/effect/decal/cleanable/litter)
		return
	var/list/pieces = split_paper()
	if(!pieces)
		return
	var/obj/effect/decal/cleanable/litter/scrap = new(loc)
	if(QDELETED(scrap))
		return
	paper_shape = pieces[3]
	scrap.paper_shape = paper_shape + 1
	icon = pieces[1]
	icon_state = ""
	scrap.icon = pieces[2]
	scrap.icon_state = ""
	scrap.wind_height = 52
	scrap.pixel_x = pixel_x
	scrap.pixel_y = pixel_y
	scrap.last_high_pressure_movement_air_cycle = SSair.times_fired
	// Split the other piles only on contact. Their lighter halves follow the
	// new sheet, never the slower base, and each cleanable survives the flight.
	for(var/obj/effect/decal/cleanable/litter/pile as anything in companions)
		if(QDELETED(pile) || pile.loc != loc || pile.GetComponent(/datum/component/wind_flight) || !pile.catches_wind())
			continue
		var/obj/part = pile.separate_sheet()
		if(part)
			loose += part
	return scrap

/// Sheet edges in BYOND's bottom-left coordinates, traced on the six original 32px piles.
/// Only twelve small icons are ever built. The two masks partition the source exactly.
/obj/effect/decal/cleanable/litter/proc/split_paper()
	/// Each original icon state maps to the two complementary masks and the first sprite key for the pair.
	var/static/list/cache = list()
	if(cache[icon_state])
		return cache[icon_state]
	var/list/bounds
	switch(icon_state)
		if("paper1")
			bounds = list(1, 16, 14, 32)
		if("paper2")
			bounds = list(1, 17, 32, 32)
		if("paper3")
			bounds = list(23, 12, 32, 18)
		if("paper4")
			bounds = list(1, 1, 9, 32)
		if("paper5")
			bounds = list(18, 14, 32, 32)
		if("paper6")
			bounds = list(15, 16, 32, 32)
		else
			return
	var/icon/base = icon(icon, icon_state)
	var/icon/sheet = icon(base)
	sheet.Crop(arglist(bounds))
	base.DrawBox(null, bounds[1], bounds[2], bounds[3], bounds[4])
	var/icon/canvas = icon(base)
	canvas.DrawBox(null, 1, 1, 32, 32)
	canvas.Blend(sheet, ICON_OVERLAY, bounds[1], bounds[2])
	// The six source states are paper1 through paper6. Reserve adjacent
	// sprite keys for the base and its lighter half, starting at six.
	cache[icon_state] = list(base, canvas, 4 + 2 * text2num(copytext(icon_state, 6)))
	return cache[icon_state]

/obj/effect/decal/cleanable/litter/newsprint
	name = "discarded newsprint"
	wind_height = 24
	desc = "Yesterday's headlines."
	icon_state = "trash1"
	random_icon_states = list("trash1", "trash2", "trash3", "trash4", "trash5", "trash6", "trash7", "trash8", "trash9", "trash10")

/obj/effect/decal/cleanable/litter/cardboard
	name = "scrap cardboard"
	wind_height = 6
	desc = "A flattened box, creased along its old folds."
	icon_state = "cardboard1"
	random_icon_states = list("cardboard1", "cardboard2", "cardboard3", "cardboard4", "cardboard5")

/// The five individual newsprint fragments used in The Crossing, centered on their pivots.
/obj/effect/decal/cleanable/litter/scrap
	name = "loose paper scrap"
	icon = 'modular_aphelion/modules/vinde/icons/kinetic.dmi'
	icon_state = "sheet1"
	random_icon_states = null
	wind_height = 52
	/// This index selects a shape and gives the scrap the same flutter pattern on each flight.
	var/sequence
	/// The scrap keeps this relative mass across flights so that its size and response stay consistent.
	var/mass
	/// The scrap keeps its final angle in radians until the next flight.
	var/roll

/obj/effect/decal/cleanable/litter/scrap/Initialize(mapload, index)
	. = ..()
	sequence = isnull(index) ? rand(0, 16) : index
	paper_shape = sequence % 5 + 1
	icon_state = "sheet[paper_shape]"
	mass = rand(580, 1200) / 1000
	roll = rand(0, 5000) / 1000
	transform = turn(matrix(0.8 + mass * 0.16, 0.95, MATRIX_SCALE), TODEGREES(roll))

/// Same count, footprint and fragment sequence as the prototype, centered on the aim point.
/obj/effect/spawner/wind_scraps
	name = "windblown scraps"
	icon = 'modular_aphelion/modules/vinde/icons/kinetic.dmi'
	icon_state = "sheet1"

/obj/effect/spawner/wind_scraps/Initialize(mapload)
	. = ..()
	var/turf/open/center = get_turf(src)
	if(!istype(center))
		return INITIALIZE_HINT_QDEL
	for(var/i in 0 to 16)
		var/dx = rand(-44, 61)
		var/dy = rand(-22, 19)
		var/turf/open/ground = locate(x + round(dx / 32, 1), y + round(dy / 32, 1), z)
		if(!istype(ground) || !center.wind_path_to(ground))
			continue
		var/obj/effect/decal/cleanable/litter/scrap/piece = new(ground, i)
		piece.pixel_x = dx - (ground.x - x) * 32
		piece.pixel_y = dy - (ground.y - y) * 32
	return INITIALIZE_HINT_QDEL
