/// One owner/load generation's autosave state. All callbacks carry this generation and a weak container so an
/// unloaded apartment can never save a later load that happens to use the same owner key.
/datum/apartment_save_state
	var/datum/weakref/container_ref
	/// Exact server-private authority publication that created this loaded generation.
	var/datum/weakref/authority_database_ref
	var/authority_load_status
	var/list/authority_snapshot
	var/owner_key
	var/owner_ckey
	var/owner_slot_index
	var/load_generation
	var/revision = 0
	var/saved_revision = 0
	var/first_dirty_at
	var/last_dirty_at
	var/timer_id
	var/timer_due_at
	var/timer_revision
	var/retry_at
	var/save_in_progress = FALSE
	/// Typed result of the most recent attempted checkpoint boundary.
	var/checkpoint_failure_reason
	var/suppression_depth = 0
	var/unload_in_progress = FALSE
	/// Exact transaction capability owning unload_in_progress; the Boolean alone cannot prevent stale ABA release.
	var/datum/weakref/unload_guard_owner_ref
	var/last_fingerprint
	var/observed_fingerprint
	var/next_fingerprint_audit

/datum/apartment_save_state/New(container, owner_key, owner_ckey, owner_slot_index, load_generation)
	container_ref = container ? WEAKREF(container) : null
	src.owner_key = owner_key
	src.owner_ckey = owner_ckey
	src.owner_slot_index = owner_slot_index
	src.load_generation = load_generation
	next_fingerprint_audit = world.time + APARTMENT_FINGERPRINT_AUDIT_INTERVAL

/datum/apartment_save_state/Destroy()
	cancel_queued_timer()
	container_ref = null
	unload_guard_owner_ref = null
	authority_database_ref = null
	authority_snapshot = null
	return ..()

/// Virtual I/O/timer seams keep unit tests deterministic and prevent them from writing player data.
/datum/apartment_save_state/proc/capture_snapshot(datum/controller/subsystem/apartments/subsystem)
	return subsystem.capture_apartment_snapshot(owner_ckey, owner_slot_index, container_ref?.resolve(), null)

/datum/apartment_save_state/proc/commit_snapshot(datum/controller/subsystem/apartments/subsystem, datum/apartment_snapshot/snapshot)
	return subsystem.commit_apartment_snapshot(owner_ckey, owner_slot_index, snapshot)

/// Virtual seams keep the scheduler-only state-machine tests free of player I/O. Every real loaded state uses the
/// exact bound authority comparison and typed commit-result validation below.
/datum/apartment_save_state/proc/checkpoint_authority_matches(datum/controller/subsystem/apartments/subsystem)
	return subsystem.apartment_save_state_authority_matches(src)

/datum/apartment_save_state/proc/restore_checkpoint_authority_binding(
	datum/weakref/expected_database_ref,
	expected_load_status,
	list/expected_authority,
)
	authority_database_ref = expected_database_ref
	authority_load_status = expected_load_status
	authority_snapshot = expected_authority?.Copy()
	return FALSE

/datum/apartment_save_state/proc/accept_committed_snapshot_result(
	datum/controller/subsystem/apartments/subsystem,
	datum/apartment_content_store_result/result,
	datum/json_database/apartment_authority/expected_database,
	expected_load_status,
	datum/weakref/expected_database_ref,
	list/expected_authority,
	list/expected_record,
	expected_previous_generation,
)
	if(!result?.success \
		|| result.reason != APARTMENT_CONTENT_STORE_SUCCESS \
		|| result.recovered_previous \
		|| !expected_database \
		|| result.authority_database_ref?.resolve() != expected_database)
		return restore_checkpoint_authority_binding(expected_database_ref, expected_load_status, expected_authority)
	if(result.authority_load_status != expected_load_status \
		|| expected_database_ref?.resolve() != expected_database \
		|| authority_database_ref != expected_database_ref \
		|| authority_database_ref?.resolve() != expected_database \
		|| authority_load_status != expected_load_status \
		|| !deep_compare_list(authority_snapshot, expected_authority) \
		|| expected_database.get_load_status() != expected_load_status \
		|| subsystem.authority_registries[owner_key] != expected_database)
		return restore_checkpoint_authority_binding(expected_database_ref, expected_load_status, expected_authority)
	var/list/owner = subsystem.content_store.normalized_owner(owner_ckey, owner_slot_index)
	var/list/committed_backing = expected_database.get()?.Copy()
	var/committed_generation = result.authority?["current_generation"]
	if(!subsystem.content_store.is_valid_authority(result.authority, owner) \
		|| !subsystem.content_store.is_valid_authority(committed_backing, owner) \
		|| !deep_compare_list(result.authority, committed_backing) \
		|| !subsystem.content_store.is_valid_content_commit_transition(expected_authority, result.authority, owner) \
		|| !subsystem.authority_matches_district_assignment(committed_backing))
		return restore_checkpoint_authority_binding(expected_database_ref, expected_load_status, expected_authority)
	if(!isnum(expected_previous_generation) \
		|| committed_generation <= expected_previous_generation \
		|| committed_generation != committed_backing["current_generation"] \
		|| result.authority["previous_generation"] != expected_previous_generation \
		|| !subsystem.content_store.is_valid_content(result.content, committed_generation, owner["key"]) \
		|| !islist(expected_record?["objects"]) \
		|| !islist(expected_record?["turfs"]) \
		|| !islist(expected_record?[APARTMENT_RECORD_ENVIRONMENT]) \
		|| !deep_compare_list(result.content["objects"], expected_record["objects"]) \
		|| !deep_compare_list(result.content["turfs"], expected_record["turfs"]) \
		|| !deep_compare_list(result.content["environment"], expected_record[APARTMENT_RECORD_ENVIRONMENT]))
		return restore_checkpoint_authority_binding(expected_database_ref, expected_load_status, expected_authority)

	if(subsystem.bind_apartment_save_state_authority(src, expected_database, expected_load_status, committed_backing) \
		&& subsystem.apartment_save_state_authority_matches(src))
		return TRUE
	return restore_checkpoint_authority_binding(expected_database_ref, expected_load_status, expected_authority)

/datum/apartment_save_state/proc/start_timer(datum/controller/subsystem/apartments/subsystem, key, delay, captured_revision)
	var/datum/callback/timer_callback = CALLBACK(src, PROC_REF(forward_timer), subsystem, key, container_ref, load_generation, captured_revision)
	return addtimer(timer_callback, delay, TIMER_STOPPABLE)

/datum/apartment_save_state/proc/forward_timer(datum/controller/subsystem/apartments/subsystem, key, datum/weakref/weak_container, load_generation, captured_revision)
	subsystem.run_apartment_autosave(key, weak_container, load_generation, captured_revision)

/datum/apartment_save_state/proc/cancel_timer(timer_to_cancel)
	if(timer_to_cancel)
		deltimer(timer_to_cancel)

/datum/apartment_save_state/proc/cancel_queued_timer()
	if(timer_id)
		cancel_timer(timer_id)
	timer_id = null
	timer_due_at = null
	timer_revision = null

/datum/apartment_save_state/proc/reset_clean_timing()
	first_dirty_at = null
	last_dirty_at = null
	retry_at = null
	timer_due_at = null
	timer_revision = null

/// Runtime-only owner of one exact snapshot-to-physical-handoff capability. Serialized bytes remain in the
/// retained snapshot; every other field below is an in-round identity or private recovery artifact.
/datum/apartment_content_escrow
	var/datum/controller/subsystem/apartments/subsystem
	var/datum/weakref/transaction_ref
	var/datum/weakref/container_ref
	var/datum/weakref/save_state_ref
	var/datum/weakref/expected_transaction_container_ref
	var/datum/weakref/expected_state_container_ref
	var/datum/apartment_save_state/expected_save_state
	var/owner_ckey
	var/owner_slot_index
	var/owner_key
	var/expected_load_generation
	var/authenticated = FALSE
	var/lease_id
	var/phase
	var/configured = FALSE
	var/unload_mode_bound = FALSE
	var/expected_district_clear_only = FALSE
	var/datum/weakref/physical_plan_ref
	/// Strong plan evidence only after an unresolved escrow outlives its transaction.
	var/datum/apartment_physical_unload_plan/retained_unresolved_physical_plan
	var/datum/weakref/expected_physical_plan_container_ref
	var/expected_physical_plan_mode
	var/list/expected_physical_plan_footprint_ref
	var/list/expected_physical_plan_footprint
	var/datum/map_template/condo/expected_old_template
	var/turf/expected_old_bottom_left
	var/expected_physical_plan_rollback_fingerprint
	var/list/expected_physical_plan_rollback_record
	var/datum/map_template/condo/expected_vacant_template
	var/turf/expected_vacant_bottom_left
	var/list/expected_vacant_footprint_ref
	var/list/expected_vacant_footprint
	var/expected_retire_layout_after = FALSE
	var/physical_commit_started = FALSE
	var/success_cleanup_prepared = FALSE
	var/originals_destroyed = FALSE
	var/resolved = FALSE
	var/retained_as_unresolved = FALSE
	var/failure_reason
	var/list/failure_evidence = list()
	/// Monotonic evidence that an exact cleanup callback attempted an unauthorized nested or cross-root deletion.
	var/terminal_cleanup_violation_count = 0
	/// Preorder identities for transient runtime children deliberately excluded from serialized content.
	var/list/terminal_cleanup_ephemeral_atoms = list()
	/// Exact cleanup-only auxiliary REF -> live owner. Text keys survive legitimate HARDDEL_NOW null transitions.
	var/list/terminal_cleanup_auxiliary_owners_by_ref = list()
	/// An empty transient graph is still a frozen capture; callbacks may not expand it after cleanup begins.
	var/terminal_cleanup_ephemeral_graph_captured = FALSE
	/// Frozen, index-aligned exact identity ledger. Raw HARDDEL_NOW nulling is valid only with matching REF evidence.
	var/list/terminal_cleanup_registered_atoms = list()
	var/list/terminal_cleanup_registered_refs = list()
	var/list/terminal_cleanup_completed_harddel_refs = list()
	/// Targets whose complete Destroy chain ran before the explicit guard cancelled qdel. These torn-down husks are
	/// retained only as quarantined recovery evidence; production never invokes Destroy again or republishes them.
	var/list/terminal_cleanup_recovery_only_atoms = list()
	var/datum/apartment_snapshot/retained_snapshot
	var/list/authenticated_rollback_record
	var/authenticated_rollback_fingerprint
	/// Index-aligned with retained_snapshot.live_atoms, plus an exact strong atom -> tracker lookup.
	var/list/bound_trackers = list()
	var/list/bound_trackers_by_atom = list()
	/// One fixed isolation cell per retained root. Cells remain direct holder children in captured-root order.
	var/list/root_cells = list()
	var/list/root_cells_by_ref = list()
	/// Exact REF(root) -> root membership; reverse seizure and forward restoration keep this a suffix.
	var/list/seized_roots_by_ref = list()
	var/obj/effect/abstract/apartment_content_escrow_holder/holder
	/// Exact destination-side gate held from pre-evacuation until clean resolution or unresolved quarantine.
	var/datum/apartment_living_arrival_barrier/living_arrival_barrier
	/// Duplicate immutable identity edge: replacing the public barrier field during a callback must fail closed.
	var/datum/weakref/expected_living_arrival_barrier_ref
	/// Monotonic mode transition used only by a committed district-vacant-shell replacement.
	var/living_arrival_barrier_is_load_window = FALSE

/datum/apartment_content_escrow/New(initial_phase = APARTMENT_ESCROW_PHASE_BOUND)
	lease_id = GUID()
	phase = initial_phase
	holder = new(null)
	RegisterSignal(src, COMSIG_PREQDELETED, PROC_REF(block_delete_while_active))

/datum/apartment_content_escrow/Destroy()
	if(configured && !resolved)
		return QDEL_HINT_LETMELIVE
	subsystem?.unregister_terminal_cleanup_escrow(src)
	if(holder && !QDELETED(holder))
		if(length(holder.contents))
			return QDEL_HINT_LETMELIVE
		qdel(holder)
		holder = null
	QDEL_NULL(living_arrival_barrier)
	expected_living_arrival_barrier_ref = null
	living_arrival_barrier_is_load_window = FALSE
	QDEL_NULL(retained_snapshot)
	subsystem = null
	transaction_ref = null
	container_ref = null
	save_state_ref = null
	expected_transaction_container_ref = null
	expected_state_container_ref = null
	expected_save_state = null
	physical_plan_ref = null
	QDEL_NULL(retained_unresolved_physical_plan)
	expected_physical_plan_container_ref = null
	expected_physical_plan_footprint_ref = null
	expected_physical_plan_footprint = null
	expected_old_template = null
	expected_old_bottom_left = null
	expected_physical_plan_rollback_record = null
	expected_vacant_template = null
	expected_vacant_bottom_left = null
	expected_vacant_footprint_ref = null
	expected_vacant_footprint = null
	authenticated_rollback_record = null
	bound_trackers = null
	bound_trackers_by_atom = null
	root_cells = null
	root_cells_by_ref = null
	seized_roots_by_ref = null
	terminal_cleanup_ephemeral_atoms = null
	terminal_cleanup_auxiliary_owners_by_ref = null
	terminal_cleanup_registered_atoms = null
	terminal_cleanup_registered_refs = null
	terminal_cleanup_completed_harddel_refs = null
	terminal_cleanup_recovery_only_atoms = null
	failure_evidence = null
	return ..()

/datum/apartment_content_escrow/proc/block_delete_while_active(datum/source, force)
	SIGNAL_HANDLER
	if(configured && !resolved)
		return TRUE
	if(holder && !QDELETED(holder) && length(holder.contents))
		return TRUE

/datum/apartment_content_escrow/proc/record_failure_evidence(reason)
	failure_reason ||= reason || APARTMENT_UNLOAD_FAILURE_ESCROW
	failure_evidence += "[world.time]:[phase]:[reason || APARTMENT_UNLOAD_FAILURE_ESCROW]"

/datum/apartment_content_escrow/proc/record_terminal_cleanup_violation(reason)
	terminal_cleanup_violation_count++
	record_failure_evidence(reason || "terminal_cleanup_qdel_violation")

/// Returns TRUE even for living hidden under a QDELETED-but-still-referenced identity. These strong identity
/// lists intentionally outlive Destroy() until terminal success is published or administrator recovery disposes
/// the retained escrow.
/datum/apartment_content_escrow/proc/captured_cleanup_graph_contains_living()
	for(var/atom/movable/captured_atom as anything in retained_snapshot?.live_atoms)
		if(captured_atom && (isliving(captured_atom) \
			|| length(captured_atom.get_all_contents_type(/mob/living))))
			return TRUE
	for(var/atom/movable/ephemeral_atom as anything in terminal_cleanup_ephemeral_atoms)
		if(ephemeral_atom && (isliving(ephemeral_atom) \
			|| length(ephemeral_atom.get_all_contents_type(/mob/living))))
			return TRUE
	for(var/atom/movable/recovery_only_atom as anything in terminal_cleanup_recovery_only_atoms)
		if(recovery_only_atom && (isliving(recovery_only_atom) \
			|| length(recovery_only_atom.get_all_contents_type(/mob/living))))
			return TRUE
	return FALSE

/// Captures one runtime-only subtree in preorder. Every node must independently remain transient: a persistent
/// item hidden inside an ignored effect is evidence to retain, never collateral that terminal cleanup may delete.
/datum/apartment_content_escrow/proc/collect_terminal_cleanup_ephemeral_subtree(
	atom/movable/root,
	list/pending_atoms,
	list/visited_atoms,
	list/pending_auxiliary_owners,
)
	if(!root || QDELETED(root) || visited_atoms[root] \
		|| retained_snapshot.live_atoms_by_ref[REF(root)] \
		|| isliving(root))
		return FALSE
	var/datum/apartment_persistence_result/classification = subsystem.persistence_policy.classify_live_atom(root)
	if(classification.classification != APARTMENT_PERSIST_TRANSIENT)
		return FALSE
	visited_atoms[root] = TRUE
	pending_atoms += root
	if(!collect_terminal_cleanup_owned_auxiliaries(root, pending_atoms, visited_atoms, pending_auxiliary_owners))
		return FALSE
	for(var/atom/child as anything in root.contents)
		if(!ismovable(child) \
			|| !collect_terminal_cleanup_ephemeral_subtree(child, pending_atoms, visited_atoms, pending_auxiliary_owners))
			return FALSE
	return TRUE

/// Reuse the audited live ownership inventory without adding these runtime helpers to the persistence policy.
/// Only empty nullspace helpers enter this cleanup graph; a physical auxiliary needs a separate proven handoff.
/datum/apartment_content_escrow/proc/collect_terminal_cleanup_owned_auxiliaries(
	atom/movable/owner,
	list/pending_atoms,
	list/visited_atoms,
	list/pending_auxiliary_owners,
)
	var/list/dependencies = apartment_clear_owned_auxiliaries(owner)
	if(!islist(dependencies))
		return FALSE
	for(var/atom/movable/auxiliary as anything in dependencies)
		if(!auxiliary || QDELETED(auxiliary) || isliving(auxiliary) || !isnull(auxiliary.loc) \
			|| length(auxiliary.contents) || visited_atoms[auxiliary] \
			|| retained_snapshot.live_atoms_by_ref[REF(auxiliary)])
			return FALSE
		visited_atoms[auxiliary] = TRUE
		pending_atoms += auxiliary
		pending_auxiliary_owners[REF(auxiliary)] = owner
		if(!collect_terminal_cleanup_owned_auxiliaries(auxiliary, pending_atoms, visited_atoms, pending_auxiliary_owners))
			return FALSE
	return TRUE

/// Freezes every currently valid transient child before the first Destroy() callback. Later arrivals are absent
/// from the exact registry and therefore blocked rather than silently admitted to the deletion capability.
/datum/apartment_content_escrow/proc/capture_terminal_cleanup_ephemeral_graph()
	if(terminal_cleanup_ephemeral_graph_captured)
		return subsystem.terminal_cleanup_ephemeral_graph_registered(src)
	if(!subsystem.terminal_cleanup_escrow_registered(src))
		return FALSE
	var/list/pending_atoms = list()
	var/list/visited_atoms = list()
	var/list/pending_auxiliary_owners = list()
	for(var/atom/movable/persistent_parent as anything in retained_snapshot.live_atoms)
		if(!persistent_parent)
			return FALSE
		// A prephysical qdel may leave this exact registered identity already destroyed. Its Destroy has retired
		// ownership fields; do not recapture those as live auxiliaries. Still inspect every remaining child below it,
		// and keep the registry's unproven-null and living-descendant rejection unchanged.
		if(!QDELETED(persistent_parent) \
			&& !collect_terminal_cleanup_owned_auxiliaries(persistent_parent, pending_atoms, visited_atoms, pending_auxiliary_owners))
			return FALSE
		for(var/atom/child as anything in persistent_parent.contents)
			if(retained_snapshot.live_atoms_by_ref[REF(child)] == child)
				continue
			if(!ismovable(child) \
				|| !collect_terminal_cleanup_ephemeral_subtree(child, pending_atoms, visited_atoms, pending_auxiliary_owners))
				return FALSE
	if(!subsystem.register_terminal_cleanup_ephemeral_graph(src, pending_atoms))
		return FALSE
	terminal_cleanup_auxiliary_owners_by_ref = pending_auxiliary_owners.Copy()
	terminal_cleanup_ephemeral_graph_captured = TRUE
	return TRUE

/// Builds the exact owner/container/generation capability and binds every pre-existing manifest tracker. Binding is
/// transactional: no partially bound manifest or partially built cell set is allowed to escape this proc.
/datum/apartment_content_escrow/proc/configure(
	datum/controller/subsystem/apartments/expected_subsystem,
	datum/apartment_unload_transaction/transaction,
	datum/container,
	datum/apartment_save_state/state,
	datum/apartment_snapshot/snapshot,
	require_authenticated = TRUE,
)
	if(configured || resolved || phase != APARTMENT_ESCROW_PHASE_BOUND || !expected_subsystem || !transaction \
		|| QDELETED(transaction) || transaction.content_escrow != src || !container || QDELETED(container) \
		|| !state || QDELETED(state) || !snapshot || QDELETED(snapshot) || !holder || QDELETED(holder) \
		|| !isnull(holder.loc) || length(holder.contents) || !snapshot.manifest_complete)
		return FALSE
	subsystem = expected_subsystem
	transaction_ref = WEAKREF(transaction)
	container_ref = WEAKREF(container)
	save_state_ref = WEAKREF(state)
	expected_transaction_container_ref = transaction.container_ref
	expected_state_container_ref = state.container_ref
	expected_save_state = state
	owner_ckey = state.owner_ckey
	owner_slot_index = state.owner_slot_index
	owner_key = state.owner_key
	expected_load_generation = state.load_generation
	authenticated = require_authenticated
	retained_snapshot = snapshot

	if(owner_ckey != transaction.owner_ckey || owner_slot_index != transaction.owner_slot_index \
		|| owner_key != transaction.owner_key || expected_load_generation != transaction.expected_generation \
		|| !transaction.guard_capability_matches(TRUE) \
		|| transaction.guard_container_ref != transaction.container_ref \
		|| transaction.guard_save_state != state || transaction.guard_state_container_ref != state.container_ref \
		|| state.container_ref?.resolve() != container \
		|| !subsystem.verify_retained_snapshot_for_escrow(container, snapshot, null, null, FALSE, TRUE, authenticated))
		retained_snapshot = null
		return FALSE
	if(authenticated)
		if(snapshot.authenticated_owner_key != owner_key \
			|| snapshot.authenticated_generation != snapshot.authenticated_authority?["current_generation"] \
			|| !deep_compare_list(snapshot.authenticated_authority, state.authority_snapshot))
			retained_snapshot = null
			return FALSE
		authenticated_rollback_record = snapshot.build_authenticated_rollback_record(
			state.authority_snapshot,
			subsystem.content_store,
		)
		if(!islist(authenticated_rollback_record))
			retained_snapshot = null
			return FALSE
		var/encoded_rollback_record = json_encode(authenticated_rollback_record, JSON_PRETTY_PRINT)
		authenticated_rollback_fingerprint = rustg_hash_string(RUSTG_HASH_SHA256, encoded_rollback_record)
	else if(!isnull(snapshot.authenticated_generation) || !isnull(snapshot.authenticated_owner_key) \
		|| !isnull(snapshot.authenticated_authority))
		retained_snapshot = null
		return FALSE

	for(var/atom/expected_atom as anything in snapshot.live_atoms)
		var/datum/component/apartment_persistence_tracker/tracker = expected_atom?.GetComponent(/datum/component/apartment_persistence_tracker)
		if(!tracker || QDELETED(tracker) || tracker.parent != expected_atom \
			|| tracker.state_ref?.resolve() != state || tracker.owner_key != owner_key \
			|| tracker.load_generation != expected_load_generation \
			|| !tracker.bind_unload_lease(src, lease_id, phase))
			rollback_configuration()
			return FALSE
		bound_trackers += tracker
		bound_trackers_by_atom[expected_atom] = tracker

	for(var/root_index = 1; root_index <= length(snapshot.live_roots); root_index++)
		var/obj/root = snapshot.live_roots[root_index]
		var/obj/effect/abstract/apartment_content_escrow_cell/cell = new(holder)
		if(!cell || QDELETED(cell) || cell.loc != holder || length(cell.contents))
			rollback_configuration()
			return FALSE
		cell.escrow_ref = WEAKREF(src)
		cell.expected_root_ref = WEAKREF(root)
		cell.expected_root_reference_key = REF(root)
		cell.root_index = root_index
		root_cells += cell
		root_cells_by_ref[REF(root)] = cell

	if(!subsystem.register_active_apartment_content_escrow(transaction, src))
		rollback_configuration()
		return FALSE
	configured = TRUE
	if(!verify_integrity(APARTMENT_ESCROW_PHASE_BOUND))
		configured = FALSE
		rollback_configuration()
		return FALSE
	return TRUE

/datum/apartment_content_escrow/proc/rollback_configuration()
	var/datum/apartment_unload_transaction/transaction = transaction_ref?.resolve()
	if(subsystem && transaction)
		subsystem.unregister_active_apartment_content_escrow(transaction, src)
	for(var/datum/component/apartment_persistence_tracker/tracker as anything in bound_trackers)
		if(tracker && !QDELETED(tracker) && tracker.unload_lease_matches(src, lease_id, phase))
			tracker.clear_unload_lease(src, lease_id, phase, TRUE)
	for(var/obj/effect/abstract/apartment_content_escrow_cell/cell as anything in root_cells)
		if(cell && !QDELETED(cell) && !length(cell.contents))
			qdel(cell)
	bound_trackers = list()
	bound_trackers_by_atom = list()
	root_cells = list()
	root_cells_by_ref = list()
	seized_roots_by_ref = list()
	expected_living_arrival_barrier_ref = null
	living_arrival_barrier_is_load_window = FALSE
	terminal_cleanup_ephemeral_atoms = list()
	terminal_cleanup_auxiliary_owners_by_ref = list()
	terminal_cleanup_ephemeral_graph_captured = FALSE
	terminal_cleanup_registered_atoms = list()
	terminal_cleanup_registered_refs = list()
	terminal_cleanup_completed_harddel_refs = list()
	terminal_cleanup_recovery_only_atoms = list()
	authenticated_rollback_record = null
	authenticated_rollback_fingerprint = null
	retained_snapshot = null
	subsystem = null
	transaction_ref = null
	container_ref = null
	save_state_ref = null
	expected_transaction_container_ref = null
	expected_state_container_ref = null
	expected_save_state = null

