# Apartment Task 8: authenticated current-source checkpoint handoff

Date: 2026-09-15. Diagnostic wave only; no compiler/runtime launched and no source, test, runner, map, index, or branch changed by this wave.

## Decision

Historical Cgood bodies are **not required for a new, prospective causal experiment**. An accepted fresh compile of the current bytes can establish B0; an authenticated byte snapshot of those same bytes can then supply B1 without reconstructing history. Historical Cgood bodies remain necessary to replay the *particular historical Cgood/Cbad source transition*. A hash/length manifest is not a recoverable source body.

There are two important qualifications:

1. All three current bodies exactly match Cbad, not Cgood. The disputed preview/post-return observers are already present. A passing fresh B0 would be a non-reproduction of the archived Cbad failure, not a source repair or proof that the old transition was understood. A failing fresh B0 ends this wave of the protocol before any source snapshot-for-mutation or source edit.
2. There is no authenticated, unapplied three-file observer patch in the retained artifacts. Do not apply the existing observer twice, derive an inverse from the 24/16/323-byte size differences, or call a guessed removal “Cgood.” The systemic brief's useful next observer belongs at the actual release rejection, not at another post-return guess. That entails additional production owners, described below. A prospective A must be reviewed and its complete write set snapshotted before it is applied.

The immediate next action is one bounded current-byte compile. No historical-body search is a prerequisite to that action. Acceptance of that compile permits a new checkpoint; it does not authorize a runtime/matrix pass claim.

## Authority and materials read

Worktree only: `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`; branch `apartments`; HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. Preserve the parent checkout and all inherited work. No commit, push, merge, reset, discard, new worktree, Task 9 expansion, or new concrete Task 8 test types.

Read the complete binding spec `docs/superpowers/specs/2026-08-29-apartment-anti-grief-design.md`; the introduction, Task 8, and handoff requirements of `2026-08-29-apartment-anti-grief.md`; the complete `2026-09-09-apartment-astra-task8-finish.md`, `2026-09-15-apartment-task8-systemic-boundary-correction.md`, latest complete `2026-09-14-apartment-task8-luna-report.md`, latest complete `2026-09-14-apartment-task8-orchestration.md`; and the complete stable `data/task8-warning-policy-run.ps1`. Read Appendix A of `2026-09-14-apartment-task8-astra-audit.md`: retain exact 289-path equality. No nested AGENTS.md was found in this worktree.

All top-level regular files in the retained `data/task8-warning-policy-compile-focus-*` and `data/task8-cosmic-*-compile` directories were read/hashed and their JSON parsed, including unsuccessful-launch archives. Compared complete source-inventory rows, not just the reported digest. Also inspected the cosmic manifests/input wrappers, latest runtime record/report/gate/results, bare-world native-status evidence, and latest control summaries. Files in game-managed `tmp` were not treated as durable recovery sources.

## Authenticated current state and ownership

At audit: 52 tracked modified paths, 3,796 insertions/427 deletions against HEAD, no staged changes or tracked deletions; 19 untracked paths before this report. These are inherited changes, including Task 9 files. The PreTask comparison used by the runner is `680c0df7596d5e873db62bbf27d67c259bed6763`; neither it nor HEAD is a substitute for the current desired dirty bodies.

All three bodies are BOM-free, LF-only, attribute `Archive`. UTC timestamps below are filesystem values, not inferred edit provenance.

| Path | Bytes; LF count | SHA-256 | Creation UTC; LastWrite UTC |
| --- | --- | --- | --- |
| `code/modules/unit_tests/~nova/apartment_anti_grief.dm` | 646502; 10005 | `D54770CBC28B0ADC3AF9F1B55AFE32F3DFD542A5572B6631F4DACD505A2CBAF8` | `2026-09-08T13:17:07.0123393Z`; `2026-09-15T04:45:51.8551001Z` |
| `code/modules/unit_tests/~nova/apartment_task8_pool.dm` | 66884; 1149 | `0882B57DED432E766349D616BDDA87CC771076B714792299AC6CD373BC64CE82` | `2026-09-08T13:17:07.0193646Z`; `2026-09-15T04:46:21.4662524Z` |
| `modular_nova/modules/condos/condo_preview.dm` | 11634; 176 | `3FBFF0FECB001AE608FAC3D49CEB70767BF333DE06D8666672DFFAF90D0B4119` | `2026-09-08T13:17:11.8146682Z`; `2026-09-15T04:46:21.2679019Z` |

