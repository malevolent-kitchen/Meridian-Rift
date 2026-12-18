/// The harness uses normal pulling. The first buckle is the front seat, followed by two places on the bench.
/obj/structure/peppermint_sleigh
	name = "Pinewood sleigh"
	desc = "A red lacquered sled with brass runners, a padded chest harness and room for three."
	icon = 'modular_aphelion/modules/christmas_planet/icons/sleigh.dmi'
	icon_state = "sleigh"
	pixel_x = -16
	pixel_y = -16
	can_buckle = TRUE
	buckle_prevents_pull = TRUE
	max_buckled_mobs = 3
	set_dir_on_move = FALSE
	interaction_flags_click = FORBID_TELEKINESIS_REACH
	/// The person at the far end of the hitch.
	var/mob/living/carbon/human/puller
	/// Leather straps on the person doing the pulling.
	var/mutable_appearance/harness
	/// The grip exists only while the front rider holds it.
	var/obj/item/hand_item/sleigh_reins/reins
	/// A pair of lines from the grip (or the empty seat) to the harness.
	var/list/datum/beam/held/leash/sleigh/lines = list()
	/// A parked sleigh must not keep its fading track alive.
	var/datum/weakref/last_track

/obj/structure/peppermint_sleigh/Initialize(mapload)
	. = ..()
	register_context()
	harness = mutable_appearance('modular_aphelion/modules/christmas_planet/icons/reins.dmi', "harness")
	add_overlay(mutable_appearance(icon, "rail", ABOVE_MOB_LAYER))

/obj/structure/peppermint_sleigh/examine(mob/user)
	. = ..()
	. += span_notice("<b>Alt-click</b> to put on the harness. Walk to take up the slack. Stop pulling to unhitch.")
	. += span_notice("Drag yourself onto the sleigh or <b>right-click</b> it with an empty hand to ride. The first rider takes the reins once someone is harnessed. Two more can sit behind them.")
	. += span_notice("Use the reins to signal the puller, or <b>Alt-click</b> the sleigh to pick them back up.")
	if(puller)
		. += span_notice("[puller] is in the harness.")

/obj/structure/peppermint_sleigh/add_context(atom/source, list/context, obj/item/held_item, mob/user)
	. = ..()
	if(!held_item && ishuman(user) && !user.buckled && user != puller && length(buckled_mobs) < max_buckled_mobs)
		context[SCREENTIP_CONTEXT_RMB] = "Board sleigh"
		. = CONTEXTUAL_SCREENTIP_SET
	if(!pulledby && ishuman(user) && !(user in buckled_mobs))
		context[SCREENTIP_CONTEXT_ALT_LMB] = "Put on harness"
	else if(user == puller)
		context[SCREENTIP_CONTEXT_ALT_LMB] = "Release harness"
	else if(pulledby && !reins && length(buckled_mobs) && user == buckled_mobs[1])
		context[SCREENTIP_CONTEXT_ALT_LMB] = "Take reins"
	else
		return .
	return CONTEXTUAL_SCREENTIP_SET

/// A seated rider can obscure much of the drop target. Use the same buckle checks either way.
/obj/structure/peppermint_sleigh/attack_hand_secondary(mob/user, list/modifiers)
	. = ..()
	if(. != SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN && ishuman(user) && user.can_perform_action(src))
		user_buckle_mob(user, user)
	return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/obj/structure/peppermint_sleigh/click_alt(mob/user)
	if(!ishuman(user) || !Adjacent(user))
		return NONE
	if(user == puller)
		user.stop_pulling()
		balloon_alert(user, "harness released")
	else if(!pulledby && !user.buckled)
		var/obj/effect/abstract/sleigh_hitch/hitch = new(user.loc)
		user.start_pulling(hitch)
		if(user.pulling != hitch || !hitch.start_pulling(src))
			qdel(hitch)
			return CLICK_ACTION_BLOCKING
		balloon_alert(user, "harness fastened")
	else if(pulledby && !reins && length(buckled_mobs) && user == buckled_mobs[1])
		take_reins()
	else
		return CLICK_ACTION_BLOCKING
	return CLICK_ACTION_SUCCESS

