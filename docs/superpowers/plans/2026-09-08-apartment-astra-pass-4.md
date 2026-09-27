# Apartment anti-grief pass 4 — final authorized Astra run

Final authorized run completed with residuals. Deployment readiness is not claimed. Work is restricted to
`.worktrees/apartments-astra`, branch `apartments`, baseline `e56c0c82e678`.
The pass-3 diff is preserved. No subagents, commit, push, merge, or parent working-file access.

## Initial gate and priorities

Read the authoritative spec, complete implementation plan, and completed pass-3 report.
Systematic debugging and strict TDD apply. The three exact prior focused failures are the initial RED evidence;
new diagnostics must identify the failed predicate before any production change.

Current process inspection found no attributed worktree build/test process and no DreamDaemon/DM process.
Unrelated Codex workers and a tgui-core Storybook tree remain untouched. `.worktrees` and this root are ordinary
directories, branch is apartments, and tracked deletion count is zero. The pass-3 runtime-tmp deletion cause
is avoided by the current placement. The sequential wrapper is recreated outside tmp: one command, exact
process-tree wait, deletion checks before/immediately/after three seconds, no automatic restoration.

## Requirement matrix

| Boundary | Final evidence |
|---|---|
| Three lifecycle failures / preview claim retention | All three GREEN in complete 18-case run. Mounted release and exact primary overlap capture GREEN. Other preview callback dependencies remain fail-closed; see residuals. |
| Malformed area-index/removal buckets before relocation | Four direct malformed-boundary regressions GREEN; scalar buckets do not authorize absence or relocation. |
| Prepared envelope reason/report symmetry | Exact oversized snapshot-to-placement reason GREEN. Full restore/report routing remains incomplete. |
| Controlled construction rollback or fail-closed denial | Three audited producer families denied before consumption/construction, with post-delay revalidation. Real inside/outside controls GREEN in complete 23-case run. Other families and rollback remain incomplete. |
| Durable ownership/payment/sale/reassignment replay | NOT IMPLEMENTED. Deployment blocker; no unsafe account-ID/debt-compensation replay stub added. |
| Frozen v1 migration / safe constructors / receipt activation | NOT IMPLEMENTED. Ordinary loading still does not trust legacy content as authority. |
| Reduced core diff and complete focused regression | Root-proc ownership moves compile; complete 23-case regression GREEN. No complete Task 8/9 suite claim. |
| Deployment ACLs / native bounded read / fsync / live clients | Not proven |

## Commands and results

Results will be recorded as commands complete. Main-plan Task 8/9 boxes remain unchecked.

- `data/apartment-safe-verify.ps1 -Mode Compile -Label pass4-lifecycle-red`: PID 22684, exit 0,
  199.3848729s, DM 516.1687, 0 errors/3 expected TESTING/reference-tracking/loop-check warnings;
  deletion counts 0/0/0. Free bytes 32,193,449,984 before, 32,160,301,056 settled.
- `-Mode Runtime -Label pass4-lifecycle-red`: exact PID 7896, parent 41800, isolated DMB/log path.
  This label reused the compile stdout file; compiler evidence is preserved above. Completed result below.

Identified fixture repair: `apartment_legacy_idle_unload_failure` never captured any layout on its bare
reservation, while physical preflight necessarily requires valid structural-floor and shell ownership.
It now uses the existing real `make_bounded_unload_container` helper. Its exit-failure/retry assertions are
unchanged; GREEN is required. Two new malformed-area tests separately exercise zero-occurrence validation
and the exact real guarded-clear call before area relocation. Production hardening waits for their RED.

The original three-case RED runtime completed: PID 7896, exit 30768/tool 1, 639.9418855s, **0 PASS / 3 FAIL**,
shutdown complete, deleted 0/0/0. It used default MetaStation. A subsequent temporary FORCE_MAP attempt did not
change the observed MetaStation test label/startup and was removed; no Runtime Station execution claim. Exact failures: legacy idle 1.79844s,
district load-window 3.65937s, first-owner footprint 1.94609s. District logging localizes the second failure to
`block load window could not retire before publication`, after successful registration.

