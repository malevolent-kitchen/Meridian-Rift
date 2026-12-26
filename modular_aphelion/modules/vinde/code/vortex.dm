/// A stationary column repeatedly catches new material. It releases an
/// existing flight as soon as a wall or another current takes it out of reach.
/obj/effect/temp_visual/wind_vortex/column
	name = "updraft"
	icon = 'modular_aphelion/modules/vinde/icons/channels.dmi'
	icon_state = "updraft"
	pixel_x = -32
	pixel_y = -8
	blocks_emissive = EMISSIVE_BLOCK_NONE
	duration = 4 SECONDS
	randomdir = FALSE
	/// The current records each flight here to prevent a second pickup after another cast takes control.
	var/list/riders
	/// Each update adds one to this counter. The column sweeps on even counts.
	var/beat = 0

/obj/effect/temp_visual/wind_vortex/column/Initialize(mapload)
	. = ..()
	var/turf/open/center = loc
	if(!istype(center))
		return INITIALIZE_HINT_QDEL
	spin_up(center)

/obj/effect/temp_visual/wind_vortex/column/proc/spin_up(turf/open/center)
	riders = list()
	color = "#b7ecff"
	center.wind_sound(dir, 3, "draw")
	sweep(center)
	alpha = 0
	animate(src, alpha = 235, time = 0.25 SECONDS)
	animate(time = duration - 0.65 SECONDS)
	animate(alpha = 0, time = 0.4 SECONDS)
	START_PROCESSING(SSfastprocess, src)

/obj/effect/temp_visual/wind_vortex/column/Destroy(force)
	if(riders)
		STOP_PROCESSING(SSfastprocess, src)
		release_sheets()
	return ..()

/obj/effect/temp_visual/wind_vortex/column/proc/release_sheets()
	for(var/datum/component/wind_flight/flight as anything in riders)
		if(QDELETED(flight) || flight.column != src)
			continue
		flight.column = null
		// Keep the velocity, spin and height for a natural release.
		flight.mode = null
	riders = null

/obj/effect/temp_visual/wind_vortex/column/process(seconds_per_tick)
	var/turf/open/center = loc
	if(!istype(center))
		qdel(src)
		return
	if(++beat % 2)
		return
	var/list/connected = sweep(center)
	for(var/datum/component/wind_flight/flight as anything in riders)
		if(QDELETED(flight) || flight.column != src)
			continue
		var/obj/paper = flight.parent
		if(connected[paper.loc])
			continue
		flight.column = null
		flight.mode = null

/obj/effect/temp_visual/wind_vortex/column/proc/sweep(turf/open/center)
	center.lift_wind_debris(NORTH, 2)
	return center.launch_wind("updraft", 1, column = src)
