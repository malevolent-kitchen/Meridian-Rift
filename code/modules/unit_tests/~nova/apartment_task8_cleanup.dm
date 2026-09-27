/// External witness for a qdel-time arrival attempt. The target itself may be QDELETED or retained as a torn-down
/// recovery husk, so assertions must not depend on reading mutable state back from that target.
/datum/apartment_failed_cleanup_arrival_witness
	var/attempted = FALSE
	var/arrival_was_blocked = FALSE
	var/raw_loc_completed = FALSE

/// Bounds a real forceMove callback recursion so a broken rollback produces a RED assertion, not native overflow.
/obj/apartment_policy_test_node/apartment_bounded_rollback_probe
	var/observe_moves = FALSE
	var/observed_move_count = 0

/obj/apartment_policy_test_node/apartment_bounded_rollback_probe/forceMove(atom/destination)
	if(observe_moves && ++observed_move_count > 4)
		return FALSE
	return ..()

/datum/unit_test/apartment_nested_invalid_graph_is_rejected_before_mutation
	parent_type = /datum/unit_test/apartment_lifecycle
	var/area/original_probe_area
	var/area/misc/condo/owned_probe_area

/datum/unit_test/apartment_nested_invalid_graph_is_rejected_before_mutation/proc/bind_probe_area(list/fixture)
	var/turf/apartment_turf = fixture["turf"]
	var/datum/apartment_save_state/state = fixture["state"]
	original_probe_area = get_area(apartment_turf)
	owned_probe_area = new
	owned_probe_area.owner_ckey = state.owner_ckey
	owned_probe_area.owner_slot_index = state.owner_slot_index
	owned_probe_area.owning_slot = fixture["slot"]
	apartment_turf.change_area(original_probe_area, owned_probe_area)

/datum/unit_test/apartment_nested_invalid_graph_is_rejected_before_mutation/Run()
	var/list/fixture = make_live_escrow_slot("bounded_rollback")
	TEST_ASSERT(fixture, "The rollback regression needs a real authenticated footprint.")
	if(!fixture)
		return
	bind_probe_area(fixture)
	var/turf/apartment_turf = fixture["turf"]
	var/datum/apartment_save_state/state = fixture["state"]
	var/obj/apartment_policy_test_node/container/source_root = track_atom(new /obj/apartment_policy_test_node/container(fixture["turf"]))
	var/obj/apartment_policy_test_node/container/destination_root = track_atom(new /obj/apartment_policy_test_node/container(fixture["turf"]))
	var/obj/apartment_policy_test_node/apartment_bounded_rollback_probe/child = track_atom(new /obj/apartment_policy_test_node/apartment_bounded_rollback_probe(source_root))
	SSapartments.attach_apartment_container_trackers(fixture["slot"], state)
	var/valid_initial_graph = child.loc == source_root && !QDELETED(child) \
		&& SSapartments.container_for_owned_apartment_turf(apartment_turf) == fixture["slot"]
	// A later state mutation can make both prospective graphs invalid. The real governed footprint must reject
	// before Entered/rollback; the bounded witness also prevents a regressed callback loop from crashing the runner.
	source_root.name = repeat_string(MAX_NAME_LEN + 1, "x")
	var/datum/apartment_persistence_result/invalid_graph = SSapartments.validate_apartment_admission(child, source_root, destination_root)
	var/revision_before = state.revision
	child.observe_moves = TRUE
	child.forceMove(destination_root)
	child.observe_moves = FALSE
	var/returned_to_source = child.loc == source_root
	var/denied_move_count = child.observed_move_count
	var/denied_revision = state.revision
	source_root.name = initial(source_root.name)
	child.observed_move_count = 0
	child.observe_moves = TRUE
	child.forceMove(destination_root)
	child.observe_moves = FALSE
	var/valid_move_succeeded = child.loc == destination_root && child.observed_move_count == 1
	apartment_turf.change_area(owned_probe_area, original_probe_area)
	QDEL_NULL(owned_probe_area)
	original_probe_area = null
	TEST_ASSERT(valid_initial_graph, "The bounded probe must start alive in its exact source and resolve the real owned apartment area.")
	TEST_ASSERT_EQUAL(invalid_graph.classification, APARTMENT_PERSIST_DENIED, "The bounded probe must actually create a rejected canonical graph before movement; reason [invalid_graph.reason].")
	TEST_ASSERT_EQUAL(denied_move_count, 1, "The invalid complete graph must reject the initial move before any rollback or recursive ping-pong.")
	TEST_ASSERT(returned_to_source && !QDELETED(child), "The exact original child must survive unchanged at its original parent after denied arrival.")
	TEST_ASSERT_EQUAL(denied_revision, revision_before, "A pre-mutation denial must not dirty unchanged canonical placement.")
	TEST_ASSERT(valid_move_succeeded, "The same actual destination must admit an ordinary move once the complete graph is valid.")

/datum/unit_test/apartment_failed_purchase_refund_preserves_debt
	parent_type = /datum/unit_test/apartment_purchase_uses_captured_payment_and_owner_identity

/datum/unit_test/apartment_failed_purchase_refund_preserves_debt/Run()
	install_unload_test_store()
	var/template_key
	var/datum/map_template/condo/template
	for(var/key in SScondos.condo_templates)
		var/datum/map_template/condo/candidate = SScondos.condo_templates[key]
		if(candidate.purchasable)
			template_key = key
			template = candidate
			break
	TEST_ASSERT(template, "The refund regression requires a registered purchasable apartment.")
	if(!template)
		return
	var/datum/bank_account/account = allocate(/datum/bank_account, "Refund debt fixture", null, 1, FALSE)
	var/datum/computer_file/program/real_estate/program = allocate(/datum/computer_file/program/real_estate)
	var/initial_balance = template.base_price + 500
	account.account_balance = initial_balance
	account.account_debt = 250
	var/list/paths = prepare_owner_files("task8debtrefund", 74)
	unload_test_store.content_main_path = paths["content_path"]
	unload_test_store.failure_mode = "content_stage"
	var/purchased = program.finalize_apartment_purchase("task8debtrefund", 74, "Refund debt fixture", account, template_key, template.base_price)
	unload_test_store.failure_mode = null
	track_current_purchase_database(paths["key"])
	TEST_ASSERT(!purchased, "The injected content-stage failure must reject the purchase.")
	if(account.account_balance != initial_balance)
		TEST_FAIL("Failed purchase must restore the exact debit, not treat the refund as debt-collectible income.")
	if(account.account_debt != 250)
		TEST_FAIL("Undoing the failed apartment debit must not pay down unrelated bank debt.")

/datum/unit_test/apartment_terminal_cleanup_owns_nullspace_light
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_owns_nullspace_light/Run()
	var/list/fixture = make_live_escrow_slot("terminal_light")
	TEST_ASSERT(fixture, "The terminal light regression needs an authenticated live apartment.")
	if(!fixture)
		return
	var/obj/item/weldingtool/root = track_atom(new /obj/item/weldingtool(fixture["turf"]))
	var/obj/effect/abstract/light_middleman/light = root.middleman?.primary_intercept
	TEST_ASSERT(light && isnull(light.loc), "The actual welder constructor must create its nullspace light helper.")
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_light")
	TEST_ASSERT(transaction, "The real persistent welder must bind an exact escrow.")
	if(!transaction)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The light escrow must reach terminal cleanup; failed at [failure_phase].")
	TEST_ASSERT(transaction.cleanup_content_escrow_success(), "Committed-original cleanup must independently authorize its exact nullspace light before the welder.")
	TEST_ASSERT(QDELETED(root) && QDELETED(light), "Both exact original and runtime-only helper must be deleted.")
	TEST_ASSERT_EQUAL(escrow.terminal_cleanup_violation_count, 0, "Legitimate owned-light disposal must not widen or poison terminal qdel authority.")
	TEST_ASSERT(transaction.can_finalize_content_escrow_success() && transaction.finalize_content_escrow_success(), "Clean owned-light disposal must remain finalizable.")
	transaction.release_guard()
	qdel(transaction)

/// The legacy container's exact weakref remains part of escrow authority after physical release and metadata.
/datum/unit_test/apartment_legacy_metadata_preserves_terminal_identity
	parent_type = /datum/unit_test/apartment_lifecycle
	var/datum/apartment_content_escrow/observed_escrow
	var/retirement_observed = FALSE
	var/retirement_followed_terminal_resolution = FALSE

