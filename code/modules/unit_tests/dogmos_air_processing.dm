/// Both readings trigger the same warning, but only the second should start refilling.
/datum/unit_test/air_alarm_cycle/Run()
	var/obj/machinery/airalarm/alarm = allocate(/obj/machinery/airalarm)
	var/obj/machinery/atmospherics/components/unary/vent_pump/vent = allocate(/obj/machinery/atmospherics/components/unary/vent_pump/on)
	alarm.set_machine_stat(NONE)
	alarm.select_mode(alarm, /datum/air_alarm_mode/cycle)
	var/datum/gas_mixture/sample = allocate(/datum/gas_mixture)
	sample.set_temperature(T20C)
	sample.set_gas(/datum/gas/oxygen, MOLES_CELLSTANDARD * 0.10)
	alarm.check_danger(run_loc_floor_bottom_left, sample, T20C)
#ifdef DOGMOS_IN_PROCESS
	alarm.check_danger(run_loc_floor_bottom_left, sample, T20C, polling = TRUE)
#endif
	TEST_ASSERT(!vent.on, "Cycle mode started refilling above the 5% pressure threshold.")
	sample.set_gas(/datum/gas/oxygen, MOLES_CELLSTANDARD * 0.04)
#ifdef DOGMOS_IN_PROCESS
	alarm.alarm_manager.clear_alarm(ALARM_ATMOS)
	alarm.danger_level = AIR_ALARM_ALERT_NONE
	alarm.check_danger(run_loc_floor_bottom_left, sample, T20C, polling = TRUE)
	TEST_ASSERT_EQUAL(alarm.danger_level, AIR_ALARM_ALERT_NONE, "Polling overrode a manual reset while the hazard was unchanged.")
	TEST_ASSERT_NULL(alarm.warning_message, "A reset alarm kept announcing the previous warning.")
	TEST_ASSERT_EQUAL(alarm.area_danger, alarm.my_area.active_alarms[ALARM_ATMOS], "A reset alarm retained a stale area warning.")
	TEST_ASSERT(vent.on, "A manual alarm reset blocked Cycle mode.")
	var/datum/gas_mixture/other = allocate_standard_mix()
	other.set_gas(/datum/gas/carbon_dioxide, 15)
	alarm.check_danger(run_loc_floor_bottom_left, other, T20C, polling = TRUE)
	TEST_ASSERT_EQUAL(alarm.danger_level, AIR_ALARM_ALERT_HAZARD, "A reset for low pressure also suppressed a new CO2 hazard.")
	vent.on = FALSE
#endif
	alarm.check_danger(run_loc_floor_bottom_left, sample, T20C)
	TEST_ASSERT_EQUAL(alarm.danger_level, AIR_ALARM_ALERT_HAZARD, "Cycle mode lost the low-pressure alarm.")
	TEST_ASSERT(vent.on, "The low-pressure warning prevented Cycle mode from refilling.")

/// The MC creates every subsystem subtype. Leave this one inert and preserve the live SSair.
/datum/controller/subsystem/air/processing_fixture
	name = "Air processing test fixture"
	ss_flags = SS_NO_INIT | SS_NO_FIRE

/datum/controller/subsystem/air/processing_fixture/New()
	return

