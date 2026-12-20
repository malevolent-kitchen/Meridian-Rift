/// Joining a dismantled network to an intact one before SSair runs must preserve both gas shares.
/datum/unit_test/pipe_rebuild_bridge/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/middle = get_step(start, NORTH)
	var/obj/machinery/atmospherics/pipe/smart/first = allocate(/obj/machinery/atmospherics/pipe/smart, start)
	var/obj/machinery/atmospherics/pipe/smart/last = allocate(/obj/machinery/atmospherics/pipe/smart, get_step(middle, NORTH))
	first.on_construction()
	last.on_construction()
	while(length(SSair.rebuild_queue) || length(SSair.expansion_queue))
		SSair.process_rebuilds()
	first.parent.air.moles[/datum/gas/oxygen] = 3
	last.parent.air.moles[/datum/gas/oxygen] = 7
	first.destroy_network()
	var/obj/machinery/atmospherics/pipe/smart/bridge = allocate(/obj/machinery/atmospherics/pipe/smart, middle)
	bridge.on_construction()
	while(length(SSair.rebuild_queue) || length(SSair.expansion_queue))
		SSair.process_rebuilds()
	TEST_ASSERT_EQUAL(first.parent, last.parent, "The two sides did not reconnect.")
	TEST_ASSERT_EQUAL(first.parent, bridge.parent, "The bridge is on a different network.")
	TEST_ASSERT_EQUAL(length(first.parent.members), 3, "The network should contain each pipe once.")
	TEST_ASSERT_EQUAL(first.parent.air.volume, first.volume + bridge.volume + last.volume, "Rebuilding changed the pipe volume.")
	TEST_ASSERT_EQUAL(first.parent.air.total_moles(), 10, "Rebuilding changed the amount of gas.")

/datum/unit_test/pipe_loop_ports/Run()
	var/obj/machinery/atmospherics/components/trinary/filter/filter = EASY_ALLOCATE()
	var/datum/pipeline/old = new
	var/datum/pipeline/replacement = new
	var/datum/pipeline/separate = new
	filter.parents = list(old, separate, old)
	filter.replace_pipenet(old, replacement)
	TEST_ASSERT_EQUAL(filter.parents[1], replacement, "The first port was not transferred.")
	TEST_ASSERT_EQUAL(filter.parents[2], separate, "An unrelated port was changed.")
	TEST_ASSERT_EQUAL(filter.parents[3], replacement, "The second port on the loop was left on the old network.")
	filter.parents = new/list(3)
	qdel(old)
	qdel(replacement)
	qdel(separate)

/// A reprogrammed pipe may reach a live network before its previous machine port is rebuilt.
/datum/unit_test/pipe_pending_port/Run()
	var/obj/machinery/atmospherics/pipe/smart/pipe = EASY_ALLOCATE()
	var/obj/machinery/atmospherics/components/binary/volume_pump/pump = allocate(/obj/machinery/atmospherics/components/binary/volume_pump, get_step(run_loc_floor_bottom_left, NORTH))
	pipe.nodes[1] = pump
	pump.nodes[1] = pipe
	var/datum/pipeline/network = pipe.get_rebuild_target()
	network.build_pipeline_blocking(pipe)
	pump.nullify_pipenet(network)
	network.update = FALSE
	pump.add_member(pipe)
	TEST_ASSERT_EQUAL(pump.parents[1], network, "The pump did not rejoin the pipe.")
	TEST_ASSERT(pump.airs[1] in network.other_airs, "The pump's air was left out of the network.")
	TEST_ASSERT(network.update, "The network was not scheduled to reconcile.")

/// Joining a network while SSair is paused must keep its unvisited connections.
/datum/unit_test/pipe_interrupted_expansion/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/obj/machinery/atmospherics/pipe/smart/first = allocate(/obj/machinery/atmospherics/pipe/smart, start)
	var/obj/machinery/atmospherics/pipe/smart/second = allocate(/obj/machinery/atmospherics/pipe/smart, get_step(start, NORTH))
	var/obj/machinery/atmospherics/components/unary/vent_scrubber/vent = allocate(/obj/machinery/atmospherics/components/unary/vent_scrubber, get_step(start, EAST))
	var/datum/pipeline/live = second.get_rebuild_target()
	live.build_pipeline_blocking(second)
	first.nodes[2] = second
	second.nodes[1] = first
	first.nodes[1] = vent
	vent.nodes[1] = first
	var/datum/pipeline/pending = first.get_rebuild_target()
	pending.build_pipeline(first)
	second.add_member(first)
	while(length(SSair.rebuild_queue) || length(SSair.expansion_queue))
		SSair.process_rebuilds()
	TEST_ASSERT(!QDELETED(live) && first.parent == live, "A stale rebuild replaced the live network.")
	TEST_ASSERT_EQUAL(vent.parents[1], live, "The remaining vent was not connected.")
	TEST_ASSERT(!live.building, "The joined network did not finish rebuilding.")
