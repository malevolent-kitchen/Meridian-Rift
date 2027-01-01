/// Runs the rebuilds SSair has pending.
/proc/finish_pipe_rebuilds()
	while(length(SSair.rebuild_queue) || length(SSair.expansion_queue))
		SSair.process_rebuilds()

/// A shuttle crossing a pipe connection takes the pump's gas with it
/datum/unit_test/pipe_shuttle_pump/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/middle = get_step(start, NORTH)
	var/obj/machinery/atmospherics/pipe/smart/pipe = allocate(/obj/machinery/atmospherics/pipe/smart, start)
	var/obj/machinery/atmospherics/components/binary/pump/on/pump = allocate(/obj/machinery/atmospherics/components/binary/pump/on, middle)
	SSair.setup_template_machinery(list(pipe, pump))
	TEST_ASSERT_EQUAL(pump.nodes[2], pipe, "The pump must start connected to the stationary pipe.")
	TEST_ASSERT_EQUAL(pump.parents[2], pipe.parent, "The pump started on a different network.")
	var/datum/gas_mixture/output = pump.airs[2]
	output.temperature = T20C
	output.moles[/datum/gas/oxygen] = 1

	pump.forceMove(get_step(get_step(middle, EAST), EAST))
	pump.lateShuttleMove(middle)
	finish_pipe_rebuilds()
	TEST_ASSERT_EQUAL(pump.airs[2], output, "The moving pump lost its output mixture.")
	TEST_ASSERT_EQUAL(output.total_moles(), 1, "The moving pump lost its stored gas.")
	TEST_ASSERT(!(output in pipe.parent.other_airs), "The stationary pipe kept the pump's gas.")
	var/datum/pipeline/rebuilt = pump.parents[2]
	TEST_ASSERT_NOTNULL(rebuilt, "The pump did not rebuild its output network.")
	TEST_ASSERT((pump in rebuilt.other_atmos_machines) && (output in rebuilt.other_airs), "The rebuilt network must own the pump and its output gas.")

	var/datum/gas_mixture/input = pump.airs[1]
	input.temperature = T20C
	input.moles[/datum/gas/oxygen] = 16
	pump.process_atmos()
	TEST_ASSERT(output.total_moles() > 1, "The enabled pump did not transfer gas after the move.")
	TEST_ASSERT(abs(input.total_moles() + output.total_moles() - 17) < MOLAR_ACCURACY, "The pump changed the total gas during transfer.")

/// Docking can attach a previously free pump port to an already built pipe
/datum/unit_test/pipe_shuttle_arrival/Run()
	var/turf/dock = get_step(run_loc_floor_bottom_left, NORTH)
	var/turf/away = get_step(get_step(dock, EAST), EAST)
	var/obj/machinery/atmospherics/pipe/smart/pipe = EASY_ALLOCATE()
	var/obj/machinery/atmospherics/components/binary/pump/pump = allocate(__IMPLIED_TYPE__, away)
	SSair.setup_template_machinery(list(pipe, pump))
	var/datum/pipeline/inlet = pump.parents[1]
	var/datum/pipeline/previous = pump.parents[2]
	var/datum/gas_mixture/output = pump.airs[2]
	TEST_ASSERT(pipe.parent && inlet && previous && !pump.nodes[2] && previous != pipe.parent, "The pump must begin off the dock.")
	TEST_ASSERT((output in previous.other_airs) && (pump in previous.other_atmos_machines), "The free port did not own its gas.")
	output.moles[/datum/gas/oxygen] = 3

	pump.onShuttleMove(dock, away)
	pump.afterShuttleMove(away)
	pump.lateShuttleMove(away)
	finish_pipe_rebuilds()
	TEST_ASSERT(pump.nodes[2] == pipe && (pump in pipe.nodes) && pump.parents[2] == pipe.parent, "The pump did not connect on arrival.")
	TEST_ASSERT(pump.airs[2] == output && (output in pipe.parent.other_airs) && output.total_moles() == 3, "The pipe did not receive the original pump mixture.")
	TEST_ASSERT_EQUAL(pump.parents[1], inlet, "Connecting the outlet replaced the inlet.")
	TEST_ASSERT(QDELETED(previous) && !(previous in SSair.networks), "The old standalone network still owns the connected port.")

