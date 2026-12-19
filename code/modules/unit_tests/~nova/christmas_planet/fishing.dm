/// The fishing clearing is separate from the skating pond and shares one hole.
/datum/unit_test/christmas_lake_fishing/Run()
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(run_loc_floor_bottom_left)
	allocated += gate
	var/turf/open/floor/christmas_lake/fishing_hole/hole
	var/obj/structure/christmas_lake_rod_rack/rack
	var/list/seats = list()
	for(var/turf/tile in RANGE_TURFS(17, gate.linked))
		if(istype(tile, /turf/open/floor/christmas_lake/fishing_hole))
			TEST_ASSERT_NULL(hole, "More than one hole on the pond.")
			hole = tile
		else if(istype(tile, /turf/open/floor/christmas_lake))
			TEST_ASSERT(!HAS_TRAIT(tile, TRAIT_FISHING_SPOT), "An uncut tile allows fishing.")
		for(var/obj/structure/chair/stool/christmas_lake/seat in tile)
			seats += seat
		if(!rack)
			rack = locate() in tile
	TEST_ASSERT_NOTNULL(hole, "Missing the pre-cut fishing hole.")
	TEST_ASSERT_NOTNULL(rack, "Missing the rod rack.")
	var/obj/structure/christmas_lake_worm_bin/bin = locate() in orange(1, rack)
	TEST_ASSERT_NOTNULL(bin, "Missing the worm bin beside the rack.")
	var/obj/structure/christmas_chute/bin/trash = locate() in orange(4, hole)
	TEST_ASSERT_NOTNULL(trash, "Missing the wooden fishing trash bin.")
	TEST_ASSERT("front" in icon_states(trash.icon), "Missing the front of the bin.")
	TEST_ASSERT_EQUAL(length(seats), 4, "There should be four places to sit.")
	TEST_ASSERT(HAS_TRAIT(hole, TRAIT_CATCH_AND_RELEASE), "The hole must allow releases.")
	TEST_ASSERT(HAS_TRAIT(hole, TRAIT_UNLINKABLE_FISHING_SPOT), "A portal can copy the fishing hole.")
	var/datum/component/fishing_spot/spot = hole.GetComponent(/datum/component/fishing_spot)
	TEST_ASSERT(istype(spot, /datum/component/fishing_spot/christmas_lake), "Missing the local fishing spot.")
	var/datum/fish_source/pond = spot.fish_source
	TEST_ASSERT_EQUAL(length(pond.fish_table), 8, "Unexpected catch table.")
	TEST_ASSERT_EQUAL(pond.fish_table[/obj/item/fish/yule_log], 3, "Wrong log weight.")
	TEST_ASSERT_EQUAL(pond.fish_table[/obj/item/fish/aurora_trout], 6, "Wrong trout weight.")
	TEST_ASSERT_EQUAL(pond.fish_table[/obj/item/fish/candlefin_smelt], 20, "Wrong smelt weight.")
	var/list/anglers = list()
	for(var/obj/structure/chair/stool/seat as anything in seats)
		TEST_ASSERT(istype(seat.loc, /turf/open/misc/snow/actually_safe/christmas_planet), "The stool needs a snow bank.")
		var/mob/living/carbon/human/consistent/caster = allocate(__IMPLIED_TYPE__, seat.loc)
		var/obj/item/fishing_rod/pole = allocate(__IMPLIED_TYPE__)
		seat.buckle_mob(caster)
		caster.put_in_hands(pole)
		anglers[caster] = pole
		pole.cast_line(hole, caster)
		TEST_ASSERT(caster.buckled && pole.casting, "Could not cast from [COORD(seat)].")
	var/mob/living/dropper = anglers[1]
	var/mob/living/leaver = anglers[2]
	var/obj/item/fishing_rod/rod_in_flight = anglers[leaver]
	var/datum/beam/line = rod_in_flight.fishing_line
	var/obj/projectile/fishing_cast/hook = line?.target
	TEST_ASSERT(istype(hook), "The hook must still be in flight at logout.")
	dropper.dropItemToGround(anglers[dropper])
	SEND_SIGNAL(leaver, COMSIG_MOB_LOGOUT)
	TEST_ASSERT(QDELETED(hook) && QDELETED(line) && !rod_in_flight.casting, "Logout did not immediately release the hook and line.")
	sleep(2 SECONDS)
	var/mob/living/carbon/human/consistent/visitor = allocate(__IMPLIED_TYPE__, get_step(hole, NORTH))
	var/obj/item/crowbar/tool = allocate(__IMPLIED_TYPE__)
	visitor.put_in_hands(tool)
	tool.melee_attack_chain(visitor, hole, list(LEFT_CLICK = TRUE))
	hole.ScrapeAway(2, CHANGETURF_INHERIT_AIR)
	TEST_ASSERT_EQUAL(hole.GetComponent(/datum/component/fishing_spot), spot, "Prying up the ice destroyed the hole.")
	for(var/mob/living/caster as anything in anglers)
		var/obj/item/fishing_rod/pole = anglers[caster]
		var/datum/fishing_challenge/cast = GLOB.fishing_challenges_by_user[caster]
		if(caster == dropper || caster == leaver)
			TEST_ASSERT(!cast && !pole.casting && !pole.fishing_line, "An interrupted hook landed and started fishing.")
		else
			TEST_ASSERT(istype(cast, /datum/fishing_challenge/christmas_lake), "A seated angler lost their cast.")
			cast.interrupt()

	var/mob/living/carbon/human/consistent/guest = allocate(__IMPLIED_TYPE__, get_step(rack, SOUTH))
	guest.ckey = "christmaslakevisitor"
	rack.attack_hand(guest)
	var/obj/item/fishing_rod/rod = guest.get_active_held_item()
	TEST_ASSERT(istype(rod) && !rod.bait && !guest.get_inactive_held_item(), "The rack should only lend a bare rod.")
	guest.dropItemToGround(rod)
	allocated += rod
	rack.attack_hand(guest)
	rack.borrowers -= guest.ckey
	guest.ckey = null
	TEST_ASSERT_NULL(guest.get_active_held_item(), "One guest took a second rod.")
	bin.attack_hand(guest)
	var/obj/item/food/bait/worm/worm = guest.get_active_held_item()
	TEST_ASSERT(istype(worm), "Failed to take a worm.")
	allocated += worm
	rod.item_interaction(guest, worm)
	TEST_ASSERT_EQUAL(rod.bait, worm, "Couldn't bait the loaner.")
	bin.attack_hand(guest)
	TEST_ASSERT_NULL(guest.get_active_held_item(), "The bin dispensed two worms in one tick.")
	visitor.dropItemToGround(tool)
	visitor.forceMove(guest.loc)
	bin.attack_hand(visitor)
	TEST_ASSERT(istype(visitor.get_active_held_item(), /obj/item/food/bait/worm), "Another guest had to wait for bait.")
	allocated += visitor.get_active_held_item()
	guest.put_in_hands(rod)
	var/list/weights = pond.get_modified_fish_table(rod, guest, hole)
	TEST_ASSERT_EQUAL(length(weights), 7, "A worm should attract all seven fish without empty hooks.")
	TEST_ASSERT_EQUAL(weights[/obj/item/fish/aurora_trout], 17, "Unexpected trout weight with worms.")
	var/obj/item/food/cranberries/berries = allocate(__IMPLIED_TYPE__, guest)
	guest.put_in_inactive_hand(berries)
	rod.item_interaction(guest, berries)
	weights = pond.get_modified_fish_table(rod, guest, hole)
	TEST_ASSERT_EQUAL(weights[/obj/item/fish/aurora_trout], 12, "Cranberries didn't double the trout weight.")
	TEST_ASSERT_NULL(weights[/obj/item/fish/pike], "A carnivore took fruit.")
	var/obj/item/fish/candlefin_smelt/smelt = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(HAS_TRAIT(smelt, TRAIT_FISHING_BAIT), "Smelt can't be used as bait.")
	TEST_ASSERT_EQUAL(smelt.check_bait(/obj/item/fish/yule_log), 2, "Yule Logs should favor candlefin smelt.")
	var/obj/item/fish/yule_log/log_fish = allocate(__IMPLIED_TYPE__)
	log_fish.update_size_and_weight(10, 100)
	TEST_ASSERT(HAS_TRAIT(log_fish, TRAIT_NEEDS_TWO_HANDS), "A small log could be carried one-handed.")
	TEST_ASSERT(log_fish.inhand_icon_state in icon_states(log_fish.lefthand_file), "Missing wielded log after resizing.")
	log_fish.released(hole, guest)
	TEST_ASSERT(QDELETED(log_fish), "The log did not return to the pond.")

