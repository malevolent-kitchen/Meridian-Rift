# Apartment Task 8: compiler-state isolation diagnostic and bounded handoff

Date: 2026-09-15. Diagnostic worker: Astra. This document is the only workspace file deliberately written by this wave.

## Decision

`REPORT_COMPLETE; EXECUTION_BLOCKED_AT_CAPACITY_AND_INCOMPLETE_STATE_ATTRIBUTION`.

DM 516.1687 really rejected W1/W2 and C/F; their negative exit codes are not an exit-code conversion artifact. The evidence does **not** establish intrinsic compiler corruption, a corrupt resource cache, or a causal inherited lock. Native `-clean` is supported, but its documented guarantee concerns the project's existing `.rsc`, not all BYOND state. The replay already started with absent project outputs and redirected TEMP/TMP. It did not isolate the configured user directory, capture the fully loaded compiler DLL set, or exclude every concurrent compiler.

Do not compile now. C: free space fell to 87,007,232 bytes at 09:50:19Z, measured 418,533,376 bytes at 09:58:56Z, and fell again to 61,841,408 bytes at 10:05:34Z. The source snapshot alone contains 382,545,805 bytes; each rejected compile produced a 233,897,904-byte RSC. Even the largest observed capacity cannot accommodate a new complete snapshot and the first output safely. No evidence was deleted to free space. This is a current execution gate, not proof that earlier errors were caused by low disk space: those runs did not record free space.

After external capacity recovery and the collector prerequisites below, the next diagnostic is at most **two** compiler invocations: clean W, then ordinary W, in the same new short task-owned project. No C/F replay, source reduction, runtime, matrix, BUILD target, bootstrap, download, or victim-source workaround is included. A separately authorized executor may implement the bounded collector corrections described here; this diagnostic did not implement them.

## Binding scope and inputs reviewed

Work exclusively in `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`, branch `apartments`, HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. Preserve all existing tracked/untracked changes, Task 9 material, archives, inherited scratch, and user processes. Do not touch the parent checkout, create another worktree, commit, push, merge, reset, or discard. Never use game-managed `tmp` for the task root.

Read the binding spec `docs/superpowers/specs/2026-08-29-apartment-anti-grief-design.md`; the Task 8 requirements in `docs/superpowers/plans/2026-08-29-apartment-anti-grief.md`; the recovery handoff `2026-09-09-apartment-astra-task8-finish.md`; the authenticated-source-recovery and compiler-input-forensics reports dated 2026-09-15; the latest 2026-09-14 Luna report and orchestration ledger, including their 2026-09-15 appendices; and the complete stable runner `data/task8-warning-policy-run.ps1`.

Stable runner SHA256, verified in this wave:

```text
64C76E5238FD21CED2B817FA10046A16021EB62AA22C71D30C9403031A862BF5
```

The definitive archive is `data/task8-compiler-forensics-20260915T084022801Z-58306dba`. It includes both the earlier 08:42-08:54 trials and the definitive 09:04-09:14 replay. Do not confuse the two sets. Prior cosmic B1/A/B2/R archives and the Cgood/Cbad/B0 process/stdout/source evidence were inspected as historical controls, not substituted for current acceptance.

The systematic-debugging skill governed the evidence-before-hypothesis boundary; verification-before-completion governed report-only verification. Neither permits a source workaround or a runtime success claim here.

## What W1/W2/C/F actually discriminate

The following paths are relative to the definitive archive's `evidence` directory. Every definitive trial completed naturally, reported matching native DWORD `0xFFFFFFFF` / managed Int32 `-1`, had complete stdout/stderr capture, and reported three existing configuration warnings. All produced a 233,897,904-byte RSC and no DMB.

| Trial / evidence directory | PID; compiler start-end UTC | Input | Observed compiler error |
| --- | --- | --- | --- |
| W1 / `20260915T090441907Z-W1` | 32940; 09:05:28.9842879-09:07:04.7369912 | 369-byte wrapper W | `status_display.dm:345: header_regex.Find: invalid variable` |
| W2 / `20260915T090754204Z-W2` | 57032; 09:08:43.2114529-09:10:28.2234538 | Identical W | Same one error |
| C / `20260915T091117943Z-C` | 62136; 09:12:09.1540936-09:14:05.6960854 | Canonical `tgstation.dme` | `color_adapter.dm:37` and `:41`: `center_cache: invalid variable` |
| F / `20260915T091455528Z-F` | 8288; 09:15:38.7283776-09:17:22.6337125 | Force-map define + raw canonical DME + focus lines | Same two `center_cache` errors |

