# Apartment Task 8 finish — 2026-09-09

Status: DONE_WITH_RESIDUALS. Task 8 is **not complete or deployment-ready**. This report preserves the exact
remaining work; Task 9 protocols were explicitly outside this run. The final build/static/cleanup ledger below
distinguishes completed verification from bounded incomplete runs.

Current outcome: the source-forward batch reached all 17 results (15 PASS / 2 expected RED), followed by two
narrow modular fixes. The complete 289-case selection reached only 72 results (67 PASS / 5 FAIL) before bounded
reference-search shutdown. The final normal and TESTING builds both passed. Neither a partial test prefix nor
compile success proves lifecycle closure. See the final residual table for the acceptance blockers.

## Provenance and isolation

The authoritative design and main plan, pass-4 handoff, repository style/standards/CI/server/test guidance were read.
Branch `apartments`, HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`; pre-anti-grief comparison
`680c0df7596d5e873db62bbf27d67c259bed6763`. The preserved 42-file working diff and two untracked deliverables
were not reset, discarded, committed, or copied from the parent checkout. Parent files/config and unrelated
interaction-menu history are outside scope. No subagents.

Current worktree is `.worktrees/apartments-astra`, never runtime `tmp`. Initial CIM ancestry inspection found no
DM/DD or worktree-attributed Bun/Node survivor; only the inspection shell and Codex parent. `.worktrees` and its
child are ordinary directories without reparse targets. Initial C: free space 31,474,528,256 bytes. Tracked deletions: 0.

The task-local PowerShell runner records deleted paths before launch, launches one exact command Hidden with this
explicit cwd, waits its Windows process tree via Start-Process -Wait, checks deletions immediately and after 3s,
and stops on any deletion without restoring anything. Each subsequent command is launched only after reviewing
the preceding completion. Task logs/artifacts live under this worktree, not under parent runtime tmp.

## Requirement matrix

| Task 8 requirement | Current evidence / gate |
|---|---|
| Real owner/guest movement, normalized identity, owner-exit checkpoint ordering | Fresh identity and dirty/clean real movement tests passed; only the two specifically proven exit plan items are checked. Whole owner-only call-chain matrix incomplete. |
| Checkpoint failure atomicity, legacy/district unload, load-window revalidation | Checkpoint fault table, idle retry, physical replacement and yielding load success passed. Three synthetic-snapshot transaction fixtures and raw-living failure cleanup remain unresolved. |
| Escrow exact graphs, rollback, retained recovery, district partial preflight | Focused exact-original reconstruction, mounted retry and finalized abort passed. Nested-living exact rollback still fails; complete escrow/district matrix not reached. |
| Pool/queue release and quarantine lifecycle | Several real allocator/helper release cases passed. Real preview retained claims and the complete allocation/pool attack matrix remain open. |
| Ignored-root traversal and multi-tile primary identity | Earlier focused capture/overlap/filler evidence retained below; no full current coverage claim. |
| Machinery-owned callback/auxiliary cleanup without collateral authority | RED/GREEN for exact machine parts, mounted helpers, emissive/light/camera, seeds, shell circuits, USB, golem food and stove listener ordering. Animated closet fix compiled but its final GREEN case was not reached; reflection/shared ownership remains unproven. |
| Immutable perimeter and approved editable finishes | Fresh focused shell/layout/turf/finish policy tests passed in the 67-PASS prefix. No live-client gameplay proof. |
| TESTING-only deload backend and UI | Final normal/TESTING builds passed. Current full-context authorized debug action failed despite earlier focused GREEN; normal forged-action runtime and actual client visibility remain unverified. |
| Core edit minimization / static raw-delete boundary | Baseline necessity table reviewed; no new TG behavioral hooks. Raw-delete checker regression suite: 107 PASS. Macro-aware whole-source audit result is recorded in the final ledger. |

## Root-cause evidence before fixes

`_machinery.dm:1012` Exited removes a departing component and calls deconstruct(FALSE). Deepest-first clear qdels
the board before the machine, so board moveToNullspace invokes collateral parent qdel. The existing
clear_components documentation explicitly requires detaching component ownership before mass deletion.
Calling clear_components itself is not safe here: it qdels all parts without exact per-target authority.

Emissive blocker: render_step Initialize registers source COMSIG_QDELETING -> on_source_deleting -> qdel(src);
movable Destroy also QDEL_NULL(em_block). Light middleman Destroy qdels its nullspace primary/cone interceptors.
Security console Destroy qdels cam_screen, which qdels cam_background. Airlock filler registers parent
COMSIG_QDELETING -> no_airlock -> qdel(src). These are actual ownership dependencies, not permission to admit
arbitrary qdel callbacks or descendants. The current guard correctly rejects collateral calls but cannot yet
dispose these normal dependencies individually.

## Verification ledger

- `data/apartment-task8-verify.ps1 -Mode Compile -Label cleanup-red-compile`: exact dm.exe PID 37840,
  parent 37712, absolute isolated DME command confirmed by CIM. Exit 0, 100.1533428s, 0 errors / 3 expected
  warnings (TESTING, REFERENCE_TRACKING, CIBUILDING loop_checks). Deleted paths before/immediate/settled 0/0/0.
  Settled free space 30,550,482,944 bytes.
- `-Mode Runtime -Label cleanup-red`: exact DD PID 51328 / parent 54044 (absolute DMB and unique log argument
  confirmed by CIM), exit 59088 / tool 1, 872.1638024s. **0 PASS / 5 FAIL**, all expected RED assertions:
  machine/emissive/light/camera `unauthorized_qdel_while_active`; overlap-first `release_prepare_target_invalid`.
  All five final FAIL lines, `Shutdown complete` and `Test run failed!` observed. Deleted 0/0/0; settled free
  30,501,810,176 bytes. Cold startup completed in 474.984s (Apartments 331.17s, Districts 7.12s), with a separate
  existing Vacant Penthouse `Coords before model definition in DMM` and `_tgm_load` bounds diagnostic. No process
  was killed and no preview/bootstrap suppression was introduced.
- RED-driven first fix wave remains entirely modular: explicit constructor-owned empty-nullspace dependency
  inventory and exact per-target ordering; prevalidated machine atom-part detachment; exact primary-only
  multi-tile clear; optional dependency-map forwarding through failed-load guards. Global qdel/movement/turf
  authority is unchanged. Every helper is still individually checked by the existing pre/post-Destroy protocol.
- `-Mode Compile -Label cleanup-wave2-compile`: exact DM PID 2568 / parent 53472, exit 0, 101.9637358s,
  0 errors / 3 expected warnings; deletions 0/0/0, settled free 30,499,127,296 bytes. Includes ignored-capture
  retained-guard, neighboring airlock filler, and real photograph_interior claim-release cases.
- `-Mode Runtime -Label cleanup-wave2`: exact DD PID 52712 / parent 784, command attributed by CIM.
  Eight assertions completed: 4 PASS (machine, emissive, light, camera), 4 FAIL (overlap canonicalization,
  ignored-capture guard, paired filler, real preview). Teardown remained in a reference search for
  `/obj/item/kirbyplants/random`; bounded stop after 1244.1810385s, exact PID 52712 / parent 784 and absolute
  DMB/unique log argument revalidated, no children. Only that task runner was stopped. Exit -1 / wrapper 1;
  immediate/settled deletions 0/0, free 29,010,403,328 bytes. **Incomplete teardown, not a clean full-run claim.**
- `-Mode Compile -Label task8-matrix-red-compile`: exact DM PID 50264 / parent 54708, absolute isolated DME
  command confirmed. Exit 0, 93.373073s, 0 errors / 3 expected warnings; deletions 0/0/0, settled free
  28,929,773,568 bytes. The focus manifest selects all Task 8/anti-grief plus exact-qdel/turf-guard test types
  (285 declarations including abstract fixtures and conditional debug types), not just the new regressions.
- `-Mode Runtime -Label task8-matrix-red`: exact DD PID 41156 / parent 49992, absolute isolated DMB plus
  unique log argument confirmed. Exit -1073741571 (0xC00000FD), 268.4328217s; **47 PASS / 1 FAIL** final lines
  before native termination at `apartment_autosave_dirty_filters`. No shutdown/suite completion. Deletions 0/0/0,
  settled free 27,308,552,192 bytes. This is an incomplete matrix, not 47-pass suite evidence.

The admission RED is a stale fixture: its template width/height remained zero, so the shared full-envelope
capture never visits the prospective root and rejects it. The fixture now declares its actual 2x1 dimensions;
the dirty-filter fixture likewise declares its actual 1x1 footprint. No production admission rule is relaxed.
The zero-dimension fixture reaches a recursive callback path; this is a call-chain inference, not a captured
native stack trace. The original dirty-filter test passes with only its correct 1x1 dimensions. The bounded
probe's initial one-call result did not prove production pre-arrival rejection: its missing owned area admitted
the move outside apartment policy, as diagnosed below. The repaired probe must prove actual rejection and the
unchanged child identity/location. Its old expected-two-calls assertion was a test defect, not a production RED.
No rollback permission was added.

- `-Mode Compile -Label task8-isolation-red-compile`: exact DM PID 14380 / parent 48520; exit 0,
  108.332011s, 0 errors / 4 warnings (three testing warnings plus unchanged `poster.dm:293` unused
  `torn_poster`). Deletions 0/0/0; settled free 23,906,385,920 bytes. Selects 13 bounded isolation cases.
- `-Mode Runtime -Label task8-isolation-red`: exact DD PID 52856 / parent 45344, attributed absolute
  DMB/unique log argument. Partial results: admission fixture GREEN; machine/emissive/light/camera,
  overlap-first, ignored-capture guard, paired filler GREEN. Refund RED proves both reduced balance and
  reduced debt after injected commit failure. Real preview RED identifies the exact collateral path:
  `/obj/structure/table -> /obj/machinery/computer/security/telescreen/entertainment/directional/west`.
  Preview fixture teardown is delaying the three remaining cases; no completed-run claim yet.

  Final disposition: bounded stop at 802.0648606s after preview teardown entered the same plant reference search.
  Exact PID 52856 / parent 45344 / command line revalidated with no children; only this task runner stopped.
  Exit -1 / wrapper 1, immediate/settled deletions 0/0, free 22,404,452,352 bytes. **8 PASS / 2 FAIL, three
  cases unreached, incomplete teardown.** A six-case follow-up isolates those cases; only its temporary DME
  orders terminal cleanup and real preview after the bounded rollback/dirty-filter/auxiliary/refund checks.
- `-Mode Compile -Label task8-callback-red-compile`: wrapper-owned exact DM PID 45356, exit 0,
  91.87393s, 0 errors / 3 expected testing warnings. Deletions 0/0/0; settled free 22,419,963,904 bytes.
- `-Mode Runtime -Label task8-callback-red`: exact DD PID 53604 / parent 55796, absolute DMB and unique
  log argument confirmed. All six assertions: 3 PASS (dirty-filter, exact refund, auxiliary sibling attack),
  3 FAIL (the corrected test expectation described above, terminal welder helper, real preview aquarium helper).
  Preview teardown stalled in the retained plant reference search. Exact PID/parent/command/no children
  revalidated before stopping only this runner at 978.1687872s. Exit -1 / wrapper 1; immediate/settled deleted
  paths 0/0, settled free 22,301,405,184 bytes. **Incomplete teardown, not a completed suite.**

The preview now passes the table/telescreen callback and reaches `/obj/item/aquarium_prop/sand` destroying its
`aquarium_content.vc_obj` (`/obj/effect/aquarium`). That exact empty-nullspace ownership field was added to the
shared finite cleanup inventory. The terminal welder RED is the same ownership boundary in escrow: runtime
helpers were not registered among exact terminal identities. Terminal capture now freezes those owner edges,
registers every helper, and revalidates the exact live owner field before individually authorized deletion.
Physical helper relocation is not inferred or authorized. New real machine-terminal and mounted-screen
seize/abort tests are pending RED/GREEN; no production fix is inferred from their existence.

- `-Mode Compile -Label task8-owned-compile`: exact DM PID 22640 / parent 54944 confirmed by CIM, exit 0,
  85.0118235s, 0 errors / 3 expected testing warnings. Deleted 0/0/0; settled free 22,298,587,136 bytes.
- `-Mode Runtime -Label task8-owned-red`: exact DD PID 51412 / parent 41492 confirmed by CIM.
  **5 PASS / 3 FAIL**, all eight final result lines and `Shutdown complete` / `Test run failed!` observed.
  Preview exact-claim release and terminal welder helper GREEN. Machine terminal cleanup and mounted-screen
  seizure RED. The nested probe passes its one-move bound but fails final location; new precondition assertions
  now check initial location and actual canonical rejection before attribution. Exit -1073741819 (0xC0000005)
  after shutdown, 309.2809928s; no process stop. Deleted 0/0/0; settled free 22,261,755,904 bytes.

The mounted-screen RED captures the actual `atom_mounted.on_move -> drop_wallmount -> deconstruct ->
dump_inventory_contents(null)` stack. Its fix temporarily suspends only the exact base mount's Moved listener
during the already-authenticated synchronous single-use escrow movement, restores it even after an exception,
and checks the same parent/component/support identities. It does not suspend any movement, content, or qdel
guard. Terminal cleanup reuses the fully validated machine-part detachment and retires exact known mount
bookkeeping before per-atom tokenized cleanup. The mounted test also covers same-identity abort then commit.

- `-Mode Compile -Label task8-callback-green-compile`: exact DM PID 51452 / parent 55616 confirmed by CIM,
  exit 0, 103.405683s, 0 errors / 3 expected testing warnings. Deleted 0/0/0; settled free 22,260,813,824 bytes.
  Not run: source review found the bounded probe's missing area binding before spending another runtime on it.
  `make_live_escrow_slot` creates geometry and authenticated state but intentionally does not publish an owned
  condo area; `container_for_owned_apartment_turf` therefore returned null and admitted the move outside policy.
  Only this new movement fixture now creates/restores the real owned area and asserts both initial membership
  and actual pre-move rejection. Existing escrow-only fixtures are unchanged. No production admission fix.

The next full manifest contains 288 declarations from all nine Task 8/anti-grief files plus the qdel/turf guard
tests, including abstract fixture types and mutually exclusive TESTING/normal debug cases. No test priority
override remains in that manifest.

- `-Mode Compile -Label task8-full-compile`: wrapper-owned DM PID 38740, exit -1, 100.2117409s,
  1 error / 3 warnings: unchanged `_sigil.dm:43 loc_connections: invalid variable`, declared at line 39.
  Deleted 0/0/0; settled free 22,256,058,368 bytes. No runtime launched.
- Identical-source/input retry `task8-full-compile-repeat`: exact DM PID 21844 / parent 53576 confirmed by
  CIM, exit -1, 103.1457426s, identical error and warnings. Deleted 0/0/0; free 22,258,270,208 bytes.
  This is reproducible, not attributed to random environmental instability. An eight-focus-only control retains
  every source/test definition and changes only the temporary manifest to isolate the trigger.
- Eight-focus control `task8-focus-isolation`: wrapper-owned DM PID 20764, exit -1, 100.3438164s,
  identical `_sigil.dm:43` error / 3 warnings. Deleted 0/0/0; free 22,251,728,896 bytes. Full-focus expansion
  is ruled out; the changed probe setup is the delta from the last compiling source.
- Behavior-preserving fixture scope control `task8-fixture-scope-isolation`: exact DM PID 57788 / parent
  34040 confirmed by CIM, exit 0, 101.4571625s, 0 errors / 4 warnings (three testing warnings plus unchanged
  `create_legion_turrets.dm:87` unused `ouchie`). Deleted 0/0/0; free 22,255,624,192 bytes. The owned-area setup
  moved to a test-owned helper/fields; every assertion and production behavior remains. This proves input
  sensitivity to fixture scope, not the compiler's internal cause. No unrelated `_sigil.dm` edit. Full manifest
  is restored for the next compile, with all 288 declarations.
- Restored complete-manifest `task8-full-scope-compile`: exact DM PID 51900 / parent 47612 confirmed by
  CIM, exit 0, 101.2416779s, 0 errors / 4 warnings (same three testing warnings and unchanged `ouchie`).
  Deleted 0/0/0; settled free 22,250,385,408 bytes. No focus or test definition was dropped to obtain this build.

Full-matrix runtime is in progress, not GREEN despite its label. At 135 final results it has 17 failures; the
complete result/failure ledger will replace this partial checkpoint. The first newly attributed production RED
is `apartment_escrow_prephysical_divergence_reconstructs_authenticated_state`: existing terminal graph capture
rejects a still-present exact QDELETED original even though the exact registry and disposal primitive support
that state. The minimal correction retains null rejection and child/living traversal, skips live auxiliary-field
recapture only for the already-destroyed exact owner, and does not add any new qdel permission. Pending GREEN.

Startup also reports guarded retained claims for Blueshift Dormitory, Deepspace Ship, Hilbert's Hotel Room,
Necropolis, Spaceship Bridge, Mountainside Apartment, Skyscraper, and Dragon's Lair. The base apartment preview
GREEN does not cover these additional templates; exact per-template attribution remains required.

The preview callback is `atom_mounted.Initialize` registering the support's QDELETING signal, followed by
`on_structure_delete -> drop_wallmount -> mounted.deconstruct(FALSE)`. The modular clear now retires only the
exact base `atom_mounted` bookkeeping component for an in-footprint mounted object whose exact support is in
the current deletion phase. Preserved failed-load architecture refuses this detachment. The mounted object
still awaits its own exact qdel phase; no shell protection, movement gate, or global qdel authority is broadened.

The refund fix reverses only the successful debit on the captured account by adding that exact amount and a
history entry. It neither routes the reversal through income/debt collection nor overwrites an earlier whole
balance. Account-ID lookup, durable journal, debt compensation, and replay remain outside Task 8.

The overlap RED now reaches exact deletion preparation but fails `normalize_reservation_turf`'s immediate
per-coordinate contents check. Its later primary has not run yet. The follow-up fix permits only that exact
same-union primary overlap as temporary private residue; the final complete-union verifier remains strict.
Ignored capture now follows server-guard creation/verified evacuation and retains that guard on refusal.
The filler is an explicit individually deleted dependency, authenticated in both pairing directions and at its
configured neighboring turf inside the sealed footprint; no relocation or nested-callback permission is added.

Additional Task 8 dependency regressions proved RED: exact in-round refund must not treat reversal as
debt-collectible income, and committed-original escrow cleanup must handle the actual welder nullspace helper.
These requirements are already in Task 8's captured-payment and escrow cleanup checklist. They do not authorize
a durable payment journal, replay principal, migration protocol, or construction-staging expansion.

## Claims and deployment

## Core-edit necessity inventory

Fresh `git diff --numstat 680c0df7596d5e873db62bbf27d67c259bed6763 -- code modular_nova/master_files
modular_nova/modules/condos tgstation.dme tgui/packages/tgui/interfaces/ApartmentPanel.tsx tools/ci` confirmed
the following existing feature boundaries. A = unavoidable central hook/API boundary; C = module-owned logic.
No new TG production edit has been added by this run. Pass-4's six TG define restorations remain intact.

| Retained path(s) | Necessity and rejected alternative |
|---|---|
| `code/controllers/subsystem/garbage.dm`, `code/__DEFINES/qdel.dm` | A: authenticate exactly one pre-Destroy entry and inspect the complete Destroy result before hard-delete/queue. PREQDELETED alone cannot inspect post-Destroy living or reject earlier-listener token replay. Existing exact-delete behavior tests remain. |
| `code/datums/components/_component.dm` | A: remove two formerly ignored third qdel arguments now occupying the callback API slot. No component policy change. |
| `code/game/atoms_movable.dm` | A: specific destination checks before callbacks and immediately before normal/force/abstract loc mutation. PRE_MOVE does not cover force/abstract/nullspace. No new hook in this run; set_anchored policy remains modular. |
| `code/game/turfs/change_turf.dm` | A: pre-mutation policy before CHANGETURF_SKIP and opt-in deferred callback fence. Guarded empty implementation is module-owned. |
| `code/game/turfs/open/{floor.dm,floor/light_floor.dm,floor/reinforced_floor.dm,lava.dm,openspace.dm,space/space.dm}`, `code/modules/mapfluff/ruins/spaceruin_code/hilbertshotel.dm` | A: forward the existing opt-in callback list through each inherited ChangeTurf override. Reopening an already overridden proc would duplicate TG bodies. Paired APHELION markers retained. |
| `code/game/turfs/closed/walls.dm` | A: inherited explosion/tool/RCD/conversion paths must reject before debris/consumption/appearance effects. Dismantle/dent/root-proc policies already moved modularly. |
| `code/game/machinery/doors/{airlock,windowdoor}.dm`, `code/game/objects/structures/window.dm`, `code/game/objects/obj_defense.dm` | A: conversion and SHOULD_NOT_OVERRIDE deconstruction/singularity paths can mutate before qdel. Narrow prechecks remain; real shell tests cover them. |
| `code/game/objects/items/stacks/tiles/tile_types.dm` | A: specific tile placement consumes the source before ChangeTurf; finish/byte denial must precede consumption. |
| `code/game/objects/items/flatpacks.dm` | Existing Task 9 subset, unchanged/outside this run: narrow pre/post-do_after denial before transfer/new machine. No new construction work. |
| `code/controllers/subsystem/mapping.dm`, `code/modules/mapping/space_management/space_reservation.dm`, `code/modules/admin/verbs/debug.dm` | A: central worker/recovery/retry/wipe must honor explicit completion/quarantined claims and evacuation refusal. Secure reserve/Release and pool/recovery implementation remain module-owned. Admin call must not report failed wipe as success. |
| `code/datums/json_database.dm` | Existing Task 1 verified synchronous I/O/cache/timer boundary. Public wrapper cannot synchronize private queued writes or backup verification. No new persistence backbone or journal work. |
| `code/__DEFINES/dcs/signals/signals_turf.dm` | Existing callback-contract documentation only. All new apartment signal values/traits/flags remain under `~nova_defines/condo_apartments.dm`. |
| `modular_nova/master_files/code/{datums/json_database.dm,datums/storage/storage.dm,game/objects/structures/crates_lockers/closets.dm}` | Existing NOVA override result/argument forwarding, no generic TG item/attack signal. |
| `modular_nova/modules/condos/{condo_area,condo_custom_maps,condo_preview,condo_reservation,condo_subsystem}.dm` | C: module-owned legacy exit/checkpoint/load/preview/awaited release routes cannot be omitted from lifecycle closure. |
| `code/modules/unit_tests/_unit_tests.dm`, `qdel_post_destroy_guard.dm`, `turf_empty_guard.dm`, `~nova/apartment*.dm` | Behavior tests and explicit includes, not gameplay policy. No meaningful test deletion or source-text replacement. New cleanup behavior tests use real constructors/entrypoints. |
| `tgstation.dme` | Explicit module include order only. Temporary focused DME is not a deliverable. |
| `tgui/packages/tgui/interfaces/ApartmentPanel.tsx` | Existing server-advertised TESTING-only confirm action. UI appearance is not live-client verified. |
| `tools/ci/check_grep.sh`, `check_raw_del.py`, `tests/test_check_raw_del.py`, `tests/raw_del_fixtures/**` | Existing mandated raw-delete source audit and 107 adversarial fixtures. No runtime deletion authority. |
| `code/datums/mood.dm` | B: independent finding already removed before this run; not restored. Prior test name `apartment_mood_area_registration_reconciles_raw_loc` is documented only, no unapplied patch. |
| `.codex/config.toml`, `modular_nova/modules/interaction_menu/code/interaction_datum.dm` | Unrelated preexisting user history: explicitly preserved, not minimized/reverted as apartment edits. |

No Task 9 construction/journal/migration implementation in this run. No filesystem fsync, hostile-concurrent
bounded read, deployment ACL, live-client, full-suite or deployment-readiness claim. Main-plan checkboxes remain
unchanged until fresh evidence supports them.

## Continuing verification checkpoint (2026-09-09, not a completion claim)

The MetaStation full-focus run has reached 218 results: 184 PASS and 34 FAIL. One failure is the out-of-scope
Task 9 RCD test: focusing an abstract apartment base propagated `UNIT_TEST_FOCUS` into unrelated descendants.
The next manifest selects concrete Task 8 tests explicitly. The unfinished prefix is not a complete matrix.
The exact runtime is PID 25296, parent 38440, absolute worktree binary and `astra-task8-task8-full-green` label.
At 07:29 UTC it entered the CI whole-world reference search for a qdel'd `/obj/structure/table` (four references);
it subsequently advanced through atoms into datums. No unrelated process has been stopped.

Pending, not yet GREEN: exact-QDELETED original handling during authenticated prephysical reconstruction;
the real-reservation debug deload fixture; bounded admission probe and terminal machine/mount cleanup.
The synthetic release guard omitted the production pre-callback reservation canonicalizer. A fixture-only
forwarder now invokes that same helper, retaining its exact prepare/delete/finish/publication assertions;
runtime confirmation remains required. Release success diagnostics now expose only check/phase counts.

Two remaining direct `return QDELETED(...)` completion boundaries were found in the existing modular code:
`release_and_qdel_turf_reservation` and `release_staged_legacy_reservation`. A new actual-reservation regression
requires both routes to complete physical release and return exact TRUE, not the qdel timestamp. Neither
production return has been changed before its expected runtime RED.

For bounded follow-up execution, `_maps/runtimestation_minimal.json` is the repository's supported unit-test
map (`is_unit_test_map: true`) and excludes no apartment tests. A temporary `FORCE_MAP` manifest will use that
map without disabling CI reference tracking, qdel assertions, real apartment templates, or cleanup coverage.

### Subsequent exact evidence

- MetaStation full-focus runtime: stopped only revalidated PID 25296 (parent 38440, exact binary/unique label,
  no children) after 2185.7984531 seconds at the bounded whole-world reference audit. Exit -1; 184 PASS / 34 FAIL
  prefix, no suite completion. Immediate/settled deletions 0/0; free bytes 22,176,342,016.
- `apartment-task8-verify.ps1 -Mode Compile -Label task8-minimal-residual-red-compile`: PID 37308, exit 0,
  98.8914609 seconds, 0 errors / 3 warnings. Before/immediate/settled deleted 0/0/0.
- `-Mode Runtime -Label task8-minimal-residual-red`: exact PID 35168, parent 57000, exit 16864,
  363.8542037 seconds, **2 PASS / 12 FAIL**, all 14 cases reached, `Shutdown complete`, `Test run failed`.
  Deletions 0/0/0; final free bytes 22,072,049,664. Despite the label this ran on **MetaStation**:
  `load_map_config` appends `.json`, so the first FORCE_MAP value incorrectly supplied that extension and fell
  back. This is a runner-configuration error, not minimal-map evidence.
- `-Mode Compile -Label task8-residual-green-compile`: PID 60120, exit 0, 97.363734 seconds,
  0 errors / 3 warnings; deleted 0/0/0; final free bytes 22,216,077,312. FORCE_MAP now uses `runtimestation`
  without the extension. Runtime is active; its label is not a pass claim.

The complete 14-case RED run proves terminal welder helper and microwave/circuit cleanup GREEN. Mounted
seizure and abort preserve the exact mount, but a subsequent unload still fails. Debug unload, clean authority
fixture, qdel reconstruction, three generic releases, factory teardown, two failed-load cleanups, canonical
boolean return, bounded nested admission, and mounted second unload account for its 12 failures.

Canonical cleanup returned actual qdel timestamps **421 and 422**, proving both new boolean assertions RED.
The two modular completion returns now use `!!QDELETED` (GREEN pending). The generic release fixture used its
FALSE guard selector during allocation too; `reserve()` uses that same selector and consequently entered the
ordinary TG cordon path, which does not establish secure claim flags. It now opts out only inside the explicit
caller-guard Release call. No TG cordon behavior was changed. The factory guard's physical assertions passed
after the canonicalization forwarder, then teardown called nonexistent `release()` through a wrong cast;
test-owned teardown now checks the real barrier type before releasing its hooks and qdels either exact guard.

The bounded nested test is now a genuine production RED: six forceMove entries instead of one, after proving
the whole graph invalid in a real owned area. `apartment_persistence_tracker.on_pre_arrival` previously checked
only leased living arrivals. Ordinary objects reached `track_nested_arrival` after movement, then two invalid
parents recursively bounced the same child. The existing module-owned ancestor signal now carries its exact
destination, and the existing tracker listener applies the shared admission decision before callbacks. Existing
leased living handling is unchanged. A valid-movement control is included; runtime GREEN remains pending.
No new TG movement hook, generic qdel grant, or Task 9 construction mechanism was added.

Eight parameterized real-preview regressions now cover the previously retained template families in addition
to the existing base-apartment case. They retain the actual photograph/release and exact claim assertions plus
passive collateral-type evidence. They compile but have not yet run in this new manifest.

The corrected Runtime Station 14-case run (`-Mode Runtime -Label task8-residual-green`) completed all cases:
**8 PASS / 6 FAIL**, `Shutdown complete`, `Test run failed`. Exact PID 28040, parent 2952, elapsed 295.0416896s;
native exit -1073741819 (0xC0000005) occurred after shutdown, so this is not a clean-process-success claim.
Deleted paths 0/0/0; final free bytes 22,193,135,616. Its 24 runtime-error headers were the existing decorative
object/burning-component initialization incompatibility; the wrong synthetic-barrier teardown runtime is gone.
GREEN: bounded nested pre-admission plus valid movement control; both canonical cleanup return routes; all
three generic-release cases and server-factory release case; terminal welder helper and machine/circuit cleanup.

Remaining six failures in that binary were debug legacy unload, clean-authority fixture, qdel reconstruction,
two failed-load cleanups, and a mounted graph's second unload. Subsequent changes, not yet GREEN:

- Legacy metadata qdel'd the reservation while terminal escrow still authenticates its exact container weakref.
  The existing real debug fixture reached physical completion and failed at `metadata_commit_failed`.
  Metadata now leaves the released empty datum alive; successful terminal finalization retires that exact datum
  through release-before-qdel. A new real pen/reservation test observes PREQDELETED and requires original cleanup
  and escrow resolution to have completed before the reservation retirement.
- `get_all_contents()` includes its root (`code/__HELPERS/atoms.dm:2`). Failed-load survivor scanning used
  `as anything` and treated the queried turf itself as undeleted movable debris, always rejecting an otherwise
  clean coordinate. It now skips only that exact turf identity. The two existing real cleanup REDs cover this.
- The clean-authority success fixture now uses a real save state rather than an empty synthetic record when
  exercising the real escrow verifier. Failure-path fake snapshots remain unchanged.
- Repeated-prepare and reconstruction assertions now include their typed failure evidence. No permission grant
  or recovery relaxation has been added merely to satisfy those unresolved assertions.

`-Mode Compile -Label task8-lifetime-cleanup-compile`: exact PID 44076, exit 0, 99.4537775s,
0 errors / 3 warnings; deleted 0/0/0, final free bytes 22,181,974,016. Its 16-case runtime is active as PID 42832,
parent 41756, exact absolute task binary and label `astra-task8-task8-lifetime-cleanup`. The extra temporary
diagnostic only reads startup-retained preview guards; it will be removed with the focused DME.

The explicit complete source inventory now contains 298 declarations, 23 abstract bases, and 275 concrete
declarations including mutually exclusive normal/TESTING debug cases: **274 expected selected cases per build**.
No complete current 274-case runtime result exists yet. All temporary focus/diagnostic artifacts remain pending
removal; production normal/TESTING builds and fresh raw-delete checks are still required.

### Exact lifetime run and bounded helper follow-up

`task8-lifetime-cleanup` reached all 16 results: **12 PASS / 4 FAIL**, with `Shutdown complete` and `Test run
failed`. Three ordinary failures remained (authority validation, qdel reconstruction, mounted retry); the fourth
was the intentional read-only retained-preview diagnostic. Debug authorization, deferred legacy retirement,
both failed-load cleanup cases, and the prior eight GREEN cases passed. The exact DD PID 42832 / parent 41756
then stalled for over six minutes after its final log write. CIM revalidated its absolute task command/unique
label and no children; only that PID was stopped. Wrapper exit -1 after 700.7370191s, deleted 0/0/0,
settled free 22,163,750,912 bytes. Assertion completion is not a clean-process-exit claim.

The preview diagnostic attributed eight bootstrap-retained claims: microwave engineering/cell_included (10x7),
compact_remote (19x32, 37x28, 30x25), grown flower/poppy (16x15), necropolis_gate (12x14), modular computer
preset/civilian (16x15), plus one 32x27 claim without an active target. Five bounded real-constructor release
tests now record the exact active-target -> collateral-qdel type edge; the eight real-template cases remain.

Two further production root causes were isolated against existing RED assertions:

- Clean abort resolves/unregisters the escrow and marks the transaction finalized; subsequent `release_guard`
  interpreted its still-TRUE prepared flag as registry loss and quarantined the restored slot. Its lost-registry
  branch now excludes finalized transactions. Missing unresolved registry detection is unchanged.
- Prephysical qdel reconstruction reached `register_terminal_cleanup_escrow`, which rejected every QDELETED
  pointer even though the captured original remained in the checkpoint's exact strong-reference map. Only that
  exact already-destroyed original can now register; cleanup invokes no second Destroy, and ephemeral/null/
  unproven-hard-delete entries are still rejected. GREEN confirmation remains pending.

`-Mode Compile -Label task8-helper-red-compile`: DM PID 22848 / parent 58092, exit 0, 98.0420837s,
0 errors / 3 warnings, deleted 0/0/0, settled free 21,312,311,296 bytes. Eight-case runtime follows; the
temporary authority-transition diagnostic is test-runner-only and must be removed before final builds.

The eight-case `task8-helper-red` runtime completed **2 PASS / 6 FAIL**, with all cases and `Shutdown complete`/
`Test run failed`: exact DD PID 55932 / parent 33868, exit 11024 after 249.5272954s, deleted 0/0/0,
settled free 21,460,426,752 bytes. Both previously isolated escrow fixes are GREEN: authenticated reconstruction
for direct-loc/qdel/saved-var divergence, and mounted abort -> exact retry -> committed terminal cleanup.

All five new helper cases failed at the expected actual callback edge:

| Active exact target | Unauthorized callback target | Source ownership |
|---|---|---|
| compact_remote | circuit_component/compact_remote | `shell.Initialize -> set_unremovable_circuit_components`; shell Destroy QDEL_LIST |
| microwave/engineering/cell_included | power_store/cell/upgraded/plus | `microwave.dm:949` creates nullspace cell; Destroy QDEL_NULL(cell) |
| food/grown/flower/poppy | seeds/poppy | `grown.Initialize` creates/copies private seed; Destroy QDEL_NULL(seed) |
| necropolis_gate | opacity_blocker | gate Initialize creates exact NORTH-offset blocker; Destroy qdel(sight_blocker) |
| modular_computer/preset/civilian | circuit_component/modpc | processor adds shell to its physical machine; shell Destroy QDEL_LIST |

The module-owned finite inventory now captures these exact existing edges. Detached shell components/cells and
plant seeds are still empty nullspace-only helpers; the gate's physical blocker additionally requires its exact
field, type, integral bounded configured offset, and in-footprint location. No callback can delete another
identity, no arbitrary vars traversal is added, and terminal escrow still denies physical auxiliary handoffs.
The existing malicious owned-helper sibling-qdel control remains in the next focused run.

The clean-authority diagnostic reached EVACUATING with a one-turf barrier and no integrity failure evidence.
`finalize(TRUE)` skipped `evacuate_living_occupants`, which normally seals the barrier, then entered an ejection
phase that requires the seal. The clear-only branch now explicitly seals an already-empty footprint without
moving any living. The existing empty-authority RED and a new occupied-clear-only no-mutation control cover
both outcomes. The temporary phase diagnostic has been removed.

The next 19-case preview/helper matrix uses `FORCE_MAP "runtimestation_minimal"` (no extension).
Fresh `RunUnitTests` review at `unit_test.dm:418-427` confirms ordinary focused tests are accepted on that map;
`UNIT_TEST_DEBUG_MAP_ONLY` excludes flagged tests on non-test maps, not the reverse. The supported map skips
unrelated ruin seeding, while real Condos/Apartments/Districts initialization, real preview templates, exact
qdel/reference tracking, all 19 assertions, and cleanup remain enabled. Its configured exclusions contain no
apartment case. The source inventory is now **280 concrete Task 8 cases per build**, including the new five
helper variants and occupied-clear-only control; no complete current matrix result is claimed.

### Forward audit requested by the user (2026-09-09)

The strategy changed from individual fixes to a complete source-forward audit before the next production wave.
No production source was changed between that instruction and the grouped RED build below. The already-active
19-case run reached **12 PASS / 2 FAIL**, then stalled in CI's whole-world reference search for a retained
`/obj/structure/decorative` during failed-preview teardown. This is a 14-result prefix, not 19 completed cases.
At 08:47 UTC CIM revalidated DD PID **60228**, parent **42708**, exact isolated DMB/unique log label and no
children. Only that PID was stopped. Wrapper exit -1, elapsed **951.1543593s**, immediate/settled tracked
deletions **0/0**, settled free **17,598,554,112 bytes**. No unrelated process was touched.

The five helper regressions are GREEN; real previews passed for base Apartment, Blueshift Dormitory,
Deepspace Ship, Hilbert's Hotel Room, Necropolis and Spaceship Bridge. Mountainside Apartment still refused
release without a qdel violation; Skyscraper and Dragon's Lair were not reached. The authority transaction now
completes but its clean-write assertion fails because the real save state was seeded with synthetic baseline
bytes/fingerprint. The Deepspace pass included a real stove callback runtime, so it is not clean runtime proof.

#### Source-forward ownership inventory

Read-only inventory scanned **10,400 DM files / 60,253,626 characters**, restricted to this isolated worktree.
The 29 explicit template map paths contain **805 explicit object type paths**; their source ancestor closure
contains 1,183 paths, 534 initialization/destruction/movement bodies, and 73 destructor ownership-edge bodies.
Constructor scanning found 98 literal component/element types; indirect helper additions, macros, spawner
outputs and player-added contents are not exhaustively expanded by this source inventory. It is not a runtime
constructor-completeness claim.

| Ownership mechanism | Actual families / evidence | Disposition |
|---|---|---|
| Physical containment, deepest-first | Circuit boards/cells/parts, disks, food/pots, storage, weapons' contained parts, solar panel overlays, mind-collar remote, mirror reflection holders | Existing exact contents graph; no parent callback receives a child's token. Component callbacks still need separate ordering review. |
| Empty private nullspace | Emissive blockers, light-middleman interceptors, camera screen/background, detached shell circuit components, microwave cell, edible/inedible seeds, closet-door overlay, detached USB components, lazy golem snack | Existing finite module-owned exact-reference inventory; four newly found families enter grouped RED tests before extension. No vars reflection or persistence adapter hierarchy. |
| Physical paired helper | Multi-tile airlock filler, Necropolis sight blocker | Exact configured field/back-reference/type/location inside the frozen union. Terminal escrow still refuses physical auxiliary handoff. |
| Cross-coordinate support callback | `atom_mounted`: support QDELETING -> drop_wallmount -> mounted deconstruct | Existing exact bookkeeping detachment; mounted object waits for its own target phase. Preserved district architecture is excluded. |
| Child Exited callback | Machinery parts; stove pot -> atom.Destroy(reagents) -> nullspace -> oven.Exited -> stove.remove_container | Existing machinery-part detachment; grouped stove test observes listener retirement before the exact pot's PREQDELETED. |
| Cross-coordinate reflection callback | reflection/connect_range; watched atom QDELETING or exit -> reflection qdel | Containment alone does not prove callback order. Must retire this exact component's listeners before clearing watched targets; no sibling-qdel permission. Not yet verified. |
| Shared multi-owner nullspace | `GLOB.shared_particles`, reference-counted particle holders | Not exclusive apartment helpers. Do not infer deletion authority from vis_contents or one parent. Active shared-particle cleanup remains a distinct unresolved ownership case. |
| Datums / appearances | Closet see-inside, tank progressbar, pillow feather system/armrest, ingredients-holder top_overlay, song/sound/material/air datums | Not movable deletion targets. Their callback chains were separated from exclusive movable ownership. |
| Living descendants / generated mobs | Nested occupants, eggs/facehuggers, revenant-prison descendants | Never helper deletion authority; verified evacuation or retained quarantine. |

#### Lifecycle and failure-branch audit

| Phase / callers | Required invariant and observed source behavior | Coverage / next disposition |
|---|---|---|
| Preview/bootstrap | Load result must succeed before render/cache; release is awaited before photo publication | `photograph_interior` ignores loader return: new failed-loader RED. Nine real preview variants remain; unexpanded templates are not claimed green. |
| Allocation/reuse | Freeze exact union/configuration; revalidate after guard factory and allocator-lock wait; publish only exact owner; retain claim on later failure | `reserve_secure`, apply/retirement/disposal tails audited. Existing allocation attack matrix must rerun; several old fixtures failed before reaching their intended seam. |
| Guard / ignored roots | Server authority precedes ignored traversal; verified evacuation precedes ignored-root capture; overlaps require exact primary in same union | Existing ignored-capture, overlap, filler and malicious-auxiliary regressions. No widening of ignored types or qdel scope. |
| Load window / capture | LIVING_ONLY spans loader yield, registration, rotation, restore and final publication; EXCLUSIVE cleanup alone may clear on failure | All district-slot post-yield/restore/publication failure tails inspected. Initial living scans and failed-cleanup root ordering remain explicit checks, not automatically relaxed. |
| Owner / guest exit | Owner checkpoint before guest occupancy decision; mob movement excluded from dirty tracking; routine district exit is save-only | Owner/mind/client/slot weak-identity capture and Exited source audited. New RED proves failed district checkpoint falls through to unload; fix must return failure with slot still loaded. |
| Checkpoint / escrow | Capture current canonical bytes and exact authority; clean verified unload performs zero new writes; bind immutable graph before physical work | Existing checkpoint/authority/I/O tests retained. Clean-authority fixture baseline needs correction, not weakening its zero-write assertion. |
| Evacuation / abort | Move living itself; rollback exact changed chain outer-to-inner; retained roots only through owning escrow lease | Existing nested-evacuation RED: active arrival barrier vetoes exact rollback into footprint. Any repair must be exact one-move abort authority, same tick, no broad permission. |
| Single unload | Prepare -> mode -> preflight -> evacuation/seal -> ejection -> seize -> physical flag -> replacement -> detach -> metadata -> terminal cleanup | Clear-only seal and late legacy-datum retirement are now exercised; occupied clear-only control still needs execution. |
| District batch | Each global phase finishes before next; no physical flag until every reversible precheck passes; metadata after all block physical work | Whole coordinator and abort tail audited. Prephysical failures restore; postphysical failures retain evidence/quarantine. Final-loop corruption is not claimed recoverable. |
| Abort/disposal | Finalized wrappers must not reconstruct a retired registry or quarantine a clean restored container | `abort_prepared_apartment_unloads` re-enters failure resolution for finalized members: new real-escrow repeated-abort RED. |
| Terminal originals | Exact strong-pointer graph, bottom-up helpers, one non-force qdel token, whole-Destroy postcheck, immutable recovery record until all cleanup verifies | QDELETED original registration and mounted retry are GREEN. Stove/reflection/shared-particle callback ordering is separate from pointer authorization. |
| Release / pool commit | Full owner+area+physics+ignored identity checks before and after callbacks; publish unused union before exact guard retirement; restore metadata/claim on refusal | Secure release and pool prepare/normalize/finalize/cancel/recovery inspected. Retained completed qdel identities can invoke expensive CI reference search; do not drop security evidence to hide it. |
| TESTING debug / shutdown | Server-derived exact identity, named unsaved admin boundary only, normal build no debug action; shared synchronous checkpoint | Existing real legacy debug GREEN; fresh normal/TESTING compile and complete matrix still pending. No live-client claim. |

The parent received the findings and proposed grouped batch before production changes. New tests are in the
existing Task 8 pool/cleanup files; no new TG production hook or Task 9 mechanism is planned. The next bounded
RED manifest includes all helper variants, stove ordering, failed-preview return, finalized abort, routine
district checkpoint failure, existing authority/clear-only/malicious-helper/nested-evacuation controls, and
Mountainside attribution. `-Mode Compile -Label task8-forward-red-compile` is pending at this checkpoint.

#### Grouped RED runner ledger

- `task8-forward-red-compile`: DM PID 40680 / parent 56808, exit 0, 170.8425882s, 0 errors / 3 expected
  warnings; deleted 0/0/0, settled free 19,141,791,744 bytes.
- `task8-forward-red`: test-only routine-exit subsystem fixture initially inherited the global subsystem New
  registration and initialization dependencies. It disrupted Master.Initialize before any test ran. This was
  a fixture error, not production RED or an environmental fault. The fixture now follows the existing isolated
  subsystem convention: no-parent New, empty dependencies, SS_NO_INIT | SS_NO_FIRE. Exact DD PID 56392 /
  parent 41972 / isolated DMB and unique label / no children revalidated before bounded stop. Exit -1,
  100.9560628s, deleted 0/0/0, settled free 19,127,492,608 bytes.
- `task8-forward-red-isolated-compile`: DM PID 40036, exit 0, 89.7404678s, 0 errors / 3 expected warnings;
  deleted 0/0/0, settled free 19,128,987,648 bytes.
- `task8-forward-red-isolated`: exact DD PID 60920 / parent 52080, isolated absolute DMB/unique label/no
  children revalidated before stopping. Exit -1, 430.9557007s, deleted 0/0/0, settled free 19,320,606,720 bytes.
  **0 PASS / 2 FAIL prefix, not a completed 18-case run.** Known clean-authority baseline and nested-evacuation
  rollback assertions failed; subsequent owner-level teardown made no new test result for the bounded interval.
  The clean fixture now establishes its actual canonical governed floor baseline before resetting the I/O
  measurement counter; the zero-write assertion is unchanged. Temporary manifest priorities place the already
  reproduced nested rollback and real-preview cases after the new grouped regressions. No assertion is removed.

The source-forward audit additionally found the same ignored loader return in legacy `SScondos.create_room`.
That branch still needs a dedicated failed-loader regression and must not be counted covered by preview alone.
No generic movement/deletion capability was widened to address nested rollback or shared/reflection helpers.

- `task8-forward-red-ordered-compile`: DM PID 12100, exit 0, 93.5348415s, 0 errors / 3 warnings;
  deleted 0/0/0, settled free 19,310,817,280 bytes.
- `task8-forward-red-ordered`: exact DD PID 20400 / parent 47996, absolute isolated binary/unique label and
  no children revalidated before bounded stop. Exit -1, 637.148226s, deleted 0/0/0, free 19,289,653,248 bytes.
  **9 PASS / 8 FAIL, 17 of 18 cases reached.** The last nested rollback case was not reached after Mountainside
  preview teardown entered a whole-world `/obj/structure/decorative` reference search. Known clean-authority,
  five existing helper families, unanimated closet, occupied clear-only, and malicious helper controls passed.
  Expected new REDs precisely attribute inedible seed, detached USB circuit, and lazy golem snack collateral
  qdel; stove child-Exited ordering; failed-preview icon publication; repeated finalized abort; and routine
  district checkpoint fallthrough. Mountainside still fails before a prepared qdel phase, on a remaining
  `/turf/open/floor/vault/rock` coordinate, with no collateral qdel violation. This is not yet a resolved cause.

The RED-backed production batch changes only `apartment_turf_clear.dm`, `apartment_subsystem.dm`,
`apartment_save_load.dm`, and the legacy module's `condo_preview.dm`. Each new nullspace helper still passes
the original exact owner-field/location/empty-contents checks and receives an individual qdel token. The stove
listener is removed only after its exact machine/container targets are prevalidated. No generic qdel, movement,
turf or player interaction permissions changed. Routine district failure returns FALSE without unload; finalized
abort skips only already-finalized failure resolution while still disposing the wrapper; failed previews await
release before returning null.

The closet's first PASS did not exercise `door_obj`: it is created lazily by `animate_door`, not Initialize.
The strengthened regression now executes the real animation and awaits it before release. A separate legacy
create-room failed-loader test was also added; these are not claimed GREEN before execution.

The two old physical validation counter failures are fixture-accounting defects: each coordinate performs outer,
prepare, finish, and pre-callback canonicalization checks (four constant-time calls), and each deleted object adds
delete entry, authorization, post-Destroy, and completion (four). The strict assertions now require `4*N + 4`
for the three-coordinate/one-object case and `4*2` before the future-living coordinate refuses work. The separate
exactly-two full-footprint-scan assertion and all actual physical/mob identity assertions are unchanged.

`task8-forward-batch-compile` failed with four diagnostic-only parser errors: DM does not accept safe-navigation
directly after `get_turf(owner)` inside an embedded string. The diagnostic now binds a typed turf local first.
Exact DM PID 27192, exit -1, 20.392137s, two precompile warnings; deleted 0/0/0, free 19,287,887,872 bytes.
No runtime used that failed build. `task8-forward-batch-compile-fixed` is the next verification command.

Fresh concrete selection now totals 313 declarations minus 23 exact abstract fixtures minus the inactive normal
debug case = **289 TESTING cases**, with no Task 9 construction/envelope/reporting focus leakage.

- `task8-forward-batch-compile-fixed`: exact DM PID 49436, exit 0, 96.4544835s, 0 errors / 3 expected
  warnings; deleted 0/0/0, settled free 19,280,887,808 bytes.
- `task8-forward-batch`: exact DD PID 52144 / parent 24804 and isolated DMB/unique label attributed by CIM.
  **All 17 cases completed: 15 PASS / 2 FAIL**, `Shutdown complete`, `Test run failed`. Exit 27360 / wrapper 1,
  335.0179332s, deleted 0/0/0; settled free 17,845,575,680 bytes. The original seven RED mechanisms all passed.
  The strengthened closet fixture now reproduces `/obj/structure/closet -> /obj/effect/overlay/closet_door`
  collateral qdel; the new legacy create-room test reproduces publication despite a failed loader. These two
  source-proven modular fixes are now applied and await the complete matrix. No runner was killed for this run.

The full 289-case manifest has also been checked against all indexed unit-test parent-type chains: no focused
concrete parent leaks into an out-of-scope test. The temporary manifest places nested rollback and real-preview
cases after the other selected tests solely to expose more results before their known expensive failure cleanup.
Every concrete case remains selected; no assertion, CI reference tracking, or qdel control is disabled.
`task8-complete-matrix-compile` is the next command; a selected matrix is not a completed matrix.

### Complete-selection attempt and final source checks

- `-Mode Compile -Label task8-complete-matrix-compile`: exact DM PID 59568, exit 0,
  95.1803395s, 0 errors / 3 expected warnings. Deleted paths before/immediate/settled 0/0/0;
  settled free bytes 18,076,557,312.
- `-Mode Runtime -Label task8-complete-matrix`: started 09:43:05 UTC. CIM positively attributed DD
  PID 10776 / parent 53680 to the absolute isolated `apartment-task8-wave.dmb` and unique log label.
  The 289-concrete-case selection contains no Task 9 focus leakage. It reached 67 PASS / 5 FAIL (72/289)
  before CI's whole-world reference search for `/obj/structure/decorative`, two retained references.
  At 09:58 UTC it had produced no further test result for over five minutes. The reference search advanced
  through atoms and found only a non-counting garbage-queue edge; it had not completed or resumed tests.
  CIM revalidated PID 10776, parent 53680, the absolute binary/unique label, and no children immediately before
  stopping only that PID. Wrapper exit -1 / status 1, 936.3704773s; deleted 0/0/0, settled free bytes
  17,785,856,000. **67 PASS / 5 FAIL / 217 not reached; incomplete runtime and teardown, not a full-matrix pass.**

Current five exact failures (line numbers refer to the compiled source before nine diagnostic log lines were
removed; assertion text and behavior are unchanged):

| Test | Failure / attribution |
|---|---|
| `apartment_unload_transaction_order` | Stable legacy transaction returns false. The common fake save state emits an empty synthetic record for a real plating footprint; this cannot authenticate as the current live snapshot. This fixture mismatch is not permission to weaken production escrow. |
| `apartment_unload_transaction_preflight_failure` | `content_escrow_failed` precedes the intended `physical_preflight_failed` seam. Same bounded-container/fake-record setup. |
| `apartment_unload_transaction_post_physical_failures` | `content_escrow_failed` precedes the intended `runtime_detach_failed` seam. Same common setup; later phase assertions remain unexercised. |
| `apartment_debug_unload_authorization` | Authorized server-derived TESTING action returns false in this full context; earlier focused GREEN is not current full-matrix proof. It uses a real save state, so the fake-record explanation must not be assigned to it without further evidence. |
| `apartment_district_load_window_rejects_post_yield_raw_arrival` | Load rejects before publication, but failure cleanup leaves the exact raw-loc living identity at the stamp and retains/quarantines both guards. Evacuation failure is not a deletion and has not been safely repaired. |

Fresh read-only source review confirms the nested rollback limitation: ordinary occupants return through
`forceMove(captured_destination)`, whereas active arrival barriers and destination tracker leases reject living
arrival. The retained-root EVACUATING capability does not authorize the distinct occupant. A repair requires
one exact operation-bound abort move through every overlapping guard/leased ancestor, with immutable identities,
expiry/reentrancy protection and adversarial regression coverage; releasing guards or admitting all EVACUATING
movement would violate the design and was not done.

The bootstrap log in this binary still reports retained Mountainside and Dragon's Lair preview claims. A
`/obj/structure/decorative` reference search is evidence of retained cleanup state, not proof that decorative
objects caused the original pre-qdel refusal. The final real-preview diagnostic cases have not been reached.
Reflection cross-coordinate callbacks and shared particle ownership remain separate unproven coverage gaps.

Fresh baseline `git diff --stat` / core `--numstat` were compared with the necessity table above. No new TG
production edit was added in this Task 8 wave. Nine temporary `TASK8_CLAIM_PHASE` test log probes were removed;
no assertions or fixtures were deleted. `git diff --check` passed. A literal read-only indexed scan of 10,400 DM
files found ten direct statement-form raw-delete sites, all in the existing `_protect`, TGS, administrator,
failsafe, or garbage boundaries, and none in apartment/condo modules. This lexical check is not a replacement
for the macro-aware checker, and its indexed snapshot predates only this wave's module/test changes.

The temporary focused DME (including test priority overrides), the nine phase log probes, and the temporary
whole-footprint preview introspection were removed before final production compiles. The ordinary assertions,
typed failure messages, helper ownership controls and CI reference tracking are retained. Fresh source scanning
found zero `TEST_FOCUS(...)` invocations or `TASK8_CLAIM_PHASE` probes. The animated closet and legacy room-load
fixes compiled in the full selection but their GREEN runtime cases were among the 217 not reached.

Final unfocused production verification:

- `data/apartment-task8-verify.ps1 -Mode Normal -Label task8-final-normal`: DM PID 31560 / parent 11268,
  exact `dm.exe -DCBT <isolated-worktree>\tgstation.dme`; exit 0, 218.4629195s, **0 errors / 0 warnings**.
  Deleted 0/0/0; settled free bytes 18,006,085,632. A later read-only process query confirmed the PID had exited.
- `data/apartment-task8-verify.ps1 -Mode Testing -Label task8-final-testing`: DM PID 28328 / parent 4168,
  exact `dm.exe -DCBT -DTESTING <isolated-worktree>\tgstation.dme`; exit 0, 102.845512s,
  **0 errors / 1 expected TESTING warning**. Deleted 0/0/0; settled free bytes 18,091,266,048.

Only two main-plan Task 8 boxes are now checked: the real owner/guest movement tests and owner checkpoint before
the empty-area branch. Fresh `apartment_owner_exit_checkpoint` proves dirty/clean owner-with-guest, guest-with-owner,
and final-owner verification/write counts; the real allocated and nested-container variants also passed. The
remaining Task 8 boxes stay open. Earlier notes that the plan was unchanged describe their historical checkpoint.

- `data/apartment-task8-verify.ps1 -Mode RawUnit -Label task8-final-raw-unit`: wrapper-owned exact Python
  PID 49616, exit 0, 15.5969279s; **107 tests passed in 15.171s**. Deleted 0/0/0; settled free bytes
  18,082,054,144. The process finished before the later ancestry query; attribution is the wrapper's exact
  `Start-Process -PassThru -Wait` handle and explicit isolated cwd/arguments, not a guessed process name.

## Final changed-file scope

The preexisting branch/diff is preserved. This Task 8 continuation's behavioral work is module-owned; the final
source-forward batch specifically changed the following files. Earlier Task 8 cleanup work is recorded by the
preceding per-wave ledger, not represented as new Task 9 work.

| File | Change in the source-forward batch |
|---|---|
| `modular_nova/modules/condo_apartments/code/apartment_turf_clear.dm` | Exact inedible seed, USB, golem snack and closet-door auxiliary ownership; prevalidated stove child-Exited listener retirement. |
| `modular_nova/modules/condo_apartments/code/apartment_subsystem.dm` | Finalized batch abort does not resolve a retired escrow registry again. |
| `modular_nova/modules/condo_apartments/code/apartment_save_load.dm` | Routine district checkpoint failure returns failure without falling through to physical unload. |
| `modular_nova/modules/condos/condo_preview.dm` | Failed loader awaits exact release and returns no preview. |
| `modular_nova/modules/condos/condo_subsystem.dm` | Failed room loader awaits exact release and publishes no room. |
| `code/modules/unit_tests/~nova/apartment_task8_pool.dm` | Actual helper constructors/animation and failed-loader regressions; strict collateral and claim assertions retained. |
| `code/modules/unit_tests/~nova/apartment_task8_cleanup.dm` | Stove-independent finalized abort and isolated routine-checkpoint failure tests. |
| `code/modules/unit_tests/~nova/apartment_anti_grief.dm` | Authentic clean baseline fixture; exact constant-time physical-check accounting; temporary phase log probes removed. |
| `docs/superpowers/plans/2026-08-29-apartment-anti-grief.md` | Only two freshly proven owner-exit boxes checked. |
| This report | Complete forward-audit/core tables, RED/GREEN evidence, command results and unresolved acceptance work. |

No generic attack/item signal, broad qdel permission, broad movement bypass, per-item persistence adapter,
construction expansion, migration, journal, or commit/push/merge was introduced. The instance-owned
`get_save_vars()` opt-out persistence boundary and exact placement/save enforcement were preserved.

## Final Task 8 residuals and deployment decision

| ID | Exact remaining blocker | Required evidence before closure |
|---|---|---|
| T8-R1 | Nested living evacuation abort cannot restore the original occupant inside its exact leased container while every overlapping arrival guard remains active. | Repair only the exact one-operation abort authority; rerun `apartment_escrow_nested_living_evacuation_boundary` with both ordinary/force and raw-loc ancestor mutation controls, then district-union overlap and reentrancy controls. Never release all guards or admit arbitrary EVACUATING arrivals. |
| T8-R2 | Mountainside and Dragon's Lair real bootstrap previews retain claims. Mountainside was previously localized to a noncanonical rock coordinate before any prepared qdel target, without a collateral violation. | Attribute the original refusal to exact object/helper/callback state, not the later decorative GC search; pass every `apartment_real_preview_releases_exact_claim` variant with zero retained claims and no cleanup runtime. |
| T8-R3 | Raw-loc failed district load leaves living inside the quarantined stamp; current debug deload success also fails in the full context. | Prove the precise failed precondition/destination and cleanup order in post-yield and post-registration cases; do not infer fixture-only status from earlier focused GREEN. These fixtures allocate a safe turf but do not bind it as a remembered/preferred destination; fallback is a bounded random station search, so map-dependent destination availability is a concrete hypothesis, not a proven current cause. |
| T8-R4 | Cross-coordinate reflection listeners and shared particle ownership are not exhaustively proven under active machinery teardown. | Exact callback retirement/owned identity tests with hostile sibling-deletion controls; no authority inferred solely from `vis_contents`, shared refs or containment. |
| T8-R5 | Three transaction phase fixtures authenticate an empty synthetic record against a real plating footprint and fail at content escrow before their intended seam. | Use actual canonical snapshot/baseline setup for real handoff tests while keeping genuine content-I/O fault injection intact; rerun all intended phase/failure assertions. Do not replace mechanism assertions or weaken the verifier. |
| T8-R6 | No complete clean current 289-case matrix; 217 cases were not reached. The last two helper/room-loader fixes and physical-counter fixture corrections have compile but not fresh GREEN evidence. | Complete concrete selection with ordinary cleanup and reference tracking intact, plus normal-build forged debug-action runtime. Allocation/queue/retained-escrow/district-batch cases that were not reached remain acceptance work, not presumed fixed. |

Direct compiler runs above are normal/TESTING compile evidence, not the repository's complete `BUILD.cmd test`
or `BUILD.cmd lint` sequence. No broad-suite pass, live client/button visibility, actual gameplay session,
deployment identity/ACL/export isolation, hostile-concurrent bounded read or filesystem fsync proof is claimed.
Task 9's existing incomplete protocols remain untouched and are not counted as Task 8 work.

### Final macro-aware audit and cleanup boundary

`data/apartment-task8-verify.ps1 -Mode RawAudit -Label task8-final-raw-audit` launched
`python.exe -B tools/ci/check_raw_del.py` from this exact worktree. CIM attributed Python 44040 to wrapper 38800
and its unique label. At the three-minute gate both output files were still empty; CPU/working set showed active
analysis rather than a result. The first stop check refused to act because a descendant existed. Read-only
inspection attributed that descendant as Windows console host 44444, parent 44040. After revalidation, only Python
44040 was stopped; the console host exited automatically before its follow-up identity check, so no console or
unrelated process was killed. Wrapper exit -1 / status 1, **274.086691s**, deleted 0/0/0, settled free bytes
18,098,769,920. **The macro-aware whole-source audit is incomplete, not passing.** This remains a static acceptance
blocker in addition to T8-R1 through T8-R6; the 107 unit-test pass is not substituted for it.

Before artifact cleanup, CIM found zero survivors among the exact runtime/compiler/audit PIDs and worktree-bound
DM/DD/Python/Bun/Node command lines. `git diff --check` passed. Exact preflight found no tracked or nonignored files
under the task-generated `data/` and `tmp/`; both resolved beneath this worktree and contained zero reparse points.
Generated DMB/RSC/lock paths were separately verified ignored and untracked. The cleanup result is recorded below.

The full concrete selection was derived from these eleven files, subtracting the 23 explicitly abstract fixture
types and the inactive normal-build debug case (313 declarations -> 289 TESTING cases):

- `code/modules/unit_tests/~nova/apartment_anti_grief.dm`
- `code/modules/unit_tests/~nova/apartment_task8_cleanup.dm`
- `code/modules/unit_tests/~nova/apartment_task8_exact_delete.dm`
- `code/modules/unit_tests/~nova/apartment_task8_identity.dm`
- `code/modules/unit_tests/~nova/apartment_task8_load_barrier.dm`
- `code/modules/unit_tests/~nova/apartment_task8_load_integration.dm`
- `code/modules/unit_tests/~nova/apartment_task8_physical.dm`
- `code/modules/unit_tests/~nova/apartment_task8_pool.dm`
- `code/modules/unit_tests/~nova/apartment_task8_template_serialization.dm`
- `code/modules/unit_tests/qdel_post_destroy_guard.dm`
- `code/modules/unit_tests/turf_empty_guard.dm`

The temporary driver used `FORCE_MAP "runtimestation_minimal"`, included `tgstation.dme`, and focused each concrete
type rather than any inherited abstract base. Only the known nested rollback and preview cases received temporary
late priorities; all cases and ordinary cleanup remained enabled. The driver has been removed, not shipped.

Cleanup completed with native PowerShell `Remove-Item -LiteralPath` only after all nine exact targets passed
containment/reparse/tracked-file checks: task-generated `data/`, this worktree's runtime `tmp/`, the focused
binary/resource/dynamic-resource and two lock files, and final `tgstation.dmb` / `tgstation.rsc`. These ignored
artifacts are reproducible; removed raw logs are not retained outside the command/result summaries in this report.
No source, user checkout file or report was removed. Immediate and settled tracked deletions stayed **0**;
settled free bytes 18,963,812,352. `.worktrees/apartments-astra` and this report remain present.

Final `git status --short`: 48 modified tracked files (including the preserved preexisting diff) and exactly three
untracked deliverables: preexisting Task 9 construction tests, pass-4 report, and this Task 8 report. No temporary
DME remains. `git ls-files --others --ignored --exclude-standard --directory` returned no remaining ignored task
artifacts. Final `git diff --stat`: 48 files, 1,708 insertions / 239 deletions versus current HEAD (not a claim that
all those lines were authored in this continuation). Final `git diff --check` passed. No commit, push or merge.

Final decision: **DONE_WITH_RESIDUALS — do not deploy or mark Task 8 complete from this evidence.**
