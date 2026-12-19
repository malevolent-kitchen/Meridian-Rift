/obj/structure/winter_equipment_rack
	abstract_type = /obj/structure/winter_equipment_rack
	anchored = TRUE
	density = TRUE
	icon_state = "rack"
	/// Equipment issued to each visitor.
	var/loan_type
	/// Shown when a visitor has already taken their equipment.
	var/limit_message
	/// Like the foraging spots, remember each visitor even if they change bodies.
	var/list/borrowers = list()

/obj/structure/winter_equipment_rack/attack_hand(mob/living/user, list/modifiers)
	. = ..()
	if(. || !user.ckey || !user.can_perform_action(src))
		return
	if(borrowers[user.ckey])
		balloon_alert(user, limit_message)
		return TRUE
	borrowers[user.ckey] = TRUE
	user.put_in_hands(new loan_type(drop_location()))
	return TRUE

/obj/structure/skate_rack
	parent_type = /obj/structure/winter_equipment_rack
	name = "ice skate rack"
	desc = "Ice skates lined up neatly in a row, ripe for taking."
	icon = 'modular_aphelion/modules/christmas_planet/icons/skates.dmi'
	loan_type = /obj/item/clothing/shoes/ice_skates
	limit_message = "already got a pair!"

/obj/item/clothing/shoes/ice_skates
	name = "ice skates"
	desc = "Boots with the fur! The whole rink was looking at her."
	icon = 'modular_aphelion/modules/christmas_planet/icons/skates.dmi'
	icon_state = "ice_skates"
	// Like roller skates, both worn fits need space below the boot soles.
	worn_icon = 'modular_aphelion/modules/christmas_planet/icons/skates_worn.dmi'
	worn_icon_digi = 'modular_aphelion/modules/christmas_planet/icons/skates_digi.dmi'
	worn_icon_state = "ice_skates_worn"
	worn_x_dimension = 64
	worn_y_dimension = 64
	clothing_flags = parent_type::clothing_flags | LARGE_WORN_ICON
	inhand_icon_state = null
	supports_variations_flags = CLOTHING_DIGITIGRADE_VARIATION
	bodyshapes_with_variations = NONE
	cold_protection = FEET
	min_cold_protection_temperature = SHOES_MIN_TEMP_PROTECT

/obj/item/clothing/shoes/ice_skates/dropped(mob/user, silent = FALSE)
	if(user.get_item_by_slot(ITEM_SLOT_FEET) == src)
		qdel(user.GetComponent(/datum/component/pond_glide))
	return ..()

/// A continuous sheet of ice beneath the bitmasked snow lip. No permanent slip component.
/turf/open/floor/christmas_lake
	name = "icy pond"
	desc = "Watch out, it's slippery!"
	icon = 'modular_aphelion/modules/christmas_planet/icons/shore.dmi'
	icon_state = MAP_SWITCH("shore-255", "pond")
	base_icon_state = "shore"
	// The lip covers scratches even when a neighboring stroke crosses the tile edge.
	layer = MID_TURF_LAYER
	smoothing_flags = SMOOTH_BITMASK | SMOOTH_BORDER
	smoothing_groups = SMOOTH_GROUP_TURF_OPEN + SMOOTH_GROUP_FLOOR_ICE
	canSmoothWith = SMOOTH_GROUP_FLOOR_ICE
	tiled_turf = FALSE
	overfloor_placed = FALSE
	rcd_proof = TRUE

/turf/open/floor/christmas_lake/ScrapeAway(amount, flags)
	return src

/turf/open/floor/christmas_lake/Initialize(mapload)
	. = ..()
	// The reflection spans eight tiles in both directions, independent of shoreline changes.
	underlays += mutable_appearance(icon, "ice-[x % 8]-[y % 8]", LOW_FLOOR_LAYER, src, FLOOR_PLANE)

/// Ordinary bitmasks omit a diagonal if a side is missing. Retain those corners
/// so the lip draws one continuous slope across a stepped bank.
/turf/open/floor/christmas_lake/set_smoothed_icon_state(new_junction)
	if((new_junction & CARDINAL_SMOOTHING_JUNCTIONS) != CARDINAL_SMOOTHING_JUNCTIONS)
		for(var/direction in GLOB.diagonals)
			if(istype(get_step(src, direction), /turf/open/floor/christmas_lake))
				new_junction |= dir_to_junction(direction)
	. = ..(new_junction)
	if(. != smoothing_junction)
		update_appearance(UPDATE_OVERLAYS)

