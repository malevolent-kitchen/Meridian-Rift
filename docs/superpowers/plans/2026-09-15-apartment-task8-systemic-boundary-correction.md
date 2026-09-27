# Apartment Task 8: consolidated systemic boundary correction

Date: 2026-09-15. Diagnostic only. Worktree: `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`; branch `apartments`; HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`.

## Decision

Task 8 remains **incomplete and non-deployable**. Do not launch the frozen 289, normal forged-debug, bootstrap or BUILD gates yet. Do not edit `cosmic_runes.dm`, `status_display.dm`, another newly blamed unchanged file, or a template to make the compiler/preview gate disappear.

The evidence establishes an input-sensitive compiler boundary, seventeen genuinely unresolved ordinary preview operations, and genuine nonzero native DreamDaemon termination statuses. It does **not** establish the internal compiler defect, the first failed release predicate of each preview, or that BYOND Windows nonzero exit statuses are intrinsically nondeterministic/non-contractual. A definitive production correction for those unobserved causes cannot honestly be specified from the retained material. The executable correction below therefore separates proved harness repairs from one bounded attribution checkpoint; it does not authorize a speculative production fix or another workaround loop.

New findings in this pass:

- The latest compile comparison changes **three** source files, not only `condo_preview.dm`. All other 11,267 inventory members match. The two fixture changes must be included in any B/A/B attribution.
- The same undeclared-variable symptom affects both proc-local statics and an object static. This is not specifically a missing `connect_loc` element or `PROC_REF` declaration.
- Aggregate early profiler evidence narrows the runtime problem to guarded clearing before publication, but cannot assign the first predicate to a particular claim.
- The current runner accepts fractional/Boolean native statuses, an inconsistent recorded managed-bit field, and a string wait result. These false accepts were reproduced in memory without launching a process or writing a fixture.
- All six Build cases fail at `Get-CaseSpec` before `Invoke-BuildCase` is reached. This was also reproduced in memory.
- The current final witness counts fixture terminal events; it does not measure terminal bootstrap/preview ownership. The event parser does not bind the stream's RunId to the launch's RunId.

## Evidence and scope

The binding design, Task 8 plan, recovery handoff, orchestration plan, complete 2,709-line Luna report, cosmic-runes, warning-policy, fake-lava, fixture-capability and cleanup-status briefs, and complete 2,671-line stable runner were read. Retained primary compiler manifests/results/stdout, runtime records/logs/events/profilers, controls and bare-world baseline were inspected independently. Older deleted helper scripts mentioned in the Luna report are not recoverable evidence: for example `data/task8-runtime-correction-run.ps1`, `task8-cosmic-manifest.ps1`, `task8-cosmic-archive.ps1` and multiple earlier cleanup/run helpers are absent. Their historical implementation claims cannot be freshly certified from their former names.

Abbreviations below:

| Label | Retained directory |
|---|---|
| Cgood | `data/task8-warning-policy-compile-focus-20260915T043230144Z/` |
| Cbad | `data/task8-warning-policy-compile-focus-20260915T044638026Z/` |
| R | `data/task8-warning-policy-runtime-focus-20260915T043511140Z/` |
| K | `data/task8-warning-policy-controls/20260915T050916274Z/` |
| N | `data/task8-cleanup-status-baseline-20260915/` |

Primary SHA256 checks performed in this pass:

| File | Bytes | SHA256 |
|---|---:|---|
| stable `data/task8-warning-policy-run.ps1` | 175872 | `FAD1462BFFEBDD98D2EFC86B24A9AF30F96BA6FAE8B93144C48DF950031690D0` |
| Cgood `compiler-gate.json` | 8231306 | `527B89741E266552838053F26BE7EE6E2CBE2D9139B8B706A4777F576BAFDF55` |
| Cbad `compiler-gate.json` | 8235528 | `CEF4B26457BA456773909EDF3A4B7003CDFFDB02DBF74B1F7F8396E05FC013A9` |
| R `runtime-report.json` | 1372311 | `C4CE4378C8F7EE786ECE65CA57A93C7618B679DFF51829FEC5C07F8070A66425` |
| R `runtime-gate.json` | 6029859 | `E6B3106D11AEDB835DB7FD908F3B187A0258A44D897C35A2255FC6009FAB01EC` |
| R `runtime-logs/runtime.log` | 50164 | `93EE57ED49196A851A996D0E56FF9106A4EB93EEB07AA6A4E7491AECF12391FA` |
| R `runtime-logs/dd.log` | 43689 | `44422AE1C7DFFEFABEC625A9A500524963B58F9CCFB28EDD8014EAF519F1AB78` |
| R `runtime-logs/game.log` | 12708 | `376FA3462E3EAF59C1BE20B7C5B33164107AAD834C3DC2C2B5ACBD1567C17ABD` |
| R `runtime-logs/clean_run.lk` | 10 | `80587217FC582EBB6CBA647BB021E9A749F89A0474642DECCBF1E04C4991DAC7` |
| K `summary.json` | 104747 | `DFC26A4B5B707FD6550FAA67197CCACBBE9C9070AFA88D8BDA67A43E8FF0186D` |
| N `process-evidence.json` | 1947 | `92E35D9B2AC39C2E8D87BD54292FAC312A88191781E5D49807F6A3A7B9311C4D` |

The runner hash printed at Luna report line 2658 omits the final `0`; use the actual 64-digit hash above. The current K control result files identify PIDs **50080**, **51408**, and **9452**, not the older 4080/11296/22816 sequence mentioned at the end of the report. This is a report/provenance correction, not evidence of a native-status mismatch.

## A. Systemic compile boundary

### Exact latest comparison

Both compiles used the same executable `C:\Program Files (x86)\BYOND\bin\dm.exe`, 516.1687, SHA256 `8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0`; the same working directory; argv `-full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme`; and the same launch-time runner SHA256 `15A0996325B19C73D5030838350A7B5FB34DD7CA50D8D685DE0782E3352525BE`. This is not the later post-processing runner hash above.

The DME text retained in both `result.json` and `index.json` is identical ASCII, LF, no BOM, 369 bytes, SHA256 `BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`:

```dm
#define FORCE_MAP "runtimestation_minimal"
#include "tgstation.dme"
TEST_FOCUS(/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_order)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_preflight_failure)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_post_physical_failures)
```

Cgood PID 32192 ran 04:32:41.5372116–04:34:12.7508556 UTC, returned native/managed zero, and reported 0 errors/3 configuration warnings. Its pre/post inventory has 11,270 members and digest `F2BC53D5C4B9F63400119C7BB926528ABE9262582C6ED40FA41DE3ECA1914D68`.

Cbad PID 35736 ran 04:46:49.4737096–04:48:18.8639486 UTC, returned `0xFFFFFFFF`/−1, and reported 1 error/3 configuration warnings: `code/game/machinery/status_display.dm:345 header_regex.Find: invalid variable`. Its pre/post digest is `FAB50FE0BC83B612C551CFBA2F2CB6E5047B653803581A51C9937FF36B62223A`, also 11,270 members. Both were fresh direct compiler processes, completed naturally with empty stderr and retained-handle ownership. No failed DMB was run.

The complete changed-member comparison is:

| Source | Cgood bytes / SHA256 | Cbad bytes / SHA256 |
|---|---|---|
| `code/modules/unit_tests/~nova/apartment_anti_grief.dm` | 646478 / `842604178C23DFCDDE2C0B087BB9C81B56279DC1128F65D0E8179BC8C6ADC978` | 646502 / `D54770CBC28B0ADC3AF9F1B55AFE32F3DFD542A5572B6631F4DACD505A2CBAF8` |
| `code/modules/unit_tests/~nova/apartment_task8_pool.dm` | 66868 / `65C0E1DEA2968025DD99FC2DBECCDDC679C684313B067E2AF4759A1A1E157AB2` | 66884 / `0882B57DED432E766349D616BDDA87CC771076B714792299AC6CD373BC64CE82` |
| `modular_nova/modules/condos/condo_preview.dm` | 11311 / `E18EAC65C0FAFEB0262141825C6948C82DDB35A671CCAE72308B2D5D6856810A` | 11634 / `3FBFF0FECB001AE608FAC3D49CEB70767BF333DE06D8666672DFFAF90D0B4119` |

Everything else in that inventory matches, including root DME, compile options, maps, interface, blamed sources and type declarations. The manifests identify changed bytes, not preserved copies of the old source bodies. Do not reconstruct Cgood by guessing which lines to undo: any recovered A copy must match all three hashes before use.

### Earlier controlled B/A/B establishes input sensitivity, not its internal mechanism

The retained `data/task8-cosmic-{B1,A,B2,R}-manifest.json`, matching `*-input.dme` and `*-compile/{result.json,stdout.log}` independently reproduce:

| Run | Source digest | Changed anti-grief SHA256 | Result |
|---|---|---|---|
| B1, PID 6624 | `6F3531DB885CDB50C61DCF7F7540022D83A04185E609F19C3ED62BB727876614` | `EEFE8B371E556182393F227E3B0B25AA0CA395EAAA4F057554BEC4688FC4FD77` | cosmic line 77, −1 |
| A, PID 57392 | `313011877DB65C6192D41294DF00DBA6ED7AF4DE7473B526250D7AE18E931CE4` | `3AA24BC3D546E1DD4040C955D7DB5F403889C4F22CABDCA7379A07581E9C1BA6` | 0 errors, native 0, three configuration warnings plus classified ants warning |
| B2, PID 62844 | same as B1 | same as B1 | same cosmic error, −1 |
| R, PID 41788 | `2CB38D6636AD49267DA7531C10E5D5F364D149B94EBEDB95BD8355585B6443ED` | `C6C2A863B30B279F8ECF2DC543DD6EB8996F6C8C7D145F8D1BE67C219A2ACF8A` | 0 errors, native 0, three configuration warnings |

Only the anti-grief source hash changes among those 11,261-member inventories. The same 369-byte wrapper was named `task8-runtime-correction-red.dme` for every comparison; its timestamp also remains fixed. Environment digest `A545F06A7BDE9E4C99EB6659C8DF469086CF8F18E82357A13AF43B00B593D1A7`, compiler and installed BYOND DLL hashes match. A is the uninstrumented comparison; R adds the timing correction. They are not interchangeable baselines.

### Declaration/order evidence

Root `tgstation.dme` is 633235 bytes, SHA256 `FF209438ED32D022A1F3B7F0ACB69E89D2D7126A208E881C24574EB9D5DDB5C9`. It includes compatibility at line 22, compile options at 23, DCS helpers at 317, element base/connect_loc before cosmic, then `_unit_tests.dm` at 7019 and apartment production modules later. `_unit_tests.dm:42` defines TEST_FOCUS as a `test_flags` override. It does **not** omit unselected definitions: the entire included unit-test inventory, including inherited Task 9 definitions, still participates in compilation.

`cosmic_runes.dm:73` declares its proc-local `var/static/list/loc_connections`, and line 77 uses it. Its SHA256 is `2207378CAEE0C2F44634BADC716462DB3A73FBE8088159C2D3A5BDB9F9A80A7D`; connect_loc is `3575B45B337FB07A2437BFA286E2EEFB8439516FDF55E246F6ECD860D487D8F5`. Neither changed across B/A/B or Cgood/Cbad.

`status_display.dm:312` declares object-static `var/static/regex/header_regex = regex("^-.*-$")`; `Initialize` starts at 314 and the ordinary use is at 345. SHA256 `58427B467EEB6D93B35342293E3AD898F7F31EA4EE74A34EE67E9A0248803DBB` is identical in Cgood/Cbad. No `#define`/`#undef` shadowing `header_regex`, `regex`, or `loc_connections` was found. The regex built-in does not require connect_loc or PROC_REF. The prior `_sigil`, plastic-flap and smoke symptoms are consistent with this wider static-symbol/input-composition class; they are not permission to patch each victim.

