/obj/item
	/// Null uses the current weight class. A type can specify TRUE or FALSE to override it.
	var/liquid_floats
	/// Null means dry. FALSE means under water or stationary. TRUE means afloat.
	var/liquid_bobbing

/obj/item/toy/beach_ball
	liquid_floats = TRUE

/obj/item/stack/sheet/iron
	liquid_floats = FALSE

/obj/item/proc/floats_in_liquid()
	return isnull(liquid_floats) ? w_class <= WEIGHT_CLASS_SMALL : liquid_floats

/obj/item/proc/enter_liquid(turf/tile)
	if(!isnull(liquid_bobbing) || loc != tile || (item_flags & ABSTRACT) || QDELETED(src))
		return
	AddElement(/datum/element/liquid_buoyancy)

/// Loose items share one listener at ankle depth or above. A private animation tag keeps other animations
/// active on pickup.
/datum/element/liquid_buoyancy
	var/list/changes = list(
		COMSIG_MOVABLE_MOVED,
		COMSIG_MOVABLE_SET_ANCHORED,
		COMSIG_MOVABLE_POST_THROW,
		COMSIG_MOVABLE_THROW_LANDED,
		COMSIG_MOVETYPE_FLAG_ENABLED,
		COMSIG_MOVETYPE_FLAG_DISABLED,
		COMSIG_ITEM_WEIGHT_CLASS_CHANGED,
	)

/datum/element/liquid_buoyancy/Attach(obj/item/target)
	. = ..()
	if(!isitem(target))
		return ELEMENT_INCOMPATIBLE
	RegisterSignals(target, changes, PROC_REF(refresh))
	target.liquid_bobbing = FALSE
	refresh(target)

/datum/element/liquid_buoyancy/Detach(obj/item/source)
	UnregisterSignal(source, changes)
	if(source.liquid_bobbing)
		animate(source, tag = "liquid_bob")
	source.liquid_bobbing = null
	source.liquid_force = 0
	return ..()

/datum/element/liquid_buoyancy/proc/refresh(obj/item/source)
	SIGNAL_HANDLER
	var/turf/tile = source.loc
	if(!isturf(tile) || tile.liquids?.liquid_state < LIQUID_STATE_ANKLES)
		Detach(source)
		return
	var/bob = source.floats_in_liquid() && source.can_drift() && !HAS_TRAIT(source, TRAIT_NO_FLOATING_ANIM)
	if(bob == source.liquid_bobbing)
		return
	source.liquid_bobbing = bob
	if(bob)
		animate(source, pixel_z = 2, time = 1 SECONDS, loop = -1, flags = ANIMATION_RELATIVE | ANIMATION_PARALLEL, tag = "liquid_bob")
		animate(pixel_z = -2, time = 1 SECONDS, flags = ANIMATION_RELATIVE)
	else
		animate(source, tag = "liquid_bob")
		source.liquid_force = 0

/atom/movable
	/// Only consecutive steps in the same direction add force.
	var/liquid_force = 0
	var/liquid_force_dir = NONE
	var/liquid_force_step = 0

/atom/movable/proc/can_drift()
	return !anchored && !throwing && move_resist < INFINITY && !(movement_type & (MOVETYPES_NOT_TOUCHING_GROUND | PHASING)) && !HAS_TRAIT(src, TRAIT_WALLMOUNTED)

/// Each step retains half the last force. Swimmers and loose items need two slow samples or one fast
/// sample. Waders need sustained fast water or a surge.
#define LIQUID_DRIFT_THRESHOLD 1.5
#define LIQUID_WADE_THRESHOLD 2.5

