/obj/structure/figgy_lost_found
	name = "lost and found"
	desc = "Someone has carefully matched up the mittens. One green mitten is still waiting for its mate."
	icon = 'modular_aphelion/modules/christmas_planet/icons/figgy_den.dmi'
	icon_state = "lost_found"
	anchored = TRUE

/obj/structure/figgy_lost_found/Initialize(mapload)
	. = ..()
	create_storage(max_slots = 7, max_specific_storage = WEIGHT_CLASS_NORMAL, max_total_storage = 14)

/datum/ai_controller/basic_controller/figgy
	behavior_tree_json = "modular_aphelion/modules/christmas_planet/code/figgy.bt.json"
	ai_movement = /datum/ai_movement/basic_avoidance
	ai_traits = PASSIVE_AI_FLAGS

/datum/pet_command/follow/start_active/figgy/add_new_friend(mob/living/tamer)
	var/mob/living/basic/pet/figgy/stoat = weak_parent.resolve()
	if(stoat?.can_follow_cook(tamer))
		return ..()

/datum/pet_command/follow/start_active/figgy/execute_action(datum/ai_controller/controller)
	. = ..()
	controller.ai_traits |= RUN_WHILE_UNWATCHED
	controller.reset_ai_status()

/datum/pet_command/follow/start_active/figgy/command_ended(datum/ai_controller/controller)
	// Stop the active movement before the command removes its follow subtree.
	controller.cancel_current_plan()
	controller.ai_traits &= ~RUN_WHILE_UNWATCHED
	controller.reset_ai_status()
	return ..()

/datum/award/achievement/misc/figgy_pudding
	name = "Bring Me a Figgy Pudding"
	desc = "Helped Figgy polish off a three-course Christmas dinner."
	database_id = "Figgy Pudding"
	icon = 'modular_aphelion/modules/christmas_planet/icons/figgy.dmi'
	icon_state = "pudding"

/mob/living/basic/pet/winter_stoat
	abstract_type = /mob/living/basic/pet/winter_stoat
	icon = 'modular_aphelion/modules/christmas_planet/icons/figgy.dmi'
	icon_state = "figgy"
	icon_living = "figgy"
	icon_dead = "figgy_dead"
	health = 40
	maxHealth = 40
	density = FALSE
	pass_flags = PASSMOB | PASSTABLE
	faction = list(FACTION_NEUTRAL)
	response_help_continuous = "pets"
	response_help_simple = "pet"
	ai_controller = /datum/ai_controller/basic_controller/figgy
	inhand_holder_type = /obj/item/mob_holder/winter_stoat
	var/obj/effect/temp_visual/figgy_thought/thought
	/// Keep the bond while the active follow target is out of reach.
	var/datum/weakref/family_leader
	/// Follow the person who brought us aboard until the family catches up.
	var/datum/weakref/station_carrier

	/// Latest giver per item while it settles on the floor.
	var/list/food_offers

/mob/living/basic/pet/winter_stoat/Destroy()
	QDEL_NULL(thought)
	return ..()

/mob/living/basic/pet/winter_stoat/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change)
	. = ..()
	QDEL_NULL(thought)
	if(icon_state == "curled")
		icon_state = icon_living

/mob/living/basic/pet/winter_stoat/proc/ready()
	return ai_controller && !client && stat == STABLE && isturf(loc) && !buckled && !pulledby && (mobility_flags & MOBILITY_MOVE)

/mob/living/basic/pet/winter_stoat/proc/watch_for_food()
	var/static/list/connections = list(COMSIG_ATOM_ENTERED = PROC_REF(on_food_entered))
	AddComponent(/datum/component/connect_range, tracked = src, connections = connections, range = 1, works_in_containers = FALSE)

