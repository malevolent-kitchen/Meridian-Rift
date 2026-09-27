# Apartment Task 8: Astra final review

Date: 2026-09-14.

Verdict: REQUEST CHANGES. Task 8 is not complete or ready for acceptance.

Findings: 8 total — 1 Critical, 7 Important.

This is the one requested final review of the stopped Luna wave. Production and test source were not edited. Only this review report was written. No build, native test matrix, process termination, commit, reset, worktree creation, or parent-checkout operation was performed.

## Evidence and scope

Reviewed the current working-tree diff, the binding design (especially docs/superpowers/specs/2026-08-29-apartment-anti-grief-design.md:276-288), the Task 8 orchestration ledger, the complete Astra audit, and the Luna report. Current module files were compared with source captured during the preceding audit, distinguishing inherited changes from this implementation wave.

Worktree: C:/Users/Pol/Documents/Meridian-Rift/.worktrees/apartments-astra. Branch: apartments. The inherited dirty tree remains user-owned, including pre-existing Task 9 files.

Fresh read-only checks:

- The eleven frozen test files still contain 313 declarations and 23 exact abstract fixture types. Excluding those and the inactive normal-build debug case yields 289 unique concrete TESTING paths. Zero paths are missing or added relative to audit Appendix A.
- Path equality does not establish unchanged coverage: the fixture rewrites removed legacy-container branches, as I4 details.
- git diff --check returned 0 with no output. That is whitespace evidence, not DM parse or behavior evidence.
- C:/PROGRA~2/BYOND/bin/dm.exe -h, from the worktree with cmd.exe, printed DM compiler version 516.1687 and its CLI syntax; this review's exit was 1. No compilation was attempted.
- clear, pool and save (defined below), and apartment_task8_pool.dm are unchanged from the audit's source captures after newline normalization. The required preview/reflection/shared-helper work was not implemented by this wave.
- No additional core-TG change is apparent in this residual wave beyond the inherited necessity inventory. The new operation is module-local; its defects do not justify widening a core API.
- The Luna report records no native RED or GREEN result and 0/289 matrix execution. Historical results cannot satisfy current acceptance.

Systematic-debugging guided the authority/signal tracing; verification-before-completion distinguished these read-only checks from unperformed runtime verification.

Source abbreviations:

| Label | File |
|---|---|
| secure | modular_nova/modules/condo_apartments/code/apartment_secure_reservation.dm |
| auto | modular_nova/modules/condo_apartments/code/apartment_autosave.dm |
| cap | modular_nova/modules/condo_apartments/code/apartment_container_cap.dm |
| sub | modular_nova/modules/condo_apartments/code/apartment_subsystem.dm |
| district | modular_nova/modules/condo_apartments/code/district_subsystem.dm |
| clear | modular_nova/modules/condo_apartments/code/apartment_turf_clear.dm |
| pool | modular_nova/modules/condo_apartments/code/apartment_reservation_pool.dm |
| save | modular_nova/modules/condo_apartments/code/apartment_save_load.dm |
| anti tests | code/modules/unit_tests/~nova/apartment_anti_grief.dm |
| cleanup tests | code/modules/unit_tests/~nova/apartment_task8_cleanup.dm |
| pool tests | code/modules/unit_tests/~nova/apartment_task8_pool.dm |

## Critical finding

### C1. The abort receipt is not bound to an authenticated, non-yielding source operation

Evidence: secure:1927-1943, 1964-1993, 2015-2060, 2115-2239, 2309-2327, 2421-2441; cap:443-445 and 1097-1098; auto:3606-3607.

The new capability records current root/source/destination graphs and listener-stage marks, but does not implement the authority contract claimed by Luna report:85-112:

- New() arguments content_escrows and extra_barriers shadow the members. Lines 1977/1979 and 1984/1986 assign local parameters, not src.content_escrows/src.extra_barriers. The member lists remain their default empty lists.
- No exact evacuation-batch/move-plan identity or original living-identity set is passed to the operation. Capturing root_graph at 2012 after the offending callback freezes what now exists, not what the original plan authorized. A late living child added before New() is not distinguished from an original occupant.
- There is no source-entry registration/consumption for the ordinary living-root call at 2437. The existing source lease at auto:3566 applies only to retained persistent roots. No operation field or method observes COMSIG_MOVABLE_PRE_UNCONDITIONAL_MOVE.
- There is no start time, expiry check, or no-yield boundary in begin(), accept_pre_arrival(), accept_post_arrival(), accept_nested_arrival(), or finish(). A custom ordinary occupant forceMove() can sleep after begin(), leaving SSapartments.evacuation_abort_operation active, and resume with an unchanged loc graph. The destination hooks then return early before ordinary living/unload denial.
- The operation never revalidates exact escrow/transaction/lease/phase/authority after construction. A sleep or callback may change ownership, phase, physical-commit status or tracker binding while loc-only graphs still match.
- Stages are independently marked: pre_final does not require pre_initial, post/nested do not require both preflight stages, and no stage requires a consumed source-entry receipt. An earlier reentrant callback can borrow the first legitimate stage of the same root/destination operation before its intended base move.
- finish() does not require subsystem.evacuation_abort_operation == src as a success condition. It only conditionally clears that edge.
- Construction adds all overlapping unresolved non-living-only barriers at 2023-2025 without proving they participate in this batch. Retained recovery evidence is not authority to bypass a barrier.

This is a concrete security-contract defect, not merely absent tests. It is a latent callback/yield authority vulnerability; no live exploit was demonstrated, and I1 prevents accepting any current runtime behavior claim.

Correction: bind the exact original batch/move-plan receipt, original living/ancestor identities and exact owning escrow/transaction/lease/phase/guard set. Persist copied members explicitly and compare authoritative identities at every stage. Consume one source-entry operation before callback-capable movement, enforce an ordered per-participant state machine and expiry, verify the subsystem edge on every use/completion, and clear the receipt on every exit before control can remain yielded. Do not enroll unrelated unresolved guards as implicit authority. Uncertain outcomes fail closed with evidence retained.

Refine the existing nested-living/recursive-evacuation cases with ordinary-root sleep, same-root recursion before first preflight, stage replay/reorder, source/authority/phase replacement, extra living before operation creation and unrelated retained-barrier controls. No new concrete test type.

## Important findings

### I1. The verifier/rollback code has malformed indentation

Evidence: secure:2361-2368 and 2444-2447.

The source currently has this indentation (each arrow is one tab):

~~~text
2361: →→seen_escrows[reference_key] = TRUE
2362: →→→→if(escrow.verify_integrity(
...
2367: →→→→) != TRUE)
2368: →→→return FALSE

2446: →→if(!verify_reservation_evacuation_content_escrows(content_escrows, TRUE))
2447: →→rollback_verified = FALSE
~~~

The verification if is indented under a non-block assignment; its return is not nested under that if. The final rollback if has no indented body, and the intended post-loop escrow check has moved inside the per-plan loop. In indentation-sensitive DM this is a parse/control-flow blocker, not formatting that git diff --check can validate. No native compiler diagnostic is claimed in this review.

Correction: restore the per-escrow if at loop-body level and its return one level deeper; restore the final whole-batch escrow check outside the moved-plan loop with a conditional body. Compile before interpreting runtime behavior.

### I2. Retained-ancestor restore constructs a receipt that rejects its own recovery case

Evidence: auto:1021-1057; secure:1964-1993, 2346-2367; auto:792-841 and 851-861; district:918-921.

Two independent faults occur at the constructor boundary:

1. auto:1056 passes list(src) + extra_barriers as New()'s fifth positional argument, content_escrows. The sixth argument, extra_barriers, is omitted. With the district union, verify_reservation_evacuation_content_escrows() encounters a barrier rather than an escrow and rejects it at secure:2355-2357.
2. Even without an extra barrier, secure:1991 invokes full EVACUATING integrity before returning the escaped root. auto:839-841 requires each unseized root already at its captured original turf; auto:858-861 requires each retained descendant already at its original parent. The direct_loc case deliberately violates that location. allow_recorded_violation = TRUE tolerates tracker evidence, not an escaped location. New() refuses before the move that would restore it.