/obj/effect/abstract/liquid_turf/proc/current_threshold(atom/movable/target)
	if(!target.can_drift() || target.pulledby || target.has_buckled_mobs() || is_multi_tile_object(target))
		return INFINITY
	if(isitem(target))
		var/obj/item/item = target
		if((item.item_flags & ABSTRACT) || !item.floats_in_liquid())
			return INFINITY
		return LIQUID_DRIFT_THRESHOLD
	var/mob/living/wader = target
	if(!isliving(wader) || liquid_state < LIQUID_STATE_WAIST || wader.buckled || !(wader.status_flags & CANPUSH))
		return INFINITY
	if(HAS_TRAIT(wader, TRAIT_PUSHIMMUNE) || HAS_TRAIT(wader, TRAIT_MOB_ELEVATED))
		return INFINITY
	var/swimming = liquid_state == LIQUID_STATE_FULLTILE && wader.has_status_effect(/datum/status_effect/swimming)
	var/threshold = swimming ? LIQUID_DRIFT_THRESHOLD : LIQUID_WADE_THRESHOLD
	if(HAS_TRAIT(wader, TRAIT_NEGATES_GRAVITY))
		threshold += 2
	else if(HAS_TRAIT(wader, TRAIT_NO_SLIP_WATER) || HAS_TRAIT(wader, TRAIT_NO_SLIP_ALL))
		threshold++
	if(wader.mob_size >= MOB_SIZE_LARGE || HAS_TRAIT(wader, TRAIT_HEAVYSET))
		threshold++
	return threshold

#undef LIQUID_DRIFT_THRESHOLD
#undef LIQUID_WADE_THRESHOLD

/// Record occupied fronts in motion only. A new arrival waits for the next exchange regardless of the
/// order of fronts or any pause.
/datum/liquid_flow_step/proc/collect_drifters(datum/liquid_contact/point)
	for(var/atom/movable/target as anything in point.tile)
		if((isitem(target) || isliving(target)) && target.loc == point.tile && point.liquid.current_threshold(target) < INFINITY)
			drifters[target] = point

/datum/controller/subsystem/liquids/proc/run_currents(list/drifters, tick_checked = FALSE, budget = INFINITY)
	while(length(drifters))
		var/atom/movable/target = drifters[length(drifters)]
		var/datum/liquid_contact/point = drifters[target]
		drifters.len--
		if(!QDELETED(target) && target.loc == point.tile && point.valid())
			point.liquid.apply_current(target, drift_step)
		if(--budget <= 0 || (tick_checked && MC_TICK_CHECK))
			return FALSE
	drift_step++
	return TRUE

/// A net current can point at a wall or a closed corner. Examine both halves of the diagonal before
/// Move() divides the step.
/obj/effect/abstract/liquid_turf/proc/current_destination(atom/movable/target)
	var/turf/destination = get_step(my_turf, flow_dir)
	if(!destination?.liquids || destination.is_blocked_turf(source_atom = target))
		return
	if(!ISDIAGONALDIR(flow_dir))
		if(my_turf.atmos_adjacent_turfs?[destination])
			return destination
		return
	var/turf/vertical = get_step(my_turf, flow_dir & (NORTH | SOUTH))
	var/turf/horizontal = get_step(my_turf, flow_dir & (EAST | WEST))
	if(!my_turf.atmos_adjacent_turfs?[vertical] || !my_turf.atmos_adjacent_turfs?[horizontal])
		return
	if(!destination.atmos_adjacent_turfs?[vertical] || !destination.atmos_adjacent_turfs?[horizontal])
		return
	if(vertical.is_blocked_turf(source_atom = target) || horizontal.is_blocked_turf(source_atom = target))
		return
	return destination

/obj/effect/abstract/liquid_turf/proc/apply_current(atom/movable/target, drift_step)
	if(!flow_speed || !flow_dir || liquid_state < LIQUID_STATE_ANKLES)
		return
	var/threshold = current_threshold(target)
	if(threshold == INFINITY)
		return
	var/surge = flow_speed == LIQUID_FLOW_FAST && surge_until > world.time
	if(target.liquid_force_step != drift_step - 1 || target.liquid_force_dir != flow_dir)
		target.liquid_force = 0
	target.liquid_force_step = drift_step
	target.liquid_force_dir = flow_dir
	target.liquid_force = target.liquid_force * 0.5 + flow_speed + surge
	if(target.liquid_force < threshold * max(1, target.move_resist / MOVE_RESIST_DEFAULT))
		return
	target.liquid_force = 0
	var/turf/destination = current_destination(target)
	if(!destination)
		return
	var/delay = LIQUID_STEP_INTERVAL / flow_speed
	if(!target.Move(destination, flow_dir, DELAY_TO_GLIDE_SIZE(delay), FALSE))
		return
	if(surge && !QDELETED(target) && target.loc == destination && isliving(target))
		var/mob/living/wader = target
		if(wader.body_position == STANDING_UP && wader.Knockdown(1 SECONDS))
			to_chat(wader, span_userdanger("The current knocks you down!"))
