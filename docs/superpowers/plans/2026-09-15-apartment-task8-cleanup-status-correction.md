# Apartment Task 8 Cleanup and Native Status Correction Handoff

> For a subsequently authorized implementation: use `superpowers:executing-plans` task by task. This diagnostic does not authorize implementation, delegation, another correction loop, or downstream execution.

**Goal:** Repair real fixture cleanup and establish identity-correlated terminal evidence without accepting retained production claims or genuine nonzero native exits.

**Architecture:** Keep production fail-closed ownership intact. Repair fixture-owned teardown in its existing owner, then make the task-local runner distinguish asserted intermediate faults from unresolved terminal state. Preview release needs its first failing predicate established before a production repair can be specified.

**Tech stack:** BYOND 516.1687/DreamMaker, DM lifecycle tests, Windows PowerShell 5.1/.NET Framework process handles, task-local JSON/log archives.

**Spec:** `docs/superpowers/specs/2026-08-29-apartment-anti-grief-design.md`; implementation plan `2026-08-29-apartment-anti-grief.md`, Task 8. Read with `2026-09-14-apartment-task8-orchestration.md`, the stable `2026-09-14-apartment-task8-warning-policy.md`, `2026-09-15-apartment-task8-fake-lava-runtime-correction.md`, and the authoritative Luna addendum at `2026-09-14-apartment-task8-luna-report.md:2292-2507`.

## 1. Decision and scope

**STOP remains correct. Task 8 is incomplete and non-deployable.** There is no justified acceptance-only change that turns the latest Focus run green.

| Evidence | Attribution and result |
|---|---|
| 17 preview release-retention records | Ordinary production bootstrap, not adversarial tests. Each loaded/rendered preview failed guarded release and returned no photo. Claims remain withheld through the normal source lifecycle; no successful retry/release evidence exists. First failing guard predicate is not recorded. |
| 3 reservation-pool refusal records | Nested-living fixture teardown releases reservations before deleting its living actors, then ignores failed normalization and erases claim metadata. Pool refusal is correct protection; fixture cleanup is defective. No subsequent successful normalization removes these quarantine entries. |
| 8 retained escrow records | Required post-physical fault-injection evidence. The bound test source asserts successful exact escrow disposal eight times before its PASS. They are resolved at the fixture assertion level, unlike the preview/pool defects. The archive lacks per-lease disposal receipts and a terminal registry census. |
| Native exit 61584 | A genuine recorded nonzero process exit, not a signed/unsigned or Windows wait-status representation of zero. Native cause remains unknown. A clean standalone baseline independently reproduced a nonzero native result, not this exact value. |
| Parser | Preview/pool scans mistake historical events for a terminal-state test in general; that conservatism does not falsely reject the current unresolved leaks. `DisposalAssertion=true` is inferred from one test PASS, not measured from eight correlated disposals. Hard-coded eight escrows and universal cold-cache rules break downstream configurations. |

Worktree only: `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`, branch `apartments`, HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. Existing dirty source, tests, runner, maps, Task 9 work and historical evidence were preserved. This continuation adds this document and a bounded standalone native-status diagnostic under `data/task8-cleanup-status-baseline-20260915/`; it changes no existing source, test, map or runner. No commit, push, merge, reset, discard, new worktree, full build/matrix, or subagent.

The frozen TESTING manifest remains **289 concrete cases = 313 declarations - 23 exact abstract fixtures - 1 inactive normal-build debug case** in the eleven previously listed files. Focus remains exactly four. Task 9 remains excluded.

## 2. Authoritative evidence binding

Use these exact archives, not a latest-directory heuristic:

```text
C = data/task8-warning-policy-compile-focus-20260915T021140747Z/
R = data/task8-warning-policy-runtime-focus-20260915T021430918Z/
B = data/task8-cleanup-status-baseline-20260915/
```

The currently preserved C archive contains result/index/gate/manifests/streams/diagnostics, **not an `outputs/` directory with retained DMB/RSC**. The prior continuation removed the live Focus DME/DMB/RSC and live log directory after archiving. Binary metadata is authenticated historical evidence, not a presently available binary for replay. The current four-case source/runner binding was checked; a future source correction requires a fresh compile and fresh runtime, never retroactive reclassification as GREEN.

| Artifact | SHA256 |
|---|---|
| C/result.json | `2601A3B55C4121A0E701CDEC7383B707DEA9A3FB286B497DD07ECF39E3982BF1` |
| C/index.json | `97075C1C4F2C2F6012A4D35E35743D67F37741093FF3DC127569F7B431011416` |
| C/compiler-gate.json | `161F94B92F73CEE11CC1CF1C370C6118D028263370201C82B96176BF2D75D4C5` |
| C/source-pre.json and source-post.json | `2CE4E815081879C2954EA3F06304026ACC02C77DF0928890B84AB54DF69E6BE4` |
| R/result.json | `50E7964DED6E6289980D3013B62E035B39749270C1F4D8AC2CED93B76405079D` |
| R/runtime-gate.json | `A0BD3C2EFE85A07271C1C991695E6A546BA08A1A776A8BCD39892D5A7DB1C0D9` |
| R/runtime-report.json | `9B329C77626A1C943A434D8A617B0FAE23D028DB1B59D130A11A2BA43CADD2EA` |
| R/runtime-logs/dd.log | `305225C3F1E29D671585981203D8E4A866241DEC6F3EFF9F43C48B27576E0FE2` |
| R/runtime-logs/runtime.log | `D06C3582D60EA458B0767F56284A7249BDE40BEBBF1963ECCF7231B1AF9B4C64` |
| R/runtime-logs/qdel.log | `F820CB1CD9AC3A451A7F52EFD4D83B59DF3EBE2408850B578CF077DB9081D5C9` |
| R/unit_tests.json | `994959404706670C5AFD0D2779C5D36C4AC3BB86A083B72CC744B7318F2BA9DF` |
| R/runtime-logs/clean_run.lk | `80587217FC582EBB6CBA647BB021E9A749F89A0474642DECCBF1E04C4991DAC7` |
| data/task8-warning-policy-run.ps1 | `09C20FFC7A7AA376B2A6528DBCC91A15193C64F0AE36A5DD01B5D54ECB85C692` |

