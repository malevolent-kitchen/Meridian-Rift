SUBSYSTEM_DEF(mapping)
	name = "Mapping"
	dependencies = list(
		/datum/controller/subsystem/job,
		/datum/controller/subsystem/processing/station,
		/datum/controller/subsystem/processing/reagents,
		/datum/controller/subsystem/automapper, // NOVA EDIT ADDITION
	)
	runlevels = ALL

	var/list/nuke_tiles = list()
	var/list/nuke_threats = list()

	/// The current map config the server loaded at round start.
	var/datum/map_config/current_map

	var/list/map_templates = list()

	var/list/ruins_templates = list()

	///Assoc list of all ruins spawned, key center of ruin spawn -> value ruin instance
	var/list/active_ruins = alist()

	///Ordered list of ruins that have been reserved. Each entry is list(ruin template, central turf, clear_below). Populated by seedRuins(), consumed by load_reserved_ruins().
	var/list/reserved_ruins = list()

	///List of ruins, separated by their theme
	var/list/themed_ruins = list()

	var/datum/space_level/isolated_ruins_z //Created on demand during ruin loading.

	var/list/shuttle_templates = list()
	var/list/shelter_templates = list()
	var/list/holodeck_templates = list()

	var/list/areas_in_z = list()
	/// List of z level (as number) -> plane offset of that z level
	/// Used to maintain the plane cube
	var/list/z_level_to_plane_offset = list()
	/// List of z level (as number) -> list of all z levels vertically connected to ours
	/// Useful for fast grouping lookups and such
	var/list/z_level_to_stack = list()
	/// List of z level (as number) -> The lowest plane offset in that z stack
	var/list/z_level_to_lowest_plane_offset = list()
	// This pair allows for easy conversion between an offset plane, and its true representation
	// Both are in the form "input plane" -> output plane(s)
	/// Assoc list of string plane values to their true, non offset representation
	var/list/plane_offset_to_true
	/// Assoc list of true string plane values to a list of all potential offset planess
	var/list/true_to_offset_planes
	/// Assoc list of string plane to the plane's offset value
	var/list/plane_to_offset
	/// List of planes that do not allow for offsetting
	var/list/plane_offset_blacklist
	/// List of render targets that do not allow for offsetting
	var/list/render_offset_blacklist
	/// List of plane masters that are of critical priority
	var/list/critical_planes
	/// The largest plane offset we've generated so far
	var/max_plane_offset = 0

	var/list/turf/unused_turfs = list() //Not actually unused turfs they're unused but reserved for use for whatever requests them. "[zlevel_of_turf]" = list(turfs)
	var/list/datum/turf_reservations //list of turf reservations
	var/list/used_turfs = list() //list of turf = datum/turf_reservation
	/// Ordered reservation-pool normalization packets. The head remains present until its explicit result commits.
	var/list/lists_to_reserve = list()
	/// Assoc list of turf = failure reason for coordinates deliberately withheld after pool normalization failed.
	var/list/turf/quarantined_reservation_turfs = list()
	/// Assoc list of turf = the exact packet currently authorized to normalize it.
	var/list/turf/reservation_turfs_normalizing = list()
	/// The packet whose guarded turf clear may currently be yielding through a deferred ChangeTurf callback.
	var/datum/reservation_pool_packet/active_reservation_pool_packet

	var/list/reservation_ready = list()
	var/clearing_reserved_turfs = FALSE

	///All possible biomes in assoc list as type || instance
	var/list/biomes = list()

	// Z-manager stuff
	var/station_start  // should only be used for maploading-related tasks
	var/space_levels_so_far = 0
	///list of all z level datums in the order of their z (z level 1 is at index 1, etc.)
	var/list/datum/space_level/z_list
	///list of all z level indices that form multiz connections and whether theyre linked up or down.
	///list of lists, inner lists are of the form: list("up or down link direction" = TRUE)
	var/list/multiz_levels = list()
	var/datum/space_level/transit
	var/datum/space_level/empty_space
	var/num_of_res_levels = 1
	/// True when in the process of adding a new Z-level, global locking
	var/adding_new_zlevel = FALSE

	///shows the default gravity value for each z level. recalculated when gravity generators change.
	///List in the form: list(z level num = max generator gravity in that z level OR the gravity level trait)
	var/list/gravity_by_z_level = list()

	/// list of traits and their associated z leves
	var/list/z_trait_levels = list()

	/// list of lazy templates that have been loaded
	var/list/loaded_lazy_templates

/datum/controller/subsystem/mapping/PreInit()
	..()
#ifdef FORCE_MAP
	current_map = load_map_config(FORCE_MAP, FORCE_MAP_DIRECTORY)
#else
	current_map = load_map_config(error_if_missing = FALSE)
#endif

/datum/controller/subsystem/mapping/Initialize()
	if(initialized)
		return SS_INIT_SUCCESS
	if(current_map.defaulted)
		var/datum/map_config/old_config = current_map
		current_map = config.defaultmap
		if(!current_map || current_map.defaulted)
			to_chat(world, span_boldannounce("Unable to load next or default map config, defaulting to [old_config.map_name]."))
			current_map = old_config
	plane_offset_to_true = list()
	true_to_offset_planes = list()
	plane_to_offset = list()
	// VERY special cases for FLOAT_PLANE, so it will be treated as expected by plane management logic
	// Sorry :(
	plane_offset_to_true["[FLOAT_PLANE]"] = FLOAT_PLANE
	true_to_offset_planes["[FLOAT_PLANE]"] = list(FLOAT_PLANE)
	plane_to_offset["[FLOAT_PLANE]"] = 0
	plane_offset_blacklist = list()
	// You aren't allowed to offset a floatplane that'll just fuck it all up
	plane_offset_blacklist["[FLOAT_PLANE]"] = TRUE
	render_offset_blacklist = list()
	critical_planes = list()
	create_plane_offsets(0, 0)
	initialize_biomes()
	loadWorld()
	determine_fake_sale()
	require_area_resort()
	process_teleport_locs() //Sets up the wizard teleport locations
	preloadTemplates()

#ifndef SKIP_SPACE_LEVELS
	// Create space ruin levels
	while (space_levels_so_far < current_map.space_ruin_levels)
		add_new_zlevel("Ruin Area [space_levels_so_far+1]", ZTRAITS_SPACE)
		++space_levels_so_far

	// Create empty space levels
	while (space_levels_so_far < current_map.space_empty_levels + current_map.space_ruin_levels)
		empty_space = add_new_zlevel("Empty Area [space_levels_so_far+1]", list(ZTRAIT_LINKAGE = CROSSLINKED))
		++space_levels_so_far

	if(current_map.wilderness_levels)
		var/list/FailedZs = list()

		LoadGroup(FailedZs, "Wilderness Area", current_map.wilderness_directory, current_map.wilderness_maps_to_spawn, default_traits = current_map.wilderness_z_traits, height_autosetup = FALSE)

		if(LAZYLEN(FailedZs))
			CRASH("Ice wilds failed to load!")

	// Pick a random away mission.
	if(CONFIG_GET(flag/roundstart_away))
		createRandomZlevel(prob(CONFIG_GET(number/config_gateway_chance)))

	else if (SSmapping.current_map.load_all_away_missions) // we're likely in a local testing environment, so punch it.
		load_all_away_missions()

	setup_ruins()
#endif

	// Run map generation after ruin space is reserved, since this space is used for the cave gen.
	run_map_terrain_generation()
	// Generate our rivers, we do this here so the map doesn't load on top of them
	setup_rivers()
	// Now that terrain generation is done, actually load the ruin maps in.
	load_reserved_ruins()
	// now that the terrain is generated, including rivers, we can safely populate it with objects and mobs
	run_map_terrain_population()
	// Add the first transit level
	var/datum/space_level/base_transit = add_reservation_zlevel()
	require_area_resort()
	// Set up Z-level transitions.
	setup_map_transitions()
	generate_station_area_list()
	initialize_reserved_level(base_transit.z_value)
	calculate_default_z_level_gravities()

	return SS_INIT_SUCCESS

/// Frozen state for one ordinary reservation-pool handoff. Turf identity is captured once; callers cannot extend or
/// reorder a transaction by mutating their input list while the mapping worker is yielding.
/datum/reservation_pool_packet
	var/datum/controller/subsystem/mapping/controller
	var/list/source_turfs
	var/list/turf/frozen_turfs = list()
	var/list/turf/frozen_lookup = list()
	var/list/turf/pending_turfs = list()
	var/list/turf/staged_turfs = list()
	var/list/turf/staged_lookup = list()
	/// Assoc turf = reason, plus indexed reasons for invalid non-turf inputs.
	var/list/failures = list()
	var/turf/active_turf
	var/prepared = FALSE
	var/complete = FALSE
	var/result
	var/awaited = FALSE

/datum/reservation_pool_packet/New(
	datum/controller/subsystem/mapping/controller,
	list/requested_turfs,
	awaited = FALSE,
)
	. = ..()
	src.controller = controller
	source_turfs = requested_turfs
	src.awaited = awaited
	if(!islist(requested_turfs))
		failures += "reservation request was not a list"
		return
	for(var/index in 1 to length(requested_turfs))
		var/candidate = requested_turfs[index]
		if(!isturf(candidate))
			failures += "reservation request member #[index] was not a turf"
			continue
		if(frozen_lookup[candidate])
			continue
		frozen_lookup[candidate] = TRUE
		frozen_turfs += candidate

/datum/reservation_pool_packet/proc/record_failure(failed_identity, reason)
	if(failed_identity)
		failures[failed_identity] = reason
	else
		failures += reason

/datum/reservation_pool_packet/proc/finish(final_result)
	if(complete)
		return
	result = final_result == TRUE
	complete = TRUE
	active_turf = null
	if(islist(source_turfs))
		source_turfs.Cut()

/datum/reservation_pool_packet/Destroy()
	// A completed packet owns no allocator state. Incomplete destruction is an exceptional cancellation boundary and
	// must synchronously withhold and quarantine only identities still registered to this exact packet.
	if(!complete && controller && !QDELETED(controller))
		controller.abort_reservation_pool_packet(src, "reservation pool packet was destroyed before completion")
	controller = null
	source_turfs = null
	frozen_turfs = null
	frozen_lookup = null
	pending_turfs = null
	staged_turfs = null
	staged_lookup = null
	failures = null
	active_turf = null
	return ..()

/// Ordinary reservation reclamation uses the same ChangeTurf completion fence as secure clears, but refuses to
/// delete living already present at preparation time. A living arrival during a yielding callback is rejected before
/// the packet-wide publication pass.
/datum/turf_empty_guard/reservation_pool_normalization

/datum/turf_empty_guard/reservation_pool_normalization/prepare_turf(turf/target_turf, list/deletion_targets)
	for(var/atom/movable/deletion_target as anything in deletion_targets)
		if(isliving(deletion_target))
			return FALSE
	return TRUE

/datum/turf_empty_guard/reservation_pool_normalization/canonicalize_replacement_before_callbacks(turf/replacement)
	return canonicalize_reservation_turf_before_callbacks(replacement)

