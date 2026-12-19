/datum/award/achievement/misc/mistlestoat
	name = "Under the Mistlestoat"
	desc = "Figgy and Twiggy started a family."
	database_id = "Under the Mistlestoat"
	icon = 'modular_aphelion/modules/christmas_planet/icons/twiggy_badge.dmi'
	icon_state = "mistlestoat"

/datum/award/achievement/misc/stoat_contraband
	name = "Emotional Support Contraband"
	desc = "Got Figgy, Twiggy, Pip and Bud together on the station."
	database_id = "Stoat Contraband"
	icon = 'modular_aphelion/modules/christmas_planet/icons/twiggy_badge.dmi'
	icon_state = "stoat_contraband"

/datum/award/achievement/misc/stoat_contraband/get_ui_data(list/award_data, datum/achievement_data/holder)
	. = ..()
	if(!award_data["value"])
		award_data["name"] = "Hidden achievement"
		award_data["desc"] = "???"
		award_data["icon_class"] = null

/obj/structure/mineral_door/wood/baking_lodge/Initialize(mapload)
	. = ..()
	var/obj/item/mistletoe/sprig = new(loc)
	sprig.hang_on(src)

/obj/structure/twiggy_stash
	name = "hollow log"
	desc = "Something has lined it with pine needles. There's just enough room to reach inside."
	icon = 'modular_aphelion/modules/christmas_planet/icons/twiggy.dmi'
	icon_state = "stash"
	anchored = TRUE
	resistance_flags = INDESTRUCTIBLE

/obj/structure/twiggy_stash/Initialize(mapload)
	. = ..()
	create_storage(max_slots = 30, max_specific_storage = WEIGHT_CLASS_BULKY, max_total_storage = 120)

/obj/structure/twiggy_stash/attack_hand(mob/living/user, list/modifiers)
	. = ..()
	if(!. && !user.combat_mode)
		return atom_storage.open_storage(user)

/atom/movable/screen/fullscreen/valley_viewer
	icon = 'icons/blanks/480x480.dmi'
	icon_state = "nothing"
	plane = HUD_PLANE
	appearance_flags = APPEARANCE_UI | KEEP_TOGETHER
	alpha = 0
	var/mob/living/visitor
	var/atom/movable/screen/valley_panorama/panorama

/atom/movable/screen/fullscreen/valley_viewer/Initialize(mapload)
	. = ..()
	// Keep the mask and scenery under the same transform, including on widescreen.
	overlays += mutable_appearance('modular_aphelion/modules/christmas_planet/icons/viewfinder.dmi', "lenses")

/atom/movable/screen/fullscreen/valley_viewer/Destroy()
	if(visitor?.client && !visitor.screens["valley_viewer"])
		winset(visitor.client, "default-[REF("Escape")]", "command=[SSinput.macro_set["Escape"]]")
		visitor.client.reset_held_keys()
		visitor.client.next_move_dir_add = NONE
	visitor = null
	QDEL_NULL(panorama)
	return ..()

/atom/movable/screen/fullscreen/valley_viewer/proc/watch(mob/living/user, obj/structure/valley_viewer/viewer)
	visitor = user
	RegisterSignals(viewer, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING), PROC_REF(leave))
	RegisterSignals(user, list(COMSIG_MOVABLE_MOVED, COMSIG_MOB_LOGOUT, COMSIG_MOB_INCAPACITATE_CHANGED, COMSIG_QDELETING), PROC_REF(leave))
	RegisterSignal(user, COMSIG_MOB_CLIENT_PRE_LIVING_MOVE, PROC_REF(block_walk))
	RegisterSignal(user, COMSIG_MOB_KEYDOWN, PROC_REF(on_key))
	// Escape normally opens the menu without reaching the mob's key handler.
	if(user.client)
		winset(user.client, "default-[REF("Escape")]", "command=\"KeyDown \\\"Escape\\\" 0 0 0 0\"")

/atom/movable/screen/fullscreen/valley_viewer/proc/leave()
	SIGNAL_HANDLER
	if(visitor.screens["valley_viewer"] == src)
		visitor.clear_fullscreen("valley_viewer", FALSE)

/atom/movable/screen/fullscreen/valley_viewer/proc/block_walk()
	SIGNAL_HANDLER
	return COMSIG_MOB_CLIENT_BLOCK_PRE_LIVING_MOVE