C's native compiler PID 57208 began at `2026-09-15T02:11:51.8650793Z`; wrapper completion was `02:13:36.7917583Z`. It returned integer zero, zero stderr, zero errors, and exactly the three required configuration warnings: `PASS_WITH_BASELINE_WARNINGS`, accepted. The source manifests contain 11,270 entries with source digest `C04B04DBD25A0E263B1F7D7A23E3FA299D52F8FED82EBD1B8F0E3E2FEEE944D3`.

```text
dm.exe -full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme
DME: 369 LF ASCII bytes, BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F
DMB: 62162814 bytes, B9425B40B1D3F71BC4EF23CA68968B18F3958CEF7DED6E74E79D0A6116DD2537
RSC: 233897904 bytes, 3433445CAFF693D8D0FFAD3AB0ACE2ABA6B041B1965BACB078E3775031F1E16F
```

The wrapper selected `runtimestation_minimal`, included `tgstation.dme`, and focused only nested living evacuation, unload transaction order, preflight failure, and post-physical failures. Runtime PID 10268 used the bound DMB with `-close -trusted -verbose -params log-directory=task8-warning-policy-focus`; actual OS start was `02:14:31.3430000Z`, observed wrapper completion `02:23:25.6477493Z`, elapsed 534.5677191 seconds. Handle 2900 was cached and ownership was `root-exact-retained`; CIM authenticated the native root. Natural completion, complete streams, no timeout/internal error/stop records/remaining observed descendants, zero stdout and zero stderr. Native integer exit: **61584**.

Accounting: **4 selected / 4 persisted / 4 observed / 4 PASS / 0 FAIL / 0 unreached**. Canonical dd.log PASS lines: order 584 (10.2469 s), preflight 588 (3.86641 s), post-physical 594 (22.0125 s), nested 598 (35.5047 s). These durations cover test Run(), not all teardown. `unit_tests.json` was freshly written at `02:23:11.2990353Z` (same content hash as the prior successful four statuses, newer timestamp). `clean_run.lk` is exactly ten bytes `Success!\r\n`, fresh at `02:23:17.8917578Z`; dd.log:883 contains `Shutdown complete`. No engine burning/runtime-error markers remain. A report-only re-evaluation exited 71 and reproduced the same three rejection groups, bound to C; it did not launch a new runtime.

Runtime input snapshots retain three static files and nineteen cache files unchanged. Dragon's Lair candidate `data/condo_previews/apartment_dragonslair-bc08378e0f831f0c25d6ec988feb9e44.dmi` was absent before and after. No cache was prepared or deleted. Lower/megabuilding bootstrap continued after the four PASS records; those records are not a terminal bootstrap census.

## 3. All seventeen preview claims

Every row is a distinct ordinary startup preview, before unit-test-zone creation at `02:17:38.324Z`. Line numbers are in R/runtime-logs/runtime.log; times are UTC on September 15. Template suffixes are relative to `/datum/map_template/condo`. Coordinates are the matching template load's bottom-left in game.log, not an archived reservation ref or complete footprint.

| Line | UTC | Exact template name | Type suffix | Loaded bottom-left |
|---|---|---|---|---|
| 7 | 02:16:04.971 | Condo - Apartment | `/apartment` | 103,17,7 |
| 8 | 02:16:08.483 | Condo - Apartment (District) | `/apartment/district` | 121,17,7 |
| 9 | 02:16:11.166 | Condo - "Blueshift" Style Dormitory | `/blueshift_dorms_four` | 137,17,7 |
| 10 | 02:16:13.707 | Condo - "Snowglobe" Style Dormitory | `/snowglobe_dorms_four` | 149,17,7 |
| 11 | 02:16:16.262 | Condo - "Serenity" Style Cabin | `/serenity_cabin_four` | 161,17,7 |
| 12 | 02:16:19.570 | Condo - Cabin In The Woods | `/cabin_woods` | 169,17,7 |
| 13 | 02:16:22.619 | Condo - Suite | `/gm_condo` | 187,17,7 |
| 14 | 02:16:25.777 | Condo - Beachside | `/beach_condo` | 198,17,7 |
| 15 | 02:16:28.496 | Condo - Ocean View | `/ocean_view` | 216,17,7 |
| 16 | 02:16:31.624 | Condo - Manor Hall | `/manor_hall` | 17,26,7 |
| 17 | 02:16:34.347 | 1BR Apartment | `/district_interior/onebed_lower` | 48,24,7 |
| 18 | 02:16:37.178 | 2BR Apartment | `/district_interior/twobed_lower` | 137,26,7 |
| 19 | 02:16:40.521 | Condo - Hilbert's Hotel Room | `/hilberts_hotel` | 151,28,7 |
| 20 | 02:16:44.081 | Condo - Necropolis | `/necropolis` | 121,32,7 |
| 21 | 02:16:56.433 | Condo - Mountainside Apartment | `/mountainside_apartment` | 81,35,7 |
| 22 | 02:17:03.996 | Condo - Skyscraper | `/mountainside_skyscraper` | 198,35,7 |
| 23 | 02:17:13.274 | Condo - Dragon's Lair | `/mountainside_dragonlair` | 17,42,7 |

All use this exact record shape:

```text
RUNTIME: Condo preview retained a reservation for template 'NAME' after guarded release failed; its claim remains withheld for recovery.
```

Call chain, common to all seventeen:

