# Apartment Task 8: nested fixture capability diagnosis and correction

Date: 2026-09-15. Status: **DIAGNOSIS COMPLETE; correction and native GREEN not performed.**

Worktree: `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`, branch `apartments`, HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`.

## Finding and smallest complete correction

The assertion at `code/modules/unit_tests/~nova/apartment_anti_grief.dm:7522` does **not** establish that the nested fixture lacks cap hooks, an arrival barrier, or a leased tracker. Its final operand compares a live `/datum/weakref` with numeric `TRUE`.

`/datum/component/apartment_persistence_tracker/has_unload_lease_state()` returns its first truthy operand, `unload_escrow_ref`, when a real lease exists. The newly added production `/datum/apartment_evacuation_abort_operation/permits_tracker_move_state()` makes the same strict Boolean comparison. Consequently a fixture-only assertion change would leave production direct-loc rollback blocked at the same predicate.

**Required behavioral correction: one return expression in `apartment_autosave.dm`.** Normalize the existing presence predicate to a Boolean at its source. Keep all existing assertions and exact lease/receipt checks unchanged. No fixture cap-registration or timing change is required for the nested case.

Classification: a shared production helper return-contract defect exposed by a new fixture assertion, with a second source-confirmed production consumer. This is not evidence of a missing nested fixture capability, a bad container type, or permission that should be widened. The downstream production rejection is source-proven and was not reached by this stopped native test body.

## Binding documents and scope

Read completely: the anti-grief design; Task 8 and the constraints of the implementation plan; `2026-09-14-apartment-task8-focused-assertions-correction.md`; the latest Luna A/B addendum beginning at line 1920; and the orchestration ledger. The earlier missing-listener finding was valid for its earlier source version. The A/B wave has now installed those listeners in `prepare_live_escrow_transaction()`.

This diagnostic worker changed only this report. No production, test, runner, map, parent checkout, or Task 9 edit; no native run, build, heavyweight matrix, commit, push, merge, reset, discard, worktree operation, or subagent. The frozen selection remains 289 concrete TESTING cases. Any execution described below is a handoff to the designated implementer, not work performed by this audit or authorization for another scope.

Source abbreviations, all relative to the worktree:

| Name | File |
|---|---|
| anti | `code/modules/unit_tests/~nova/apartment_anti_grief.dm` |
| auto | `modular_nova/modules/condo_apartments/code/apartment_autosave.dm` |
| secure | `modular_nova/modules/condo_apartments/code/apartment_secure_reservation.dm` |
| cap | `modular_nova/modules/condo_apartments/code/apartment_container_cap.dm` |
| load | `modular_nova/modules/condo_apartments/code/apartment_save_load.dm` |

## 1. Exact latest evidence and corrected accounting

Authoritative runtime archive:

```text
data/task8-warning-policy-runtime-focus-20260914T234740135Z/
```

Accepted compile archive:

```text
data/task8-warning-policy-compile-focus-20260914T234411379Z/
```

`runtime-logs/tests.log:3` records the assertion at `2026-09-14 23:51:25.471`. It contains no earlier assertion. The canonical `dd.log` contains these four unique concrete terminal lines, in this order:

| DD line | Concrete path under `/datum/unit_test/` | Observed terminal |
|---|---|---|
| 1205 | `apartment_unload_transaction_order` | PASS, 10.3125s |
| 1209 | `apartment_unload_transaction_preflight_failure` | PASS, 3.65s |
| 1213 | `apartment_unload_transaction_post_physical_failures` | PASS, 14.675s |
| 1220 | `apartment_escrow_nested_living_evacuation_boundary` | FAIL, 3.73125s |

This corrects the latest Luna addendum at lines 2005-2009 and orchestration ledger at lines 363-368: **the other three selected tests ran and emitted PASS before the nested failure**. An assertion-only log does not enumerate passing cases. Preserve the old reports as historical artifacts; the next execution addendum should explicitly correct their observational accounting.

| Convention | Selected | Terminal | PASS | FAIL | Unreached |
|---|---:|---:|---:|---:|---:|
| Strict persisted-suite convention | 4 | 0 | 0 | 0 | 4 |
| Exact canonical DD terminals | 4 | 4 | 3 | 1 | 0 |

There is no runtime `result.json`, `runtime-gate.json`, or archived `unit_tests.json`; redirected stdout/stderr are empty. No successful native exit or ordinary shutdown is established. The latest addendum attributes termination to Ctrl+C in runner session 66496 and records no persisted DreamDaemon PID. These are reporting limits, not a reason to invent a successful run or a native process identity. `unit_test.dm:264-267` records the in-memory result and then qdels the test; `RunUnitTests()` publishes JSON only after the test loop and synchronous cleanup return, at lines 440-455. A DD terminal proves the case body result, not complete suite teardown.

Fresh raw evidence hashes:

| File within runtime archive | Bytes | SHA256 |
|---|---:|---|
| `runtime-logs/tests.log` | 326 | `6499AD2F11911F90DD30F5151A40F042D211DAD15A80BFF7D620E728BA3423A4` |
| `runtime-logs/runtime.log` | 5049 | `4B9942279227071F8678306806D232B7C54C2E7675BC227CCED8969C3DAC8FDD` |
| `runtime-logs/dd.log` | 92476 | `B3D04C535DA253265D23F8C856E6B2FB42F8B23B4997A849C46F55AD0CA1204A` |

The inspected eleven source files each have exactly one matching entry in the accepted compile's `source-pre.json`: anti, auto, secure, cap, load, apartment security/persistence policy, `code/datums/signals.dm`, `_unit_tests.dm`, `unit_test.dm`, and `code/game/atoms_movable.dm`. This binds the diagnosis to the executed source; it is not a fresh all-input inventory or runtime.

| Source | Current SHA256 |
|---|---|
| anti | `F1C9411772A1604F55B962A74F80164B41FD22FFAA3505B40AE433923D4A95D7` |
| auto | `0379F9F49A70C28D10E1A9EDDDC4F3F1AB5BA0CCC2B1B767488FB5760280AE70` |
| secure | `F8270C589264D938D641466454715E6EB31E316459D98DBE412717F5D184F85F` |
| cap | `AB94EB86E61D9DA9791F804167605291399733B8FC3BF1CFF6534C17B57DCAAF` |
| load | `FEDEF19DBCDFEEA619DD1A83CBB3227123E7F51970699DA8CCB9F5F0A2DB3B52` |

The unchanged task runner hashes to `03782017163836D0E787A4315AE33ACF7B492372668C6CE5C03668C9B73D99FE`.

## 2. The failed Boolean, exactly

Current producer at auto:3542-3543:

```dm
/datum/component/apartment_persistence_tracker/proc/has_unload_lease_state()
	return unload_escrow_ref || !isnull(unload_lease_id) || !isnull(unload_lease_phase)