/atom/movable/screen/fullscreen/valley_viewer/proc/on_key(mob/living/user, key, client/controller)
	SIGNAL_HANDLER
	if(key == "Escape")
		leave()
		return
	var/direction = controller?.movement_keys[key]
	if(direction && panorama)
		panorama.pan(direction, user.ckey)

/// Only show the magnified ridge if nobody interrupted the view.
/atom/movable/screen/fullscreen/valley_viewer/proc/focus()
	panorama = new
	vis_contents += panorama
	mouse_opacity = MOUSE_OPACITY_OPAQUE
	if(visitor.client?.intended_direction)
		panorama.pan(visitor.client.intended_direction, visitor.ckey)
	animate(src, transform = matrix(transform).Scale(1.12), time = 0.6 SECONDS, easing = SINE_EASING | EASE_OUT)

/atom/movable/screen/fullscreen/valley_viewer/Click(location, control, params)
	if(usr.screens["valley_viewer"] != src || !panorama)
		return
	var/list/click = params2list(params)
	var/x_pos = text2num(click[ICON_X])
	var/y_pos = text2num(click[ICON_Y])
	if(!x_pos || y_pos < 112 || y_pos > 368)
		return
	if(abs(x_pos - 240) <= 16)
		if(abs(y_pos - 240) <= 16)
			leave()
		return
	panorama.pan(x_pos < 240 ? WEST : EAST, usr.ckey)

/// Share the ridge art, but let each viewer slide it independently behind the lenses.
/atom/movable/screen/valley_panorama
	icon = 'modular_aphelion/modules/christmas_planet/icons/valley_rift.dmi'
	icon_state = "clear"
	pixel_x = -64
	pixel_y = 298
	pixel_z = 32
	appearance_flags = PIXEL_SCALE
	vis_flags = VIS_INHERIT_PLANE | VIS_INHERIT_LAYER | VIS_UNDERLAY
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/atom/movable/screen/valley_panorama/Initialize(mapload)
	. = ..()
	var/static/list/scenery
	if(!scenery)
		scenery = list()
		var/matrix/zoom = matrix().Scale(2)
		for(var/column in 2 to 12)
			for(var/row in 0 to 4)
				var/mutable_appearance/tile = mutable_appearance('modular_aphelion/modules/christmas_planet/icons/valley.dmi', "ridge-[column]-[row]")
				tile.transform = zoom
				tile.pixel_x = 224 + (column - 7) * 64 - pixel_x
				tile.pixel_y = 320 - row * 64 - pixel_y
				scenery += tile
	underlays = scenery

/// Only the first pan west starts the sighting. The client plays it through even if the viewer turns away.
/atom/movable/screen/valley_panorama/proc/pan(direction, viewer_key)
	var/static/list/witnesses = list()
	var/const/pan_step = 144
	var/list/offset = dir2offset(direction)
	var/horizontal = clamp(pixel_w - offset[1] * pan_step, -pan_step, pan_step)
	var/vertical = clamp(pixel_z - offset[2] * 32, 0, 64)
	if(horizontal == pixel_w && vertical == pixel_z)
		return FALSE
	var/discover = horizontal > 0 && pixel_w == 0 && viewer_key && !witnesses[viewer_key]
	animate(src, pixel_w = horizontal, pixel_z = discover ? 0 : vertical, time = 0.6 SECONDS, easing = SINE_EASING)
	if(!discover)
		return FALSE
	witnesses[viewer_key] = TRUE
	flick("sighting", src)
	return TRUE

/obj/structure/valley_viewer
	name = "scenic viewer"
	desc = "Free of charge. Keep an eye on your belongings."
	icon = 'modular_aphelion/modules/christmas_planet/icons/viewer.dmi'
	icon_state = "viewer"
	pixel_y = 16
	anchored = TRUE
	density = TRUE

/obj/structure/valley_viewer/attack_hand(mob/living/user, list/modifiers)
	. = ..()
	if(!. && !user.combat_mode && ishuman(user))
		look_out(user)
		return TRUE

/obj/structure/valley_viewer/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!ishuman(user) || user.combat_mode)
		return ..()
	look_out(user)
	return ITEM_INTERACT_SUCCESS