1. `modular_nova/modules/condos/condo_subsystem.dm:48`: `SScondos.Initialize()` preloads all templates and asynchronously invokes `prerender_previews()`.
2. `condo_preview.dm:70,88,106`: `prerender_previews -> load_or_render_preview -> photograph_interior`. A cache miss allocates a real condo reservation, loads the actual template, applies its forced area if requested, and renders it.
3. The matching successful load records exclude the missing-bottom-left branch. These are `photograph_interior`'s final guarded-release failure at lines 128-131, not the failed-template-load message. It sets scalar `preview_failure_reason`, logs retention and returns null; it does not publish the already-rendered photo or cache it.
4. `apartment_secure_reservation.dm:1008` `release_and_qdel_turf_reservation` requires `Release(TRUE, guard) == TRUE`, empty claim metadata, then actual qdel success. The condo `Release` override dispatches to `release_apartment_guarded_reservation` at line 11. Failures preserve/restablish exact claim ownership and call `on_release_clear_failure`.
5. `condo_reservation.dm:49` quarantines the reservation and retains its server-owned arrival/delete barrier. The release-guard factory refuses an already-quarantined/retained-guard claim. Its pre-qdel signal and `Destroy(force)` refuse deleting a nonempty/quarantined secure claim. `SSmapping.turf_reservations`, `used_turfs`, and guard registrations retain ownership after the preview's local `room` variable disappears.

There is no ordinary SScondos retry queue, fire work (`SS_NO_FIRE`), or shutdown recovery override. SSmapping has no shutdown release override. Pool wiping is an explicit boundary, not automatic retry, and itself aborts on the first secure refusal. `SSapartments.Shutdown()` at `apartment_subsystem.dm:154` saves loaded apartments rather than releasing reservations; temporary previews are not active-owned apartments. Neither another preview nor the selected fixture's `tracked_reservations` adopts these startup claims.

Thus these are **unresolved production preview cleanup failures**, not logs that are expected to be cleared by normal test destruction. Ordinary world destruction finally ends the whole address space; that is not successful release, pool republication or guarded teardown. No identity-by-identity native terminal inventory was retained, so the archive cannot prove a numerical final registry census or the first failed predicate. The defensible statement is source-proven retained ownership/no recovery route plus missing terminal evidence, not a fabricated native measurement of seventeen surviving refs.

Profiler snapshots corroborate the boundary without replacing it: seventeen `photograph_interior` calls remain seventeen from profiler-20 through profiler-40; condo failure-hook calls increase 17 to 18 as test cleanup adds another refusal; secure-release commits increase 4 to 15 with fixture activity. No pool-wipe calls appear. Aggregate qdel counts do not identify a preview claim. The fact that many different templates fail suggests a shared release path, but it does not prove which guard predicate is wrong.

**Next exact diagnostic seam:** record `room` identity/load generation/frozen footprint and the first non-overwritten rejection (`secure_allocation_failure_reason`, guard `violation_reason`, active/sealed state, next/active deletion target and metadata/ignored-root predicate) at the already-existing failure path. Use the existing `apartment_real_preview_releases_exact_claim/Run()` in `code/modules/unit_tests/~nova/apartment_task8_pool.dm:482`, which already snapshots new reservations and inspects guard failure fields. Do not guess a fix, disable the guard, delete the map, substitute a trivial template, preseed cache, or force-clear retained metadata. The nine frozen real-preview cases remain real uncached load/render/release tests; none was selected in this four-case run.

## 4. All three pool quarantines: fixture teardown leaks

Each exact reason is `guarded empty refused the coordinate`. These are not selected reservation-pool adversarial tests; the selected nested-living case's body is already complete before the relevant destruction work.

| Line | UTC | Exact target | Correlation and retained outcome |
|---|---|---|---|
| 32 | 02:18:53.441 | plating at (21,17,11) | Source/chronology inference: the successful nested occupant's safe evacuation reservation. This is the only successfully moved living actor left on a safe destination. The archive lacks a movement/claim-ref receipt to prove this coordinate-to-actor join directly. Quarantine is directly observed. |
| 33 | 02:21:15.688 | structural apartment plating at (26,17,11) | `guarded_force_move` rollback fixture. game.log creates humans 2898/2899 on this turf at 02:18:29.131/.146; its lifecycle2nestedguard::7 snapshot follows at 02:18:38.794. Successful assertions leave both nested in their exact original roots on this footprint. |
| 34 | 02:22:14.130 | structural apartment plating at (41,17,11) | `direct_loc` rollback fixture. Humans 2900/2901 are created here at 02:18:43.558/.574; lifecycle3nesteddirec::7 snapshot follows at 02:18:52.771. Successful assertions likewise leave both nested on this footprint. |

The successful fixture's human 2897 is created at (233,26,7) at `02:18:24.226`, with lifecycle1nestedsucce::7 snapshot at `.273`. `apartment_escrow_nested_living_evacuation_boundary/Run()` (`apartment_anti_grief.dm:7447`) allocates its separate safe destination through `allocate_safe_evacuation_turf()` at line 2932. Its successful production evacuation moves only the mob there, leaves its persistent root on the apartment floor, consumes the return key and cancels the unchanged escrow. For each rollback variant it allocates two nested humans/two roots and two safe destinations, then asserts exact graph/location restoration. Keeping those mobs alive during the assertion is required; retaining them during reservation disposal is not.

Actual teardown order:

```text
apartment_lifecycle.Destroy() [anti_grief.dm:2482]
  resolve tracked escrows/transactions; release their guards
  restore registries; detach slot cap/layout hooks; remove test databases/etc.
  clear mob return-location keys and minds (does NOT delete those mobs)
  for each tracked reservation: dispose_tracked_reservation() [2437]
    detach its layout/shell; release retained guard; try guarded release
    on failure: clear used_turfs ownership for its frozen coordinates
    normalize_reservation_turf(turf) -- return value IGNORED
    CUT reservation lists, clear quarantine, qdel datum; return QDELETED
  parent apartment_autosave.Destroy() [1734]
    QDEL_LIST(tracked_states), QDEL_LIST(tracked_atoms), QDEL_LIST(tracked_slots)
  parent unit_test.Destroy() [unit_test.dm:92]
    final allocated cleanup
```

