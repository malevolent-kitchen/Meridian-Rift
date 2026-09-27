# Task 8 compiler warning policy and finite Luna handoff

Date: 2026-09-14. Classification: **INPUT-SENSITIVE BASELINE WARNING CHURN; TASK-LOCAL GATE CORRECTION READY.** Task 8 remains incomplete. No new native compile/runtime result is claimed.

Replace the fixed three-warnings-plus-ants prediction with a configuration-aware, source-attributed gate. Always reject compiler errors and task-owned/new-in-diff warnings. Permit the documented unchanged external `unused_var` diagnostics, in any order and optional combination, with their complete identities and source proofs retained. An unseen external identity receives one bounded source-classification pass under the same rule; it does not trigger another compiler experiment or warning-specific production fix.

This report supersedes the warning acceptance paragraphs in the compile-errors, focused-gate, focused-runtime and cosmic-runes briefs. It preserves their historical STOP outcomes, process/cleanup safeguards, runtime requirements, frozen 289-case manifest and Task 9 exclusion. It does not change production, tests, repository build scripts or CI policy.

## Scope and current evidence

Worktree: `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`; branch `apartments`; HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. Pre-task comparison commit from the historical handoff: `680c0df7596d5e873db62bbf27d67c259bed6763`. The five requested handoffs, relevant historical warning ledgers, current source and build/CI implementations were inspected. No local `AGENTS.md` was found by a hidden-inclusive scan. This audit writes only this report; no native compiler/runtime, source/test/runner edit, worktree operation, parent-checkout mutation, process termination, commit or Task 9 work occurred.

Current source matches the retained post-G1/G2/G3 Focus inventory: all **11,260 surviving files** of its 11,261-entry manifest have matching raw SHA256; the only absent entry is the deliberately removed `task8-runtime-correction-focus.dme`. The existing untracked `task8-focused-gate-focus.dme` was present at audit entry and is preserved. Do not claim all root focus files were removed, or overwrite/remove that inherited file. Preserve `tgstation.rsc.lk`, all `data/task8-cosmic-*` evidence, inherited source and Task 9 files.

### Actual warning and error history

The retained raw logs, result JSON and manifests were read and their hashes cross-checked. `C` below means the exact TESTING, TG0001 and loop-check diagnostics listed later.

| Run/evidence | Native outcome | Diagnostics and interpretation |
|---|---|---|
| Initial sandbox/profile attempts; build-diagnostic | No completed compile/DMB | Empty or partial directive output; no usable warning baseline or successful native exit |
| September 14 recovery; Luna:653-681; compile-errors brief | 17 errors / 5 warnings; original child exit unknown | C plus apartment fixture `reservation` unused_var and apartment rollback `if` no_effect; both task-owned defects, never baseline allowances |
| Compile-error correction; Luna:804-895 | 0 errors / 4 warnings, DMB; child exit unknown | C plus ants; warning provenance does not repair unknown native status |
| Accepted focused-gate compile; Luna:987-1038 | Exit 0, DMB, 0 errors / 4 warnings | C plus ants; subsequent four-case runtime failed |
| Earlier malformed observer; cosmic diagnostic:118-122 | Exit -1, no DMB, 10 errors / 3 warnings | Observer quoting errors plus C; not a same-input cosmic retry |
| First cosmic failure; Luna:1222-1306 | Exit -1, no DMB, 1 error / 3 warnings | Unchanged cosmic `loc_connections` error plus C; errors remain fatal regardless of source ownership |
| Controlled B1 / B2, `data/task8-cosmic-{B1,B2}-compile` | Both exit -1, no DMB, 1 error / 3 warnings | Same cosmic error plus C; equal recorded B inputs |
| Controlled A, `data/task8-cosmic-A-compile` | Exit 0, DMB, 0 errors / 4 warnings | C plus ants |
| Refined R, `data/task8-cosmic-R-compile` | Exit 0, DMB, 0 errors / 3 warnings | C only; its instrumented RED reached the four known failures |
| Corrected Focus, `data/task8-cosmic-focus-compile` | Exit 0, DMB, 0 errors / 4 warnings | C plus `_random.dm:76 spawned_loot`; prior manual gate stopped before runtime |