/obj/structure/valley_viewer/proc/look_out(mob/living/carbon/human/user)
	if(user.screens["valley_viewer"] || !user.Adjacent(src) || !user.can_perform_action(src))
		return
	user.face_atom(src)
	user.playsound_local(src, 'sound/items/weapons/scope.ogg', 40, TRUE)
	var/atom/movable/screen/fullscreen/valley_viewer/lenses = user.overlay_fullscreen("valley_viewer", /atom/movable/screen/fullscreen/valley_viewer)
	lenses.watch(user, src)
	var/matrix/focused = matrix(lenses.transform)
	lenses.transform = matrix(focused).Scale(1.5)
	animate(lenses, alpha = 255, transform = focused, time = 0.7 SECONDS, easing = QUAD_EASING | EASE_OUT)
	var/focused_ok = do_after(user, 1.2 SECONDS, target = lenses, show_progress = FALSE)
	if(QDELETED(lenses) || user.screens["valley_viewer"] != lenses)
		return
	var/mob/living/basic/pet/twiggy/thief = locate() in range(1, src)
	if(!focused_ok || !user.Adjacent(src) || thief?.steal(user))
		lenses.leave()
		return
	lenses.focus()

/mob/living/basic/pet/twiggy
	parent_type = /mob/living/basic/pet/winter_stoat
	name = "Twiggy"
	desc = "A winter stoat with a little red ribbon. She's watching your hands."
	gender = FEMALE
	icon = 'modular_aphelion/modules/christmas_planet/icons/twiggy.dmi'
	icon_state = "twiggy"
	icon_living = "twiggy"
	icon_dead = "twiggy_dead"
	/// The three destinations belong to this copy of Christmas Planet.
	var/turf/lookout
	var/obj/structure/twiggy_stash/stash
	var/turf/porch
	/// Keep the original item until it reaches the log, even if the trip gets interrupted.
	var/obj/item/loot
	var/datum/weakref/provider
	var/travelling = FALSE
	var/friendly = FALSE
	var/datum/weakref/sweetheart
	var/has_kits = FALSE
	var/family_reunited = FALSE
	var/nesting_at
	COOLDOWN_DECLARE(mischief)
	COOLDOWN_DECLARE(at_home)
	COOLDOWN_DECLARE(playtime)

/mob/living/basic/pet/twiggy/Initialize(mapload)
	. = ..()
	watch_for_food()
	lookout = get_turf(src)
	set_stoat_emotes(list("twitches her nose.", "washes her face with both paws.", "pounces on her own tail."))
	if(mapload)
		return INITIALIZE_HINT_LATELOAD

/mob/living/basic/pet/twiggy/LateInitialize()
	var/datum/turf_reservation/village = SSmapping.get_reservation_from_turf(loc)
	for(var/turf/tile as anything in village?.reserved_turfs)
		if(!stash)
			stash = locate(/obj/structure/twiggy_stash) in tile
		if(locate(/obj/structure/mineral_door/wood/baking_lodge) in tile)
			porch = get_step(tile, SOUTH)
		if(stash && porch)
			break

/mob/living/basic/pet/twiggy/Destroy()
	drop_loot()
	stash = null
	lookout = null
	porch = null
	return ..()

/mob/living/basic/pet/twiggy/death(gibbed)
	drop_loot()
	QDEL_NULL(thought)
	return ..()

/mob/living/basic/pet/twiggy/update_overlays()
	. = ..()
	if(!loot)
		return
	var/mutable_appearance/carried = new(loot.appearance)
	carried.plane = FLOAT_PLANE
	carried.layer = FLOAT_LAYER
	if(istype(loot, /obj/item/food/pizzaslice))
		// All slice sprites have their crust at the upper left. Keep that edge under her nose.
		carried.transform = matrix().Scale(dir == WEST ? -1.625 : 1.625, dir == NORTH ? -1.625 : 1.625)
		carried.pixel_x = dir == WEST ? -20 : dir == EAST ? 20 : 6
		carried.pixel_y = dir == NORTH ? 3 : dir == SOUTH ? -7 : -6
		if(dir == NORTH)
			carried.layer = BELOW_MOB_LAYER
	else
		carried.pixel_x = dir & EAST ? 8 : dir & WEST ? -8 : 0
		carried.pixel_y = (dir & NORTH ? 8 : dir & SOUTH ? -8 : 0) - 6
		carried.transform = matrix().Scale(0.65)
	. += carried

