/// A named district (e.g. "Lower District") - a display/grouping wrapper around however many block instances
/// currently make it up. Districts have no shell/hallway map of their own - just a dedicated, reservation-enabled
/// z-level that block instances get placed onto as separate, spaced-apart buildings.
/datum/district
	var/district_id
	var/display_name
	var/list/block_instance_ids = list()
	/// The district's ground floor - z_values[1]. Every block instance is reserved directly on this z-level,
	/// never the shared "Transit/Reserved" pool.
	var/z_value
	/// Every z-level this district owns, ground floor first. One entry for a single-storey district; floor_count
	/// entries for a multi-storey one, contiguous and linked by ZTRAIT_UP/ZTRAIT_DOWN.
	var/list/z_values = list()
	/// The shared area covering this district's reservable region outside any block, created in setup_district_zlevels().
	var/area/misc/condo/field_area
	/// Running counters, maintained incrementally rather than derived by scanning slots, so ui_data() can read a
	/// district's vacancy summary without an O(units) scan on every poll.
	var/vacant_count = 0
	var/total_units = 0
	/// Whether this district's blocks are currently physically instantiated. Slot bookkeeping (ownership,
	/// unit_number, room_type) is entirely independent of this and stays valid regardless of its value.
	var/is_loaded = FALSE
	/// Reentrancy guard for ensure_district_loaded().
	var/is_loading = FALSE
	/// Reentrancy guard for unload_district_blocks() - lets a concurrent load request wait out an in-flight
	/// unload instead of returning early against a half-torn-down block.
	var/is_unloading = FALSE
	/// An unexpected failure after physical commit begins keeps every load/door route closed pending recovery.
	var/quarantined = FALSE
	var/quarantine_reason
	/// Exact server-owned ownership transaction currently operating in this district. Purchase claims hold it through
	/// entitlement success/failure; sales reuse the same mutex so load/unload/release cannot observe a half-sale.
	var/datum/district_claim_transition/claim_in_progress
	/// world.time this district was first observed empty since it was last occupied - null while occupied or
	/// already unloaded. Informational; pending_unload_timer_id drives the actual unload.
	var/empty_since
	/// TIMER_STOPPABLE handle for the scheduled unload, or null if none is currently pending.
	var/pending_unload_timer_id
	/// Linear cursor into this z-level's reservable region for the background sky pre-paint, and whether it finished.
	/// Painting the pool up front means every later reservation's own turf.empty() hits ChangeTurf()'s same-type
	/// fast path instead of converting 2500-odd turfs on the interactive path.
	var/pool_paint_cursor = 0
	var/pool_paint_done = FALSE

/// One physical copy of a /datum/map_template/district_block, reserved directly on its district's own dedicated
/// z-level.
/datum/district_block_instance
	var/block_instance_id
	var/district_id
	/// Player-facing building number, unique and permanent within its district. Unit numbers restart at 1 inside
	/// each building, so this is half of a unit's identity.
	var/building_number
	var/datum/map_template/district_block/block_template
	var/datum/turf_reservation/district_block/reservation
	/// The reservation's footprint extended across every floor of the district's z-stack. reservation.reserved_turfs
	/// only ever covers the ground floor, since only that floor is reserved.
	var/list/footprint_turfs
	/// slot_index (local to this block instance) -> /datum/district_slot
	var/list/slots = list()
	/// The footprint minus the region the block template stamps over anyway - what paint_block_sky() actually has to
	/// convert. Cached for the same reason footprint_turfs is: a block's geometry is fixed for the round.
	var/list/sky_paint_turfs
	/// How far run_block_sky_paint() has walked sky_paint_turfs for this block. Reset whenever the block is queued.
	var/sky_paint_cursor = 0
	/// Whether this block has initialized the turfs it reaches on the floors above the ground. One-shot: turfs stay
	/// initialized, and a block's footprint never moves.
	var/upper_floors_initialized = FALSE
	/// Whether register_block_instance() has already spread this block's own area across its whole padded
	/// reservation. One-shot: nothing ever moves those turfs back out (unload_block_instance() leaves the shell
	/// standing and never touches areas), so re-walking the footprint on every reload only repeats work already done.
	var/area_extended = FALSE
	/// Whether this block's template is currently stamped onto its reservation. Gates load/unload so a partially
	/// loaded district (pinned blocks up, the rest down) can't re-stamp a block that's already standing.
	var/is_loaded = FALSE
	/// TRUE for the duration of an in-flight load_block_instance(). Its template load yields, and a block is
	/// registered before it's stamped, so without this a player-triggered load can stamp a half-built block again.
	var/is_loading = FALSE
	/// Preloaded founding blocks are exempt from the empty-district unload - they stay built for the whole round,
	/// so entering them never pays a block rebuild.
	var/is_pinned = FALSE
	/// Protection components for this block template's own permanent doors/windows/atmos barriers.
	var/list/apartment_shell_components