Other historical Task 8 records show the same class of warning changing identity between source variants: pass-3:177-178 `plasticflaps.dm:213 bed_mover`; pass-3:220-225 lattice `underneath`; pass-3:331-332 ants in the unfocused CIBUILDING compile; pass-4:103,132 `mawed_crucible spawned_pot`; task8-finish:103-104 `poster.dm:293 torn_poster`; task8-finish:173-180 `create_legion_turrets.dm:87 ouchie`. Pass-4:103 also records **two newly introduced unused catch variables**, explicitly removed before pass-4:132-133. Those are task-owned warnings, not members of the external baseline. Pass-3:67 reports 10 errors / 5 warnings without all warning identities; that abbreviated failed handoff cannot seed unidentified exceptions.

Historical plasticflaps/static-local, smoke/static-local and `_sigil.dm` errors are **errors**, not optional warnings. Pass-4:86-104 and task8-finish:162-180 reproduce failures under stable inputs and recover compilation after fixture-definition/scope changes. The same distinction applies to cosmic today. Existing frontend `useImportType` and bootstrap Scripts-not-on-PATH warnings belong to other tools; do not feed them into a DreamMaker warning allowlist or mislabel them compiler errors.

### What the controlled comparison proves, and corrections to the latest addendum

The B1/A/B2 manifests differ in exactly one source file, `apartment_anti_grief.dm`; B1 and B2 have no per-file content difference. A/R likewise differ only in anti. R/Focus differ in anti, pool tests, secure reservation, turf clear, and the wrapper basename. The native compiler, explicit flags, B/A/B basename and recorded environment are equal. All seven external warning files below are byte-identical across B1/A/B2/R/Focus and now; raw Git blobs equal both HEAD and the pre-task commit.

This establishes **repeatable observer-dependent input sensitivity** for the tested B/A/B interaction and context-sensitive warning identity/presence across the successful source variants. It does **not** establish compiler nondeterminism: no two successful compilations of fully identical recorded inputs emitted different warning sets in this evidence. Warning-order nondeterminism is also unproved. Order is irrelevant to acceptance, but must remain visible in the archived diagnostic sequence. Absence of an optional warning in a failed compilation may simply mean that compilation did not reach its emission stage. Do not call that a fixed warning.

Two textual corrections are required in Luna's next addendum:

- The latest addendum's sentence that **A contained the timing correction is incorrect**. A is the recovered uninstrumented anti hash `3AA24BC3D546E1DD4040C955D7DB5F403889C4F22CABDCA7379A07581E9C1BA6`; R contains the refined observer, anti hash `C6C2A863B30B279F8ECF2DC543DD6EB8996F6C8C7D145F8D1BE67C219A2ACF8A`.
- The current raw loop-check message says `Without these checks an infinite loop`, with **no comma**. An older reproduced report says `Without these checks, an infinite loop`. Preserve that documentary discrepancy. Do not strip punctuation, use fuzzy text equality or call the older report a byte-exact copy of the current log.

Provenance limits also remain explicit: the old source inventory scanned code/modular_nova/_maps plus root/wrapper DME, and omitted `interface/skin.dmf`; its `LoadedByondModules` values were hashes of fixed installed DLL paths, not a native loaded-module observation. Focus's retained manifest was captured at `19:25:53Z`, **after** its `19:22:06Z` to `19:23:39Z` compile. These are useful baseline records, not complete historical pre/post snapshots. Fresh pre/post input capture is mandatory; none of these limitations warrants a production edit or another B/A/B sequence.

## Source classification and authenticated baseline

`ants.dm:27-28` uses `ants` immediately as the receiver of `update_ant_damage()`. `_random.dm:76-91` uses `spawned_loot` for `setDir` and pixel offsets. Neither needed use is conditional on TESTING/CIBUILDING. There is no matching `ants` or `spawned_loot` preprocessor definition/undefinition in code/modular_nova. Removing/renaming either local or dropping its call would change unrelated code without a diagnosed source defect. Random-spawner's last file commit is `0c5268580a4734e5c1b4b7d51c968ede57968911` (2026-08-04).

For each row, the proposed diagnostic identity is the exact path and line below, code `unused_var`, message `<variable>: variable defined but not used`. Ants/random have full raw-log evidence in this audit; the other five have abbreviated historical warning evidence plus freshly verified declaration/use sites. Do not claim their old full log lines were recovered. A fresh matching emission and the source proofs below suffice for the same policy class.