/// SSair keeps running while a template loads, and can get to machines that aren't connected to anything yet
/datum/unit_test/pipe_template_networks/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/middle = get_step(start, EAST)
	SSatoms.map_loader_begin(REF(src))
	var/obj/machinery/atmospherics/pipe/smart/first = allocate(/obj/machinery/atmospherics/pipe/smart, start)
	var/obj/machinery/atmospherics/pipe/smart/second = allocate(/obj/machinery/atmospherics/pipe/smart, middle)
	var/obj/machinery/atmospherics/components/unary/vent_scrubber/vent = allocate(/obj/machinery/atmospherics/components/unary/vent_scrubber, get_step(middle, EAST))
	var/obj/machinery/meter/meter = allocate(/obj/machinery/meter, start)
	var/obj/machinery/cryo_cell/early_cell = allocate(/obj/machinery/cryo_cell, get_step(start, NORTH))
	var/obj/machinery/cryo_cell/late_cell = allocate(/obj/machinery/cryo_cell, get_step(middle, NORTH))
	vent.dir = WEST
	early_cell.dir = SOUTH
	late_cell.dir = SOUTH
	SSatoms.map_loader_stop(REF(src))
	// Cells can initialize before or after the pipe they face
	SSatoms.InitializeAtoms(list(early_cell, first, second, late_cell, vent, meter))
	meter.process_atmos()
	vent.update_parents()
	finish_pipe_rebuilds()

	var/list/components = list(vent, early_cell.internal_connector.gas_connector, late_cell.internal_connector.gas_connector)
	for(var/obj/machinery/atmospherics/components/component as anything in components)
		TEST_ASSERT_NOTNULL(component.parents[1], "SSair did not build an early network for [component].")
		component.airs[1].moles[/datum/gas/oxygen] = 1

	SSair.setup_template_machinery(list(first, second, vent))
	var/datum/pipeline/joined = first.parent
	TEST_ASSERT(joined && joined == second.parent, "The pipes did not end up on the same network.")
	TEST_ASSERT_EQUAL(joined.air.volume, first.volume + second.volume, "The network has the wrong volume.")
	var/total_moles = joined.air.total_moles()
	for(var/obj/machinery/atmospherics/components/component as anything in components)
		TEST_ASSERT_EQUAL(component.parents[1], joined, "[component] did not join the pipes.")
		TEST_ASSERT(component.airs[1] in joined.other_airs, "[component] does not share its gas with the pipes.")
		total_moles += component.airs[1].total_moles()
	TEST_ASSERT_EQUAL(total_moles, length(components), "Connecting the template changed the amount of gas.")
	for(var/datum/pipeline/network as anything in SSair.networks - joined)
		TEST_ASSERT(!length(network.members & list(first, second)) && !length(network.other_atmos_machines & components), "An early network still owns part of the template.")

/// Some shuttles have two pipes stacked on one tile, and whatever is next to them only knows about one of the two
/datum/unit_test/pipe_stacked/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/middle = get_step(start, EAST)
	var/list/stack = list(allocate(/obj/machinery/atmospherics/pipe/smart, start), allocate(/obj/machinery/atmospherics/pipe/smart, start))
	var/obj/machinery/atmospherics/pipe/smart/neighbor = allocate(/obj/machinery/atmospherics/pipe/smart, middle)
	var/obj/machinery/atmospherics/components/unary/vent_scrubber/vent = allocate(/obj/machinery/atmospherics/components/unary/vent_scrubber, get_step(middle, EAST))
	vent.dir = WEST
	vent.set_init_directions()
	neighbor.atmos_init()
	var/obj/machinery/atmospherics/pipe/smart/known = locate() in (stack & neighbor.nodes)
	var/obj/machinery/atmospherics/pipe/smart/extra = locate() in (stack - known)
	TEST_ASSERT(known && extra, "The neighbor has to know exactly one of the stacked pipes.")

	SSair.setup_template_machinery(list(known, neighbor, vent, extra))
	TEST_ASSERT(extra.parent == known.parent && extra.parent == vent.parents[1], "The stacked pipes did not end up on the same network.")
	TEST_ASSERT_EQUAL(extra.parent.air.volume, known.volume + neighbor.volume + extra.volume, "The network has the wrong volume.")
	for(var/datum/pipeline/network as anything in SSair.networks - extra.parent)
		TEST_ASSERT(!(known in network.members), "The network that was built first is still around.")
	qdel(extra)
	TEST_ASSERT(known in neighbor.nodes, "Removing one of the stacked pipes disconnected the other one.")

