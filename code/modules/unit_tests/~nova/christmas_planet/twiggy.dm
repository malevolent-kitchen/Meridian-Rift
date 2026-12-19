/datum/unit_test/christmas_twiggy
	var/mob/living/basic/pet/twiggy/resident

/datum/unit_test/christmas_twiggy/Destroy()
	if(resident)
		resident.forceMove(resident.lookout)
		resident = null
	return ..()

/datum/unit_test/christmas_twiggy/Run()
	var/datum/turf_reservation/village = SSmapping.lazy_load_template(/datum/lazy_template/christmas_planet::key)
	var/turf/origin = village.bottom_left_turfs[1]
	var/turf/hill = locate(origin.x + 37, origin.y + 72, origin.z)
	var/obj/structure/valley_viewer/viewer = locate() in hill
	resident = locate() in get_step(hill, WEST)
	TEST_ASSERT(viewer && resident && resident.stash && resident.porch, "The hill viewer, Twiggy, her cache or the lodge is missing.")
	TEST_ASSERT_EQUAL(get_step(hill, NORTH).icon_state, "ridge-7-4", "Viewer is not centered on the ridge.")
	resident.moveToNullspace()
	var/mob/living/basic/pet/twiggy/thief = allocate(__IMPLIED_TYPE__, resident.lookout)
	thief.stash = resident.stash
	thief.porch = resident.porch
	var/obj/item/mistletoe/sprig = get_hanging_mistletoe(get_step(thief.porch, NORTH))
	TEST_ASSERT(sprig?.door && isturf(thief.porch) && !istype(get_area(thief.porch), /area/christmas_planet/lodge), "Twiggy needs a decorated entrance and an outdoor waiting spot.")

	var/mob/living/carbon/human/guest = allocate(/mob/living/carbon/human/consistent/slow, get_step(hill, SOUTHEAST))
	var/obj/item/storage/backpack/bag = allocate(__IMPLIED_TYPE__)
	guest.equip_to_slot_if_possible(bag, ITEM_SLOT_BACK)
	var/obj/item/food/pizzaslice/mushroom/pizza = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(bag.atom_storage.attempt_insert(pizza, guest), "Couldn't pack a slice.")
	var/obj/item/pen/pen = allocate(__IMPLIED_TYPE__)
	guest.equip_to_slot_if_possible(allocate(/obj/item/clothing/under/color/grey), ITEM_SLOT_ICLOTHING)
	TEST_ASSERT(guest.equip_to_slot_if_possible(pen, ITEM_SLOT_LPOCKET), "Couldn't pocket the pen.")
	var/obj/item/food/cookie/cookie = allocate(__IMPLIED_TYPE__)
	guest.put_in_active_hand(cookie)
	var/mob/living/carbon/human/visitor = allocate(/mob/living/carbon/human/consistent/slow, get_step(hill, SOUTH))
	INVOKE_ASYNC(viewer, TYPE_PROC_REF(/obj/structure/valley_viewer, look_out), visitor)
	TEST_ASSERT(visitor.screens["valley_viewer"] && !guest.screens["valley_viewer"], "The viewfinder should be private.")
	visitor.forceMove(get_step(visitor, SOUTH))
	viewer.item_interaction(guest, cookie)
	TEST_ASSERT(!visitor.screens["valley_viewer"], "Walking away left the lenses on screen.")
	TEST_ASSERT(!guest.screens["valley_viewer"] && thief.loot == cookie && pen.loc == guest && pizza.loc == bag, "The viewer did not clear or Twiggy skipped the held item.")
	var/deadline = world.time + 30 SECONDS
	UNTIL(!thief.loot || world.time >= deadline)
	TEST_ASSERT(cookie.loc == thief.stash && thief.thought && !thief.friendly, "Twiggy at [COORD(thief)] didn't hide the cookie ([cookie.loc]) and ask for pizza.")
	TEST_ASSERT(thief.stash.atom_storage.attempt_remove(cookie, guest.loc), "Could not retrieve the cookie.")
	COOLDOWN_RESET(thief, at_home)
	deadline = world.time + 25 SECONDS
	UNTIL(thief.loc == thief.lookout || world.time >= deadline)
	TEST_ASSERT_EQUAL(thief.loc, thief.lookout, "Twiggy didn't return to the lookout.")
	guest.forceMove(get_step(hill, SOUTH))
	TEST_ASSERT(!thief.steal(guest), "Twiggy ignored the two minute cooldown.")
	COOLDOWN_RESET(thief, mischief)
	TEST_ASSERT(thief.steal(guest) && thief.loot == pen && pizza.loc == bag, "Twiggy skipped a pocket.")
	thief.drop_loot()
	TEST_ASSERT(pen.loc == thief.loc, "Interrupted theft lost the pen.")
	COOLDOWN_RESET(thief, mischief)
	bag.atom_storage.set_locked(STORAGE_FULLY_LOCKED)
	TEST_ASSERT(!thief.steal(guest) && pizza.loc == bag, "Twiggy stole from a locked backpack.")
	bag.atom_storage.set_locked(STORAGE_NOT_LOCKED)
	var/datum/storage/cache = thief.stash.atom_storage
	var/slots = cache.max_slots
	cache.max_slots = 0
	var/took_slice = thief.steal(guest)
	cache.max_slots = slots
	TEST_ASSERT(took_slice && thief.loot == pizza && !thief.friendly, "A full log blocked the pizza or Twiggy befriended the guest before delivery.")
	deadline = world.time + 55 SECONDS
	UNTIL(thief.loc == thief.porch || world.time >= deadline)
	TEST_ASSERT(thief.friendly && thief.has_ally(guest) && thief.loc == thief.porch && QDELETED(pizza), "Twiggy at [COORD(thief)] didn't deliver the slice and arrive at the lodge [COORD(thief.porch)].")
	guest.forceMove(get_step(thief.porch, SOUTH))
	var/mob/living/basic/pet/figgy/figgy = allocate(__IMPLIED_TYPE__, get_step(guest, EAST))
	thief.meet_figgy()
	TEST_ASSERT_NULL(thief.sweetheart, "Meeting Twiggy bypassed Figgy's dinner.")
	figgy.finish_dinner(guest)
	thief.meet_figgy()
	TEST_ASSERT_EQUAL(figgy.ai_controller.blackboard[BB_CURRENT_PET_TARGET], thief, "Figgy did not leave his cook to follow Twiggy.")
	TEST_ASSERT_NULL(figgy.GetComponent(/datum/component/obeys_commands), "Figgy still accepts commands from his cooks.")
	thief.wait_for_scraps()
	TEST_ASSERT(thief.nesting_at, "Neither stoat noticed the mistletoe.")
	guest.start_pulling(thief)
	thief.Life()
	guest.stop_pulling()
	TEST_ASSERT_NULL(thief.nesting_at, "Pulling Twiggy away didn't interrupt the family scene.")
	thief.wait_for_scraps()
	figgy.forceMove(get_ranged_target_turf(thief, SOUTH, 3))
	thief.wait_for_scraps()
	TEST_ASSERT_NULL(thief.nesting_at, "The family scene continued when the stoats separated.")
	deadline = world.time + 15 SECONDS
	UNTIL(thief.Adjacent(figgy) || world.time >= deadline)
	TEST_ASSERT(thief.Adjacent(figgy), "Figgy didn't walk back to Twiggy on his own.")
	var/atom/movable/door = sprig.door
	sprig.unhang()
	thief.wait_for_scraps()
	sprig.hang_on(door)
	TEST_ASSERT(!thief.nesting_at && thief.thought?.owner == thief, "Twiggy didn't ask for the missing mistletoe.")
	deadline = world.time + 12 SECONDS
	UNTIL(thief.has_kits || world.time >= deadline)
	TEST_ASSERT(thief.has_kits, "The pair didn't have kits under the mistletoe.")
	COOLDOWN_RESET(thief, playtime)
	thief.wait_for_scraps()
	var/kits = 0
	for(var/mob/living/basic/pet/stoat_kit/kit in range(4, thief))
		kits++
		allocated += kit
	TEST_ASSERT_EQUAL(kits, 2, "Expected one pair of winter kits.")
	TEST_ASSERT(!COOLDOWN_FINISHED(thief, playtime), "Twiggy stopped ambushing visitors after the kits arrived.")