/datum/controller/subsystem/mapping/fire(resumed)
	while(length(lists_to_reserve))
		if(MC_TICK_CHECK)
			return
		var/queued_entry = lists_to_reserve[1]
		var/datum/reservation_pool_packet/packet
		if(islist(queued_entry))
			// Hot-reload/source compatibility for packets queued by the historical list-based implementation.
			packet = new(src, queued_entry)
			lists_to_reserve[1] = packet
		else if(istype(queued_entry, /datum/reservation_pool_packet))
			packet = queued_entry
		else
			log_runtime("Mapping discarded an invalid reservation-pool queue entry: [queued_entry].")
			lists_to_reserve.Cut(1, 2)
			continue

		if(packet.complete)
			lists_to_reserve.Cut(1, 2)
			if(!packet.awaited && !QDELETED(packet))
				qdel(packet)
			continue
		if(packet.controller != src)
			abort_reservation_pool_packet(packet, "reservation pool packet controller identity changed")
			continue
		if(!packet.prepared && prepare_reservation_pool_packet(packet) != TRUE)
			abort_reservation_pool_packet(packet, "reservation pool packet preparation failed")
			continue

		while(length(packet.pending_turfs))
			if(MC_TICK_CHECK)
				return
			var/turf/reserving_turf = packet.pending_turfs[1]
			packet.active_turf = reserving_turf
			active_reservation_pool_packet = packet
			normalize_reservation_pool_packet_member(packet, reserving_turf)
			// A controller recovery or packet teardown can occur while a guarded ChangeTurf callback sleeps. The old
			// worker then has no authority to consume pending state or publish anything when it resumes.
			if(QDELETED(packet) || packet.controller != src)
				return
			if(active_reservation_pool_packet != packet || packet.active_turf != reserving_turf \
				|| packet.pending_turfs[1] != reserving_turf || lists_to_reserve[1] != packet)
				abort_reservation_pool_packet(packet, "reservation pool packet changed during guarded normalization")
				return
			active_reservation_pool_packet = null
			packet.active_turf = null
			packet.pending_turfs.Cut(1, 2)

		finalize_reservation_pool_packet(packet)
		if(QDELETED(packet))
			return
		if(lists_to_reserve[1] != packet)
			abort_reservation_pool_packet(packet, "reservation pool queue head changed before commit removal")
			return
		// Cut's end index is exclusive. Cut(1, 1) removes nothing and previously left completed packets spinning.
		lists_to_reserve.Cut(1, 2)
		if(!packet.awaited)
			qdel(packet)

/// Removes all matching packet identities in one pass over each authoritative allocator bucket.
/datum/controller/subsystem/mapping/proc/withhold_reservation_turf_lookup_from_pool(list/turf_lookup)
	SHOULD_NOT_SLEEP(TRUE)
	if(!islist(turf_lookup) || !length(turf_lookup))
		return
	for(var/z_key in unused_turfs)
		var/list/unused_on_z = unused_turfs[z_key]
		if(!islist(unused_on_z) || !length(unused_on_z))
			continue
		var/list/kept_turfs = list()
		var/changed = FALSE
		for(var/entry as anything in unused_on_z)
			if(turf_lookup[entry])
				changed = TRUE
				continue
			kept_turfs += entry
		if(changed)
			unused_on_z.Cut()
			unused_on_z += kept_turfs

/datum/controller/subsystem/mapping/proc/withhold_reservation_turf_from_pool(turf/reserving_turf)
	if(!reserving_turf)
		return
	var/list/withheld_lookup = list()
	withheld_lookup[reserving_turf] = TRUE
	withhold_reservation_turf_lookup_from_pool(withheld_lookup)
	reserving_turf.turf_flags &= ~UNUSED_RESERVATION_TURF

/// Records non-allocatable evidence without performing another pool scan. The caller must already have withheld the
/// coordinate, either in the packet batch or in the exceptional post-callback failure path.
/datum/controller/subsystem/mapping/proc/record_reservation_turf_quarantine(turf/reserving_turf, reason)
	if(!reserving_turf || used_turfs[reserving_turf])
		return FALSE
	reserving_turf.turf_flags &= ~(RESERVATION_TURF | UNUSED_RESERVATION_TURF)
	// Quarantine is intentionally not a canonical repair, but it must be an airtight physical isolation state.
	reserving_turf.blocks_air = TRUE
	SSair.remove_from_active(reserving_turf)
	CALCULATE_ADJACENT_TURFS(reserving_turf, KILL_EXCITED)
	LAZYINITLIST(quarantined_reservation_turfs)
	if(!(reserving_turf in quarantined_reservation_turfs))
		quarantined_reservation_turfs[reserving_turf] = reason
		log_runtime("Reservation pool quarantined [reserving_turf] at ([reserving_turf.x], [reserving_turf.y], [reserving_turf.z]): [reason].")
	return FALSE

/// Exceptional one-coordinate fail-closed entry point. Normal packet preparation/finalization uses batch scans.
/datum/controller/subsystem/mapping/proc/quarantine_reservation_turf(turf/reserving_turf, reason)
	if(!reserving_turf || used_turfs[reserving_turf])
		return FALSE
	withhold_reservation_turf_from_pool(reserving_turf)
	return record_reservation_turf_quarantine(reserving_turf, reason)

/datum/controller/subsystem/mapping/proc/fail_reservation_pool_packet_member(
	datum/reservation_pool_packet/packet,
	turf/reserving_turf,
	reason,
	ensure_withheld = TRUE,
)
	packet.record_failure(reserving_turf, reason)
	packet.staged_lookup -= reserving_turf
	packet.staged_turfs -= reserving_turf
	var/datum/reservation_pool_packet/current_packet = reservation_turfs_normalizing[reserving_turf]
	if(current_packet != packet)
		// A missing registry entry has no competing authority: this packet's frozen identity is still enough to
		// quarantine an unowned coordinate. A different packet or active reservation must never be clobbered.
		if(!current_packet && !used_turfs[reserving_turf])
			if(ensure_withheld)
				withhold_reservation_turf_from_pool(reserving_turf)
			return record_reservation_turf_quarantine(reserving_turf, reason)
		return FALSE
	reservation_turfs_normalizing -= reserving_turf
	if(used_turfs[reserving_turf])
		return FALSE
	if(ensure_withheld)
		withhold_reservation_turf_from_pool(reserving_turf)
	return record_reservation_turf_quarantine(reserving_turf, reason)

/// Canonicalizes the world-area index once per affected z before any turf.empty() callbacks can run. This both
/// removes stale same-area pending removals and collapses duplicate membership without repeatedly scanning space.
/datum/controller/subsystem/mapping/proc/canonicalize_reservation_pool_area_indices(
	datum/reservation_pool_packet/packet,
	area/world_area,
	list/members_by_z,
)
	SHOULD_NOT_SLEEP(TRUE)
	for(var/z_key in members_by_z)
		var/z_level = text2num("[z_key]")
		var/list/turf/members_on_z = members_by_z[z_key]
		var/list/member_lookup = list()
		var/list/turf/canonical_members = list()
		for(var/turf/member as anything in members_on_z)
			if(reservation_turfs_normalizing[member] != packet || used_turfs[member] \
				|| member.loc != world_area || packet.failures[member])
				continue
			member_lookup[member] = TRUE
			canonical_members += member
		if(!length(canonical_members))
			continue

		LISTASSERTLEN(world_area.turfs_by_zlevel, z_level, list())
		if(!islist(world_area.turfs_by_zlevel[z_level]))
			world_area.turfs_by_zlevel[z_level] = list()
		var/list/world_index = world_area.turfs_by_zlevel[z_level]
		var/list/canonical_world_index = list()
		for(var/indexed_turf as anything in world_index)
			if(!member_lookup[indexed_turf])
				canonical_world_index += indexed_turf
		canonical_world_index += canonical_members
		world_index.Cut()
		world_index += canonical_world_index

		LISTASSERTLEN(world_area.turfs_to_uncontain_by_zlevel, z_level, list())
		if(!islist(world_area.turfs_to_uncontain_by_zlevel[z_level]))
			world_area.turfs_to_uncontain_by_zlevel[z_level] = list()
		var/list/world_pending_removals = world_area.turfs_to_uncontain_by_zlevel[z_level]
		var/list/kept_pending_removals = list()
		for(var/pending_turf as anything in world_pending_removals)
			if(!member_lookup[pending_turf])
				kept_pending_removals += pending_turf
		world_pending_removals.Cut()
		world_pending_removals += kept_pending_removals
	return TRUE

/// Freezes ownership, withholds all packet identities in one allocator scan, and establishes exact area/index state
/// before the first callback-capable physical clear.
/datum/controller/subsystem/mapping/proc/prepare_reservation_pool_packet(datum/reservation_pool_packet/packet)
	SHOULD_NOT_SLEEP(TRUE)
	if(!packet || QDELETED(packet) || packet.controller != src || packet.prepared || packet.complete)
		return FALSE
	withhold_reservation_turf_lookup_from_pool(packet.frozen_lookup)

	var/area/world_area = GLOB.areas_by_type[world.area]
	var/list/turf/registered_turfs = list()
	var/list/registered_by_z = list()
	for(var/turf/reserving_turf as anything in packet.frozen_turfs)
		if(used_turfs[reserving_turf])
			packet.record_failure(reserving_turf, "coordinate remained owned when ordinary normalization began")
			continue
		var/datum/reservation_pool_packet/existing_packet = reservation_turfs_normalizing[reserving_turf]
		if(existing_packet && existing_packet != packet)
			packet.record_failure(reserving_turf, "coordinate was already owned by another normalization packet")
			continue
		reservation_turfs_normalizing[reserving_turf] = packet
		reserving_turf.turf_flags = RESERVATION_TURF
		reserving_turf.blocks_air = TRUE
		SSair.remove_from_active(reserving_turf)
		CALCULATE_ADJACENT_TURFS(reserving_turf, KILL_EXCITED)
		registered_turfs += reserving_turf
		var/z_key = "[reserving_turf.z]"
		var/list/turf/on_z = registered_by_z[z_key]
		if(!on_z)
			on_z = list()
			registered_by_z[z_key] = on_z
		on_z += reserving_turf

	for(var/turf/reserving_turf as anything in registered_turfs)
		if(!world_area)
			packet.record_failure(reserving_turf, "world area was unavailable")
			continue
		if(reservation_turfs_normalizing[reserving_turf] != packet || used_turfs[reserving_turf])
			packet.record_failure(reserving_turf, "normalization ownership changed during area preparation")
			continue
		var/area/old_area = reserving_turf.loc
		if(!old_area)
			packet.record_failure(reserving_turf, "coordinate had no valid area during normalization preparation")
			continue
		if(old_area != world_area)
			reserving_turf.change_area(old_area, world_area)
		if(reservation_turfs_normalizing[reserving_turf] != packet || used_turfs[reserving_turf] \
			|| reserving_turf.loc != world_area || reserving_turf.turf_flags != RESERVATION_TURF)
			packet.record_failure(reserving_turf, "coordinate did not retain withheld world-area state during preparation")

	if(world_area)
		canonicalize_reservation_pool_area_indices(packet, world_area, registered_by_z)
	var/list/failed_lookup = list()
	for(var/turf/reserving_turf as anything in registered_turfs)
		var/failure_reason = packet.failures[reserving_turf]
		if(failure_reason)
			if(!used_turfs[reserving_turf] && (!reservation_turfs_normalizing[reserving_turf] \
				|| reservation_turfs_normalizing[reserving_turf] == packet))
				failed_lookup[reserving_turf] = TRUE
			continue
		packet.pending_turfs += reserving_turf
	// Area-change observers can run during preparation. Re-withhold every failed unowned identity in one batch before
	// recording its final quarantine; no failed member pays an individual full-pool scan.
	withhold_reservation_turf_lookup_from_pool(failed_lookup)
	for(var/turf/reserving_turf as anything in registered_turfs)
		var/recorded_failure_reason = packet.failures[reserving_turf]
		if(recorded_failure_reason)
			fail_reservation_pool_packet_member(packet, reserving_turf, recorded_failure_reason, FALSE)
			continue
	packet.prepared = TRUE
	return TRUE

