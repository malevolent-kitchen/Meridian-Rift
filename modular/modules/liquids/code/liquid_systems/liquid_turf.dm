/turf
	var/datum/liquid_group/lgroup
	var/obj/effect/abstract/liquid_turf/liquids
	var/liquid_height = 0
	var/turf_height = 0

/// Copy water for one tile after ChangeTurf separates it from the shared ocean.
/turf/proc/convert_immutable_liquids(obj/effect/abstract/liquid_turf/immutable/ocean)
	var/datum/liquid_mix/finite = new
	finite.blend_in(ocean.get_reagent_amounts(), ocean.get_temperature(), ocean.get_blood_color())
	liquids = new(src, TRUE, finite)
	liquids.height = ocean.get_depth() // Ignore height effects here.
	liquids.update_from_reagents(TRUE)

/turf/proc/reasses_liquids()
	if(lgroup?.split)
		lgroup.resolve_split()
	if(lgroup)
		lgroup.floor_changed(src)
	else if(liquids && !liquids.immutable)
		liquids.flow_revision++
		liquids.forget_flow()
		liquids.read_sides(TRUE)
	liquid_update_turf()

/// Called when liquids flow or otherwise update - intercept COMSIG_TURF_LIQUIDS_CHANGE to react.
/turf/proc/liquids_change(new_state)
	refresh_liquid_power()
	SEND_SIGNAL(src, COMSIG_TURF_LIQUIDS_CHANGE, new_state)
	for(var/obj/item/item in src)
		if(new_state >= LIQUID_STATE_ANKLES)
			item.enter_liquid(src)
		else if(!isnull(item.liquid_bobbing))
			item.RemoveElement(/datum/element/liquid_buoyancy)
	for(var/mob/living/occupant in src)
		if(occupant.loc != src)
			continue
		var/datum/status_effect/water_affected/wading = occupant.has_status_effect(/datum/status_effect/water_affected)
		if(wading)
			wading.update_depth()
		else if(new_state >= LIQUID_STATE_ANKLES && (iscarbon(occupant) || !liquids.immutable))
			occupant.apply_status_effect(/datum/status_effect/water_affected)

/turf/proc/liquid_update_turf()
	SSliquids.add_active_turf(src)

/**
 * Add the reagents from `giver` to the turf at `spill_on`.
 * The volume of each reagent depends on `reagent_multiplier`.
 * If `no_react` is true, the turf skips the reaction and exposure.
 * If the liquid bounces, expose `thrown_to` before the liquid reaches the next turf.
 */
/proc/add_liquid_from_reagents(atom/spill_on, datum/reagents/giver, no_react = FALSE, reagent_multiplier = 1, atom/thrown_from = null, atom/thrown_to = null)
	if(thrown_from)
		var/turf/bounced_to = throw_back_liquid(spill_on, thrown_from)
		if(bounced_to)
			giver.expose(thrown_to, TOUCH)
			add_liquid_from_reagents(bounced_to, giver, no_react, reagent_multiplier)
			return

	var/list/compiled_list = list()
	// The volume list does not store the blood color.
	var/added_blood_color
	for(var/r in giver.reagent_list)
		var/datum/reagent/R = r
		compiled_list[R.type] = R.volume * reagent_multiplier
		if(R.type == /datum/reagent/blood)
			added_blood_color = R.color
	if(!compiled_list.len)
		return

	var/turf/add_location = spill_on
	if(!isturf(add_location))
		add_location = spill_on.loc

	if(!isturf(add_location))
		return

	add_location.add_liquid_list(compiled_list, no_react, giver.chem_temp, added_blood_color)

/// Find an open turf near the impact. Try the direction of the thrower first.
/proc/throw_back_liquid(atom/hit_atom, atom/thrown_from)
	if(!thrown_from || !hit_atom.density)
		return

	var/found_adjacent_turf = get_open_turf_in_dir(hit_atom, get_dir(hit_atom, thrown_from.loc))

	if(found_adjacent_turf)
		return found_adjacent_turf

	var/alternate_adjacent_turfs = get_adjacent_open_turfs(hit_atom)
	if(!length(alternate_adjacent_turfs))
		return

	return pick(alternate_adjacent_turfs)
/proc/can_liquid_spill_on_hit(atom/hit_atom)
	return isturf(hit_atom) || (hit_atom.flags_ricochet & RICOCHET_HARD) || !hit_atom.density

