# Apartment Task 8 focused runtime correction brief

Date: 2026-09-14. Status: DIAGNOSIS COMPLETE; implementation and native GREEN remain pending.

Three independent correction groups explain the actionable source findings: one legacy-fixture precondition defect, one malformed evacuation-batch list, and one unsafe mixed-target wall-torch loop. The latter two are production defects. The four assertion labels, preview retention, pool quarantine and district barrier retention are not seven independently established production defects. Some historical first-false attribution remains unrecorded, as identified below.

> Execution owner: the single Luna worker designated by the orchestration ledger. Use the executing-plans workflow for this one wave; do not spawn workers, commit, or request another design/implementation loop. These explicit scope rules override generic skill delegation/commit suggestions.

**Goal:** Correct the diagnosed focused-runtime boundaries, prove the four existing cases and their ordinary cleanup, then attempt the already-authorized downstream gates in order.

**Architecture:** Preserve the real checkpoint, escrow, movement signals, guarded clear and allocator lifecycles. Repair the fixture's missing legacy context and the two module-owned collection mistakes. Record exact failure seams without adding permissions or weakening evidence retention.

**Tech stack:** BYOND 516.1687 / DM; existing unit-test harness and Windows PowerShell task runner.

**Binding scope:** `docs/superpowers/specs/2026-08-29-apartment-anti-grief-design.md`, especially lifecycle steps 1-9; Task 8 at `docs/superpowers/plans/2026-08-29-apartment-anti-grief.md:458`; audit Appendix A and the latest orchestration continuation. The 289 concrete TESTING paths remain frozen. Task 9, migration, journal, prepared-envelope, construction, deployment and live-client work remain outside this wave.

## Evidence and attribution limits

The authoritative Luna addendum at lines 940-1187 supersedes older launcher/compile stops. DreamMaker completed with integer child exit 0, a fresh DMB, 0 errors and the four accepted warnings. DreamDaemon PID 57332 ran from 16:23:47.9739096Z to 16:30:53.6688418Z, elapsed 425.7362282 seconds, child exit 29360, no timeout. Four selected identities each produced one terminal: 0 PASS / 4 FAIL / 0 unreached. `Shutdown complete` followed by `Test run failed!` is failed teardown/acceptance, not success.

The exact worker transcript is:

```text
C:\Users\Pol\.codex\sessions\2026\09\14\rollout-2026-09-14T12-02-01-01a0a0a7-69ad-7983-bf81-b5f131304176.jsonl
```

Transcript line 957 contains the complete printed runtime log. Removing the console-added CR characters reproduces **6,189 bytes**, SHA256 `958DD5DFD77B239BC93EAA32C4CEAA54F0F6B651F0B7C67D8A2324C2446F0991`, exactly matching the durable addendum. Line 966 preserves the assertion-adjacent DD stacks; line 950 preserves original DD/test log line numbers. Full game/GC bytes were removed at the prior handoff; hashes alone do not reveal an unlogged first predicate or coordinate owner.

Relevant retained hashes:

| Evidence | SHA256 |
|---|---|
| unit_tests.json | `185DC2C26B33D56AEB91131F3ED2A8F3F130EEE65BE18EAEC0A76A957E66E843` |
| tests.log | `01314666800B69F5653EF6E75A7D64BAF129D8C519689F0365720160D2409998` |
| dd.log | `78B00CFF72758E0AE3D1218A38CB4B3F5F187289DE29BD560D38310AA05D7E50` |
| game.log | `3C17D40A1EDD76206CF4C7924DA3575E93366D7A311D0BD4076AB190BFB139AA` |
| qdel.log | `E7AF81672CFD17EAAFC86E91EF150B48B7F66E83B94FE8BAED48A4FF9385EB2E` |

Fresh source hashes still match Luna's accepted-compile sources at lines 771-773:

