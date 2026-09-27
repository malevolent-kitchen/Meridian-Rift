// Live enforcement for the outer per-apartment object cap (reject at placement, not just at save) and the
// separate live per-container insertion cap.

/// Gives only the prospective destination containment chain authority over an arrival. Source-side movement
/// signals cannot protect a turf or container from forceMove()/abstract_move(), while Enter() is ordinary-Move
/// only. Ordinary/forced movement calls this before callback-capable permission work and again at the final loc
/// boundary. The walk stops at the ultimate turf; nullspace removal has no destination and sends no signal.
/atom/movable/proc/preflight_destination_arrival(atom/destination, movement_kind, final_check = TRUE)
	if(!destination)
		return TRUE
	var/atom/current_destination = destination
	while(current_destination)
		if(SEND_SIGNAL(current_destination, COMSIG_ATOM_PRE_MOVABLE_ARRIVAL, src, loc, movement_kind, final_check, destination) & COMPONENT_ATOM_BLOCK_MOVABLE_ARRIVAL)
			return FALSE
		if(isturf(current_destination))
			break
		current_destination = current_destination.loc
	return TRUE

/// Short-lived scalar capability -> exact physical-clear guard. The signal payload never exposes the guard datum,
/// so an earlier PRE-qdel listener cannot destroy the authority it is being asked to validate.
GLOBAL_LIST_EMPTY(apartment_living_arrival_delete_guards)
GLOBAL_VAR_INIT(apartment_living_arrival_delete_nonce, 0)

/// A district may allocate only its server-configured sky subtype. Its dedicated pool is pre-painted lazily, so the
/// untouched canonical base-space representation remains admissible until that coordinate reaches the paint pass.
/datum/turf_reservation/district_block/secure_allocation_target_type_is_admissible(candidate_type)
	return ispath(candidate_type, /turf/open/district_sky)

/datum/turf_reservation/district_block/secure_pool_turf_expected_type(turf/candidate)
	var/base_type = ..()
	if(base_type)
		return base_type
	if(ispath(turf_type, /turf/open/district_sky) && candidate?.type == turf_type)
		return turf_type
	return null

/datum/turf_reservation/district_block/secure_pool_turf_expected_baseturfs(turf/candidate, expected_type)
	var/base_baseturfs = ..()
	if(base_baseturfs)
		return base_baseturfs
	return ispath(turf_type, /turf/open/district_sky) && expected_type == turf_type ? turf_type : null

/// Fresh dedicated ground-floor pools are published into the registered district's exact field area. Released
/// canonical base-space coordinates instead belong to world area. Never derive authority from candidate.loc.
/datum/turf_reservation/district_block/secure_pool_turf_expected_area(turf/candidate)
	if(candidate?.type == /turf/open/space/basic || candidate?.type == turf_type)
		for(var/district_id in SSdistricts.districts)
			var/datum/district/district = SSdistricts.districts[district_id]
			var/datum/district_definition/definition = SSdistricts.district_definitions[district_id]
			if(district?.z_value == candidate.z && definition?.sky_turf_type == turf_type)
				return district.field_area
	return ..()

/// Registers SSapartments as a listener on every given turf for both move-arrivals and new()-arrivals - Entered()
/// alone never fires for new()-instantiated atoms in this engine. A district slot's footprint never changes
/// identity for the round, so it registers exactly once and is never unregistered; a legacy floating apartment
/// registers per load instead.
/datum/controller/subsystem/apartments/proc/register_condo_cap_signals(list/turfs)
	for(var/turf/reserved_turf as anything in turfs)
		RegisterSignal(reserved_turf, COMSIG_ATOM_PRE_MOVABLE_ARRIVAL, PROC_REF(on_condo_turf_pre_arrival))
		RegisterSignal(reserved_turf, COMSIG_ATOM_ABSTRACT_ENTERED, PROC_REF(on_condo_turf_entered))
		RegisterSignal(reserved_turf, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON, PROC_REF(on_condo_turf_initialized))

/// Points the cap hooks at one district slot's own footprint, replacing whatever set they were on before.
///
/// These used to be registered across a whole block's ~5,772 turfs, once, at block registration time - roughly 11,544
/// RegisterSignal calls to answer a question that only ever comes back true inside a loaded, *owned* unit, since
/// handle_condo_cap_arrival() returns immediately unless the turf's area carries an owner_ckey. Scoping them to the
/// unit is both far cheaper and the point in the lifecycle where the answer can actually change.
///
/// Both signals stay turf-level. COMSIG_AREA_ENTERED looks like it would cover the movement half for a single
/// registration, but /area/Entered() only fires on an actual area change, so it would miss a drop from hands or a
/// removal from a container inside the apartment - cases this cap deliberately counts.
/datum/controller/subsystem/apartments/proc/register_slot_cap_signals(datum/district_slot/slot)
	unregister_slot_cap_signals(slot)
	if(!length(slot.footprint_turfs))
		return
	register_condo_cap_signals(slot.footprint_turfs)
	// Snapshot rather than re-deriving on the way out: a slot's footprint changes when its template does (owned ->
	// vacant shell), and unregistering the *new* footprint would leak hooks on turfs the old one covered.
	slot.cap_signal_turfs = slot.footprint_turfs.Copy()

/// Drops the cap hooks a slot currently holds. Safe to call when it holds none.
/datum/controller/subsystem/apartments/proc/unregister_slot_cap_signals(datum/district_slot/slot)
	if(!length(slot.cap_signal_turfs))
		return
	unregister_condo_cap_signals(slot.cap_signal_turfs)
	slot.cap_signal_turfs = null

/// Reverses register_condo_cap_signals() before a floating reservation is released, since its turfs get reused by
/// later reservations. Also used by unregister_slot_cap_signals() above.
/datum/controller/subsystem/apartments/proc/unregister_condo_cap_signals(list/turfs)
	for(var/turf/reserved_turf as anything in turfs)
		UnregisterSignal(reserved_turf, list(
			COMSIG_ATOM_PRE_MOVABLE_ARRIVAL,
			COMSIG_ATOM_ABSTRACT_ENTERED,
			COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON,
		))

/// True when `arrived` itself, or anything recursively travelling with it, is a living mob.
/proc/apartment_arrival_contains_living(atom/movable/arrived)
	return isliving(arrived) || length(arrived?.get_all_contents_type(/mob/living))

/// Short-lived authority over one exact frozen teardown footprint. It blocks every supported arrival funnel,
/// observes raw-loc moves that still call Moved(), and centrally catches new() inside nested containers. The
/// barrier remains registered across ChangeTurf because turf signal tables follow the coordinate replacement.
/datum/apartment_living_arrival_barrier
	parent_type = /datum/turf_empty_guard
	var/list/guarded_turfs = list()
	var/list/guarded_turf_lookup = list()
	/// Frozen cardinality for constant-time structural validation between full phase-boundary scans.
	var/guarded_turf_count = 0
	var/turf/preferred_ejection_turf
	var/active = FALSE
	var/sealed = FALSE
	var/violation_reason
	var/handling_violation = FALSE
	/// A target whose completed Destroy() had to be cancelled is retained as recovery-only evidence.
	var/atom/movable/recovery_only_delete_target
	/// Exact per-turf phase state. The ordered list is frozen once, then consumed only by matching delete_target calls.
	var/turf/prepared_turf
	var/list/prepared_delete_targets
	var/list/prepared_delete_target_lookup
	/// Exact constructor-owned cleanup dependency -> still-live owner, frozen with the prepared deletion order.
	var/list/prepared_auxiliary_owners
	var/next_delete_target_index = 0
	/// One opaque capability for the exact outer qdel currently owned by delete_target().
	var/atom/movable/active_delete_target
	var/active_delete_token
	var/active_delete_entry_authorized = FALSE
	/// The physical authority is exclusive only until its call chain yields into a later world.time. EXPIRED authority
	/// may stop unrelated nonliving deletion from deadlocking the server, but never permits living/protected deletion.
	var/active_delete_started_at
	var/active_delete_expired = FALSE
	/// Every identity ever admitted to this physical clear stays strongly held until the whole footprint retires. A
	/// later Destroy can raw-loc living beneath an already-QDELETED identity whose turf ancestry is otherwise null.
	var/list/atom/movable/retained_delete_targets = list()
	var/list/retained_delete_target_lookup = list()

/datum/apartment_living_arrival_barrier/New(list/turf/turfs, turf/preferred_destination)
	. = ..()
	if(!islist(turfs) || !length(turfs))
		return
	for(var/turf/target as anything in turfs)
		if(!target || guarded_turf_lookup[target])
			return
		guarded_turfs += target
		guarded_turf_lookup[target] = TRUE
	guarded_turf_count = length(guarded_turfs)
	preferred_ejection_turf = preferred_destination
	for(var/turf/target as anything in guarded_turfs)
		RegisterSignal(target, COMSIG_ATOM_PRE_MOVABLE_ARRIVAL, PROC_REF(on_pre_arrival))
		RegisterSignal(target, COMSIG_ATOM_ABSTRACT_ENTERED, PROC_REF(on_post_arrival))
	RegisterSignal(SSdcs, COMSIG_GLOB_ATOM_AFTER_POST_INIT, PROC_REF(on_atom_initialized))
	RegisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL, PROC_REF(on_living_pre_qdel))
	active = TRUE