/datum/unit_test/apartment_legacy_metadata_preserves_terminal_identity/proc/on_reservation_retiring(datum/source, force)
	SIGNAL_HANDLER
	retirement_observed = TRUE
	retirement_followed_terminal_resolution = observed_escrow?.resolved && observed_escrow.originals_destroyed

/datum/unit_test/apartment_legacy_metadata_preserves_terminal_identity/Run()
	var/datum/turf_reservation/condo/reservation = make_bounded_unload_container(/datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "The legacy lifetime regression needs an actual governed reservation.")
	if(!reservation)
		return
	var/list/fixture = seed_unload_io_state(reservation, "terminal_legacy_lifetime", /datum/apartment_save_state)
	if(!fixture)
		return
	var/datum/apartment_save_state/state = fixture["state"]
	if(!state)
		return
	var/obj/item/pen/original = track_atom(new /obj/item/pen(reservation.reserved_turfs[1]))
	var/datum/apartment_unload_transaction/transaction = new(SSapartments, state.owner_ckey, state.owner_slot_index, "terminal_legacy_lifetime", reservation, state.load_generation)
	tracked_unload_transactions |= transaction
	TEST_ASSERT(transaction.prepare(), "The actual legacy contents must checkpoint into an authenticated escrow.")
	observed_escrow = transaction.content_escrow
	RegisterSignal(reservation, COMSIG_PREQDELETED, PROC_REF(on_reservation_retiring))
	var/completed = transaction.finalize()
	UnregisterSignal(reservation, COMSIG_PREQDELETED)
	TEST_ASSERT(completed, "A real legacy unload must retain its pinned container through terminal cleanup: [transaction.failure_reason].")
	TEST_ASSERT(retirement_observed && retirement_followed_terminal_resolution, "The exact reservation's qdel must follow committed-original cleanup and escrow resolution, never precede them.")
	TEST_ASSERT(QDELETED(reservation) && QDELETED(original), "Successful legacy unload must retire both exact original content and the empty reservation.")
	observed_escrow = null
	qdel(transaction)

/datum/unit_test/apartment_terminal_cleanup_owns_machine_components
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_owns_machine_components/Run()
	var/list/fixture = make_live_escrow_slot("terminal_machine")
	TEST_ASSERT(fixture, "The terminal machine regression needs an authenticated live apartment.")
	if(!fixture)
		return
	var/obj/machinery/microwave/machine = track_atom(new /obj/machinery/microwave(fixture["turf"]))
	var/obj/item/circuitboard/board = machine.circuit
	TEST_ASSERT(board && board.loc == machine && (board in machine.component_parts), "The real machine must own its real circuit board.")
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_machine")
	TEST_ASSERT(transaction, "The real persistent machine must bind an exact escrow.")
	if(!transaction)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The machine escrow must reach terminal cleanup; failed at [failure_phase].")
	TEST_ASSERT(transaction.cleanup_content_escrow_success(), "Deepest-first terminal cleanup must not let Machinery.Exited deconstruct the still-owned parent.")
	TEST_ASSERT(QDELETED(machine) && QDELETED(board), "The exact machine and circuit board must both be independently deleted.")
	TEST_ASSERT(transaction.can_finalize_content_escrow_success() && transaction.finalize_content_escrow_success(), "The machine cleanup must remain finalizable.")
	transaction.release_guard()
	qdel(transaction)

/datum/unit_test/apartment_escrow_mounted_machine_survives_seize_and_abort
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_finalized_abort_is_idempotent
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_finalized_abort_is_idempotent/Run()
	var/list/fixture = make_live_escrow_slot("repeat_abort")
	TEST_ASSERT(fixture, "Repeated abort needs a real authenticated apartment.")
	if(!fixture)
		return
	var/datum/district_slot/slot = fixture["slot"]
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "repeat_abort")
	TEST_ASSERT(transaction && transaction.resolve_content_escrow_failure("first_abort"), "The first abort must resolve the exact live escrow.")
	if(!transaction)
		return
	TEST_ASSERT(transaction.finalized && !slot.quarantined, "The first abort must leave the apartment usable.")
	var/second_abort = SSapartments.abort_prepared_apartment_unloads(list(transaction), "later_batch_failure")
	TEST_ASSERT(second_abort && !slot.quarantined, "A later batch failure must not re-resolve or quarantine an already finalized clean transaction.")
	TEST_ASSERT(QDELETED(transaction), "Idempotent batch abort must still dispose its exact transaction wrapper.")

/datum/controller/subsystem/apartments/apartment_routine_exit_probe
	dependencies = list()
	ss_flags = SS_NO_INIT | SS_NO_FIRE
	var/checkpoint_calls = 0
	var/unload_calls = 0

/datum/controller/subsystem/apartments/apartment_routine_exit_probe/New()
	return

/datum/controller/subsystem/apartments/apartment_routine_exit_probe/flush_apartment_checkpoint(key, reason, force_disk, verify_clean, now)
	checkpoint_calls++
	return FALSE

/datum/controller/subsystem/apartments/apartment_routine_exit_probe/save_and_unload_loaded_apartment(ckey_value, slot_index, reason, expected_container, expected_generation)
	unload_calls++
	return TRUE

/datum/unit_test/apartment_district_routine_checkpoint_failure_never_unloads

/datum/unit_test/apartment_district_routine_checkpoint_failure_never_unloads/Run()
	var/datum/controller/subsystem/apartments/apartment_routine_exit_probe/subsystem = new
	var/area/misc/condo/current_area = new
	var/datum/district_slot/slot = new
	current_area.owner_ckey = "routine_exit_test"
	current_area.owner_slot_index = 1
	current_area.owning_slot = slot
	var/completed = subsystem.reset_owned_apartment(current_area)
	var/checkpoint_calls = subsystem.checkpoint_calls
	var/unload_calls = subsystem.unload_calls
	current_area.owning_slot = null
	qdel(current_area)
	qdel(slot)
	qdel(subsystem)
	TEST_ASSERT(!completed && checkpoint_calls == 1 && unload_calls == 0, "A routine district exit must retain its loaded slot when checkpoint fails, never fall through to physical unload.")

/datum/unit_test/apartment_clear_only_refuses_living_without_mutation
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_clear_only_refuses_living_without_mutation/Run()
	var/list/fixture = make_live_escrow_slot("clear_only_living")
	TEST_ASSERT(fixture, "The clear-only control needs an authenticated bounded slot.")
	if(!fixture)
		return
	var/turf/original_turf = fixture["turf"]
	var/mob/living/carbon/human/consistent/occupant = allocate(/mob/living/carbon/human/consistent, original_turf)
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "clear_only_living")
	TEST_ASSERT(transaction, "Clear-only must bind before deciding whether its footprint can be sealed.")
	if(!transaction)
		return
	TEST_ASSERT(!transaction.finalize(TRUE), "An occupied clear-only footprint must not cross the physical boundary.")
	TEST_ASSERT_EQUAL(transaction.failure_reason, APARTMENT_UNLOAD_FAILURE_EVACUATION, "Refusing to seal an occupied footprint must identify the living boundary.")
	TEST_ASSERT(!QDELETED(occupant) && occupant.loc == original_turf && fixture["slot"].bottom_left == original_turf, "Clear-only refusal must neither evacuate living nor replace its original turf.")
	qdel(transaction)

