# Task 8 compiler collector correction handoff

Date: 2026-09-15. Status: `DIAGNOSED_NOT_IMPLEMENTED; K_ATTRIBUTION_INCOMPLETE; R_UNREACHED`.

The exact PowerShell binder exception is reproducible without BYOND. A `List[object]` created by `New-Object`, passed directly through `@(...)`, throws `System.ArgumentException: Argument types do not match` in Windows PowerShell 5.1, even when empty. Calling the list's `.ToArray()` avoids that boundary. The preserved K exception does **not** contain the historical script, runner hash, exception type, stack, or throw line. Therefore this is a demonstrated matching mechanism, not proof of the exact expression that failed K.

The current post-K runner already uses explicit enumeration for its result collections. Passing its existing Controls does not verify the affected compiler collector. It also has independently demonstrated module-attribution and staging defects. Do not launch another K with the current runner, accept the old K retrospectively, or proceed directly to R.

## Scope and reviewed evidence

Worktree only: `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`; branch `apartments`; HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. This wave writes only this report. No source, test, runner, build, parent-checkout, inherited-evidence, or user-process changes; no compiler invocation, runtime, matrix, build, cleanup, or subagent.

Read completely: the 2026-08-29 binding apartment anti-grief spec and implementation plan; 2026-09-09 Task 8 recovery; `2026-09-15-apartment-task8-compiler-state-isolation.md`; the latest Luna report from line 3151 and orchestration ledger from line 660; and all 4,760 lines of `data/task8-warning-policy-run.ps1`. Inspected the K root, Controls archive, definitive forensic archive, earlier process/module records, installed runtime behavior, and relevant pure helpers. The spec/Task 8 acceptance requirements are unchanged; Task 9 and the unrelated compiler diagnostic source files remain out of scope.

Current runner: 303,372 bytes, SHA256 `BC1FA146843708EA1D3FA33C7EC104C72697A76B26451DDB75451753D4A55A5E`. All runner line references below refer to these bytes.

Authoritative evidence roots:

- Failed state pair: `data/t8cs-0c1223f5`; preserve it and `data/t8cs-f00e5348` unchanged.
- Latest passing Controls: `data/task8-warning-policy-controls/20260915T113810983Z/summary.json`, 334,745 bytes, SHA256 `6C80C1AC6C791EBB024C44E0F05B29107615C42493C2C04C33361DFFC7500E68`.
- Frozen source: `data/task8-compiler-forensics-20260915T084022801Z-58306dba`, 23,387 authenticated source rows; original manifest digest `871C93A19FBAD54AF9D942D1075EBDE0C163DB167EA91BBFF2F3EB3DF583DBE8`. Do not replace it with the live worktree or an unauthenticated claimed historical good source.
- Exact W: 369 ASCII/LF bytes, SHA256 `BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`; force-map line, nested `tgstation.dme`, and the same four TEST_FOCUS declarations. Preserve byte order, includes, defines, resources, and relative paths.

## What failed K actually records

`owner.json` names owner PID 57880, the mutable runner path, compiler path/hash, and task directories. It does not authenticate the owner's process start, host runtime, or executed runner body/hash. `journal.jsonl` records launch intent at `2026-09-15T10:56:37.2146080Z`:

```text
Executable: C:\Program Files (x86)\BYOND\bin\dm.exe
Arguments: -clean -full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme
WorkingDirectory: C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\data\t8cs-0c1223f5\p
```

The later report supplies observed compiler PID 61056. The journal itself has no completed native/process record for that PID. At `2026-09-15T11:00:20.9557443Z`, both pair-stop and `failure.json` preserve only the error message `Argument types do not match`; `failure.json` additionally has STOPPED, StateRoot, and CompletedUtc. No `result.json`, source-post inventory, diagnostics JSON, or compiler-gate record was completed. Output staging was not reached.

The call chain in the current runner is `Invoke-CompilerStatePair` -> `Get-StateTrial` (2777) -> `Invoke-CompilerProbeProcess` -> initial `Get-CompilerProbeModules` (1767), active samples/wait/streams, result construction (1838-1912), result write, then source-post and trial evaluation. The outer catch at 2970-2975 discards location/type/stack. K stdout/stderr exist, and the present runner writes them at 1842-1843 before result construction. This supports investigating that interval **if the historical order matched**; it cannot establish an exact throw line in missing historical bytes. A module-helper exception is normally caught inside that helper, so the message alone does not prove module enumeration was the uncaught site.