Index blobs, respectively: `d34c4d2dfa9a782e12a64183e69bd677f3e4d551`, `ba7099cdfa4cff8b254c8d5bb9c0baca6a191ac7`, `7c4c4ed86264bed2a713fccf51cbfaaabe31a4e5`. Diff numstats against HEAD are `791/182`, `579/0`, and `57/3`. The whole-file diffs include prior production repairs and fixture work, not just the disputed observer. Never reverse the full diff or restore an index/commit body to remove instrumentation.

Current stable runner: 196705 bytes, SHA-256 `BE46ADE6A59F75D17542CD844290C0C6F88D4E7C80DE1BD7CA68BD42B76A993A`, LastWrite UTC `2026-09-15T06:41:36.230Z`. The ledger's older runner hash is not the current executable hash. `tgstation.dme`: 633235 bytes, SHA-256 `FF209438ED32D022A1F3B7F0ACB69E89D2D7126A208E881C24574EB9D5DDB5C9`.

### Current observer locations, not an authenticated historical patch

- `apartment_anti_grief.dm:1-102`: global event storage/sequence and scalar serialization, `apartment_task8_reservation_identity`, `apartment_task8_emit_event`, and the final event. The current final event counts fixture terminals; it is not the required real identity census.
- `apartment_task8_pool.dm:482-514`: `/datum/unit_test/apartment_real_preview_releases_exact_claim/Run()` begins its cleanup witness, uses the real photograph path, then inspects retained claims. At 502/509 it gets a typed barrier through `claim.vars["server_release_clear_guard"]` and computes `guard?.violation_reason || claim.vars["secure_allocation_failure_reason"] || "unknown"`. The emitted failure is observed after return.
- `condo_preview.dm:106-176`: `/datum/map_template/condo/proc/photograph()`. Existing UNIT_TESTS event blocks start at 114, 124, 138, and 153. Lines 154-155 retrieve the typed barrier and the same post-return fallback reason. The production release decision is at 152 and the retained-claim failure remains at 169-172. Preserve that production behavior.

Those expressions do not establish which predicate first returned FALSE. `release_and_qdel_turf_reservation()` in `apartment_secure_reservation.dm:1008` calls `reservation.Release(TRUE, clear_guard)`; the override at 500 dispatches `release_apartment_guarded_reservation()` at 11. That owner has distinct early exits before and after guard creation. `create_apartment_reservation_release_guard()` in `apartment_container_cap.dm:1062` separately checks footprint, evacuation, and sealing. The later `violation_reason` is neither a complete chronology nor a substitute for those missing decisions.

For a useful prospective A, instrument those actual first-rejection boundaries under UNIT_TESTS with immutable scalar operation/claim/footprint identity and a first-write-only predicate label. Preserve short-circuit evaluation order, evaluate each predicate once, and do not add yields, cleanup, list normalization, new guards, or changed returns. Where a compound condition cannot reveal the first predicate without restructuring, review that exact restructuring explicitly; do not claim it is literally no behavior change without proof. Snapshot at least the three audited files **plus** `modular_nova/modules/condo_apartments/code/apartment_secure_reservation.dm` and `modular_nova/modules/condo_apartments/code/apartment_container_cap.dm` before that five-file change. Any additional emitter, subsystem, or turf-clear edit requires inclusion before mutation, not after it.

## Archive reconciliation and recovery search