First-owner production root cause: physical preflight compared the authoritative registry key `trusted-template`
with mutable template display name `First owner configured interior`. Existing entry/load paths instead require
the registry lookup to equal the exact template datum. The unload predicate now uses that same exact identity;
the content-presence/generation/owner/district checks remain unchanged.

Core reduction continued without changing behavior: the recovery wipe body moved to the existing module-owned
reservation-pool file, leaving the central private dispatch; the evacuation global proc is now declared directly
in the module rather than forwarding through TG. Restored lost paired edit marker and unrelated blank lines.

`-Mode Compile -Label pass4-boundary-red-compile`: PID 60116, exit 0, 92.1756363s, 0 errors/3 expected warnings,
deleted 0/0/0; free bytes 32,082,890,752 before and 32,083,689,472 settled. Includes six focused tests and bounded
qdel/ignored-graph diagnostics. Actual runtime output confirms the retirement trace was included as well.

`-Mode Runtime -Label pass4-boundary-red`: PID 53156, exit 32016/tool 1, 344.4947938s,
deleted 0/0/0, settled free 32,048,500,736. Complete **1 PASS / 5 FAIL**. Legacy idle fixture PASS;
district window/first-owner remain FAIL; both malformed-bucket tests and exact-envelope reason test fail for
their intended assertions. Projection returned `malformed` instead of prepared-envelope oversized reason `3`.

District-window root cause is now observed, not inferred: the retirement trace returns `QDELETED` values 350/352.
That macro returns a destruction timestamp, whereas district callers require exact TRUE. Both success/failure
window-retirement helpers now normalize with `!!QDELETED`. No deletion authority was broadened. A direct
boolean-return regression accompanies the existing full registration/yield/retirement test.

Actual preview stack traces attribute two retained-claim families: multi-tile painting/shuttle-engine/airlock
overlap enumeration (`child.loc` differs from the neighboring turf); and atom_mounted.on_turf_changing ->
drop_wallmount -> light/status-display/light-switch/telescreen.deconstruct -> collateral qdel during wall
ChangeTurf. Separate real overlap and wall-mount regression fixtures are added before any change to these paths.

Malformed inner area/removal buckets now reject via a module-owned shared predicate, including expected-zero
verification and departing-area preflight before guarded relocation. Snapshot capture carries its exact typed
failure out to placement; legacy null-return callers remain compatible. These production changes await GREEN.

Compiler isolation: `pass4-producers-red-compile` PID 31968 exit -1, 89.465109s and identical-source retry
`pass4-producers-red-recompile` PID 27076 exit -1, 91.5489667s both report unchanged plasticflaps.dm:57
`loc_connections: invalid variable` despite its declaration at line 54. Both 1 error/3 warnings, deleted 0/0/0.
Excluding only the newly added construction test include/foci gives `pass4-compiler-isolation` PID 47976,
exit 0, 90.8051974s, 0 errors/3 warnings, deleted 0/0/0. Thus the trigger is confined to the new fixture
definitions, not an unexplained environmental failure. The include is restored; a fixture-global symbol rename
was considered but not compiled independently. Instead the fixture now reuses `GLOB.current_test` and stores
observations on that exact test datum, removing the new global registry entirely. No plastic-flap production change.

`-Mode Runtime -Label pass4-boundary-green`: exact PID 19896/parent 51944, exit 33984/tool 1,
403.4646827s, deleted 0/0/0. Complete **7 PASS / 1 FAIL**. District load-window lifecycle, canonical boolean
retirement, both malformed tests, and prepared-envelope placement reason are GREEN. First-owner progresses from
`physical_preflight_failed` to `physical_apply_failed`; its old template-key predicate is now passed.
Legacy idle and released-footprint tests each emit `get_apartment_turfs: list index out of bounds` despite test
runner PASS, so those are explicitly not clean GREEN evidence. The new fixture catches the runtime before asserting.

