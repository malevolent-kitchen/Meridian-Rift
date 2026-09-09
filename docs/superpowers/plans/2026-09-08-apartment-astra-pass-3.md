# Apartment anti-grief pass 3 — first of two newly authorized Astra runs

Status: DONE_WITH_RESIDUALS for Run 1. Tasks 8/9 are not complete and the branch is not deployment-ready.
No commit, push, merge, or parent working-file edits.

## Provenance and deletion gate

The original worktree was `tmp/apartments-astra`, branch `apartments`, baseline `e56c0c82e678`.
It initially contained 18 modified tracked files, two untracked prior reports, and zero tracked deletions.
Those changes were audited before any further implementation. Prior reports and the authoritative spec/plan
were read completely. Systematic debugging, strict TDD, and verification-before-completion govern this run.

No surviving Bun, Node, DM, or DreamDaemon process had a command line attributable to that worktree.
Unrelated parent-checkout and sibling-checkout processes were inspected by exact command line and ancestry,
then left untouched. The worktree was an ordinary directory, not a reparse point; tracked symlinks were absent.
The ordinary build cleanup scripts did not explain arbitrary source deletion. `BUILD.cmd test` schedules both
build and test and was not used to launch concurrent verification.

A sequential wrapper records deletions before one command, awaits its exact process tree with
`Start-Process -Wait`, then checks immediately and after three seconds. It restores nothing automatically.
Probe PID 19860 exited 0, deletion counts 0/0/0. A direct focused compile, PID 28864, exited 0 in 95.125s:
DM 516.1687, 0 errors, 3 warnings (TESTING, reference tracking, world.dm loop checks).
The focused runtime PID 57664 was positively attributed by exact DMB and log label. Its partial log showed
`apartment_owner_exit_allocated_reservation` PASS (2.23125s). The following recursive evacuation and physical
replacement fixtures failed to obtain real reservations; repeated failed allocations created new z levels.
This was not a complete suite. Only PID 57664 was stopped after exact command-line verification; wrapper exit
-1 (tool exit 1), duration 406.913s, immediate/settled deletion counts 0/0.

Before the next diagnostic compile could start, the entire worktree vanished (CreateProcess cwd error 267,
followed by filesystem ENOENT for the root and report). No deletion command was issued by this run. Root
correlated disappearance at 09:13 with concurrent main-server runtime repopulation of its `tmp` directory.
The unsafe nesting beneath runtime scratch is the localized cause. Root created a clean replacement at
`.worktrees/apartments-astra` at the same baseline. The parent checkout remains out of scope.

No byte-for-byte patch survived outside `tmp`. Reconstruction is therefore from the audited source/diff,
tool-call patch record, and spec: preserve behavioral changes and tests, not stale documentation/focus noise.
Restored mechanisms include lazy empty area-queue handling, guarded planetary-atmos normalization, layout
resistance ownership transfer and direct-qdel protection, and nullable SQL round IDs in recovery receipts.
Their historical failing tests are the identified RED evidence; current complete verification remains required.

## Requirement matrix

| Requirement | State / required evidence |
|---|---|
| Tasks 1–7 | Completed history; preserve and regress |
| Task 8 owner/guest movement, identity, ordering | Allocated-owner exit and unload ordering PASS in complete focused runs; full matrix pending |
| Task 8 unload routes / transitions / escrow / physical / exact-delete / pool | Vacant-shell handoffs, post-physical fault cases, district allocation/failed-load cleanup and ordinary populated release PASS; three focused lifecycle failures plus preview issues and full matrix remain |
| Task 8 TESTING debug deload / cleanup | Existing guarded backend/UI; normal+TESTING builds and live acceptance pending |
| Exact prepared 2 MiB envelope, admission/restore/commit symmetry | Core mechanism implemented; exact snapshot/admission/restore/tile, detached preparation and stale-basis zero-I/O PASS; migration integration and expanded round-trip/fault tests remain |
| Construction transaction or fail-closed producer denial | Pending |
| Durable ownership/payment/sale/reassignment journal and replay | Pending |
| Strict frozen bounded v1 migration and receipt activation | Pending |
| Aggregated rate-limited redacted reporting | Module mechanism, coalescing/redaction/cooldown/carry-forward and actual restore routing PASS; broader ownership/authentication routing and full context fields remain |
| Complete attack / fault / recovery / physical-I/O tests | Existing attack matrix retained; five physical protocol-write counter test PASS; full scheduler/transaction/migration fault tables remain |
| fsync, hostile concurrent bounded reads, deployment ACLs, live client | Not proven; operational acceptance blockers |

## Verification ledger