/// Exercise the actual cast and click signals, including two anglers at the same hole.
/datum/unit_test/christmas_lake_cast/Run()
	var/turf/hole = run_loc_floor_bottom_left
	var/datum/component/fishing_spot/christmas_lake/spot = hole.AddComponent(/datum/component/fishing_spot/christmas_lake, GLOB.preset_fish_sources[/datum/fish_source/ice_fishing/christmas_lake])
	allocated += spot
	var/mob/living/carbon/human/consistent/first = allocate(__IMPLIED_TYPE__, get_step(hole, EAST))
	var/mob/living/carbon/human/consistent/second = allocate(__IMPLIED_TYPE__, get_step(hole, NORTH))
	var/obj/item/fishing_rod/christmas_lake/rod = allocate(__IMPLIED_TYPE__)
	var/obj/item/fishing_rod/other_rod = allocate(/obj/item/fishing_rod/christmas_lake_test)
	first.put_in_hands(rod)
	second.put_in_hands(other_rod)
	rod.cast_line(hole, first)
	other_rod.cast_line(hole, second)
	var/datum/fishing_challenge/christmas_lake/a = GLOB.fishing_challenges_by_user[first]
	var/datum/fishing_challenge/christmas_lake/b = GLOB.fishing_challenges_by_user[second]
	TEST_ASSERT(istype(a) && istype(b) && a.float != b.float, "Two anglers could not cast independently.")
	TEST_ASSERT_NULL(b.float.spin_frequency, "A lure required manual spinning.")
	var/list/context = list()
	other_rod.add_item_context(other_rod, context, hole, second)
	TEST_ASSERT_EQUAL(context[SCREENTIP_CONTEXT_LMB], "Reel in", "A passive lure still prompted the angler to spin.")
	TEST_ASSERT(ISINRANGE(timeleft(a.next_phase_timer), 20 SECONDS, 45 SECONDS), "Wrong wait time.")
	var/original_timer = a.next_phase_timer
	var/list/click = list(LEFT_CLICK = TRUE)
	SEND_SIGNAL(first, COMSIG_MOB_CLICKON, hole, click)
	TEST_ASSERT_EQUAL(a.next_phase_timer, original_timer, "An early click delayed the bite.")
	deltimer(a.next_phase_timer)
	a.start_biting_phase()
	TEST_ASSERT(locate(/obj/effect/temp_visual/christmas_surprise) in first.vis_contents, "The bite didn't appear over the angler.")
	TEST_ASSERT_NULL(locate(/obj/effect/temp_visual/christmas_surprise) in second.vis_contents, "The other angler got a bite cue too.")
	TEST_ASSERT_EQUAL(timeleft(a.next_phase_timer), 15 SECONDS, "Wrong bite window.")
	a.start_baiting_phase()
	TEST_ASSERT(!a.reward_path && rod.bait && !a.completed, "A missed bite took bait or ended the cast.")
	deltimer(b.next_phase_timer)
	b.start_biting_phase()
	TEST_ASSERT(locate(/obj/effect/temp_visual/christmas_surprise) in second.vis_contents, "The second angler didn't get their own bite cue.")
	b.reward_path = /obj/item/fish/perch
	sleep(1.2 SECONDS) // Let the cue fade and give ordinary auto-reel time to respond.
	TEST_ASSERT_NULL(locate(/obj/effect/temp_visual/christmas_surprise) in second.vis_contents, "The bite cue stayed over the angler.")
	TEST_ASSERT(!QDELETED(b) && !b.fishing_hud, "Auto-reel took a bite without a click.")
	var/atom/movable/screen/button = allocate(__IMPLIED_TYPE__)
	for(var/list/buttons as anything in list(click, list(RIGHT_CLICK = TRUE)))
		TEST_ASSERT(!(SEND_SIGNAL(second, COMSIG_MOB_CLICKON, button, buttons) & COMSIG_MOB_CANCEL_CLICKON), "Fishing intercepted a HUD click.")
		TEST_ASSERT(!(SEND_SIGNAL(second, COMSIG_MOB_CLICKON, other_rod, buttons) & COMSIG_MOB_CANCEL_CLICKON), "Fishing intercepted an inventory click.")
		second.swap_hand(second.get_inactive_hand_index())
		TEST_ASSERT(!(SEND_SIGNAL(second, COMSIG_MOB_CLICKON, first, buttons) & COMSIG_MOB_CANCEL_CLICKON), "The inactive rod intercepted a click.")
		second.swap_hand(second.get_held_index_of_item(other_rod))
	TEST_ASSERT(!b.completed, "A HUD, inventory or inactive-hand click ended the cast.")
	TEST_ASSERT_EQUAL(a.float.mouse_opacity, MOUSE_OPACITY_TRANSPARENT, "A float blocked clicks on the hole.")
	second.ClickOn(first, "left=1")
	TEST_ASSERT(QDELETED(b) && !QDELETED(a), "Clicking another angler should only reel in your own catch.")
	TEST_ASSERT(istype(second.get_inactive_held_item(), /obj/item/fish/perch), "One click didn't land the perch.")
	SEND_SIGNAL(second, COMSIG_MOB_CLICKON, hole, click)
	TEST_ASSERT_NULL(locate(/obj/item/fish) in second.loc, "A duplicate click paid out twice.")
	TEST_ASSERT(other_rod.bait, "A reusable lure was consumed.")
	first.dropItemToGround(rod)
	TEST_ASSERT(QDELETED(a) && !GLOB.fishing_challenges_by_user[first], "Dropping the rod left a cast running.")
	spot.try_start_fishing(other_rod, second)
	b = GLOB.fishing_challenges_by_user[second]
	TEST_ASSERT_NOTNULL(b, "Could not recast after a catch.")
	SEND_SIGNAL(second, COMSIG_MOB_LOGOUT)
	TEST_ASSERT(QDELETED(b) && !other_rod.fishing_line, "Logging out while waiting left the line in the water.")