/datum/unit_test/apartment_escrow_mounted_machine_survives_seize_and_abort/Run()
	var/list/fixture = make_live_escrow_slot("mounted_machine")
	TEST_ASSERT(fixture, "The mounted-machine regression needs an authenticated live apartment.")
	if(!fixture)
		return
	var/obj/structure/table/support = track_atom(new /obj/structure/table(fixture["turf"]))
	var/obj/machinery/computer/security/telescreen/entertainment/screen = track_atom(new /obj/machinery/computer/security/telescreen/entertainment(fixture["turf"]))
	screen.find_and_mount_on_atom()
	var/datum/component/atom_mounted/mount = screen.GetComponent(/datum/component/atom_mounted)
	TEST_ASSERT(mount?.hanging_support_atom == support, "The real telescreen must be mounted to the real support before seizure.")
	if(!mount)
		return
	var/datum/component/atom_mounted/original_mount = mount
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "mounted_machine")
	TEST_ASSERT(transaction, "The real mounted machine must bind an exact escrow.")
	if(!transaction)
		return
	TEST_ASSERT(transaction.configure_physical_mode(TRUE) && transaction.preflight_physical_unload() \
		&& transaction.transition_to_evacuation() && transaction.seal_living_arrival_barrier() \
		&& transaction.eject_blacklisted_contents(), "The mounted-machine transaction must reach the real seizure boundary.")
	TEST_ASSERT(transaction.seize_content_escrow(), "Seizing the exact mounted root must not trigger collateral deconstruction.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_mounted_abort"), "A prephysical abort must restore the exact mounted graph.")
	mount = screen.GetComponent(/datum/component/atom_mounted)
	TEST_ASSERT(!QDELETED(screen) && !QDELETED(support) && screen.loc == fixture["turf"] \
		&& support.loc == fixture["turf"] && mount == original_mount && mount?.hanging_support_atom == support, "Abort must restore both original identities and the same ordinary mounting component.")
	transaction.release_guard()
	qdel(transaction)
	transaction = prepare_live_escrow_transaction(fixture, "mounted_machine_commit")
	TEST_ASSERT(transaction, "The exact restored mounted graph must support a subsequent unload: [fixture["last_prepare_failure"]].")
	if(!transaction)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The mounted graph must reach committed cleanup; failed at [failure_phase].")
	TEST_ASSERT(transaction.cleanup_content_escrow_success(), "Terminal cleanup must retire the exact mounting bookkeeping before either original's qdel callbacks.")
	TEST_ASSERT(QDELETED(screen) && QDELETED(support) && QDELETED(original_mount), "The committed path must delete both originals and their exact mounting component.")
	TEST_ASSERT(transaction.finalize_content_escrow_success(), "Mounted-machine terminal cleanup must finalize without retained escrow.")
	transaction.release_guard()
	qdel(transaction)

/// A loader-created root which tries to put living into the doomed footprint from inside Destroy(). `force_move`
/// exercises the ordinary pre-arrival gate; `raw_nested` bypasses movement and hides living below the active target.
/obj/effect/apartment_failed_cleanup_destroy_probe
	name = "apartment failed-cleanup Destroy probe"
	var/attack_mode
	var/attack_armed = TRUE
	var/datum/apartment_failed_cleanup_arrival_witness/witness
	var/mob/living/injected_living
	var/turf/injection_turf

/obj/effect/apartment_failed_cleanup_destroy_probe/Destroy(force)
	if(attack_armed && witness && injected_living && !QDELETED(injected_living))
		witness.attempted = TRUE
		switch(attack_mode)
			if("force_move")
				witness.arrival_was_blocked = !injected_living.forceMove(injection_turf)
			if("raw_nested")
				injected_living.loc = src
				witness.raw_loc_completed = injected_living.loc == src
	return ..()

/// The legacy installed-load tail used to qdel its mailbox before any full-footprint guard existed. This subtype
/// makes that ordering externally observable without weakening the real mailbox Destroy() chain.
/obj/structure/apartment_mailbox/apartment_failed_cleanup_destroy_probe
	var/datum/apartment_failed_cleanup_arrival_witness/witness
	var/mob/living/injected_living
	var/turf/injection_turf

/obj/structure/apartment_mailbox/apartment_failed_cleanup_destroy_probe/Destroy(force)
	if(witness && injected_living && !QDELETED(injected_living))
		witness.attempted = TRUE
		witness.arrival_was_blocked = !injected_living.forceMove(injection_turf)
	return ..()

/datum/unit_test/apartment_failed_cleanup
	abstract_type = /datum/unit_test/apartment_failed_cleanup
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_failed_cleanup/proc/unresolved_barrier_snapshot()
	return islist(SSapartments.unresolved_living_arrival_barriers) \
		? SSapartments.unresolved_living_arrival_barriers.Copy() \
		: list()

/datum/unit_test/apartment_failed_cleanup/proc/find_added_cleanup_barrier(list/baseline)
	for(var/datum/apartment_failed_load_cleanup_barrier/barrier as anything in SSapartments.unresolved_living_arrival_barriers)
		if(!(barrier in baseline))
			return barrier
	return null

/// Test-only disposal happens after every assertion has captured production state. It releases only the exact
/// barrier this fixture added and never clears another test's unresolved evidence.
/datum/unit_test/apartment_failed_cleanup/proc/dispose_added_cleanup_barrier(datum/apartment_failed_load_cleanup_barrier/barrier)
	if(!barrier || QDELETED(barrier))
		return
	SSapartments.unresolved_living_arrival_barriers -= barrier
	barrier.release()
	barrier.recovery_only_delete_target = null
	qdel(barrier)

/datum/unit_test/apartment_failed_cleanup_capture_carries_observed_roots
	parent_type = /datum/unit_test/apartment_failed_cleanup

/datum/unit_test/apartment_failed_cleanup_capture_carries_observed_roots/Run()
	var/turf/target = allocate_safe_evacuation_turf()
	var/datum/apartment_shell_capture_window/window = SSapartments.begin_apartment_shell_capture_window(list(target))
	track_cleanup_datum(window)
	TEST_ASSERT(target && window, "The failed-capture fixture must establish an exact protected capture window.")
	if(!target || !window)
		qdel(window)
		return
	var/obj/structure/window/reinforced/observed_shell = track_atom(new(target))
	TEST_ASSERT(is_apartment_shell_protected(observed_shell), "The capture window must provisionally protect its observed shell identity before rollback.")
	var/list/created_roots = list()
	created_roots = SSapartments.cleanup_failed_protected_template_load(window, created_roots)

	TEST_ASSERT(observed_shell in created_roots, "Failed capture cleanup must carry every exact observed shell identity into caller-owned cleanup evidence.")
	TEST_ASSERT(!QDELETED(observed_shell), "Capture rollback must never directly qdel a loader-created or observed root.")
	TEST_ASSERT(!is_apartment_shell_protected(observed_shell), "Capture rollback must remove only its provisional shell protection before guarded cleanup.")
	qdel(observed_shell, force = TRUE)
	qdel(window)


/datum/unit_test/apartment_failed_cleanup_legacy_has_guard_before_mailbox_qdel
	parent_type = /datum/unit_test/apartment_failed_cleanup

/datum/unit_test/apartment_failed_cleanup_legacy_has_guard_before_mailbox_qdel/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(
		1,
		1,
		1,
		reservation_type = /datum/turf_reservation/condo,
	)
	TEST_ASSERT(reservation, "The installed legacy cleanup fixture must allocate one real secure reservation.")
	if(!reservation)
		return
	tracked_reservations |= reservation
	var/list/turf/frozen_union = reservation_union(reservation)
	var/turf/target = reservation.reserved_turfs[1]
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/datum/apartment_failed_cleanup_arrival_witness/witness = new
	track_cleanup_witness(witness)
	var/mob/living/carbon/human/consistent/injected_living = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/obj/structure/apartment_mailbox/apartment_failed_cleanup_destroy_probe/mailbox = track_atom(new(target))
	mailbox.witness = witness
	mailbox.injected_living = injected_living
	mailbox.injection_turf = target
	reservation.mailbox = mailbox
	var/datum/apartment_protected_template_load/result = new
	track_cleanup_datum(result)
	result.phase = APARTMENT_PROTECTED_LOAD_INSTALLED_SLOT_OWNED
	result.created_atoms = list(mailbox)
	var/list/barrier_baseline = unresolved_barrier_snapshot()
	var/list/queue_snapshot = capture_release_queue_snapshot()

	var/cleanup_succeeded = SSapartments.discard_installed_legacy_template_load(reservation, result)
	var/datum/apartment_failed_load_cleanup_barrier/unexpected_barrier = find_added_cleanup_barrier(barrier_baseline)
	var/no_barrier_leaked = !unexpected_barrier \
		&& deep_compare_list(SSapartments.unresolved_living_arrival_barriers, barrier_baseline)
	dispose_added_cleanup_barrier(unexpected_barrier)
	if(!QDELETED(reservation))
		reservation.quarantined = FALSE
		reservation.quarantine_reason = null
	var/queue_restored = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(cleanup_succeeded, "A contained installed legacy load must clear only through the secure reservation Release transaction.")
	TEST_ASSERT(witness.attempted && witness.arrival_was_blocked, "The full reservation barrier must exist before the legacy mailbox enters Destroy().")
	TEST_ASSERT(!QDELETED(injected_living) && get_turf(injected_living) == safe_turf, "A qdel-time living arrival must remain alive outside the released claim.")
	TEST_ASSERT(QDELETED(mailbox) && QDELETED(reservation), "Successful guarded legacy cleanup must retire the exact mailbox and reservation once.")
	TEST_ASSERT(no_barrier_leaked, "A successful legacy cleanup must retire its temporary outer barrier.")
	TEST_ASSERT(queue_restored, "Successful legacy cleanup must preserve the mapping-worker queue baseline.")
	qdel(result)
	qdel(witness)