/mob/living/basic/pet/twiggy/Move(atom/newloc, direct, glide_size_override)
	var/atom/previous = loc
	var/facing = dir
	. = ..()
	if(!loot || moving_diagonally)
		return
	if(istype(loot, /obj/item/food/pizzaslice))
		// Look back toward the slice, even if only half a diagonal step succeeded.
		var/behind = get_dir(src, previous)
		setDir((behind & (EAST | WEST)) || behind || facing)
	update_appearance(UPDATE_OVERLAYS)

/mob/living/basic/pet/twiggy/Exited(atom/movable/gone, direction)
	. = ..()
	if(gone == loot)
		loot = null
		provider = null
		update_appearance(UPDATE_OVERLAYS)

/mob/living/basic/pet/twiggy/proc/drop_loot()
	if(loot)
		loot.forceMove(drop_location())

/mob/living/basic/pet/twiggy/proc/steal(mob/living/carbon/human/guest)
	if(!ready() || friendly || loot || loc != lookout || !COOLDOWN_FINISHED(src, mischief) || !stash)
		return FALSE
	var/list/choices = list(guest.get_active_held_item()) | guest.get_held_items()
	choices += list(guest.l_store, guest.r_store)
	var/datum/storage/pack
	if(istype(guest.back, /obj/item/storage/backpack) && guest.back.atom_storage && !guest.back.atom_storage.locked)
		pack = guest.back.atom_storage
		choices += pack.return_inv(recursive = FALSE)
	for(var/obj/item/item in choices)
		if((item.item_flags & DROPDEL) || HAS_TRAIT(item, TRAIT_NODROP))
			continue
		if(!istype(item, /obj/item/food/pizzaslice) && !stash.atom_storage.can_insert(item, messages = FALSE))
			continue
		if(item.loc == guest)
			if(!guest.transferItemToLoc(item, src, animated = FALSE))
				continue
		else if(!pack || item.loc != pack.real_location || !pack.remove_single(guest, item, src))
			continue
		if(QDELETED(item) || item.loc != src)
			return FALSE
		if(!Adjacent(guest))
			step_towards(src, guest)
		COOLDOWN_START(src, mischief, 2 MINUTES)
		new /obj/effect/temp_visual/telegraphing/exclamation/animated(guest.loc)
		visible_message(span_notice("Twiggy snatches [item] from [guest] and bolts for the trees!"))
		carry_home(item, guest)
		return TRUE
	want_pizza()
	return FALSE

/mob/living/basic/pet/twiggy/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/food) || !ready() || friendly)
		return ..()
	if(loot || !stash)
		return ITEM_INTERACT_BLOCKING
	if(!istype(tool, /obj/item/food/pizzaslice))
		want_pizza()
		return ITEM_INTERACT_BLOCKING
	if(!user.transferItemToLoc(tool, src, animated = FALSE) || QDELETED(tool) || tool.loc != src)
		return ITEM_INTERACT_BLOCKING
	carry_home(tool, user)
	return ITEM_INTERACT_SUCCESS

/mob/living/basic/pet/twiggy/take_floor_food(obj/item/food/food, mob/living/giver)
	if(friendly || loot || !stash || !istype(food, /obj/item/food/pizzaslice))
		return
	food.forceMove(src)
	if(!QDELETED(food) && food.loc == src)
		carry_home(food, giver)

/mob/living/basic/pet/twiggy/proc/carry_home(obj/item/item, mob/living/guest)
	QDEL_NULL(thought)
	loot = item
	if(istype(item, /obj/item/food/pizzaslice))
		provider = WEAKREF(guest)
		setDir(get_cardinal_dir(src, guest || src) || SOUTH)
		visible_message(span_notice("Twiggy gets her teeth into the crust and starts dragging [item] home."))
	icon_state = icon_living
	update_appearance(UPDATE_OVERLAYS)
	playsound(src, 'sound/mobs/non-humanoids/stoat/stoat_sounds.ogg', 45, TRUE)
	addtimer(CALLBACK(src, PROC_REF(travel)), 0.7 SECONDS, TIMER_DELETE_ME)

/mob/living/basic/pet/twiggy/proc/want_pizza()
	QDEL_NULL(thought)
	icon_state = icon_living
	thought = new(loc, src, /obj/item/food/pizzaslice/margherita, null, COOLDOWN_TIMELEFT(src, at_home))