/obj/item/fishing_rod/christmas_lake
	show_in_wiki = FALSE
	bait = /obj/item/food/bait/worm

/obj/item/fishing_rod/christmas_lake_test
	show_in_wiki = FALSE
	line = /obj/item/fishing_line/auto_reel
	bait = /obj/item/fishing_lure/minnow

/// Only the client screen setup is substituted. Keep the real difficulty, movement and reward code.
/datum/fishing_challenge/christmas_lake/unit_test/prepare_minigame_hud()
	fishing_hud = new
	fishing_hud.hud_bait = new
	return TRUE

/datum/unit_test/christmas_lake_reel_in/Run()
	var/turf/hole = run_loc_floor_bottom_left
	var/datum/component/fishing_spot/spot = hole.AddComponent(/datum/component/fishing_spot/christmas_lake, GLOB.preset_fish_sources[/datum/fish_source/ice_fishing/christmas_lake])
	allocated += spot
	spot.challenge_type = /datum/fishing_challenge/christmas_lake/unit_test
	var/mob/living/carbon/human/consistent/angler = allocate(__IMPLIED_TYPE__, get_step(hole, EAST))
	var/obj/item/fishing_rod/christmas_lake/rod = allocate(__IMPLIED_TYPE__)
	angler.put_in_hands(rod)
	for(var/stage in list("waiting", "biting", "fighting"))
		spot.try_start_fishing(rod, angler)
		var/datum/fishing_challenge/cast = GLOB.fishing_challenges_by_user[angler]
		TEST_ASSERT_NOTNULL(cast, "Could not cast before testing [stage].")
		if(stage != "waiting")
			deltimer(cast.next_phase_timer)
			cast.start_biting_phase()
			cast.reward_path = /obj/item/fish/aurora_trout
		if(stage == "fighting")
			SEND_SIGNAL(angler, COMSIG_MOB_CLICKON, run_loc_floor_top_right, list(LEFT_CLICK = TRUE))
			TEST_ASSERT(cast.fishing_hud, "A distant click didn't start the fight.")
		TEST_ASSERT(SEND_SIGNAL(angler, COMSIG_MOB_CLICKON, run_loc_floor_top_right, list(RIGHT_CLICK = TRUE)) & COMSIG_MOB_CANCEL_CLICKON, "The right-click passed through while [stage].")
		TEST_ASSERT(QDELETED(cast) && !rod.fishing_line && !GLOB.fishing_challenges_by_user[angler], "Right-clicking while [stage] left a cast running.")
		TEST_ASSERT(rod.bait && !angler.get_inactive_held_item(), "Right-clicking while [stage] consumed bait or landed a catch.")