```

Installed BYOND documentation confirms the language rule in `C:\Program Files (x86)\BYOND\help\ref\info.html`, anchor `/operator/||`, lines 14817-14831: logical OR returns the first true value, or the last false value; it does not normalize a datum to 1. The installed reference hash is `5D428076E32D78713C2FE358B6710451788216604FE0E00CCD7BE630454217DD`. This was verified locally, not inferred from another language's operator behavior.

`bind_unload_lease()` sets `unload_escrow_ref = WEAKREF(escrow)` at auto:3468. The ID and phase are also populated; no successful phase transition clears that weak reference. Therefore a valid lease produces:

```text
has_unload_lease_state() -> exact unload_escrow_ref datum
!!has_unload_lease_state() -> TRUE
has_unload_lease_state() == TRUE -> FALSE
```

The final conjunction at anti:7521 is the third expression. The rollback fixture repeats it for both roots at anti:7576-7577. This is a deterministic false operand for the very state that the assertion requires. `TEST_ASSERT` at `_unit_tests.dm:11` returns from `Run()` on failure, so ordinary evacuation, both rollback branches, and their local cleanup tails were unreached in this test body.

The archive does not print the individual Boolean operands or tracker fields. Thus the exact field values are reconstructed from the bound source and successfully reached preceding assertions, not claimed as captured scalar telemetry. A live valid lease is nevertheless sufficient to prove this assertion false; no speculative missing-listener explanation is needed.

## 3. Actual nested fixture lifecycle and ownership

### Setup before guard acquisition

`make_live_escrow_slot("nested_success")` defaults to `/datum/district_slot` (anti:2713). It allocates a safe 3x3 backing reservation through `allocate_safe_evacuation_turf()` (anti:2932), then gives the slot one selected turf, a 1x1 template and a one-turf footprint. The backing reservation is allocator ownership; the slot is the apartment content/layout owner. They must not be substituted for each other.

`seed_unload_io_state()` creates the real `/datum/apartment_save_state`, assigns normalized owner plus original slot 7 and a fresh load generation, installs the active owner/container edge, and creates matching district/block/slot registries. It commits an initial authenticated content record to the fixture store and binds the state to the exact authority database/status/copied authority (anti:2557-2576, 2614-2674). Layout capture then installs structural plating and `SSapartments.layout_policy_by_turf[turf] -> layout -> container` (anti:2743-2746; `apartment_security.dm:50-72`).

The district turf's area remains its actual non-condo area. Declaring a typed variable never converts that area. This is intentional coverage of the corrected type-safe observer. Unload admission uses `container_for_governed_apartment_turf()` (cap:1091), which resolves layout ownership before its area fallback. It does not require a manufactured `/area/misc/condo` to authorize the exact abort path. Ordinary post-arrival furnishing admission still has its condo-area checks at cap:1180-1185; this fixture explicitly attaches trackers and does not claim to test that unrelated placement path.

The test creates `/obj/apartment_policy_test_node/container` and a human inside it before unload preparation. The container is an ordinary persistent `/obj` with implementation-owned save vars (anti:927-942); the human is transient under `classify_live_atom()` (`apartment_persistence_policy.dm:167-177`). The temporary batch-shape datum copies its input lists and is disposed before the real transaction. It does not own or erase cap hooks or persistent-root trackers.

`prepare_live_escrow_transaction()` (anti:2794-2825) now performs this order:

1. Resolve the exact fixture container/state.
2. For a slot, call `SSapartments.register_slot_cap_signals(container)`. For a legacy reservation, unregister/register its exact copied `reserved_turfs` and record that copy for cleanup.
3. Attach existing production persistence trackers to the finished object graph.
4. Construct and track the real transaction with that state owner, original slot, exact container and load generation.
5. Call production `prepare()`, acquiring the guard, revalidating authority, checkpointing, retaining the authenticated snapshot, and binding each captured persistent atom's existing tracker to the escrow.

No lease exists during fixture construction. The lease is created by the real escrow, not assigned by a test. No living-arrival barrier should be installed until the real physical preflight is complete.

### Cap registry and independent listeners

`register_slot_cap_signals()` at cap:75 first unregisters the slot's old exact list, then registers its actual footprint and copies that footprint into `slot.cap_signal_turfs`. It installs these SSapartments handlers:

| Signal on every footprint turf | SSapartments handler |
|---|---|
| `COMSIG_ATOM_PRE_MOVABLE_ARRIVAL` | `on_condo_turf_pre_arrival` |
| `COMSIG_ATOM_ABSTRACT_ENTERED` | `on_condo_turf_entered` |
| `COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON` | `on_condo_turf_initialized` |

These are listener-owned entries in `SSapartments._signal_procs[turf]`, with reciprocal membership in `turf._listen_lookup[signal]` (`code/datums/signals.dm:16-53`). The arrival barrier later registers its own pre/post entries on the same turf. `RegisterSignal()` supports multiple distinct listener datums; registering the barrier does not overwrite SSapartments. Unregistering one listener removes that listener's edge, not every subscriber (`signals.dm:71-104`).

The current assertion checks the cap list cardinality/presence, not the actual handler tables. That is a coverage limit, not a demonstrated registry failure. For exact observational attribution, inspect both registries and the typed handler paths; never assign the list manually or register a replacement test listener to satisfy it.

### Barrier and leased root at the assertion

The preceding assertions require real `prepare()`, `configure_physical_mode(TRUE)`, `preflight_physical_unload()`, and `transition_to_evacuation()` to succeed (anti:7504-7510). The production sequence proves:

| Capability | Producer and verification before line 7522 |
|---|---|
| District slot and one-turf cap snapshot | anti:2713, 2737-2742, 2803-2804; cap:75-82 |
| Root tracker belongs to the real save state | auto:3389-3395, 3431-3440, 3829-3858 |
| Root occurs once in the retained manifest/map | escrow configuration walks `snapshot.live_atoms`, binds its exact component, and records `bound_trackers_by_atom` at auto:447-456 |
| Owner/container/database/generation authority | escrow configuration and `transaction_capability_matches(TRUE)` retain and check the transaction, state and backing authority at auto:399-430, 758-766 |
| Exact lease ID and phase | `bind_unload_lease()` sets the weakref/ID/phase at auto:3457-3474; phase transitions compare and swap that tuple at 3478-3503 |
| Active barrier | `transition_to_evacuation()` calls `acquire_living_arrival_barrier()`, then advances all leases to EVACUATING and verifies integrity at auto:2650-2657 |
| Barrier identity and footprint | auto:597-633; cap:141-157 sets active after registering; cap:272-292 checks the exact footprint |
| Exact current root component/lease still intact | `verify_tracker_capabilities()` at auto:768-793 checks component identity, map edge, owner, generation, lease match, no pending move and required state identity |

No physical replacement, runtime detach, fixture cleanup or lease clear occurs between those successful assertions and line 7522. These established prerequisites explain why treating the final weakref result as numeric 1 is wrong. The fix must allow the existing real lifecycle to proceed, not construct a different lifecycle.

### Comparison with production load/unload

Production legacy load registers cap hooks at load:2180, and district load does so at load:3027, after layout/restore and before the loaded save-state boundary. `initialize_apartment_save_state()` attaches ordinary graph trackers at auto:2993-3011. The fixture reproduces these registration and tracker operations on its already seeded authenticated state before acquiring an unload guard. It intentionally replaces expensive template/content setup, not the capability binding under test.

Production unload creates the exclusive barrier after physical preflight, evacuates while roots remain on their original turf, then seizes content before destructive replacement. Runtime detach removes trackers and cap hooks only after the physical phase succeeds (load:1005-1019). The nested test stops in the evacuation phase and resolves its unchanged/restored graph instead; it must not call runtime detach just to clear an admission denial.

### Cleanup is later, not the assertion's cause

Clean escrow resolution verifies the graph, transitions/clears exact tracker leases, unregisters exact escrow registries and destroys the barrier (auto:1407-1426). Guard release compares the owning transaction edges (auto:2908-2952). Successful cancellation leaves live furnishing trackers installed but unleased.

On an assertion return, `/datum/unit_test/apartment_lifecycle/Destroy()` first resolves tracked transactions and retained escrows, then restores tracked registries and removes cap/layout hooks (anti:2482-2555). Slot cleanup unregisters `slot.cap_signal_turfs` before backing reservation release. Legacy cleanup unregisters the recorded exact turf copy at anti:2440-2443, before release/reuse. This registration ownership is already present in the A/B batch and must stay.

The latest runtime has a pool refusal at `(233,26,7)` after the nested assertion. The current failure path can reach backing reservation release before the superclass qdels tracked atoms, and the test stopped while its human was still nested. However, the archive does not bind that coordinate to a captured fixture/guard identity or first refusal predicate. Do not promote this timing/call-order observation into a proven pool diagnosis or change deletion, evacuation, quarantine, or reservation normalization here.

## 4. Why the production abort verifier also needs the source fix

The A/B change added this condition at secure:2395:

```dm
|| tracker.unload_move_nonce != nonce || tracker.has_unload_lease_state() != TRUE
```

During an exact retained-root abort move, `force_move_with_unload_lease()` arms its source/destination/action/nonce tuple. `verify_tracker_capabilities()` then delegates that one active tuple to `abort_operation.permits_tracker_move_state()` (auto:787-788). The latter already requires exact tracker/root/map, owner/state/generation, escrow/transaction, EVACUATING phase, lease ID, source/destination, action, nonce, current location and armed/consumed/completion state (secure:2368-2409). It nevertheless rejects a valid lease because the presence helper returns a weakref rather than numeric TRUE.

Expected uncorrected downstream path:

```text
direct-loc ancestor callback
  -> failed forward graph verification
  -> restore_escaped_atom_for_evacuation_abort(second_root)
  -> exact source lease armed with abort_operation.nonce
  -> on_source_entry -> verify_bound_content_authority
  -> verify_evacuation_abort_authority -> verify_tracker_capabilities
  -> permits_tracker_move_state -> weakref != TRUE -> reject