/mob/living/basic/pet/winter_stoat/proc/on_food_entered(turf/source, atom/movable/food, atom/old_loc)
	SIGNAL_HANDLER
	if(!istype(food, /obj/item/food) || old_loc == src)
		return
	// Throwing starts with a drop. Wait until the item stops moving before taking it.
	var/mob/living/giver = food.throwing ? food.throwing.get_thrower() : old_loc
	var/datum/weakref/offer = WEAKREF(food)
	if(!LAZYFIND(food_offers, offer))
		addtimer(CALLBACK(src, PROC_REF(check_food), offer), 0.5 SECONDS, TIMER_DELETE_ME)
	LAZYSET(food_offers, offer, istype(giver) ? WEAKREF(giver) : null)

/mob/living/basic/pet/winter_stoat/proc/check_food(datum/weakref/offer)
	var/datum/weakref/giver = food_offers[offer]
	LAZYREMOVE(food_offers, offer)
	var/obj/item/food/food = offer.resolve()
	if(!food || !isturf(food.loc) || food.throwing || food.anchored || food.pulledby || !ready() || !Adjacent(food))
		return
	take_floor_food(food, giver?.resolve())

/mob/living/basic/pet/winter_stoat/proc/take_floor_food(obj/item/food/food, mob/living/giver)
	return

/mob/living/basic/pet/winter_stoat/proc/set_stoat_emotes(list/actions)
	ai_controller.set_blackboard_key(BB_BASIC_MOB_SPEAK_LINES, list(
		BB_EMOTE_HEAR = list("chirps softly."),
		BB_EMOTE_SOUND = list('sound/mobs/non-humanoids/stoat/stoat_sounds.ogg'),
		BB_EMOTE_SEE = actions,
		BB_SPEAK_CHANCE = 3,
	))

/mob/living/basic/pet/winter_stoat/Life(seconds_per_tick = SSMOBS_DT)
	. = ..()
	if(. && (family_leader || station_carrier))
		update_family_follow()

/obj/item/mob_holder/winter_stoat/update_visuals(mob/living/contained)
	. = ..()
	lefthand_file = contained.icon
	righthand_file = contained.icon

/obj/item/mob_holder/winter_stoat/get_worn_offsets(hand_index, bodyshape)
	var/vector/offsets = ..()
	if(hand_index)
		offsets.x += IS_LEFT_INDEX(hand_index) ? 5 : -5
		offsets.y += 6
	return offsets

/obj/item/mob_holder/winter_stoat/equipped(mob/user, slot, initial)
	. = ..()
	var/mob/living/basic/pet/winter_stoat/stoat = held_mob
	if(!(slot & ITEM_SLOT_HANDS) || !istype(stoat) || stoat.GetComponent(/datum/component/obeys_commands))
		return
	stoat.station_carrier = WEAKREF(user)
	stoat.update_family_follow()

/mob/living/basic/pet/winter_stoat/proc/follow_family(mob/living/basic/pet/winter_stoat/leader)
	family_leader = WEAKREF(leader)
	update_family_follow()

/mob/living/basic/pet/winter_stoat/proc/update_family_follow()
	if(!ai_controller)
		return
	var/mob/living/leader = family_leader?.resolve()
	if(family_leader && (!leader || leader.stat == DEAD))
		family_leader = null
		station_carrier = null
		leader = null
	if(station_carrier && isturf(loc))
		var/mob/living/carrier = station_carrier.resolve()
		if(!carrier || carrier.stat == DEAD || !is_station_level(z) || leader?.z == z)
			station_carrier = null
		else
			leader = carrier
	if(!leader || !ready() || !isturf(leader.loc) || leader.stat != STABLE || leader.z != z)
		if(ai_controller.ai_traits & RUN_WHILE_UNWATCHED)
			ai_controller.cancel_current_plan()
			ai_controller.set_behavior_tree_override(SUBPLAN_ID_PET_COMMAND, null)
			ai_controller.clear_blackboard_key(BB_CURRENT_PET_TARGET)
			ai_controller.ai_traits &= ~RUN_WHILE_UNWATCHED
			ai_controller.reset_ai_status()
		return
	if(ai_controller.blackboard[BB_CURRENT_PET_TARGET] == leader)
		return
	ai_controller.set_blackboard_key(BB_CURRENT_PET_TARGET, leader)
	ai_controller.set_behavior_tree_override(SUBPLAN_ID_PET_COMMAND, /datum/bt_node/subtree/pet_command/follow)
	ai_controller.ai_traits |= RUN_WHILE_UNWATCHED
	ai_controller.reset_ai_status()

