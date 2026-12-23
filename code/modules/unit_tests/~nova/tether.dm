/// A drag back onto the same tether can arrive as a click with no location.
/datum/unit_test/tether_click/Run()
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	var/obj/item/wrench/end = EASY_ALLOCATE()
	var/turf/middle = get_step(user, EAST)
	var/obj/item/wrench/anchor = allocate(/obj/item/wrench, get_step(middle, EAST))
	anchor.set_anchored(TRUE)
	var/datum/component/tether/tether = end.AddComponent(/datum/component/tether, anchor, 3, "test tether")
	var/obj/effect/ebeam/segment = tether.tether_beam.elements[1]
	var/obj/effect/ebeam/visual = segment.vis_contents[1]

	SEND_SIGNAL(visual, COMSIG_CLICK, null, "map_screen.map", "right=1", user)
	TEST_ASSERT_EQUAL(tether.cur_dist, 3, "A fully extended tether paid out more line.")
	SEND_SIGNAL(visual, COMSIG_CLICK, null, "map_screen.map", "left=1", user)
	TEST_ASSERT_EQUAL(tether.cur_dist, 2, "Shortening should take up the slack.")
	TEST_ASSERT_EQUAL(get_turf(end), get_turf(user), "Taking up slack moved the endpoint.")
	SEND_SIGNAL(visual, COMSIG_CLICK, null, "map_screen.map", "right=1", user)
	TEST_ASSERT_EQUAL(tether.cur_dist, 3, "Right-click did not extend the tether.")

	SEND_SIGNAL(visual, COMSIG_CLICK, null, "map_screen.map", "left=1", user)
	end.set_anchored(TRUE)
	SEND_SIGNAL(visual, COMSIG_CLICK, null, "map_screen.map", "left=1", user)
	TEST_ASSERT_EQUAL(tether.cur_dist, 2, "A blocked pull shortened the tether.")
	end.set_anchored(FALSE)
	SEND_SIGNAL(visual, COMSIG_CLICK, null, "map_screen.map", "left=1", user)
	TEST_ASSERT_EQUAL(get_turf(end), middle, "A taut tether did not pull the movable end.")
	TEST_ASSERT_EQUAL(tether.cur_dist, 1, "Pulling one tile should take in one tile of line.")

/// A missing click location must allow both cancellation and completion of the timed cut.
/datum/unit_test/tether_cut/Run()
	var/mob/living/carbon/human/consistent/slow/user = EASY_ALLOCATE()
	var/obj/item/wrench/anchor = allocate(/obj/item/wrench, get_step(user, EAST))
	var/datum/component/tether/tether = user.AddComponent(/datum/component/tether, anchor, 3, "test tether")
	var/obj/effect/ebeam/segment = tether.tether_beam.elements[1]
	var/obj/effect/ebeam/visual = segment.vis_contents[1]

	SEND_SIGNAL(visual, COMSIG_CLICK, null, "map_screen.map", "ctrl=1", user)
	TEST_ASSERT(DOING_INTERACTION(user, user), "A locationless Ctrl-click did not start cutting.")
	user.swap_hand(user.get_inactive_hand_index())
	var/deadline = world.time + 3 SECONDS
	UNTIL(!DOING_INTERACTION(user, user) || world.time >= deadline)
	TEST_ASSERT(!QDELETED(tether), "Cancelling the cut removed the tether.")

	SEND_SIGNAL(visual, COMSIG_CLICK, null, "map_screen.map", "ctrl=1", user)
	deadline = world.time + 3 SECONDS
	UNTIL(!DOING_INTERACTION(user, user) || world.time >= deadline)
	TEST_ASSERT(QDELETED(tether), "The completed cut left the tether attached.")

/// Record feedback at the clicked location without needing a connected client.
/obj/effect/tether_test_location
	var/list/alerts = list()

/obj/effect/tether_test_location/balloon_alert(mob/viewer, text)
	alerts += text

/// The first cutter to finish removes the tether while the other cutter is still busy.
/datum/unit_test/tether_competing_cuts/Run()
	var/mob/living/carbon/human/consistent/slow/first = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/second = EASY_ALLOCATE()
	var/obj/item/wrench/anchor = allocate(/obj/item/wrench, get_step(first, EAST))
	var/datum/component/tether/tether = first.AddComponent(/datum/component/tether, anchor, 3, "test tether")
	var/obj/effect/ebeam/segment = tether.tether_beam.elements[1]
	var/obj/effect/ebeam/visual = segment.vis_contents[1]
	var/obj/effect/tether_test_location/clicked = allocate(/obj/effect/tether_test_location, get_turf(anchor))

	SEND_SIGNAL(visual, COMSIG_CLICK, clicked, "map_screen.map", "ctrl=1", first)
	TEST_ASSERT(DOING_INTERACTION(first, first), "The first cut did not start.")
	TEST_ASSERT_EQUAL(length(clicked.alerts), 1, "The starting alert should appear at the valid click location.")
	SEND_SIGNAL(visual, COMSIG_CLICK, clicked, "map_screen.map", "ctrl=1", second)
	TEST_ASSERT(QDELETED(tether), "The second cutter did not finish first.")
	var/deadline = world.time + 3 SECONDS
	UNTIL(!DOING_INTERACTION(first, first) || world.time >= deadline)
	TEST_ASSERT(!DOING_INTERACTION(first, first), "The first cut never ended.")
	TEST_ASSERT_EQUAL(length(clicked.alerts), 3, "Two cuts started, but only one should have reported success.")