All four compiler parents were PID 36784. W1 recorded a transient conhost attribution warning; this cannot be silently turned into complete descendant evidence. Its later observed conhost record does not justify ignoring future unresolved attribution failures.

W SHA256 is `BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`. C is 633,235 bytes, SHA256 `FF209438ED32D022A1F3B7F0ACB69E89D2D7126A208E881C24574EB9D5DDB5C9`. F is 633,579 bytes, SHA256 `02B86328D88CA5BFD51256769566B21646B3ECCBA99DFFE8158EB8FAB332DDE4`. F is **not** W's include nesting, despite representing similar requested configuration. C also has different focus/map configuration. These are input-shape comparisons, not pure cache controls.

The complete source/resource snapshot has 23,387 manifest rows and digest `871C93A19FBAD54AF9D942D1075EBDE0C163DB167EA91BBFF2F3EB3DF583DBE8`. W adds one wrapper. W1/W2/C each have 23,388-row source digest `B58D677F2FCAB63462A6BF6E2F952FB36E865B5649A6ED8502D809D17A625FF9`; F has `AF15C22505D9921E88CC2CEB514976A234A41B140DF9FFB7A296B2D0969E087E`. Their respective pre/post inventory JSON files are byte-identical. W1/W2 row-by-row path/length/hash/times/attributes comparison also found no differences. This supports input stability at the recorded boundaries, not an unobserved all-time filesystem transaction.

Fresh verification of preserved inventory JSON:

| Trials | Each source-pre/source-post JSON length | SHA256 of each JSON file |
| --- | --- | --- |
| W1, W2, C | 19,389,016 | `4ADC58F365F0907FC9226CEA19BA94D58E515E0DD4E7B755B9A88B0D27787B8A` |
| F | 19,389,019 | `230250770C020B6224777271FB4A9E02829EC50D262B8A299C7347E80462116C` |

W1/W2/C/F RSC hashes differ despite equal lengths. Resource-file byte inequality alone is not evidence of corruption; no RSC-format canonicalization or content-level corruption proof was performed.

Historical context remains bounded:

- `task8-cosmic-B1-compile` / `B2` rejected `loc_connections` with the older transport; `A` / `R` compiled altered input shapes. Those old records do not contain the later native-status fields. They demonstrate sensitivity, not a proven compiler-internal mechanism.
- Cgood `task8-warning-policy-compile-focus-20260915T043230144Z` was native zero, zero errors/three warnings; Cbad `...044638026Z` was genuine negative-one with the current `header_regex` error. The three intervening source bodies changed; the old successful bodies were not preserved. Hashes are not recoverable source. Do not reconstruct inverses, remove observers, or call Cgood a same-input control.
- B0 `...071116569Z` reproduced the current W error from the much shorter worktree root. Therefore the new archive's long path is a relevant risk to remove, not an established explanation for every historical rejection.

## Compiler and clean semantics

The actual no-source command was run read-only and returned immediately:

```powershell
& 'C:\Program Files (x86)\BYOND\bin\dm.exe'
```

Its 516.1687 help advertises `-clean` (clean compile), `-h`, `-l` (included source list), `-o` (DM object tree), `-code_tree`, `-max_errors`, `-full_paths`, `-verbose`, `-D`, and warning controls. It does not advertise a native output-directory flag, a forced-include flag, or a separate rebuild switch. In particular, `-o` is **not** an output path. Do not invent GCC-like switches or assume `-l` is a harmless additional no-compile pass.

Installed primary documentation was read without extracting files to disk:

```powershell
& 'C:\Program Files\7-Zip\7z.exe' e -so 'C:\Program Files (x86)\BYOND\help\dreammaker.chm' compiling.html
```

That installed help documents Build / Clean Compile as clearing an existing project RSC before recompilation. The CHM is an old help asset distributed in this installation (LastWriteUtc 2012-06-29); the current executable independently confirms the switch exists, but no clean compile was run to validate every side effect. The current official reference distinguishes compiler world-resource caching from the client's downloaded `byond.rsc` and says compilation can reuse an existing world cache. [BYOND cache reference](https://www.byond.com/docs/ref/info.html#DM/cache).

Therefore:

