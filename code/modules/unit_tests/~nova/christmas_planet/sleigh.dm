/datum/unit_test/peppermint_sleigh
	normal_floor_required = TRUE

/datum/unit_test/peppermint_sleigh/Run()
	var/obj/effect/portal/wind_rift/gate = open_christmas_planet(run_loc_floor_bottom_left)
	TEST_ASSERT(gate, "The winter rift is unavailable.")
	allocated += gate
	var/turf/arrival = gate.linked.loc
	var/turf/start = locate(arrival.x - 3, arrival.y + 2, arrival.z)
	var/obj/structure/peppermint_sleigh/parked = locate() in start
	TEST_ASSERT(parked, "Missing the sleigh outside Pinewood Lodge.")
	// Use a separate sleigh so the map fixture stays intact for later tests.
	start = get_step(start, EAST)
	var/obj/structure/peppermint_sleigh/sled = allocate(/obj/structure/peppermint_sleigh, start)
	var/mob/living/carbon/human/consistent/puller = allocate(/mob/living/carbon/human/consistent, get_step(start, EAST))
	var/mob/living/carbon/human/consistent/front = allocate(/mob/living/carbon/human/consistent, get_step(start, NORTH))
	var/mob/living/carbon/human/consistent/left = allocate(/mob/living/carbon/human/consistent, get_step(start, SOUTH))
	var/mob/living/carbon/human/consistent/right = allocate(/mob/living/carbon/human/consistent, get_step(start, SOUTHWEST))
	var/mob/living/carbon/human/consistent/extra = allocate(/mob/living/carbon/human/consistent, get_step(start, NORTHWEST))
	var/old_usr = usr
	front.mock_client = new()
	usr = front
	front.MouseDrop(sled)
	usr = old_usr
	TEST_ASSERT(front.buckled == sled && !sled.reins && !length(sled.lines), "A parked sleigh should accept riders without creating reins.")
	sled.click_alt(front)
	TEST_ASSERT(!sled.puller, "A seated rider harnessed themselves.")
	sled.click_alt(puller)
	var/obj/effect/abstract/sleigh_hitch/hitch = puller.pulling
	TEST_ASSERT(istype(hitch) && hitch.pulling == sled && sled.puller == puller && length(sled.lines) == 2, "The harness did not clip to the sleigh.")
	TEST_ASSERT(!sled.buckle_mob(puller), "The puller boarded their own sleigh.")
	var/obj/item/hand_item/sleigh_reins/grip = sled.reins
	TEST_ASSERT(grip && front.get_held_index_of_item(grip), "The front rider did not take the reins.")
	for(var/datum/beam/held/leash/sleigh/line as anything in sled.lines)
		TEST_ASSERT(line.origin == front && line.target == puller && line.held_index == front.get_held_index_of_item(grip) && length(line.elements), "A rein missed the hand or harness.")
	left.mock_client = new()
	usr = left
	left.MouseDrop(sled)
	usr = old_usr
	TEST_ASSERT_EQUAL(left.buckled, sled, "Dragging onto an occupied sleigh did not board the rear bench.")
	sled.attack_hand_secondary(right)
	TEST_ASSERT_EQUAL(right.buckled, sled, "Right-clicking did not fill the last seat.")
	TEST_ASSERT(!sled.buckle_mob(extra) && sled.reins == grip, "The bench changed the driver or allowed a fourth rider.")
	// On a centered 64px canvas the soles are at y=17. Allow another two pixels for skates.
	for(var/facing in GLOB.cardinals)
		sled.setDir(facing)
		sled.seat_riders()
		var/icon/rail = icon(sled.icon, "rail", facing)
		for(var/mob/living/rider as anything in sled.buckled_mobs)
			for(var/x_offset in -7 to 6)
				var/covered = FALSE
				for(var/row in 1 to (15 + rider.pixel_z))
					if(rail.GetPixel(33 + rider.pixel_w + x_offset, row))
						covered = TRUE
						break
				TEST_ASSERT(covered, "Boots extend below the rail facing [dir2text(facing)] in seat [sled.buckled_mobs.Find(rider)].")
	sled.face_puller()
	TEST_ASSERT(puller.Move(get_step(puller, EAST), EAST), "The puller could not step forward.")
	TEST_ASSERT(sled.loc == start && !sled.last_track && get_dist(sled, puller) == 2, "The sled moved before the slack ran out.")
	TEST_ASSERT(puller.Move(get_step(puller, EAST), EAST), "The puller could not tow the sled.")
	TEST_ASSERT_EQUAL(get_dist(sled, puller), 2, "The harness lost the open tile behind the puller.")
	TEST_ASSERT_EQUAL(sled.loc, get_step(start, EAST), "The sleigh did not follow.")
	TEST_ASSERT(front.loc == sled.loc && left.loc == sled.loc && right.loc == sled.loc, "A rider was left behind.")
	var/obj/effect/temp_visual/skate_mark/sleigh/mark = sled.last_track?.resolve()
	TEST_ASSERT(mark && mark.layer > start.layer && mark.duration == 9 SECONDS, "Missing temporary tracks above the snow.")
	// Compare in world pixels. The brass runners are 24px apart head-on and 7px apart in profile.
	for(var/facing in GLOB.cardinals)
		var/icon/body = icon(sled.icon, "sleigh", facing)
		var/icon/cuts = icon(mark.icon, "track-[REVERSE_DIR(facing)]-[facing]")
		if(facing & (NORTH | SOUTH))
			var/sole = facing == NORTH ? 10 : 17
			for(var/runner in list(20, 44))
				var/column = runner + sled.pixel_x - mark.pixel_x
				TEST_ASSERT(body.GetPixel(runner, sole) && cuts.GetPixel(column, 32), "Missing track under a north/south runner.")
			TEST_ASSERT(!cuts.GetPixel(32, 32), "Tracks should not pass through the center of the sleigh.")
		else
			var/tail = facing == EAST ? 10 : 55
			for(var/runner in list(18, 25))
				var/height = runner + sled.pixel_y - mark.pixel_y
				TEST_ASSERT(body.GetPixel(tail, runner) && cuts.GetPixel(32, height), "Missing track under a side runner.")
	TEST_ASSERT(puller.Move(get_step(puller, NORTH), NORTH), "The puller could not turn.")
	TEST_ASSERT_EQUAL(sled.dir, EAST, "The sleigh turned before the hitch reached the bend.")
	TEST_ASSERT(puller.Move(get_step(puller, NORTH), NORTH), "The hitch could not round the bend.")
	TEST_ASSERT_EQUAL(sled.dir, NORTH, "The sleigh did not face its puller.")
	TEST_ASSERT(left.pixel_w != right.pixel_w && front.pixel_z > left.pixel_z, "The rear seats overlap or face the wrong way.")
	TEST_ASSERT_EQUAL(mark.icon_state, "track-[WEST]-[EAST]", "Straight tracks did not join.")
	mark = locate() in get_step(sled, WEST)
	TEST_ASSERT(puller.Move(get_step(puller, NORTH), NORTH), "Could not finish the bend.")
	TEST_ASSERT_EQUAL(mark.icon_state, "track-[WEST]-0", "The approach ran straight through the curve.")
	mark = locate() in get_step(sled, SOUTH)
	TEST_ASSERT_EQUAL(mark.icon_state, "track-[WEST]-[NORTH]-in", "The runners did not start turning on the approach.")
	TEST_ASSERT(puller.Move(get_step(puller, NORTH), NORTH), "Could not leave the bend.")
	TEST_ASSERT_EQUAL(mark.icon_state, "track-[WEST]-[NORTH]-in-out", "The bend did not extend into the straight exit.")
	var/icon/bend = icon(mark.icon, mark.icon_state)
	TEST_ASSERT(bend.GetPixel(1, 36) && bend.GetPixel(1, 29), "A curve missed the side runners at its entrance.")
	TEST_ASSERT(bend.GetPixel(20, 64) && bend.GetPixel(44, 64), "A curve missed the northbound runners at its exit.")
	var/obj/effect/temp_visual/skate_mark/sleigh/exit_mark = locate() in get_step(sled, SOUTH)
	TEST_ASSERT_EQUAL(exit_mark.icon_state, "track-0-[NORTH]", "The exit doubled back over the curve.")
	front.dropItemToGround(grip)
	TEST_ASSERT(QDELETED(grip) && !sled.reins && length(sled.lines) == 2, "Dropped reins did not return to the sleigh.")
	sled.click_alt(right)
	TEST_ASSERT(!sled.reins, "A rear passenger took the reins.")
	var/obj/item/wrench/tool = allocate(/obj/item/wrench)
	var/obj/item/crowbar/bar = allocate(/obj/item/crowbar)
	TEST_ASSERT(front.put_in_hands(tool) && front.put_in_hands(bar), "Could not fill both hands.")
	sled.click_alt(front)
	TEST_ASSERT(!sled.reins && front.is_holding(tool) && front.is_holding(bar), "Taking the reins displaced an item.")
	front.dropItemToGround(bar)
	sled.click_alt(front)
	TEST_ASSERT(sled.reins?.loc == front && front.is_holding(tool), "The driver could not recover the reins in the free hand.")
	for(var/datum/beam/held/leash/sleigh/line as anything in sled.lines)
		TEST_ASSERT_EQUAL(line.held_index, front.get_held_index_of_item(sled.reins), "A rein returned to the occupied hand.")
	sled.unbuckle_mob(front)
	TEST_ASSERT(sled.reins?.loc == left && front.pixel_w == front.base_pixel_w && front.pixel_z == front.base_pixel_z, "Changing drivers left the wrong holder or seat offset.")
	puller.stop_pulling()
	TEST_ASSERT(QDELETED(hitch) && !sled.puller && !sled.pulledby && !sled.reins && !length(sled.lines), "Unhitching left a connection, grip or beam.")
	TEST_ASSERT(puller.Move(get_step(puller, SOUTH), SOUTH), "Could not return to the sleigh.")
	sled.click_alt(puller)
	TEST_ASSERT(sled.reins?.loc == left, "Reattaching did not restore the reins.")
	qdel(sled)
	TEST_ASSERT(!puller.pulling && !left.buckled && !right.buckled && !left.is_holding_item_of_type(/obj/item/hand_item/sleigh_reins), "Deleting the sleigh left someone attached.")

	// Close the gap behind the puller before the sled starts moving.
	start = locate(arrival.x + 1, arrival.y + 2, arrival.z)
	sled = allocate(/obj/structure/peppermint_sleigh, start)
	puller.forceMove(get_step(start, EAST))
	sled.click_alt(puller)
	TEST_ASSERT(puller.Move(get_step(puller, EAST), EAST) && sled.puller == puller, "Could not take up slack before the obstruction.")
	allocate(/obj/structure/closet/crate, get_step(start, EAST))
	TEST_ASSERT(puller.Move(get_step(puller, EAST), EAST), "The puller could not step past the obstruction.")
	TEST_ASSERT(sled.loc == start && !sled.puller && !puller.pulling && !length(sled.lines), "The harness stretched through a blocked tile.")

	// Cross the southern bank onto the ice. The diagonal should leave no provisional corner.
	var/turf/bank = locate(arrival.x + 8, arrival.y - 1, arrival.z)
	start = get_step(bank, SOUTHWEST)
	sled = allocate(/obj/structure/peppermint_sleigh, start)
	TEST_ASSERT(sled.Move(bank, NORTHEAST), "Could not cross the bank diagonally.")
	mark = locate() in start
	TEST_ASSERT_EQUAL(mark?.icon_state, "track-0-[NORTHEAST]", "The runners cut a square corner.")
	var/turf/open/floor/peppermint_ice/ice = get_step(bank, NORTH)
	ice.smooth_icon()
	TEST_ASSERT(sled.Move(ice, NORTH), "Could not leave the snow.")
	mark = locate() in bank
	TEST_ASSERT_EQUAL(mark?.icon_state, "track-[SOUTHWEST]-[NORTH]", "The track stopped halfway across the last snow tile.")
	mark = sled.last_track?.resolve()
	TEST_ASSERT(mark?.loc == ice && mark.layer > HIGH_TURF_LAYER, "The track did not reach the snow lip.")
	var/list/shore = mark.get_filter_data("shore")
	var/icon/mask = shore?["icon"]
	TEST_ASSERT(mask && mask.GetPixel(20, 28) && mask.GetPixel(20, 27) && !mask.GetPixel(42, 58), "The shore mask cut off the bank or exposed tracks on the ice.")
	TEST_ASSERT(sled.Move(bank, SOUTH), "Could not return to the snow.")
	mark = sled.last_track?.resolve()
	TEST_ASSERT(mark?.entry == NORTH && mark.get_filter("shore"), "The track did not resume at the edge of the pond.")
	var/turf/middle = locate(arrival.x + 11, arrival.y + 4, arrival.z)
	var/turf/across = get_step(middle, EAST)
	middle.smooth_icon()
	across.smooth_icon()
	sled.forceMove(middle)
	TEST_ASSERT(sled.Move(across, EAST) && !sled.last_track, "A step on open ice created a snow track.")

	// A one-tile zigzag has room to sweep in and out, but neither arc can borrow the middle step.
	start = locate(arrival.x + 11, arrival.y - 2, arrival.z)
	sled = allocate(/obj/structure/peppermint_sleigh, start)
	for(var/heading in list(WEST, NORTH, WEST, WEST))
		TEST_ASSERT(sled.Move(get_step(sled, heading), heading), "Could not trace the zigzag.")
	mark = locate() in get_step(start, WEST)
	TEST_ASSERT_EQUAL(mark.icon_state, "track-[EAST]-[NORTH]-in", "The first curve overran the next turn.")
	mark = locate() in get_step(start, NORTHWEST)
	TEST_ASSERT_EQUAL(mark.icon_state, "track-[SOUTH]-[WEST]-out", "The second curve cut across the first.")
