# Task 8 cosmic-runes compile boundary: evidence and bounded handoff

Date: 2026-09-14. Status: **DIAGNOSTIC HANDOFF READY; current compiler causality still requires the bounded native comparison below.**

No missing `loc_connections` declaration, missing element include, changed cosmic-runes source, or changed focus-DME contents was found. The only recovered DM-source delta between the accepted focus input and the failed observer input is the observer edit: reversing its two exact patches **in memory** reproduces the previously accepted whole-file SHA256. This makes observer-dependent compiler input sensitivity the leading hypothesis, not a proved internal compiler defect or permission to edit `cosmic_runes.dm`.

The remaining alternatives cannot honestly be separated by a read-only investigation: there is no same-basename, same-runner B/A/B compile in the retained history, nor a full historical environment/input manifest. Luna should perform the bounded comparison, repair the independently defective observer phase timing, and resume G1/G2/G3 only under the conditions below. Do not remove tests or alter production static locals to obtain a compile.

## Scope and recovered evidence

Worktree: `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`; branch `apartments`; HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. This investigation changed only this report. No native compiler/runtime, source/test/runner edit, worktree creation, parent-checkout operation, process termination, Task 9 implementation, commit, push, merge, reset, or discard occurred. No local `AGENTS.md` was found by the hidden-inclusive scan. Compiler probes were deliberately not run: even the earlier `dm.exe -l` probe created an RSC, so it is not a read-only alternative.

The required Luna addenda, focused-runtime brief, focused-gate diagnosis and orchestration ledger were read first. Removed evidence was then recovered from these exact worker transcripts:

```text
S = C:\Users\Pol\.codex\sessions\2026\09\14\rollout-2026-09-14T12-02-01-01a0a0a7-69ad-7983-bf81-b5f131304176.jsonl
F = C:\Users\Pol\.codex\sessions\2026\09\14\rollout-2026-09-14T13-07-59-01a0a0e3-d0a2-7862-a8a1-744aed61343c.jsonl
```

These are JSONL line numbers, not timestamps or source line numbers:

| Evidence | Exact record |
|---|---|
| Successful runner and focus DME creation | S:201, followed by its runner patches |
| Successful approved compile launch | S:558 |
| Successful complete result JSON, stdout, DMB metadata | S:636 |
| First observer edit | F:241 |
| RED runner and DME creation | F:288, followed by its runner patches |
| Earlier observer-syntax compile result | F:617 |
| Three observer-message syntax corrections | F:630 |
| Cosmic-error compile launch/result | F:660, F:681, F:688 |

Only the recovered patch data was interpreted; transcript code was not executed. Runner/DME text was reconstructed in memory. Both final runner hashes exactly match the durable addenda, and the original successful launch-time runner was recovered separately.

## Exact successful versus failed inputs

| Input/environment boundary | Accepted focus compile | Cosmic-error RED compile |
|---|---|---|
| UTC start / end | 16:18:23.8542298 / 16:20:00.2408884 | 17:29:03.0204514 / 17:30:33.2426568 |
| Native PID / elapsed seconds | 56008 / 96.4028343 | 33688 / 90.245881 |
| Native child exit / timeout | integer 0 / false | integer -1 / false |
| Outer execution | approved outside sandbox; `cmd.exe`; `login=false` | same recorded settings |
| PowerShell | absolute Windows PowerShell path; `-NoProfile -ExecutionPolicy Bypass -File` | same path and switches |
| Native executable | `C:\Program Files (x86)\BYOND\bin\dm.exe` | identical path and SHA256 |
| Version | compiler output `516.1687`; file version `5.0.516.1687` | same compiler output and current file version |
| Native cwd | exact worktree above | exact worktree above |
| Native flags, in order | `-full_paths -DCBT -DCIBUILDING -DTESTING` | identical |
| Native input basename | `task8-focused-gate-focus.dme` | `task8-runtime-correction-red.dme` |
| DME bytes | 369, UTF-8/ASCII, LF, final LF, no BOM | byte-identical recovered contents |
| Test source | accepted baseline A, 617,465 bytes | current observer B, 620,067 bytes |
| DMB | fresh 62,136,618 bytes | absent |
| RSC | 233,897,904 bytes | partial output, same length |
| Diagnostics | 0 errors / 4 accepted warnings | 1 error / 3 configuration warnings |