### Competing causes and remaining proof gap

| Candidate | Finding |
|---|---|
| Incremental/incomplete compiler rebuild | Not supported: direct fresh dm.exe processes, not Juke's incremental builder. Cgood writes a fresh DMB; Cbad writes no DMB and a fresh partial RSC. |
| Stale output/lock as demonstrated cause | Not demonstrated. Cgood RSC `973B3983788115F46B9451D900DFAC164D1E05A31FAE3B19C889AB1DDF1AD417`, Cbad RSC `AA1BF900E3E5443FE59D735ED1AB859185AB7294CA23EBE1EF6F0AED26729D10`, both 233897904 bytes with run-local timestamps. The inherited zero-byte `tgstation.rsc.lk` predates successful runs and has another basename. |
| Persisted concurrent source mutation | No mismatch in recorded pre/post inventories. This is evidence against persistent mutation, not proof against transient edit-and-restore, an omitted input, or another process reading/writing resources. |
| Wrong focus wrapper, include order or missing static declaration | Disfavored by byte equality, identical root DME and present declarations. No retained preprocessed output exists to prove the compiler's internal view. |
| Compiler defect triggered by compilation-unit composition | Strongest explanation class: B/A/B reversal and independent unchanged static victims. A specific hash-table, 64K limit, memory-corruption or type-resolution mechanism is **not proved**. |
| Harness evidence coverage | Proved incomplete: current inventories omit source timestamps and non-DM resources; no current environment digest or observed loaded-module inventory; root command line is constructed rather than checked against the observed command line. |