Old-worktree commands: `.\data\apartment-safe-verify.ps1 -Mode Probe -Label gate-probe`,
`-Mode Compile -Label wave-red-compile`, `-Mode Runtime -Label wave-red`; results above.
Attempted `-Mode Compile -Label diagnostic-red-compile` never launched (cwd gone).
New-worktree commands/results will be recorded below. No Task 8/9 completion boxes have been checked.

- Recovered `-Mode Probe -Label recovered-gate`: PID 53368, exit 0, 0.0897586s, deleted 0/0/0,
  free bytes 14,185,971,712 before and 14,185,955,328 settled.
- `-Mode Compile -Label recovered-diagnostic-red`: PID 26024, compiler -1/tool 1, 193.884s,
  10 errors and 5 warnings. Errors were reconstruction fixture names, a missing injected controller turf,
  numeric associative map bounds, and diagnostic assertions included after the unit-test macros were undefined.
  These are not behavioral RED evidence. Deleted 0/0/0. Corrected only fixtures/include placement.
- `-Mode Compile -Label recovered-diagnostic-red-2`: PID 45412, exit 0, 111.791s, DM 516.1687,
  0 errors and the same three expected TESTING/reference-tracking/loop-check warnings. Deleted 0/0/0.
- `-Mode Runtime -Label recovered-diagnostic-red`: started; complete result pending.

Source-level deletion attribution is now conclusive: `code/controllers/subsystem/server_maint.dm`
`Initialize()` lines 20–22 and `Shutdown()` lines 82–84 execute `fdel("tmp/")`. No source change is needed:
linked worktrees must never be placed beneath a running server's scratch directory. The recovered placement
is outside both cleanup calls. These source reads were performed only in the recovered worktree.

### First complete diagnostic RED run and allocator fix

`recovered-diagnostic-red` runtime PID 57760 was stopped after exact command-line attribution: the new test
used `repeat_string(2097153, "x")`, whose implementation concatenates once per character. It never reached
the behavior assertion. Wrapper -1/tool 1, 317.166s, deleted 0/0/0. Replaced only test data generation with
bounded doubling; this is fixture repair, not evidence of a production defect.

`-Mode Compile -Label bounded-diagnostic-red`: PID 46140, exit 0, 105.193s, 0 errors/3 expected warnings,
deleted 0/0/0. `-Mode Runtime -Label bounded-diagnostic-red`: PID 38600, exit 11568/tool 1, 256.290s,
deleted 0/0/0. All four selected tests reached their final result (four failures); this is complete RED evidence:

- `apartment_envelope_rejection_has_zero_io`: 2 physical provisioning writes, expected 0 (0.071875s).
- `apartment_exact_envelope_snapshot_and_arrival`: exactly 2,097,152 full-envelope bytes passed its positive
  assertions, but 2,097,153 bytes still produced a snapshot (2.43125s). The following admission assertion was
  initially short-circuited by TEST_ASSERT; changed that first failure to TEST_FAIL so both paths execute.
- `apartment_exact_envelope_tile_preconsumption`: could not allocate its second real fixture (10.1094s).
- `apartment_allocation_after_release_diagnostic`: first real allocation failed (18.8969s).

Allocator diagnostics distinguished two causes rather than relaxing all validation:

1. `initialize_reserved_level()` publishes exact `/turf/open/space/basic`, `/turf/baseturf_bottom` coordinates.
   The secure policy accepted only normalized `/turf/open/space` with `RESERVED_TURF_TYPE` baseturfs.
   All newly added levels therefore failed in `plan`, despite their complete physics check passing. The fix
   recognizes only this additional exact server-authored type/baseturf pair; all existing physics, immutable
   vacuum identity, ownership, flags, contents, and raw area-index checks remain mandatory.
2. Released cordon coordinates on z7 had `loc=/area/space`, but `/area/misc/cordon` raw index count 1 and
   pending-removal count 1. `change_area()` intentionally queues lazy removals, while the secure allocator
   correctly requires exact absence. Guarded clear now freezes its exact departing area/z identities and
   settles only those entries. Final release additionally verifies exact cordon absence before publication.

`full-matrix-red` compile now selects 238 explicit apartment/core-guard test implementations plus the temporary
allocation diagnostic. This includes restored coverage, queue-compaction behavior, and prepared-envelope API
and stale-basis tests. No result or Task 8 completion claim yet.

`-Mode Compile -Label full-matrix-red`: PID 33924, exit 0, 89.4373s, 0 errors/3 expected warnings,
deleted 0/0/0. `-Mode Runtime -Label full-matrix-red`: PID 48736, exit 20144/tool 1, 1109.4899604s,
deleted 0/0/0, settled free bytes 33,012,551,680. Complete runtime: **69 PASS, 176 FAIL** (245 executed
including inherited focused subtypes). Shutdown completed; this is not a partial prefix. Owner allocated exit,
recursive evacuation, and both legacy physical replacement fixtures passed after the fresh-pool fix.