The exact native argv arrays differ only in their final basename:

```text
["-full_paths","-DCBT","-DCIBUILDING","-DTESTING","task8-focused-gate-focus.dme"]
["-full_paths","-DCBT","-DCIBUILDING","-DTESTING","task8-runtime-correction-red.dme"]
```

Both DME creation patches and S:636's `InputText` reconstruct this exact six-line input:

```dm
#define FORCE_MAP "runtimestation_minimal"
#include "tgstation.dme"
TEST_FOCUS(/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_order)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_preflight_failure)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_post_physical_failures)
```

### Byte-level authentication

All SHA256 values below are whole-file bytes or recovered exact text bytes, not Git-normalized diffs:

```text
focus DME, both names:
  BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F
tgstation.dme, current 633,235 bytes:
  FF209438ED32D022A1F3B7F0ACB69E89D2D7126A208E881C24574EB9D5DDB5C9
anti baseline A, recovered by reversing only F:630 then F:241:
  3AA24BC3D546E1DD4040C955D7DB5F403889C4F22CABDCA7379A07581E9C1BA6
anti observer B, current 620,067 bytes / 9,549 LF / zero CR:
  EEFE8B371E556182393F227E3B0B25AA0CA395EAAA4F057554BEC4688FC4FD77
cosmic_runes.dm, current 7,459 bytes:
  2207378CAEE0C2F44634BADC716462DB3A73FBE8088159C2D3A5BDB9F9A80A7D
connect_loc.dm, current 1,539 bytes:
  3575B45B337FB07A2437BFA286E2EEFB8439516FDF55E246F6ECD860D487D8F5
ants.dm, current 3,237 bytes:
  C2822E8B300A2193E06F23F2033A68A3D6C01DDF32A4807D233752432BF4748B
secure, current 125,344 bytes:
  A1C662C659FB89F9AC450A2F0E7D6D2123BAFDD0E851F081246517096A11A93B
clear, current 28,119 bytes:
  B73191F9C16958E4319072B3C970D08DAC487F5AB0E875EE79FD2726BB501D48
dm.exe, current 46,080 bytes:
  8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0
successful runner AT COMPILE LAUNCH, recovered 34,126 bytes:
  35FCD2D19268975B757F8C1B7E8D50C84D5D88D8253B96645256CF12C0A93CCC
successful runner FINAL, recovered 34,114 bytes:
  D793999D28DB2A46C4F30FB586C166632F6F3D98F6BF8395A6321A024018A36A
failed runner, recovered 15,915 bytes:
  6998B9743E42664556DE686C64CD1DEB165681E08D6FD543F5777F08A5D8788B
successful stdout, recovered 1,075 bytes including CRLF:
  663EF4D08BDA4EF7E207A4C2ADEB921578934E37FF475F2A38A994658F20FA1A
failed stdout, recovered 986 bytes including CRLF:
  8B81371BC49F54CC475A4723A4011B517111CAE5F05173E64EB3B8582AEC1A1D
```

The recovered stdout hashes match both addenda exactly. The PowerShell `#< CLIXML` / `Preparing modules for first use` tail in F:688 belongs to the later evidence-print shell, not the native compiler stderr. Native stderr was empty. `loading interface/skin.dmf` is present in both complete stdout streams; its omission from the normalized report excerpt is not a missing include. The successful compiler additionally reached `loading _maps/map_files/generic/CentCom.dmm` and DMB saving. Do not infer a map-composition change from progress lines that the failed compilation never reached.