| Worktree-relative path | Declaration; real use | Current/raw baseline SHA256 |
|---|---|---|
| `code/game/objects/effects/decals/cleanable/ants.dm` | 27 `ants`; receiver at 28 | `C2822E8B300A2193E06F23F2033A68A3D6C01DDF32A4807D233752432BF4748B` |
| `code/game/objects/effects/spawners/random/_random.dm` | 76 `spawned_loot`; receiver/fields at 77-91 | `22A80F3FBA0EB62DD48AE6CEF355053A39ECC9C13EAE556E66AF45346797F3F6` |
| `code/game/objects/structures/plasticflaps.dm` | 213 `bed_mover`; condition/call at 214 | `8ADA5C5BEF3CE5D78F0321CE8DDFFE960531D5B21F37F5224943F30CCC1BE48D` |
| `code/game/objects/structures/lattice.dm` | 70 `underneath`; receiver at 71 | `5994365E1E43127300155D50AD2DB27F7251A0B93E7448F350C5229136AC68FA` |
| `code/modules/antagonists/heretic/structures/mawed_crucible.dm` | 193 `spawned_pot`; interpolated name at 196 | `3D7E120BBA1D12C91E13517AF81F3F79F3E57101049867826A4622A4094E1A9C` |
| `code/game/objects/effects/posters/poster.dm` | 293 `torn_poster`; fields/call at 294-296 | `EFFF8FE393E4F45CAF699E8CBB09C7D23963758114DAF94958942F63FF05553C` |
| `code/datums/actions/mobs/create_legion_turrets.dm` | 87 `ouchie`; field/call at 88-89 | `AA843E3DF14E59F75D4D3C3CCBC90ED4DA72BB87224C904209960F31688E4517` |

Freeze two distinct baselines. **Source provenance** is the pre-task commit + HEAD + authenticated A manifest; **current candidate** is the authorized post-G1/G2/G3 Focus source. Never use the first new compile's diagnostics, or the entire current dirty tree, as an automatically accepted warning baseline.

Authenticate these retained evidence files before deriving policy data:

```text
data/task8-cosmic-A-manifest.json
  5F284C2293976C8B391B54E2DBC0AD2EA7962AB1F9FCA263E442FBB0027CBDB8
data/task8-cosmic-R-manifest.json
  7620AE20AA91273E7C5F1506B5DAB9AB7670816BBD36DC37105373AB1AD4CBD2
data/task8-cosmic-focus-manifest.json
  E480540ACA466296680CC9E4288276B3C56BD6E9D68C02010A077ACB9CF98988
data/task8-cosmic-A-compile/stdout.log
  5A4F3AFDB9201432AE00AF8D17D691A0B1F0BEBFACDEC8589BBDF1175B4B3F41
data/task8-cosmic-R-compile/stdout.log
  7F50646AE039AB37227CDA5FA94B00702E03865E19E5A55ED25B93EF06746B0B
data/task8-cosmic-focus-compile/stdout.log
  5A8ADFCEB9F7455BA93FE286B45A405B8A008D67F4533019A23253F115E3B0EF
dm.exe
  8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0
byondcore.dll
  4FF6F320D0C63F006F9330CF2A8DDF855EE46C2D5952AAE2A0E38E2DA9AE1AA4
byondext.dll
  99B64BD00D97A21CD3BC5252C52A49B991BF6292ABED16802BF035654F771912
byondwin.dll
  975A1D54EBDE8015ECCAD3AB0DB589BA0C3F79304F74C0300E923D3213D12C91
```

At Luna entry, record HEAD/branch, staged+unstaged changes, untracked included sources, raw source hashes and policy/runner hashes. Build the protected path set from the union of:

1. Every source file differing from the pre-task commit or HEAD, including staged, unstaged, added, deleted/renamed and included untracked files. A warning anywhere in a changed file is protected; a line outside its changed hunk is not an exemption.
2. All apartment/condo module and fixture paths, apartment definitions, shared task-touched hooks, temporary DME/observer/runner-generated source, and every warning whose reported symbol or secondary source location identifies Task 8 work. This ownership rule applies even to already committed task files.
3. Any source changed after the frozen candidate snapshot. A concurrent or unexplained source/define/include/tool change invalidates the run, rather than becoming a new baseline.

