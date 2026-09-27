# Task 8 build infrastructure diagnosis — 2026-09-14

Status: root causes established; hand off to the single Luna recovery worker. No apartment source defect is inferred from these launcher failures. No successful compile, DMB, focused result, or matrix result is claimed here.

Scope: diagnostic investigation and this report only, in `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`, branch `apartments`, HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. No production/test/build-script edit, new worktree, parent-checkout operation, dependency installation, commit, or broad build was performed. Two exact task-owned compiler source-list probes were stopped at their declared bounds; unrelated processes were untouched. The outside-sandbox source-list probe unexpectedly created one partial resource output, documented below for Luna's exact cleanup; it was not a fully read-only engine operation.

## Findings

1. **DreamMaker is blocked by sandbox access to BYOND's existing per-user data directory.** The installed command-line compiler is correct. HKCU `Software\Dantom\BYOND\userpath` points to `C:\Users\Pol\Documents\BYOND\`, outside the writable workspace. Opening its existing `cfg\byond.txt` for write access, immediately closing it without writing, fails with Access denied in the sandbox and succeeds in approved execution outside it; hash, size and modification time remain unchanged in both checks. The installed core DLL contains the startup prompt `Please specify the location where you would like BYOND to store data:` and the inaccessible-old-data-folder message. An identical compiler/cwd/argv/input comparison produces the folder picker only in the sandbox. Outside it, DreamMaker reaches source loading and the expected TESTING/reference-tracking warnings. The exact internal failing BYOND syscall was not traced, but the profile-access cause and execution-context remedy are supported by this controlled comparison.
2. **The BUILD failures share blocked network and child-process capabilities.** The sandbox has `CODEX_SANDBOX_NETWORK_DISABLED=1` and HTTP/HTTPS/ALL proxy endpoints `http://127.0.0.1:9`. Coreinfo's exact URL fails inside and returns HTTP 200 outside. A no-op `cmd /d /c exit 0` child, launched by either installed Bun or Node, fails EPERM inside and exits 0 outside. This reproduces Juke's failure without importing the repository or launching Python. Changing apartment code cannot repair either boundary.
3. **Bootstrap fallthrough misidentifies an unpinned global Bun as vendored.** `dependencies.sh:14` requires Bun 1.3.5. The worktree's default cache contains only an empty `coreinfo` directory; pinned Bun and Python are absent. After Download-Bun fails, `javascript.bat:10-20` does not stop; it prepends the nonexistent cache path and resolves the global `C:\Users\Pol\.bun\bin\bun.exe` (1.3.13). Every recorded BUILD failure says `Using vendored Bun 1.3.13`. This is a repository bootstrap error-reporting/version-selection defect exposed by the host restriction. It did not cause the confirmed sandbox EPERM: independent Bun and Node probes both reproduce that error. No bootstrap patch is required to try the supported route with a populated pinned cache.
4. **Several prior harness defects obscured diagnosis but do not explain the final valid-argv stall.** The corrective source-list wrapper compared `C:/Program Files (x86)/BYOND/bin/dm.exe` directly against `Get-Process.Path` with backslashes, falsely reporting changed process identity for PID 29692. One later `-File ... -Arguments -full_paths,-DCBT,...` invocation delivered comma-separated flags as one argument. The final exact wrapper constructed a real PowerShell array and still stalled, so argument corrections alone are insufficient. Some first-wave DMEs were absent/mislocated; the final root-local DME existed and its hash matches today. `-l` lists sources: absence of a DMB is expected for that diagnostic. Its real failure was the folder picker/no output, not lack of a compiled artifact.

## Exact evidence

All new probes used the worktree cwd above. Execution used `exec_command` with `shell: "cmd.exe", login: false`, launching `C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -EncodedCommand <UTF-16LE base64 of the stated body>`. The tool's direct PowerShell-shell setting resolved to the WindowsApps `pwsh.exe` alias and failed `CreateProcessAsUserW: 5`; using cmd plus the full Windows PowerShell executable worked. This is a separate tool/host launch issue, not a reason to edit the project.

Compiler: `C:\Program Files (x86)\BYOND\bin\dm.exe`, 46,080 bytes, file version `5.0.516.1687`, CLI version `516.1687`. `dreamdaemon.exe` is beside it, 268,800 bytes, same version. `dm.exe` and GUI `dreammaker.exe` are distinct executables. PATH does not contain BYOND; use the absolute compiler. `DM_EXE`, named-version file `tools/build/dm_versions.json`, `TG_BOOTSTRAP_CACHE`, and `CBT_BUILD_MODE` are absent. HKLM WOW6432Node installpath resolves to that same installation. `dependencies.sh` requests BYOND 516.1685; 516.1687 is the existing compiler, not an installed-version change made by this task. Build discovery is implemented at `tools/build/lib/byond.ts:18-56`, and compilation passes distinct `-D` arguments at lines 218-221.