```text
anti   3AA24BC3D546E1DD4040C955D7DB5F403889C4F22CABDCA7379A07581E9C1BA6
secure A1C662C659FB89F9AC450A2F0E7D6D2123BAFDD0E851F081246517096A11A93B
clear  B73191F9C16958E4319072B3C970D08DAC487F5AB0E875EE79FD2726BB501D48
auto   3CB7C47BA29E8FBA397C46FE69C7AE8AFC08869DA437F7927E3A5706591D7413
```

Source abbreviations throughout this brief:

| Name | Exact path |
|---|---|
| anti | `code/modules/unit_tests/~nova/apartment_anti_grief.dm` |
| secure | `modular_nova/modules/condo_apartments/code/apartment_secure_reservation.dm` |
| clear | `modular_nova/modules/condo_apartments/code/apartment_turf_clear.dm` |
| auto | `modular_nova/modules/condo_apartments/code/apartment_autosave.dm` |
| cap | `modular_nova/modules/condo_apartments/code/apartment_container_cap.dm` |
| save | `modular_nova/modules/condo_apartments/code/apartment_save_load.dm` |
| pool | `modular_nova/modules/condo_apartments/code/apartment_reservation_pool.dm` |

## Diagnostic-to-root mapping

| Observed diagnostic | Root/disposition | Evidence boundary |
|---|---|---|
| `apartment_unload_transaction_order`, anti:3421: stable legacy transaction did not complete | G1: incomplete legacy fixture context; first legacy iteration prevents later branches from running | The assertion does not print `failure_reason` or `observed_phases`. Its exact historical false predicate is not recoverable. Do not label it a demonstrated physical ordering defect. |
| `apartment_unload_transaction_preflight_failure`, anti:3450: `content_escrow_failed` instead of `physical_preflight_failed` | G1: same first legacy fixture; expected preflight seam not proved reached | `prepare()` also assigns ESCROW before checkpoint when denied-content ejection fails (auto:2563-2566). ESCROW can also arise in checkpoint retention or installation; the label alone does not prove a canonical mismatch. |
| `apartment_unload_transaction_post_physical_failures`, anti:3486: `content_escrow_failed` instead of `runtime_detach_failed` | G1: same first legacy fixture; later runtime-detach/metadata and district subscenarios unreached | No proof that physical apply happened. Preserve the injected seam and correct setup; do not change its expected reason to ESCROW. |
| `apartment_escrow_nested_living_evacuation_boundary`, anti:7363 | G2: `move_plans += frozen_plan` flattens an associative record, so batch validation refuses before moving any occupant | secure:2019 appends keys into the outer list; secure:2040-2043 immediately rejects a non-list entry. secure:266-269 returns before `occupant.forceMove()` at 275. The assertion wording is not evidence that the persistent parent actually moved. |
| Undefined `/obj/structure/decorative/var/mounted_torch`; undefined district `front_door/var/mounted_torch` | G3: both typed torch loops use `as anything` over a heterogeneous deletion list | DD stack directly names clear:325, called by cap:600. A typed local does not filter when `as anything` suppresses filtering. This is neither a missing torch field on doors nor a decorative destructor defect. |
| Thirty preview claim-retention messages, including Mountainside | G3 supplies a shared release blocker, directly shown for Fortune Teller; other individual first refusals remain independently checked | Runtime lines 7-36 precede/interleave tests during ordinary condo preview initialization. DD explicitly traces Fortune Teller `(56,66,7)` through `photograph_interior -> Release -> normalize -> empty -> prepare_wall_torches`. Earlier historical Mountainside/Dragon's Lair causes are not retroactively proved by this run. |
| Structural plating `(235,21,7)` quarantined at 16:28:34.097Z: `guarded empty refused the coordinate` | Correlated cleanup cascade; no new pool ownership defect established | That exact string is emitted by pool packet normalization (pool:419-430), not by the direct secure-release primitive. Its timing follows nested test failure by about two seconds. Fixture fallback calls this path at anti:2438; the original coordinate owner/guard predicate was not logged, so fixture attribution remains an inference. |
| District `middle` quarantine and unresolved living-arrival barrier at 16:28:54.879/.882Z, reason `claim_transition_stale`, violation `release_prepare_wall_torch_invalid` | G3 district bootstrap cleanup cascade; retain the claim on failed preparation | DD traces `run_block_preload -> unload_block_instance -> unload_district_block_set -> apply_district_block_physical_unload -> empty -> prepare_wall_torches` on front door `(38,31,8)`. This is not the nested fixture's escrow barrier or evidence of a new arrival-permission defect. |