/datum/apartment_living_arrival_barrier/Destroy()
	if(recovery_only_delete_target && !QDELETED(recovery_only_delete_target))
		return QDEL_HINT_LETMELIVE
	release()
	guarded_turfs = null
	guarded_turf_lookup = null
	guarded_turf_count = 0
	preferred_ejection_turf = null
	recovery_only_delete_target = null
	prepared_turf = null
	prepared_delete_targets = null
	prepared_delete_target_lookup = null
	prepared_auxiliary_owners = null
	next_delete_target_index = 0
	active_delete_target = null
	active_delete_token = null
	active_delete_entry_authorized = FALSE
	active_delete_started_at = null
	active_delete_expired = FALSE
	retained_delete_targets = null
	retained_delete_target_lookup = null
	return ..()

/datum/apartment_living_arrival_barrier/proc/release()
	if(!active)
		return
	for(var/turf/target as anything in guarded_turfs)
		UnregisterSignal(target, list(COMSIG_ATOM_PRE_MOVABLE_ARRIVAL, COMSIG_ATOM_ABSTRACT_ENTERED))
	UnregisterSignal(SSdcs, list(COMSIG_GLOB_ATOM_AFTER_POST_INIT, COMSIG_GLOB_MOVABLE_PRE_QDEL))
	active = FALSE
	reset_turf_phase()

/datum/apartment_living_arrival_barrier/proc/reset_turf_phase()
	if(active_delete_token && GLOB.apartment_living_arrival_delete_guards[active_delete_token] == src)
		GLOB.apartment_living_arrival_delete_guards -= active_delete_token
	prepared_turf = null
	prepared_delete_targets = null
	prepared_delete_target_lookup = null
	prepared_auxiliary_owners = null
	next_delete_target_index = 0
	active_delete_target = null
	active_delete_token = null
	active_delete_entry_authorized = FALSE
	active_delete_started_at = null
	active_delete_expired = FALSE

/// Full identity validation belongs at phase boundaries; the default cardinality-only form is safe for the
/// constant-time checks between two callbacks in one already-validated phase.
/datum/apartment_living_arrival_barrier/proc/retained_delete_state_is_intact(scan_identities = FALSE)
	if(!islist(retained_delete_targets) || !islist(retained_delete_target_lookup) \
		|| length(retained_delete_targets) != length(retained_delete_target_lookup))
		return FALSE
	if(!scan_identities)
		return TRUE
	for(var/atom/movable/retained_target as anything in retained_delete_targets)
		if(!ismovable(retained_target) || retained_delete_target_lookup[retained_target] != TRUE)
			return FALSE
	return TRUE

/// Tests living ancestry against the retained identity set instead of get_turf(). QDELETED movables have already
/// lost their turf ancestry, but remain valid strong references until the physical transaction retires.
/datum/apartment_living_arrival_barrier/proc/retained_delete_graph_contains_living()
	if(!length(retained_delete_targets))
		return FALSE
	if(!retained_delete_state_is_intact(TRUE))
		return TRUE
	for(var/mob/living/occupant as anything in GLOB.mob_living_list)
		var/atom/movable/ancestor = occupant
		var/list/visited_ancestors = list()
		while(ismovable(ancestor) && !visited_ancestors[ancestor])
			if(retained_delete_target_lookup[ancestor])
				return TRUE
			visited_ancestors[ancestor] = TRUE
			ancestor = ismovable(ancestor.loc) ? ancestor.loc : null
	return FALSE

/// Whether deleting `target` could directly or transitively erase one of the identities retained by this operation.
/datum/apartment_living_arrival_barrier/proc/delete_target_intersects_retained_graph(atom/movable/target)
	if(!target || !retained_delete_state_is_intact(TRUE))
		return TRUE
	var/atom/movable/ancestor = target
	var/list/visited_ancestors = list()
	while(ismovable(ancestor) && !visited_ancestors[ancestor])
		if(retained_delete_target_lookup[ancestor])
			return TRUE
		visited_ancestors[ancestor] = TRUE
		ancestor = ismovable(ancestor.loc) ? ancestor.loc : null
	for(var/atom/movable/retained_target as anything in retained_delete_targets)
		ancestor = retained_target
		visited_ancestors = list()
		while(ismovable(ancestor) && !visited_ancestors[ancestor])
			if(ancestor == target)
				return TRUE
			visited_ancestors[ancestor] = TRUE
			ancestor = ismovable(ancestor.loc) ? ancestor.loc : null
	return FALSE

/datum/apartment_living_arrival_barrier/proc/active_delete_authority_is_expired()
	if(!active_delete_target || isnull(active_delete_started_at))
		return FALSE
	if(!active_delete_expired && world.time != active_delete_started_at)
		active_delete_expired = TRUE
	return active_delete_expired

/// A clean HARDDEL_NOW cannot remain strongly held: remove its exact identity only after every post-Destroy
/// security check has passed and immediately before qdel performs the raw hard delete.
/datum/apartment_living_arrival_barrier/proc/forget_retained_delete_target(atom/movable/target)
	if(!target || retained_delete_target_lookup[target] != TRUE)
		return FALSE
	retained_delete_targets -= target
	retained_delete_target_lookup -= target
	return retained_delete_state_is_intact(TRUE)

/datum/apartment_living_arrival_barrier/proc/matches_footprint(list/turf/expected_footprint)
	if(!active || !islist(guarded_turfs) || !islist(guarded_turf_lookup) \
		|| !apartment_same_turf_footprint(guarded_turfs, expected_footprint) \
		|| guarded_turf_count != length(guarded_turfs) \
		|| length(guarded_turf_lookup) != length(guarded_turfs))
		return FALSE
	for(var/turf/target as anything in guarded_turfs)
		if(!target || guarded_turf_lookup[target] != TRUE)
			return FALSE
	return TRUE

/datum/apartment_living_arrival_barrier/proc/is_intact(
	list/turf/expected_footprint,
	require_sealed = FALSE,
	scan_for_living = require_sealed,
)
	if(violation_reason || !matches_footprint(expected_footprint) || (require_sealed && !sealed) \
		|| !retained_delete_state_is_intact(TRUE))
		return FALSE
	return !scan_for_living \
		|| (!apartment_footprint_contains_living(guarded_turfs) && !retained_delete_graph_contains_living())

/datum/apartment_living_arrival_barrier/footprint_is_ready(list/turf/expected_footprint)
	return is_intact(expected_footprint, require_sealed = TRUE, scan_for_living = TRUE)

/datum/apartment_living_arrival_barrier/is_secure_transaction_authority(list/turf/expected_footprint)
	return footprint_is_ready(expected_footprint) == TRUE

/datum/apartment_living_arrival_barrier/retire_after_success(list/turf/expected_footprint)
	SHOULD_NOT_SLEEP(TRUE)
	if(prepared_turf || !isnull(prepared_delete_targets) || !isnull(prepared_delete_target_lookup) || !isnull(prepared_auxiliary_owners) \
		|| next_delete_target_index != 0 \
		|| active_delete_target || active_delete_token || active_delete_entry_authorized \
		|| !isnull(active_delete_started_at) || active_delete_expired \
		|| footprint_is_ready(expected_footprint) != TRUE)
		return FALSE
	release()
	if(active || prepared_turf || !isnull(prepared_delete_targets) || !isnull(prepared_delete_target_lookup) || !isnull(prepared_auxiliary_owners) \
		|| next_delete_target_index != 0 \
		|| active_delete_target || active_delete_token || active_delete_entry_authorized \
		|| !isnull(active_delete_started_at) || active_delete_expired)
		return FALSE
	retained_delete_targets = list()
	retained_delete_target_lookup = list()
	return TRUE

/// Constant-time integrity check for a synchronous commit already enclosed by exact phase-boundary scans.
/datum/apartment_living_arrival_barrier/proc/is_continuation_intact(require_sealed = FALSE)
	if(!active || violation_reason || !islist(guarded_turfs) || !islist(guarded_turf_lookup) \
		|| guarded_turf_count <= 0 \
		|| length(guarded_turfs) != guarded_turf_count \
		|| length(guarded_turf_lookup) != guarded_turf_count \
		|| !retained_delete_state_is_intact() \
		|| (require_sealed && !sealed))
		return FALSE
	return TRUE

/datum/apartment_living_arrival_barrier/proc/covers_footprint(list/turf/subset)
	if(!active || !islist(subset))
		return FALSE
	for(var/turf/target as anything in subset)
		if(!target || guarded_turf_lookup[target] != TRUE)
			return FALSE
	return TRUE

/datum/apartment_living_arrival_barrier/proc/seal_after_evacuation(list/turf/expected_footprint)
	if(!matches_footprint(expected_footprint) || violation_reason \
		|| apartment_footprint_contains_living(guarded_turfs))
		return FALSE
	sealed = TRUE
	return TRUE

/// Arrival-only guard for yielding template loads. The subtype is the immutable mode boundary: unlike the default
/// exclusive barrier, it may never seal, authorize turf.empty(), or enter the guarded deletion protocol.
/datum/apartment_living_arrival_barrier/living_only
	/// Caller-scoped proof for the one non-forced qdel presently admitted during restore cleanup.
	var/active_delete_expected_ref
	var/active_delete_completed_token
	var/active_delete_completed_hint

/datum/apartment_living_arrival_barrier/living_only/reset_turf_phase()
	. = ..()
	active_delete_expected_ref = null
	active_delete_completed_token = null
	active_delete_completed_hint = null

/datum/apartment_living_arrival_barrier/living_only/is_secure_transaction_authority(list/turf/expected_footprint)
	return FALSE