| Evidence | Result and authenticated boundary |
| --- | --- |
| Cgood: `data/task8-warning-policy-compile-focus-20260915T043230144Z` | PID 32192; native `0x00000000`; 0 errors/3 warnings; accepted. Native start `04:32:41.5372116Z`, wrapper end `04:34:12.7508556Z`. 11270 inventory members, digest `F2BC53D5C4B9F63400119C7BB926528ABE9262582C6ED40FA41DE3ECA1914D68`. |
| Cbad: `data/task8-warning-policy-compile-focus-20260915T044638026Z` | PID 35736; native `0xFFFFFFFF`, managed -1; 1 error/3 warnings; rejected. Native start `04:46:49.4737096Z`, wrapper end `04:48:18.8639486Z`. `status_display.dm:345: header_regex.Find: invalid variable`. Digest `FAB50FE0BC83B612C551CFBA2F2CB6E5047B653803581A51C9937FF36B62223A`. |
| Prior actual observer syntax rejection: `...20260915T044247703Z` | Native `0xFFFFFFFF`; `condo_preview.dm:154: room.server_release_clear_guard.violation_reason: undefined var`. Do not conflate this diagnostic with the subsequent status-display failure. |
| Earlier cosmic B1/A/B2/R | B1 and B2 have equal 11261-member byte inventories and both reject `cosmic_runes.dm:77: loc_connections: invalid variable`; A passes with 4 warnings; R passes with 3. Only anti-grief bytes differ in B/A/B. The B1/B2 anti-grief LastWrite timestamps differ, despite equal bytes. This supports input sensitivity, not fully time-identical causality or a proven compiler defect. |

Cgood source bodies were 646478/66868/11311 bytes with SHA-256 values, respectively:

```text
842604178C23DFCDDE2C0B087BB9C81B56279DC1128F65D0E8179BC8C6ADC978
65C0E1DEA2968025DD99FC2DBECCDDC679C684313B067E2AF4759A1A1E157AB2
E18EAC65C0FAFEB0262141825C6948C82DDB35A671CCAE72308B2D5D6856810A
```

Compared every Cgood/Cbad inventory row: exactly those three differ; 11267 others match. Both inventories have matching pre/post digests within their own run. Both launch records identify runner `15A0996325B19C73D5030838350A7B5FB34DD7CA50D8D685DE0782E3352525BE`, not the current runner. Source inventories have paths/lengths/hashes but no bodies or source timestamps. Their scope is not every possible compiler resource.

Cgood `compiler-gate.json`: 8231306 bytes, SHA-256 `527B89741E266552838053F26BE7EE6E2CBE2D9139B8B706A4777F576BAFDF55`; `result.json`: 4424 bytes, `0AB3678EE48E9D63348E24697F94D6AC03E9B48048431A368EF37DCBFA0057C8`. Cbad equivalents: 8235528 bytes, `CEF4B26457BA456773909EDF3A4B7003CDFFDB02DBF74B1F7F8396E05FC013A9`; 4523 bytes, `A0DF2FC6ABCB6A27A52EEE7513DE2ED27752BB196D5F7050E471958DB0F42A22`.

Each Cgood/Cbad directory has only `compiler-gate.json`, `diagnostics.json`, `index.json`, `result.json`, `source-post.json`, `source-pre.json`, `stderr.log`, and `stdout.log`. No `.dm` bodies or retained output subdirectory exist there. A DMB or diagnostic text cannot authenticate the missing source body.

Recovery search covered every `data/task8*` file/directory recursively without following links: 3295 files in 1098 nested directories. There were no file-size candidates for any of the six Cgood/current target sizes; no `.dm`, `.bak`, `.backup`, `.patch`, `.diff`, ZIP/7z/tar/gzip/xz/bzip2 source container; and no matching-length decoded string body in 1035 JSON documents plus 4076 JSONL records. Root-level Task 8 artifact search found only the inherited `task8-focused-gate-focus.dme`. This is a bounded task-artifact search, not proof that no copy exists anywhere on the machine, in editor history, or in private storage. No historical body was recovered or reconstructed.

## Executable immediate gate: current-byte compile, no source mutation

The following commands are for the next authorized executor, not a record of commands run in this diagnostic wave. Run only in the assigned worktree. First obtain the parent orchestrator's exclusive writer lease: one executor, no other agents/editors/formatters/builds writing this worktree. Do not kill any unidentified process. Keep the lease until the run has closed its exact process tree and streams. A named mutex or lock file coordinates cooperating executors; it is not an operating-system lock on source files.