/// One physical apartment unit inside a district_block_instance, permanently numbered within its district
/// regardless of which block it physically lives in. Created once and reused load after load, owner after owner.
/datum/district_slot
	/// This slot's position in its own block's front-door reading order. Always equal to unit_number.
	var/slot_index
	/// Player-facing, permanent, and local to this slot's own building - Unit 1 exists in every building.
	var/unit_number
	/// Which storey of its building this unit sits on, 1 being the ground floor. Captured at registration so the
	/// listing can show it while the district is unloaded and front_door is null.
	var/floor_number = 1
	var/datum/district_block_instance/block_instance
	/// This slot's front door - live reference, re-wired every time register_block_instance() runs, null while
	/// the district is unloaded. Everything else (placement, rotation, numbering) is solved relative to it.
	var/obj/machinery/door/airlock/district_slot/front_door
	/// Which way this slot's entrance faces - from the district_unit_rotation marker on the front door's tile
	/// (SOUTH when no marker is placed).
	var/entrance_dir = SOUTH
	/// Refreshed from the bounds map_template/load() returns on every load.
	var/turf/bottom_left
	/// Cached turf list for the current bottom_left/loaded_template footprint - kept in sync by
	/// refresh_slot_footprint_turfs() instead of resolve_apartment_bounds() reallocating it via block() on every
	/// call, since that proc sits in the hot path of every item arrival while the apartment is occupied.
	var/list/footprint_turfs
	/// The exact turf list the container-cap hooks are currently registered on, or null while this slot holds none.
	/// Snapshotted rather than re-derived, since a slot's footprint changes when its template does (owned unit ->
	/// vacant shell) and unregistering the new footprint would leak hooks on turfs the old one covered.
	var/list/cap_signal_turfs
	/// Coordinate-owned structural policy while this slot holds an owned interior.
	var/datum/apartment_layout_policy/apartment_layout
	/// Protection components for this slot template's own doors/windows/atmos barriers.
	var/list/apartment_shell_components
	/// Mutation/fingerprint scheduler for this exact loaded generation.
	var/datum/apartment_save_state/apartment_save_state
	var/owner_ckey
	var/owner_slot_index
	/// Denormalized, kept in sync with this slot's entry in its district's own registry file, so the Real Estate
	/// app can list occupied units by owner without opening every owner's own save.
	var/owner_display_name
	/// Which interior template this slot uses - captured from the front door's own room_type at registration time.
	var/room_type = "normal"
	/// Whether this slot's interior loads horizontally mirrored - from the presence of a district_unit_mirror
	/// marker on the front door's tile.
	var/mirrored = FALSE
	/// Whether the unit's doors currently require the owner's own identity to open. On the slot rather than the
	/// doors so it covers every door of the unit together and survives the doors being destroyed/recreated by a
	/// district unload/reload; persisted through the district ledger, cleared on sale.
	var/owner_locked = FALSE
	/// TRUE once a real (non-vacant) interior is loaded on this slot's footprint.
	var/is_loaded = FALSE
	/// TRUE for the duration of an in-flight ensure_slot_loaded() call only - guards against a second concurrent
	/// call duplicating everything the first load already placed.
	var/is_loading = FALSE
	/// Container-owned destructive lifecycle gate. Unlike the save-state flag, this survives until the end of a
	/// possibly-yielding owned-interior -> vacant-shell transition.
	var/unload_in_progress = FALSE
	/// Exact transaction capability owning unload_in_progress; stale releases may not clear a replacement owner.
	var/datum/weakref/unload_guard_owner_ref
	/// Fail-closed lifecycle state after an authenticated shell cannot be restored.
	var/quarantined = FALSE
	var/quarantine_reason
	var/datum/map_template/condo/loaded_template
	var/obj/structure/apartment_mailbox/mailbox