/// A gas connector built next to live machinery joins its network, and leaves it intact once either half is gone
/datum/unit_test/pipe_direct_connector/Run()
	for(var/neighbor_type in list(/obj/machinery/atmospherics/pipe/smart, /obj/machinery/atmospherics/components/binary/pump))
		var/obj/machinery/atmospherics/neighbor = allocate(neighbor_type)
		SSair.setup_template_machinery(list(neighbor))
		var/obj/machinery/cryo_cell/cell = allocate(/obj/machinery/cryo_cell, get_step(neighbor, NORTH))
		var/obj/machinery/atmospherics/components/unary/connector = cell.internal_connector.gas_connector
		finish_pipe_rebuilds()
		TEST_ASSERT(connector.nodes[1] == neighbor && (connector in neighbor.nodes), "The cell and [neighbor] are not connected both ways.")
		var/datum/pipeline/network = connector.parents[1]
		TEST_ASSERT(network && network == neighbor.return_pipenet(connector), "The cell and [neighbor] are on different networks.")
		TEST_ASSERT(connector.airs[1] in network.other_airs, "The cell does not share its gas with [neighbor].")

		var/obj/machinery/destroyed = neighbor_type == /obj/machinery/atmospherics/pipe/smart ? cell : connector
		qdel(destroyed)
		TEST_ASSERT(QDELETED(cell) && QDELETED(connector), "Destroying [destroyed] left its other half behind.")
		TEST_ASSERT(!QDELETED(network) && !(connector in network.other_atmos_machines) && !(connector in neighbor.nodes), "[neighbor] did not let go of [destroyed].")
		qdel(neighbor)

/// Taking apart a machine with a gas connector releases its gas exactly once
/datum/unit_test/gas_connector_deconstruction
	normal_floor_required = TRUE

/datum/unit_test/gas_connector_deconstruction/Run()
	var/turf/location = get_step(run_loc_floor_bottom_left, NORTH)
	var/datum/gas_mixture/room = location.return_air()
	// The shielder also empties its connector by itself
	var/obj/machinery/nebula_shielding/radiation/shielder = allocate(/obj/machinery/nebula_shielding/radiation, location)
	shielder.generate_reward(8)
	shielder.deconstruct()
	TEST_ASSERT_EQUAL(room.moles[/datum/gas/tritium], 4, "The shielder released the wrong amount of tritium.")

	// The pipe is still there but waiting for a new network, so the gas has nowhere else to go
	var/obj/machinery/atmospherics/pipe/smart/pipe = EASY_ALLOCATE()
	var/obj/machinery/cryo_cell/cell = allocate(/obj/machinery/cryo_cell, location)
	var/obj/machinery/atmospherics/components/unary/connector = cell.internal_connector.gas_connector
	finish_pipe_rebuilds()
	connector.airs[1].moles[/datum/gas/nitrous_oxide] = 4
	pipe.destroy_network()
	TEST_ASSERT(connector.nodes[1] == pipe && !connector.parents[1], "The cell has to be connected to a pipe without a network.")
	cell.deconstruct()
	TEST_ASSERT_EQUAL(room.moles[/datum/gas/nitrous_oxide], 4, "The cell released the wrong amount of gas.")
	finish_pipe_rebuilds()
	TEST_ASSERT_EQUAL(pipe.parent.air.total_moles(), 0, "The pipe got the same gas again.")

/// Joining a dismantled network to an intact one before SSair runs must preserve both gas shares.
/datum/unit_test/pipe_rebuild_bridge/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/middle = get_step(start, NORTH)
	var/obj/machinery/atmospherics/pipe/smart/first = allocate(/obj/machinery/atmospherics/pipe/smart, start)
	var/obj/machinery/atmospherics/pipe/smart/last = allocate(/obj/machinery/atmospherics/pipe/smart, get_step(middle, NORTH))
	first.on_construction()
	last.on_construction()
	finish_pipe_rebuilds()
	first.parent.air.moles[/datum/gas/oxygen] = 3
	last.parent.air.moles[/datum/gas/oxygen] = 7
	first.destroy_network()
	var/obj/machinery/atmospherics/pipe/smart/bridge = allocate(/obj/machinery/atmospherics/pipe/smart, middle)
	bridge.on_construction()
	finish_pipe_rebuilds()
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
	live.air.moles[/datum/gas/oxygen] = 3
	pending.air.moles[/datum/gas/oxygen] = 7
	second.add_member(first)
	finish_pipe_rebuilds()
	TEST_ASSERT(!QDELETED(live) && first.parent == live, "A stale rebuild replaced the live network.")
	TEST_ASSERT_EQUAL(vent.parents[1], live, "The remaining vent was not connected.")
	TEST_ASSERT(!live.building, "The joined network did not finish rebuilding.")
	TEST_ASSERT_EQUAL(live.air.total_moles(), 10, "Absorbing the pending network lost gas.")
	TEST_ASSERT_EQUAL(live.air.volume, first.volume + second.volume, "Absorbing the pending network changed the volume.")

/// Deleting a network that is still waiting to expand takes its entry out of the expansion queue.
/datum/unit_test/pipe_pending_network_removal/Run()
	var/obj/machinery/atmospherics/pipe/smart/pipe = EASY_ALLOCATE()
	var/datum/pipeline/pending = pipe.get_rebuild_target()
	pending.build_pipeline(pipe)
	qdel(pending)
	for(var/list/packet as anything in SSair.expansion_queue)
		TEST_ASSERT(packet[SSAIR_REBUILD_PIPELINE] != pending, "A deleted network was left in the expansion queue.")
	finish_pipe_rebuilds()
	TEST_ASSERT(!QDELETED(pipe.parent), "The pipe was not rebuilt onto a new network.")