`normalize_reservation_turf` (`apartment_reservation_pool.dm:779`) submits/awaits pool reclamation through `SSmapping.reserve_turfs` and its normal worker. The member normalizer calls guarded `turf.empty`. `reservation_pool_normalization/prepare_turf` at line 197 sees recursive deletion targets, including nested living, and returns FALSE. The worker's `fail_reservation_pool_packet_member` at 257 removes the member's normalizing/staged ownership; `record_reservation_turf_quarantine` at 236 withholds it from allocation and records the reason. It does not destroy the living or silently mark the turf reusable.

After the fixture later deletes its actors, there is **no retry** of these failed coordinates. A failed packet does not retry itself; `finalize_reservation_pool_packet` removes a quarantine entry only when that exact turf is successfully published by a later packet (line 555). No such later call is provided by this fixture. Deleting its reservation datum is not equivalent to repairing the pool. The ignored return and subsequent list cuts erase the fixture's own claim ledger while the mapping quarantine ledger remains.

**Classification:** fixture/setup cleanup defect, not a production pool-guard defect. Source establishes the terminal leak route; the archive directly proves the three refusals but does not contain an exact final quarantine snapshot. For (21,17,11), do not turn the source/chronology inference into an asserted direct actor identity. The correction must capture the exact five actor/reservation identities and prove final set absence.

`code/modules/unit_tests/unit_test.dm:211-267` clears `GLOB.current_test`, computes/logs PASS and writes `test_results` **before** `qdel(test)` at line 267. Consequently four PASS records and persisted status zero do not establish that `Destroy()` cleaned these fixtures. The nested fixture's terminal qdel statistics include a sleeping deletion; neither sleep duration nor aggregate qdel count proves cleanup. Terminal diagnostics must preserve the fixture identity before `current_test` becomes null.

## 5. All eight escrow records: intentional retention followed by asserted disposal

All rows belong exclusively to `/datum/unit_test/apartment_unload_transaction_post_physical_failures/Run()` (`apartment_anti_grief.dm:3555`). Its loops are two real container kinds x two real post-physical failure seams x first/second trial, not eight separate concrete unit tests.

| Line | UTC | Owner | Escrow lease ID | Branch |
|---|---|---|---|---|
| 24 | 02:17:55.492 | lifecycle1datumturf::7 | `{7eaffffffff-14342-b0f9-d563-038c8dc99e39}` | legacy; first runtime detach; physical/runtime_detach_failed |
| 25 | 02:17:57.507 | lifecycle2datumturf::7 | `{7eaffffffff-14356-b0f9-d5f3-b630b1ff7699}` | legacy; second runtime detach; physical/runtime_detach_failed |
| 26 | 02:17:59.435 | lifecycle3datumturf::7 | `{7eaffffffff-1436a-b0fa-d59d-8e7fc87b508b}` | legacy; first metadata commit; metadata/metadata_commit_failed |
| 27 | 02:18:01.413 | lifecycle4datumturf::7 | `{7eaffffffff-1437e-b0fa-d5ae-15933457437c}` | legacy; second metadata commit; metadata/metadata_commit_failed |
| 28 | 02:18:03.378 | lifecycle5datumdistr::7 | `{7eaffffffff-14391-b0fb-d5bf-f2272a60cd7e}` | district; first runtime detach; physical/runtime_detach_failed |
| 29 | 02:18:05.359 | lifecycle6datumdistr::7 | `{7eaffffffff-143a5-b0fb-d5c9-7dd90367c69c}` | district; second runtime detach; physical/runtime_detach_failed |
| 30 | 02:18:07.349 | lifecycle7datumdistr::7 | `{7eaffffffff-143b9-b0fc-d5c1-2e84ea8ab1aa}` | district; first metadata commit; metadata/metadata_commit_failed |
| 31 | 02:18:15.657 | lifecycle8datumdistr::7 | `{7eaffffffff-1440c-b105-d81b-0c0104c93f8f}` | district; second metadata commit; metadata/metadata_commit_failed |

Each fixture installs the real checkpoint/escrow and injects only `fail_runtime_detach` or `fail_metadata_commit`. It asserts the real preparation parent calls, exact failure reason, phase order, quarantined container and closed unload admission. The snapshots are empty (zero objects/turfs), so the expected evidence is a deliberately retained empty escrow, not a lost occupied furnishing.

`apartment_autosave.dm:2262-2289` retains the failed operation's escrow in `SSapartments.unresolved_content_escrows`, removes active transaction ownership as appropriate, retains its physical plan and logs the owner/lease/phase/reason. This is correct production recovery behavior. The test then calls `TEST_ASSERT(dispose_retained_content_escrow(transaction), ...)` at line 3599 before qdeling each transaction.

`apartment_lifecycle/find_retained_content_escrow` at 2854 resolves exact transaction ownership or the explicitly passed owner. `dispose_retained_content_escrow` at 2869 requires a retained escrow, destroys exact originals/empty cells and holder, unregisters terminal-cleanup ownership and any still-owned active registry, removes unresolved-list ownership, marks resolved/configured FALSE/retained FALSE, clears transaction escrow/physical-plan links and qdels the escrow. It returns FALSE on failed destruction/registry release, and only returns TRUE after the resolution tail.

The bound PASS therefore demonstrates all eight TRUE disposal assertions in Run(); no early TEST_ASSERT return could skip one and produce this PASS. Profiler-40 reports exactly eight calls to this disposal helper; terminal aggregate qdel reports seventeen escrows/holders across the complete focused fixture set. These support the source/assertion interpretation but do not replace an individual terminal reference/registry census. No evidence establishes an unresolved survivor among these eight. Conversely, do not label `DisposalAssertion=true` an independently captured eight-lease cleanup receipt: it is the parser's inference from a single case result, and aggregate seventeen deletions cannot be joined to these eight IDs.