The manifests named `LoadedByondModules` describe installed files, not demonstrated per-process module loads. Current source inventory `Get-SourceInventory:183` discards the timestamp returned by `Get-FileRecord`. `Assert-OutputAbsent` checks a `.lk` name, whereas resource locks can be `.rsc.lk`/`.dyn.rsc.lk`. These are proof gaps to correct, not established causes of this compiler error. BYOND's published 516 notes describe a 64K **runtime prototype** startup fix in 1686 and other compiler fixes; they do not identify this failure. Do not relabel that unrelated fix as proof. [BYOND 516 release notes](https://www.byond.com/docs/notes/516.html).

No new compiler experiment was run: a tiny standalone static/regex success would not isolate this large-unit failure, and the task forbids another project-scale build matrix.

## B. All seventeen preview chains

All rows below are from R, RunId `75e036bca26946f3bdfd961cb7664886`. Common fields are `OwnerKind=bootstrap_preview`, `TestPath=null`, `Kind=claim`, `ExpectedFault=null`. Every row has exactly `begin -> expected_fault -> retained`; the latter two events record `photo=1,release=false`, and retained records `quarantined=1`. The actual first failed release predicate is **unrecorded for every row**; the reasons are only `preview_release_failed` and `preview_claim_release_failed`. There is no later `resolved` or `terminal` for any of them.