The three exact existing configuration directives are the only separately proved configuration exceptions; they do not exempt other warnings in their files. No task-owned warning can be admitted by the external baseline rule, including an apparently spurious unused local. This precedence is essential: the original reservation, no_effect and catch warnings demonstrate real task defects among otherwise similar compiler noise.

For external allowance, require a regular, worktree-contained source file, no changed/new path or apartment ownership, exact current/prelaunch/postlaunch raw SHA256 equality to its A record, and raw Git blob equality to HEAD and the pre-task commit. Check preprocessor/identifier dependencies of the reported declaration and use against the changed definitions; a warning induced by a changed macro/include/conditional belongs to the task even when its reported file is unchanged. Missing provenance or uncertain dependency attribution fails classification. A hash match by itself does not prove the compiler emitted correct bytecode; this policy does not make that claim.

Fresh input inventories must include the actual wrapper and root DME, all transitively available `.dm/.dme/.dmm/.dmf` source under code/modular_nova/_maps/interface (and any other root reached by includes), plus applicable generated include files. A documented superset is acceptable; silently omitting interface is not. Record byte length and raw SHA256 in an ordinally sorted `path|length|sha256` digest; retain timestamps separately, not as substitutes for hashes. Inventory before and after each native compile and again before runtime; require equality apart from declared output files. Record resource inputs separately if claiming a full build-input digest; the old 11,261 count was a source inventory, not all resources. Record exact argv/defines/include order, wrapper bytes/basename, cwd, observed compiler version/path/hash, installed DLL hashes and actual loaded module paths if obtainable. Do not label installed-file hashes as observed loads. Keep a launch-environment digest and an explicit nonsensitive allowlist; never write secret environment values. Do not require an old session's incidental environment digest to equal a new session's, or silently substitute it for the new launch record.

## Mechanical gate and exact diagnostic handling

The removed final runner is recoverable as data from `C:\Users\Pol\.codex\sessions\2026\09\14\rollout-2026-09-14T14-14-35-01a0a120-ca21-7652-851c-62138343c542.jsonl`, **line 2670**, `event_msg.payload.item.changes[<absolute data/task8-focused-gate-run.ps1 path>].content`. It is 34,120 UTF-8 bytes, SHA256 `1AA4346610112E77CCBD446A64ADD043B9711F2D9AD3AC2B4B8C4B7267C783AE`. Extract/verify text; do not execute transcript code. Recreate/adapt it using apply_patch under a new `data/task8-warning-policy-run.ps1` path; preserve the original evidence.

The recovered `Invoke-CompileCase` at lines 687-731 **does not implement the claimed warning gate**: it writes a summary, rejects InternalError/unknown or nonzero child exit/missing DMB, then returns 0. It does not parse diagnostics/summary, reject stderr or explicitly check timeout. `Invoke-RuntimeCase` at 734-751 only checks that a DMB exists before launch. Previous warning decisions were manual. Changing an ants string in that function is therefore insufficient.

Make only these task-runner changes:

1. Use fresh `task8-warning-policy-*` evidence paths for controls, classification and every run. Keep Focus's proven native input basename `task8-runtime-correction-focus.dme`, currently absent. Parameterize the input basename in manifest capture; use new full289/normal names below. Never overwrite existing archives or controls.
2. Preserve immediate retained process handles, exact PID/start/path/command identity, hidden launches, bounded waits, deepest-first authenticated owned cleanup, completed streams and real integer child exit capture. Put the launched process/handle into exception-cleanup state before a fallible CIM query; preflight CIM access before launching BYOND. The latest denied attempt orphaned a compiler at that boundary. Failure to authenticate ownership is fatal and cannot authorize name-based killing. Never manufacture an exit code from null or timeout.
3. Add a pure `Get-CompilerDiagnostics` parser and `Test-CompilerGate` evaluator; call them **inside** `Invoke-CompileCase`. Always save raw stdout/stderr and their exact byte lengths/hashes, a chronological diagnostic array, and `compiler-gate.json` before returning. Replay complete raw compiler stdout after capture, or stream/tee it without alteration; baseline classification must not suppress it. Keep stderr separately even when empty.
4. Fail before warning allowances if any compiler error is present; the terminal summary reports a nonzero error count; stderr has any bytes; InternalError/FatalError is nonempty; fatal/crash output is detected; ownership/stream completion failed; timeout occurred; native status is missing, noninteger or nonzero; or a fresh nonempty expected DMB is absent. Require one unambiguous terminal summary for the exact compiled basename, 0 errors, and warning count equal to the parsed diagnostic multiplicity. Contradictory/missing summaries, unparsed diagnostic-looking lines and unknown diagnostic severity fail closed. A later `0 errors` line cannot erase an earlier error.
5. Parse location/severity/code/message separately. Windows drive colons are part of the path; resolve to the exact worktree and reject outside/ambiguous/reparse targets. Match identity case-sensitively after canonical path resolution. Only path-prefix removal and slash-direction conversion are allowed in the comparison key. Preserve the original raw line, line number, warning code, variable, punctuation, message, stream position and occurrence number. Do not strip location, collapse all unused_var messages, replace variable names, sort the raw log or deduplicate it. Use a multiset for acceptance and the original sequence for reporting. Duplicate identities beyond their proved maximum (one for each present baseline/config identity here) fail.
6. Apply configuration requirements, then protected/task/new-in-diff rejection, then external classification. Output statuses `ACCEPTED_CONFIG`, `ACCEPTED_BASELINE_UNUSED`, `UNSEEN_EXTERNAL_REQUIRES_CLASSIFICATION`, `REJECTED_TASK_OR_DIFF`, `REJECTED_UNKNOWN`, and process/error rejection reasons. An accepted compile with warnings is `PASS_WITH_BASELINE_WARNINGS`, never `warning-free`.
7. Add `-Mode Classify` to evaluate the already captured compile with hash-bound source-witness records if an unseen external diagnostic needs review. This mode launches **no** compiler and permits no production/test/define changes. Write a new evaluation record retaining the first pending decision; do not overwrite raw results. No runtime may launch while classification is pending.
8. Before `Invoke-RuntimeCase` starts DreamDaemon, require the corresponding accepted gate record, exact DME/source-policy/runner/compiler identities, expected case selection and same DMB/RSC byte hashes as the successful compile. Recheck sources and files. Mere DMB existence or a wrapper exit 0 is insufficient. An archived A/R/old Focus binary is not the new focused GREEN executable.

### Configuration requirements

Read these exact three lines from the authenticated current Focus raw stdout; retain their whole messages in policy data:

```text
code/_compile_options.dm:156:warning: #warn compiling in TESTING mode. testing() debug messages will be visible.
code/__DEFINES/qdel.dm:26:warning: #warn TG0001 qdel REFERENCE_TRACKING enabled
code/world.dm:23:warning (loop_checks): 0: Disabling loop_checks is dangerous and should only be used as a temporary debugging measure. Without these checks an infinite loop in your code can cause the world to hang. Proceed with caution.
```

Require their source hashes: `_compile_options.dm` `3E233D4CF8B44E4B2ED0AA0C868002C5F8127DE4417C37F16E64823577953357`; `qdel.dm` `C82CA04D130BA86638739F78251028F981F0BADEBD8473BF3E7892D2B5C991FA`; `world.dm` `500CAA898D621D66E17ED26C8B152E06590B34FAFD4D7A75642EA8C7D7A738DE`.

| Actual native configuration | Required exact configuration warnings |
|---|---|
| Focus / full289: `CBT+CIBUILDING+TESTING` | All three, each once |
| Separate forged-normal wrapper: `CBT+CIBUILDING`, no TESTING/CITESTING | TG0001 + loop_checks, each once; TESTING directive absent |
| Literal normal DM target: `CBT` | None |
| Literal standalone TESTING DM target: `CBT+TESTING` | TESTING directive once |
| Literal repository test DM target: `CBT+CIBUILDING` | TG0001 + loop_checks, each once |

The configuration follows source: `_compile_options.dm:159-160` enables UNIT_TESTS for CIBUILDING; lines 167 onward enable reference tracking/FIND_REF_NO_CHECK_TICK; `qdel.dm:26` and `world.dm:22-24` emit the latter warnings. `TEST_FOCUS` affects execution flags after the complete repository include, not the included source set. CITESTING is defined after the TESTING warning site in this file, so do not infer its warning behavior by treating flags as interchangeable; it is not authorized for the normal gate. Do not disable GC/reference search/loop configuration to change warnings.

