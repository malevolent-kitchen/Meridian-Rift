# Task 8 focused-gate residual diagnostic

Date: 2026-09-14. Status: DIAGNOSIS COMPLETE; corrected native gate remains pending.

Both residuals are outside apartment production logic. The ants warning is a previously observed compiler diagnostic on an unchanged, used local; accept only that exact diagnostic as an optional baseline warning. The null exit code is a reproduced Windows PowerShell process-handle defect; repair the runner before another compile. No production or test source change is indicated.

Scope: read-only diagnosis and this report in `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`, branch `apartments`, HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. The four required briefs/addenda were read. No local `AGENTS.md` was found by the hidden-file-inclusive scan. No BYOND compile/runtime, source/test/runner edit, dependency installation, parent-checkout operation, new worktree, Task 9 work, commit, push, merge, reset, or discard occurred. Short hidden no-op child-process probes wrote no files; redirected output used the Windows NUL device.

## 1. Ants warning: established baseline, no source repair

The exact diagnostic is:

```text
code/game/objects/effects/decals/cleanable/ants.dm:27:warning (unused_var): ants: variable defined but not used
```

`ants.dm:25-28` declares the local and immediately uses it as the receiver of `ants.update_ant_damage()`. Neither line is conditional. `tgstation.dme:2782-2788` includes the base cleanable and ants files normally. Source searches found no `ants` macro definition/undefinition and no macro or conditional replacement of `handle_merge_decal` or `update_ant_damage`.

The source call chain explains why the local must remain: `cleanable.dm:26-30` finds an existing same-type decal, calls `handle_merge_decal(other)`, and retires the new decal. The parent merge (`cleanable.dm:69-78`) transfers reagent quantity into the surviving merger. The ants override then updates that survivor's damage component and appearance (`ants.dm:30-48`). Its initializer and VV editor also call the update; fire ants override its damage bounds (`ants.dm:86-87`), and reagent exposure calls it through `pests` (`other_reagents.dm:3312`). Deleting the local/call, replacing the receiver with `src`, or conditionalizing it would change behavior without a diagnosed production defect.

The configuration changes are elsewhere: `-DCIBUILDING` defines `UNIT_TESTS` at `_compile_options.dm:159-160`, which enables reference tracking and disabled reference-search tick checks at lines 167-172 and includes the test definitions at `_unit_tests.dm:4`. `-DTESTING` adds its own debug options/warning. `TEST_FOCUS` selects execution; it does not exclude other included source or remove this ants call. Thus the fourth warning is **not** an intentional `#warn` or a local made unused by a TESTING preprocessor branch.

There is direct pre-wave evidence: `2026-09-08-apartment-astra-pass-3.md:328-332` records an unfocused repository-test compile with **0 errors / 3 warnings**, explicitly naming reference tracking, loop checks, and this same `ants.dm:27` warning. The September 14 correction did not introduce it. `git diff HEAD -- code/game/objects/effects/decals/cleanable/ants.dm code/_compile_options.dm tools/build/lib/byond.ts tools/build/build.ts` is empty; ants' last file commit is `e37c192dbd285798a40a066d2b2019ad48e48146` (2025-08-29). Current ants SHA256 is `C2822E8B300A2193E06F23F2033A68A3D6C01DDF32A4807D233752432BF4748B`.

Classification: **pre-existing, context-sensitive compiler warning; no unused-local source defect or evidence attributable to this Task 8 correction wave**. The precise DreamMaker internal warning trigger is unproved; no compiler A/B run or emitted-bytecode inspection was performed. Do not claim that TESTING always causes it or that every emitted instruction has been validated. Older included-source-sensitive diagnostics are also recorded in pass-4 lines 86-104. Baseline acceptance here rests on the unchanged unconditional use and the exact earlier warning, not an invented preprocessor explanation.

Warning policy must remain configuration-specific. The previously successful normal build used `-DCBT` and reported 0 warnings; standalone TESTING used `-DCBT -DTESTING` and reported only its 1 debug warning (`2026-09-09-apartment-astra-task8-finish.md:603-610`). Neither enabled CIBUILDING. Repository `build.ts:271,293` only enables warnings-as-errors when `-Werror` is supplied; `lib/byond.ts:187-208` implements that rule. CI explicitly supplies `-Werror -ITG0001 -I"loop_checks"` in `.github/workflows/setup_build_artifact.yml:28`; that CI policy does not already exempt ants. Do not alter repository/CI warning policy or add a broad `unused_var` suppression.

