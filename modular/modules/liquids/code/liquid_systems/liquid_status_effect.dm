/datum/status_effect/water_affected
	id = "wateraffected"
	alert_type = null
	duration = STATUS_EFFECT_PERMANENT
	/// Depth band in contact with the owner. NONE indicates that the owner is above the liquid.
	var/depth = NONE
	/// Remove only the status from this source. Another source can also cause immersion.
	var/datum/status_effect/swimming/swimming
	/// Null above water. Movement between flooded tiles must preserve the timer.
	var/breath_hold_until
	var/previous_sound_environment
	/// Register once per mob. The same callbacks apply on each wet tile.
	var/static/list/contact_changes = list(
		COMSIG_MOVABLE_MOVED,
		COMSIG_LIVING_SET_BODY_POSITION,
		COMSIG_MOVETYPE_FLAG_ENABLED,
		COMSIG_MOVETYPE_FLAG_DISABLED,
		COMSIG_MOVABLE_POST_THROW,
		COMSIG_MOVABLE_THROW_LANDED,
		COMSIG_MOB_BUCKLED,
		COMSIG_MOB_UNBUCKLED,
		SIGNAL_ADDTRAIT(TRAIT_MOB_ELEVATED),
		SIGNAL_REMOVETRAIT(TRAIT_MOB_ELEVATED),
		COMSIG_LIVING_DEATH,
		COMSIG_LIVING_REVIVE,
	)

/datum/status_effect/water_affected/on_apply()
	if(iscarbon(owner))
		RegisterSignals(owner, contact_changes, PROC_REF(update_depth))
	else
		// Other living mobs leave the electrical contact list when they move.
		tick_interval = STATUS_EFFECT_NO_TICK
		RegisterSignal(owner, COMSIG_MOVABLE_MOVED, PROC_REF(update_depth))
	update_depth()
	return !QDELETED(src)

/datum/status_effect/water_affected/Destroy()
	// Owner deletion can bypass on_remove().
	SSliquids.waders -= src
	return ..()

/datum/status_effect/water_affected/on_remove()
	UnregisterSignal(owner, iscarbon(owner) ? contact_changes : COMSIG_MOVABLE_MOVED)
	if(iscarbon(owner))
		set_depth(NONE)

/datum/status_effect/water_affected/proc/touching_liquid()
	var/above_water = (owner.movement_type & (MOVETYPES_NOT_TOUCHING_GROUND | PHASING)) || HAS_TRAIT(owner, TRAIT_MOB_ELEVATED)
	return owner.stat != DEAD && !above_water && !owner.throwing && !isvehicle(owner.buckled) && !ismob(owner.buckled)

/datum/status_effect/water_affected/proc/update_depth()
	SIGNAL_HANDLER
	var/turf/tile = owner.loc
	if(!isturf(tile) || tile.liquids?.liquid_state < LIQUID_STATE_ANKLES)
		qdel(src)
		return
	if(tile.liquids.immutable)
		if(!iscarbon(owner))
			qdel(src)
			return
		SSliquids.waders -= src
	else
		SSliquids.waders[src] = TRUE
	if(iscarbon(owner))
		set_depth(touching_liquid() ? tile.liquids.liquid_state : NONE)