/datum/unit_test/apartment_failed_cleanup_legacy_rejects_escaped_root
	parent_type = /datum/unit_test/apartment_failed_cleanup

/datum/unit_test/apartment_failed_cleanup_legacy_rejects_escaped_root/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(
		1,
		1,
		1,
		reservation_type = /datum/turf_reservation/condo,
	)
	TEST_ASSERT(reservation, "The escaped-root legacy fixture must allocate one real secure reservation.")
	if(!reservation)
		return
	tracked_reservations |= reservation
	var/list/turf/frozen_union = reservation_union(reservation)
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/obj/effect/apartment_failed_cleanup_destroy_probe/escaped_root = track_atom(new(safe_turf))
	escaped_root.attack_armed = FALSE
	var/list/barrier_baseline = unresolved_barrier_snapshot()
	var/list/queue_snapshot = capture_release_queue_snapshot()

	var/cleanup_succeeded = SSapartments.release_staged_legacy_reservation(reservation, "unit_test_escaped_root", list(escaped_root))
	var/datum/apartment_failed_load_cleanup_barrier/retained_barrier = find_added_cleanup_barrier(barrier_baseline)
	var/failure_was_withheld = !cleanup_succeeded && !QDELETED(reservation) && reservation.quarantined \
		&& retained_barrier?.matches_footprint(frozen_union) \
		&& (escaped_root in retained_barrier.cleanup_roots)

	TEST_ASSERT(failure_was_withheld, "An escaped non-QDELETED loader root must retain the exact claim, barrier, and root evidence.")
	TEST_ASSERT(!QDELETED(escaped_root) && get_turf(escaped_root) == safe_turf, "Escaped loader evidence must never be deleted as a cleanup shortcut.")
	TEST_ASSERT(release_queue_matches_snapshot(queue_snapshot), "Containment refusal must not publish or queue any reservation coordinate.")
	dispose_added_cleanup_barrier(retained_barrier)
	reservation.quarantined = FALSE
	reservation.quarantine_reason = null
	qdel(escaped_root, force = TRUE)
	TEST_ASSERT(cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list()), "Escaped-root test disposal must restore the mapping-worker queue baseline.")


/datum/unit_test/apartment_failed_cleanup_slot_preserves_architecture_and_retires
	parent_type = /datum/unit_test/apartment_failed_cleanup

/datum/unit_test/apartment_failed_cleanup_slot_preserves_architecture_and_retires/Run()
	var/datum/turf_reservation/condo/backing_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(backing_reservation, "The successful slot-quarantine fixture must allocate one isolated coordinate.")
	if(!backing_reservation)
		return
	tracked_reservations |= backing_reservation
	var/turf/target = backing_reservation.reserved_turfs[1]
	target = target.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/target_x = target.x
	var/target_y = target.y
	var/target_z = target.z
	var/datum/district_slot/slot = new
	tracked_slots |= slot
	var/datum/district_block_instance/instance = new
	tracked_test_block_instances |= instance
	instance.district_id = "cleanup_slot_success"
	instance.block_instance_id = "cleanup_slot_success_1"
	slot.block_instance = instance
	slot.bottom_left = target
	slot.footprint_turfs = list(target)
	slot.is_loaded = TRUE
	var/datum/map_template/condo/template = new
	template.width = 1
	template.height = 1
	tracked_escrow_templates |= template
	slot.loaded_template = template
	TEST_ASSERT(SSapartments.capture_apartment_layout(slot), "The successful quarantine fixture must begin with an authenticated layout.")
	var/obj/structure/apartment_mailbox/permanent_mailbox = track_atom(new(target))
	slot.mailbox = permanent_mailbox
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/injected_living = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/datum/apartment_failed_cleanup_arrival_witness/witness = new
	track_cleanup_witness(witness)
	var/obj/effect/apartment_failed_cleanup_destroy_probe/created_root = track_atom(new(target))
	created_root.attack_mode = "force_move"
	created_root.witness = witness
	created_root.injected_living = injected_living
	created_root.injection_turf = target
	var/list/barrier_baseline = unresolved_barrier_snapshot()

	var/cleanup_succeeded = SSapartments.quarantine_failed_apartment_slot(slot, list(target), "unit_test_success", list(created_root))
	var/turf/replaced_target = locate(target_x, target_y, target_z)
	var/datum/apartment_failed_load_cleanup_barrier/unexpected_barrier = find_added_cleanup_barrier(barrier_baseline)
	var/cleanup_failure_reason = unexpected_barrier?.violation_reason
	var/barrier_retired = !unexpected_barrier \
		&& deep_compare_list(SSapartments.unresolved_living_arrival_barriers, barrier_baseline) \
		&& injected_living.forceMove(replaced_target)
	dispose_added_cleanup_barrier(unexpected_barrier)
	if(get_turf(injected_living) == replaced_target)
		injected_living.forceMove(safe_turf)

	TEST_ASSERT(cleanup_succeeded, "A fully contained failed slot load must reach canonical district sky: [cleanup_failure_reason].")
	TEST_ASSERT(witness.attempted && witness.arrival_was_blocked, "The slot cleanup barrier must block a late living arrival from inside Destroy().")
	TEST_ASSERT(QDELETED(created_root), "The created root must be deleted only by guarded turf.empty().")
	TEST_ASSERT(!QDELETED(permanent_mailbox) && get_turf(permanent_mailbox) == replaced_target, "Cleanup must preserve the exact preexisting permanent district architecture identity at its coordinate.")
	TEST_ASSERT(!slot.is_loaded && !slot.bottom_left && !slot.loaded_template && !slot.footprint_turfs, "Slot metadata may clear only after every physical postcondition succeeds.")
	TEST_ASSERT(barrier_retired, "Successful cleanup must retire every arrival hook; a later ordinary arrival must be admitted.")
	qdel(witness)


/datum/unit_test/apartment_failed_cleanup_slot_retains_raw_nested_living
	parent_type = /datum/unit_test/apartment_failed_cleanup

/datum/unit_test/apartment_failed_cleanup_slot_retains_raw_nested_living/Run()
	var/datum/turf_reservation/condo/backing_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(backing_reservation, "The raw-loc slot-quarantine fixture must allocate one isolated coordinate.")
	if(!backing_reservation)
		return
	tracked_reservations |= backing_reservation
	var/turf/target = backing_reservation.reserved_turfs[1]
	target = target.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/district_slot/slot = new
	tracked_slots |= slot
	var/datum/district_block_instance/instance = new
	tracked_test_block_instances |= instance
	instance.district_id = "cleanup_slot_nested"
	instance.block_instance_id = "cleanup_slot_nested_1"
	slot.block_instance = instance
	slot.bottom_left = target
	slot.footprint_turfs = list(target)
	slot.is_loaded = TRUE
	var/datum/map_template/condo/template = new
	template.width = 1
	template.height = 1
	tracked_escrow_templates |= template
	slot.loaded_template = template
	TEST_ASSERT(SSapartments.capture_apartment_layout(slot), "The raw-loc quarantine fixture must begin with an authenticated layout.")
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/injected_living = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/datum/apartment_failed_cleanup_arrival_witness/witness = new
	track_cleanup_witness(witness)
	var/obj/effect/apartment_failed_cleanup_destroy_probe/created_root = track_atom(new(target))
	created_root.attack_mode = "raw_nested"
	created_root.witness = witness
	created_root.injected_living = injected_living
	created_root.injection_turf = target
	var/list/barrier_baseline = unresolved_barrier_snapshot()

	var/cleanup_succeeded = SSapartments.quarantine_failed_apartment_slot(slot, list(target), "unit_test_raw_nested", list(created_root))
	var/datum/apartment_failed_load_cleanup_barrier/retained_barrier = find_added_cleanup_barrier(barrier_baseline)
	var/injection_completed = witness.attempted && witness.raw_loc_completed
	var/target_retained = !QDELETED(created_root)
	// The cancelled deletion's existing recovery path evacuates living; only the torn-down root is evidence.
	var/living_survived = !QDELETED(injected_living) && get_turf(injected_living) != target
	var/metadata_retained = slot.is_loaded && slot.bottom_left == target && slot.footprint_turfs?[1] == target
	var/barrier_retained = retained_barrier?.active && retained_barrier.recovery_only_delete_target == created_root \
		&& (created_root in retained_barrier.cleanup_roots)

	created_root.attack_armed = FALSE
	dispose_added_cleanup_barrier(retained_barrier)
	if(!QDELETED(injected_living))
		// The adversarial raw loc write deliberately bypassed movement bookkeeping. Repair only this fixture's
		// spatial-grid membership before asking forceMove() to return it to an ordinary, coherent location.
		if(SSspatial_grid && injected_living.spatial_grid_key)
			SSspatial_grid.find_hanging_cell_refs_for_movable(injected_living, remove_from_cells = TRUE)
		injected_living.forceMove(safe_turf)
	if(!QDELETED(created_root))
		qdel(created_root, force = TRUE)
	SSapartments.detach_apartment_layout(slot)
	qdel(witness)
	TEST_ASSERT(!cleanup_succeeded, "Living raw-loc'd below the active Destroy target must cancel the failed-load cleanup.")
	TEST_ASSERT(injection_completed, "The adversarial Destroy must complete its unsupported raw nested-loc write.")
	TEST_ASSERT(target_retained && living_survived, "The torn-down target must survive as evidence while the living identity is evacuated outside the failed footprint.")
	TEST_ASSERT(metadata_retained, "A failed guarded clear must retain the slot's physical metadata.")
	TEST_ASSERT(barrier_retained, "Raw nested living must retain the exact active barrier and loader-root evidence.")