/datum/apartment_living_arrival_barrier/living_only/prepare_turf(turf/target_turf, list/deletion_targets, list/auxiliary_owners)
	violation_reason ||= "load_window_turf_empty_forbidden"
	return FALSE

/datum/apartment_living_arrival_barrier/living_only/seal_after_evacuation(list/turf/expected_footprint)
	violation_reason ||= "load_window_seal_forbidden"
	return FALSE

/datum/apartment_living_arrival_barrier/living_only/retire_after_success(list/turf/expected_footprint)
	violation_reason ||= "load_window_exclusive_retirement_forbidden"
	return FALSE

/// A completed queued deletion remains strongly held until the complete load retires. Only exact QDELETED identities
/// are admissible here; a live recovery husk or a damaged list/lookup pair permanently withholds publication.
/datum/apartment_living_arrival_barrier/living_only/proc/retained_exact_delete_state_is_safe()
	if(!retained_delete_state_is_intact(TRUE) || retained_delete_graph_contains_living())
		return FALSE
	for(var/atom/movable/retained_target as anything in retained_delete_targets)
		if(!QDELETED(retained_target))
			return FALSE
	return TRUE

/// Exact ordered comparison against a callback-private copy. HARDDEL_NOW may remove only the just-appended final
/// identity after post-Destroy validation and before qdel performs its raw delete.
/datum/apartment_living_arrival_barrier/living_only/proc/retained_delete_targets_match_snapshot(
	list/identity_snapshot,
	allow_final_identity_removed = FALSE,
)
	if(!islist(identity_snapshot))
		return FALSE
	var/expected_count = length(identity_snapshot) - !!allow_final_identity_removed
	if(expected_count < 0 || length(retained_delete_targets) != expected_count)
		return FALSE
	if(!expected_count)
		return TRUE
	for(var/index in 1 to expected_count)
		if(retained_delete_targets[index] != identity_snapshot[index])
			return FALSE
	return TRUE

/// Full recursive scan for every yielding/destructive/publication boundary in a template load. A raw loc write can
/// bypass the arrival signals, so callers must not substitute a cached or constant-time continuation check here.
/datum/apartment_living_arrival_barrier/living_only/proc/load_window_is_safe(list/turf/expected_footprint)
	SHOULD_NOT_SLEEP(TRUE)
	if(sealed || prepared_turf || !isnull(prepared_delete_targets) || !isnull(prepared_delete_target_lookup) \
		|| next_delete_target_index != 0 \
		|| active_delete_target || active_delete_token || active_delete_entry_authorized \
		|| !isnull(active_delete_started_at) || active_delete_expired \
		|| active_delete_expected_ref || active_delete_completed_token || !isnull(active_delete_completed_hint) \
		|| !retained_exact_delete_state_is_safe() \
		|| is_intact(expected_footprint, require_sealed = FALSE, scan_for_living = TRUE) != TRUE)
		violation_reason ||= "load_window_phase_invalid"
		return FALSE
	return TRUE

/// Successful retirement is deliberately distinct from release(), which remains the failure-cleanup escape hatch.
/// Once this returns TRUE, all arrival/qdel hooks have been synchronously removed and the datum may be qdel'd.
/datum/apartment_living_arrival_barrier/living_only/proc/retire_load_window_after_success(list/turf/expected_footprint)
	SHOULD_NOT_SLEEP(TRUE)
	if(load_window_is_safe(expected_footprint) != TRUE)
		return FALSE
	release()
	if(active || sealed || violation_reason \
		|| prepared_turf || !isnull(prepared_delete_targets) || !isnull(prepared_delete_target_lookup) \
		|| next_delete_target_index != 0 \
		|| active_delete_target || active_delete_token || active_delete_entry_authorized \
		|| !isnull(active_delete_started_at) || active_delete_expired \
		|| active_delete_expected_ref || active_delete_completed_token || !isnull(active_delete_completed_hint) \
		|| !retained_exact_delete_state_is_safe())
		return FALSE
	retained_delete_targets = list()
	retained_delete_target_lookup = list()
	return TRUE

/datum/apartment_living_arrival_barrier/proc/on_pre_arrival(
	atom/source,
	atom/movable/arrived,
	atom/old_loc,
	movement_kind,
	final_check,
	atom/exact_destination,
)
	SIGNAL_HANDLER
	if(apartment_evacuation_abort_allows_pre_arrival(src, source, arrived, old_loc, movement_kind, final_check, exact_destination))
		return NONE
	if(active && apartment_arrival_contains_living(arrived))
		return COMPONENT_ATOM_BLOCK_MOVABLE_ARRIVAL
	return NONE

/datum/apartment_living_arrival_barrier/proc/on_post_arrival(
	turf/source,
	atom/movable/arrived,
	atom/old_loc,
	list/old_locs,
)
	SIGNAL_HANDLER
	if(apartment_evacuation_abort_allows_post_arrival(src, source, arrived, old_loc))
		return
	if(active && apartment_arrival_contains_living(arrived))
		handle_uncancellable_arrival(arrived, "post_arrival")

/datum/apartment_living_arrival_barrier/proc/on_atom_initialized(datum/source, atom/initialized_atom)
	SIGNAL_HANDLER
	if(!active || !ismovable(initialized_atom) || !guarded_turf_lookup[get_turf(initialized_atom)])
		return
	var/atom/movable/initialized_movable = initialized_atom
	if(apartment_arrival_contains_living(initialized_movable))
		handle_uncancellable_arrival(initialized_movable, "initialized_in_guarded_footprint")

/// Resolves only a currently registered scalar capability. Missing/stale values never disclose a guard.
/proc/apartment_living_arrival_delete_guard_for_token(delete_token)
	if(!istext(delete_token))
		return null
	var/datum/apartment_living_arrival_barrier/guard = GLOB.apartment_living_arrival_delete_guards[delete_token]
	return istype(guard) ? guard : null

/// Whether one exact outer qdel entry is presently owned by this guard. Other overlapping apartment barriers may
/// inspect this state through the opaque scalar token, so all barriers remain deny-all without vetoing the one
/// union-guard deletion which covers their shared coordinate.
/datum/apartment_living_arrival_barrier/proc/authorizes_delete_entry(atom/movable/target, force, pre_destroy_token)
	return force && active && sealed && !violation_reason && target && !QDESTROYING(target) \
		&& istext(pre_destroy_token) && pre_destroy_token == active_delete_token \
		&& GLOB.apartment_living_arrival_delete_guards[pre_destroy_token] == src \
		&& active_delete_target == target && active_delete_entry_authorized \
		&& !active_delete_authority_is_expired() \
		&& prepared_turf && guarded_turf_lookup[prepared_turf] == TRUE \
		&& apartment_clear_target_matches_turf(target, prepared_turf, prepared_auxiliary_owners, prepared_delete_target_lookup, guarded_turf_lookup) \
		&& islist(prepared_delete_targets) && islist(prepared_delete_target_lookup) \
		&& next_delete_target_index > 0 && next_delete_target_index <= length(prepared_delete_targets) \
		&& prepared_delete_targets[next_delete_target_index] == target \
		&& prepared_delete_target_lookup[target] == next_delete_target_index

/// LIVING_ONLY never acquires turf-empty authority. This narrower override recognizes only the one non-forced
/// caller-scoped cleanup entry whose opaque token was consumed by its bound pre-Destroy callback.
/datum/apartment_living_arrival_barrier/living_only/authorizes_delete_entry(atom/movable/target, force, pre_destroy_token)
	return !force && active && !sealed && !violation_reason && target && !QDESTROYING(target) \
		&& istext(pre_destroy_token) && pre_destroy_token == active_delete_token \
		&& GLOB.apartment_living_arrival_delete_guards[pre_destroy_token] == src \
		&& active_delete_target == target && active_delete_entry_authorized \
		&& active_delete_expected_ref == REF(target) && !active_delete_authority_is_expired() \
		&& guarded_turf_lookup[get_turf(target)] == TRUE \
		&& retained_delete_target_lookup[target] == TRUE