/datum/unit_test/christmas_lake_rewards/Run()
	var/turf/hole = run_loc_floor_bottom_left
	var/datum/fish_source/pond = GLOB.preset_fish_sources[/datum/fish_source/ice_fishing/christmas_lake]
	var/datum/component/fishing_spot/spot = hole.AddComponent(/datum/component/fishing_spot/christmas_lake, pond)
	allocated += spot
	spot.challenge_type = /datum/fishing_challenge/christmas_lake/unit_test
	var/mob/living/carbon/human/consistent/angler = allocate(__IMPLIED_TYPE__, get_step(hole, EAST))
	var/list/fights = list(/obj/item/fish/aurora_trout = /datum/fish_movement/accelerando, /obj/item/fish/yule_log = /datum/fish_movement/slow)
	for(var/result in pond.fish_table)
		var/obj/item/fishing_rod/christmas_lake/rod = allocate(__IMPLIED_TYPE__)
		angler.put_in_hands(rod)
		spot.try_start_fishing(rod, angler)
		var/datum/fishing_challenge/challenge = GLOB.fishing_challenges_by_user[angler]
		TEST_ASSERT_NOTNULL(challenge, "Failed to cast for [result].")
		deltimer(challenge.next_phase_timer)
		challenge.start_biting_phase()
		challenge.reward_path = result
		rod.difficulty_modifier = -pond.fishing_difficulty
		SEND_SIGNAL(angler, COMSIG_MOB_CLICKON, hole, list(LEFT_CLICK = TRUE))
		if(result in fights)
			TEST_ASSERT(!QDELETED(challenge) && istype(challenge.mover, fights[result]), "Skipped the [result] fight.")
			TEST_ASSERT_EQUAL(challenge.difficulty, FISHING_MINIMUM_DIFFICULTY, "Zero difficulty did not give the easiest fight.")
			angler.fishing_difficulty_mods_by_source = list("test" = -100)
			challenge.update_difficulty()
			angler.fishing_difficulty_mods_by_source = null
			TEST_ASSERT(!challenge.completed, "A difficulty update skipped the fight.")
			challenge.complete(TRUE)
		TEST_ASSERT(QDELETED(challenge), "Unfinished catch for [result].")
		if(result == FISHING_DUD)
			TEST_ASSERT(rod.bait, "An empty hook consumed bait.")
		else
			TEST_ASSERT_NULL(rod.bait, "Catching [result] didn't consume bait.")
			var/obj/item/fish/caught = locate(result) in angler
			if(!caught)
				caught = locate(result) in angler.loc
			TEST_ASSERT_NOTNULL(caught, "Missing catch [result].")
			qdel(caught)
		qdel(rod)