| Probe | Sandbox result | Approved outside-sandbox result |
|---|---|---|
| `dm.exe -l -DCBT -DCIBUILDING -DTESTING tgstation.dme`, 30 s | PID 26176, start `2026-09-14T13:47:33.2993823Z`; `Browse for Folder`; stdout/stderr length 0/0 | PID 27856, start `2026-09-14T13:48:16.1215959Z`; no folder-picker title; stdout/stderr length 276/0; source-loading output below |
| Existing BYOND config open/close, zero bytes written | Access denied | Access granted; both probes retained identical file hash/mtime/size |
| Bun 1.3.13 `spawnSync(ComSpec, ['/d','/c','exit','0'])` | Parent 47260; EPERM; no child | Parent 34628, child 58736; exit 0 |
| Node 24.15.0 same no-op child | Parent 25400; EPERM; child 0 | Parent 48284, child 60280; exit 0 |
| Bun direct existing `C:/Program Files/nodejs/nodevars.bat`, no arguments, 10 s bound | Not repeated; the general child-spawn denial is already established | Parent 40824, child 48484; exit 0; prints Node environment/version; no file writes in the inspected batch |
| `Invoke-WebRequest -Method Head -UseBasicParsing -TimeoutSec 15 https://download.sysinternals.com/files/Coreinfo.zip` | Connection/receive failure | HTTP 200, Content-Length 3182276; no downloaded file |

Outside-sandbox source-list output, before the same 30-second bound:

```text
DM compiler version 516.1687
loading tgstation.dme
code\_compile_options.dm:156:warning: #warn compiling in TESTING mode. testing() debug messages will be visible.
code\__DEFINES\qdel.dm:26:warning: #warn TG0001 qdel REFERENCE_TRACKING enabled
loading interface/skin.dmf
```

Both compiler PIDs were revalidated against canonical executable path and exact StartTime and stopped individually. Each exited -1 due to the stop. The wrapper itself exited 0 after reporting timeout, so that wrapper exit is **not** compiler success. The outside run establishes that startup passed; 30 seconds is insufficient evidence of a compiler stall once real source processing has started. Earlier successful full builds took 218.46 s normal and 102.85 s TESTING (`2026-09-09-apartment-astra-task8-finish.md:603-610`). No full compile was attempted by this diagnostic worker.

**Unexpected source-list side effect:** final filesystem inspection found ignored worktree-root `tgstation.rsc`, 51,537,964 bytes, creation `2026-09-14T13:48:36.538Z`, modification `2026-09-14T13:48:46.299Z`, both inside PID 27856's source-loading interval. No DMB exists. BYOND loads/writes resources even in this diagnostic mode; this partial RSC is not usable build evidence. The report-only worker left it in place and immediately notified Sol. Luna should validate this exact path, timestamp/size, untracked status, absence of reparse points and closed process ownership, then remove this single task-created partial artifact before compiling. Do not delete other pre-existing root outputs. Prefer future source-list probes against a unique task basename to isolate this engine side effect.

Input/script hashes (SHA256; exact bytes, not normalized text):

```text
tgstation.dme (633235 bytes)
ff209438ed32d022a1f3b7f0acb69e89d2d7126a208e881c24574eb9d5ddb5c9
dm.exe
8cac7e8bd48219f8a7fb622535a1ce1a914d0a9a3e909bc9ceb84b3074709dc0
byondcore.dll
4ff6f320d0c63f006f9330cf2a8ddf855ee46c2d5952aae2a0e38e2da9ae1aa4
BUILD.cmd
14e22bd957826227cbeb64ba9fd02676e12b11716aa164870d596c2ac3f9195a
tools/build/build.ts
0dd1542e857c2ccc164e8d30c0d52246fd1b8ce194f739cfacdccfade385906a
tools/build/juke/index.js
18d05b30705c4f4c6e8db1dd35b0ecd60cc4cbb962cb0ec55b2e17858f0e018f
tools/bootstrap/javascript.bat
129a12693e585aaf70d40cf36ccf7a579a54a1a8034d88e4550e32b2cf212d21
tools/bootstrap/javascript_.ps1
1d68a6b37f6af9aaeac5e6bd89b7605a14e971744d49ace53b2d249e851627d4
dependencies.sh
cd6340bbcb7568477bc49ade68cbd590e0057921e55000496bea627fe7c5ce59
```