The first shared-floor contamination appears immediately after
`apartment_district_first_owner_load_establishes_footprint` returns from its unload failure without restoring
`run_loc_floor_bottom_left`. That fixture now allocates a tracked isolated reservation. Later results from this
run cannot establish independent regressions until rerun without contamination. Separately observed RED:
missing prepared-envelope API, stale-basis API, over-cap snapshot/admission, pre-consumption finish budget,
district fresh-pool subtype/area mismatch, and vacant-shell fixtures omitting the required exact load-window.

Prepared-envelope implementation is now in progress: pure full-envelope preparation, detached nested lists,
generation-neutral fingerprint, authority-basis comparison before every write, and verbatim payload commit.
Capture and prospective arrival/finish projections use it. Provisioning is after validation and cached only
after a verified exact-path probe. These changes require GREEN; none is yet reported passing.

## Core-edit minimization gate (binding user feedback)

The anti-grief baseline is `680c0df7596`; `06cfa29d80c` introduced the security work. Comparing the whole
branch to `aphelion` also includes older user-authored district/UI/performance changes, so that broader diff
is not authorization to discard unrelated history. No parent working file was read or copied.

Categories: **A** unavoidable central boundary or the explicitly specified generic contract/test integration;
**B** independent TG fix, separated from this feature; **C** apartment-specific implementation, moved modularly.
Existing tests are retained as behavioral tests, not replaced by source assertions.