Configuration warnings are mandatory; external baseline warnings are optional. Their presence, absence, combination and order are recorded without a fixed total of three or four. In a direct normal or standalone TESTING configuration the historical expectation is zero external warnings; an external emission still undergoes the same source-proof classification and is reported as newly observed in that configuration. It does not inherit a CIBUILDING warning count or a claim of prior normal-build occurrence.

### One-pass unseen-warning rule: finite, no warning chase

For a previously unlisted identity, first apply every hard-failure and protected-path rule. Only a full, ordinary `unused_var` diagnostic of the form `<identifier>: variable defined but not used` in an unchanged external baseline source is eligible for the following **single read-only classification pass over this run's finite diagnostic set**:

- Verify the raw source/A/HEAD/pre-task and pre/post hashes; record the entire exact new diagnostic. Do not automatically append the current output to an allowlist.
- Identify the actual local declaration at the reported line and a real evaluated use of that same local in its proc scope under the exact defines. A mention in a comment, ordinary literal string, another scope, excluded branch or a shadowed variable is not proof. A direct receiver/field use or a real interpolation expression can be proof after inspecting its scope. No regex-only search is sufficient.
- Verify that no task-changed macro, include, conditional, declaration binding or referenced task symbol explains the warning. Record declaration/use line spans, baseline/source hashes and the bounded dependency check as a task-local witness bound to this exact diagnostic and configuration. For the seven rows above this audit supplies the source witness; Luna revalidates hashes and attribution.
- If all checks hold, classify `ACCEPTED_BASELINE_UNUSED` with `FirstSeenInThisConfiguration=true` when appropriate, and continue using the same completed compile. This means "newly observed warning on proved unchanged, used baseline source," not "proved pre-existing diagnostic" or "compiler internals proved correct."
- A genuinely unused local, another warning code, changed source, task ownership, unknown location, ambiguous use/dependency, missing baseline or identity/multiplicity discrepancy is `REJECTED_UNKNOWN`/`REJECTED_TASK_OR_DIFF`. Stop with all such findings together. Do not recompile to see if the warning moves, edit unrelated code, add another blanket exception or launch another worker/warning loop.

The classification phase is bounded to one pass and 15 minutes per completed compile; it can finish early when proof is unavailable. The seven known records need no new investigation. This rule avoids a new authorization cycle merely for the next clearly proved external used-local identity while retaining an explicit stop for genuinely unclassified diagnostics. Warning churn alone never authorizes retries. Compiler errors, including unchanged cosmic/static-local errors, have **no** such classification escape.

## Controls required before the native rerun

Run the restored retained-handle controls for integer exits 0 and 7, final stdout/stderr markers and one owned timeout; require no surviving owned process. Then exercise the parser/evaluator on the preserved logs and in-memory mutations, with no BYOND compile and no production edits:

- Current A, R and Focus warnings classify as 4/3/4 accepted identities; B1/B2 and the original apartment error/no_effect evidence reject. A historical unknown exit remains rejected. Log-only replay is parser evidence, not retrospective native acceptance.
- Permute accepted warning order, omit each optional baseline identity, and combine distinct proved baseline identities: accept with correct summary counts while preserving raw sequence. Missing/duplicate configuration warnings, duplicate baseline identity, count mismatch or altered warning punctuation/location/code/symbol: reject or require the unseen route, never silently normalize.
- Inject an apartment unused_var/no_effect, a warning on a changed core file, a new-in-diff/generated source, an unproved external warning, an excluded/shadowed/comment-only use witness, a changed dependency or source hash, and an outside-worktree location: reject.
- Inject an error before a later zero-error summary, no summary, wrong basename, stderr, fatal/internal failure, timeout, null/string/nonzero exit, missing/empty/stale DMB, or changed pre-runtime DMB/source hash: reject. Make sure none can reach Runtime.

Store all control decisions and fixture hashes in `data/task8-warning-policy-controls`. Do not claim these controls ran in this audit. Existing retained `data/task8-focused-gate-controls` is prior evidence and must remain untouched.

## Ordered Luna execution

No apartment source/test correction is authorized by this policy continuation. The G1/G2/G3 corrections already exist. Do not rerun RED, B/A/B, or replay earlier source reversals. Compile the current corrected state once, then proceed only on accepted gates.

