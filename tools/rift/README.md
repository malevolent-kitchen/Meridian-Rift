# RIFT controller

RIFT runs the Windows build, starts the game, runs tests and records the results.
It uses the version of Bun in the repository and the existing build tools.

Open PowerShell in the repository root. Start with this command.

```powershell
.\RIFT.cmd doctor --network offline
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
```

## Entry points

| Entry | Purpose |
| --- | --- |
| `BUILD.cmd` | Authoritative human full-build entry point. RIFT does not modify it. |
| `RUN_SERVER.cmd` | Authoritative interactive human build-and-server launcher. It retains Juke's interactive wait behavior. |
| `RIFT.cmd` | Non-interactive controller for agents and developers. It validates offline mode before Bun starts. |
| `RIFT_BUILD.cmd` | No-argument Meridian-MCP compatibility shim. It delegates to `RIFT.cmd compile --mode full --format result`. |

For development and tests, you can rebuild native libraries and generate bindings, contracts, manifests and lock files.
You can also update the tools that generate these files and install a matching set in a test checkout.
Follow `AGENTS.md` for changes to build infrastructure, CI, release tools or production systems.

## Commands

```text
RIFT.cmd doctor
RIFT.cmd compile --mode fast|full [--force]
RIFT.cmd run [--compile-mode fast|full] [--map <_maps/file.json>]
    [--port <1-65535>] [--readiness-timeout-seconds <n>]
    [--run-seconds <0-1800>] [--native <dogmos.dll>]

RIFT.cmd test [--focus </datum/unit_test/name>]...
    [--map <_maps/file.json>] [--minimum-tests <n>]
    [--readiness-timeout-seconds <n>] [--native <dogmos.dll>]

RIFT.cmd soak --run-seconds <30-1800>
    [--compile-mode fast|full] [--map <_maps/file.json>]
    [--readiness-timeout-seconds <n>]
    [--native <dogmos.dll>]
RIFT.cmd report <run-id> [--format human|jsonl|result]
```

## Common options

```text
--network offline|allow
--profile <name>
--format human|jsonl|result
--wall-timeout-seconds <1-3600>
--idle-timeout-seconds <1-900>
--wait-for-lock-seconds <0-300>
--keep-workspace
```

Set the readiness timeout to 1 through 900 seconds. Use `--force` only for a full compile.
`report` reads an existing run. It needs no workflow lock and accepts only `--format`.

The `default` and `ci` profiles use stock atmos. The `dogmos` profiles enable `USE_DOGMOS` in fast, full and test builds. See [the engine guide](../../modular_aphelion/modules/dogmos/readme.md).

| Profile | Configuration | Default map |
| --- | --- | --- |
| `default` | Repository | Repository choice |
| `ci` | `tools/ci/ci_config.txt` | MetaStation with all levels |
| `dogmos` | Repository | RuntimeStation |
| `dogmos-ci` | CI | MetaStation with full CentCom, without Lavaland or space levels |

Dogmos profiles also check for a native panic. Keep `MINIMAL_CENTCOM` off for `dogmos-ci`.
Use the same map levels for both engines in a performance test.

By default, `test` uses `ci`. Other commands use `default`.
A test profile must use the CI configuration and `-close`. It must require a test report and a clean run marker.
Use `_maps/map_jsons/metastation.json` or `_maps/map_jsons/runtimestation.json` for a run, test or soak.
The controller rejects debug maps such as `_maps/map_jsons/runtimestation_minimal.json`.
The qualification profile also accepts Icebox.

## Examples

```powershell
.\RIFT.cmd compile --mode fast --network offline
.\RIFT.cmd run --profile default --map _maps/map_jsons/metastation.json --port 1339 --run-seconds 30 --network offline
.\RIFT.cmd test --profile ci --map _maps/map_jsons/metastation.json --focus /datum/unit_test/simple_animal_freeze --network offline
.\RIFT.cmd soak --profile default --map _maps/map_jsons/runtimestation.json --run-seconds 30 --network offline
.\RIFT.cmd report 20260831T010425Z-cc8d910f --format human
```

## Network modes and tool resolution

`offline` is the default. The launcher looks for the pinned Bun executable first.
RIFT checks the pinned Python environment, requirements marker, icon cutter and Bun lockfiles.
It tests the lockfiles offline without installing packages. A missing prerequisite stops the build with exit code 3.

RIFT sets the offline options for Bun and pip in child processes. It does not block other network traffic.
Set `TG_BOOTSTRAP_CACHE` to use an existing cache. RIFT needs no Docker image.

`allow` lets the repository bootstrap tools download missing dependencies.
The same rules for versions, paths, build targets, process ownership, timeouts and logs apply.

BYOND resolution checks `DM_EXE`, the optional default entry in `tools/build/dm_versions.json`, standard install locations, documented registry locations, and `PATH`. The selected DreamMaker must report the exact `BYOND_MAJOR.BYOND_MINOR` pins and have a sibling `dreamdaemon.exe`.

## Workflow behavior

`compile --mode fast` creates a temporary copy of `tgstation.dme` and applies the selected engine. It runs pinned DreamMaker with `-DCBT` and the profile defines. It checks diagnostics and fresh artifacts, records hashes and removes its scratch files.

`compile --mode full` validates the protected build contract and invokes the fixed inherited `tools/build/build.bat build` target. `--force` removes only canonical `tgstation.dmb` and `tgstation.rsc` immediately before the build and requires fresh replacements. Without `--force`, artifacts are classified as rebuilt or reused.

The MCP shim accepts validated `MERIDIAN_RIFT_WALL_TIMEOUT_SECONDS` and `MERIDIAN_RIFT_IDLE_TIMEOUT_SECONDS` environment defaults. Explicit CLI options take precedence. Meridian-MCP sets the inner wall limit below its outer wrapper limit so RIFT retains cleanup/reporting time, and applies idle detection to RIFT's owned build child rather than the normally silent wrapper.