For the exact focused and full-289 `CBT+CIBUILDING+TESTING` configuration, replace the old prediction of exactly three warnings with:

- Exactly one existing TESTING directive, one TG0001 reference-tracking directive, and one `world.dm:23` loop-check warning.
- Zero or one additional warning matching the **whole normalized worktree-relative ants diagnostic above**. Normalize the exact worktree prefix and slash direction only; retain location, code, variable, and message. Revalidate the ants source hash before applying this allowance.
- No other diagnostics, no duplicate expected warnings, no compiler errors, and no unexplained stderr. Parse the final DMB summary and require zero errors and a warning count equal to the accepted diagnostic count (3 or 4). Require a known integer child exit of 0 and a fresh nonempty DMB independently.

For a normal forged-debug wrapper compiled with `CBT+CIBUILDING` but without TESTING/CITESTING, omit the TESTING directive from the expected set: two configuration warnings plus the same optional ants warning. Do not transfer the focused count to literal BUILD gates. This report supersedes only the three-warning prediction/gate in the compile-errors brief, not the historical STOP or any runtime requirement.

## 2. Null child exit: reproduced runner lifecycle defect

The removed runner was recovered from the actual source-print result at line 244 of:

```text
C:\Users\Pol\.codex\sessions\2026\09\14\rollout-2026-09-14T11-26-31-01a0a086-e8d9-7393-9962-46d17ad20b15.jsonl
```

Its 366-line text hashes to `5220085BCAE5BE17FFDF04BBB27F4F6331373DEA838EBE3AD09997E605B3CBF5`, exactly matching Luna's addendum. Recovered runner lines 230-231 use `Start-Process -PassThru` with both stream redirects and no `-Wait`; lines 240-264 poll `HasExited`; lines **265 and 266 already call parameterless `WaitForExit()` twice**; lines 275-276 then copy `$process.ExitCode` into `ChildExitCode`. It never reads/caches `$process.Handle`. `Get-ExactLiveProcess` creates a separate Process object for identity checks, which does not retain the original object's handle.