| Files / scope | Class | Necessity, alternative, and action |
|---|---|---|
| `code/controllers/subsystem/mapping.dm` | C → A | Moved 800 lines of new packet/normalization/recovery helpers plus worker/queue bodies and state into `apartment_reservation_pool.dm`. Only central worker, queue, recovery, and publication dispatch remains. Ordinary pool recycling must not republish a failed guarded coordinate; moving only apartment callers misses that shared allocator route. |
| `code/modules/mapping/space_management/space_reservation.dm` | C → A | Moved 1,686 lines of new helpers plus guarded release/evacuation bodies and state into `apartment_secure_reservation.dm`. Central Release/reserve/Destroy dispatch remains because every direct release/qdel must retain a failed claim. Existing pool, reentrancy, late callback, exact-area-index, and physical attack tests exercise these routes. |
| `code/game/turfs/change_turf.dm` | C → A | Moved guard type/traversal/clear implementation into `apartment_turf_clear.dm`; ordinary empty body is restored behind one opt-in dispatch. PRE_CHANGE must run before CHANGETURF_SKIP/new turf; deferred callback handoff must execute in the original ChangeTurf chain. Turf guard and callback tests retain actual calls. |
| `code/game/turfs/open/floor.dm`, `light_floor.dm`, `reinforced_floor.dm`, `open/lava.dm`, `open/openspace.dm`, `open/space/space.dm` | A | Existing dynamic ChangeTurf overrides must forward the completion-fence argument; otherwise their post-parent work escapes the guarded transaction. Module reopening cannot replace same-path TG procedures safely. |
| `code/controllers/subsystem/garbage.dm`, `code/__DEFINES/qdel.dm` | A | Exact pre-entry token and post-Destroy decision must bracket the actual qdel/Destroy call. Ordinary PREQDELETED alone cannot distinguish earlier-listener recursion or HARDDEL_NOW returned after Destroy. Generic qdel guard and exact-delete attack tests prove the boundary. Raw del remains source-audited, not engine-blocked. |
| `code/datums/components/_component.dm` | A | Two obsolete third TRUE arguments would become invalid callback values under qdel's explicit third-argument guard contract. Removing only those obsolete arguments is required compatibility, not a separate component refactor. |
| `code/game/atoms_movable.dm` | A/C | Central ordinary/force/abstract/nullspace and anchor boundaries must precede loc/anchored mutation. Source-side PRE_MOVE does not cover force/abstract arrivals; Enter is ordinary-only. Destination containment traversal can be module-owned; call sites and final post-permission rechecks cannot. Movement/barrier tests retain real calls. |
| `code/game/objects/obj_defense.dm` | A | `deconstruct` is SHOULD_NOT_OVERRIDE and spawns salvage before qdel; its existing specific hook must precede handle_deconstruct. Singularity queues movement before qdel and needs its specific protection guard. |
| `code/game/turfs/closed/walls.dm` | A | Specific wall entrypoints consume materials, spawn salvage, or mutate damage/rust/appearance before ChangeTurf. Captured templates contain multiple wall subtypes; replacing them with one module subtype loses template semantics. Existing wall mutation and finish tests exercise actual entrypoints. No generic attack signal added. |
| `code/game/machinery/doors/airlock.dm`, `windowdoor.dm`, `code/game/objects/structures/window.dm` | A | Conversion/rust/color work occurs before deletion and cannot be undone by PREQDELETED. Narrow existing entrypoint guards retained; no generic item/attack signal. |
| `code/game/objects/items/stacks/tiles/tile_types.dm` | A | Existing specific PRE_TILE signal precedes use(1); added direction is required to project exactly the resulting canonical finish before material consumption. |
| `code/__DEFINES/dcs/signals/signals_atom/signals_atom_main.dm`, `signals_atom_movable.dm`, `signals_global.dm`, `signals_object.dm`, `signals_turf.dm`; `code/__DEFINES/traits/declarations.dm`, `turfs.dm` | A | Names/bitfields for the above narrow call contracts and immutable-layout bypass; retained with central hooks. No broad attack event introduced. |
| `code/datums/json_database.dm`, `modular_nova/master_files/code/datums/json_database.dm` | A, explicit spec §207 / Task 2 | Authoritative spec explicitly requires stoppable scheduling, load status, typed verified writes, transactional replacement and narrow I/O hooks in the source-compatible generic base. Authority read cap/retention remain on module subtype. Reverting this as an unrelated fix would contradict the spec. No generic JSON-datum codec expansion added. |
| `code/datums/mood.dm` | B | Independent asynchronous beauty-listener fix introduced in 06cfa; restored to pre-anti-grief content with apply_patch. Historical patch remains recoverable from commit 06cfa; no meaningful apartment coverage removed. |
| `code/modules/admin/verbs/debug.dm`, `code/modules/mapfluff/ruins/spaceruin_code/hilbertshotel.dm` | A | Existing release callers must await successful guarded release instead of qdeling the reservation after refusal. |
| `code/modules/unit_tests/_unit_tests.dm`, `qdel_post_destroy_guard.dm`, `turf_empty_guard.dm`, `~nova/apartment_anti_grief.dm`, `~nova/apartment_task8_cleanup.dm`, `apartment_task8_exact_delete.dm`, `apartment_task8_identity.dm`, `apartment_task8_load_barrier.dm`, `apartment_task8_load_integration.dm`, `apartment_task8_physical.dm`, `apartment_task8_pool.dm`, `apartment_task8_template_serialization.dm`, new `apartment_task9_envelope.dm` | A, test integration | Repository-prescribed test locations and include registry. These are test-only, not TG production logic; preserve mechanism coverage. Temporary diagnostic include/focus DME must be removed before final status. |
| `code/__DEFINES/~nova_defines/condo_apartments.dm`, `tgstation.dme` | A, module integration | Existing Nova definition/include convention. New module files require explicit DME includes; no generator/autoload expansion. |
| `modular_nova/modules/condos/condo_area.dm`, `condo_reservation.dm`, `condo_preview.dm`, `condo_subsystem.dm`; Nova storage/closet master files | A, existing module integration | Actual owner exit, preview release, persistence insertion and existing condo lifecycle integration belong at their current Nova-owned call sites, not in TG. |
| `tools/ci/check_grep.sh`, `check_raw_del.py`, checker tests/fixtures; spec/plan/reports; TGUI ApartmentPanel | A, acceptance/tooling/UI integration | Source-only raw-del enforcement is explicitly required because engine raw del is not interceptable. Existing tests preserved. TESTING debug UI remains scoped; written reports are evidence. |
| Older master tick budget, plumbing initialization, gas-overlay plane, lighting/HUD/map-loader/performance, painting, PDA, config and unrelated modular changes visible against aphelion | B, pre-existing branch history | Predate anti-grief baseline; not modified or discarded by this run. Separating older user-authored branch commits requires root's explicit direction. |

After extraction, the anti-grief diff for mapping is 110 lines, reservation 57 lines, and change_turf 28 lines
(previously approximately 923, 1,966, and 127). Source-level body relocation is not GREEN runtime evidence.
`git diff --check` exited 0 after extraction. No new compile has run before this gate.

`-Mode Compile -Label modular-envelope-green`: PID 51076, exit -1/tool 1, 104.3053722s,
8 errors/3 expected warnings, deleted 0/0/0. Seven errors were the now-independent mood test's references
to removed `current_area`; one subsequent window static-local error is not yet independently reproduced.
Root explicitly directed removal of the independent fix **and** `apartment_mood_area_registration_reconciles_raw_loc`
from this branch, with no patch artifact. The finding is stale/raw-loc asynchronous area beauty registrations;
the prior test checked exact single registration, stale enter/exit rejection, and cleanup. Its source remains
in historical commit 06cfa. No apartment-security assertion was weakened.