Template suffixes below are relative to `/datum/map_template/condo/`. The identity is reservation REF plus bottom-left **coordinates**, not a lease or generation. In particular, the trailing `7` is z=7, not generation 7.

| Operation / sequences | Template | Exact claim identity | Frozen footprint SHA256 |
|---|---|---|---|
| preview-1 / 1,2,3 | apartment | `[0x21006424]@103,17,7` | `34ea6f9a0e59c4b4c5a4fba177358844190aeeb78f9bbd9c77d6296db2ce2416` |
| preview-2 / 4,5,6 | apartment/district | `[0x210683b2]@121,17,7` | `9885645a7d10d4894f7a3ccadf8c37eca4e65791549b083b0eacc8730c9d5f96` |
| preview-3 / 7,8,9 | blueshift_dorms_four | `[0x2102a8c4]@137,17,7` | `9e57e85193a620ab341d1574c2a837e02ec60fed9e65e70808ea7f45cbb31cf8` |
| preview-4 / 10,11,12 | snowglobe_dorms_four | `[0x2103d1ce]@149,17,7` | `7141627c24c399bff5826b3137b6f26b78a36c7f2fbe52d643b34e5ab13be6f0` |
| preview-5 / 13,14,15 | serenity_cabin_four | `[0x21068189]@161,17,7` | `11f53f7bef99d1614ac82b0f5ee16404073dcc2c55f6a0abd05b63a76f856a65` |
| preview-6 / 16,17,18 | cabin_woods | `[0x2103e5ba]@169,17,7` | `9cdfe4d6319766491751d3be81f3d46598efa4a6a9d195ab10c8c77420aad4ba` |
| preview-7 / 19,20,21 | gm_condo | `[0x2103d785]@187,17,7` | `b7cc78668189d97fd3f74e6c251045cd6e9d1400706136e901a9bb7a4f6dfd54` |
| preview-8 / 22,23,24 | beach_condo | `[0x2103ea5d]@198,17,7` | `af0cd6f7107deb543a6758eb36b69bcd0eaa5af648df58ac5ec78145a99364be` |
| preview-9 / 25,26,27 | ocean_view | `[0x2103fadd]@216,17,7` | `249d5224d7ecd543150fed24eef6790fdff1f70a130fe48c8cf1e890e20ac8e8` |
| preview-10 / 28,29,30 | manor_hall | `[0x21040e6f]@17,26,7` | `2ca387a7ab0258b5469f80f46ccf42620da445229dfba732a236306da014d748` |
| preview-11 / 31,32,33 | district_interior/onebed_lower | `[0x210412ae]@57,24,7` | `3fd8fbcd445a056afae0bcfd7ce0db6bafcb65f85773adf279f5119b77e0fca5` |
| preview-12 / 34,35,36 | district_interior/twobed_lower | `[0x21042561]@137,26,7` | `62131f466d405f76a851174c99c5709e84a4929de9f73f9d3dfc452f9af369b6` |
| preview-13 / 37,38,39 | hilberts_hotel | `[0x210428b3]@35,27,7` | `b3d1c4085f6c24635c4159cccbbefc16523c3a8f150f47a05678cb4de6980b8a` |
| preview-14 / 40,41,42 | necropolis | `[0x21067c8a]@151,28,7` | `02798b78fda3b7a7b96291e54e42290f1f73ffda0b07d592868051f3de4aa9e8` |
| preview-15 / 43,44,45 | mountainside_apartment | `[0x21044b06]@89,35,7` | `b034e1ee7535139e75fb63d125771c415baa7df91db89c516e57d60272cf6824` |
| preview-16 / 46,47,48 | mountainside_skyscraper | `[0x2104c03d]@198,35,7` | `03fd2de6def62f20282e7b0dd80ef6aed5912660972e8f47f61c551078334cd7` |
| preview-17 / 49,50,51 | mountainside_dragonlair | `[0x21066fea]@53,38,7` | `8fae562d1e40f9e29aa8fa290479dde80b3badc2832906de75c0841c9a001914` |

### Ownership, quarantine and terminal status

These are ordinary temporary previews, not one of the eight intentionally failed unload transactions. The source path does not create an account owner/slot/load-generation save-state or an escrow lease for them. Their owner is SScondos' preview operation and their physical allocator owner is the exact `/datum/turf_reservation/condo`. `photograph_interior` does not call the owned-apartment room linking/save-state path. Guard REF, guard phase, active deletion token and target identities were not emitted in R; none can be recovered from a footprint hash.

The source chain is `SScondos.Initialize:49 -> INVOKE_ASYNC(prerender_previews):52 -> load_or_render_preview -> photograph_interior -> release_and_qdel_turf_reservation:1008 -> Release -> release_apartment_guarded_reservation:11`. A photo was made before each failed release; `photograph_interior` then returns null, so it does not publish a successful cache entry.