/// The swim effect controls stamina. This status tracks contact. The breathe() proc controls oxygen loss.
/datum/status_effect/water_affected/proc/set_depth(new_depth)
	if(depth != new_depth)
		if(depth >= LIQUID_STATE_SHOULDERS && new_depth < LIQUID_STATE_SHOULDERS)
			QDEL_NULL(swimming)
			REMOVE_TRAIT(owner, TRAIT_IMMERSED, LIQUID_IMMERSION_TRAIT)
		if(new_depth >= LIQUID_STATE_ANKLES && new_depth < LIQUID_STATE_SHOULDERS)
			owner.add_or_update_variable_movespeed_modifier(/datum/movespeed_modifier/status_effect/water_slowdown, multiplicative_slowdown = new_depth * 0.5)
		else if(depth >= LIQUID_STATE_ANKLES && depth < LIQUID_STATE_SHOULDERS)
			owner.remove_movespeed_modifier(/datum/movespeed_modifier/status_effect/water_slowdown)
		if(depth < LIQUID_STATE_SHOULDERS && new_depth >= LIQUID_STATE_SHOULDERS)
			ADD_TRAIT(owner, TRAIT_IMMERSED, LIQUID_IMMERSION_TRAIT)
			swimming = owner.apply_status_effect(/datum/status_effect/swimming, /turf/open/water::ticking_stamina_cost, 0)
		depth = new_depth

	var/submerged = depth >= LIQUID_STATE_FULLTILE || (depth >= LIQUID_STATE_WAIST && owner.body_position == LYING_DOWN)
	if(submerged == !isnull(breath_hold_until))
		return
	if(submerged)
		breath_hold_until = world.time + LIQUID_BREATH_HOLD_TIME
		owner.overlay_fullscreen("liquid_submerged", /atom/movable/screen/fullscreen/color_vision/liquid_submerged)
		previous_sound_environment = owner.sound_environment_override
		owner.sound_environment_override = SOUND_ENVIRONMENT_UNDERWATER
		new /obj/effect/temp_visual/liquid_bubbles(owner.loc)
	else
		breath_hold_until = null
		owner.clear_fullscreen("liquid_submerged", FALSE)
		if(owner.sound_environment_override == SOUND_ENVIRONMENT_UNDERWATER)
			owner.sound_environment_override = previous_sound_environment

/datum/status_effect/water_affected/tick(seconds_between_ticks)
	update_depth()
	if(!depth)
		return
	var/turf/tile = owner.loc
	var/fraction = SUBMERGEMENT_PERCENT(owner, tile.liquids)
	var/datum/reagents/sample = tile.liquids.simulate_reagents_flat(SUBMERGEMENT_REAGENTS_TOUCH_AMOUNT * fraction)
	sample.expose(owner, TOUCH)
	qdel(sample)

/datum/movespeed_modifier/status_effect/water_slowdown
	variable = TRUE
	blacklisted_movetypes = (FLYING|FLOATING)

/// Examine the air tank first. During the grace period, the mob uses no turf air and recovers no oxygen
/// loss.
/mob/living/carbon/proc/try_breathe_liquid(obj/effect/abstract/liquid_turf/liquid)
	var/datum/status_effect/water_affected/wading = has_status_effect(/datum/status_effect/water_affected)
	if(isnull(wading?.breath_hold_until) || HAS_TRAIT(src, TRAIT_NOBREATH))
		return FALSE
	if(HAS_TRAIT(src, TRAIT_NODROWN))
		failed_last_breath = FALSE
		clear_alert(ALERT_NOT_ENOUGH_OXYGEN)
		return TRUE
	if(world.time < wading.breath_hold_until && !failed_last_breath && !IS_UNCONSCIOUS_OR_CRIT(src))
		to_chat(src, span_warning("You hold your breath."))
		return TRUE

	check_breath(null)
	new /obj/effect/temp_visual/liquid_bubbles(loc)
	if(oxyloss > OXYGEN_DAMAGE_CHOKING_THRESHOLD || IS_UNCONSCIOUS_OR_CRIT(src))
		var/liquid_name = liquid.reagents_to_text()
		var/datum/reagents/sample = liquid.take_reagents_flat(CHOKE_REAGENTS_INGEST_ON_BREATH_AMOUNT)
		sample.trans_to(src, sample.total_volume, methods = INGEST)
		qdel(sample)
		visible_message(span_warning("[src] chokes on [liquid_name]!"), span_userdanger("You're choking on [liquid_name]!"))
	return TRUE

/atom/movable/screen/fullscreen/color_vision/liquid_submerged
	color = "#167fa0"
	alpha = 62

/obj/effect/temp_visual/liquid_bubbles
	icon = 'icons/effects/effects.dmi'
	icon_state = "bubbles"
	randomdir = FALSE

/obj/effect/temp_visual/liquid_bubbles/Initialize(mapload)
	. = ..()
	animate(src, pixel_z = 16, alpha = 0, time = duration)