/mob/living/basic/pet/figgy
	parent_type = /mob/living/basic/pet/winter_stoat
	name = "Figgy"
	desc = "A winter stoat in a pair of tiny red mittens."
	gender = MALE
	/// Shared by everyone feeding him. A full stoat has no more requests.
	var/obj/item/food/craving = /obj/item/food/cookie/christmas/gingerbread
	/// Remember the cooks until he is ready to follow them.
	var/list/cooks = list()
	var/turf/home
	var/peeking = FALSE
	var/playing = FALSE
	COOLDOWN_DECLARE(playtime)
	COOLDOWN_DECLARE(presents)
	/// Finish showing a late offer before ducking back into the bin.
	var/retreat_at

/mob/living/basic/pet/figgy/Initialize(mapload)
	. = ..()
	watch_for_food()
	move_resist = INFINITY
	home = get_turf(src)
	addtimer(CALLBACK(src, PROC_REF(settle_down)), 10 SECONDS, TIMER_LOOP | TIMER_DELETE_ME)
	set_stoat_emotes(list("rubs his mittens together.", "sniffs the air.", "sweeps the snow with his tail."))
	addtimer(CALLBACK(src, PROC_REF(peek)), 5 MINUTES, TIMER_DELETE_ME)

/mob/living/basic/pet/figgy/Destroy()
	home = null
	return ..()

/mob/living/basic/pet/figgy/proc/peek()
	if(!craving)
		return
	addtimer(CALLBACK(src, PROC_REF(peek)), 5 MINUTES, TIMER_DELETE_ME)
	if(stat != STABLE || loc != home || buckled)
		return
	var/obj/structure/christmas_chute/hole/hole = locate() in range(6, src)
	if(!hole?.other || !hole.emerge(src, 17))
		return
	peeking = TRUE
	retreat_at = world.time + 20 SECONDS
	setDir(SOUTH)
	show_food()
	addtimer(CALLBACK(src, PROC_REF(look_around), WEST), 4 SECONDS, TIMER_DELETE_ME)
	addtimer(CALLBACK(src, PROC_REF(look_around), EAST), 9 SECONDS, TIMER_DELETE_ME)
	addtimer(CALLBACK(src, PROC_REF(look_around), SOUTH), 14 SECONDS, TIMER_DELETE_ME)

/mob/living/basic/pet/figgy/proc/look_around(direction)
	if(craving && stat == STABLE && peeking)
		setDir(direction)

/mob/living/basic/pet/figgy/proc/retreat()
	if(!peeking)
		return
	QDEL_NULL(thought)
	peeking = FALSE
	forceMove(home)
	setDir(SOUTH)

/mob/living/basic/pet/figgy/proc/wish()
	if(craving == /obj/item/food/cookie/christmas/gingerbread)
		return "a frosted star-shaped gingerbread cookie"
	if(craving == /obj/item/food/cakeslice/bundt)
		return "a slice of cranberry orange Bundt cake"
	return "figgy pudding"

/mob/living/basic/pet/figgy/examine(mob/user)
	. = ..()
	if(craving && stat == STABLE)
		. += span_notice("He wants [wish()].")
	else if(!craving && stat == STABLE)
		. += span_notice("He likes figgy pudding, pulling Christmas crackers and chasing snowballs.")

/mob/living/basic/pet/figgy/attack_hand(mob/living/carbon/human/user, list/modifiers)
	. = ..()
	if(stat == STABLE && !playing && isturf(loc) && !user.combat_mode && !LAZYACCESS(modifiers, RIGHT_CLICK))
		show_food()