## G1. Restore valid legacy fixture preconditions and expose the first false seam

Classification: fixture defect. Repair `anti` only; do not relax production checkpoint/escrow verification.

The current fixtures already use `/datum/apartment_save_state`, so the older diagnosis of universally synthetic snapshots is stale for these three cases. They still seed an initial empty authenticated generation, but real `checkpoint_apartment()` is supposed to replace/verify it against the actual governed floor. A synthetic initial generation alone is not proof of this failure.

The legacy branch of `make_live_escrow_slot()` at anti:2686-2696 allocates a real 1x1 reservation, calls `condo_force_areas()`, and captures its floor. `condo_force_areas()` (`modular_nova/modules/condos/condo_custom_maps.dm:22-27`) only creates/moves turfs into a fresh area; it never sets that area's `reservation`, owner key or slot. The helper also allocates a template but never assigns `legacy_reservation.condo_template`.

Before checkpoint, auto:2491-2512 always asks a condo area to eject denied content. `resolve_apartment_exterior_turf()` (cap:1344-1357) finds no exterior floor around an isolated 1x1 claim surrounded by reservation space. Its fallback `find_safe_turf()` samples station-trait levels; the selected `_maps/map_files/debug/runtimestation_minimal.dmm` contains only space. Test/safe reservation floors are not made station levels by their allocation. The area's final fallback (`condo_area.dm:229-235`) also fails when `reservation` and `owning_slot` were never bound. Even an empty area then returns FALSE before inspecting objects. This is a concrete missing fixture precondition, with a source-predicted early ESCROW failure matching the two typed messages. Exact values from that historical call were not logged; obtain them before claiming unique runtime attribution.

Production load binds the real area/container; existing `apartment_owner_exit_allocated_reservation` at anti:3020-3027 explicitly supplies that same linkage. Follow that precedent. Do not change `find_safe_turf`, expand station levels, make all ejection failures succeed, or weaken authenticated retention.

- [ ] In the existing `/datum/apartment_unload_transaction/apartment_lifecycle_test` fixture, record the Boolean results of `eject_denied_contents_before_checkpoint`, `checkpoint_apartment`, and `install_content_escrow`. Keep the current phase labels unchanged. Use ordinary parent calls, without an override that manufactures success. Include these values, checkpoint failure reason, `failure_reason`, and `observed_phases.Join(",")` in the three existing failing assertions. A small observer override has this exact shape:

```dm
/datum/apartment_unload_transaction/apartment_lifecycle_test/eject_denied_contents_before_checkpoint()
	. = ..()
	observed_ejection_result = .

/datum/apartment_unload_transaction/apartment_lifecycle_test/install_content_escrow(datum/apartment_snapshot/snapshot, require_authenticated)
	. = ..(snapshot, require_authenticated)
	observed_escrow_install_result = .
```

Declare those two result vars and `observed_checkpoint_result` on the existing fixture; in its existing checkpoint override retain the phase append, assign `. = ..(retained_snapshot_out)`, then record `observed_checkpoint_result = .`. Leave uncalled results null, so “not reached” is distinguishable from FALSE. Record the original area's reservation/owning-slot equality and resolved exterior availability in the test diagnostic, without logging saved content.

