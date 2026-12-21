/// This component behaves similar to connect_loc_behalf, but it's nested and hooks a signal onto all MOVABLES containing this atom.
/datum/component/connect_containers
	dupe_mode = COMPONENT_DUPE_SELECTIVE

	/// An assoc list of signal -> procpath to register to the loc this object is on.
	var/list/connections
	/**
	 * The atom the component is tracking. The component will delete itself if the tracked is deleted.
	 * Signals will also be updated whenever it moves.
	 */
	var/atom/movable/tracked

/datum/component/connect_containers/Initialize(atom/movable/tracked, list/connections)
	. = ..()
	if (!ismovable(tracked))
		return COMPONENT_INCOMPATIBLE

	src.connections = connections
	set_tracked(tracked)

/datum/component/connect_containers/Destroy()
	set_tracked(null)
	return ..()

/datum/component/connect_containers/CheckDupeComponent(datum/component/connect_containers/new_component, atom/movable/tracked, list/connections)
	// Both the signal names and their handlers must match.
	if(!deep_compare_list(src.connections, connections))
		return FALSE // Different set of connections.
	if(src.tracked != tracked)
		set_tracked(tracked) // Different target for the same set of connections, track the new target.
	return TRUE // No new component.

/datum/component/connect_containers/proc/set_tracked(atom/movable/new_tracked)
	if(tracked)
		UnregisterSignal(tracked, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING))
		unregister_signals(_signal_procs) // APHELION EDIT CHANGE - The eye may already have left its old containers. ORIGINAL: unregister_signals(tracked)
	tracked = new_tracked
	if(!tracked)
		return
	RegisterSignal(tracked, COMSIG_MOVABLE_MOVED, PROC_REF(on_moved))
	RegisterSignal(tracked, COMSIG_QDELETING, PROC_REF(handle_tracked_qdel))
	update_signals(tracked)

/datum/component/connect_containers/proc/handle_tracked_qdel(atom/movable/source) // APHELION EDIT CHANGE - ORIGINAL: /datum/component/connect_containers/proc/handle_tracked_qdel()
	SIGNAL_HANDLER
	// APHELION EDIT ADDITION START - An earlier deletion listener may have switched targets.
	if(source != tracked)
		return
	// APHELION EDIT ADDITION END
	qdel(src)

/datum/component/connect_containers/proc/update_signals(atom/movable/listener)
	if(!ismovable(listener.loc))
		return

	for(var/atom/movable/container as anything in get_nested_locs(listener))
		RegisterSignal(container, COMSIG_MOVABLE_MOVED, PROC_REF(on_moved))
		for(var/signal in connections)
			parent.RegisterSignal(container, signal, connections[signal])

/* // APHELION EDIT REMOVAL START
/datum/component/connect_containers/proc/unregister_signals(atom/movable/location)
	if(!ismovable(location))
		return

	for(var/atom/movable/target as anything in (get_nested_locs(location) + location))
		UnregisterSignal(target, COMSIG_MOVABLE_MOVED)
		parent.UnregisterSignal(target, connections)
*/ // APHELION EDIT REMOVAL END
// APHELION EDIT ADDITION START
/datum/component/connect_containers/proc/unregister_signals(list/containers)
	for(var/atom/movable/target in containers)
		UnregisterSignal(target, COMSIG_MOVABLE_MOVED)
		parent.UnregisterSignal(target, connections)
// APHELION EDIT ADDITION END

/datum/component/connect_containers/proc/on_moved(atom/movable/listener, atom/old_loc)
	SIGNAL_HANDLER
	/* // APHELION EDIT REMOVAL START
	if(QDELETED(src))
		return
	unregister_signals(old_loc)
	*/ // APHELION EDIT REMOVAL END
	// APHELION EDIT ADDITION START - Moving between turfs leaves the container chain unchanged.
	if(!ismovable(old_loc) && !ismovable(listener.loc))
		return
	// An earlier listener may have switched targets.
	if(QDELETED(src) || !_signal_procs?[listener]?[COMSIG_MOVABLE_MOVED])
		return
	if(ismovable(old_loc))
		unregister_signals(get_nested_locs(old_loc) + old_loc)
	// APHELION EDIT ADDITION END
	update_signals(listener)
