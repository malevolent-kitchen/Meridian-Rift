/datum/unit_test/condo_preview_shutdown/Run()
	var/datum/controller/subsystem/condos/preview_test/owner = allocate(__IMPLIED_TYPE__)
	var/datum/map_template/condo/delayed_preview/template = allocate(__IMPLIED_TYPE__)
	INVOKE_ASYNC(owner, TYPE_PROC_REF(/datum/controller/subsystem/condos, photograph_interior), template)
	var/deadline = world.time + 5 SECONDS
	UNTIL(template.room || world.time >= deadline)
	TEST_ASSERT(template.room && !template.loaded, "The test needs a preview with a load in progress.")
	owner.Shutdown()
	TEST_ASSERT(template.loaded && QDELETED(template.room), "Shutdown ended before the preview released its room.")
	owner.photograph_interior(template)
	TEST_ASSERT_EQUAL(template.loaded, 1, "The subsystem loaded a new preview after shutdown.")

/datum/controller/subsystem/condos/preview_test
	name = "Condo preview test"
	ss_flags = SS_NO_INIT | SS_NO_FIRE

// The parent constructor replaces SScondos.
/datum/controller/subsystem/condos/preview_test/New()
	return

/datum/map_template/condo/delayed_preview
	width = 1
	height = 1
	var/datum/turf_reservation/condo/room

/datum/map_template/condo/delayed_preview/load(turf/T, centered = FALSE)
	room = SSmapping.get_reservation_from_turf(T)
	sleep(2 * world.tick_lag)
	loaded++
	return TRUE