- [ ] Obtain one instrumented RED to settle G1's first predicate before applying its fixture change. This is the bounded diagnostic run for the known failures, not permission for successive speculative fixes. If the observed failure is checkpoint retention/escrow installation rather than the predicted ejection precondition, preserve its exact values and stop this correction at that newly identified seam. Do not change verifier policy to force progress.
- [ ] In `make_live_escrow_slot`, assign the already-created exact template to the legacy reservation. After real state creation and successful layout capture, obtain the legacy area through `get_apartment_bottom_left(container)` and set its `reservation`, `owner_ckey`, and `owner_slot_index` from the exact container/state. Do not assign a legacy reservation into `owning_slot`:

```dm
// Within the legacy construction branch, after obtaining the reservation:
legacy_reservation.condo_template = template

// After state/layout initialization, only for the legacy branch:
if(istype(container, /datum/turf_reservation/condo))
	var/area/misc/condo/unit_area = get_area(SSapartments.get_apartment_bottom_left(container))
	if(!istype(unit_area))
		return null
	unit_area.reservation = container
	unit_area.owner_ckey = state.owner_ckey
	unit_area.owner_slot_index = state.owner_slot_index
```

- [ ] Assert the exact area/reservation/owner/template/bounds relationships in the existing legacy fixture branches. For these empty-content phase fixtures, prove `unit_area.eject_blacklisted_items(null) == TRUE` as the fallback precondition after linkage; it inspects no denied objects. This is not a claim that the interior is a safe evacuation destination. Any living occupant continues to require a distinct verified remembered exterior through the existing helper and production safety predicate.
- [ ] Preserve both concrete container kinds and every preflight/detach/metadata subscenario. Track each transaction immediately, as the current code now does. Attach real container trackers before measured transactions if the fixture contains persistent objects; use the existing `prepare_live_escrow_transaction()` convention, not a fabricated lease.
- [ ] Keep genuine canonical baselines. A clean-zero-write subscenario establishes one real checkpoint before resetting counters (anti:3924-3942); a dirty-content measurement mutates admitted content and marks it dirty. Do not globally replace `seed_unload_io_state()` or repair the untouched older synthetic success fixtures in this focused wave.

Expected result: ejection, real checkpoint, retention and escrow configuration succeed before the selected phase fault. Order reaches `checkpoint, physical preflight, evacuation, physical apply, runtime detach, metadata commit`; preflight fault stops after the first two; detach/metadata faults retain their original typed reasons and quarantine expectations. These phase fixtures instrument physical methods; their success is not a substitute for the frozen real physical-unload cases.

## G2. Preserve the batch's list-of-plan-records shape

Classification: confirmed production defect in `secure`; it affects every nonempty evacuation batch, including ordinary nested success and rollback callers. An empty batch contains no flattened plan keys and can pass, explaining why empty fixture/preview paths need separate analysis.

- [ ] Change secure:2019 only at this collection boundary:

```dm
// One immutable associative record per outer-list element.
move_plans += list(frozen_plan)
```

The caller already builds this shape at secure:245-252; `expected_events += list(event)` at 2315 and ordinary test `Fail()`'s `list(list(reason, file, line))` use the same record-container pattern. Do not remove `islist(plan)`, replace record validation with a permissive loop, or drop batch/plan nonces.

- [ ] Within `apartment_escrow_nested_living_evacuation_boundary` or `apartment_recursive_verified_evacuation`, add a bounded assertion that a constructed batch has one list record per input plan, exact occupant/ancestor members, and a working `plan_for(root)` lookup. Mutating the caller's plan/chain lists must not mutate the copied batch. Dispose that test-owned batch before exercising the real operation.
- [ ] Keep the real movement assertions: ordinary success moves the mob to its remembered turf, leaves the furnishing on the original turf and consumes the return key only on whole-batch success. Preserve both `guarded_force_move` and `direct_loc` ancestor-control branches, which the current RED never reached. Assert exact original parents, preserved return keys on abort, no living deletion, and a null `SSapartments.evacuation_abort_operation` after every terminal path.
- [ ] Exercise existing receipt stages through real movement: source pre-unconditional signal; initial/final destination checks; only the actual immediate-loc abstract-arrival event; outer-to-inner restoration. Keep leased trackers and overlapping barriers registered. Existing `atoms_movable.dm` hooks are sufficient; no core movement change is authorized.