/**
 * Adds a reagent type to volume list to this turf's liquid. More efficient than add_liquid() for several reagents.
 *
 * Arguments:
 * - reagent_list: Reagent type to volume.
 * - no_react: TRUE skips the reaction simulation and the turf exposure.
 * - chem_temp: Temperature of the added reagents.
 * - blood_color: Colour of the blood in reagent_list. Null counts as the blood reagent's own colour.
 */
/turf/proc/add_liquid_list(list/reagent_list, no_react = FALSE, chem_temp = 300, blood_color = null)
	if(liquids?.immutable || !length(reagent_list))
		return
	var/units = 0
	for(var/reagent_type, amount in reagent_list)
		if(amount > 0)
			units += amount
	if(!units)
		return

	if(lgroup?.split)
		lgroup.resolve_split()
	liquids?.isolate_mix()
	var/new_liquid = !liquids
	var/datum/liquid_mix/spill
	if(new_liquid)
		spill = new
	else if(lgroup && !no_react)
		// Only this tile can react. Return the products to the pool.
		spill = lgroup.mix.copy_for(liquids.get_volume())
	else
		spill = liquids.get_mix()

	// Record the accepted dose once. A reaction can change the amount that remains.
	lgroup?.record_opening(src, units)
	spill.blend_in(reagent_list, chem_temp, blood_color, units)
	if(!no_react)
		spill.react_at(src)
		if(lgroup)
			lgroup.mix.merge_from(spill)
			spill = lgroup.mix
	if(!spill.volume)
		if(new_liquid)
			qdel(spill)
		else
			qdel(liquids, TRUE)
		return
	if(new_liquid)
		liquids = new(src, TRUE, spill)
	liquids.update_from_reagents(new_liquid)
	SSliquids.add_active_turf(src)
	if(!no_react)
		liquids.ExposeMyTurf()

/// Single pours and mixed spills use the same rules for heat, reactions and exposure.
/turf/proc/add_liquid(reagent, amount, no_react = FALSE, chem_temp = 300, blood_color = null)
	var/list/amounts = list()
	amounts[reagent] = amount
	add_liquid_list(amounts, no_react, chem_temp, blood_color)

/*
*	OPEN TURFS
*/
/turf/open
	/// Pollution stored on this turf
	var/datum/pollution/pollution

//Consider making all of these behaviours a smart component/element? Something that's only applied wherever it needs to be
//Could probably have the variables on the turf level, and the behaviours being activated/deactived on the component level as the vars are updated
/turf/open/CanPass(atom/movable/mover, turf/location)
	if(isliving(mover) && !(mover.movement_type & (FLYING | FLOATING)))
		var/mob/living/living_mover = mover
		var/turf/current_turf = get_turf(mover)
		if(current_turf && current_turf.turf_height - turf_height <= -TURF_HEIGHT_BLOCK_THRESHOLD)
			if(COOLDOWN_FINISHED(living_mover, last_height_alert))
				COOLDOWN_START(living_mover, last_height_alert, 1 SECONDS)
				living_mover.balloon_alert(living_mover, "too high, climb out!")
			return FALSE
	return ..()

// Handles climbing up and down between turfs with height differences, as well as manipulating others to do the same.
/turf/open/mouse_drop_receive(mob/living/dropped_mob, mob/living/user, params)
	if(!istype(dropped_mob) || !istype(user) || !dropped_mob.has_gravity())
		return
	if(!dropped_mob.has_gravity())
		return
	var/turf/mob_turf = get_turf(dropped_mob)
	if(!mob_turf)
		return
	if(mob_turf.turf_height - turf_height <= -TURF_HEIGHT_BLOCK_THRESHOLD)
		//Climb up
		if(user == dropped_mob)
			user.balloon_alert_to_viewers("climbing...")
		else
			dropped_mob.balloon_alert_to_viewers("being pulled up...")
		if(do_after(user, 2 SECONDS, dropped_mob))
			dropped_mob.forceMove(src)
		return
	if(turf_height - mob_turf.turf_height <= -TURF_HEIGHT_BLOCK_THRESHOLD)
		//Climb down
		if(user == dropped_mob)
			user.balloon_alert_to_viewers("climbing down...")
		else
			dropped_mob.balloon_alert_to_viewers("being lowered...")
		if(do_after(user, 2 SECONDS, dropped_mob))
			dropped_mob.forceMove(src)
		return