/mob/living/basic/pet/twiggy/examine(mob/user)
	. = ..()
	var/turf/here = get_turf(src)
	if(friendly && here && is_station_level(here.z))
		. += span_notice("She's eyeing the cutlery.")
	else if(friendly)
		. += span_notice("She's waiting outside the Baking Lodge for scraps.")
	else if(!loot && !COOLDOWN_FINISHED(src, mischief))
		. += span_notice("She'd love a slice of pizza. Any kind will do.")

/mob/living/basic/pet/twiggy/attack_hand(mob/living/user, list/modifiers)
	. = ..()
	if(!ready() || user.combat_mode)
		return
	if(friendly && is_station_level(z))
		icon_state = icon_living
		COOLDOWN_START(src, playtime, 8 SECONDS)
	else if(!friendly && !loot)
		want_pizza()

/mob/living/basic/pet/twiggy/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change)
	. = ..()
	if(isturf(loc) && is_station_level(z))
		COOLDOWN_START(src, playtime, 8 SECONDS)

/mob/living/basic/pet/twiggy/proc/destination()
	if(loot)
		return get_step(stash, SOUTH)
	if(friendly)
		return porch
	if(COOLDOWN_FINISHED(src, at_home))
		return lookout
	return loc

/mob/living/basic/pet/twiggy/Life(seconds_per_tick = SSMOBS_DT)
	. = ..()
	if(!. || !ready())
		nesting_at = null
		return
	if(friendly && !sweetheart?.resolve())
		meet_figgy()
	if(travelling)
		return
	var/on_station = is_station_level(z)
	if(on_station || !lookout || z != lookout.z)
		nesting_at = null
		if(loot)
			drop_loot()
		if(friendly && on_station && COOLDOWN_FINISHED(src, playtime))
			COOLDOWN_START(src, playtime, 10 SECONDS)
			settle_on_station()
		return
	if(loc != destination() || loot)
		nesting_at = null
		travel()
	else if(friendly)
		wait_for_scraps()
	else if(!thought && icon_state != "curled")
		icon_state = "curled"

/mob/living/basic/pet/twiggy/proc/travel()
	set waitfor = FALSE
	if(travelling || !ready())
		return
	var/turf/goal = destination()
	if(!goal || goal.z != z)
		drop_loot()
		return
	travelling = TRUE
	var/turf/start = loc
	var/delay = istype(loot, /obj/item/food/pizzaslice) ? 0.35 SECONDS : 0.22 SECONDS
	if(loc != goal)
		var/list/route = get_path_to(src, goal, max_distance = 90)
		for(var/turf/next as anything in route)
			if(QDELETED(src) || !ready() || goal != destination() || get_dist(src, next) != 1 || !Move(next, get_dir(src, next), DELAY_TO_GLIDE_SIZE(delay)))
				break
			sleep(delay)
	if(QDELETED(src))
		return
	travelling = FALSE
	if(!loot || goal != destination())
		return
	if(loc == goal && ready())
		hide_loot()
	else if(loc == start)
		visible_message(span_notice("Twiggy can't get through! She lets go of [loot]."))
		drop_loot()

/mob/living/basic/pet/twiggy/proc/hide_loot()
	if(istype(loot, /obj/item/food/pizzaslice))
		visible_message(span_notice("Twiggy hauls the last inch of crust into the log and tucks in."))
		var/mob/living/guest = provider?.resolve()
		if(guest)
			befriend(guest)
		qdel(GetComponent(/datum/component/connect_range))
		friendly = TRUE
		AddElement(/datum/element/can_be_held)
		ai_controller.set_blackboard_key(BB_TAMED, TRUE)
		new /obj/effect/temp_visual/heart(loc)
		qdel(loot)
		return
	var/obj/item/treasure = loot
	drop_loot()
	if(!QDELETED(treasure) && treasure.loc == loc)
		if(stash.atom_storage.attempt_insert(treasure, messages = FALSE))
			visible_message(span_notice("Twiggy tucks [treasure] under the pine needles."))
		else
			visible_message(span_notice("Twiggy leaves [treasure] beside the log."))
	COOLDOWN_START(src, at_home, 1 MINUTES)
	want_pizza()

/mob/living/basic/pet/twiggy/proc/settle_on_station()
	if(has_kits && !family_reunited && family_together())
		for(var/mob/living/carbon/human/guest in view(4, src))
			if(guest.client && guest.stat != DEAD && !guest.client.get_award_status(/datum/award/achievement/misc/stoat_contraband))
				family_reunited = TRUE
				guest.client.give_award(/datum/award/achievement/misc/stoat_contraband, guest)
	if(COOLDOWN_FINISHED(src, mischief) && stash_trinket())
		COOLDOWN_START(src, mischief, 2 MINUTES)
		return
	icon_state = "curled"