/datum/unit_test/apartment_failed_cleanup_district_blocks_destroy_arrival_and_retires
	parent_type = /datum/unit_test/apartment_failed_cleanup

/datum/unit_test/apartment_failed_cleanup_district_blocks_destroy_arrival_and_retires/Run()
	var/datum/turf_reservation/condo/backing_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(backing_reservation, "The successful district cleanup fixture must allocate one isolated stamp coordinate.")
	if(!backing_reservation)
		return
	tracked_reservations |= backing_reservation
	var/turf/target = backing_reservation.reserved_turfs[1]
	target = target.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/target_x = target.x
	var/target_y = target.y
	var/target_z = target.z
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/injected_living = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/datum/apartment_failed_cleanup_arrival_witness/witness = new
	track_cleanup_witness(witness)
	var/obj/effect/apartment_failed_cleanup_destroy_probe/created_root = track_atom(new(target))
	created_root.attack_mode = "force_move"
	created_root.witness = witness
	created_root.injected_living = injected_living
	created_root.injection_turf = target
	var/datum/controller/subsystem/districts/apartment_unit_test_base/test_districts = new
	track_test_subsystem(test_districts)
	var/datum/district_definition/definition = new
	tracked_district_definitions |= definition
	definition.district_id = "cleanup_block_success"
	definition.sky_turf_type = /turf/open/district_sky
	test_districts.district_definitions[definition.district_id] = definition
	var/datum/district/district = new
	tracked_test_districts |= district
	district.district_id = definition.district_id
	test_districts.districts[district.district_id] = district
	var/datum/district_block_instance/instance = new
	tracked_test_block_instances |= instance
	instance.district_id = district.district_id
	instance.block_instance_id = "cleanup_block_success_1"
	instance.footprint_turfs = list(target)
	district.block_instance_ids = list(instance.block_instance_id)
	test_districts.block_instances[instance.block_instance_id] = instance
	var/list/barrier_baseline = unresolved_barrier_snapshot()

	var/cleanup_succeeded = test_districts.cleanup_failed_district_block_load(instance, list(target), null, list(created_root), "unit_test_success")
	var/turf/replaced_target = locate(target_x, target_y, target_z)
	var/datum/apartment_failed_load_cleanup_barrier/unexpected_barrier = find_added_cleanup_barrier(barrier_baseline)
	var/cleanup_failure_reason = unexpected_barrier?.violation_reason
	var/barrier_retired = !unexpected_barrier \
		&& deep_compare_list(SSapartments.unresolved_living_arrival_barriers, barrier_baseline) \
		&& injected_living.forceMove(replaced_target)
	dispose_added_cleanup_barrier(unexpected_barrier)
	if(get_turf(injected_living) == replaced_target)
		injected_living.forceMove(safe_turf)

	TEST_ASSERT(cleanup_succeeded, "A contained failed district-block load must reach canonical district sky: [cleanup_failure_reason].")
	TEST_ASSERT(witness.attempted && witness.arrival_was_blocked, "The district cleanup barrier must block a living arrival from inside Destroy().")
	TEST_ASSERT(QDELETED(created_root), "District failed-load debris must be deleted only by guarded turf.empty().")
	TEST_ASSERT(replaced_target?.type == definition.sky_turf_type, "Successful district cleanup must leave the exact stamp coordinate as district sky.")
	TEST_ASSERT(barrier_retired, "Successful district cleanup must retire its arrival barrier only after all canonical postconditions pass.")

	qdel(witness)
	qdel(instance)
	qdel(district)
	qdel(definition)
	qdel(test_districts)


/datum/unit_test/apartment_failed_cleanup_district_rejects_escaped_root
	parent_type = /datum/unit_test/apartment_failed_cleanup

/datum/unit_test/apartment_failed_cleanup_district_rejects_escaped_root/Run()
	var/datum/turf_reservation/condo/backing_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(backing_reservation, "The district escaped-root fixture must allocate one isolated stamp coordinate.")
	if(!backing_reservation)
		return
	tracked_reservations |= backing_reservation
	var/turf/target = backing_reservation.reserved_turfs[1]
	target = target.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/obj/effect/apartment_failed_cleanup_destroy_probe/escaped_root = track_atom(new(safe_turf))
	escaped_root.attack_armed = FALSE
	var/datum/controller/subsystem/districts/apartment_unit_test_base/test_districts = new
	track_test_subsystem(test_districts)
	var/datum/district_definition/definition = new
	tracked_district_definitions |= definition
	definition.district_id = "cleanup_block_escaped"
	definition.sky_turf_type = /turf/open/district_sky
	test_districts.district_definitions[definition.district_id] = definition
	var/datum/district/district = new
	tracked_test_districts |= district
	district.district_id = definition.district_id
	test_districts.districts[district.district_id] = district
	var/datum/district_block_instance/instance = new
	tracked_test_block_instances |= instance
	instance.district_id = district.district_id
	instance.block_instance_id = "cleanup_block_escaped_1"
	instance.footprint_turfs = list(target)
	district.block_instance_ids = list(instance.block_instance_id)
	test_districts.block_instances[instance.block_instance_id] = instance
	var/list/barrier_baseline = unresolved_barrier_snapshot()

	var/cleanup_succeeded = test_districts.cleanup_failed_district_block_load(instance, list(target), null, list(escaped_root), "unit_test_escaped_root")
	var/datum/apartment_failed_load_cleanup_barrier/retained_barrier = find_added_cleanup_barrier(barrier_baseline)

	TEST_ASSERT(!cleanup_succeeded, "District failed-load cleanup must refuse an escaped non-QDELETED created root before turf mutation.")
	TEST_ASSERT(!QDELETED(escaped_root) && get_turf(escaped_root) == safe_turf, "District containment failure must preserve escaped root evidence exactly.")
	TEST_ASSERT(target.type == /turf/open/floor/plating, "District containment failure must retain the stamp before the first turf.empty().")
	TEST_ASSERT(district.quarantined && district.is_unloading, "An uncontained district load must remain behind the district quarantine gate.")
	TEST_ASSERT(retained_barrier?.matches_footprint(list(target)) && (escaped_root in retained_barrier.cleanup_roots), "District containment failure must retain its exact barrier and root evidence.")

	dispose_added_cleanup_barrier(retained_barrier)
	qdel(escaped_root, force = TRUE)
	qdel(instance)
	qdel(district)
	qdel(definition)
	qdel(test_districts)


/// A deterministic stand-in for the yielding map loader. It proves the stamp-wide arrival window is already active
/// after a real sleep, can leave one raw-loc arrival for the caller's first post-load scan, and can hand registration
/// a marker which must be deleted through the load window's exact-target authority.
/datum/map_template/district_block/apartment_load_window_probe
	name = "apartment district load-window probe"
	width = 1
	height = 1
	depth = 1
	var/datum/apartment_failed_cleanup_arrival_witness/witness
	var/mob/living/injected_living
	var/inject_raw_living_before_return = FALSE
	var/spawn_registration_marker = FALSE
	var/spawn_hostile_registration_marker = FALSE
	var/obj/effect/landmark/created_marker

