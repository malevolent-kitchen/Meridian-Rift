///To be used when there is the need of an atmos connection without repathing everything (eg: cryo.dm)
/datum/gas_machine_connector

	var/obj/machinery/connected_machine
	var/obj/machinery/atmospherics/components/unary/gas_connector

/datum/gas_machine_connector/New(obj/machinery/linked_machine, gas_volume = CELL_VOLUME)
	if(isnull(linked_machine))
		stack_trace("Gas machine connection without a linked machine")
		qdel(src)
		return

	connected_machine = linked_machine
	gas_connector = new(connected_machine.loc)
	gas_connector.dir = connected_machine.dir
	gas_connector.airs[1].volume = gas_volume

	SSair.start_processing_machine(connected_machine)
	register_with_machine()
	gas_connector.set_init_directions()
	/* // @mod REMOVAL START
	gas_connector.atmos_init()
	SSair.add_to_rebuild_queue(gas_connector)
	*/ // @mod REMOVAL END
	RegisterSignal(gas_connector, COMSIG_QDELETING, PROC_REF(connector_deleted))
	// @mod ADDITION START - Wait for a neighboring machine to expose its actual port directions.
	initialize_port()

/datum/gas_machine_connector/proc/initialize_port(obj/machinery/atmospherics/previous = null)
	SIGNAL_HANDLER
	if(previous)
		UnregisterSignal(previous, list(COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZE, COMSIG_QDELETING))
		if(QDELETED(gas_connector) || gas_connector.rebuilding || gas_connector.parents[1])
			return
	for(var/obj/machinery/atmospherics/candidate in get_step(gas_connector, gas_connector.dir))
		if(!QDELETED(candidate) && !(candidate.flags_1 & INITIALIZED_1))
			RegisterSignals(candidate, list(COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZE, COMSIG_QDELETING), PROC_REF(initialize_port))
			return
	gas_connector.atmos_init()
	var/obj/machinery/atmospherics/components/neighbor = gas_connector.nodes[1]
	if(istype(neighbor))
		// Other ports may still face uninitialized machinery. Match only the port facing this child.
		var/list/directions = neighbor.get_node_connects()
		var/port = directions.Find(get_dir(neighbor, gas_connector))
		if(!QDELETED(neighbor) && port && (!neighbor.nodes[port] || neighbor.nodes[port] == gas_connector) && neighbor.can_be_node(gas_connector))
			neighbor.nodes[port] = gas_connector
			neighbor.update_appearance()
			var/datum/pipeline/network = neighbor.parents[port]
			network?.add_member(gas_connector, neighbor)
		else
			gas_connector.nodes[1] = null
	SSair.add_to_rebuild_queue(gas_connector)
	// @mod ADDITION END

/datum/gas_machine_connector/Destroy()
	connected_machine = null
	QDEL_NULL(gas_connector)
	return ..()

/datum/gas_machine_connector/proc/connector_deleted()
	SIGNAL_HANDLER
	disconnect_connector() // @mod ADDITION - Release the port while the child is available in either deletion order.
	gas_connector = null
	if(!QDELETED(connected_machine))
		qdel(connected_machine)

/**
 * Register various signals that are required for the proper work of the connector
 */
/datum/gas_machine_connector/proc/register_with_machine()
	RegisterSignal(connected_machine, COMSIG_MOVABLE_PRE_MOVE, PROC_REF(pre_move_connected_machine))
	RegisterSignal(connected_machine, COMSIG_MOVABLE_MOVED, PROC_REF(moved_connected_machine))
	RegisterSignal(connected_machine, COMSIG_MACHINERY_DEFAULT_ROTATE_WRENCH, PROC_REF(wrenched_connected_machine))
	RegisterSignal(connected_machine, COMSIG_OBJ_DECONSTRUCT, PROC_REF(deconstruct_connected_machine))
	RegisterSignal(connected_machine, COMSIG_QDELETING, PROC_REF(destroy_connected_machine))

/**
 * Unregister the signals previously registered
 */