The actual successful compile used the `35FCD...` runner. Its later final `D793...` hash includes post-compile/runtime wrapper edits; it is not the historical compile-launch hash. Both recovered runners use hidden `Start-Process`, the same explicit working directory, proper string-array flags, redirected streams, and immediate handle retention. Neither changes process environment variables or uses `-UseNewEnvironment`. No compiler cache option or source-rewriting step appears in either compile path.

The failed runner reports `compile_captured` and wrapper exit 0 even for native errors; its native exit -1 is real on this **non-timeout** path. Separately, that runner hardcodes -1 on timeout and hardcodes its version label. Those are evidence weaknesses, not the cause of this native source diagnostic. Reuse the proven successful runner's process/exit handling for the comparison; do not use wrapper status or a synthetic timeout value as child status.

### Additional historical compile omitted from the latest addendum

Before the cosmic failure, F:617 records PID **8580**, 17:25:22.3083456Z to 17:27:12.2930696Z, elapsed 109.996736 seconds, native exit -1, no timeout, no DMB, and **10 errors / 3 warnings**. These were observer-only `\": undefined var` diagnostics at anti:3442,3471,3507. F:241 had inserted escaped quotation marks inside the interpolated `observed_phases.Join(...)` expressions; F:630 replaced those three expressions with local strings. The same 369-byte DME and runner were used.

This is a separate failed observer variant, not a same-source retry and not a successful cosmic-runes control. A compiler can stop at a different validation stage when malformed observer expressions are present. The latest addendum's description of the cosmic error as the first genuine compiler boundary is incomplete; append this chronology without rewriting the previous outcome.

## Source/API and include-order trace

At `cosmic_runes.dm:67-79`, the complete relevant scope is:

```dm
/obj/effect/cosmic_rune/Initialize(mapload)
    // preceding initialization statements omitted here only
    var/static/list/loc_connections = list(
        COMSIG_ATOM_ENTERED = PROC_REF(on_entered),
        COMSIG_ATOM_EXITED = PROC_REF(on_exited)
    )
    AddElement(/datum/element/connect_loc, loc_connections)
```

The actual file uses consistent tabs; the static declaration at line 73 and reference at line 77 are in the same unconditional proc body. There is no byte/indentation change or conditional around either. The local list is not an object field that should be added to `/obj` or `/datum/element/connect_loc`.

`tgstation.dme` orders the relevant definitions as follows:

| DME line | Included definition |
|---:|---|
| 22 | `code/__byond_version_compat.dm`:25 defines `PROC_REF(X)` as `nameof(.proc/##X)` |
| 23 | `_compile_options.dm`:159-160 makes CIBUILDING enable UNIT_TESTS |
| 317 | `code/__DEFINES/dcs/helpers.dm`:14 defines `AddElement(arguments...)` |
| 410 | `signals_atom_main.dm`:63,72 defines entered/exited signal strings |
| 1782 | `_element.dm`:58 declares `/datum/proc/_AddElement(list/arguments)` |
| 1830 | `connect_loc.dm` declares the element and `Attach(atom/movable/listener, list/connections)` |
| 3794 | `cosmic_runes.dm`, including its `on_entered` / `on_exited` proc declarations |
| 7019 | `_unit_tests.dm`; its line 385 includes anti inside the UNIT_TESTS branch |
| 8373 onward | existing apartment implementation definitions |

The macro expansion at line 77 is `_AddElement(list(/datum/element/connect_loc, loc_connections))`. `_AddElement` obtains the bespoke element through `SSdcs.GetElement(arguments)` (`dcs.dm:35`), replaces its first argument with the listener and calls `Attach(arglist(arguments))`. `connect_loc.Attach` stores the supplied connection list, subscribes to listener movement and registers the callbacks on its current loc. Its move callback unregisters the old loc and registers the new loc. Cosmic `on_entered`/`on_exited` manage the living mob's attack-hand subscription.