/datum/unit_test/christmas_valley_viewer/Run()
	var/obj/structure/valley_viewer/viewer = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/mob/living/carbon/human/visitor = allocate(/mob/living/carbon/human/consistent, get_step(viewer, NORTH))
	// The sanity bonus can reduce a slow test dummy's action delay to zero and close the viewer before the click.
	visitor.add_or_update_variable_actionspeed_modifier(/datum/actionspeed_modifier/base, multiplicative_slowdown = 1)
	INVOKE_ASYNC(viewer, TYPE_PROC_REF(/obj/structure/valley_viewer, look_out), visitor)
	var/atom/movable/screen/fullscreen/valley_viewer/lenses = visitor.screens["valley_viewer"]
	TEST_ASSERT(lenses && !lenses.panorama, "The valley appeared before the viewer focused.")
	var/deadline = world.time + 5 SECONDS
	UNTIL(lenses?.panorama || world.time >= deadline)
	var/atom/movable/screen/valley_panorama/scene = lenses?.panorama
	TEST_ASSERT(scene && !scene.pixel_w, "The view should start centered.")
	var/old_usr = usr
	usr = visitor
	lenses.Click(null, null, "icon-x=120;icon-y=90")
	usr = old_usr
	TEST_ASSERT_EQUAL(scene.pixel_w, 0, "Clicking below the lenses panned the view.")
	var/visitor_key = REF(visitor)
	TEST_ASSERT(scene.pan(WEST, visitor_key), "The first pan west didn't open the rift.")
	var/left = scene.pixel_w
	TEST_ASSERT(left > 0, "Panning left didn't reveal the western sky.")
	TEST_ASSERT(!scene.pan(WEST, visitor_key), "Panning at the edge restarted the sighting.")
	TEST_ASSERT_EQUAL(scene.pixel_w, left, "The view went beyond the ridge.")
	usr = visitor
	lenses.Click(null, null, "icon-x=360;icon-y=240")
	usr = old_usr
	TEST_ASSERT_EQUAL(scene.pixel_w, 0, "Panning back didn't recenter the view.")
	TEST_ASSERT(!scene.pan(WEST, visitor_key), "Panning back to the rift replayed it.")
	qdel(visitor)
	sleep(2)
	TEST_ASSERT(QDELETED(lenses) && QDELETED(scene), "The viewer outlived its visitor.")
	var/atom/movable/screen/valley_panorama/reopened = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(!reopened.pan(WEST, visitor_key), "Looking again replayed the sighting.")
	reopened.pan(EAST, visitor_key)
	TEST_ASSERT(reopened.pan(WEST, REF(viewer)), "One visitor consumed another visitor's sighting.")