/datum/map_template/district_block/apartment_load_window_probe/load(turf/target, centered = FALSE)
	target = target.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating), CHANGETURF_IGNORE_APARTMENT_SHELL)
	sleep(1)
	if(witness && injected_living && !QDELETED(injected_living))
		witness.attempted = TRUE
		witness.arrival_was_blocked = !injected_living.forceMove(target)
		if(inject_raw_living_before_return)
			injected_living.loc = target
			witness.raw_loc_completed = injected_living.loc == target
	if(spawn_hostile_registration_marker)
		var/obj/effect/landmark/district_unit_rotation/apartment_load_window_destroy_probe/hostile_marker = new(target)
		hostile_marker.witness = witness
		hostile_marker.injected_living = injected_living
		created_marker = hostile_marker
	else if(spawn_registration_marker)
		created_marker = new /obj/effect/landmark/district_unit_rotation(target)
	return list(
		target.x,
		target.y,
		target.z,
		target.x,
		target.y,
		target.z,
	)

/// Registration markers are trusted map types, but their Destroy chain is still callback-capable. A hard-delete
/// hint makes the security property observable: without the LIVING_ONLY post-Destroy authority this marker and the
/// living identity raw-loc'd beneath it could disappear before the caller's phase scan.
/obj/effect/landmark/district_unit_rotation/apartment_load_window_destroy_probe
	var/attack_armed = TRUE
	var/destroy_call_count = 0
	var/datum/apartment_failed_cleanup_arrival_witness/witness
	var/mob/living/injected_living

/obj/effect/landmark/district_unit_rotation/apartment_load_window_destroy_probe/Destroy(force)
	destroy_call_count++
	if(attack_armed && witness && injected_living && !QDELETED(injected_living))
		attack_armed = FALSE
		witness.attempted = TRUE
		injected_living.loc = src
		witness.raw_loc_completed = injected_living.loc == src
		return QDEL_HINT_HARDDEL_NOW
	return ..()

/// Uses the real registration implementation while exposing the two no-publication phase boundaries to assertions.
/datum/controller/subsystem/districts/apartment_load_window_test
	parent_type = /datum/controller/subsystem/districts/apartment_unit_test_base
	var/registration_call_count = 0
	var/registration_saw_active_window = FALSE
	var/registration_completed_under_window = FALSE
	var/inject_raw_living_after_registration = FALSE
	var/mob/living/post_registration_living
	var/load_failure_reason

/datum/controller/subsystem/districts/apartment_load_window_test/cleanup_failed_district_block_load(
	datum/district_block_instance/instance,
	list/stamp_turfs,
	datum/apartment_shell_capture_window/capture_window,
	list/created_atoms,
	reason,
	datum/apartment_living_arrival_barrier/living_only/load_window,
)
	load_failure_reason = "[reason]; [load_window?.violation_reason]"
	return ..()

/datum/controller/subsystem/districts/apartment_load_window_test/register_block_instance(
	datum/district_block_instance/instance,
	list/bounds,
	list/scan_turfs,
	list/created_atoms,
	datum/apartment_living_arrival_barrier/living_only/load_window,
	list/turf/load_window_footprint,
)
	registration_call_count++
	registration_saw_active_window = !instance.is_loaded \
		&& load_window?.load_window_is_safe(load_window_footprint) == TRUE
	. = ..()
	registration_completed_under_window = . == TRUE && !instance.is_loaded \
		&& load_window?.load_window_is_safe(load_window_footprint) == TRUE
	if(. == TRUE && inject_raw_living_after_registration \
		&& post_registration_living && !QDELETED(post_registration_living))
		post_registration_living.loc = load_window_footprint[1]

/datum/unit_test/apartment_district_load_window
	abstract_type = /datum/unit_test/apartment_district_load_window
	parent_type = /datum/unit_test/apartment_district_failed_load_cleanup

/datum/unit_test/apartment_district_load_window/proc/build_load_window_fixture(
	datum/map_template/district_block/apartment_load_window_probe/template,
	datum/controller/subsystem/districts/apartment_load_window_test/test_districts,
)
	var/datum/turf_reservation/district_block/reservation = track_test_district_reservation(SSmapping.request_turf_block_reservation(
		template.width + DISTRICT_BLOCK_MARGIN * 2,
		template.height + DISTRICT_BLOCK_MARGIN * 2,
		template.depth,
		reservation_type = /datum/turf_reservation/district_block,
		turf_type_override = /turf/open/district_sky,
	))
	if(!reservation)
		return null
	var/turf/bottom_left = reservation.bottom_left_turfs[1]
	var/turf/stamp_turf = bottom_left ? locate(
		bottom_left.x + DISTRICT_BLOCK_MARGIN,
		bottom_left.y + DISTRICT_BLOCK_MARGIN,
		bottom_left.z,
	) : null
	if(!stamp_turf)
		return null

	var/datum/district_definition/definition = new
	tracked_district_definitions |= definition
	definition.district_id = "load_window_[REF(reservation)]"
	definition.sky_turf_type = /turf/open/district_sky
	test_districts.district_definitions[definition.district_id] = definition
	var/datum/district/district = new
	tracked_test_districts |= district
	district.district_id = definition.district_id
	district.z_value = stamp_turf.z
	district.z_values = list(stamp_turf.z)
	test_districts.districts[district.district_id] = district
	var/datum/district_block_instance/instance = new
	tracked_test_block_instances |= instance
	instance.block_instance_id = "[definition.district_id]_1"
	instance.district_id = definition.district_id
	instance.building_number = 1
	instance.block_template = template
	instance.reservation = reservation
	instance.upper_floors_initialized = TRUE
	instance.area_extended = TRUE
	instance.sky_paint_turfs = list()
	test_districts.block_instances[instance.block_instance_id] = instance
	district.block_instance_ids = list(instance.block_instance_id)
	return list(
		"reservation" = reservation,
		"stamp_turf" = stamp_turf,
		"definition" = definition,
		"district" = district,
		"instance" = instance,
	)

/datum/unit_test/apartment_district_load_window/proc/repair_raw_loc_test_living(mob/living/occupant)
	if(!occupant || QDELETED(occupant) || !SSspatial_grid || !occupant.spatial_grid_key)
		return
	SSspatial_grid.find_hanging_cell_refs_for_movable(occupant, remove_from_cells = TRUE)
	var/turf/current = get_turf(occupant)
	if(current && SSspatial_grid.initialized)
		SSspatial_grid.enter_cell(occupant, current)

/datum/unit_test/apartment_district_load_window/proc/safe_return_destination_is_valid(
	turf/candidate,
	list/turf/footprint,
)
	if(!candidate || !islist(footprint) || !length(footprint))
		return FALSE
	var/list/danger_lookup = list()
	for(var/turf/doomed_turf as anything in footprint)
		if(!doomed_turf)
			return FALSE
		danger_lookup[doomed_turf] = TRUE
	return is_verified_reservation_evacuation_destination(candidate, danger_lookup)

/datum/unit_test/apartment_district_load_window/proc/dispose_load_window_fixture(
	list/fixture,
	datum/controller/subsystem/districts/apartment_load_window_test/test_districts,
	datum/map_template/district_block/apartment_load_window_probe/template,
)
	var/datum/district_block_instance/instance = fixture?["instance"]
	var/datum/district/district = fixture?["district"]
	var/datum/district_definition/definition = fixture?["definition"]
	var/datum/turf_reservation/district_block/reservation = fixture?["reservation"]
	if(instance)
		test_districts.pending_sky_paint -= instance.block_instance_id
		SSapartments.detach_district_block_shell(instance)
	if(reservation && dispose_test_district_reservation(reservation) && instance)
		instance.reservation = null
	qdel(instance)
	qdel(district)
	qdel(definition)
	qdel(template)
	qdel(test_districts)

/datum/unit_test/apartment_escrow_load_window_phase_membership