```powershell
$ErrorActionPreference = 'Stop'
$taskRoot = 'C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra'
Set-Location -LiteralPath $taskRoot
if ((git rev-parse --show-toplevel).Trim().Replace('/', '\') -ne $taskRoot) { throw 'Wrong worktree' }
if ((git branch --show-current).Trim() -ne 'apartments') { throw 'Wrong branch' }
if ((git rev-parse HEAD).Trim() -ne 'ba753dfefccab2f4f489119f1bdc3f5b6047c50d') { throw 'HEAD changed' }
$taskPaths = @(
    'code/modules/unit_tests/~nova/apartment_anti_grief.dm',
    'code/modules/unit_tests/~nova/apartment_task8_pool.dm',
    'modular_nova/modules/condos/condo_preview.dm'
)
$taskExpected = @(
    'D54770CBC28B0ADC3AF9F1B55AFE32F3DFD542A5572B6631F4DACD505A2CBAF8',
    '0882B57DED432E766349D616BDDA87CC771076B714792299AC6CD373BC64CE82',
    '3FBFF0FECB001AE608FAC3D49CEB70767BF333DE06D8666672DFFAF90D0B4119'
)
for ($i = 0; $i -lt $taskPaths.Count; $i++) {
    if ((Get-FileHash -LiteralPath $taskPaths[$i] -Algorithm SHA256).Hash -ne $taskExpected[$i]) {
        throw "Current body changed; audit before continuing: $($taskPaths[$i])"
    }
}
$taskRunner = Join-Path $taskRoot 'data\task8-warning-policy-run.ps1'
if ((Get-FileHash -LiteralPath $taskRunner -Algorithm SHA256).Hash -ne 'BE46ADE6A59F75D17542CD844290C0C6F88D4E7C80DE1BD7CA68BD42B76A993A') { throw 'Runner changed' }
git status --porcelain=v1 -uall
git diff --numstat
git diff --cached --stat
Get-Item -LiteralPath $taskPaths | Select-Object FullName,Length,CreationTimeUtc,LastWriteTimeUtc,Attributes
Get-CimInstance Win32_Process | Where-Object {
    $_.Name -in @('dm.exe','dreamdaemon.exe','DreamSeeker.exe') -or
    ($_.CommandLine -and $_.CommandLine.Contains($taskRoot))
} | Select-Object ProcessId,ParentProcessId,CreationDate,ExecutablePath,CommandLine

# Review the exact process inventory. Stop on competing/unknown ownership.
# The existing runner creates this wrapper and refuses existing case artifacts.
$taskBase = Join-Path $taskRoot 'task8-runtime-correction-focus'
foreach ($suffix in @('.dme','.dmb','.rsc','.lk','.rsc.lk','.dyn.rsc','.dyn.rsc.lk')) {
    if (Test-Path -LiteralPath ($taskBase + $suffix)) { throw "Existing artifact, preserve and resolve ownership: $suffix" }
}
$taskBeforeDirs = @(Get-ChildItem -LiteralPath (Join-Path $taskRoot 'data') -Directory |
    Where-Object Name -like 'task8-warning-policy-compile-focus-*' | ForEach-Object FullName)
& 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $taskRunner -Mode Compile -Case Focus -TimeoutSeconds 900
$taskWrapperExit = $LASTEXITCODE
$taskNewDirs = @(Get-ChildItem -LiteralPath (Join-Path $taskRoot 'data') -Directory |
    Where-Object { $_.Name -like 'task8-warning-policy-compile-focus-*' -and $_.FullName -notin $taskBeforeDirs })
if ($taskNewDirs.Count -ne 1) { throw 'Missing/ambiguous new evidence; do not select by latest timestamp' }
$taskB0Evidence = $taskNewDirs[0].FullName
$taskB0Gate = Get-Content -LiteralPath (Join-Path $taskB0Evidence 'compiler-gate.json') -Raw | ConvertFrom-Json
$taskB0Process = Get-Content -LiteralPath (Join-Path $taskB0Evidence 'result.json') -Raw | ConvertFrom-Json
if ($taskWrapperExit -ne 0 -or $taskB0Gate.Accepted -ne $true -or
    $taskB0Process.NativeExitUInt32 -ne 0 -or $taskB0Process.ManagedExitInt32 -ne 0 -or
    $taskB0Process.NativeExitHex -cne '0x00000000' -or
    $taskB0Process.ProcessCompleted -ne $true -or $taskB0Process.StreamsComplete -ne $true -or
    $taskB0Process.TimedOut -ne $false) { throw 'B0 rejected: preserve evidence and stop WITHOUT SOURCE MUTATION' }
for ($i = 0; $i -lt $taskPaths.Count; $i++) {
    if ((Get-FileHash -LiteralPath $taskPaths[$i] -Algorithm SHA256).Hash -ne $taskExpected[$i]) { throw 'Source changed during B0' }
}
$taskB0Evidence
```