- A clean probe can test native clean-mode sensitivity and project-resource rebuilding. It cannot, by its name alone, prove deletion of a symbol cache or reset of user/global state.
- W1/W2's absent output files already prevent straightforward reuse of those task-basename RSCs. An ordinary invocation with a genuinely fresh project RSC should not be described as an intentionally dirty-cache control.
- Only native `-clean` inside the new exclusive root is proposed. Never run it against inherited `tgstation.rsc` or an inherited snapshot.

### Binary and module identity

| Installed file under `C:\Program Files (x86)\BYOND\bin` | Bytes | FileVersion | SHA256 |
| --- | --- | --- | --- |
| `dm.exe` | 46,080 | 5.0.516.1687 | `8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0` |
| `byondcore.dll` | 4,481,536 | 5.0.516.1687 | `4FF6F320D0C63F006F9330CF2A8DDF855EE46C2D5952AAE2A0E38E2DA9AE1AA4` |
| `byondext.dll` | 1,976,320 | 5.0.516.1687 | `99B64BD00D97A21CD3BC5252C52A49B991BF6292ABED16802BF035654F771912` |

All three have creation/write timestamps 2026-08-13T21:23:38Z. The executable PE machine is `0x014C` (x86). Its image contains the BYOND core DLL import name. Hashing the 46 KB launcher is not sufficient to establish the complete compiler implementation identity.

Every definitive archived module capture contains only dm.exe, ntdll, and WOW64 support DLLs: no byondcore.dll. `Invoke-CompilerProbeProcess` takes its sole module snapshot immediately after querying the just-started root, before stream draining and the compile loop. The best-supported explanation is incomplete early loader observation; the records do not prove the compiler ran without its core DLL. A read-only module query of the already-loaded user DreamMaker process successfully listed BYOND core/ext from both the current shell and x86 Windows PowerShell. This also means a blanket claim that module enumeration is impossible across these processes is unsupported.