/datum/unit_test/apartment_escrow_load_window_phase_membership/Run()
	var/list/footprint = list(run_loc_floor_bottom_left)
	var/datum/apartment_living_arrival_barrier/living_only/window = new(footprint, run_loc_floor_top_right)
	var/datum/apartment_content_escrow/escrow = new
	escrow.living_arrival_barrier = window
	escrow.expected_living_arrival_barrier_ref = WEAKREF(window)
	escrow.living_arrival_barrier_is_load_window = TRUE
	escrow.expected_physical_plan_mode = "district_vacant_shell"
	escrow.expected_physical_plan_footprint = footprint
	var/physical = escrow.living_arrival_barrier_matches(APARTMENT_ESCROW_PHASE_PHYSICAL, TRUE)
	var/metadata = escrow.living_arrival_barrier_matches(APARTMENT_ESCROW_PHASE_METADATA, TRUE)
	var/cleanup = escrow.living_arrival_barrier_matches(APARTMENT_ESCROW_PHASE_CLEANUP, TRUE)
	var/invalid_phase = escrow.living_arrival_barrier_matches(APARTMENT_ESCROW_PHASE_SEIZING, TRUE)
	escrow.expected_physical_plan_mode = "legacy_release"
	var/invalid_mode = escrow.living_arrival_barrier_matches(APARTMENT_ESCROW_PHASE_PHYSICAL, TRUE)
	escrow.living_arrival_barrier = null
	escrow.expected_living_arrival_barrier_ref = null
	qdel(escrow)
	window.release()
	qdel(window)
	TEST_ASSERT(physical && metadata && cleanup, "Exact living-only successors must authenticate each permitted district physical/metadata/cleanup phase.")
	TEST_ASSERT(!invalid_phase && !invalid_mode, "Phase authentication must never admit the pre-handoff or legacy modes.")

/datum/unit_test/apartment_load_window_retirement_returns_boolean

/datum/unit_test/apartment_load_window_retirement_returns_boolean/Run()
	var/list/footprint = list(run_loc_floor_bottom_left)
	var/datum/apartment_living_arrival_barrier/living_only/window = new(footprint, run_loc_floor_top_right)
	var/result = SSapartments.retire_successful_apartment_load_window(window, footprint, "boolean retirement regression")
	TEST_ASSERT_EQUAL(result, TRUE, "Successful retirement must return canonical TRUE, never QDELETED's destruction timestamp.")
	TEST_ASSERT(QDELETED(window), "A true retirement result must correspond to the exact window's deletion.")

/datum/unit_test/apartment_released_reservation_has_no_footprint
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_released_reservation_has_no_footprint/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "Released-footprint cleanup needs a real claim.")
	tracked_reservations |= reservation
	TEST_ASSERT(reservation.Release(TRUE), "Release must finish before inspecting its retired footprint.")
	var/raised = FALSE
	var/list/footprint
	var/turf/origin
	try
		footprint = SSapartments.get_apartment_turfs(reservation)
		origin = SSapartments.get_apartment_bottom_left(reservation)
	catch(var/exception/error)
		raised = !isnull(error)
	TEST_ASSERT(!raised && !length(footprint) && !origin, "A retired reservation has no footprint/origin and must not index its emptied corner lists.")

/datum/unit_test/apartment_district_load_window_spans_yield_registration_and_retires
	parent_type = /datum/unit_test/apartment_district_load_window

/datum/unit_test/apartment_district_load_window_spans_yield_registration_and_retires/Run()
	var/datum/controller/subsystem/districts/apartment_load_window_test/test_districts = new
	track_test_subsystem(test_districts)
	var/datum/map_template/district_block/apartment_load_window_probe/template = new
	tracked_escrow_templates |= template
	template.spawn_registration_marker = TRUE
	var/list/fixture = build_load_window_fixture(template, test_districts)
	TEST_ASSERT(fixture, "The district load-window success fixture must allocate one exact padded block claim.")
	if(!fixture)
		qdel(template)
		qdel(test_districts)
		return
	var/datum/district_block_instance/instance = fixture["instance"]
	var/turf/stamp_turf = fixture["stamp_turf"]
	var/stamp_x = stamp_turf.x
	var/stamp_y = stamp_turf.y
	var/stamp_z = stamp_turf.z
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/injected_living = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/datum/apartment_failed_cleanup_arrival_witness/witness = new
	track_cleanup_witness(witness)
	var/list/turf/evacuation_footprint = instance.reservation.reserved_turfs.Copy()
	evacuation_footprint |= instance.reservation.cordon_turfs
	TEST_ASSERT(safe_return_destination_is_valid(safe_turf, evacuation_footprint), "The load-window success fixture must use a non-doomed, production-safe return turf.")
	if(!safe_return_destination_is_valid(safe_turf, evacuation_footprint))
		return
	template.injected_living = injected_living
	template.witness = witness
	var/list/barrier_baseline = SSapartments.unresolved_living_arrival_barriers.Copy()

	var/load_succeeded = test_districts.load_block_instance(instance)
	var/turf/current_stamp = locate(stamp_x, stamp_y, stamp_z)
	var/window_retired_before_return = load_succeeded && instance.is_loaded \
		&& deep_compare_list(SSapartments.unresolved_living_arrival_barriers, barrier_baseline) \
		&& injected_living.forceMove(current_stamp)
	if(get_turf(injected_living) == current_stamp)
		injected_living.forceMove(safe_turf)

	TEST_ASSERT(load_succeeded, "A clean district block load must succeed beneath one stamp-wide LIVING_ONLY window: [test_districts.load_failure_reason].")
	TEST_ASSERT(witness.attempted && witness.arrival_was_blocked, "The exact stamp barrier must already be active after the template loader yields.")
	TEST_ASSERT(test_districts.registration_call_count == 1 && test_districts.registration_saw_active_window \
		&& test_districts.registration_completed_under_window, "Capture and complete block registration must run before the load window retires or is_loaded publishes.")
	TEST_ASSERT(QDELETED(template.created_marker), "A consumed registration marker must be deleted through the load window's exact-target authority.")
	TEST_ASSERT(window_retired_before_return, "The successful load window must retire immediately before publication so later ordinary arrivals are admitted.")

	dispose_load_window_fixture(fixture, test_districts, template)
	qdel(witness)


/datum/unit_test/apartment_district_load_window_rejects_post_yield_raw_arrival
	parent_type = /datum/unit_test/apartment_district_load_window

/datum/unit_test/apartment_district_load_window_rejects_post_yield_raw_arrival/Run()
	var/datum/controller/subsystem/districts/apartment_load_window_test/test_districts = new
	track_test_subsystem(test_districts)
	var/datum/map_template/district_block/apartment_load_window_probe/template = new
	tracked_escrow_templates |= template
	template.inject_raw_living_before_return = TRUE
	var/list/fixture = build_load_window_fixture(template, test_districts)
	TEST_ASSERT(fixture, "The post-yield district fixture must allocate one exact padded block claim.")
	if(!fixture)
		qdel(template)
		qdel(test_districts)
		return
	var/datum/district_block_instance/instance = fixture["instance"]
	var/datum/district/district = fixture["district"]
	var/datum/district_definition/definition = fixture["definition"]
	var/turf/stamp_turf = fixture["stamp_turf"]
	var/stamp_x = stamp_turf.x
	var/stamp_y = stamp_turf.y
	var/stamp_z = stamp_turf.z
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/injected_living = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/turf/remembered_destination = allocate_safe_evacuation_turf()
	var/datum/apartment_failed_cleanup_arrival_witness/witness = new
	track_cleanup_witness(witness)
	var/list/turf/evacuation_footprint = instance.reservation.reserved_turfs.Copy()
	evacuation_footprint |= instance.reservation.cordon_turfs
	var/return_destinations_are_safe = safe_turf != remembered_destination \
		&& safe_return_destination_is_valid(safe_turf, evacuation_footprint) \
		&& safe_return_destination_is_valid(remembered_destination, evacuation_footprint)
	TEST_ASSERT(return_destinations_are_safe, "The post-yield fixture must use distinct non-doomed, production-safe return turfs.")
	if(!return_destinations_are_safe)
		return
	template.injected_living = injected_living
	template.witness = witness
	SSapartments.remember_return_location(injected_living, remembered_destination)
	var/list/barrier_baseline = SSapartments.unresolved_living_arrival_barriers.Copy()

	var/load_succeeded = test_districts.load_block_instance(instance)
	var/turf/current_stamp = locate(stamp_x, stamp_y, stamp_z)
	var/failure_resolved_both_barriers = deep_compare_list(SSapartments.unresolved_living_arrival_barriers, barrier_baseline)

	TEST_ASSERT(!load_succeeded && !instance.is_loaded, "The first instruction after the yielding block loader must reject a raw-loc living arrival before capture or publication.")
	TEST_ASSERT(witness.raw_loc_completed && !QDELETED(injected_living) && get_turf(injected_living) != current_stamp, "Failure cleanup must evacuate, never delete, the exact raw-loc living identity.")
	TEST_ASSERT(test_districts.registration_call_count == 0, "A failed first post-yield scan must not consume capture output or enter registration.")
	TEST_ASSERT(current_stamp?.type == definition.sky_turf_type, "Guarded failure cleanup must restore the exact stamp coordinate to canonical district sky.")
	TEST_ASSERT(!district.quarantined && !district.is_unloading && failure_resolved_both_barriers, "A fully canonical post-yield cleanup must retire both guards without needlessly poisoning the reusable district.")

	repair_raw_loc_test_living(injected_living)
	dispose_load_window_fixture(fixture, test_districts, template)
	qdel(witness)