/// Server-owned authority for one district claim/top-up transaction. Ownership is deliberately not published until
/// the yielding top-up succeeds; after publication this exact token alone may complete entitlement or roll it back.
/datum/district_claim_transition
	var/datum/controller/subsystem/districts/owner_subsystem
	var/datum/district/district
	var/datum/district_block_instance/block_instance
	/// The exact freshly-spawned block this transition may tear back down while topping up an unloaded district.
	/// Null outside that narrow internal cleanup window; validated as an identity capability, never as a boolean.
	var/datum/district_block_instance/top_up_block_instance
	var/datum/district_slot/slot
	var/obj/structure/apartment_mailbox/mailbox
	var/owner_key
	var/owner_ckey
	var/owner_slot_index
	var/owner_display_name
	var/phase = APARTMENT_CLAIM_PHASE_TOP_UP
	var/published_vacant_count

/datum/district_claim_transition/New(
	datum/controller/subsystem/districts/owner_subsystem,
	datum/district/district,
	datum/district_slot/slot,
	owner_key,
	owner_ckey,
	owner_slot_index,
	owner_display_name,
)
	src.owner_subsystem = owner_subsystem
	src.district = district
	src.block_instance = slot?.block_instance
	src.slot = slot
	src.mailbox = slot?.mailbox
	src.owner_key = owner_key
	src.owner_ckey = owner_ckey
	src.owner_slot_index = owner_slot_index
	src.owner_display_name = owner_display_name

/datum/district_claim_transition/Destroy()
	owner_subsystem = null
	district = null
	block_instance = null
	top_up_block_instance = null
	slot = null
	mailbox = null
	return ..()

/// Prepared sale capability for one exact, already-owned district slot. It deliberately subclasses the purchase
/// transition so the existing district-wide and per-owner mutexes gate every ownership/load/unload path. Its distinct
/// phase prevents purchase completion or rollback from ever consuming it.
/datum/district_sale_transition
	parent_type = /datum/district_claim_transition
	phase = "sale_prepared"
	var/expected_district_id
	var/expected_block_instance_id
	var/expected_slot_index
	var/expected_owner_locked

/datum/district_sale_transition/New(
	datum/controller/subsystem/districts/owner_subsystem,
	datum/district/district,
	datum/district_slot/slot,
	owner_key,
	owner_ckey,
	owner_slot_index,
	owner_display_name,
)
	. = ..(owner_subsystem, district, slot, owner_key, owner_ckey, owner_slot_index, owner_display_name)
	expected_district_id = district?.district_id
	expected_block_instance_id = slot?.block_instance?.block_instance_id
	expected_slot_index = slot?.slot_index
	expected_owner_locked = slot?.owner_locked
	published_vacant_count = district?.vacant_count

/datum/district_sale_transition/Destroy()
	// Normal abort/commit clears both publications before qdel(). Losing a still-published capability is therefore an
	// exceptional fail-closed event: preserve the district/slot as quarantined recovery evidence before parent cleanup.
	if(owner_subsystem && !QDELETED(owner_subsystem) && district && !QDELETED(district) \
		&& (district.claim_in_progress == src || owner_subsystem.claim_transitions_by_owner[owner_key] == src))
		owner_subsystem.quarantine_district_sale_transition(src, APARTMENT_UNLOAD_FAILURE_AUTHORITY)
	return ..()