No archived `.ps1` body/backup or detailed exception artifact was found in the bounded evidence search. The older isolation report's runner hash is not an authenticated hash of the exact script that failed K. The current runner cannot be byte-diffed against an unavailable original. If an exact prior body is later supplied, authenticate its provenance/hash and compare it before making a historical-line claim; do not reconstruct it from prose and call it original.

The existing report's attribution to empty-stream digest, inline ownership, and argument JSON is broader than the saved evidence supports. The current fixes at those sites may be reasonable type normalization, but their historical culpability is unproved.

## PowerShell 5.1 boundary reproduced without compiler or file writes

Actual probe host: Windows PowerShell `5.1.22621.6133`, x64, CLR `4.0.30319.42000`, System.Management.Automation assembly version `3.0.0.0`, StrictMode 2, ErrorActionPreference Stop. The outer tool shell is PowerShell 7.6.5; the probes explicitly launched the installed Windows PowerShell executable with an in-memory encoded command. They did not invoke the runner's mode dispatch.

| In-memory expression/control | Observed result |
|---|---|
| `New-Object 'System.Collections.Generic.List[object]'`, then `@($list)` | Exact ArgumentException at counts 0, 1, and 3 |
| Same wrapped list, `.ToArray()` | `System.Object[]`, correct count 0, 1, and 3 |
| Explicit `foreach` enumeration into an array | Pass; current working collectors use this pattern |
| `List[object]::new()`, then array subexpression | Pass in the probe; constructor/wrapper provenance matters |
| `New-Object List[string]`, then array subexpression | Pass at 0, 1, and 3; this is not the demonstrated List[object] specialization |
| String list `.ToArray()` followed by `ConvertTo-Json -InputObject` | Exact array shape `[]`, one-element array, and multi-element array |
| Explicit empty `byte[]` passed to SHA256.ComputeHash | Empty SHA256 succeeds |
| Null passed to untyped ComputeHash overload selection | Different `MethodException`: multiple ambiguous overloads, not this ArgumentException |
| Ordered dictionary dot/index new-key assignments; scalar inline ownership `if` | Pass in isolated StrictMode 2 probes; not independently implicated |
| Actual module helper on the probe's own process | ProcessModuleCollection enumeration works; active self modules captured |

The failing local stack is:

```text
System.Linq.Expressions.Expression.Condition(...)
System.Management.Automation.Language.PSEnumerableBinder.MaybeDebase(...)
System.Management.Automation.Language.PSToObjectArrayBinder.Bind(...)
System.Dynamic.DynamicMetaObjectBinder.Bind(...)
```