/mob/living/basic/pet/figgy/proc/show_food(obj/item/food/rejected)
	icon_state = icon_living
	QDEL_NULL(thought)
	thought = new(loc, src, craving || /obj/item/toy/xmas_cracker, rejected)
	if(peeking)
		var/leave_at = clamp(world.time + thought.duration, retreat_at, retreat_at + 6 SECONDS)
		addtimer(CALLBACK(src, PROC_REF(retreat)), max(world.tick_lag, leave_at - world.time), TIMER_UNIQUE | TIMER_OVERRIDE | TIMER_NO_HASH_WAIT | TIMER_DELETE_ME)

/mob/living/basic/pet/figgy/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!craving && stat == STABLE && istype(tool, /obj/item/toy/xmas_cracker))
		return pull_cracker(user, tool)
	if(!istype(tool, /obj/item/food) || stat != STABLE)
		return ..()
	if(playing || !isturf(loc))
		return ITEM_INTERACT_BLOCKING
	if(!wants_food(tool))
		if(!craving)
			balloon_alert(user, "all full!")
			return ITEM_INTERACT_BLOCKING
		show_food(tool)
		to_chat(user, span_notice("Figgy shakes his head. He wants [wish()]."))
		return ITEM_INTERACT_BLOCKING
	if(!user.temporarilyRemoveItemFromInventory(tool))
		return ITEM_INTERACT_BLOCKING
	eat_course(tool, user)
	return ITEM_INTERACT_SUCCESS

/mob/living/basic/pet/figgy/proc/wants_food(obj/item/food/food)
	if(!istype(food, craving || /obj/item/food/christmas_pudding))
		return FALSE
	var/obj/item/food/cookie/christmas/gingerbread/cookie = food
	return !istype(cookie) || (cookie.shape == "star" && cookie.iced)

/mob/living/basic/pet/figgy/take_floor_food(obj/item/food/food, mob/living/giver)
	if(!playing && wants_food(food))
		eat_course(food, giver)

/mob/living/basic/pet/figgy/proc/eat_course(obj/item/food/tool, mob/living/user)
	visible_message(span_notice("Figgy takes [tool] in his mittens and nibbles it up."))
	playsound(src, 'sound/mobs/non-humanoids/stoat/stoat_sounds.ogg', 45, TRUE)
	qdel(tool)
	switch(craving)
		if(/obj/item/food/cookie/christmas/gingerbread)
			craving = /obj/item/food/cakeslice/bundt
		if(/obj/item/food/cakeslice/bundt)
			craving = /obj/item/food/christmas_pudding
		else
			var/first_pudding = !isnull(craving)
			if(first_pudding)
				finish_dinner(user)
			pudding_dance(first_pudding)
			return
	if(user)
		cooks |= WEAKREF(user)
	show_food()

/mob/living/basic/pet/figgy/proc/pudding_dance(first_pudding)
	start_play()
	new /obj/effect/temp_visual/heart(loc)
	visible_message(span_notice("Figgy does a happy little pudding dance!"))
	dance_rotate(src, set_original_dir = TRUE)
	animate(src, pixel_z = 7, time = 2, loop = 3, easing = QUAD_EASING | EASE_OUT)
	animate(pixel_z = 0, time = 2, easing = QUAD_EASING | EASE_IN)
	addtimer(CALLBACK(src, PROC_REF(end_play), first_pudding), 1.3 SECONDS, TIMER_DELETE_ME)

/mob/living/basic/pet/figgy/proc/can_follow_cook(mob/living/cook)
	return isturf(cook?.loc) && cook.stat == STABLE && cook.z == z

/mob/living/basic/pet/figgy/proc/finish_dinner(mob/living/user)
	if(!can_follow_cook(user))
		if(user)
			cooks |= WEAKREF(user)
		user = null
		for(var/datum/weakref/cook as anything in cooks)
			var/mob/living/candidate = cook.resolve()
			if(can_follow_cook(candidate))
				user = candidate
				break
		if(!user)
			return
	craving = null
	move_resist = initial(move_resist)
	if(peeking)
		peeking = FALSE
		forceMove(get_step(src, SOUTH))
	learn_commands()
	AddElement(/datum/element/can_be_held)
	ai_controller.set_blackboard_key(BB_TAMED, TRUE)
	befriend(user)
	for(var/datum/weakref/cook as anything in cooks)
		var/mob/living/helper = cook.resolve()
		if(helper && helper != user)
			befriend(helper)
	cooks = null
	award_christmas_visitors(/datum/award/achievement/misc/figgy_pudding)