/mob/living/basic/pet/twiggy/proc/family_together()
	var/mob/living/basic/pet/figgy/figgy = sweetheart?.resolve()
	if(!figgy || !isturf(figgy.loc) || figgy.stat != STABLE || figgy.family_leader?.resolve() != src || !Adjacent(figgy))
		return FALSE
	var/found_pip = FALSE
	var/found_bud = FALSE
	for(var/mob/living/basic/pet/stoat_kit/kit in view(2, src))
		if(kit.stat != STABLE || !isturf(kit.loc))
			continue
		if(istype(kit, /mob/living/basic/pet/stoat_kit/bud))
			if(kit.family_leader?.resolve() == src)
				found_bud = TRUE
		else if(kit.family_leader?.resolve() == figgy)
			found_pip = TRUE
	return found_pip && found_bud

/// Slide one loose item to her feet beside a table or pet bed. Nothing goes into storage.
/mob/living/basic/pet/twiggy/proc/stash_trinket()
	var/static/list/trinkets = list(
		/obj/item/kitchen/fork,
		/obj/item/kitchen/fork/plastic,
		/obj/item/kitchen/spoon,
		/obj/item/kitchen/spoon/plastic,
		/obj/item/trash/candy,
		/obj/item/trash/energybar,
		/obj/item/trash/fleet_ration,
	)
	var/turf/floor = loc
	if(!isfloorturf(floor) || !floor.can_cross_safely(src) || (locate(/obj/effect/portal) in floor))
		return FALSE
	var/obj/structure/cover
	for(var/obj/structure/nearby in view(1, src))
		if((istype(nearby, /obj/structure/table) || istype(nearby, /obj/structure/bed/dogbed)) && Adjacent(nearby))
			cover = nearby
			break
	if(!cover)
		return FALSE
	for(var/obj/item/item in oview(1, src))
		if(!(item.type in trinkets) || !isturf(item.loc) || item.anchored || item.pulledby || item.throwing)
			continue
		var/direction = get_dir(item, floor)
		if(ISDIAGONALDIR(direction) || !Adjacent(item))
			continue
		if(item.reagents?.total_volume || length(item.contents) || HAS_TRAIT(item, TRAIT_NODROP) || HAS_TRAIT(item, TRAIT_TELEKINESIS_CONTROLLED))
			continue
		var/obj/item/kitchen/fork/fork = item
		if(istype(fork) && fork.forkload)
			continue
		face_atom(item)
		if(item.Move(floor, direction) && item.loc == floor)
			icon_state = icon_living
			visible_message(span_notice("Twiggy hooks a paw around [item] and tucks it beside [cover]."))
			return TRUE
	return FALSE

/mob/living/basic/pet/twiggy/proc/meet_figgy()
	for(var/mob/living/basic/pet/figgy/figgy in view(6, src))
		if(figgy.craving || figgy.playing || !figgy.ready())
			continue
		sweetheart = WEAKREF(figgy)
		qdel(figgy.GetComponent(/datum/component/obeys_commands))
		figgy.follow_family(src)
		visible_message(span_notice("Figgy spots Twiggy and makes a beeline for her."))
		return

/mob/living/basic/pet/twiggy/proc/wait_for_scraps()
	var/mob/living/basic/pet/figgy/figgy = sweetheart?.resolve()
	if(has_kits || !figgy || figgy.stat != STABLE || !isturf(figgy.loc) || figgy.playing || !Adjacent(figgy))
		nesting_at = null
		ambush()
		return
	if(!get_hanging_mistletoe(get_step(porch, NORTH)))
		nesting_at = null
		if(!thought)
			thought = new(loc, src, /obj/item/mistletoe)
		return
	if(!nesting_at)
		QDEL_NULL(thought)
		nesting_at = world.time + 5 SECONDS
		face_atom(figgy)
		figgy.face_atom(src)
		visible_message(span_notice("Figgy very carefully straightens Twiggy's ribbon."))
		new /obj/effect/temp_visual/heart(loc)
		new /obj/effect/temp_visual/heart(figgy.loc)
		return
	if(world.time < nesting_at)
		return
	has_kits = TRUE
	visible_message(span_notice("A tiny nose pokes out from under Figgy's tail. Then another!"))
	new /mob/living/basic/pet/stoat_kit(get_step(porch, WEST), figgy)
	new /mob/living/basic/pet/stoat_kit/bud(get_step(porch, EAST), src)
	award_christmas_visitors(/datum/award/achievement/misc/mistlestoat)