The specialized restore precondition at auto:1034-1048 authenticates the retained identity/original destination without demanding it has already returned. The new constructor negates that recovery design.

Correction: pass the complete exact escrow set and extra guard set as distinct named arguments. Validate the authenticated recovery manifest plus only the explicitly recorded move deviation before restoration; require full graph/canonical equality afterward. Do not relax general integrity to tolerate arbitrary escapes. Include the district union and both direct_loc/guarded_force_move variants in focused proof.

### I3. Listener-stage registration cannot complete for a leased destination; other arrival paths are mismatched or omitted

Evidence: secure:1946-1962, 2002-2005, 2026-2060, 2138, 2228-2233; auto:3690-3706; code/game/atoms_movable.dm:942-958, 1237-1244, 1258-1262; cap:1051-1057; district:291-300; save:1411-1420.

Confirmed leased-container mismatch:

- secure:2060 registers the immediate destination tracker with both post_arrival = TRUE and nested_arrival = TRUE.
- Its actual COMSIG_ATOM_ABSTRACT_ENTERED handler calls only accept_nested_arrival() at auto:3692.
- There is no tracker call to accept_post_arrival(). finish() still requires both marks at secure:2230-2233.

A legitimate mob may reach its exact leased parent and receive the nested mark, then be reported as incomplete because the post mark is impossible. Making stages optional without tracing actual events is not the fix.

Other exact call-chain mismatches:

- For a multi-tile root, doMove() calls preflight_destination_arrival(arrival_loc, ...) for each prospective turf. That helper's exact_destination payload is each arrival_loc. secure:2138 compares every payload with the single primary expected_destination and denies the first non-primary overlap.
- Moved() sends ABSTRACT_ENTERED only to actual loc at atoms_movable:958. Only that listener should require an abstract post event, not hypothetical overlap/ancestor post events.
- create_apartment_reservation_release_guard() calls evacuation at cap:1055 without passing its newly active local barrier. Failed district/legacy cleanup omits its active cleanup barrier at district:300/save:1420. These barriers are not yet unresolved. Mixed-success evacuation aborts at those callers still encounter a deny-only destination barrier.
- secure:2002-2005 rejects any common source/destination ancestor, including a legitimate same-turf return into the original nested container after a custom failed move relocated the occupant only to the enclosing turf. Reject containment cycles, not every shared ancestor.

Correction: derive the event table from doMove()/Moved(): source entry, each prospective arrival/ancestor preflight in both phases, and the actual one-location abstract arrival. A destination tracker observes one nested event, not two differently named events. Pass current batch-owned barriers explicitly from every relevant caller and validate ownership; do not discover authority by admitting unrelated retained guards.

Focused proof must include immediate/deep leased destinations, multi-tile primary/overlap, same-turf exact return, union overlap, secure release and failed-load abort. Refine existing frozen cases.

### I4. Fixture repairs remove legacy coverage and leave known synthetic-baseline success paths invalid

Evidence: anti tests:2631-2655, 3337-3358, 3363-3385, 3390-3423, 3320-3332, 3582-3605, 7004-7008, 7037-7050.

Real production save-state use is directionally correct, but:

- apartment_unload_transaction_order previously exercised one /datum/turf_reservation/condo and one /datum/district_slot. It now loops over two suffixes and calls make_live_escrow_slot() twice. That helper always constructs /datum/district_slot at 2637.
- apartment_unload_transaction_post_physical_failures makes the same replacement: both iterations are district slots.
- apartment_unload_transaction_preflight_failure changes its legacy reservation into a district slot.

The 289 names remain, but mandatory both-container ordering/failure coverage is reduced. First/second suffixes are not equivalent coverage.

The audit's additional invalid success callers remain unchanged: legacy idle retry at 3320, district all-or-abort success at 3582/3588, loaded-sale success at 7004, and slot reentry at 7037 still use seed_unload_io_state()'s synthetic empty snapshot on real governed geometry. These remain source-predicted invalid fixtures before their intended later seam, not new production-authentication defects.