```

This is independent of source-listener registration order: the lease weakref remains present in both the armed/unconsumed and consumed/unarmed source states. The already implemented displaced/restored verification split at auto:1022-1067 and shared nonce remain necessary and should not be changed.

All repository callers of `has_unload_lease_state()` were inspected. Existing movement, stack, nested-arrival and rollback dispatch use it in truthy/negated conditions. Only the three new fixture comparisons and this new production comparison demand numeric TRUE. No caller uses the return as an escrow identity. Exact identity remains available through `unload_escrow_ref` and `unload_lease_matches()`.

## 5. Audit of every focused case and nested branch

| Case/branch | Current setup and expected behavior | Latest proof |
|---|---|---|
| Transaction order | 2 container kinds x 2 repetitions. `make_live_escrow_slot()`, real state/checkpoint/escrow; direct lifecycle-test transaction; one production ejection/checkpoint/install parent call; all six ordered phases; guard released. | Exact DD PASS. All four iterations precede terminal. |
| Preflight failure | Both kinds; same authenticated setup; inject preflight fault before direct `execute()`; retain `physical_preflight_failed`, only checkpoint/preflight phases, exact loaded owner and released short guard. | Exact DD PASS. |
| Post-physical failure | Both kinds x runtime detach/metadata commit x 2 repetitions. Preserve each typed failure, expected phase prefix, quarantine/admission closure and deliberate retained-empty-escrow disposal. | Exact DD PASS; eight corresponding intentional retained-escrow log entries. |
| Nested batch copy | One copied associative plan; independent copied chain/location data; exact root lookup. Disposing this batch does not dispose the fixture. | All assertions precede line 7522 and did not fail. |
| Nested normal success | Cap hooks plus tracker installed by `prepare_live_escrow_transaction()`; real checkpoint/preflight/barrier/EVACUATING lease; move only the human to remembered safe turf; furnishing stays; consume key only on whole-batch success; resolve unchanged escrow. | Stops at Boolean capability comparison before any evacuation. |
| Guarded ancestor failure | Same helper and real capability path for two roots. First human moves out; second callback requests parent forceMove, which the source lease denies. Restore first human through exact SSapartments/barrier/leased-parent receipt; preserve roots, living identities and both keys; clear receipt/tuples. | Unreached within nested body. The unchanged branch must run after the producer fix. |
| Direct-loc ancestor failure | Same two-root setup. Restore the escaped second parent through its own exact abort-operation/lease tuple, then restore first human into its captured parent. Preserve exact originals, return keys and all receipt/graph verification. | Unreached; source-confirmed strict comparison at secure:2395 would reject valid lease state without the producer fix. |

The three phase cases instantiate `apartment_lifecycle_test` directly (anti:3494, 3530, 3570), not through `prepare_live_escrow_transaction()`. They have empty persistent graphs and controlled physical-plan/apply/detach/metadata seams. Their nonempty cap-hook registration is therefore not asserted or installed by that wrapper, and no root lease-presence consumer is reached. Their real `execute() -> prepare()` still creates the barrier at its production phase. Do not claim these PASS results prove live placement, nested callback participation or real physical destruction. Conversely, do not rewrite them to call a helper that prepares before fault flags are configured, changes their injection timing, or checkpoints twice. No such rewrite is needed for this defect.

Keep the real cap-install/attach/prepare helper for **all three nested fixture branches**. No new concrete test, fixture area conversion, direct lease assignment, duplicate cap registration, manual callback invocation, arbitrary sleep or altered cleanup order is warranted by line 7522.

## 6. Exact implementation handoff

### Required edit

File: `modular_nova/modules/condo_apartments/code/apartment_autosave.dm`.

Symbol: `/datum/component/apartment_persistence_tracker/proc/has_unload_lease_state()`.

```diff
 /datum/component/apartment_persistence_tracker/proc/has_unload_lease_state()