/datum/unit_test/christmas_twiggy_gift/Run()
	var/mob/living/basic/pet/twiggy/thief = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	thief.stash = allocate(/obj/structure/twiggy_stash, get_step(thief, NORTH))
	var/mob/living/carbon/human/guest = allocate(/mob/living/carbon/human/consistent, get_step(thief, EAST))
	TEST_ASSERT(thief.can_be_pulled(guest, guest.pull_force), "Twiggy inherited Figgy's movement restriction.")
	TEST_ASSERT(!thief.steal(guest) && thief.thought?.owner == thief, "An empty inventory should elicit a pizza hint.")
	var/obj/item/food/pizza/margherita/whole = allocate(__IMPLIED_TYPE__)
	guest.put_in_active_hand(whole)
	thief.item_interaction(guest, whole)
	TEST_ASSERT(guest.is_holding(whole) && !thief.loot, "Twiggy accepted an entire pizza.")
	ADD_TRAIT(whole, TRAIT_NODROP, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!thief.steal(guest) && guest.is_holding(whole), "Twiggy took an undroppable item.")
	var/obj/item/pen/pen = allocate(__IMPLIED_TYPE__)
	guest.put_in_inactive_hand(pen)
	thief.stash.forceMove(get_step(guest, NORTH))
	var/obj/structure/valley_viewer/obstacle = allocate(__IMPLIED_TYPE__, guest.loc)
	TEST_ASSERT(thief.steal(guest) && thief.loot == pen, "Twiggy failed to take the pen from the other hand.")
	REMOVE_TRAIT(whole, TRAIT_NODROP, TRAIT_SOURCE_UNIT_TESTS)
	qdel(whole)
	var/deadline = world.time + 5 SECONDS
	UNTIL(!thief.loot || world.time >= deadline)
	TEST_ASSERT_EQUAL(pen.loc, thief.loc, "Twiggy kept the pen after her route was blocked.")
	qdel(obstacle)
	var/obj/item/food/pizzaslice/meat/slice = allocate(__IMPLIED_TYPE__)
	guest.put_in_active_hand(slice)
	slice.melee_attack_chain(guest, thief)
	TEST_ASSERT(thief.loot == slice && slice.loc == thief && thief.dir == EAST, "Twiggy didn't face the guest and take the slice.")
	for(var/heading in list(NORTH, SOUTH, EAST, WEST))
		TEST_ASSERT(thief.Move(get_step(thief, heading), heading) && thief.dir == REVERSE_DIR(heading), "Twiggy must back up while dragging the slice.")
	var/turf/blocked = get_step(thief, NORTH)
	allocate(/obj/structure/valley_viewer, blocked)
	TEST_ASSERT(!thief.Move(blocked, NORTH) && thief.dir == EAST, "A blocked step turned Twiggy away from her slice.")
	thief.death()
	TEST_ASSERT_EQUAL(slice.loc, thief.loc, "Death trapped an item in Twiggy.")