This is the existing static connection-list API, not a missing `loc_connections` member or an apartment movement callback failure. The compiler error happens while resolving the proc-local reference, before any of this runtime call chain executes. Changing list lifetime, adding a type member, replacing `PROC_REF`, removing the element, renaming production locals, or removing `static` would alter unrelated source without a diagnosed defect.

Searches found no macro definition/undefinition of `loc_connections`, no second cosmic `Initialize`, and no observer modification to the relevant macros, type declarations or includes. The six new observer vars are instance vars on the transaction fixture, not globals/static locals. `TEST_FOCUS` only sets flags on four test types after the full repository include; it does not omit nonfocused test definitions. The observer has no unbalanced new preprocessor directive. Its inherited APARTMENT_JSON_TEST_MAX_BYTES define/undef and TESTING branches are unchanged.

`git hash-object --no-filters` exactly equals `HEAD:path` for cosmic, connect_loc and tgstation.dme:

```text
cosmic: 6d85604411f6b68220b818115f6ae2041d754c46
element: 2e34d1d37b9ab8fe59175b150def698711c02ce8
DME: 630ada861cafb463d06179418afd0b8e18175e08
```

Thus even line-ending-normalized Git comparison is not hiding a byte change in those three files. Cosmic's last file commit is `e0e5ca9f905c2925c770464a90c773eb4fa5754b` (2025-10-16).

## Inherited state, caches, and remaining uncertainty

Current timestamps are consistent with the recovered history: cosmic and connect_loc were last written on September 8; tgstation.dme on September 8 at 14:57:31.5724607Z; secure and clear at September 14 15:28:57Z, before both compiles. An explicitly UTC comparison of every `.dm/.dme/.dmm` file under code, modular_nova and _maps found only anti modified after the successful compile began. Anti's mtime is 17:28:20.6177903Z, matching F:630. Timestamps support attribution but are not a complete historical content manifest.

The successful and failed basenames had no DMB/RSC/target lock before their respective compiles. Their artifacts were removed only after completion. `tgstation.rsc.lk` still exists, zero bytes, mtime **13:48:36.5383548Z**, before the successful compile. It is a different basename and survived the accepted compile too; its presence is not a demonstrated cause. Preserve it. No target DMB/RSC remains, and neither runner names a compiler cache. Different RSC hashes with equal length establish different output bytes, not stale source: they were newly generated outputs, and both raw RSCs are gone. Do not diagnose a cache defect from those hashes alone.

Current process inspection found no `dm.exe` belonging to this task. A user DreamMaker GUI and an unrelated regression DreamDaemon were present; neither was touched. The latter started after both historical compiles. No historical module-load/file-I/O trace exists, so the investigation cannot prove all historical locks or DLL-loading details from a current process list.

The current installed compiler modules are version 5.0.516.1687, last written 2026-08-13T21:23:38Z:

```text
byondcore.dll 4FF6F320D0C63F006F9330CF2A8DDF855EE46C2D5952AAE2A0E38E2DA9AE1AA4
byondext.dll  99B64BD00D97A21CD3BC5252C52A49B991BF6292ABED16802BF035654F771912
byondwin.dll  975A1D54EBDE8015ECCAD3AB0DB589BA0C3F79304F74C0300E923D3213D12C91
```