/// Feather the same sheet used on surrounding snow into the lip. A flat fill
/// on the outside of the curve would leave visible square patches.
/turf/open/floor/christmas_lake/update_overlays()
	. = ..()
	if(isnull(smoothing_junction) || smoothing_junction == ALL_SMOOTHING_JUNCTIONS)
		return
	var/icon/bank = icon('modular_aphelion/modules/christmas_planet/icons/snow.dmi', "snow-[x % 8]-[y % 8]")
	bank.Blend(icon(icon, "bank-[smoothing_junction]"), ICON_MULTIPLY)
	. += mutable_appearance(bank, layer = HIGH_TURF_LAYER, offset_spokesman = src, plane = FLOOR_PLANE)

/turf/open/floor/christmas_lake/Entered(atom/movable/arrived, atom/old_loc, list/atom/old_locs)
	. = ..()
	if(!isliving(arrived) || arrived.loc != src || !isturf(old_loc) || old_loc.z != z || get_dist(old_loc, src) != 1)
		return
	var/mob/living/skater = arrived
	if(skater.body_position == LYING_DOWN)
		return
	var/wearing_skates = istype(skater.get_item_by_slot(ITEM_SLOT_FEET), /obj/item/clothing/shoes/ice_skates)
	if(wearing_skates && skater.move_intent != MOVE_INTENT_RUN)
		return
	// Footsteps run on MOVED before stride(), including the first step onto the pond.
	var/datum/component/pond_glide/glide = skater.LoadComponent(/datum/component/pond_glide)
	if(glide.skating != wearing_skates)
		glide.skating = wearing_skates
		if(wearing_skates)
			ADD_TRAIT(skater, TRAIT_SILENT_FOOTSTEPS, REF(glide))
		else
			QDEL_NULL(glide.blades)
			REMOVE_TRAIT(skater, TRAIT_SILENT_FOOTSTEPS, REF(glide))

/turf/open/floor/christmas_lake/Exited(atom/movable/gone, direction)
	. = ..()
	// End the glide before the first footstep on shore.
	if(isliving(gone) && !istype(gone.loc, /turf/open/floor/christmas_lake))
		qdel(gone.GetComponent(/datum/component/pond_glide))

/// The normal movement signal follows Entered. New strides steer and restart the coast timer.
/datum/component/pond_glide
	/// Whether the current step is on blades.
	var/skating = FALSE
	/// One continuous scrape follows the skater through strides, turns and coasting.
	var/datum/sound_token/blades
	/// Remaining unpowered steps, decreased only by a coast step.
	var/remaining = 0
	/// Last direction of travel.
	var/heading
	/// Distinguish the loop's step from a new player stride.
	var/moving = FALSE
	/// Time for the current tile, shared by the animation and the next step.
	var/step_delay
	/// Restore the previous speed once the last tile finishes animating.
	var/original_glide_size
	var/coast_glide_size
	/// Only one pending glide per skater.
	var/timer
	/// The unfinished stroke at the skater's feet.
	var/obj/effect/temp_visual/skate_mark/last
	/// The start of a diagonal, while Move resolves its two cardinal steps.
	var/obj/effect/temp_visual/skate_mark/corner

/datum/component/pond_glide/Initialize()
	if(!isliving(parent))
		return COMPONENT_INCOMPATIBLE

/datum/component/pond_glide/RegisterWithParent()
	RegisterSignal(parent, COMSIG_MOVABLE_MOVED, PROC_REF(stride))
	RegisterSignal(parent, COMSIG_MOVE_INTENT_TOGGLED, PROC_REF(brake))

/datum/component/pond_glide/UnregisterFromParent()
	UnregisterSignal(parent, list(COMSIG_MOVABLE_MOVED, COMSIG_MOVE_INTENT_TOGGLED))
	deltimer(timer)
	QDEL_NULL(blades)
	var/mob/living/skater = parent
	if(skating)
		REMOVE_TRAIT(skater, TRAIT_SILENT_FOOTSTEPS, REF(src))
	if(!QDELETED(skater) && coast_glide_size && skater.glide_size == coast_glide_size)
		skater.set_glide_size(original_glide_size)
	last = null
	corner = null

/datum/component/pond_glide/proc/brake()
	SIGNAL_HANDLER
	qdel(src)