`condo_reservation.dm:49` quarantines release failures and retains any supplied server-owned clear guard. The factory at line 40 refuses a new ordinary release guard on a quarantined/retained-guard claim. The pre-qdel hook and Destroy refuse to erase it. `SSmapping.turf_reservations`, `used_turfs` and any surviving barrier hooks keep the underlying ownership graph alive when the preview's local variable goes away. The raw runtime lines are accurate failure reports, not harmless teardown noise.

There is no SScondos retry/drain owner: its `SS_NO_FIRE` subsystem has only a one-shot asynchronous renderer, no retained-preview queue and no shutdown recovery override. These claims are not adopted by a selected fixture's tracked reservations. SSapartments' save-on-shutdown path is not temporary preview cleanup. A new photograph allocates a new claim; it does not retire the old one. Calling Release again without exact recovery is not a remedy because quarantine/retained authority intentionally prevents that call from minting fresh authority.

Therefore every row remains genuinely unresolved at its last witness. The final event does not supersede it, and process termination is not a successful guarded claim release. No terminal physical-owner census was captured, so the exact last in-memory guard/turf state at process death is unknown; do not invent one.

### Useful aggregate narrowing, not an identity-level predicate

R's `profiler/profiler-20.json` timestamp is 04:38:18 UTC, after all seventeen retained events and before `fixture-18` begins at 04:38:38.511. It is not a guarantee that no earlier selected test has run. It records 17 photographs, 17 condo release-guard factories, 17 condo release failures, 16 `prepare_reservation_turfs_for_guarded_clear` calls, no `commit_guarded_release_publication` entry, 9009 barrier `prepare_turf` calls and 8993 `finish_turf` calls. A single `handle_uncancellable_arrival` also appears. At profiler-30 the condo failure count is still 17; the 22 later release commits are aggregate fixture/startup activity, not resolved preview identities.

This argues against seventeen failures caused solely by a missing early claim declaration and points toward physical clearing before publication for most operations. The difference of sixteen prepares/finishes is a diagnostic lead, **not proof** that each failed in prepare_turf or which one failed earlier: allocation/startup calls share these totals. Do not map the one uncancellable arrival to Dragon's Lair or any other row without an identity witness. `ChangeTurf` also explicitly carries reservation flags (`change_turf.dm:123`), so “template loading always loses RESERVATION_TURF” is not established by the `apply_apartment_turf_change_options=FALSE` call.

The latest observer reads `guard.violation_reason || secure_allocation_failure_reason || "unknown"` only after Release returns. Even if it compiled, that is not a complete first-predicate detector: early metadata/claim and normalization predicates can fail without setting either field, and allocation failure is not a release-stage identifier. Capture the rejecting phase and its existing evaluated facts at the actual release failure path, rather than re-invoking guard methods afterward.

### Other chains are distinct

R has contiguous event sequences 1–98 and 27 non-final operation chains. `escrow-19` through `escrow-26` each have begin/expected_fault/retained/resolved/terminal, covering both condo and district-slot runtime-detach/metadata-commit first/second branches. `fixture-18` and `fixture-27` each finish begin/resolved/terminal; there are zero raw pool-refusal records. Those eight escrow and two fixture terminal events account for `fixture_terminals=10`. They do not include any preview terminal.

The source `task8_escrow_terminal_assertions:2593` observes QDELETED escrow, absence from unresolved/terminal/active registries, and cleared transaction links. It does not independently emit each original atom/cell/holder's terminal identity. Preserve the existing measured eight-branch success, but do not stretch it into a complete leak census. The fake-lava identity-preserving map correction and typed fixture capability repair are separate earlier defects; this run has no runtime-error/FAIL signatures in the scanned `.log` files and no new evidence justifying their reversal.

## C. Native DWORD semantics: retain nonzero hard-fail

R's retained process handle is 2940, PID 60396, OS StartUtc 04:35:11.5672425 (wrapper StartedUtc is 04:35:11.3044634), final observation 04:39:55.6231503 UTC. Wait returned zero, GetExitCodeProcess succeeded, native DWORD was **11200 / `0x00002BC0`**, managed Int32 and bits were 11200. There was no timeout or StopRecord; redirected stdout/stderr were empty. The process record says naturally completed with no observed descendants. All four selected test names have exact PASS records and persisted terminal results, and the marker has `Success!\r\n`. R still correctly rejects.

N uses exactly the same DreamDaemon executable SHA256 `D410D44CADE616CB5EF57A440A4C531EB5F6589EEB56211682D1CA6A10FF8999`. Its 290-byte bare DME has no repo/rust-g/Tracy includes: a 1×1×1 world, delayed completion log, `del(world)`, and a Del witness followed by its parent. The DME SHA256 is `E5981A1579E40BFF37450747970ADC70A04FD9F4A88F7574F88C51E03D3FCF64`; DMB is 15368 bytes, SHA256 `B63FA4554CB6FF55CB84F8D755A1C1CAA5F0F453DBAE954BC32768686743AF26`. PID 11388, parent 2176, handle 3060 naturally completed 02:59:28.4483185–02:59:34.7635526 UTC with native/managed **28553 / `0x00006F89`**, wait zero, API success, empty stderr, no observed descendants and both application witnesses. The corrected tiny compile reports 0 errors/0 warnings; its native compiler status was not retained. Do not silently upgrade that compiler evidence.