Correction: preserve the concrete container-type loops and opt each bounded container into /datum/apartment_save_state. Establish the real canonical baseline before measuring clean operations; mark real changes dirty for write measurements. Repair the four remaining success branches. Keep synthetic I/O fixtures where their early checkpoint-only purpose is valid. Do not weaken authentication or add test paths.

### I5. Failure-independent fixture teardown was not implemented

Evidence: cleanup tests:774-822, 832-850, 981-989, 1025-1033; anti tests:2433-2453 and 4109-4113; direct transaction creation at 3347, 3371 and 3401.

The new remembered destinations address a valid fixture precondition, and raw-loc injection remains until the behavior is exercised. Those changes are useful.

But custom districts/template/definition/instance/witness ownership and raw-loc grid repair remain only after TEST_ASSERT in the affected Run bodies. TEST_ASSERT returns from Run on failure. The base failed-load test Destroy tracks the reservation, not all those local datums or the custom subsystem's registry. dispose_load_window_fixture() and repair_raw_loc_test_living() are skipped on the failed assertion that needs them.

The three rewritten transaction fixtures also instantiate transactions directly without adding them to tracked_unload_transactions before assertions, despite fail-safe cleanup depending on that list. Later unresolved-container cleanup may recover some dispositions; it is not complete ownership of every active transaction/early failure.

This leaves the audit's cross-case contamination/GC-stall mechanism unaddressed. It is an inherited residual, not proof of the historical decorative reference-search cause.

Correction: register fixture owners immediately in existing family tracking and dispose them in Destroy regardless of Run outcome. Record behavior/evidence first; only then repair raw-loc grid membership, disarm exact test attackers and use existing exact test recovery. Keep ordinary cleanup/reference tracking and production retained evidence.

Assert that remembered destinations are non-null, distinct where required, outside the complete doomed union and accepted by the production safety predicate. A helper name is not a precondition assertion.

### I6. Preview/reflection/shared-helper parts of the fixed batch were not implemented or meaningfully refined

Evidence: clear unchanged from audit; auto:337-387; pool tests unchanged from audit; anti tests:8054-8084; Luna report:10 and 119-136; audit R2/R4.

Luna's statement that the Astra fixed batch is implemented is unsupported. The wave adds the R1 receipt and limited R3/R5 fixture changes. Preserving inherited files is appropriate, but does not implement missing residuals:

- No earliest pre-prepare refusal diagnostic was added to real-preview cases or guarded-clear predicates.
- No mapped wall-torch committed disposal preparation was added. modular_nova/modules/primitive_structures/code/wall_torch.dm:33 still calls drop_torch():150, which can materialize/drop the lazy torch after frozen deletion inventory.
- No whole-union reflection callback preparation or reversible escrow suspension was added. code/datums/components/reflection.dm still allows watched-neighbor QDELETING/Exited and owner Moved to qdel/recreate sprites during another target's token.
- The terminal reflection case still creates only root/component/holder, not a real reflected neighbor and instantiated sprite. Cross-coordinate/cross-escrow ordering is not tested.
- No shared-particle producer/pool-owned cleanup or actual external-user/last-user fixture was added. Shared API and burning/acid destructor hazards remain.
- All nine actual previews, including Mountainside and Dragon's Lair, remain unproved. The historical first refusal is unattributed; do not assert wall-torch attribution without evidence.
- The inherited closet and checked legacy-room loader-return fixes still lack their missing GREEN.

Correction: execute the already bounded audit R2/R4 work within current case bodies. Use finite constructor/field ownership for exclusive helpers and a separate exact registry-owned zero-user cleanup contract for shared pools. Never put shared holders in exclusive auxiliary_owners, grant generic nullspace qdel, delete a reflection component as an unvalidated shortcut, or remove mapped decoration.

Update Luna's report to say partial implementation until these requirements are complete or explicitly blocked.

### I7. Current native/static acceptance evidence is absent; folder-picker root cause is not established