/datum/controller/subsystem/mapping/proc/reservation_pool_turf_contents_are_canonical(turf/reserving_turf)
	var/static/list/ignored_pool_contents = typecacheof(list(/mob/dead, /obj/effect/landmark, /obj/docking_port))
	var/list/remaining_contents = typecache_filter_list_reverse(
		reserving_turf.get_all_contents_ignoring(),
		ignored_pool_contents,
	)
	remaining_contents -= reserving_turf
	return !length(remaining_contents) && !length(reserving_turf.get_all_contents_type(/mob/living))

/// Clears one withheld member and stages it without publishing. All post-ChangeTurf callbacks finish inline through
/// the guard before this proc records success.
/datum/controller/subsystem/mapping/proc/normalize_reservation_pool_packet_member(
	datum/reservation_pool_packet/packet,
	turf/reserving_turf,
)
	var/area/world_area = GLOB.areas_by_type[world.area]
	if(!world_area || reservation_turfs_normalizing[reserving_turf] != packet || used_turfs[reserving_turf] \
		|| reserving_turf.loc != world_area || reserving_turf.turf_flags != RESERVATION_TURF)
		return fail_reservation_pool_packet_member(packet, reserving_turf, "coordinate was no longer withheld before guarded normalization")
	var/static/datum/turf_empty_guard/reservation_pool_normalization/pool_clear_guard = new
	var/turf/cleared_turf = reserving_turf.empty(
		RESERVED_TURF_TYPE,
		RESERVED_TURF_TYPE,
		null,
		TRUE,
		pool_clear_guard,
	)
	if(packet.controller != src || QDELETED(packet))
		return FALSE
	if(!cleared_turf)
		return fail_reservation_pool_packet_member(packet, reserving_turf, "guarded empty refused the coordinate")
	reserving_turf = cleared_turf
	if(reservation_turfs_normalizing[reserving_turf] != packet || used_turfs[reserving_turf] \
		|| !reservation_turf_matches_canonical_physics( \
			reserving_turf, \
			/turf/open/space, \
			RESERVED_TURF_TYPE, \
			world_area, \
			RESERVATION_TURF, \
			TRUE, \
		) \
		|| !reservation_pool_turf_contents_are_canonical(reserving_turf))
		return fail_reservation_pool_packet_member(packet, reserving_turf, "guarded clear failed its withheld canonical postcondition")
	packet.staged_lookup[reserving_turf] = TRUE
	packet.staged_turfs += reserving_turf
	return TRUE

/// Revalidates the whole staged graph, then publishes independently valid members in per-z batches without yielding.
/// A poisoned member cannot suppress healthy siblings, but the packet result remains FALSE for awaited callers.
/datum/controller/subsystem/mapping/proc/finalize_reservation_pool_packet(datum/reservation_pool_packet/packet)
	SHOULD_NOT_SLEEP(TRUE)
	if(!packet || QDELETED(packet) || packet.controller != src || packet.complete || length(packet.pending_turfs))
		return FALSE
	var/area/world_area = GLOB.areas_by_type[world.area]
	var/list/staged_by_z = list()
	for(var/turf/staged_turf as anything in packet.staged_turfs)
		var/z_key = "[staged_turf.z]"
		var/list/turf/on_z = staged_by_z[z_key]
		if(!on_z)
			on_z = list()
			staged_by_z[z_key] = on_z
		on_z += staged_turf

	var/list/world_index_counts = list()
	var/list/world_pending_counts = list()
	var/list/noncanonical_area_z = list()
	if(world_area)
		for(var/z_key in staged_by_z)
			var/z_level = text2num("[z_key]")
			var/list/turf/on_z = staged_by_z[z_key]
			var/list/on_z_lookup = list()
			for(var/turf/staged_turf as anything in on_z)
				on_z_lookup[staged_turf] = TRUE
			var/list/world_index = world_area.turfs_by_zlevel[z_level]
			var/list/world_pending_removals = world_area.turfs_to_uncontain_by_zlevel[z_level]
			if(!islist(world_index) || !islist(world_pending_removals))
				noncanonical_area_z[z_key] = TRUE
				continue
			for(var/indexed_turf as anything in world_index)
				if(on_z_lookup[indexed_turf])
					world_index_counts[indexed_turf] = (world_index_counts[indexed_turf] || 0) + 1
			for(var/pending_turf as anything in world_pending_removals)
				if(on_z_lookup[pending_turf])
					world_pending_counts[pending_turf] = (world_pending_counts[pending_turf] || 0) + 1

	// Reacquire and scan the authoritative allocator lists. Removing every frozen identity here makes both failed
	// and successful dispositions start from an exact absent baseline before any UNUSED flag is exposed.
	var/list/pool_counts = list()
	for(var/z_key in unused_turfs)
		var/list/unused_on_z = unused_turfs[z_key]
		if(!islist(unused_on_z) || !length(unused_on_z))
			continue
		var/list/kept_turfs = list()
		var/changed = FALSE
		for(var/pooled_turf as anything in unused_on_z)
			if(packet.frozen_lookup[pooled_turf])
				pool_counts[pooled_turf] = (pool_counts[pooled_turf] || 0) + 1
				changed = TRUE
				continue
			kept_turfs += pooled_turf
		if(changed)
			unused_on_z.Cut()
			unused_on_z += kept_turfs

	var/list/valid_by_z = list()
	for(var/turf/staged_turf as anything in packet.staged_turfs.Copy())
		var/failure_reason
		if(!world_area)
			failure_reason = "world area was unavailable at packet commit"
		else if(reservation_turfs_normalizing[staged_turf] != packet)
			failure_reason = "normalization registry changed before packet commit"
		else if(used_turfs[staged_turf])
			failure_reason = "coordinate became actively owned before packet commit"
		else if(!reservation_turf_matches_canonical_physics(
			staged_turf,
			/turf/open/space,
			RESERVED_TURF_TYPE,
			world_area,
			RESERVATION_TURF,
			TRUE,
		))
			failure_reason = "staged coordinate failed packet-wide physical revalidation"
		else if(!reservation_pool_turf_contents_are_canonical(staged_turf))
			failure_reason = "staged coordinate gained contents before packet commit"
		else if(noncanonical_area_z["[staged_turf.z]"])
			failure_reason = "staged coordinate had malformed world-area index state"
		else if((world_index_counts[staged_turf] || 0) != 1 || world_pending_counts[staged_turf])
			failure_reason = "staged coordinate had noncanonical world-area index state"
		else if(pool_counts[staged_turf])
			failure_reason = "staged coordinate was republished before packet commit"
		if(failure_reason)
			fail_reservation_pool_packet_member(packet, staged_turf, failure_reason, FALSE)
			continue
		var/z_key = "[staged_turf.z]"
		var/list/turf/valid_on_z = valid_by_z[z_key]
		if(!valid_on_z)
			valid_on_z = list()
			valid_by_z[z_key] = valid_on_z
		valid_on_z += staged_turf

	// Any exact registry identity which is neither pending nor staged is contradictory state and must fail closed.
	for(var/turf/frozen_turf as anything in packet.frozen_turfs)
		if(reservation_turfs_normalizing[frozen_turf] != packet || packet.staged_lookup[frozen_turf])
			continue
		fail_reservation_pool_packet_member(packet, frozen_turf, "normalizing coordinate was missing from staged packet state", FALSE)

	for(var/z_key in valid_by_z)
		var/list/turf/valid_on_z = valid_by_z[z_key]
		LAZYINITLIST(unused_turfs[z_key])
		var/list/unused_on_z = unused_turfs[z_key]
		for(var/turf/published_turf as anything in valid_on_z)
			published_turf.turf_flags = UNUSED_RESERVATION_TURF
			reservation_turfs_normalizing -= published_turf
			quarantined_reservation_turfs -= published_turf
		unused_on_z += valid_on_z

	packet.finish(!length(packet.failures))
	return packet.result

/// Synchronously cancels an incomplete packet without deleting anything. Only exact registry ownership grants
/// authority to clear reservation flags; an actively used or re-bound coordinate is left untouched.
/datum/controller/subsystem/mapping/proc/abort_reservation_pool_packet(datum/reservation_pool_packet/packet, reason)
	SHOULD_NOT_SLEEP(TRUE)
	if(!packet || packet.complete)
		return FALSE
	var/list/owned_lookup = list()
	var/list/turf/owned_turfs = list()
	for(var/turf/reserving_turf as anything in packet.frozen_turfs)
		if(owned_lookup[reserving_turf] || reservation_turfs_normalizing[reserving_turf] != packet)
			continue
		owned_lookup[reserving_turf] = TRUE
		owned_turfs += reserving_turf
	withhold_reservation_turf_lookup_from_pool(owned_lookup)
	for(var/turf/reserving_turf as anything in owned_turfs)
		packet.record_failure(reserving_turf, reason)
		if(reservation_turfs_normalizing[reserving_turf] != packet)
			continue
		reservation_turfs_normalizing -= reserving_turf
		if(!used_turfs[reserving_turf])
			record_reservation_turf_quarantine(reserving_turf, reason)
	if(active_reservation_pool_packet == packet)
		active_reservation_pool_packet = null
	packet.active_turf = null
	lists_to_reserve -= packet
	packet.record_failure(null, reason)
	packet.finish(FALSE)
	if(!packet.awaited && !QDELING(packet))
		qdel(packet)
	return TRUE