/// Mirrors /datum/turf_reservation/condo for district block instances, reserved on a district's own dedicated
/// z-level. turf_type is the district sky look, so a released turf reverts to open sky, not vacuum.
/datum/turf_reservation/district_block
	turf_type = /turf/open/district_sky
	/// The reservation is exactly the template plus DISTRICT_BLOCK_MARGIN on every side, and load_block_instance()
	/// stamps the template over that interior immediately. Skipping the fill there leaves only the margin ring -
	/// the part that stays sky and is actually looked at - for _reserve_area() to convert.
	fill_inset = DISTRICT_BLOCK_MARGIN
	var/datum/map_template/district_block/block_template
	/// Fail-closed lifecycle state after an unexpected partial physical replacement.
	var/quarantined = FALSE
	var/quarantine_reason
	/// Server-created release authority retained only when an atomic physical clear fails.
	var/datum/turf_empty_guard/server_release_clear_guard

/datum/turf_reservation/district_block/New()
	. = ..()
	RegisterSignal(src, COMSIG_PREQDELETED, PROC_REF(block_unsafe_direct_qdel))

/// Forced qdel does not honor QDEL_HINT_LETMELIVE. Refuse it before Destroy() while this datum still owns either
/// a physical claim or retained failure evidence; release_and_qdel_turf_reservation() reaches this only when empty.
/datum/turf_reservation/district_block/proc/block_unsafe_direct_qdel(datum/source, force)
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

/datum/turf_reservation/district_block/requires_server_release_clear_guard()
	return TRUE

/datum/turf_reservation/district_block/create_release_clear_guard(list/turf/frozen_union)
	if(quarantined || server_release_clear_guard)
		return null
	var/datum/apartment_living_arrival_barrier/barrier = create_apartment_reservation_release_guard(frozen_union)
	if(!barrier?.is_intact(frozen_union, TRUE, TRUE))
		server_release_clear_guard = barrier
		return null
	return barrier

/datum/turf_reservation/district_block/on_release_clear_failure(datum/turf_empty_guard/clear_guard, server_owned_guard)
	quarantined = TRUE
	quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
	if(server_owned_guard && clear_guard)
		server_release_clear_guard = clear_guard

/datum/turf_reservation/district_block/create_allocation_clear_guard(list/layer_plans, list/turf/frozen_union)
	return create_apartment_reservation_release_guard(frozen_union)

/datum/turf_reservation/district_block/on_allocation_clear_failure(datum/turf_empty_guard/clear_guard)
	quarantined = TRUE
	quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
	server_release_clear_guard = clear_guard

/datum/turf_reservation/district_block/Destroy(force)
	// Physical release is an explicit pre-qdel transaction. Destroy itself is non-yielding so reentrant qdel from
	// turf callbacks cannot observe GC_CURRENTLY_BEING_QDELETED and recurse through Release().
	// An empty-but-quarantined claim can still own the only barrier/evidence for a post-publication failure.
	if(quarantined || server_release_clear_guard || release_in_progress || secure_allocation_in_progress \
		|| length(reserved_turfs) || length(cordon_turfs))
		quarantined = TRUE
		quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
		return QDEL_HINT_LETMELIVE
	QDEL_NULL(server_release_clear_guard)
	return ..()

/// GET_TURF_ABOVE/GET_TURF_BELOW route through the reservation for any RESERVATION_TURF, and the base
/// implementation answers from the reservation's own virtual z-stack - which is empty here, since only the ground
/// floor is reserved and the floors above it are real, linked z-levels. Answer from that real linkage instead, so a
/// ground-floor turf reports the floor above it and stairs/falling/openspace behave as they do anywhere else.
/datum/turf_reservation/district_block/get_turf_above(turf/target)
	return SSmapping.multiz_levels[target.z]?[Z_LEVEL_UP] ? get_step(target, UP) : null

/datum/turf_reservation/district_block/get_turf_below(turf/target)
	return SSmapping.multiz_levels[target.z]?[Z_LEVEL_DOWN] ? get_step(target, DOWN) : null