/// A material rod can replace ordinary ice rewards. That effect must stay out of the clearing.
/datum/unit_test/christmas_lake_boundaries/Run()
	var/turf/hole = run_loc_floor_bottom_left
	var/turf/ice = get_step(hole, NORTH)
	var/datum/component/fishing_spot/ordinary = ice.AddComponent(/datum/component/fishing_spot, GLOB.preset_fish_sources[/datum/fish_source/ice_fishing])
	var/datum/component/fishing_spot/pond = hole.AddComponent(/datum/component/fishing_spot/christmas_lake, GLOB.preset_fish_sources[/datum/fish_source/ice_fishing/christmas_lake])
	allocated += list(ordinary, pond)
	var/mob/living/carbon/human/consistent/angler = allocate(__IMPLIED_TYPE__, get_step(hole, EAST))
	var/obj/item/fishing_rod/material/rod = allocate(__IMPLIED_TYPE__)
	rod.set_custom_materials(list(/datum/material/telecrystal = SHEET_MATERIAL_AMOUNT))
	angler.put_in_hands(rod)
	ordinary.try_start_fishing(rod, angler)
	var/datum/fishing_challenge/cast = GLOB.fishing_challenges_by_user[angler]
	TEST_ASSERT(istype(cast?.fish_source, /datum/fish_source/portal/syndicate), "The telecrystal rod no longer works on normal ice.")
	deltimer(cast.next_phase_timer)
	cast.start_biting_phase()
	TEST_ASSERT_EQUAL(timeleft(cast.next_phase_timer), 4 SECONDS, "The normal ice bite window changed.")
	cast.interrupt()
	pond.try_start_fishing(rod, angler)
	cast = GLOB.fishing_challenges_by_user[angler]
	TEST_ASSERT_EQUAL(cast?.fish_source, pond.fish_source, "A telecrystal rod replaced the pond's rewards.")
	qdel(pond)
	TEST_ASSERT(QDELETED(cast) && !rod.fishing_line, "Deleting the spot left a cast active.")

