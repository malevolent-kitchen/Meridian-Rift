/datum/award/achievement/boss/snow_big_deal
	name = "Do You Want to Unbuild a Snowman?"
	desc = "Defeated the snow anomaly."
	database_id = "Snow Big Deal"
	icon = 'modular_aphelion/modules/christmas_planet/icons/achievements.dmi'
	icon_state = "snow_big_deal"

/// A visitor can hug the snowman until the storm gathers again.
/obj/structure/christmas_snowman
	name = "tiny snowman"
	desc = "It looks like it's seen better days."
	icon = 'modular_aphelion/modules/christmas_planet/icons/snowdrop.dmi'
	icon_state = "small"
	layer = ABOVE_MOB_LAYER
	anchored = TRUE
	density = FALSE
	resistance_flags = INDESTRUCTIBLE | FIRE_PROOF | LAVA_PROOF | ACID_PROOF
	var/obj/structure/christmas_snow_anomaly/storm
	/// Snapshot of nearby visitors until the music resolves.
	var/list/winners
	var/ready = FALSE

/obj/structure/christmas_snowman/Initialize(mapload, obj/structure/christmas_snow_anomaly/giant, list/riders)
	. = ..()
	if(!giant)
		return INITIALIZE_HINT_QDEL
	storm = giant
	transform = matrix().Scale(2)
	pixel_z = 3
	var/mutable_appearance/glow = mutable_appearance(icon, "warm")
	glow.transform = matrix().Scale(1.3)
	underlays += glow
	for(var/mob/living/rider in riders)
		LAZYSET(winners, rider, rider.ckey)
	addtimer(CALLBACK(src, PROC_REF(startle)), 1.5 SECONDS, TIMER_DELETE_ME)
	addtimer(CALLBACK(src, PROC_REF(coalesce)), 10 MINUTES, TIMER_DELETE_ME)

/obj/structure/christmas_snowman/Destroy()
	if(storm?.snowman == src)
		storm.stream.stop_track()
		storm.snowman = null
		storm.alpha = 255
	storm = null
	winners = null
	return ..()

/obj/structure/christmas_snowman/proc/startle()
	if(ready || icon_state != "small")
		return
	icon_state = "up"
	new /obj/effect/temp_visual/christmas_surprise(loc)
	animate(src, pixel_w = 3, time = 0.05 SECONDS, loop = 5)
	animate(pixel_w = -3, time = 0.1 SECONDS)
	animate(pixel_w = 0, time = 0.05 SECONDS)
	addtimer(CALLBACK(src, PROC_REF(settle)), 1 SECONDS, TIMER_DELETE_ME)

/obj/structure/christmas_snowman/proc/settle()
	if(icon_state != "up" || ready)
		return
	ready = TRUE
	icon_state = "small"
	underlays.Cut()
	storm.stream.stop_track()
	var/list/eligible = winners
	winners = null
	for(var/mob/living/rider as anything in eligible)
		if(!QDELETED(rider) && rider.stat != DEAD && rider.client && rider.client.ckey == eligible[rider])
			rider.client.give_award(/datum/award/achievement/boss/snow_big_deal, rider)

/obj/structure/christmas_snowman/attack_hand(mob/living/user, list/modifiers)
	. = ..()
	if(. || !ready || !user.can_perform_action(src) || !Adjacent(user))
		return
	user.visible_message(span_notice("[user] hugs [src]."), span_notice("You hug [src]. He pats a little snowball into your hand."))
	new /obj/effect/temp_visual/heart(loc)
	user.put_in_hands(new /obj/item/toy/snowball(loc))
	return TRUE

/// Fade the sleeping drift back in around the snowman. All timers die with him.
/obj/structure/christmas_snowman/proc/coalesce()
	ready = FALSE
	animate(src, transform = matrix().Scale(0.45), alpha = 0, time = 1 SECONDS, easing = SINE_EASING)
	animate(storm, alpha = 255, time = 1 SECONDS, easing = SINE_EASING)
	QDEL_IN(src, 1 SECONDS)

/obj/effect/temp_visual/christmas_surprise
	icon = 'modular_aphelion/modules/christmas_planet/icons/snow_wake.dmi'
	icon_state = "surprise"
	pixel_x = -16
	pixel_y = 8
	layer = ABOVE_ALL_MOB_LAYER
	duration = 1 SECONDS
	randomdir = FALSE

/obj/effect/temp_visual/christmas_surprise/Initialize(mapload)
	. = ..()
	animate(src, pixel_y = 20, time = 0.15 SECONDS, easing = QUAD_EASING | EASE_OUT)
	animate(pixel_y = 15, time = 0.2 SECONDS, easing = SINE_EASING)
	animate(pixel_y = 15, time = 0.45 SECONDS)
	animate(pixel_y = 19, alpha = 0, time = 0.2 SECONDS)