`run`, `test`, and `soak` deploy required inputs into the run's `workspace` directory. Repository configuration and map files are copied; they are never rewritten for a run. DreamDaemon starts in that isolated directory, and readiness and fatal rules are monitored continuously until natural completion or requested stop. Process cleanup targets only descendants captured with matching PID, executable name, and creation time; a PID without verified instance identity is never force-killed. `run` returns `ready_then_stopped` after readiness or the requested bounded window.

`test` compiles with `CIBUILDING`. It checks test names, results, logs, required files and the DreamDaemon exit status.
Start the configured MariaDB service before database tests. RIFT does not start it for you.

`soak` requires a bounded 30-1800 second window, monitors fatal logs and continuous child rules, samples private and working-set bytes by stable role, and records normalized runtime signatures. An optional native overlay is copied only into the isolated workspace.

Dogmos profiles verify the installed platform library, lock, bindings and contract defines. An optional `--native` overlay must byte-match that contract. Synchronize source-bound bundles with `tools/dogmos/sync_in_process.py`.

Ctrl+C and Ctrl+Break mark the workflow cancelled, terminate only active owned process trees, perform normal collection/cleanup, write the final summary, and return 130.

## Run records

Find the files in `data/rift-runs/<run-id>/`.

```text
events.ndjson
stdout.log
stderr.log
summary.json
artifacts/
workspace/        # only while running or with --keep-workspace
```

`events.ndjson` is ordered and append-only. `summary.json` is written atomically at completion. It contains the command/status, evidence class, stable exit, Git revision/dirty state, tool versions, network mode, phase durations, supervised process results, test counts, runtime signatures, resource maxima, hashed run-relative artifacts, cleanup result, and failures. Structured events and summaries redact user-profile path segments recursively; environment blocks and arbitrary external paths are not serialized. Raw `stdout.log` and `stderr.log` preserve exact child output for debugging and must be handled as potentially sensitive local evidence.

`cleanup.leftovers` lists unexpected files. `cleanup.retained` lists files you asked RIFT to keep.

Evidence labels are `inspection`, `compiler`, `full_build`, `boot`, `focused_test`, `full_test`, and `soak`. These scopes are intentionally distinct.

`--format result` writes exactly one `RIFT_RESULT ` line followed by compact schema-versioned JSON. Compile results include the run ID, status, evidence class, stable exit code, reuse decision, and compile artifact paths, sizes, SHA-256 hashes, and freshness. This format is the Meridian-MCP compatibility boundary; `human` and `jsonl` remain intended for people and full event consumers.

## Exit codes

| Exit | Classification |
| --- | --- |
| 0 | Passed, or run reached readiness and was intentionally stopped. |
| 2 | Invalid command, option, profile, map, or input. |
| 3 | Repository, toolchain, version, offline-cache, or build-contract preflight failure. |
| 4 | Compiler or full-build failure. |
| 5 | Server, runtime, unit-test, profile, artifact, or cleanup failure. |
| 6 | Wall, idle, readiness, or bounded-run timeout. |
| 7 | Active workflow lock could not be acquired. |
| 130 | Cancellation. |

Native child exits remain in process records and do not replace the stable CLI classification.

## Development verification

```powershell
& .\tools\bootstrap\javascript.bat test tools/rift/rift.test.ts
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& .\tools\bootstrap\javascript.bat x biome check tools/rift
exit $LASTEXITCODE
```

Leave the worktree uncommitted unless the user explicitly requests a commit. Preserve stale scratch evidence and unrelated processes; `doctor` reports stale RIFT scratch names but does not delete them.

## Test completeness and bounded supervision

The compiled test driver writes `data/unit_test_inventory.json` before execution.
RIFT requires a fresh result for every concrete selected identity and rejects
unexpected results. Focused requests must match the normalized selected inventory
exactly. A skipped test fails a focused request. Only tests that ran count toward the minimum.
A full run must cover the complete inventory.
Runtime errors fail their owning test, including synchronous teardown errors.
On Windows, RIFT accepts exit 176 only for BYOND 516.1687 after all results, files and logs pass.
Other nonzero exits fail the run, even if the game writes a success marker.
Keep the result files and shutdown log when you investigate an exit on BYOND 516.1689.

Wall/idle deadlines and cancellation run independently of process sampling.
Each PowerShell helper has five seconds. RIFT takes one sample at a time.
A query-only Windows process handle preserves the full 32-bit exit status because
the pinned Bun runtime truncates its reported exit code to one byte. The handle
is captured synchronously after spawn and closed on every terminal path.
Cleanup authenticates process creation identities, stops owned survivors before
draining inherited output, and bounds the final drain. Failed inspection means
unknown cleanup and a failed result. Process records retain both supervision and
cleanup failures, including in the terminal report.

`tools/dogmos/boot_probe.ps1`, `test_compile_check.ps1`, `run_tests.ps1`, and
`run_liveness_soak.ps1` translate arguments to the pinned RIFT entry point.
The wrappers no longer accept `-SkipCompile`. Set `DM_EXE` or use the `DmPath` option on the wrapper.
Keep DreamDaemon in the same directory as DreamMaker.
The boot wrapper accepts `-CompileMode full` to exercise the authoritative build before booting.
The `dogmos-test-compile` profile compiles the CIBUILDING configuration without running it.

Use `dogmos-qualification` for Icebox or a longer run. The maximum observation time is 10,800 seconds.
The wall time limit is 12,600 seconds. These limits apply only to this profile.
An idle soak cannot simulate players. Arrange a representative workload and a separate human review.