Evidence: Luna report:164-208, 246-262 and 283-293; tools/build/lib/byond.ts:122-132 and 213-221; tools/build/build.ts:289-309; fresh dm.exe -h.

Luna correctly reports no native RED/GREEN and 0/289 execution. This is an evidence blocker independent of the source findings. Review cannot replace compilation, the complete matrix, ordinary cleanup/reference tracking, normal-build forged debug rejection or the whole-source raw-delete audit.

The folder-picker conclusion needs narrowing:

- Fresh help says `dm.exe [options] sourcefile[.dme]` and lists -full_paths, -verbose and -D<name>.
- The repository launcher passes -D arguments before the DME. Luna's recorded option order, executable choice and absolute-DME usage are not proven CLI syntax defects.
- The final bare `task8-luna-mini.dme` probe from the worktree root does not match the only mini-DME location recorded in the removal list: `data/task8-luna-mini.dme`. The report does not prove a root-local mini existed.
- The probe DME contents/wrappers were removed. Their existence at invocation time, include/resource roots, effective process cwd and actual argument vector cannot now be independently checked. Root-local and data/ wrappers are not automatically equivalent. The real project includes code/genesis_call.dme and defines FILE_DIR . near its start.
- Therefore the historical GUI trigger is unknown. "Compiler waited on a folder picker; no compile/test result" is supported. "DreamMaker cannot compile a valid minimal DME in this environment" is not yet proved.
- This review's help exit was 1. It is not a compilation failure and must not be silently replaced by Luna's historical 0.

There is no justified universal flag-order fix. The bounded root-local diagnostic below eliminates the recorded source-location ambiguity using the project's real convention. If it succeeds, reclassify the prior blocker as invocation/input-related; if a picker persists with verified source/cwd/argv, retain that evidence and investigate the environment rather than repeat equivalent blind launches.

## One consolidated corrective brief

This is the single actionable corrective batch within the existing audit and frozen Task 8 scope. No new feature, manifest entry, broad permission or Task 9 work is authorized.

1. Fix I1's indentation and obtain a bounded compiler result. Do not proceed on git diff --check alone.
2. Replace C1's incomplete receipt with the exact batch-bound source-entry/ordered-stage/expiry/CAS design required by the audit. Explicitly retain copied member lists; derive allowed living/ancestors from the original plan, not after-the-fact graph capture. Authenticate guard/lease/transaction participants at each stage; clear all temporary state on every exit.
3. Correct I2's separate arguments and recovery precondition. Permit only the recorded location deviation before restoring; require authenticated graph/canonical recapture afterward. Do not relax ordinary verification.
4. Correct I3's real event table, including per-overlap preflight destinations and one immediate-location abstract arrival. Pass active release/failed-load/union barriers explicitly; unrelated unresolved barriers convey no authority.
5. Restore both container kinds in ordering/failure fixtures; repair all remaining R5 success paths; add unconditional fixture ownership/safe-destination assertions. Refine current R1 cases for every missing adversarial branch before relying on GREEN.
6. Implement/refine audit R2/R4: earliest preview predicate, real reflection neighbors/orderings, source-hazard wall-torch confirmation, owner-local callback preparation, shared external-user/last-user lifecycle and hostile sibling controls. Stay inside Appendix A.
7. Obtain focused RED/GREEN at actual seams, then complete the frozen matrix and normal backend guard. Keep ordinary bootstrap, preview, allocator/scheduler, teardown, GC/reference tracking and escrow evidence. Run final repository/raw-delete checks; report every unreached/stalled gate.
8. Correct Luna's implementation/CLI-attribution wording. Preserve recovery/audit reports, user source changes and Task 9 files. Remove only exact new probe artifacts after preserving reproducible input text/hash, argv/cwd and concise outputs.

Prioritize these as one source-driven corrective batch, not repeated individual listener widening until one fixture passes.

## Focused verification selection

Refine these existing types/subscenarios; add no concrete paths:

- apartment_escrow_nested_living_evacuation_boundary: normal nested evacuation, blocked ancestor movement, raw-loc ancestor, prior occupant exact return; add source-entry, reentrant, sleep, identity, late-living and stage controls.
- apartment_recursive_verified_evacuation: same-turf/deep-parent return, mixed success/failure and retained return keys.
- apartment_district_later_escrow_seizure_restores_batch and apartment_escrow_load_window_phase_membership: exact union/escrow participants.
- apartment_unload_transaction_order, apartment_unload_transaction_preflight_failure, apartment_unload_transaction_post_physical_failures: real legacy plus district.
- apartment_legacy_idle_unload_failure, apartment_district_unload_all_or_abort, apartment_sale_loaded_and_unloaded_routes, apartment_district_slot_unload_reentry: canonical success baselines.
- apartment_debug_unload_authorization; both raw-arrival district load-window cases; registration-marker case. Preserve apartment_failed_cleanup_slot_retains_raw_nested_living's quarantine expectation.
- apartment_terminal_cleanup_supports_reflection_component and existing physical/helper sibling/mount cases: instantiated reflections, ordering and shared-pool controls.
- apartment_release_mapped_owned_helpers/closet, apartment_legacy_room_refuses_failed_loader, apartment_preview_refuses_failed_loader.
- All nine apartment_real_preview_releases_exact_claim types.

This is a focused confirmation set, not the full acceptance matrix. Appendix A's 289-case run must emit each selected terminal result exactly once and finish ordinary teardown. Disjoint shards may expose unreached cases but are not a complete full-context run. Normal apartment_debug_unload_normal_build is separate, not a 290th TESTING case.

## CLI diagnosis and precise bounded commands

The corrective/verification worker runs the following; this review did not. Supply exact worktree cwd. Keep any focus DME at the worktree root beside tgstation.dme, verify it exists, and use root-relative #include "tgstation.dme". Never compile a removed or mislocated data/ wrapper.

First eliminate source/cwd ambiguity without a full build, using the advertised -l included-source listing mode:

~~~text
Executable:
C:/Program Files (x86)/BYOND/bin/dm.exe

Working directory:
C:/Users/Pol/Documents/Meridian-Rift/.worktrees/apartments-astra

Argument vector:
-l
-DCBT
-DCIBUILDING
-DTESTING
tgstation.dme
~~~

Exact cmd.exe form, with cwd supplied separately:

~~~bat
C:\PROGRA~2\BYOND\bin\dm.exe -l -DCBT -DCIBUILDING -DTESTING tgstation.dme
~~~

Run the diagnostic under a 30-second task-process bound, not another unbounded GUI launch. Example PowerShell runner body:

~~~powershell
$taskRoot = 'C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra'
$compiler = 'C:\Program Files (x86)\BYOND\bin\dm.exe'
$inputDme = Join-Path $taskRoot 'tgstation.dme'
$logRoot = Join-Path $taskRoot 'data\task8-corrective-cli'
if (-not (Test-Path -LiteralPath $inputDme -PathType Leaf)) {
    throw 'Exact root-local input DME is missing.'
}
if (Test-Path -LiteralPath $logRoot) {
    throw 'Choose a fresh task log directory; do not overwrite existing evidence.'
}
New-Item -ItemType Directory -Path $logRoot | Out-Null
$probe = Start-Process -FilePath $compiler `
    -ArgumentList @('-l', '-DCBT', '-DCIBUILDING', '-DTESTING', 'tgstation.dme') `
    -WorkingDirectory $taskRoot -WindowStyle Hidden -PassThru `
    -RedirectStandardOutput (Join-Path $logRoot 'stdout.log') `
    -RedirectStandardError (Join-Path $logRoot 'stderr.log')
$probeStart = $probe.StartTime
if (-not $probe.WaitForExit(30000)) {
    $live = Get-Process -Id $probe.Id -ErrorAction Stop
    if ($live.Path -ne $compiler -or $live.StartTime -ne $probeStart) {
        throw 'Process identity changed; do not terminate an unverified process.'
    }
    $live | Select-Object Id, Path, StartTime, MainWindowTitle
    Stop-Process -Id $probe.Id -ErrorAction Stop
    throw 'Source-list diagnostic did not finish; preserve exact cwd/argv/input/log evidence.'
}
$probe.Refresh()
$probe.ExitCode
Get-Content -LiteralPath (Join-Path $logRoot 'stdout.log')
Get-Content -LiteralPath (Join-Path $logRoot 'stderr.log')
~~~