Invariants retained: exact original batch/plan identities; same synchronous operation; expiry and source-entry consumption; escrow/lease/authority/phase checks; caller-supplied barriers only; no extra living identities; ordered per-listener stages; no generic EVACUATING admission. The one-line record fix does not prove every adversarial receipt branch. Reentrant, sleeping, late-living, shared-ancestor, multi-tile and district-union cases remain independently tested within the frozen suite. If they expose another actual defect, stop with its receipt/stage evidence rather than widening listeners.

## G3. Filter the two wall-torch passes before accessing subtype fields

Classification: directly runtime-proven production defect in `clear`.

`empty_apartment_guarded()` builds a mixed deepest-first movable target list (clear:81-108). `prepare_turf()` validates it and invokes torch preparation on that whole list (cap:585-602). Both loops at clear:328 and 336 declare a wall-torch local but say `as anything`, so an ordinary decorative object or front door reaches `torch.mounted_torch`. The runtime interrupts the helper, the caller does not receive TRUE, and the existing barrier records `release_prepare_wall_torch_invalid`. Retaining an incompletely cleared claim is the correct consequence.

- [ ] Use normal subtype-filtering loops for **both** passes; keep the validation pass before any mutation:

```dm
for(var/obj/structure/wall_torch/torch in deletion_targets)
```

Do not add `mounted_torch` to `/obj`, use `vars` reflection, catch-and-ignore this runtime, skip preparation, or substitute a blanket object whitelist. Existing filtered loops such as save:507 intentionally exclude sibling types; adjacent helper inventory code uses `istype(owner, exact_family)` before assigning subtype locals.

- [ ] Preserve the existing lazy TRUE sentinel and actual-child validation. Only the exact doomed wall-torch target can have its lazy sentinel cleared or its exact child QDELETING subscription retired. Validate child identity, `loc == torch`, and membership in `target_lookup`; keep ordinary gameplay `wall_torch.Destroy -> drop_torch` unchanged. A shared particle holder or reflected neighbor is not an owned torch child.
- [ ] Refine existing `apartment_release_preserves_mount_until_exact_delete`/mapped-helper case bodies to use a mixed target set containing a decorative object, a district door, an actual torch, and its real mounted child, plus a lazy-sentinel torch subscenario. The same fixture must also reach a pass containing no torches. Verify no non-torch field access/runtime, no late spawned/dropped torch during guarded deletion, each target's exact token, and an ordinary unguarded mount that still drops its torch. Keep hostile sibling/invalid-child refusal controls. Add no concrete test type.
- [ ] Verify ordinary preview initialization and district `run_block_preload` cleanup while running the focused gate. A preview message is an acceptance failure even if four assertions pass. Capture each retained claim's actual guard `violation_reason`, coordinate and prepared state before cleanup; do not substitute the wrapper's `preview_release` summary for the first predicate.

Expected disappearance: the two named undefined-variable stacks and the associated `release_prepare_wall_torch_invalid` bootstrap retention. Preview claims whose only failure is this helper can now release. All nine real-preview tests, especially Mountainside/Dragon's Lair, still must prove their exact claims release. Reflection/cross-coordinate/shared-pool, closet and failed-loader cases remain separate acceptance requirements; this type-filter fix does not establish their GREEN.

## Cleanup consequences and boundaries

The nested failure is before the move. Its fixture still owns a live mob under a furnishing when `Run()` returns. Current `apartment_lifecycle.Destroy()` does execute independently of failed assertions (anti:2449), resolves tracked transactions/escrows first, then detaches slot layouts and disposes reservation claims before the inherited tracked-atom cleanup. `dispose_tracked_reservation()` first tries real guarded release; on failure its already-existing exact test fallback calls `normalize_reservation_turf()` (anti:2438), which awaits the ordinary pool packet. G2 can prevent the preceding living evacuation; G3 can prevent nonempty guarded clear. This provides a causal route to the observed pool quarantine without asserting an unrecorded coordinate identity.

