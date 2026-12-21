/// Returning supply pods should enter the shipping lane only once, including their passengers.
/datum/unit_test/mood_area_reentry
	var/list/entrances = list()
	var/list/exits = list()

/datum/unit_test/mood_area_reentry/proc/entered(atom/movable/passenger, area/entered_area)
	SIGNAL_HANDLER
	entrances += entered_area

/datum/unit_test/mood_area_reentry/proc/exited(atom/movable/passenger, area/exited_area)
	SIGNAL_HANDLER
	exits += exited_area

/datum/unit_test/mood_area_reentry/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/area/start = get_area(home)
	var/area/lane = GLOB.areas_by_type[/area/centcom/central_command_areas/supplypod/supplypod_temp_holding]
	var/obj/structure/closet/supplypod/pod = allocate(/obj/structure/closet/supplypod, home)
	var/mob/living/carbon/human/consistent/passenger = allocate(/mob/living/carbon/human/consistent, home)
	passenger.forceMove(pod)
	RegisterSignal(passenger, COMSIG_ENTER_AREA, PROC_REF(entered))
	RegisterSignal(passenger, COMSIG_EXIT_AREA, PROC_REF(exited))
	pod.reverse_dropoff_coords = list(home.x, home.y, home.z)
	pod.effectQuiet = TRUE
	pod.effectStealth = TRUE
	pod.handleReturnAfterDeparting()
	var/obj/effect/pod_landingzone/target = locate() in home
	qdel(target)
	TEST_ASSERT_EQUAL(get_area(passenger), lane, "Pod missed the shipping lane.")
	TEST_ASSERT_EQUAL(length(entrances), 1, "Passenger should enter the shipping lane once.")
	TEST_ASSERT_EQUAL(entrances[1], lane, "Passenger entered the wrong area.")
	TEST_ASSERT_EQUAL(length(exits), 1, "Passenger should leave home once.")
	TEST_ASSERT_EQUAL(exits[1], start, "Passenger left the wrong area.")
	TEST_ASSERT(passenger.mob_mood._signal_procs?[lane]?[COMSIG_AREA_BEAUTY_UPDATED], "Passenger missed shipping lane beauty.")
	TEST_ASSERT(!passenger.mob_mood._signal_procs?[start]?[COMSIG_AREA_BEAUTY_UPDATED], "Passenger kept listening to home.")
	pod.forceMove(home)
	TEST_ASSERT_EQUAL(length(entrances), 2, "Passenger should return home once.")
	TEST_ASSERT_EQUAL(length(exits), 2, "Passenger should leave the shipping lane once.")
	TEST_ASSERT(passenger.mob_mood._signal_procs?[start]?[COMSIG_AREA_BEAUTY_UPDATED], "Passenger missed home beauty.")
	TEST_ASSERT(!passenger.mob_mood._signal_procs?[lane]?[COMSIG_AREA_BEAUTY_UPDATED], "Passenger kept listening to the shipping lane.")

	set_turf_to_area(home, lane)
	var/watching_lane = passenger.mob_mood._signal_procs?[lane]?[COMSIG_AREA_BEAUTY_UPDATED]
	set_turf_to_area(home, start)
	TEST_ASSERT(watching_lane, "Changing the area under a stationary pod missed its passenger.")
	TEST_ASSERT(!passenger.mob_mood._signal_procs?[lane]?[COMSIG_AREA_BEAUTY_UPDATED], "Restoring the tile left the passenger listening to the shipping lane.")