/// Two ordinary pulls leave one open tile between the puller and the runners. The hitch starts
/// under the puller, so the first step takes up slack. Both links retrace the same turns.
/obj/effect/abstract/sleigh_hitch
	name = "sleigh harness"
	invisibility = INVISIBILITY_ABSTRACT
	move_resist = MOVE_RESIST_DEFAULT

/obj/effect/abstract/sleigh_hitch/Initialize(mapload)
	. = ..()
	RegisterSignals(src, list(COMSIG_ATOM_NO_LONGER_PULLED, COMSIG_ATOM_NO_LONGER_PULLING), TYPE_PROC_REF(/datum, selfdelete))

/obj/effect/abstract/sleigh_hitch/Destroy(force)
	// The parent releases the other end, which would otherwise try to delete us again.
	UnregisterSignal(src, list(COMSIG_ATOM_NO_LONGER_PULLED, COMSIG_ATOM_NO_LONGER_PULLING))
	return ..()

/// Normal dragging skips the distance check on a middle link. Release a blocked sled
/// before the next step can pull it straight past the obstruction.
/obj/effect/abstract/sleigh_hitch/move_from_pull(atom/movable/puller, turf/target_turf, glide_size_override)
	. = ..()
	check_pulling(only_pulling = TRUE)

/obj/structure/peppermint_sleigh/can_be_pulled(atom/movable/user, force)
	return istype(user, /obj/effect/abstract/sleigh_hitch) && !pulledby && ..()

/// Changing pull targets, separation and deletion of either end all release the harness.
/obj/structure/peppermint_sleigh/set_pulledby(new_pulledby)
	if(new_pulledby == pulledby)
		return FALSE
	if(puller)
		puller.cut_overlay(harness)
	. = ..()
	puller = pulledby?.pulledby
	if(!pulledby)
		QDEL_NULL(reins)
		QDEL_LIST(lines)
		return
	puller.add_overlay(harness)
	face_puller()
	take_reins()

/obj/structure/peppermint_sleigh/is_buckle_possible(mob/living/target, force, check_loc)
	return target != puller && ishuman(target) && ..()

/obj/structure/peppermint_sleigh/post_buckle_mob(mob/living/buckled_mob)
	. = ..()
	RegisterSignal(buckled_mob, COMSIG_ATOM_TRIED_PASS, PROC_REF(pass_rider))
	seat_riders()
	if(puller && length(buckled_mobs) == 1)
		take_reins()

/obj/structure/peppermint_sleigh/post_unbuckle_mob(mob/living/unbuckled_mob)
	. = ..()
	UnregisterSignal(unbuckled_mob, COMSIG_ATOM_TRIED_PASS)
	unbuckled_mob.remove_offsets(type, animate = FALSE)
	unbuckled_mob.layer = unbuckled_mob.body_position == LYING_DOWN ? LYING_MOB_LAYER : initial(unbuckled_mob.layer)
	seat_riders()
	if(reins?.loc == unbuckled_mob)
		QDEL_NULL(reins)
	if(pulledby && !reins && !QDELETED(src))
		take_reins()

/// Like the golf cart bench, riders share a turf during Move and must pass each other.
/obj/structure/peppermint_sleigh/proc/pass_rider(mob/living/source, atom/movable/mover)
	SIGNAL_HANDLER
	if(mover in buckled_mobs)
		return COMSIG_COMPONENT_PERMIT_PASSAGE