/datum/apartment_content_escrow/proc/rollback_record_is_intact()
	if(!authenticated)
		return isnull(authenticated_rollback_record) && isnull(authenticated_rollback_fingerprint)
	if(!islist(authenticated_rollback_record) || !istext(authenticated_rollback_fingerprint) \
		|| !retained_snapshot || QDELETED(retained_snapshot) \
		|| retained_snapshot.authenticated_owner_key != owner_key \
		|| retained_snapshot.authenticated_generation != authenticated_rollback_record?["current_generation"] \
		|| !deep_compare_list(authenticated_rollback_record?["objects"], retained_snapshot.objects) \
		|| !deep_compare_list(authenticated_rollback_record?["turfs"], retained_snapshot.turfs) \
		|| !deep_compare_list(authenticated_rollback_record?[APARTMENT_RECORD_ENVIRONMENT], retained_snapshot.environment))
		return FALSE
	var/encoded_rollback_record = json_encode(authenticated_rollback_record, JSON_PRETTY_PRINT)
	return authenticated_rollback_fingerprint == rustg_hash_string(RUSTG_HASH_SHA256, encoded_rollback_record)

/// Exact ordered identity equality for bounded runtime capability lists. A content-equal replacement is still a
/// different mutable authority object and is rejected.
/proc/apartment_exact_identity_list_matches(list/current, list/expected_reference, list/frozen_values)
	if(current != expected_reference || !islist(current) || !islist(frozen_values) \
		|| length(current) != length(frozen_values))
		return FALSE
	for(var/index = 1; index <= length(frozen_values); index++)
		if(current[index] != frozen_values[index])
			return FALSE
	return TRUE

/// Binds the coordinator-selected mode exactly once, after checkpoint and before a physical planner can run.
/datum/apartment_content_escrow/proc/bind_transaction_mode(
	datum/apartment_unload_transaction/transaction,
	district_clear_only,
)
	if(unload_mode_bound || physical_plan_ref || phase != APARTMENT_ESCROW_PHASE_BOUND \
		|| subsystem?.resolve_active_apartment_content_escrow(transaction) != src \
		|| transaction_ref?.resolve() != transaction || transaction.content_escrow != src)
		return FALSE
	expected_district_clear_only = !!district_clear_only
	unload_mode_bound = TRUE
	return transaction.district_clear_only == expected_district_clear_only \
		&& transaction.unload_mode_configured

/// Freezes the exact plan datum, its container edge, all identity lists, and every mode-bearing field. Later
/// transaction phases consume this capability only after both a leading and trailing escrow integrity check.
/datum/apartment_content_escrow/proc/bind_physical_plan(
	datum/apartment_unload_transaction/transaction,
	datum/apartment_physical_unload_plan/plan,
)
	var/datum/container = container_ref?.resolve()
	if(!unload_mode_bound || physical_plan_ref || !transaction || !plan || QDELETED(plan) \
		|| transaction_ref?.resolve() != transaction || transaction.physical_plan != plan \
		|| transaction.district_clear_only != expected_district_clear_only \
		|| plan.container_ref?.resolve() != container || !islist(plan.footprint_turfs))
		return FALSE
	physical_plan_ref = WEAKREF(plan)
	expected_physical_plan_container_ref = plan.container_ref
	expected_physical_plan_mode = plan.mode
	expected_physical_plan_footprint_ref = plan.footprint_turfs
	expected_physical_plan_footprint = plan.footprint_turfs.Copy()
	expected_old_template = plan.old_template
	expected_old_bottom_left = plan.old_bottom_left
	expected_physical_plan_rollback_record = plan.authenticated_rollback_record
	expected_physical_plan_rollback_fingerprint = islist(plan.authenticated_rollback_record) \
		? rustg_hash_string(RUSTG_HASH_SHA256, json_encode(plan.authenticated_rollback_record, JSON_PRETTY_PRINT)) \
		: null
	expected_vacant_template = plan.vacant_template
	expected_vacant_bottom_left = plan.vacant_bottom_left
	expected_vacant_footprint_ref = plan.vacant_footprint
	expected_vacant_footprint = islist(plan.vacant_footprint) ? plan.vacant_footprint.Copy() : null
	expected_retire_layout_after = !!plan.retire_layout_after
	return physical_plan_capability_matches(transaction)

/datum/apartment_content_escrow/proc/phase_requires_living_arrival_barrier(expected_phase)
	var/static/list/barrier_phases = list(
		APARTMENT_ESCROW_PHASE_EVACUATING,
		APARTMENT_ESCROW_PHASE_SEIZING,
		APARTMENT_ESCROW_PHASE_SEIZED,
		APARTMENT_ESCROW_PHASE_RESTORING,
		APARTMENT_ESCROW_PHASE_PHYSICAL,
		APARTMENT_ESCROW_PHASE_METADATA,
		APARTMENT_ESCROW_PHASE_CLEANUP,
	)
	return expected_phase in barrier_phases

/datum/apartment_content_escrow/proc/acquire_living_arrival_barrier()
	if(living_arrival_barrier || expected_living_arrival_barrier_ref \
		|| living_arrival_barrier_is_load_window || phase != APARTMENT_ESCROW_PHASE_PREFLIGHTED)
		return FALSE
	var/datum/apartment_unload_transaction/transaction = transaction_ref?.resolve()
	if(!transaction_capability_matches(TRUE) || !physical_plan_capability_matches(transaction))
		return FALSE
	var/datum/container = container_ref?.resolve()
	var/turf/preferred_destination = subsystem.resolve_apartment_exterior_turf(container)
	var/datum/apartment_living_arrival_barrier/candidate = new(expected_physical_plan_footprint, preferred_destination)
	if(!candidate.is_intact(expected_physical_plan_footprint))
		qdel(candidate)
		return FALSE
	living_arrival_barrier = candidate
	expected_living_arrival_barrier_ref = WEAKREF(candidate)
	return expected_living_arrival_barrier_ref.resolve() == living_arrival_barrier

/datum/apartment_content_escrow/proc/living_arrival_barrier_matches(expected_phase, require_sealed = FALSE)
	if(living_arrival_barrier)
		if(expected_living_arrival_barrier_ref?.resolve() != living_arrival_barrier)
			return FALSE
	else if(expected_living_arrival_barrier_ref)
		return FALSE
	if(!phase_requires_living_arrival_barrier(expected_phase))
		return isnull(living_arrival_barrier) \
			|| (expected_phase == APARTMENT_ESCROW_PHASE_PREFLIGHTED \
				&& !living_arrival_barrier_is_load_window \
				&& !istype(living_arrival_barrier, /datum/apartment_living_arrival_barrier/living_only) \
				&& living_arrival_barrier.is_intact(expected_physical_plan_footprint) == TRUE)
	if(living_arrival_barrier_is_load_window)
		var/datum/apartment_living_arrival_barrier/living_only/load_window = living_arrival_barrier
		return expected_physical_plan_mode == "district_vacant_shell" \
			&& (expected_phase in list(APARTMENT_ESCROW_PHASE_PHYSICAL, APARTMENT_ESCROW_PHASE_METADATA, APARTMENT_ESCROW_PHASE_CLEANUP)) \
			&& load_window?.load_window_is_safe(expected_physical_plan_footprint) == TRUE
	if(istype(living_arrival_barrier, /datum/apartment_living_arrival_barrier/living_only))
		return FALSE
	return living_arrival_barrier?.is_intact(expected_physical_plan_footprint, require_sealed) == TRUE

/datum/apartment_content_escrow/proc/seal_living_arrival_barrier()
	return !living_arrival_barrier_is_load_window \
		&& phase == APARTMENT_ESCROW_PHASE_EVACUATING \
		&& living_arrival_barrier?.seal_after_evacuation(expected_physical_plan_footprint) == TRUE

/// The generic map loader must be able to delete ordinary nonliving atoms, so the sealed exclusive clear guard
/// cannot remain registered during a vacant-shell overlay. Construct and publish the immutable LIVING_ONLY
/// successor first, then synchronously retire the old authority. There is never an unguarded arrival interval.
/datum/apartment_content_escrow/proc/handoff_living_arrival_barrier_to_load_window()
	SHOULD_NOT_SLEEP(TRUE)
	var/datum/apartment_unload_transaction/transaction = transaction_ref?.resolve()
	var/datum/apartment_physical_unload_plan/plan = physical_plan_ref?.resolve()
	var/datum/container = container_ref?.resolve()
	var/datum/apartment_living_arrival_barrier/exclusive = living_arrival_barrier
	if(living_arrival_barrier_is_load_window || phase != APARTMENT_ESCROW_PHASE_PHYSICAL \
		|| !physical_commit_started || expected_physical_plan_mode != "district_vacant_shell" \
		|| plan?.mode != expected_physical_plan_mode || !container || QDELETED(container) \
		|| expected_living_arrival_barrier_ref?.resolve() != exclusive \
		|| !exclusive || istype(exclusive, /datum/apartment_living_arrival_barrier/living_only) \
		|| exclusive.is_secure_transaction_authority(expected_physical_plan_footprint) != TRUE \
		|| !transaction_capability_matches(TRUE) || !physical_plan_capability_matches(transaction))
		return FALSE

	var/turf/preferred_destination = subsystem.resolve_apartment_exterior_turf(container)
	var/datum/apartment_living_arrival_barrier/living_only/successor = new(
		expected_physical_plan_footprint,
		preferred_destination,
	)
	if(successor.load_window_is_safe(expected_physical_plan_footprint) != TRUE \
		|| expected_living_arrival_barrier_ref?.resolve() != exclusive \
		|| living_arrival_barrier != exclusive \
		|| exclusive.is_secure_transaction_authority(expected_physical_plan_footprint) != TRUE \
		|| !transaction_capability_matches(TRUE) || !physical_plan_capability_matches(transaction))
		qdel(successor)
		return FALSE

	// Publish the already-active successor before the old signal registrations are removed. These assignments and
	// retirement are all synchronous; a failure retains the successor and quarantines instead of reopening entry.
	living_arrival_barrier = successor
	expected_living_arrival_barrier_ref = WEAKREF(successor)
	living_arrival_barrier_is_load_window = TRUE
	if(exclusive.retire_after_success(expected_physical_plan_footprint) != TRUE)
		subsystem.retain_unresolved_living_arrival_barrier(exclusive, expected_physical_plan_footprint, "vacant shell load-window handoff")
		subsystem.retain_unresolved_living_arrival_barrier(successor, expected_physical_plan_footprint, "vacant shell load-window handoff successor")
		subsystem.quarantine_apartment_container(container, APARTMENT_UNLOAD_FAILURE_PROTECTION)
		return FALSE
	qdel(exclusive)
	if(!QDELETED(exclusive) || successor.load_window_is_safe(expected_physical_plan_footprint) != TRUE \
		|| expected_living_arrival_barrier_ref?.resolve() != successor \
		|| living_arrival_barrier != successor || !living_arrival_barrier_is_load_window \
		|| !transaction_capability_matches(TRUE) || !physical_plan_capability_matches(transaction))
		if(!QDELETED(exclusive))
			subsystem.retain_unresolved_living_arrival_barrier(exclusive, expected_physical_plan_footprint, "vacant shell load-window retirement")
		subsystem.retain_unresolved_living_arrival_barrier(successor, expected_physical_plan_footprint, "vacant shell load-window retirement successor")
		subsystem.quarantine_apartment_container(container, APARTMENT_UNLOAD_FAILURE_PROTECTION)
		return FALSE
	return TRUE

/datum/apartment_content_escrow/proc/physical_plan_capability_matches(datum/apartment_unload_transaction/transaction)
	var/datum/apartment_physical_unload_plan/plan = physical_plan_ref?.resolve()
	var/datum/container = container_ref?.resolve()
	if(!unload_mode_bound || !plan || QDELETED(plan) || transaction?.physical_plan != plan \
		|| transaction.district_clear_only != expected_district_clear_only \
		|| !transaction.unload_mode_configured \
		|| plan.container_ref != expected_physical_plan_container_ref \
		|| plan.container_ref?.resolve() != container || plan.mode != expected_physical_plan_mode \
		|| plan.old_template != expected_old_template || plan.old_bottom_left != expected_old_bottom_left \
		|| plan.authenticated_rollback_record != expected_physical_plan_rollback_record \
		|| plan.vacant_template != expected_vacant_template || plan.vacant_bottom_left != expected_vacant_bottom_left \
		|| !!plan.retire_layout_after != expected_retire_layout_after \
		|| !apartment_exact_identity_list_matches(
			plan.footprint_turfs,
			expected_physical_plan_footprint_ref,
			expected_physical_plan_footprint,
		))
		return FALSE
	if(isnull(expected_vacant_footprint))
		if(!isnull(plan.vacant_footprint))
			return FALSE
	else if(!apartment_exact_identity_list_matches(
		plan.vacant_footprint,
		expected_vacant_footprint_ref,
		expected_vacant_footprint,
	))
		return FALSE
	if(isnull(expected_physical_plan_rollback_record))
		return isnull(plan.authenticated_rollback_record) \
			&& isnull(expected_physical_plan_rollback_fingerprint)
	var/encoded_rollback_record = json_encode(plan.authenticated_rollback_record, JSON_PRETTY_PRINT)
	return istext(expected_physical_plan_rollback_fingerprint) \
		&& expected_physical_plan_rollback_fingerprint == rustg_hash_string(RUSTG_HASH_SHA256, encoded_rollback_record)

/// Callback-free cross-check of the duplicated transaction capability. `require_runtime_identity` is disabled only
/// after committed metadata deliberately qdels the save state; the registry, transaction, plan, and weakref
/// identities remain pinned throughout cleanup.
/datum/apartment_content_escrow/proc/transaction_capability_matches(require_runtime_identity = TRUE)
	var/datum/apartment_unload_transaction/transaction = transaction_ref?.resolve()
	var/datum/container = container_ref?.resolve()
	if(!transaction || QDELETED(transaction) \
		|| subsystem?.resolve_active_apartment_content_escrow(transaction) != src \
		|| !transaction.guard_capability_matches(require_runtime_identity) \
		|| transaction.content_escrow != src || transaction.subsystem != subsystem \
		|| transaction.owner_ckey != owner_ckey || transaction.owner_slot_index != owner_slot_index \
		|| transaction.owner_key != owner_key || transaction.expected_generation != expected_load_generation \
		|| transaction.container_ref != expected_transaction_container_ref \
		|| transaction.guard_container_ref != expected_transaction_container_ref \
		|| transaction.container_ref?.resolve() != container \
		|| transaction.save_state != expected_save_state || transaction.guard_save_state != expected_save_state \
		|| transaction.guard_state_container_ref != expected_state_container_ref)
		return FALSE
	if(unload_mode_bound)
		if(!transaction.unload_mode_configured \
			|| transaction.district_clear_only != expected_district_clear_only)
			return FALSE
	else if(transaction.unload_mode_configured || physical_plan_ref || transaction.physical_plan)
		return FALSE
	if(physical_plan_ref)
		if(!physical_plan_capability_matches(transaction))
			return FALSE
	else if(transaction.physical_plan)
		return FALSE
	if(!require_runtime_identity)
		return TRUE
	var/datum/apartment_save_state/state = save_state_ref?.resolve()
	return container && !QDELETED(container) && state && !QDELETED(state) \
		&& expected_save_state == state && transaction.save_state == state \
		&& state.container_ref == expected_state_container_ref \
		&& state.container_ref?.resolve() == container \
		&& state.unload_in_progress && state.owner_key == owner_key && state.owner_ckey == owner_ckey \
		&& state.owner_slot_index == owner_slot_index && state.load_generation == expected_load_generation \
		&& subsystem.apartment_save_state_matches(state, owner_key, expected_state_container_ref, expected_load_generation) \
		&& state.checkpoint_authority_matches(subsystem)

/datum/apartment_content_escrow/proc/verify_tracker_capabilities(
	expected_phase,
	require_runtime_identity,
	allow_recorded_violation,
	datum/apartment_evacuation_abort_operation/abort_operation = null,
)
	if(!islist(bound_trackers) || !islist(bound_trackers_by_atom) || !retained_snapshot \
		|| length(bound_trackers) != length(retained_snapshot.live_atoms) \
		|| length(bound_trackers_by_atom) != length(retained_snapshot.live_atoms))
		return FALSE
	var/datum/apartment_save_state/state = save_state_ref?.resolve()
	for(var/atom_index = 1; atom_index <= length(retained_snapshot.live_atoms); atom_index++)
		var/atom/expected_atom = retained_snapshot.live_atoms[atom_index]
		var/datum/component/apartment_persistence_tracker/tracker = bound_trackers[atom_index]
		if(!expected_atom || QDELETED(expected_atom) || !tracker || QDELETED(tracker) \
			|| tracker.parent != expected_atom || expected_atom.GetComponent(/datum/component/apartment_persistence_tracker) != tracker \
			|| bound_trackers_by_atom[expected_atom] != tracker \
			|| tracker.owner_key != owner_key || tracker.load_generation != expected_load_generation \
			|| !tracker.unload_lease_matches(src, lease_id, expected_phase) \
			|| (tracker.has_unload_move_operation_state() \
				&& (!abort_operation || !abort_operation.permits_tracker_move_state(tracker))) \
			|| (!allow_recorded_violation && tracker.unload_lease_has_violation(src, lease_id, expected_phase)))
			return FALSE
		if(require_runtime_identity && tracker.state_ref?.resolve() != state)
			return FALSE
	return TRUE

/// Identity/parent/location verifier for hybrid and fully seized states. Arbitrary item implementations may change
/// loc-sensitive state merely by entering nullspace, so canonical vars are deliberately checked only with zero
/// seized roots (before seizure and after restoration).
/datum/apartment_content_escrow/proc/verify_structural_integrity(
	expected_phase,
	require_no_living_mobs_under_roots,
	physical_footprint_unmutated,
	require_runtime_identity,
	allow_recorded_violation,
	atom/allowed_root,
	atom/allowed_observed_source,
	atom/allowed_destination,
	datum/apartment_evacuation_abort_operation/abort_operation = null,
)
	if(!configured || resolved || phase != expected_phase || !subsystem || !retained_snapshot \
		|| QDELETED(retained_snapshot) || !retained_snapshot.manifest_complete \
		|| !holder || QDELETED(holder) || !isnull(holder.loc) \
		|| !islist(root_cells) || !islist(root_cells_by_ref) || !islist(seized_roots_by_ref) \
		|| length(root_cells) != length(retained_snapshot.live_roots) \
		|| length(root_cells_by_ref) != length(retained_snapshot.live_roots) \
		|| length(retained_snapshot.live_atoms) != length(retained_snapshot.live_atoms_by_ref) \
		|| length(retained_snapshot.live_atoms) != length(retained_snapshot.live_original_locs_by_ref) \
		|| length(retained_snapshot.live_atoms) != length(retained_snapshot.live_parent_refs_by_ref) \
		|| length(retained_snapshot.live_atoms) != length(retained_snapshot.live_sibling_ordinals_by_ref) \
		|| length(holder.contents) != length(root_cells) \
		|| !rollback_record_is_intact() \
		|| !verify_tracker_capabilities(expected_phase, require_runtime_identity, allow_recorded_violation, abort_operation))
		return FALSE

	var/list/root_lookup = list()
	var/list/expected_unseized_roots = list()
	var/seized_count = 0
	var/seized_suffix_started = FALSE
	for(var/root_index = 1; root_index <= length(retained_snapshot.live_roots); root_index++)
		var/obj/root = retained_snapshot.live_roots[root_index]
		var/reference_key = root ? REF(root) : null
		var/obj/effect/abstract/apartment_content_escrow_cell/cell = root_cells[root_index]
		if(!root || QDELETED(root) || !reference_key || root_lookup[reference_key] \
			|| retained_snapshot.live_atoms_by_ref[reference_key] != root \
			|| !cell || QDELETED(cell) || holder.contents[root_index] != cell || cell.loc != holder \
			|| cell.escrow_ref?.resolve() != src || cell.expected_root_ref?.resolve() != root \
			|| cell.expected_root_reference_key != reference_key || cell.root_index != root_index \
			|| root_cells_by_ref[reference_key] != cell)
			return FALSE
		root_lookup[reference_key] = root
		var/root_is_seized = seized_roots_by_ref[reference_key] == root
		if(root_is_seized)
			seized_suffix_started = TRUE
			seized_count++
			if(length(cell.contents) != 1 || cell.contents[1] != root || root.loc != cell)
				return FALSE
		else
			if(seized_suffix_started || length(cell.contents))
				return FALSE
			var/turf/original_turf = retained_snapshot.live_original_locs_by_ref[reference_key]
			if(root == allowed_root)
				if(!allowed_observed_source || QDELETED(allowed_observed_source) || !allowed_destination \
					|| allowed_observed_source == allowed_destination || root.loc != allowed_observed_source)
					return FALSE
			else if(!original_turf || QDELETED(original_turf) || root.loc != original_turf)
				return FALSE
			expected_unseized_roots += root
		if(require_no_living_mobs_under_roots && length(root.get_all_contents_type(/mob/living)))
			return FALSE
	if(seized_count != length(seized_roots_by_ref))
		return FALSE
	for(var/reference_key in seized_roots_by_ref)
		if(root_lookup[reference_key] != seized_roots_by_ref[reference_key])
			return FALSE

	for(var/atom/expected_atom as anything in retained_snapshot.live_atoms)
		if(!expected_atom || QDELETED(expected_atom) || retained_snapshot.live_atoms_by_ref[REF(expected_atom)] != expected_atom)
			return FALSE
		var/reference_key = REF(expected_atom)
		var/obj/root = root_lookup[reference_key]
		if(root)
			continue
		var/atom/original_parent = retained_snapshot.live_original_locs_by_ref[reference_key]
		if(expected_atom == allowed_root)
			if(!allowed_observed_source || QDELETED(allowed_observed_source) || !allowed_destination \
				|| allowed_observed_source == allowed_destination || expected_atom.loc != allowed_observed_source)
				return FALSE
			continue
		if(!original_parent || QDELETED(original_parent) || expected_atom.loc != original_parent \
			|| retained_snapshot.live_parent_refs_by_ref[reference_key] != REF(original_parent))
			return FALSE
		var/observed_ordinal = 0
		var/matched_expected = FALSE
		for(var/atom/sibling as anything in original_parent.contents)
			if(retained_snapshot.live_parent_refs_by_ref[REF(sibling)] != REF(original_parent))
				continue
			observed_ordinal++
			if(sibling == expected_atom)
				matched_expected = observed_ordinal == retained_snapshot.live_sibling_ordinals_by_ref[reference_key]
				break
		if(!matched_expected)
			return FALSE

	// Every captured container must still expose exactly its captured persistent children in captured order. This
	// catches direct-loc insertion of an extra persistent descendant without consulting loc-sensitive save vars.
	var/list/expected_child_counts_by_parent_ref = list()
	for(var/atom/captured_child as anything in retained_snapshot.live_atoms)
		var/captured_parent_reference_key = retained_snapshot.live_parent_refs_by_ref[REF(captured_child)]
		if(retained_snapshot.live_atoms_by_ref[captured_parent_reference_key])
			expected_child_counts_by_parent_ref[captured_parent_reference_key] = \
				(expected_child_counts_by_parent_ref[captured_parent_reference_key] || 0) + 1
	for(var/atom/expected_parent as anything in retained_snapshot.live_atoms)
		var/observed_child_ordinal = 0
		for(var/atom/child as anything in expected_parent.contents)
			var/datum/apartment_persistence_result/classification = subsystem.persistence_policy.classify_live_atom(child)
			if(classification.classification == APARTMENT_PERSIST_TRANSIENT)
				continue
			if(classification.classification != APARTMENT_PERSIST_ALLOWED)
				return FALSE
			observed_child_ordinal++
			if(retained_snapshot.live_atoms_by_ref[REF(child)] != child \
				|| retained_snapshot.live_parent_refs_by_ref[REF(child)] != REF(expected_parent) \
				|| retained_snapshot.live_sibling_ordinals_by_ref[REF(child)] != observed_child_ordinal)
				return FALSE
		var/expected_child_count = expected_child_counts_by_parent_ref[REF(expected_parent)] || 0
		if(observed_child_ordinal != expected_child_count)
			return FALSE

	if(physical_footprint_unmutated)
		var/datum/container = container_ref?.resolve()
		if(!container || QDELETED(container) \
			|| !subsystem.verify_retained_snapshot_footprint_roots(subsystem.resolve_apartment_bounds(container), expected_unseized_roots))
			return FALSE
	else if(!allowed_root && seized_count != length(retained_snapshot.live_roots))
		return FALSE
	return TRUE