/datum/unit_test/air_pipeline_resume/Run()
	var/datum/controller/subsystem/air/processing_fixture/fixture = allocate(/datum/controller/subsystem/air/processing_fixture)
	var/datum/pipeline/donor = allocate(/datum/pipeline)
	var/datum/pipeline/live = allocate(/datum/pipeline)
	var/datum/gas_mixture/port = new
	donor.air = new
	donor.air.set_gas(/datum/gas/oxygen, 10)
	donor.other_airs += port
	live.air = new
	fixture.networks = list(donor, live)
	fixture.adjacent_rebuild += run_loc_floor_bottom_left

	// Force a pause at the first tick check of each call.
	var/old_limit = Master.current_ticklimit
	Master.current_ticklimit = -1
	fixture.state = SS_RUNNING
	fixture.fire()
	var/paused_before_snapshot = fixture.state == SS_PAUSED && fixture.currentpart == NONE
	fixture.state = SS_RUNNING
	fixture.fire(resumed = TRUE)
	var/has_donor = fixture.currentpart == SSAIR_PIPENETS && length(fixture.currentrun) == 1 && fixture.currentrun[1] == donor

	// The donor leaves the live list during a pause. The MC then resets its queue.
	live.merge(donor)
	fixture.networks -= donor
	fixture.state = SS_RUNNING
	fixture.fire(resumed = FALSE)
	Master.current_ticklimit = old_limit

	TEST_ASSERT(paused_before_snapshot, "Adjacency work started the pipenet phase before taking its snapshot.")
	TEST_ASSERT(has_donor, "Resuming after adjacency work skipped the pipenet snapshot.")
	TEST_ASSERT(!length(fixture.currentrun), "Queue recovery left the interrupted pipenet snapshot untouched.")
	TEST_ASSERT_EQUAL(live.air.total_moles(), 10, "Queue recovery processed the live pipeline twice in one cycle.")
	TEST_ASSERT_EQUAL(port.total_moles(), 0, "The merged donor redistributed its gas to a live port.")

#ifdef DOGMOS_IN_PROCESS
/// A budget pause must leave diffusion pending and preserve completed exposures.
/datum/unit_test/dogmos_active_turfs_resume/Run()
	TEST_ASSERT(dogmos_wait_for_stage_boundary(), "Atmosphere work did not settle for the pause fixture.")
	var/turf/open/target = run_loc_floor_bottom_left
	var/old_state = SSair.state
	var/old_limit = Master.current_ticklimit
	var/old_cursor = SSair.dogmos_active_cursor
	var/old_dispatch = SSair.dogmos_native_dispatched
	var/list/old_batch = SSair.dogmos_visual_refresh_batch
	SSair.dogmos_visual_refresh_batch = list(target)
	SSair.dogmos_active_cursor = 1
	SSair.dogmos_native_dispatched = FALSE
	SSair.state = SS_RUNNING
	Master.current_ticklimit = TICK_USAGE
	SSair.process_active_turfs(resumed = TRUE)
	var/paused = SSair.state == SS_PAUSED
	var/dispatched = SSair.dogmos_native_dispatched
	var/cursor = SSair.dogmos_active_cursor
	SSair.state = old_state
	Master.current_ticklimit = old_limit
	SSair.dogmos_active_cursor = old_cursor
	SSair.dogmos_native_dispatched = old_dispatch
	SSair.dogmos_visual_refresh_batch = old_batch
	dogmos_restore_fixture_scheduling()
	TEST_ASSERT(paused, "An exhausted budget advanced the active-turf stage.")
	TEST_ASSERT(!dispatched, "Diffusion consumed its inputs with a zero-millisecond budget.")
	TEST_ASSERT_EQUAL(cursor, 1, "Budget deferral lost the exposure cursor.")