/// A pipe that still holds its share of a deleted network hands that gas over when it joins a live one.
/datum/unit_test/pipe_stored_gas_handover/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/obj/machinery/atmospherics/pipe/smart/live_pipe = allocate(/obj/machinery/atmospherics/pipe/smart, start)
	var/obj/machinery/atmospherics/pipe/smart/joining_pipe = allocate(/obj/machinery/atmospherics/pipe/smart, get_step(start, NORTH))
	var/datum/pipeline/live = live_pipe.get_rebuild_target()
	live.build_pipeline_blocking(live_pipe)
	var/datum/pipeline/old = joining_pipe.get_rebuild_target()
	old.build_pipeline_blocking(joining_pipe)
	old.air.moles[/datum/gas/oxygen] = 5
	joining_pipe.destroy_network()
	TEST_ASSERT_NOTNULL(joining_pipe.air_temporary, "The pipe did not keep its share of the deleted network.")
	live_pipe.nodes[1] = joining_pipe
	joining_pipe.nodes[2] = live_pipe
	live_pipe.add_member(joining_pipe)
	TEST_ASSERT_EQUAL(joining_pipe.parent, live, "The pipe did not join the live network.")
	TEST_ASSERT_NULL(joining_pipe.air_temporary, "The pipe kept its stored gas after joining a network.")
	TEST_ASSERT_EQUAL(live.air.total_moles(), 5, "The stored gas did not reach the network.")
	TEST_ASSERT_EQUAL(live.air.volume, live_pipe.volume + joining_pipe.volume, "Joining changed the pipe volume.")
	finish_pipe_rebuilds()

/// A shuttle move can leave a machine port with no network. The pipe that reconnects next to it has to bring it back.
/datum/unit_test/pipe_shuttle_reconnect/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/middle = get_step(start, NORTH)
	var/obj/machinery/atmospherics/pipe/smart/station_pipe = allocate(/obj/machinery/atmospherics/pipe/smart, start)
	var/obj/machinery/atmospherics/pipe/smart/shuttle_pipe = allocate(/obj/machinery/atmospherics/pipe/smart, middle)
	var/obj/machinery/atmospherics/components/unary/vent_scrubber/vent = allocate(/obj/machinery/atmospherics/components/unary/vent_scrubber, get_step(middle, NORTH))
	var/datum/pipeline/station_network = station_pipe.get_rebuild_target()
	station_network.build_pipeline_blocking(station_pipe)
	// The pipe has landed with no nodes and no network, as after a move that tore its old network down. The vent's port has none either.
	shuttle_pipe.lateShuttleMove(middle)
	finish_pipe_rebuilds()
	TEST_ASSERT_NOTNULL(shuttle_pipe.parent, "The landed pipe has no network.")
	TEST_ASSERT_EQUAL(shuttle_pipe.parent, station_pipe.parent, "The landed pipe did not join the station's network.")
	TEST_ASSERT_EQUAL(vent.parents[1], shuttle_pipe.parent, "The vent next to the landed pipe was left with no network.")

/// An unanchored circulator has no port for the pipe beside it, so the pipe must not connect to it either.
/datum/unit_test/pipe_unanchored_circulator/Run()
	var/obj/machinery/atmospherics/components/binary/circulator/circulator = EASY_ALLOCATE()
	var/obj/machinery/atmospherics/pipe/smart/pipe = allocate(/obj/machinery/atmospherics/pipe/smart, get_step(run_loc_floor_bottom_left, EAST))
	circulator.set_anchored(FALSE)
	pipe.atmos_init()
	TEST_ASSERT(!(circulator in pipe.nodes), "The pipe connected to an unanchored circulator.")
	circulator.set_anchored(TRUE)
	circulator.atmos_init()
	pipe.atmos_init()
	TEST_ASSERT(circulator in pipe.nodes, "The pipe did not connect to an anchored circulator.")

/// SSair can run after a template's machines initialize but before their pipe networks are built.
/datum/unit_test/pipe_template_processing/Run()
	SSatoms.map_loader_begin(REF(src))
	var/obj/machinery/atmospherics/pipe/heat_exchanging/junction/pipe = EASY_ALLOCATE()
	SSatoms.map_loader_stop(REF(src))

	SSatoms.InitializeAtoms(list(pipe))
	TEST_ASSERT(!pipe.atmos_processing, "The pipe started before it had a network.")
	TEST_ASSERT_NULL(pipe.return_air(), "A pipe without a network returned air.") // Gas meters read their pipe this early
	SSair.setup_template_machinery(list(pipe))
	TEST_ASSERT(pipe.atmos_processing, "The pipe never started.")
