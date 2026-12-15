//Structure as this doesn't need any power to work
/obj/structure/drain
	name = "drain"
	icon = 'modular/modules/liquids/icons/obj/structures/drains.dmi'
	icon_state = "drain"
	desc = "Drainage inlet embedded in the floor to prevent flooding."
	resistance_flags = LAVA_PROOF | FIRE_PROOF | ACID_PROOF
	density = FALSE
	layer = GAS_SCRUBBER_LAYER
	anchored = TRUE
	var/datum/liquid_port/port
	var/drain_flat = 5
	var/drain_percent = 0.1
	var/welded = FALSE

/obj/structure/drain/update_icon()
	. = ..()
	if(welded)
		icon_state = "[initial(icon_state)]_welded"
	else
		icon_state = "[initial(icon_state)]"

/obj/structure/drain/welder_act(mob/living/user, obj/item/I)
	..()
	if(!I.tool_start_check(user, amount=0))
		return TRUE

	playsound(src, 'sound/items/tools/welder2.ogg', 50, TRUE)
	to_chat(user, span_notice("You start [welded ? "unwelding" : "welding"] [src]..."))
	if(I.use_tool(src, user, 20))
		to_chat(user, span_notice("You [welded ? "unweld" : "weld"] [src]."))
		set_welded(!welded)
	return TRUE

/obj/structure/drain/proc/set_welded(value)
	welded = value
	update_icon()
	update_port()

/obj/structure/drain/Initialize(mapload)
	. = ..()
	var/static/list/connections = list(
		COMSIG_TURF_LIQUIDS_CREATION = PROC_REF(update_port),
		COMSIG_TURF_LIQUIDS_CHANGE = PROC_REF(update_port),
	)
	AddElement(/datum/element/connect_loc, connections)
	RegisterSignal(src, COMSIG_MOVABLE_MOVED, PROC_REF(update_port))
	update_port()

/// Register the drain only above finite water. Both original drain rates use a two-second interval.
/obj/structure/drain/proc/update_port()
	SIGNAL_HANDLER
	var/turf/tile = loc
	if(welded || !isturf(tile) || !tile.liquids || tile.liquids.immutable || QDELETED(src))
		QDEL_NULL(port)
		return
	if(port?.tile == tile)
		return
	QDEL_NULL(port)
	port = new(tile, -drain_flat / 2)
	port.drain_fraction = drain_percent / 2

/obj/structure/drain/Destroy()
	QDEL_NULL(port)
	return ..()

/obj/structure/drain/big
	desc = "Drainage inlet embedded in the floor to prevent flooding. This one seems large."
	icon_state = "bigdrain"
	drain_percent = 0.3
	drain_flat = 15