`GetType()` alone conceals the relevant PowerShell wrapping. `New-Object` produced a PSObject-wrapped underlying generic list in the probe; the unwrapped constructor did not take the same failing route. The published PowerShell binder has a List[object] fast path that builds a conditional before calling ToArray: its generated list-typed branch and object-array update branch differ. This explains the local stack, corroborated by the [PowerShell binder source](https://github.com/PowerShell/PowerShell/blob/v7.4.0/src/System.Management.Automation/engine/runtime/Binding/Binders.cs#L496-L514) and [List[object] fast path](https://github.com/PowerShell/PowerShell/blob/v7.4.0/src/System.Management.Automation/engine/runtime/Binding/Binders.cs#L716-L746). That source version is explanatory, not the exact installed 5.1 source. The three-argument [Expression.Condition contract](https://learn.microsoft.com/en-us/dotnet/api/system.linq.expressions.expression.condition?view=netframework-4.8.1) rejects unequal branch types. A [matching upstream reproduction](https://github.com/PowerShell/PowerShell/issues/27558) also distinguishes New-Object from the direct constructor.

A hashtable containing `Modules = @($list)` can report the hashtable's extent while the actual failure is this nested array expression. Do not diagnose every `if`, hash, or JSON call in that hashtable from its displayed location.

## Minimal type correction and required collector repairs

These are handoff edits to the ignored runner only, not edits performed by this diagnosis. Keep the existing launcher, Windows argv quoting, native DWORD validation, warning policy, and runtime gates. Do not introduce a second compiler launcher or weaken acceptance.

### 1. Normalize owned collections at the boundary

For an owned, known `List[object]`, use its `.ToArray()` directly before assigning record fields; never `@($list)`. Preserve a complete record schema with empty arrays and explicit false/unknown fields, rather than letting an absent property cause a second StrictMode exception. For ordinary pipeline results or actual arrays, retain the existing correct array handling; do not apply `.ToArray()` indiscriminately to dictionaries or ProcessModuleCollection.

```powershell
# Proposal inside the existing collector, not an executable mode invocation.
$observedValues = $observed.ToArray()
$stopValues = $stopRecords.ToArray()
$attributionWarningValues = $attributionWarnings.ToArray()
$processSampleValues = $processSamples.ToArray()
$argumentsArray = $argumentsValue.ToArray()
$argumentsJsonValue = ConvertTo-Json -InputObject $argumentsArray -Depth 10
# Assign these already materialized arrays/scalars to the ordered result.
```

Current lines 1623, 1844-1847, 1858, 2615, 2837, and 2937 already materialize collections with `foreach`; this avoids the demonstrated bug. Keeping that working pattern is smaller than rewriting it. If simplifying to `.ToArray()`, test each known list boundary. Large source inventories should not be repeatedly expanded with quadratic array `+=`; that is a bounded collector-capacity concern, not a reason to change source closure.

Keep bracket assignment for added state-record keys (`Preflight`, `SourceManifest`, `RelativePaths`, input `Record`, final output records). It makes dictionary intent explicit; do not claim dot assignment alone caused K. Initialize `LoadedModules` with `AttributionComplete = $false`, required/missing paths and errors, even before launch; current line 1724 omits these fields. Use safe property access where consuming genuinely partial failure records.

Preserve empty streams as real `byte[]` values. A helper returning bytes through the success pipeline must suppress unwanted enumeration (`return ,$bytes`); an empty byte-array return otherwise disappears. Call the byte[] hash overload explicitly. Never turn unavailable, faulted, or uncompleted stream capture into a successful zero-byte EOF record. Current fallback empty text must remain labelled incomplete. Use `ConvertTo-Json -InputObject` for record/argument arrays so zero and one entries do not change the JSON schema. Keep requested argv and independently observed command line distinct; JSON serialization is not argument transport.

### 2. Preserve the next failure's exact origin

Before launch, store the executed runner bytes/hash in the fresh evidence root, selected mode/case, Windows PowerShell version/bitness/assembly identity, owner PID/start/path, and source archive identity. Check runner hash again before R and at completion. Retain an exclusive task-owner/journal handle; a GUID and owner PID without creation identity are not an ownership proof.

Maintain a scalar phase marker across start/authenticate, active modules, sample, wait/native status, EOF, byte/hash preparation, record construction/write, source-post, and staging. On exception, retain `Exception.GetType().FullName`, `Exception.ToString()`/inner chain, FullyQualifiedErrorId, InvocationInfo ScriptName/ScriptLineNumber/OffsetInLine/PositionMessage, ScriptStackTrace, phase, and owned PID/start/handle context. When relevant, record operand type, PSObject/base type, and count/null state, not environment contents or secrets. Write this error with a small known-type serializer independent of the failed result construction. Keep the original exception if cleanup or error serialization also fails.

Write immutable raw process evidence once. The current second write of `result.json` at 2878 overwrites the earlier collector record. Use a separate derived trial record and reference the raw record's hash; preserve raw stdout separately from normalized diagnostics. StreamReader->UTF8 re-encoding is not generally byte-exact capture: retain raw redirected bytes (or explicitly label decoded/re-encoded evidence), hash after actual EOF, and normalize only a derived copy.

### 3. Repair active image attribution before another compiler

`Get-CompilerProbeModules` reads `$Process.Modules` repeatedly without `$Process.Refresh()`. On the probe's own process, two unrefreshed reads returned the same collection object; a read after Refresh returned a different collection. [Process.Refresh](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.process.refresh?view=net-10.0) discards the component's cached process information. Refresh before every new active snapshot; don't repeatedly label an early cached snapshot as a new observation.

The earlier W/C/F records show early dm/ntdll/WOW64 images, not full core/ext attribution. The state collector calls the module helper only once, before reading streams, and its later sample callback does not collect modules. Drain both streams immediately after process creation/handle retention, before fallible blocking observations. Take refreshed, bounded module snapshots during the existing wait loop until all required image records are complete; retain earlier successful observations and subsequent errors. Use the same overall 900-second deadline from process launch, not a fresh deadline after initial module/RM work. Initial retries may be short, but they must not exhaust attribution permanently before core loads.

The present module gate checks path presence only. A pure fixture invoking the **actual** helper, with a required `byondcore.dll` module and a file-hash function that throws, returned `Status=CAPTURED`, `Status=HASH_UNAVAILABLE` on the module, and **`AttributionComplete=true`**. This is a demonstrated false acceptance. Require successful hash, expected length/hash/path, active observation identity, and complete required-set coverage. Do not infer a loaded DLL from its installed neighbor.

### 4. Make rejection precede mutation; correct move comparison

`Compare-StateExternalRecord` (2463-2470) correctly includes absolute Path for unchanged external/shared files. `Stage-StateOutputs` moves a file at 2596 and calls this comparator against its destination at 2598. A pure actual-function fixture returned true for the same record and false when only the staged destination Path changed. Therefore every normal source-to-archive move fails that comparison **after the move**.

Do not remove Path from the shared-file comparator. Add a stage-specific comparison with explicit authenticated SourcePath/ArchivedPath mapping, containment, same-volume/file identity, length/hash, timestamps, attributes/ACL, and non-reparse checks. Journal planned and completed exact moves; preserve both paths/evidence if any stage step fails. No overwrite, wildcard move, inherited-file move, or cleanup to make a retry look fresh.

At 2797-2811 collector errors accumulate, but 2813-2814 still stage outputs before testing whether that list is empty. Move no output until natural root/retained-child completion, native-status consistency, EOF, active-module attribution, source/ownership/shared-state checks, and output freshness are complete. A rejected collector must write a partial/error record and leave its output family in place. Even a fully attributed failed compile may stage its authenticated fresh RSC for the predeclared diagnostic R, but that is not an accepted build artifact.

Remove the state-pair call to `Clear-CompilerProbeScratch` at 2936. The binding pair contract requires identical empty scratch at the transition; unexpected nonempty scratch must be inventoried, preserved, and stop R, not recursively deleted. Preserve existing historical scratch/evidence without reusing it.

## Required active module record

Freshly reverify these installed files before each allowed trial; the values below are the frozen expected identities, not proof they loaded in old K:

| Exact path under `C:\Program Files (x86)\BYOND\bin` | Bytes | SHA256 |
|---|---:|---|
| `dm.exe` | 46080 | `8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0` |
| `byondcore.dll` | 4481536 | `4FF6F320D0C63F006F9330CF2A8DDF855EE46C2D5952AAE2A0E38E2DA9AE1AA4` |
| `byondext.dll` | 1976320 | `99B64BD00D97A21CD3BC5252C52A49B991BF6292ABED16802BF035654F771912` |

For each required image, retain compiler PID/creation UTC/exact executable/retained-handle linkage, observation start/end UTC and attempt, query method, target/collector bitness, module-reported full path, module name, base address, mapped size, canonical physical file identity, file length/SHA256, version metadata if available, and per-field errors. Establish the process was active during the observation using its original handle; a later lookup by recycled PID is invalid. Image base/mapped size describe the loaded mapping; on-disk SHA256 is a hash of the attributed backing file, not an in-memory image hash. Keep those meanings separate and verify the backing identity did not change across the observations.

Use `COMPLETE` only when all three required images have authenticated active records matching expected file identities. Record `PARTIAL` when some images were seen but required evidence is missing, `UNAVAILABLE` for enumeration/access failure, `EXITED_BEFORE_CAPTURE` when no active observation was obtained, and `HASH_UNAVAILABLE`/`IDENTITY_MISMATCH` on individual records as appropriate. Preserve first/last seen and all relevant errors. `CAPTURED` by itself is not completeness. If byondext never appears, say `NOT_OBSERVED`; do not force-load it or claim it absent from all execution. Under this full-attribution contract that remains incomplete; relaxing the requirement needs an explicit evidenced contract revision.

Keep a list of all observed non-required images/errors as context. Handle WOW64 physical path resolution honestly; a successful hash of a same-spelled system DLL through filesystem redirection is not automatically the target process's backing image. No post-exit installed-file inventory substitutes for active module evidence. Polling observations do not prove that no transient module ever loaded.

## No-compiler controls required before K

The passing 11:38 Controls archive runs `Invoke-TaskProcess`, not `Invoke-CompilerProbeProcess` or `Get-StateTrial`. Its exit-0/exit-7/timeout fixtures, parser gates, native mutations, and Build dispatch controls remain useful but do not cover the failing path. The working general collector provides patterns to reuse, not an excuse to substitute a different collector in tests.

Add focused ignored-runner controls which invoke the real compiler-process collector with a benign, bounded Windows PowerShell child, and exercise the real state-result/gating/staging path on newly owned fixture files only. They must declare `CompilerLaunched=false`. Do not launch BYOND or change game tests. Required controls:

1. Keep an intentional old-form `New-Object List[object]`/`@($list)` fixture that reproduces the exact ArgumentException/stack under 5.1. In the same host, replacement controls must preserve count/order/record shapes at 0/1/many for modules, samples, descendants, stops, issues, and trial arrays. Include a nested ordered-result fixture; a hashtable extent is not a precise inner throw location.
2. Real collector natural exit 0 and nonzero, with empty stdout, empty stderr, both empty, final no-newline markers, and non-ASCII/raw-byte evidence. Verify actual EOF, byte lengths/hashes, immutable raw result, JSON round trip, and typed empty arrays. Null/incomplete/faulted capture must reject, never pass as empty. Argv fixtures include empty, spaced, quoted and trailing-backslash arguments plus the exact six K arguments; compare observed child arguments, requested JSON and native quoting independently.
3. Actual module helper with changing/refreshed observations: late required DLL, 0/1/many modules, hash unavailable, wrong path/hash/length, enumeration denied, process exits during snapshot, and PID/start mismatch. Missing or unhashed required core/ext must reject; the current false-complete fixture must turn red-to-green. Never substitute installed hashes as observed loads in a control.
4. State dictionary fixture with missing/added fields under StrictMode 2; no-DMB/RSC-only case; old path-comparison fixture; valid contained same-volume staging fixture. Test destination preexists, reparse/ancestor escape, directory masquerading as absent output, altered file identity/hash, and collector-incomplete-with-fresh-output. Rejections must perform zero moves; a normal stage must record its changed path without rejecting unchanged contents.
5. Native observation validation must reject missing/wrong primitive types, nonzero wait result, failed API, inconsistent signed/unsigned bits or hex, managed exit mismatch, timeout and unknown ownership. The diagnostic consistency branch may accept a naturally observed managed `-1`/DWORD `4294967295`/`0xFFFFFFFF` as evidence of a failed compile; the strict compiler gate must still reject it. Don't replace the full native validator with its three boolean fields.
6. Exact known-W classifier: one specified error and the **identities/text** of all three existing configured warnings, one matching terminal summary, no unknown/fatal/unparsed diagnostic, empty stderr, authenticated same input/compiler and consistent natural failure status. Mutate each warning/source/error/summary/native field; all unintended variants reject. Current `Get-StateKnownFocusError` counts three warnings without validating their identities and can bypass unrelated gate rejection via `KnownExpectedWError`; require the existing warning policy and only the specifically expected compile-failure reasons.
7. Transition fixtures: K incomplete -> no R, new diagnostic -> no R, native/EOF/module failure -> no R, any source/environment/shared-state drift or nonempty scratch -> no R. Test all retained child handles, not just a post-root PPID census: a retained child reparenting or surviving must remain attributable and reject transition. Capacity/read-only-RM/unknown-user-process failures stop without touching user processes or inherited artifacts.

Controls requiring simulated race/error records must be labelled simulated; they do not prove native runtime races were exercised. Authenticate any real helper process as a newly created task child. This diagnostic performed only the in-memory subset described above, not this full proposed controls suite.

## Exact bounded next-wave decision sequence

This is a correction/execution handoff, not authority for this report-only worker to run it. The executor must retain all original isolation safeguards. At most **one new K and, conditionally, one new R**; no automatic third/fourth trial, C/F, source experiment, focused-four runtime, full 289, forged-debug, bootstrap, or BUILD gate.

### A. Freeze and preflight before any compiler

1. Implement only the necessary ignored-runner collector/guard corrections above, archive its exact bytes, parse in actual Windows PowerShell 5.1, and pass both existing controls and the actual-path controls. Preserve dirty-worktree/source fingerprints and the frozen archive. Review the final runner before launch; the known current false module gate and staging failure are launch blockers.
2. Recheck branch/HEAD, canonical worktree/data/archive ancestry, ordinary directory/file types, and full path containment. Create a **new**, atomically owned short `data/t8cs-<new>` root, never either old root. Reject existing candidate or any reparse ancestor. Check each copied relative path after canonical normalization; reject `..`, rooted/ADS/duplicate/case-collision aliases, outside includes/resources, hardlinks and unmanifested dependencies. Validate all 23,387 rows/body hashes against the original archive and freeze exact W as row 23,388; preserve separate archive and destination digests with their algorithms.
3. Fresh capacity and path measurements: retain at least `3221225472` free bytes after budgeted preparation/output/evidence allocation, using actual planned manifest/log volume, not merely a stale free-space number. Every planned source/output/scratch/evidence path must be <=220 characters with suffix headroom under LongPathsEnabled=0. The old K planned 204 characters and old post-Controls free `9349787648` bytes are historical, not current clearance. Recheck before each launch and periodically during it; bound evidence growth and stop on reserve breach without deleting old evidence. Include x86 process virtual size/private bytes and system commit, not free RAM alone.
4. Recheck exact installed dm/core/ext identity and host/child environment. Keep the existing same cwd, source/wrapper/defines and same task scratch; only TEMP/TMP are explicitly redirected. Do not invent BYOND_USER, change registry/APPDATA/USERPROFILE, copy credentials or profile caches, change compiler versions, or mistake reserved empty `c`/`l` directories for actual BYOND cache/lock redirection.
5. Read-only global process census must include dm, DreamDaemon, DreamMaker, DreamSeeker, BYOND/pager and relevant task runners. A different dm process with relative argv cannot be declared unrelated just because a substring search misses this worktree; unknown compiler ownership stops the trial. Preserve all user GUI processes. For each possible mutable-resource user, establish disjointness or defer; do not stop it to obtain exclusivity. Retain owner PID/start/path/argv and authenticated child handles; reread identity after opening descendant handles to reject PID reuse.
6. Record inherited `tgstation.rsc.lk`, shared BYOND `cache/byond.rsc` and sidecar, task input/output family and other discovered mutable accesses with file identity/hash/metadata/ACL and absent/present/type state. Read-only Restart Manager Start/Register/GetList must succeed with authenticated users/start identities; use no shutdown/restart call. Record absent paths explicitly rather than claiming they were successfully registered. Check global as well as task resources during the trial, not only before/after. RM no-users is a point-in-time handle observation, not proof of no earlier or later access. Stop on unknown ownership or any shared artifact mutation; preserve the artifact.
7. Inventory the complete project/output family and scratch before K: no DMB/RSC/sidecars/dynamic outputs or unexpected directory at any output path, scratch empty, all ancestors normal. Hold immutable source/W read leases through the pair where possible; otherwise explicitly prove K-post == R-pre as well as each trial's pre/post bytes, path/file identity, ACL/metadata and complete membership. Current per-trial equality alone leaves an unverified between-trial window. Detect added/removed/replaced source entries; leases on only a preselected list do not establish closure membership.

### B. One K-clean-W, then evaluate evidence before transition

Launch through the corrected existing collector, never a bare compiler command:

```text
Executable: C:\Program Files (x86)\BYOND\bin\dm.exe
Arguments JSON: ["-clean","-full_paths","-DCBT","-DCIBUILDING","-DTESTING","task8-runtime-correction-focus.dme"]
WorkingDirectory: <new owned root>\p
TEMP and TMP: <the same new owned root>\s
Bound: 900 seconds from launch, no overlapping task compiler
```

Retain original root handle and PID/start/path/actual argv/parent, start draining streams promptly, refresh active modules while running, retain every observed descendant identity/handle, and collect bounded ownership/RM/capacity/memory samples with reporting at intervals no greater than 60 seconds. A sample with failed CIM/memory/disk/RM queries is partial, not a valid sample merely because an object was appended. Natural root exit alone is insufficient: await all retained children, including reparented ones, establish native wait/API/status consistency and both EOFs, then source/output/shared-state post evidence. No blanket process stop is permitted; any timeout cleanup must be separately within the executor's authority and limited to exact newly owned task identities.

Use separate `CollectorAccepted`, `CompileAccepted`, and `RPermitted` decisions:

- **Collector complete and strict compile PASS:** K evidence may be accepted; R is only eligible after all transition guards pass.
- **Collector complete and the exact frozen known-W failure:** K attribution may be accepted, but `CompileAccepted=false`. Expected diagnostic is `code/game/machinery/status_display.dm:345`, empty diagnostic code, `header_regex.Find: invalid variable`; exactly the frozen testing-mode warning at `_compile_options.dm:156`, TG0001 warning at `__DEFINES/qdel.dm:26`, and loop_checks warning at `code/world.dm:23`, with their full unchanged messages. Require matching summary `task8-runtime-correction-focus.dmb - 1 error, 3 warnings`, consistent natural failed native status and no unrelated gate rejection. Only this predeclared failure is eligible for diagnostic R.
- **Any incomplete collector/native/module/source/output/ownership record, new warning/error, center_cache, unsupported switch, loader/profile dialog, unexpected stderr, resource/input mismatch, timeout or capacity/shared-state drift:** preserve all artifacts and stop. R remains unreached, regardless of how familiar the console text looks.

Only once eligible K evidence is complete may its exact fresh task-owned outputs be staged using the corrected stage comparator. Check file identity and absence-before/time bounds with exclusive writer ownership, not timestamps alone. A fresh RSC and absent DMB are explicitly valid *failed-compile diagnostic inventory*, not a compiler PASS. Preserve staging journal and output hashes; do not overwrite raw process records. Recheck all output-family paths absent in `p`, scratch still empty, unchanged source/W/runner/modules/environment/shared files, successful RM and no concurrent ownership drift before making `RPermitted=true`.

### C. One conditional R-ordinary-W, then stop

```text
Executable: C:\Program Files (x86)\BYOND\bin\dm.exe
Arguments JSON: ["-full_paths","-DCBT","-DCIBUILDING","-DTESTING","task8-runtime-correction-focus.dme"]
WorkingDirectory, TEMP/TMP, source/W, environment and bound: identical to K
```

Repeat the full collector/source/output/native/module/ownership gates, preserve fresh R outputs and exact normalized diagnostic signatures, and stop after this result. Do not switch to C/F or run tests simply because a DMB appeared. The final disposition must distinguish both compiles accepted, both fully attributed known failures, differing diagnostics/clean-sensitive results, and collector rejection. A successful script process or written summary is not compile success. No cleanup of unexpected scratch or inherited outputs follows the pair.

## Meaning of the clean RSC and remaining compiler-state discriminator

Preserved K stdout is 1,060 bytes, SHA256 `7DB27BCE11806F59E3B59B5CF6AE9ACC75DCBF7C8048C4ABBA2436F1D55949B8`; stderr is an existing zero-byte file with the standard empty hash. It reports DM 516.1687, the known status_display error, 1 error/3 warnings, total 3:40. The task project's RSC is **233,897,904 bytes**, SHA256 `8052CC6087AFE998DA8337ECFF63F739688E6EA5CD492ED8AC3E5842E7039D90`, created `10:58:16.8132048Z`, last written `10:59:30.8889859Z`; no DMB. These files show fresh resource-output activity during the recorded clean attempt and the emitted failure diagnostic. They are useful preserved evidence, but missing native/active-module/source-post/ownership records prevent full process attribution or accepted K status.

With a future complete K record, absent-before/fresh-after RSC plus `-clean` would establish that this task-basename RSC was rebuilt and the same W diagnostic survived that project-resource clean mode. It would reject the narrow hypothesis that the error only needs reuse of that preexisting project RSC. It would **not** prove that all compiler state was cleared, source is intrinsically invalid, a DLL was loaded merely because installed, the compiler crashed rather than returned a diagnostic, 233,897,904 is a resource format/size limit, or the RSC is complete/usable. Resource size equality is not byte equality; archived W/C/F RSC hashes differ at this same length. No DMB means there is no accepted program for runtime testing. The installed documentation's clean mode concerns project resource reuse, not a documented reset of all user-profile/compiler state.

If new K and R both have full attribution and match the frozen W diagnostic, conclude only: **the failure is repeatable under both clean and ordinary modes in this authenticated envelope; task-output reuse was not sufficient to explain it**. Shared HKCU/BYOND user state, unobserved loader/input accesses, and x86 address-space/commit conditions remain potential discriminators unless directly excluded. TEMP/TMP isolation, empty task scratch, unchanged final cache hashes and sparse RM/module polls do not exclude them.

The remaining in-scope *kind of discriminator* is a bounded, exact-child file/registry/image-load access observation (plus x86 virtual/private/commit evidence), using an already available approved read-only tracer, to identify an actual participating outside path, shared cache/lock, image or input failure. Freeze source/W/argv and do not patch the diagnostic sites to probe this. Prior bounded checks found no installed Procmon/Handle/Process Explorer tool; this wave has not installed or enabled one. Do not invent trace coverage, run an unbounded global trace, install a driver/tracer, or start a third compile under the two-trial authority. If suitable capture is available and specifically approved, arrange it within the approved pair; otherwise request a separate bounded diagnostic wave after reporting K/R.

If observations show required shared mutable profile state and no documented supported per-process redirection exists, a supported isolated profile or alternate installed/authenticated toolchain is a **new-authority** discriminator, not an automatic runner fix. The repository pin 516.1685 versus installed 516.1687 is context, not authorization to download/switch. If both trials instead pass, the prior handoff calls for a separately authorized same-source ordinary baseline/isolation crossover or directly demonstrated corrected bad access; this is also not an automatic third/fourth trial. No result authorizes changes to `status_display.dm`, `color_adapter.dm`, warning/exit policy, instrumentation, apartment source, or Task 9.

## Verification and handoff status

This wave freshly parsed the full current runner in Windows PowerShell 5.1 with zero syntax errors; ran only in-memory type/binder/JSON/hash/state-comparison/module-helper fixtures and a read-only own-process module query; inspected the preserved K/Controls records and current source; and wrote this report. The synthetic required-module hash failure reproduced false completeness, and the pure stage comparator reproduced false comparison on path-only relocation. Those are diagnostic controls, not a corrected-runner pass. No full Controls, compiler, runtime, raw-delete suite, matrix, build, or source tests ran in this wave.

Before the report edit, branch/HEAD and current runner hash matched the identities above; tracked-diff SHA256 was `BF61CFBB10D13B0F9318BF8159334A8D8D7D94304CA86FA6701B4049B179B4AA`, calculated from UTF-8 `git diff --binary --no-ext-diff | Out-String`. Final verification must preserve that fingerprint and prior status set except this one added report, run `git diff --check`, and check report whitespace/code-fence/PowerShell-block syntax. These checks establish report/preservation hygiene only. Task 8 remains incomplete and non-deployable; old K is unaccepted and R has not run.

Post-edit verification at `2026-09-15T12:04:30.4969959Z` confirmed unchanged branch, HEAD, tracked-diff fingerprint and ignored-runner hash, with exactly this report added to the prior status set and no removed entries. `git diff --check` exited zero; the report had no trailing-whitespace lines, 10 balanced fence markers, and its one PowerShell proposal block parsed without errors. Final report hash is supplied in the worker handoff rather than embedded recursively here.