Keep this fallback and strong production recovery evidence unchanged. Do not force-delete living, erase `quarantined_reservation_turfs`, drop retained target references, skip test Destroy, disable GC/reference search, or manufacture an UNUSED coordinate. Capture the exact claim/packet/guard identity and its first failure if plating quarantine remains. A fresh failure with a different predicate is a new stop boundary, not permission for a broad pool/turf patch.

The unresolved barrier message at 16:28:54.882Z names district `middle` and torch preparation; it belongs to the real bootstrap block-unload path, independent of the four fixture assertions. There is no basis to repair rollback arrival permission or claim compare-and-swap logic from that message. `claim_transition_stale` is the enclosing failure disposition, while the retained guard supplies the concrete preparation refusal.

Unrelated initialization timing, DIRTY VAR diagnostics and aggregate qdel statistics do not establish additional apartment root causes. Native shutdown happened normally; there is no new launcher, timeout, or hard-reference-search stall in this focused run. Any newly reproduced cleanup runtime remains reportable even when outside the three groups; do not silently baseline it.

## One-wave verification and stop rules

- [ ] Snapshot branch/HEAD/status and source hashes in this worktree. Preserve all inherited changes, Task 9 files and `tgstation.rsc.lk`. The allowed source-edit set is `anti`, `secure`, and `clear`; existing frozen helper/preview case bodies may be refined in their owning Task 8 test files only for the stated controls. No source/runner file was edited by this diagnosis.
- [ ] Run the single instrumented RED described above before applying the fixture change. Preserve exact values. Apply the three source-driven corrections as one batch only after its predicted first predicate is confirmed. Do not iterate speculative alternatives after another real failure.
- [ ] Recreate a uniquely named task-local runner and root-local focus DME, using the already-proved early retained-process-handle/0-and-7-and-timeout controls from the focused-gate diagnostic. Do not resurrect the null-exit runner. Run native/compiler/bootstrap work through approved `exec_command`, `shell=cmd.exe`, `login=false`, exact cwd below; PowerShell execution inside the sandbox previously failed independently of source.

```text
cwd=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
```

Root-local `task8-runtime-correction-focus.dme`:

```dm
#define FORCE_MAP "runtimestation_minimal"
#include "tgstation.dme"
TEST_FOCUS(/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_order)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_preflight_failure)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_post_physical_failures)
```

Execute the following native commands through the hidden bounded runner, sequentially. Compile bound 900 seconds; focused runtime bound 1800 seconds. Never invoke DreamDaemon on a stale/nonaccepted DMB.

For the initial instrumented RED, use the identical four selections with the separate basename/log label `task8-runtime-correction-red`, substituting that name in both commands. Retain its result before compiling the corrected `focus` basename; do not overwrite RED evidence. The known four failures and G3 bootstrap stacks are expected at that diagnostic boundary. A different first predicate ends this wave.

```bat
C:\PROGRA~2\BYOND\bin\dm.exe -full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme
C:\PROGRA~2\BYOND\bin\dreamdaemon.exe task8-runtime-correction-focus.dmb -close -trusted -verbose -params log-directory=task8-runtime-correction-focus
```

Require absent/fresh unique DME/DMB/RSC/lock/output destinations, known integer child exit 0, 0 compiler errors, fresh nonempty DMB and independent hash. Accepted focused warnings remain exactly TESTING, TG0001 reference tracking, loop checks, plus zero or one whole normalized `code/game/objects/effects/decals/cleanable/ants.dm:27:warning (unused_var): ants: variable defined but not used`. Rehash unchanged ants as `C2822E8B300A2193E06F23F2033A68A3D6C01DDF32A4807D233752432BF4748B`; total warning count must equal the accepted set (3 or 4). No broad warning suppression or ants edit.