-	return unload_escrow_ref || !isnull(unload_lease_id) || !isnull(unload_lease_phase)
+	return !!(unload_escrow_ref || !isnull(unload_lease_id) || !isnull(unload_lease_phase))
```

An optional one-line doc comment may state that this is Boolean presence of any lease field, not validation of the lease. No other behavioral edit is necessary for the diagnosed contradiction.

Keep anti:7515-7522 and 7568-7578, including every `== TRUE`, unchanged. Keep secure:2395 and the entire exact abort verifier unchanged. Changing only the fixture comparisons, replacing the assertion with `unload_lease_matches()`, or deleting the production presence check would hide a consumer/producer disagreement rather than fix its shared source.

Normalization preserves the complete existing truth set:

| Existing state | Old return/truthiness | Required normalized result |
|---|---|---|
| All three lease fields absent | 0 / false | FALSE |
| Bound weakref, ID and phase | weakref / true | TRUE |
| Only a weakref remains, including one whose escrow no longer resolves | weakref / true | TRUE |
| ID or phase remains without a weakref | 1 / true | TRUE |

Do not use `unload_escrow_ref?.resolve()` or require a fully valid tuple in this helper. Partial/stale state must continue to select the fail-closed leased path; `unload_lease_matches()` is the separate exact validator. Do not normalize or refactor other truthy helpers speculatively. No generic qdel/movement/turf change, phase-wide bypass, source listener removal, barrier disable, receipt event omission or recovery-evidence erasure is part of this correction.

### Focused evidence, without weakening the assertions

The existing native failure is already a regression RED for the one-line producer correction. A new instrumented RED is not necessary to establish DM's deterministic return semantics. If the designated verifier needs native operand attribution, use one bounded run of the existing selection with additive, side-effect-free scalar observations immediately before the unchanged capability assertion. Capture:

- slot type, exact footprint/cap membership and their counts;
- the three SSapartments handler entries and reciprocal turf subscriber membership, using the existing `_signal_procs` observation pattern;
- barrier identity/active/footprint match and its own reciprocal pre/post registrations;
- exact root component and escrow map identity, state/owner/generation match, `unload_lease_matches(escrow, escrow.lease_id, EVACUATING)`;
- `istype(raw_lease_result, /datum/weakref)`, `raw_lease_result == tracker.unload_escrow_ref`, `!!raw_lease_result`, and `raw_lease_result == TRUE`.

Use typed `TYPE_PROC_REF` paths when checking handlers. Read `_listen_lookup[signal]` as either one listener datum or a list; its representation changes when the barrier joins. Such observations must precede the existing failing assertion, remain test-owned, and log no content or raw authority bytes. If any earlier capability is actually missing, preserve that new first predicate and stop; it is not permission to alter setup from a guess.

Optional additive verification in the same existing nested case can assert exact numeric FALSE after `resolve_content_escrow_failure()` has successfully released the live root's lease, before disposing the transaction. The current three bound-state comparisons already provide numeric TRUE coverage. No new concrete test path or production observer is required.

## 7. RED/GREEN expectations and stop boundary

Historical RED, now accurately attributed: accepted compile, three phase-test DD PASS terminals, nested FAIL at line 7522; no published suite JSON or ordinary shutdown. The normal-success evacuation and both rollback branches are unreached within that nested body. The existing recorded result must not be relabeled as a failed capability installation.

After the single producer edit, use the existing approved warning-policy runner and fresh immutable evidence/output paths. Preserve the same four `TEST_FOCUS` selections, minimal runtime map, ordinary preview/bootstrap, reference tracking, failure injections and cleanup. Compile and runtime must use the established approved external native execution path. Record current source/tool hashes, accepted diagnostics, fresh binary identity, integer exit and exact owned process/stream state. Do not reuse the archived pre-fix binary or restore old files over the current worktree.

Expected mechanism GREEN:

1. The existing unchanged normal-success capability assertion evaluates TRUE with the same real cap hooks, barrier and root tracker.
2. Normal nested evacuation and cancellation satisfy every existing identity, location and return-key assertion.
3. Both two-root capability assertions evaluate TRUE. Guarded parent movement remains denied. Direct-loc movement still causes forward abort, but the exact recovery operation now passes the normalized presence condition while all other lease/receipt checks remain mandatory.
4. Both rollback branches preserve both living identities, both exact saved roots and both remembered return locations; clear the global receipt and both movement tuples; and resolve only through the current exact verification path. No reconstruction substitution for the recoverable originals.
5. The three phase tests retain their current PASS outcomes, exact parent-call counts, repeated container/failure coverage, phase order and intended quarantine/disposal behavior.

For full focused acceptance require four unique selected JSON terminals, matching DD terminals, 4 PASS / 0 FAIL / 0 unreached, ordinary shutdown, successful integer native status, and no unresolved runtime/cleanup defect under the established gate. The recorded 17 preview-retained-claim messages, real burning-component initialization errors, and pool refusal are independent unresolved acceptance evidence; this source fix does not establish their resolution. Deliberately injected post-physical failure logs must be identified as such and their asserted cleanup accounted for, not silently suppressed or called spontaneous new defects.

Stop at any different first assertion, lease/receipt predicate, retained/quarantined cleanup failure, new source/compiler diagnostic, input drift, failed/unknown process status or timeout. Archive the exact predicate and observed/persisted counters. No preview/map/allocator repair, warning-policy loop, Task 9 work, frozen289 run or downstream BUILD sequence belongs to this diagnostic handoff before the existing focused acceptance gate is actually met.

## 8. Diagnostic verification

The systematic-debugging skill guided the source/ownership trace; verification-before-completion limits completion here to the report. Read-only `git`/`rg` checks verified branch, inherited dirty-tree scope and no hidden-inclusive local `AGENTS.md`. The default sandbox shell failed to launch; approved external read-only commands and the local Node reader supplied the source/evidence checks.

Final checks: `git diff --check` exited 0; the report has 14 balanced code fences, no trailing whitespace and no placeholder markers. All eleven inspected source hashes and the runner hash remained unchanged. Branch/HEAD still match the header, and the report is the sole diagnostic-owned addition. No compile, runtime, raw-delete suite, full matrix or client proof is claimed by this worker. Task 8 remains incomplete.