/// During reverse-order seizure, callbacks from a root already moved into its cell can still mutate a later,
/// reachable root or the apartment finishes. Recanonicalize every root that remains on-turf against its exact
/// retained entry; seized roots are deliberately excluded because entering nullspace may change loc-sensitive
/// implementation state, and their committed bytes are already immutable in retained_snapshot.
/datum/apartment_content_escrow/proc/verify_unseized_canonical_integrity()
	var/datum/container = container_ref?.resolve()
	var/list/bounds = subsystem?.resolve_apartment_bounds(container)
	if(!container || QDELETED(container) || !bounds || !retained_snapshot || QDELETED(retained_snapshot))
		return FALSE
	var/datum/apartment_persistence_budget/budget = new
	var/list/visited = list()
	for(var/root_index = 1; root_index <= length(retained_snapshot.live_roots); root_index++)
		var/obj/root = retained_snapshot.live_roots[root_index]
		if(seized_roots_by_ref[REF(root)] == root)
			continue
		var/list/saved_entry = retained_snapshot.objects[root_index]
		var/datum/apartment_persistence_result/result = subsystem.persistence_policy.measure_live_subtree(
			root,
			0,
			TRUE,
			budget,
			visited,
		)
		if(result.classification != APARTMENT_PERSIST_ALLOWED || !islist(result.canonical_entry) \
			|| !islist(saved_entry))
			return FALSE
		result.canonical_entry["offset_x"] = saved_entry["offset_x"]
		result.canonical_entry["offset_y"] = saved_entry["offset_y"]
		if(!deep_compare_list(result.canonical_entry, saved_entry))
			return FALSE
	return subsystem.verify_retained_snapshot_finishes_and_environment(bounds, retained_snapshot)

/datum/apartment_content_escrow/proc/verify_integrity(
	expected_phase,
	require_no_living_mobs_under_roots = FALSE,
	physical_footprint_unmutated = TRUE,
	require_runtime_identity = TRUE,
	allow_recorded_violation = FALSE,
	atom/allowed_root = null,
	atom/allowed_observed_source = null,
	atom/allowed_destination = null,
	datum/apartment_evacuation_abort_operation/abort_operation = null,
)
	if(!transaction_capability_matches(require_runtime_identity) \
		|| !living_arrival_barrier_matches(expected_phase, require_no_living_mobs_under_roots))
		return FALSE
	if(!verify_structural_integrity(
		expected_phase,
		require_no_living_mobs_under_roots,
		physical_footprint_unmutated,
		require_runtime_identity,
		allow_recorded_violation,
		allowed_root,
		allowed_observed_source,
		allowed_destination,
		abort_operation,
	))
		return FALSE
	var/canonical_matches = TRUE
	if(physical_footprint_unmutated)
		var/datum/container = container_ref?.resolve()
		if(!length(seized_roots_by_ref))
			canonical_matches = container && !QDELETED(container) \
				&& subsystem.verify_retained_snapshot_for_escrow(
					container,
					retained_snapshot,
					null,
					null,
					require_no_living_mobs_under_roots,
					TRUE,
					authenticated,
				)
		else
			canonical_matches = verify_unseized_canonical_integrity()
	if(!canonical_matches)
		return FALSE
	// Every canonicalization hook is callback-capable. Recheck both duplicated authority and exact structure after
	// the final hook so a successful return never carries a redirected plan/container or a moved retained atom.
	return transaction_capability_matches(require_runtime_identity) \
		&& living_arrival_barrier_matches(expected_phase, require_no_living_mobs_under_roots) \
		&& verify_structural_integrity(
			expected_phase,
			require_no_living_mobs_under_roots,
			physical_footprint_unmutated,
			require_runtime_identity,
			allow_recorded_violation,
			allowed_root,
			allowed_observed_source,
			allowed_destination,
			abort_operation,
		)

/// Abort-only authority check for one exact retained root whose loc was changed by the evacuation callback. The
/// deviation is admitted for this identity/source/destination tuple only; the canonical and full-footprint checks
/// remain mandatory immediately after the restore move.
/datum/apartment_content_escrow/proc/verify_evacuation_abort_authority(
	atom/movable/target,
	atom/observed_source,
	atom/captured_destination,
	atom/current_location,
	datum/apartment_evacuation_abort_operation/abort_operation = null,
)
	SHOULD_NOT_SLEEP(TRUE)
	current_location ||= observed_source
	var/reference_key = target ? REF(target) : null
	var/datum/component/apartment_persistence_tracker/tracker = \
		(target && islist(bound_trackers_by_atom)) ? bound_trackers_by_atom[target] : null
	var/displaced_state = current_location == observed_source
	var/restored_state = current_location == captured_destination
	return configured && !resolved && phase == APARTMENT_ESCROW_PHASE_EVACUATING \
		&& target && !QDELETED(target) && observed_source && !QDELETED(observed_source) \
		&& captured_destination && !QDELETED(captured_destination) && observed_source != captured_destination \
		&& current_location == target.loc && (current_location == observed_source || current_location == captured_destination) \
		&& retained_snapshot && !QDELETED(retained_snapshot) && retained_snapshot.manifest_complete \
		&& retained_snapshot.live_atoms_by_ref[reference_key] == target \
		&& retained_snapshot.live_original_locs_by_ref[reference_key] == captured_destination \
		&& transaction_capability_matches(TRUE) \
		&& tracker && !QDELETED(tracker) && tracker.parent == target \
		&& target.GetComponent(/datum/component/apartment_persistence_tracker) == tracker \
		&& tracker.unload_lease_matches(src, lease_id, APARTMENT_ESCROW_PHASE_EVACUATING) \
		&& ((displaced_state && verify_integrity(
			APARTMENT_ESCROW_PHASE_EVACUATING,
			FALSE,
			FALSE,
			TRUE,
			TRUE,
			target,
			observed_source,
			captured_destination,
			abort_operation,
		)) || (restored_state && verify_integrity(
			APARTMENT_ESCROW_PHASE_EVACUATING,
			FALSE,
			TRUE,
			TRUE,
			TRUE,
			null,
			null,
			null,
			abort_operation,
		)))

/// Used by recursive occupant evacuation to reject choosing a captured furnishing as the occupant's moved root.
/datum/apartment_content_escrow/proc/has_persistent_ancestor(atom/movable/target)
	if(!target || QDELETED(target) || !retained_snapshot || QDELETED(retained_snapshot))
		return TRUE
	var/list/visited = list()
	var/atom/current = target.loc
	while(current && !isturf(current))
		if(visited[current])
			return TRUE
		visited[current] = TRUE
		if(retained_snapshot.live_atoms_by_ref[REF(current)] == current)
			return TRUE
		current = current.loc
	return FALSE

/// Fail-closed ownership predicate used by evacuation rollback. A tracker-map edge is enough to claim the atom even
/// if hostile mutation damaged the parallel snapshot lookup; callers must never downgrade such an atom to an
/// ordinary forceMove merely because the rest of its capability is no longer valid.
/datum/apartment_content_escrow/proc/claims_retained_atom_for_unload(atom/movable/target)
	SHOULD_NOT_SLEEP(TRUE)
	if(!target || !configured || resolved)
		return FALSE
	if(islist(bound_trackers_by_atom) && bound_trackers_by_atom[target])
		return TRUE
	if(!retained_snapshot || QDELETED(retained_snapshot) || !islist(retained_snapshot.live_atoms_by_ref))
		return FALSE
	return retained_snapshot.live_atoms_by_ref[REF(target)] == target

/// The only pre-physical recovery path for a retained atom that an implementation-owned evacuation callback moved
/// by assigning loc directly. It is deliberately fixed to EVACUATING and to the atom's captured parent: the caller
/// supplies the observed source and captured destination, but this escrow independently proves both against the
/// authenticated identity manifest before granting one exact tracker forceMove. Recorded lease violations are
/// tolerated only because this proc is already abort recovery; every ordinary or forward handoff stays fail-closed.
/datum/apartment_content_escrow/proc/restore_escaped_atom_for_evacuation_abort(
	atom/movable/target,
	atom/observed_source,
	atom/captured_destination,
	list/extra_barriers,
	datum/apartment_evacuation_batch/evacuation_batch,
	list/frozen_move_plan,
)
	SHOULD_NOT_SLEEP(TRUE)
	var/datum/apartment_unload_transaction/transaction = transaction_ref?.resolve()
	var/datum/container = container_ref?.resolve()
	var/datum/apartment_save_state/state = save_state_ref?.resolve()
	var/reference_key = target ? REF(target) : null
	var/datum/component/apartment_persistence_tracker/tracker = \
		(target && islist(bound_trackers_by_atom)) ? bound_trackers_by_atom[target] : null
	if(!configured || resolved || physical_commit_started || phase != APARTMENT_ESCROW_PHASE_EVACUATING \
		|| !evacuation_batch || !evacuation_batch.authority_is_intact() || !islist(frozen_move_plan) \
		|| !transaction_capability_matches(TRUE) \
		|| !transaction || !transaction.prepared || transaction.finalized \
		|| !container || QDELETED(container) || !state || QDELETED(state) || state != expected_save_state \
		|| !retained_snapshot || QDELETED(retained_snapshot) || !retained_snapshot.manifest_complete \
		|| !rollback_record_is_intact() || !target || QDELETED(target) \
		|| retained_snapshot.live_atoms_by_ref[reference_key] != target \
		|| retained_snapshot.live_original_locs_by_ref[reference_key] != captured_destination \
		|| retained_snapshot.live_parent_refs_by_ref[reference_key] != REF(captured_destination) \
		|| !observed_source || QDELETED(observed_source) || target.loc != observed_source \
		|| !captured_destination || QDELETED(captured_destination) || observed_source == captured_destination \
		|| !tracker || QDELETED(tracker) || tracker.parent != target \
		|| target.GetComponent(/datum/component/apartment_persistence_tracker) != tracker \
		|| !tracker.unload_lease_matches(src, lease_id, APARTMENT_ESCROW_PHASE_EVACUATING) \
		|| !verify_tracker_capabilities(APARTMENT_ESCROW_PHASE_EVACUATING, TRUE, TRUE) \
		|| evacuation_batch.plan_for(target) != frozen_move_plan)
		record_failure_evidence("evacuation_abort_restore_precondition_failed")
		return FALSE
	var/datum/apartment_evacuation_abort_operation/abort_operation = new(
		owner_subsystem = SSapartments,
		owner_batch = evacuation_batch,
		owner_move_plan = frozen_move_plan,
		moving_root = target,
		source = observed_source,
		destination = captured_destination,
		content_escrow_set = evacuation_batch.content_escrows,
		guard_set = islist(extra_barriers) ? extra_barriers : list(),
		allowed_escrow = src,
	)
	if(!abort_operation || !abort_operation.begin())
		if(abort_operation)
			qdel(abort_operation)
		record_failure_evidence("evacuation_abort_restore_operation_precondition_failed")
		return FALSE
	var/move_result
	var/exception/move_error
	try
		move_result = tracker.force_move_with_unload_lease(
			src,
			lease_id,
			APARTMENT_ESCROW_PHASE_EVACUATING,
			observed_source,
			captured_destination,
			APARTMENT_ESCROW_ACTION_EVACUATION_ABORT_RESTORE,
			abort_operation.nonce,
			TRUE,
		)
	catch(var/exception/error)
		move_error = error
	var/operation_succeeded = !move_error && abort_operation.finish(move_result)
	qdel(abort_operation)
	if(move_error || !operation_succeeded || QDELETED(target) || target.loc != captured_destination \
		|| !transaction_capability_matches(TRUE) \
		|| !verify_tracker_capabilities(APARTMENT_ESCROW_PHASE_EVACUATING, TRUE, TRUE) \
		|| !verify_integrity(APARTMENT_ESCROW_PHASE_EVACUATING, FALSE, TRUE, TRUE, TRUE))
		record_failure_evidence("evacuation_abort_restore_move_failed")
		return FALSE
	return TRUE

/// Transactional phase CAS across the complete tracker set. A failed partial advance is synchronously reversed.
/datum/apartment_content_escrow/proc/transition_phase(
	old_phase,
	new_phase,
	allow_recorded_violation = FALSE,
	require_runtime_identity = TRUE,
)
	if(phase != old_phase || isnull(new_phase) || old_phase == new_phase \
		|| !verify_tracker_capabilities(old_phase, require_runtime_identity, allow_recorded_violation))
		return FALSE
	if(!length(bound_trackers))
		phase = new_phase
		return TRUE
	var/list/transitioned = list()
	for(var/datum/component/apartment_persistence_tracker/tracker as anything in bound_trackers)
		if(!tracker.transition_unload_lease_phase(src, lease_id, old_phase, new_phase, allow_recorded_violation))
			for(var/rollback_index = length(transitioned); rollback_index >= 1; rollback_index--)
				var/datum/component/apartment_persistence_tracker/advanced = transitioned[rollback_index]
				advanced.transition_unload_lease_phase(src, lease_id, new_phase, old_phase, TRUE)
			record_failure_evidence("phase_transition_failed_[old_phase]_to_[new_phase]")
			return FALSE
		transitioned += tracker
	return phase == new_phase

/datum/apartment_content_escrow/proc/seize_roots()
	if(!verify_integrity(phase, TRUE, TRUE) \
		|| !transition_phase(phase, APARTMENT_ESCROW_PHASE_SEIZING) \
		|| !verify_integrity(APARTMENT_ESCROW_PHASE_SEIZING, TRUE, TRUE))
		return FALSE
	for(var/root_index = length(retained_snapshot.live_roots); root_index >= 1; root_index--)
		var/obj/root = retained_snapshot.live_roots[root_index]
		var/reference_key = REF(root)
		var/turf/original_turf = retained_snapshot.live_original_locs_by_ref[reference_key]
		var/obj/effect/abstract/apartment_content_escrow_cell/cell = root_cells_by_ref[reference_key]
		var/datum/component/apartment_persistence_tracker/tracker = bound_trackers_by_atom[root]
		if(!tracker.force_move_with_unload_lease(
			src,
			lease_id,
			APARTMENT_ESCROW_PHASE_SEIZING,
			original_turf,
			cell,
			APARTMENT_ESCROW_ACTION_SEIZE,
			GUID(),
		))
			return FALSE
		seized_roots_by_ref[reference_key] = root
		if(!verify_integrity(APARTMENT_ESCROW_PHASE_SEIZING, TRUE, TRUE))
			return FALSE
	if(!transition_phase(APARTMENT_ESCROW_PHASE_SEIZING, APARTMENT_ESCROW_PHASE_SEIZED) \
		|| !verify_integrity(APARTMENT_ESCROW_PHASE_SEIZED, TRUE, TRUE))
		return FALSE
	return TRUE

/datum/apartment_content_escrow/proc/restore_original_roots()
	if(physical_commit_started || !length(seized_roots_by_ref) \
		|| !verify_structural_integrity(phase, FALSE, TRUE, TRUE, TRUE) \
		|| !transition_phase(phase, APARTMENT_ESCROW_PHASE_RESTORING, TRUE) \
		|| !verify_structural_integrity(APARTMENT_ESCROW_PHASE_RESTORING, FALSE, TRUE, TRUE, TRUE))
		return FALSE
	for(var/root_index = 1; root_index <= length(retained_snapshot.live_roots); root_index++)
		var/obj/root = retained_snapshot.live_roots[root_index]
		var/reference_key = REF(root)
		if(seized_roots_by_ref[reference_key] != root)
			continue
		var/obj/effect/abstract/apartment_content_escrow_cell/cell = root_cells_by_ref[reference_key]
		var/turf/original_turf = retained_snapshot.live_original_locs_by_ref[reference_key]
		var/datum/component/apartment_persistence_tracker/tracker = bound_trackers_by_atom[root]
		if(!tracker.force_move_with_unload_lease(
			src,
			lease_id,
			APARTMENT_ESCROW_PHASE_RESTORING,
			cell,
			original_turf,
			APARTMENT_ESCROW_ACTION_RESTORE,
			GUID(),
			TRUE,
		))
			return FALSE
		seized_roots_by_ref.Remove(reference_key)
		if(!verify_structural_integrity(APARTMENT_ESCROW_PHASE_RESTORING, FALSE, TRUE, TRUE, TRUE))
			return FALSE
	return verify_integrity(APARTMENT_ESCROW_PHASE_RESTORING, FALSE, TRUE, TRUE, TRUE)

/datum/apartment_content_escrow/proc/clear_all_tracker_leases(expected_phase, allow_recorded_violation = FALSE)
	if(!verify_tracker_capabilities(expected_phase, TRUE, allow_recorded_violation))
		return FALSE
	for(var/datum/component/apartment_persistence_tracker/tracker as anything in bound_trackers)
		if(!tracker.clear_unload_lease(src, lease_id, expected_phase, allow_recorded_violation))
			record_failure_evidence("lease_clear_failed")
			return FALSE
	return TRUE

/datum/apartment_content_escrow/proc/destroy_empty_cells_and_holder()
	for(var/obj/effect/abstract/apartment_content_escrow_cell/cell as anything in root_cells)
		if(!cell || QDELETED(cell) || length(cell.contents))
			return FALSE
	for(var/obj/effect/abstract/apartment_content_escrow_cell/cell as anything in root_cells)
		qdel(cell)
		if(!QDELETED(cell))
			return FALSE
	if(!holder || QDELETED(holder) || length(holder.contents))
		return FALSE
	qdel(holder)
	if(!QDELETED(holder))
		return FALSE
	holder = null
	return TRUE

/// Deletes one exact registered identity through a single-use token and an explicitly bound post-Destroy guard.
/// No identity is reconstructed after Destroy; HARDDEL_NOW removes its registry entry in the callback itself.
/datum/apartment_content_escrow/proc/destroy_registered_terminal_cleanup_atom(atom/movable/target)
	if(!target)
		return TRUE
	if(isliving(target) || length(target.get_all_contents_type(/mob/living)))
		return FALSE
	if(QDELETED(target))
		return TRUE
	if(!subsystem.terminal_cleanup_escrow_registered(src))
		return FALSE
	if(!islist(terminal_cleanup_auxiliary_owners_by_ref))
		return FALSE
	var/reference_key = REF(target)
	if(reference_key in terminal_cleanup_auxiliary_owners_by_ref)
		var/atom/movable/owner = terminal_cleanup_auxiliary_owners_by_ref[reference_key]
		if(!owner || QDELETED(owner) || subsystem.terminal_cleanup_escrow_by_exact_atom[owner] != src \
			|| !isnull(target.loc) || length(target.contents) \
			|| !(target in apartment_clear_owned_auxiliaries(owner)))
			record_terminal_cleanup_violation("terminal_cleanup_auxiliary_changed")
			return FALSE
	var/authorization_token = subsystem.authorize_terminal_cleanup_atom(src, target)
	if(!authorization_token)
		return FALSE
	var/datum/callback/pre_destroy_guard = CALLBACK(
		subsystem,
		TYPE_PROC_REF(/datum/controller/subsystem/apartments, terminal_cleanup_pre_destroy_guard),
		src,
		target,
		authorization_token,
	)
	var/datum/callback/post_destroy_guard = CALLBACK(
		subsystem,
		TYPE_PROC_REF(/datum/controller/subsystem/apartments, terminal_cleanup_post_destroy_guard),
		src,
		target,
		authorization_token,
	)
	qdel(target, post_destroy_guard = post_destroy_guard, pre_destroy_guard = pre_destroy_guard)
	var/authorization_clean = subsystem.finish_terminal_cleanup_atom(src, authorization_token)
	return authorization_clean && (!target || QDELETED(target))

/// Deletes only identities captured by this escrow. Unknown cell/holder occupants make cleanup fail closed.
/datum/apartment_content_escrow/proc/destroy_exact_originals()
	// Recovery never turns an unexpected occupant insertion into collateral deletion. The success path has already
	// proved this invariant; a hostile prephysical divergence is retained and quarantined instead.
	if(length(terminal_cleanup_recovery_only_atoms) \
		|| (holder && !QDELETED(holder) && length(holder.get_all_contents_type(/mob/living))))
		return FALSE
	if(subsystem.terminal_cleanup_escrow_registered(src) \
		&& !subsystem.terminal_cleanup_registry_intact(src, TRUE))
		return FALSE
	for(var/obj/effect/abstract/apartment_content_escrow_cell/cell as anything in root_cells)
		if(!cell || QDELETED(cell))
			return FALSE
		var/obj/expected_root = cell.expected_root_ref?.resolve()
		for(var/atom/unexpected as anything in cell.contents)
			if(unexpected != expected_root)
				return FALSE
	var/registered_here = !subsystem.terminal_cleanup_escrow_registered(src)
	if(registered_here && !subsystem.register_terminal_cleanup_escrow(src))
		return FALSE
	if(!capture_terminal_cleanup_ephemeral_graph() || captured_cleanup_graph_contains_living())
		return FALSE
	var/list/cleanup_targets = retained_snapshot.live_atoms + terminal_cleanup_ephemeral_atoms
	var/list/cleanup_lookup = list()
	var/list/cleanup_mounts = list()
	for(var/atom/movable/target as anything in cleanup_targets)
		cleanup_lookup[target] = TRUE
		var/datum/component/atom_mounted/mount = target.GetComponent(/datum/component/atom_mounted)
		if(!mount)
			continue
		if(mount.type != /datum/component/atom_mounted || QDELETED(mount) || mount.parent != target)
			return FALSE
		cleanup_mounts += mount
	if(!apartment_clear_detach_machine_components(cleanup_targets, cleanup_lookup))
		return FALSE
	// These exact originals are now doomed. Retire only the known bookkeeping component before its support's
	// qdel can deconstruct a different captured root. Every atom still receives its own single-use deletion token.
	for(var/datum/component/atom_mounted/mount as anything in cleanup_mounts)
		qdel(mount)
		if(!QDELETED(mount))
			return FALSE
	var/cleanup_succeeded = TRUE
	// Runtime-only descendants are absent from the persistent manifest but are still exact identities. Delete them
	// deepest-first before their persistent owners so ordinary component teardown sees only already-qdeleted helpers.
	for(var/atom_index = length(terminal_cleanup_ephemeral_atoms); atom_index >= 1; atom_index--)
		var/atom/movable/ephemeral_atom = terminal_cleanup_ephemeral_atoms[atom_index]
		if(!destroy_registered_terminal_cleanup_atom(ephemeral_atom))
			cleanup_succeeded = FALSE
			break
	// live_atoms is canonical preorder, so one reverse traversal is deepest-first. Deleting roots separately would
	// let their base Destroy() recursively qdel descendants before each exact identity receives authorization.
	if(cleanup_succeeded)
		for(var/atom_index = length(retained_snapshot.live_atoms); atom_index >= 1; atom_index--)
			var/atom/movable/captured_atom = retained_snapshot.live_atoms[atom_index]
			if(!destroy_registered_terminal_cleanup_atom(captured_atom))
				cleanup_succeeded = FALSE
				break
	if(cleanup_succeeded)
		for(var/atom/captured_atom as anything in retained_snapshot.live_atoms)
			if(captured_atom && !QDELETED(captured_atom))
				cleanup_succeeded = FALSE
				break
	if(cleanup_succeeded)
		for(var/atom/ephemeral_atom as anything in terminal_cleanup_ephemeral_atoms)
			if(ephemeral_atom && !QDELETED(ephemeral_atom))
				cleanup_succeeded = FALSE
				break
	if(cleanup_succeeded && captured_cleanup_graph_contains_living())
		cleanup_succeeded = FALSE
	if(cleanup_succeeded)
		for(var/datum/component/apartment_persistence_tracker/tracker as anything in bound_trackers)
			if(tracker && !QDELETED(tracker))
				cleanup_succeeded = FALSE
				break
	if(cleanup_succeeded)
		cleanup_succeeded = destroy_empty_cells_and_holder()
	if(registered_here && cleanup_succeeded && !subsystem.unregister_terminal_cleanup_escrow(src))
		cleanup_succeeded = FALSE
	return cleanup_succeeded

