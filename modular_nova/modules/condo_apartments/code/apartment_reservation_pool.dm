// Apartment-owned reservation security and recovery. Central TG call sites only dispatch into this module.

/datum/controller/subsystem/mapping
	/// Assoc turf -> failure reason for coordinates withheld after pool normalization failed.
	var/list/turf/quarantined_reservation_turfs = list()
	/// Assoc turf -> exact packet currently authorized to normalize it.
	var/list/turf/reservation_turfs_normalizing = list()
	var/datum/reservation_pool_packet/active_reservation_pool_packet

/datum/controller/subsystem/mapping/proc/process_apartment_reservation_pool(resumed)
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

/datum/controller/subsystem/mapping/proc/queue_apartment_reservation_pool(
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

// Invoked only by the central private do_wipe_turf_reservations boundary.
/datum/controller/subsystem/mapping/proc/wipe_apartment_reservation_pool()
	PROTECTED_PROC(TRUE)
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

/datum/turf_empty_guard/reservation_pool_normalization/prepare_turf(turf/target_turf, list/deletion_targets, list/auxiliary_owners)
	for(var/atom/movable/deletion_target as anything in deletion_targets)
		if(isliving(deletion_target))
			return FALSE
	return TRUE

/datum/turf_empty_guard/reservation_pool_normalization/canonicalize_replacement_before_callbacks(turf/replacement)
	return canonicalize_reservation_turf_before_callbacks(replacement)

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
		if(!reservation_area_buckets_are_well_formed(old_area, reserving_turf.z) \
			|| !reservation_area_buckets_are_well_formed(world_area, reserving_turf.z))
			packet.record_failure(reserving_turf, "coordinate had malformed area buckets before normalization relocation")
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
	if(world_area && islist(world_area.turfs_by_zlevel) && islist(world_area.turfs_to_uncontain_by_zlevel))
		for(var/z_key in staged_by_z)
			var/z_level = text2num("[z_key]")
			var/list/turf/on_z = staged_by_z[z_key]
			var/list/on_z_lookup = list()
			for(var/turf/staged_turf as anything in on_z)
				on_z_lookup[staged_turf] = TRUE
			// APHELION EDIT ADDITION START - area queues are lazy; null means no pending removals, not malformed state.
			var/list/world_index = length(world_area.turfs_by_zlevel) >= z_level ? world_area.turfs_by_zlevel[z_level] : null
			var/list/world_pending_removals = length(world_area.turfs_to_uncontain_by_zlevel) >= z_level ? world_area.turfs_to_uncontain_by_zlevel[z_level] : null
			if(!islist(world_index) || (!isnull(world_pending_removals) && !islist(world_pending_removals)))
				noncanonical_area_z[z_key] = TRUE
				continue
			// APHELION EDIT ADDITION END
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
	// APHELION EDIT ADDITION START - retain exact old-area membership before change_area queues lazy removals.
	var/list/departures_by_area = list()
	// APHELION EDIT ADDITION END
	for(var/turf/reserving_turf as anything in frozen_turfs)
		if(!reserving_turf || frozen_lookup[reserving_turf] || used_turfs[reserving_turf] != expected_owner \
			|| reservation_turfs_normalizing[reserving_turf])
			return FALSE
		var/area/current_area = reserving_turf.loc
		if(!reservation_area_buckets_are_well_formed(current_area, reserving_turf.z) \
			|| !reservation_area_buckets_are_well_formed(world_area, reserving_turf.z))
			return FALSE
		frozen_lookup[reserving_turf] = TRUE
		var/z_key = "[reserving_turf.z]"
		var/list/turf/on_z = turfs_by_z[z_key]
		if(!on_z)
			on_z = list()
			turfs_by_z[z_key] = on_z
		on_z += reserving_turf
		// APHELION EDIT ADDITION START - collect only coordinates owned by this already-preflighted reservation.
		if(current_area != world_area)
			var/list/area_departures = departures_by_area[current_area]
			if(!area_departures)
				area_departures = list()
				departures_by_area[current_area] = area_departures
			var/list/departures_on_z = area_departures[z_key]
			if(!departures_on_z)
				departures_on_z = list()
				area_departures[z_key] = departures_on_z
			departures_on_z[reserving_turf] = TRUE
		// APHELION EDIT ADDITION END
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
	// APHELION EDIT ADDITION START - settle only our owned departures, not an unrelated area's pending work.
	for(var/area/departed_area as anything in departures_by_area)
		var/list/area_departures = departures_by_area[departed_area]
		for(var/z_key in area_departures)
			var/z_level = text2num("[z_key]")
			var/list/departures_on_z = area_departures[z_key]
			var/list/old_index = length(departed_area.turfs_by_zlevel) >= z_level ? departed_area.turfs_by_zlevel[z_level] : null
			var/list/old_pending = length(departed_area.turfs_to_uncontain_by_zlevel) >= z_level ? departed_area.turfs_to_uncontain_by_zlevel[z_level] : null
			if((!isnull(old_index) && !islist(old_index)) || (!isnull(old_pending) && !islist(old_pending)))
				return FALSE
			if(islist(old_index))
				var/list/kept_index = list()
				for(var/indexed_turf as anything in old_index)
					if(!departures_on_z[indexed_turf])
						kept_index += indexed_turf
				old_index.Cut()
				old_index += kept_index
			if(islist(old_pending))
				var/list/kept_pending = list()
				for(var/pending_turf as anything in old_pending)
					if(!departures_on_z[pending_turf])
						kept_pending += pending_turf
				old_pending.Cut()
				old_pending += kept_pending
	// APHELION EDIT ADDITION END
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
	if(!world_area || !islist(world_area.turfs_by_zlevel) || !islist(world_area.turfs_to_uncontain_by_zlevel))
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
		var/list/world_index = length(world_area.turfs_by_zlevel) >= z_level ? world_area.turfs_by_zlevel[z_level] : null
		if(!islist(world_index))
			return FALSE
		for(var/indexed_turf as anything in world_index)
			if(on_z_lookup[indexed_turf])
				index_counts[indexed_turf] = (index_counts[indexed_turf] || 0) + 1
		// APHELION EDIT ADDITION START - preserve exact index checks without requiring an allocated empty queue.
		var/list/world_pending_removals = length(world_area.turfs_to_uncontain_by_zlevel) >= z_level ? world_area.turfs_to_uncontain_by_zlevel[z_level] : null
		if(!isnull(world_pending_removals) && !islist(world_pending_removals))
			return FALSE
		// APHELION EDIT ADDITION END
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
		if(!istype(clear_guard, /datum/apartment_living_arrival_barrier))
			return FALSE
		var/datum/apartment_living_arrival_barrier/apartment_guard = clear_guard
		if(!apartment_guard.is_continuation_intact(TRUE) \
			|| !apartment_clear_has_only_owned_overlap_residue(reserving_turf, apartment_guard.guarded_turf_lookup))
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

/// Entry from the existing mapping Recover boundary, after its ordinary allocator fields have been transferred.
/datum/controller/subsystem/mapping/proc/recover_apartment_reservation_pool(datum/controller/subsystem/mapping/old_mapping)
	quarantined_reservation_turfs = old_mapping.quarantined_reservation_turfs
	LAZYINITLIST(quarantined_reservation_turfs)
	lists_to_reserve = old_mapping.lists_to_reserve
	reservation_turfs_normalizing = old_mapping.reservation_turfs_normalizing
	LAZYINITLIST(reservation_turfs_normalizing)
	active_reservation_pool_packet = old_mapping.active_reservation_pool_packet
	return recover_reservation_pool_state(old_mapping)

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