/datum/component/pond_glide/proc/can_glide(mob/living/skater)
	if(skater.body_position == LYING_DOWN || (skating && skater.move_intent != MOVE_INTENT_RUN))
		return FALSE
	return istype(skater.loc, /turf/open/floor/christmas_lake) && !skater.buckled && !skater.throwing && !skater.pulledby && !skater.incapacitated && (skater.mobility_flags & MOBILITY_MOVE) && !(skater.movement_type & (FLYING | FLOATING))

/datum/component/pond_glide/proc/stride(mob/living/skater, atom/old_loc, direction, forced)
	SIGNAL_HANDLER
	if(forced || !can_glide(skater) || !isturf(old_loc) || get_dist(old_loc, skater) != 1 || skater.z != old_loc.z)
		qdel(src)
		return
	// Only a real stride can slip. Let the usual slip move the fallen visitor.
	if(!skating)
		qdel(src)
		if(iscarbon(skater))
			skater.slip(3 SECONDS, skater.loc, SLIDE | GALOSHES_DONT_HELP)
		return
	if(!blades)
		blades = new(skater, 'modular_aphelion/modules/christmas_planet/sound/skate.ogg', _range = 5, _volume = 22, _repeating = TRUE)
	// A blocked second step should still leave one valid cardinal stroke. If
	// both succeed, replace the provisional corner with one true diagonal.
	if(skater.moving_diagonally == SECOND_DIAG_STEP)
		heading |= get_dir(old_loc, skater)
		if(corner)
			qdel(last)
			last = corner
			old_loc = last.loc
	else
		heading = get_dir(old_loc, skater)
	corner = null
	if(istype(old_loc, /turf/open/floor/christmas_lake))
		// Move has already set the client's glide size, including diagonals and slowing coast steps.
		var/glide_time = (skater.animate_movement && skater.glide_size) ? world.tick_lag * ICON_SIZE_X / skater.glide_size : 0
		if(last)
			last.carve(heading, glide_time)
		else
			last = new(old_loc, 0, heading, glide_time)
		if(skater.moving_diagonally == FIRST_DIAG_STEP)
			corner = last
		last = new(skater.loc, REVERSE_DIR(heading), 0, glide_time)
	else
		last = null
	if(!moving)
		remaining = 3
		// Match /client/Move, including the longer stride across a diagonal.
		step_delay = max(world.tick_lag, skater.cached_multiplicative_slowdown)
		if(ISDIAGONALDIR(heading))
			step_delay = FLOOR(step_delay * sqrt(2), world.tick_lag)
	deltimer(timer)
	timer = addtimer(CALLBACK(src, PROC_REF(glide)), step_delay, TIMER_STOPPABLE | TIMER_DELETE_ME)

/datum/component/pond_glide/proc/glide()
	timer = null
	var/mob/living/skater = parent
	var/turf/next = get_step(skater, heading)
	if(!remaining || !can_glide(skater) || !istype(next, /turf/open/floor/christmas_lake) || next.is_blocked_turf())
		qdel(src)
		return
	// Input runs before timers. A held or queued turn that couldn't move
	// should never produce an extra step along the old heading.
	var/client/pilot = skater.client
	if(pilot && !pilot.movement_locked && (pilot.intended_direction || pilot.next_move_dir_add))
		qdel(src)
		return
	if(!coast_glide_size || skater.glide_size != coast_glide_size)
		original_glide_size = skater.glide_size
	// Lose speed with each tile and line up the animation with the timer tick.
	step_delay = CEILING(step_delay * 1.25, world.tick_lag)
	coast_glide_size = round(DELAY_TO_GLIDE_SIZE(step_delay), 1)
	remaining--
	moving = TRUE
	var/moved = skater.Move(next, heading, coast_glide_size)
	if(QDELETED(src))
		return
	moving = FALSE
	if(!moved)
		qdel(src)
		return
	// Allow steering at the usual running cadence even as the glide slows.
	if(pilot)
		pilot.move_delay = max(pilot.move_delay, world.time + skater.cached_multiplicative_slowdown)

/obj/structure/christmas_snow_anomaly
	/// One pending step per runner. Turns and renewed strides replace it.
	var/list/coasts = list()

/// Dusted ice has traction at a walk. Blades give full control even at a run.
/obj/structure/christmas_snow_anomaly/proc/can_coast(mob/living/player)
	if(!ice_sheet || !can_ride(player) || (player in shoves) || player.pulledby || player.stat != STABLE)
		return FALSE
	if(player.move_intent != MOVE_INTENT_RUN || player.body_position == LYING_DOWN || !(player.mobility_flags & MOBILITY_MOVE) || (player.movement_type & (FLYING | FLOATING)))
		return FALSE
	return ice_sheet.covers(player.loc) && !istype(player.get_item_by_slot(ITEM_SLOT_FEET), /obj/item/clothing/shoes/ice_skates)