`-Mode Compile -Label pass4-producer-preview-red`: PID 20076, exit 0, 98.3486083s, deleted 0/0/0,
0 errors/6 warnings: three expected, two newly introduced unused catch variables, existing mawed_crucible spawned_pot.
All construction definitions are restored/included and use the existing current-test owner. The compiler trigger
is isolated to the new global-registry fixture variant; no claim is made about the compiler's internal defect.

`-Mode Runtime -Label pass4-producer-preview-red`: exact PID 41060/parent 28212, exit 33008/tool 1,
423.285108s, deleted 0/0/0. Complete **6 PASS / 10 FAIL**. Expected new REDs: actual stack construction
consumes/creates inside ownership; actual RCD reaches delay/resource/result; flatpack reaches do_after; wall clear
triggers collateral mounted-root qdel; multi-tile capture rejects legitimate overlap; released empty corner list
throws (now caught and asserted); ordinary pool relocates malformed source; cordon corrupts malformed destination;
escrow rejects valid physical/metadata/cleanup phase membership. First-owner remains the tenth failure.

Minimal fixes following those REDs: parenthesize `expected_phase in list(...)` in the compound escrow predicate;
length-check retired corner lists; reject malformed source/destination buckets in ordinary/cordon preparation;
initialize only authenticated null lazy buckets; inherit mounts through guarded wall ChangeTurf; accept multi-tile
overlap only when its exact primary belongs to the frozen footprint and seal descendants only at that primary.
No qdel/move/turf authority expansion is introduced. Adversarial foreign-primary overlap still rejects.

Unsupported stack/RCD families now deny through module-owned overrides of their existing proc definitions,
before construction/delay and again through existing post-delay building_checks/can_place calls. Flatpack tool
dispatch is an inherited override without a post-delay signal, so its only new TG edit is a paired pre/post-delay
module-helper call. Exact source/material/board preservation and ordinary exterior controls are behavioral tests.
This is bounded fail-closed denial for three audited families, not a construction rollback implementation.

Core minimization further moves three wall-owned proc preflights and mapping recovery-state transfer into the
apartment module. Remaining conversion/deconstruction hooks gain paired APHELION markers. The pre-existing
interaction JSON traversal fix and .codex/config history are explicitly outside scope and untouched (root confirmed).
HEAD was observed advancing externally to ba753dfefcca during this run; this agent made no Git metadata mutation.

`-Mode Compile -Label pass4-full-fix-green-compile`: PID 20148/parent 47956, exit 0, 98.4349524s,
deleted 0/0/0, 0 errors/4 warnings: expected three plus existing mawed_crucible spawned_pot. Modular proc
overrides compile successfully; both new unused catch-variable warnings are removed. Eighteen-case runtime pending.

`-Mode Runtime -Label pass4-full-fix-green`: wrapper-owned PID 25932, exit 30416/tool 1,
452.2678831s, deleted 0/0/0, settled free 28,149,915,648. Complete **16 PASS / 2 FAIL**; no DM/DD process remained
at completion. All three original lifecycle tests, malformed boundaries, exact reason, mounted release, overlap
capture, retired footprint, escrow phase, and shell/layout security PASS. RCD and flatpack exterior controls FAIL.
The full runtime is not clean: preview dependency diagnostics and pre-existing decorative burning-component errors
are present. Temporary bounded APARTMENT_PASS4_TRACE instrumentation has since been removed from all source.

Exterior fixture root causes: the unit-test default `/turf/open/indestructible` has no floor `rcd_vals()` path;
the construction fixture now requests `normal_floor_required = TRUE`. The dummy machine board left
`req_components` null, making `machine/apply_default_parts()` return before the base board transfer. It now uses
an empty real component list, so the production constructor moves the exact board out of its retiring pack.
No assertion was removed and no production construction rule changed to obtain these controls.

