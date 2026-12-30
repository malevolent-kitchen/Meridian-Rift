/// SSair can tick a newly attached meter before the template builds its pipe.
/datum/unit_test/gas_meter_template/Run()
	SSatoms.map_loader_begin(REF(src))
	var/obj/machinery/atmospherics/pipe/smart/pipe = allocate(/obj/machinery/atmospherics/pipe/smart)
	var/obj/machinery/meter/meter = allocate(/obj/machinery/meter)
	SSatoms.map_loader_stop(REF(src))
	SSatoms.InitializeAtoms(list(pipe, meter))
	TEST_ASSERT_EQUAL(meter.target, pipe, "The meter did not attach to the pipe.")
	TEST_ASSERT_NULL(pipe.parent, "The test needs an unbuilt pipe.")
	TEST_ASSERT(meter in SSair.atmos_machinery, "The early tick must reach the meter.")
	TEST_ASSERT_NOTEQUAL(meter.process_atmos(), PROCESS_KILL, "The meter stopped waiting for its pipe.")
	TEST_ASSERT_EQUAL(meter.meter_value, "0", "An unbuilt pipe gave a pressure reading.")

	var/obj/item/circuit_component/atmos_meter/reader = allocate(__IMPLIED_TYPE__)
	reader.register_usb_parent(meter)
	reader.request_meter_data()
	TEST_ASSERT_NULL(meter.return_air(), "The meter substituted room air for an unbuilt pipe.")
	SSair.setup_template_machinery(list(pipe))
	var/datum/gas_mixture/mix = pipe.parent?.air
	TEST_ASSERT_NOTNULL(mix, "The template did not build a pipeline.")
	mix.temperature = T20C
	mix.moles[/datum/gas/oxygen] = ONE_ATMOSPHERE * mix.volume / (R_IDEAL_GAS_EQUATION * T20C)
	meter.process_atmos()
	TEST_ASSERT_EQUAL(meter.return_air(), mix, "The meter did not read its pipeline.")
	TEST_ASSERT_NOTEQUAL(meter.meter_value, "0", "The meter still read zero at one atmosphere.")
	reader.request_meter_data()
	TEST_ASSERT_EQUAL(reader.pressure.value, mix.return_pressure(), "The circuit did not receive the new reading.")
	reader.unregister_usb_parent(meter)
	qdel(meter)

/// If the pipe is waiting for its network, deconstruction must release the gas locally.
/datum/unit_test/pipe_connector_deconstruction
	normal_floor_required = TRUE

/datum/unit_test/pipe_connector_deconstruction/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/turf/location = get_step(start, NORTH)
	var/obj/machinery/atmospherics/pipe/smart/pipe = allocate(/obj/machinery/atmospherics/pipe/smart, start)
	var/obj/machinery/atmospherics/pipe/smart/neighbor = allocate(/obj/machinery/atmospherics/pipe/smart, get_step(start, EAST))
	var/obj/machinery/cryo_cell/cell = allocate(/obj/machinery/cryo_cell, location)
	var/obj/machinery/atmospherics/components/unary/child = cell.internal_connector.gas_connector
	pipe.atmos_init()
	neighbor.atmos_init()
	finish_pipe_rebuilds()
	TEST_ASSERT(pipe.parent && child.parents[1] == pipe.parent && neighbor.parent == pipe.parent, "The connector did not join the pipe.")
	child.airs[1].moles[/datum/gas/nitrogen] = 4
	qdel(neighbor)
	TEST_ASSERT(child.nodes[1] == pipe && !child.parents[1] && pipe.rebuilding, "The pipe should be present but awaiting a rebuild.")
	var/datum/gas_mixture/room = location.return_air()
	var/before = room.moles[/datum/gas/nitrogen]
	cell.deconstruct()
	TEST_ASSERT_EQUAL(room.moles[/datum/gas/nitrogen], before + 4, "The cell's gas did not reach the room exactly once.")
	finish_pipe_rebuilds()
	TEST_ASSERT(pipe.parent && !pipe.parent.air.total_moles(), "The rebuilt pipe also received gas.")

/// A damaged gas connector can be destroyed before its host.
/datum/unit_test/pipe_connector_removal/Run()
	var/obj/machinery/nebula_shielding/radiation/shielder = EASY_ALLOCATE()
	var/datum/gas_machine_connector/link = shielder.tritium_output
	var/obj/machinery/atmospherics/components/unary/child = link.gas_connector
	TEST_ASSERT(shielder in SSair.atmos_machinery, "The shielder did not start atmospheric processing.")
	child.take_damage(1000, BRUTE, MELEE, FALSE)
	TEST_ASSERT(QDELETED(child) && QDELETED(shielder) && QDELETED(link), "Destroying the connector left its host or link alive.")
	TEST_ASSERT(!(shielder in SSair.atmos_machinery), "The deleted host is still processing.")
	TEST_ASSERT(!(child in SSair.rebuild_queue), "The deleted connector is still waiting for a pipeline.")

/// The shielder vents its output before the connector receives the deconstruction signal.
/datum/unit_test/nebula_shielder_release
	normal_floor_required = TRUE

/datum/unit_test/nebula_shielder_release/Run()
	var/obj/machinery/nebula_shielding/radiation/shielder = EASY_ALLOCATE()
	var/datum/gas_mixture/room = run_loc_floor_bottom_left.return_air()
	var/before = room.moles[/datum/gas/tritium]
	shielder.generate_reward(8)
	TEST_ASSERT_EQUAL(shielder.tritium_output.gas_connector.airs[1].moles[/datum/gas/tritium], 4, "The shielder did not store its output.")
	shielder.deconstruct()
	TEST_ASSERT_EQUAL(room.moles[/datum/gas/tritium], before + 4, "The shielder should vent the tritium exactly once.")

/// A crowbar should open an unpowered cryo cell without taking it apart.
/datum/unit_test/cryo_cell_pry_open/Run()
	var/mob/living/carbon/human/consistent/user = EASY_ALLOCATE()
	var/obj/item/crowbar/tool = EASY_ALLOCATE()
	var/obj/machinery/cryo_cell/cell = allocate(/obj/machinery/cryo_cell, get_step(user, EAST))
	TEST_ASSERT(user.put_in_active_hand(tool), "The operator could not pick up a crowbar.")
	cell.set_machine_stat(cell.machine_stat | NOPOWER)
	TEST_ASSERT(!cell.is_operational && !cell.state_open && !cell.panel_open, "The cell should be closed and unpowered.")
	tool.melee_attack_chain(user, cell)
	TEST_ASSERT(!QDELETED(cell) && cell.state_open && !cell.panel_open, "The crowbar failed to open the unpowered cell.")