Prior commands were recovered from the exact Luna transcript, not inferred from report labels:
`C:\Users\Pol\.codex\sessions\2026\09\14\rollout-2026-09-14T04-58-57-01a09f24-14e6-7763-958a-54af77c0ad4f.jsonl`.
Lines 4965/5011 contain the source-list wrapper and matching PID/input/argv metadata, including the slash mismatch. Lines 6876 and 9185 contain the generic compiler runner and final real-array wrapper. Lines 9358-9382 contain the final four literal `.\BUILD.cmd ...` commands and their complete output: all exit 1; `dm`/`dm -DTESTING` fail both Bun's cmd spawn and the behavior-tree Python batch spawn; `test`/`lint` first fail Bun's cmd spawn and cancel downstream targets. Earlier equivalent output is at lines 7355-7379. The authoritative Luna addendum remains the acceptance ledger.

The four requested BUILD commands expand as follows (`BUILD.cmd:2`, Juke parser at `tools/build/juke/index.js:4521-4560`):

| Literal gate | Juke argv after build.ts |
|---|---|
| `BUILD.cmd dm` | `--wait-on-error build dm` |
| `BUILD.cmd dm -DTESTING` | `--wait-on-error build dm -DTESTING` |
| `BUILD.cmd test` | `--wait-on-error build test` |
| `BUILD.cmd lint` | `--wait-on-error build lint` |

Thus even the literal lint gate schedules the full build dependency graph. This wrapper behavior explains the surprising DM/behavior-tree targets in lint output; it is not four unrelated failures. For a single-target diagnostic, the documented `tools\build\build.bat <target>` route omits the extra build target. Do not substitute that narrower command and label it a passed literal BUILD gate.

## Minimal Luna handoff

Use approved `sandbox_permissions: "require_escalated"` execution for native BYOND, dependency bootstrap, and repository build/runtime processes. Fresh read-only comparisons above were approved and succeeded. Do not manually unset sandbox proxy variables, change user BYOND registry/config, install another BYOND, grant broad ACLs, or kill unrelated BYOND processes. No apartment production correction is authorized by this infrastructure continuation.

Luna may create only the necessary task-local runner, unique root-local DME wrappers, and unique evidence/cache directories, using apply_patch for script/DME contents. Avoid the game's `tmp/` directory. Two minimal runner repairs are required:

- Resolve the compiler once with `(Get-Item -LiteralPath $compiler).FullName`; compare `[IO.Path]::GetFullPath($live.Path)` and exact StartTime. Never compare slash variants as raw strings or replace identity checks with process-name killing.
- Construct the argument array **inside** the PowerShell script. Do not pass a comma-delimited array through `powershell.exe -File`. For these space-free root-local DME names, use `@('-full_paths', '-DCBT', '-DCIBUILDING', '-DTESTING', 'task8-recovery-focus.dme')`. Preserve the actual argv as JSON, input text/hash, cwd, compiler path/hash/version, PID, StartTime, exit code, stdout and stderr.

Use `Start-Process -WindowStyle Hidden -WorkingDirectory $taskRoot -PassThru` with unique stdout/stderr logs, or `ProcessStartInfo` with `UseShellExecute=false`, `CreateNoWindow=true` and asynchronous stream reads. Poll at most 30 seconds per tool wait. Declare a 900-second compile bound; after 30 seconds with **no** compiler output, inspect the exact process/title and stop on another folder picker. Processing source for longer than 30 seconds is not the original fault. At every timeout, revalidate task process identity and capture descendants before terminating only the owned process tree. Stop and report if ownership cannot be established. Never run two builds/runtimes concurrently.

### First acceptance gate: exact focused four

Create `task8-recovery-focus.dme` beside `tgstation.dme` with exactly:

```dm
#define FORCE_MAP "runtimestation_minimal"
#include "tgstation.dme"
TEST_FOCUS(/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_order)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_preflight_failure)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_post_physical_failures)
```

`TEST_FOCUS` deliberately remains defined after the unit-test include (`_unit_tests.dm:413`); no tracked test file needs editing. The earlier corrective 148-byte wrapper contains only the map define/include, so do not recover selection merely by reusing its label/hash. Verify exactly four concrete flags after expansion and preserve that selection before launch.

Exact process commands, cwd fixed to the worktree, through the bounded approved runner:

```bat
C:\PROGRA~2\BYOND\bin\dm.exe -full_paths -DCBT -DCIBUILDING -DTESTING task8-recovery-focus.dme
C:\PROGRA~2\BYOND\bin\dreamdaemon.exe task8-recovery-focus.dmb -close -trusted -verbose -params log-directory=task8-recovery-focus
```