/// Raw loc writes can bypass every movement signal. Every movable graph at a guarded coordinate is therefore
/// non-deletable throughout the active window unless the exact guard currently clearing that coordinate minted the
/// pre-Destroy token. An overlapping per-slot barrier accepts that same proven token from the district union guard.
/datum/apartment_living_arrival_barrier/proc/on_living_pre_qdel(
	datum/source,
	atom/movable/target,
	force,
	pre_destroy_token,
)
	SIGNAL_HANDLER
	if(!active || !target)
		return
	var/is_active_target = target == active_delete_target
	var/in_guarded_footprint = guarded_turf_lookup[get_turf(target)] == TRUE
	if(istype(src, /datum/apartment_living_arrival_barrier/living_only))
		var/load_delete_authority_expired = active_delete_authority_is_expired()
		var/datum/apartment_living_arrival_barrier/load_authorizing_guard = apartment_living_arrival_delete_guard_for_token(pre_destroy_token)
		if(load_authorizing_guard == src && authorizes_delete_entry(target, force, pre_destroy_token))
			return
		// One synchronous cleanup capability admits exactly its outer target. Before a yield, even an exterior sibling
		// is denied so hostile Destroy code cannot widen the caller's authority. After expiry, only an unrelated exterior
		// nonliving qdel may proceed; the original operation still cancels when its post guard resumes.
		if(active_delete_target && !load_delete_authority_expired)
			violation_reason ||= is_active_target \
				? "recursive_load_window_exact_target_qdel" \
				: "unauthorized_qdel_while_load_window_exact_delete_active"
			return COMPONENT_GLOB_BLOCK_MOVABLE_QDEL
		var/load_intersects_retained_graph = delete_target_intersects_retained_graph(target)
		if((load_delete_authority_expired || in_guarded_footprint || load_intersects_retained_graph) \
			&& apartment_arrival_contains_living(target))
			violation_reason ||= load_delete_authority_expired \
				? "living_qdel_after_load_window_exact_delete_expiry" \
				: "living_qdel_in_load_window"
			return COMPONENT_GLOB_BLOCK_MOVABLE_QDEL
		if((active_delete_target && (in_guarded_footprint || load_intersects_retained_graph || is_active_target)) \
			|| (!active_delete_target && load_intersects_retained_graph))
			violation_reason ||= load_delete_authority_expired && is_active_target \
				? "load_window_exact_delete_slept" \
				: "unauthorized_qdel_in_load_window_retained_graph"
			return COMPONENT_GLOB_BLOCK_MOVABLE_QDEL
		return
	var/delete_authority_expired = active_delete_authority_is_expired()
	var/datum/apartment_living_arrival_barrier/authorizing_guard = apartment_living_arrival_delete_guard_for_token(pre_destroy_token)
	if(istype(authorizing_guard) && authorizing_guard.authorizes_delete_entry(target, force, pre_destroy_token))
		// Only an idle, independently sealed overlapping barrier may accept another guard's exact deletion. A barrier
		// with its own prepared phase or violation must remain deny-all so re-entrant clears cannot interleave.
		if(authorizing_guard == src \
			|| (in_guarded_footprint && sealed && !violation_reason && !prepared_turf && !active_delete_target))
			return
	// Before any yield, physical authority is exclusive: a Destroy callback may not delete even an unrelated exterior
	// nonliving object. Once EXPIRED, permit only an unrelated nonliving target so an unexpected sleeper cannot hold a
	// global qdel embargo indefinitely; living and every protected identity/ancestry remain blocked.
	if(active_delete_target && !delete_authority_expired)
		violation_reason ||= is_active_target ? "recursive_release_target_qdel" : "unauthorized_qdel_while_active"
		return COMPONENT_GLOB_BLOCK_MOVABLE_QDEL
	var/intersects_retained_graph = delete_target_intersects_retained_graph(target)
	if((delete_authority_expired || in_guarded_footprint || intersects_retained_graph) \
		&& apartment_arrival_contains_living(target))
		violation_reason ||= delete_authority_expired ? "living_qdel_after_delete_expiry" : "living_qdel_in_guarded_footprint"
		return COMPONENT_GLOB_BLOCK_MOVABLE_QDEL
	if(in_guarded_footprint || intersects_retained_graph || is_active_target)
		violation_reason ||= is_active_target && delete_authority_expired \
			? "release_delete_slept" \
			: "unauthorized_qdel_in_protected_graph"
		return COMPONENT_GLOB_BLOCK_MOVABLE_QDEL
	return

/// The owner performs full-footprint scans at the boundaries of the synchronous physical phase. Inner turf work
/// uses only the sealed token and the current coordinate so a large district claim does not become quadratic.
/datum/apartment_living_arrival_barrier/prepare_turf(turf/target_turf, list/deletion_targets, list/auxiliary_owners)
	if(prepared_turf || active_delete_target || !guarded_turf_lookup[target_turf] \
		|| !islist(deletion_targets) || !is_continuation_intact(TRUE) \
		|| length(target_turf.get_all_contents_type(/mob/living)) \
		|| retained_delete_graph_contains_living())
		violation_reason ||= "release_prepare_invalid"
		return FALSE
	var/list/target_lookup = list()
	if(!isnull(auxiliary_owners) && !islist(auxiliary_owners))
		violation_reason ||= "release_prepare_auxiliary_invalid"
		return FALSE
	var/list/frozen_auxiliary_owners = islist(auxiliary_owners) ? auxiliary_owners.Copy() : list()
	for(var/index in 1 to length(deletion_targets))
		var/atom/movable/target = deletion_targets[index]
		if(!target || QDELETED(target) || target_lookup[target] || retained_delete_target_lookup[target])
			violation_reason ||= "release_prepare_target_invalid"
			return FALSE
		target_lookup[target] = index
	for(var/atom/movable/auxiliary as anything in frozen_auxiliary_owners)
		var/atom/movable/owner = frozen_auxiliary_owners[auxiliary]
		if(!target_lookup[auxiliary] || !target_lookup[owner] || target_lookup[auxiliary] >= target_lookup[owner])
			violation_reason ||= "release_prepare_auxiliary_order_invalid"
			return FALSE
	for(var/atom/movable/target as anything in deletion_targets)
		if(!apartment_clear_target_matches_turf(target, target_turf, frozen_auxiliary_owners, target_lookup, guarded_turf_lookup))
			violation_reason ||= "release_prepare_target_invalid"
			return FALSE
	if(!apartment_clear_prepare_wall_torches(deletion_targets, target_lookup))
		violation_reason ||= "release_prepare_wall_torch_invalid"
		return FALSE
	for(var/atom/movable/target as anything in deletion_targets)
		if(target.GetComponent(/datum/component/reflection) \
			&& !apartment_clear_prepare_reflection_component(target, target_lookup))
			violation_reason ||= "release_prepare_reflection_invalid"
			return FALSE
	if(!apartment_clear_prepare_shared_particle_subscribers(deletion_targets))
		violation_reason ||= "release_prepare_shared_particle_invalid"
		return FALSE
	if(!apartment_clear_detach_machine_components(deletion_targets, target_lookup))
		violation_reason ||= "release_prepare_component_invalid"
		return FALSE
	if(!apartment_clear_detach_doomed_supports(target_lookup, src))
		violation_reason ||= "release_prepare_mount_invalid"
		return FALSE
	for(var/atom/movable/target as anything in deletion_targets)
		retained_delete_targets += target
		retained_delete_target_lookup[target] = TRUE
	if(!retained_delete_state_is_intact(TRUE))
		violation_reason ||= "release_prepare_retention_invalid"
		return FALSE
	prepared_turf = target_turf
	prepared_delete_targets = deletion_targets.Copy()
	prepared_delete_target_lookup = target_lookup
	prepared_auxiliary_owners = frozen_auxiliary_owners
	next_delete_target_index = 1
	return TRUE

/// A target can create or raw-loc living during PREQDELETED, QDELETING, or Destroy(). Cancel after the complete
/// Destroy chain rather than allowing a successfully deleted nonliving root to carry that living into nullspace.
/datum/apartment_living_arrival_barrier/delete_target(turf/target_turf, atom/movable/target)
	if(!target || prepared_turf != target_turf || active_delete_target \
		|| next_delete_target_index <= 0 || next_delete_target_index > length(prepared_delete_targets) \
		|| prepared_delete_targets[next_delete_target_index] != target \
		|| prepared_delete_target_lookup[target] != next_delete_target_index \
		|| !apartment_clear_target_matches_turf(target, target_turf, prepared_auxiliary_owners, prepared_delete_target_lookup, guarded_turf_lookup) \
		|| !is_continuation_intact(TRUE) \
		|| apartment_arrival_contains_living(target) || retained_delete_graph_contains_living())
		violation_reason ||= "release_delete_invalid"
		return FALSE
	active_delete_target = target
	active_delete_started_at = world.time
	active_delete_expired = FALSE
	GLOB.apartment_living_arrival_delete_nonce++
	var/delete_token = "apartment-clear:[REF(src)]:[GLOB.apartment_living_arrival_delete_nonce]"
	active_delete_token = delete_token
	if(GLOB.apartment_living_arrival_delete_guards[delete_token])
		violation_reason ||= "release_delete_token_collision"
		active_delete_target = null
		active_delete_token = null
		active_delete_started_at = null
		return FALSE
	GLOB.apartment_living_arrival_delete_guards[delete_token] = src
	active_delete_entry_authorized = FALSE
	var/datum/callback/pre_destroy_guard = CALLBACK(
		src,
		PROC_REF(authorize_delete_target),
		target_turf,
		target,
	)
	var/datum/callback/post_destroy_guard = CALLBACK(
		src,
		PROC_REF(on_delete_target_destroyed),
		target_turf,
		target,
	)
	qdel(
		target,
		force = TRUE,
		post_destroy_guard = post_destroy_guard,
		pre_destroy_guard = pre_destroy_guard,
	)
	var/delete_authority_intact = active_delete_token == delete_token \
		&& GLOB.apartment_living_arrival_delete_guards[delete_token] == src
	if(delete_authority_intact)
		GLOB.apartment_living_arrival_delete_guards -= delete_token
	else
		violation_reason ||= "release_delete_token_registry_changed"
	var/delete_succeeded = delete_authority_intact && QDELETED(target) && is_continuation_intact(TRUE)
	active_delete_target = null
	active_delete_token = null
	active_delete_entry_authorized = FALSE
	active_delete_started_at = null
	active_delete_expired = FALSE
	if(delete_succeeded)
		next_delete_target_index++
		return TRUE
	if(target && !QDELETED(target))
		recovery_only_delete_target ||= target
		handle_uncancellable_arrival(target, "release_delete_cancelled")
	violation_reason ||= "release_delete_failed"
	return FALSE