`-Mode Compile -Label pass4-modular-green-compile`: PID 55228/parent 50980, exit 0, 108.0110065s,
0 errors/3 expected warnings, deleted 0/0/0, settled free 31,688,454,144. Module-owned root-proc overrides of
reservation `Release`/`reserve`, guarded turf `empty`, and `set_anchored` compile without duplicating inherited
override bodies. This confirms the added optional arguments remain callable. The 23-case runtime is PID
54800/parent 30748, exact isolated DMB plus `astra-pass4-modular-green` log argument. An unrelated dm.exe PID 9176
with another DME name was observed and left untouched; image name alone was never used as process authority.

## Core-edit necessity gate

Comparison is against pre-anti-grief `680c0df7596d5e873db62bbf27d67c259bed6763`, not against the user's aphelion
checkout. A means a necessary central boundary/API compatibility hook; B is an independent finding excluded from
this feature; C is apartment logic moved to module ownership. Test/manifests/docs/tooling are explicitly identified
below rather than being mislabeled as gameplay hooks. Grouped paths cover the corresponding inventory completely.

| File(s), relative to repository | Class and retained necessity / rejected alternative |
|---|---|
| `code/controllers/subsystem/garbage.dm`, `code/__DEFINES/qdel.dm` | A: pre-entry recursion sentinel, opaque exact-entry token and post-Destroy decision must bracket the actual Destroy/hard-delete hint. Ordinary PREQDELETED has no post-Destroy authority and cannot authenticate earlier-listener token replay. `qdel_post_destroy_guard.dm` and apartment exact-delete attack tests exercise behavior. Raw `del` is source-audited, not intercepted. |
| `code/datums/components/_component.dm` | A: two formerly ignored third qdel arguments must be removed because that argument is now a callback. Forced deletion semantics are unchanged. |
| `code/game/atoms_movable.dm` | A: destination checks must run before Exit/Enter/pull callbacks and again immediately before loc mutation in Move/doMove/abstract_move, including multi-tile ancestors. Existing PRE_MOVE omits force/abstract/nullspace and precedes/follows the wrong callbacks for these boundaries. Apartment arrival/token/movement tests retain mechanism assertions. `set_anchored` policy moved to module-owned root-proc override (C). |
| `code/game/turfs/change_turf.dm` | A: pre-mutation signal before CHANGETURF_SKIP and opt-in callback collection before callback invocation. Dynamic overrides must finish before callbacks gain authority. Turf-empty and apartment physical fence tests cover this. Guarded `empty` implementation and dispatch now live modularly (C); original TG empty remains unchanged. |
| `code/game/turfs/open/floor.dm`, `open/floor/light_floor.dm`, `open/floor/reinforced_floor.dm`, `open/lava.dm`, `open/openspace.dm`, `open/space/space.dm` (all under `code/game/turfs/`), `code/modules/mapfluff/ruins/spaceruin_code/hilbertshotel.dm` | A: forward the opt-in callback list through existing inherited ChangeTurf overrides; omitting any forwarding breaks the whole-chain fence. Reopening an already overridden same proc requires duplicating the TG body, rejected. Paired APHELION markers added. |
| `code/__DEFINES/dcs/signals/signals_turf.dm` | A documentation-only update to existing post-change callback contract. All new apartment signal values, movement kinds, shell trait and trusted flag moved to `code/__DEFINES/~nova_defines/condo_apartments.dm` (C). Six other affected TG define files return to pre-feature content. |
| `code/game/turfs/closed/walls.dm` | A: inherited explosion/tool/RCD/conversion entrypoints must reject before debris, consumption or appearance mutation. Root-owned dismantle_wall, wall_singularity_pull and add_dent guards moved modularly (C); inherited overrides cannot be reopened without copied bodies. Layout security tests call real wall operations. |
| `code/game/machinery/doors/airlock.dm`, `windowdoor.dm`, `code/game/objects/structures/window.dm` | A: inherited Narsie/rust conversion bypasses shared damage handling and mutates before qdel. Narrow shell-policy prechecks, no item schema. Existing capture/shell conversion behavior tests. |
| `code/game/objects/obj_defense.dm` | A: SHOULD_NOT_OVERRIDE deconstruct and existing singularity override need rejection before debris/deconstruction side effects. PREQDELETED alone is too late. Real shell deconstruction/security tests. |
| `code/game/objects/items/stacks/tiles/tile_types.dm` | A: existing tile placement consumes its stack before ChangeTurf; specific pre-tile hook prevents consuming a denied finish. Exact-byte tile-preconsumption test remains. No generic attack/item hook added. |
| `code/game/objects/items/flatpacks.dm` | A: specific multitool override has no cancellable post-do_after hook before board/part transfer/new machine. Two module-helper calls, paired markers. Real inside denial/outside deployment tests; tool signal alone cannot cover the second boundary or direct handler calls. Stack building_checks and RCD rcd_create/can_place use module-owned root-proc overrides, no TG stack/RCD edit (C). |
| `code/controllers/subsystem/mapping.dm` | A: central inherited fire/recovery, private wipe, and request retry must honor explicit packet completion and quarantined claims before retry/publication. Entire packet/normalization/wipe/recovery-state logic moved modularly (C); no duplicate allocator. Existing real pool repetition/populated-release/recovery tests. |
| `code/modules/mapping/space_management/space_reservation.dm` | A: old allocation's existing evacuation call must honor failure before irreversible clear. Secure reserve/Release dispatch and global evacuation implementation now modular (C); original base Release/reserve restored. Real pool and owner-exit allocation tests cover the overrides. |
| `code/modules/admin/verbs/debug.dm` | A: report failed reservation wipe instead of claiming success; honors new explicit result, no apartment UI added to TG. |
| `code/datums/json_database.dm` | A retained Task 1 persistence API: private cache/timer/main/backup state must expose verified synchronous write/load status and narrow I/O fault seams. Moving only a public wrapper cannot synchronize private queued writes or verify backup restoration; copying a second database engine is rejected. No journal/migration backbone expansion in this run. Existing database failure/coalescing tests remain; this is verified readback, not fsync proof. |
| `modular_nova/master_files/code/datums/json_database.dm`, `.../datums/storage/storage.dm`, `.../game/objects/structures/crates_lockers/closets.dm` | Existing NOVA override integration: save result and specific insertion policy argument forwarding. Kept on the existing modular ownership boundary; no TG storage/item dispatch added. |
| `modular_nova/modules/condos/condo_area.dm`, `condo_custom_maps.dm`, `condo_preview.dm`, `condo_reservation.dm`, `condo_subsystem.dm` | C, module-owned legacy lifecycle integration: normalized owner exit, checkpoint, unload, awaited release/preview cleanup. Cannot omit legacy callers while claiming lifecycle closure. |
| `code/modules/unit_tests/_unit_tests.dm`, `qdel_post_destroy_guard.dm`, `turf_empty_guard.dm`, `~nova/apartment_anti_grief.dm`, `~nova/apartment_task8_{cleanup,exact_delete,identity,load_barrier,load_integration,physical,pool,template_serialization}.dm`, `~nova/apartment_task9_{envelope,reporting,construction}.dm` | Behavior tests and explicit include manifest, not production policy. Kept in repository unit-test locations; no meaningful coverage removed or replaced with source assertions. Construction file is newly added in Run 2. |
| `tgstation.dme` | Explicit apartment implementation include order; no unrelated reorder. Temporary focus DME is not deliverable. |
| `tgui/packages/tgui/interfaces/ApartmentPanel.tsx` | Existing apartment UI integration: server-advertised TESTING-only confirm action. Backend guards remain; no live-client visibility claim. |
| `tools/ci/check_grep.sh`, `tools/ci/check_raw_del.py`, `tools/ci/tests/test_check_raw_del.py`, every file under `tools/ci/tests/raw_del_fixtures/` | Required raw-delete source-boundary checker and adversarial fixtures, not TG runtime edits. Existing 107 behavior tests preserved. No fresh full-source audit claim until executed. |
| `docs/superpowers/specs/2026-08-29-apartment-anti-grief-design.md`, main plan and pass reports under `docs/superpowers/plans/` | Authoritative requirements and durable evidence; not gameplay/core changes. Task 8/9 boxes stay unchecked. |
| `code/datums/mood.dm` | B, removed in Run 1 and not reintroduced. Independent finding: asynchronous area listener reconciliation; prior test `apartment_mood_area_registration_reconciles_raw_loc`. No unapplied patch artifact retained. |
| `.codex/config.toml`, `modular_nova/modules/interaction_menu/code/interaction_datum.dm` and older unrelated history | Out of scope, explicitly preserved by root instruction. Never read config contents, reverted the traversal fix, or altered this history. |

