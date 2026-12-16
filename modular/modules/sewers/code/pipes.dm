// A pipe run is just scenery. Only open valves have a simulation cost.
/obj/structure/sewer_pipe
	name = "sewer pipes"
	desc = "A pair of corroded pipes."
	icon = 'modular/modules/sewers/icons/pipes.dmi'
	icon_state = "piping1"
	anchored = TRUE
	layer = ABOVE_ALL_MOB_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/obj/structure/sewer_pipe/valve
	name = "inlet valve"
	desc = "Turn the wheel to feed water into the channel."
	icon = 'modular/modules/sewers/effects/valves.dmi'
	icon_state = "inlet"
	base_icon_state = "inlet"
	pixel_w = -8
	pixel_z = -8
	mouse_opacity = MOUSE_OPACITY_OPAQUE
	/// Signed flow in units per second, on this tile.
	var/rate = 100
	var/datum/liquid_port/port

/obj/structure/sewer_pipe/valve/outlet
	name = "outlet valve"
	desc = "Turn the wheel to drain the channel."
	icon_state = "outlet"
	base_icon_state = "outlet"
	rate = -100

/obj/structure/sewer_pipe/valve/flush
	name = "bay flush inlet"
	desc = "A grated outlet from the wash main. The junction cabinet opens both feeds together."
	icon = 'modular/modules/sewers/icons/dressing/grate.dmi'
	icon_state = "grate_round-rust"
	base_icon_state = null
	plane = FLOOR_PLANE
	layer = BELOW_CATWALK_LAYER
	pixel_w = 0
	pixel_z = 0

/obj/structure/sewer_pipe/valve/examine(mob/user)
	. = ..()
	. += span_notice("The valve is [port ? "open" : "closed"].")

/obj/structure/sewer_pipe/valve/interact(mob/user)
	if(port)
		close_valve()
	else if(!open_valve())
		balloon_alert(user, "valve blocked!")
		return TRUE
	playsound(src, 'sound/effects/valve_opening.ogg', 50, TRUE)
	balloon_alert_to_viewers(port ? "valve opened" : "valve closed")
	return TRUE

/// Hand operation and the junction cabinet both connect the same physical valve.
/obj/structure/sewer_pipe/valve/proc/open_valve()
	if(port || !isturf(loc) || !SSliquids.region_tile(loc, LIQUID_HEIGHT_CONSIDER_FULL_TILE))
		return FALSE
	port = new(loc, rate)
	if(base_icon_state)
		RegisterSignal(port, COMSIG_LIQUID_PORT_TRANSFER, PROC_REF(show_flow))
		icon_state = "[base_icon_state]_open"
	return TRUE

/// A blocked inlet or a dry outlet stays open without showing water moving.
/obj/structure/sewer_pipe/valve/proc/show_flow(datum/liquid_port/source, amount)
	SIGNAL_HANDLER
	var/strength = amount >= LIQUID_FLOW_FAST_ON * LIQUID_STEP_SECONDS ? "rush" : "trickle"
	flick("[base_icon_state]_[strength]", src)

/obj/structure/sewer_pipe/valve/proc/close_valve()
	QDEL_NULL(port)
	flick(null, src)
	icon_state = initial(icon_state)

/obj/structure/sewer_pipe/valve/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change)
	. = ..()
	if(port)
		close_valve()

/obj/structure/sewer_pipe/valve/Destroy()
	QDEL_NULL(port)
	return ..()