Do not parse the word “saving” or a DMB's existence as acceptance. Independently read the new stdout/stderr, diagnostics, terminal summary, native-status fields, output freshness and source-pre/post records. A source error, nonzero native result, unknown warning, incomplete stream/tree, missing record, timeout, or changed input is a stop, not an invitation to edit `status_display.dm`, `cosmic_runes.dm`, or another apparent victim. Do not retry until something passes. Failed B0 evidence may be preserved; no source rollback is needed because no source was changed.

The runner has a 900-second process bound; the orchestration tool must yield/check at intervals no longer than 60 seconds so the user receives status. If the tool call is interrupted, establish the owned compiler PID/start/handle state before starting another run. Never infer termination from a missing wrapper response.

## Causal-envelope gate before A

The immediate command establishes whether the current sources compile under the current runner. It does **not alone** satisfy the systemic brief's complete causal-envelope contract. Before treating it as causal B0, close these runner/collector gaps and freeze that harness for all three trials; if the harness changes after the preliminary compile, perform the single new B0 under the frozen harness before any DM edit:

- `Get-SourceInventory()` at runner line 183 records length/hash, not source timestamps; its roots omit `modular_aphelion` and non-DM resources. Supplement it with a sorted complete repository compile-input/resource inventory, including untracked inputs, included map JSON/DMF/DMI/resources, exact wrapper/include closure, path, size, byte hash, CreationUtc and LastWriteUtc. Explicitly exclude only task evidence/output paths and non-input metadata; record the exclusion list. Compare every row before/after each launch. Stop on unaccounted changes.
- Freeze compiler `C:\Program Files (x86)\BYOND\bin\dm.exe`, version 516.1687, SHA-256 `8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0`; observed loaded-module paths/hashes and architecture, not a list of installed DLLs; exact working directory; observed process parent/argv/start; explicit environment and a non-disclosing digest of inherited environment. Never print secret environment values.
- Exact argv: `-full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme`. The four-case wrapper is 369 ASCII/LF bytes, SHA-256 `BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`. Keep basename, bytes, creation/LastWrite timestamps, include order, and flags identical across B0/A/B1. The inherited `task8-focused-gate-focus.dme` belongs to prior controls; preserve it.
- `New-CaseInput()` at 330 unconditionally creates the wrapper. Do not use repeated delete/recreate as an unreported “identical” input. A narrow pre-B0 runner option may reuse only the authenticated, immutable wrapper while still rejecting pre-existing DMB/RSC/lock/dynamic outputs. Default behavior must remain fail-closed. Capture the new runner body/hash before B0; do not patch the harness between trials. Alternatively use an audited task-owned launcher of the same frozen compiler/parser functions, with an equally complete process envelope; do not improvise shell exit-code acceptance.
- `Invoke-TaskProcess()` at 1084 retains the root but does not persist a handle-bound registry of all observed descendants through reparenting. Its `RootCommandLine` is reconstructed; module identity is not observed. `Read-CompletedStream()` can read a file while an inherited writer remains open. Fix/verify collection, not just record-shaped rejection fixtures. Keep native zero mandatory. Freeze parser/policy/control hashes across trials.
- Fix artifact names `.rsc.lk`, `.dyn.rsc`, `.dyn.rsc.lk`, not only `.lk`. Archive exact outputs after owned handles close into each trial's unique task-owned evidence directory. Verify hash/size and freshness before moving an output; move only an explicitly enumerated owned file to an absent destination. Preserve partial rejected outputs as rejected. Do not use glob deletion, global compiler-process kills, or game-managed tmp.

These are evidence-collector corrections already within the systemic brief, not source-performance or production fixes. Do not convert this prerequisite into a heavy matrix/build wave. A failed preliminary current compile still stops source work immediately.

## Authenticated snapshot and mutation transaction