/obj/structure/christmas_snow_anomaly/proc/cancel_coast(mob/living/player)
	SIGNAL_HANDLER
	if(player in coasts)
		deltimer(coasts[player])
		coasts -= player

/// Only client strides impart momentum. The wind, a landing and the extra
/// step itself must never start another slide.
/obj/structure/christmas_snow_anomaly/proc/ice_stride(mob/living/player, direction, old_dir, atom/old_loc)
	SIGNAL_HANDLER
	cancel_coast(player)
	if(!can_coast(player) || !ice_sheet.covers(old_loc) || get_dist(old_loc, player) != 1)
		return
	// A partly blocked diagonal can finish on a cardinal tile.
	direction = get_dir(old_loc, player)
	var/delay = player.client ? player.client.move_delay - world.time : player.cached_multiplicative_slowdown
	coasts[player] = addtimer(CALLBACK(src, PROC_REF(coast), player, player.loc, direction), max(world.tick_lag, CEILING(delay, world.tick_lag)), TIMER_STOPPABLE | TIMER_DELETE_ME)

/obj/effect/christmas_frozen_clearing/proc/clear_for_coast(turf/open/tile)
	return istype(tile) && covers(tile) && !tile.is_blocked_turf()

/obj/structure/christmas_snow_anomaly/proc/coast(mob/living/player, turf/start, direction)
	if(!(player in coasts))
		return
	coasts -= player
	if(QDELETED(player) || player.loc != start || !can_coast(player))
		return
	var/client/pilot = player.client
	if(pilot && (pilot.movement_locked || pilot.intended_direction || pilot.next_move_dir_add))
		return
	var/turf/open/next = get_step(start, direction)
	if(!ice_sheet.clear_for_coast(next))
		return
	// Move tries either cardinal step first. Don't slide across a snowy or blocked corner.
	if(ISDIAGONALDIR(direction))
		if(!ice_sheet.clear_for_coast(get_step(start, direction & (NORTH|SOUTH))) || !ice_sheet.clear_for_coast(get_step(start, direction & (EAST|WEST))))
			return
	player.Move(next, direction)
	// A partial diagonal can move one tile even when Move returns false.
	if(pilot && player?.client == pilot && player.loc != start)
		// Match /client/Move so a new stride cannot cut a diagonal coast short.
		var/delay = player.cached_multiplicative_slowdown
		if(ISDIAGONALDIR(direction) && player.loc == next)
			delay = FLOOR(delay * sqrt(2), world.tick_lag)
		pilot.move_delay = max(pilot.move_delay, world.time + delay)

/obj/effect/temp_visual/skate_mark
	icon = 'modular_aphelion/modules/christmas_planet/icons/skate_tracks.dmi'
	icon_state = "track-0-1"
	// The runners are two pixels below the 32px mob's soles.
	// Keep the blade cuts above the ice sheet but below the actual snow and lip.
	pixel_x = -4
	pixel_y = -21
	plane = FLOOR_PLANE
	layer = TURF_PLATING_DECAL_LAYER
	randomdir = FALSE
	duration = 9 SECONDS
	/// Direction from this tile back to the previous tile. Zero starts at the center.
	var/entry

/obj/effect/temp_visual/skate_mark/Initialize(mapload, from, to_dir = 0, glide_time = 0)
	. = ..()
	entry = from
	animate(src, alpha = 0, time = duration, easing = SINE_EASING | EASE_IN)
	carve(to_dir, glide_time)

/// The blades finish the old tile at the midpoint and reach the new center
/// at touchdown. Keep the incoming cut visible while waiting to join a turn.
/obj/effect/temp_visual/skate_mark/proc/carve(to_dir, glide_time)
	var/stroke = "track-[entry]-[to_dir]"
	if(!glide_time)
		icon_state = stroke
		return
	icon_state = (entry && to_dir) ? "track-[entry]-0" : null
	// A diagonal's second Move replaces the provisional cardinal cut without restarting the fade.
	animate(src, time = to_dir ? glide_time / 2 : glide_time, flags = ANIMATION_PARALLEL, tag = "skate_cut")
	animate(icon_state = stroke, time = 0)