## Precise remaining implementation and deployment blockers

1. Preview cleanup is not complete. Real traces show circuit-board exact deletion -> moveToNullspace -> machine
   Exited -> deconstruct -> qdel(parent) for wallmed, microwave and washing machine. Separately parent_qdeleting /
   Destroy deletes nullspace emissive blockers, light middlemen, camera screen auxiliaries and multi-tile airlock
   fillers. These are not the exact current target and poison/retain the claim. Mount inheritance fixes the distinct
   wall-change collateral path; it does not authorize these dependencies. Multi-tile primary capture is fixed, but
   overlap-first clear ordering still needs full identity-preserving coverage. No arbitrary descendant callback
   authorization or broader qdel/movement/turf bypass was added.
2. Construction coverage is deliberately partial. Stack recipes, RCD and flatpacks deny inside owned apartments;
   approved floor-tile finishes still use their existing independent path. Crafting, frames and the remaining audited
   producer families need controlled staging/rollback or corresponding proven pre-consumption denial. No broad
   per-item adapter hierarchy or change to instance-owned get_save_vars/broad opt-out persistence was introduced.
3. Ownership/payment/sale/reassignment still lacks a durable cross-store journal and crash-resumable replay.
   Positive account adjustments can pay debt rather than undo a debit, round-local numeric bank IDs are not stable
   replay principals, district writes are queued, and sale needs a committed tombstone/receipt ordering. An in-round
   captured account is not a durable protocol. No unsafe compensation or account-ID reuse stub was implemented.