/// Mints the only token which may pass the global PRE-qdel listener during one prepared deletion attempt.
/datum/apartment_living_arrival_barrier/proc/authorize_delete_target(
	turf/expected_turf,
	atom/movable/expected_target,
	atom/movable/observed_target,
	force,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(!force || expected_turf != prepared_turf || observed_target != expected_target \
		|| observed_target != active_delete_target || active_delete_entry_authorized \
		|| !active_delete_token \
		|| GLOB.apartment_living_arrival_delete_guards[active_delete_token] != src \
		|| QDESTROYING(observed_target) \
		|| !apartment_clear_target_matches_turf(observed_target, expected_turf, prepared_auxiliary_owners, prepared_delete_target_lookup, guarded_turf_lookup) \
		|| !is_continuation_intact(TRUE) \
		|| active_delete_authority_is_expired())
		violation_reason ||= "release_delete_authorization_invalid"
		return null
	active_delete_entry_authorized = TRUE
	return active_delete_token

/datum/apartment_living_arrival_barrier/proc/on_delete_target_destroyed(
	turf/expected_turf,
	atom/movable/expected_target,
	atom/movable/observed_target,
	force,
	destroy_hint,
	destroy_crossed_world_time,
)
	SHOULD_NOT_SLEEP(TRUE)
	var/delete_crossed_world_time = destroy_crossed_world_time || active_delete_authority_is_expired()
	var/delete_graph_contains_living = retained_delete_graph_contains_living()
	if(force && expected_turf == prepared_turf \
		&& observed_target == expected_target \
		&& observed_target == active_delete_target \
		&& active_delete_token \
		&& GLOB.apartment_living_arrival_delete_guards[active_delete_token] == src \
		&& active_delete_entry_authorized \
		&& !delete_crossed_world_time \
		&& is_continuation_intact(TRUE) \
		&& !delete_graph_contains_living \
		&& !apartment_arrival_contains_living(observed_target))
		if(destroy_hint != QDEL_HINT_HARDDEL_NOW || forget_retained_delete_target(observed_target))
			return NONE
	violation_reason ||= delete_crossed_world_time ? "release_delete_slept" : "release_delete_post_destroy_invalid"
	if(expected_target)
		recovery_only_delete_target ||= expected_target
	return QDEL_POST_DESTROY_CANCEL

/// The ordinary qdel fallback accepts missing hints and force-queues LETMELIVE. Apartment restore cleanup instead
/// needs an affirmative Destroy result before it can publish a load which no longer contains this exact identity.
/datum/apartment_living_arrival_barrier/living_only/proc/exact_delete_hint_is_valid(destroy_hint)
	var/hint_is_valid = !isnull(destroy_hint) && (destroy_hint == QDEL_HINT_QUEUE \
		|| destroy_hint == QDEL_HINT_IWILLGC \
		|| destroy_hint == QDEL_HINT_HARDDEL \
		|| destroy_hint == QDEL_HINT_HARDDEL_NOW)
#ifdef REFERENCE_TRACKING
	hint_is_valid = hint_is_valid \
		|| destroy_hint == QDEL_HINT_FINDREFERENCE \
		|| destroy_hint == QDEL_HINT_IFFAIL_FINDREFERENCE
#endif
	return hint_is_valid

/// Consumes the exact outer qdel entry before the global PRE listeners run. Every mutable identity channel is
/// compared with the caller-captured target, REF, list identities, cardinality, turf, and scalar token.
/datum/apartment_living_arrival_barrier/living_only/proc/authorize_exact_nonliving_target(
	turf/expected_turf,
	atom/movable/expected_target,
	expected_target_ref,
	expected_token,
	list/expected_retained_targets,
	list/expected_retained_lookup,
	list/retained_identity_snapshot,
	expected_retained_count,
	atom/movable/observed_target,
	force,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(force || !active || sealed || violation_reason \
		|| observed_target != expected_target || observed_target != active_delete_target \
		|| expected_target_ref != active_delete_expected_ref || expected_target_ref != REF(observed_target) \
		|| expected_token != active_delete_token \
		|| GLOB.apartment_living_arrival_delete_guards[expected_token] != src \
		|| active_delete_entry_authorized || active_delete_completed_token \
		|| !isnull(active_delete_completed_hint) || QDESTROYING(observed_target) \
		|| active_delete_authority_is_expired() || get_turf(observed_target) != expected_turf \
		|| guarded_turf_lookup[expected_turf] != TRUE \
		|| retained_delete_targets != expected_retained_targets \
		|| retained_delete_target_lookup != expected_retained_lookup \
		|| length(retained_delete_targets) != expected_retained_count \
		|| !retained_delete_targets_match_snapshot(retained_identity_snapshot) \
		|| retained_delete_target_lookup[observed_target] != TRUE \
		|| !retained_delete_state_is_intact(TRUE) \
		|| apartment_arrival_contains_living(observed_target))
		violation_reason ||= "load_window_exact_delete_authorization_invalid"
		return null
	active_delete_entry_authorized = TRUE
	return expected_token

/// Bound only to delete_exact_nonliving_target(). It validates the complete Destroy result before qdel can queue or
/// raw-delete anything. A failed result leaves gc_destroyed clear and the torn-down target strongly recoverable.
/datum/apartment_living_arrival_barrier/living_only/proc/on_exact_nonliving_target_destroyed(
	list/turf/expected_footprint,
	turf/expected_turf,
	atom/movable/expected_target,
	expected_target_ref,
	expected_token,
	list/expected_retained_targets,
	list/expected_retained_lookup,
	list/retained_identity_snapshot,
	expected_retained_count,
	atom/movable/observed_target,
	force,
	destroy_hint,
	destroy_crossed_world_time,
)
	SHOULD_NOT_SLEEP(TRUE)
	var/delete_crossed_world_time = destroy_crossed_world_time || active_delete_authority_is_expired()
	var/hint_is_valid = exact_delete_hint_is_valid(destroy_hint)
	var/capability_is_valid = !force && active && !sealed && !violation_reason \
		&& observed_target && observed_target == expected_target \
		&& observed_target == active_delete_target \
		&& expected_target_ref == active_delete_expected_ref \
		&& expected_target_ref == REF(observed_target) \
		&& expected_token == active_delete_token \
		&& GLOB.apartment_living_arrival_delete_guards[expected_token] == src \
		&& active_delete_entry_authorized && !active_delete_completed_token \
		&& isnull(active_delete_completed_hint) && !delete_crossed_world_time \
		&& world.time == active_delete_started_at && hint_is_valid \
		&& matches_footprint(expected_footprint) \
		&& guarded_turf_lookup[expected_turf] == TRUE \
		&& retained_delete_targets == expected_retained_targets \
		&& retained_delete_target_lookup == expected_retained_lookup \
		&& length(retained_delete_targets) == expected_retained_count \
		&& retained_delete_targets_match_snapshot(retained_identity_snapshot) \
		&& retained_delete_target_lookup[observed_target] == TRUE \
		&& retained_delete_state_is_intact(TRUE)
	var/living_reached_guarded_state = apartment_footprint_contains_living(guarded_turfs) \
		|| retained_delete_graph_contains_living() \
		|| apartment_arrival_contains_living(observed_target)
	if(!capability_is_valid || living_reached_guarded_state)
		if(delete_crossed_world_time)
			violation_reason ||= "load_window_exact_delete_slept"
		else if(!hint_is_valid)
			violation_reason ||= "load_window_exact_delete_hint_invalid"
		else if(living_reached_guarded_state)
			violation_reason ||= "load_window_exact_delete_living_arrival"
		else
			violation_reason ||= "load_window_exact_delete_post_destroy_invalid"
		recovery_only_delete_target ||= expected_target
		return QDEL_POST_DESTROY_CANCEL
	if(destroy_hint == QDEL_HINT_HARDDEL_NOW \
		&& !forget_retained_delete_target(observed_target))
		violation_reason ||= "load_window_exact_delete_harddel_retention_invalid"
		recovery_only_delete_target ||= expected_target
		return QDEL_POST_DESTROY_CANCEL
	active_delete_completed_token = expected_token
	active_delete_completed_hint = destroy_hint
	return NONE

/// Ejects every living identity which still resolves through the frozen footprint or any exact retained ancestry.
/// Walking loc manually avoids trusting get_turf() when an adversarial raw loc write has created a cycle.
/datum/apartment_living_arrival_barrier/living_only/proc/evacuate_exact_delete_failure_living(list/retained_identity_snapshot)
	SHOULD_NOT_SLEEP(TRUE)
	var/list/living_to_eject = list()
	for(var/mob/living/occupant as anything in GLOB.mob_living_list)
		if(!occupant || QDELETED(occupant))
			continue
		var/atom/current_ancestor = occupant
		var/list/visited_ancestors = list()
		while(current_ancestor && !visited_ancestors[current_ancestor])
			if((isturf(current_ancestor) && guarded_turf_lookup[current_ancestor] == TRUE) \
				|| (ismovable(current_ancestor) \
					&& (retained_delete_target_lookup[current_ancestor] == TRUE \
						|| (current_ancestor in retained_identity_snapshot) \
						|| current_ancestor == recovery_only_delete_target)))
				living_to_eject |= occupant
				break
			visited_ancestors[current_ancestor] = TRUE
			current_ancestor = isatom(current_ancestor.loc) ? current_ancestor.loc : null
	var/all_evacuated = TRUE
	for(var/mob/living/occupant as anything in living_to_eject)
		if(!handle_uncancellable_arrival(occupant, "load_window_exact_delete_cancelled"))
			all_evacuated = FALSE
	return all_evacuated \
		&& !apartment_footprint_contains_living(guarded_turfs) \
		&& !retained_delete_graph_contains_living()

/// Deletes one exact, presently nonliving movable during a yielding template-load window. It is deliberately not
/// turf-empty authority: callers must enumerate a complete graph deepest-first and invoke this once per identity.
/datum/apartment_living_arrival_barrier/living_only/proc/delete_exact_nonliving_target(
	atom/movable/target,
	list/turf/expected_footprint,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(load_window_is_safe(expected_footprint) != TRUE)
		return FALSE
	var/turf/expected_turf = get_turf(target)
	if(!target || QDELETED(target) || isliving(target) \
		|| apartment_arrival_contains_living(target) \
		|| guarded_turf_lookup[expected_turf] != TRUE \
		|| retained_delete_target_lookup[target])
		violation_reason ||= "load_window_exact_delete_target_invalid"
		return FALSE

	var/list/expected_retained_targets = retained_delete_targets
	var/list/expected_retained_lookup = retained_delete_target_lookup
	retained_delete_targets += target
	retained_delete_target_lookup[target] = TRUE
	var/expected_retained_count = length(retained_delete_targets)
	var/list/retained_identity_snapshot = retained_delete_targets.Copy()
	if(retained_delete_targets != expected_retained_targets \
		|| retained_delete_target_lookup != expected_retained_lookup \
		|| !retained_delete_targets_match_snapshot(retained_identity_snapshot) \
		|| retained_delete_target_lookup[target] != TRUE \
		|| !retained_delete_state_is_intact(TRUE))
		violation_reason ||= "load_window_exact_delete_retention_invalid"
		recovery_only_delete_target ||= target
		return FALSE

	GLOB.apartment_living_arrival_delete_nonce++
	var/delete_token = "apartment-load-cleanup:[REF(src)]:[GLOB.apartment_living_arrival_delete_nonce]"
	if(GLOB.apartment_living_arrival_delete_guards[delete_token])
		violation_reason ||= "load_window_exact_delete_token_collision"
		recovery_only_delete_target ||= target
		return FALSE
	var/expected_target_ref = REF(target)
	active_delete_target = target
	active_delete_token = delete_token
	active_delete_entry_authorized = FALSE
	active_delete_started_at = world.time
	active_delete_expired = FALSE
	active_delete_expected_ref = expected_target_ref
	active_delete_completed_token = null
	active_delete_completed_hint = null
	GLOB.apartment_living_arrival_delete_guards[delete_token] = src

	var/datum/callback/pre_destroy_guard = CALLBACK(
		src,
		PROC_REF(authorize_exact_nonliving_target),
		expected_turf,
		target,
		expected_target_ref,
		delete_token,
		expected_retained_targets,
		expected_retained_lookup,
		retained_identity_snapshot,
		expected_retained_count,
	)
	var/datum/callback/post_destroy_guard = CALLBACK(
		src,
		PROC_REF(on_exact_nonliving_target_destroyed),
		expected_footprint,
		expected_turf,
		target,
		expected_target_ref,
		delete_token,
		expected_retained_targets,
		expected_retained_lookup,
		retained_identity_snapshot,
		expected_retained_count,
	)
	qdel(target, post_destroy_guard = post_destroy_guard, pre_destroy_guard = pre_destroy_guard)

	var/registry_is_intact = GLOB.apartment_living_arrival_delete_guards[delete_token] == src
	if(registry_is_intact)
		GLOB.apartment_living_arrival_delete_guards -= delete_token
	else
		violation_reason ||= "load_window_exact_delete_token_registry_changed"
	var/completed_hint = active_delete_completed_hint
	var/operation_is_intact = registry_is_intact && !violation_reason \
		&& active_delete_token == delete_token \
		&& active_delete_expected_ref == expected_target_ref \
		&& active_delete_completed_token == delete_token \
		&& active_delete_entry_authorized && !active_delete_expired \
		&& world.time == active_delete_started_at \
		&& exact_delete_hint_is_valid(completed_hint) \
		&& matches_footprint(expected_footprint) \
		&& retained_delete_targets == expected_retained_targets \
		&& retained_delete_target_lookup == expected_retained_lookup \
		&& retained_delete_targets_match_snapshot(retained_identity_snapshot, completed_hint == QDEL_HINT_HARDDEL_NOW) \
		&& retained_delete_state_is_intact(TRUE) \
		&& !apartment_footprint_contains_living(guarded_turfs) \
		&& !retained_delete_graph_contains_living()
	var/delete_succeeded = FALSE
	if(operation_is_intact)
		if(completed_hint == QDEL_HINT_HARDDEL_NOW)
			delete_succeeded = isnull(target) \
				&& length(retained_delete_targets) == expected_retained_count - 1
		else
			delete_succeeded = target && QDELETED(target) \
				&& length(retained_delete_targets) == expected_retained_count \
				&& retained_delete_target_lookup[target] == TRUE
	if(!delete_succeeded)
		violation_reason ||= "load_window_exact_delete_failed"
		if(target && !QDELETED(target))
			recovery_only_delete_target ||= target

	// Clear only this caller's scalar capability. Exact retained identities survive until successful window retirement.
	reset_turf_phase()
	if(delete_succeeded)
		return TRUE
	evacuate_exact_delete_failure_living(retained_identity_snapshot)
	return FALSE

/datum/apartment_living_arrival_barrier/finish_turf(turf/target_turf, list/deletion_targets)
	if(prepared_turf != target_turf || active_delete_target || !islist(deletion_targets) \
		|| length(deletion_targets) != length(prepared_delete_targets) \
		|| next_delete_target_index != length(prepared_delete_targets) + 1 \
		|| !is_continuation_intact(TRUE))
		violation_reason ||= "release_finish_invalid"
		return FALSE
	for(var/index in 1 to length(prepared_delete_targets))
		var/atom/movable/expected_target = prepared_delete_targets[index]
		if(deletion_targets[index] != expected_target || !QDELETED(expected_target))
			violation_reason ||= "release_finish_target_invalid"
			return FALSE
	if(length(target_turf.get_all_contents_type(/mob/living)) \
		|| !retained_delete_state_is_intact(TRUE) || retained_delete_graph_contains_living())
		violation_reason ||= "release_finish_living_present"
		return FALSE
	reset_turf_phase()
	return TRUE

/// ChangeTurf deliberately carries several fields across the coordinate replacement. Normalize those fields while
/// the coordinate is still withheld, then let deferred callbacks run against the canonical reservation state.
/datum/apartment_living_arrival_barrier/canonicalize_replacement_before_callbacks(turf/replacement)
	if(!replacement || guarded_turf_lookup[replacement] != TRUE || !is_continuation_intact(TRUE))
		violation_reason ||= "replacement_canonicalization_invalid"
		return FALSE
	if(canonicalize_reservation_turf_before_callbacks(replacement) != TRUE)
		violation_reason ||= "replacement_physics_invalid"
		return FALSE
	return TRUE

/datum/apartment_living_arrival_barrier/proc/resolve_ejection_turf()
	if(is_verified_reservation_evacuation_destination(preferred_ejection_turf, guarded_turf_lookup))
		return preferred_ejection_turf
	for(var/attempt in 1 to 5)
		var/turf/candidate = find_safe_turf(extended_safety_checks = TRUE, dense_atoms = FALSE)
		if(is_verified_reservation_evacuation_destination(candidate, guarded_turf_lookup))
			return candidate
	return null

/// new(loc) and raw loc followed by Moved() cannot be cancelled before existence. Evacuate every living identity,
/// retain a violation for the coordinator, and never delete the arriving root as a recovery shortcut.
/datum/apartment_living_arrival_barrier/proc/handle_uncancellable_arrival(atom/movable/arrived, reason)
	if(handling_violation || !active || !arrived || QDELETED(arrived))
		return FALSE
	handling_violation = TRUE
	violation_reason ||= reason
	var/all_evacuated = TRUE
	var/list/living_arrivals = list()
	if(isliving(arrived))
		living_arrivals += arrived
	for(var/mob/living/nested as anything in arrived.get_all_contents_type(/mob/living))
		living_arrivals |= nested
	for(var/mob/living/occupant as anything in living_arrivals)
		var/turf/safe_destination = resolve_ejection_turf()
		if(!safe_destination || !occupant.forceMove(safe_destination) \
			|| guarded_turf_lookup[get_turf(occupant)])
			all_evacuated = FALSE
	handling_violation = FALSE
	return all_evacuated

/// Creates the short-lived server authority used by secure reservation Release(). An unsealed return is deliberate:
/// the first guarded phase then fails closed while its owner retains both the barrier and the physical claim.
/proc/create_apartment_reservation_release_guard(list/turf/frozen_union)
	var/datum/apartment_living_arrival_barrier/barrier = new(frozen_union)
	if(!barrier.matches_footprint(frozen_union))
		barrier.violation_reason ||= "release_footprint_invalid"
		return barrier
	if(!evacuate_reservation_occupants(frozen_union, extra_barriers = list(barrier)))
		barrier.violation_reason ||= "release_evacuation_failed"
		return barrier
	barrier.seal_after_evacuation(frozen_union)
	return barrier

/// Keeps a quarantined teardown barrier alive until explicit administrator recovery or round teardown. Retention
/// must not depend on its integrity result: a damaged token is exactly the case where releasing its remaining hooks
/// would be unsafe. The Boolean return is diagnostic only.
/datum/controller/subsystem/apartments/proc/retain_unresolved_living_arrival_barrier(
	datum/apartment_living_arrival_barrier/barrier,
	list/turf/expected_footprint,
	reason,
)
	if(!barrier || QDELETED(barrier))
		return FALSE
	unresolved_living_arrival_barriers ||= list()
	unresolved_living_arrival_barriers |= barrier
	var/intact = barrier.matches_footprint(expected_footprint)
	var/intact_text = intact ? "yes" : "no"
	var/violation_text = barrier.violation_reason || "none"
	log_runtime("Retained an unresolved apartment living-arrival barrier after '[reason || APARTMENT_UNLOAD_FAILURE_PHYSICAL]' (footprint intact: [intact_text]; violation: [violation_text]).")
	return intact

/// Resolves the server-owned container from coordinate authority first. Area ownership is only a compatibility
/// fallback because a yielding template replacement can change a turf's area before the unload guard is released.
/datum/controller/subsystem/apartments/proc/container_for_governed_apartment_turf(turf/location)
	var/datum/apartment_layout_policy/layout = layout_policy_by_turf[location]
	var/datum/container = layout?.container_ref?.resolve()
	return container || container_for_owned_apartment_turf(location)

/// Destination-side unload gate shared by ordinary Move(), forceMove(), and abstract_move(). Egress has no
/// listener because its destination lies outside the governed footprint; arrivals into nested containers are
/// caught when the base movement funnel walks the destination's ancestor chain to this turf.
/datum/controller/subsystem/apartments/proc/on_condo_turf_pre_arrival(
	turf/source,
	atom/movable/arrived,
	atom/old_loc,
	movement_kind,
	final_check,
	atom/exact_destination,
)
	SIGNAL_HANDLER
	if(apartment_evacuation_abort_allows_pre_arrival(src, source, arrived, old_loc, movement_kind, final_check, exact_destination))
		return NONE
	var/datum/container = container_for_governed_apartment_turf(source)
	if(!container || !is_apartment_unload_in_progress(container) || !apartment_arrival_contains_living(arrived))
		return NONE
	return COMPONENT_ATOM_BLOCK_MOVABLE_ARRIVAL

/datum/controller/subsystem/apartments/proc/on_condo_turf_entered(turf/source, atom/movable/arrived, atom/old_loc)
	SIGNAL_HANDLER
	if(apartment_evacuation_abort_allows_post_arrival(src, source, arrived, old_loc))
		return
	handle_condo_cap_arrival(source, arrived, old_loc)

/datum/controller/subsystem/apartments/proc/on_condo_turf_initialized(turf/source, atom/movable/arrived, mapload)
	SIGNAL_HANDLER
	var/datum/container = container_for_governed_apartment_turf(source)
	if(container && is_apartment_unload_in_progress(container) && apartment_arrival_contains_living(arrived))
		var/turf/ejection_turf = resolve_apartment_exterior_turf(container) || find_safe_turf()
		if(!ejection_turf || !arrived.forceMove(ejection_turf))
			quarantine_apartment_container(container, APARTMENT_UNLOAD_FAILURE_EVACUATION)
			log_runtime("Apartment unload could not eject newly initialized living contents from [AREACOORD(source)]; physical clearing remains blocked.")
		return
	if(mapload)
		return
	handle_condo_cap_arrival(source, arrived, null)

/// Silently tries to stash `thing` into `candidate`'s hands, then pockets/worn slots, then worn/held storage -
/// the same fallback chain equip_to_best_slot() walks, minus its own chat message.
/proc/condo_try_stash_in_mob(obj/item/thing, mob/living/candidate)
	if(QDELETED(candidate) || QDELETED(thing))
		return FALSE
	if(candidate.put_in_active_hand(thing, ignore_animation = TRUE))
		return TRUE
	var/hand = candidate.get_empty_held_index_for_side(LEFT_HANDS) || candidate.get_empty_held_index_for_side(RIGHT_HANDS)
	if(hand && candidate.put_in_hand(thing, hand, ignore_anim = TRUE))
		return TRUE
	if(candidate.equip_to_appropriate_slot(thing, indirect_action = TRUE))
		return TRUE
	if(candidate.active_storage?.attempt_insert(thing, candidate, messages = FALSE))
		return TRUE
	for(var/obj/item/held as anything in candidate.held_items)
		if(held?.atom_storage?.attempt_insert(thing, candidate, messages = FALSE))
			return TRUE
	var/static/list/worn_storage_priority = list(
		ITEM_SLOT_BELT,
		ITEM_SLOT_BACK,
		ITEM_SLOT_DEX_STORAGE,
		ITEM_SLOT_OCLOTHING,
		ITEM_SLOT_ICLOTHING,
	)
	for(var/slot in worn_storage_priority)
		var/obj/item/worn = candidate.get_item_by_slot(slot)
		if(worn?.atom_storage?.attempt_insert(thing, candidate, messages = FALSE))
			return TRUE
	return FALSE

/// Living mobs within view(1) of `source`, minus `exclude` - "someone standing right here," not the whole room.
/proc/condo_find_nearby_stash_candidates(turf/source, mob/living/exclude)
	var/list/candidates = list()
	for(var/mob/living/candidate in view(1, source))
		if(candidate == exclude)
			continue
		candidates += candidate
	return candidates

/// Nothing in this engine can block a placement before it lands, so this reacts after the fact: bounces `arrived`
/// back to its source, then to a nearby mob, then to the owner's lost & found, in that order, if accepting it
/// would exceed CONDO_APARTMENT_OBJECT_CAP.
/datum/controller/subsystem/apartments/proc/handle_condo_cap_arrival(turf/source, atom/movable/arrived, atom/old_loc)
	if(cap_bounce_in_progress || QDELETED(arrived) || !isobj(arrived))
		return
	var/obj/placed = arrived
	var/area/misc/condo/current_area = get_area(source)
	if(!istype(current_area) || isnull(current_area.owner_ckey))
		return
	var/container = current_area.owning_slot || current_area.reservation
	if(!container)
		return
	// A restore instantiates up to the cap's worth of objects back-to-back - never over it, so counting each one
	// (a full footprint scan per object) is pure waste.
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		if(slot.is_loading)
			return
	if(is_apartment_runtime_architecture(placed))
		return
	var/datum/apartment_persistence_result/admission = validate_apartment_admission(placed, old_loc, source)
	if(admission.classification == APARTMENT_PERSIST_TRANSIENT)
		return
	if(admission.classification == APARTMENT_PERSIST_ALLOWED)
		var/datum/apartment_save_state/state = get_apartment_save_state(container)
		if(state)
			attach_apartment_persistence_trackers(placed, state)
			mark_apartment_dirty(container, "object_admitted")
		return

	cap_bounce_in_progress = TRUE

	// Tier 1 - return to source.
	var/mob/living/origin_mob = isliving(old_loc) ? old_loc : null
	if(origin_mob)
		if(isitem(placed) && condo_try_stash_in_mob(placed, origin_mob))
			to_chat(origin_mob, (span_notice("[placed] is returned - this apartment cannot persist it safely ([admission.reason]).")))
			cap_bounce_in_progress = FALSE
			return
	else if(old_loc && !QDELETED(old_loc) && placed.forceMove(old_loc))
		placed.visible_message(span_warning("[placed] is sent back - this apartment cannot persist it safely ([admission.reason])!"))
		cap_bounce_in_progress = FALSE
		return

	// Tier 2 - stash on any other mob standing nearby.
	if(isitem(placed))
		for(var/mob/living/candidate as anything in condo_find_nearby_stash_candidates(source, origin_mob))
			if(!condo_try_stash_in_mob(placed, candidate))
				continue
			to_chat(candidate, (span_warning("[placed] is returned - this apartment cannot persist it safely ([admission.reason])!")))
			cap_bounce_in_progress = FALSE
			return

	// Tier 3 - the owner's lost & found.
	if(SSapartments.stash_lost_item(current_area.owner_ckey, current_area.owner_slot_index, placed))
		placed.visible_message(span_warning("[placed] can't fit - it's been sent to the apartment's mailbox for later retrieval!"))
		cap_bounce_in_progress = FALSE
		return

	// Absolute last resort - the lost & found is also full.
	var/turf/ejection_turf = resolve_apartment_exterior_turf(container) || find_safe_turf()
	if(ejection_turf)
		placed.forceMove(ejection_turf)
	placed.visible_message(span_warning("[placed] was ejected because this apartment cannot persist it safely ([admission.reason])."))
	log_runtime("Apartment ([current_area.owner_ckey]::[current_area.owner_slot_index]) rejected [placed.type] after arrival: [admission.reason].")
	cap_bounce_in_progress = FALSE

/// Whether `placed` should count against CONDO_APARTMENT_OBJECT_CAP right now - same predicate as what a save
/// would actually capture, so the live cap and the save-time cap can't drift apart.
/proc/counts_against_condo_cap(obj/placed)
	return condo_safe_to_persist(placed)

/// Runtime-only architecture is owned by the template/layout rather than the owner's content graph.
/proc/is_apartment_runtime_architecture(obj/placed)
	return is_apartment_shell_protected(placed) \
		|| is_district_block_architecture(placed) \
		|| istype(placed, /obj/structure/apartment_panel) \
		|| istype(placed, /obj/structure/apartment_mailbox)

/// Follows only object containment to a turf. Items carried by mobs are inventory, not apartment content.
/proc/get_apartment_content_turf(atom/location)
	var/atom/cursor = location
	while(isobj(cursor))
		cursor = cursor.loc
	return isturf(cursor) ? cursor : null

/datum/controller/subsystem/apartments/proc/container_for_owned_apartment_turf(turf/location)
	if(!location)
		return null
	var/area/misc/condo/current_area = get_area(location)
	if(!istype(current_area) || isnull(current_area.owner_ckey))
		return null
	var/container = current_area.owning_slot || current_area.reservation
	if(!container)
		return null
	if(!(location in get_apartment_turfs(container)))
		return null
	return container

/// Depth the incoming root will have after placement. A top-level turf placement is depth zero.
/proc/apartment_destination_depth(atom/new_loc)
	var/depth = 0
	var/atom/cursor = new_loc
	while(isobj(cursor))
		depth++
		cursor = cursor.loc
	return depth

/// Shared live-placement decision: destination graph without the moving subtree, followed by that subtree at its
/// prospective depth. Existing roots use budget-only traversal, avoiding get_save_vars() calls on every item.
/datum/controller/subsystem/apartments/proc/validate_apartment_admission(obj/root, atom/old_loc, atom/new_loc, obj/retiring_root)
	if(!root || QDELETED(root))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_UNKNOWN_TYPE)
	var/turf/destination_turf = get_apartment_content_turf(new_loc)
	var/container = container_for_owned_apartment_turf(destination_turf)
	if(!container)
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_ALLOWED, APARTMENT_PERSIST_REASON_ALLOWED)
	if(is_apartment_unload_in_progress(container))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_UNLOADING)
	var/top_level = isturf(new_loc)
	var/destination_depth = apartment_destination_depth(new_loc)

	if(isobj(new_loc))
		var/obj/destination_container = new_loc
		var/persistent_children = 0
		for(var/atom/existing_child as anything in destination_container.contents)
			if(existing_child == root || existing_child == retiring_root)
				continue
			var/datum/apartment_persistence_result/child_classification = persistence_policy.classify_live_atom(existing_child)
			if(child_classification.classification == APARTMENT_PERSIST_TRANSIENT)
				continue
			if(child_classification.classification != APARTMENT_PERSIST_ALLOWED)
				return child_classification
			persistent_children++
		if(persistent_children >= CONDO_CONTAINER_CONTENTS_CAP)
			return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_CHILD_CAP)

	var/datum/apartment_persistence_budget/budget = new
	var/list/visited = list()
	for(var/turf/current_turf as anything in get_apartment_turfs(container))
		for(var/obj/existing_root as anything in current_turf)
			if(is_multi_tile_object(existing_root) && existing_root.loc != current_turf)
				continue
			if(is_apartment_runtime_architecture(existing_root))
				continue
			var/datum/apartment_persistence_result/existing_classification = persistence_policy.classify_live_atom(existing_root)
			if(existing_classification.classification == APARTMENT_PERSIST_TRANSIENT)
				continue
			if(existing_classification.classification != APARTMENT_PERSIST_ALLOWED)
				return existing_classification
			var/datum/apartment_persistence_result/existing_result = persistence_policy.measure_live_subtree(existing_root, 0, TRUE, budget, visited, FALSE, retiring_root || root)
			if(existing_result.classification != APARTMENT_PERSIST_ALLOWED)
				return existing_result
	var/datum/apartment_persistence_result/incoming = persistence_policy.measure_live_subtree(root, destination_depth, top_level, budget, visited)
	if(incoming.classification != APARTMENT_PERSIST_ALLOWED)
		return incoming
	var/area/misc/condo/unit_area = get_area(destination_turf)
	var/datum/apartment_persistence_result/projection_result = new
	var/datum/apartment_snapshot/projected = capture_apartment_snapshot(unit_area.owner_ckey, unit_area.owner_slot_index, container, prospective_root = root, prospective_destination = new_loc, decision = projection_result, retiring_root = retiring_root)
	if(!projected)
		return projection_result
	qdel(projected)
	return incoming