Use approved outside-sandbox execution, exact worktree cwd, `shell=C:\Windows\System32\cmd.exe`, `login=false`, and the absolute Windows PowerShell executable. If the host tool ignores the requested shell but approved execution succeeds, record the actual launch shell; do not falsify historical command equivalence. Use hidden native launches through the task runner. Keep 900-second native compile bounds, 1800-second focused/normal runtime bounds and 3600-second full289 runtime bound, with progress observations at most 30 seconds apart. A 30-second no-output folder picker is a launcher failure; ongoing source processing is not that failure.

Recreate the absent `task8-runtime-correction-focus.dme` beside `tgstation.dme` with the following exact 369 LF/ASCII bytes, no BOM, final LF; SHA256 `BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`:

```dm
#define FORCE_MAP "runtimestation_minimal"
#include "tgstation.dme"
TEST_FOCUS(/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_order)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_preflight_failure)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_post_physical_failures)
```

Require this basename's DMB/RSC/lock absent before compile and fresh afterwards. Use distinct new evidence/log directories; preserve the existing unit-test JSON before a runtime overwrites it and archive each new result immediately. Example exact runner interface to implement:

```bat
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Controls
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Compile -Case Focus -TimeoutSeconds 900
REM Only if an unseen eligible warning needs its one source-witness pass:
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Classify -Case Focus
REM Only after compiler-gate.json is accepted and source/binary hashes match:
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Runtime -Case Focus -TimeoutSeconds 1800
```

The actual Focus native commands remain:

```bat
C:\PROGRA~2\BYOND\bin\dm.exe -full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme
C:\PROGRA~2\BYOND\bin\dreamdaemon.exe task8-runtime-correction-focus.dmb -close -trusted -verbose -params log-directory=task8-warning-policy-focus
```

Require four distinct selected terminal identities exactly once, **4 PASS / 0 FAIL / 0 unreached**, real reference tracking, ordinary initialization/preview and clean teardown. An assertion, runtime, retained/quarantined cleanup defect, failed clean-run marker, unknown/nonzero child exit or owned timeout stops progression even if all four test names say PASS. Keep correlated initialization/preview/district/GC evidence; do not suppress it or reclassify runtime failures as compiler warning noise.

Only after focused acceptance:

1. Generate `task8-warning-policy-full289.dme` from Astra audit Appendix A. Require exact set equality, 289 unique concrete paths, the same forced map and full include, with no priority/GC/initialization changes. Use `-Mode Compile -Case Full289 -TimeoutSeconds 900`, then the optional classification step if needed, then `-Mode Runtime -Case Full289 -TimeoutSeconds 3600`. Native flags are the Focus flags with the full289 basename. Require 289 unique terminals, all PASS, ordinary clean teardown.
2. Generate `task8-warning-policy-normal-debug.dme` with the same map/include and only `TEST_FOCUS(/datum/unit_test/apartment_debug_unload_normal_build)`. Use Compile/Runtime `-Case NormalDebug`, 900/1800 seconds, **`-full_paths -DCBT -DCIBUILDING` without TESTING/CITESTING**. Require the real forged backend action rejection and clean teardown. This is separate from the 289 TESTING cases.
3. Bootstrap the pinned worktree-local Bun through the existing script, then verify the exact binary before literal BUILD gates:

```bat
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\bootstrap\javascript_.ps1 Download-Bun
tools\bootstrap\.cache\bun-v1.3.5-x64\bun.exe --version
BUILD.cmd dm
BUILD.cmd dm -DTESTING
BUILD.cmd test
BUILD.cmd lint
```

Require bootstrap exit 0 and version `1.3.5`, retaining upstream checksum checks and Python bootstrap. Each literal BUILD command must run sequentially through the bounded external runner, 1800 seconds except test 3600. The build-diagnostic's preservation checks for `data/logs/ci`, `data/unit_tests.json`, `*.test.*` and generated outputs still apply. A prior output cannot be silently overwritten; preserve it first within authorized task ownership or report the exact blocker.

### Repository and CI warning behavior stays intact

`tools/build/build.ts:271,293` enables `warningsAsErrors` only when WarningParameter contains `error`; `lib/byond.ts:187-208` checks complete compiler output with an optional ignore regex and throws exit 2 for remaining warnings. `-I` is a wrapper regex exclusion for warning enforcement, not native diagnostic removal. `Juke.exec` defaults to streaming stdout/stderr and throws on nonzero native exit (`juke/index.js:4392-4444`). Do not edit any of these implementations or add `-Iunused_var`/broad filtering.