4. Legacy v1 migration is still an explicit unavailable operator step: no frozen bounded snapshot protocol,
   migration-only constructor safety registry, immutable manifest/journal/receipt, receipt-bound activation or
   awaited cleanup/idempotency proof. Normal content loading remains unable to mint authority from legacy files.
5. Snapshot/placement now preserve the exact prepared-envelope failure, but all restore/authority/district report
   routes and whole-record typed reasons are not closed. Existing aggregated redacted/rate-limited reporting is
   not evidence for routes that do not call it. Full rotated/finish/nested/environment round trips, adversarial
   fresh-process crash/fault tables and actual physical I/O counts remain incomplete.
6. Deployment ACL/export isolation, a hostile-concurrent bounded native read, filesystem fsync semantics and live
   client UI/gameplay checks have not been demonstrated. Verified readback and unit tests do not prove them.

The final deliverable must remain **DONE_WITH_RESIDUALS / NOT DEPLOYMENT READY**, even if the focused regression
finishes with no failed assertions. This report does not redefine those missing code requirements as operational-only.

## Final verification ledger

`-Mode Runtime -Label pass4-modular-green`: PID 54800/parent 30748, exit 36272/tool 1,
458.9145335s, deleted 0/0/0, settled free 31,868,989,440. **23 PASS / 0 FAIL**, `clean_run.lk` contains `Success!`,
and `Shutdown complete` is the final log line. No process remained when completion was recorded. Windows DD's
nonzero process exit is reported rather than silently converted to zero; the completed runner artifacts establish
the focused assertion result. Separate preview/decorative startup runtime issues remain as documented above.

Complete focused case list:

