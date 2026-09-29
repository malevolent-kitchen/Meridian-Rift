/// Each player's dock memory for the round, by ckey; see grid_inventory_memory().
GLOBAL_LIST_EMPTY(grid_inventory_memories)

/datum/grid_inventory_session
	/// Where this viewer's containers dock: their ckey's memory for the round, or without a ckey, one that lasts only as
	/// long as the session; see grid_inventory_memory().
	var/datum/grid_inventory_memory/memory

/**
 * Returns a player's dock memory for the round, making it at their first use.
 *
 * Arguments:
 * - ckey: The player's ckey.
 */
/proc/grid_inventory_memory(ckey)
	var/datum/grid_inventory_memory/memory = GLOB.grid_inventory_memories[ckey]
	if(!memory)
		memory = new
		GLOB.grid_inventory_memories[ckey] = memory
	return memory

/// Where one player's containers dock, recorded as they drop their panels, and where their panels are pinned, for the
/// round. A container opened again, in any session, docks at its recorded side, or opens at its pin; see
/// /datum/grid_inventory_session/proc/wanted_dock_side() and /datum/grid_inventory_session/proc/pin_panel().
/datum/grid_inventory_memory
	/// Each container's recorded dock side, "bottom", "left", "top_right", "bottom_right", "none" for floating or "never"
	/// for Don't dock, by weak reference to the container; see /datum/grid_inventory_session/proc/refuses_dock().
	var/list/dock_sides = list()
	/// Each pinned container's pin, list(x, y) as a panel position, by weak reference to the container; see pin().
	var/list/pins = list()

/**
 * Returns a container's recorded dock side, "bottom", "left", "top_right", "bottom_right", "none" for floating or
 * "never" for Don't dock, or null when it has none.
 *
 * Arguments:
 * - container: The container whose panel docks.
 */
/datum/grid_inventory_memory/proc/dock_side(atom/container)
	return dock_sides[WEAKREF(container)]

/**
 * Records a container's dock side, "bottom", "left", "top_right", "bottom_right", "none" for floating or "never" for
 * Don't dock, and forgets the sides of containers that no longer exist.
 *
 * Arguments:
 * - container: The container whose panel docks.
 * - side: The side to record.
 */
/datum/grid_inventory_memory/proc/set_dock_side(atom/container, side)
	for(var/datum/weakref/entry as anything in dock_sides.Copy())
		if(!entry.resolve())
			dock_sides -= entry
	dock_sides[WEAKREF(container)] = side

/**
 * Forgets a container's recorded dock side, so its panel docks at the default again; see
 * /datum/grid_inventory_session/proc/reset_dock().
 *
 * Arguments:
 * - container: The container whose panel docks.
 */
/datum/grid_inventory_memory/proc/clear_dock_side(atom/container)
	dock_sides -= WEAKREF(container)

/**
 * Returns where a container's panel is pinned, list(x, y) as a panel position, or null when it is not pinned.
 *
 * Arguments:
 * - container: The container whose panel is pinned.
 */
/datum/grid_inventory_memory/proc/pin(atom/container)
	return pins[WEAKREF(container)]

/**
 * Pins a container's panel at a spot for the round, and forgets the pins of containers that no longer exist.
 *
 * Arguments:
 * - container: The container whose panel is pinned.
 * - spot: The panel's position, list(x, y).
 */
/datum/grid_inventory_memory/proc/set_pin(atom/container, list/spot)
	for(var/datum/weakref/entry as anything in pins.Copy())
		if(!entry.resolve())
			pins -= entry
	pins[WEAKREF(container)] = list(spot[1], spot[2])

/**
 * Unpins a container's panel.
 *
 * Arguments:
 * - container: The container whose panel is pinned.
 */
/datum/grid_inventory_memory/proc/clear_pin(atom/container)
	pins -= WEAKREF(container)
