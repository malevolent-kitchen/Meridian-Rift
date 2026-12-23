/// An earlier movement or deletion listener can switch the eye before the tracker runs.
/datum/unit_test/detach_moving_eye
	var/datum/component/connect_containers/tracker
	var/carrier_moves = 0
	var/obj/item/replacement

/datum/unit_test/detach_moving_eye/proc/detach()
	SIGNAL_HANDLER
	tracker.set_tracked(replacement)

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
	tracker.set_tracked(eye)
	carrier.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT_EQUAL(carrier_moves, 1, "Picking up the camera should restore exactly one listener.")
	var/obj/item/wrench/second_eye = allocate(/obj/item/wrench, run_loc_floor_bottom_left)
	replacement = second_eye
	RegisterSignal(second_eye, COMSIG_QDELETING, PROC_REF(detach))
	var/obj/structure/closet/other = EASY_ALLOCATE()
	eye.forceMove(other)
	other.forceMove(get_step(run_loc_floor_bottom_left, NORTH))
	TEST_ASSERT_EQUAL(carrier_moves, 1, "The old eye subscribed to its new carrier after the camera switched.")
	replacement = eye
	qdel(second_eye)
	other.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT_EQUAL(carrier_moves, 2, "Deleting the previous eye stopped tracking the new carrier.")
	QDEL_NULL(tracker)

/// A proximity sensor's monitor moves between the sensor and whatever holds it.
/datum/unit_test/proximity_monitor_rehost/Run()
	var/obj/structure/closet/first_host = EASY_ALLOCATE()
	var/obj/structure/closet/second_host = EASY_ALLOCATE()
	var/datum/proximity_monitor/monitor = new(first_host, 1)
	monitor.set_host(second_host)
	var/list/stray_signals = monitor._signal_procs[first_host]
	qdel(monitor)
	TEST_ASSERT_NULL(stray_signals, "The monitor still listens to its previous host.")
