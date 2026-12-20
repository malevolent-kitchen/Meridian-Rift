/// An eye can switch from the carried item to the floor inside the item's movement signal.
/datum/unit_test/detach_moving_eye
	var/datum/component/connect_containers/tracker
	var/carrier_moves = 0
	var/obj/item/replacement

/datum/unit_test/detach_moving_eye/proc/detach()
	SIGNAL_HANDLER
	if(replacement)
		tracker.set_tracked(replacement)
		return
	QDEL_NULL(tracker)

/datum/unit_test/detach_moving_eye/proc/on_carrier_move()
	SIGNAL_HANDLER
	carrier_moves++

/datum/unit_test/detach_moving_eye/Run()
	var/obj/structure/closet/carrier = EASY_ALLOCATE()
	var/obj/item/wrench/eye = allocate(/obj/item/wrench, carrier)
	RegisterSignal(eye, COMSIG_MOVABLE_MOVED, PROC_REF(detach))
	tracker = AddComponent(/datum/component/connect_containers, eye, list(COMSIG_MOVABLE_MOVED = PROC_REF(on_carrier_move)))
	eye.forceMove(run_loc_floor_bottom_left)
	carrier.forceMove(get_step(run_loc_floor_bottom_left, NORTH))
	TEST_ASSERT_EQUAL(carrier_moves, 0, "The old carrier can still move a detached camera.")
	eye.forceMove(carrier)
	tracker = AddComponent(/datum/component/connect_containers, eye, list(COMSIG_MOVABLE_MOVED = PROC_REF(on_carrier_move)))
	carrier.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT_EQUAL(carrier_moves, 1, "Picking up the camera should restore exactly one listener.")
	replacement = allocate(/obj/item/wrench, run_loc_floor_bottom_left)
	var/obj/structure/closet/other = EASY_ALLOCATE()
	eye.forceMove(other)
	other.forceMove(get_step(run_loc_floor_bottom_left, NORTH))
	TEST_ASSERT_EQUAL(carrier_moves, 1, "The old eye subscribed to its new carrier after the camera switched.")
	QDEL_NULL(tracker)