/// Prepares a secure reservation union for guarded clearing without the ordinary pool packet registry. The complete
/// owner/identity graph is validated before mutation, then area membership and pending removals are canonicalized in
/// one pass per affected z rather than once per coordinate.
/datum/controller/subsystem/mapping/proc/prepare_reservation_turfs_for_guarded_clear(
	list/turf/frozen_turfs,
	datum/turf_reservation/expected_owner,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(!islist(frozen_turfs) || !length(frozen_turfs) || !expected_owner || QDELETED(expected_owner))
		return FALSE
	var/area/world_area = GLOB.areas_by_type[world.area]
	if(!world_area)
		return FALSE
	var/list/frozen_lookup = list()
	var/list/turfs_by_z = list()
	for(var/turf/reserving_turf as anything in frozen_turfs)
		if(!reserving_turf || frozen_lookup[reserving_turf] || used_turfs[reserving_turf] != expected_owner \
			|| reservation_turfs_normalizing[reserving_turf])
			return FALSE
		var/area/current_area = reserving_turf.loc
		if(!current_area || !islist(current_area.turfs_to_uncontain_by_zlevel) \
			|| (length(current_area.turfs_to_uncontain_by_zlevel) >= reserving_turf.z \
				&& !isnull(current_area.turfs_to_uncontain_by_zlevel[reserving_turf.z]) \
				&& !islist(current_area.turfs_to_uncontain_by_zlevel[reserving_turf.z])) \
			|| !islist(world_area.turfs_by_zlevel) || !islist(world_area.turfs_to_uncontain_by_zlevel) \
			|| (length(world_area.turfs_by_zlevel) >= reserving_turf.z \
				&& !isnull(world_area.turfs_by_zlevel[reserving_turf.z]) \
				&& !islist(world_area.turfs_by_zlevel[reserving_turf.z])) \
			|| (length(world_area.turfs_to_uncontain_by_zlevel) >= reserving_turf.z \
				&& !isnull(world_area.turfs_to_uncontain_by_zlevel[reserving_turf.z]) \
				&& !islist(world_area.turfs_to_uncontain_by_zlevel[reserving_turf.z])))
			return FALSE
		frozen_lookup[reserving_turf] = TRUE
		var/z_key = "[reserving_turf.z]"
		var/list/turf/on_z = turfs_by_z[z_key]
		if(!on_z)
			on_z = list()
			turfs_by_z[z_key] = on_z
		on_z += reserving_turf
	if(length(frozen_lookup) != length(frozen_turfs))
		return FALSE

	// Allocate every required area-index slot only after the entire ownership/area preflight succeeded.
	for(var/turf/reserving_turf as anything in frozen_turfs)
		var/area/prepared_area = reserving_turf.loc
		LISTASSERTLEN(prepared_area.turfs_to_uncontain_by_zlevel, reserving_turf.z, list())
		if(!islist(prepared_area.turfs_to_uncontain_by_zlevel[reserving_turf.z]))
			prepared_area.turfs_to_uncontain_by_zlevel[reserving_turf.z] = list()
		LISTASSERTLEN(world_area.turfs_by_zlevel, reserving_turf.z, list())
		if(!islist(world_area.turfs_by_zlevel[reserving_turf.z]))
			world_area.turfs_by_zlevel[reserving_turf.z] = list()
		LISTASSERTLEN(world_area.turfs_to_uncontain_by_zlevel, reserving_turf.z, list())
		if(!islist(world_area.turfs_to_uncontain_by_zlevel[reserving_turf.z]))
			world_area.turfs_to_uncontain_by_zlevel[reserving_turf.z] = list()
	withhold_reservation_turf_lookup_from_pool(frozen_lookup)
	for(var/turf/reserving_turf as anything in frozen_turfs)
		reserving_turf.turf_flags = RESERVATION_TURF
		reserving_turf.blocks_air = TRUE
		SSair.remove_from_active(reserving_turf)
		CALCULATE_ADJACENT_TURFS(reserving_turf, KILL_EXCITED)
		var/area/old_area = reserving_turf.loc
		if(!old_area)
			return FALSE
		if(old_area != world_area)
			reserving_turf.change_area(old_area, world_area)
	for(var/turf/reserving_turf as anything in frozen_turfs)
		if(used_turfs[reserving_turf] != expected_owner || reservation_turfs_normalizing[reserving_turf] \
			|| reserving_turf.loc != world_area || reserving_turf.turf_flags != RESERVATION_TURF \
			|| reserving_turf.blocks_air != TRUE)
			return FALSE

	for(var/z_key in turfs_by_z)
		var/z_level = text2num("[z_key]")
		var/list/turf/on_z = turfs_by_z[z_key]
		var/list/on_z_lookup = list()
		for(var/turf/reserving_turf as anything in on_z)
			on_z_lookup[reserving_turf] = TRUE
		LISTASSERTLEN(world_area.turfs_by_zlevel, z_level, list())
		var/list/world_index = world_area.turfs_by_zlevel[z_level]
		var/list/canonical_world_index = list()
		for(var/indexed_turf as anything in world_index)
			if(!on_z_lookup[indexed_turf])
				canonical_world_index += indexed_turf
		canonical_world_index += on_z
		world_index.Cut()
		world_index += canonical_world_index

		LISTASSERTLEN(world_area.turfs_to_uncontain_by_zlevel, z_level, list())
		var/list/world_pending_removals = world_area.turfs_to_uncontain_by_zlevel[z_level]
		var/list/kept_pending_removals = list()
		for(var/pending_turf as anything in world_pending_removals)
			if(!on_z_lookup[pending_turf])
				kept_pending_removals += pending_turf
		world_pending_removals.Cut()
		world_pending_removals += kept_pending_removals

	for(var/turf/reserving_turf as anything in frozen_turfs)
		if(used_turfs[reserving_turf] != expected_owner || reservation_turfs_normalizing[reserving_turf] \
			|| reserving_turf.loc != world_area || reserving_turf.turf_flags != RESERVATION_TURF \
			|| reserving_turf.blocks_air != TRUE)
			return FALSE
	return TRUE

/// Validates exact world-area membership once per affected z after every secure callback-capable clear has settled.
/datum/controller/subsystem/mapping/proc/reservation_turfs_have_exact_world_area_indices(
	list/turf/frozen_turfs,
	datum/turf_reservation/expected_owner,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(!islist(frozen_turfs) || !length(frozen_turfs) || !expected_owner || QDELETED(expected_owner))
		return FALSE
	var/area/world_area = GLOB.areas_by_type[world.area]
	if(!world_area)
		return FALSE
	var/list/frozen_lookup = list()
	var/list/turfs_by_z = list()
	for(var/turf/reserving_turf as anything in frozen_turfs)
		if(!reserving_turf || frozen_lookup[reserving_turf] || used_turfs[reserving_turf] != expected_owner \
			|| reserving_turf.loc != world_area)
			return FALSE
		frozen_lookup[reserving_turf] = TRUE
		var/z_key = "[reserving_turf.z]"
		var/list/on_z_lookup = turfs_by_z[z_key]
		if(!on_z_lookup)
			on_z_lookup = list()
			turfs_by_z[z_key] = on_z_lookup
		on_z_lookup[reserving_turf] = TRUE
	if(length(frozen_lookup) != length(frozen_turfs))
		return FALSE

	var/list/index_counts = list()
	var/list/pending_counts = list()
	for(var/z_key in turfs_by_z)
		var/z_level = text2num("[z_key]")
		var/list/on_z_lookup = turfs_by_z[z_key]
		var/list/world_index = world_area.turfs_by_zlevel[z_level]
		if(!islist(world_index))
			return FALSE
		for(var/indexed_turf as anything in world_index)
			if(on_z_lookup[indexed_turf])
				index_counts[indexed_turf] = (index_counts[indexed_turf] || 0) + 1
		var/list/world_pending_removals = world_area.turfs_to_uncontain_by_zlevel[z_level]
		if(!islist(world_pending_removals))
			return FALSE
		for(var/pending_turf as anything in world_pending_removals)
			if(on_z_lookup[pending_turf])
				pending_counts[pending_turf] = (pending_counts[pending_turf] || 0) + 1
	for(var/turf/reserving_turf as anything in frozen_turfs)
		if((index_counts[reserving_turf] || 0) != 1 || pending_counts[reserving_turf])
			return FALSE
	return TRUE

/// Clears one coordinate to canonical reservation-space state. Ordinary publication is serialized through a full
/// packet; publish_as_unused=FALSE remains the separate secure-release primitive whose owner publishes its union.
/datum/controller/subsystem/mapping/proc/normalize_reservation_turf(
	turf/reserving_turf,
	datum/turf_empty_guard/clear_guard,
	publish_as_unused = TRUE,
	list/pool_unused_turfs,
	list/world_contents,
	list/world_turf_contents_by_z,
)
	if(!reserving_turf)
		return FALSE
	if(publish_as_unused)
		return reserve_turfs(list(reserving_turf), await = TRUE) == TRUE
	if(!clear_guard)
		return FALSE

	var/original_used_owner = used_turfs[reserving_turf]
	var/area/world_area = GLOB.areas_by_type[world.area]
	if(!original_used_owner || !world_area || reserving_turf.loc != world_area \
		|| reservation_turfs_normalizing[reserving_turf] \
		|| reserving_turf.turf_flags != RESERVATION_TURF || reserving_turf.blocks_air != TRUE)
		return FALSE
	var/turf/cleared_turf = reserving_turf.empty(
		RESERVED_TURF_TYPE,
		RESERVED_TURF_TYPE,
		null,
		TRUE,
		clear_guard,
	)
	if(clear_guard && !cleared_turf)
		return FALSE
	if(cleared_turf)
		reserving_turf = cleared_turf
	if(clear_guard && !reservation_pool_turf_contents_are_canonical(reserving_turf))
		return FALSE
	return original_used_owner && used_turfs[reserving_turf] == original_used_owner \
		&& !reservation_turfs_normalizing[reserving_turf] \
		&& reservation_turf_matches_canonical_physics( \
			reserving_turf, \
			/turf/open/space, \
			RESERVED_TURF_TYPE, \
			world_area, \
			RESERVATION_TURF, \
			TRUE, \
		)

/datum/controller/subsystem/mapping/proc/calculate_default_z_level_gravities()
	for(var/z_level in 1 to length(z_list))
		calculate_z_level_gravity(z_level)

/datum/controller/subsystem/mapping/proc/generate_z_level_linkages()
	for(var/z_level in 1 to length(z_list))
		generate_linkages_for_z_level(z_level)

/datum/controller/subsystem/mapping/proc/generate_linkages_for_z_level(z_level)
	if(!isnum(z_level) || z_level <= 0)
		return FALSE

	if(multiz_levels.len < z_level)
		multiz_levels.len = z_level

	var/z_above = level_trait(z_level, ZTRAIT_UP)
	var/z_below = level_trait(z_level, ZTRAIT_DOWN)
	if(!(z_above == TRUE || z_above == FALSE || z_above == null) || !(z_below == TRUE || z_below == FALSE || z_below == null))
		stack_trace("Warning, numeric mapping offsets are deprecated. Instead, mark z level connections by setting UP/DOWN to true if the connection is allowed")
	multiz_levels[z_level] = new /list(LARGEST_Z_LEVEL_INDEX)
	multiz_levels[z_level][Z_LEVEL_UP] = !!z_above
	multiz_levels[z_level][Z_LEVEL_DOWN] = !!z_below

/datum/controller/subsystem/mapping/proc/calculate_z_level_gravity(z_level_number)
	if(!isnum(z_level_number) || z_level_number < 1)
		return FALSE

	var/max_gravity = 0

	for(var/obj/machinery/gravity_generator/main/grav_gen as anything in GLOB.gravity_generators["[z_level_number]"])
		max_gravity = max(grav_gen.setting, max_gravity)

	max_gravity = max_gravity || level_trait(z_level_number, ZTRAIT_GRAVITY) || 0//just to make sure no nulls
	gravity_by_z_level[z_level_number] = max_gravity
	return max_gravity

/**
 * ##setup_ruins
 *
 * Sets up all of the ruins to be spawned
 */
/datum/controller/subsystem/mapping/proc/setup_ruins()
	// Generate mining ruins
	var/list/lava_ruins = levels_by_trait(ZTRAIT_LAVA_RUINS)
	if (lava_ruins.len)
		seedRuins(lava_ruins, CONFIG_GET(number/lavaland_budget), list(/area/lavaland/surface/outdoors/unexplored), themed_ruins[ZTRAIT_LAVA_RUINS], clear_below = TRUE, mineral_budget = 15, mineral_budget_update = OREGEN_PRESET_LAVALAND, ruins_type = ZTRAIT_LAVA_RUINS)

	var/list/ice_ruins = levels_by_trait(ZTRAIT_ICE_RUINS)
	if (ice_ruins.len)
		// needs to be whitelisted for underground too so place_below ruins work
		seedRuins(ice_ruins, CONFIG_GET(number/icemoon_budget), list(/area/icemoon/surface/outdoors/unexplored, /area/icemoon/underground/unexplored), themed_ruins[ZTRAIT_ICE_RUINS], clear_below = TRUE, mineral_budget = 4, mineral_budget_update = OREGEN_PRESET_TRIPLE_Z, ruins_type = ZTRAIT_ICE_RUINS)

	var/list/ice_ruins_underground = levels_by_trait(ZTRAIT_ICE_RUINS_UNDERGROUND)
	if (ice_ruins_underground.len)
		seedRuins(ice_ruins_underground, CONFIG_GET(number/icemoon_budget), list(/area/icemoon/underground/unexplored), themed_ruins[ZTRAIT_ICE_RUINS_UNDERGROUND], clear_below = TRUE, mineral_budget = 21, ruins_type = ZTRAIT_ICE_RUINS_UNDERGROUND)

	// Generate deep space ruins
	var/list/space_ruins = levels_by_trait(ZTRAIT_SPACE_RUINS)
	if (space_ruins.len)
		// Create a proportional budget by multiplying the amount of space ruin levels in the current map over the default amount
		var/proportional_budget = round(CONFIG_GET(number/space_budget) * (space_ruins.len / DEFAULT_SPACE_RUIN_LEVELS))
		seedRuins(space_ruins, proportional_budget, list(/area/space), themed_ruins[ZTRAIT_SPACE_RUINS], mineral_budget = 0, ruins_type = ZTRAIT_SPACE_RUINS)

///loads all of the ruins we previously reserved space for
/datum/controller/subsystem/mapping/proc/load_reserved_ruins()
	for(var/list/reservation in reserved_ruins)
		var/datum/map_template/ruin/reserved_ruin = reservation[1]
		var/turf/central_turf = reservation[2]
		var/clear_below = reservation[3]
		load_ruin_now(reserved_ruin, central_turf, clear_below)
	reserved_ruins.Cut()

/**
 * Immediately loads a single reserved ruin's map, and runs terrain generation for any
 * of the areas, since they get spawned AFTER normal terrain gen runs its pass
 */
/datum/controller/subsystem/mapping/proc/load_ruin_now(datum/map_template/ruin/reserved_ruin, turf/central_turf, clear_below)
	var/starting_area_count = GLOB.areas.len
	reserved_ruin.load_reserved(central_turf, clear_below)
	for(var/i in starting_area_count + 1 to GLOB.areas.len)
		var/area/ruin_area = GLOB.areas[i]
		ruin_area.RunTerrainGeneration()

/// Sets up rivers, and things that behave like rivers. So lava/plasma rivers, and chasms
/// It is important that this happens AFTER generating mineral walls and such, since we rely on them for river logic
/datum/controller/subsystem/mapping/proc/setup_rivers()
	// Generate mining ruins
	var/list/lava_ruins = levels_by_trait(ZTRAIT_LAVA_RUINS)
	for (var/lava_z in lava_ruins)
		spawn_rivers(lava_z, 3, /turf/open/lava/smooth/lava_land_surface, /area/lavaland/surface/outdoors/unexplored) // +1 from the mapped in waypoint

	var/list/ice_ruins = levels_by_trait(ZTRAIT_ICE_RUINS)
	for (var/ice_z in ice_ruins)
		spawn_rivers(ice_z, 6, /turf/open/lava/plasma/ice_moon, /area/icemoon/surface/outdoors/unexplored/rivers)

	var/list/ice_ruins_underground = levels_by_trait(ZTRAIT_ICE_RUINS_UNDERGROUND)
	for (var/ice_z in ice_ruins_underground)
		spawn_rivers(ice_z, 4, level_trait(ice_z, ZTRAIT_BASETURF), /area/icemoon/underground/unexplored/rivers)

/datum/controller/subsystem/mapping/proc/wipe_reservations(wipe_safety_delay = 100)
	if(clearing_reserved_turfs || !initialized) //in either case this is just not needed.
		return FALSE
	clearing_reserved_turfs = TRUE
	SSshuttle.transit_requesters.Cut()
	message_admins("Clearing dynamic reservation space.")
	var/list/obj/docking_port/mobile/in_transit = list()
	for(var/i in SSshuttle.transit_docking_ports)
		var/obj/docking_port/stationary/transit/T = i
		if(!istype(T))
			continue
		in_transit[T] = T.get_docked()
	var/go_ahead = world.time + wipe_safety_delay
	if(in_transit.len)
		message_admins("Shuttles in transit detected. Attempting to fast travel. Timeout is [wipe_safety_delay/10] seconds.")
	var/list/cleared = list()
	for(var/i in in_transit)
		INVOKE_ASYNC(src, PROC_REF(safety_clear_transit_dock), i, in_transit[i], cleared)
	UNTIL((go_ahead < world.time) || (cleared.len == in_transit.len))
	var/wipe_succeeded = do_wipe_turf_reservations()
	clearing_reserved_turfs = FALSE
	return wipe_succeeded

/datum/controller/subsystem/mapping/proc/safety_clear_transit_dock(obj/docking_port/stationary/transit/T, obj/docking_port/mobile/M, list/returning)
	M.setTimer(0)
	var/error = M.initiate_docking(M.destination, M.preferred_direction)
	if(!error)
		returning += M
		qdel(T, TRUE)

/datum/controller/subsystem/mapping/proc/get_reservation_from_turf(turf/T)
	RETURN_TYPE(/datum/turf_reservation)
	return used_turfs[T]

/* Nuke threats, for making the blue tiles on the station go RED
Used by the AI doomsday and the self-destruct nuke.
*/

/datum/controller/subsystem/mapping/proc/add_nuke_threat(datum/nuke)
	nuke_threats[nuke] = TRUE
	check_nuke_threats()

/datum/controller/subsystem/mapping/proc/remove_nuke_threat(datum/nuke)
	nuke_threats -= nuke
	check_nuke_threats()

/datum/controller/subsystem/mapping/proc/check_nuke_threats()
	for(var/datum/d in nuke_threats)
		if(!istype(d) || QDELETED(d))
			nuke_threats -= d

	for(var/N in nuke_tiles)
		var/turf/open/floor/circuit/C = N
		C.update_appearance()

/datum/controller/subsystem/mapping/proc/determine_fake_sale()
	if(length(SSmapping.levels_by_all_traits(list(ZTRAIT_STATION, ZTRAIT_NOPARALLAX))))
		GLOB.arcade_prize_pool += /obj/item/stack/tile/fakeice/loaded
	else
		GLOB.arcade_prize_pool += /obj/item/stack/tile/fakespace/loaded


/datum/controller/subsystem/mapping/Recover()
	ss_flags |= SS_NO_INIT
	initialized = SSmapping.initialized
	map_templates = SSmapping.map_templates
	ruins_templates = SSmapping.ruins_templates

	for (var/theme in SSmapping.themed_ruins)
		themed_ruins[theme] = SSmapping.themed_ruins[theme]

	shuttle_templates = SSmapping.shuttle_templates
	shelter_templates = SSmapping.shelter_templates
	unused_turfs = SSmapping.unused_turfs
	turf_reservations = SSmapping.turf_reservations
	used_turfs = SSmapping.used_turfs
	quarantined_reservation_turfs = SSmapping.quarantined_reservation_turfs
	LAZYINITLIST(quarantined_reservation_turfs)
	lists_to_reserve = SSmapping.lists_to_reserve
	reservation_turfs_normalizing = SSmapping.reservation_turfs_normalizing
	LAZYINITLIST(reservation_turfs_normalizing)
	active_reservation_pool_packet = SSmapping.active_reservation_pool_packet
	recover_reservation_pool_state(SSmapping)
	holodeck_templates = SSmapping.holodeck_templates
	areas_in_z = SSmapping.areas_in_z

	current_map = SSmapping.current_map
	clearing_reserved_turfs = SSmapping.clearing_reserved_turfs

	z_list = SSmapping.z_list
	multiz_levels = SSmapping.multiz_levels
	loaded_lazy_templates = SSmapping.loaded_lazy_templates

/// Rebinds coherent queued packets to a replacement mapping subsystem. A packet which was inside a yielding clear,
/// or whose registry no longer exactly matches pending/staged state, is cancelled fail-closed instead of replayed.
/datum/controller/subsystem/mapping/proc/recover_reservation_pool_state(datum/controller/subsystem/mapping/old_mapping)
	SHOULD_NOT_SLEEP(TRUE)
	if(!old_mapping)
		return FALSE
	if(!islist(old_mapping.unused_turfs) || !islist(old_mapping.used_turfs) \
		|| !islist(old_mapping.lists_to_reserve) || !islist(old_mapping.reservation_turfs_normalizing) \
		|| !islist(unused_turfs) || !islist(used_turfs) || !islist(lists_to_reserve) \
		|| !islist(reservation_turfs_normalizing))
		// With no trustworthy packet/registry graph there is no identity-safe repair. Dropping the new controller's
		// allocator index prevents any possibly in-flight coordinate from being selected after recovery.
		unused_turfs = list()
		lists_to_reserve = list()
		reservation_turfs_normalizing = list()
		active_reservation_pool_packet = null
		log_runtime("Mapping recovery disabled the reservation pool because its normalization state was malformed.")
		return FALSE
	var/list/queued_packet_lookup = list()
	var/list/datum/reservation_pool_packet/packets_to_abort = list()
	for(var/queued_entry as anything in lists_to_reserve)
		if(!istype(queued_entry, /datum/reservation_pool_packet))
			// Historical list packets are frozen by fire() before their first mutation.
			continue
		var/datum/reservation_pool_packet/packet = queued_entry
		queued_packet_lookup[packet] = TRUE
		packet.controller = src
		if(packet.complete)
			continue
		if(packet == active_reservation_pool_packet || packet.active_turf \
			|| !reservation_pool_packet_registry_is_exact(packet))
			packets_to_abort += packet
	if(active_reservation_pool_packet && !queued_packet_lookup[active_reservation_pool_packet])
		active_reservation_pool_packet.controller = src
		packets_to_abort |= active_reservation_pool_packet

	// Registry owners absent from the queue have no resumable transaction. Packet owners can run the same exact
	// cancellation path; malformed owners are withheld and quarantined directly without touching active claims.
	var/list/orphan_lookup = list()
	var/list/turf/orphan_turfs = list()
	var/list/orphan_owners = list()
	for(var/turf/normalizing_turf as anything in reservation_turfs_normalizing)
		var/owner = reservation_turfs_normalizing[normalizing_turf]
		if(queued_packet_lookup[owner])
			continue
		if(istype(owner, /datum/reservation_pool_packet))
			var/datum/reservation_pool_packet/orphan_packet = owner
			orphan_packet.controller = src
			packets_to_abort |= orphan_packet
			continue
		orphan_lookup[normalizing_turf] = TRUE
		orphan_owners[normalizing_turf] = owner
		orphan_turfs += normalizing_turf
	withhold_reservation_turf_lookup_from_pool(orphan_lookup)
	for(var/turf/orphan_turf as anything in orphan_turfs)
		if(reservation_turfs_normalizing[orphan_turf] != orphan_owners[orphan_turf])
			continue
		reservation_turfs_normalizing -= orphan_turf
		if(!used_turfs[orphan_turf])
			record_reservation_turf_quarantine(orphan_turf, "normalization registry owner was not recoverable")

	active_reservation_pool_packet = null
	for(var/datum/reservation_pool_packet/packet as anything in packets_to_abort)
		abort_reservation_pool_packet(packet, "reservation pool packet could not be safely resumed after controller recovery")
	return TRUE

/datum/controller/subsystem/mapping/proc/reservation_pool_packet_registry_is_exact(datum/reservation_pool_packet/packet)
	SHOULD_NOT_SLEEP(TRUE)
	if(!packet || QDELETED(packet) || packet.complete)
		return FALSE
	var/list/expected_lookup = list()
	for(var/turf/pending_turf as anything in packet.pending_turfs)
		if(expected_lookup[pending_turf] || reservation_turfs_normalizing[pending_turf] != packet || used_turfs[pending_turf])
			return FALSE
		expected_lookup[pending_turf] = TRUE
	for(var/turf/staged_turf as anything in packet.staged_turfs)
		if(expected_lookup[staged_turf] || !packet.staged_lookup[staged_turf] \
			|| reservation_turfs_normalizing[staged_turf] != packet || used_turfs[staged_turf])
			return FALSE
		expected_lookup[staged_turf] = TRUE
	for(var/turf/normalizing_turf as anything in reservation_turfs_normalizing)
		if(reservation_turfs_normalizing[normalizing_turf] == packet && !expected_lookup[normalizing_turf])
			return FALSE
	if(!packet.prepared)
		return !length(expected_lookup) && !length(packet.staged_lookup)
	return length(expected_lookup) == length(packet.pending_turfs) + length(packet.staged_turfs)

#define INIT_ANNOUNCE(X) to_chat(world, span_boldannounce("[X]"), MESSAGE_TYPE_DEBUG); log_world(X)
/datum/controller/subsystem/mapping/proc/LoadGroup(list/errorList, name, path, files, list/traits, list/default_traits, silent = FALSE, height_autosetup = TRUE)
	. = list()
	var/start_time = REALTIMEOFDAY

	if (!islist(files))  // handle single-level maps
		files = list(files)

	// check that the total z count of all maps matches the list of traits
	var/total_z = 0
	var/list/parsed_maps = list()
	for (var/file in files)
		var/full_path = "_maps/[path]/[file]"
		var/datum/parsed_map/pm = new(file(full_path))
		var/bounds = pm?.bounds
		if (!bounds)
			errorList |= full_path
			continue
		parsed_maps[pm] = total_z  // save the start Z of this file
		total_z += bounds[MAP_MAXZ] - bounds[MAP_MINZ] + 1

	if (!length(traits))  // null or empty - default
		for (var/i in 1 to total_z)
			traits += list(default_traits.Copy())
	else if (total_z != traits.len)  // mismatch
		INIT_ANNOUNCE("WARNING: [traits.len] trait sets specified for [total_z] z-levels in [path]!")
		if (total_z < traits.len)  // ignore extra traits
			traits.Cut(total_z + 1)
		while (total_z > traits.len)  // fall back to defaults on extra levels
			traits += list(default_traits.Copy())

	if(total_z > 1 && height_autosetup) // it's a multi z map, and we haven't opted out of trait autosetup
		for(var/z in 1 to total_z)
			if(z == 1) // bottom z-level
				traits[z]["Up"] = TRUE
			else if(z == total_z) // top z-level
				traits[z]["Down"] = TRUE
			else
				traits[z]["Down"] = TRUE
				traits[z]["Up"] = TRUE

	// preload the relevant space_level datums
	var/start_z = world.maxz + 1
	var/i = 0
	for (var/level in traits)
		add_new_zlevel("[name][i ? " [i + 1]" : ""]", level, contain_turfs = FALSE)
		++i

	SSautomapper.preload_templates_from_toml(files) // NOVA EDIT ADDITION - We need to load our templates AFTER the Z level exists, otherwise, there is no z level to preload.
	var/turf_blacklist = SSautomapper.get_turf_blacklists(files) // NOVA EDIT ADDITION - We use blacklisted turfs to carve out places for our templates.
	// load the maps
	for (var/P in parsed_maps)
		var/datum/parsed_map/pm = P
		pm.turf_blacklist = turf_blacklist // NOVA EDIT ADDITION - apply blacklist
		var/bounds = pm.bounds
		var/x_offset = bounds ? round(world.maxx / 2 - bounds[MAP_MAXX] / 2) + 1 : 1
		var/y_offset = bounds ? round(world.maxy / 2 - bounds[MAP_MAXY] / 2) + 1 : 1
		if (!pm.load(x_offset, y_offset, start_z + parsed_maps[P], no_changeturf = TRUE, new_z = TRUE))
			errorList |= pm.original_path
	// NOVA EDIT ADDITION BEGIN - We need to load our templates from cache after our space has been carved out.
	if(!LAZYLEN(errorList))
		SSautomapper.load_templates_from_cache(files)
	// NOVA EDIT ADDITION END
	if(!silent)
		add_startup_message("Loaded [name] in [(REALTIMEOFDAY - start_time)/10]s!") // NOVA EDIT CHANGE - ORIGINAL: INIT_ANNOUNCE("Loaded [name] in [(REALTIMEOFDAY - start_time)/10]s!")
	return parsed_maps

/datum/controller/subsystem/mapping/proc/loadWorld()
	//if any of these fail, something has gone horribly, HORRIBLY, wrong
	var/list/FailedZs = list()

	// ensure we have space_level datums for compiled-in maps
	InitializeDefaultZLevels()

	// load the station
	station_start = world.maxz + 1
	add_startup_message("Loading [current_map.map_name]...") // NOVA EDIT CHANGE - ORIGINAL: INIT_ANNOUNCE("Loading [current_map.map_name]...")
	LoadGroup(FailedZs, "Station", current_map.map_path, current_map.map_file, current_map.traits, ZTRAITS_STATION, height_autosetup = current_map.height_autosetup)

	if(SSdbcore.Connect())
		var/datum/db_query/query_round_map_name = SSdbcore.NewQuery({"
			UPDATE [format_table_name("round")] SET map_name = :map_name WHERE id = :round_id
		"}, list("map_name" = current_map.map_name, "round_id" = GLOB.round_id))
		query_round_map_name.Execute()
		qdel(query_round_map_name)

#ifndef SKIP_LAVALAND

	if(current_map.minetype == MINETYPE_LAVALAND)
		LoadGroup(FailedZs, "Lavaland", "map_files/Mining", "Lavaland.dmm", default_traits = ZTRAITS_LAVALAND)
	else if (!isnull(current_map.minetype) && current_map.minetype != MINETYPE_NONE && current_map.minetype != MINETYPE_ICE)
		INIT_ANNOUNCE("WARNING: An unknown minetype '[current_map.minetype]' was set! This is being ignored! Update the maploader code!")
#endif

	if(LAZYLEN(FailedZs)) //but seriously, unless the server's filesystem is messed up this will never happen
		var/msg = "RED ALERT! The following map files failed to load: [FailedZs[1]]"
		if(FailedZs.len > 1)
			for(var/I in 2 to FailedZs.len)
				msg += ", [FailedZs[I]]"
		msg += ". Yell at your server host!"
		INIT_ANNOUNCE(msg)
#undef INIT_ANNOUNCE

	// Custom maps are removed after station loading so the map files does not persist for no reason.
	if(current_map.map_path == CUSTOM_MAP_PATH)
		fdel("_maps/custom/[current_map.map_file]")

/**
 * Global list of AREA TYPES that are associated with the station.
 *
 * This tracks the types of all areas in existence that are a UNIQUE_AREA and are on the station Z.
 *
 * This does not track the area instances themselves - See [GLOB.areas] for that.
 */
GLOBAL_LIST_EMPTY(the_station_areas)

/// Generates the global station area list, filling it with typepaths of unique areas found on the station Z.
/datum/controller/subsystem/mapping/proc/generate_station_area_list()
	for(var/area/station/station_area in GLOB.areas)
		if (!(station_area.area_flags_mapping & UNIQUE_AREA))
			continue
		if (is_station_level(station_area.z))
			GLOB.the_station_areas += station_area.type

	if(!GLOB.the_station_areas.len)
		log_world("ERROR: Station areas list failed to generate!")

/// Generate the turfs of the area
/datum/controller/subsystem/mapping/proc/run_map_terrain_generation()
	for(var/area/A as anything in GLOB.areas)
		A.RunTerrainGeneration()

/// Populate the turfs of the area
/datum/controller/subsystem/mapping/proc/run_map_terrain_population()
	for(var/area/A as anything in GLOB.areas)
		A.RunTerrainPopulation()

/datum/controller/subsystem/mapping/proc/preloadTemplates(path = "_maps/templates/") //see master controller setup
	var/list/filelist = flist(path)
	for(var/map in filelist)
		var/datum/map_template/T = new(path = "[path][map]", rename = "[map]")
		map_templates[T.name] = T

	preloadRuinTemplates()
	preloadShuttleTemplates()
	preloadShelterTemplates()
	preloadHolodeckTemplates()

/datum/controller/subsystem/mapping/proc/preloadRuinTemplates()
	// Still supporting bans by filename
	var/list/banned = generateMapList("spaceruinblacklist.txt")
	if(current_map.minetype == MINETYPE_LAVALAND)
		banned += generateMapList("lavaruinblacklist.txt")
	else if(current_map.blacklist_file)
		banned += generateMapList(current_map.blacklist_file)

	for(var/item in sort_list(subtypesof(/datum/map_template/ruin), GLOBAL_PROC_REF(cmp_ruincost_priority)))
		var/datum/map_template/ruin/ruin_type = item
		// screen out the abstract subtypes
		if(!initial(ruin_type.id))
			continue
		var/datum/map_template/ruin/R = new ruin_type()

		if(banned.Find(R.mappath))
			continue

		map_templates[R.name] = R
		ruins_templates[R.name] = R

		if (!(R.ruin_type in themed_ruins))
			themed_ruins[R.ruin_type] = list()
		themed_ruins[R.ruin_type][R.name] = R

/datum/controller/subsystem/mapping/proc/preloadShuttleTemplates()
	var/list/unbuyable = generateMapList("unbuyableshuttles.txt")

	for(var/item in subtypesof(/datum/map_template/shuttle))
		var/datum/map_template/shuttle/shuttle_type = item
		if(!(initial(shuttle_type.suffix)))
			continue

		var/datum/map_template/shuttle/S = new shuttle_type()
		if(unbuyable.Find(S.mappath))
			S.who_can_purchase = null

		shuttle_templates[S.shuttle_id] = S
		map_templates[S.shuttle_id] = S

/datum/controller/subsystem/mapping/proc/preloadShelterTemplates()
	for(var/item in subtypesof(/datum/map_template/shelter))
		var/datum/map_template/shelter/shelter_type = item
		if(!(initial(shelter_type.mappath)))
			continue
		var/datum/map_template/shelter/S = new shelter_type()

		shelter_templates[S.shelter_id] = S
		map_templates[S.shelter_id] = S

/datum/controller/subsystem/mapping/proc/preloadHolodeckTemplates()
	for(var/item in subtypesof(/datum/map_template/holodeck))
		var/datum/map_template/holodeck/holodeck_type = item
		if(!(initial(holodeck_type.mappath)))
			continue
		var/datum/map_template/holodeck/holo_template = new holodeck_type()

		holodeck_templates[holo_template.template_id] = holo_template

ADMIN_VERB(load_away_mission, R_FUN, "Load Away Mission", "Load a specific away mission for the station.", ADMIN_CATEGORY_EVENTS)
	if(!GLOB.the_gateway)
		if(tgui_alert(user, "There's no home gateway on the station. You sure you want to continue ?", "Uh oh", list("Yes", "No")) != "Yes")
			return

	var/list/possible_options = GLOB.potentialRandomZlevels + "Custom"
	var/away_name
	var/datum/space_level/away_level
	var/secret = FALSE
	if(tgui_alert(user, "Do you want your mission secret? (This will prevent ghosts from looking at your map in any way other than through a living player's eyes.)", "Are you $$$ekret?", list("Yes", "No")) == "Yes")
		secret = TRUE
	var/answer = input(user, "What kind?","Away") as null|anything in possible_options
	switch(answer)
		if("Custom")
			var/mapfile = input(user, "Pick file:", "File") as null|file
			if(!mapfile)
				return
			away_name = "[mapfile] custom"
			to_chat(user, span_notice("Loading [away_name]..."), MESSAGE_TYPE_DEBUG)
			var/datum/map_template/template = new(mapfile, "Away Mission")
			away_level = template.load_new_z(secret)
		else
			if(answer in GLOB.potentialRandomZlevels)
				away_name = answer
				to_chat(user, span_notice("Loading [away_name]..."), MESSAGE_TYPE_DEBUG)
				var/datum/map_template/template = new(away_name, "Away Mission")
				away_level = template.load_new_z(secret)
			else
				return

	message_admins("Admin [key_name_admin(user)] has loaded [away_name] away mission.")
	log_admin("Admin [key_name(user)] has loaded [away_name] away mission.")
	if(!away_level)
		message_admins("Loading [away_name] failed!")
		return

/// Adds a new reservation z level. A bit of space that can be handed out on request
/// Of note, reservations default to transit turfs, to make their most common use, shuttles, faster
/datum/controller/subsystem/mapping/proc/add_reservation_zlevel(for_shuttles)
	num_of_res_levels++
	return add_new_zlevel("Transit/Reserved #[num_of_res_levels]", list(ZTRAIT_RESERVED = TRUE))

/// Requests a /datum/turf_reservation based on the given width, height, and z_size. You can specify a z_reservation to use a specific z level, or leave it null to use any z level.
/datum/controller/subsystem/mapping/proc/request_turf_block_reservation(
	width,
	height,
	z_size = 1,
	z_reservation = null,
	reservation_type = /datum/turf_reservation,
	turf_type_override = null,
)
	UNTIL((!z_reservation || reservation_ready["[z_reservation]"]) && !clearing_reserved_turfs)
	var/datum/turf_reservation/reserve = new reservation_type
	if(!isnull(turf_type_override))
		reserve.turf_type = turf_type_override
	if(!z_reservation)
		for(var/i in levels_by_trait(ZTRAIT_RESERVED))
			if(reserve.reserve(width, height, z_size, i))
				return reserve
			if(length(reserve.reserved_turfs) || length(reserve.cordon_turfs))
				// A secure allocator hit an unexpected post-publication physical failure. Its full claim and guard
				// remain registered for recovery; never retry another z-level with the same quarantined datum.
				return null
		//If we didn't return at this point, theres a good chance we ran out of room on the exisiting reserved z levels, so lets try a new one
		var/datum/space_level/newReserved = add_reservation_zlevel()
		initialize_reserved_level(newReserved.z_value)
		if(reserve.reserve(width, height, z_size, newReserved.z_value))
			return reserve
	else
		if(!level_trait(z_reservation, ZTRAIT_RESERVED))
			qdel(reserve)
			return
		else
			if(reserve.reserve(width, height, z_size, z_reservation))
				return reserve
			if(length(reserve.reserved_turfs) || length(reserve.cordon_turfs))
				return null
	QDEL_NULL(reserve)

///Sets up a z level as reserved
///This is not for wiping reserved levels, use wipe_reservations() for that.
///If this is called after SSatom init, it will call Initialize on all turfs on the passed z, as its name promises
/datum/controller/subsystem/mapping/proc/initialize_reserved_level(z)
	UNTIL(!clearing_reserved_turfs) //regardless, lets add a check just in case.
	clearing_reserved_turfs = TRUE //This operation will likely clear any existing reservations, so lets make sure nothing tries to make one while we're doing it.
	if(!level_trait(z,ZTRAIT_RESERVED))
		clearing_reserved_turfs = FALSE
		CRASH("Invalid z level prepared for reservations.")
	var/list/reserved_block = block(
		SHUTTLE_TRANSIT_BORDER, SHUTTLE_TRANSIT_BORDER, z,
		world.maxx - SHUTTLE_TRANSIT_BORDER, world.maxy - SHUTTLE_TRANSIT_BORDER, z
	)
	for(var/turf/T as anything in reserved_block)
		// No need to empty() these, because they just got created and are already /turf/open/space/basic.
		T.turf_flags = UNUSED_RESERVATION_TURF
		T.blocks_air = TRUE
		CHECK_TICK

	// Gotta create these suckers if we've not done so already
	if(SSatoms.initialized)
		SSatoms.InitializeAtoms(Z_TURFS(z))

	unused_turfs["[z]"] = reserved_block
	reservation_ready["[z]"] = TRUE
	clearing_reserved_turfs = FALSE

/// Schedules a frozen group of turfs to be handed back to the reservation system's control. Awaited callers wait on
/// this packet's explicit completion/result rather than inferring success from a destructively consumed input list.
/// The historical asynchronous form remains fire-and-forget.
/datum/controller/subsystem/mapping/proc/reserve_turfs(
	list/turfs,
	await = FALSE,
)
	var/datum/reservation_pool_packet/packet = new(src, turfs, await)
	lists_to_reserve += packet
	if(!await)
		return
	UNTIL(packet.complete || QDELETED(packet))
	var/succeeded = !QDELETED(packet) && packet.complete && packet.result == TRUE
	if(!QDELETED(packet))
		qdel(packet)
	return succeeded

//DO NOT CALL THIS PROC DIRECTLY, CALL wipe_reservations().
/datum/controller/subsystem/mapping/proc/do_wipe_turf_reservations()
	PRIVATE_PROC(TRUE)
	UNTIL(initialized) //This proc is for AFTER init, before init turf reservations won't even exist and using this will likely break things.
	for(var/datum/turf_reservation/reservation as anything in turf_reservations.Copy())
		if(QDELETED(reservation))
			continue
		if(!release_and_qdel_turf_reservation(reservation))
			log_runtime("Dynamic turf reservation wipe stopped because [reservation.type] refused its guarded release; its claim remains withheld for recovery.")
			return FALSE
	for(var/datum/turf_reservation/reservation as anything in turf_reservations)
		if(!QDELETED(reservation))
			return FALSE
	UNSETEMPTY(turf_reservations)
	var/list/clearing = list()
	var/list/clearing_lookup = list()
	for(var/l in unused_turfs) //unused_turfs is an assoc list by z = list(turfs)
		var/list/unused_on_z = unused_turfs[l]
		if(!islist(unused_on_z))
			continue
		clearing += unused_on_z
		for(var/turf/unused_turf as anything in unused_on_z)
			clearing_lookup[unused_turf] = TRUE
	for(var/turf/used_turf as anything in used_turfs)
		if(!clearing_lookup[used_turf])
			clearing += used_turf
			clearing_lookup[used_turf] = TRUE
	// A wipe is an explicit recovery attempt, not the ordinary worker's retry loop. Reprocess each quarantined
	// coordinate once; a persistent refusal remains quarantined and makes the awaited wipe return FALSE.
	for(var/turf/quarantined_turf as anything in quarantined_reservation_turfs)
		if(!clearing_lookup[quarantined_turf])
			clearing += quarantined_turf
			clearing_lookup[quarantined_turf] = TRUE
	unused_turfs.Cut()
	used_turfs.Cut()
	return reserve_turfs(clearing, await = TRUE)

///Initialize all biomes, assoc as type || instance
/datum/controller/subsystem/mapping/proc/initialize_biomes()
	for(var/biome_path in subtypesof(/datum/biome))
		var/datum/biome/biome_instance = new biome_path()
		biomes[biome_path] += biome_instance

/datum/controller/subsystem/mapping/proc/reg_in_areas_in_z(list/areas)
	for(var/B in areas)
		var/area/A = B
		A.reg_in_areas_in_z()

/datum/controller/subsystem/mapping/proc/get_isolated_ruin_z()
	if(!isolated_ruins_z)
		isolated_ruins_z = add_new_zlevel("Isolated Ruins/Reserved", list(ZTRAIT_RESERVED = TRUE, ZTRAIT_ISOLATED_RUINS = TRUE))
		initialize_reserved_level(isolated_ruins_z.z_value)
	return isolated_ruins_z.z_value

/// Takes a z level datum, and tells the mapping subsystem to manage it
/// Also handles things like plane offset generation, and other things that happen on a z level to z level basis
/datum/controller/subsystem/mapping/proc/manage_z_level(datum/space_level/new_z, filled_with_space, contain_turfs = TRUE)
	// First, add the z
	z_list += new_z

	// Then we build our lookup lists
	var/z_value = new_z.z_value
	// We are guarenteed that we'll always grow bottom up
	// Suck it jannies
	z_level_to_plane_offset.len += 1
	z_level_to_lowest_plane_offset.len += 1
	gravity_by_z_level.len += 1
	z_level_to_stack.len += 1
	// Bare minimum we have ourselves
	z_level_to_stack[z_value] = list(z_value)
	// 0's the default value, we'll update it later if required
	z_level_to_plane_offset[z_value] = 0
	z_level_to_lowest_plane_offset[z_value] = 0

	// Now we check if this plane is offset or not
	var/below_offset = new_z.traits[ZTRAIT_DOWN]
	if(below_offset)
		update_plane_tracking(new_z)

	if(contain_turfs)
		build_area_turfs(z_value, filled_with_space)

/datum/controller/subsystem/mapping/proc/build_area_turfs(z_level, space_guaranteed)
	// If we know this is filled with default tiles, we can use the default area
	// Faster
	if(space_guaranteed)
		var/area/global_area = GLOB.areas_by_type[world.area]
		LISTASSERTLEN(global_area.turfs_by_zlevel, z_level, list())
		global_area.turfs_by_zlevel[z_level] = Z_TURFS(z_level)
		return

	for(var/turf/to_contain as anything in Z_TURFS(z_level))
		var/area/our_area = to_contain.loc
		LISTASSERTLEN(our_area.turfs_by_zlevel, z_level, list())
		our_area.turfs_by_zlevel[z_level] += to_contain

/datum/controller/subsystem/mapping/proc/update_plane_tracking(datum/space_level/update_with)
	// We're essentially going to walk down the stack of connected z levels, and set their plane offset as we go
	var/plane_offset = 0
	var/datum/space_level/current_z = update_with
	var/list/datum/space_level/levels_checked = list()
	var/list/z_stack = list()
	while(TRUE)
		var/z_level = current_z.z_value
		z_stack += z_level
		z_level_to_plane_offset[z_level] = plane_offset
		levels_checked += current_z
		if(!current_z.traits[ZTRAIT_DOWN]) // If there's nothing below, stop looking
			break
		// Otherwise, down down down we go
		current_z = z_list[z_level - 1]
		plane_offset += 1

	/// Updates the lowest offset value
	for(var/datum/space_level/level_to_update in levels_checked)
		z_level_to_lowest_plane_offset[level_to_update.z_value] = plane_offset
		z_level_to_stack[level_to_update.z_value] = z_stack

	var/old_max = max_plane_offset
	max_plane_offset = max(max_plane_offset, plane_offset)
	if(max_plane_offset == old_max)
		return

	generate_offset_lists(old_max + 1, max_plane_offset)
	SEND_SIGNAL(src, COMSIG_PLANE_OFFSET_INCREASE, old_max, max_plane_offset)
	// Sanity check
	if(max_plane_offset > MAX_EXPECTED_Z_DEPTH)
		stack_trace("We've loaded a map deeper then the max expected z depth. Preferences won't cover visually disabling all of it!")

/// Takes an offset to generate misc lists to, and a base to start from
/// Use this to react globally to maintain parity with plane offsets
/datum/controller/subsystem/mapping/proc/generate_offset_lists(gen_from, new_offset)
	create_plane_offsets(gen_from, new_offset)
	for(var/offset in gen_from to new_offset)
		GLOB.starlight_objects += starlight_object(offset)
		GLOB.starlight_overlays += starlight_overlay(offset)

	for(var/datum/gas/gas_type as anything in GLOB.meta_gas_info[META_GAS_ID])
		if(initial(gas_type.moles_visible) != null)
			GLOB.meta_gas_info[META_GAS_OVERLAY][gas_type] += generate_gas_overlays(gen_from, new_offset, gas_type)

	// APHELION EDIT ADDITION START - CONDO_APARTMENTS - See modular_nova/modules/condo_apartments
	// Every area sized its lighting_effects to whatever max_plane_offset was when it first gained base lighting.
	// Nothing regrew them, so a z-stack added later left every read of lighting_effects[offset + 1] out of bounds.
	for(var/area/offset_area as anything in GLOB.areas)
		offset_area.grow_base_lighting_effects(gen_from - 1, new_offset)
	// APHELION EDIT ADDITION END

/datum/controller/subsystem/mapping/proc/create_plane_offsets(gen_from, new_offset)
	for(var/plane_offset in gen_from to new_offset)
		for(var/atom/movable/screen/plane_master/master_type as anything in subtypesof(/atom/movable/screen/plane_master) - /atom/movable/screen/plane_master/rendering_plate)
			var/plane_to_use = initial(master_type.plane)
			var/string_real = "[plane_to_use]"

			var/offset_plane = GET_NEW_PLANE(plane_to_use, plane_offset)
			var/string_plane = "[offset_plane]"

			if(initial(master_type.offsetting_flags) & BLOCKS_PLANE_OFFSETTING)
				plane_offset_blacklist[string_plane] = TRUE
				var/render_target = initial(master_type.render_target)
				if(!render_target)
					render_target = get_plane_master_render_base(initial(master_type.name))
				render_offset_blacklist[render_target] = TRUE
				if(plane_offset != 0)
					continue

			if(initial(master_type.critical) & PLANE_CRITICAL_DISPLAY)
				critical_planes[string_plane] = TRUE

			plane_offset_to_true[string_plane] = plane_to_use
			plane_to_offset[string_plane] = plane_offset

			if(!true_to_offset_planes[string_real])
				true_to_offset_planes[string_real] = list()

			true_to_offset_planes[string_real] |= offset_plane

/// Takes a turf or a z level, and returns a list of all the z levels that are connected to it
/datum/controller/subsystem/mapping/proc/get_connected_levels(turf/connected)
	var/z_level = connected
	if(isturf(z_level))
		z_level = connected.z
	return z_level_to_stack[z_level]

/datum/controller/subsystem/mapping/proc/lazy_load_template(template_key, force = FALSE)
	RETURN_TYPE(/datum/turf_reservation)

	UNTIL(initialized)
	var/static/lazy_loading = FALSE
	UNTIL(!lazy_loading)

	lazy_loading = TRUE
	. = _lazy_load_template(template_key, force)
	lazy_loading = FALSE
	return .

/datum/controller/subsystem/mapping/proc/_lazy_load_template(template_key, force = FALSE)
	PRIVATE_PROC(TRUE)

	if(LAZYACCESS(loaded_lazy_templates, template_key)  && !force)
		var/datum/lazy_template/template = GLOB.lazy_templates[template_key]
		return template.reservations[1]
	LAZYSET(loaded_lazy_templates, template_key, TRUE)

	var/datum/lazy_template/target = GLOB.lazy_templates[template_key]
	if(!target)
		CRASH("Attempted to lazy load a template key that does not exist: '[template_key]'")
	return target.lazy_load()

/// Returns true if the map we're playing on is on a planet
/datum/controller/subsystem/mapping/proc/is_planetary()
	return current_map.planetary

/// For debug purposes, will add every single away mission present in a given directory.
/// You can optionally pass in a string directory to load from instead of the default.
/datum/controller/subsystem/mapping/proc/load_all_away_missions(map_directory)
	if(!map_directory)
		map_directory = "_maps/RandomZLevels/"
	var/start_time = null // in case we're doing this at runtime, useful to know how much time we're spending loading all these away missions
	var/confirmation_alert_result = null
	var/new_wait = 0 // default to always zeroing out the wait time for away missions to be unlocked due to the unit-testery nature of this map

	if(IsAdminAdvancedProcCall())
		if(!check_rights(R_DEBUG))
			return
		var/confirmation_string = "This will load every single away mission in the [map_directory] directory. This might cause a bit of lag that can only be cleared on a world restart. Are you sure you want to do this?"
		confirmation_alert_result = tgui_alert(usr, confirmation_string, "DEBUG ONLY!!!", list("Yes", "Cancel"))
		if(confirmation_alert_result != "Yes")
			return

		var/current_wait_time = CONFIG_GET(number/gateway_delay)
		switch(tgui_alert(usr, "Do you want to zero out the cooldown for access to these maps? Currently [DisplayTimeText(current_wait_time)]", "OH FUCK!!!", list("Yes", "No", "Cancel")))
			if("No")
				new_wait = current_wait_time
			if("Cancel")
				return

	else
		start_time = REALTIMEOFDAY
		var/beginning_message = "Loading all away missions..."
		to_chat(world, span_boldannounce(beginning_message), MESSAGE_TYPE_DEBUG)
		log_world(beginning_message)
		log_mapping(beginning_message)

	var/list/all_away_missions = generate_map_list_from_directory(map_directory)
	var/number_of_away_missions = length(all_away_missions)
	for(var/entry in all_away_missions)
		load_new_z_level(entry, entry, secret = FALSE) // entry in both fields so we know if something failed to load since it'll log the full file name of what was loaded.

	for(var/datum/gateway_destination/away_datum in GLOB.gateway_destinations)
		away_datum.wait = new_wait
		log_mapping("Now loading [away_datum.name]...")

	validate_z_level_loading(all_away_missions)

	if(!isnull(start_time))
		var/tracked_time = (REALTIMEOFDAY - start_time) / 10
		var/finished_message = "Loaded [number_of_away_missions] away missions in [tracked_time] second[tracked_time == 1 ? "" : "s"]!"
		to_chat(world, span_boldannounce(finished_message), MESSAGE_TYPE_DEBUG)
		log_world(finished_message)
		log_mapping(finished_message)

	if(isnull(confirmation_alert_result))
		log_mapping("All away missions have been loaded. List of away missions paired to corresponding Z-Levels are as follows:")
		log_mapping(gather_z_level_information())
		return

	message_admins("[key_name_admin(usr)] has loaded every single away mission in the [map_directory] directory. [ADMIN_SEE_ZLEVEL_LAYOUT]")
	log_game("[key_name(usr)] has loaded every single away mission in the [map_directory] directory.")

/// Lightweight proc that just checks to make sure that all of the expected z-levels were loaded. Split out for clarity from load_all_away_missions()
/// Argument "checkable_levels" is just a list of the names (typically the filepaths) of the z-levels we were expected to load, which should correspond to the name on the space level datum.
/datum/controller/subsystem/mapping/proc/validate_z_level_loading(list/checkable_levels)
	for(var/z in 1 to max(world.maxz, length(z_list)))
		var/datum/space_level/level = z_list[z]
		if(isnull(level))
			continue

		var/level_name = level.name
		if(level_name in checkable_levels)
			checkable_levels -= level_name
			continue

	var/number_of_remaining_levels = length(checkable_levels)
	if(number_of_remaining_levels > 0)
		CRASH("The following [number_of_remaining_levels] away mission(s) were not loaded: [checkable_levels.Join("\n")]")

///Returns the map name, with an openlink action tied to it (if one exists) for the map.
/datum/map_config/proc/return_map_name(webmap_included)
	var/text
	if(feedback_link)
		text = "<a href='byond://?action=openLink&link=[url_encode(feedback_link)]'>[map_name]</a>"
	else
		text = map_name
	if(webmap_included && !isnull(SSmapping.current_map.mapping_url))
		text += " | <a href='byond://?action=openWebMap'>(Show Map)</a>"
	return text