This explains why adding another late wait cannot fix the residual. Windows PowerShell's redirected `Start-Process` path returns a process obtained by PID without retaining the original native handle. Once the OS process is gone, that object's late exit-code lookup can fail and surface as null. The PowerShell project documents this exact defect and early-handle workaround in [issue 5421](https://github.com/PowerShell/PowerShell/issues/5421). Its historical [Windows process implementation](https://github.com/PowerShell/PowerShell/blob/v6.0.0/src/Microsoft.PowerShell.Commands.Management/commands/management/Process.cs#L2347-L2360) shows the GetProcessById/handle-disposal mechanism; this source is corroboration, not a claim that the installed 5.1 binary is that tag.

A fresh controlled comparison reproduced and removed the symptom on the installed Windows PowerShell **5.1.22621.6133**, CLR **4.0.30319.42000**. Each hidden child ran only `[Threading.Thread]::Sleep(500); exit N`, passed via `-EncodedCommand`, from the exact worktree. `Start-Process -RedirectStandardOutput NUL -PassThru` was followed by `WaitForExit(5000)`, then parameterless `WaitForExit()`. The sole treatment was reading `$taskHandle = $p.Handle` immediately after launch:

| Child PID / start UTC | Expected | Handle cached | Exit before Refresh | Exit after Refresh |
|---|---:|---|---|---|
| 21672 / 2026-09-14T15:55:38.6670940Z | 7 | No | null | null |
| 24888 / 2026-09-14T15:55:40.8687194Z | 7 | Yes | 7 | 7 |
| 31172 / 2026-09-14T15:55:42.8364972Z | 0 | Yes | 0 | 0 |

Every child completed within the five-second bound and reported `HasExited=true`; retained objects were disposed afterwards. The outer diagnostic shell exited 0 independently. `Refresh()` invalidates cached process information; it is not a substitute for retaining a handle ([Microsoft reference](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.process.refresh?view=netframework-4.8.1)).

The historical compiler itself completed source processing: transcript line 304 preserves `saving task8-compile-errors-focus.dmb`, the zero-error/four-warning summary, `Total time: 1:48`, fresh DMB mtime `2026-09-14T15:35:36.3830380Z`, and the same 62,136,620-byte DMB/hash recorded at Luna lines 844-852. Runner end was 15:35:49Z with no timeout/folder picker and `FatalError=null`. The wrapper's 70 is its acceptance-failure code (runner lines 323-333), **not a compiler error code**. The original child status remains unknown; do not retroactively rewrite it to 0. A fresh correctly captured compile is still required.

### Minimal runner correction and ownership

Recreate only a task-local runner and unique root-local DME/evidence paths. Retain the existing array construction, path canonicalization, source/hash recording, and bounds. Insert the handle read **immediately after Start-Process**, before identity/logging/polling; remove the duplicate late wait. The required ordering is:

```powershell
$process = Start-Process -FilePath $compilerPath -ArgumentList $argv `
    -WorkingDirectory $taskRoot -WindowStyle Hidden `
    -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath -PassThru
$taskProcessHandle = $process.Handle
if ($null -eq $taskProcessHandle -or $taskProcessHandle -eq [IntPtr]::Zero) {
    throw 'Failed to retain the launched process handle.'
}
# Record original PID, canonical path, exact StartTime; retain this Process object.
# Poll WaitForExit(min(15000, remainingMilliseconds)); inspect/update between polls.
# Apply the declared bound and exact-process stop path if completion is not observed.
# Only after bounded completion (or verified owned termination):
$process.WaitForExit()
$exitCode = $process.ExitCode
if ($null -eq $exitCode -or $exitCode -isnot [int]) {
    throw 'Actual child exit code is unavailable.'
}
$record.ChildExitCode = $exitCode
# Finish writer/descendant checks, read/hash complete logs, save result, then Dispose().
```

Do not cast a possibly null status to `[int]` (which can manufacture zero), substitute `$LASTEXITCODE`/wrapper status, reacquire the exited process by PID, or close/dispose the retained object before recording its status. Refresh on the same retained object is optional. Earlier successful task tooling used `Start-Process -PassThru -Wait` (`task8-finish.md:620`); adopting an unbounded `-Wait` would lose this runner's local timeout/inspection loop. Early handle retention preserves that loop. For very short children, a handle-acquisition race must fail the gate; direct `Process.Start()` with `UseShellExecute=false` and `CreateNoWindow=true` is the existing documented alternative if such a race is actually encountered.

The old stop helper also must not be copied as proof of safe descendant handling: recovered lines 126-151 capture descendant path/PID but no exact start time, sort numeric parent IDs rather than tree depth, and stop later by bare PID. Record each child's ancestry, canonical executable/command line, exact creation time and retained handle; revalidate before termination, stop only proven owned processes in deepest-first order, and await their exits. Recheck root identity immediately before stopping it. A process that exited during inspection is not an identity mismatch; an identity that cannot be authenticated is a stop/report boundary. Apply the same cleanup path after wrapper exceptions so a thrown check cannot leave its compiler running. No name-based or unrelated-process termination.

On normal completion, `DescendantsAtStop=[]` in the old result is merely the default value: the enumeration function only ran on a stop path. It does not prove that no descendants existed. Observe ancestry while the root is alive and explicitly record remaining owned writers at completion; do not hash/delete artifacts until those writers have exited. Windows Start-Process redirection uses inherited file handles ([source](https://github.com/PowerShell/PowerShell/blob/v6.0.0/src/Microsoft.PowerShell.Commands.Management/commands/management/Process.cs#L2216-L2236)). With a pipe-based ProcessStartInfo alternative, start both stdout/stderr drains immediately and await both EOF/drain tasks before saving/hashing output; sequential blocking reads can deadlock. Microsoft documents [bounded wait followed by parameterless wait for async event completion](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.process.waitforexit?view=netframework-4.8.1) and [concurrent stream draining](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.process.standardoutput?view=netframework-4.8.1). Any inherited-pipe drain must remain under the owned-tree/overall runner bound. Do not add arbitrary flush sleeps or treat terminal text alone as process completion.

Before the expensive gate, verify the recreated runner with hidden task-owned children returning 0 and 7, distinct final stdout/stderr markers, and one timeout control. Require the exact integer statuses, both final markers, and no remaining owned process. These runner checks are still Luna work; the no-file probes above verified exit capture only, not a newly written runner's stream/timeout handling.

## 3. Exact continuation gates and stops

Use approved `exec_command` execution with `sandbox_permissions=require_escalated`, `shell=cmd.exe`, `login=false`, and the exact worktree cwd. Launch the absolute Windows PowerShell executable with `-NoProfile -ExecutionPolicy Bypass -File data\task8-focused-gate-run.ps1`; construct native argv inside that runner. The prior direct PowerShell-shell alias failure is separate; do not edit BYOND profile/registry, proxies, ACLs, versions, or apartment source.

Create `task8-focused-gate-focus.dme` beside `tgstation.dme` using exactly:

```dm
#define FORCE_MAP "runtimestation_minimal"
#include "tgstation.dme"
TEST_FOCUS(/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_order)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_preflight_failure)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_post_physical_failures)
```

Through the corrected hidden bounded runner, execute these native commands sequentially:

```bat
C:\PROGRA~2\BYOND\bin\dm.exe -full_paths -DCBT -DCIBUILDING -DTESTING task8-focused-gate-focus.dme
C:\PROGRA~2\BYOND\bin\dreamdaemon.exe task8-focused-gate-focus.dmb -close -trusted -verbose -params log-directory=task8-focused-gate-focus
```

Require the selected DMB/RSC/lock and evidence destinations absent before compiling; preserve existing user outputs. Compile bound: 900 seconds. Inspect the exact process/title after 30 seconds without output; actual source processing is not a 30-second stall. Runtime bound: 1800 seconds, only after accepted compile, fresh DMB/hash and captured integer exit 0. Preserve any existing `data/unit_tests.json` before runtime and archive its new result immediately. Require all four selected terminal identities exactly once, 4 PASS/0 FAIL, ordinary reference tracking/cleanup and clean teardown; starts or compiler inclusion do not count as terminals.

Only after this gate passes, proceed in the ledger's order:

1. Generate `task8-focused-gate-full289.dme` from the audit's frozen Appendix A; require exact set equality and 289 unique paths. Use the same compile command/flags with that basename and the matching DreamDaemon command/log label. Compile bound 900 seconds; runtime bound 3600. Require 289 terminal identities, no failures, ordinary teardown; report exact unreached counts on a stop.
2. Separate `task8-focused-gate-normal-debug.dme`: same map/include and only `TEST_FOCUS(/datum/unit_test/apartment_debug_unload_normal_build)`. Compile with `-full_paths -DCBT -DCIBUILDING` **without TESTING/CITESTING**; run its matching DMB with `-close -trusted -verbose -params log-directory=task8-focused-gate-normal-debug`. Require the forged backend action rejection and clean teardown; 900/1800-second compile/runtime bounds. This is not a 290th TESTING case.
3. Follow the build-diagnostic's pinned bootstrap commands: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\bootstrap\javascript_.ps1 Download-Bun`, then `tools\bootstrap\.cache\bun-v1.3.5-x64\bun.exe --version`, requiring exit 0 and `1.3.5`. Preserve existing checksum checks and task-local Python bootstrap. Then run the four literal commands `BUILD.cmd dm`, `BUILD.cmd dm -DTESTING`, `BUILD.cmd test`, `BUILD.cmd lint`, sequentially with 1800-second bounds except 3600 for test. Preserve cleanup destinations and log the actual individual target outcomes. No global Bun substitution or narrower-command relabeling.

Any unexpected/new warning or error, unknown/nonzero child exit, absent/stale DMB, folder picker, failed ownership/flush check, or timeout stops progression. Any genuine runtime/assertion/cleanup failure stops at its exact evidence boundary with case/call-chain/logs and PASS/FAIL/unreached accounting. This handoff authorizes no additional apartment production/test correction, changed priorities, weakened GC/reference search, altered frozen manifest, or Task 9 work. Archive evidence before removing only authenticated task-owned files; preserve `tgstation.rsc.lk` and inherited source/evidence. At Luna handoff run the required raw-delete 107-test suite, whole-source policy check, `git diff --check`, and focus/probe cleanup scans.

Diagnostic verification: recovered runner SHA256 matches the authoritative addendum; the controlled exit-code comparisons above completed; the three corrected source hashes match Luna lines 771-773. `git diff --check` exited 0; this untracked report has no trailing whitespace and balanced code fences. The status delta is this report only, with inherited changes preserved. No current BYOND acceptance result is claimed. Task 8 remains incomplete and non-deployable until its native/static boundary passes. Systematic-debugging established the baseline and wrapper cause; verification-before-completion limits completion here to this diagnostic handoff.