/datum/controller/subsystem/apartments/proc/validate_apartment_container_insertion(obj/container, obj/inserted)
	if(!container || !inserted)
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_ALLOWED, APARTMENT_PERSIST_REASON_ALLOWED)
	return validate_apartment_admission(inserted, inserted.loc, container)

/// A bounded emergency destination outside the governed footprint.
/datum/controller/subsystem/apartments/proc/resolve_apartment_exterior_turf(container)
	var/list/footprint = get_apartment_turfs(container)
	if(!length(footprint))
		return null
	var/list/footprint_lookup = list()
	for(var/turf/current as anything in footprint)
		footprint_lookup[current] = TRUE
	for(var/turf/current as anything in footprint)
		for(var/direction in GLOB.cardinals)
			var/turf/candidate = get_step(current, direction)
			if(!candidate || footprint_lookup[candidate] || candidate.density || isspaceturf(candidate))
				continue
			return candidate
	return null

/// Only producer branches with an owner-local rollback boundary may construct in owned apartments.
/proc/apartment_unsupported_construction_is_denied(atom/destination, mob/user)
	var/area/misc/condo/unit_area = get_area(destination)
	if(!istype(unit_area) || (!unit_area.owner_ckey && !unit_area.owning_slot?.owner_ckey))
		return FALSE
	if(user)
		user.balloon_alert(user, "assemble outside the apartment")
	return TRUE