/// Native gas writes do not emit COMSIG_TURF_EXPOSE on every affected turf.
/datum/unit_test/dogmos_sleeping_turf_machinery/Run()
	var/turf/open/site = run_loc_floor_bottom_left
	var/obj/machinery/airalarm/alarm = allocate(/obj/machinery/airalarm, run_loc_floor_top_right)
	var/obj/machinery/air_sensor/sensor = allocate(/obj/machinery/air_sensor, site)
	alarm.set_machine_stat(NONE)
	alarm.connect_sensor(sensor)
	var/obj/machinery/atmospherics/components/unary/vent_scrubber/scrubber = allocate(/obj/machinery/atmospherics/components/unary/vent_scrubber, site)
	var/obj/machinery/atmospherics/pipe/smart/pipe = allocate(/obj/machinery/atmospherics/pipe/smart, get_step(site, EAST))
	scrubber.set_machine_stat(NONE)
	scrubber.on = TRUE
	TEST_ASSERT((scrubber in SSmachines.processing) && scrubber.process() != PROCESS_KILL, "The scrubber must stay scheduled before its pipes are ready.")
	TEST_ASSERT(scrubber.on, "Polling before pipe setup switched off a mapped scrubber.")
	scrubber.nodes[1] = pipe
	pipe.nodes[1] = scrubber
	scrubber.process()
	TEST_ASSERT((alarm in SSmachines.processing) && alarm.process() != PROCESS_KILL, "The alarm must stay scheduled between warnings.")
	TEST_ASSERT_EQUAL(alarm.danger_level, AIR_ALARM_ALERT_NONE, "The sensor fixture needs a safe starting atmosphere.")
	TEST_ASSERT(!(scrubber.flags_1 & ATMOS_IS_PROCESSING_1), "The scrubber should idle in clean air.")

	TEST_ASSERT(alarm.alarm_manager.send_alarm(ALARM_ATMOS), "Could not trigger the manual atmosphere alarm.")
	alarm.danger_level = AIR_ALARM_ALERT_HAZARD
	alarm.process()
	var/manual_alert = alarm.danger_level
	TEST_ASSERT(alarm.area_danger, "A manual alarm did not reach the area status shown on the alarm panel.")
	alarm.check_enviroment()
	TEST_ASSERT_EQUAL(manual_alert, AIR_ALARM_ALERT_HAZARD, "Polling unchanged safe air cancelled a manual alarm.")
	TEST_ASSERT_EQUAL(alarm.danger_level, AIR_ALARM_ALERT_NONE, "An explicit sensor check did not clear the manual alarm.")

	site.air.set_moles(/datum/gas/carbon_dioxide, 15)
	alarm.process()
	scrubber.process()
	var/detected = alarm.danger_level
	var/scrubbing = scrubber.flags_1 & ATMOS_IS_PROCESSING_1
	site.air.set_moles(/datum/gas/carbon_dioxide, 0)
	alarm.process()
	scrubber.process()
	TEST_ASSERT_EQUAL(detected, AIR_ALARM_ALERT_HAZARD, "An air alarm missed CO2 at its linked sensor while the speaker was cooling down.")
	TEST_ASSERT(scrubbing, "Gas arriving on a sleeping turf did not start scrubbing.")
	TEST_ASSERT_EQUAL(alarm.danger_level, AIR_ALARM_ALERT_NONE, "The alarm did not clear when the sensor became safe.")
	TEST_ASSERT(!(scrubber.flags_1 & ATMOS_IS_PROCESSING_1), "The scrubber did not return to idle after the gas cleared.")