/obj/structure/peppermint_sleigh/proc/seat_riders()
	var/static/list/seats = list(
		TEXT_SOUTH = list(vector(0, 8), vector(-8, 18), vector(8, 18)),
		TEXT_NORTH = list(vector(0, 13), vector(8, 1), vector(-8, 1)),
		TEXT_EAST = list(vector(9, 9), vector(-12, 15), vector(-6, 8)),
		TEXT_WEST = list(vector(-9, 9), vector(12, 15), vector(6, 8)),
	)
	for(var/i in 1 to length(buckled_mobs))
		var/mob/living/rider = buckled_mobs[i]
		var/vector/seat = seats["[dir]"][i]
		rider.add_offsets(type, w_add = seat.x, z_add = seat.y, animate = FALSE)
		// The nearer row covers the farther one, regardless of boarding order.
		rider.layer = MOB_LAYER + (i * 0.01) * (dir == SOUTH ? -1 : 1)
		if(rider.dir != dir)
			rider.setDir(dir)

/obj/structure/peppermint_sleigh/proc/face_puller()
	var/facing = get_dir(src, pulledby)
	if(ISDIAGONALDIR(facing))
		facing &= EAST | WEST
	if(facing && facing != dir)
		setDir(facing)
	seat_riders()

/obj/structure/peppermint_sleigh/proc/take_reins()
	if(length(buckled_mobs))
		var/mob/living/rider = buckled_mobs[1]
		var/obj/item/hand_item/sleigh_reins/grip = new(src)
		if(rider.put_in_hands(grip, del_on_fail = TRUE))
			reins = grip
			RegisterSignal(reins, COMSIG_QDELETING, PROC_REF(release_reins))
			RegisterSignal(reins, COMSIG_ITEM_ENTERED_HANDS, PROC_REF(change_hand))
		else
			balloon_alert(rider, "free a hand for the reins!")
	draw_reins()

/obj/structure/peppermint_sleigh/proc/change_hand(obj/item/source, mob/holder, hand_index)
	SIGNAL_HANDLER
	for(var/datum/beam/held/leash/sleigh/line as anything in lines)
		line.set_hand(hand_index)

/obj/structure/peppermint_sleigh/proc/release_reins()
	SIGNAL_HANDLER
	reins = null
	draw_reins()

/obj/structure/peppermint_sleigh/proc/draw_reins()
	QDEL_LIST(lines)
	if(!pulledby || QDELETED(src))
		return
	var/mob/holder = reins?.loc
	for(var/side in list(-1, 1))
		var/datum/beam/held/leash/sleigh/line = new(holder || src, puller, icon_state = "fishing_line", beam_color = "#623327", emissive = FALSE)
		line.side = side
		if(holder)
			line.set_hand(holder.get_held_index_of_item(reins))
		lines += line
		line.Start()

/// Reuse leash hand tracking and interpolation. Split at the two brass rings on the chest strap.
/datum/beam/held/leash/sleigh
	var/side

/datum/beam/held/leash/sleigh/Draw(atom/movable/mover, atom/oldloc)
	var/direction = get_dir(origin, target)
	var/across = direction & (EAST | WEST)
	// In a vertical view, pass behind the nearer person's head.
	beam_layer = across ? ABOVE_ALL_MOB_LAYER : MOB_LAYER + (direction & NORTH ? 0.005 : -0.005)
	if(!ismob(origin))
		override_origin_pixel_x = across ? 0 : side * 6
		override_origin_pixel_y = across ? side * 2 : 0
	override_target_pixel_x = target.pixel_x + (across ? (across == EAST ? -4 : 4) : side * 5)
	override_target_pixel_y = target.pixel_y + (across ? side : -1)
	return ..()

/obj/item/hand_item/sleigh_reins
	name = "sleigh reins"
	desc = "Two leather reins looped through a brass grip. Give them a shake to signal the puller."
	icon = 'modular_aphelion/modules/christmas_planet/icons/reins.dmi'
	icon_state = "reins"
	inhand_icon_state = null

/obj/item/hand_item/sleigh_reins/attack_self(mob/living/user)
	var/obj/structure/peppermint_sleigh/sleigh = user.buckled
	if(istype(sleigh) && sleigh.reins == src && sleigh.puller)
		sleigh.puller.balloon_alert(sleigh.puller, "a tug on the reins!")