After accepted B0 only, create a unique directory under `data\task8-authenticated-source-<UTC>-<GUID>`, outside game-managed tmp. Save the run UUID, exact worktree/branch/HEAD, owner PID/start time, frozen runner/parser/compiler hashes and B0 evidence path. Hold a worktree-specific named mutex plus a durable `owner.json`; never steal an abandoned lease automatically. Preserve each prior lease record.

Snapshot the exact three current bodies first; extend the immutable manifest to every prospective A target before touching any live target. Use raw bytes, never `Get-Content | Set-Content`, encoding conversions, newline normalization, a Git checkout, or a reverse full-file diff. Record for each file: normalized absolute/relative path, length, SHA-256, CreationUtc, LastWriteUtc, attributes, ACL/SDDL and, if applicable, stream/reparse status. Reject reparse paths or unaccounted alternate streams; preserve ACLs. LastAccessTime is observational and may change merely by reading; record it but do not use it as proof of source equality.

Acquire all target read handles with sharing that denies write/delete while copying; hash the bytes read through those same handles. Write each backup with `FileMode.CreateNew`, flush to disk, independently reread/hash it, then rehash the still-locked original. Publish the completed immutable manifest only after every body and metadata row agrees with the accepted B0 inventory. A partially written snapshot is never usable. Keep source handles/lease through candidate staging, or reacquire all and require exact B0 hash/metadata equality before mutation. An unexpected change aborts without overwriting that target.

Candidate A must be produced in the task-owned snapshot staging tree using `apply_patch`, not by live experimentation. Record the complete unified patch, its SHA-256, exact symbol rationale, and before/after bytes/hashes for every path. Recheck that its changed-path set equals the declared write set and that every preimage equals B0. This staged forward patch is a new experiment, never an assertion that historical Cgood was recovered. If no precise observer-only patch has been reviewed, stop at the accepted checkpoint; there is nothing legitimate to apply yet.

### Atomicity and concurrent-change safety