/mob/living/basic/pet/figgy/proc/learn_commands()
	var/datum/component/obeys_commands/commands = AddComponent(/datum/component/obeys_commands, list(/datum/pet_command/follow/start_active/figgy, /datum/pet_command/idle, /datum/pet_command/free))
	for(var/mob/living/cook as anything in ai_controller.blackboard[BB_FRIENDS_LIST])
		commands.add_friend(src, cook)

/mob/living/basic/pet/figgy/update_family_follow()
	. = ..()
	if(!family_leader && !station_carrier)
		learn_commands()

/// Wake on movement or interaction. Never put the mob to sleep mechanically.
/mob/living/basic/pet/figgy/proc/settle_down()
	if(!ai_controller || stat != STABLE || !isturf(loc) || peeking || playing || thought || client)
		return
	if(craving)
		if(loc == home)
			icon_state = "curled"
		return
	var/mob/living/basic/pet/twiggy/partner = ai_controller.blackboard[BB_CURRENT_PET_TARGET]
	if(istype(partner) && is_station_level(z) && ready() && Adjacent(partner))
		icon_state = "curled"
		return
	for(var/obj/structure/fireplace/fire in range(1, src))
		if(fire.lit && Adjacent(fire))
			icon_state = "curled"
			return
	icon_state = icon_living
	var/mob/living/carbon/human/friend = ai_controller.blackboard[BB_CURRENT_PET_TARGET]
	if(!istype(friend) || !Adjacent(friend) || !COOLDOWN_FINISHED(src, playtime))
		return
	if(friend.client && COOLDOWN_FINISHED(src, presents) && prob(15))
		var/list/drifts = list()
		for(var/turf/open/misc/snow/actually_safe/christmas_planet/snow in view(3, src))
			if(get_dist(src, snow) >= 2 && !snow.is_blocked_turf())
				drifts += snow
		if(length(drifts))
			chase_snow(friend, pick(drifts))
			return
	var/obj/item/clothing/shoes/shoes = friend.shoes
	if(!istype(shoes) || shoes.fastening_type != SHOES_LACED)
		return
	COOLDOWN_START(src, playtime, 1 MINUTES)
	face_atom(friend)
	animate(src, pixel_w = (friend.x - x) * 8, pixel_z = (friend.y - y) * 8, time = 2, loop = 2)
	animate(pixel_w = 0, pixel_z = 0, time = 1)
	visible_message(span_notice("Figgy gives [friend]'s shoelaces a little tug."))
	show_food()

/mob/living/basic/pet/figgy/proc/start_play()
	QDEL_NULL(thought)
	icon_state = icon_living
	playing = TRUE
	ADD_TRAIT(src, TRAIT_AI_PAUSED, REF(src))
	COOLDOWN_START(src, playtime, 1 MINUTES)

/mob/living/basic/pet/figgy/proc/end_play(ask_for_cracker = FALSE)
	playing = FALSE
	REMOVE_TRAIT(src, TRAIT_AI_PAUSED, REF(src))
	if(ask_for_cracker && stat == STABLE && isturf(loc))
		show_food()

/mob/living/basic/pet/figgy/befriend(mob/living/new_friend)
	. = ..()
	if(.)
		RegisterSignal(new_friend, COMSIG_MOB_THROW, PROC_REF(watch_throw))

/mob/living/basic/pet/figgy/unfriend(mob/living/old_friend)
	. = ..()
	if(.)
		UnregisterSignal(old_friend, COMSIG_MOB_THROW)