/// Only the outer Move sees the actual endpoints of a two-step diagonal, including a blocked second half.
/obj/structure/peppermint_sleigh/Move(atom/newloc, direct, glide_size_override = 0, update_dir = TRUE)
	var/turf/start = loc
	. = ..()
	if(moving_diagonally || loc == start)
		return
	if(pulledby)
		face_puller()
	var/turf/end = loc
	if(z != start.z || get_dist(start, src) != 1 || !crosses_snow(start, end))
		last_track = null
		return
	var/heading = get_dir(start, src)
	var/obj/effect/temp_visual/skate_mark/sleigh/mark = last_track?.resolve()
	if(mark?.loc == start)
		mark.finish_stroke(heading)
	else
		mark = new(start, 0, heading)
	var/obj/effect/temp_visual/skate_mark/sleigh/next = new(loc, REVERSE_DIR(heading))
	next.previous = WEAKREF(mark)
	last_track = WEAKREF(next)

/// Edge tiles include snow. Skip steps wholly inside the pond and moves off the trail onto other floors.
/obj/structure/peppermint_sleigh/proc/crosses_snow(turf/start, turf/end)
	var/from_ice = istype(start, /turf/open/floor/peppermint_ice)
	var/to_ice = istype(end, /turf/open/floor/peppermint_ice)
	if(from_ice && to_ice)
		return start.smoothing_junction != ALL_SMOOTHING_JUNCTIONS || end.smoothing_junction != ALL_SMOOTHING_JUNCTIONS
	return (from_ice || istype(start, /turf/open/misc/snow)) && (to_ice || istype(end, /turf/open/misc/snow))

/obj/effect/temp_visual/skate_mark/sleigh
	// The 64px strokes share the sled's centerline. The side runners sit 11px below tile center.
	icon = 'modular_aphelion/modules/christmas_planet/icons/sleigh_tracks.dmi'
	layer = ABOVE_OPEN_TURF_LAYER
	pixel_x = -16
	pixel_y = -27
	/// Only the previous tile can still give part of its straight track to a bend.
	var/datum/weakref/previous
	/// A quarter turn can extend into the next straight tile once its heading is known.
	var/quarter_turn = FALSE

/// The snow lip is drawn on ice turfs. Clip the whole stroke, including the parts
/// reaching onto neighboring tiles, to the same bank masks used by the pond.
/obj/effect/temp_visual/skate_mark/sleigh/Initialize(mapload, from, to_dir = 0)
	. = ..()
	var/icon/snow
	for(var/turf/open/floor/peppermint_ice/ice in RANGE_TURFS(1, src))
		if(!snow)
			snow = icon(icon, icon_state)
			snow.DrawBox(COLOR_WHITE, 1, 1, snow.Width(), snow.Height())
		var/left = (ice.x - x) * ICON_SIZE_X - pixel_x + 1
		var/bottom = (ice.y - y) * ICON_SIZE_Y - pixel_y + 1
		snow.Blend(icon(ice.icon, "bank-[ice.smoothing_junction]"), ICON_MULTIPLY, left, bottom)
	if(snow)
		add_filter("shore", 1, alpha_mask_filter(icon = snow))

/// A turn confined to one tile leaves just four pixels for the inner runner.
/// Borrow half a tile from each neighboring straight, keeping tight turns independent.
/obj/effect/temp_visual/skate_mark/sleigh/proc/finish_stroke(heading)
	var/obj/effect/temp_visual/skate_mark/sleigh/prior = previous?.resolve()
	previous = null
	if(heading == REVERSE_DIR(entry) && prior?.quarter_turn)
		prior.icon_state += "-out"
		entry = 0
	quarter_turn = entry && !ISDIAGONALDIR(heading) && (heading == turn(entry, 90) || heading == turn(entry, -90))
	icon_state = "track-[entry]-[heading]"
	if(!quarter_turn || !prior || (prior.entry && prior.entry != entry))
		return
	icon_state += "-in"
	if(prior.entry)
		prior.icon_state = "track-[prior.entry]-0"
	else
		qdel(prior)