/// A hook that hurts a fish over time must never hurt a neighbor's catch.
/datum/unit_test/christmas_lake_jaws/Run()
	var/turf/hole = run_loc_floor_bottom_left
	var/datum/fish_source/source = GLOB.preset_fish_sources[/datum/fish_source/ice_fishing/christmas_lake]
	var/datum/component/fishing_spot/pond = hole.AddComponent(/datum/component/fishing_spot/christmas_lake, source)
	allocated += pond
	pond.challenge_type = /datum/fishing_challenge/christmas_lake/unit_test
	var/mob/living/carbon/human/consistent/angler = allocate(__IMPLIED_TYPE__, get_step(hole, EAST))
	var/obj/item/fishing_rod/rod = allocate(__IMPLIED_TYPE__)
	var/obj/item/fishing_hook/jaws/hook = allocate(__IMPLIED_TYPE__)
	angler.put_in_hands(rod)
	angler.put_in_hands(hook)
	rod.item_interaction(angler, hook)
	pond.try_start_fishing(rod, angler)
	var/datum/fishing_challenge/fight = GLOB.fishing_challenges_by_user[angler]
	TEST_ASSERT(fight?.special_effects & FISHING_MINIGAME_RULE_KILL, "Expected a jawed hook.")
	deltimer(fight.next_phase_timer)
	fight.start_biting_phase()
	fight.reward_path = /obj/item/fish/aurora_trout
	SEND_SIGNAL(angler, COMSIG_MOB_CLICKON, hole, list(LEFT_CLICK = TRUE))
	fight.start_time = world.time - 5 SECONDS
	fight.update_difficulty()
	var/obj/item/fish/neighbor = source.simple_dispense_reward(/obj/item/fish/perch, hole, hole)
	allocated += neighbor
	TEST_ASSERT_EQUAL(neighbor.get_integrity(), neighbor.max_integrity, "A neighbor's fish took jaw damage.")
	TEST_ASSERT_EQUAL(length(fight._active_timers), 1, "The jawed hook left a fight with no escape or timeout.")
	var/datum/timedevent/deadline = fight._active_timers[1]
	fight.start_time = world.time - deadline.wait
	deadline.callBack.Invoke()
	TEST_ASSERT(QDELETED(fight), "The jawed hook failed to land the catch on timeout.")
	var/obj/item/fish/aurora_trout/trout = locate() in angler
	if(!trout)
		trout = locate() in angler.loc
	TEST_ASSERT(trout && trout.get_integrity() < trout.max_integrity, "The jawed hook didn't damage its own catch.")
	allocated += trout