/datum/apartment_content_escrow/proc/finish_clean_resolution(expected_phase)
	if(length(seized_roots_by_ref) || length(terminal_cleanup_recovery_only_atoms) \
		|| !verify_integrity(expected_phase, FALSE, TRUE, TRUE, TRUE) \
		|| !transition_phase(expected_phase, APARTMENT_ESCROW_PHASE_RESOLVED, TRUE) \
		|| !clear_all_tracker_leases(APARTMENT_ESCROW_PHASE_RESOLVED, TRUE) \
		|| !destroy_empty_cells_and_holder())
		return FALSE
	var/datum/apartment_unload_transaction/transaction = transaction_ref?.resolve()
	if(!subsystem.unregister_terminal_cleanup_escrow(src))
		return FALSE
	if(!subsystem.unregister_active_apartment_content_escrow(transaction, src))
		return FALSE
	QDEL_NULL(living_arrival_barrier)
	phase = APARTMENT_ESCROW_PHASE_RESOLVED
	configured = FALSE
	resolved = TRUE
	QDEL_NULL(retained_snapshot)
	authenticated_rollback_record = null
	bound_trackers = null
	bound_trackers_by_atom = null
	root_cells = null
	root_cells_by_ref = null
	seized_roots_by_ref = null
	terminal_cleanup_ephemeral_atoms = null
	terminal_cleanup_auxiliary_owners_by_ref = null
	terminal_cleanup_ephemeral_graph_captured = FALSE
	terminal_cleanup_registered_atoms = null
	terminal_cleanup_registered_refs = null
	terminal_cleanup_completed_harddel_refs = null
	return TRUE

/// Pre-physical divergence may be recovered only from the exact authenticated bytes retained by checkpoint.
/datum/apartment_content_escrow/proc/reconstruct_authenticated_snapshot()
	if(physical_commit_started || !authenticated || !rollback_record_is_intact())
		return FALSE
	var/datum/apartment_unload_transaction/transaction = transaction_ref?.resolve()
	var/datum/container = container_ref?.resolve()
	var/datum/apartment_save_state/state = save_state_ref?.resolve()
	if(!transaction_capability_matches(TRUE) || !transaction || !container || QDELETED(container) \
		|| !state || QDELETED(state) || state != expected_save_state \
		|| state.container_ref != expected_state_container_ref \
		|| !subsystem.apartment_save_state_matches(state, owner_key, expected_state_container_ref, expected_load_generation) \
		|| !state.checkpoint_authority_matches(subsystem) \
		|| !length(subsystem.resolve_apartment_bounds(container)?[APARTMENT_BOUNDS_TURFS]))
		return FALSE
	if(phase != APARTMENT_ESCROW_PHASE_RESTORING)
		transition_phase(phase, APARTMENT_ESCROW_PHASE_RESTORING, TRUE)
	if(!destroy_exact_originals())
		record_failure_evidence("exact_original_cleanup_failed")
		return FALSE
	// Deletion callbacks are untrusted. Reauthenticate the exact target again before constructing anything there.
	if(!transaction_capability_matches(TRUE) || container_ref?.resolve() != container \
		|| save_state_ref?.resolve() != state \
		|| !subsystem.apartment_save_state_matches(state, owner_key, expected_state_container_ref, expected_load_generation) \
		|| !state.checkpoint_authority_matches(subsystem))
		return FALSE
	var/list/legacy_cap_turfs
	if(istype(container, /datum/district_slot))
		subsystem.unregister_slot_cap_signals(container)
	else
		var/datum/turf_reservation/condo/reservation = container
		legacy_cap_turfs = reservation.reserved_turfs?.Copy()
		subsystem.unregister_condo_cap_signals(legacy_cap_turfs)
	var/restored = subsystem.restore_apartment_content(container, authenticated_rollback_record)
	if(restored)
		subsystem.apply_apartment_environment(container, authenticated_rollback_record)
	if(istype(container, /datum/district_slot))
		subsystem.register_slot_cap_signals(container)
	else if(length(legacy_cap_turfs))
		subsystem.register_condo_cap_signals(legacy_cap_turfs)
	if(!restored)
		return FALSE
	subsystem.attach_apartment_container_trackers(container, state)
	var/datum/apartment_snapshot/reconstructed = state.capture_snapshot(subsystem)
	var/reconstruction_matches = rollback_record_is_intact() \
		&& container_ref?.resolve() == container \
		&& save_state_ref?.resolve() == state \
		&& subsystem.apartment_save_state_matches(state, owner_key, expected_state_container_ref, expected_load_generation) \
		&& state.checkpoint_authority_matches(subsystem) \
		&& reconstructed \
		&& reconstructed.manifest_complete \
		&& reconstructed.fingerprint == retained_snapshot.fingerprint \
		&& deep_compare_list(reconstructed.as_record(), retained_snapshot.as_record())
	qdel(reconstructed)
	if(!reconstruction_matches)
		return FALSE
	if(!subsystem.unregister_terminal_cleanup_escrow(src))
		return FALSE
	if(!subsystem.unregister_active_apartment_content_escrow(transaction, src))
		return FALSE
	QDEL_NULL(living_arrival_barrier)
	phase = APARTMENT_ESCROW_PHASE_RESOLVED
	configured = FALSE
	resolved = TRUE
	QDEL_NULL(retained_snapshot)
	authenticated_rollback_record = null
	bound_trackers = null
	bound_trackers_by_atom = null
	root_cells = null
	root_cells_by_ref = null
	seized_roots_by_ref = null
	terminal_cleanup_ephemeral_atoms = null
	terminal_cleanup_auxiliary_owners_by_ref = null
	terminal_cleanup_ephemeral_graph_captured = FALSE
	terminal_cleanup_registered_atoms = null
	terminal_cleanup_registered_refs = null
	terminal_cleanup_completed_harddel_refs = null
	return TRUE

/datum/apartment_content_escrow/proc/resolve_failure(reason)
	if(resolved)
		return TRUE
	record_failure_evidence(reason)
	evacuate_living_from_private_holder()
	if(physical_commit_started)
		if(!subsystem.terminal_cleanup_escrow_registered(src) \
			&& !subsystem.register_terminal_cleanup_escrow(src))
			subsystem.retain_unresolved_apartment_content_escrow(src, reason)
			return FALSE
		var/fully_contained = contain_exact_originals_after_physical_failure() == TRUE
		var/retained = subsystem.retain_unresolved_apartment_content_escrow(src, reason) == TRUE
		return fully_contained && retained
	if(!length(seized_roots_by_ref))
		if(finish_clean_resolution(phase))
			return TRUE
	else if(restore_original_roots() && finish_clean_resolution(APARTMENT_ESCROW_PHASE_RESTORING))
		return TRUE
	if(reconstruct_authenticated_snapshot())
		return TRUE
	return subsystem.retain_unresolved_apartment_content_escrow(src, reason)

/datum/apartment_content_escrow/proc/force_move_living_for_terminal_recovery(
	mob/living/occupant,
	turf/safe_destination,
)
	if(!occupant || QDELETED(occupant) || !safe_destination || QDELETED(safe_destination))
		return FALSE
	// A hostile raw loc write bypasses Moved() and leaves the mob in its former spatial-grid cell. Recovery is
	// exceptional and already fail-closed, so pay the full-grid repair cost before emitting a normal move.
	if(SSspatial_grid && occupant.spatial_grid_key)
		SSspatial_grid.find_hanging_cell_refs_for_movable(occupant, remove_from_cells = TRUE)
	if(occupant.forceMove(safe_destination) && get_turf(occupant) == safe_destination)
		return TRUE
	// If a movement callback vetoes recovery, restore one coherent membership for the location that survived.
	if(SSspatial_grid && occupant.spatial_grid_key)
		SSspatial_grid.find_hanging_cell_refs_for_movable(occupant, remove_from_cells = TRUE)
		var/turf/current_turf = get_turf(occupant)
		if(current_turf && SSspatial_grid.initialized)
			SSspatial_grid.enter_cell(occupant, current_turf)
	return FALSE

/datum/apartment_content_escrow/proc/evacuate_living_from_cleanup_identity(atom/movable/identity)
	if(!identity)
		return TRUE
	var/list/living_occupants = list()
	if(isliving(identity))
		living_occupants += identity
	for(var/mob/living/nested as anything in identity.get_all_contents_type(/mob/living))
		living_occupants |= nested
	var/all_evacuated = TRUE
	for(var/mob/living/occupant as anything in living_occupants)
		var/turf/safe_destination = living_arrival_barrier?.resolve_ejection_turf() || find_safe_turf()
		if(!force_move_living_for_terminal_recovery(occupant, safe_destination))
			all_evacuated = FALSE
	return all_evacuated && !isliving(identity) \
		&& !length(identity.get_all_contents_type(/mob/living))

/datum/apartment_content_escrow/proc/evacuate_living_from_private_holder()
	return !holder || evacuate_living_from_cleanup_identity(holder)

/datum/apartment_content_escrow/proc/evacuate_living_from_terminal_cleanup_graph()
	var/all_evacuated = evacuate_living_from_private_holder()
	for(var/atom/movable/captured_atom as anything in retained_snapshot?.live_atoms)
		if(captured_atom && !evacuate_living_from_cleanup_identity(captured_atom))
			all_evacuated = FALSE
	for(var/atom/movable/ephemeral_atom as anything in terminal_cleanup_ephemeral_atoms)
		if(ephemeral_atom && !evacuate_living_from_cleanup_identity(ephemeral_atom))
			all_evacuated = FALSE
	for(var/atom/movable/recovery_only_atom as anything in terminal_cleanup_recovery_only_atoms)
		if(recovery_only_atom && !evacuate_living_from_cleanup_identity(recovery_only_atom))
			all_evacuated = FALSE
	return all_evacuated && !captured_cleanup_graph_contains_living()

/// Recovery may delete a partially torn-down exact original only through the same one-identity capability as the
/// success path. The authorization baseline admits old evidence but rejects any new callback violation.
/datum/apartment_content_escrow/proc/destroy_exact_original_for_recovery(atom/movable/target)
	if(!target)
		return TRUE
	if(target in terminal_cleanup_recovery_only_atoms)
		return TRUE
	if(isliving(target) || length(target.get_all_contents_type(/mob/living)))
		return FALSE
	if(QDELETED(target))
		return TRUE
	return destroy_registered_terminal_cleanup_atom(target)

/// Best-effort postphysical containment of every still-live exact original. The normal direct-loc escape retains
/// its tracker, so the escrow can move it back through one exact lease operation. If protection was itself
/// destroyed, only the captured identity is qdeleted; an uncontained survivor keeps the owner blocked by escrow.
/datum/apartment_content_escrow/proc/contain_exact_originals_after_physical_failure()
	if(!physical_commit_started || !retained_snapshot || QDELETED(retained_snapshot))
		return FALSE
	if(subsystem.terminal_cleanup_escrow_registered(src) \
		&& !subsystem.terminal_cleanup_registry_intact(src, TRUE))
		return FALSE
	var/all_contained = evacuate_living_from_terminal_cleanup_graph()
	var/list/exact_atoms_requiring_deletion = list()
	// Transient identities are not part of the authenticated reconstruction. Retain no escaped helper: either its
	// exact cleanup succeeds under the same capability, or the entire escrow remains unresolved and quarantined.
	for(var/atom_index = length(terminal_cleanup_ephemeral_atoms); atom_index >= 1; atom_index--)
		var/atom/movable/ephemeral_atom = terminal_cleanup_ephemeral_atoms[atom_index]
		if(ephemeral_atom in terminal_cleanup_recovery_only_atoms)
			continue
		if(!destroy_exact_original_for_recovery(ephemeral_atom))
			all_contained = FALSE
			break
	// Restore parents before descendants. A top-level root returns to its private cell; an escaped descendant
	// returns only to its exact captured parent, which now travels with that cell-owned root. Any branch whose
	// parent cannot be restored is marked for a later, separate deepest-first deletion pass.
	for(var/atom/movable/captured_atom as anything in retained_snapshot.live_atoms)
		if(!captured_atom)
			continue
		if(!evacuate_living_from_cleanup_identity(captured_atom))
			all_contained = FALSE
		if(captured_atom in terminal_cleanup_recovery_only_atoms)
			continue
		if(QDELETED(captured_atom))
			continue
		var/reference_key = REF(captured_atom)
		var/obj/effect/abstract/apartment_content_escrow_cell/cell = root_cells_by_ref[reference_key]
		var/atom/expected_destination = cell || retained_snapshot.live_original_locs_by_ref[reference_key]
		if(isliving(captured_atom) || length(captured_atom.get_all_contents_type(/mob/living)))
			all_contained = FALSE
			continue
		var/ancestor_requires_deletion = expected_destination && exact_atoms_requiring_deletion[expected_destination]
		var/list/visited_ancestors = list()
		var/atom/current_ancestor = captured_atom.loc
		while(!ancestor_requires_deletion && current_ancestor && !visited_ancestors[current_ancestor])
			visited_ancestors[current_ancestor] = TRUE
			ancestor_requires_deletion = exact_atoms_requiring_deletion[current_ancestor]
			current_ancestor = current_ancestor.loc
		if(ancestor_requires_deletion)
			exact_atoms_requiring_deletion[captured_atom] = TRUE
			continue
		if(!expected_destination || QDELETED(expected_destination))
			exact_atoms_requiring_deletion[captured_atom] = TRUE
			continue
		if(captured_atom.loc == expected_destination)
			if(cell)
				seized_roots_by_ref[reference_key] = captured_atom
			continue
		var/atom/observed_source = captured_atom.loc
		var/datum/component/apartment_persistence_tracker/tracker = bound_trackers_by_atom[captured_atom]
		var/moved = tracker && !QDELETED(tracker) && observed_source && !QDELETED(observed_source) \
			&& tracker.force_move_with_unload_lease(
				src,
				lease_id,
				phase,
				observed_source,
				expected_destination,
				APARTMENT_ESCROW_ACTION_POSTPHYSICAL_CONTAIN,
				GUID(),
				TRUE,
			)
		if(moved && captured_atom.loc == expected_destination)
			if(cell)
				seized_roots_by_ref[reference_key] = captured_atom
			continue
		exact_atoms_requiring_deletion[captured_atom] = TRUE
	for(var/atom_index = length(retained_snapshot.live_atoms); atom_index >= 1; atom_index--)
		var/atom/movable/captured_atom = retained_snapshot.live_atoms[atom_index]
		if(!captured_atom || (captured_atom in terminal_cleanup_recovery_only_atoms) \
			|| !exact_atoms_requiring_deletion[captured_atom] || QDELETED(captured_atom))
			continue
		if(!destroy_exact_original_for_recovery(captured_atom))
			all_contained = FALSE
			break
	for(var/atom/movable/captured_atom as anything in retained_snapshot.live_atoms)
		if(!captured_atom || QDELETED(captured_atom) \
			|| (captured_atom in terminal_cleanup_recovery_only_atoms))
			continue
		var/reference_key = REF(captured_atom)
		var/atom/expected_destination = root_cells_by_ref[reference_key] \
			|| retained_snapshot.live_original_locs_by_ref[reference_key]
		if(!expected_destination || QDELETED(expected_destination) || captured_atom.loc != expected_destination)
			all_contained = FALSE
	return all_contained && !captured_cleanup_graph_contains_living() \
		&& subsystem.terminal_cleanup_registry_intact(src, TRUE)

/// Stage 1: every escrow proves terminal integrity before any committed original is destroyed.
/datum/apartment_content_escrow/proc/prepare_success_resolution()
	if(resolved || success_cleanup_prepared || originals_destroyed || !physical_commit_started \
		|| !verify_integrity(APARTMENT_ESCROW_PHASE_METADATA, TRUE, FALSE, FALSE) \
		|| !transition_phase(APARTMENT_ESCROW_PHASE_METADATA, APARTMENT_ESCROW_PHASE_CLEANUP, FALSE, FALSE) \
		|| !verify_integrity(APARTMENT_ESCROW_PHASE_CLEANUP, TRUE, FALSE, FALSE))
		return FALSE
	if(!subsystem.register_terminal_cleanup_escrow(src))
		record_failure_evidence("terminal_cleanup_registration_failed")
		return FALSE
	success_cleanup_prepared = TRUE
	return TRUE

/// Stage 2 may run item qdel callbacks, but retains the authenticated record and active escrow registry entry.
/datum/apartment_content_escrow/proc/cleanup_success_originals()
	if(!success_cleanup_prepared || originals_destroyed || resolved || terminal_cleanup_violation_count \
		|| !verify_integrity(APARTMENT_ESCROW_PHASE_CLEANUP, TRUE, FALSE, FALSE) \
		|| !destroy_exact_originals())
		record_failure_evidence("committed_original_cleanup_failed")
		return FALSE
	originals_destroyed = TRUE
	return TRUE

/datum/apartment_content_escrow/proc/can_finalize_success_resolution()
	return success_cleanup_prepared && originals_destroyed && !resolved \
		&& physical_commit_started && phase == APARTMENT_ESCROW_PHASE_CLEANUP \
		&& isnull(holder) && !terminal_cleanup_violation_count \
		&& !length(terminal_cleanup_recovery_only_atoms) \
		&& !captured_cleanup_graph_contains_living() \
		&& subsystem.terminal_cleanup_ephemeral_graph_registered(src) \
		&& rollback_record_is_intact() \
		&& living_arrival_barrier_matches(APARTMENT_ESCROW_PHASE_CLEANUP, TRUE) \
		&& transaction_capability_matches(FALSE)

/// Stage 3 is callback-free publication after every escrow cleanup and enclosing district teardown has succeeded.
/datum/apartment_content_escrow/proc/finalize_success_resolution()
	SHOULD_NOT_SLEEP(TRUE)
	if(!can_finalize_success_resolution())
		return FALSE
	var/datum/apartment_unload_transaction/transaction = transaction_ref?.resolve()
	var/datum/apartment_living_arrival_barrier/completed_barrier = living_arrival_barrier
	var/barrier_retired = FALSE
	if(living_arrival_barrier_is_load_window)
		var/datum/apartment_living_arrival_barrier/living_only/load_window = completed_barrier
		barrier_retired = load_window?.retire_load_window_after_success(expected_physical_plan_footprint) == TRUE
	else
		barrier_retired = completed_barrier?.retire_after_success(expected_physical_plan_footprint) == TRUE
	if(!barrier_retired)
		return FALSE
	qdel(completed_barrier)
	if(!QDELETED(completed_barrier))
		return FALSE
	living_arrival_barrier = null
	expected_living_arrival_barrier_ref = null
	if(!subsystem.unregister_terminal_cleanup_escrow(src))
		return FALSE
	if(!subsystem.unregister_active_apartment_content_escrow(transaction, src))
		return FALSE
	phase = APARTMENT_ESCROW_PHASE_RESOLVED
	configured = FALSE
	resolved = TRUE
	QDEL_NULL(retained_snapshot)
	authenticated_rollback_record = null
	bound_trackers = null
	bound_trackers_by_atom = null
	root_cells = null
	root_cells_by_ref = null
	seized_roots_by_ref = null
	terminal_cleanup_ephemeral_atoms = null
	terminal_cleanup_ephemeral_graph_captured = FALSE
	terminal_cleanup_registered_atoms = null
	terminal_cleanup_registered_refs = null
	terminal_cleanup_completed_harddel_refs = null
	terminal_cleanup_recovery_only_atoms = null
	return TRUE

/datum/apartment_content_escrow/proc/resolve_success()
	if(resolved)
		return TRUE
	if(!prepare_success_resolution() || !cleanup_success_originals() \
		|| !can_finalize_success_resolution() || !finalize_success_resolution())
		record_failure_evidence("committed_original_cleanup_failed")
		subsystem.retain_unresolved_apartment_content_escrow(src, failure_reason)
		return FALSE
	return TRUE

/// The subsystem, rather than the mutable transaction field, owns the authoritative active escrow identity.
/datum/controller/subsystem/apartments/proc/register_active_apartment_content_escrow(
	datum/apartment_unload_transaction/transaction,
	datum/apartment_content_escrow/escrow,
)
	if(!transaction || QDELETED(transaction) || !escrow || QDELETED(escrow) \
		|| active_content_escrows_by_transaction[transaction])
		return FALSE
	active_content_escrows_by_transaction[transaction] = escrow
	return active_content_escrows_by_transaction[transaction] == escrow

/datum/controller/subsystem/apartments/proc/resolve_active_apartment_content_escrow(datum/apartment_unload_transaction/transaction)
	var/datum/apartment_content_escrow/escrow = active_content_escrows_by_transaction[transaction]
	return escrow && !QDELETED(escrow) ? escrow : null

/datum/controller/subsystem/apartments/proc/unregister_active_apartment_content_escrow(
	datum/apartment_unload_transaction/transaction,
	datum/apartment_content_escrow/escrow,
)
	if(active_content_escrows_by_transaction[transaction] != escrow)
		return FALSE
	active_content_escrows_by_transaction -= transaction
	return TRUE

/// Collects one escrow's frozen exact identities without mutating the shared registry. Registration then performs
/// a second pass in place, so another escrow can never observe a partially admitted graph or a replaced list.
/datum/controller/subsystem/apartments/proc/collect_terminal_cleanup_graph_atoms(
	datum/apartment_content_escrow/escrow,
)
	if(!escrow || QDELETED(escrow) || escrow.subsystem != src || !escrow.configured || escrow.resolved \
		|| !escrow.retained_snapshot || QDELETED(escrow.retained_snapshot))
		return null
	var/list/pending_atoms = list()
	var/list/seen_atoms = list()
	for(var/captured_entry as anything in escrow.retained_snapshot.live_atoms)
		if(!captured_entry)
			return null
		if(!ismovable(captured_entry))
			return null
		var/atom/movable/captured_atom = captured_entry
		if(seen_atoms[captured_atom])
			return null
		seen_atoms[captured_atom] = TRUE
		pending_atoms += captured_atom
	for(var/ephemeral_entry as anything in escrow.terminal_cleanup_ephemeral_atoms)
		if(!ephemeral_entry)
			return null
		if(!ismovable(ephemeral_entry))
			return null
		var/atom/movable/ephemeral_atom = ephemeral_entry
		if(seen_atoms[ephemeral_atom])
			return null
		seen_atoms[ephemeral_atom] = TRUE
		pending_atoms += ephemeral_atom
	return pending_atoms

/datum/controller/subsystem/apartments/proc/terminal_cleanup_registry_failure(
	datum/apartment_content_escrow/escrow,
	poison_on_failure,
)
	if(poison_on_failure && escrow && !QDELETED(escrow))
		escrow.record_terminal_cleanup_violation("terminal_cleanup_identity_registry_corrupt")
	return FALSE