`-Mode Compile -Label modular-envelope-green-2`: PID 22064, exit 0, 96.7439936s, deleted 0/0/0,
0 errors/**4** warnings: TESTING, TG0001 reference tracking, disabled world loop checks, and the existing
`plasticflaps.dm:213` unused `bed_mover`. The earlier window-local error did not recur after the mood errors
were removed. Runtime `modular-envelope-green` now tests the 15 selected byte/lifecycle/allocation mechanisms;
the newly written reporting contract is not in that already-compiled binary.

`-Mode Runtime -Label modular-envelope-green`: PID 53176, exit 41056/tool 1, 490.9571622s,
deleted 0/0/0. **Complete 15-test run: 8 PASS / 7 FAIL.** Passing: oversized zero-I/O, stale-basis
zero-I/O, allocated owner exit, both vacant-shell handoffs, exact 2 MiB snapshot/admission (58.7438s),
tile pre-consumption, and three sequential real allocations/releases. Failing: prepared-contract fixture
incorrectly assumed JSON retains unescaped UTF-8; three legacy/unload escrow phases; two district
allocations; first-owner unload. The multibyte fixture now checks actual multibyte input while retaining
the exact encoded-byte assertion. First-owner fixture isolation prevents shared-floor contamination.

`-Mode Compile -Label residual-contract-red`: PID 54640, exit -1/tool 1, 90.4834491s,
deleted 0/0/0, 2 errors/3 warnings. Both errors were escaping in an ignored diagnostic log expression;
no production behavior changed. `-Mode Compile -Label residual-contract-red-2`: PID 38772, exit 0,
97.0307765s, deleted 0/0/0, 0 errors/3 expected warnings. The resulting 18-case runtime includes
actual escrow phase diagnostics, real district allocation, reporter existence/aggregation behavior,
and exact-cap versus cap-plus-one restore preflight. Its result is pending.

`-Mode Runtime -Label residual-contract-red`: PID 60316, exit 55328/tool 1, 587.4028724s,
deleted 0/0/0, settled free bytes 32,872,984,576. **Complete 18-test run: 9 PASS / 9 FAIL.**
Prepared-contract now PASS. New RED is exact: 2,097,153-byte restore returned a plan instead of null;
reporter type did not exist. All prior eight passing mechanisms stayed passing. District diagnostic failed
at `reserved_postcondition_220_60_7`; background real district allocation separately failed at
`pre_cordon_area_indices`. Escrow diagnostic proved the retained snapshot, roots, and finishes/environment
all verified before install. The lifecycle fixture's evacuation override returned TRUE without calling the
production evacuation/seal, so the following sealed-escrow check correctly refused it. Fixture now delegates
to production; idle retry no longer substitutes a noncanonical synthetic fingerprint for its empty graph.

Production district-area correction follows the actual call chain: candidate preflight already accepted
registered district field areas, but pre-cordon, relocation, and final checks hard-coded world.area. Those
phases now derive exact expected areas from the preflighted immutable initial-state plan and check absence
from every other relevant world/cordon/source area; only owned cordon identities move between raw indexes.
No current turf.loc is promoted into expected authority. The separate world-pool postcondition failure is
still being instrumented, not guessed away.

Restore now owns the same detached prepared envelope and rejects its full byte bound before constructors.
The new module reporter has bounded windows/cooldown maps, whitelisted fields, per-reason counts, one
notification per window, five-minute owner/reason suppression and carried counters. Snapshot and restore
rejections are routed through it; additional ownership/authentication routing remains to finish.

`-Mode Compile -Label lifecycle-report-green`: PID 39772, exit -1/tool 1, 94.4388489s,
deleted 0/0/0, 2 errors/4 warnings. Reporter `cooldowns` collided with the inherited datum field;
renamed only its private map to `notification_cooldowns`. The extra warning was existing lattice unused
`underneath`. The next compile is `lifecycle-report-green-2`; no GREEN claim yet.

`-Mode Compile -Label lifecycle-report-green-2`: PID 58296, exit 0, 92.1993251s,
deleted 0/0/0, 0 errors/4 warnings (same expected three plus existing lattice `underneath`).
`-Mode Runtime -Label lifecycle-report-green`: PID 50988, exit 36256/tool 1, 347.1111827s,
deleted 0/0/0. **Complete 19-test run: 13 PASS / 6 FAIL.** The real evacuation fixture repair made
unload phase ordering and all post-physical fault cases PASS. Exact-cap restore / cap-plus-one rejection
PASS. Ordinary populated floor-plus-pen guarded release PASS. Reporting reached its cooldown assertion:
the fixture flushed its first notification at time 2, so five minutes expires at 3002, not 3000; its
expiry input is corrected from 3001 to 3003 without changing the cooldown or carry-forward assertions.

District allocation's remaining exact postcondition diagnostic showed matching type, baseturfs, flags,
air representation and physics, but `/area/space/nearstation` instead of its frozen world-area identity.
`/turf/open/space/ChangeTurf` lines 200-210 performs that deliberate relocation unless the existing
`CHANGETURF_NO_AREA_CHANGE` flag is supplied. Secure allocation now supplies that flag for reserved and
cordon clears. No new TG core edit or area-state relaxation was needed. GREEN is pending.

`-Mode Compile -Label physical-lifecycle-green`: PID 17112, exit -1/tool 1, 101.3358394s,
deleted 0/0/0, 3 errors/3 warnings. New restore-report callback incorrectly used an inherited `PROC_REF`;
changed only the test callback to the explicit base `TYPE_PROC_REF`. `physical-lifecycle-green-2`:
PID 34288, exit 0, 95.5434002s, deleted 0/0/0, 0 errors/3 expected warnings.

`-Mode Runtime -Label physical-lifecycle-green`: PID 51480, exit 1156/tool 1, 0.3283235s,
deleted 0/0/0, empty stdout/stderr and no test-log directory. It executed no tests. Windows maps 1156 to
ERROR_DDE_FAIL, but a process exit code alone does not prove that Win32 failure occurred internally.
No matching Application Error/WER/SideBySide event was found. A separate DreamDaemon PID 58884 running
`fixjps.test.dmb` was identified and left untouched; it subsequently exited independently. An identical retry
then launched normally. A transient BYOND launch interaction is a hypothesis, not an exact attributed cause.

`-Mode Runtime -Label physical-lifecycle-green-retry`: exact DMB/log command line identified PID 10112,
parent 53596. Exit 37968/tool 1, 374.383633s, deleted 0/0/0; settled free bytes 32,542,375,936.
**Complete 20-test run: 17 PASS / 3 FAIL.** New GREEN includes district real padded allocation and complete
failed-load cleanup, five established-generation protocol writes, reporter cooldown/carry-forward, and the
actual oversized-restore reporting route. All prepared-envelope and earlier 13 passing mechanisms remained PASS.

Remaining focused failures (not hidden or weakened):

- `apartment_legacy_idle_unload_failure`: checkpoint retry reaches `physical_preflight_failed`, 2.425s.
  Static follow-up: this fixture constructs a bare real reservation and calls `condo_force_areas`, but never
  captures a layout; `build_apartment_physical_unload_plan` requires an existing valid layout at lines 933-936.
  The existing `make_bounded_unload_container` helper supplies that real geometry/layout. This is an identified
  fixture mismatch still requiring a corrected-fixture runtime, not proof that ordinary idle unload succeeds.
- `apartment_district_load_window_spans_yield_registration_and_retires`: clean block load refused at
  `apartment_task8_cleanup.dm:607`, 3.7875s. Allocation itself is now independently GREEN.
- `apartment_district_first_owner_load_establishes_footprint`: first interior load, ownership-race exclusion,
  exact footprint and old-shell retirement all passed, but real unload reaches `physical_preflight_failed`
  at `apartment_anti_grief.dm:5764`, 1.76875s. Later reload assertions were not executed.
  Follow-up from the already-read source: physical-plan line 974 compares the authoritative registry key to
  `plan.old_template.name`; this fixture binds `trusted-template` to the differently named `First owner
  configured interior`, so that predicate rejects even if earlier checks pass. Line 964 also requires
  `has_saved_contents == TRUE`, which needs review for clean never-edited first-owner content. These are
  specific candidate preflight defects, not an assertion that every earlier guard has already been isolated.

Background preview diagnostics also remain acceptance failures: some reject exact ignored-root traversal
before constructing a release guard; others retain their claim after `unauthorized_qdel_in_protected_graph`
or `unauthorized_qdel_while_active`. No tokenless nested-qdel exception or generic attack signal was added.
Exact offending descendant identities/call chains are not yet attributed. Ordinary floor-plus-pen release
and repeated empty release pass, so weakening the entire guard would not be an evidence-based fix.

Removed the temporary diagnostic include, both production diagnostic macro blocks, ignored diagnostic DM,
and the focused DME. Promoted the real repeated-allocation, populated-release and district-area cases into
permanent `apartment_task8_pool.dm` tests without their logging-only reservation subclasses. No meaningful
mechanism assertions were deleted. Focus-symbol search in apartment sources/tests and DME returned no hits;
`git diff --check` exited 0.

`-Mode Normal -Label final-normal`: PID 44216, exit 0, 93.3338308s, deleted 0/0/0,
DM 516.1687, **0 errors / 0 warnings**. This is the unfocused production configuration after diagnostic removal.
The repository test target is being invoked directly with the existing Bun runtime through the same wrapper:
`bun tools/build/build.ts test`. This avoids `BUILD.cmd`'s extra implicit build target and global bootstrap
selection while preserving the actual repository test target. The exact prescribed four-command BUILD sequence
has not been claimed. At startup, 560 local packages installed and all 25 TGUI tests passed (41 assertions);
the complete DM/runtime target result remains pending.

### Remaining implementation dependencies (not operational-only)

1. Finish the three Task 8 lifecycle cases above and rerun the complete uncontaminated matrix. Attribute each
   preview preflight/qdel failure to the exact object/callback before changing authority. Review cleanup after
   early-return assertions in the first-owner fixture: its isolated turf fixes shared-floor contamination, but
   its manually replaced district definition/building/template registries also require exact restoration.
2. Complete the prepared-envelope contract's typed reason propagation: capture/restore currently return null,
   and admission maps failed projection to a generic malformed result. Migration and construction do not yet
   consume the prepared envelope. Broader internal/nested/multi-tile projection and metadata-only cap tests,
   and stale-basis scheduler retry coverage remain required. The live instance still owns `get_save_vars()`.
3. Implement audited construction family staging/rollback or pre-consumption fail-closed denial. Existing item
   PRE_ATTACK covers only some click paths; UI_ACT is not cancellable. No generic attack signal or guessed
   instance-state serializer was added to bypass these call-chain limitations.
4. Implement durable cross-store owner transactions before migration. `finalize_apartment_purchase` currently
   debits before entitlement publication and compensates with a positive `adjust_money`; positive adjustments
   can pay debt, so this is not an exact refund. Bank account IDs/balances are round-local, so replay must not
   treat a reused numeric account ID in a later round as the same payment principal. District registry writes
   remain queued/unverified, and sale deletion still precedes a durable committed tombstone. No journal/replay
   service or complete payment fault table has been implemented in this run.
5. Implement frozen bounded v1 migration, its separate constructor-safety registry, immutable journal/receipt,
   schema-2 pending/active provenance, receipt-bound runtime predicates, and no-write idempotent replay. All
   input freeze/ACL/native bounded-read requirements remain acceptance gates; no unsafe importer stub was added.
6. Complete reporting routes for whole-record rejection, authentication and authority/district disagreement,
   plus container/district/block/unit/load-generation/schema/recovered-generation context. Existing new reporter
   tests prove bounded same-window counts, notification coalescing/cooldown/carry-forward and redaction only.
7. Complete full rotated shell/finish/nested-graph/environment round trip, all crash/fault tables, and real
   scheduler/owner-exit/deload/shutdown physical-I/O counts. Five writes for one established changed generation
   and zero writes for invalid/stale preparation are proven; the remaining timing scenarios are not.

Static review also identified area-index hardening work: reject malformed non-null inner per-z index/removal
buckets before any area relocation, including buckets where expected occurrence count is zero. Preserve exact
identity reconciliation rather than normalizing arbitrary foreign entries. No speculative repair was applied.

### Unfocused repository target outcome

`-Mode RepositoryTest -Label final-repository-test`: Bun PID 5348 launched DreamDaemon PID 16420 with
`tgstation.test.dmb -close -trusted -verbose -params log-directory=ci`. DM compile: 0 errors/3 warnings
(qdel reference tracking, disabled loop checks, existing `ants.dm:27` unused `ants`), compiler total 1:36.
TGUI: **25 PASS / 0 FAIL**, 41 assertions across five files, 1.425s.

The runtime is **INCOMPLETE**, not a passing full suite: nine completed tests, seven PASS and two FAIL
(`subsystem_init`, `maptest_mapload_space_verification`). The latter had 407 failure assertions, including
space turfs retained in `/area/misc/condo` preview claims. It then entered create-and-destroy (1,700 of 30,598
types in the selected map shard) and reference search for `/obj/structure/fluff/fake_firedoor`; no further
log progress followed the 15:37:43 native-global scan. Its process continued using CPU, so this is not proof
of a deadlock. That test has a 50-minute queue timeout and reference scanning disables tick checks.

The source `RunUnitTests` map filter excludes ordinary DEBUG_MAP_ONLY tests on this selected Runtime Station
configuration without RUNNING_LOCAL_TESTS; this invocation therefore cannot replace the apartment matrix.
After bounding the low-value stalled scan, immediately revalidated both exact process command lines and the
16420 → 5348 parent edge, then stopped **only PID 16420**. Bun exited 1, DM target exit 255 after 538.578s;
wrapper duration 546.7237098s, deleted 0/0/0, settled free bytes 31,514,038,272. No unrelated processes were
stopped, and no partial runtime prefix is counted as suite completion.

`-Mode Lint -Label final-lint`: PID 6876, exit 0, 18.1926846s, deleted 0/0/0. TGUI TypeScript passed;
Biome checked 1,183 files without fixes, with two existing `useImportType` warnings in `belly_button.tsx`
and `character_preferences/nova/belly_preferences.tsx`. This target is frontend lint, not complete CI lint.

`-Mode RepositoryBuild -Label final-repository-build`: PID 41396, exit 0, 172.1550587s, deleted 0/0/0.
The repository target completed frontend/icon/behavior-tree generation and the normal DM build: **0 errors /
0 warnings**, DM stage 89.348s. Python dependency setup warned only that its worktree-local Scripts directory
was not on PATH (f2py/numpy-config/cffi-gen-src); no global PATH change was made.

`-Mode Testing -Label final-testing`: PID 26088, exit 0, 90.9496954s, deleted 0/0/0,
DM 516.1687, **0 errors / 1 expected TESTING warning**. No test focus or temporary diagnostic code remains
in this configuration. This verifies compilation of the TESTING UI/backend guard, not an actual client session.

`-Mode StaticUnit -Label final-raw-del-tests`: Python 3.13.3, PID 27396, exit 0, 15.8464293s,
deleted 0/0/0. `python -B -m unittest tools.ci.tests.test_check_raw_del`: **107 tests PASS** in 15.344s.
These test the actual source-policy parser and malicious fixtures, not apartment runtime behavior.

`-Mode StaticAudit -Label final-raw-del-audit`: Python PID 42796, exit 0, 648.1105333s,
deleted 0/0/0; **Raw del policy passed.** After ten minutes without output a bounded stop was prepared, but
the exact-attribution guard refused because the process had already exited naturally. Nothing was terminated
by that attempted stop. The final wrapper output, not the earlier no-output observation, is the audit result.

## Final Run 1 handoff

- Latest complete focused runtime: **17 PASS / 3 FAIL**, with the exact remaining names and phases above.
- Repository frontend tests, lint/TypeScript, production build, TESTING compile, 107 raw-del behavior tests,
  and the complete raw-del source policy audit passed. The broad map-filtered repository runtime was bounded
  and remains incomplete/failing; no full apartment-suite or live-client success is claimed.
- The core-edit table records module extraction and the explicitly separated independent mood finding.
  All actual focus invocations and temporary instrumentation were removed. The remaining TEST_FOCUS text
  found by the final sensitive-symbol scan is framework definitions/checks and documentation only.
- Sensitive-symbol review covered the trusted turf-change bypass, removed legacy force-unload symbol,
  text2path, construction compatibility names and focus flags. Apartment path decoding remains behind the
  strict persistence policy and whole-record restore preflight; the reporter resolves paths only for redacted
  type labels and never instantiates them. Constructor-safe hostile v1 migration remains unimplemented.
- `git diff --check` exited 0. HEAD is unchanged at `e56c0c82e67894a9271e93c413bd32b223e7af6e`.
  The tracked diff before artifact cleanup comprised 26 modified files; seven new source/test/report files
  were untracked. Large core line removals are module relocation, not tracked-file deletion.
- Required follow-up is the explicit dependency list above: three lifecycle/preview failures, complete
  envelope reason/symmetry coverage, construction, durable owner/payment replay, receipt-bound migration,
  remaining reporting context/routes, full fault/round-trip/I/O matrix, and operational acceptance.

Generated-artifact cleanup is restricted to the exact ignored paths listed by `git clean -ndX`: this run's
data/logs, binaries/resources, test DME, local node_modules, generated TGFont/frontend bundles, tmp, and local
bootstrap/icon-cutter caches. The cleanup preflights that every target is ignored, has no tracked descendants,
and resolves beneath this worktree; it unlinks reparse points without traversing their targets and checks
tracked deletions after each target and after a three-second settling interval. Source and this report remain.

Cleanup command: `.\data\apartment-cleanup.ps1`. Its first all-target preflight exited 1 **before any removal**:
Git's directory-only ignore rule required `tmp/`, not `tmp`. A read-only exact-path check confirmed that rule;
the corrected directory-ignore preflight then passed. The cleanup exited **0**, removed only the listed
agent-generated artifacts (including its own ignored helper/wrapper under data), and settled with **zero
tracked deletions** and both `.worktrees`/worktree directories present. Reparse points were unlinked, never
traversed. Removed artifacts are reproducible by rebuilding/rerunning; raw test logs are no longer retained
on disk, and their command/results evidence is preserved in this report and the tool transcript.

Run 1 is handed off with no attributed build/test/audit process remaining. No further production fixes or
verification were started after the final handoff instruction. Main-plan Task 8/9 checkboxes remain unchecked.
