/area/christmas_planet/lost_property
	name = "Lost Property"
	outdoors = FALSE
	base_lighting_alpha = 85
	base_lighting_color = "#91a6cb"

/// Let the cave walls hide the edges of Crimson Grid's full-size fog.
/obj/effect/realistic_fog/dense/strong/lost_property
	layer = EDGED_TURF_LOWER_LAYER

/obj/effect/realistic_fog/dense/strong/lost_property/start_drift()
	animate(src, pixel_x = rand(-96, 96), pixel_y = rand(-96, 96), transform = turn(matrix(), rand(0, 360)), alpha = rand(alpha_lower, alpha_upper), time = rand(10, 20) SECONDS, loop = -1)
	animate(pixel_x = 0, pixel_y = 0, transform = null, alpha = rand(alpha_lower, alpha_upper), time = rand(10, 20) SECONDS)

/// The drift is scenery. Keep it out of the encounter landing sites.
/obj/effect/decal/chute_drift
	name = "suspiciously soft snowdrift"
	desc = "There are several person-shaped dents in the snow."
	icon = 'modular_aphelion/modules/christmas_planet/icons/winter.dmi'
	icon_state = "drift_tracks"
	pixel_x = -16
	pixel_y = -8

/obj/effect/christmas_flight/chute
	arc_height = 16

/obj/structure/christmas_chute
	abstract_type = /obj/structure/christmas_chute
	anchored = TRUE
	resistance_flags = INDESTRUCTIBLE | FIRE_PROOF | LAVA_PROOF | ACID_PROOF
	/// The other end in this copy of the village.
	var/obj/structure/christmas_chute/other

/obj/structure/christmas_chute/Destroy(force)
	other = null
	return ..()

/obj/structure/christmas_chute/proc/link_to(obj/structure/christmas_chute/destination)
	other = destination
	RegisterSignal(destination, COMSIG_QDELETING, PROC_REF(clear_destination))

/obj/structure/christmas_chute/proc/clear_destination()
	SIGNAL_HANDLER
	other = null

/obj/structure/christmas_chute/attack_hand(mob/living/user, list/modifiers)
	. = ..()
	if(!. && istype(user))
		return climb(user)

/obj/structure/christmas_chute/mouse_drop_receive(atom/dropping, mob/living/user, params)
	if(dropping == user && istype(user))
		return climb(user)
	return ..()

/obj/structure/christmas_chute/proc/climb(mob/living/user)
	if(!other || !isturf(user.loc) || user.buckled || user.anchored || user.throwing || !user.can_perform_action(src))
		return FALSE
	if(!do_after(user, 1 SECONDS, target = src) || !other || user.buckled || user.anchored || user.throwing)
		return FALSE
	user.stop_pulling()
	if(!emerge(user))
		return FALSE
	for(var/mob/living/basic/pet/figgy/figgy in range(10, src))
		if(get_area(figgy) == get_area(src) && figgy.ready() && figgy.ai_controller.blackboard[BB_CURRENT_PET_TARGET] == user)
			emerge(figgy, 17)
	return TRUE

/// The returning visitor stands on the bin tile until they walk out.
/obj/structure/christmas_chute/proc/emerge(mob/living/user, height = 5)
	if(!user.forceMove(other.loc))
		return FALSE
	user.AddElement(/datum/element/peeking_from_bin, height)
	to_chat(user, span_notice("You climb your way through the hole, and poke your head out...huh."))
	return TRUE

/datum/element/peeking_from_bin/Attach(mob/living/visitor, height)
	. = ..()
	if(!isliving(visitor))
		return ELEMENT_INCOMPATIBLE
	// Keep boots above the barrel's tapered bottom until the visitor steps out.
	visitor.add_offsets(type, z_add = height, animate = FALSE)
	RegisterSignal(visitor, COMSIG_MOVABLE_MOVED, PROC_REF(step_out))

/datum/element/peeking_from_bin/proc/step_out(mob/living/visitor)
	SIGNAL_HANDLER
	visitor.RemoveElement(type)

/datum/element/peeking_from_bin/Detach(mob/living/visitor)
	UnregisterSignal(visitor, COMSIG_MOVABLE_MOVED)
	visitor.remove_offsets(type)
	return ..()

/obj/structure/christmas_chute/bin
	name = "wooden trash bin"
	desc = "A wooden bin with a black bag inside. Where does it all go?"
	icon = 'modular_aphelion/modules/christmas_planet/icons/wooden_bin.dmi'
	icon_state = "trashbin"
	density = TRUE
	layer = BELOW_MOB_LAYER

/// Extra village entrances share the cave, but only the original bin receives returning visitors.
/obj/structure/christmas_chute/bin/one_way
	desc = "A wooden bin with a black bag inside. A little arrow points down the chute."

/obj/structure/christmas_chute/bin/Initialize(mapload)
	. = ..()
	add_overlay(mutable_appearance(icon, "front", ABOVE_MOB_LAYER))

/obj/structure/christmas_chute/bin/examine(mob/user)
	. = ..()
	. += span_info("Use an item on the bin to throw it away. You could probably [EXAMINE_HINT("climb in")] with an empty hand.")

/obj/structure/christmas_chute/bin/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!other || tool.anchored || !user.can_perform_action(src))
		return ITEM_INTERACT_BLOCKING
	// A normal transfer would animate the item flying across the village.
	if(!user.transferItemToLoc(tool, get_step(other, EAST), animated = FALSE))
		return ITEM_INTERACT_BLOCKING
	return ITEM_INTERACT_SUCCESS

/obj/structure/christmas_chute/bin/mouse_drop_receive(atom/dropping, mob/living/user, params)
	if(!isitem(dropping))
		return ..()
	var/obj/item/rubbish = dropping
	if(user.is_holding(rubbish))
		return item_interaction(user, rubbish)
	if(other && isturf(rubbish.loc) && !rubbish.anchored && user.can_perform_action(rubbish) && user.can_perform_action(src))
		return rubbish.forceMove(get_step(other, EAST))

/obj/structure/christmas_chute/bin/emerge(mob/living/user)
	var/turf/landing = get_ranged_target_turf(other, EAST, 6)
	if(!(locate(/obj/effect/decal/chute_drift) in landing) || landing.is_blocked_turf())
		balloon_alert(user, "something's stuck!")
		return FALSE
	new /obj/effect/christmas_flight/chute(other.loc, user, landing)
	return istype(user.loc, /obj/effect/christmas_flight/chute)

/obj/structure/christmas_chute/hole
	name = "hole in the wall"
	desc = "You can feel a breeze rushing through the gap. Looks big enough to squeeze through."
	icon = 'modular_aphelion/modules/christmas_planet/icons/chute.dmi'
	icon_state = "hole"
	pixel_x = -22
	layer = ON_EDGED_TURF_LAYER
	light_range = 3
	light_power = 0.8
	light_color = /obj/structure/christmas_lantern::light_color

/obj/structure/christmas_chute/hole/Initialize(mapload)
	. = ..()
	add_overlay(emissive_appearance(icon, "glow", src))
	return INITIALIZE_HINT_LATELOAD

/obj/structure/christmas_chute/hole/LateInitialize()
	var/datum/turf_reservation/village = SSmapping.get_reservation_from_turf(loc)
	for(var/turf/ground as anything in village?.reserved_turfs)
		var/obj/structure/christmas_chute/bin/bin = locate() in ground
		if(!bin)
			continue
		bin.link_to(src)
		if(!istype(bin, /obj/structure/christmas_chute/bin/one_way))
			link_to(bin)