/datum/unit_test/dogmos_firelock_recovery/Run()
	var/turf/open/site = run_loc_floor_bottom_left
	var/turf/open/east = get_step(site, EAST)
	var/turf/open/north = get_step(site, NORTH)
	site.immediate_calculate_adjacent_turfs()
	var/obj/machinery/door/firedoor/door = allocate(/obj/machinery/door/firedoor, site)
	door.ignore_alarms = TRUE
	TEST_ASSERT(door in SSmachines.processing, "The firelock must be scheduled to catch unsignalled changes.")
	door.process_results(east)
	door.process_results(north)
	var/datum/gas_mixture/supply = east.air.copy()
	door.process()
	site.air.clear()
	door.process()
	var/center_detected = (site in door.issue_turfs)
	east.air.clear()
	door.process()
	door.set_density(TRUE)
	site.immediate_calculate_adjacent_turfs()
	SSair.adjacent_rebuild -= site
	door.process()
	var/held_side = !TURF_SHARES(site) && (east in door.issue_turfs)
	east.air.copy_from(supply)
	door.process()
	var/released_center = !length(door.issue_turfs)
	site.air.copy_from(supply)
	door.set_density(FALSE)
	site.immediate_calculate_adjacent_turfs()
	door.process()
	TEST_ASSERT(center_detected && held_side && released_center, "A sealed firelock should monitor its surroundings without waiting for the air trapped underneath it.")
	east.air.clear()
	TEST_ASSERT(door.process() != PROCESS_KILL, "The firelock stopped monitoring after a pressure drop.")
	TEST_ASSERT(east in door.issue_turfs, "The firelock missed a pressure drop without a turf signal.")
	east.air.copy_from(supply)
	north.air.clear()
	door.process_results(east)
	TEST_ASSERT(north in door.issue_turfs, "The recovered side cleared an alarm while another side was unsafe.")
	north.air.copy_from(supply)
	door.process_results(north)
	east.air.clear()
	var/list/edges = east.atmos_adjacent_turfs
	east.atmos_adjacent_turfs = null
	door.process()
	var/alarmed_without_edges = (east in door.issue_turfs)
	east.atmos_adjacent_turfs = edges
	door.process()
	TEST_ASSERT(!alarmed_without_edges, "The firelock alarmed on an isolated tile.")
	TEST_ASSERT(east in door.issue_turfs, "A temporary disconnection lost the safe reading between polls.")

	east.atmos_adjacent_turfs = null
	door.process()
	var/held_on_floor = (east in door.issue_turfs)
	east.atmos_adjacent_turfs = edges
	TEST_ASSERT(held_on_floor, "Closing the last open edge cleared a known low-pressure floor.")

	var/old_type = east.type
	east = east.ChangeTurf(/turf/open/space, flags = CHANGETURF_INHERIT_AIR)
	door.process()
	var/held_during_rebuild = (east in door.issue_turfs)
	east.immediate_calculate_adjacent_turfs()
	SSair.adjacent_rebuild -= east
	door.process()
	var/held_after_rebuild = (east in door.issue_turfs)
	edges = east.atmos_adjacent_turfs
	east.atmos_adjacent_turfs = null
	door.process()
	var/held_while_isolated = (east in door.issue_turfs)
	east.atmos_adjacent_turfs = edges
	east = east.ChangeTurf(old_type, flags = CHANGETURF_IGNORE_AIR | CHANGETURF_RECALC_ADJACENT)
	east.air.copy_from(supply)
	door.process()
	TEST_ASSERT(held_during_rebuild && held_after_rebuild, "The firelock cleared a breach during turf replacement.")
	TEST_ASSERT(held_while_isolated, "Closing the last open edge made the firelock forget a space breach.")
	TEST_ASSERT(!length(door.issue_turfs) && !door.alarm_type, "A recovered firelock kept its alarm.")
	door.ignore_alarms = FALSE
	door.activate(FIRELOCK_ALARM_TYPE_COLD, delayed = TRUE)
	TEST_ASSERT(!door.active, "A stale crowbar timer closed the door after the final hazard cleared.")

	door.activate()
	north.air.clear()
	east.air.clear()
	door.process()
	TEST_ASSERT((north in door.issue_turfs) && (east in door.issue_turfs), "A manual activation hid a pressure drop.")
	east.air.copy_from(supply)
	door.process()
	var/held_during_recovery = door.active
	north.air.copy_from(supply)
	door.process()
	TEST_ASSERT(held_during_recovery && !door.active, "A manually activated firelock must wait for both sides to recover.")

	var/obj/machinery/door/firedoor/neighbor = allocate(/obj/machinery/door/firedoor, north)
	TEST_ASSERT_EQUAL(door.issue_turfs, neighbor.issue_turfs, "Adjacent firelocks did not merge.")
	var/turf/open/northeast = get_step(north, EAST)
	door.process()
	neighbor.process()
	east.air.clear()
	northeast.air.clear()
	door.process()
	neighbor.process()
	TEST_ASSERT((east in door.issue_turfs) && (northeast in door.issue_turfs), "Both sides of the row should register a breach.")
	// The sibling sees the first recovery of a side that started unsafe.
	door.dogmos_safe_sides &= ~(1 << EAST)
	east.air.copy_from(supply)
	neighbor.process()
	TEST_ASSERT(!(east in door.issue_turfs), "The neighboring firelock did not clear the recovered side.")
	east.air.clear()
	northeast.air.copy_from(supply)
	door.process()
	var/held_row = door.active && neighbor.active && (east in door.issue_turfs)
	east.air.copy_from(supply)
	door.process()
	TEST_ASSERT(held_row && !door.active && !neighbor.active, "The row missed a returning breach after a sibling cleared it.")

	for(var/reset_both in list(FALSE, TRUE))
		east.air.clear()
		door.process_results(east)
		TEST_ASSERT(neighbor.active, "The row did not activate for the shared hazard.")
		door.crack_open()
		if(reset_both)
			neighbor.crack_open()
		east.air.copy_from(supply)
		door.process()
		door.release_constraints()
		neighbor.release_constraints()
		TEST_ASSERT(!neighbor.active && !neighbor.alarm_type && !door.active, "A sibling remained active after the shared hazard cleared.")
#endif