/// Verifies the frozen index-aligned identity ledger. A null entry is legitimate only when the exact captured REF
/// was synchronously recorded by the HARDDEL_NOW callback which CAS-removed that same pointer from the live map.
/datum/controller/subsystem/apartments/proc/terminal_cleanup_registry_intact(
	datum/apartment_content_escrow/escrow,
	poison_on_failure = FALSE,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(!escrow || QDELETED(escrow) || !terminal_cleanup_registered_escrows[escrow] \
		|| !islist(escrow.terminal_cleanup_registered_atoms) \
		|| !islist(escrow.terminal_cleanup_registered_refs) \
		|| !islist(escrow.terminal_cleanup_completed_harddel_refs) \
		|| length(escrow.terminal_cleanup_registered_atoms) != length(escrow.terminal_cleanup_registered_refs) \
		|| length(escrow.terminal_cleanup_registered_atoms) != length(escrow.retained_snapshot?.live_atoms) + length(escrow.terminal_cleanup_ephemeral_atoms))
		return terminal_cleanup_registry_failure(escrow, poison_on_failure)
	var/list/seen_refs = list()
	var/list/null_refs = list()
	var/list/live_atoms = list()
	var/persistent_count = length(escrow.retained_snapshot.live_atoms)
	for(var/index = 1; index <= length(escrow.terminal_cleanup_registered_refs); index++)
		var/reference_key = escrow.terminal_cleanup_registered_refs[index]
		var/atom/movable/registered_atom = escrow.terminal_cleanup_registered_atoms[index]
		var/atom/movable/source_atom = index <= persistent_count \
			? escrow.retained_snapshot.live_atoms[index] \
			: escrow.terminal_cleanup_ephemeral_atoms[index - persistent_count]
		if(!istext(reference_key) || !length(reference_key) || seen_refs[reference_key] || source_atom != registered_atom)
			return terminal_cleanup_registry_failure(escrow, poison_on_failure)
		seen_refs[reference_key] = TRUE
		if(!registered_atom)
			if(escrow.terminal_cleanup_completed_harddel_refs[reference_key] != TRUE)
				return terminal_cleanup_registry_failure(escrow, poison_on_failure)
			null_refs[reference_key] = TRUE
			continue
		if(!ismovable(registered_atom) || REF(registered_atom) != reference_key \
			|| escrow.terminal_cleanup_completed_harddel_refs[reference_key] \
			|| terminal_cleanup_escrow_by_exact_atom[registered_atom] != escrow \
			|| live_atoms[registered_atom])
			return terminal_cleanup_registry_failure(escrow, poison_on_failure)
		live_atoms[registered_atom] = TRUE
	for(var/completed_ref in escrow.terminal_cleanup_completed_harddel_refs)
		if(escrow.terminal_cleanup_completed_harddel_refs[completed_ref] != TRUE \
			|| !seen_refs[completed_ref] || !null_refs[completed_ref])
			return terminal_cleanup_registry_failure(escrow, poison_on_failure)
	var/mapped_count = 0
	for(var/atom/movable/mapped_atom as anything in terminal_cleanup_escrow_by_exact_atom)
		if(terminal_cleanup_escrow_by_exact_atom[mapped_atom] != escrow)
			continue
		mapped_count++
		if(!live_atoms[mapped_atom])
			return terminal_cleanup_registry_failure(escrow, poison_on_failure)
	if(mapped_count != length(live_atoms))
		return terminal_cleanup_registry_failure(escrow, poison_on_failure)
	return TRUE

/// Registers one immutable captured graph with the sole conditional global PRE-qdel boundary. The qdel API can
/// mediate qdel() only; raw del() bypasses Destroy and remains an explicit audited-source trust boundary.
/datum/controller/subsystem/apartments/proc/register_terminal_cleanup_escrow(datum/apartment_content_escrow/escrow)
	if(terminal_cleanup_guard_mode == APARTMENT_TERMINAL_QDEL_ACTIVE \
		|| terminal_cleanup_guard_mode == APARTMENT_TERMINAL_QDEL_EXPIRED)
		return FALSE
	if(terminal_cleanup_registered_escrows[escrow])
		return terminal_cleanup_registry_intact(escrow, TRUE)
	if(length(escrow?.terminal_cleanup_registered_atoms) \
		|| length(escrow?.terminal_cleanup_registered_refs) \
		|| length(escrow?.terminal_cleanup_completed_harddel_refs))
		return FALSE
	var/list/pending_atoms = collect_terminal_cleanup_graph_atoms(escrow)
	if(!islist(pending_atoms))
		return FALSE
	var/list/pending_refs = list()
	var/list/seen_refs = list()
	// Validation pass: no mutation until every exact pointer is collision-free.
	for(var/atom/movable/target as anything in pending_atoms)
		// Recovery may register an already-destroyed original, but only through the checkpoint's exact pointer map.
		// It receives no second Destroy call; null/unproven hard-delete and runtime-helper entries still fail closed.
		if(QDELETED(target) && escrow.retained_snapshot.live_atoms_by_ref[REF(target)] != target)
			return FALSE
		var/reference_key = REF(target)
		if(!istext(reference_key) || !length(reference_key) || seen_refs[reference_key])
			return FALSE
		seen_refs[reference_key] = TRUE
		pending_refs += reference_key
		var/datum/apartment_content_escrow/existing_owner = terminal_cleanup_escrow_by_exact_atom[target]
		if(existing_owner)
			return FALSE
	// Publication pass: synchronous and in-place, preserving registry identity across every escrow.
	for(var/atom/movable/target as anything in pending_atoms)
		terminal_cleanup_escrow_by_exact_atom[target] = escrow
	escrow.terminal_cleanup_registered_atoms = pending_atoms.Copy()
	escrow.terminal_cleanup_registered_refs = pending_refs.Copy()
	escrow.terminal_cleanup_completed_harddel_refs = list()
	terminal_cleanup_registered_escrows[escrow] = TRUE
	if(!terminal_cleanup_signals_registered)
		RegisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL, PROC_REF(on_terminal_cleanup_pre_qdel))
		terminal_cleanup_signals_registered = TRUE
	terminal_cleanup_guard_mode = APARTMENT_TERMINAL_QDEL_STAGED
	return terminal_cleanup_registry_intact(escrow, TRUE)

/datum/controller/subsystem/apartments/proc/terminal_cleanup_escrow_registered(datum/apartment_content_escrow/escrow)
	return terminal_cleanup_registered_escrows[escrow] == TRUE

/// Extends a registered persistent graph with one frozen preorder of runtime-only exact identities.
/datum/controller/subsystem/apartments/proc/register_terminal_cleanup_ephemeral_graph(
	datum/apartment_content_escrow/escrow,
	list/pending_atoms,
)
	if(!terminal_cleanup_registered_escrows[escrow] || !islist(pending_atoms) \
		|| escrow.terminal_cleanup_ephemeral_graph_captured \
		|| length(escrow.terminal_cleanup_ephemeral_atoms) \
		|| terminal_cleanup_guard_mode != APARTMENT_TERMINAL_QDEL_STAGED \
		|| !terminal_cleanup_registry_intact(escrow, TRUE))
		return FALSE
	var/list/seen_atoms = list()
	var/list/pending_refs = list()
	var/list/seen_refs = list()
	for(var/index = 1; index <= length(escrow.terminal_cleanup_registered_atoms); index++)
		var/atom/movable/captured_atom = escrow.terminal_cleanup_registered_atoms[index]
		var/reference_key = escrow.terminal_cleanup_registered_refs[index]
		seen_atoms[captured_atom] = TRUE
		seen_refs[reference_key] = TRUE
	// Validation pass precedes every shared-registry mutation.
	for(var/ephemeral_entry as anything in pending_atoms)
		if(!ismovable(ephemeral_entry))
			return FALSE
		var/atom/movable/ephemeral_atom = ephemeral_entry
		if(QDELETED(ephemeral_atom) || seen_atoms[ephemeral_atom])
			return FALSE
		var/reference_key = REF(ephemeral_atom)
		if(!istext(reference_key) || !length(reference_key) || seen_refs[reference_key])
			return FALSE
		seen_atoms[ephemeral_atom] = TRUE
		seen_refs[reference_key] = TRUE
		pending_refs += reference_key
		var/datum/apartment_content_escrow/existing_owner = terminal_cleanup_escrow_by_exact_atom[ephemeral_atom]
		if(existing_owner)
			return FALSE
	// Publication pass preserves the exact registry list identity.
	for(var/atom/movable/ephemeral_atom as anything in pending_atoms)
		terminal_cleanup_escrow_by_exact_atom[ephemeral_atom] = escrow
	escrow.terminal_cleanup_ephemeral_atoms = pending_atoms.Copy()
	for(var/index = 1; index <= length(pending_atoms); index++)
		escrow.terminal_cleanup_registered_atoms += pending_atoms[index]
		escrow.terminal_cleanup_registered_refs += pending_refs[index]
	return terminal_cleanup_registry_intact(escrow, TRUE)

/datum/controller/subsystem/apartments/proc/terminal_cleanup_ephemeral_graph_registered(datum/apartment_content_escrow/escrow)
	return terminal_cleanup_registry_intact(escrow, TRUE)

/// CAS-removes only this escrow's graph and drops the global listeners when no staged cleanup remains.
/datum/controller/subsystem/apartments/proc/unregister_terminal_cleanup_escrow(datum/apartment_content_escrow/escrow)
	if(!terminal_cleanup_registered_escrows[escrow])
		if(length(escrow?.terminal_cleanup_registered_atoms) \
			|| length(escrow?.terminal_cleanup_registered_refs) \
			|| length(escrow?.terminal_cleanup_completed_harddel_refs))
			return terminal_cleanup_registry_failure(escrow, TRUE)
		for(var/atom/movable/mapped_atom as anything in terminal_cleanup_escrow_by_exact_atom)
			if(terminal_cleanup_escrow_by_exact_atom[mapped_atom] == escrow)
				return terminal_cleanup_registry_failure(escrow, TRUE)
		return TRUE
	if(terminal_cleanup_guard_mode == APARTMENT_TERMINAL_QDEL_ACTIVE \
		|| terminal_cleanup_guard_mode == APARTMENT_TERMINAL_QDEL_EXPIRED)
		return FALSE
	if(!terminal_cleanup_registry_intact(escrow, TRUE))
		return FALSE
	for(var/atom/movable/registered_atom as anything in escrow.terminal_cleanup_registered_atoms)
		if(registered_atom)
			terminal_cleanup_escrow_by_exact_atom -= registered_atom
	terminal_cleanup_registered_escrows -= escrow
	escrow.terminal_cleanup_registered_atoms = list()
	escrow.terminal_cleanup_registered_refs = list()
	escrow.terminal_cleanup_completed_harddel_refs = list()
	if(!length(terminal_cleanup_registered_escrows) && terminal_cleanup_signals_registered)
		UnregisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL)
		terminal_cleanup_signals_registered = FALSE
		terminal_cleanup_guard_mode = APARTMENT_TERMINAL_QDEL_NONE
	else
		terminal_cleanup_guard_mode = APARTMENT_TERMINAL_QDEL_STAGED
	return TRUE

/// Opens one single-entry non-force qdel capability for one exact pointer and returns its monotonic token.
/datum/controller/subsystem/apartments/proc/authorize_terminal_cleanup_atom(
	datum/apartment_content_escrow/escrow,
	atom/movable/target,
)
	if(terminal_cleanup_guard_mode != APARTMENT_TERMINAL_QDEL_STAGED \
		|| terminal_cleanup_authorized_atom || terminal_cleanup_authorized_escrow \
		|| terminal_cleanup_active_token \
		|| !terminal_cleanup_registered_escrows[escrow] \
		|| terminal_cleanup_escrow_by_exact_atom[target] != escrow \
		|| !target || QDELETED(target) \
		|| !terminal_cleanup_registry_intact(escrow, TRUE))
		return FALSE
	terminal_cleanup_active_token = ++next_terminal_cleanup_auth_token
	terminal_cleanup_authorized_atom = target
	terminal_cleanup_authorized_escrow = escrow
	terminal_cleanup_authorization_started_at = world.time
	terminal_cleanup_violation_baseline = escrow.terminal_cleanup_violation_count
	terminal_cleanup_entry_pending = TRUE
	terminal_cleanup_completed_token = null
	terminal_cleanup_completed_hint = null
	terminal_cleanup_guard_mode = APARTMENT_TERMINAL_QDEL_ACTIVE
	return terminal_cleanup_active_token

/// Returns the guard to STAGED after the exact qdel returns. A stale token cannot clear a newer authorization.
/datum/controller/subsystem/apartments/proc/finish_terminal_cleanup_atom(
	datum/apartment_content_escrow/escrow,
	authorization_token,
)
	if(terminal_cleanup_active_token != authorization_token \
		|| terminal_cleanup_authorized_escrow != escrow)
		return FALSE
	var/atom/movable/authorized_atom = terminal_cleanup_authorized_atom
	var/clean = terminal_cleanup_completed_token == authorization_token \
		&& terminal_cleanup_violation_baseline == escrow?.terminal_cleanup_violation_count \
		&& !terminal_cleanup_entry_pending
	if(clean)
		if(terminal_cleanup_completed_hint == QDEL_HINT_HARDDEL_NOW)
			clean = isnull(authorized_atom)
		else
			clean = QDELETED(authorized_atom)
	if(clean)
		clean = terminal_cleanup_registry_intact(escrow, TRUE)
	terminal_cleanup_guard_mode = length(terminal_cleanup_registered_escrows) \
		? APARTMENT_TERMINAL_QDEL_STAGED \
		: APARTMENT_TERMINAL_QDEL_NONE
	terminal_cleanup_active_token = null
	terminal_cleanup_authorized_atom = null
	terminal_cleanup_authorized_escrow = null
	terminal_cleanup_authorization_started_at = null
	terminal_cleanup_violation_baseline = null
	terminal_cleanup_entry_pending = FALSE
	terminal_cleanup_completed_token = null
	terminal_cleanup_completed_hint = null
	return clean

/datum/controller/subsystem/apartments/proc/record_terminal_cleanup_qdel_violation(
	datum/apartment_content_escrow/target_owner,
	reason,
)
	var/datum/apartment_content_escrow/active_escrow = terminal_cleanup_authorized_escrow
	if(active_escrow && !QDELETED(active_escrow))
		active_escrow.record_terminal_cleanup_violation(reason)
	if(target_owner && target_owner != active_escrow && !QDELETED(target_owner))
		target_owner.record_terminal_cleanup_violation(reason)

/datum/controller/subsystem/apartments/proc/terminal_cleanup_owner_for_target_or_ancestor(atom/movable/target)
	var/list/visited_ancestors = list()
	var/atom/current_ancestor = target
	while(current_ancestor && !visited_ancestors[current_ancestor])
		visited_ancestors[current_ancestor] = TRUE
		var/datum/apartment_content_escrow/exact_owner = terminal_cleanup_escrow_by_exact_atom[current_ancestor]
		if(exact_owner)
			return exact_owner
		current_ancestor = current_ancestor.loc
	return null

/datum/controller/subsystem/apartments/proc/expire_terminal_cleanup_authorization(reason)
	if(terminal_cleanup_guard_mode != APARTMENT_TERMINAL_QDEL_ACTIVE)
		return terminal_cleanup_guard_mode == APARTMENT_TERMINAL_QDEL_EXPIRED
	terminal_cleanup_guard_mode = APARTMENT_TERMINAL_QDEL_EXPIRED
	record_terminal_cleanup_qdel_violation(null, reason || "terminal_cleanup_authorization_expired")
	return TRUE