The configured BYOND userpath remains `C:\Users\Pol\Documents\BYOND\`. Both historical runs used approved execution and reached source compilation; neither exhibited the former sandbox/profile picker. Historical complete child environments and loaded-module hashes were not recorded. Their equality is therefore unproved even though the explicit launch settings match. No registry, profile, environment, cache or DLL change is indicated.

There is relevant local compiler evidence: `2026-09-08-apartment-astra-pass-4.md:86-104` records two identical-source failures for unchanged plasticflaps `loc_connections`, a successful compile after excluding newly added fixture definitions, and a later successful compile with those definitions restored after removal of their new global registry. No plasticflap change was made. Lines 263-266 record the same symptom later in unchanged smoke code, without a resolved internal cause. This demonstrates that a similar diagnostic has been sensitive to unrelated included fixture definitions in this checkout. It does **not** establish the current trigger, a particular symbol collision, a 64K limit, or compiler nondeterminism.

The official [516 release notes](https://www.byond.com/docs/notes/516.html) document other static/scope resolution fixes, including 1685/1686 changes involving `::`, but neither this source nor the observer uses that operator at the failing site. No directly matching vendor explanation was found. Do not label those release notes as the fix for this case or change compiler versions speculatively.

| Candidate | Current disposition |
|---|---|
| Changed root DME composition/order | Excluded for the recovered wrapper bytes and current byte-identical root DME; basename still differed historically |
| Missing local/type/include/signal macro | No such defect found; declaration and API are intact |
| Unrelated inherited source overwritten by observer wave | Exact anti inverse restores the accepted hash; production hashes match; timestamp evidence supports no other recent DM-source delta |
| Observer-dependent compiler input sensitivity | Leading hypothesis; requires B/A/B below |
| Compiler nondeterminism / basename / unrecorded environment | Not separated by existing history |
| Stale target artifact / old root lock | No supporting evidence; do not delete inherited outputs/lock |
| True cosmic source defect under normal repository compilation | Not established; current normal native build was not run |

## Smallest exact Luna handoff

### 1. Preserve inputs and reuse the proved process runner

Snapshot branch/HEAD/status and the source hashes above before mutation. Preserve all existing source, Task 9 files, reports and `tgstation.rsc.lk`. Create only task-owned runner/DME/evidence paths through apply_patch and normal bounded runner output. Keep source and evidence out of game-managed tmp.

Recover the successful final runner from S's creation/update patches and require the `D793...` hash before adapting it. Keep its retained-handle ownership, bounded wait, real child exit and completed-stream handling. The only necessary comparison adaptation is mapping its Focus input to **`task8-runtime-correction-red.dme`**; keep this basename for every comparison run. Controls remain 0, 7 and timeout with real retained child statuses, final stdout/stderr markers and no owned survivors. Read compiler version from the binary/output, not a constant. Require the same runner bytes for all B/A/B launches.

Use the exact six-line LF DME above, require 369 bytes and `BF9B...`, and do not modify tgstation.dme, included test inventory, focus order, definitions or map policy. Archive each completed comparison's raw stdout/stderr, result, source/environment manifest and DME before clearing only its authenticated task-owned outputs for the next run. Keep separate evidence labels B1, A, B2 and R; preserve their results rather than overwriting the one compile directory. A generated baseline A DMB must never be used as the instrumented RED executable.

Record before/after hashes of all included code/DME/DMF/DMM inputs, dm.exe and loaded BYOND module files. Record the explicit environment allowlist needed for launch (profile/temp/system paths and architecture), and compare an in-memory digest of the inherited environment without logging secrets. Record exact argv/cwd and observed native command line. Treat concurrent input changes as an invalid comparison, not compiler nondeterminism. Do not kill an unrelated compiler to obtain isolation.

### 2. Bounded B/A/B comparison, with no production change

Run at most the following three comparison compiles, each bounded to 900 seconds and with independently fresh target outputs:

| Run | Exact anti contents | Required decision |
|---|---|---|
| B1 | current `EEFE...` | Reproduce the exact cosmic error with the fixed comparison runner/basename; a pass follows the recovered-input branch below; a different failure stops |
| A | reverse only F:630 then F:241; require `3AA24...` | Require accepted compile; if it fails, restore B exactly and stop: observer causality is not proved |
| B2 | restore the exact saved B bytes; require `EEFE...` | Require the same cosmic error; any pass or different failure stops deterministic observer attribution |

Only the exact expected cosmic failure is permitted during B1/B2. Any additional compiler error, warning outside the established allowance, unknown child exit, timeout, missing ownership/stream evidence or changed non-observer input stops this comparison. Do not continue guessing at another variable name, include order, global count, or warning suppression.

If B1 passes, do not remove the observer merely to seek a failure. Repeat B once with identical recorded source/runner/argv/environment and fresh target outputs. Two passes classify the historical error as **not reproduced under the controlled launcher; original cause unresolved**. Skip A/B2 and proceed only to the independently justified observer timing refinement and its compile/RED below. A pass/fail result with unchanged recorded inputs establishes observed variability, not its internal cause; stop with both outcomes. This alternate branch uses at most two comparison compiles and preserves the bound. No historical environment/basename/runner cause may be declared solely because current compiles pass.

The successful runner's command shape stays:

```text
shell=C:\Windows\System32\cmd.exe
login=false
sandbox_permissions=require_escalated
cwd=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-focused-gate-run.ps1 -Mode Controls
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-focused-gate-run.ps1 -Mode Compile -Case Focus -TimeoutSeconds 900
```

With the single Focus mapping adaptation, every comparison native invocation must be:

```text
"C:\Program Files (x86)\BYOND\bin\dm.exe" -full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-red.dme
```

The two exact source patches can be read without creating a script or editing source. This command prints their original patch text in inverse-application order; it does not apply them:

```powershell
$taskTranscript = 'C:\Users\Pol\.codex\sessions\2026\09\14\rollout-2026-09-14T13-07-59-01a0a0e3-d0a2-7862-a8a1-744aed61343c.jsonl'
$taskRecords = Get-Content -LiteralPath $taskTranscript
foreach ($taskLine in 630, 241) {
    $taskCode = ($taskRecords[$taskLine - 1] | ConvertFrom-Json).payload.input
    $taskMatch = [regex]::Match($taskCode, '^const patch = ("(?:\\.|[^"\\])*")')
    if (-not $taskMatch.Success) { throw 'Expected observer patch record is missing.' }
    $taskMatch.Groups[1].Value | ConvertFrom-Json
}
```

Generate/apply the two inverse patches using apply_patch with exact context, then check the complete A hash before launch. Restore B by replaying F:241 then F:630, also using apply_patch; check the complete B hash. Do not use `git checkout`, restore from HEAD, bulk replacement, or reset: HEAD does not contain the accepted inherited Task 8 source. Reversal was already verified in memory here and changes only the 2,602-byte observer delta. Keep a task-owned authenticated byte backup for recovery, but never overwrite a file whose current hash differs from the expected comparison state.

If B1/B2 fail identically and A passes with otherwise equal recorded inputs/environment, classify **observer-dependent compiler input sensitivity reproduced**. This establishes the selected input interaction, not the compiler's internal hash table/optimizer mechanism. The three comparison compiles alone do not provide a runtime RED or justify G1/G2/G3.

### 3. Refine only the observer, then require one instrumented RED

There is one independently proven observer defect at current anti:3442-3443: `observed_phase_text` is captured **before** `transaction.execute()`. It must be captured after the operation so the order diagnostic describes the actual failed transaction. Keep the current result observers and real parent calls. Use this exact ordering, preserving the existing assertion message:

```dm
var/transaction_completed = transaction.execute()
var/observed_phase_text = transaction.observed_phases.Join(",")
TEST_ASSERT(transaction_completed, "A stable [container.type] transaction must complete. ejection=[transaction.observed_ejection_result]; checkpoint=[transaction.observed_checkpoint_result]; escrow=[transaction.observed_escrow_install_result]; checkpoint_reason=[state.checkpoint_failure_reason]; failure=[transaction.failure_reason]; phases=[observed_phase_text]; area_reservation=[transaction.observed_area_reservation_matches]; area_owning_slot=[transaction.observed_area_owning_slot_matches]; exterior=[transaction.observed_exterior_turf]")
```

Retain the surrounding three-tab indentation. Only the order case needs this timing repair; preflight and post-physical already capture phases after execute. Never restore the escaped nested-quote expressions from F:241. No new global registry/static fixture state, dynamic vars reflection, broad include exclusion or producer changes are indicated. The exterior observer currently calls only the bounded neighboring-turf resolver; the production parent performs its existing fallback. The observer does not add area/template linkage or manufacture success.

After B/A/B identifies the observer interaction, or the recovered-input branch proves two current B passes, allow **one** compile of this justified observer refinement R under the same runner/DME/basename. Record its exact patch and hash. It is not a promised compiler repair. If R still fails, or fails elsewhere, leave that narrow observer correction uncommitted, record its exact state and stop with evidence; do not edit cosmic or begin another observer-symbol search. If R compiles under the established gate, run that freshly hashed R DMB once as the pending four-case instrumented RED, with the previously specified 1800-second runtime bound and unique archived runtime label.

Required compile acceptance remains integer child exit 0, zero errors, fresh nonempty DMB, complete streams and exactly the three configuration warnings plus zero or one exact hash-conditioned ants warning from the focused-gate diagnosis. A success summary alone does not satisfy this gate. Do not reuse A's DMB or count its compile as R.

The RED must record the real ejection/checkpoint/escrow results, first failure reason, phases and legacy area/exterior relationships. G1 resumes only when those observations confirm the predicted legacy ejection precondition: ejection fails first, checkpoint/escrow remain uncalled, and the exact unbound area/exterior context supports that attribution. If it instead reaches a different guard/checkpoint/retention/install failure, or produces another cleanup/production defect beyond the expected known set, stop with the new seam. The earlier uninstrumented runtime and this static diagnosis do not replace those observations.

### 4. Resume the existing three-group batch and ordered gates only on confirmation

After the required RED confirms G1, apply only the previously authorized batch in `2026-09-14-apartment-task8-focused-runtime-failures.md`: valid legacy fixture linkage (G1), `move_plans += list(frozen_plan)` (G2), and filtering both wall-torch loops (G3), including only its named existing fixture refinements. Preserve real checkpoint/escrow/movement/cleanup and the frozen 289-case inventory.

Then follow that brief's exact order: corrected four-case compile/runtime with 4 PASS and clean ordinary teardown; frozen 289 unique terminal results; separate normal forged-debug rejection; pinned bootstrap; the four literal BUILD gates. A new source/runtime/cleanup/build failure is the next stop boundary. No cosmic production correction, compiler upgrade, include pruning, altered warning/GC policy, additional correction loop or Task 9 work is authorized by this diagnosis.

At any stop report selected/terminal/PASS/FAIL/unreached accurately, archive raw evidence and restore/preserve the expected observer source state. Existing accounting remains four selected / zero terminal / four unreached for the failed instrumented compile; all G1/G2/G3 changes and downstream gates remain pending. Run the required raw-delete unit/static checks and diff/focus cleanup checks at Luna handoff according to the existing brief. Task 8 remains incomplete and non-deployable.

## Verification of this diagnostic

Read-only verification recovered and matched both DME hashes, both final runner hashes, the successful launch-time runner hash, both full stdout hashes and the exact observer inverse/baseline hash. Current cosmic/element/DME raw Git blobs equal HEAD. Source timestamps, include/API/macros, current compiler modules, target artifacts/lock and process ownership evidence were inspected. `git diff --check` passed before and after report creation. The source-diff digest stayed `0BA4E5A01A7DB10ACEFC87FB1EB513211129E8F856D37955E3099F820B1F6495`, and the status delta was this report only. The report was reread and checked for trailing whitespace/balanced fences. No compile, runtime, raw-delete suite or build was rerun; this report does not claim recovered compilation or proved compiler internals. Systematic-debugging guided the causal boundary; verification-before-completion limits completion to the authenticated diagnostic handoff.