- `apartment_layout_security`, `apartment_shell_object_security`
- `apartment_owner_exit_checkpoint`, `apartment_owner_exit_allocated_reservation`
- `apartment_legacy_idle_unload_failure`
- `apartment_district_load_window_spans_yield_registration_and_retires`
- `apartment_district_first_owner_load_establishes_footprint`
- `apartment_exact_envelope_snapshot_and_arrival`
- `apartment_stack_construction_denies_before_consumption`
- `apartment_rcd_construction_denies_before_delay`
- `apartment_flatpack_construction_preserves_source`
- `apartment_pool_repeated_real_allocation`, `apartment_pool_populated_real_release`
- `apartment_guarded_clear_rejects_malformed_area_before_relocation`
- `apartment_release_preserves_mount_until_exact_delete`
- `apartment_ignored_capture_multitile_primary_identity`
- `apartment_released_reservation_has_no_footprint`
- `apartment_area_index_rejects_malformed_absence`
- `apartment_pool_rejects_malformed_before_relocation`
- `apartment_cordon_rejects_malformed_destination`
- `apartment_pool_recovery_preserves_or_aborts_exact_state`
- `apartment_escrow_load_window_phase_membership`
- `apartment_load_window_retirement_returns_boolean`

Focus DME deleted with apply_patch after runtime completion. Scoped `rg -n -g *.dm -g *.dme -e TEST_FOCUS\( -e
APARTMENT_PASS4_TRACE code modular_nova tgstation.dme` finds only the macro definition and documentation examples,
no active focus/trace. `git diff --check` exits 0. Subsequent define ownership moves and paired marker additions
are compile-checked separately; they do not change values or behavior and were not in the 23-case binary.

`-Mode Normal -Label pass4-final-normal`: PID 50656/parent 26000, exit 0, 134.6401988s,
**0 errors / 0 warnings**, deleted 0/0/0, settled free 31,491,112,960. Includes final modular define relocation.

`-Mode RepositoryTest -Label pass4-final-repository-test`: exact Bun PID 39900/parent 33868, compiler child
53724, exit 1, 117.2092032s, deleted 0/0/0, settled free 31,234,342,912. Invokes
`bun tools/build/build.ts test` (the plan's repository target without BUILD.cmd's implicit additional target).
Frontend: **25 PASS / 0 FAIL**, 41 assertions, 5 files, 5.55s. Icon cutter: 248 processed, 0.832s target.
DM CIBUILDING compile: **1 error / 2 expected warnings**, 108.126s target, exit 255. Exact error:
`code/game/objects/effects/effect_system/fluid_spread/effects_smoke.dm:27: loc_connections: invalid variable`.
The static declaration is present at line 19, and that file has no working diff. This symptom resembles the earlier
fixture/include-sensitive compiler diagnostic, but its complete cause is NOT proven here. No smoke edit or test
weakening was made. **The full DM suite never launched and is not claimed passing.**

`-Mode Lint -Label pass4-final-lint`: PID 49532, exit 0, 17.1568141s, deleted 0/0/0,
settled free 31,232,135,168. TypeScript PASS (12.119s); Biome checked 1,183 files, no fixes, two existing
`useImportType` warnings in `PreferencesMenu/preferences/features/belly_button.tsx` and
`.../character_preferences/nova/belly_preferences.tsx`. No unrelated frontend repair.

Sensitive-symbol audit: `rg -n -e CHANGETURF_IGNORE_APARTMENT_SHELL -e get_legacy_ckey_registry -e text2path
-e new.entry_type -e debug_unload modular_nova/modules/condo_apartments modular_nova/modules/condos`.
Inspected constructor-adjacent canonical policy/restore paths, the isolated legacy registry getter, resolved-type
report redaction, exact configured district-template selection and TESTING backend guards. No new gameplay
bypass-flag caller or legacy authority importer was introduced. This static audit does not prove the missing
constructor staging or migration protocol. `git diff --numstat` confirms no anti-grief change to baseturfs.dm or
mood.dm; config/interaction history remains present, untouched by this run.

`-Mode RepositoryBuild -Label pass4-final-build`: Bun PID 26828/parent 47908, exit 0,
192.6255434s, deleted 0/0/0, settled free 31,049,039,872. TGFont PASS (10.84s), Rspack/TGUI PASS (25.449s),
behavior-tree compiler PASS (78.428s; 343 core and 49 modular inputs), DM PASS (99.729s), **0 errors / 0 warnings**.
Bootstrap emitted only local Python Scripts-not-on-PATH warnings; no global PATH/settings change was made.