/// Consumes the exact outer entry before global PRE multicast begins. An earlier listener may re-enter qdel, but
/// that nested call has no callback token and therefore cannot consume or impersonate this authorization.
/datum/controller/subsystem/apartments/proc/terminal_cleanup_pre_destroy_guard(
	datum/apartment_content_escrow/expected_escrow,
	atom/movable/expected_target,
	expected_token,
	atom/movable/observed_target,
	force,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(terminal_cleanup_guard_mode == APARTMENT_TERMINAL_QDEL_ACTIVE \
		&& world.time != terminal_cleanup_authorization_started_at)
		expire_terminal_cleanup_authorization("terminal_cleanup_pre_destroy_time_drift")
	var/datum/apartment_content_escrow/observed_owner = terminal_cleanup_owner_for_target_or_ancestor(observed_target)
	if(terminal_cleanup_guard_mode == APARTMENT_TERMINAL_QDEL_ACTIVE \
		&& terminal_cleanup_active_token == expected_token \
		&& terminal_cleanup_authorized_escrow == expected_escrow \
		&& terminal_cleanup_authorized_atom == expected_target \
		&& observed_target == expected_target \
		&& observed_owner == expected_escrow \
		&& terminal_cleanup_registered_escrows[expected_escrow] \
		&& terminal_cleanup_entry_pending \
		&& !force \
		&& world.time == terminal_cleanup_authorization_started_at \
		&& terminal_cleanup_violation_baseline == expected_escrow?.terminal_cleanup_violation_count)
		terminal_cleanup_entry_pending = FALSE
		return expected_token
	record_terminal_cleanup_qdel_violation(observed_owner, "terminal_cleanup_pre_destroy_rejected")
	return null

/// Blocks forced, nested, sibling, and cross-escrow deletion before any hostile Destroy() proc can run.
/datum/controller/subsystem/apartments/proc/on_terminal_cleanup_pre_qdel(
	datum/source,
	atom/movable/target,
	force,
	pre_destroy_token,
)
	SIGNAL_HANDLER
	if(!target)
		return
	if(terminal_cleanup_guard_mode == APARTMENT_TERMINAL_QDEL_ACTIVE \
		&& world.time != terminal_cleanup_authorization_started_at)
		expire_terminal_cleanup_authorization("terminal_cleanup_world_time_drift")
	var/datum/apartment_content_escrow/target_owner = terminal_cleanup_owner_for_target_or_ancestor(target)
	switch(terminal_cleanup_guard_mode)
		if(APARTMENT_TERMINAL_QDEL_STAGED)
			if(!target_owner)
				return
			record_terminal_cleanup_qdel_violation(target_owner, "terminal_cleanup_unauthorized_staged_qdel")
			return COMPONENT_GLOB_BLOCK_MOVABLE_QDEL
		if(APARTMENT_TERMINAL_QDEL_ACTIVE)
			if(!terminal_cleanup_entry_pending && !force \
				&& pre_destroy_token == terminal_cleanup_active_token \
				&& target == terminal_cleanup_authorized_atom \
				&& target_owner == terminal_cleanup_authorized_escrow \
				&& terminal_cleanup_registered_escrows[terminal_cleanup_authorized_escrow])
				return
			record_terminal_cleanup_qdel_violation(target_owner, "terminal_cleanup_unauthorized_active_qdel")
			return COMPONENT_GLOB_BLOCK_MOVABLE_QDEL
		if(APARTMENT_TERMINAL_QDEL_EXPIRED)
			if(!isliving(target) && !target_owner && !length(target.get_all_contents_type(/mob/living)))
				return
			record_terminal_cleanup_qdel_violation(target_owner, "terminal_cleanup_expired_qdel")
			return COMPONENT_GLOB_BLOCK_MOVABLE_QDEL

/// Records the sole legitimate raw-null transition while the exact target and its frozen REF are still observable.
/datum/controller/subsystem/apartments/proc/complete_terminal_cleanup_harddel_identity(
	datum/apartment_content_escrow/escrow,
	atom/movable/target,
	authorization_token,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(!escrow || !target || terminal_cleanup_guard_mode != APARTMENT_TERMINAL_QDEL_ACTIVE \
		|| terminal_cleanup_active_token != authorization_token \
		|| terminal_cleanup_authorized_escrow != escrow \
		|| terminal_cleanup_authorized_atom != target \
		|| terminal_cleanup_escrow_by_exact_atom[target] != escrow)
		return FALSE
	var/registered_index = escrow.terminal_cleanup_registered_atoms.Find(target)
	var/reference_key = REF(target)
	if(!registered_index || escrow.terminal_cleanup_registered_refs[registered_index] != reference_key \
		|| escrow.terminal_cleanup_completed_harddel_refs[reference_key])
		return FALSE
	terminal_cleanup_escrow_by_exact_atom -= target
	escrow.terminal_cleanup_completed_harddel_refs[reference_key] = TRUE
	return TRUE

/// Explicitly bound to one outer qdel. This callback is the only post-Destroy apartment hook; global POST
/// broadcasting would make every qdel scan every staged graph and would not preserve exact capability identity.
/datum/controller/subsystem/apartments/proc/terminal_cleanup_post_destroy_guard(
	datum/apartment_content_escrow/expected_escrow,
	atom/movable/expected_target,
	expected_token,
	atom/movable/observed_target,
	force,
	destroy_hint,
	destroy_crossed_world_time,
)
	SHOULD_NOT_SLEEP(TRUE)
	var/datum/apartment_content_escrow/observed_owner = terminal_cleanup_escrow_by_exact_atom[observed_target]
	if(destroy_crossed_world_time \
		|| (terminal_cleanup_guard_mode == APARTMENT_TERMINAL_QDEL_ACTIVE \
			&& world.time != terminal_cleanup_authorization_started_at))
		expire_terminal_cleanup_authorization("terminal_cleanup_destroy_slept")
	var/hint_is_valid = !isnull(destroy_hint) && (destroy_hint == QDEL_HINT_QUEUE \
		|| destroy_hint == QDEL_HINT_IWILLGC \
		|| destroy_hint == QDEL_HINT_HARDDEL \
		|| destroy_hint == QDEL_HINT_HARDDEL_NOW)
#ifdef REFERENCE_TRACKING
	hint_is_valid = hint_is_valid \
		|| destroy_hint == QDEL_HINT_FINDREFERENCE \
		|| destroy_hint == QDEL_HINT_IFFAIL_FINDREFERENCE
#endif
	var/capability_is_valid = terminal_cleanup_guard_mode == APARTMENT_TERMINAL_QDEL_ACTIVE \
		&& terminal_cleanup_active_token == expected_token \
		&& terminal_cleanup_authorized_escrow == expected_escrow \
		&& terminal_cleanup_authorized_atom == expected_target \
		&& expected_target && observed_target \
		&& observed_target == expected_target \
		&& observed_owner == expected_escrow \
		&& terminal_cleanup_registered_escrows[expected_escrow] \
		&& !terminal_cleanup_entry_pending \
		&& !force \
		&& terminal_cleanup_violation_baseline == expected_escrow?.terminal_cleanup_violation_count \
		&& !destroy_crossed_world_time \
		&& world.time == terminal_cleanup_authorization_started_at \
		&& hint_is_valid
	var/living_reached_registered_graph = FALSE
	for(var/mob/living/occupant as anything in GLOB.mob_living_list)
		if(!occupant || QDELETED(occupant))
			continue
		var/datum/apartment_content_escrow/living_owner = terminal_cleanup_owner_for_target_or_ancestor(occupant)
		if(!living_owner)
			continue
		living_reached_registered_graph = TRUE
		record_terminal_cleanup_qdel_violation(living_owner, "terminal_cleanup_post_destroy_living")
	if(!capability_is_valid || living_reached_registered_graph)
		record_terminal_cleanup_qdel_violation(observed_owner, "terminal_cleanup_post_destroy_cancelled")
		if(expected_escrow && !QDELETED(expected_escrow) && expected_target)
			expected_escrow.terminal_cleanup_recovery_only_atoms |= expected_target
		if(observed_owner && observed_owner != expected_escrow && !QDELETED(observed_owner) && observed_target)
			observed_owner.terminal_cleanup_recovery_only_atoms |= observed_target
		return QDEL_POST_DESTROY_CANCEL
	terminal_cleanup_completed_token = expected_token
	terminal_cleanup_completed_hint = destroy_hint
	if(destroy_hint == QDEL_HINT_HARDDEL_NOW)
		if(!complete_terminal_cleanup_harddel_identity(expected_escrow, observed_target, expected_token))
			record_terminal_cleanup_qdel_violation(observed_owner, "terminal_cleanup_harddel_registry_cas")
			expected_escrow.terminal_cleanup_recovery_only_atoms |= observed_target
			terminal_cleanup_completed_token = null
			terminal_cleanup_completed_hint = null
			return QDEL_POST_DESTROY_CANCEL
	return NONE

/datum/controller/subsystem/apartments/proc/retain_unresolved_apartment_content_escrow(
	datum/apartment_content_escrow/escrow,
	reason,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(!escrow || QDELETED(escrow) || escrow.resolved)
		return FALSE
	escrow.record_failure_evidence(reason)
	var/datum/apartment_unload_transaction/transaction = escrow.transaction_ref?.resolve()
	unresolved_content_escrows ||= list()
	var/already_unresolved = escrow.retained_as_unresolved && (escrow in unresolved_content_escrows)
	if(!already_unresolved)
		if(!transaction || active_content_escrows_by_transaction[transaction] != escrow)
			escrow.record_failure_evidence("unresolved_escrow_registry_transition_failed")
			return FALSE
		// Publish recovery ownership and remove the exact active key in one synchronous, CAS-validated boundary.
		unresolved_content_escrows += escrow
		active_content_escrows_by_transaction -= transaction
		escrow.retained_as_unresolved = TRUE
	else if(transaction && active_content_escrows_by_transaction[transaction] == escrow)
		active_content_escrows_by_transaction -= transaction
	var/datum/apartment_physical_unload_plan/physical_plan = escrow.physical_plan_ref?.resolve()
	if(physical_plan && !QDELETED(physical_plan))
		escrow.retained_unresolved_physical_plan = physical_plan
	var/datum/container = escrow.container_ref?.resolve()
	if(container && !QDELETED(container))
		quarantine_apartment_container(container, reason || APARTMENT_UNLOAD_FAILURE_ESCROW)
	log_runtime("Apartment ([escrow.owner_key]) retained unresolved content escrow [escrow.lease_id] at phase [escrow.phase]: [reason || APARTMENT_UNLOAD_FAILURE_ESCROW].")
	return TRUE

/datum/controller/subsystem/apartments/proc/has_unresolved_apartment_content_escrow(owner_key)
	if(!owner_key)
		return TRUE
	for(var/datum/apartment_content_escrow/escrow as anything in unresolved_content_escrows)
		if(escrow && !QDELETED(escrow) && !escrow.resolved && escrow.owner_key == owner_key)
			return TRUE
	return FALSE

/// Server-inaccessible nullspace storage for fixed per-root isolation cells. The holder itself never moves.
/obj/effect/abstract/apartment_content_escrow_holder
	name = "apartment content escrow"
	desc = "Runtime-only storage for an apartment unload transaction."
	anchored = TRUE
	density = FALSE
	invisibility = INVISIBILITY_ABSTRACT
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	resistance_flags = INDESTRUCTIBLE | FIRE_PROOF | ACID_PROOF | LAVA_PROOF | FREEZE_PROOF \
		| UNACIDABLE | SHUTTLE_CRUSH_PROOF

/obj/effect/abstract/apartment_content_escrow_holder/Initialize(mapload)
	. = ..()
	RegisterSignal(src, COMSIG_PREQDELETED, PROC_REF(block_delete_while_nonempty))
	RegisterSignal(src, COMSIG_MOVABLE_PRE_MOVE, PROC_REF(block_ordinary_relocation))
	RegisterSignal(src, COMSIG_MOVABLE_PRE_UNCONDITIONAL_MOVE, PROC_REF(block_unconditional_relocation))

/obj/effect/abstract/apartment_content_escrow_holder/Destroy(force)
	if(length(contents))
		return QDEL_HINT_LETMELIVE
	return ..()

/obj/effect/abstract/apartment_content_escrow_holder/proc/block_delete_while_nonempty(datum/source, force)
	SIGNAL_HANDLER
	if(length(contents))
		return TRUE

/obj/effect/abstract/apartment_content_escrow_holder/proc/block_ordinary_relocation(atom/movable/source, atom/destination)
	SIGNAL_HANDLER
	return COMPONENT_MOVABLE_BLOCK_PRE_MOVE

/obj/effect/abstract/apartment_content_escrow_holder/proc/block_unconditional_relocation(atom/movable/source, atom/destination, movement_kind)
	SIGNAL_HANDLER
	return COMPONENT_MOVABLE_BLOCK_UNCONDITIONAL_MOVE

/// A private inert cell prevents arbitrary roots from merging with or reacting to another saved root in escrow.
/obj/effect/abstract/apartment_content_escrow_cell
	name = "apartment content escrow cell"
	desc = "Runtime-only isolated storage for one apartment object graph."
	anchored = TRUE
	density = FALSE
	invisibility = INVISIBILITY_ABSTRACT
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	resistance_flags = INDESTRUCTIBLE | FIRE_PROOF | ACID_PROOF | LAVA_PROOF | FREEZE_PROOF \
		| UNACIDABLE | SHUTTLE_CRUSH_PROOF
	var/datum/weakref/escrow_ref
	var/datum/weakref/expected_root_ref
	var/expected_root_reference_key
	var/root_index

/obj/effect/abstract/apartment_content_escrow_cell/Initialize(mapload)
	. = ..()
	RegisterSignal(src, COMSIG_PREQDELETED, PROC_REF(block_delete_while_nonempty))
	RegisterSignal(src, COMSIG_MOVABLE_PRE_MOVE, PROC_REF(block_ordinary_relocation))
	RegisterSignal(src, COMSIG_MOVABLE_PRE_UNCONDITIONAL_MOVE, PROC_REF(block_unconditional_relocation))

/obj/effect/abstract/apartment_content_escrow_cell/Destroy(force)
	if(length(contents))
		return QDEL_HINT_LETMELIVE
	escrow_ref = null
	expected_root_ref = null
	return ..()

/obj/effect/abstract/apartment_content_escrow_cell/proc/block_delete_while_nonempty(datum/source, force)
	SIGNAL_HANDLER
	if(length(contents))
		return TRUE

/obj/effect/abstract/apartment_content_escrow_cell/proc/block_ordinary_relocation(atom/movable/source, atom/destination)
	SIGNAL_HANDLER
	return COMPONENT_MOVABLE_BLOCK_PRE_MOVE

/obj/effect/abstract/apartment_content_escrow_cell/proc/block_unconditional_relocation(atom/movable/source, atom/destination, movement_kind)
	SIGNAL_HANDLER
	return COMPONENT_MOVABLE_BLOCK_UNCONDITIONAL_MOVE

/// One short-lived save-before-deload transaction. The container-owned save state is the lock; this datum only
/// carries the exact generation through checkpoint and the ordered physical phases.
/datum/apartment_unload_transaction
	var/datum/controller/subsystem/apartments/subsystem
	var/datum/apartment_save_state/save_state
	var/datum/weakref/container_ref
	var/owner_ckey
	var/owner_slot_index
	var/owner_key
	var/expected_generation
	var/reason
	var/failure_reason
	var/guard_acquired = FALSE
	var/slot_guard_acquired = FALSE
	var/prepared = FALSE
	var/finalized = FALSE
	var/district_clear_only = FALSE
	var/unload_mode_configured = FALSE
	var/datum/weakref/guard_container_ref
	var/datum/apartment_save_state/guard_save_state
	var/datum/weakref/guard_state_container_ref
	/// One cached weakref identity shared by both save-state and district-slot guard edges.
	var/datum/weakref/guard_owner_ref
	var/datum/apartment_physical_unload_plan/physical_plan
	var/datum/apartment_content_escrow/content_escrow

/datum/apartment_unload_transaction/New(datum/controller/subsystem/apartments/subsystem, owner_ckey, owner_slot_index, reason, expected_container, expected_generation)
	src.subsystem = subsystem
	src.owner_ckey = ckey(owner_ckey)
	src.owner_slot_index = owner_slot_index
	src.owner_key = subsystem?.owner_key(src.owner_ckey, owner_slot_index)
	src.reason = reason
	container_ref = expected_container ? WEAKREF(expected_container) : null
	src.expected_generation = expected_generation
	guard_owner_ref = WEAKREF(src)

/datum/apartment_unload_transaction/Destroy()
	// Destroy cannot run arbitrary item restoration/canonicalization. Ordinary coordinators must resolve first;
	// an unexpected disposal retains and quarantines the exact escrow evidence instead of yielding from Destroy().
	var/datum/apartment_content_escrow/registered_escrow = subsystem?.resolve_active_apartment_content_escrow(src)
	if(registered_escrow && !QDELETED(registered_escrow))
		subsystem?.retain_unresolved_apartment_content_escrow(registered_escrow, failure_reason || "transaction_disposed_unresolved")
	else if(!finalized && (prepared || content_escrow || physical_plan))
		var/datum/pinned_container = guard_container_ref?.resolve()
		if(pinned_container && !QDELETED(pinned_container))
			subsystem?.quarantine_apartment_container(pinned_container, failure_reason || "transaction_registry_lost")
	release_guard(FALSE)
	content_escrow = null
	subsystem = null
	save_state = null
	guard_save_state = null
	guard_state_container_ref = null
	guard_owner_ref = null
	container_ref = null
	guard_container_ref = null
	physical_plan = null
	return ..()

/datum/apartment_unload_transaction/proc/acquire_guard()
	if(!subsystem || !owner_key || isnull(owner_slot_index) \
		|| !guard_owner_ref || guard_owner_ref.resolve() != src)
		failure_reason = APARTMENT_UNLOAD_FAILURE_STALE
		return FALSE
	var/datum/active_container = subsystem.active_owned_apartments[owner_key]
	if(!active_container || QDELETED(active_container))
		failure_reason = APARTMENT_UNLOAD_FAILURE_STALE
		return FALSE
	if(container_ref && container_ref.resolve() != active_container)
		failure_reason = APARTMENT_UNLOAD_FAILURE_STALE
		return FALSE
	if(subsystem.is_apartment_container_quarantined(active_container))
		failure_reason = APARTMENT_UNLOAD_FAILURE_QUARANTINED
		return FALSE
	container_ref = WEAKREF(active_container)
	guard_container_ref = container_ref
	var/datum/apartment_save_state/current_state = subsystem.resolve_current_apartment_save_state(owner_key)
	if(!current_state || current_state.owner_ckey != owner_ckey || current_state.owner_slot_index != owner_slot_index)
		failure_reason = APARTMENT_UNLOAD_FAILURE_STALE
		return FALSE
	if(!isnull(expected_generation) && current_state.load_generation != expected_generation)
		failure_reason = APARTMENT_UNLOAD_FAILURE_STALE
		return FALSE
	if(current_state.save_in_progress || current_state.unload_in_progress \
		|| current_state.unload_guard_owner_ref)
		failure_reason = APARTMENT_UNLOAD_FAILURE_BUSY
		return FALSE
	if(istype(active_container, /datum/district_slot))
		var/datum/district_slot/slot = active_container
		if(slot.unload_in_progress || slot.unload_guard_owner_ref || slot.quarantined)
			failure_reason = APARTMENT_UNLOAD_FAILURE_BUSY
			return FALSE
		slot.unload_guard_owner_ref = guard_owner_ref
		slot.unload_in_progress = TRUE
		slot_guard_acquired = TRUE
	save_state = current_state
	guard_save_state = current_state
	guard_state_container_ref = current_state.container_ref
	expected_generation = current_state.load_generation
	current_state.unload_guard_owner_ref = guard_owner_ref
	current_state.unload_in_progress = TRUE
	current_state.cancel_queued_timer()
	guard_acquired = TRUE
	return TRUE

/// Exact two-edge unload capability. The shared weakref identity prevents a stale transaction from validating or
/// releasing a later transaction's Boolean gate after an ABA-style ownership replacement.
/datum/apartment_unload_transaction/proc/guard_capability_matches(require_save_state = TRUE)
	var/datum/container = guard_container_ref?.resolve()
	if(!guard_acquired || !guard_owner_ref || guard_owner_ref.resolve() != src \
		|| !container || QDELETED(container) || container_ref != guard_container_ref \
		|| container_ref?.resolve() != container)
		return FALSE
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		if(!slot_guard_acquired || !slot.unload_in_progress \
			|| slot.unload_guard_owner_ref != guard_owner_ref)
			return FALSE
	else if(slot_guard_acquired)
		return FALSE
	if(!require_save_state)
		return TRUE
	var/datum/apartment_save_state/state = guard_save_state
	return state && !QDELETED(state) && save_state == state \
		&& state.container_ref == guard_state_container_ref \
		&& state.container_ref?.resolve() == container \
		&& state.unload_in_progress && state.unload_guard_owner_ref == guard_owner_ref

/datum/apartment_unload_transaction/proc/checkpoint_apartment(list/retained_snapshot_out)
	if(!save_state || QDELETED(save_state))
		return FALSE
	return subsystem.checkpoint_apartment_save_state(
		save_state,
		FALSE,
		TRUE,
		retained_snapshot_out = retained_snapshot_out,
	)

/// Sanitizes exceptional force-inserted denied objects before the canonical checkpoint. The unload guard is already
/// held, and the exact container/state/authority capability is revalidated after every movement callback.
/datum/apartment_unload_transaction/proc/eject_denied_contents_before_checkpoint()
	var/datum/container = guard_container_ref?.resolve()
	var/datum/apartment_save_state/state = guard_save_state
	if(!guard_capability_matches(TRUE) \
		|| !container || QDELETED(container) || container_ref != guard_container_ref \
		|| container_ref?.resolve() != container || save_state != state || !state || QDELETED(state) \
		|| state.container_ref != guard_state_container_ref || state.container_ref?.resolve() != container \
		|| !state.unload_in_progress \
		|| !subsystem.apartment_save_state_matches(state, owner_key, guard_state_container_ref, expected_generation) \
		|| !state.checkpoint_authority_matches(subsystem))
		return FALSE
	var/turf/bottom_left = subsystem.get_apartment_bottom_left(container)
	var/area/misc/condo/current_area = bottom_left ? get_area(bottom_left) : null
	if(istype(current_area) \
		&& current_area.eject_blacklisted_items(subsystem.resolve_apartment_exterior_turf(container) || find_safe_turf()) != TRUE)
		return FALSE
	return guard_capability_matches(TRUE) \
		&& container_ref == guard_container_ref && container_ref?.resolve() == container \
		&& save_state == state && !QDELETED(state) && state.container_ref == guard_state_container_ref \
		&& state.container_ref?.resolve() == container \
		&& subsystem.apartment_save_state_matches(state, owner_key, guard_state_container_ref, expected_generation) \
		&& state.checkpoint_authority_matches(subsystem)

/datum/apartment_unload_transaction/proc/install_content_escrow(datum/apartment_snapshot/snapshot, require_authenticated)
	if(!snapshot || QDELETED(snapshot) || content_escrow)
		return FALSE
	var/datum/container = container_ref?.resolve()
	var/datum/apartment_content_escrow/escrow = new(APARTMENT_ESCROW_PHASE_BOUND)
	content_escrow = escrow
	if(!escrow.configure(subsystem, src, container, save_state, snapshot, require_authenticated))
		content_escrow = null
		qdel(snapshot)
		qdel(escrow)
		return FALSE
	return TRUE

/datum/apartment_unload_transaction/proc/resolve_registered_content_escrow()
	return subsystem?.resolve_active_apartment_content_escrow(src)

/datum/apartment_unload_transaction/proc/resolve_pinned_container()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(escrow)
		return escrow.expected_transaction_container_ref?.resolve()
	return guard_container_ref?.resolve()

/datum/apartment_unload_transaction/proc/resolve_pinned_save_state()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(escrow)
		return escrow.expected_save_state
	return guard_save_state

/// The caller-selected physical mode is frozen after checkpoint and before any callback-capable planner.
/datum/apartment_unload_transaction/proc/configure_physical_mode(district_clear_only)
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(!prepared || finalized || unload_mode_configured || physical_plan \
		|| !escrow || content_escrow != escrow \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_BOUND))
		return FALSE
	src.district_clear_only = !!district_clear_only
	unload_mode_configured = TRUE
	if(!escrow.bind_transaction_mode(src, src.district_clear_only) \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_BOUND))
		return FALSE
	return TRUE

/datum/apartment_unload_transaction/proc/prepare()
	if(prepared || finalized || !acquire_guard())
		return FALSE
	if(!subsystem.validate_apartment_unload_authority(owner_ckey, owner_slot_index, container_ref?.resolve()) \
		|| !save_state.checkpoint_authority_matches(subsystem))
		failure_reason = APARTMENT_UNLOAD_FAILURE_AUTHORITY
		release_guard()
		return FALSE
	if(!eject_denied_contents_before_checkpoint())
		failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
		release_guard()
		return FALSE
	var/list/retained_snapshot_out = list()
	if(!checkpoint_apartment(retained_snapshot_out))
		failure_reason = save_state.checkpoint_failure_reason || APARTMENT_UNLOAD_FAILURE_CHECKPOINT
		release_guard()
		return FALSE
	var/datum/apartment_snapshot/snapshot = retained_snapshot_out["snapshot"]
	if(!install_content_escrow(snapshot, TRUE))
		failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
		release_guard()
		return FALSE
	prepared = TRUE
	return TRUE

/// Deliberately omits only the content checkpoint. Kept private to the named administrator recovery boundary;
/// authority, physical preflight, evacuation, protected replacement, runtime detach, and metadata order are shared.
/datum/apartment_unload_transaction/proc/prepare_without_checkpoint_for_administrator_recovery()
	if(prepared || finalized || !acquire_guard())
		return FALSE
	if(!subsystem.validate_apartment_unload_authority(owner_ckey, owner_slot_index, container_ref?.resolve()) \
		|| !save_state.checkpoint_authority_matches(subsystem))
		failure_reason = APARTMENT_UNLOAD_FAILURE_AUTHORITY
		release_guard()
		return FALSE
	if(!eject_denied_contents_before_checkpoint())
		failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
		release_guard()
		return FALSE
	var/datum/apartment_snapshot/snapshot = save_state.capture_snapshot(subsystem)
	if(!snapshot || !install_content_escrow(snapshot, FALSE))
		failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
		release_guard()
		return FALSE
	prepared = TRUE
	return TRUE

/datum/apartment_unload_transaction/proc/preflight_physical_unload()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(!prepared || finalized || !unload_mode_configured || physical_plan \
		|| !escrow || content_escrow != escrow \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_BOUND))
		return FALSE
	var/datum/apartment_physical_unload_plan/candidate_plan = subsystem.build_apartment_physical_unload_plan(
		escrow.container_ref?.resolve(),
		district_clear_only,
		escrow.retained_snapshot,
	)
	if(!candidate_plan || physical_plan || content_escrow != escrow \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_BOUND))
		QDEL_NULL(candidate_plan)
		return FALSE
	physical_plan = candidate_plan
	if(!escrow.bind_physical_plan(src, candidate_plan) \
		|| !escrow.transition_phase(APARTMENT_ESCROW_PHASE_BOUND, APARTMENT_ESCROW_PHASE_PREFLIGHTED) \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_PREFLIGHTED))
		if(physical_plan == candidate_plan)
			physical_plan = null
		qdel(candidate_plan)
		return FALSE
	return TRUE

/datum/apartment_unload_transaction/proc/transition_to_evacuation()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(!escrow || content_escrow != escrow \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_PREFLIGHTED) \
		|| !escrow.acquire_living_arrival_barrier() \
		|| !escrow.transition_phase(APARTMENT_ESCROW_PHASE_PREFLIGHTED, APARTMENT_ESCROW_PHASE_EVACUATING))
		return FALSE
	return escrow.verify_integrity(APARTMENT_ESCROW_PHASE_EVACUATING)

/datum/apartment_unload_transaction/proc/evacuate_living_occupants()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(!escrow || content_escrow != escrow || !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_EVACUATING))
		return FALSE
	if(!subsystem.evacuate_apartment_for_unload(escrow.container_ref?.resolve(), list(escrow)))
		return FALSE
	return escrow.seal_living_arrival_barrier() \
		&& escrow.verify_integrity(APARTMENT_ESCROW_PHASE_EVACUATING, TRUE)

/datum/apartment_unload_transaction/proc/seal_living_arrival_barrier()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	return !!escrow && content_escrow == escrow \
		&& escrow.seal_living_arrival_barrier() \
		&& escrow.verify_integrity(APARTMENT_ESCROW_PHASE_EVACUATING, TRUE)

/datum/apartment_unload_transaction/proc/eject_blacklisted_contents()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(!escrow || content_escrow != escrow || !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_EVACUATING, TRUE))
		return FALSE
	var/datum/container = escrow.container_ref?.resolve()
	var/turf/bottom_left = subsystem.get_apartment_bottom_left(container)
	var/area/misc/condo/current_area = bottom_left ? get_area(bottom_left) : null
	if(istype(current_area))
		current_area.eject_blacklisted_items(subsystem.resolve_apartment_exterior_turf(container) || find_safe_turf())
	return escrow.verify_integrity(APARTMENT_ESCROW_PHASE_EVACUATING, TRUE)

/datum/apartment_unload_transaction/proc/seize_content_escrow()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	return !!escrow && content_escrow == escrow && escrow.phase == APARTMENT_ESCROW_PHASE_EVACUATING \
		&& escrow.seize_roots()

/// Reversible batch preparation. Every district transaction reaches PHYSICAL before any irreversible flag is set.
/datum/apartment_unload_transaction/proc/prepare_physical_commit()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(!escrow || content_escrow != escrow || escrow.physical_commit_started \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_SEIZED, TRUE) \
		|| !escrow.transition_phase(APARTMENT_ESCROW_PHASE_SEIZED, APARTMENT_ESCROW_PHASE_PHYSICAL) \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_PHYSICAL, TRUE))
		return FALSE
	return TRUE

/// Callback-capable final precheck. The following publication method intentionally performs no canonicalization.
/datum/apartment_unload_transaction/proc/can_publish_physical_commit()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	return !!escrow && content_escrow == escrow && !escrow.physical_commit_started \
		&& escrow.verify_integrity(APARTMENT_ESCROW_PHASE_PHYSICAL, TRUE) \
		&& escrow.transaction_capability_matches(TRUE)

/// No-yield publication immediately preceding the first physical mutation. The vacant-shell rollback copy is
/// retired in the same synchronous boundary so lower legacy code cannot reconstruct a second reachable graph.
/datum/apartment_unload_transaction/proc/publish_physical_commit_started()
	SHOULD_NOT_SLEEP(TRUE)
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(!escrow || content_escrow != escrow || escrow.phase != APARTMENT_ESCROW_PHASE_PHYSICAL \
		|| escrow.physical_commit_started || !escrow.transaction_capability_matches(TRUE))
		return FALSE
	var/datum/apartment_physical_unload_plan/plan = escrow.physical_plan_ref?.resolve()
	if(plan.mode == "district_vacant_shell")
		plan.authenticated_rollback_record = null
		escrow.expected_physical_plan_rollback_record = null
		escrow.expected_physical_plan_rollback_fingerprint = null
	escrow.physical_commit_started = TRUE
	return escrow.transaction_capability_matches(TRUE)

/datum/apartment_unload_transaction/proc/mark_physical_commit_started()
	return prepare_physical_commit() \
		&& can_publish_physical_commit() \
		&& publish_physical_commit_started()

/datum/apartment_unload_transaction/proc/apply_physical_unload()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(!escrow || content_escrow != escrow || !escrow.physical_commit_started \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_PHYSICAL, TRUE, TRUE))
		return FALSE
	var/datum/apartment_physical_unload_plan/plan = escrow.physical_plan_ref?.resolve()
	if(plan?.mode == "district_vacant_shell")
		if(!escrow.handoff_living_arrival_barrier_to_load_window() \
			|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_PHYSICAL, TRUE, TRUE))
			return FALSE
	var/applied = subsystem.apply_apartment_physical_unload(plan, escrow.living_arrival_barrier)
	return applied && escrow.verify_integrity(APARTMENT_ESCROW_PHASE_PHYSICAL, TRUE, FALSE)

/datum/apartment_unload_transaction/proc/detach_runtime_tracking()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(!escrow || content_escrow != escrow \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_PHYSICAL, TRUE, FALSE))
		return FALSE
	var/datum/container = escrow.container_ref?.resolve()
	var/datum/apartment_physical_unload_plan/plan = escrow.physical_plan_ref?.resolve()
	if(!subsystem.detach_apartment_runtime_tracking(container, plan))
		return FALSE
	return escrow.verify_integrity(APARTMENT_ESCROW_PHASE_PHYSICAL, TRUE, FALSE)

/datum/apartment_unload_transaction/proc/transition_to_metadata()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	return !!escrow && content_escrow == escrow \
		&& escrow.verify_integrity(APARTMENT_ESCROW_PHASE_PHYSICAL, TRUE, FALSE) \
		&& escrow.transition_phase(APARTMENT_ESCROW_PHASE_PHYSICAL, APARTMENT_ESCROW_PHASE_METADATA) \
		&& escrow.verify_integrity(APARTMENT_ESCROW_PHASE_METADATA, TRUE, FALSE)

/datum/apartment_unload_transaction/proc/commit_unloaded_metadata()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(!escrow || content_escrow != escrow \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_METADATA, TRUE, FALSE))
		return FALSE
	var/datum/container = escrow.container_ref?.resolve()
	if(!subsystem.commit_apartment_unloaded_metadata(container, escrow.expected_district_clear_only))
		return FALSE
	return escrow.verify_integrity(APARTMENT_ESCROW_PHASE_METADATA, TRUE, FALSE, FALSE)

/datum/apartment_unload_transaction/proc/resolve_content_escrow_success()
	if(!prepare_content_escrow_success() || !cleanup_content_escrow_success() \
		|| !can_finalize_content_escrow_success() || !finalize_content_escrow_success())
		return FALSE
	return TRUE

/datum/apartment_unload_transaction/proc/prepare_content_escrow_success()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	return !!escrow && content_escrow == escrow && escrow.prepare_success_resolution()

/datum/apartment_unload_transaction/proc/cleanup_content_escrow_success()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	return !!escrow && content_escrow == escrow && escrow.cleanup_success_originals()

/datum/apartment_unload_transaction/proc/can_finalize_content_escrow_success()
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	return !!escrow && content_escrow == escrow && escrow.can_finalize_success_resolution()

/datum/apartment_unload_transaction/proc/finalize_content_escrow_success()
	SHOULD_NOT_SLEEP(TRUE)
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	var/datum/apartment_physical_unload_plan/owned_plan = escrow?.physical_plan_ref?.resolve()
	var/datum/turf_reservation/condo/released_reservation
	if(owned_plan?.mode == "legacy_release")
		released_reservation = escrow.container_ref?.resolve()
		if(!istype(released_reservation) || QDELETED(released_reservation) \
			|| length(released_reservation.reserved_turfs) || length(released_reservation.cordon_turfs))
			return FALSE
	if(!escrow || content_escrow != escrow || !escrow.finalize_success_resolution())
		return FALSE
	content_escrow = null
	physical_plan = null
	qdel(owned_plan)
	qdel(escrow)
	finalized = TRUE
	if(released_reservation && !release_and_qdel_turf_reservation(released_reservation))
		subsystem.quarantine_apartment_container(released_reservation, APARTMENT_UNLOAD_FAILURE_METADATA)
		return FALSE
	return TRUE

/// Returns TRUE when the failed operation is safely contained: either exact live state was restored, authenticated
/// bytes were reconstructed before the physical boundary, or post-physical evidence was retained and quarantined.
/datum/apartment_unload_transaction/proc/resolve_content_escrow_failure(reason)
	failure_reason ||= reason || APARTMENT_UNLOAD_FAILURE_ESCROW
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(!escrow && content_escrow?.retained_as_unresolved \
		&& (content_escrow in subsystem.unresolved_content_escrows) \
		&& content_escrow.transaction_ref?.resolve() == src)
		escrow = content_escrow
	if(!escrow)
		if(prepared || content_escrow)
			var/datum/container = resolve_pinned_container()
			if(container && !QDELETED(container))
				subsystem.quarantine_apartment_container(container, failure_reason)
			finalized = TRUE
			return FALSE
		finalized = TRUE
		return TRUE
	if(content_escrow != escrow)
		escrow.record_failure_evidence("transaction_escrow_identity_mismatch")
	var/datum/apartment_physical_unload_plan/owned_plan = escrow.physical_plan_ref?.resolve()
	var/contained = escrow.resolve_failure(failure_reason)
	if(escrow.resolved)
		content_escrow = null
		physical_plan = null
		qdel(owned_plan)
		qdel(escrow)
	else if(escrow.retained_as_unresolved)
		content_escrow = null
		physical_plan = null
	finalized = TRUE
	return contained

