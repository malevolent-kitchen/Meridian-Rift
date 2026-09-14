/// A window without a native client; keep the real lock and message lifecycle.
/datum/tgui_window/unit_test_startup/New()
	id = "tgui-unit-test"

/datum/unit_test/tgui_startup
	abstract_type = /datum/unit_test/tgui_startup
	var/datum/tgui/test_ui

/datum/unit_test/tgui_startup/Destroy()
	if(!QDELETED(test_ui))
		test_ui.close(can_be_suspended = FALSE)
	return ..()

/datum/unit_test/tgui_startup/proc/create_ui(window_status, elapsed)
	var/mob/user = allocate(/mob/dead/observer)
	test_ui = allocate(/datum/tgui, user, src, "UnitTest")
	test_ui.window = allocate(/datum/tgui_window/unit_test_startup)
	test_ui.window.status = window_status
	test_ui.window.acquire_lock(test_ui)
	test_ui.opened_at = world.time - elapsed
	SStgui.on_open(test_ui)
	return test_ui

/// Native HTML delivery was observed taking 32 seconds on a cold cache.
/datum/unit_test/tgui_startup/cold_browser_survives_ping_timeout/Run()
	var/datum/tgui/ui = create_ui(TGUI_WINDOW_LOADING, 32 SECONDS)
	ui.window.message_queue = list(TGUI_CREATE_MESSAGE("update", list("data" = "initial")))
	SStgui.fire()
	TEST_ASSERT(!ui.closing, "A new browser was closed before its delayed HTML could report ready")
	TEST_ASSERT(ui.window.locked_by == ui, "Loading UI lost its window lock")
	TEST_ASSERT_EQUAL(length(ui.window.message_queue), 1, "Loading UI lost its initial update")
	TEST_ASSERT(ui in SStgui.all_uis, "Loading UI was removed from processing")

/datum/unit_test/tgui_startup/delayed_ready_completes_startup/Run()
	var/datum/tgui/ui = create_ui(TGUI_WINDOW_LOADING, 32 SECONDS)
	SStgui.fire()
	TEST_ASSERT(!ui.closing, "Delayed browser was closed before the ready callback")
	ui.window.on_message("ready", null, list())
	TEST_ASSERT(ui.initialized, "The delayed ready callback did not initialize the UI")
	ui.opened_at = world.time - 61 SECONDS
	SStgui.fire()
	TEST_ASSERT(!ui.closing, "A successfully initialized UI was closed by the startup watchdog")

/datum/unit_test/tgui_startup/unresponsive_reused_browser_closes/Run()
	var/datum/tgui/ui = create_ui(TGUI_WINDOW_READY, 5 SECONDS)
	var/datum/tgui_window/window = ui.window
	SStgui.fire()
	TEST_ASSERT(ui.closing, "A reused browser that missed its ping was not closed promptly")
	TEST_ASSERT(!window.locked, "Timed-out UI retained its window lock")
	TEST_ASSERT(!(ui in SStgui.all_uis), "Timed-out UI remained in the processing list")

/datum/unit_test/tgui_startup/unresponsive_cold_browser_closes/Run()
	var/datum/tgui/ui = create_ui(TGUI_WINDOW_LOADING, 61 SECONDS)
	var/datum/tgui_window/window = ui.window
	SStgui.fire()
	TEST_ASSERT(ui.closing, "A new browser that never became ready was left open indefinitely")
	TEST_ASSERT(!window.locked, "Failed startup retained its window lock")
	TEST_ASSERT(!(ui in SStgui.all_uis), "Failed startup remained in the processing list")