/// Cheap pre/post-delay check. The producer must still submit its actual finalized result to full admission.
/proc/apartment_construction_is_denied(atom/destination, result_type, mob/user, obj/retiring_root)
	var/container = SSapartments.container_for_owned_apartment_turf(get_apartment_content_turf(destination))
	if(!container)
		return FALSE
	var/datum/apartment_persistence_result/classification = SSapartments.persistence_policy.classify_saved_type(result_type)
	var/root_count = SSapartments.count_condo_persistable_objects(container)
	if(isturf(retiring_root?.loc) && SSapartments.container_for_owned_apartment_turf(retiring_root.loc) == container && counts_against_condo_cap(retiring_root))
		root_count--
	if(SSapartments.is_apartment_unload_in_progress(container) || classification.classification != APARTMENT_PERSIST_ALLOWED || root_count >= CONDO_APARTMENT_OBJECT_CAP)
		user?.balloon_alert(user, "apartment contents limit")
		return TRUE
	return FALSE

/// Audited single-result furniture. Constructors use get_turf/get_area; connect_loc/give_turf_traits rebind on
/// Moved. Other furniture (medical/rolling beds, operating tables, powered chairs, etc.) is not implied safe.
/proc/apartment_staged_furniture_type(result_type)
	var/static/list/exact_types = list(/obj/structure/chair, /obj/structure/table, /obj/structure/rack, /obj/structure/rack/shelf, /obj/structure/rack/skeletal, /obj/structure/bed)
	var/static/list/families = list(/obj/structure/chair/wood, /obj/structure/chair/comfy, /obj/structure/chair/office, /obj/structure/chair/stool, /obj/structure/chair/sofa, /obj/structure/table/wood, /obj/structure/table/glass)
	return (result_type in exact_types) || is_path_in_list(result_type, families)