/datum/unit_test/apartment_district_load_window_rejects_post_registration_raw_arrival
	parent_type = /datum/unit_test/apartment_district_load_window

/datum/unit_test/apartment_district_load_window_rejects_post_registration_raw_arrival/Run()
	var/datum/controller/subsystem/districts/apartment_load_window_test/test_districts = new
	track_test_subsystem(test_districts)
	var/datum/map_template/district_block/apartment_load_window_probe/template = new
	tracked_escrow_templates |= template
	var/list/fixture = build_load_window_fixture(template, test_districts)
	TEST_ASSERT(fixture, "The post-registration district fixture must allocate one exact padded block claim.")
	if(!fixture)
		qdel(template)
		qdel(test_districts)
		return
	var/datum/district_block_instance/instance = fixture["instance"]
	var/datum/district/district = fixture["district"]
	var/datum/district_definition/definition = fixture["definition"]
	var/turf/stamp_turf = fixture["stamp_turf"]
	var/stamp_x = stamp_turf.x
	var/stamp_y = stamp_turf.y
	var/stamp_z = stamp_turf.z
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/injected_living = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/turf/remembered_destination = allocate_safe_evacuation_turf()
	var/datum/apartment_failed_cleanup_arrival_witness/witness = new
	track_cleanup_witness(witness)
	var/list/turf/evacuation_footprint = instance.reservation.reserved_turfs.Copy()
	evacuation_footprint |= instance.reservation.cordon_turfs
	var/return_destinations_are_safe = safe_turf != remembered_destination \
		&& safe_return_destination_is_valid(safe_turf, evacuation_footprint) \
		&& safe_return_destination_is_valid(remembered_destination, evacuation_footprint)
	TEST_ASSERT(return_destinations_are_safe, "The post-registration fixture must use distinct non-doomed, production-safe return turfs.")
	if(!return_destinations_are_safe)
		return
	template.injected_living = injected_living
	template.witness = witness
	SSapartments.remember_return_location(injected_living, remembered_destination)
	test_districts.inject_raw_living_after_registration = TRUE
	test_districts.post_registration_living = injected_living
	var/list/barrier_baseline = SSapartments.unresolved_living_arrival_barriers.Copy()

	var/load_succeeded = test_districts.load_block_instance(instance)
	var/turf/current_stamp = locate(stamp_x, stamp_y, stamp_z)

	TEST_ASSERT(!load_succeeded && !instance.is_loaded, "A raw-loc living arrival after block registration must still fail before is_loaded publication.")
	TEST_ASSERT(test_districts.registration_call_count == 1 && test_districts.registration_completed_under_window, "The post-registration fixture must inject only after registration completed under the active window.")
	TEST_ASSERT(!QDELETED(injected_living) && get_turf(injected_living) != current_stamp, "Post-registration cleanup must evacuate the injected identity without deleting it.")
	TEST_ASSERT(current_stamp?.type == definition.sky_turf_type && !district.quarantined && !district.is_unloading, "A fully canonical post-registration cleanup must restore district sky without leaving a stale unload quarantine.")
	TEST_ASSERT(deep_compare_list(SSapartments.unresolved_living_arrival_barriers, barrier_baseline), "Successful post-registration cleanup must retire both its EXCLUSIVE barrier and poisoned LIVING_ONLY window.")

	repair_raw_loc_test_living(injected_living)
	dispose_load_window_fixture(fixture, test_districts, template)
	qdel(witness)


/datum/unit_test/apartment_district_load_window_guards_registration_marker_destroy
	parent_type = /datum/unit_test/apartment_district_load_window

/datum/unit_test/apartment_district_load_window_guards_registration_marker_destroy/Run()
	var/datum/controller/subsystem/districts/apartment_load_window_test/test_districts = new
	track_test_subsystem(test_districts)
	var/datum/map_template/district_block/apartment_load_window_probe/template = new
	tracked_escrow_templates |= template
	template.spawn_hostile_registration_marker = TRUE
	var/list/fixture = build_load_window_fixture(template, test_districts)
	TEST_ASSERT(fixture, "The hostile registration-marker fixture must allocate one exact padded block claim.")
	if(!fixture)
		qdel(template)
		qdel(test_districts)
		return
	var/datum/district_block_instance/instance = fixture["instance"]
	var/datum/district/district = fixture["district"]
	var/turf/stamp_turf = fixture["stamp_turf"]
	var/stamp_x = stamp_turf.x
	var/stamp_y = stamp_turf.y
	var/stamp_z = stamp_turf.z
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/injected_living = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/turf/remembered_destination = allocate_safe_evacuation_turf()
	var/datum/apartment_failed_cleanup_arrival_witness/witness = new
	track_cleanup_witness(witness)
	var/list/turf/evacuation_footprint = instance.reservation.reserved_turfs.Copy()
	evacuation_footprint |= instance.reservation.cordon_turfs
	var/return_destinations_are_safe = safe_turf != remembered_destination \
		&& safe_return_destination_is_valid(safe_turf, evacuation_footprint) \
		&& safe_return_destination_is_valid(remembered_destination, evacuation_footprint)
	TEST_ASSERT(return_destinations_are_safe, "The registration-marker fixture must use distinct non-doomed, production-safe return turfs.")
	if(!return_destinations_are_safe)
		return
	template.injected_living = injected_living
	template.witness = witness
	SSapartments.remember_return_location(injected_living, remembered_destination)
	var/list/barrier_baseline = SSapartments.unresolved_living_arrival_barriers.Copy()

	var/load_succeeded = test_districts.load_block_instance(instance)
	var/turf/current_stamp = locate(stamp_x, stamp_y, stamp_z)
	var/obj/effect/landmark/district_unit_rotation/apartment_load_window_destroy_probe/hostile_marker = template.created_marker
	var/datum/apartment_living_arrival_barrier/living_only/retained_load_window
	var/datum/apartment_failed_load_cleanup_barrier/retained_cleanup_barrier
	for(var/datum/apartment_living_arrival_barrier/candidate as anything in SSapartments.unresolved_living_arrival_barriers)
		if(candidate in barrier_baseline)
			continue
		if(istype(candidate, /datum/apartment_failed_load_cleanup_barrier))
			retained_cleanup_barrier = candidate
		else if(istype(candidate, /datum/apartment_living_arrival_barrier/living_only))
			retained_load_window = candidate

	TEST_ASSERT(!load_succeeded && !instance.is_loaded, "A marker which creates a living child during Destroy must cancel registration and fail before publication.")
	TEST_ASSERT(witness.raw_loc_completed && hostile_marker.destroy_call_count == 1, "The exact-target guard must observe the hostile Destroy exactly once and cancel before its hard-delete hint is applied.")
	TEST_ASSERT(!QDELETED(hostile_marker) && !QDELETED(injected_living) \
		&& injected_living.loc != hostile_marker && get_turf(injected_living) != current_stamp, "The guarded marker must survive as exact recovery evidence while its raw-nested living identity is evacuated alive.")
	TEST_ASSERT(retained_load_window?.active && retained_load_window.recovery_only_delete_target == hostile_marker \
		&& retained_cleanup_barrier?.active && (hostile_marker in retained_cleanup_barrier.cleanup_roots), "A cancelled landmark qdel which turf.empty cannot clear must retain both active guards and the exact marker evidence.")
	TEST_ASSERT(district.quarantined && district.is_unloading, "A retained marker attack must leave every district admission route quarantined.")

	for(var/datum/apartment_living_arrival_barrier/candidate in list(retained_cleanup_barrier, retained_load_window))
		if(!candidate || QDELETED(candidate))
			continue
		SSapartments.unresolved_living_arrival_barriers -= candidate
		candidate.release()
		candidate.recovery_only_delete_target = null
		qdel(candidate)
	repair_raw_loc_test_living(injected_living)
	if(!QDELETED(injected_living))
		injected_living.forceMove(safe_turf)
	if(!QDELETED(hostile_marker))
		qdel(hostile_marker, force = TRUE)
	repair_raw_loc_test_living(injected_living)
	dispose_load_window_fixture(fixture, test_districts, template)
	qdel(witness)