/// All fallible work precedes metadata removal. Protection stays attached throughout preflight, verified evacuation,
/// and physical replacement; only an already-empty/replaced footprint may lose its old runtime tracking.
/datum/apartment_unload_transaction/proc/finalize(district_clear_only = FALSE)
	if(!prepared || finalized)
		return FALSE
	var/success = configure_physical_mode(district_clear_only)
	if(success)
		success = preflight_physical_unload()
	if(!success)
		failure_reason = APARTMENT_UNLOAD_FAILURE_PREFLIGHT
	if(success)
		success = transition_to_evacuation()
		if(!success)
			failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
	if(success)
		// A clear-only caller does not evacuate, but must still prove the footprint empty and seal arrivals before
		// the first content or physical mutation. Ordinary unload seals the same barrier after verified evacuation.
		success = district_clear_only ? seal_living_arrival_barrier() : evacuate_living_occupants()
		if(!success)
			failure_reason = APARTMENT_UNLOAD_FAILURE_EVACUATION
	if(success)
		success = eject_blacklisted_contents()
		if(!success)
			failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
	if(success)
		success = seize_content_escrow()
		if(!success)
			failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
	if(success)
		success = mark_physical_commit_started()
		if(!success)
			failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
	if(success)
		success = apply_physical_unload()
		if(!success)
			failure_reason = subsystem.is_apartment_container_quarantined(resolve_pinned_container()) \
				? APARTMENT_UNLOAD_FAILURE_QUARANTINED \
				: APARTMENT_UNLOAD_FAILURE_PHYSICAL
	if(success)
		success = detach_runtime_tracking()
		if(!success)
			failure_reason = APARTMENT_UNLOAD_FAILURE_RUNTIME_DETACH
			subsystem.quarantine_apartment_container(resolve_pinned_container(), failure_reason)
	if(success)
		success = transition_to_metadata()
		if(!success)
			failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
	if(success)
		success = commit_unloaded_metadata()
		if(!success)
			failure_reason = APARTMENT_UNLOAD_FAILURE_METADATA
			subsystem.quarantine_apartment_container(resolve_pinned_container(), failure_reason)
	if(success)
		success = resolve_content_escrow_success()
		if(!success)
			failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
	if(!success)
		resolve_content_escrow_failure(failure_reason)
	release_guard(FALSE)
	return success

/datum/apartment_unload_transaction/proc/execute(district_clear_only = FALSE)
	if(!prepare())
		return FALSE
	return finalize(district_clear_only)

/datum/apartment_unload_transaction/proc/release_guard(resolve_failure = TRUE)
	var/datum/apartment_content_escrow/registered_escrow = resolve_registered_content_escrow()
	if(resolve_failure)
		if(registered_escrow && !QDELETED(registered_escrow) \
			&& !registered_escrow.resolved && !registered_escrow.retained_as_unresolved)
			resolve_content_escrow_failure(failure_reason || "transaction_guard_released")
		else if(!finalized && !registered_escrow && (prepared || content_escrow || physical_plan))
			var/datum/registry_lost_container = guard_container_ref?.resolve()
			if(registry_lost_container && !QDELETED(registry_lost_container))
				subsystem?.quarantine_apartment_container(registry_lost_container, failure_reason || "transaction_registry_lost")
	if(!guard_acquired)
		return !slot_guard_acquired
	var/datum/pinned_container = guard_container_ref?.resolve()
	var/datum/apartment_save_state/pinned_state = guard_save_state
	var/release_clean = !!pinned_container && !QDELETED(pinned_container)
	var/state_edge_released = FALSE
	if(slot_guard_acquired)
		var/datum/district_slot/slot = pinned_container
		if(slot && !QDELETED(slot) && slot.unload_guard_owner_ref == guard_owner_ref)
			if(!slot.unload_in_progress)
				release_clean = FALSE
			slot.unload_in_progress = FALSE
			slot.unload_guard_owner_ref = null
		else
			release_clean = FALSE
		slot_guard_acquired = FALSE
	if(pinned_state && !QDELETED(pinned_state))
		if(pinned_state.unload_guard_owner_ref == guard_owner_ref)
			if(!pinned_state.unload_in_progress)
				release_clean = FALSE
			pinned_state.unload_in_progress = FALSE
			pinned_state.unload_guard_owner_ref = null
			state_edge_released = TRUE
		else
			release_clean = FALSE
	else if(!finalized)
		release_clean = FALSE
	guard_acquired = FALSE
	if(!release_clean && pinned_container && !QDELETED(pinned_container))
		subsystem?.quarantine_apartment_container(pinned_container, failure_reason || "unload_guard_owner_mismatch")
	if(release_clean && state_edge_released \
		&& pinned_state.revision > pinned_state.saved_revision \
		&& !subsystem.is_apartment_container_quarantined(pinned_container))
		subsystem.schedule_apartment_autosave(pinned_state.owner_key, world.time, retry = TRUE)
	return release_clean

/datum/controller/subsystem/apartments/proc/get_apartment_save_state(container)
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		return slot.apartment_save_state
	var/datum/turf_reservation/condo/reservation = container
	return reservation?.apartment_save_state

/datum/controller/subsystem/apartments/proc/set_apartment_save_state(container, datum/apartment_save_state/state)
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		slot.apartment_save_state = state
		return TRUE
	var/datum/turf_reservation/condo/reservation = container
	if(!istype(reservation))
		return FALSE
	reservation.apartment_save_state = state
	return TRUE

/// Resolves only a state that still owns the active key, live container, and exact load generation.
/datum/controller/subsystem/apartments/proc/resolve_current_apartment_save_state(key)
	var/datum/container = active_owned_apartments[key]
	if(!container || QDELETED(container))
		return null
	var/datum/apartment_save_state/state = get_apartment_save_state(container)
	if(!state || QDELETED(state) || state.owner_key != key || state.container_ref?.resolve() != container)
		return null
	return state

/datum/controller/subsystem/apartments/proc/apartment_save_state_matches(datum/apartment_save_state/state, key, datum/weakref/expected_container_ref, expected_generation)
	if(!state || QDELETED(state) || state.owner_key != key || state.load_generation != expected_generation \
		|| state.container_ref != expected_container_ref)
		return FALSE
	var/datum/container = state.container_ref?.resolve()
	if(!container || QDELETED(container) || expected_container_ref?.resolve() != container)
		return FALSE
	return active_owned_apartments[key] == container && get_apartment_save_state(container) == state

/// Installs a clean generation after template construction/restore has completed, then tracks only admitted object
/// graphs. A failed baseline capture leaves a null fingerprint and is retried by the bounded audit backstop.
/datum/controller/subsystem/apartments/proc/initialize_apartment_save_state(datum/container, ckey_value, slot_index, datum/apartment_load_authority_token/authority_token)
	var/key = owner_key(ckey_value, slot_index)
	if(!key || !container || QDELETED(container))
		return FALSE
	clear_apartment_save_state(container)
	var/datum/apartment_save_state/state = new(container, key, ckey(ckey_value), slot_index, ++next_apartment_save_generation)
	set_apartment_save_state(container, state)
	if(authority_token && !bind_apartment_save_state_authority(state, authority_token.database_ref?.resolve(), authority_token.authority_load_status, authority_token.authority_snapshot))
		clear_apartment_save_state(container)
		return FALSE
	var/datum/apartment_snapshot/baseline = state.capture_snapshot(src)
	if(baseline)
		state.last_fingerprint = baseline.fingerprint
		state.observed_fingerprint = baseline.fingerprint
		qdel(baseline)
	else
		log_runtime("Apartment ([key]) could not establish its initial canonical autosave fingerprint; the periodic audit will retry.")
	attach_apartment_container_trackers(container, state)
	return TRUE

/// Freezes the complete authority document and exact private database identity that authorized one publication.
/datum/controller/subsystem/apartments/proc/bind_apartment_save_state_authority(
	datum/apartment_save_state/state,
	datum/json_database/apartment_authority/database,
	authority_load_status,
	list/authority_snapshot,
)
	if(!state || !database || !islist(authority_snapshot))
		return FALSE
	state.authority_database_ref = WEAKREF(database)
	state.authority_load_status = authority_load_status
	state.authority_snapshot = authority_snapshot.Copy()
	return TRUE

/// Reauthenticates a loaded generation against the exact complete authority publication that created it.
/datum/controller/subsystem/apartments/proc/apartment_save_state_authority_matches(datum/apartment_save_state/state)
	var/datum/json_database/apartment_authority/database = state?.authority_database_ref?.resolve()
	if(!state || !database || authority_registries[state.owner_key] != database || database.get_load_status() != state.authority_load_status)
		return FALSE
	var/list/current_authority = get_apartment_authority(state.owner_ckey, state.owner_slot_index)
	return islist(current_authority) \
		&& islist(state.authority_snapshot) \
		&& deep_compare_list(current_authority, state.authority_snapshot) \
		&& authority_matches_district_assignment(current_authority)

/datum/controller/subsystem/apartments/proc/clear_apartment_save_state(container)
	if(!container)
		return
	var/datum/apartment_save_state/state = get_apartment_save_state(container)
	if(!state)
		return
	state.suppression_depth++
	detach_apartment_persistence_trackers(container)
	set_apartment_save_state(container, null)
	qdel(state)

/datum/controller/subsystem/apartments/proc/is_apartment_unload_in_progress(container)
	var/datum/apartment_save_state/state = get_apartment_save_state(container)
	var/unload_guarded = !!state?.unload_in_progress || !!state?.unload_guard_owner_ref
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		unload_guarded ||= slot.unload_in_progress || !!slot.unload_guard_owner_ref
	return unload_guarded || is_apartment_container_quarantined(container)

/datum/controller/subsystem/apartments/proc/is_apartment_container_quarantined(container)
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		if(slot.quarantined)
			return TRUE
		return !!SSdistricts.districts[slot.block_instance?.district_id]?.quarantined
	var/datum/turf_reservation/condo/reservation = container
	return !!reservation?.quarantined

/datum/controller/subsystem/apartments/proc/quarantine_apartment_container(container, reason)
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		slot.quarantined = TRUE
		slot.quarantine_reason = reason
		return TRUE
	var/datum/turf_reservation/condo/reservation = container
	if(!istype(reservation))
		return FALSE
	reservation.quarantined = TRUE
	reservation.quarantine_reason = reason
	return TRUE

/datum/controller/subsystem/apartments/proc/get_apartment_checkpoint_block_reason(datum/apartment_save_state/state)
	if(is_apartment_container_quarantined(state.container_ref?.resolve()))
		return APARTMENT_UNLOAD_FAILURE_QUARANTINED
	if(has_unresolved_apartment_content_escrow(state.owner_key))
		return APARTMENT_UNLOAD_FAILURE_ESCROW
	return null

/// Records one meaningful persisted mutation. `now` is explicit for deterministic scheduler tests.
/datum/controller/subsystem/apartments/proc/mark_apartment_dirty(container, reason, now = world.time)
	var/datum/apartment_save_state/state = get_apartment_save_state(container)
	if(!state || QDELETED(state) || state.container_ref?.resolve() != container || state.suppression_depth \
		|| state.unload_in_progress || get_apartment_checkpoint_block_reason(state))
		return FALSE
	state.revision++
	if(isnull(state.first_dirty_at))
		state.first_dirty_at = now
	state.last_dirty_at = now
	schedule_apartment_autosave(state.owner_key, now)
	return TRUE

/// Maintains one active timer. Later edits only move the desired deadline; the existing earlier callback wakes and
/// reschedules the remaining interval rather than allocating one timer per edit.
/datum/controller/subsystem/apartments/proc/schedule_apartment_autosave(key, now = world.time, retry = FALSE)
	var/datum/apartment_save_state/state = resolve_current_apartment_save_state(key)
	if(!state || state.revision <= state.saved_revision || state.suppression_depth \
		|| state.unload_in_progress || get_apartment_checkpoint_block_reason(state))
		return FALSE
	var/due_at
	if(retry)
		state.retry_at = max(state.retry_at || 0, now + APARTMENT_AUTOSAVE_RETRY_DELAY)
		due_at = state.retry_at
	else
		due_at = min(state.last_dirty_at + APARTMENT_AUTOSAVE_QUIET_PERIOD, state.first_dirty_at + APARTMENT_AUTOSAVE_MAX_DELAY)
		if(state.retry_at && state.retry_at > now)
			due_at = max(due_at, state.retry_at)
	state.timer_due_at = due_at
	if(state.timer_id)
		return TRUE
	state.timer_revision = state.revision
	state.timer_id = state.start_timer(src, key, max(0, due_at - now), state.timer_revision)
	return !isnull(state.timer_id)

/// Timer callback. Old generations and callbacks superseded by another active timer are pure no-ops. The one
/// currently active timer may wake early after coalescing and reschedule the remaining interval.
/datum/controller/subsystem/apartments/proc/run_apartment_autosave(key, datum/weakref/weak_container, load_generation, captured_revision, now = world.time)
	var/datum/apartment_save_state/state = resolve_current_apartment_save_state(key)
	if(!apartment_save_state_matches(state, key, weak_container, load_generation))
		return FALSE
	if(state.timer_revision != captured_revision)
		return FALSE
	state.timer_id = null
	state.timer_revision = null
	if(state.timer_due_at && now < state.timer_due_at)
		schedule_apartment_autosave(key, now)
		return FALSE
	state.timer_due_at = null
	// This is the active timer at its deadline; checkpoint captures the latest revision and revalidates it.
	// Requeuing solely for intervening edits would let continuous changes postpone the hard deadline forever.
	return checkpoint_apartment_save_state(state, FALSE, FALSE, now)

/// Captures exactly one canonical view and commits it only if the owner/container/generation/revision are still
/// stable. A false-positive dirty event whose fingerprint is unchanged becomes clean without a disk write.
/datum/controller/subsystem/apartments/proc/checkpoint_apartment_save_state(
	datum/apartment_save_state/state,
	force_disk,
	verify_clean,
	now = world.time,
	list/retained_snapshot_out,
)
	if(!state || QDELETED(state) || state.save_in_progress || (!isnull(retained_snapshot_out) && !islist(retained_snapshot_out)))
		return FALSE
	if(retained_snapshot_out)
		retained_snapshot_out.Remove("snapshot")
	state.checkpoint_failure_reason = null
	var/key = state.owner_key
	var/datum/weakref/captured_container_ref = state.container_ref
	var/captured_generation = state.load_generation
	var/captured_revision = state.revision
	if(!apartment_save_state_matches(state, key, captured_container_ref, captured_generation))
		return FALSE
	state.checkpoint_failure_reason = get_apartment_checkpoint_block_reason(state)
	if(state.checkpoint_failure_reason)
		state.cancel_queued_timer()
		return FALSE
	var/datum/weakref/captured_authority_database_ref = state.authority_database_ref
	var/datum/json_database/apartment_authority/captured_authority_database = captured_authority_database_ref?.resolve()
	var/captured_authority_load_status = state.authority_load_status
	if(!state.checkpoint_authority_matches(src))
		state.checkpoint_failure_reason = APARTMENT_UNLOAD_FAILURE_AUTHORITY
		if(state.revision > state.saved_revision)
			schedule_apartment_autosave(key, now, TRUE)
		return FALSE
	var/list/captured_authority_snapshot = state.authority_snapshot?.Copy()
	var/captured_authority_generation = captured_authority_snapshot?["current_generation"]
	state.save_in_progress = TRUE
	var/datum/apartment_snapshot/snapshot = state.capture_snapshot(src)
	if(!snapshot)
		state.checkpoint_failure_reason = APARTMENT_UNLOAD_FAILURE_CHECKPOINT
		state.save_in_progress = FALSE
		if(apartment_save_state_matches(state, key, captured_container_ref, captured_generation) && state.revision > state.saved_revision)
			// A newer revision that invalidated traversal keeps its ordinary quiet/hard deadline. A stable
			// revision that could not be canonicalized is a real save failure and must not zero-delay spin.
			schedule_apartment_autosave(key, now, retry = state.revision == captured_revision)
		return FALSE
	var/state_still_matches = apartment_save_state_matches(state, key, captured_container_ref, captured_generation)
	var/authority_still_matches = state.checkpoint_authority_matches(src)
	state.checkpoint_failure_reason = get_apartment_checkpoint_block_reason(state)
	if(!state_still_matches || state.revision != captured_revision || !authority_still_matches || state.checkpoint_failure_reason)
		if(!authority_still_matches)
			state.checkpoint_failure_reason = APARTMENT_UNLOAD_FAILURE_AUTHORITY
		qdel(snapshot)
		state.save_in_progress = FALSE
		if(apartment_save_state_matches(state, key, captured_container_ref, captured_generation) && state.revision > state.saved_revision)
			schedule_apartment_autosave(key, now)
		return FALSE

	// A lifecycle verification can discover a get_save_vars() mutation that emitted no common signal. The already
	// captured snapshot represents that new revision, so it can be committed without traversing the apartment twice.
	var/captured_snapshot_fingerprint = snapshot.fingerprint
	if(verify_clean && captured_snapshot_fingerprint != state.last_fingerprint && state.revision == state.saved_revision)
		state.revision++
		captured_revision = state.revision
		state.first_dirty_at = now
		state.last_dirty_at = now
		state.observed_fingerprint = captured_snapshot_fingerprint

	// verify_clean is a lifecycle integrity check, not a request to rewrite identical bytes. Non-verifying callers
	// may still explicitly force a new authenticated generation.
	var/retention_requested = islist(retained_snapshot_out)
	var/needs_commit = captured_snapshot_fingerprint != state.last_fingerprint \
		|| (force_disk && !verify_clean) \
		|| (retention_requested && captured_authority_snapshot?["has_saved_contents"] != TRUE)
	var/commit_result
	var/success = TRUE
	if(needs_commit)
		// Freeze an independent semantic copy before entering the lower commit seam. The store's canonical wrapper
		// and the snapshot otherwise share their nested lists, which would make an in-place result mutation compare
		// equal to its own mutated input instead of the exact captured state.
		var/list/expected_record = safe_json_decode(json_encode(snapshot.as_record(), JSON_PRETTY_PRINT))
		if(!islist(expected_record))
			success = FALSE
		else
			commit_result = state.commit_snapshot(src, snapshot)
			if(snapshot.fingerprint != captured_snapshot_fingerprint \
				|| !apartment_save_state_matches(state, key, captured_container_ref, captured_generation))
				success = FALSE
			else
				success = state.accept_committed_snapshot_result(
					src,
					commit_result,
					captured_authority_database,
					captured_authority_load_status,
					captured_authority_database_ref,
					captured_authority_snapshot,
					expected_record,
					captured_authority_generation,
				)
		if(QDELETED(state))
			if(istype(commit_result, /datum/apartment_content_store_result))
				qdel(commit_result)
			qdel(snapshot)
			return FALSE
		if(!success)
			state.restore_checkpoint_authority_binding(
				captured_authority_database_ref,
				captured_authority_load_status,
				captured_authority_snapshot,
			)
			var/datum/apartment_content_store_result/typed_result = istype(commit_result, /datum/apartment_content_store_result) ? commit_result : null
			state.checkpoint_failure_reason = typed_result?.success \
				? APARTMENT_UNLOAD_FAILURE_AUTHORITY \
				: APARTMENT_UNLOAD_FAILURE_CHECKPOINT
	if(success && retention_requested)
		if(needs_commit)
			var/datum/apartment_content_store_result/committed_result = commit_result
			success = snapshot.retain_authenticated_content_result(
				committed_result,
				content_store,
				key,
				state.authority_snapshot,
			)
		else
			// A clean unload still retains independently decoded, currently authenticated bytes. The live capture
			// must match that exact generation; a recovered-previous result cannot authorize destruction.
			var/datum/apartment_content_store_result/loaded_result = content_store.load_authenticated(
				state.owner_ckey,
				state.owner_slot_index,
				captured_authority_database,
			)
			success = loaded_result?.success \
				&& loaded_result.reason == APARTMENT_CONTENT_STORE_SUCCESS \
				&& !loaded_result.recovered_previous \
				&& apartment_save_state_matches(state, key, captured_container_ref, captured_generation) \
				&& state.revision == captured_revision \
				&& state.checkpoint_authority_matches(src) \
				&& captured_authority_database_ref?.resolve() == captured_authority_database \
				&& authority_registries[key] == captured_authority_database \
				&& captured_authority_database?.get_load_status() == captured_authority_load_status \
				&& deep_compare_list(loaded_result.authority, captured_authority_snapshot) \
				&& snapshot.retain_authenticated_content_result(
					loaded_result,
					content_store,
					key,
					captured_authority_snapshot,
				)
			qdel(loaded_result)
		if(!success)
			state.checkpoint_failure_reason = APARTMENT_UNLOAD_FAILURE_ESCROW
	if(QDELETED(state))
		if(istype(commit_result, /datum/apartment_content_store_result))
			qdel(commit_result)
		qdel(snapshot)
		return FALSE
	if(success)
		state.checkpoint_failure_reason = null
		state.last_fingerprint = captured_snapshot_fingerprint
		state.saved_revision = max(state.saved_revision, captured_revision)
		if(apartment_save_state_matches(state, key, captured_container_ref, captured_generation))
			if(state.revision == captured_revision)
				state.observed_fingerprint = captured_snapshot_fingerprint
				state.saved_revision = state.revision
				state.cancel_queued_timer()
				state.reset_clean_timing()
			else
				// The authenticated snapshot is valid, but a later mutation is still live and needs its own checkpoint.
				state.first_dirty_at = state.last_dirty_at
				state.retry_at = null
				schedule_apartment_autosave(key, now)
	else
		state.retry_at = now + APARTMENT_AUTOSAVE_RETRY_DELAY
		schedule_apartment_autosave(key, now, TRUE)
	if(success && retention_requested)
		retained_snapshot_out["snapshot"] = snapshot
		snapshot = null
	if(istype(commit_result, /datum/apartment_content_store_result))
		qdel(commit_result)
	if(snapshot)
		qdel(snapshot)
	state.save_in_progress = FALSE
	return success

/// Synchronous lifecycle boundary. `verify_clean` always fingerprints live canonical state and an unchanged
/// verified fingerprint never writes. `force_disk` applies only to non-verifying compatibility callers.
/datum/controller/subsystem/apartments/proc/flush_apartment_checkpoint(key, reason, force_disk, verify_clean = FALSE, now = world.time)
	var/datum/apartment_save_state/state = resolve_current_apartment_save_state(key)
	if(!state || state.unload_in_progress || get_apartment_checkpoint_block_reason(state))
		return FALSE
	state.cancel_queued_timer()
	if(!force_disk && !verify_clean && state.revision <= state.saved_revision)
		return TRUE
	return checkpoint_apartment_save_state(state, force_disk, verify_clean, now)

/datum/controller/subsystem/apartments/proc/begin_apartment_save_suppression(container)
	var/datum/apartment_save_state/state = get_apartment_save_state(container)
	if(!state)
		return FALSE
	state.suppression_depth++
	return TRUE

/datum/controller/subsystem/apartments/proc/end_apartment_save_suppression(container, establish_clean = FALSE)
	var/datum/apartment_save_state/state = get_apartment_save_state(container)
	if(!state || state.suppression_depth <= 0)
		return FALSE
	state.suppression_depth--
	if(state.suppression_depth || !establish_clean)
		return TRUE
	var/datum/apartment_snapshot/baseline = state.capture_snapshot(src)
	if(!baseline)
		return FALSE
	state.cancel_queued_timer()
	state.last_fingerprint = baseline.fingerprint
	state.observed_fingerprint = baseline.fingerprint
	state.saved_revision = state.revision
	state.reset_clean_timing()
	qdel(baseline)
	return TRUE

/// At most one in-memory canonical comparison per loaded apartment per interval. An unchanged apartment never
/// reaches the content store; a newly observed fingerprint enters the ordinary 10/60 scheduler.
/datum/controller/subsystem/apartments/proc/process_apartment_fingerprint_audits(now = world.time)
	for(var/key in active_owned_apartments)
		var/datum/apartment_save_state/state = resolve_current_apartment_save_state(key)
		if(!state || state.next_fingerprint_audit > now)
			continue
		state.next_fingerprint_audit = now + APARTMENT_FINGERPRINT_AUDIT_INTERVAL
		if(state.suppression_depth || state.save_in_progress || state.unload_in_progress || get_apartment_checkpoint_block_reason(state))
			continue
		var/captured_revision = state.revision
		var/datum/apartment_snapshot/snapshot = state.capture_snapshot(src)
		if(!snapshot || state.revision != captured_revision || resolve_current_apartment_save_state(key) != state)
			if(snapshot)
				qdel(snapshot)
			continue
		if(snapshot.fingerprint != state.observed_fingerprint)
			state.observed_fingerprint = snapshot.fingerprint
			// A prompt signal already scheduled a canonical snapshot; do not double-count it or push its quiet
			// deadline. A clean state needs a synthetic revision because no signal described this change.
			if(state.revision == state.saved_revision)
				mark_apartment_dirty(state.container_ref.resolve(), "fingerprint_audit", now)
		qdel(snapshot)

