# Apartment Task 8: Dragon's Lair runtimes and native exit correction handoff

Date: 2026-09-15. Status: **CONTENT ROOT CAUSE ESTABLISHED; CORRECTION NOT IMPLEMENTED; NATIVE EXIT CAUSALITY UNRESOLVED.**

Worktree: `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`; branch `apartments`; HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`.

## Decision

The 24 engine runtime headers are twelve failed burning-component installations, each reporting two errors. The twelve targets are mapper-authored rocks and railings on six fake-lava coordinates in the real Dragon's Lair condo template. Every stack is inside ordinary startup preview loading, before the first focused unit test. This is an existing content/capability mismatch exposed by the real apartment bootstrap, not a nested-evacuation fixture failure or a Focus-only map injection.

The smallest bounded correction is to give the eight decorative object definitions in four reused Dragon's Lair map palette entries explicit `LAVA_PROOF` resistance. Those eight definitions instantiate the twelve failing objects. Preserve their intentional `uses_integrity = 0`, appearance, density and position. This fixes the invalid environmental input at its map owner without changing real lava, generic fire/component contracts, apartment permissions, or fake-lava behavior for every other user.

**Do not accept native exit 60672.** It is an authenticated, naturally completed native nonzero status. Source and CI evidence rule out treating it as this repository's ordinary successful unit-test convention. They do not establish whether the twelve failed component constructions contributed to a later engine/extension shutdown fault. No known-clean, non-apartment DreamDaemon runtime archive exists in the scoped worktree. The exact native cause therefore remains unknown; removing the map defect is not proof that this exit is repaired.

There is also an accounting defect: this configuration can write `clean_run.lk = Success!` despite engine runtimes, and the task runner does not mechanically enforce all documented cleanup requirements. Preserve the strict raw-runtime and integer-exit checks and strengthen the missing checks. The present run remains rejected independently for its 17 failed real-preview releases and three unresolved pool refusals. Eight intentional post-physical fault logs are a different, source-attributed category, detailed below.

## Scope and binding guidance

Read completely: the anti-grief design; Task 8 of its implementation plan; the fixture-capability correction; the stable warning policy; the orchestration ledger; and the authoritative Luna addendum beginning at line 2091. The latest compile/runtime archives were inspected directly. Earlier reports supplied historical comparisons only.

This diagnostic changes only this document. No source, test, runner, map, parent checkout or Task 9 edit; no new worktree, native compile/runtime, build, matrix, commit, reset, deletion or subagent. The systematic-debugging skill guided the ownership/call-chain analysis. Verification-before-completion limits completion to this handoff, not implementation or native acceptance.

## 1. Authenticated latest evidence

Use these exact immutable archives, not an older accepted binary:

```text
data/task8-warning-policy-compile-focus-20260915T003334923Z/
data/task8-warning-policy-runtime-focus-20260915T003627651Z/
```

Abbreviations below: `C` = compile archive; `R` = runtime archive; `dd`, `runtime`, `game` = files under `R/runtime-logs/`.

| Artifact | Bytes | Fresh SHA256 |
|---|---:|---|
| C/result.json | 4067 | D4BEEEBA7D74F4C5CCE7A77AB7A85AFA21307C5BEC9B8E0BC0C8CDEFE528BB0B |
| C/compiler-gate.json | 8230553 | 4BBFBC7E21A3FAA9E6BBD0CE1667146282A4A733641C8C932771A6F3083351A6 |
| C/source-pre.json and source-post.json, each | 3047575 | 0FDCA181689540757B6661172B121AB070A36B4146FAC27E183935447E978916 |
| C/outputs/task8-runtime-correction-focus.dme | 369 | BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F |
| C/outputs/task8-runtime-correction-focus.dmb | 62162814 | B9425B40B1D3F71BC4EF23CA68968B18F3958CEF7DED6E74E79D0A6116DD2537 |
| C/outputs/task8-runtime-correction-focus.rsc | 233897904 | F59F1DE105DC9B7B4CC9604182582CBA18DB16022E44C1F5E08F54B658273ECF |
| R/result.json | see archive | CAAC40076C6A782A87AC51F1EBB44BDD3B654CDAF07304AAC9BFCA4611338BCD |
| R/unit_tests.json | 657 | 994959404706670C5AFD0D2779C5D36C4AC3BB86A083B72CC744B7318F2BA9DF |
| R/runtime-logs/dd.log | 105777 | 74289321FB16B9A2C734A9B7E2A34E0C5D9843C3974AD012C28565D6A9F780FA |
| R/runtime-logs/runtime.log | 5324 | F1595E72C7ADFDAB3AFC4FD1B01E2CA7C88AA1A9AD55355334AE60096E4B62AA |
| R/runtime-logs/game.log | see archive | AEECDBB119E5D940783CCC6D79F1D6B0FC34D26FE831130B210F0609938C029A |
| R/runtime-logs/clean_run.lk | 10 | 80587217FC582EBB6CBA647BB021E9A749F89A0474642DECCBF1E04C4991DAC7 |

The latest Luna addendum prints the compile `result.json` hash with one missing `E` near its start. The fresh 64-character hash above is authoritative; no artifact was rewritten.

The source inventories contain 11,270 records and the same recorded digest `129B30F7F4AC1ABC0709DBDF54EF8DC032F145995E204A29F5F37321F855C3AA`. This audit independently matched fourteen relevant current files against their exact archived records: fake lava, Dragon's Lair DMM, burning/component constructors, lava/turf initialization, object fire handling, world shutdown, compile options/error handler, condo preview/subsystem/templates, and unit-test execution. This is a focused source check, not a new full-inventory run.

The task runner remains SHA256 `03782017163836D0E787A4315AE33ACF7B492372668C6CE5C03668C9B73D99FE`.

### Process and chronology

All times below are UTC unless explicitly stated. `EndedUtc` is the runner's recorded completion observation, not a separately captured OS exit timestamp.

| Event | Exact recorded time/evidence |
|---|---|
| Compile wrapper observation starts | 2026-09-15T00:33:46.59256Z |
| dm.exe PID 60752 OS start | 2026-09-15T00:33:46.9489631Z |
| Compile completion observation | 2026-09-15T00:35:23.7448391Z; exit 0; 0 errors, 3 required configuration warnings |
| Runtime wrapper observation starts | 2026-09-15T00:36:27.6902506Z |
| dreamdaemon.exe PID 18084 OS start | 2026-09-15T00:36:28.0294806Z |
| Prior Skyscraper preview release refusal | 00:39:06.183, runtime:22 |
| Dragon's Lair load completion | 00:39:10.448, game:85; bottom-left (35,38,7) |
| Dragon's Lair preview release refusal | 00:39:15.818, runtime:23 |
| Unit Tests Zone loaded | 00:39:41.973, game:93 |
| First phase-test saved fixture | 00:39:45.461, game:95 |
| Nested success / guarded / direct-loc fixture saves | 00:40:26.362 / 00:40:40.985 / 00:40:55.294, game log |
| Pool refusal observations | 00:40:56.226 at (21,17,11); 00:43:13.190 at (26,17,11); 00:44:10.863 at (41,17,11) |
| unit_tests.json last write | 2026-09-15T00:45:07.1151173Z, archived runtime-gate record |
| Round ended / reboot announcement | 00:45:07.213 / 00:45:12.906, game log |
| Subsystem shutdown completed | dd:1495; no timestamp on this line |
| Native completion observation | 2026-09-15T00:45:20.5817554Z; elapsed 532.8915048 seconds; native exit 60672 |

**The 24 error headers have no individual timestamps.** They are dd:568 through dd:1155, with the final stack ending at 1178. The source orders all of them during `initTemplateBounds()` before the load-completed message. Sequential preview traversal places them after the previous template's refusal. Thus their defensible wall-clock bound is **00:39:06.183 < errors <= 00:39:10.448**, not 24 invented millisecond timestamps. The initial log startup header uses local EDT (20:36 on September 14), while subsequent structured logger timestamps use UTC (00:36 on September 15); this is not a second run.

The process record has `HandleCached=true`, `Ownership=root-exact-retained`, completed streams, empty stdout/stderr, no internal error, no timeout, no stop records and no remaining descendants. The runner rejected the run with two reasons: raw `runtime error` present, and native nonzero 60672. Its own rejection exit is distinct from the daemon's native status.

## 2. Exact map origin and call path

`modular_nova/modules/condos/condo_templates.dm` registers `/datum/map_template/condo/mountainside_dragonlair` with `modular_nova/modules/condos/_maps/apartment_dragonslair.dmm`. The map is 32 by 27 by 1. Its palette and grid were parsed with **case-sensitive** keys: `MD` and `md` are different models. Using a PowerShell case-insensitive hashtable would falsely attribute another tile.

Each following tile contains exactly two direct `/obj/structure/decorative` instances: one named `pile of rocks`, one named `railing`. Both set `uses_integrity = 0`; neither sets lava immunity. The map gives the railing density 1 and deliberately treats both as decoration.

| Palette key / definition line | Local map coordinates | Actual preview coordinates | Failing objects / error headers |
|---|---|---|---:|
| zt / 1803 | (3,23,1), (15,23,1) | (37,60,7), (49,60,7) | 4 / 8 |
| MD / 2708 | (4,23,1) | (38,60,7) | 2 / 4 |
| Oj / 2797 | (5,23,1), (17,23,1) | (39,60,7), (51,60,7) | 4 / 8 |
| yt / 1679 | (16,23,1) | (50,60,7) | 2 / 4 |

The translation is `(world_x,world_y) = (34 + local_x,37 + local_y)`, matching every raw stack coordinate. Each object occurs once in an initial turf `Entered()` call and emits the two distinct error headers; these are not 24 separate objects or repeated periodic burning ticks.

Production call chain, represented fully in dd:568-618 and repeated for the remaining eleven objects:

```text
SScondos.Initialize()
  -> INVOKE_ASYNC(prerender_previews)
  -> load_or_render_preview(mountainside_dragonlair)
  -> photograph_interior(template)
  -> load_condo_template(..., apply_apartment_turf_change_options = FALSE)
  -> template.load(bottom_left = (35,38,7), centered = FALSE)
  -> initTemplateBounds()
  -> SSatoms.InitializeAtoms(areas + turfs + movables)
  -> fake_lava.Initialize(mapload = 1)
  -> turf.Initialize(): Entered(existing_content, null)
  -> lava.Entered() -> burn_stuff() -> can_burn_stuff() -> do_burn()
  -> decorative.fire_act(0, 1000)
  -> AddComponent(/datum/component/burning)
  -> burning.Initialize(): uses_integrity false -> stack_trace + COMPONENT_INCOMPATIBLE
  -> component.New(): incompatibility stack_trace, qdel rejected component
