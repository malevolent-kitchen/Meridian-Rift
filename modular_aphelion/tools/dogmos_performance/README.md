# Compare stock atmos with Dogmos

Use the same checkout for both runs. The tool adds a 180-second observer to a temporary project file.
Use the pinned Bun version. The default map is MetaStation.

```powershell
bun modular_aphelion/tools/dogmos_performance/compare-repository.ts --repository . --engine stock
bun modular_aphelion/tools/dogmos_performance/compare-repository.ts --repository . --engine dogmos
```

For Runtime Station, add `--map _maps/map_jsons/runtimestation.json` to both commands.
`--engine stock` works even if the native library is present.
`--engine dogmos` checks the installed library and enables `USE_DOGMOS`.
If you omit the option, the tool checks for the native library and lock. An incomplete pair stops the run.

The tool copies the observer into the temporary project so separate checkouts can use the same code.
It keeps the full CI map levels and adds the native log and process rules for Dogmos.
It records hashes of the observer, wrapper, map and native files.
The default cache mode is `shared-pinned`. The tool does not prepare the cache.
For an isolated cache, add `--cache-mode cold-isolated --cache-root <PREPROVISIONED_CACHE_ROOT>`.

## Process samples

For samples at 250 ms intervals, open a separate administrator PowerShell session.
After RIFT creates its run folder, start the helper before the compile ends.

```powershell
.\modular_aphelion\tools\dogmos_performance\Sample-RiftProcesses.ps1 `
    -RunDirectory data/rift-runs/<run-id>
```

The helper follows the reported processes until the summary or timeout.
It writes `processes-250ms.csv` and `processes-250ms.json` beside the RIFT events.
It never starts or stops game processes. Check for a late start, missed processes and gaps.
The first sample can miss earlier memory peaks or CPU time.

## Read the results

Keep the process files, RIFT summary and `dogmos-performance.jsonl` together for each run.
Collect at least three pairs before you report a performance change.
Use the same BYOND version, map, workload, seed, cache and diagnostic options.
Report initialization and gameplay separately. Compare the first three minutes and the last minute.
Check active turfs, map coordinates and stage costs.

The analyzer reports RIFT peaks and CSV peaks separately. It distinguishes repeated uses of a process ID.
DreamDaemon memory includes native allocations. Private bytes do not measure CPU time.
Do not add the costs of procedures that call each other.

For a diagnostic run, focus `/datum/unit_test/dogmos_shift_start_performance/profile`.
The parent test takes precedence if both have focus.
`diagnostic_procedure_profiling` shows whether you selected this mode.
The initialization profile starts at `SSdogmos` and omits earlier work.

A lag dump can also start the profiler through `PROFILE_REFRESH` when `AUTO_PROFILE` is off.
Examine `procedure_profile_dumps` and `procedure_profiling`.
A true value indicates activity at some point. Null means unknown.
Keep these runs separate from runs without the profiler.