/mob/living/basic/pet/twiggy/proc/ambush()
	if(!COOLDOWN_FINISHED(src, playtime))
		return
	for(var/mob/living/carbon/human/visitor in oview(1, src))
		if(!Adjacent(visitor))
			continue
		face_atom(visitor)
		visible_message(span_notice("Twiggy disappears into the snow. A little red ribbon gives her away."))
		animate(src, pixel_z = -6, alpha = 45, time = 2)
		animate(time = 6)
		animate(pixel_w = (visitor.x - x) * 13, pixel_z = 8, alpha = 255, time = 2, easing = QUAD_EASING | EASE_OUT)
		animate(pixel_w = 0, pixel_z = 0, time = 2, easing = QUAD_EASING | EASE_IN)
		COOLDOWN_START(src, playtime, 1 MINUTES)
		break

/mob/living/basic/pet/stoat_kit
	parent_type = /mob/living/basic/pet/winter_stoat
	name = "Pip"
	desc = "A little winter stoat. His eyes are bigger than his stomach."
	gender = MALE
	icon = 'modular_aphelion/modules/christmas_planet/icons/twiggy.dmi'
	icon_state = "kit"
	icon_living = "kit"
	icon_dead = "asleep"
	COOLDOWN_DECLARE(playtime)

/mob/living/basic/pet/stoat_kit/Initialize(mapload, mob/living/basic/pet/winter_stoat/parent)
	. = ..()
	AddElement(/datum/element/can_be_held)
	if(parent)
		follow_family(parent)
		new /obj/effect/temp_visual/small_smoke/halfsecond(loc)
	COOLDOWN_START(src, playtime, 10 SECONDS)

/mob/living/basic/pet/stoat_kit/Life(seconds_per_tick = SSMOBS_DT)
	. = ..()
	if(!. || !ready() || !COOLDOWN_FINISHED(src, playtime))
		return
	var/mob/living/leader = ai_controller.blackboard[BB_CURRENT_PET_TARGET]
	if(!family_leader && !station_carrier)
		COOLDOWN_START(src, playtime, 10 SECONDS)
		for(var/mob/living/basic/pet/winter_stoat/adult in view(5, src))
			if(istype(adult, /mob/living/basic/pet/stoat_kit) || !adult.ready())
				continue
			follow_family(adult)
			return
		icon_state = "asleep"
		return
	if(!is_station_level(z) && (!leader || !Adjacent(leader)))
		return
	COOLDOWN_START(src, playtime, 45 SECONDS)
	icon_state = icon_living
	if(!play())
		icon_state = "asleep"

/mob/living/basic/pet/stoat_kit/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change)
	. = ..()
	if(stat == STABLE)
		icon_state = icon_living

/mob/living/basic/pet/stoat_kit/proc/play()
	for(var/obj/item/food/snack in view(2, src))
		face_atom(snack)
		visible_message(span_notice("Pip attempts his father's pudding dance."))
		dance_rotate(src, set_original_dir = TRUE)
		animate(src, pixel_z = 4, time = 2, loop = 2)
		animate(pixel_z = 0, time = 2)
		return TRUE
	return FALSE

/mob/living/basic/pet/stoat_kit/bud
	name = "Bud"
	desc = "A little winter stoat. She's still figuring out where her paws go."
	gender = FEMALE

/mob/living/basic/pet/stoat_kit/bud/play()
	for(var/mob/living/carbon/human/visitor in oview(1, src))
		var/obj/item/clothing/shoes/shoes = visitor.shoes
		if(!istype(shoes) || shoes.fastening_type != SHOES_LACED || !Adjacent(visitor))
			continue
		face_atom(visitor)
		visible_message(span_notice("Bud pounces on [visitor]'s shoelaces and tumbles head over heels!"))
		animate(src, pixel_w = (visitor.x - x) * 10, pixel_z = 6, transform = matrix().Turn(120), time = 2)
		animate(pixel_w = 0, pixel_z = 0, transform = matrix(), time = 3)
		return TRUE
	return FALSE