/datum/gas_machine_connector/proc/unregister_from_machine()
	UnregisterSignal(connected_machine, list(
		COMSIG_MOVABLE_MOVED,
		COMSIG_MOVABLE_PRE_MOVE,
		COMSIG_MACHINERY_DEFAULT_ROTATE_WRENCH,
		COMSIG_OBJ_DECONSTRUCT,
		COMSIG_QDELETING
	))

/**
 * Called when the machine has been moved, reconnect to the pipe network
 */
/datum/gas_machine_connector/proc/moved_connected_machine(obj/machinery/source, atom/old_loc, movement_dir, forced, list/old_locs, momentum_change = TRUE)
	SIGNAL_HANDLER
	if(forced) // Called from parent doing abstract_move()
		gas_connector.abstract_move(get_turf(connected_machine))
		return // No side-effects means no disconnections

	gas_connector.forceMove(get_turf(connected_machine))
	reconnect_connector()

/**
 * Called before the machine moves, disconnect from the pipe network
 */
/datum/gas_machine_connector/proc/pre_move_connected_machine()
	SIGNAL_HANDLER
	disconnect_connector()

/**
 * Called when the machine has been rotated, resets the connection to the pipe network with the new direction
 */
/datum/gas_machine_connector/proc/wrenched_connected_machine()
	SIGNAL_HANDLER
	disconnect_connector()
	reconnect_connector()

/**
 * Called when the machine has been deconstructed
 */
/datum/gas_machine_connector/proc/deconstruct_connected_machine()
	SIGNAL_HANDLER

	relocate_airs()

/**
 * Called when the machine has been destroyed
 */
/datum/gas_machine_connector/proc/destroy_connected_machine()
	SIGNAL_HANDLER

	/* // @mod REMOVAL START
	disconnect_connector()
	*/ // @mod REMOVAL END
	SSair.stop_processing_machine(connected_machine)
	unregister_from_machine()
	qdel(src)

/**
 * Handles the disconnection from the pipe network
 */
/datum/gas_machine_connector/proc/disconnect_connector()
	var/obj/machinery/atmospherics/node = gas_connector.nodes[1]
	if(node)
		if(gas_connector in node.nodes) //Only if it's actually connected. On-pipe version would is one-sided.
			node.disconnect(gas_connector)
		gas_connector.nodes[1] = null
	if(gas_connector.parents[1])
		gas_connector.nullify_pipenet(gas_connector.parents[1])

/**
 * Handles the reconnection to the pipe network
 */
/datum/gas_machine_connector/proc/reconnect_connector()
	gas_connector.dir = connected_machine.dir
	gas_connector.set_init_directions()
	var/obj/machinery/atmospherics/node = gas_connector.nodes[1]
	gas_connector.atmos_init()
	node = gas_connector.nodes[1]
	if(node)
		node.atmos_init()
		node.add_member(gas_connector)
		gas_connector.update_parents()
	SSair.add_to_rebuild_queue(gas_connector)

/**
 * Handles air relocation to the pipe network/environment
 */
/datum/gas_machine_connector/proc/relocate_airs(mob/user)
	/* // @mod REMOVAL START
	var/turf/local_turf = get_turf(connected_machine)
	var/datum/gas_mixture/inside_air = gas_connector.airs[1]
	if(inside_air.total_moles() > 0)
		if(!gas_connector.nodes[1])
			local_turf.assume_air(inside_air)
			return
		var/datum/gas_mixture/parents_air = gas_connector.parents[1].air
		if(istype(gas_connector.nodes[1], /obj/machinery/atmospherics/components/unary/portables_connector))
			var/obj/machinery/atmospherics/components/unary/portables_connector/portable_devices_connector = gas_connector.nodes[1]
			if(!portable_devices_connector.connected_device)
				local_turf.assume_air(inside_air)
				return
		parents_air.merge(inside_air)
	*/ // @mod REMOVAL END
	// @mod ADDITION START - Use the same release destination as other atmospheric components.
	if(gas_connector.airs[1].total_moles() > 0)
		gas_connector.relocate_airs()
	// @mod ADDITION END