/mob/living/basic/pet/figgy/proc/watch_throw(mob/living/thrower)
	SIGNAL_HANDLER
	var/obj/item/toy/snowball/ball = thrower.get_active_held_item()
	if(istype(ball) && ai_controller.blackboard[BB_CURRENT_PET_TARGET] == thrower)
		// Snowballs delete themselves before the normal landing signal.
		RegisterSignal(ball, COMSIG_MOVABLE_IMPACT, PROC_REF(snowball_impact), override = TRUE)

/mob/living/basic/pet/figgy/proc/snowball_impact(obj/item/toy/snowball/ball, atom/hit, datum/thrownthing/flight, caught)
	SIGNAL_HANDLER
	UnregisterSignal(ball, COMSIG_MOVABLE_IMPACT)
	if(!caught && isturf(ball.loc))
		INVOKE_ASYNC(src, PROC_REF(chase_snow), flight?.get_thrower(), ball.loc)

/mob/living/basic/pet/figgy/proc/can_play_with(mob/living/friend, require_follow = TRUE)
	if(!ready() || !friend || !isturf(friend.loc) || z != friend.z)
		return FALSE
	return !require_follow || friend == ai_controller.blackboard[BB_CURRENT_PET_TARGET]

/mob/living/basic/pet/figgy/proc/chase_snow(mob/living/friend, turf/landing)
	if(playing || !can_play_with(friend) || z != landing.z || !can_see(src, landing, length = 8))
		return
	start_play()
	bound_to_snow(WEAKREF(friend), landing)

/mob/living/basic/pet/figgy/proc/bound_to_snow(datum/weakref/partner, turf/landing, steps = 8)
	if(!can_play_with(partner.resolve()) || z != landing.z)
		end_play()
		return
	if(loc != landing)
		if(!steps || !step_to(src, landing))
			end_play()
			return
		if(loc == landing)
			animate(src, pixel_z = 12, time = 1.5, easing = QUAD_EASING | EASE_OUT)
			animate(pixel_z = 0, time = 1.5, easing = QUAD_EASING | EASE_IN)
		addtimer(CALLBACK(src, PROC_REF(bound_to_snow), partner, landing, steps - 1), 0.3 SECONDS, TIMER_DELETE_ME)
		return
	var/obj/effect/temp_visual/christmas_puff/powder = new(loc)
	powder.transform = matrix().Scale(0.25)
	if(!istype(loc, /turf/open/misc/snow/actually_safe/christmas_planet) || !COOLDOWN_FINISHED(src, presents))
		end_play()
		return
	COOLDOWN_START(src, presents, 4 MINUTES)
	visible_message(span_notice("Figgy buries his nose in the snow and digs furiously with both mittens."))
	animate(src, pixel_z = -4, time = 1, loop = 5)
	animate(pixel_z = 0, time = 1)
	var/present = pick_weight(list(
		/obj/item/trash/candy = 40,
		/obj/item/trash/can/food/beans = 25,
		/obj/item/trash/raisins = 20,
		/obj/item/food/chestnuts = 10,
		/obj/item/toy/xmas_cracker = 5,
	))
	addtimer(CALLBACK(src, PROC_REF(return_to_friend), partner, present), 1 SECONDS, TIMER_DELETE_ME)