## 6. Native 61584: genuine nonzero, underlying cause undetermined

### 6.1 Exact process semantics

`data/task8-warning-policy-run.ps1:880` `Invoke-TaskProcess` launches the native executable using `Start-Process -PassThru`, hidden with redirected streams; it immediately retains `.Handle`, records native PID/start/CIM ancestry, waits on that retained process, calls parameterless `WaitForExit()` for output completion, and reads `.ExitCode` before `Refresh`, `Close` or `Dispose`. Its present path does not read `$LASTEXITCODE`, another PowerShell's status, a process ID, a thread ID, or a Unix wait word. The earlier null-handle defect is distinct from this valid integer.

Windows `GetExitCodeProcess` returns API success as BOOL and the process termination value through an unsigned DWORD output. A successful wait says the process object is signaled, not that its exit value is zero. .NET exposes that process exit value as Int32. See Microsoft's [GetExitCodeProcess contract](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-getexitcodeprocess), [Process.ExitCode contract](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.process.exitcode?view=netframework-4.8.1), [WaitForExit contract](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.process.waitforexit?view=net-10.0), and [WaitForSingleObject result contract](https://learn.microsoft.com/en-us/windows/win32/api/synchapi/nf-synchapi-waitforsingleobject).

```text
61584 decimal = 0x0000F090 unsigned DWORD = 61584 signed Int32
misreading it as signed Int16 gives -3952, still not zero
discarding all but the low byte gives 144, still not zero
WAIT_OBJECT_0 = 0 means signaled; WAIT_TIMEOUT = 258; STILL_ACTIVE = 259
None of those wait/API facts converts process exit 61584 into success.
```

POSIX `WEXITSTATUS` decoding is inapplicable to this Windows native process. Earlier 60672 (`0x0000ED00`) having a zero low byte is likewise no justification for masking. A valid signed -1 and unsigned 4294967295 have the same all-ones bit pattern; that distinction preserves failure rather than manufacturing success.