Future capture must retry with a short finite deadline until the actual compiler core appears, and sample again while compilation is active. Preserve path, version, hash, image identity, capture time, errors, and the union of later loaded modules. Do not hash a WOW64-reported System32 path in the wrong-bitness helper without resolving its actual physical image. An incomplete/failed module census is an attribution failure, not `CAPTURED` success. [Microsoft module enumeration](https://learn.microsoft.com/en-us/windows/win32/psapi/enumerating-all-modules-for-a-process).

### Repository build and alternate compiler ruling

Read `BUILD.cmd`, `tools/build/lib/byond.ts`, `tools/build/build.ts`, `tools/ci/build.ps1`, `dependencies.sh`, `.tgs.yml`, and the build-artifact workflow. The repository pins 516.1685 in dependencies.sh and .tgs.yml, while these diagnostics use the installed 516.1687. The build helper supports explicit `DM_EXE` and a `tools/build/dm_versions.json` mapping; it otherwise discovers installed BYOND. Its lower-version check is not evidence that every later version is the pinned supported reference.

No second compiler was found through the configured mapping/environment/installation checks. `DM_EXE` is unset, dm_versions.json is absent, and the checked C:\byond, C:\BYOND\byond, Program Files BYOND, user BYOND, and LocalAppData BYOND bin candidates do not contain another dm.exe. This was a bounded installation search, not an exhaustive whole-drive scan. **Rule out a second-version trial in the next wave.** Do not download, install, downgrade, modify registry selection, or introduce a named-version mapping. A later comparison requires an actually installed compiler and explicit repository-supported selection, preferably the pinned 516.1685, with complete companion-DLL verification and separate authority.

BUILD is not an interchangeable clean command. `BUILD.cmd` dispatches Juke; DmTarget adds CBT/defines and can run resource-generation dependencies and update `data/last_define_params.json`. The repository clean target also invokes TGUI cleanup, removes generated map inclusion/output files, and is broader than RSC rebuilding. The test target copies a test DME, removes CI logs, runs DreamDaemon, and removes test outputs. `tools/ci/build.ps1` can download BYOND. None may be used for this diagnostic. Existing BUILD/bootstrap failures are not newly reclassified as compiler defects by this report.

## Paths, caches, locks, and concurrent processes

### Project and scratch state

The definitive snapshot project path is 131 characters. The longest manifested source path is 250 characters:

```text
modular_nova/modules/modular_weapons/icons/mob/company_and_or_faction_based/veldjen-kuiper_armories/guns_righthand.dmi
```

The earlier failed snapshot-copy attempt had a 262-character destination. Live `HKLM\SYSTEM\CurrentControlSet\Control\FileSystem\LongPathsEnabled` is zero. Shortening the archive suffix allowed copying, but 250 characters leaves little room for generated suffixes. Use a shorter new root and measured path budgets; do not change global long-path policy, add a drive mapping, use `subst`, add junctions, or change include/resource strings. Windows long-path behavior also depends on APIs/application opt-in, so a path below or above one threshold is not by itself causal proof. [Microsoft path limits](https://learn.microsoft.com/en-us/windows/win32/fileio/maximum-file-path-limitation).

The exact output-family census is the project input stem plus `.dmb`, `.rsc`, `.lk`, `.rsc.lk`, `.dyn.rsc`, `.dyn.rsc.lk`, `.dmb.lk`, and `.dme.lk`. Include all project-root entries and recursively inventory new scratch files as well; this family is a precautionary census, not a claim that dm.exe generates every suffix. Dynamic RSCs are typically runtime state; no DreamDaemon runs are proposed. In the definitive replay the rejected RSCs were staged into per-trial evidence; no DMB was generated. TEMP/TMP pointed to that snapshot's `scratch` directory. The preserved project currently contains F at `task8-runtime-correction-focus.dme`; do not overwrite it with W.

### User environment is not task-isolated

Observed selected environment:

```text
APPDATA=C:\Users\Pol\AppData\Roaming
LOCALAPPDATA=C:\Users\Pol\AppData\Local
USERPROFILE=C:\Users\Pol
TEMP=TMP=C:\Users\Pol\AppData\Local\Temp
HKCU\Software\Dantom\BYOND userpath=C:\Users\Pol\Documents\BYOND\
```

DM_EXE, BYOND_USER, BYOND_USER_DIR, BYOND_SYSTEM, and BYOND_BIN were unset. No documented supported per-process user-directory override was established. TEMP/TMP redirection does not override the observed HKCU userpath; inventing BYOND_USER or changing APPDATA/USERPROFILE is not a proven solution. Never copy key.txt, credentials, account configuration, or the entire user cache; do not edit registry/pager preferences or launch a new OS-user profile under this handoff.

The replay's environment digest `FEF6EACB1AC187965ED4EBC8067FCCE0F68511C6795ABD578861AC529F058B6A` covers only ten selected keys (PATH, SystemRoot, TEMP, TMP, CPU/OS fields, LANG, LC_ALL), not the entire child environment or registry state. The helper reconstructs those selected values from the parent; it is not direct observation of every child value. Future collection must freeze the exact child environment dictionary before launch and fingerprint that dictionary without logging secrets; retain an in-memory per-wave HMAC key if a full sensitive dictionary comparison is needed. Log only an allowlisted nonsecret subset. Fingerprint relevant nonsecret registry values separately.

The configured user directory contains `cache`, `cfg`, `lib`, `browserstorage`, and pager state. At 09:48Z its cache included byond.rsc (131,679,734 bytes), a zero-byte byond.rsc.lk, and http_cache.rsc (232,515,521 bytes). These are not copied into the new project. The official client-cache distinction does not establish that dm.exe never opens this directory; no compiler file/registry access trace exists for these replays.

**Full cache isolation remains unproven.** The safe supported boundary currently available is task project/output/scratch isolation while preserving the shared user profile. To claim all compiler state is isolated, observe the child file/registry/image-load access set and show that no mutable shared cache participates, or obtain a documented supported redirection. No installed Procmon/Handle/Process Explorer command was found in the bounded availability checks. Do not install a tracer or silently run an unbounded global trace. If a suitable existing approved read-only tracer is available to the executor, scope it to the exact child identity and capture through natural exit. If the compiler actually needs shared mutable user state and no supported per-process override exists, stop: a separate supported profile/toolchain requires new authority. Never infer complete isolation from absence of visible scratch files.

### The inherited tgstation.rsc.lk is not a deletion target

Exact path: worktree-root `tgstation.rsc.lk`. It is a regular zero-byte file, creation/write UTC `2026-09-14T13:48:36.5383548Z`, NTFS file ID `0x0000000000000000000600000025f659`, Archive attribute, SHA256 `E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855`. ACL owner is `KATYA\Pol`; that is not proof of its creating process. There is no PID or other content to decode. Its timestamp agrees with the older diagnostic artifact history, but no historical creating-process handle was retained. It has a different basename from W and was not copied into the definitive project.

A read-only Windows Restart Manager session at `2026-09-15T09:48:55.8908276Z` registered each exact path and called RmGetList, then RmEndSession:

| Registered resource | API results | Reported users |
| --- | --- | --- |
| Inherited worktree `tgstation.rsc.lk` | register 0, query 0 | Zero |
| User cache `byond.rsc` | register 0, query 0 | Dream Seeker PID 17564 |
| User cache `byond.rsc.lk` | register 0, query 0 | Dream Seeker PID 17564 |

Only RmStartSession / RmRegisterResources / RmGetList / RmEndSession were used. No RmShutdown, RmRestart, handle closure, process stop, or file alteration occurred. RmGetList is a point-in-time application/resource query, not an exhaustive kernel-handle dump or proof that a path was never locked. A zero-length sidecar can be used alongside an OS lock; existence alone does not show an active lock. Keep the inherited sidecar regardless of this result. [Microsoft RmGetList](https://learn.microsoft.com/en-us/windows/win32/api/restartmanager/nf-restartmanager-rmgetlist).

### Concurrency is an observed confound, not an inferred culprit

The pre-C census in the definitive archive contains an unrelated dm.exe PID **21528**, parent 50488, created `2026-09-15T09:10:02.1727635Z`, argv `dm.exe -DCBT -DUNIT_TESTS -DCIBUILDING tgstation.dme`. This overlaps W2's final roughly 26 seconds and remained present before C. The relative DME name does not identify its cwd. It is not proof of shared output files, but the replay was not globally compiler-exclusive. The runner's `ProjectMentioned` substring check cannot detect this case.

This wave's live census saw remote Dream Seeker PID 12548, BYOND pager PID 35260, DreamMaker PID 53888, and local Dream Seeker PID 17564. The latter owned the shared cache in the query above. By the 10:02Z census PID 17564 had naturally disappeared and another user DreamMaker PID 11280 was present, created 09:56:37.399595Z. No task action stopped or changed either. No dm.exe or DreamDaemon was present in these live diagnostic censuses. These changing user sessions are why a single preflight snapshot cannot stand in for during-trial attribution.

Next census must include dm.exe, dreammaker.exe, dreamdaemon.exe, dreamseeker.exe, **and byond.exe**, before/during/after each native invocation. Preserve PID + start time + executable identity + parent identity. Record relevant argv without exposing unrelated secrets. Any other compiler with unknown cwd/access set is a defer condition, even with a relative command line. Do not stop user processes. A user GUI/client can remain only when evidence establishes disjoint mutable resources for the particular test; otherwise wait for external coordination/new authority.

## Required small collector correction before the two probes

The current runner is not directly suitable for the state experiment. Do **not** rerun `-Mode CompilerProbe -ReuseSnapshotPath <definitive archive>`: it rewrites the inherited F wrapper, clears inherited scratch recursively, and dispatches W1/W2/C/F. It has no clean-only/repeat-only option. Do not dot-source it: its bottom-level dispatch executes work.

The executor may reuse existing parser/native-status primitives, but only with the following owner-local diagnostic changes and synthetic controls. No production DM edits, test-body edits, warning-policy relaxation, or BUILD behavior changes are justified by this report.

1. Add a bounded state-only path which creates a fresh owned root and invokes exactly the two argv lists below. Keep the source/wrapper constant throughout. Record the runner hash and exact selected case before launch. The current frozen 289-manifest extraction is already corrected; do not fix it again or run the matrix.
2. Replace reusable-scratch deletion and unguarded wrapper overwrites with CreateNew/exclusive ownership and a journal. Reject every pre-existing target. Authenticate the root and every ancestor against reparse points, alternate streams, escape paths, and another owner. An exclusive owner manifest plus named mutex prevents cooperating task writers; it does not control user programs, so process/file evidence remains necessary.
3. Acquire source read-sharing handles denying ordinary writes/deletes; hash/record file IDs through those held handles **after** acquisition and again **before** release. The current prehash-before-lease and release-before-posthash windows are not full transaction proof. Enumerate additions/removals, not just known files. Capture actual destination attributes/times/ACL; the current snapshot records source ACLs without making destination equality a validated invariant. Do not change source ACLs or set broad deny permissions.
4. Freeze the real ProcessStartInfo child environment; verify actual cwd/argv/path/parent/start identity. Sample fully loaded compiler modules as described above. Collect free disk/memory and concurrent BYOND identities during the trial as well as at boundaries. Store manifests once and reference their hashes instead of duplicating 20 MB arrays repeatedly into 49 MB gates; use bounded-memory processing, not quadratic array appends.
5. Retain the original native root handle and every authenticated observed descendant handle. Check **every retained descendant handle** for exit after root completion, even if a later parent-tree census no longer finds it. Current end-of-run tree enumeration can miss a reparented survivor. Preserve true pipe EOF, native/managed bit agreement, natural completion, and unresolved attribution errors. Never promote a synthetic surviving-child gate fixture into proof that the live collector detects reparenting.
6. Inventory/hash/file-ID outputs before staging. Require creation/ownership attribution within this new task root; absence at preflight plus timestamps alone is not enough if another writer may enter. Stage only after authenticated root/descendant closure and pipe EOF; current unconditional `Fresh=true` after File.Move is not freshness proof. Preserve failed outputs and unknown scratch files. Do not move files after ownership/internal-error uncertainty.
7. Synthetic controls must reject pre-existing roots, root/ancestor reparse points, path escape, duplicate source paths/case collisions, source drift during acquisition, missing/coreless module capture, changed child environment, unrelated relative-path compiler, surviving/reparented child, non-EOF pipe, nonzero/native-mismatch exits, output collision, disk shortfall, and unauthorized cleanup. Exercise the actual collector's cheap child-process transport for zero/seven/final-stream/reparented-child cases. Any timeout-control termination is limited to the separately authorized exact task-owned control process, never a user PID. No control or compiler was run by this diagnostic wave.

## Exact next-wave procedure and command contract

These are proposed commands/contracts for an authorized executor, not a claim that a new runner interface already exists. The read-only preflight below is directly usable; the two native invocations must be launched through the corrected bounded collector, never pasted bare to bypass its guards.

### Read-only preflight

```powershell
$taskRoot = 'C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra'
$archiveRoot = Join-Path $taskRoot 'data\task8-compiler-forensics-20260915T084022801Z-58306dba'
$compilerPath = 'C:\Program Files (x86)\BYOND\bin\dm.exe'
if ((Get-Location).Path -cne $taskRoot) { throw 'Wrong working directory' }
if ((& git branch --show-current) -cne 'apartments') { throw 'Wrong branch' }
if ((& git rev-parse HEAD) -cne 'ba753dfefccab2f4f489119f1bdc3f5b6047c50d') { throw 'HEAD drift' }
if ((Get-FileHash -LiteralPath $compilerPath).Hash -cne '8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0') { throw 'Compiler drift' }
$capacity = Get-PSDrive -Name C
if ($capacity.Free -lt 3GB) { throw 'Capacity gate: require at least 3 GiB free before preparation' }
Get-CimInstance Win32_Process -Filter "Name='dm.exe' OR Name='dreammaker.exe' OR Name='dreamdaemon.exe' OR Name='dreamseeker.exe' OR Name='byond.exe'" |
    Select-Object ProcessId, ParentProcessId, Name, CreationDate, ExecutablePath
Get-ItemProperty -LiteralPath 'HKCU:\Software\Dantom\BYOND' -Name userpath
```

The 3 GiB threshold is a conservative task budget, not a measured DM requirement: roughly 0.38 GB source + two 0.234 GB RSCs + possible DMBs + manifests/tracing + at least 1 GiB untouched reserve. Calculate the actual preparation/evidence budget before copying. Recheck before each invocation and while running; source-snapshot size, log growth, and user activity can change it. At 09:58Z the host had about 8 GB available physical memory and 18 GB available commit, but there is no historical compiler private-bytes/commit series. Record the x86 compiler's private bytes and virtual size; system free RAM alone does not exclude per-process address-space exhaustion.

### Fresh root and complete immutable inputs

Choose a new eight-hex owner suffix using a GUID, for example `data\t8cs-<8hex>`, and create it exclusively only after all guards pass. The `<8hex>` token is generated once and frozen; reject collisions, do not reuse/recover an existing root automatically. Proposed layout:

```text
data\t8cs-<8hex>\
  owner.json                 exclusive task/branch/HEAD/runner identity
  journal.jsonl              created files, IDs, hashes and stage transitions
  p\                        complete frozen source/resource project
  s\                        new child TEMP/TMP, initially empty
  e\K\                      clean-trial evidence and authenticated outputs
  e\R\                      ordinary-repeat evidence and outputs
```

Every resolved source destination, output-family path and scratch/evidence path must be strictly inside that root; all ancestors must be normal directories. Require all planned paths at most 220 characters, leaving suffix headroom under the present Windows policy. If measured paths do not fit, stop and choose another shorter permitted name before any write; do not remove source files or change include strings.

Authenticate `source-snapshot.json` against its recorded count/digest and the prior report, then verify each archived `project` source file against that manifest before copying. Copy **all 23,387 rows**, byte-for-byte, preserving layout and relevant timestamps/attributes, into `p`. Do not copy only `.dm/.dme` files: the closure includes code, modular_nova, modular_aphelion, _maps, interface, icons, sound, goon, html, strings, tgui/public, and the manifested root files. In particular preserve ignored-but-required goon and tgui/public assets. Do not recalculate the source set with the legacy 11,270-file scanner. Copy the manifest's authenticated files, not every top-level inherited archive file: the latter includes F, which is trial input, not the base source snapshot.

Validate include/FILE_DIR/resource resolution remains within the authenticated closure and preserve the canonical DME bytes, include order, relative paths, main-file nesting, force-map line, four TEST_FOCUS declarations, and defines. A discovered required unmanifested/outside dependency is a hard stop, not permission to compile an incomplete set or fetch live files. Do not copy `.git`, runtime data, BYOND profile caches, credentials, or inherited output locks. No hardlinks, junctions, symlinks, source-line trimming, canonical flattening, generated stubs, or copied partial resource-only substitute is allowed.

Create W as a new file in `p` using the authenticated W1 record's exact InputText bytes, after verifying ASCII/LF encoding, 369-byte length, and W SHA256 above. Its exact body is:

```dm
#define FORCE_MAP "runtimestation_minimal"
#include "tgstation.dme"
TEST_FOCUS(/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_order)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_preflight_failure)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_post_physical_failures)
```

The filename is `task8-runtime-correction-focus.dme`, including the final LF. Do not source its current body from the inherited project's F file. After publishing the new manifest and acquiring/rechecking leases, the project has the same 23,388 relative-path/content set as definitive W1/W2. Require the known digest under the existing algorithm; new physical file IDs and actual ACLs are recorded separately, not falsely equated with old source IDs/ACLs. Recheck the live task-source baseline read-only to ensure the frozen snapshot still represents the intended current task, without copying any drift opportunistically.

### Two native invocations; no others

Both use the exact installed compiler path above, `UseShellExecute=false`, `CreateNoWindow=true`, child cwd `<new root>\p`, and the same frozen child environment except its explicitly set `TEMP=TMP=<new root>\s`. No profile/registry override is added. Keep this same scratch path for both trials; if K leaves unknown/nonempty scratch state, preserve it and stop rather than silently cleaning it or changing the envelope.

Clean K argv:

```text
-clean -full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme
```

Ordinary repeat R argv:

```text
-full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme
```

The executable is not repeated as argv[0] inside the argument list. Preserve the existing correct ArgumentList/Windows quoting path. Store both the structured argv array and the actual observed command line. Bound each compile to 900 seconds, collect status at intervals no longer than 60 seconds, and launch no overlapping task compiler. All output-family files must be absent before K. Only after K naturally completes, all retained descendants exit, and streams reach EOF may its exact authenticated outputs be staged to `e\K`. Then assert all output-family files absent again before R. Use the same frozen source handles/body/cwd/environment and empty scratch baseline; do not run F/C or regenerate resource inputs between them.

R is allowed only if K has complete trustworthy evidence and either (a) passes the unchanged strict compiler gate, or (b) reproduces exactly the already-known W header_regex error with the three configured warnings. In case (b), the one R is a predeclared diagnostic repeat, never an accepted compile or authority to run tests. Any new error site/text/warning, unsupported-switch message, loader/profile dialog, missing required resource, timeout, native-status mismatch, changed environment/modules/source, capacity breach, unknown concurrent compiler, or ownership/EOF ambiguity ends the wave immediately. Do not continue R after a new `center_cache` diagnostic simply because it appeared in C/F before.

If a task process cannot naturally finish within the bound, the executor may use only previously authorized exact task-root/descendant termination with retained PID/start/path/handle identity, or otherwise escalate without touching user processes. There is no blanket `Stop-Process -Name` permission. Failure/timeout outputs remain invalid and preserved. No staging/cleanup while a child may still hold them.

### Interpreting the bounded pair

| K clean | R ordinary | Permitted conclusion / next boundary |
| --- | --- | --- |
| Same W error | Same W error | Fresh project outputs plus native clean mode did not remove the rejection. No evidence of a stale task-basename RSC cause. Stop; no source workaround. |
| Pass | Same W error | Clean-mode-sensitive behavior under this envelope; not yet proof of shared cache corruption or a production clean workaround. Preserve both traces; stop. |
| Same W error | Pass | Unexplained state/time-sensitive behavior; the pair is not a reliable repair. Preserve evidence; stop. |
| Pass | Pass | Rejection did not reproduce in the corrected short-root envelope. Candidate isolation correction only; old/new paths, metadata and process conditions differ. Stop for review before claiming causality or running runtime. |
| Any new/incomplete condition | Not run | Hard stop with exact first difference and preserved artifacts. |

This pair intentionally changes only `-clean` between K/R, but it is not a one-variable comparison with the historical archive. Both fresh-output passes would warrant a separately authorized ordinary same-source baseline/isolation crossover or a directly observed bad access/lock/path corrected by the runner. Do not expand this wave into an automatic third/fourth trial. Directly proving an old invalid command/cwd/output selection and its corrected equivalent can establish a runner defect; merely obtaining one green compile somewhere else cannot.

## What would justify a fix, or an intrinsic-compiler blocker

A runner isolation fix requires concrete attribution: e.g. actual old compiler cwd/output/cache access escaped the intended root or collided with another process; the corrected runner demonstrably prevents that exact access/collision with unchanged language input and policy; strict ordinary compiles reproduce the correction under an authenticated comparator. Keep production BUILD untouched until its own actual compiler selection/argv/cwd/output collision is shown to share that defect. Successful synthetic collector controls prove collector behavior, not BYOND correctness or Task 8 acceptance.

Evidence supporting an intrinsic compiler defect would require immutable complete inputs; unchanged validated language/configuration; ample disk/commit and measured x86 process limits; short normal paths; authenticated correct compiler plus loaded DLLs; fresh outputs in both modes; no access-denied/sharing/missing-input event or competing mutable writer; and reproducibility after process restart. A minimal valid-language reproducer or vendor-confirmed defect, preferably contrasted with an actually installed repository-supported toolchain, would substantially strengthen that conclusion. Wrapper/flattened victim migration and unrelated source edits that perturb outcomes are not substitutes for that evidence. Absent it, say `compiler rejection of unresolved cause`, not proven memory corruption.

If the installed compiler is established defective and no supported alternative is actually present, remain blocked. Do not patch `status_display.dm`, `color_adapter.dm`, or another innocent site, remove instrumentation, weaken warning/exit gates, bypass tests, or silently change toolchains to obtain a DMB.

## Preservation, recovery, and verification boundary

The next executor leaves the new task root and every new archive intact for review; no routine recursive cleanup is needed. Keep owner/journal/source/output hashes and file IDs. Stage only specifically journaled task files into an absent destination under the same validated root after process closure, with before/after hashes and IDs checked. Unknown paths, modified identities, reparse ancestors, or surviving handles stop recovery. An interrupted root is inherited evidence on resume: inspect it read-only, do not automatically reuse or delete it. Any later space reclamation needs exact enumerated targets and explicit authority; this report supplies no permission to remove old archives, global caches, or tgstation.rsc.lk.

This diagnostic performed only source/document/archive reads, compiler no-source help, installed-help stdout extraction, selected environment/registry reads, metadata/hash checks, read-only process/module/Restart Manager queries, and creation of this report. No compile with source input, clean compile, DreamDaemon/client launch, matrix, test suite, lint/build/bootstrap, source/test/runner edit, or user-process alteration occurred. Normal sandbox process creation failed; approved read-only elevated execution was used for inspection, without changing the BYOND user path.

Before the report edit, tracked diff SHA256 was `BF61CFBB10D13B0F9318BF8159334A8D8D7D94304CA86FA6701B4049B179B4AA` (SHA256 of this shell's UTF-8 `git diff --binary --no-ext-diff | Out-String` output). Post-edit checks must retain that fingerprint, the stable runner hash, branch and HEAD, and the prior status set plus this one new report. Run `git diff --check` and report-only whitespace/fence checks. These verify preservation/document syntax, not compiler or runtime success. Task 8 remains incomplete and non-deployable.

Post-edit verification at 10:05:34Z passed: tracked diff fingerprint, runner hash, branch, HEAD and prior status set were unchanged; the sole additional status entry was this report. `git diff --check` exited zero. The report had no trailing-whitespace lines, balanced code fences, and all three PowerShell code blocks parsed without errors in the inspection shell. No embedded command block was executed by the syntax check. Final report hash is supplied in the worker handoff rather than embedded recursively in this file.