/mob/living/basic/pet/figgy/proc/pull_cracker(mob/living/user, obj/item/toy/xmas_cracker/cracker)
	if(cracker.cracked || playing || !isturf(loc) || !ishuman(user) || IS_UNCONSCIOUS_OR_CRIT(user))
		return ITEM_INTERACT_BLOCKING
	// Let Figgy pull the other end. The cracker puts the second half in the guest's freed hand.
	if(user.get_active_held_item() != cracker || !user.transferItemToLoc(cracker, loc))
		return ITEM_INTERACT_BLOCKING
	if(!cracker.attack(user, src))
		return ITEM_INTERACT_BLOCKING
	start_play()
	visible_message(span_notice("Figgy springs into a wild little weasel war dance!"))
	animate(src, pixel_w = -12, pixel_z = 12, dir = WEST, time = 1.5, loop = 3, easing = QUAD_EASING | EASE_OUT)
	animate(pixel_w = -18, pixel_z = 0, dir = SOUTH, time = 1.5, easing = QUAD_EASING | EASE_IN)
	animate(pixel_w = 2, pixel_z = 16, dir = EAST, time = 2, easing = QUAD_EASING | EASE_OUT)
	animate(pixel_w = 14, pixel_z = 0, dir = NORTH, time = 2, easing = QUAD_EASING | EASE_IN)
	animate(pixel_w = 8, pixel_z = 8, dir = WEST, time = 1)
	animate(pixel_w = 0, pixel_z = 0, dir = SOUTH, time = 1)
	addtimer(CALLBACK(src, PROC_REF(return_to_friend), WEAKREF(user)), 2.7 SECONDS, TIMER_DELETE_ME)
	return ITEM_INTERACT_SUCCESS

/mob/living/basic/pet/figgy/proc/return_to_friend(datum/weakref/partner, present, steps = 8)
	var/mob/living/friend = partner.resolve()
	if(can_play_with(friend, require_follow = !isnull(present)))
		if(Adjacent(friend))
			face_atom(friend)
			if(present)
				var/obj/item/gift = new present(friend.loc)
				visible_message(span_notice("Figgy proudly lays [gift] at [friend]'s feet."))
			else
				visible_message(span_notice("Figgy wraps both mittens around [friend]'s ankle and squeezes!"))
			new /obj/effect/temp_visual/heart(loc)
		else if(steps && get_dist(src, friend) <= 9 && step_to(src, friend, 1))
			addtimer(CALLBACK(src, PROC_REF(return_to_friend), partner, present, steps - 1), 0.3 SECONDS, TIMER_DELETE_ME)
			return
	end_play()

/obj/effect/temp_visual/figgy_thought
	icon = 'icons/effects/effects.dmi'
	icon_state = "thought_bubble"
	layer = ABOVE_ALL_MOB_LAYER
	randomdir = FALSE
	duration = 4 SECONDS
	pixel_x = 9
	alpha = 0
	appearance_flags = KEEP_TOGETHER
	var/mob/living/basic/pet/winter_stoat/owner

/obj/effect/temp_visual/figgy_thought/Initialize(mapload, mob/living/basic/pet/winter_stoat/stoat, obj/item/wanted, obj/item/food/rejected)
	if(rejected)
		duration += 2 SECONDS
	. = ..()
	if(!stoat || !wanted)
		return INITIALIZE_HINT_QDEL
	owner = stoat
	pixel_y = 21 + stoat.pixel_z
	var/state = wanted == /obj/item/food/cookie/christmas/gingerbread ? "gingerbreadcookie_star" : initial(wanted.icon_state)
	var/mutable_appearance/request = mutable_appearance(initial(wanted.icon), state)
	if(!rejected)
		display(request)
		return
	var/mutable_appearance/offered = new(rejected.appearance)
	offered.pixel_x = 0
	offered.pixel_y = 0
	offered.plane = FLOAT_PLANE
	offered.layer = FLOAT_LAYER
	display(offered, TRUE)
	addtimer(CALLBACK(src, PROC_REF(display), request), 2 SECONDS, TIMER_DELETE_ME)

/obj/effect/temp_visual/figgy_thought/Destroy()
	if(owner?.thought == src)
		owner.thought = null
	owner = null
	return ..()

/obj/effect/temp_visual/figgy_thought/proc/display(mutable_appearance/food, rejected = FALSE)
	cut_overlays()
	food.pixel_y = 2
	add_overlay(food)
	if(rejected)
		add_overlay(mutable_appearance('modular_aphelion/modules/christmas_planet/icons/figgy.dmi', "wrong"))
	animate(src, alpha = 255, time = 0.2 SECONDS)
	animate(time = rejected ? 1.3 SECONDS : 3.3 SECONDS)
	animate(alpha = 0, time = 0.5 SECONDS)