// These are wall/stack/RCD-owned proc definitions, so the existing modular override mechanism can run before
// the original body. No TG attack/item/atom signal is added. building_checks/can_place run again after each delay.
/obj/item/stack/building_checks(mob/builder, datum/stack_recipe/recipe, multiplier)
	var/atom/destination = builder?.drop_location()
	if(!apartment_staged_furniture_type(recipe.result_type) && apartment_unsupported_construction_is_denied(destination, builder))
		return FALSE
	var/obj/retiring_root = !is_cyborg && amount == recipe.req_amount * multiplier ? src : null
	if(apartment_construction_is_denied(destination, recipe.result_type, builder, retiring_root))
		return FALSE
	return ..(builder, recipe, multiplier)

/obj/item/construction/rcd/rcd_create(atom/target, mob/user)
	if(mode != RCD_DECONSTRUCT && (mode != RCD_STRUCTURE || !apartment_staged_furniture_type(rcd_design_path)) && apartment_unsupported_construction_is_denied(target, user))
		return ITEM_INTERACT_BLOCKING
	return ..(target, user)

/obj/item/construction/rcd/can_place(atom/target, list/rcd_results, mob/user)
	if(rcd_results[RCD_DESIGN_MODE] != RCD_DECONSTRUCT)
		if((rcd_results[RCD_DESIGN_MODE] != RCD_STRUCTURE || !apartment_staged_furniture_type(rcd_results[RCD_DESIGN_PATH])) && apartment_unsupported_construction_is_denied(target, user))
			return FALSE
		if(apartment_construction_is_denied(target, rcd_results[RCD_DESIGN_PATH], user))
			return FALSE
	return ..(target, rcd_results, user)

/// Live count of everything currently counting against the outer object cap. Runs on every qualifying arrival in
/// an owned apartment, so it takes the turf list directly rather than building a full bounds list to read one field.
/datum/controller/subsystem/apartments/proc/count_condo_persistable_objects(container)
	var/list/footprint = get_apartment_turfs(container)
	if(!footprint)
		return 0
	var/count = 0
	for(var/turf/current_turf as anything in footprint)
		for(var/obj/placed as anything in current_turf)
			// Same multi-tile dedupe as the save-time scan, or one big object counts once per overlapped turf.
			if(is_multi_tile_object(placed) && placed.loc != current_turf)
				continue
			if(counts_against_condo_cap(placed))
				count++
	return count

/// The separate live per-container insertion cap - layered on top of (never replacing) each container's own base
/// max_slots/storage_capacity, and a no-op for anything not currently inside an owned apartment.
/proc/condo_container_insertion_allowed(obj/container, obj/inserted)
	var/datum/apartment_persistence_result/result = SSapartments?.validate_apartment_container_insertion(container, inserted)
	return !result || result.classification == APARTMENT_PERSIST_ALLOWED