N proves that apartment code, the four fixtures and rust-g/Tracy are **not necessary** for a nonzero status. It does not prove that this status is harmless or random, that repeated identical runs have different statuses, or that a fatal native teardown could not follow the Del witness. No same-input repeat series or native return-path trace is retained. Different values from different worlds do not prove intrinsic nondeterminism.

Microsoft documents wait-zero as an object-signaled result, not application success. GetExitCodeProcess's BOOL reports API success; its out DWORD can come from ExitProcess/TerminateProcess, main/WinMain's return, or an unhandled exception. None is a Windows-generated random substitute for exit status. [WaitForSingleObject](https://learn.microsoft.com/en-us/windows/win32/api/synchapi/nf-synchapi-waitforsingleobject), [GetExitCodeProcess](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-getexitcodeprocess).

The BYOND guide explains shutdown/world.Del and child-world exit status, but does not establish a harmless arbitrary Windows process-return contract. Its world.Del documentation places Del before destruction of the map and other objects. The local `Master.Shutdown:135–144` logs “Shutdown complete” after subsystem Shutdown calls, not after the native process's final cleanup. Thus a genuine later native failure remains possible. [BYOND server control](https://www.byond.com/docs/guide/chap17.html), [BYOND world lifecycle](https://www.byond.com/docs/guide/chap08.html).

**Acceptance policy for this correction: native DWORD must equal zero.** Keep missing, ambiguous, non-integral, known-failure, timeout, API-failure and nonzero statuses rejected. Do not allow-list 11200, 28553, 60672 or 61584; do not normalize to wrapper zero, low-byte zero, signed/unsigned reinterpretation, “Shutdown complete”, or a clean marker.

A future policy exception would require separate primary/vendor or native-return-path proof tied to the exact binary/build/platform that the observed return class is non-contractual, plus a separately verified known-failure discriminator. Repeating the bare world can demonstrate variation only, not supply that contract. Until that proof exists, an authenticated terminal witness is **additional** evidence, not a replacement for zero status. This pass deliberately did not run another tiny native world whose result could not meet that proof threshold.

## Minimal coherent correction, in dependency order

These are proposed edits, **not changes made by this diagnostic pass**. Keep the existing production invariants and frozen test list. Finish each checkpoint before the next; no repeated full matrix.

### 1. Repair and prove the harness boundary without a compiler launch

Limit initial edits to `data/task8-warning-policy-run.ps1` and its existing controls:

- Route `Mode=Build` before `Get-CaseSpec` at lines 2664–2670; reject invalid mode/case combinations explicitly. Do not change the six build command/argument meanings.
- In `Test-NativeStatus:827`, validate true Boolean observation/API/bits flags and integer primitive/range values before conversion. Require native DWORD, managed Int32 bit reinterpretation, recorded ManagedExitBits, recorded hex and ChildExitCode to agree. Never accept strings, Booleans, fractions, nulls, casts that round, wait failures, STILL_ACTIVE, or nonzero exits. Keep compiler, control, runtime and BUILD status policies distinct.
- In `Get-Task8EventStream`/`Test-Task8Evidence`, require the exact launch RunId, contiguous canonical integer sequences starting at one, stable operation identity/owner/template/footprint, selected test ownership, and unique final witness. Join raw retained/error lines to exact events, not only total counts. A selected intentional fault needs its declared branch and measured cleanup; an ordinary preview fault remains a failure even if later recovered.
- In `Test-RuntimeGate`, choose required logs by exact archive-relative path, not basename. Authenticate fresh JSON/marker/event timestamps against the actual native process interval and bind terminal witness to the exact selection and binary/input hashes. Reject duplicate inner JSON keys as well as duplicate root names. Do not accept a self-consistent event stream copied from another run.
- In `Invoke-TaskProcess`, record/compare actual CIM command line, parent/start/path and executable/module hashes. Retain or otherwise authenticate every observed descendant identity through completion; a live-parent-only census after root exit is insufficient for reparented descendants. Require natural completion, no external stop, completed output handling and absence of owned survivors. For a strict no-leak claim, reject unobservable ownership rather than inferring it from a now-empty parent chain.
- Preserve exact included inputs and before/after timestamps, environment digest without secret values, actual loaded-module paths/hashes and correct basename lock/output records for compiler comparisons. Keep the existing warning classification policy; these errors are not warnings to suppress.

Existing K controls genuinely record native 0 for PID 50080, native 7 for 51408, and authenticated timeout cleanup of 9452 plus conhost 45752. They report 6 compiler-parser accepts/7 rejects, one runtime baseline/26 rejects, and one native-status accept/13 rejects. They are useful but incomplete.

New mandatory negative controls: native/managed `0.1`; native/managed `false`; ManagedExitBits=7 with managed/native=0; wait string `"0"`; numeric/non-Boolean API flags; inconsistent ChildExitCode/hex; uniform wrong RunId across the entire stream; sequence gap; wrong selection/owner; forged final count or final-before-bootstrap; missing final identity census; duplicate inner status; nested log-basename shadow; stale/post-exit marker; surviving/reparented child and inherited output handle. The first four malformed native cases were actually accepted with zero issues by the current code in this pass. Test all Build dispatches with a stubbed launcher; do not bootstrap/build merely to test routing.

### 2. One compiler attribution checkpoint; no victim-file edit

After harness controls pass, recover and hash-authenticate Cgood's three old source bodies. Preserve the current B bodies and all inherited edits. If those A bytes cannot be recovered, **stop**: the latest report/manifests are not a source snapshot, and HEAD is not Cgood.

For the next explicitly authorized compile checkpoint, keep the same basename, exact 369-byte wrapper, full root include order, focus order, flags, compiler and loaded DLLs, environment, and runner bytes. Archive each run's DME/source inventory/process/evidence before removing only its authenticated task outputs. Record output absence and actual resource locks without deleting unrelated `tgstation.rsc.lk` or killing another BYOND process.

Use at most B1/A/B2: current three-file B delta, authenticated three-file A, restored identical B. Expected reproduction is Cbad's exact error in B1/B2, zero errors in A, all with stable declared inputs. If B also passes, do not call it repaired; if A fails or diagnostics move, stop and label the comparison invalid/non-reproduced. A successful DMB must never substitute for B's observer binary.

Reproduced B/A/B establishes the three-file composition as trigger, not a compiler internal explanation. Preserve a minimized compiler reproducer or obtain vendor attribution before choosing a systemic implementation remedy. No “64K limit” assertion, moved unrelated static, renamed regex, changed PROC_REF, omitted tests, or random helper reshuffle qualifies. If an observation-only extraction is proposed, it must retain the same measurements and be validated with the original B failure as control; passing once is not proof of cause.

### 3. Capture the real rejected release phase, then fix only its owner

Scope the observation to existing apartment-owned seams:

| File / symbols | Required narrow action |
|---|---|
| `apartment_secure_reservation.dm`: `release_apartment_guarded_reservation`, `release_and_qdel_turf_reservation` | At the actual first rejection record release stage, original reservation identity, frozen footprint, relevant already-evaluated predicate values, quarantine/cancellation state and guard identity. Include early claim/metadata/authority, ignored-root capture, readiness, area preparation, per-turf normalization, pre/post-callback union, publication/rollback, guard disposal and final qdel refusal. Preserve short-circuit order and evaluate mutating hooks only once. |
| `apartment_container_cap.dm`: barrier `prepare_turf`, `delete_target`, `finish_turf` | Preserve the first existing violation string and record exact rejecting coordinate, target/auxiliary owner, token/phase and canonical/retained-graph facts. No Boolean weakening, synthetic guard or second destructive probe. |
| `condo_preview.dm`: `photograph_interior`, `prerender_previews` | Bind original begin identity to the release observation; distinguish real bootstrap from explicitly selected adversarial fixture calls. Carry scalars, not new global strong atom references. Mark renderer completion independently from successful previews. |
| `apartment_task8_pool.dm`: existing real-preview fixtures | Assert the exact real load/render/release result and capture the same first rejection; do not replace templates or preseed caches. Keep intentional loader-failure ownership explicit. |

An observed stage gives a bounded production fix target. A missing/unknown first stage stops the run. The current post-return `violation_reason || allocation_reason` observer is not sufficient to declare that checkpoint complete.

The missing **lifecycle** correction is separately identifiable: SScondos needs an exact owner for outstanding temporary preview claims and a bounded terminal drain/recovery result. Register each claim before yielding; remove it only after verified guarded release, barrier/token retirement and reservation destruction. Preserve the original claim, footprint, reason and guard if recovery fails. Do not adopt startup claims into a fixture's teardown list.

Any retry must use an explicit server-owned recovery handoff that revalidates the same claim/generation and safely transfers authority without a protection gap. Do not copy the test-only `quarantined=FALSE`/barrier-clear sequence into production, blindly call Release again, delete a living actor, clear used/quarantine lists, or publish a partial claim. Fix the actual first rejection before claiming a happy-path preview succeeds. Terminal cleanup may prove a failed operation leaked nothing, but cannot turn that ordinary operation into PASS. If safe recovery is not implemented/authorized, retain the claim and hard-fail the drain; do not invent success to reach shutdown.

### 4. Make the final witness measure terminal ownership

Use `apartment_anti_grief.dm:apartment_task8_emit_final_witness` and `code/game/world.dm:FinishTestRun`'s existing Task 8 boundary. The current count-only event runs after selected test Destroy chains, but does not await asynchronous bootstrap, drain pending pool work, or inspect preview owners. Require a bounded, verified bootstrap/fixture completion barrier **before** the final witness and before the clean marker. A timeout remains failure.

The terminal witness must enumerate or hash exact before/after task-owned identity sets: preview claims and coordinates, guards/tokens, escrow originals/holders/cells and all registry edges, fixture actors/roots, queued/active pool packets, normalizing/quarantined coordinates. Check zero unresolved task-owned identities and preservation/accounting of legitimate pre-existing ownership, not a global zero-reservations rule. Emit immutable run/selection/binary bindings and measured completion flags. No unclassified new owner is acceptable. A raw PASS, QDELETED alone, final=true or terminal-event count is not this witness.

Strict runtime acceptance is conjunctive: accepted matching compile and fresh binary; exact selected = persisted = observed unique terminal names, all PASS; complete correctly owned event chains including bootstrap; measured terminal absence and no unknown changes; fresh exact marker after the witness; zero stderr and runtime/test errors; authenticated natural process completion and process-tree/output cleanup; and **valid native DWORD zero**. Missing any conjunct rejects, including for an otherwise clean bare-world/process status.

### 5. Focus first; downstream consequences stay visible

After the attribution and owner-local correction, run only the exact four-case focused compile/runtime first, with real cold-preview input state and unchanged maps. Require each attempted ordinary preview to produce a photo and guarded release, not merely fewer retention log lines. Preserve prior cache files; new cache allowances must be tied to each successfully rendered template/map hash, not only Dragon's Lair. The current runner's Dragon-only new-file allowance would reject legitimate new successful previews for the other sixteen cold templates; its unconditional cold candidate requirement also needs an explicit cold versus warm run contract, not cache deletion between retries.

Only accepted Focus permits the frozen 289 and separate `apartment_debug_unload_normal_build` case. `Get-FrozenManifest` reads Appendix A of the existing Astra audit and requires exactly 289 unique paths: keep it frozen. Full289 includes expected negative preview/escrow branches and real preview cases that the current Focus-specific expected-fault classifier does not describe. Supply selection-specific declarations and terminal checks; do not broadly allow faults. NormalDebug must remain a non-TESTING forged-debug boundary with its exact one selected test, ordinary bootstrap and the same native/ownership gate. Its current flags are `-full_paths -DCBT -DCIBUILDING`: UNIT_TESTS observation remains available through CIBUILDING, but TESTING must remain absent. Do not add TESTING merely to expose a new observer or make the forged-debug test pass.

Pinned Bun at `tools/bootstrap/.cache/bun-v1.3.5-x64/bun.exe` is absent in this pass; do not substitute the user's unrelated global Bun. Fix routing and controls before the authorized pinned bootstrap, then verify exact version output before BUILD commands.

`tools/ci/run_server.sh` uses `set -euo pipefail` and calls DreamDaemon before reading the marker. `tools/build/lib/byond.ts:239` returns Juke.exec; `tools/build/juke/index.js:4427–4433` rejects nonzero exit; `tools/build/build.ts:302` awaits DreamDaemon before its clean-marker check. `BUILD.cmd` adds `--wait-on-error`; a waiting wrapper is not a successful native result. No diagnostic-runner rule can make a genuine BUILD failure a pass. Keep real `BUILD.cmd dm`, `dm -DTESTING`, `test`, and `lint` outcomes separate, with matching compiler warning policy per native segment and complete owned-tree cleanup. Any proposed change to repository CI/build exit semantics is a separate scope/authority decision, not part of this brief.

## Stop criteria and verification performed

Stop before broader work on any unauthenticated baseline, input/module/environment mutation, unowned process, compiler error, moving/unreproduced compiler symptom, missing first rejection stage, unexpected guard/claim generation, ordinary preview fault, incomplete event chain/terminal census, stderr/runtime error, stale marker, nonzero/ambiguous native status, surviving owned child or pinned-tool mismatch. Preserve evidence and report that exact boundary; do not launch a wider matrix or edit another blamed source.

This diagnostic pass made no source, test, map, runner or build edits and launched no compiler, DreamDaemon, bootstrap or BUILD command. It used read-only source/evidence comparisons, SHA256 verification, runtime log/event/profiler analysis, official process/lifecycle documentation, and side-effect-free PowerShell AST/function checks. The runner parses with zero syntax errors. The malformed-status checks reproduce four false accepts; all six Build cases reproduce `No compile case exists for ...`. `git diff --check` returned zero before and after report creation; a separate check of this untracked report found zero trailing-whitespace lines. Current hashes of all three compiler-delta sources, status_display and the runner still match the inspected baseline. A live process census found no dm.exe or DreamDaemon; unrelated DreamMaker asset editing and Storybook processes were left alone. No claim of fresh game/runtime PASS or a proved compiler repair is made.

Only this brief is the intended new file. Its completion is not Task 8 completion.