```

Relevant source contracts:

- `code/game/turfs/turf.dm:164-165` calls `Entered()` for mapped contents during turf initialization. `map_template.dm:107` initializes areas, turfs, then movables; the decorative map overrides already exist. Their false integrity setting is not an initialization race.
- `modular_nova/modules/ghostcafe/code/ghostcafeturf.dm:1-10` sets fake lava's damage, firestacks and temperature damage to zero, but does not override the inherited burn decision or burn operation.
- `code/game/turfs/open/lava.dm:282-296` regards an ordinary grounded `/obj` without `immunity_resistance_flags` as burnable. Fake lava's immunity mask is `LAVA_PROOF`.
- `lava.dm:323-343` sets `FLAMMABLE`, clears `FIRE_PROOF`, caps fire armor and calls `fire_act(temperature_damage,...)`. Zero temperature does not skip this operation.
- `code/game/objects/obj_defense.dm:130-142` skips direct temperature damage when temperature is zero but still adds burning when the object is flammable and not fireproof.
- `code/datums/components/burning.dm:16-22` correctly rejects an atom without integrity. The subsequent incompatibility error is `code/datums/components/_component.dm:49-54`. The second error is the caller's response to the first rejection, not another root cause.

Do not weaken the component's integrity precondition, turn these decorations into destructible integrity objects, or skip generic fire/component work globally to satisfy this map.

### What apartment work causes and exposes

The real cold-preview path causes the map to be instantiated. It therefore exposes the mismatch in startup and in an actual room load. It does not manufacture the invalid object flags. The selected nested/phase fixtures have not started when these stacks occur, and none occurs in escrow, receipt, barrier, teardown, or leased movement code.

The first sixteen preview-release refusals precede this map's errors, so those refusals cannot all be a cascade from burning. Dragon's Lair's later refusal is correlated but lacks its first guard predicate; the archive does not prove burning caused it either. A failed guarded release returns no photo, so that attempt cannot populate a successful preview cache entry. The cold rendering path is proven by the stack even though no prelaunch cache inventory was archived.

## 3. Baseline and Focus composition

### Pre-task source comparison

Pre-task commit: `680c0df7596d5e873db62bbf27d67c259bed6763`. These raw blobs are identical at pre-task, HEAD and in the current worktree:

| File | Raw Git blob / current SHA256 |
|---|---|
| ghostcafeturf.dm | dcfaaaed60009b8218cd3eb9c3a5d6d03dbafcdf / E79D9B3CC245786EEC29358F28D522710035DC93139D5A05DA6FAFF195B9D37C |
| apartment_dragonslair.dmm | 8fe16822a472dfa2adc3a5cbbfc8eadffc1bb3d0 / C364D222EC24E6719D7F5C8A50CAC8D1133ECE72E86532FF198BDF90ADFC060A |
| burning.dm | bd011537bcce46088c8d89bd24d2ce8af3a0efdd / EE87439A49FAB9D8FCC8D51A07D6B54597A94D2C853495F7DEECD35BDB363CD5 |
| code/game/world.dm | 930a19f7f22428145a36be8e5be15855d50b0cc9 / 82088681E73490A269D536ABDC130661D9F6A5DCA40100F3F47849763AC60434 |
| code/_compile_options.dm | 222e5124dea18efde07384519a5643a9d5ed2d72 / 3E233D4CF8B44E4B2ED0AA0C868002C5F8127DE4417C37F16E64823577953357 |

The complete pre-task-to-current diff of `lava.dm` changes only the apartment `ChangeTurf` callback forwarder; its burn/Entered code is unchanged. The `obj_defense.dm` changes are singularity/pre-deconstruction guards; its fire path is unchanged. `turf.dm` has no pre-task diff. The apartment branch has changed component qdel compatibility and guarded teardown, but component rejection happens before that cleanup and is already dictated by the unchanged map and burn path.

### Archived runtime comparison

| Retained run | Engine headers | Burning rejection pairs | Observed case bodies | Shutdown |
|---|---:|---:|---|---|
| data/logs/task8-cosmic-R-focus/dd.log | 57 | 12 | 0 PASS / 4 FAIL | yes |
| warning-policy 20260914T212042377Z | 28 | 12 | 0 PASS / 4 FAIL | no |
| warning-policy 20260914T234740135Z | 24 | 12 | 3 PASS / 1 FAIL | no |
| latest 20260915T003627651Z | 24 | 12 | 4 PASS / 0 FAIL | yes |

The older Task 8 finish report also records 24 decorative/burning errors on Runtime Station, with native exit `-1073741819` after shutdown (lines 315-320). Pass 4 reports a different nonzero native exit, 30416, with the same pre-existing content errors. These are useful historical reports, not current clean baselines. The retained cosmic R native record has exit 27008. No fixed return-code mapping to twelve component failures or 24 error headers is established.

**Clean/non-apartment comparison limit:** hidden-inclusive enumeration found four real DD logs in this worktree, all apartment runs with these errors. The existing successful 0/7 process controls are PowerShell controls, not DreamDaemon controls. There is no archived clean non-apartment native executable/log/status tuple to compare. Pre-task source equality and normal CI source patterns cannot be relabeled as a native control experiment. This missing comparison is a residual of this bounded diagnosis.

### Actual Focus input

```dm
#define FORCE_MAP "runtimestation_minimal"
#include "tgstation.dme"
TEST_FOCUS(/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_order)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_preflight_failure)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_post_physical_failures)
```

Native compile: `dm.exe -full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme`, BYOND 516.1687. Native runtime: `dreamdaemon.exe task8-runtime-correction-focus.dmb -close -trusted -verbose -params log-directory=task8-warning-policy-focus`.

The wrapper includes the complete normal repository source, including condos, apartments, ghostcafe, all unit-test definitions and inherited Task 9 definitions. Focus modifies only the four execution flags, after includes; it does not remove subsystem startup or map-template registration. The actual compile includes `interface/skin.dmf` and normal `CentCom.dmm` via `_maps/_basemap.dm`; it does not define `MINIMAL_CENTCOM`, `ALL_MAPS`, `ALL_TEMPLATES`, `NOVA_TEMPLATES`, `DEBUG`, or `CITESTING`.

`SSmapping` uses the forced name to load `_maps/runtimestation_minimal.json` at runtime. Its station file is `_maps/map_files/debug/runtimestation_minimal.dmm`, with one space-ruin level and the configured unit-test map skips. That station DMM has no fake-lava or decorative match. Mining, ruins, shuttles, ordinary condo previews and districts are still loaded; the game log proves this. The offending DMM comes from the real condo template registry, not from the station footprint. Thus substituting another runtime station, removing the Dragon's Lair template, forcing cached previews, skipping initialization or changing test priority would not repair the input contract while retaining the required coverage.

The archived source inventory covers DMM/DM/DME/DMF sources but not every runtime configuration JSON or preview-cache input. The current map JSON plus observed selected-map logs support this description; no historical before/after JSON/cache inventory is claimed. Capture those relevant runtime inputs in the next run.

## 4. Why Shutdown complete and Success do not settle exit 60672

`code/controllers/master.dm:135-144` prints `Shutdown complete` after calling subsystem shutdown hooks. The process still has to finish the unit-test shutdown and native teardown afterward.

`code/game/world.dm:313-333` decides `Success!` from `GLOB.total_runtimes`, `GLOB.failed_any_test`, and the existence of the log directory. It then sleeps zero and calls `qdel(world)`. `Reboot()` calls it after subsystem shutdown. The world branch in `qdel()` (`garbage.dm:354-366`) directly deletes the world before any newly added apartment datum/movable guards; that branch is unchanged from the pre-task baseline. `world/Del()` still cleans Tracy/Debugger and calls its parent. None of these paths deliberately chooses numeric 60672.

`GLOB.total_runtimes` increments only in `/world/Error()` under `USE_CUSTOM_ERROR_HANDLER`. That define is conditional on `DEBUG` near the beginning of `_compile_options.dm`. The exact Focus flags do not enable DEBUG. Consequently the standard engine logs the 24 errors directly to `dd.log`, without incrementing that custom counter. All four assertion bodies succeeded, so the later world-level clean marker is consistent with the source's incomplete counter. It is **not evidence that those errors are harmless**, and adding DEBUG solely to change the gate is not this correction.

The repository does not authorize a successful nonzero status: `tools/ci/run_server.sh` runs DreamDaemon under `set -euo pipefail` before reading the clean marker. `tools/build/build.ts:302-318` awaits DreamDaemon before reading it; its normal executor rejects nonzero exits. These are source baselines for intended acceptance, not a Windows BYOND return-code guarantee.

60672 is `0x0000ED00`, not the separately observed Windows access-violation status `0xC0000005`. A read-only Application Error/WER query for 00:45:00-00:46:00 UTC found no event 1000 or 1001. Absence of a WER record does not establish a clean exit or exclude an engine/extension fault.

Therefore:

- Proven: the run finished its DM subsystem shutdown and test JSON, and the retained native process reported a nonzero integer with no task-runner timeout or termination.
- Ruled out as an acceptance rule: "all successful BYOND unit tests normally return 60672/nonzero" or "Shutdown complete makes native status irrelevant."
- Unproved: burning errors caused this status, apartment code caused it, or the value is an innocuous native teardown artifact. The archive contains no native call stack or successful non-apartment control to decide among these.

Keep the current rejection. Do not replace `qdel(world)`, force `shutdown()`, normalize/ignore the low word of the status, reuse a zero wrapper exit, or permit selected nonzero values. If the corrected map run still exits nonzero, stop before downstream gates. A later bounded native investigation needs an authenticated clean control on the same installed BYOND/launch path and, if that control succeeds, evidence from the full game's post-shutdown engine/extensions. Small isolated controls may distinguish plain world deletion, explicit shutdown and a deliberate runtime, but cannot by themselves certify the full repository's shutdown. None was created or run here.

## 5. Test order and remaining cleanup evidence

The DME lists nested first, but execution enumerates types and applies the priority comparator (`unit_test.dm:411-444`). These four inherit default priority. Exact observed terminals, in order:

| dd line | Concrete case under /datum/unit_test/ | Body duration |
|---|---|---:|
| 1196 | apartment_unload_transaction_order | 9.45898s |
| 1200 | apartment_unload_transaction_preflight_failure | 4.00098s |
| 1206 | apartment_unload_transaction_post_physical_failures | 21.45s |
| 1210 | apartment_escrow_nested_living_evacuation_boundary | 35.7648s |

The unit runner records the case result before `qdel(test)`; final JSON is written only after the test loop returns. Thus this latest run proves **4 selected / 4 JSON terminals / 4 PASS / 0 FAIL / 0 unreached** and completion of the unit loop. It does not prove cleanup invariants or global runtime success. The three phase cases retain their repeated legacy/district loops; the nested case reached its normal, guarded-ancestor and direct-loc branches without assertion failure.

Classification of the independent evidence:

| Evidence | Classification / consequence |
|---|---|
| 24 engine burning headers | Existing production map/content mismatch; bootstrap exposes it; reject until corrected |
| 17 preview retained-claim messages, 00:38:07.252-00:39:15.818 | Actual apartment preview-release failures; most precede burning; no baseline allowance and no success claim |
| 8 retained fault-escrow messages, 00:39:58.621-00:40:18.134 | Intended injected failed operations in the post-physical test: 2 container kinds x 2 phases x 2 repetitions; source asserts typed failure, quarantine and `dispose_retained_content_escrow()` before PASS at anti:3599 |
| 3 pool refusals at the coordinates/times above | Unresolved cleanup defects; timing near nested setup/cleanup is insufficient exact owner/first-predicate attribution |
| Success marker despite engine errors | Existing world counter/configuration gap; raw error gate is necessary |
| Runner ignoring preview/pool failure text and clean-marker freshness | Task-local gate incompleteness; historical rejection remains valid, but a future zero-error/zero-exit run could be wrongly admitted |
| 60672 | Native nonzero, cause unresolved; separate hard stop |

The eight deliberate failed-operation logs are not engine exceptions and are not evidence of eight surviving escrows after PASS: the existing case explicitly verifies their disposal. Keep their exact owners/phases and assertions in the evidence. Never grant a text-based exception to a runtime because it occurs during a negative test. A mismatched count, unexpected owner/phase or failed disposal is a new failure. Do not combine these with the spontaneous preview/pool defects or erase them from logs.

## 6. Exact correction handoff

### A. Production content correction: one DMM, eight assignments

File: `modular_nova/modules/condos/_maps/apartment_dragonslair.dmm`.

In each palette entry `yt`, `zt`, `MD`, `Oj`, add `resistance_flags = 1` to **both** direct `/obj/structure/decorative` property blocks. Preserve every other key, property, model ordering and grid coordinate. Example property insertion:

```diff
 /obj/structure/decorative{
     anchored = 1;
+    resistance_flags = 1;
     name = "pile of rocks";
```

Repeat for the corresponding `railing` block in that same palette entry. DMM uses numeric flags; `code/__DEFINES/_flags.dm:206` defines `LAVA_PROOF` as `(1<<0)`, numeric 1. The base atom resistance is NONE, and the `/obj` and `/obj/structure` declarations add no other resistance bits here. There is no existing map override to discard. Recheck that before editing if the source has changed.

This keeps the mapped objects in the existing `can_burn_stuff()` immunity branch before `do_burn()` mutates flags or requests a component. Do not add FIRE_PROOF alone: lava explicitly clears it. Do not change `uses_integrity` to TRUE: that makes decorative architecture damageable. Do not remove the objects/turf/template, cache around the load, or add a runtime allowance.

This narrow content fix deliberately does not decide whether all fake lava should be completely inert. Zero numeric temperature still permitting ignition is a broader inherited fake-lava semantic concern. A `fake/do_burn()` no-op would change all uses, including generic CentCom and the midround-traitor template. A generic `uses_integrity` check in all lava/fire code would also change unrelated behavior. Neither larger change is required to repair these twelve explicitly non-integrity mapped fixtures. The existing burning-component contract stays strict.

### B. Task-local runtime gate: enforce the already documented contract

File: `data/task8-warning-policy-run.ps1`. Relevant symbols: `Invoke-RuntimeCase`, `Test-RuntimeGate`, `Get-RuntimeLogText`, and `Invoke-RuntimeReport`.

Preserve the stable compiler-warning policy without another warning experiment. Changes to this runner require fresh controls and a fresh accepted compile bound to its new hash before any runtime.

Required corrections:

1. Require the exact selected JSON key set and numeric status values; do not coerce absent/null/string status to integer zero. Reject duplicates, extra/missing cases and malformed result records. Cross-check exactly one matching canonical DD terminal per selected case and status. Keep observed and persisted accounting separate when JSON is absent.
2. Require fresh, exact `Success!` content in `clean_run.lk`, in addition to ordinary subsystem shutdown, raw-log scanning and native status. Reject a missing/stale/malformed marker; a marker never overrides an error, unknown cleanup event or nonzero exit. Preserve the prior `unit_tests.json` and also ensure a stale unchanged prior result cannot become new evidence.
3. Fail on incomplete/unreadable required logs, uncompleted streams, failed ownership, internal/fatal process errors and unexplained file/source drift. `Get-RuntimeLogText` currently catches every read failure and discards it; required dd/runtime/tests logs must not silently disappear. Scan documented textual logs with paths/line numbers; profiler payloads are not a substitute for those logs.
4. Add explicit structured rejection for actual preview-release retention and pool quarantine/refusal evidence. Do not allowlist apartment/task-owned or unknown engine runtimes. Record the eight intended injected failed operations separately with their exact fixture ownership, phase and successful disposal assertions; do not suppress their raw records or create a broad message-pattern exception.
5. Record relevant runtime map JSON/config and preview-cache presence/hash before launch, and the same relevant inputs afterward. Require the Dragon's Lair candidate cache key absent for this cold-load gate, or record a separate uncached real `photograph_interior()` proof using the existing concrete preview case. Never prepopulate the cache to avoid this defect. Preserve user cache files; no recursive cache deletion.
6. Keep exact retained process identity, hidden launch, bounded timeout/owned cleanup, integer native exit zero, stderr/fatal checks and matching accepted source/DME/DMB/RSC identities. `Invoke-RuntimeReport` must evaluate the original run's bound compile/input context, not silently associate archived logs with whichever compile is latest now.

The correction must reject the archived latest run even if an in-memory control changes 60672 to zero or supplies `Success!`: its engine errors and unresolved cleanup events remain. It must also reject a control with engine errors removed but the preview/pool failures retained. These are offline evaluator controls, not replayed native successes. Test missing/null/string status, duplicate/extra terminals, stale JSON/clean marker, unreadable log, stream/ownership failure and native nonzero independently. Do not modify archived raw artifacts for controls.

### C. Existing real-preview coverage

Keep `/datum/unit_test/apartment_real_preview_releases_exact_claim/mountainside_dragonlair` in the frozen matrix (`apartment_task8_pool.dm:472`). Its inherited Run at 482 calls `SScondos.photograph_interior()` directly, bypassing the image cache, and asserts a photo, zero new retained claims and no unauthorized sibling deletion. No new concrete case is needed. Any supplemental scalar observations belong to that existing case and must preserve its actual load/release and failure-independent cleanup.

The four-case Focus selection must remain four. Its ordinary cold bootstrap already loads the offending map, so do not add a fifth TEST_FOCUS merely to hide uncertainty in the acceptance counts. Record the exact DMM palette/grid check as the content RED/GREEN witness. The existing preview case can be run as a separately labeled bounded diagnostic if specifically selected; it does not replace the four-case gate or count as the full matrix.

## 7. RED, GREEN and stop criteria

### Already established RED

- The archived accepted compile/source map produces the exact twelve burning incompatibilities and 24 headers at six proven coordinates before any selected test.
- Case body outcomes are 4 PASS, but native runtime/cleanup acceptance is rejected.
- Static content RED: the four named palette entries each contain two `uses_integrity = 0` direct decorations without `LAVA_PROOF` on fake lava. No source reversal or another heavy RED run is necessary.

### After the bounded content/gate correction

1. Prove the DMM diff is exactly eight lava-resistance assignments; case-sensitive grid and object counts, positions, names, visuals, density and integrity settings remain equal. There are six affected tiles/twelve objects. No broader type/behavior or fixture assertion changed.
2. Pass the task-runner's retained-handle/process controls, stable warning parser controls, and the added runtime-gate rejection controls. Freeze the exact runner, map and source inputs.
3. Compile the existing four-case wrapper once through the established approved native path and stable warning policy. Use fresh immutable evidence/output paths and the existing 900-second compile bound. A changed runtime DMM need not change DMB bytes; fresh compilation and matching full recorded input identities still matter.
4. Only after compiler acceptance, run the four-case native Focus with the existing 1800-second bound, normal bootstrap/preview/reference tracking/Destroy intact. The changed DMM hash naturally creates a new preview cache key; document its absent/present state without altering caches.
5. Mechanism GREEN requires the same real Dragon's Lair load, all twelve targets covered by the corrected palette entries, **zero** invalid burning installations/engine runtime headers from this path, and four unchanged passing case bodies. A cache hit, skipped load, map replacement or disabled burn handler is not this evidence.
6. Full Focus acceptance additionally requires matching four JSON/DD terminals, zero unexpected engine errors, zero unresolved preview/pool/cleanup defects, verified expected fault disposal, a fresh clean marker, completed authenticated process/streams and native integer exit **0**. Mechanism GREEN alone is insufficient.

**Stop at the first remaining material boundary.** In particular, map-error disappearance with nonzero native exit is an unresolved shutdown/process failure; map-error disappearance with preview/pool refusals is unresolved apartment cleanup. Report both if both remain. Capture existing scalar guard/claim/first-predicate evidence where already available, but do not improvise another allocator/preview/escrow repair or widen permission. Do not classify those errors as baseline noise. This handoff does not claim either remaining defect will disappear after the map edit.

The worktree currently provides no clean native control for 60672. If none can be recovered within the authorized evidence scope, leave its cause explicitly unknown and preserve the hard gate. Additional native control or engine/extension diagnosis is a separately bounded task; elapsed time or successful test JSON is not permission to ignore an unexplained exit.

## 8. Downstream frozen289, normal-debug and BUILD implications

The 289-case TESTING manifest stays unchanged. The nine existing real-preview concrete cases include Dragon's Lair and must retain real uncached rendering/release; removing problematic previews or preparing image cache entries would erase an explicit Task 8 requirement. First-load ownership, boot pinning and background district seeding remain active. The observed lower/megabuilding bootstrap continues while/after focused tests, so do not equate four terminals with completion of every bootstrap transaction.

Only after full Focus acceptance may the established order resume:

1. Exact frozen 289 selection, same normal initialization/reference tracking, all terminals and clean teardown.
2. Separate normal forged-debug case with `CBT+CIBUILDING` and no TESTING/CITESTING. It also retains condo bootstrap, so the map fix applies there; neither its absent button nor its forged action is proved by this Focus run.
3. Pinned worktree Bun bootstrap and version 1.3.5, then the four literal sequential commands `BUILD.cmd dm`, `BUILD.cmd dm -DTESTING`, `BUILD.cmd test`, `BUILD.cmd lint`, with the existing bounds/preservation and native descendant evidence.

The two DM compilation commands cannot detect a dynamic template-load runtime. `BUILD.cmd test` and CI may encounter this content through real initialization, and their nonzero rules must remain intact. The world clean-counter gap also exists wherever DEBUG is absent; raw runtime validation is still required in Task 8 evidence. No repository build/CI script, `world/Error`, `FinishTestRun`, qdel, reference tracking, warning exclusion or exit handling is changed to manufacture an accepted build.

Keep compiler warnings governed by the existing exact configuration/provenance policy. The newly changed DMM is task-owned input and receives no baseline-runtime allowance. Keep Task 9 construction, persistence journals, migration, prepared envelopes and live-client proof out of this continuation. The four downstream native/build gates and full matrix remain unreached in this diagnosis.

## 9. Diagnostic verification

Verified branch/HEAD, hidden-inclusive guidance absence, inherited dirty status, the raw archived hashes above, fourteen relevant source matches, exact pre-task diffs, the case-sensitive map-to-stack coordinate mapping, all four retained DD logs, and the repository's real shutdown/CI paths. The default sandbox shell could not launch; approved external read-only commands were used. The bounded WER query found no matching event and does not certify native success.

Final checks passed: `git diff --check` exit 0; this 312-line document has eight balanced code fences and no trailing whitespace; all fourteen inspected source hashes still match the archived input and the runner hash remains unchanged. Branch/HEAD match the header. No raw-delete suite, native compile/runtime, BUILD, matrix or client test is claimed by this diagnostic. The sole owned addition is this report. **Task 8 remains incomplete and non-deployable.**