Do **not** call hash-then-`File.Replace()` an atomic compare-and-swap. Its API accepts paths, not an expected source hash/file identity; replacing creates a backup but does not supply a compare predicate. A competing writer can change a path between a prior hash and replacement. The documented sharing modes can deny write/delete access for the lifetime of a held handle, but an advisory mutex alone cannot do that. [Microsoft File.Replace](https://learn.microsoft.com/en-us/dotnet/api/system.io.file.replace?view=net-9.0), [Microsoft CreateFileW sharing rules](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-createfilew).

Safe execution choices must be explicit:

1. **Strict atomic replacement required:** stop before A unless an audited replacement helper can enforce the expected live identity throughout the operation, with scratch-file tests proving that an intervening writer/rename is rejected without overwrite. Plain `Move-Item -Force`, `Copy-Item -Force`, `File.Replace` after an unlocked hash, and `git apply` against live unlocked files do not meet this requirement. Do not invent such a helper during a failing compiler trial.
2. **Guarded, interruption-recoverable byte replacement:** retain all target handles opened `Open/ReadWrite/FileShare.Read`, verify all preimage hashes/metadata through those handles before writing any file, then write/flush each exact staged body through its same retained handle. This denies ordinary concurrent content writers/deletes and satisfies the no-unexpected-overwrite guard, but is deliberately **not atomic publication**. Obtain agreement to this explicit atomicity tradeoff before using it. Journal `prepare` and `applied` records, each flushed before the next state change. An interruption can leave a partial file; stop and preserve it, do not blindly restore it as if it were authenticated A.

For option 2 the exact byte operation, after all manifest/lease/preimage checks, is:

```powershell
# $taskHeld is the retained FileStream for this already-validated target.
# $taskAfterBytes are authenticated raw candidate bytes (A, or B0 for restoration).
# Do not reopen the live path between the preimage check and this operation.
$taskHeld.Position = 0
$taskHeld.Write($taskAfterBytes, 0, $taskAfterBytes.Length)
$taskHeld.SetLength($taskAfterBytes.Length)
$taskHeld.Flush($true)
$taskHeld.Position = 0
$taskSha = [Security.Cryptography.SHA256]::Create()
try { $taskWrittenHash = ([BitConverter]::ToString($taskSha.ComputeHash($taskHeld))).Replace('-', '') }
finally { $taskSha.Dispose() }
if ($taskWrittenHash -cne $taskExpectedAfterHash) { throw 'Written body mismatch; preserve journal and STOP' }
```

This fragment is not a stand-alone restore script and must not be run without the all-file lease/manifest/preimage checks above. No unconditional restoration belongs in `finally`; `finally` only releases owned handles after recording the last known state. A three-file operation is not a multi-file atomic transaction under either choice. Compile only a fully authenticated A or fully restored B state, never a partially published set.

### Trial sequence and interruption recovery

1. B0 accepted and frozen envelope; immutable `B0/bodies/` and metadata manifest published and independently verified. Record full Git status/diff metadata and the frozen 289-path manifest hash. Outside-write-set source/resource equality is mandatory throughout.
2. Stage reviewed A, archive patch and exact A bodies/metadata. Guard **all** live targets against B0 before any publication. If one differs, abort without writing any target. After publication, verify all A hashes and the whole-input delta; no runtime yet. Use the same compiler invocation and 900-second bound for A and preserve its complete accepted/rejected evidence.
3. Close A's exact process tree and streams before restoring. Reacquire all target mutation handles; require every target to equal its exact expected A bytes/metadata, and every snapshot body to equal its immutable B0 hash. If any differs, stop without overwriting it or restoring other files. Never substitute “current Git diff looks similar.” Restore only authenticated B0 bodies, restore original CreationUtc/LastWriteUtc/attributes/ACL as supported, and verify equality. Metadata restoration must be checked, not silently ignored.
4. Compile restored B1 with the frozen wrapper/envelope. B1 source bytes and relevant metadata must equal B0 across the complete inventory. A rejected B1 invalidates a clean causal conclusion even if the three hashes match. Do not change unrelated source to make it pass.
5. If interrupted, first identify the recorded owner PID **and start time**, exact compiler root/descendants/handles and surviving streams. A PID alone may have been reused. Do not take over an active or unidentifiable owner. Read immutable manifests and the flushed journal; classify each live target as exact B0, exact A, missing, or unknown/partial. Only exact recorded states qualify for a guarded transition. Unknown/partial/missing states require operator review with all backups preserved; they are not authorization to overwrite. A mixed known B0/A set may be completed only after verifying the journal, all hashes, no competing writer, and taking a new exclusive lease; no compile until uniform.
6. Normal outcome leaves B1 restored to the exact current desired pre-experiment state, which already contains the existing observer. If the systemic brief's newly reviewed A is the desired lasting instrumentation, reapply its archived exact candidate after B1 acceptance with B0 preimage guards and record a distinct `A-final` state. Compile A-final afresh before runtime; B1's output cannot stand in for A-final. Never leave a compiler-rejected A as an alleged usable checkpoint. If any guard prevents this, report the actual retained state, not “restored.”

Preserve snapshots, patches, manifests, journals and all three trial archives until the parent explicitly accepts the handoff. No automatic snapshot cleanup. Only generated task-owned wrappers/outputs may be archived/removed, using exact validated paths and hash guards after process ownership is closed. Do not touch unrelated temp artifacts, the inherited focus wrapper, caches, or previous evidence. No source/test/map cleanup is authorized by this experiment.

## What outcomes prove and what they permit

| B0 / A / B1 | Permitted conclusion and next gate |
| --- | --- |
| B0 rejected | Current bytes do not establish a usable baseline under that launch envelope. Preserve diagnostics and stop without source mutation. No inferred Cgood, no rollback, no production repair, no runtime/matrix. Report a source/compiler/collector blocker according to actual evidence. |
| accepted / rejected / accepted; complete equal envelope except declared A | Strong evidence that this exact prospective source delta changes compiler acceptance under the captured conditions. It does not identify the faulty token, establish a compiler bug, or prove that an unrelated reported file is defective. Restore B; request/perform only separately authorized bounded delta minimization or observer redesign, then new checkpoint proof. |
| accepted / accepted / accepted | The reviewed delta does not reproduce a compiler rejection in these trials. It is compile-viable, not behavior-neutral or runtime-correct proof. A-final plus accepted compile may proceed to the systemic brief's bounded real first-rejection observation. |
| accepted / either / rejected | Restoration/envelope verification failed or compiler behavior changed despite restored inputs. No stable causal attribution; preserve everything and stop. Do not call A the cause. |
| any trial has changed non-target inputs, different wrapper metadata, unresolved process/stream ownership, unknown warnings or missing evidence | Inconclusive experiment regardless of printed error count. Correct the evidence boundary before further source work. |

Historical Cbad failure followed by passing current-byte B0 remains a separately recorded non-reproduction: current sources match the three Cbad bodies, but the historical collector/environment/complete resources were not fully frozen. Do not promote that pair to “nondeterministic compiler” or “fixed.”

## Downstream systemic gates remain binding

The source-recovery substitution removes only the requirement to possess unavailable historical bodies before establishing a new baseline. It does not waive any systemic correction:

- Latest real run `data/task8-warning-policy-runtime-focus-20260915T043511140Z` has four selected/persisted/observed PASS results but is rejected. Its 17 ordinary preview claims emit begin/expected_fault/retained, not exact successful terminal release; native DreamDaemon status is `0x00002BC0` / 11200. `runtime-report.json` SHA-256 is `C4CE4378C8F7EE786ECE65CA57A93C7618B679DFF51829FEC5C07F8070A66425`. This is not a clean focused pass.
- Bare-world `data/task8-cleanup-status-baseline-20260915/process-evidence.json` records the same DreamDaemon binary and genuine native `0x00006F89` / 28553. It shows apartment/rustg code is unnecessary for that particular nonzero exit, not that nonzero exits are acceptable or that all cleanup evidence is sound. Keep native zero required.
- Latest controls `data/task8-warning-policy-controls/20260915T064149247Z/summary.json` SHA-256 `1BF4EABBA689FF186892E5A1FE55EB719A86876831F972DFC7FA5D0A041006D4`; runtime summary `FF5D3F97754508D06BF77645047FBACEE424D22CD3E7D2D1D667496F7C455475`; fixture hashes `DBFD06682B167AA8D723CAE12943FB3CF0B6EB7628D4A37F7EA15EFA9E052DE4`. Recorded PASS: 3 process, 6 parser, 7 reject fixtures; 1 accepted/38 rejected runtime fixtures; 1 accepted/30 rejected native fixtures; 6 Build dispatches. These are parser/record controls, not proof that real reparented children/inherited output writers are collected correctly.
- Before production release repairs, obtain the actual first rejected predicate for each failed preview/claim, carrying exact immutable owner/run/operation/lease/footprint identity. Preserve failed claims/barriers; never classify ordinary preview retention as an expected fault merely to pass a gate. Make only the evidence-identified owner-local correction.
- Bind event expected RunId, contiguous sequence, owner/test/branch/lease identities, required disposal and terminal transitions; pair raw escrow evidence by exact owner/lease, not only phase/reason. Produce a real post-bootstrap identity census of live reservations, guards, escrow roots, pending/quarantined pool state, exact registry/footprint ownership, and current desired survivors. A digest of emitted fixture-terminal counts is not that census.
- Audit cold preview cache and template inputs without deleting unrelated caches. The current runner's Dragon-only cache-delta assumption does not establish the complete ordinary preview population. Preserve strict preview success/release checks and real no-survivor teardown.
- Only after collector, compiler, first-refusal, native-status and identity-census gates: accepted four-case runtime with clean exact teardown; the specified preview and affected existing focused cases; then frozen 289-case coverage, separate normal debug rejection, and required build/lint verification. No heavy matrix/build was authorized or run in this diagnostic wave.

## Handoff status

Authenticated current bodies and bounded artifact search are complete. No historical source body was recovered. The safe immediate next action is the single current-byte compile above. A prospective observer experiment is conditional on accepted B0, a complete reviewed write set, frozen causal collection and an explicitly safe mutation/atomicity choice; it is not blocked solely by missing Cgood. This report is the only file added by this diagnostic wave. Task 8 remains incomplete.

Report verification: both embedded PowerShell blocks parsed with the Windows PowerShell parser; no execution of those blocks was performed. Tracked `git diff --check` and a separate report trailing-whitespace scan passed. The three source hashes and stable runner hash still equal the audited values; final Git status adds only this report to the inherited path set. These are report/static checks, not a compile or runtime pass.