Apply orchestration path/reparse/tracked-file and process-tree checks before running helpers. If process/descendant ownership cannot be verified at timeout, report it instead of killing by name. Preserve checked DME contents or their exact reproducible text/hash before artifact cleanup.

After CLI/input resolution, create a unique root-local focus DME with FORCE_MAP "runtimestation_minimal", normal unit-test/reference-tracking defines and exact concrete TEST_FOCUS paths. Build with the same conventions:

~~~bat
C:\PROGRA~2\BYOND\bin\dm.exe -full_paths -DCBT -DCIBUILDING -DTESTING task8-corrective-focus.dme
~~~

Compilation needs a separately declared realistic build bound, not the 30-second source-list timeout. Use hidden task-owned execution with status/polling boundaries; a normal build exceeding 30 seconds is not itself failure.

Use the repository DreamDaemon argument shape and a unique task log directory:

~~~bat
C:\PROGRA~2\BYOND\bin\dreamdaemon.exe task8-corrective-focus.dmb -close -trusted -verbose -params log-directory=task8-corrective-focus
~~~

Run focused and full-289 selections separately with exact result accounting and ordinary clean-run/teardown evidence. tools/build/build.ts:302-316 demonstrates that launching a process alone is not a clean test run.

Final required commands, individually from this worktree with the safety wrapper:

~~~bat
BUILD.cmd test
BUILD.cmd lint
BUILD.cmd dm
BUILD.cmd dm -DTESTING
python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py
python -B tools/ci/check_raw_del.py
git diff --check
~~~

BUILD.cmd test performs test/log cleanup, including data/logs/ci at tools/build/build.ts:297. Verify that exact target holds no pre-existing user evidence before authorizing that repository step. Do not run builds/runtimes concurrently or narrow raw-delete inventory to manufacture success.

## Core, lifecycle and scope disposition

Existing TG source-movement and destination-preflight hooks are sufficient for the corrected module capability. No generic forceMove/turf/qdel flag, phase exception or new core callback is needed. Exact qdel pre/post-Destroy guards remain necessary for late living/reentrancy. Ordinary ChangeTurf async behavior and module-controlled callback completion remain distinct. Mapping/space-reservation central dispatch continues to delegate policy to exact module-owned packet/claim state.

No new Task 9 concrete case, journal, migration or prepared-envelope work was found in this wave. Pre-existing Task 9 dirt is not attributed to Luna merely because it remains. The 289 path set is verified, subject to I4's semantic coverage loss.

The following audited contracts remain in place and must not be weakened: secure candidate publication/revalidation; pool worker exact pending/queue-head consumption; recovery cancellation/awaiters; district all-slot checkpoint/preflight/union/seize ordering; exact postphysical escrow containment; finalized abort/disposal; quarantine-aware reload/scheduling; claim/top-up identity checks. This wave supplies no current runtime evidence for previously unreached lifecycle/allocation/retained-escrow branches. They remain unverified, not newly proved defective and not implicitly passed.

Retain the useful changes: real save-state use, distinct remembered debug/raw-arrival destinations, module-local destination authority rather than a core bypass, and inherited closet/loader/ownership fixes. These do not override the findings.

## Final acceptance boundary

Request changes remains the verdict even if compiler invocation is repaired: C1 and I1-I6 are source/test defects or omitted required work independent of the launcher. Conversely, correcting them without current native/static evidence leaves I7 open.

Do not check off Task 8 or claim the batch complete. The one corrective brief is actionable within frozen scope. If valid compilation or required evidence remains unavailable, retain reproducible inputs and report the exact blocker; do not reopen unrelated architecture, widen permissions, skip GC/cleanup, or enter Task 9.