CI's `.github/workflows/setup_build_artifact.yml:28` runs:

```text
tools/build/build.sh --ci dm -DCIBUILDING -DANSICOLORS -Werror -ITG0001 -I"loop_checks"
```

That CI command does **not** exempt ants/random/other unused_var warnings. A local task-harness allowance does not make such a CI run pass. Preserve any actual `-Werror` failure as a failure, even for an accepted local baseline diagnostic; no wrapper failure may be converted to success by this policy. The required literal BUILD commands do not add `-Werror`, so unchanged external baseline warnings alone need not stop those commands. Their normal exit rules and all task-owned warning checks still apply. Do not add/remove flags to manufacture equivalence with CI.

`BUILD.cmd` prepends `--wait-on-error build`; therefore dm/test/lint may also schedule the full build graph. Record each actual native DM argv and target outcome, not just the final wrapper label. Observe/capture native compile descendants and require actual integer exits for real compilations, full compiler diagnostics and applicable DMB evidence. The no-input version probe is not a compile. Apply the configuration table to each actual compile segment; never use one aggregate three-warning count for a mixed build log. Honor the native compiler stderr rule; frontend/bootstrap stderr must be retained and attributed to its own tool, never silently mistaken for compiler stderr or discarded.

If a DM target is cached, record it as **skipped**, not freshly compiled; use only a matching authenticated prior result or stop with missing fresh build evidence. A literal command returning zero while skipping compilation does not prove a new normal/TESTING compile. Do not relabel a narrower `tools/build/build.bat` command as the literal BUILD gate. If Juke has already reported failure and `--wait-on-error` retains its shell, bound/stop only the authenticated owned process tree and report the real failure. A repository runtime/cleanup/lint/build failure is the next material stop, not permission for a production correction.

## Reporting, cleanup and acceptance boundary

For every attempted compile, save raw streams; chronological full diagnostic identities and counts; exact configuration and case set; source/ownership/dependency classification; newly observed, absent and reordered baseline identities relative to the applicable prior run; baseline/current/pre/post hashes; process identity/exit/timeout/stderr/fatal state; DMB/RSC hashes; and final policy decision. Record the original wrapper code separately from native status. Keep rejected and pending records, including historical results, immutable.

Luna's authoritative addendum must state which policy rules ran, which identities were accepted as baseline (and why), which were newly observed rather than historically proved, and every remaining rejection. Record focused/289/normal selected, terminal, PASS, FAIL and unreached counts separately; no unattempted case is a pass. Any error, task-owned/new-in-diff warning, unclassified warning, source/tool drift, unknown status, missing fresh binary, runtime/cleanup failure or failed downstream gate stops at its evidence boundary. This continuation permits one corrected harness and one forward acceptance sequence, not an open-ended warning/fix/retry loop.

At handoff run the required checks:

```text
python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py
python -B tools/ci/check_raw_del.py
git diff --check
rg -n "TEST_FOCUS\(/datum/unit_test/apartment_|TASK8_CLAIM_PHASE|task8-warning-policy" code modular_nova
```

Report actual test counts (historical expectation 107 raw-delete tests) and each command's status; rg exit 1 means no matches. Archive authentic evidence before removing only this continuation's validated worktree-contained, non-reparse, untracked temporary inputs/helpers/outputs with closed owners. Preserve inherited focus DME, old lock, cosmic archives, user evidence and Task 9 files. No source changes, commit, push, merge or Task 9 work.

Audit verification: retained A/R/Focus stdout hashes and B1/B2 result/manifest hashes were checked; all surviving latest source-manifest entries, installed compiler/DLL hashes and all seven external raw Git blobs were verified. The final removed runner was recovered as text and authenticated to its reported SHA256. The complete source diff and inherited status were compared before/after: unchanged, with this report the sole added status entry. `git diff --check` passed; this untracked report was separately checked for trailing whitespace and balanced fences. Systematic-debugging guided the distinction between input sensitivity, source defects and unknown compiler internals. Verification-before-completion limits this result to the audited policy handoff; fresh parser controls, native GREEN, full289, normal runtime and literal BUILD results are Luna's remaining work.