Before compilation, require the new DMB/RSC basenames to be absent. Before runtime, require compiler exit 0 and the fresh DMB hash/mtime; do not launch DreamDaemon against a missing or stale DMB. Reserve unique runtime/evidence paths and check existing `data/unit_tests.json`, which the native runner overwrites (`unit_test.dm:453-455`). Preserve the result JSON immediately after each run. Keep ordinary CIBUILDING reference tracking, cleanup and assertions. Use a declared 1800-second focused-runtime bound; archive the exact terminal set, teardown/clean-run evidence and any stall before stopping. A wrapper exit or four starts does not satisfy four terminal results.

If the focused compile reports real DM errors, classify and stop: this infrastructure pass does not authorize another apartment corrective wave. If generated-resource errors prevent bootstrap, record exact missing paths and use only existing necessary build prerequisites within scope; do not manufacture empty resources or weaken validation. Current worktree observations: behavior-tree outputs exist; TGUI bundles and pinned bootstrap executables do not. No dependency completeness is claimed.

Only after the focused gate compiles and runs, generate the full DME from the frozen Appendix A's exact 289 unique paths, using the same map/include plus one TEST_FOCUS per concrete path. Mechanically require set equality with Appendix A, not prefix matching. Compile and run with the same argument shape and fresh basenames/log label `task8-recovery-full289`. Declare a 3600-second full-runtime bound; retain all 289 terminal identities exactly once and ordinary teardown, or report exact PASS/FAIL/unreached and stop condition. Do not disable reference search, change priorities to claim a full-context pass, or enter Task 9. The normal forged-debug case remains a separate normal-mode wrapper with `-DCBT -DCIBUILDING` and **without** `-DTESTING`; it is not a 290th TESTING case.

### Bootstrap and four literal repository gates

Run the following sequentially from the worktree in the approved execution context, after the focused gate. Each native/build command still needs the bounded task-process runner and preserved logs. First install the pinned bootstrap dependencies into the worktree cache using the existing script, and verify the **exact** executable version before any gate:

```bat
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools\bootstrap\javascript_.ps1 Download-Bun
tools\bootstrap\.cache\bun-v1.3.5-x64\bun.exe --version
```

Require the first command's exit 0 and the second command's output `1.3.5`. The cache stays at `tools/bootstrap/.cache`; `TG_BOOTSTRAP_CACHE` must be absent or explicitly set to that validated worktree-local path. Preserve upstream checksum verification; do not populate the cache from global Bun 1.3.13 or label its version pinned. The existing Python bootstrap can then install Python 3.11.0 and tools/requirements.txt when the behavior-tree target runs. Preserve its task-local cache/log output and do not infer its failure from another target's cancellation.

Before each cleanup-capable test gate, inspect the exact existing `data/logs/ci`, `*.test.*`, `tgstation.test.*`, `data/unit_tests.json`, and generated-output destinations. Preserve any prior/user evidence rather than overwriting it. `build.ts:297` removes `data/logs/ci`, lines 290/310 create then remove test-named artifacts, and lines 312-316 require `clean_run.lk`. These operations are part of the gate, not permission to delete unrelated data.

```bat
BUILD.cmd dm
BUILD.cmd dm -DTESTING
BUILD.cmd test
BUILD.cmd lint
```

Use 1800 seconds for each build/lint gate and 3600 seconds for the test gate, with progress updates/polls at 30 seconds or less. Inspect the target graph and individual exit/output results. `--wait-on-error` can retain the shell on failure (`build.ts:510-515`); a hanging wrapper after a reported Juke failure is not a still-running compiler. Stop after the first material failure that requires changing apartment production/tests or expanding authority. A new Windows batch-spawn defect after approved execution must be attributed from the exact pinned-Bun command, not patched preemptively in Juke. No additional loop is authorized.

At handoff, archive each run's hashes, actual argv/config, process metadata, outputs/result JSON and complete/unreached accounting in the Luna report before removing exact task-owned temporary artifacts. Remove only validated worktree-contained non-reparse untracked task files; preserve source, inherited dirty changes, Task 9 files and user evidence. Run `git diff --check` and the required raw-delete checks, and report focus cleanup. Task 8 remains incomplete unless its original native/static acceptance boundary actually passes.

Diagnostic final verification: `git diff --check` exited 0. The DME, BUILD.cmd, build.ts, Juke, bootstrap scripts and dependencies.sh hashes above were rechecked unchanged. The sole new non-ignored file is this report; `data/` remains empty. The partial ignored RSC above is explicitly outstanding. Systematic-debugging guided the controlled comparisons; verification-before-completion limited the result to infrastructure attribution, not native acceptance.