The focused runtime requires exact set equality, four unique terminals, 4 PASS / 0 FAIL / 0 unreached, successful child status and ordinary clean teardown. Preserve preview bootstrap, district scheduling and reference tracking. Save `unit_tests.json`, tests/runtime/DD/game/qdel logs, exact first-false diagnostics and before/after owned-claim/escrow/barrier/pool state before artifact cleanup. Do not treat a corrected assertion prefix as proof that later subscenarios ran.

- [ ] Only after that focused gate passes, generate `task8-runtime-correction-full289.dme` from audit Appendix A (289 unique paths, exact equality), same map/include/defines. Substitute its basename in the two native commands; compile/runtime bounds 900/3600 seconds. Every path must terminate exactly once, zero failures, ordinary cleanup complete. Changed helper/preview controls run here; accumulated shards or four focused terminals are not full-suite proof.
- [ ] Then run separate `task8-runtime-correction-normal-debug.dme`, same map/include but only `TEST_FOCUS(/datum/unit_test/apartment_debug_unload_normal_build)`. Compile with `-full_paths -DCBT -DCIBUILDING`, without TESTING/CITESTING, matching runtime basename/log label; bounds 900/1800. Require actual forged-action rejection and clean teardown. Expected compiler warnings omit TESTING (two plus the same optional exact ants warning). This is not case 290.
- [ ] Then use the established pinned bootstrap: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\bootstrap\javascript_.ps1 Download-Bun`, followed by `tools\bootstrap\.cache\bun-v1.3.5-x64\bun.exe --version` requiring 1.3.5 and exit 0. Follow the build-diagnostic's task-local Python setup/checksum policy. Run each literal gate separately, preserving its actual target/status:

```bat
BUILD.cmd dm
BUILD.cmd dm -DTESTING
BUILD.cmd test
BUILD.cmd lint
python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py
python -B tools/ci/check_raw_del.py
git diff --check
```

Build bounds are 1800 seconds, except test 3600. `BUILD.cmd test` owns cleanup of `data/logs/ci`; first establish that no user evidence occupies that exact target. Direct DreamMaker or narrower frontend commands do not replace literal BUILD gates.

Stop progression on any new/unexpected compiler diagnostic, unknown/nonzero child status, stale/missing DMB, picker, ownership/stream completion failure, timeout, assertion, production runtime, or unresolved cleanup failure. On a genuine new failure preserve the exact last case/seam/target/call chain, PASS/FAIL/unreached counts and owned-process evidence; do not begin another source-fix loop. The instrumented RED permits only the expected known failure set and its failed runtime exit; it exists solely to close the already-known G1 attribution gap.

Before handoff, run the 107 raw-delete unit tests, whole-source policy checker, `git diff --check`, and source focus/probe scans even if downstream native gates stopped, where execution is available. No partial inventory or disabled cleanup/reference tracking. Stop only exact revalidated owned processes, deepest child first, await streams, preserve results/hashes, then remove only newly created authenticated task artifacts. Never remove broad `data`, `tmp`, this worktree, or existing user evidence. Leave source/report changes uncommitted. Task 8 stays incomplete until every required gate passes.

## Diagnostic verification performed

This worker read current source and the required durable reports, verified branch `apartments`, found no worktree-local `AGENTS.md` in the hidden-inclusive scan, rehashed the three compile-input sources, and authenticated the recovered runtime bytes against the addendum. Audit Appendix A still contains 289 unique concrete paths, excluding normal-debug and Task 9. The systematic-debugging skill guided causal separation; writing-plans structured the one-wave handoff. Verification-before-completion limits completion to this report, not a production fix. No compile, native runtime, source/test/runner change, new worktree, parent-checkout edit, commit, push, merge, reset or discard was performed.

`git diff --check` exited 0. Final status adds only this report relative to the initial status; inherited modified/untracked paths remain. The report was reread, has no trailing whitespace and has balanced code fences. Final hashes of anti/secure/clear/auto are unchanged from the values above. No raw-delete test suite or build was rerun for this read-only source diagnosis.