/// Prompt tracking for common persisted object mutations. Arbitrary implementation-owned save vars remain covered
/// by the canonical fingerprint audit rather than a per-item adapter registry.
/datum/component/apartment_persistence_tracker
	dupe_mode = COMPONENT_DUPE_UNIQUE
	var/datum/weakref/state_ref
	var/owner_key
	var/load_generation
	/// Exact unload capability. This remains a weak identity edge so the escrow owns its lifetime.
	var/datum/weakref/unload_escrow_ref
	var/unload_lease_id
	var/unload_lease_phase
	/// First violation plus a count are retained until the exact lease is cleared.
	var/unload_lease_violation_reason
	var/unload_lease_violation_count = 0
	/// One synchronous forceMove authorization. No field in this tuple may survive its public operation tail.
	var/unload_move_authorized = FALSE
	var/unload_move_authorization_consumed = FALSE
	var/datum/weakref/unload_move_source_loc_ref
	var/datum/weakref/unload_move_destination_ref
	var/unload_move_action
	var/unload_move_nonce
	/// Written only by on_moved(), then consumed by force_move_with_unload_lease().
	var/unload_move_completion_action
	var/unload_move_completion_nonce

/datum/component/apartment_persistence_tracker/Initialize(datum/apartment_save_state/state)
	if(!isobj(parent) || !state || QDELETED(state))
		return COMPONENT_INCOMPATIBLE
	var/datum/apartment_persistence_result/classification = SSapartments.persistence_policy.classify_live_atom(parent)
	if(classification.classification != APARTMENT_PERSIST_ALLOWED || is_apartment_runtime_architecture(parent))
		return COMPONENT_INCOMPATIBLE
	bind_to_state(state)

/datum/component/apartment_persistence_tracker/RegisterWithParent()
	RegisterSignal(parent, COMSIG_MOVABLE_PRE_MOVE, PROC_REF(on_pre_move))
	RegisterSignal(parent, COMSIG_MOVABLE_PRE_UNCONDITIONAL_MOVE, PROC_REF(on_pre_unconditional_move))
	RegisterSignal(parent, COMSIG_ATOM_PRE_MOVABLE_ARRIVAL, PROC_REF(on_pre_arrival))
	RegisterSignal(parent, COMSIG_MOVABLE_MOVED, PROC_REF(on_moved))
	RegisterSignal(parent, COMSIG_STACK_CAN_MERGE, PROC_REF(on_stack_can_merge))
	RegisterSignal(parent, COMSIG_ATOM_POST_DIR_CHANGE, PROC_REF(on_direction_changed))
	RegisterSignal(parent, COMSIG_QDELETING, PROC_REF(on_parent_deleting))
	RegisterSignal(parent, COMSIG_ATOM_ABSTRACT_ENTERED, PROC_REF(on_nested_entered))
	RegisterSignal(parent, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON, PROC_REF(on_nested_initialized))

/datum/component/apartment_persistence_tracker/UnregisterFromParent()
	UnregisterSignal(parent, list(
		COMSIG_MOVABLE_PRE_MOVE,
		COMSIG_MOVABLE_PRE_UNCONDITIONAL_MOVE,
		COMSIG_ATOM_PRE_MOVABLE_ARRIVAL,
		COMSIG_MOVABLE_MOVED,
		COMSIG_STACK_CAN_MERGE,
		COMSIG_ATOM_POST_DIR_CHANGE,
		COMSIG_QDELETING,
		COMSIG_ATOM_ABSTRACT_ENTERED,
		COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON,
	))

/datum/component/apartment_persistence_tracker/Destroy()
	state_ref = null
	clear_unload_move_operation()
	unload_escrow_ref = null
	unload_lease_id = null
	unload_lease_phase = null
	unload_lease_violation_reason = null
	unload_lease_violation_count = 0
	return ..()

/datum/component/apartment_persistence_tracker/proc/bind_to_state(datum/apartment_save_state/state)
	state_ref = WEAKREF(state)
	owner_key = state.owner_key
	load_generation = state.load_generation

/datum/component/apartment_persistence_tracker/proc/resolve_state()
	var/datum/apartment_save_state/state = state_ref?.resolve()
	if(!state || state.owner_key != owner_key || state.load_generation != load_generation)
		return null
	return SSapartments.resolve_current_apartment_save_state(owner_key) == state ? state : null

/// Compare the complete currently bound capability, including the escrow's still-live values.
/datum/component/apartment_persistence_tracker/proc/unload_lease_matches(
	datum/apartment_content_escrow/escrow,
	lease_id,
	expected_phase,
)
	if(!escrow || QDELETED(escrow) || isnull(lease_id) || isnull(expected_phase))
		return FALSE
	return unload_escrow_ref?.resolve() == escrow \
		&& unload_lease_id == lease_id \
		&& unload_lease_phase == expected_phase \
		&& escrow.lease_id == lease_id \
		&& escrow.phase == expected_phase

/// CAS from no lease to one exact escrow identity/id/phase tuple. Rebinding requires an exact clear first.
/datum/component/apartment_persistence_tracker/proc/bind_unload_lease(
	datum/apartment_content_escrow/escrow,
	lease_id,
	expected_phase,
)
	if(unload_escrow_ref || !isnull(unload_lease_id) || !isnull(unload_lease_phase) || has_unload_move_operation_state())
		return FALSE
	if(!resolve_state() || !escrow || QDELETED(escrow) || isnull(lease_id) || isnull(expected_phase))
		return FALSE
	if(escrow.lease_id != lease_id || escrow.phase != expected_phase)
		return FALSE
	unload_escrow_ref = WEAKREF(escrow)
	unload_lease_id = lease_id
	unload_lease_phase = expected_phase
	unload_lease_violation_reason = null
	unload_lease_violation_count = 0
	clear_unload_move_operation()
	return TRUE

/// CAS one bound tracker from old_phase to new_phase. The first tracker in a synchronous batch advances the escrow;
/// the rest require that exact new escrow phase. A reverse batch can use the same operation for rollback.
/datum/component/apartment_persistence_tracker/proc/transition_unload_lease_phase(
	datum/apartment_content_escrow/escrow,
	lease_id,
	old_phase,
	new_phase,
	allow_recorded_violation = FALSE,
)
	SHOULD_NOT_SLEEP(TRUE)
	if(!escrow \
		|| QDELETED(escrow) \
		|| isnull(lease_id) \
		|| isnull(old_phase) \
		|| isnull(new_phase) \
		|| old_phase == new_phase \
		|| unload_escrow_ref?.resolve() != escrow \
		|| unload_lease_id != lease_id \
		|| unload_lease_phase != old_phase \
		|| escrow.lease_id != lease_id \
		|| (escrow.phase != old_phase && escrow.phase != new_phase) \
		|| (!allow_recorded_violation && unload_lease_violation_count) \
		|| has_unload_move_operation_state())
		return FALSE
	if(escrow.phase == old_phase)
		escrow.phase = new_phase
	unload_lease_phase = new_phase
	return TRUE

/// CAS from the exact bound capability back to no lease. A pending move cannot be cleared around its signal tail.
/datum/component/apartment_persistence_tracker/proc/clear_unload_lease(
	datum/apartment_content_escrow/escrow,
	lease_id,
	expected_phase,
	allow_recorded_violation = FALSE,
)
	if(!unload_lease_matches(escrow, lease_id, expected_phase))
		return FALSE
	if(has_unload_move_operation_state())
		return FALSE
	clear_unload_move_operation()
	unload_escrow_ref = null
	unload_lease_id = null
	unload_lease_phase = null
	unload_lease_violation_reason = null
	unload_lease_violation_count = 0
	return TRUE

/datum/component/apartment_persistence_tracker/proc/unload_lease_has_violation(
	datum/apartment_content_escrow/escrow,
	lease_id,
	expected_phase,
)
	if(!unload_lease_matches(escrow, lease_id, expected_phase))
		return TRUE
	return unload_lease_violation_count > 0

/datum/component/apartment_persistence_tracker/proc/get_unload_lease_violation_reason(
	datum/apartment_content_escrow/escrow,
	lease_id,
	expected_phase,
)
	if(!unload_lease_matches(escrow, lease_id, expected_phase))
		return "lease_mismatch"
	return unload_lease_violation_reason

/datum/component/apartment_persistence_tracker/proc/has_unload_lease_state()
	return !!(unload_escrow_ref || !isnull(unload_lease_id) || !isnull(unload_lease_phase))

/datum/component/apartment_persistence_tracker/proc/has_unload_move_operation_state()
	return unload_move_authorized \
		|| unload_move_authorization_consumed \
		|| unload_move_source_loc_ref \
		|| unload_move_destination_ref \
		|| !isnull(unload_move_action) \
		|| !isnull(unload_move_nonce) \
		|| !isnull(unload_move_completion_action) \
		|| !isnull(unload_move_completion_nonce)

/datum/component/apartment_persistence_tracker/proc/record_unload_lease_violation(reason)
	unload_lease_violation_count++
	unload_lease_violation_reason ||= reason

/datum/component/apartment_persistence_tracker/proc/clear_unload_move_operation()
	unload_move_authorized = FALSE
	unload_move_authorization_consumed = FALSE
	unload_move_source_loc_ref = null
	unload_move_destination_ref = null
	unload_move_action = null
	unload_move_nonce = null
	unload_move_completion_action = null
	unload_move_completion_nonce = null

/// A retained stack must survive the authorized cell-to-turf restoration as the same identity. /stack/Moved()
/// otherwise auto-merges co-located roots after the move signal tail, qdeleting one captured identity.
/datum/component/apartment_persistence_tracker/proc/on_stack_can_merge(obj/item/stack/to_merge, in_hand)
	SIGNAL_HANDLER
	if(has_unload_lease_state())
		return CANCEL_STACK_MERGE

/// The only movement bypass exposed by the tracker. Authorization, forceMove(), Moved verification, completion
/// consumption, and tuple cleanup all occur synchronously in this proc; callers cannot leave a bypass armed.
/datum/component/apartment_persistence_tracker/proc/force_move_with_unload_lease(
	datum/apartment_content_escrow/escrow,
	lease_id,
	expected_phase,
	atom/expected_source_loc,
	atom/destination,
	action,
	nonce,
	allow_recorded_violation = FALSE,
)
	SHOULD_NOT_SLEEP(TRUE)
	var/atom/movable/tracked_parent = parent
	if(!unload_lease_matches(escrow, lease_id, expected_phase) \
		|| (!allow_recorded_violation && unload_lease_violation_count) \
		|| has_unload_move_operation_state() \
		|| isnull(action) \
		|| isnull(nonce) \
		|| !expected_source_loc \
		|| QDELETED(expected_source_loc) \
		|| !destination \
		|| QDELETED(destination) \
		|| expected_source_loc == destination \
		|| !tracked_parent \
		|| tracked_parent.loc != expected_source_loc)
		return FALSE
	var/datum/component/atom_mounted/mount = tracked_parent.GetComponent(/datum/component/atom_mounted)
	var/atom/mount_support = mount?.hanging_support_atom
	if(mount && (mount.type != /datum/component/atom_mounted || QDELETED(mount) \
		|| mount.parent != tracked_parent || !mount_support || QDELETED(mount_support)))
		return FALSE
	unload_move_authorized = TRUE
	unload_move_source_loc_ref = WEAKREF(expected_source_loc)
	unload_move_destination_ref = WEAKREF(destination)
	unload_move_action = action
	unload_move_nonce = nonce
	// The real mount's Moved callback deconstructs its parent, including dumping inventory, when taken off-turf.
	// Suspend only that known callback during this synchronous, already-bound exact move. Keep the component and
	// support identities intact, restore its listener even after an exception, and leave every movement/qdel guard on.
	if(mount)
		mount.UnregisterSignal(tracked_parent, COMSIG_MOVABLE_MOVED)
	var/move_result
	var/exception/move_error
	try
		move_result = tracked_parent.forceMove(destination)
	catch(var/exception/error)
		move_error = error
	var/mount_intact = !mount
	if(mount && !QDELETED(mount) && mount.parent == tracked_parent)
		mount.RegisterSignal(tracked_parent, COMSIG_MOVABLE_MOVED, TYPE_PROC_REF(/datum/component/atom_mounted, on_move))
		mount_intact = tracked_parent.GetComponent(/datum/component/atom_mounted) == mount \
			&& mount.hanging_support_atom == mount_support && !QDELETED(mount_support)
	if(QDELETED(src))
		return FALSE
	var/completed = !move_error && mount_intact && move_result == TRUE \
		&& !QDELETED(tracked_parent) \
		&& tracked_parent.loc == destination \
		&& unload_lease_matches(escrow, lease_id, expected_phase) \
		&& !unload_move_authorized \
		&& unload_move_authorization_consumed \
		&& unload_move_completion_action == action \
		&& unload_move_completion_nonce == nonce \
		&& (allow_recorded_violation || !unload_lease_violation_count)
	if(!completed)
		record_unload_lease_violation("force_move_incomplete")
	clear_unload_move_operation()
	if(move_error)
		throw move_error
	return completed

/datum/component/apartment_persistence_tracker/proc/on_pre_move(atom/movable/source, atom/destination)
	SIGNAL_HANDLER
	if(!has_unload_lease_state())
		return
	// This signal runs after Exit()/Enter() permission hooks. It blocks the final ordinary loc change and records
	// the attempt; the escrow's full verifier detects any hook-owned side effect.
	record_unload_lease_violation("ordinary_move_attempt")
	return COMPONENT_MOVABLE_BLOCK_PRE_MOVE

/datum/component/apartment_persistence_tracker/proc/on_pre_unconditional_move(atom/movable/source, atom/destination, movement_kind)
	SIGNAL_HANDLER
	if(!has_unload_lease_state())
		return
	var/datum/apartment_content_escrow/escrow = unload_escrow_ref?.resolve()
	var/atom/expected_source_loc = unload_move_source_loc_ref?.resolve()
	var/atom/expected_destination = unload_move_destination_ref?.resolve()
	if(movement_kind != MOVEMENT_KIND_FORCE \
		|| source != parent \
		|| !unload_move_authorized \
		|| unload_move_authorization_consumed \
		|| !escrow \
		|| QDELETED(escrow) \
		|| escrow.lease_id != unload_lease_id \
		|| escrow.phase != unload_lease_phase \
		|| !expected_source_loc \
		|| source.loc != expected_source_loc \
		|| !expected_destination \
		|| destination != expected_destination \
		|| isnull(unload_move_action) \
		|| isnull(unload_move_nonce))
		record_unload_lease_violation("unconditional_move_attempt")
		return COMPONENT_MOVABLE_BLOCK_UNCONDITIONAL_MOVE
	// Consume before forceMove reaches any Exited/Entered callback. No second move can reuse this tuple.
	unload_move_authorized = FALSE
	unload_move_authorization_consumed = TRUE
	return NONE

/// A leased persistent object is also a protected destination. The base arrival funnel delivers this signal for
/// the immediate destination and each containing ancestor, so inserting into an untracked child cannot bypass the
/// lease on its captured root.
/datum/component/apartment_persistence_tracker/proc/on_pre_arrival(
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
	if(has_unload_lease_state())
		if(apartment_arrival_contains_living(arrived))
			record_unload_lease_violation("living_arrival_attempt")
			return COMPONENT_ATOM_BLOCK_MOVABLE_ARRIVAL
		return NONE
	if(source != parent || !resolve_state() || !isobj(arrived))
		return NONE
	// The existing ancestor arrival hook must validate the actual destination, not whichever tracked ancestor
	// receives this signal. Reject before Entered: two invalid parent graphs cannot safely bounce between each other.
	var/datum/apartment_persistence_result/admission = SSapartments.validate_apartment_admission(arrived, old_loc, exact_destination)
	return (admission.classification == APARTMENT_PERSIST_ALLOWED || admission.classification == APARTMENT_PERSIST_TRANSIENT) \
		? NONE : COMPONENT_ATOM_BLOCK_MOVABLE_ARRIVAL

/datum/component/apartment_persistence_tracker/proc/eject_living_arrival(atom/movable/arrived)
	var/datum/apartment_content_escrow/escrow = unload_escrow_ref?.resolve()
	var/list/living_arrivals = list()
	if(isliving(arrived))
		living_arrivals += arrived
	for(var/mob/living/nested as anything in arrived?.get_all_contents_type(/mob/living))
		living_arrivals |= nested
	var/all_evacuated = TRUE
	for(var/mob/living/occupant as anything in living_arrivals)
		var/turf/safe_destination = escrow?.living_arrival_barrier?.resolve_ejection_turf() || find_safe_turf()
		if(!safe_destination || !occupant.forceMove(safe_destination) \
			|| get_turf(occupant) == get_turf(parent))
			all_evacuated = FALSE
	return all_evacuated

/datum/component/apartment_persistence_tracker/proc/on_direction_changed(atom/source, old_dir, new_dir)
	SIGNAL_HANDLER
	if(old_dir == new_dir)
		return
	var/datum/apartment_save_state/state = resolve_state()
	if(state)
		SSapartments.mark_apartment_dirty(state.container_ref.resolve(), "object_direction")

/datum/component/apartment_persistence_tracker/proc/on_parent_deleting(datum/source, force)
	SIGNAL_HANDLER
	var/datum/apartment_save_state/state = resolve_state()
	if(state)
		SSapartments.mark_apartment_dirty(state.container_ref.resolve(), "object_deleted")

/datum/component/apartment_persistence_tracker/proc/on_moved(atom/movable/source, atom/old_loc, direction, forced, list/old_locs)
	SIGNAL_HANDLER
	if(has_unload_lease_state())
		var/datum/apartment_content_escrow/escrow = unload_escrow_ref?.resolve()
		var/atom/expected_source_loc = unload_move_source_loc_ref?.resolve()
		var/atom/expected_destination = unload_move_destination_ref?.resolve()
		if(source != parent \
			|| !unload_move_authorization_consumed \
			|| unload_move_authorized \
			|| !escrow \
			|| QDELETED(escrow) \
			|| escrow.lease_id != unload_lease_id \
			|| escrow.phase != unload_lease_phase \
			|| !forced \
			|| !expected_source_loc \
			|| old_loc != expected_source_loc \
			|| !expected_destination \
			|| source.loc != expected_destination \
			|| isnull(unload_move_action) \
			|| isnull(unload_move_nonce) \
			|| !isnull(unload_move_completion_nonce))
			record_unload_lease_violation("unexpected_moved_callback")
			return
		unload_move_completion_action = unload_move_action
		unload_move_completion_nonce = unload_move_nonce
		return
	var/datum/apartment_save_state/old_state = resolve_state()
	if(!old_state)
		qdel(src)
		return
	var/old_container = old_state.container_ref.resolve()
	var/turf/new_content_turf = get_apartment_content_turf(source)
	var/new_container = SSapartments.container_for_owned_apartment_turf(new_content_turf)
	if(new_container == old_container)
		// Same-apartment arrivals dirty only after the destination's admission hook accepts them. This keeps a
		// custom denied move plus synchronous rollback from creating revisions for unchanged canonical state.
		return
	SSapartments.mark_apartment_dirty(old_container, "object_removed")
	SSapartments.detach_apartment_persistence_tracker_graph(source, old_state)

/datum/component/apartment_persistence_tracker/proc/on_nested_entered(atom/source, atom/movable/arrived, atom/old_loc, list/old_locs)
	SIGNAL_HANDLER
	if(apartment_evacuation_abort_allows_nested_arrival(src, source, arrived, old_loc))
		return
	if(has_unload_lease_state() && apartment_arrival_contains_living(arrived))
		record_unload_lease_violation("living_entered_inside_lease")
		eject_living_arrival(arrived)
		return
	track_nested_arrival(arrived, old_loc)

/datum/component/apartment_persistence_tracker/proc/on_nested_initialized(atom/source, atom/movable/arrived, mapload)
	SIGNAL_HANDLER
	// A new() callback has no captured old_loc and can never satisfy the abort receipt. Keep this explicit so
	// initialization remains deny/eject-only even while post-move nested arrivals use the same listener family.
	if(apartment_evacuation_abort_allows_nested_arrival(src, source, arrived, null))
		return
	if(has_unload_lease_state() && apartment_arrival_contains_living(arrived))
		record_unload_lease_violation("living_initialized_inside_lease")
		eject_living_arrival(arrived)
		return
	if(!mapload)
		track_nested_arrival(arrived, null)

/datum/component/apartment_persistence_tracker/proc/track_nested_arrival(atom/movable/arrived, atom/old_loc)
	var/datum/apartment_save_state/state = resolve_state()
	if(!state || !isobj(arrived))
		return
	var/container = state.container_ref.resolve()
	var/datum/apartment_persistence_result/admission = SSapartments.validate_apartment_admission(arrived, old_loc, parent)
	if(admission.classification == APARTMENT_PERSIST_TRANSIENT)
		return
	if(admission.classification != APARTMENT_PERSIST_ALLOWED)
		// Supported storage paths reject before movement. This is the defense-in-depth path for custom forceMove()
		// and objects initialized directly inside a tracked container.
		if(old_loc && old_loc != parent && !QDELETED(old_loc))
			state.suppression_depth++
			var/rolled_back = arrived.forceMove(old_loc)
			if(!QDELETED(state))
				state.suppression_depth--
			if(rolled_back)
				return
		var/turf/ejection_turf = SSapartments.resolve_apartment_exterior_turf(container) || find_safe_turf()
		if(!ejection_turf || !arrived.forceMove(ejection_turf))
			qdel(arrived)
		log_runtime("Apartment ([state.owner_key]) rejected nested [arrived.type] after arrival: [admission.reason].")
		return
	SSapartments.attach_apartment_persistence_trackers(arrived, state)
	SSapartments.mark_apartment_dirty(container, "nested_object_entered")

/datum/controller/subsystem/apartments/proc/attach_apartment_persistence_trackers(atom/movable/root, datum/apartment_save_state/state, list/visited)
	if(!root || QDELETED(root) || !state)
		return 0
	visited ||= list()
	if(visited[root])
		return 0
	visited[root] = TRUE
	var/datum/apartment_persistence_result/classification = persistence_policy.classify_live_atom(root)
	if(classification.classification != APARTMENT_PERSIST_ALLOWED || is_apartment_runtime_architecture(root))
		return 0
	var/attached = 0
	var/datum/component/apartment_persistence_tracker/tracker = root.GetComponent(/datum/component/apartment_persistence_tracker)
	if(!tracker)
		tracker = root.AddComponent(/datum/component/apartment_persistence_tracker, state)
		if(tracker)
			attached++
	else if(tracker.state_ref?.resolve() != state || tracker.load_generation != state.load_generation)
		tracker.bind_to_state(state)
		attached++
	for(var/obj/child as anything in root.contents)
		attached += attach_apartment_persistence_trackers(child, state, visited)
	return attached

/datum/controller/subsystem/apartments/proc/attach_apartment_container_trackers(container, datum/apartment_save_state/state)
	var/list/visited = list()
	for(var/turf/current as anything in get_apartment_turfs(container))
		for(var/obj/root as anything in current)
			if(root.loc != current || is_apartment_runtime_architecture(root))
				continue
			attach_apartment_persistence_trackers(root, state, visited)

/datum/controller/subsystem/apartments/proc/detach_apartment_persistence_tracker_graph(atom/movable/root, datum/apartment_save_state/state, list/visited)
	if(!root || QDELETED(root))
		return
	visited ||= list()
	if(visited[root])
		return
	visited[root] = TRUE
	for(var/obj/child as anything in root.contents)
		detach_apartment_persistence_tracker_graph(child, state, visited)
	var/datum/component/apartment_persistence_tracker/tracker = root.GetComponent(/datum/component/apartment_persistence_tracker)
	if(tracker && (!state || tracker.state_ref?.resolve() == state))
		qdel(tracker)

/datum/controller/subsystem/apartments/proc/detach_apartment_persistence_trackers(container)
	var/datum/apartment_save_state/state = get_apartment_save_state(container)
	var/list/visited = list()
	for(var/turf/current as anything in get_apartment_turfs(container))
		for(var/obj/root as anything in current)
			if(root.loc == current)
				detach_apartment_persistence_tracker_graph(root, state, visited)