`code/controllers/master.dm:135-144` prints `Shutdown complete` after subsystem hooks. `code/game/world.dm:313-333` `FinishTestRun()` writes the test marker before `qdel(world)`. `garbage.dm`'s raw world destruction and `/world/Del()` still have native/plugin cleanup to perform afterward. The clean counter also does not replace raw runtime scanning when DEBUG is absent. BYOND's [shutdown documentation](https://www.byond.com/docs/guide/chap17.html) describes world termination, not a guarantee that any observed nonzero Windows status means success. No inspected DM source chooses 61584.

### 6.2 Bounded, native-handle clean baseline

One standalone bare-world runtime was necessary to distinguish process representation from game/apartment behavior. B/baseline.dme includes **no repository code, apartment module, rust-g or debugger/Tracy library**; it starts a 1x1x1 world, logs completion after fifty ticks, calls `del(world)`, logs entry to `/world/Del()`, and invokes the parent. It is diagnostic-only, not a replacement test/map or accepted Focus compile.

The DD binary is the exact installed binary used by R: SHA256 `D410D44CADE616CB5EF57A440A4C531EB5F6589EEB56211682D1CA6A10FF8999`. Native argv is B/baseline.dmb `-close -trusted -verbose`, same worktree cwd, hidden redirected native launch. Process was bounded to thirty seconds, authenticated with CIM and the retained handle; no game matrix or project build ran.

| Baseline native observation | Value |
|---|---|
| PID / parent / retained handle | 11388 / 2176 / 3060 |
| OS start / observed exit UTC | 02:59:28.4483185 / 02:59:34.7635526, September 15 |
| Actual host | Windows PowerShell 5.1.22621.6133, .NET Framework 4.0.30319.42000 |
| Completion / timeout | natural TRUE / FALSE |
| Same-handle Win32 wait | WAIT_OBJECT_0 = 0 |
| Same-handle GetExitCodeProcess | BOOL TRUE; DWORD **28553**, hex **0x00006F89** |
| .NET Process.ExitCode | Int32 **28553**, exact agreement with DWORD |
| stdout / stderr | 0 bytes / 0 bytes |
| World log | both exact `TASK8_BASELINE_CLEAN_WORLD_COMPLETE` and `TASK8_BASELINE_WORLD_DEL` markers; no runtime error |
| Observed native descendants | none; none after completion |

Retained baseline evidence:

```text
B/baseline.dme        E5981A1579E40BFF37450747970ADC70A04FD9F4A88F7574F88C51E03D3FCF64
B/baseline.dmb        B63FA4554CB6FF55CB84F8D755A1C1CAA5F0F453DBAE954BC32768686743AF26
B/process-evidence.json
                     92E35D9B2AC39C2E8D87BD54292FAC312A88191781E5D49807F6A3A7B9311C4D
B/baseline-world.log  E9567559BEA919049B1417BB46B4C8132EA9F5A04EE09607C3A62465CFC3072A
```

Diagnostic limitations and cleanup are material: the initial tiny DME put `log = file(...)` in a compile-time declaration and failed with one compiler error. Moving that assignment to `/world/New()` corrected the diagnostic fixture, not project source. The initial compiler's managed -1/native 0xFFFFFFFF agreement was a useful signed-status control. Corrected compilation emitted zero errors/warnings and the hashed 15,368-byte DMB; however a cross-version PowerShell `-Command { scriptblock }` wrapper stalled after the compiler exited and before its exit status serialized. **That corrected compiler's native exit is unknown**, so it is not an accepted strict compile gate. No baseline DD ran in that stalled wrapper. A separate explicit command-string invocation of Windows PowerShell 5.1 then ran the single bounded DD trial documented above.

The stalled wrapper PID 7540 was subsequently reauthenticated by executable path, parent 41568, exact decoded diagnostic command and OS start `02:57:31.7235782Z`; it had zero children. Only that owned PowerShell wrapper was terminated and its exit confirmed within five seconds. No native child or user/game process was killed. The artifact directory is preserved, not discarded.

**Conclusion:** a bare world can produce an actual nonzero native Windows exit on this installed BYOND/environment without apartment code. The baseline rules out a blanket attribution of every nonzero to apartment cleanup and rules out a .NET signed/unsigned/wait-status conversion to zero. It does not reproduce 61584, identify its native cause, prove an unhandled exception, or establish that BYOND guarantees these values are harmless. R's original retained handle is closed; a new probe cannot retrospectively sample it. Keep R rejected, and require zero or a separately authorized, evidence-backed native/environment correction before proceeding. Never force exit zero, mask status bits, bypass world deletion, or weaken repository/CI nonzero rules.

## 7. Minimal strict correction design

### 7.1 File/symbol ownership

| File / symbols | Exact intended change, only after authorization |
|---|---|
| `code/modules/unit_tests/~nova/apartment_anti_grief.dm`: `apartment_lifecycle/Destroy`, `dispose_tracked_reservation`, `dispose_retained_content_escrow`, existing nested/post-physical Run methods | Resolve leases first; dispose exact test-owned living/root graph before its reservations; check every cleanup result; preserve failed identities rather than cutting them; emit correlated assertion/disposal witnesses from existing cases. No new concrete case. |
| `code/modules/unit_tests/~nova/apartment_task8_pool.dm`: existing real-preview Run and existing pool adversarial cases | Preserve real load/clear/callbacks; capture first guard rejection and exact claim/coordinate identity; assert both intended rejection and later exact cleanup. Never remove a quarantine entry merely to satisfy the witness. |
| `modular_nova/modules/condos/condo_preview.dm`: existing failure/release tail; `condo_reservation.dm`: failure hook; `apartment_secure_reservation.dm`: actual first rejecting predicate | Observation-only UNIT_TESTS correlation if existing test observations cannot capture ordinary startup. Any production repair is conditional on identifying and reproducing the first failing predicate; no presently justified production edit is specified. |
| Existing task-test include plus `code/game/world.dm:FinishTestRun` only if necessary | A UNIT_TESTS-only final observation hook before the clean marker, after all test Destroy work and normal bootstrap are complete. Do not change core PASS timing, world/Error, counters, qdel or shutdown behavior to manufacture success. Prefer an existing final callback if available; otherwise obtain approval for this narrow observer hook. |
| `data/task8-warning-policy-run.ps1`: `Get-RuntimeLogBundle`, `Test-RuntimeGate`, `Invoke-TaskProcess`, `Invoke-RuntimeCase`, `Invoke-RuntimeReport`, runtime controls | Selection-aware exact event/terminal validation; same-handle native DWORD evidence; path-keyed complete log scanning; cache policy bound to actual successful preview operations. Preserve stable compiler warning/binary/source policy and original raw artifacts. |

Do not reorganize modules, add a parallel runtime recovery system, teach production pool cleanup to kill living, use broad registry Cut(), or globally disable reference tracking/signals. The known cleanup repair is fixture-local. A production preview repair remains a diagnostic stop, not a blank authorization for speculative changes.

### 7.2 Exact evidence contract

Add one compact task-test record stream, not a text allowlist. Each operation's scalar identity must be captured while it is alive and retained for terminal comparison, not reconstructed from a possibly reused type/name/coordinate. Use these explicit fields:

```text
Schema=1; RunId=<launch nonce>; Sequence=<strict increasing integer>
OwnerKind=bootstrap_preview|unit_test; TestPath=<exact selected path or null>
OperationId=<run-local unique serial>; Kind=claim|pool|escrow
Identity=<reservation ref + allocation/load generation, coordinate+generation, or lease ID>
FootprintHash=<canonical frozen coordinate/identity set, where applicable>
Event=begin|expected_fault|retained|resolved|terminal
Reason=<typed first failure>; ExpectedFault=<exact case/branch declaration>
Assertions=<explicit measured booleans and remaining exact identity sets>
```

The names above are the proposed schema, not existing fields in R. Observe rather than mutate the underlying registries. Keep the raw log line's archive-relative path/line number beside its parsed operation. A retained event must correlate to exactly one begin, its exact declared adversarial branch if intentional, a later measured resolution, and a post-teardown terminal absence. A successful claim release must prove no claim metadata/used-turf ownership/registered retained barrier for that identity; a pool resolution must prove exact successful normalized publication and absence from quarantine/normalizing sets; escrow resolution must prove absence from unresolved/active/terminal-cleanup registries, destroyed exact originals/holder/cells and cleared transaction references. A mere `QDELETED(reservation)` or PASS bit is insufficient.

For ordinary previews, even a later cleanup does **not** excuse a failed render/release outcome: require a successful photo and successful guarded release for every attempted non-adversarial preview. Expected rejection is permitted only for an explicitly selected adversarial fixture branch, with its invariant assertion and successful cleanup. Unknown task-owned or bootstrap retention remains rejected regardless of text matching.

Final witness occurs after every selected fixture's full parent Destroy chain, after ordinary condo prerender/bootstrap finishes and after relevant pool work drains, but before writing the clean marker/world destruction. Capture fixture identity before `GLOB.current_test` becomes null. Require exactly one final witness for RunId and every selected fixture, bounded by the authenticated native process lifetime. If bootstrap work is still active, emit incomplete/failed evidence; do not wait forever or silence it.

Do not require all SSmapping reservations globally to vanish: active normal game/district/shuttle reservations legitimately exist. Compare exact before/after ownership sets and the known legitimate owner graph. Require zero preview/temp/test-owned retained claims, zero task-created orphan/quarantined/unpublished coordinates, zero unresolved task escrows, zero lingering task barriers/tokens and no incomplete task pool packets. Any new unclassified owner/claim or missing baseline identity accounting rejects. Only checking scalar zero counts is inadequate.

### 7.3 Tasks and RED/GREEN controls

#### A. Fixture cleanup first, without changing its tested behavior

- [ ] Capture each nested fixture actor, root, reservation, safe destination and escrow identity before Run's assertions. Add after-teardown set checks to the existing case's witness; on current source, (26,17,11)/(41,17,11) and the success destination demonstrate RED through quarantine or unmatched ownership, despite Run PASS.
- [ ] In `apartment_lifecycle/Destroy`, after transaction/escrow fail-safe resolution and cap/layout teardown, clear return keys/minds as today, then qdel only captured test-owned living actors and their exact test-owned roots before releasing their reservations. Keep failure-independent cleanup for an early TEST_ASSERT return. Do not delete mobs in Run before the assertions that require exact survival/rollback.
- [ ] In `dispose_tracked_reservation`, retain the original frozen claim and track every normalization result. If normal release fails and the explicitly authorized test-only fallback is used, a FALSE return must become cleanup failure; preserve that failed coordinate/owner identity and do not report success merely because the reservation datum qdels. Cut claim ownership only for positively verified reclaimed identities. Never clear a quarantine entry directly to fake reclamation.
- [ ] Check fail-safe escrow disposal returns as well as normal in-body disposal. Emit the exact lease resolution receipt only after registry/holder cleanup succeeds; require all eight distinct IDs, not just eight records.
- [ ] GREEN requires the unchanged success/rollback/post-physical assertions plus complete measured teardown: five living actors absent, their tracked temporary claims retired, all attempted pool coordinates correctly published or otherwise exactly/legitimately owned, and no task quarantine/escrow/barrier survivor. Inject one cleanup-result failure in a disposable parser/fixture control: it must remain RED and retain the failed identity for diagnosis.

#### B. Preview release first-predicate evidence, then owner-local repair only if proved

- [ ] Capture the ordinary startup claim identities and first failed secure-release predicate using the existing module/test seams. First run a separately labeled bounded existing real-preview diagnostic only if explicitly authorized; do not turn Focus into five cases or call it the frozen matrix.
- [ ] RED must show the real loaded template, exact failed predicate/target/metadata, photo failure and unmatched claim. Distinguish invalid guard authority, retained barrier, metadata mutation, ignored-root graph rejection and actual deletion refusal; the generic retention line alone cannot choose the repair.
- [ ] If the predicate proves a task-owned production defect, propose its smallest owner-local edit with an existing exact-claim/adversarial regression. If it reveals a different content dependency or requires broader behavior changes, STOP for scope approval. No preemptive release retry, bypass guard, forced qdel, generic normalizer or template exclusion.
- [ ] GREEN must retain actual map loading/rendering, exact guarded release, no unauthorized sibling deletion and zero new retained preview claims. The base and eight derived frozen real-preview tests remain selected in the later 289-case matrix. Normal startup must also finish without any failed photo/retained preview.

#### C. Correct the task-local gate without hiding faults

- [ ] Preserve R as a permanent RED replay: 17 preview failures, 3 unresolved pool refusals and native 61584 must still reject under the new evaluator. Missing new-schema terminal witnesses on old archives are evidence gaps, not implicit success.
- [ ] Replace `Test-RuntimeGate:1531-1600`'s blanket history rejection/constant eight-record inference with the contract in 7.2. Keep exact raw runtime-error rejection. Rename the old inferred `DisposalAssertion` or explicitly report it as `SourceBoundCasePassInference`; only a correlated measured receipt may be labeled terminal disposal.
- [ ] Make expected fault declarations selection-aware. Focus requires its eight post-physical branches; normal forged-debug selection does not run that test and must not invent eight escrow requirements. Full289 permits only the exact expected branches of selected concrete cases, not arbitrary `lifecycle*` owners. RunId/operation identity, not assumed lifecycle serial 1-8, binds evidence.
- [ ] Key `Get-RuntimeLogBundle` by normalized relative path instead of `$file.Name`; require each canonical root log exactly once and scan every documented `.log`. A nested duplicate basename must never overwrite/hide root runtime errors. Reject traversal/reparse/unreadable/missing required evidence.
- [ ] In `Invoke-RuntimeCase`/runtime-input validation, retain immutable existing caches and static map/config snapshots, but bind possible new cache paths to the registered template mappath+actual map hash and a successful correlated photo/release. Current policy permits only the Dragon key and would reject legitimate recovery of the sixteen other failed previews. Reject any new uncorrelated cache artifact.
- [ ] Make Dragon cold-cache proof specific to the authorized cold Focus run. Later Full289/normal invocations must record warm/cold state honestly, not reject merely because successful Focus created its legitimate cache. Existing nine direct-photo cases already bypass cache. Do not delete/prepopulate cache files to force coverage or conceal a source failure.
- [ ] Bind test JSON and final witness timestamps to actual native OS start/completion, as well as prior-file freshness, and to the exact compile input/source/binary/runner/tool hashes. Same JSON content in a demonstrably fresh run is allowed; an old or copied witness is not. Report every selected/persisted/observed/terminal/PASS/FAIL/unreached count separately.

Required pure evaluator controls (new disposable copies, never edit original archives):

| Control | Required decision |
|---|---|
| Known selected adversarial retain -> measured exact resolve -> clean terminal inventory, exit zero | Accept cleanup dimension only; all other gates still required |
| Same retain without resolution; resolution before retain; duplicate/ref-reused lease; wrong RunId/owner/generation/footprint | Reject |
| Eight PASS-inferred escrow records but one missing disposal, duplicate lease ID, wrong branch or one terminal registry survivor | Reject |
| Unknown preview/pool/escrow record even with a clean-looking scalar count | Reject |
| Non-adversarial preview failed but later fixture forcibly cleaned it | Reject functional preview outcome |
| Nested rollback assertions pass but cleanup normalization returns FALSE or preserves one quarantine | Reject |
| All selected cases PASS, terminal witness missing/early/duplicate, bootstrap unfinished, or task pool packet pending | Reject |
| Normal-debug with no post-physical selection and no escrow faults | Do not require eight; require its own complete evidence and zero unknown leaks |
| Full289 expected negative branch exactly paired and cleaned; arbitrary additional escrow owner added | First may pass cleanup dimension; second rejects |
| Runtime error hidden in nested duplicate-basename log; missing root dd.log; unreadable log | Reject |
| New successful template cache file with exact hash/op receipt; unrelated cache addition or existing-cache mutation | First allowed; second rejects |
| Child exit 61584, 60672, 28553, -1, null, string "0", timeout, missing handle/stream/shutdown | Reject |

#### D. Preserve strict native exit accounting

- [ ] Add same-retained-handle Win32 observation immediately after natural exit, before Refresh/Close/Dispose: `WaitForSingleObject(handle, 0)`, BOOL `GetExitCodeProcess(handle, out uint)`, unsigned decimal/hex and existing managed Int32. Keep process/CIM/start/argv/hash and descendant evidence.
- [ ] Compare the two 32-bit bit patterns without narrowing: `BitConverter.ToUInt32(BitConverter.GetBytes([int]$managedExit), 0)` must equal the DWORD. Require WAIT_OBJECT_0, API TRUE, matching values and actual native zero for acceptance. WAIT_TIMEOUT/STILL_ACTIVE/API failure/mismatch is unknown/bad accounting and rejects.
- [ ] Pure controls must cover native/managed zero, nonzero, UInt32 0xFFFFFFFF with Int32 -1, missing native value, mismatched values, signaled handle with nonzero exit, timeout and incomplete output. Never interpret successful wait/API BOOL as child exit zero.
- [ ] Preserve the baseline's actual nonzero and corrected compiler's unknown status. If the next authorized process still returns a genuine nonzero after all cleanup is correct, STOP with native evidence. A separate scoped BYOND/environment investigation is required; this handoff does not prescribe an unproved engine/extension fix or an exception to zero-exit policy.

## 8. Forward acceptance order and stop criteria

This is an implementation handoff for explicit approval, not permission to begin the sequence now. Once approved, complete pure RED/GREEN gate controls and the narrowly evidenced fixture/preview correction first. Keep the existing compiler warning policy: required configuration warnings, only source-proved external baseline warnings, all task-owned/unclassified warnings rejected; do not revive warning churn.

1. Fresh exact four-case Focus compile, source-pre/source-post/binary/tool/runner binding and native zero compile status. Archive actual artifacts where policy requires, not only metadata.
2. Fresh four-case Focus native runtime under the existing 1800-second bound with ordinary bootstrap, real templates, reference tracking, Destroy, raw runtime scanning, exact terminal cleanup and native zero. Four PASS alone remains insufficient. Stop at the first new material failure.
3. Only after full Focus acceptance, run exactly the frozen 289 cases; preserve nine uncached real-preview cases and negative-path assertions. Require 289 selected/terminal results and complete cleanup, not historical Focus extrapolation. The corrected selection-aware parser must recognize only those cases' declared intermediate faults.
4. Separate forged-normal-debug runtime with `CBT+CIBUILDING`, no TESTING/CITESTING. Its absent visible button and forged-action denial require that configuration's own evidence. Do not require Focus escrow records or falsely require a cold cache after Focus; retain its ordinary bootstrap and zero native exit.
5. Pinned worktree Bun bootstrap/version 1.3.5, then the literal sequential commands `BUILD.cmd dm`, `BUILD.cmd dm -DTESTING`, `BUILD.cmd test`, `BUILD.cmd lint`, with existing bounds, environment preservation and native descendant records. Do not fall through to global Bun 1.3.13. Do not edit BUILD/Juke/CI shell error propagation to accept BYOND nonzero.

The two compilation commands cannot establish dynamic preview cleanup; BUILD test can hit real bootstrap and native exit defects. The baseline's nonzero is therefore a downstream blocker warning, not proof those unrun commands fail. All four BUILD gates, pinned bootstrap, normal forged-debug and frozen289 remain **unattempted by this continuation**. No client proof is claimed.

Stop immediately for unknown first preview predicate, ownership drift, an unpaired/unrecognized retention, ignored cleanup result, missing/early terminal evidence, remaining task-owned claim/quarantine/escrow/barrier/token, runtime error, failed/missing shutdown, source/tool/binary binding drift, missing/noninteger/mismatched/nonzero native status, a timeout, or a fix requiring new authority. No further source/build/matrix loop follows automatically.

## 9. Diagnostic verification and handoff boundary

Systematic-debugging kept first-cause evidence separate from symptoms; writing-plans structured the bounded correction and controls; verification-before-completion limits the claims to this diagnostic, not Task 8 success. Historical memory supplied lifecycle/worktree and proof-boundary reminders only; all current conclusions above were checked against the active source and exact C/R artifacts.

The exact native baseline is the only new native runtime. Its source/DMB/process log hashes and API/managed agreement are retained in B. The initial diagnostic compile failure and corrected-compile unknown exit remain explicit. The authenticated stalled helper was closed without killing a native process. No original evidence was overwritten or deleted.

Final checks: `git diff --check` exited zero; this report has fourteen balanced code fences, no trailing whitespace and no unresolved plan placeholders. All sixteen inspected production/test source hashes match C/source-pre.json, and the existing runner still has its bound hash. Eight final key archive/baseline/runner hash checks passed; fresh raw-log recount is exactly 17 preview / 3 pool / 8 escrow records. The baseline JSON independently rechecks API TRUE, wait zero, native 28553 equal to managed 28553 and stderr zero. Branch/HEAD match the header. Owned diagnostic PIDs 7540, 11388, 2176 and 24676 are absent; the only command-line match in the final census was the census shell itself, not a surviving diagnostic child.

No raw-delete suite, project compile, full runtime, matrix, BUILD/lint or client test is claimed by this diagnostic. Required handoff remains: **diagnostic complete; implementation not performed; current Focus rejected; Task 8 non-deployable.**
