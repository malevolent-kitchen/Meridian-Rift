/// unfortunate naming schema
/datum/turf_reservation/condo
	var/datum/map_template/condo/condo_template
	/// Coordinate-owned structural policy for this loaded apartment generation.
	var/datum/apartment_layout_policy/apartment_layout
	/// Components protecting template-created perimeter instances for this loaded generation.
	var/list/apartment_shell_components
	/// Mutation/fingerprint scheduler for this exact loaded generation.
	var/datum/apartment_save_state/apartment_save_state
	/// Fail-closed lifecycle state after an unexpected partial physical replacement.
	var/quarantined = FALSE
	var/quarantine_reason
	/// Server-created release authority retained only when an atomic physical clear fails.
	var/datum/turf_empty_guard/server_release_clear_guard
	/// The lost & found kiosk spawned at this reservation's landing turf, for owned apartments only. Null for
	/// ordinary shared-room-number condos.
	var/obj/structure/apartment_mailbox/mailbox

/datum/turf_reservation/condo/New()
	. = ..()
	RegisterSignal(src, COMSIG_PREQDELETED, PROC_REF(block_unsafe_direct_qdel))

/// Forced qdel does not honor QDEL_HINT_LETMELIVE. Refuse it before Destroy() while this datum still owns either
/// a physical claim or retained failure evidence; release_and_qdel_turf_reservation() reaches this only when empty.
/datum/turf_reservation/condo/proc/block_unsafe_direct_qdel(datum/source, force)
	SIGNAL_HANDLER
	if(!quarantined && !server_release_clear_guard && !release_in_progress && !secure_allocation_in_progress \
		&& !length(reserved_turfs) && !length(cordon_turfs))
		return
	if(release_in_progress)
		release_cancelled = TRUE
	secure_allocation_cancelled = TRUE
	quarantined = TRUE
	quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
	return TRUE

/datum/turf_reservation/condo/requires_server_release_clear_guard()
	return TRUE

/datum/turf_reservation/condo/create_release_clear_guard(list/turf/frozen_union)
	if(quarantined || server_release_clear_guard)
		return null
	var/datum/apartment_living_arrival_barrier/barrier = create_apartment_reservation_release_guard(frozen_union)
	if(!barrier?.is_intact(frozen_union, TRUE, TRUE))
		server_release_clear_guard = barrier
		return null
	return barrier

/datum/turf_reservation/condo/on_release_clear_failure(datum/turf_empty_guard/clear_guard, server_owned_guard)
	quarantined = TRUE
	quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
	if(server_owned_guard && clear_guard)
		server_release_clear_guard = clear_guard

/datum/turf_reservation/condo/create_allocation_clear_guard(list/layer_plans, list/turf/frozen_union)
	return create_apartment_reservation_release_guard(frozen_union)

/datum/turf_reservation/condo/on_allocation_clear_failure(datum/turf_empty_guard/clear_guard)
	quarantined = TRUE
	quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
	server_release_clear_guard = clear_guard

/datum/turf_reservation/condo/Destroy(force)
	// Destroy() is entered after qdel marks the datum as actively deleting. It must never yield into physical
	// replacement from that state: a callback which qdels the same reservation would otherwise recurse and crash.
	// An empty-but-quarantined claim can still own the only barrier/evidence for a post-publication failure.
	if(quarantined || server_release_clear_guard || release_in_progress || secure_allocation_in_progress \
		|| length(reserved_turfs) || length(cordon_turfs))
		quarantined = TRUE
		quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
		return QDEL_HINT_LETMELIVE
	QDEL_NULL(server_release_clear_guard)
	return ..()