`-Mode Testing -Label pass4-final-testing`: wrapper-owned PID 30592, exit 0, 87.1749843s,
**0 errors / 1 expected TESTING warning**, deleted 0/0/0, settled free 31,046,238,208.

`-Mode RawUnit -Label pass4-final-raw-unit`: wrapper-owned PID 59904, exit 0, 14.0645222s,
deleted 0/0/0, settled free 30,705,037,312. `python -B -m unittest tools.ci.tests.test_check_raw_del`:
**107 tests PASS** in 13.613s. The full-source raw-del policy scan was not rerun in this final wave; pass-3 records
its prior completed 648.1105333s pass. This is not a fresh whole-source audit claim.

Only paired ownership comments in the central movement/qdel/admin-wipe hooks and documentation were added after
the last compile. No executable code changed after the final normal/build/TESTING verification. The module readme
now points to this final handoff and explicitly warns about incomplete construction, preview cleanup and protocols.

Run-2 implementation files changed: apartment_autosave.dm (phase membership), apartment_save_load.dm (exact
template identity, canonical booleans, retired corners and typed projection reason), apartment_secure_reservation.dm
(bucket preflight, exact multi-tile primary capture and module-owned reserve/Release), apartment_reservation_pool.dm
(bucket preflight and moved lifecycle implementation), apartment_turf_clear.dm (root-proc dispatch and inherited
mounts), apartment_container_cap.dm (typed admission and audited producer denial), apartment_security.dm (moved
root-proc guards), and the modular defines/readme. Tests changed are apartment_anti_grief.dm, task8_cleanup.dm,
task8_pool.dm, task9_envelope.dm and the new task9_construction.dm plus its include. All other Run-2 TG differences
are the documented core ownership reductions, necessary flatpack prechecks or paired markers; no unrelated repair.

Cleanup preflight uses the exact ignored paths printed by `git clean -ndX`, not a destructive git-clean command.
Pass-3 proves the previous generated caches were removed; this run recreated the current data, dependencies,
bootstrap/icon-cutter cache, generated frontend/font assets and compiler artifacts. The cleanup script checks
every absolute target remains beneath this worktree, has no tracked descendants, is ignored, and is not an active
attributed process target. Reparse points are unlinked without traversing their targets, then ordinary directories
are removed; deletion checks run after each target and after three seconds. Source and all pass reports remain.

Cleanup command `.\data\apartment-clean-pass4.ps1` exited **0**. Its all-target preflight accepted 26 existing
ignored targets; nine tgui dependency reparse links were unlinked without traversal. Each target and the settled
check reported zero tracked deletions; both worktree directories remained present. Generated logs/binaries,
dependencies, frontend/font assets and local bootstrap/icon-cutter caches are removed and reproducible by rerunning
the recorded commands. The helper/wrapper under data were removed too; no raw logs remain, so this ledger and the
tool transcript are the retained verification evidence. No user/server process was terminated in Run 2.

Final read-only `git clean -ndX`: no remaining ignored artifacts. Final attributed-process query: no matching
worktree bun/node/DM/DD/Python survivor. `git diff --stat`: 42 tracked files, 539 insertions / 149 deletions relative
to the externally advanced handoff HEAD, plus the untracked new construction test and this report. Six TG define
files are restorations to pre-feature content, not new hooks. `git diff --check` and tracked-deletion checks pass.
All implementation/test/report changes remain uncommitted. Main-plan Task 8/9 checkboxes remain unchecked.

Final status: **DONE_WITH_RESIDUALS**. The exact three requested lifecycle failures and the final 23-case focused
wave are resolved; normal/TESTING/production builds, frontend tests, lint/TypeScript and 107 raw-delete behavior
tests pass. Full unfocused DM tests are compile-blocked, and the code/deployment blockers listed above remain real.
No third run, deployment, migration activation, commit, push or merge was performed or requested by this handoff.
