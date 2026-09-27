# Apartment Task 8: Luna implementation and verification report

Date: 2026-09-14  
Worktree: `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`  
Branch: `apartments`  
HEAD at handoff: `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`

## Status and boundary

The Astra fixed batch is implemented in the inherited dirty worktree, subject to
the source/runtime residuals below. Luna did not commit, push, merge, reset,
discard, create a worktree, touch the parent checkout, or enter Task 9. The
pre-existing dirty tree, including the untracked Task 9 construction fixture,
was preserved.

The binding anti-grief specification, the Task 8 orchestration plan, and the
Astra audit brief were read completely before editing. This report records the
ordered implementation and the verification actually reached. It does not
turn the earlier partial matrix into current evidence and does not claim Task 8
completion.

## Frozen manifest

The audit Appendix A was mechanically compared with the source declarations
using the existing task-local inventory script. The result was:

```text
source_declarations=731
audit_manifest=289
audit_unique=289
source_not_in_audit=442
audit_not_in_source=0
normal_debug_present=True
```

`source_declarations` includes declarations outside the frozen concrete TESTING
selection. The acceptance selection is exactly the 289 unique Appendix A
paths, with no additions and no missing paths. The inactive/normal-build debug
case is separate and is not part of that TESTING count. Existing test bodies and
subscenarios were refined in place; no concrete case type was added, and no
Task 9 construction, migration, journal, envelope, or deployment work was
performed.

The intended complete run selection was the exact 289 paths under
`FORCE_MAP "runtimestation_minimal"`, with ordinary initialization, preview,
cleanup, and reference tracking. It was not permitted to fall back to an
abstract parent or a partial prefix.

## Ordered implementation

### Fixture refinements before the production repair

The existing Task 8 test paths were retained. In
`code/modules/unit_tests/~nova/apartment_anti_grief.dm`:

- transaction-order, preflight-failure, and post-physical-failure scenarios
  now use a real live escrow slot and production save state rather than a
  synthetic state that could fail before the intended seam;
- the nested-living debug scenario uses a bounded live reservation and distinct
  safe return destinations for the owner, wrong-slot, and guest branches;
- the helper retains the first prepare failure for attribution without making
  the fixture pass by suppressing a production violation.

In `code/modules/unit_tests/~nova/apartment_task8_cleanup.dm`, the three raw
arrival/registration guard subscenarios now record a distinct bounded safe
destination with `SSapartments.remember_return_location()`. This makes the
raw-loc injection exercise the configured production evacuation path while
preserving its security-negative purpose. No cases were added.

### R1: exact nested-living evacuation abort

The module-owned repair is in:

- `modular_nova/modules/condo_apartments/code/apartment_secure_reservation.dm`
- `modular_nova/modules/condo_apartments/code/apartment_container_cap.dm`
- `modular_nova/modules/condo_apartments/code/apartment_autosave.dm`
- `modular_nova/modules/condo_apartments/code/apartment_subsystem.dm`
- `modular_nova/modules/condo_apartments/code/district_subsystem.dm`

The decision followed the audit's ownership boundary: rollback needs a
batch-owned capability recognized by every applicable destination listener,
not a generic `forceMove` flag, a phase-wide `EVACUATING` exception, a living
barrier removal, or a qdel/movement/turf authority change.

`/datum/apartment_evacuation_abort_operation` freezes the exact batch, moving
root, original source/destination graphs, root descendant graph, retained
escrow/lease/transaction identities, applicable barriers (including an
overlapping district union), one nonce, and expected signal participants. It
is synchronous and active only for one exact rollback operation. Source
authorization is consumed before callbacks. Destination preflight, final
preflight, post-arrival, and nested-arrival listeners validate the same root,
old source, exact destination, movement kind, graph, participant, and stage;
multiple listeners may observe one receipt without consuming one another's
stage. Duplicate, recursive, second-root, extra-living, wrong-destination,
stale, and expired uses fail closed. Completion requires every registered
stage and exact graph restoration; all temporary fields and the subsystem
reference clear on both success and failure before a yield.

Ordinary living-root rollback enters this operation before `forceMove`. A
retained persistent root composes the operation with its existing source-side
unload lease instead of replacing that lease. `district_subsystem.dm` passes
the district union barrier into the evacuation rollback, so the operation
covers overlapping protection without relaxing either barrier in ordinary
movement.

The operation's escrow verifier accepts an already-recorded lease violation
only for this exact abort recovery (`allow_recorded_violation = TRUE`). The
forward evacuation path remains fail-closed, and the abort path never clears or
rewrites unrelated violation evidence. This is required when an ancestor
callback has already recorded a distinct participant's violation before the
earlier ordinary living root is restored.

The destination hooks in `apartment_container_cap.dm` and
`apartment_autosave.dm` call the operation's exact pre/post/nested admission
helpers before their ordinary active-phase/living rejection logic. A null-source
initialization event is not accepted by the operation and remains subject to
the normal deny/eject path. `apartment_subsystem.dm` holds the single
in-flight operation; it is not a global phase bypass.

### Existing fixed-batch files retained

The audit-owned batch also includes the inherited edits in:

- `modular_nova/modules/condo_apartments/code/apartment_turf_clear.dm`
- `modular_nova/modules/condo_apartments/code/apartment_reservation_pool.dm`
- `modular_nova/modules/condo_apartments/code/apartment_save_load.dm`
- `code/modules/unit_tests/~nova/apartment_task8_physical.dm`
- `code/modules/unit_tests/~nova/apartment_task8_pool.dm`

Those changes were already present in the inherited dirty tree and were
preserved while the R1 operation and the two fixture families above were
refined. The broader inherited perimeter, signal, qdel, and test edits were
also left untouched; their exact current state remains reviewable in the
worktree diff.

## Verification

### Static and selection checks

The following bounded check was run from the target worktree:

```text
C:\PROGRA~2\BYOND\bin\dm.exe -h
```

Result: exit 0; `DM compiler version 516.1687` and CLI help were printed. This
only verified that the requested compiler executable responds.

The task-local manifest inventory reported the exact values shown above:
289 Appendix A entries, 289 unique, `audit_not_in_source=0`. The focused DME
contained exactly these four pre-fix RED selections and used the required map:

```text
/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary
/datum/unit_test/apartment_unload_transaction_order
/datum/unit_test/apartment_unload_transaction_preflight_failure
/datum/unit_test/apartment_unload_transaction_post_physical_failures
```

`git diff --check` completed with exit 0 and no output after the task-owned
source normalization. No final normal/TESTING build, final raw-delete/static
audit, or unrelated build was run; those are deferred to the orchestrator as
required.

### Focused RED attribution

The required small RED attempt was made before relying on the R1 production
repair. The bounded task wrapper was:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-luna-compile.ps1
```

It launches the absolute compiler
`C:\Program Files (x86)\BYOND\bin\dm.exe` with
`-DCBT -DCIBUILDING -DTESTING` against the focused DME, from the target
worktree, with task-local stdout/stderr capture. Direct minimal probes were
also bounded:

```text
C:\PROGRA~2\BYOND\bin\dm.exe -full_paths C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\data\task8-luna-mini.dme
C:\PROGRA~2\BYOND\bin\dm.exe -verbose data\task8-luna-mini.dme
C:\PROGRA~2\BYOND\bin\dm.exe -verbose task8-luna-mini.dme
```

The first two direct probes were bounded at 30 seconds and the final probe at
10 seconds. Every attempt opened BYOND's `Browse for Folder` window, produced
no compiler stdout/stderr and no DMB, and did not reach a RED test result. The
same behavior occurred for the task wrapper attempts. This is a compiler/GUI
infrastructure blocker, not evidence about an apartment assertion. No RED
pass/fail was inferred from a launcher exit code.

### Focused GREEN

Focused GREEN was not reachable. The compiler blocker occurred before any DME
could produce a runtime, so no post-repair apartment test result is claimed.
The R1 implementation was inspected statically against the audited movement
and signal call chain, but that inspection is not a substitute for the
required native GREEN run.

### Complete frozen matrix

Selection: exactly 289 Appendix A concrete TESTING paths, map
`runtimestation_minimal`, ordinary initialization/preview/reference tracking,
and ordinary cleanup. Execution: 0/289. Results: no PASS/FAIL terminal set;
289 unreached because DreamMaker stalled at the GUI folder-picker stage before
producing a runtime. There was no matrix stall inside a test, no partial-prefix
success, and no reference-tracking or GC bypass.

The historical `67 PASS / 5 FAIL / 217 unreached` run belongs to the audit's
recovery evidence and is intentionally not reported as this matrix's result.

### Process attribution and cleanup of the stall

The task wrappers recorded the absolute compiler path, target worktree,
focused DME, wrapper labels, and task-local logs. `Get-Process` checks
observed the following task-owned `dm.exe` instances in the folder-picker
state and they were stopped only after revalidating the exact executable/title
and task command:

```text
34908, 45340, 40480, 42648, 61972, 55412
```

The latest exact probe was PID 55412, started at approximately 2026-09-14
06:38:53, with executable `C:\PROGRA~2\BYOND\bin\dm.exe` and main-window
title `Browse for Folder`; it was stopped after the 10-second bound. The
earlier wrapper attempts were likewise stopped at their declared bounds. A
Win32 process ancestry query was attempted, but
`Get-CimInstance Win32_Process` returned `Access denied` in this sandbox, so
parent ancestry could not be supplied. The exact executable, PID, start/title,
wrapper label, and worktree evidence were retained instead; no unrelated
process was stopped.

The final process check at approximately 06:40:32 showed no remaining task
`dm.exe`. Unrelated DreamMaker PID 40124 and unrelated DreamDaemon PID 58284
(started approximately 06:39:30) were observed and deliberately left running.

## Temporary artifact cleanup

The compiler probes' task-owned files and directories were retained until this
report recorded their evidence. Before removal, each exact target was checked
for absolute containment below the target worktree, non-reparse status, and
absence from tracked files. The removable set was limited to:

```text
task8-luna-red.dme
data\task8-luna-red.dme
data\task8-luna-mini.dme
data\task8-luna-compile.ps1
data\task8-luna-dm-compile-one.ps1
data\task8-luna-dm-help.ps1
data\task8-luna-dm-version.ps1
data\task8-luna-lines.ps1
data\task8-luna-process-check.ps1
data\task8-luna-stop-compile.ps1
data\task8-luna-red-compile
data\task8-luna-one
data\task8-luna-version
data\task8-luna-help
```

Only these transient compiler/probe artifacts were removed; the report,
source, audit/orchestration documents, user artifacts, and unrelated `data`
entries were not removed. The transient logs/binaries were not recoverable
after cleanup, but their concise process/compiler evidence is preserved above.

The exact cleanup command completed with exit 0:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-luna-cleanup.ps1
worktree=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
validated_targets=14
removed=14
```

The cleanup script itself was then removed with the same task-owned
containment discipline. A post-cleanup targeted listing found no
`task8-luna-red` probe artifact; the inherited Task 9 path and the durable
report remained.

## Exact residuals

1. DreamMaker 516.1687 could not compile even the minimal DME in this
   environment: it opened `Browse for Folder`, emitted no output/DMB, and was
   stopped at bounded, process-attributed checks.
2. Therefore the required fresh R1 RED, focused GREEN, and complete 289-case
   native matrix remain unreached. No runtime behavior, GC/reference-tracking
   result, preview result, or final cleanup result is claimed here.
3. The final normal/TESTING builds and final raw-delete/static checks remain
   explicitly deferred to the orchestrator.
4. The inherited dirty tree contains unrelated/pre-existing Task 9 files;
   they were preserved and no Task 9 work was performed.

`git diff --check` was clean both before and after cleanup (post-cleanup exit 0,
no output). The post-cleanup status still shows the durable report and
inherited Task 9 path, while no `task8-luna` probe files remain.

## Corrective-wave addendum (authoritative)

This is the final consolidated corrective wave requested by the Astra review.
It supersedes conflicting earlier wording in this report, including the former
dm.exe -h exit-0 statement, the former claim that the focus DME had been
validated, and the former statement that final raw-delete/build checks were
deferred. Native Task 8 acceptance remains incomplete: the bounded compiler
and repository build infrastructure did not produce a DMB.

### Implementation and decisions

Corrective source/test paths edited or refined in this wave were:

modular_nova/modules/condo_apartments/code/apartment_secure_reservation.dm
modular_nova/modules/condo_apartments/code/apartment_autosave.dm
modular_nova/modules/condo_apartments/code/apartment_container_cap.dm
modular_nova/modules/condo_apartments/code/apartment_reservation_pool.dm
modular_nova/modules/condo_apartments/code/apartment_save_load.dm
modular_nova/modules/condo_apartments/code/apartment_subsystem.dm
modular_nova/modules/condo_apartments/code/apartment_turf_clear.dm
modular_nova/modules/condo_apartments/code/district_subsystem.dm
modular_nova/modules/condos/condo_preview.dm
modular_nova/modules/condos/condo_subsystem.dm
code/modules/unit_tests/turf_empty_guard.dm
code/modules/unit_tests/~nova/apartment_anti_grief.dm
code/modules/unit_tests/~nova/apartment_task8_cleanup.dm
code/modules/unit_tests/~nova/apartment_task8_physical.dm

The inherited dirty-tree changes in signal/core, mapping, save, security,
real-estate, documentation, and pool-test files were preserved; no unrelated
core authority was widened and no Task 9 source was entered.

- C1 is implemented as a batch-bound, non-yielding receipt. The batch is
  created before the first move and carries copied move plans, source-entry
  identity, original living identities/root graphs, exact escrow and explicit
  barrier lists, a nonce, start/expiry state, and expected ordered stages.
  Source admission is one-shot. Per-overlap pre-initial and pre-final stages,
  one primary post-arrival stage, and the actual immediate nested abstract
  arrival are CAS-checked against the same batch, root, plan, graph,
  participants, authority, phase, and subsystem edge; all state clears on
  every success/failure exit.
- I1's malformed DM indentation was restored: per-escrow verification is
  nested under its loop-level conditional, and the final whole-batch escrow
  check is outside the moved-plan loop with a real conditional body.
- I2's escrow and barrier arguments are separate named inputs. Retained-root
  recovery accepts only the authenticated, recorded source-location deviation
  before the restore and requires full canonical graph/escrow verification
  afterward. Ordinary verification remains strict.
- I3's event table follows the actual doMove()/Moved() path: every
  prospective overlap receives both preflight observations, the primary
  destination receives the post-arrival observation, and the atom's actual
  immediate location receives the single nested abstract-arrival observation.
  Only barriers explicitly owned by the active batch are admitted, including
  release, failed-load, and district-union callers. Unrelated barriers and a
  generic EVACUATING/force-move path convey no authority.
- I4 restores real legacy reservation and district-slot coverage for ordering
  and physical-failure fixtures, opts them into real production save state,
  marks dirty state where writes are measured, restores the legacy/district
  and loaded-sale/slot-reentry canonical success baselines, and keeps all
  concrete paths within the frozen set.
- I5 registers fixture owners, transactions, custom subsystem state, witnesses,
  and cleanup datums immediately and tears them down from Destroy()
  independently of assertion returns. Safe return destinations are distinct
  where required, non-doomed, and checked through the production safety
  predicate before use.
- I6 implements the bounded R2/R4 work: dimensions-first preview refusal with
  a scalar diagnostic; mapped wall-torch preparation that clears only the
  lazy/owned child state before disposal; owner-local reflection watched-atom,
  sprite, range, and callback retirement; and exact shared-particle pool
  owner/key decrement with zero-user registry cleanup. Shared holders are not
  put in the exclusive auxiliary list. The reflection fixture now exercises a
  real adjacent neighbor/sprite and same-key external shared-pool ownership,
  including positive external-user and last-user cleanup.
- Placement/save symmetry, immutable structural perimeter, approved finish
  editability, owner-exit/unload saving, and TESTING-only manual deload remain
  intact. No generic qdel, movement, turf, EVACUATING, or player-authority
  hook was widened.

The manifest remains exactly the audit Appendix A's 289 unique concrete
TESTING paths: audit_unique=289, audit_not_in_source=0, with no concrete path
added or removed. The normal forged-debug case is separate and is not a
290th TESTING case.

### RED/GREEN, CLI, and complete matrix

The review's root-local diagnostic was run first with this exact command and
input:

cwd=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
compiler=C:\Program Files (x86)\BYOND\bin\dm.exe
argv=-l -DCBT -DCIBUILDING -DTESTING tgstation.dme
input_length=633235
input_sha256=FF209438ED32D022A1F3B7F0ACB69E89D2D7126A208E881C24574EB9D5DDB5C9

The 30-second diagnostic timed out with empty stdout/stderr and no DMB. PID
29692 was revalidated as the exact compiler (C:\Program Files (x86)\BYOND\bin\dm.exe),
with start 2026-09-14T07:08:53.6546221-04:00 and blank title, then stopped
exactly. Win32 ancestry returned Access denied; no unverified process was
terminated. dm.exe -h printed version 516.1687/help but exited 1; that is
only a CLI-response check and not compile evidence.

The root-local focus DME was present beside tgstation.dme, with
FORCE_MAP runtimestation_minimal, length 148, and SHA256
6E6C3E864224932F2847CB676EBCBCA5F88B7BC735B14A03421ED2CE0BE5D327.
The small RED-attribution and subsequent exact GREEN-attribution compiler
attempts were bounded before interpreting any test result. Representative
process evidence is:

RED attribution: task8-corrective-focus-current-compile, PID 39412, 180s bound,
  no compiler output/DMB, exact compiler revalidated and stopped.
RED attribution: task8-corrective-focus-final, PID 10824, 120s bound,
  argv=-full_paths,-DCBT,-DCIBUILDING,-DTESTING task8-corrective-focus.dme,
  no compiler output/DMB, exact compiler revalidated and stopped.
GREEN attribution: task8-corrective-focus-exact, PID 50008, 120s bound,
  argv=-full_paths -DCBT -DCIBUILDING -DTESTING task8-corrective-focus.dme,
  no compiler output/DMB, exact compiler revalidated and stopped.

Thus focused RED and GREEN had no terminal apartment assertion result; no
pass/fail was inferred from the launcher stall. The focused DreamDaemon
attempt used label task8-focused-selection, PID 11784, dmb
task8-corrective-focus.dmb, and -close -trusted -verbose -params
log-directory=task8-full-289; it timed out at 30 seconds with no output and
no DMB. Focused terminal results are 0; focused unreached count is the
selected cases because bootstrap never started. Exact focused accounting is:
focused_selected=4
focused_terminal=0
focused_PASS=0
focused_FAIL=0
focused_unreached=4

The one complete run used exactly the 289 frozen paths and ordinary
bootstrap/preview/cleanup/reference tracking. DreamDaemon label
task8-full-289, PID 58504, used the same bounded argument shape and timed
out at 30 seconds with no output/DMB. Matrix accounting is:

selected=289
terminal=0
PASS=0
FAIL=0
unreached=289
stall=DreamMaker produced no DMB before DreamDaemon bootstrap
GC/reference_tracking=not disabled; runtime never reached teardown

The normal forged-debug runtime used label task8-normal-forged-debug, PID
58444, tgstation.dmb, and the same 30-second bounded DreamDaemon command;
the DMB was absent, so rejection was not proven. All three DreamDaemon
PIDs were revalidated by exact executable/start identity before stopping. No
unrelated process was stopped.

### Final build/static verification

Before invoking repository cleanup-capable commands, data\logs\ci was
checked and was absent, so no user evidence was in the exact cleanup target.
The following commands were then run individually from this worktree:

BUILD.cmd dm                 -> exit 1
BUILD.cmd dm -DTESTING       -> exit 1
BUILD.cmd test               -> exit 1
BUILD.cmd lint               -> exit 1

Each was blocked by the same infrastructure failure: the Coreinfo download
was actively refused, and Juke could not spawn C:\WINDOWS\system32\cmd.exe
or the vendored bootstrap tools\bootstrap\python.bat (EPERM). No build
artifact or test/lint result was produced.

Raw-delete and whitespace checks did complete:

python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py
  Ran 107 tests; OK (107/107)
python -B tools/ci/check_raw_del.py
  Raw del policy passed.
git diff --check
  exit 0; no output

### Cleanup and residuals

Before cleanup, evidence above was preserved and the exact task-owned targets
were checked for absolute containment below the worktree, non-reparse status,
and absence from git ls-files. The targets were exactly:

task8-corrective-focus.dme
data/task8-corrective-cli.ps1
data/task8-corrective-process-check.ps1
data/task8-print-range.ps1
data/task8-run-compiler.ps1
data/task8-run-daemon.ps1
data/task8-run-focus-exact.ps1
data/task8-stop-39412.ps1
data/task8-corrective-cli
data/task8-corrective-focus-compile
data/task8-corrective-focus-current-compile
data/task8-corrective-focus-exact
data/task8-corrective-focus-final-compile
data/task8-corrective-focus-latest
data/task8-focused-runtime
data/task8-full-289-runtime
data/task8-normal-debug-runtime

Only those exact transient DME/scripts/log directories were removed; source,
report, audit/orchestration documents, user evidence, inherited dirty changes,
and Task 9 files were not removed. A post-cleanup exact listing found no
task8-* corrective probe artifacts. git diff --check remained clean.

Residuals are exact and unchanged by this report: (1) DreamMaker's valid
source-list/compile behavior remains unknown after the bounded folder-picker
stall; (2) focused RED/GREEN, all 289 native results, preview/GC/reference
tracking, and normal forged-debug rejection remain unreached; (3) all four
BUILD gates are infrastructure-blocked; and (4) the inherited dirty tree,
including pre-existing Task 9 files, remains preserved. No commit, push,
merge, reset, discard, parent-checkout edit, or Task 9 work was performed.

### Post-report cleanup correction

During the first cleanup pass, the exact validation correctly discovered that
an older task-owned DreamMaker process (PID 14584) still held
data/task8-corrective-focus-compile/stderr.log. The first pass had removed the
initial files and the first task directory, then stopped on that open handle;
it did not delete any source or user artifact. I enumerated processes with an
exact task-local inspection, revalidated PID 14584 as
C:\Program Files (x86)\BYOND\bin\dm.exe, start 09/14/2026 07:58:08, blank
title, and stopped only that exact PID. The revalidation output was:

pid=14584
path=C:\Program Files (x86)\BYOND\bin\dm.exe
start=09/14/2026 07:58:08
title=
stopped_exact_verified_pid=true

The stop and inspection scripts were themselves task-owned. After the process
stop, the cleanup script was rerun with the same absolute containment,
non-reparse, untracked-file, and post-delete checks. It validated and removed
11 remaining exact targets (the eight remaining runtime/compile directories,
the two revalidation scripts, and the cleanup script itself), exit 0. A final
explicit artifact existence check found no task8 corrective DME, script, log,
runtime, or compile directory. This correction supersedes the earlier
intermediate cleanup wording; the durable report and inherited user/Task 9
files remain.

## Infrastructure-recovery continuation — Luna addendum (authoritative)

Date: 2026-09-14. This continuation followed the binding build diagnostic and
stopped at the first real focused DreamMaker source-error result. It did not
edit apartment production or tests, enter Task 9, bootstrap dependencies, run
DreamDaemon, run the 289-case matrix, or invoke any BUILD gate.

### Exact Astra artifact cleanup

Before the focused run, the exact report-created root artifact was checked and
removed with the task-local script:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-recovery-clean-rsc.ps1
```

The approved outside-sandbox result was:

```text
target=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\tgstation.rsc
length=51537964 expected_length=51537964
creation_utc=2026-09-14T13:48:36.5383548Z expected_creation_utc=2026-09-14T13:48:36.5380000Z
write_utc=2026-09-14T13:48:46.2987318Z expected_write_utc=2026-09-14T13:48:46.2990000Z
attributes=Archive link_type= target=
tracked_count=0
git_status=
ignore_exit=0
ignore=.gitignore:34:*.rsc\ttgstation.rsc
owner_count=0
read_open_check=passed
removed_exact_target=true
```

The report timestamps were millisecond-rounded; the preflight accepted only a
one-millisecond representation difference. It confirmed the exact size,
untracked status, non-reparse metadata, no task owner, and a readable handle
before removing only `tgstation.rsc`. The separate pre-existing
`tgstation.rsc.lk` was preserved.

### Harness corrections and focused selection

The only new harness files were the root-local focus DME and the task-local
runner. The runner resolves executable paths through `Get-Item`, canonicalizes
live process paths, compares exact StartTime, constructs argv arrays inside
PowerShell, captures bounded descendants, and preserves cwd/argv/input
text/hash/compiler/process/log/result metadata. Its final script SHA256 is
`2DBE166FB902E0A2E45E65D6193DBD5CD3E07E8975F56756AB5BBF71C5E59905`.

The first two runner attempts were halted before launching a useful compiler
run: Windows PowerShell's JSON serializer hung on a nested property named
`Input`, and then on the inline conditional `InputText = if (...)`. Those
fields were corrected to `InputFile` and a precomputed scalar input text;
`WaitForExit()` was also added for future child exit-code capture. Their exact
task-local evidence directories contained only copied input snapshots.

The frozen focus DME was exactly:

```dm
#define FORCE_MAP "runtimestation_minimal"
#include "tgstation.dme"
TEST_FOCUS(/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_order)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_preflight_failure)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_post_physical_failures)
```

`findstr /b TEST_FOCUS task8-recovery-focus.dme` produced exactly the four
listed concrete paths. The file was 369 bytes with SHA256
`BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`.

### Focused compile gate

The literal native command was launched from the target worktree through the
corrected runner with the required 900-second bound:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-recovery-run.ps1 -Mode Compile -TimeoutSeconds 900
```

The runner launched:

```text
cwd=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
executable=C:\Program Files (x86)\BYOND\bin\dm.exe
argv=["-full_paths","-DCBT","-DCIBUILDING","-DTESTING","task8-recovery-focus.dme"]
compiler_sha256=8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0
compiler_version=5.0.516.1687
input_length=369
input_sha256=BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F
pid=43984
start_utc=2026-09-14T14:27:43.5239562Z
end_utc=2026-09-14T14:31:12.7478371Z
elapsed_seconds=209.224
timed_out=false
ownership=root_exact_completed
descendants_at_stop=[]
```

The child stdout evidence was 4,220 bytes with SHA256
`6E4186794D91CA368C757F9C3D51B57CC39D6BB5367119997A6D0448E5936A10`; stderr
was zero bytes with SHA256
`E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855`.
The runner result JSON SHA256 was
`B684D76A9F7695CD4EB86A3256F2856FE4C30C418E7411BEB7125C7F58779CEC`.
The runner's `Start-Process` object did not expose the child exit code until
the post-run `WaitForExit()` correction, so its preserved result has
`ExitCode=null` and the wrapper exited 70 while recording the compiler's
terminal output below. The compiler process completed normally; it was not
stopped at a timeout. No child ancestry rows were observed, and no task
process remained in the post-run exact command-line scan.

DreamMaker wrote a partial task-owned `task8-recovery-focus.rsc` before
reporting the source errors: 233,897,904 bytes, SHA256
`3D6A08B0D0CCCA48B2EEEA511A7F775506128D8BF16026CF114AA1C7FF2C45F5`.
No `task8-recovery-focus.dmb` was produced. The complete compiler stdout was:

```text
DM compiler version 516.1687
loading task8-recovery-focus.dme
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\_compile_options.dm:156:warning: #warn compiling in TESTING mode. testing() debug messages will be visible.
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\__DEFINES\qdel.dm:26:warning: #warn TG0001 qdel REFERENCE_TRACKING enabled
loading interface/skin.dmf
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:2717:error: get_apartment_turfs: undefined proc
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:2717:error: get_apartment_turfs(): undefined var
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:3436:error: reservation: undefined type: /datum/container
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:3437:error: reservation: undefined type: /datum/container
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:3444:error: reservation: undefined type: /datum/container
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:3452:error: reservation: undefined type: /datum/container
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:3667:error: second_state.owner_key: undefined var
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:3668:error: second_state.unload_in_progress: undefined var
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:3672:error: second_state.fake_fingerprint: undefined var
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:3676:error: second_state.owner_key: undefined var
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:3678:error: second_state.unload_in_progress: undefined var
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\modular_nova\modules\condo_apartments\code\apartment_secure_reservation.dm:2243:error: is_apartment_unload_in_progress: undefined proc
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\modular_nova\modules\condo_apartments\code\apartment_turf_clear.dm:340:error: UnregisterSignal: undefined proc
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\modular_nova\modules\condo_apartments\code\apartment_turf_clear.dm:370:error: UnregisterSignal: undefined proc
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\modular_nova\modules\condo_apartments\code\apartment_turf_clear.dm:371:error: UnregisterSignal: undefined proc
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\modular_nova\modules\condo_apartments\code\apartment_turf_clear.dm:442:error: particle_component.particle_type: undefined var
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\world.dm:23:warning (loop_checks): 0: Disabling loop_checks is dangerous and should only be used as a temporary debugging measure. Without these checks, an infinite loop in your code can cause the world to hang. Proceed with caution.
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:3434:warning (unused_var): reservation: variable defined but not used
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\code\modules\unit_tests\~nova\apartment_anti_grief.dm:3671:error: first_state.fake_fingerprint: undefined var
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\modular_nova\modules\condo_apartments\code\apartment_secure_reservation.dm:2715:warning (no_effect): if: if statement has no effect
task8-recovery-focus.dmb - 17 errors, 5 warnings (9/14/26 10:31 am)
Total time: 3:26
```

This is a real DM source-error stop under the diagnostic's rule. Focused
accounting is `selected=4`, `terminal=0`, `PASS=0`, `FAIL=0`,
`unreached=4`; no runtime assertion result is claimed.

### Ordered stop, residuals, and cleanup

Because the focused compile did not produce a DMB and reported real source
errors, the following were deliberately not attempted: focused DreamDaemon,
the frozen 289-case DME/matrix, the normal forged-debug runtime, pinned Bun
bootstrap, Python bootstrap, `BUILD.cmd dm`, `BUILD.cmd dm -DTESTING`,
`BUILD.cmd test`, and `BUILD.cmd lint`. Full-matrix accounting is therefore
`selected=0`, `terminal=0`, `PASS=0`, `FAIL=0`, `unreached=0`,
`not_attempted=source_error_stop`, rather than an invented runtime result.
`data\unit_tests.json` was absent before the run and remained untouched.

Before final cleanup, only the following exact task-owned temporary targets
were validated as contained below the worktree, non-reparse, untracked, and
free of task-process owners:

```text
task8-recovery-focus.dme
task8-recovery-focus.rsc
task8-recovery-focus.rsc.lk
data\task8-recovery-clean-rsc.ps1
data\task8-recovery-run.ps1
data\task8-recovery-run-debug.ps1
data\task8-recovery-run-debug.json
data\task8-recovery-focus-compile
data\task8-recovery-focus-compile-v2
data\task8-recovery-focus-compile-v3
```

The task-created focus DME, partial RSC/lock, runner/debug scripts, debug JSON,
and three evidence directories were removed only after their hashes and the
compiler output above were recorded. The earlier root `tgstation.rsc` had
already been removed by its exact preflight. The durable reports, inherited
dirty source, user evidence, `tgstation.rsc.lk`, and Task 9 files were
preserved. No process outside the exact task runner/compiler ownership was
stopped.

Final checks run after cleanup:

```text
python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py
  Ran 107 tests; OK (107/107)
python -B tools/ci/check_raw_del.py
  Raw del policy passed.
git diff --check
  exit 0; no output
```

The final focus/probe scan found no `TEST_FOCUS` or `TASK8_CLAIM_PHASE` in the
Task 8 source/module surfaces, and the exact task8 runner/debug/compile
artifacts were absent. Native Task 8 remains incomplete and non-deployable;
the blocking source errors above require a separately authorized apartment
correction wave before any runtime or repository-build acceptance can be
attempted.

## Compile-error correction continuation - Luna authoritative addendum

Date: 2026-09-14. This is the one consolidated correction wave authorized by
the compile-error brief. It remained in
`C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`, branch
`apartments`, without commit, push, merge, reset, discard, parent-checkout
edits, new worktrees, or Task 9 work. The inherited dirty tree was preserved.

### Source correction and hash accounting

The exact diagnosed pre-fix hashes were revalidated before editing:

```text
anti   A1675AED680CD6B5D2CC84D0472C62AA09707EC27A435A79CA232643C49992F7
secure 6702F65D27C29DCF5605EF79F55096E9558145F2A270F14A1895C6435D2E84AA
clear  CCC062CBD99313F09B148E846CE3642D9D1B4342ACB8ABC7B73BCF35AE2489E8
```

The only three source files changed by this correction wave, relative to those
pre-fix snapshots, are:

```text
code/modules/unit_tests/~nova/apartment_anti_grief.dm
modular_nova/modules/condo_apartments/code/apartment_secure_reservation.dm
modular_nova/modules/condo_apartments/code/apartment_turf_clear.dm
```

Their after hashes are:

```text
anti   3AA24BC3D546E1DD4040C955D7DB5F403889C4F22CABDCA7379A07581E9C1BA6
secure A1C662C659FB89F9AC450A2F0E7D6D2123BAFDD0E851F081246517096A11A93B
clear  B73191F9C16958E4319072B3C970D08DAC487F5AB0E875EE79FD2726BB501D48
```

The mechanical edits were exactly:

- G1: qualified the escrow fixture lookup at anti:2717 as
  `SSapartments.get_apartment_turfs(container)?[1]`.
- G2: changed anti:3434 from the nonexistent `/datum/container` type path to
  `var/datum/reservation = fixture?["container"]`, retaining both legacy and
  district loop iterations.
- G3: declared the second real save state at anti:3661 as
  `var/datum/apartment_save_state/second_state = second_fixture["state"]`.
- G4: removed only the two `fake_fingerprint = "baseline"` assignments from
  the production `/datum/apartment_save_state` district fixture.
- G5: qualified secure:2243 with the constructor's bound `subsystem`:
  `subsystem.is_apartment_unload_in_progress(governed_container)`.
- G6: made the owning subscribers receive all three signal removals:
  `torch.UnregisterSignal(...)` at clear:340 and
  `reflection.UnregisterSignal(...)` at clear:370-371.
- G7: replaced the generic particle mutation at clear:441-442 with two
  subtype-filtered loops, one for `/datum/component/burning` and one for
  `/datum/component/acid`, retaining one owner/key decrement.
- G8: dedented only the final whole-batch escrow `if` at secure:2715 so it is
  outside the moved-plan loop and retains its two-tab assignment body.

No global wrapper, fake base field, generic qdel/movement/turf authority,
EVACUATING bypass, adjacent wall-torch/reflection fix, or Task 9 source was
added. The root correction wave added only the task DME, bounded runner,
cleanup helper, and this durable report addendum around those three source
files.

### Focus input, runner, and native compile

The required root-local focus DME was recreated beside `tgstation.dme` with
exactly the four requested `TEST_FOCUS` entries and no other selection. It was
369 bytes with SHA256
`BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`.
The bounded runner was `data/task8-compile-errors-run.ps1`, SHA256
`5220085BCAE5BE17FFDF04BBB27F4F6331373DEA838EBE3AD09997E605B3CBF5`.
It resolved the compiler through `Get-Item`, compared canonical executable
path and exact start time, constructed the argument array inside PowerShell,
captured logs and hashes, and preserved the result JSON. The result JSON hash
was `34C154156F85C75445117894DECE74E0C9BC0651206FF157B4A4DD74DF113473`.

The exact approved command and configuration were:

```text
shell=cmd.exe
login=false
cwd=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-compile-errors-run.ps1 -Mode Compile -TimeoutSeconds 900
```

The runner launched the required compiler with:

```text
executable=C:\Program Files (x86)\BYOND\bin\dm.exe
argv=["-full_paths","-DCBT","-DCIBUILDING","-DTESTING","task8-compile-errors-focus.dme"]
compiler_sha256=8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0
compiler_version=5.0.516.1687
input_length=369
input_sha256=BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F
pid=35268
start_utc=2026-09-14T15:33:48.8954645Z
end_utc=2026-09-14T15:35:49.2126279Z
elapsed_seconds=120.317
timed_out=false
ownership=root_exact_completed
descendants_at_stop=[]
```

DreamMaker output was 1,081 bytes (SHA256
`CB8544C6BB94881F7939CA837DA5DCFC76F8A1F9FE8BEAC5EB2A59659BC7F615`) and
stderr was zero bytes (runner SHA256
`E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855`). The
output contained no `:error:` diagnostics and ended with `0 errors, 4
warnings`. It produced a fresh 62,136,620-byte DMB with SHA256
`AC6248F6A0519647F602B09DF9CAC4D997D8833B718BA3AD24DCC549C4B8BD66`, and a
233,897,904-byte RSC with SHA256
`24B3C47DF861BA1EA6477CEE83426E0F879BD72162B6BB5CE04E723ABA0F783B`.

The four warning diagnostics were:

```text
code\_compile_options.dm:156:warning: #warn compiling in TESTING mode. testing() debug messages will be visible.
code\__DEFINES\qdel.dm:26:warning: #warn TG0001 qdel REFERENCE_TRACKING enabled
code\world.dm:23:warning (loop_checks): 0: Disabling loop_checks is dangerous and should only be used as a temporary debugging measure. Without these checks an infinite loop in your code can cause the world to hang. Proceed with caution.
code\game\objects\effects\decals\cleanable\ants.dm:27:warning (unused_var): ants: variable defined but not used
```

The first three are the expected TESTING/reference-tracking/loop-check
configuration warnings. The `ants.dm:27` unused-variable warning is
unexpected under the required focused configuration. In addition, the runner
result retained `ChildExitCode=null`; the outer runner exited 70, which cannot
be substituted for the actual child exit code. Therefore the compile gate is
`STOP`: unexpected warning and unknown child exit remain, despite the compiler
summary reporting zero errors and the fresh DMB. No second source or harness
correction loop was attempted.

Focused accounting is:

```text
selected=4
terminal=0
PASS=0
FAIL=0
unreached=4
compile_gate=stopped_on_unexpected_warning_and_unknown_child_exit
```

Because the compile acceptance gate did not pass, DreamDaemon was not
launched. The frozen 289-case matrix, normal forged-debug case, pinned Bun or
Python bootstrap, and all four literal BUILD gates were not attempted:

```text
full_matrix_selected=0
full_matrix_terminal=0
full_matrix_PASS=0
full_matrix_FAIL=0
full_matrix_unreached=0
full_matrix_disposition=not_attempted_compile_acceptance_stop
```

### Reached static checks and cleanup

The reached checks were run after the compile stop:

```text
python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py
  Ran 107 tests in 13.381s; OK (107/107)
python -B tools/ci/check_raw_del.py
  Raw del policy passed.
git diff --check
  exit 0; no output
rg -n TEST_FOCUS code\modules\unit_tests\~nova modular_nova\modules\condo_apartments\code
  exit 1; no matches
rg -n TASK8_CLAIM_PHASE code\modules\unit_tests\~nova modular_nova\modules\condo_apartments\code
  exit 1; no matches
```

The exact cleanup helper validated containment below the worktree, non-reparse
metadata, untracked status, expected evidence-directory contents, and absence
of the recorded compiler PID before removal. The first two helper invocations
stopped before deletion because PowerShell treated the expected nonzero
`git ls-files --error-unmatch` check as an error; no source or evidence was
removed. After changing that check to the non-mutating cached-path query, the
same exact cleanup command completed:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-compile-errors-cleanup.ps1
worktree=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
validated_targets=9
removed=9
```

The removed targets were only the focus DME/DMB/RSC, runner, three evidence
files and evidence directory, and cleanup helper. The pre-existing
`tgstation.rsc.lk`, inherited source, user evidence, reports, and Task 9 files
were preserved. Post-cleanup exact listing found no
`task8-compile-errors-*` DME, runner, log, result, DMB, RSC, or evidence
directory. Task 8 remains incomplete and non-deployable: focused runtime,
all 289 native results, normal forged-debug rejection, and repository build
gates are unreached; the unexpected baseline warning and missing child exit
code are the final compile-boundary residuals.

## Focused-gate residual continuation - Luna authoritative addendum

Date: 2026-09-14. This continuation followed the focused-gate diagnostic and
changed only task-local runner/DME/evidence files. No apartment production or
test source, `ants.dm`, Task 9 file, parent checkout, branch history, or build
policy was changed. The inherited dirty tree remains uncommitted and intact.

### Runner validation and exact controls

The recreated runner was `data/task8-focused-gate-run.ps1`. It resolves the
native executable once through `Get-Item`, canonicalizes live executable paths,
retains the original `Process` object and reads its nonzero `Handle`
immediately after `Start-Process`, records exact StartTime/CreationDate,
command line, parent PID/depth/path for observed descendants, polls bounded
`WaitForExit(milliseconds)`, awaits the parameterless exit wait, verifies
redirected streams are closed before hashing, and stops only revalidated owned
processes deepest-first on exceptions/timeouts. Child exit capture never casts a
null value or substitutes wrapper status.

The required approved control command was:

```text
shell=cmd.exe
login=false
cwd=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-focused-gate-run.ps1 -Mode Controls
```

The controls completed `runner_controls=PASS` under Windows PowerShell
`5.1.22621.6133`. Their retained evidence reported:

```text
control-exit-0: ChildExitCode=0 (integer), TimedOut=false,
  stdout=TASK8_CONTROL_0_STDOUT_FINAL, stderr=TASK8_CONTROL_0_STDERR_FINAL
control-exit-7: ChildExitCode=7 (integer), TimedOut=false,
  stdout=TASK8_CONTROL_7_STDOUT_FINAL, stderr=TASK8_CONTROL_7_STDERR_FINAL
control-timeout: ChildExitCode=-1 (integer), TimedOut=true,
  stdout=TASK8_CONTROL_TIMEOUT_STDOUT_START,
  stderr=TASK8_CONTROL_TIMEOUT_STDERR_START
```

All control stop records were either `stopped-and-awaited` or
`exited-during-inspection`; no owned process survived. The compact summary was
captured before the compile/runtime-only runner edits and the final runner
SHA256 after those edits was
`D793999D28DB2A46C4F30FB586C166632F6F3D98F6BF8395A6321A024018A36A`.
The controls' intermediate runner hash was
`35FCD2D19268975B757F8C1B7E8D50C84D5D88D8253B96645256CF12C0A93CCC`.

### Focus input and compile gate

The exact focus input was recreated as
`task8-focused-gate-focus.dme`, containing only the required map/include and
four concrete selections. Its SHA256 was
`BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`.
The unchanged `ants.dm` source was rehashed before acceptance as
`C2822E8B300A2193E06F23F2033A68A3D6C01DDF32A4807D233752432BF4748B`.

The exact approved compile wrapper command was:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-focused-gate-run.ps1 -Mode Compile -Case Focus -TimeoutSeconds 900
```

It launched the required native process from the worktree:

```text
executable=C:\Program Files (x86)\BYOND\bin\dm.exe
argv=["-full_paths","-DCBT","-DCIBUILDING","-DTESTING","task8-focused-gate-focus.dme"]
compiler_sha256=8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0
compiler_version=5.0.516.1687
pid=56008
start_utc=2026-09-14T16:18:23.8542298Z
end_utc=2026-09-14T16:20:00.2408884Z
elapsed_seconds=96.4028343
timed_out=false
ownership=root-exact-retained
child_exit_code=0
stdout_length=1075
stdout_sha256=663EF4D08BDA4EF7E207A4C2ADEB921578934E37FF475F2A38A994658F20FA1A
stderr_length=0
stderr_sha256=E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855
```

DreamMaker produced a fresh nonempty `task8-focused-gate-focus.dmb` of
62,136,618 bytes, SHA256
`73E47503D665B75F8EE258916119C6EDF20291E6B22CE2B593F49EB9B5796EC0`, and
`task8-focused-gate-focus.rsc` of 233,897,904 bytes, SHA256
`0FDC165270B99FC2E0EC11DCE526246C4C516C99C66B73D459C9A850E9124E1A`.
The compiler result JSON SHA256 was
`209EB3789231480D867F479BDF0C503C147F22B6427262B85EF7FCBB2BB58AD7`, and
its compile summary SHA256 was
`6EF64857D8130FE08A0910E9615DBDEBBB97194B0B718A8FF290C767A2D36A5C`.

The final compiler line was `0 errors, 4 warnings`. The accepted set was the
TESTING directive, TG0001 reference-tracking directive, loop-check warning,
and the exact optional whole normalized warning
`code/game/objects/effects/decals/cleanable/ants.dm:27:warning (unused_var): ants: variable defined but not used`.
There was no other diagnostic and no stderr. The fresh DMB, known integer
child exit 0, and exact accepted warning count satisfy the compile gate.

### Focused DreamDaemon gate and stop boundary

Before runtime, the DMB hash/size above was rechecked; the DMB/RSC lock
basenames were absent before their compile, `data/unit_tests.json` was absent,
and `data/logs/ci` plus the unique runtime log label were absent. The exact
approved runtime wrapper command was:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-focused-gate-run.ps1 -Mode Runtime -Case Focus -TimeoutSeconds 1800
```

Its native child was:

```text
executable=C:\Program Files (x86)\BYOND\bin\dreamdaemon.exe
argv=["task8-focused-gate-focus.dmb","-close","-trusted","-verbose","-params","log-directory=task8-focused-gate-focus"]
pid=57332
start_utc=2026-09-14T16:23:47.9739096Z
end_utc=2026-09-14T16:30:53.6688418Z
elapsed_seconds=425.7362282
timed_out=false
ownership=root-exact-retained
child_exit_code=29360
stdout_length=0
stderr_length=0
```

The runner observed one exact child ancestry row while the daemon was alive:
PID 63352, parent 57332, depth 1, canonical path
`C:\WINDOWS\SysWOW64\cmd.exe`, StartTime
`2026-09-14T16:28:23.7326841Z`, with a cached nonzero handle. The root and
child exited naturally; no stop records or remaining owned processes were
reported, and both redirected streams were closed and hashed. The runtime
result JSON SHA256 was
`4F3A9E4740F0F934575EF355B7B00CCAD9D8BDD8805B7A4EA92C3A24476C4E4F`.

DreamDaemon reached all four selected terminal identities exactly once, but
the gate failed at the native runtime/assertion boundary:

```text
selected=4
terminal=4
PASS=0
FAIL=4
unreached=0
dreamdaemon_child_exit=29360
```

The preserved `data/unit_tests.json` (SHA256
`185DC2C26B33D56AEB91131F3ED2A8F3F130EEE65BE18EAEC0A76A957E66E843`)
contains these four failures:

```text
/datum/unit_test/apartment_unload_transaction_order
  code/modules/unit_tests/~nova/apartment_anti_grief.dm:3421
  Assertion failed: A stable /datum/turf_reservation/condo transaction must complete.
/datum/unit_test/apartment_unload_transaction_preflight_failure
  code/modules/unit_tests/~nova/apartment_anti_grief.dm:3450
  Expected content_escrow_failed to be equal to physical_preflight_failed.
/datum/unit_test/apartment_unload_transaction_post_physical_failures
  code/modules/unit_tests/~nova/apartment_anti_grief.dm:3486
  Expected content_escrow_failed to be equal to runtime_detach_failed.
/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary
  code/modules/unit_tests/~nova/apartment_anti_grief.dm:7363
  Assertion failed: A normal nested living occupant must evacuate itself without moving its persistent container.
```

The runtime evidence also records undefined `mounted_torch` accesses in
`apartment_clear_prepare_wall_torches` for a decorative object and a district
slot front door, preview claims retained after guarded release failures, a
quarantined structural plating coordinate, and an unresolved living-arrival
barrier. `tests.log` records the four failures; `dd.log` ends with
`Shutdown complete` followed by `Test run failed!` and `Unit Tests failed!`.
Key evidence hashes are:

```text
tests.log 984 bytes      01314666800B69F5653EF6E75A7D64BAF129D8C519689F0365720160D2409998
runtime.log 6189 bytes   958DD5DFD77B239BC93EAA32C4CEAA54F0F6B651F0B7C67D8A2324C2446F0991
dd.log 112683 bytes      78B00CFF72758E0AE3D1218A38CB4B3F5F187289DE29BD560D38310AA05D7E50
game.log 13008 bytes     3C17D40A1EDD76206CF4C7924DA3575E93366D7A311D0BD4076AB190BFB139AA
qdel.log 467695 bytes    E7AF81672CFD17EAAFC86E91EF150B48B7F66E83B94FE8BAED48A4FF9385EB2E
```

This is a genuine focused production/runtime/cleanup failure, not a launcher
or compiler stop. The ordered continuation therefore stopped here. The frozen
289-case matrix, separate normal forged-debug case, pinned Bun/Python bootstrap,
and all four literal BUILD gates were not attempted:

```text
full_matrix_selected=0
full_matrix_terminal=0
full_matrix_PASS=0
full_matrix_FAIL=0
full_matrix_unreached=0
full_matrix_disposition=not_attempted_focused_runtime_failure
normal_debug=not_attempted
bootstrap=not_attempted
BUILD.cmd dm=not_attempted
BUILD.cmd dm -DTESTING=not_attempted
BUILD.cmd test=not_attempted
BUILD.cmd lint=not_attempted
```

### Final checks and cleanup

The runtime evidence and source diagnostics were recorded before cleanup. Only
the following task-owned paths were eligible for removal after exact
worktree-containment, non-reparse, untracked, and no-live-owner checks:

```text
task8-focused-gate-focus.dme
task8-focused-gate-focus.dmb
task8-focused-gate-focus.rsc
data/task8-focused-gate-run.ps1
data/task8-focused-gate-remove-controls.ps1
data/task8-focused-gate-final-cleanup.ps1
data/task8-timeout-probe.ps1
data/task8-timeout-probe.stdout
data/task8-timeout-probe.stderr
data/task8-focused-gate-controls
data/task8-focused-gate-focus-compile
data/task8-focused-gate-focus-runtime
data/unit_tests.json
data/logs/task8-focused-gate-focus
```

The task-local cleanup helper removed only those authenticated targets. The
pre-existing `tgstation.rsc.lk`, all reports, inherited source/user evidence,
and Task 9 files were preserved. The cleanup helper and runner evidence were
not retained after their hashes/results were recorded.

Post-cleanup required checks were:

```text
python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py
  Ran 107 tests; OK (107/107)
python -B tools/ci/check_raw_del.py
  Raw del policy passed.
git diff --check
  exit 0; no output
focus/probe scans
  no task8-focused-gate runner/DME/evidence artifacts; no TEST_FOCUS or TASK8_CLAIM_PHASE residue in Task 8 source/module surfaces
```

Final status is `DONE_WITH_RESIDUALS`: runner and compiler infrastructure
residuals are resolved and the focused native gate is now proven, but Task 8
remains incomplete and non-deployable because all four focused cases failed.
The 289-case matrix, normal forged-debug rejection, and repository build gates
remain unreached and require a separately authorized source correction wave.

## Focused-runtime correction continuation - Luna authoritative addendum

Date: 2026-09-14. This bounded continuation followed the focused-runtime
failures brief and its diagnostic addenda. It added only the specified fixture
observer diagnostics and task-local RED runner/input files. No G1/G2/G3
production correction was applied because the required instrumented RED did
not reach its first runtime predicate. The inherited dirty tree remains
uncommitted and intact.

### Scope, attribution, and observer-only edit

The authorized worktree was
`C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`, branch
`apartments`, HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`.

The observer-only fixture edit was in
`code/modules/unit_tests/~nova/apartment_anti_grief.dm`: it recorded the
ejection, checkpoint, and escrow return values; checked the legacy area's
reservation and owning-slot linkage; captured the resolved exterior turf; and
included those values in the existing order/preflight/post-physical failure
diagnostics. It did not bind the legacy template/area/owner fields, alter
movement, or change production security. The resulting whole-file SHA256 was
`EEFE8B371E556182393F227E3B0B25AA0CA395EAAA4F057554BEC4688FC4FD77`.

The inherited production files remained unchanged by this wave:

```text
secure production file: A1C662C659FB89F9AC450A2F0E7D6D2123BAFDD0E851F081246517096A11A93B
clear production file:  B73191F9C16958E4319072B3C970D08DAC487F5AB0E875EE79FD2726BB501D48
ants.dm:                C2822E8B300A2193E06F23F2033A68A3D6C01DDF32A4807D233752432BF4748B
cosmic_runes.dm:       2207378CAEE0C2F44634BADC716462DB3A73FBE8088159C2D3A5BDB9F9A80A7D
```

### Runner controls and instrumented RED compile

The task-local retained-handle runner was
`data/task8-runtime-correction-run.ps1`, SHA256
`6998B9743E42664556DE686C64CD1DEB165681E08D6FD543F5777F08A5D8788B`.
The exact four-case RED input was
`task8-runtime-correction-red.dme`, SHA256
`BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`.

The separate controls command was:

```text
shell=cmd.exe
login=false
cwd=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-runtime-correction-run.ps1 -Mode Controls -Case Red -TimeoutSeconds 10
```

It returned `status=controls_pass`, result SHA256
`B552E9D7A7A4ADF1683036941EC6B132351D938BBDACF1F052240F377BD2FAA4`:

```text
control-exit-0: PID 52484, start 2026-09-14T17:24:44.6669750Z,
  exit=0, timed_out=false, root-exact-retained,
  stdout=TASK8_CONTROL_0_STDOUT_FINAL,
  stderr=TASK8_CONTROL_0_STDERR_FINAL
control-exit-7: PID 22120, start 2026-09-14T17:24:48.1275098Z,
  exit=7, timed_out=false, root-exact-retained,
  stdout=TASK8_CONTROL_7_STDOUT_FINAL,
  stderr=TASK8_CONTROL_7_STDERR_FINAL
control-timeout: PID 36732, start 2026-09-14T17:24:51.3681884Z,
  exit=-1, timed_out=true, owned-tree-stopped,
  stdout=TASK8_CONTROL_TIMEOUT_STDOUT_START,
  stderr=TASK8_CONTROL_TIMEOUT_STDERR_START,
  stop_records=[40592 stopped-and-awaited, 36732 stopped-and-awaited]
```

The approved instrumented RED compile command was:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-runtime-correction-run.ps1 -Mode Compile -Case Red -TimeoutSeconds 900
```

Native invocation and retained process evidence:

```text
executable=C:\Program Files (x86)\BYOND\bin\dm.exe
argv=["-full_paths","-DCBT","-DCIBUILDING","-DTESTING","task8-runtime-correction-red.dme"]
compiler_sha256=8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0
compiler_version=5.0.516.1687
pid=33688
start_utc=2026-09-14T17:29:03.0204514Z
end_utc=2026-09-14T17:30:33.2426568Z
elapsed_seconds=90.245881
timed_out=false
ownership=root-exact-retained
child_exit_code=-1
stdout_length=986
stdout_sha256=8B81371BC49F54CC475A4723A4011B517111CAEF5F05173E64EB3B8582AEC1A1D
stderr_length=0
stderr_sha256=E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855
result_json_sha256=88D206523E3A115AB9CCFEF62CD04509E5222E53969806A0B7340F829E74F4DE
```

The normalized compiler output was:

```text
DM compiler version 516.1687
loading task8-runtime-correction-red.dme
code/_compile_options.dm:156:warning: #warn compiling in TESTING mode. testing() debug messages will be visible.
code/__DEFINES/qdel.dm:26:warning: #warn TG0001 qdel REFERENCE_TRACKING enabled
code/world.dm:23:warning (loop_checks): 0: Disabling loop_checks is dangerous and should only be used as a temporary debugging measure. Without these checks an infinite loop in your code can cause the world to hang. Proceed with caution.
code/modules/antagonists/heretic/magic/cosmic_runes.dm:77:error: loc_connections: invalid variable
task8-runtime-correction-red.dmb - 1 error, 3 warnings (9/14/26 1:30 pm)
Total time: 1:29
```

This is the first genuine compiler boundary for this continuation. No DMB was
produced. The partial task RSC was 233,897,904 bytes with SHA256
`720931C75A007A77C78F79C0C28C79ED2514CB8D99CCE5B5FA1328FBBB2E92FE`.
The error is in the current unchanged `cosmic_runes.dm` surface and is outside
the three authorized correction groups. The brief's predicted G1 first
predicate was therefore not observed; no G1 values, production edits, or
runtime assertions may be inferred from this compile stop.

### Ordered gate accounting and reached checks

Because compilation failed, the focused runtime and every downstream gate were
not attempted:

```text
selected=4
terminal=0
PASS=0
FAIL=0
unreached=4
compile_gate=stopped_on_cosmic_runes_loc_connections_error_and_child_exit_minus_1
focused_runtime=not_attempted
full_matrix_selected=0
full_matrix_terminal=0
full_matrix_PASS=0
full_matrix_FAIL=0
full_matrix_unreached=0
normal_debug=not_attempted
bootstrap=not_attempted
BUILD.cmd dm=not_attempted
BUILD.cmd dm -DTESTING=not_attempted
BUILD.cmd test=not_attempted
BUILD.cmd lint=not_attempted
```

At the reached boundary, the required checks passed:

```text
python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py
  Ran 107 tests; OK (107/107)
python -B tools/ci/check_raw_del.py
  Raw del policy passed.
git diff --check
  exit 0; no output
```

### Cleanup, preservation, and residuals

After confirming the compiler and control PIDs were absent, cleanup was limited
to these authenticated task-owned artifacts:

```text
task8-runtime-correction-red.dme
task8-runtime-correction-red.rsc
data/task8-runtime-correction-run.ps1
data/task8-runtime-correction-red-compile
data/task8-runtime-correction-red-controls
```

The pre-existing `tgstation.rsc.lk`, all reports, inherited source/user
evidence, and Task 9 files were preserved. Final focus/probe scans found no
`TEST_FOCUS` or `TASK8_CLAIM_PHASE` residue in the Task 8 source/module
surfaces and no `task8-runtime-correction-*` runner/DME/evidence artifacts.

Final status is `STOPPED_AT_COMPILE_BOUNDARY`: the observer-only RED setup,
retained-handle controls, native compiler invocation, exact compiler failure,
static checks, and cleanup are recorded, but G1/G2/G3 and all runtime/matrix/
normal-debug/bootstrap/BUILD gates remain unreached. A separate authorized
diagnosis of the current `cosmic_runes.dm:77` compile error is required before
the focused runtime correction brief can resume.

## Cosmic-runes B/A/B and focused correction continuation - Luna authoritative addendum

Date: 2026-09-14. This continuation followed the binding cosmic-runes
diagnostic and its focused-runtime addenda. It completed the required
retained-handle B/A/B comparison, applied the one independently justified
observer timing correction, ran the instrumented RED, then applied G1/G2/G3
only after the RED confirmed G1's predicted first predicate. The corrected
focused compile reached a new warning boundary; therefore no focused runtime or
downstream gate was launched after that compile. All work remained in the
authorized worktree and uncommitted.

### Scope, runner, inputs, and comparison attribution

The exact scope was:

```text
worktree=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
branch=apartments
HEAD=ba753dfefccab2f4f489119f1bdc3f5b6047c50d
cwd=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
shell=C:\Windows\System32\cmd.exe
login=false
compiler=C:\Program Files (x86)\BYOND\bin\dm.exe
compiler_sha256=8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0
compiler_version=5.0.516.1687
argv=["-full_paths","-DCBT","-DCIBUILDING","-DTESTING","task8-runtime-correction-red.dme"]
focus_input_length=369
focus_input_sha256=BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F
inherited_environment_digest=A545F06A7BDE9E4C99EB6659C8DF469086CF8F18E82357A13AF43B00B593D1A7
source_input_count=11261
```

The retained-handle runner was reconstructed in
\`data/task8-focused-gate-run.ps1\`; its final SHA256 was
\`1AA4346610112E77CCBD446A64ADD043B9711F2D9AD3AC2B4B8C4B7267C783AE\`.
It retained the original process handle immediately after launch, captured an
integer child exit code, bounded and awaited exits, authenticated ownership
before cleanup, and preserved closed redirected streams. The exact four-entry
369-byte input was recreated as \`task8-runtime-correction-red.dme\` and is
archived as \`data/task8-cosmic-B1-input.dme\`, \`...-A-input.dme\`,
\`...-B2-input.dme\`, and \`...-R-input.dme\`, all with the hash above. The Focus
copy is archived as \`data/task8-cosmic-focus-input.dme\`.

The B/A/B comparison used identical DME basename, runner, argv, cwd, compiler,
and environment manifest. The manifest SHA256 values and source state were:

```text
pass  manifest_sha256                                      source_input_digest
B1    92F447E67D03A3244D96B3D4C6C24E2D295497A2895495C66D382BA3E7C4D9DE  6F3531DB885CDB50C61DCF7F7540022D83A04185E609F19C3ED62BB727876614
A     5F284C2293976C8B391B54E2DBC0AD2EA7962AB1F9FCA263E442FBB0027CBDB8  313011877DB65C6192D41294DF00DBA6ED7AF4DE7473B526250D7AE18E931CE4
B2    9138730294B92D6F7F70DC1108D00E2CBE33C552E807AAA15520BF4C3644171A  6F3531DB885CDB50C61DCF7F7540022D83A04185E609F19C3ED62BB727876614
R     7620AE20AA91273E7C5F1506B5DAB9AB7670816BBD36DC37105373AB1AD4CBD2  2CB38D6636AD49267DA7531C10E5D5F364D149B94EBEDB95BD8355585B6443ED
```

Each manifest recorded 11,261 source inputs and the same inherited-environment
digest \`A545F06A7BDE9E4C99EB6659C8DF469086CF8F18E82357A13AF43B00B593D1A7\`.
The per-file comparison anchors were:

```text
B1/B2 anti       EEFE8B371E556182393F227E3B0B25AA0CA395EAAA4F057554BEC4688FC4FD77
A anti           3AA24BC3D546E1DD4040C955D7DB5F403889C4F22CABDCA7379A07581E9C1BA6
B1/A/B2 secure   A1C662C659FB89F9AC450A2F0E7D6D2123BAFDD0E851F081246517096A11A93B
B1/A/B2 clear    B73191F9C16958E4319072B3C970D08DAC487F5AB0E875EE79FD2726BB501D48
cosmic_runes.dm (unchanged) 2207378CAEE0C2F44634BADC716462DB3A73FBE8088159C2D3A5BDB9F9A80A7D
connect_loc.dm (unchanged)  3575B45B337FB07A2437BFA286E2EEFB8439516FDF55E246F6ECD860D487D8F5
tgstation.dme (unchanged)   FF209438ED32D022A1F3B7F0ACB69E89D2D7126A208E881C24574EB9D5DDB5C9
ants.dm (unchanged)         C2822E8B300A2193E06F23F2033A68A3D6C01DDF32A4807D233752432BF4748B
```

The B1 and B2 compiles reproduced the same selected-input interaction: three
configuration warnings plus
\`code/modules/antagonists/heretic/magic/cosmic_runes.dm:77:error: loc_connections: invalid variable\`, no DMB, and a partial 233,897,904-byte RSC. B1 was PID 6624, started
\`2026-09-14T18:30:29.4857809Z\`, ended
\`2026-09-14T18:32:06.2294596Z\`, elapsed \`96.7718714\` seconds, child exit
\`-1\`, and emitted 986 bytes with SHA256
\`AC57E17C877E732658BC454676B7EFC6EC708E79048409B6529FA59E1C591033\`; its
RSC SHA256 was \`C9E3237D66E5340FE43C3C84B4C4849B967DD783650D43B0B658421A35017688\`.
The B1 result and summary hashes were respectively
\`D6A21B1275D7C4559E1CE2FA0F4FFFF0F24639D1DAAE18618BA808FBB2A31A1F\` and
\`47FA68FC564665127A0950A38CF89DD8806CA81F23897746800AEF4506D8891C\`.
B2 was PID 62844, started \`2026-09-14T18:38:24.3609033Z\`, ended
\`2026-09-14T18:40:07.4259121Z\`, elapsed \`103.0960007\` seconds, child exit
\`-1\`, and emitted 986 bytes with SHA256
\`621D1E9218C435BBB1D26BAEB773AB814116CBE0025E71556C8265AAE8DA2476\`; its
RSC SHA256 was \`7376B839507603F60DB2DFE6301F82282B263AE50D6D8C4B69967CAB21439518\`.
The B2 result and summary hashes were respectively
\`3215138514D4B2D00C10035A77CEF4A3266289944307A22155F6A26F888BDCAE\` and
\`348A3576B8BD2006F9415B134E052B931B28A7D3C46799730E9817066B275E0A\`.
Both retained ownership as \`root-exact-retained\`; stderr was zero bytes with
the empty-stream hash
\`E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855\`.

A contained only the independently justified observer timing correction: the
existing order test now assigns \`transaction_completed = transaction.execute()\`
and captures \`observed_phase_text\` immediately afterward. A was PID 57392,
started \`2026-09-14T18:34:41.1636395Z\`, ended
\`2026-09-14T18:36:26.4057456Z\`, elapsed \`105.2720712\` seconds, child exit
\`0\`, and emitted 1,086 bytes with SHA256
\`5A4F3AFDB9201432AE00AF8D17D691A0B1F0BEBFACDEC8589BBDF1175B4B3F41\`.
It produced a fresh 62,136,622-byte DMB with SHA256
\`593C38710515A49322FB8234B45A7420DEA70BB32C889D997701C1BB2AEBDD45\` and a
233,897,904-byte RSC with SHA256
\`67463F58505ED6CFDC2148265BF4A563C84854F09B96E3D1FAC313C72E8EF48F\`.
The A result and summary hashes were respectively
\`9C86AA06CB5637B0A0090B1C841BC496F80ED11DA657B00EE4EDE0FF7B52B937\` and
\`91F77C6C01BBD13990F03340662936060D76BA3138A83DB67A586A6076827079\`.

B1/B2 failed identically while A passed with otherwise equal recorded inputs
and environment. This reproduces observer-dependent compiler input sensitivity
attribution for the selected input interaction; it does not claim an internal
compiler mechanism. The restored B state was authenticated before B2.

### Refined RED attribution and authorized G1/G2/G3 edits

The one refined observer compile, R, used the same basename/runner/argv/cwd and
the same 369-byte DME. R was PID 41788, started
\`2026-09-14T18:41:32.5578529Z\`, ended \`2026-09-14T18:43:10.0611430Z\`, elapsed
\`97.5307554\` seconds, child exit \`0\`, ownership \`root-exact-retained\`, stdout
908 bytes SHA256
\`7F50646AE039AB37227CDA5FA94B00702E03865E19E5A55ED25B93EF06746B0B\`, and
zero-byte stderr. It produced a fresh 62,139,045-byte DMB with SHA256
\`F28B2DB94A4618CC92B2539111FBFC70D179F2F477897A2F9BC96D9A40F6848E\` and a
233,897,904-byte RSC with SHA256
\`971F4BFEE4C0E768874AE4410F482A116C416D45F4FBCA57CCD37F0BF489CB9C\`.
The R result and summary hashes were respectively
\`28EEEC6885FA663C0EAC6E99B071EC5D5B7AF70E58CFA7FFEC69084040F287BB\` and
\`70FF600FA1E601DA19E14B1B6CAD4D153452CFA27974ABD97DAAB838A889FD25\`.
R emitted only the three configuration warnings and zero errors.

The exact R runtime command was:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-focused-gate-run.ps1 -Mode Runtime -Case Focus -TimeoutSeconds 1800
```

The wrapper used the R DMB under the literal runtime basename. The native
DreamDaemon process was PID 60516, started
\`2026-09-14T18:43:43.0436515Z\`, ended
\`2026-09-14T18:51:37.9327534Z\`, elapsed \`474.9274652\` seconds, child exit
\`27008\`, ownership \`root-exact-retained\`, no timeout, no surviving
descendants, and zero-byte stdout/stderr. The archived runtime result hash is
\`5EA891111EA521D485C2C574393290185C35FA8B72EB116E62391A77F9B1DB25\`; the
archived four-case unit-test JSON hash is
\`BEC05F8527AC5829E058122F379E9E02CB1A29B7CC811985B2EA5BD115396F51\`.

The RED observed the predicted legacy precondition rather than a new seam: the
three legacy transaction cases failed at \`content_escrow_failed\` before
ejection/checkpoint/escrow observers were called (\`ejection=0\`, empty
checkpoint/escrow results and phase list, with the unbound legacy area/exterior
context); the nested-living case failed its normal occupant-evacuation
assertion. This confirmed G1's first predicate and authorized exactly the
three existing correction groups. The RED selected four cases and reached four
terminal failures (\`selected=4\`, \`terminal=4\`, \`PASS=0\`, \`FAIL=4\`,
\`unreached=0\`); the archived logs also retained the known preview/pool/district
cleanup diagnostics. No cosmic production correction was inferred or applied.

Only the previously named G1/G2/G3 edits and their named existing fixture
controls were then applied:

```text
G1 anti: bind the generated legacy condo template to the reservation; after
  real layout/state capture bind the legacy area's exact reservation, owner
  ckey, and owner slot index (never owning_slot); assert exact template/area/
  bounds and empty-content fallback ejection in the existing three transaction
  fixture branches.
G2 secure: replace only move_plans += frozen_plan with
  move_plans += list(frozen_plan); extend the existing nested-living case with
  exact copied batch/plan/chain identity and mutation-isolation assertions.
G3 clear: change only both wall-torch loops to normal subtype filtering; refine
  the existing apartment_release_preserves_mount_until_exact_delete body in
  apartment_task8_pool.dm with the named mixed-target, invalid-child, no-torch,
  exact-qdel-token, and ordinary-unguarded-drop controls. No concrete test type
  was added.
```

The resulting source hashes before the Focus compile were:

```text
anti       2606EE07EFCA550389677D4053FF1DE6B57612CB1D4A8971FC36AE75DA042C28
secure     988BA4B83B2D290990A0D1DD5CE51B9FE8045363FE6848DCFC00E5AF8EFD2A5C
clear      740FDA064A2F7EC2C3FE0C38891B94F9D0DDEC7FE337386937DCD3A3D4A920A6
task8_pool BD8A539F518D3F83F5F3EC5A7A062706B6E5594FC79910EB9B15F27ED56FC8C9
cosmic_runes.dm 2207378CAEE0C2F44634BADC716462DB3A73FBE8088159C2D3A5BDB9F9A80A7D
connect_loc.dm 3575B45B337FB07A2437BFA286E2EEFB8439516FDF55E246F6ECD860D487D8F5
tgstation.dme FF209438ED32D022A1F3B7F0ACB69E89D2D7126A208E881C24574EB9D5DDB5C9
ants.dm C2822E8B300A2193E06F23F2033A68A3D6C01DDF32A4807D233752432BF4748B
```

The post-edit Focus manifest was
\`data/task8-cosmic-focus-manifest.json\`, SHA256
\`E480540ACA466296680CC9E4288276B3C56BD6E9D68C02010A077ACB9CF98988\`; it
recorded 11,261 source inputs, source-input digest
\`B4313E47157F7C1FD7F8DC5FCED3D2C9BDA5C8300F4148C03028946412532F77\`, and the
same inherited environment digest. The Focus input archive hash remained
\`BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F\`.

### Corrected Focus compile stop

One sandboxed launch attempted the exact Focus command but the runner's
ownership probe received \`Get-CimInstance : Access denied\` before it could
record process metadata. The compiler nevertheless orphaned PID 47628 with
conhost PID 33008; elevated WMIC command-line inspection authenticated that
tree, and the exact tree was stopped with
\`taskkill /PID 47628 /T /F\`. The runner's denied result is preserved under
\`data/task8-cosmic-focus-runner-sandbox-denied-compile\` (result SHA256
\`C2ACD9119F0D1CB30536DC89AA3ADA27C1293883915626D8B5266BCF174FDB58\`). This
was a launcher-permission boundary, not a source result, and was not counted
as the native compile evidence.

The exact corrected Focus command was then rerun outside the sandbox with the
same runner, argv, basename, cwd, and manifest:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-focused-gate-run.ps1 -Mode Compile -Case Focus -TimeoutSeconds 900
```

Native result:

```text
pid=6580
start_utc=2026-09-14T19:22:06.5502030Z
end_utc=2026-09-14T19:23:39.7368307Z
elapsed_seconds=93.2170006
timed_out=false
ownership=root-exact-retained
child_exit_code=0
descendant=PID 45972 conhost.exe, parent 6580, handle_cached=true
stdout_length=1102
stdout_sha256=5A8ADFCEB9F7455BA93FE286B45A405B8A008D67F4533019A23253F115E3B0EF
stderr_length=0
stderr_sha256=E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855
result_json_sha256=E9B466E8CDEE51707EABAD56FD803221D28B15D6E79D32C7D897AD5D33B49A06
compile_summary_sha256=ABCCA2EC8F5FC611D175A393B20CA3A61F3F5F01CE01213ABFC690D4E8D11A5F
DMB_length=62151124
DMB_sha256=5A75C029A4F3E95CE6DAAE81D5C7254776DA3189C44E403C865689E423714978
RSC_length=233897904
RSC_sha256=09AB7124645E600146B32DA6021529A0F3B1C91EA24AB2024556DC27EA45A9AA
```

The fresh native output had zero errors but four warnings: the three expected
TESTING/TG0001/loop-check configuration warnings, plus
\`code/game/objects/effects/spawners/random/_random.dm:76:warning (unused_var): spawned_loot: variable defined but not used\`.
The required acceptance set permits zero or one exact
\`code/game/objects/effects/decals/cleanable/ants.dm:27\` warning, not this
\`spawned_loot\` diagnostic. This is the first genuinely new compiler boundary
after G1/G2/G3. The fresh DMB and integer child exit are recorded, but the
compile gate is STOPPED on the unexpected warning. Focus runtime was not
attempted, and no warning policy, random spawner, cosmic-runes, or unrelated
source change was authorized.

### Gate accounting and reached checks

The ordered gate accounting at this stop is:

```text
focused_selected=4
focused_terminal=0
focused_PASS=0
focused_FAIL=0
focused_unreached=4
corrected_compile=STOPPED_UNEXPECTED_SPAWNED_LOOT_WARNING
focused_runtime=not_attempted
full289_selected=0
full289_terminal=0
full289_PASS=0
full289_FAIL=0
full289_unreached=0
normal_forged_debug=not_attempted
pinned_bootstrap=not_attempted
BUILD.cmd dm=not_attempted
BUILD.cmd dm -DTESTING=not_attempted
BUILD.cmd test=not_attempted
BUILD.cmd lint=not_attempted
```

At the reached boundary, these checks completed successfully:

```text
python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py
  Ran 107 tests in 13.288s; OK (107/107)
python -B tools/ci/check_raw_del.py
  Raw del policy passed.
git diff --check
  exit 0; no output
task8 focus residue scan: rg -n "TEST_FOCUS\(/datum/unit_test/apartment_" code modular_nova
  exit 1; no matches (clean; rg's no-match status)
claim residue scan: rg -n TASK8_CLAIM_PHASE code modular_nova
  exit 1; no matches (clean; rg's no-match status)
probe scan: rg -n task8-runtime-correction code modular_nova
  exit 1; no matches (clean; rg's no-match status)
```

### Cleanup, preservation, and residuals

The five exact temporary paths listed below were removed after validation:
`task8-runtime-correction-focus.dme`, `task8-runtime-correction-red.dme`,
`data/task8-focused-gate-run.ps1`, `data/task8-cosmic-manifest.ps1`, and
`data/task8-cosmic-archive.ps1`. Each was rechecked absent afterward; no other
path was deleted.

The four Focus outputs, both Focus manifests/input copies, comparison/R
archives, runtime logs, unit-test JSON, and the denied-runner evidence remain
preserved under \`data/task8-cosmic-*\` as authenticated source/user evidence.
\`tgstation.rsc.lk\`, all reports, inherited source/user evidence, and Task 9
files remain untouched. After the compile and policy checks, the only
authenticated task-owned temporary paths eligible for removal are the root
comparison DME inputs (\`task8-runtime-correction-focus.dme\` and
\`task8-runtime-correction-red.dme\`) and the task-local helper scripts
\`data/task8-focused-gate-run.ps1\`, \`data/task8-cosmic-manifest.ps1\`, and
\`data/task8-cosmic-archive.ps1\`; their evidence copies and manifests are not
removed.

Final status is \`STOPPED_AT_NEW_COMPILE_WARNING_BOUNDARY\`: the B/A/B
observer-input attribution, justified timing refinement, RED attribution,
authorized G1/G2/G3 edits, corrected native compile, exact warning, fresh DMB,
checks, and evidence preservation are recorded. Focus runtime, the frozen 289
matrix, normal forged-debug rejection, bootstrap, and all four BUILD gates
remain unreached. Task 8 remains incomplete and non-deployable until the new
warning boundary is independently diagnosed and an explicitly authorized
continuation is provided.

## Authoritative warning-policy continuation addendum (Luna, 2026-09-14)

This addendum records the warning-policy continuation from the `apartments`
worktree at `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. No apartment source,
external source, CI/build policy, Task 9 file, commit, push, merge, reset,
discard, or parent checkout was changed. The only implementation artifact
added by this continuation is the task-local `data/task8-warning-policy-run.ps1`.

### Runner and controls

The runner implements the prescribed `Controls`, `Compile`, `Classify`,
`Runtime`, `RuntimeReport`, and build-case paths. It records exact argv/cwd,
native process identity and handle, descendant ownership, separate streams,
raw diagnostics, terminal summaries, configuration/baseline identities, source
witnesses, pre/post inventories, binary hashes, and runtime binding. It rejects
compiler errors, compiler stderr, unknown/unparsed diagnostics, duplicates,
summary mismatches, protected/diff locations, and missing/nonzero/timeout
process state. It does not alter `-Werror` or suppress compiler output.

The pre-BYOND controls command was:

```text
powershell -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Controls
```

Complete pre-BYOND evidence is
`data/task8-warning-policy-controls/20260914T210518777Z`:

```text
status=PASS; compiler_launched=false; branch=apartments; head=ba753dfefccab2f4f489119f1bdc3f5b6047c50d
summary.json length=26949 sha256=4EE0216EA293D72FD47778CDFEDD226D7E286D4621ABFEDC377AED646A5A13C9
fixture-hashes.json length=7996 sha256=A181204F5310B3876972D41C9C700A4D18AF59C4A85669072DC9E0B613B265FE
```

Exit-0 passed as PID 26544, start `2026-09-14T21:05:18.8677348Z`, end
`2026-09-14T21:05:21.1348298Z`, elapsed 2.267095 seconds, integer exit 0,
root-exact-retained, handle 2920, stdout SHA256
`A653CD7EC65CF0E04C0D18D9EEC0C5B29162AF649D4838B89131BE02F845BAE8`, stderr
SHA256 `A9656845D6708014CCBB841C707D4AAAE78879AE5822DDEF0852ED3F67A8C03D`.
Exit-7 passed as PID 54108, start `2026-09-14T21:05:21.5885753Z`, end
`2026-09-14T21:05:23.4661680Z`, elapsed 1.8775927 seconds, integer exit 7,
root-exact-retained, handle 2972, stdout SHA256
`40B3D543B3A7B98787CD2FE148062A5AC84BF2D0C7A44B1CE603F461179F0545`, stderr
SHA256 `908A54E746605BCC7608784922F3726EBD4C0BAE4FC6C71DED983A145B24D917`.
Timeout passed as PID 42528, start `2026-09-14T21:05:23.7925703Z`, end
`2026-09-14T21:05:27.7604993Z`; it stopped/awaited child PID 12208
(`conhost.exe`, depth 1) then root PID 42528 (`powershell.exe`, depth 0).

The parser/evaluator accepted A=4, R=3, Random=4, permuted=4, omit-ants=3,
and omit-none=4, all `PASS_WITH_BASELINE_WARNINGS`. The supplemental no-BYOND
controls at `data/task8-warning-policy-controls/20260914T214754187Z` proved
task-owned `REJECTED_TASK_OR_DIFF`, outside `REJECTED_UNKNOWN`, duplicate
configuration `REJECTED_CONFIGURATION`, duplicate baseline `REJECTED_UNKNOWN`,
summary mismatch `REJECTED_COMPILER_SUMMARY`, compiler error
`REJECTED_COMPILER_ERROR`, stderr `REJECTED_PROCESS`, and finite unseen
classification `ACCEPTED_BASELINE_UNUSED`. Its summary SHA256 is
`F5B30AFB7F18FBF26EAB7BAAC06E2DD4F9B1C664CB113EDCD9B7BD63E4C56D73` and its
fixture-hashes SHA256 is
`DBFD06682B167AA8D723CAE12943FB3CF0B6EB7628D4A37F7EA15EFA9E052DE4`.
The finite witness was unchanged
`code/game/objects/effects/spawners/random/_random.dm:76`, raw SHA256
`22A80F3FBA0EB62DD48AE6CEF355053A39ECC9C13EAE556E66AF45346797F3F6`, raw/
HEAD/pre-task blob `3d77f9c158bde104b9160ae053b8d8bddcfb0c59`.

### Authoritative Focus compile

One wrapper-input preflight invocation did not launch BYOND. Three subsequent
native launches were discarded only for task-local evidence serialization
(empty redirected stderr, missing synthetic metadata, and banner parsing);
they changed no source and remain retained as evidence. The single final
authoritative compile gate was:

```text
powershell -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Compile -Case Focus -TimeoutSeconds 900
native_compile_attempts=4; authoritative_compile=1; preflight_no_launch=1
compiler=C:\Program Files (x86)\BYOND\bin\dm.exe
compiler_sha256=8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0
compiler_version=516.1687; pid=21040; child_exit_code=0; timed_out=false; process_completed=true
start_utc=2026-09-14T21:18:07.7906599Z; end_utc=2026-09-14T21:19:43.5224749Z; elapsed_seconds=95.731815
ownership=root-exact-retained; preflight_cim=true; handle_cached=true; handle_value=2976
stdout_length=1102; stdout_sha256=246F0364EC63C2171EECBF592C1200CC3DDCEC02517B5DB607BF923F4E57C371
stderr_length=0; stderr_sha256=E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855
source_inventory_pre=11270:8453FB780CCCEC1F127D8ABA94945270A82E1A603A090636A6E7A60B230BA27F
source_inventory_post=11270:8453FB780CCCEC1F127D8ABA94945270A82E1A603A090636A6E7A60B230BA27F
compiler_gate=PASS_WITH_BASELINE_WARNINGS; warning_count=4; error_count=0
```

Warnings were exactly the configured `_compile_options.dm:156`, `qdel.dm:26`,
and `world.dm:23` identities plus unchanged baseline
`code/game/objects/effects/spawners/random/_random.dm:76` `unused_var`
`spawned_loot`. The first three were `ACCEPTED_CONFIG`; the random-spawner
warning was `ACCEPTED_BASELINE_UNUSED` after bounded declaration/use/hash
witnessing (use lines 77, 81, 83, 85, 86, 90). No unseen external identity
remained in the real compile, so `Classify` was not needed.

The frozen wrapper was 369 bytes, SHA256
`BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`. The
fresh DMB was 62,151,124 bytes, SHA256
`5A75C029A4F3E95CE6DAAE81D5C7254776DA3189C44E403C865689E423714978`; the
fresh RSC was 233,897,904 bytes, SHA256
`090AE0AB6C5BBBBC18DC775E355705B370DEDE5EC58C3C93F4E388616665AC94`.
Evidence directory:
`data/task8-warning-policy-compile-focus-20260914T211756769Z`.

```text
result.json length=4846 sha256=AC7439F42634B5F35036D522C1757FAFCED46070CF2E3A2A684751AC2C6DF53D
compiler-gate.json length=8237573 sha256=047E3D2D6738FBBF4192B00873770F08095F199D43B60C20BB7C6E387FCAC89A
diagnostics.json length=10233 sha256=AD3FA91310F29CCFC08940CEE83BE8D9CE53CBCEBAAA14EB624EC418F471B04C
source-pre.json length=3047575 sha256=04CBD6D3AF627ACD8A38303F0E7CDA6E7AC35B7FA90D01C101CB640846227E24
source-post.json length=3047575 sha256=04CBD6D3AF627ACD8A38303F0E7CDA6E7AC35B7FA90D01C101CB640846227E24
index.json length=1974 sha256=EB1B17CB06359B3FD2A1AC83D21530960F48B2B6504B05DE3ACC5E0F946443B2
compile_runner_sha256=A55ECB6C096954239E0150EAD0DB7124EA74FB154D0B38EB4155851659E95CC0
```

### Focus runtime stop

Because the compile gate was accepted, the exact four-case runtime command was
launched once:

```text
powershell -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Runtime -Case Focus -TimeoutSeconds 1800
dreamdaemon=C:\Program Files (x86)\BYOND\bin\dreamdaemon.exe
dreamdaemon_sha256=D410D44CADE616CB5EF57A440A4C531EB5F6589EEB56211682D1CA6A10FF8999
pid=56024; start_utc=2026-09-14T21:20:42.7608135Z; end_utc=2026-09-14T21:30:22.6246629Z; elapsed_seconds=580.2092767
child_exit_code=-1; timed_out=false; process_completed=true; ownership=root-exact-retained; preflight_cim=true
handle_cached=true; handle_value=2660; descendants=0
stdout_length=0; stdout_sha256=E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855
stderr_length=0; stderr_sha256=E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855
```

The native command line was `dreamdaemon.exe task8-runtime-correction-focus.dmb
-close -trusted -verbose -params log-directory=task8-warning-policy-focus`.
After the first genuine apartment assertions appeared, read-only CIM matched
PID 56024 to that exact executable and start identity; it had no descendants.
The exact process was then stopped with `Stop-Process -Id 56024 -Force` so the
mandated focus failure boundary could be archived. No later gate was launched.

The four exact failures are preserved in
`data/task8-warning-policy-runtime-focus-20260914T212042377Z/runtime-logs/tests.log`:

```text
21:25:23.736 FAILURE #1: stable /datum/district_slot transaction must complete; failure=content_escrow_failed at apartment_anti_grief.dm:3484
21:25:28.242 FAILURE #1: expected content_escrow_failed == physical_preflight_failed; failure=content_escrow_failed at apartment_anti_grief.dm:3515
21:25:50.196 FAILURE #1: expected content_escrow_failed == runtime_detach_failed; failure=content_escrow_failed at apartment_anti_grief.dm:3553
21:26:21.154 FAILURE #1: expected plating == policy node at apartment_anti_grief.dm:7513
```

The machine runtime gate is rejected with `Selected=4`, `Terminal=0`,
`PASS=0`, `FAIL=0`, `Unreached=4`. Its reasons are absent
`data/unit_tests.json` output after the assertion stop, absent ordinary
shutdown marker, a runtime-error marker in the preserved logs, and
DreamDaemon status `-1`. The process result is length 2166, SHA256
`3A9C829ADB47C3D1357011EB3A99E7DDBE1DC2A30D5CD3A9365F784BC9ADA94`; the
runtime gate is length 5963, SHA256
`7FEE537568B3BBA1D67F16FFF9DBBB363A3F5A85A8661467DDA79920F8B063D`.
The copied `tests.log` is 1433 bytes, SHA256
`425CC2A13DCE47F8ABBE9B8648D4D02B650F95EE2D8664B4CEAAED144333B81C`; copied
`dd.log` is 108219 bytes, SHA256
`2B60D7551FE4C7E9B231ED275F74E80E53D8607851C3778EE1A7366A1CFC0E7C`.
The post-stop evidence/control-only repairs changed the current runner SHA256 to
`03782017163836D0E787A4315AE33ACF7B492372668C6CE5C03668C9B73D99FE`; the
runtime launch itself was bound to the accepted compile runner hash above, and
no relaunch was attempted after that evidence-only repair.

### Gate accounting and reached checks

```text
controls_pre_byond=PASS
controls_supplemental_no_byond=PASS
authoritative_focus_compile=PASS_WITH_BASELINE_WARNINGS (0 errors, 4 warnings)
focused_selected=4; focused_terminal=0; focused_PASS=0; focused_FAIL=0; focused_unreached=4
focused_runtime=STOPPED_AT_GENUINE_APARTMENT_ASSERTIONS
full289_selected=0; full289_terminal=0; full289_PASS=0; full289_FAIL=0; full289_unreached=0
normal_forged_debug=not_attempted
pinned_bootstrap=not_attempted
BUILD.cmd dm=not_attempted
BUILD.cmd dm -DTESTING=not_attempted
BUILD.cmd test=not_attempted
BUILD.cmd lint=not_attempted
```

Reached-boundary checks passed:

```text
python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py -> Ran 107 tests in 12.799s; OK (107/107)
python -B tools/ci/check_raw_del.py -> Raw del policy passed.
PowerShell parser check for data/task8-warning-policy-run.ps1 -> syntax_errors=0
git diff --check -> exit 0; no output
rg -n -F TEST_FOCUS(/datum/unit_test/apartment_ code modular_nova -> exit 1; no matches
rg -n TASK8_CLAIM_PHASE code modular_nova -> exit 1; no matches
rg -n task8-warning-policy code modular_nova -> exit 1; no matches
```

### Cleanup, preservation, and residuals

The accepted compile DME/DMB/RSC were copied to
`data/task8-warning-policy-compile-focus-20260914T211756769Z/outputs/` with
their recorded 369/62,151,124/233,897,904-byte hashes. The runtime dynamic RSC
was copied to
`data/task8-warning-policy-runtime-focus-20260914T212042377Z/outputs/` as
29,404,732 bytes, SHA256
`9697CEEA836F79992A48419A2C97CF5CD85F557AD9D251DB3093114684AD9F11`.
After verifying containment, non-reparse status, untracked ownership, and no
live native owners, only these exact root artifacts were removed:

```text
task8-runtime-correction-focus.dme
task8-runtime-correction-focus.dmb
task8-runtime-correction-focus.rsc
task8-runtime-correction-focus.dyn.rsc
task8-runtime-correction-focus.rsc.lk
task8-runtime-correction-focus.dyn.rsc.lk
data/logs/task8-warning-policy-focus/ (archived under runtime evidence)
```

The task-local runner, control evidence, all compile-attempt evidence,
accepted binary copies, runtime process/log evidence, this report, inherited
`task8-focused-gate-focus.dme`, `tgstation.rsc.lk`, cosmic archives/reports,
source/user evidence, and Task 9 files remain preserved. A final native CIM
query found no live `dreamdaemon.exe` or `dm.exe` process.

Final status is `STOPPED_AT_FOCUSED_RUNTIME_ASSERTION_BOUNDARY`: the machine
warning policy and controls are present and verified; the authoritative compile
is accepted with the unchanged external baseline warning; the exact four-case
Focus runtime exposed four genuine apartment assertions and was stopped with
evidence. The frozen 289 matrix, normal forged-debug runtime, pinned bootstrap,
and all four literal BUILD gates are unreached. Task 8 remains incomplete and
non-deployable pending the separate apartment runtime root fix and a newly
authorized continuation.

## 2026-09-14: bounded Astra Task A/B correction wave (Luna execution)

This continuation was run in `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`
on branch `apartments`, HEAD
`ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. The authorized scope was the
evidence-backed A/B batch only: the type-safe observer, real fixture cap-listener
lifecycle and cleanup, exact abort-operation context for its own tracker/lease
tuple, distinct displaced/restored verification states, and narrowly necessary
existing-case diagnostics/assertions. No preview/map/allocator/Task 9 or generic
qdel/move/turf/lease permission correction was made in this wave.

### Accepted Focus compile

Exact command:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Compile -Case Focus
```

Evidence directory: `data/task8-warning-policy-compile-focus-20260914T234411379Z/`.
Compiler: `C:\Program Files (x86)\BYOND\bin\dm.exe`, BYOND `516.1687`,
SHA256 `8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0`.
The compiler process PID was `37124`, started at
`2026-09-14T23:44:22.8854538Z` and ended at
`2026-09-14T23:45:55.6445035Z`; elapsed `93.0571506` seconds, exit `0`,
timeout `false`, with root-exact retained outputs and no descendants at stop.
The runner process started at `2026-09-14T23:44:22.5873529Z`; its recorded
compiler handle was `2960` and descendant conhost PID `54712`.

Compiler gate result: `Accepted=true`, `ErrorCount=0`, `WarningCount=3`.
The three unchanged configured baseline warnings were exactly:

```text
code/_compile_options.dm:156 #warn compiling in TESTING mode
code/__DEFINES/qdel.dm:26 #warn TG0001 qdel REFERENCE_TRACKING enabled
code/world.dm:23 warning (loop_checks): disabling loop_checks
```

No apartment/task-owned warning, compiler error, stderr, fatal/status failure,
or binary failure was present. Source inventory count was `11270`; pre/post
source digest was
`EA41127B0358F36876AF2D24A32194978183EB7580514DC19F2EBF2F9B1B6E3D`.
The final runner SHA256 was
`03782017163836D0E787A4315AE33ACF7B492372668C6CE5C03668C9B73D99FE`.

Fresh output hashes:

```text
task8-runtime-correction-focus.dmb 62162806 D4C44F063DF86CDC567550C993EBDAFD855EF6F722AB2DEDFD20E518FF3221BB
task8-runtime-correction-focus.rsc 233897904 348DB8545AF73B4DB7695815CB7082B28EFA3C0827011F309BF9A85759E48187
task8-runtime-correction-focus.dme 369 BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F
```

Evidence hashes:

```text
result.json         12826A95E2618B397686F63D32AC5AEEEE9B1F8D7A0AC0549F06DB2753FB9A50
compiler-gate.json  337D6A8FDE92669DDEC0C57A8B9D6BCB9D2240268DBD4C2180EFE5ACA73E850A
diagnostics.json    EFBB16563699691E4DDA8274A8E359FFB8D7FB2947B49387EEC15D2127D29069
source-pre.json     55A2F6ABC0CD81ECE3104636D72418D8F07EB251B75670850A3B4747CFF4C97B
source-post.json    55A2F6ABC0CD81ECE3104636D72418D8F07EB251B75670850A3B4747CFF4C97B
index.json          C7CA1B86CA8DC2005CC2A950D47FA7CF41D5A734CB73ECC9D62008860C06A7A7
```

### Focus runtime stop boundary

Exact command:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Runtime -Case Focus -TimeoutSeconds 1800
```

Runtime evidence directory: `data/task8-warning-policy-runtime-focus-20260914T234740135Z/`.
The runner session was `66496`; it was deliberately stopped with Ctrl+C at the
first new assertion boundary. The runner did not reach final serialization, so
there is no formal `result.json`, `data/unit_tests.json`, or persisted native
DreamDaemon PID; no DreamDaemon or compiler process remained after cleanup.

Native log timestamps were startup `2026-09-14 23:47:54.924` and first
assertion `2026-09-14 23:51:25.471`:

```text
FAILURE #1: Assertion failed: The nested-living success fixture must use the real SSapartments cap hooks, arrival barrier, and leased persistent-root tracker. at code/modules/unit_tests/~nova/apartment_anti_grief.dm:7522
```

Strict machine accounting is therefore `4 selected / 0 terminal / 0 PASS / 0
FAIL / 4 unreached`; observed assertion-log accounting is `1 FAIL / 3 not
reached`. The remaining three selected cases were not reached. This is the
first genuine new focused apartment assertion in this correction wave, so the
run stops here. The 289 matrix, normal forged-debug runtime, pinned bootstrap,
and all four BUILD gates were not attempted.

Preserved runtime log hashes:

```text
tests.log   326    6499AD2F11911F90DD30F5151A40F042D211DAD15A80BFF7D620E728BA3423A4
runtime.log 5049   4B9942279227071F8678306806D232B7C54C2E7675BC227CCED8969C3DAC8FDD
dd.log      92476  B3D04C535DA253265D23F8C856E6B2FB42F8B23B4997A849C46F55AD0CA1204A
```

The logs also preserve seventeen independent preview retained-claim messages,
eight expected retained unresolved escrows from post-physical fault fixtures,
and the pool-quarantine message at `2026-09-14 23:51:25.817`; these were not
attributed to this A/B correction and were not changed.

### Controls and static checks

Exact controls command:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Controls
```

Controls passed at `data/task8-warning-policy-controls/20260915T000140088Z/`:
process exit/timeout ownership controls `2/2`; parser acceptance fixtures
`6/6`; rejection fixtures `6/6`; unseen-baseline classification accepted.
The controls summary SHA256 is
`D046417781167A80A5E0633AD5ACF5D045BBF11BD1DB9FE9475193F61D77D46D`; fixture
hashes SHA256 is
`DBFD06682B167AA8D723CAE12943FB3CF0B6EB7628D4A37F7EA15EFA9E052DE4`.
Control timeout PIDs were PowerShell `21024` and conhost `54780`; both were
launched by the runner and terminated by the control, with no residual native
processes.

The task-local runner PowerShell parser check exited `0` with
`syntax_errors=0`. `python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py`
passed `107/107` (`Ran 107 tests in 13.131s; OK`).
`python -B tools/ci/check_raw_del.py` exited `0` with `Raw del policy passed.`
The apartment-specific focus/claim/probe residue scans found no matches, and
`git diff --check` exited `0`.

### Files and cleanup

The correction batch touched these source surfaces:

```text
code/modules/unit_tests/~nova/apartment_anti_grief.dm
modular_nova/modules/condo_apartments/code/apartment_autosave.dm
modular_nova/modules/condo_apartments/code/apartment_secure_reservation.dm
```

Final whole-file SHA256 values (including preserved inherited Astra changes)
are respectively
`F1C9411772A1604F55B962A74F80164B41FD22FFAA3505B40AE433923D4A95D7`,
`0379F9F49A70C28D10E1A9EDDDC4F3F1AB5BA0CCC2B1B767488FB5760280AE70`, and
`F8270C589264D938D641466454715E6EB31E316459D98DBE412717F5D184F85F`.

Accepted compile outputs were archived under the compile evidence directory;
runtime logs and `data/logs/task8-warning-policy-focus` were archived under the
runtime evidence directory. After containment/ownership checks, only these
root artifacts were removed:

```text
task8-runtime-correction-focus.dme
task8-runtime-correction-focus.dmb
task8-runtime-correction-focus.rsc
task8-runtime-correction-focus.dyn.rsc
task8-runtime-correction-focus.rsc.lk
task8-runtime-correction-focus.dyn.rsc.lk
data/logs/task8-warning-policy-focus/
```

Inherited focus DME, `tgstation.rsc.lk`, all archived evidence, reports,
unrelated dirty files, and Task 9 files remain. No commit, reset, discard,
merge, push, or worktree operation was performed.

Final status: `STOPPED_AT_NEW_FOCUSED_RUNTIME_ASSERTION_BOUNDARY`.
The accepted compile and infrastructure checks do not satisfy the runtime
gate; Task 8 remains incomplete and non-deployable pending a separately
authorized correction for the new fixture-capability assertion.

## 2026-09-15: bounded fixture-capability correction (Luna continuation)

This continuation ran in
`C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra` on branch
`apartments`, preserving the inherited Astra worktree and Task 9 files. The
only source correction made here was the requested Boolean normalization:

```diff
 /datum/component/apartment_persistence_tracker/proc/has_unload_lease_state()
-        return unload_escrow_ref || !isnull(unload_lease_id) || !isnull(unload_lease_phase)
+        return !!(unload_escrow_ref || !isnull(unload_lease_id) || !isnull(unload_lease_phase))
```

The existing exact lease, receipt, authority, setup, and cleanup checks were
left intact. In particular, the `== TRUE` assertions at
`code/modules/unit_tests/~nova/apartment_anti_grief.dm:7521` and `:7576-7577`
and the strict production `!= TRUE` check at
`modular_nova/modules/condo_apartments/code/apartment_secure_reservation.dm:2395`
were not weakened or changed. No fixture hook, preview, map, allocator, or
Task 9 change was made.

### Controls

Exact command:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Controls
```

Evidence directory: `data/task8-warning-policy-controls/20260915T003212303Z/`.
The runner started at `2026-09-15T00:32:17.3168442Z` and completed at
`2026-09-15T00:33:23.7020969Z`, exit `0`. Process controls passed `2/2`:
`control-exit-0` exit `0`, `control-exit-7` exit `7`, and the timeout control
timed out as expected. The timeout stop records were conhost PID `13344`,
started `2026-09-15T00:32:17.3520301Z`, and Windows PowerShell PID `38296`,
started `2026-09-15T00:32:17.3168442Z`; both were stopped and awaited by the
runner, with no residual native process.

Parser acceptance was `6/6` (`parser-A`, `parser-R`, `parser-Random`,
`parser-permuted-order`, `parser-omit-ants`, and `parser-omit-none`). Mutation
rejection fixtures passed `6/6`; the separate stderr process-rejection fixture
also rejected as `REJECTED_PROCESS`, yielding seven recorded reject labels in
the evidence. Unseen-baseline classification was accepted as
`ACCEPTED_BASELINE_UNUSED`. Summary result is
`PASS`, summary SHA256
`321AC3738D2EC722C8F50646582CF434709A3DE8E8F0317EC305FD2A54B0CB44`, and
fixture-hashes SHA256
`DBFD06682B167AA8D723CAE12943FB3CF0B6EB7628D4A37F7EA15EFA9E052DE4`.

### Focus compile

Exact command:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Compile -Case Focus -TimeoutSeconds 900
```

Evidence directory: `data/task8-warning-policy-compile-focus-20260915T003334923Z/`.
The compiler was `C:\Program Files (x86)\BYOND\bin\dm.exe`, BYOND `516.1687`,
SHA256 `8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0`.
Compiler PID `60752` started at `2026-09-15T00:33:46.9489631Z` and ended at
`2026-09-15T00:35:23.7448391Z`; elapsed `97.1522791` seconds, child exit `0`,
timeout `false`, with descendant conhost PID `49428`. The compiler gate was
`PASS_WITH_BASELINE_WARNINGS`, `Accepted=true`, `ErrorCount=0`,
`WarningCount=3`. The three unchanged configured warnings were:

```text
code/_compile_options.dm:156 #warn compiling in TESTING mode
code/__DEFINES/qdel.dm:26 #warn TG0001 qdel REFERENCE_TRACKING enabled
code/world.dm:23 warning (loop_checks): disabling loop_checks
```

Input DME length/SHA256: `369` /
`BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`.
Source inventory was `11270` files before and after, with digest
`129B30F7F4AC1ABC0709DBDF54EF8DC032F145995E204A29F5F37321F855C3AA`.
Archived output sizes and hashes are:

```text
task8-runtime-correction-focus.dme 369        BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F
task8-runtime-correction-focus.dmb 62162814  B9425B40B1D3F71BC4EF23CA68968B18F3958CEF7DED6E74E79D0A6116DD2537
task8-runtime-correction-focus.rsc 233897904 F59F1DE105DC9B7B4CC9604182582CBA18DB16022E44C1F5E08F54B658273ECF
```

Evidence file hashes are:

```text
result.json         D4BEEBA7D74F4C5CCE7A77AB7A85AFA21307C5BEC9B8E0BC0C8CDEFE528BB0B
compiler-gate.json  4BBFBC7E21A3FAA9E6BBD0CE1667146282A4A733641C8C932771A6F3083351A6
diagnostics.json    10B4E92232F1804187145ABAC54A8EB4FB5200B7BDA4CBBDFD5FE9F264300E5D
source-pre.json     0FDCA181689540757B6661172B121AB070A36B4146FAC27E183935447E978916
source-post.json    0FDCA181689540757B6661172B121AB070A36B4146FAC27E183935447E978916
index.json          69836C7DBDE4B03BBC416217F2E24955D663C231CE12F5267F149BAD6534EA9C
```

The exact `result.json` SHA256 is
`D4BEEBA7D74F4C5CCE7A77AB7A85AFA21307C5BEC9B8E0BC0C8CDEFE528BB0B`.

### Focus runtime and stop boundary

Exact command:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Runtime -Case Focus -TimeoutSeconds 1800
```

Evidence directory: `data/task8-warning-policy-runtime-focus-20260915T003627651Z/`.
DreamDaemon was
`C:\Program Files (x86)\BYOND\bin\dreamdaemon.exe`, SHA256
`D410D44CADE616CB5EF57A440A4C531EB5F6589EEB56211682D1CA6A10FF8999`.
PID `18084` started at `2026-09-15T00:36:28.0294806Z` (runner start
`2026-09-15T00:36:27.6902506Z`) and ended at
`2026-09-15T00:45:20.5817554Z`; elapsed `532.8915048` seconds, child exit
`60672`, timeout `false`, process complete `true`. No descendants remained.

The four selected test bodies all serialized terminal status `0`:

```text
selected 4 / terminal 4 / PASS 4 / FAIL 0 / unreached 0
/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary
/datum/unit_test/apartment_unload_transaction_order
/datum/unit_test/apartment_unload_transaction_preflight_failure
/datum/unit_test/apartment_unload_transaction_post_physical_failures
```

This is not an accepted runtime pass. The gate is
`REJECTED_RUNTIME`, `Accepted=false`, because `dd.log` contains `24` runtime
error markers and DreamDaemon exited nonzero (`60672`). The repeated error is
a fixture/environment incompatibility recorded independently of the
lease-state assertion:

```text
Tried to add /datum/component/burning to an atom (/obj/structure/decorative) that does not use atom_integrity!
Incompatible /datum/component/burning assigned to a /obj/structure/decorative!
```

`Shutdown complete` is present in `dd.log` at line `1495`. `unit_tests.json`
is length `657`, SHA256
`994959404706670C5AFD0D2779C5D36C4AC3BB86A083B72CC744B7318F2BA9DF`, and the
runtime evidence hashes are:

```text
result.json       CAAC40076C6A782A87AC51F1EBB44BDD3B654CDAF07304AAC9BFCA4611338BCD
runtime-gate.json 9AE726B0AD9EC4C3EA975737E0FF8BAC828BB7C4EB503D1345F397F0A287A2BA
tests.log         78       82B3591821E66472903B2DDD3D2BF83C774DA51AC18FEDF584ABAD8F26F438A9
runtime.log       5324     F1595E72C7ADFDAB3AFC4FD1B01E2CA7C88AA1A9AD55355334AE60096E4B62AA
dd.log            105777   74289321FB16B9A2C734A9B7E2A34E0C5D9843C3974AD012C28565D6A9F780FA
clean_run.lk      10       80587217FC582EBB6CBA647BB021E9A749F89A0474642DECCBF1E04C4991DAC7
```

The prior raw-log accounting is corrected here. The latest pre-fix raw log
was observationally `3 PASS / 1 FAIL`, with strict persisted-suite accounting
`4 selected / 0 terminal / 0 PASS / 0 FAIL / 4 unreached` because no terminal
JSON was persisted; its exact canonical observed terminals were
`4 selected / 4 terminal / 3 PASS / 1 FAIL / 0 unreached`, not `1 FAIL / 3
unreached`. The fresh post-fix run has four terminal status-zero JSON bodies,
but the runtime gate is rejected by the independent runtime/status evidence;
it must not be reported as an accepted four-pass suite.

### Checks, cleanup, and residuals

`python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py`
passed `107/107` (`Ran 107 tests in 14.054s; OK`). The canonical whole-source
`python -B tools/ci/check_raw_del.py` completed exit `0` with
`Raw del policy passed.`. Strict helper/contract scans confirmed the three
preserved `== TRUE`/`!= TRUE` assertions and the normalized producer. The
task-specific `TEST_FOCUS(/datum/unit_test/apartment_...)`,
`TASK8_CLAIM_PHASE`, and `task8-warning-policy` residue scans had no matches;
`git diff --check` exited `0`.

The exact generated roots removed after containment, untracked-ownership, and
non-reparse checks were:

```text
task8-runtime-correction-focus.dme
task8-runtime-correction-focus.dmb
task8-runtime-correction-focus.rsc
data/logs/task8-warning-policy-focus/
```

The compile output archive remains under
`data/task8-warning-policy-compile-focus-20260915T003334923Z/outputs/`; the
complete runtime log archive remains under
`data/task8-warning-policy-runtime-focus-20260915T003627651Z/runtime-logs/`.
Compiler PID `60752` and DreamDaemon PID `18084` exited naturally; control PIDs
`13344` and `38296` were stopped/awaited by the controls. A duplicate raw-delete
probe PID `44588` was terminated only after exact process attribution, while
the retained raw-delete PID `13216` completed naturally. No native compiler,
DreamDaemon, or raw-delete process remains.

The runtime gate is the first new evidence boundary after the Boolean
normalization: the four focused bodies reached terminal status, but the
independent 24-error/exit-60672 runtime gate is rejected. The frozen 289
matrix, normal forged-debug runtime, pinned bootstrap, and four BUILD gates
were not attempted. Preview retained claims (`17`), unresolved fault escrows
(`8`), and pool-quarantine messages (`3`) remain preserved residual evidence;
they were not changed or attributed to this one-line correction. Task 8
remains incomplete and non-deployable. Source change ownership for this
continuation is limited to
`modular_nova/modules/condo_apartments/code/apartment_autosave.dm`.

## 2026-09-15: Dragon's Lair fake-lava correction continuation (Astra)

This bounded continuation ran in
`C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra` on branch
`apartments`. Unrelated inherited changes and Task 9 files were preserved. The
only production-content change in this continuation is the eight-assignment
`resistance_flags = 1` correction in
`modular_nova/modules/condos/_maps/apartment_dragonslair.dmm`; the task-local
runner was strengthened for strict runtime evidence and controls. No fake-lava
type, burning component, `uses_integrity`, preview allocator, pool behavior,
runtime allowance, fixture assertion, or Task 9 source was changed.

### Static RED/GREEN content witness

Exact source check commands:

```text
git rev-parse HEAD:modular_nova/modules/condos/_maps/apartment_dragonslair.dmm
git hash-object modular_nova/modules/condos/_maps/apartment_dragonslair.dmm
git diff --numstat -- modular_nova/modules/condos/_maps/apartment_dragonslair.dmm
```

The HEAD blob is `8fe16822a472dfa2adc3a5cbbfc8eadffc1bb3d0`; the corrected
working-tree blob is `5a4b40ed2eb72b78341713e289e412bf8511125c`, and the current
file SHA256 is
`4414D65C73924B510886516837A510DAAA2EA14FF019D1A3B23BF0AEE7FCA3B0`.
`git diff --numstat` is exactly `8 0` for this DMM. The four case-sensitive
palette entries each contain exactly two direct `/obj/structure/decorative`
objects, one `/turf/open/lava/fake`, two `uses_integrity = 0` settings, and two
new `resistance_flags = 1` settings. The six affected Dragon's Lair local
coordinates are `zt:(3,23),(15,23)`, `MD:(4,23)`,
`Oj:(5,23),(17,23)`, and `yt:(16,23)`: six tiles and twelve objects. The diff
contains no changed geometry, ordering, names, visuals, density, or integrity
field.

### Controls

Exact command:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Controls
```

Evidence: `data/task8-warning-policy-controls/20260915T021008974Z/`.
The first controlled process started at `2026-09-15T02:10:09.0770917Z`; the
control summary completed at `2026-09-15T02:11:16.9180603Z`, exit `0`, and its
summary SHA256 is
`94F6034D9080D8F9186CF874E4AB38A3F771921AAED545EDC99D5B757E13EE8A`.
Process controls passed `2/2`: exit-0 PID `36112`, native exit `0`, and exit-7
PID `2488`, native exit `7`, both with exact retained root ownership and
complete streams. The timeout root PID `6340` and owned conhost PID `10836`
were stopped and awaited (`2` stop records, `0` descendants); all control
PIDs exited.

The stable warning parser accepted `6/6` acceptance fixtures and rejected
`7/7` compiler mutation fixtures; finite unseen external baseline
classification was accepted. The runtime-gate controls recorded one baseline
acceptance and `12/12` independent mutation rejections: missing, null, and
string status; duplicate root key; duplicate and extra DD terminals; stale
JSON and clean marker; missing required log; incomplete stream; failed
ownership; and native status `60672`. Runtime control summary SHA256 is
`07DC25EC3EB7F17DDA92FC556C2A2C7C016F54C9C17186C425C9F70A1D5191F6`; the
existing compiler fixture-hashes SHA256 is
`DBFD06682B167AA8D723CAE12943FB3CF0B6EB7628D4A37F7EA15EFA9E052DE4`.

The archived pre-correction run was also evaluated by a temporary offline
control command without modifying its raw files:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-archive-controls.ps1
```

The temporary script was removed after the run; its preserved evidence is
`data/task8-warning-policy-archive-controls-20260915T024307940Z/`, summary
SHA256 `D177431E8E341BBA90A762C6D94A21D8AF5B7613A690C0242D92AE93814C3F6D`.
Against the archived `20260915T003627651Z` raw logs, forcing native status to
zero still rejected with raw-engine `1`, preview `1`, and pool `1` issue
groups; removing only copied engine-error lines still rejected with raw `0`,
preview `1`, and pool `1`. The archived `60672` status and raw files were not
altered.

### Focus compile

Exact command:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Compile -Case Focus -TimeoutSeconds 900
```

Evidence: `data/task8-warning-policy-compile-focus-20260915T021140747Z/`.
Compiler PID `57208` started at `2026-09-15T02:11:51.5638663Z` and ended at
`2026-09-15T02:13:36.7917583Z` (105.227892 seconds), child exit `0`, timeout
`false`; its observed conhost descendant was PID `50412`. The gate is
`PASS_WITH_BASELINE_WARNINGS`, accepted `true`, `0` errors and exactly `3`
unchanged configuration warnings. Runner SHA256 is
`09C20FFC7A7AA376B2A6528DBCC91A15193C64F0AE36A5DD01B5D54ECB85C692`.

The generated input is `369` bytes with SHA256
`BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`.
Source inventory is `11270` files before and after, digest
`C04B04DBD25A0E263B1F7D7A23E3FA299D52F8FED82EBD1B8F0E3E2FEEE944D3`.
The fresh DMB is `62162814` bytes, SHA256
`B9425B40B1D3F71BC4EF23CA68968B18F3958CEF7DED6E74E79D0A6116DD2537`; the
fresh RSC is `233897904` bytes, SHA256
`3433445CAFF693D8D0FFAD3AB0ACE2ABA6B041B1965BACB078E3775031F1E16F`.
`compiler-gate.json` SHA256 is
`161F94B92F73CEE11CC1CF1C370C6118D028263370201C82B96176BF2D75D4C5`, and
`index.json` SHA256 is
`97075C1C4F2C2F6012A4D35E35743D67F37741093FF3DC127569F7B431011416`.

### Focus runtime

Exact command:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Runtime -Case Focus -TimeoutSeconds 1800
```

Evidence: `data/task8-warning-policy-runtime-focus-20260915T021430918Z/`.
DreamDaemon PID `10268` started at `2026-09-15T02:14:31.0800302Z` and ended at
`2026-09-15T02:23:25.6477493Z` (534.5677191 seconds), completed naturally
without timeout or stop records. Native child status is `61584` (nonzero;
cause unknown and still a hard failure). Exact executable identity, cached
handle, CIM preflight, root ownership, complete streams, zero stderr, and zero
remaining descendants were recorded. `Shutdown complete` is present in
`dd.log` line `883`; `clean_run.lk` is exactly 10 bytes (`Success!` plus CRLF),
SHA256 `80587217FC582EBB6CBA647BB021E9A749F89A0474642DECCBF1E04C4991DAC7`,
fresh at `2026-09-15T02:23:17.8917578Z`.

The strict runtime gate is `REJECTED_RUNTIME`, accepted `false`, with machine
accounting `4 selected / 4 persisted / 4 observed / 4 PASS / 0 FAIL / 0
unreached`. The four canonical DD terminals are at `dd.log` lines `584`,
`588`, `594`, and `598`; all four JSON statuses are numeric zero and agree.
The raw burning-component/runtime-error marker count is now `0`, proving the
eight map assignments removed the original fake-lava incompatibility path.
This mechanism result is not an accepted suite because three independent gate
issues remain:

```text
REJECTED_RUNTIME: preview-release retention or withheld claim evidence (17 lines, runtime.log 7-23)
REJECTED_RUNTIME: reservation-pool quarantine/refusal evidence (3 lines, runtime.log 32-34)
REJECTED_PROCESS: DreamDaemon native status is missing, noninteger or nonzero: 61584
```

The eight intentional escrow records remain separately recognized at
`runtime.log` lines `24-31`, with exact reviewed owner/phase/reason and
`DisposalAssertion=true`. Required logs were present and readable. Archived
hashes are:

```text
result.json          2162       50E7964DED6E6289980D3013B62E035B39749270C1F4D8AC2CED93B76405079D
runtime-gate.json    4750260    A0BD3C2EFE85A07271C1C991695E6A546BA08A1A776A8BCD39892D5A7DB1C0D9
runtime-report.json  92637      9B329C77626A1C943A434D8A617B0FAE23D028DB1B59D130A11A2BA43CADD2EA
unit_tests.json      657        994959404706670C5AFD0D2779C5D36C4AC3BB86A083B72CC744B7318F2BA9DF
unit_tests.pre.json  657        994959404706670C5AFD0D2779C5D36C4AC3BB86A083B72CC744B7318F2BA9DF
runtime-inputs-before.json 11130 019FFFCA604E3A61C321CB259DD554D39BB22C5ACD32154B2C68AC269639D271
runtime-inputs-after.json  11130 48DC098B363FDBBF6EDDD6C82279401AAF5C8CF4D5E3EC0FFF1BD26B21FDAF88
dd.log               51800      305225C3F1E29D671585981203D8E4A866241DEC6F3EFF9F43C48B27576E0FE2
runtime.log          5332       D06C3582D60EA458B0767F56284A7249BDE40BEBBF1963ECCF7231B1AF9B4C64
tests.log            78         F5B8FDD98204164799A1A9F7FC5AEE31E348562C9960496558FC340CE21890BD
game.log             14053      12992866EB3A20BE4BAB5D41CE2FE8E9DE1181666658673F91D866923D5D6A5B
clean_run.lk         10         80587217FC582EBB6CBA647BB021E9A749F89A0474642DECCBF1E04C4991DAC7
```

The before/after runtime snapshots each have `3` static files, `19` cache
files, and zero snapshot issues. The Dragon's Lair candidate key
`data/condo_previews/apartment_dragonslair-bc08378e0f831f0c25d6ec988feb9e44.dmi`
was absent before and after; no cache file was deleted, prepopulated, or
changed. The relevant map MD5 is
`bc08378e0f831f0c25d6ec988feb9e44`.

The post-process binding command was:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode RuntimeReport -Case Focus
```

It exited `71`, produced `runtime-report.json` above, and bound the report to
the original compile archive
`data/task8-warning-policy-compile-focus-20260915T021140747Z/` and its exact
`compiler-gate.json`, reproducing the same `4/4/4/4/0/0` accounting and three
hard issues. It did not relaunch DreamDaemon.

### Checks, cleanup, and stop boundary

Exact final checks and results:

```text
python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py  -> 107/107, OK
python -B tools/ci/check_raw_del.py                                         -> exit 0, Raw del policy passed.
PowerShell parser check of data\task8-warning-policy-run.ps1               -> syntax_errors=0
rg --no-ignore -n "TEST_FOCUS\(/datum/unit_test/apartment_" code modular_nova -> exit 1, no matches
rg --no-ignore -n TASK8_CLAIM_PHASE code modular_nova                         -> exit 1, no matches
rg --no-ignore -n task8-warning-policy code modular_nova                      -> exit 1, no matches
git diff --check                                                            -> exit 0
```

After exact containment/non-reparse checks and confirmation that all launched
PIDs had exited, these task-owned live artifacts were removed:
`task8-runtime-correction-focus.dme`,
`task8-runtime-correction-focus.dmb`,
`task8-runtime-correction-focus.rsc`,
`data/logs/task8-warning-policy-focus/`, the temporary archive-control script,
and its temporary debug-control root. Compile, runtime, standard-controls,
and archive-control evidence directories remain preserved, as do
`task8-focused-gate-focus.dme`, `tgstation.rsc.lk`, inherited unrelated
changes, and Task 9 files. No native compiler, DreamDaemon, control, or
raw-delete process remains.

The map-error group is green (`0` burning/runtime-error markers), but the
focused runtime gate stops at the new independent cleanup/status boundary:
preview claims `17`, pool refusals `3`, and native exit `61584`; the earlier
archived exit `60672` remains separately unexplained. The frozen 289 matrix,
normal forged-debug runtime, pinned Bun bootstrap, and all four BUILD gates
were not attempted. No correction loop or warning churn loop is authorized by
this evidence. Task 8 remains incomplete and non-deployable.

## 2026-09-15: Terminal cleanup and strict accounting continuation (Luna)

This bounded continuation ran in
`C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra` on branch
`apartments` at HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. Inherited
working-tree changes and Task 9 files were preserved. The implementation scope
was limited to exact terminal cleanup ownership, correlated TASK8_EVENT
accounting, same-handle native status validation, and observation-only first
preview-guard attribution. No preview retry, guard bypass, text allowlist,
map/allocator correction, or Task 9 change was made.

### Bounded implementation

- `code/modules/unit_tests/~nova/apartment_anti_grief.dm`: captured exact
  test-owned actors, persistent roots, reservations and escrow identities;
  disposed actors/roots before guarded reservation release; checked every
  fail-safe cleanup result and terminal absence; retained failed identities;
  emitted begin/expected-fault/retained/resolved/terminal witnesses and a
  final witness after all teardown.
- `code/modules/unit_tests/~nova/apartment_task8_pool.dm`: bound the preview
  diagnostic to one operation identity and observed its exact release guard
  state without accepting a failed release.
- `modular_nova/modules/condos/condo_preview.dm`: added narrow UNIT_TESTS
  observations for the first preview allocation/release rejection. The
  unknown first predicate remains an evidence boundary; no production retry or
  normalization was introduced.
- `code/game/world.dm`: placed the final witness before the clean marker.
- `data/task8-warning-policy-run.ps1`: strict schema/RunId/sequence/identity/
  footprint parser; selection-aware escrow declarations; independent
  `SourceBoundCasePassInference` and measured `CorrelatedTerminalDisposal`;
  rejection of unknown/unpaired/early/duplicate events and raw retention;
  same-handle `WaitForSingleObject`/`GetExitCodeProcess` DWORD-to-Int32 bit
  validation; parser, runtime mutation, process and native-status controls.
  Final runner SHA256 is
  `FAD1462BFFEBDD98D2EFC86B24A9AF30F96BA6FAE8B93144C48DF950031690D0`.

### Stable controls

Exact command:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Controls
```

The final controls evidence is
`data/task8-warning-policy-controls/20260915T050916274Z/`, completed at
`2026-09-15T05:10:27.0395895Z`, status `PASS`. Its `summary.json` is
`104747` bytes, SHA256
`DFC26A4B5B707FD6550FAA67197CCACBBE9C9070AFA88D8BDA67A43E8FF0186D`;
`runtime-gate-summary.json` is `43157` bytes, SHA256
`BA84C7CA9874F27825ABCB0FD799855F33DD5752015922305CB9477BB7B5E18F`; and
`fixture-hashes.json` is `7868` bytes, SHA256
`DBFD06682B167AA8D723CAE12943FB3CF0B6EB7628D4A37F7EA15EFA9E052DE4`.
The three process rows were: exit-zero PID `4080`, started
`2026-09-15T05:05:58.2753902Z`, ended `2026-09-15T05:05:59.9825697Z`,
native `0`; exit-seven PID `11296`, started `2026-09-15T05:06:00.5117664Z`,
ended `2026-09-15T05:06:01.9302796Z`, native `7`; and timeout PID `22816`,
started `2026-09-15T05:06:02.2942445Z`, stopped/awaited at
`2026-09-15T05:06:05.4936455Z`, with two stop records and no descendants.
All three had the expected strict outcomes, native handle/API/bit checks, and
complete ownership accounting.

Controls accepted parser fixtures `6/6`, rejected compiler mutations `7/7`,
and accepted the finite unseen-baseline classification. Runtime-gate controls
were `27` fixtures: baseline `1` accepted and `26` independent mutations
rejected, including event ordering/identity/RunId/final-witness/terminal-
survivor, preview-retention, pool-refusal, status, ownership, stream and
freshness mutations. Native-status controls were `14`: zero `1` accepted and
`13` missing/nonzero/mismatched/nonterminal/type-incomplete cases rejected.

### Focus compile and runtime evidence

The strict-parser implementation compiled before the final observation-only
preview instrumentation:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Compile -Case Focus -TimeoutSeconds 900
```

Evidence: `data/task8-warning-policy-compile-focus-20260915T043230144Z/`.
Compiler PID `32192` started `2026-09-15T04:32:41.5372116Z` and ended
`2026-09-15T04:34:12.7508556Z`; child/native status `0`, wait `0`, API
`true`, bits match `true`. DM `516.1687` accepted `0` errors and `3`
unchanged configuration warnings. The source inventory was `11270` files
with equal pre/post digest
`F2BC53D5C4B9F63400119C7BB926528ABE9262582C6ED40FA41DE3ECA1914D68`.
`compiler-gate.json` is `8231306` bytes, SHA256
`527B89741E266552838053F26BE7EE6E2CBE2D9139B8B706A4777F576BAFDF55`;
`index.json` is `1974` bytes, SHA256
`A1AAAA72E1E2D230B5AEC8DDA1403E6162D4771626FDC1F90C5CD84C5DAB6750`; and
`result.json` is `4424` bytes, SHA256
`0AB3678EE48E9D63348E24697F94D6AC03E9B48048431A368EF37DCBFA0057C8`.

The exact four-case Focus runtime used that accepted binary:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Runtime -Case Focus -TimeoutSeconds 1800
```

Evidence: `data/task8-warning-policy-runtime-focus-20260915T043511140Z/`.
DreamDaemon PID `60396` started `2026-09-15T04:35:11.3044634Z` and ended
`2026-09-15T04:39:55.7466662Z` after natural completion, with native DWORD
`11200` (`0x00002BC0`), managed `11200`, wait `0`, API `true`, and matching
bits. Machine test accounting was `4 selected / 4 persisted / 4 observed /
4 PASS / 0 FAIL / 0 unreached`; this is not an accepted runtime because the
independent cleanup/status evidence rejected it.

The event stream had RunId
`75e036bca26946f3bdfd961cb7664886`, sequences `1..98`, `98` events and `27`
operation chains. Correlations were exact: preview claims `preview-1` through
`preview-17` each ended `begin -> expected_fault -> retained` and were
rejected; pool fixtures `fixture-18` and `fixture-27` each ended
`begin -> resolved -> terminal`; escrow operations `escrow-19` through
`escrow-26` each ended `begin -> expected_fault -> retained -> resolved ->
terminal` with all `8/8` declared branches and terminal assertions; and the
single final witness `final-28` was sequence `98` with
`final=true,fixture_terminals=10`. Raw escrow count was `8`, raw preview
retention count `17`, raw pool-refusal count `0`. The measured escrow
correlation is independent of the case PASS bit; the eight escrow chains are
terminally correlated while the overall runtime remains rejected by the
preview chains and native status.

Archived runtime hashes: `result.json` `2692` bytes,
`4DBB75AA9544FD1650273F6735E46BE254A698E29B54DCCD4D3D0E12FF7A3D3C`;
`runtime-gate.json` `6029859` bytes,
`E6B3106D11AEDB835DB7FD908F3B187A0258A44D897C35A2255FC6009FAB01EC`;
copied `runtime.log` `50164` bytes,
`93EE57ED49196A851A996D0E56FF9106A4EB93EEB07AA6A4E7491AECF12391FA`;
`dd.log` `43689` bytes,
`44422AE1C7DFFEFABEC625A9A500524963B58F9CCFB28EDD8014EAF519F1AB78`;
`tests.log` `78` bytes,
`291988AB086BE6686179241D654E4B0945113CA2C23D06B4B9AAC3A70FC5645B`;
`game.log` `12708` bytes,
`376FA3462E3EAF59C1BE20B7C5B33164107AAD834C3DC2C2B5ACBD1567C17ABD`;
and `clean_run.lk` `10` bytes,
`80587217FC582EBB6CBA647BB021E9A749F89A0474642DECCBF1E04C4991DAC7`.

The mandated post-process binding was rerun against the preserved raw runtime
after the strict parser's independent escrow-correlation correction:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode RuntimeReport -Case Focus
```

It exited `71`, launched no compiler or DreamDaemon, and wrote
`runtime-report.json` in the same runtime archive. The report is `1372311`
bytes, SHA256
`C4CE4378C8F7EE786ECE65CA57A93C7618B679DFF51829FEC5C07F8070A66425`.
The final runner hash bound in that report is
`FAD1462BFFEBDD98D2EFC86B24A9AF30F96BA6FAE8B93144C48DF950031690D`.
Re-evaluation remains `Accepted=false` with `70` issues, while the measured
escrow evidence is independently `SourceBoundCasePassInference=true` and
`CorrelatedTerminalDisposal=true` (`8/8` exact branches); preview retention
remains `17`, pool-refusal text remains `0`, and native status remains the
genuine nonzero `11200`.

### Final compile boundary, checks and cleanup

After adding the narrow first-preview-predicate observations, the same Focus
compile was rerun:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Compile -Case Focus -TimeoutSeconds 900
```

Evidence: `data/task8-warning-policy-compile-focus-20260915T044638026Z/`.
Compiler PID `35736` started `2026-09-15T04:46:49.4737096Z` and ended
`2026-09-15T04:48:18.8639486Z`; child/native status `-1` / `0xFFFFFFFF`,
wait `0`, API `true`, bits match `true`. The gate was
`REJECTED_COMPILER_ERROR`, with `1` compiler error and `3` unchanged
configuration warnings: `code/game/machinery/status_display.dm:345: error:
header_regex.Find: invalid variable`. This file is unrelated and unmodified
by this continuation. Source inventory remained `11270` files with equal
pre/post digest
`FAB50FE0BC83B612C551CFBA2F2CB6E5047B653803581A51C9937FF36B62223A`.
`result.json` is `4523` bytes, SHA256
`A0DF2FC6ABCB6A27A52EEE7513DE2ED27752BB196D5F7050E471958DB0F42A22`;
`compiler-gate.json` is `8235528` bytes, SHA256
`CEF4B26457BA456773909EDF3A4B7003CDFFDB02DBF74B1F7F8396E05FC013A9`;
and `index.json` is `1627` bytes, SHA256
`E89B3E4524318956C0D35800B7851798386C16819973504F6342F040089B0F19`.
This genuine unrelated compile boundary stops the continuation; no runtime
was launched from this failed compile and no fix loop followed.

Final checks were: PowerShell parser `syntax_errors=0`; raw-delete unit suite
`107/107`, `OK`; whole-source `python -B tools/ci/check_raw_del.py` completed
without a policy diagnostic; focus/claim/probe scans all returned exit `1`
with no matches; and `git diff --check` returned `0`. The first non-escalated
control attempt was rejected by sandbox native-handle access; the final
escalated controls above are the accepted control evidence. PIDs `32192`,
`35736`, `60396`, `4080`, `11296`, and `22816` all exited; no task-launched
compiler, DreamDaemon, control, or raw-delete process remains.

Only task-owned live outputs were removed: `task8-runtime-correction-focus.dme`,
`task8-runtime-correction-focus.dmb` when present, `task8-runtime-correction-focus.rsc`,
and `data/logs/task8-warning-policy-focus/`. All compile/runtime/control
archives, the Astra baseline, `task8-focused-gate-focus.dme`,
`tgstation.rsc.lk`, inherited changes, and Task 9 files remain. Frozen 289,
normal forged-debug, pinned Bun bootstrap, and all four BUILD gates were not
attempted. Task 8 remains incomplete and non-deployable at the unknown
first-preview-predicate/cleanup-status boundary.

## Systemic boundary correction continuation (2026-09-15, Luna)

Status: `STOPPED_AT_CGOOD_SOURCE_RECOVERY_BOUNDARY`. This continuation was
limited to the authoritative systemic brief's harness/control checkpoint. The
worktree remained `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`,
branch `apartments`, HEAD
`ba753dfefccab2f4f489119f1bdc3f5b6047c50d`; inherited dirty source, map,
report and Task 9 files were preserved. The only implementation file changed
by this worker was the ignored task-local runner
`data/task8-warning-policy-run.ps1` (strict status/event/log/final-witness
and Build dispatch controls); the required report and orchestration appendices
were also written. No production, fixture, map, define, Task 9 or other core
source edit was made.

### Harness controls

The first bounded invocation used the required command below inside the
sandbox and stopped at the expected native child-process access boundary with
exit `1` (`Access denied` while creating the exit-zero control process); its
archive `data/task8-warning-policy-controls/20260915T061507485Z/` is retained.

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Controls
```

The same command was then run with the approved outside-sandbox process
permission and completed with exit `0`:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Controls
```

Accepted evidence is
`data/task8-warning-policy-controls/20260915T062949693Z/`, completed
`2026-09-15T06:31:02.0498186Z`. `summary.json` is `328462` bytes,
SHA256 `02557ECF1E23A89850CA07869DF9D625FEA16B402BC11316028340333931D7D7`;
`runtime-gate-summary.json` is `202267` bytes, SHA256
`B1658F379D49D63D6B65F87C11AB597FC4B0A440B45947B2DBDF674AA5DF64A`; and
`fixture-hashes.json` is `7868` bytes, SHA256
`DBFD06682B167AA8D723CAE12943FB3CF0B6EB7628D4A37F7EA15EFA9E052DE4`.
The runner SHA256 at this checkpoint is
`955183C83D8D750B1D3D4421C2D0025D5921087BF1A10D2DBD497378178E18C4`.

The three process controls were: exit-zero PID `29244`, started
`2026-09-15T06:17:12.3181580Z`, ended `2026-09-15T06:17:14.3253072Z`,
child/native `0/0`, natural completion, zero stop records and zero
descendants; exit-seven PID `6312`, started
`2026-09-15T06:17:14.6947979Z`, ended `2026-09-15T06:17:16.2526886Z`,
child/native `7/7`, natural completion, zero stop records and zero
descendants; and the bounded timeout root PID `4864`, started
`2026-09-15T06:17:16.4780230Z`, ended
`2026-09-15T06:17:19.7970510Z`, with `TimedOut=true`, null child/native
status, two stopped-and-awaited stop records (root PowerShell PID `56456` and
conhost PID `33480`) and zero descendants.

Parser/evaluator controls were `6/6` accepted parser fixtures and `7/7`
compiler mutation rejects, with the finite unseen external classification
`ACCEPTED_BASELINE_UNUSED`. Runtime controls were `39` fixtures: baseline
`1/1` accepted and `38/38` independent mutations rejected. The mandatory
runtime mutations included malformed JSON status and duplicate inner status,
nested log-basename shadow, stale and post-exit markers, inherited output
handle, surviving/reparented child, wrong selection/owner, contiguous
sequence gap, uniform wrong RunId, forged final count, final-before-bootstrap
and missing terminal identity census; all were rejected. Native controls were
`31`: valid zero `1/1` accepted and `30/30` rejected, including native and
managed `0.1`/Boolean values, `ManagedExitBits=7`, wait-string `"0"`,
numeric Boolean flags, inconsistent ChildExitCode/hex, every recorded
nonzero status (`61584`, `60672`/`0x0000ED00`, `28553`, and
`0xFFFFFFFF`; the runtime's `11200`/`0x00002BC0` remains a hard failure),
missing, timeout, API-failure and range cases. Build dispatch
controls were `6/6` accepted by a stubbed launcher, with invalid `Focus`
dispatch rejected; no bootstrap, Bun, BUILD or compiler process was launched.

### Cgood recovery boundary

The required Cgood archive inspection found only its eight JSON/log evidence
files; the exact command
`dir /s /b data\task8-warning-policy-compile-focus-20260915T043230144Z\*.dm 2>nul`
returned exit `1` with no source body. The authenticated Cgood source hashes
remain:

| Source | Required Cgood SHA256 | Current B SHA256 |
| --- | --- | --- |
| `code/modules/unit_tests/~nova/apartment_anti_grief.dm` | `842604178C23DFCDDE2C0B087BB9C81B56279DC1128F65D0E8179BC8C6ADC978` | `D54770CBC28B0ADC3AF9F1B55AFE32F3DFD542A5572B6631F4DACD505A2CBAF8` |
| `code/modules/unit_tests/~nova/apartment_task8_pool.dm` | `65C0E1DEA2968025DD99FC2DBECCDDC679C684313B067E2AF4759A1A1E157AB2` | `0882B57DED432E766349D616BDDA87CC771076B714792299AC6CD373BC64CE82` |
| `modular_nova/modules/condos/condo_preview.dm` | `E18EAC65C0FAFEB0262141825C6948C82DDB35A671CCAE72308B2D5D6856810A` | `3FBFF0FECB001AE608FAC3D49CEB70767BF333DE06D8666672DFFAF90D0B4119` |

`git log --all --oneline --` over these three paths returned only
`ba753dfefcca`, `e56c0c82e678`, `f22ee21f2ebe`, `06cfa29d80c4`,
`5fb13e40e208` and `4103c6aef8d5`; none is an authenticated Cgood body or
matches all three required hashes. The current B bytes therefore cannot be
reversed by inference. Per the brief, the run stopped here: no B/A/B compile,
Focus compile/runtime, frozen 289 matrix, NormalDebug, pinned bootstrap or
BUILD gate was attempted.

### Required checks and residuals

The following checks were run after the controls: PowerShell AST parse of
`data/task8-warning-policy-run.ps1` reported `syntax_errors=0`;
`python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py`
ran `107` tests and returned `OK`; `python -B tools/ci/check_raw_del.py .`
returned `Raw del policy passed.`; the exact focus/claim scans
`rg --no-ignore -n "TEST_FOCUS\\(/datum/unit_test/apartment_" code modular_nova`,
`rg --no-ignore -n TASK8_CLAIM_PHASE code modular_nova`, and
`rg --no-ignore -n task8-warning-policy code modular_nova` each returned exit
`1` with no matches; the untracked report trailing-blank scan returned exit
`1`; and `git diff --check` returned exit `0`.

All control and historical compile/runtime archives were preserved. The
three control processes, the failed in-sandbox attempt and the raw-delete
process exited; no compiler, DreamDaemon, bootstrap, BUILD or task runner
process remains. No task-owned live DME/DMB/RSC/log output was created by this
stop-boundary pass, so no inherited live artifact was removed. The remaining
residual is the unavailable authenticated Cgood source snapshot, which keeps
Task 8 incomplete and non-deployable at the mandated attribution boundary.

Post-edit verification completed at `2026-09-15T06:39:28.4739095Z`: the AST
parse remained `syntax_errors=0`; the raw-delete command again ran `107`
tests and returned `OK`; the whole-source command again returned
`Raw del policy passed.`; all three residue scans again returned exit `1`
with no matches; the report trailing-blank scan returned exit `1`; and
`git diff --check` again returned exit `0`.

The final read-only CIM census at `2026-09-15T06:45:04.5581334Z` returned no
processes whose command line contained the task-runner token or
`check_raw_del.py`; no task-owned process remains.

The final controls rerun after the raw escrow-join/template checks supersedes
the prior control archive. It used the same exact command and completed exit
`0` at `2026-09-15T06:43:01.6580258Z`; accepted evidence is
`data/task8-warning-policy-controls/20260915T064149247Z/`.
`summary.json` is `334745` bytes, SHA256
`1BF4EABBA689FF186892E5A1FE55EB719A86876831F972DFC7FA5D0A041006D4`;
`runtime-gate-summary.json` is `206982` bytes, SHA256
`FF5D3F97754508D06BF77645047FBACEE424D22CD3E7D2D1D667496F7C455475`;
and `fixture-hashes.json` remains `7868` bytes, SHA256
`DBFD06682B167AA8D723CAE12943FB3CF0B6EB7628D4A37F7EA15EFA9E052DE4`.
The final runner SHA256 is
`BE46ADE6A59F75D17542CD844290C0C6F88D4E7C80DE1BD7CA68BD42B76A993A`.
Counts are unchanged and exact: process `3/3`, parser `6/6`, compiler
mutation rejects `7/7`, runtime baseline `1/1` plus mutation rejects `38/38`,
native zero `1/1` plus rejects `30/30`, Build dispatch `6/6`, and unseen
classification `ACCEPTED_BASELINE_UNUSED`. Final process PIDs were exit-zero
`4832` (`2026-09-15T06:41:49.3342148Z` to
`2026-09-15T06:41:51.3723424Z`, child/native `0/0`), exit-seven `9484`
(`2026-09-15T06:41:51.7409334Z` to
`2026-09-15T06:41:53.3050272Z`, child/native `7/7`), and timeout root
`29828` (`2026-09-15T06:41:53.5238589Z` to
`2026-09-15T06:41:56.8308554Z`, two stop records, zero descendants).

## Authenticated current-source B0 checkpoint (2026-09-15, Luna)

Status: `STOPPED_AT_B0_COMPILER_ERROR`. This was the single fresh current-byte
compile required by the authenticated-source-recovery handoff. The assigned
worktree was `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`,
branch `apartments`, HEAD
`ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. The sole-worker dispatch was the
exclusive writer scope for this read-only B0; no mutation lease, named mutex,
owner manifest, source handles, or authenticated snapshot was created because
B0 rejected before the mutation transaction. No competing task-bound compiler,
DreamDaemon, or runner process was present in the runner preflight.

### B0 command and process envelope

Exact command:

```text
C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode Compile -Case Focus -TimeoutSeconds 900
```

The runner was unchanged at SHA256
`BE46ADE6A59F75D17542CD844290C0C6F88D4E7C80DE1BD7CA68BD42B76A993A`.
It created the exact 369-byte ASCII/LF wrapper
`task8-runtime-correction-focus.dme`, SHA256
`BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`, with
LastWriteUtc `2026-09-15T07:11:16.3964191Z`, and invoked DM 516.1687 from
the assigned worktree with argv `-full_paths -DCBT -DCIBUILDING -DTESTING
task8-runtime-correction-focus.dme`. Compiler SHA256 was
`8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0`.

Compiler PID `61224` (parent not exposed by the retained process record) had
root start `2026-09-15T07:11:29.1271444Z`, runner start
`2026-09-15T07:11:28.7750875Z`, runner end
`2026-09-15T07:13:14.8829148Z`, elapsed `106.1078273` seconds, and observed
conhost PID `54100` as its depth-1 child, started
`2026-09-15T07:11:29.1564361Z`. The root completed naturally with
`ProcessCompleted=true`, `TimedOut=false`, `StreamsComplete=true`,
`NativeWaitStatus=0`, `NativeApiSucceeded=true`,
`NativeExitUInt32=4294967295` (`0xFFFFFFFF`), `ManagedExitInt32=-1`,
`ManagedExitBits=4294967295`, matching bits, empty stop records, and no
descendants at stop. The retained handle value was `2972`; `PreflightCim=true`.

### Compiler result and preserved archive

Evidence directory:
`data/task8-warning-policy-compile-focus-20260915T071116569Z/`.
The gate was `REJECTED_COMPILER_ERROR`, `Accepted=false`, with `1` error and
`3` configured warnings. The sole error was the unchanged, unmodified file
`code/game/machinery/status_display.dm:345`:
`header_regex.Find: invalid variable`. The three warnings were the existing
TESTING, REFERENCE_TRACKING, and `loop_checks` configuration diagnostics.
Stdout was `976` bytes (SHA256
`BB2F7C672606066D7219DF56D84BECCED6A9345CF60A6A2042F7BCD78274A333`);
stderr was `0` bytes (the retained result records the empty SHA256
`E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855`).
No unknown or unparsed diagnostic line was retained, and the terminal summary
was `1 error, 3 warnings`.

The archive files were preserved with these byte sizes and SHA256 values:

```text
compiler-gate.json  8235550  7B425876A3E69BAC4AB1C40F1E1F4C2685DAFA8C46BD0A40922D825B4AB943
result.json            4515  D9484CF4C718F9D0BFAB18ABE15A7DEE2ED1D29CB70DBC0E2E765A5AB5A65F08
diagnostics.json       9492  4B6F2AA7EBC960D587E5CD4D02DBFB8A148F421503F0011597B429E4515E8FC6
index.json             1627  7022C0534288D8531141A3FC466DA0D3DE7330DD4B55F36523EA018A5F714352
source-pre.json    3047576  CE294194CE2AADAE622BCE497A3EC0F9C3F638C4F9F63BB83A9CC754FD115CF6
source-post.json   3047576  CE294194CE2AADAE622BCE497A3EC0F9C3F638C4F9F63BB83A9CC754FD115CF6
stdout.log             976  BB2F7C672606066D7219DF56D84BECCED6A9345CF60A6A2042F7BCD78274A333
stderr.log               0  E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855
```

Both source records contain `Count=11270` and digest
`FAB50FE0BC83B612C551CFBA2F2CB6E5047B653803581A51C9937FF36B62223A`.
The compiler produced no DMB and produced a rejected partial RSC of
`233897904` bytes, SHA256
`0736AD6BB8F3545F0B5FC9C9A0992755961E89D66A2E7F22FC347B30652CC100`,
which was recorded before cleanup. The evidence directory, source records,
diagnostics, process record and rejected output metadata remain preserved.

### No mutation, cleanup, and residual boundary

After the compiler and conhost handles had closed, only the exact generated
live files `task8-runtime-correction-focus.dme` and
`task8-runtime-correction-focus.rsc` were removed. No DMB, dynamic resource,
or task lock existed. The inherited zero-byte `tgstation.rsc.lk` was verified
and preserved. No source snapshot, A candidate, lease journal, B1 restore, or
instrumentation was created; no source/test/map/runner file was changed by
this checkpoint. The Cgood bodies remain unavailable, and no inverse or
historical reconstruction was attempted.

Post-cleanup checks rehashed the three current B files as
`D54770CBC28B0ADC3AF9F1B55AFE32F3DFD542A5572B6631F4DACD505A2CBAF8`,
`0882B57DED432E766349D616BDDA87CC771076B714792299AC6CD373BC64CE82`, and
`3FBFF0FECB001AE608FAC3D49CEB70767BF333DE06D8666672DFFAF90D0B4119`, the
runner as above, and unchanged `status_display.dm` as
`58427B467EEB6D93B35342293E3AD898F7F31EA4EE74A34EE67E9A0248803DBB`.
`git diff --check` returned `0`. No controls, focused runtime, frozen 289
matrix, NormalDebug, pinned bootstrap, or BUILD gate was run after this
rejected B0; the handoff's stop criterion forbids proceeding. Task 8 remains
incomplete and non-deployable at the fresh current-source compiler boundary.

## Compiler/input-forensics bounded wave (2026-09-15, Astra)

Status: `C_AND_F_REJECTED`, stopped at the first new genuine compiler evidence.
This wave ran only in
`C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`, branch
`apartments`, HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. No production
source, test, map, define, Task 9, or unrelated file was changed by the wave;
the only implementation change was the ignored task-local compiler harness
`data/task8-warning-policy-run.ps1`.

### Harness corrections and immutable identities

The runner was parsed after the final edit with `syntax_errors=0` and has
SHA256
`64C76E5238FD21CED2B817FA10046A16021EB62AA22C71D30C9403031A862BF5`.
The compiler was
`C:\Program Files (x86)\BYOND\bin\dm.exe`, version `516.1687`, SHA256
`8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0`.

The exact narrow Appendix A correction changed the frozen-manifest section
boundary from the historical `^### ` condition to `^## ` while retaining the
exact path validation and count assertions. The corrected parser returned
`289` raw concrete paths and `289` unique paths; the historical boundary
returned `0`. The LF-final serialization SHA256 was
`6003D2E5EDAA10C52A784D11FE04496EFF89C416655CF1701AAEB5A87C008D31`.
Missing, duplicate, malformed, and drifted fixtures were each rejected
(`4/4`). This parser-only correction cannot explain the Focus compiler
diagnostics: the Focus errors are in `status_display.dm` or `color_adapter.dm`,
not Appendix A selection parsing. No exact-289 compile/runtime was authorized
because no compiler route was accepted.

The compiler probe also corrected only harness evidence boundaries proved by
the bounded experiments: the Windows fallback launcher no longer duplicates
the executable in the raw command line; the source closure includes `goon`
after the no-`goon` snapshot proved `20` missing-file errors; random snapshot
suffixes were shortened to avoid a verified Windows `MAX_PATH` failure; and a
short-lived descendant without a retrievable start identity is retained as an
explicit attribution warning when root ownership remains exact. Replay support
reused the immutable snapshot while giving each body a unique archive stem.
These changes do not alter a compiler input or production source.

The definitive immutable snapshot is
`data/task8-compiler-forensics-20260915T084022801Z-58306dba/`. Its copied
project/evidence/body/scratch layout includes the closure roots `code`,
`modular_nova`, `modular_aphelion`, `_maps`, `interface`, `icons`, `sound`,
`goon`, `html`, `strings`, and `tgui/public`. The source snapshot contains
`23387` regular files with digest
`871C93A19FBAD54AF9D942D1075EBDE0C163DB167EA91BBFF2F3EB3DF583DBE8`; the
trial inventories add exactly one task-owned generated DME and contain
`23388` records. Immutable body identities are:

```text
W / replay W: 369 bytes, BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F
C:             633235 bytes, FF209438ED32D022A1F3B7F0ACB69E89D2D7126A208E881C24574EB9D5DDB5C9
F:             633579 bytes, 02B86328D88CA5BFD51256769566B21646B3ECCBA99DFFE8158EB8FAB332DDE4
```

W is the exact 369-byte ASCII/LF wrapper with `#define FORCE_MAP`, the
canonical include, and the four existing `TEST_FOCUS` declarations. F is the
same first line plus the raw canonical 633,235-byte `tgstation.dme` body and
the same four focus lines; the canonical include order was not rewritten. C
is the raw canonical DME and receives only the native
`-DFORCE_MAP="runtimestation_minimal"` argument.

### Exact native trials and process evidence

The replay was launched through the bounded runner with:

```text
powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-warning-policy-run.ps1 -Mode CompilerProbe -Case Focus -TimeoutSeconds 900 -ReuseSnapshotPath data\task8-compiler-forensics-20260915T084022801Z-58306dba
```

W1 and W2 used the same bytes, argv, project cwd, compiler, and child
environment:

```text
"C:\Program Files (x86)\BYOND\bin\dm.exe" -full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme
```

C used the canonical input and preserved the literal quoted define in its
observed command line:

```text
"C:\Program Files (x86)\BYOND\bin\dm.exe" -full_paths -DCBT -DCIBUILDING -DTESTING "-DFORCE_MAP=\"runtimestation_minimal\"" tgstation.dme
```

F used the W argv against the copied-root F body. All four records captured
compiler SHA/version, raw and requested command lines, native wait/status
evidence, loaded modules (`CAPTURED`, `7` hashed modules), and environment
digest `FEF6EACB1AC187965ED4EBC8067FCCE0F68511C6795ABD578861AC529F058B6A`.
Every root had parent PID `36784`, `ProcessCompleted=true`,
`TimedOut=false`, `StreamsComplete=true`, `Ownership=root-exact-retained`,
`NativeWaitStatus=0`, `NativeApiSucceeded=true`, native DWORD
`4294967295` (`0xFFFFFFFF`), managed `-1`, and matching exit bits. W1 had one
recorded transient descendant-attribution warning; W2, C, and F had none.

```text
W1  evidence/20260915T090441907Z-W1  PID 32940  start 2026-09-15T09:05:28.9842879Z  end 2026-09-15T09:07:04.7369912Z
    stdout 1244 / 4F2C8E53A883856B31A0B2F8A225E65913878C4261C87D12907D62FF29147A48
    stderr 0 / E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855
    RSC 233897904 / 59AB951217B57369B506FEEF2BB40838BBF7B881B2673A26BF2E43205D2FBD81; DMB absent
    source pre/post 23388 / B58D677F2FCAB63462A6BF6E2F952FB36E865B5649A6ED8502D809D17A625FF9; equal=true
    gate REJECTED_COMPILER_ERROR; 1 error, 3 warnings

W2  evidence/20260915T090754204Z-W2  PID 57032  start 2026-09-15T09:08:43.2114529Z  end 2026-09-15T09:10:28.2234538Z
    stdout 1244 / 43EE2E9D085F8CE2AF055F68FB016A1E7B3717E552BC1BC2740769B8F8FBA4F8
    stderr 0 / E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855
    RSC 233897904 / 9ACB3156A8BA93289D44E9905097EE47FDC3FFEE53BDEC8153316AEB0F276800; DMB absent
    source pre/post 23388 / B58D677F2FCAB63462A6BF6E2F952FB36E865B5649A6ED8502D809D17A625FF9; equal=true
    gate REJECTED_COMPILER_ERROR; 1 error, 3 warnings

C   evidence/20260915T091117943Z-C  PID 62136  start 2026-09-15T09:12:09.1540936Z  end 2026-09-15T09:14:05.6960854Z
    stdout 1451 / 0175E73EDFBCD422AFC9FD0D1DC54FD4444068DAD3232A9515106C88B4B54B5D
    stderr 0 / E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855
    RSC 233897904 / 84FCD37361D68B2B7067FA867F517F7728389C69E7A53601526C3A220954AF11; DMB absent
    source pre/post 23388 / B58D677F2FCAB63462A6BF6E2F952FB36E865B5649A6ED8502D809D17A625FF9; equal=true
    gate REJECTED_COMPILER_ERROR; 2 errors, 3 warnings

F   evidence/20260915T091455528Z-F  PID 8288  start 2026-09-15T09:15:38.7283776Z  end 2026-09-15T09:17:22.6337125Z
    stdout 1493 / 50F3915EB1BAE09A9EB108170E995CCF146C3111E5236E73E95592C1A94B933A
    stderr 0 / E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855
    RSC 233897904 / C73BA9BB1C62CAF8FC8C0BAECBF6F8A76E0A923850D2A2B36378D715D9C7C48C; DMB absent
    source pre/post 23388 / AF15C22505D9921E88CC2CEB514976A234A41B140DF9FFB7A296B2D0969E087E; equal=true
    gate REJECTED_COMPILER_ERROR; 2 errors, 3 warnings
```

W1 and W2 therefore reproduce the same input SHA, raw/requested argv,
environment identity, source inventory, and normalized diagnostic identity:
`code/game/machinery/status_display.dm|345|error||header_regex.Find: invalid
variable`. Their differing terminal timestamp bytes do not change that
identity. C and F both produce the new canonical diagnostic identities
`code/modules/atmospherics/machinery/pipes/color_adapter.dm|37|error||center_cache:
invalid variable` and line `41` with the same message. The three warnings in
each run are the existing TESTING, REFERENCE_TRACKING, and `loop_checks`
configuration warnings. The C/F site change is new genuine evidence, so the
bounded sequence stopped; no `-clean` K probe was launched.

The earlier preserved archives explain why the harness was corrected before
these definitive trials: the first snapshot stopped at `12436` files on a
verified 262-character destination path; the pre-correction run recorded a
duplicated executable in the raw command line; and the corrected no-`goon`
snapshot recorded 20 missing `goon` assets. Those archives remain under
`data/task8-compiler-forensics-20260915T081014869Z-73e0786971f14cecae6d4743aeee78e3`,
`data/task8-compiler-forensics-20260915T081241295Z-2e9af8a9`, and
`data/task8-compiler-forensics-20260915T082043802Z-9cc1774e` respectively.

### Controls, cleanup, and residual boundary

The replay-support runner passed the full controls archive
`data/task8-warning-policy-controls/20260915T090300255Z/summary.json`, exit
`0`, SHA256
`6520466BECAD8C7D66B3D257159754365CA0A7ACD05AA1F7C045098D481534E3`.
It records process controls `3/3`, parser evaluator fixtures `6/6`, compiler
mutation rejects `7/7`, runtime baseline `1/1` plus mutation rejects `38/38`,
native zero `1/1` plus rejects `30/30`, Build dispatch `6/6`,
`CompilerLaunched=false`, and overall `PASS`.

The required infrastructure checks also completed after the final runner
edit: `python -B -m unittest discover -s tools/ci/tests -p
test_check_raw_del.py` ran `107` tests and returned `OK`; `python -B
tools/ci/check_raw_del.py` exited `0` with `Raw del policy passed.`; the
PowerShell parser reported `syntax_errors=0`; the three exact Focus/claim/probe
residue scans returned exit `1` with no matches; and `git diff --check`
returned `0`.

All four task compiler roots and conhost descendants closed naturally. Their
fresh outputs were moved into the evidence `outputs` directories; the
snapshot scratch root and each trial scratch record have `Count=0`; the live
worktree has no generated Focus DME/RSC/DMB, and its inherited
`tgstation.rsc.lk` and untracked `task8-focused-gate-focus.dme` were preserved.
The only live helper removed was pager PID `62604`, proven to be the exact
`more.com` command launched by this inspection. A final read-only census at
`2026-09-15T09:36:59.4184012Z` showed only unrelated user-owned BYOND
processes, all deliberately left running:

```text
12548 dreamseeker.exe  "C:\Program Files (x86)\BYOND\bin\dreamseeker.exe" "byond://mr.a13.info:1337/" -pager
53888 dreammaker.exe   "C:\Program Files (x86)\BYOND\bin\dreammaker.exe" "C:\Users\Pol\Documents\Meridian-Rift\modular_nova\master_files\icons\mob\clothing\species\vox\eyes.dmi"
17564 dreamseeker.exe  "C:/Program Files (x86)/BYOND/bin/dreamseeker.exe" C:\Users\Pol\Documents\Meridian-Rift/tgstation.dmb -trusted
```

No `DreamDaemon`, normal-debug, pinned bootstrap, exact-four runtime, frozen
289 matrix, or BUILD gate was run after rejection. The unchanged
`status_display.dm:345` and `color_adapter.dm:37,41` compiler errors remain
diagnostic residuals; neither file was patched or masked. Task 8 remains
incomplete and non-deployable at this compiler boundary. Full per-trial JSON,
raw streams, process/module records, source pre/post inventories, and fresh
RSC bodies are preserved in the definitive snapshot and evidence paths above.

## Compiler-state isolation wave (2026-09-15, Astra)

Status: `STOPPED_AT_K_COLLECTOR_BOUNDARY`. Exactly one of the two authorized
compiler probes launched: clean W (`K-clean-W`). Ordinary R
(`R-ordinary-W`) was not launched because K did not produce a trustworthy
process/module/result record. No focused four, 289, forged-debug, bootstrap,
runtime, or BUILD gate was authorized after this boundary. No production,
Task 9, `status_display`, or `color_adapter` source was changed; only the
task-local ignored runner and this report/ledger were updated.

The authoritative isolation handoff, binding spec, Task 8 plan, recovery
handoff, latest Luna report/ledger, stable runner, and definitive forensic
archive were read before execution. The archive is
`data/task8-compiler-forensics-20260915T084022801Z-58306dba`, with
`23387` authenticated source rows. Frozen W is `369` ASCII/LF bytes,
SHA256 `BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`.

### Isolation preflight and exact input

State root: `data/t8cs-0c1223f5`; owner PID `57880`; created
`2026-09-15T10:53:20.9044360Z`. Hard preflight at
`2026-09-15T10:53:20.5828142Z`:

```text
C: free 10529280000 / total 999222640640 bytes; reserve 3221225472; satisfied=true
LongPathsEnabled=0x0
candidate root length=83; archive length=123; archive files=23387
maximum relative path=118; planned longest path=204
source contained=true; candidate contained=true; candidate existed=false
preflight ReparseChecked=false (not a completed root-level check)
```

Per-file archive-copy and generated-input records were `Reparse=false`; the
ignored runner was corrected after this probe to enforce the root reparse
guard, without relaunching a compiler. The archive copy completed with
`23387` files. The generated W added one file, making the K locked inventory
`23388` records with digest
`9BE382707446CF6B67CFBD6CA84F33AF6DD2EA3C84015EEDFC0448A59645BE8D`.
The state `source-manifest.json` and `source-snapshot.json` are each
`31551325` bytes, SHA256
`A93EEEBC827AD6E2F2BAEFD1B33FE32AD95B48ECB4ECDF6FEF644B55A8B39486`.

Compiler identities checked before copy:

```text
dm.exe        46080 bytes   8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0
byondcore.dll 4481536 bytes 4FF6F320D0C63F006F9330CF2A8DDF855EE46C2D5952AAE2A0E38E2DA9AE1AA4
byondext.dll  1976320 bytes 99B64BD00D97A21CD3BC5252C52A49B991BF6292ABED16802BF035654F771912
```

Exact K child command and cwd:

```text
"C:\Program Files (x86)\BYOND\bin\dm.exe" -clean -full_paths -DCBT -DCIBUILDING -DTESTING task8-runtime-correction-focus.dme
C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra\data\t8cs-0c1223f5\p
```

Observed compiler PID was `61056`; the launch journal event was
`2026-09-15T10:56:37.2146080Z`.

### K result and collector boundary

K stdout: `1060` bytes, SHA256
`7DB27BCE11806F59E3B59B5CF6AE9ACC75DCBF7C8048C4ABBA2436F1D55949B8`.
Stderr: `0` bytes, SHA256
`E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855`.
The output contained DM `516.1687`, the known
`status_display.dm:345:error: header_regex.Find: invalid variable`, one
error/three warnings, and `Total time: 3:40`. The task-owned RSC was
`233897904` bytes, SHA256
`8052CC6087AFE998DA8337ECFF63F739688E6EA5CD492ED8AC3E5842E7039D90`;
created `2026-09-15T10:58:16.8132048Z`, last written
`2026-09-15T10:59:30.8889859Z`. No DMB was produced and the task-owned
`.rsc.lk` was absent after process closure.
The observed output path was `129` characters and remained contained under
the `94`-character task project; output staging was not reached.

The collector stopped at `2026-09-15T11:00:20.9557443Z` with exact
`Argument types do not match`, recorded in
`data/t8cs-0c1223f5/failure.json` and the root journal. No
`result.json`, source-post inventory, diagnostics, or compiler-gate record
was completed. Task-owned diagnostics isolated strict-mode hashtable binder
sites in empty-stream digest, ownership/inline conditional, and
`ArgumentsJson` construction; the runner was patched to precompute those
values, use index assignment for state records, and require root reparse
validation. No second compiler was launched. Required active-process module
attribution, including `byondcore.dll`, is therefore
`INCOMPLETE`; it is not inferred from installed DLL hashes. K is not
accepted and R is intentionally unreached.

### Shared state, ownership, cleanup, and checks

K pre-launch Restart Manager was `Start/Register/GetList=0/0/0`, count
`0`, no users for inherited `tgstation.rsc.lk`, global
`C:\Users\Pol\Documents\BYOND\cache\byond.rsc`, absent global sidecar,
and task input. Final read-only RM at
`2026-09-15T11:19:20.0440092Z` again returned `0/0/0`, count `0`, no
users. Inherited lock remained zero-byte/SHA256
`E3B0C44298FC1C149AFBF4C8996FB92427AE41E4649B934CA495991B7852B855`;
global `byond.rsc` remained `131679734` bytes/SHA256
`CA7C7A43C7E80938BF4D800A9B59272333E7A359C6426E3CC44042E2ABB49010`;
global sidecar stayed absent. The collector's missing K post-shared-state
record is not substituted by these final reads.

Final target census at `2026-09-15T11:16:04.5424969Z` was
`dm.exe/dreamdaemon.exe=0`. Unrelated user-owned DreamSeeker PID `12548`,
BYOND PID `35260`, DreamMaker PID `53888` (Meridian-Rift Vox DMI), and
DreamMaker PID `44764` (tgstation DMI) were not stopped or altered. K PID
`61056` was gone. State roots `t8cs-f00e5348` and `t8cs-0c1223f5` were
retained as evidence; each `s`, `c`, and `l` subtree has
`0` files, `0` directories, `0` bytes. No inherited file, global
resource, archive, or user process was deleted or changed.

Final capacity at `2026-09-15T11:15:27.8206777Z` was
`9649451008 / 999222640640` bytes, reserve `3221225472`, satisfied=true.
The corrected ignored runner SHA256 is
`BC1FA146843708EA1D3FA33C7EC104C72697A76B26451DDB75451753D4A55A5E`.
The raw-delete unit suite completed `107` tests with `OK`; runner syntax
was `PARSE_OK`; `git diff --check` was clean before this append. The
whole-source command `python -B tools/ci/check_raw_del.py` then completed with
exit `0` and exact output `Raw del policy passed.`

No-compiler Controls first reproduced an environment launch boundary in the
non-elevated shell: all three process fixtures recorded `InternalError=Access
denied` before child authentication. The identical Controls command rerun in
the required elevated process-launch context completed `PASS`, exit `0`, at
`data/task8-warning-policy-controls/20260915T113810983Z/summary.json` (334745
bytes, SHA256
`6C80C1AC6C791EBB024C44E0F05B29107615C42493C2C04C33361DFFC7500E68`) at
`2026-09-15T11:39:45.0198949Z`. It records process `3/3`, parser/evaluator
`6/6`, compiler mutation rejects `7/7`, runtime baseline `1/1` plus `38/38`
mutation rejects, native `1/1` plus `30/30` rejects, Build dispatch `6/6`,
and `CompilerLaunched=false`.
Control PIDs were exit-0 `34572`, exit-7 `47108`, and timeout `13192`; the
intentional timeout's task-owned conhost PID `25772` and root were stopped and
awaited by the control harness.

Post-Controls read-only capacity/process check at
`2026-09-15T11:40:40.6545540Z` recorded C: free `9349787648` / total
`999222640640` bytes, reserve `3221225472`, satisfied=true, and
`dm.exe`/`dreamdaemon.exe` target count `0`.

## Final collector-correction wave and pause boundary (2026-09-15, Astra)

Status: `PAUSED_AT_K_PREFLIGHT`; the corrected runner and its controls are
complete, but the one authorized state-pair invocation was rejected before a
compiler child was created. `K-clean-W` is `NOT_LAUNCHED_PRE_RM` and
`R-ordinary-W` is `UNREACHED`. No focused-four, matrix, forged-debug,
bootstrap, BUILD, runtime, or further corrective wave was launched.

This wave changed only the ignored runner's collector/guard implementation and
this report/ledger. No production/core source, Task 9 file, inherited evidence,
parent checkout, or user process was changed. The final runner is
`data/task8-warning-policy-run.ps1`, `359822` bytes, `5422` lines, SHA256
`AB316C7EFBE55FC95D63295BC3205C23797040D9B45BC3B4F465E65EA6360DBB`.
The archived executed copy at
`data/t8cs-8b878c71/runner.ps1` is the same `359822` bytes and SHA256. The
collector correction includes explicit owned-list materialization and empty
argv handling, raw byte stream capture and immutable raw records, refreshed
active-module snapshots with exact path/length/hash attribution and honest
`HASH_UNAVAILABLE`/identity rejection, rejection before output moves, and a
stage-specific relative-identity comparator. ACL equality remains enforced
through the runner's .NET descriptor fallback because this host's
`Microsoft.PowerShell.Security` `Get-Acl` autoload is broken by duplicate type
data.

### No-compiler controls

The actual collector controls command was run in elevated Windows PowerShell
5.1 and exited `0` with `Status=PASS`, `CompilerLaunched=false`, and `17`
passing cases. Summary: `data/task8-warning-policy-collector-correction-controls-20260915T130432011Z/summary.json`
(`34102` bytes, SHA256
`F9F5FD46BE12940260196898C27C402D0B1582106AAFA7ECB0F3D6A1E6AE42F9`). It
covered the exact old `New-Object List[object]`/`@($list)` binder failure and
0/1/3 materialized arrays; real child exit `0`, empty-stream, non-ASCII/raw
nonzero and argv-shape captures; late-DLL refresh; hash unavailable,
identity mismatch, denied enumeration, exit-before-capture and PID-identity
rejections; contained same-volume staging and zero-move collector rejection;
exact known-W diagnostics/mutations; and incomplete-transition no-R. The
real child controls were under parent PID `60468`: PIDs `18164`, `32460`,
`45408` exited `0`, and PID `49552` exited `13`; all had complete raw EOF and
native records. The refreshed synthetic module fixture authenticated three
required records in two observations for `dm.exe` and one each for
`byondcore.dll`/`byondext.dll`, all `5` bytes with SHA256
`74F81FE167D99B4CB41D6D0CCDA82278CAEE9F3E2F25D5E5A3936FF3DCEC60D0`.
The fixture's `HASH_UNAVAILABLE`, `IDENTITY_MISMATCH`, enumeration,
exit-before-capture and PID mismatch cases all rejected as intended.

The existing full Controls command then exited `0` with `Status=PASS` and
`CompilerLaunched=false`. Summary:
`data/task8-warning-policy-controls/20260915T130459735Z/summary.json`
(`334745` bytes, SHA256
`0D56E6F0AD96669BA78705D0DF7E548E509606F8FFAE2AAE98BC52C358310D07`). It
recorded process controls `3/3`, parser/evaluator fixtures `6/6`, mutation
rejects `7/7`, fixture hashes `13`, runtime fixtures `39/39`, native status
`1` accepted plus `30` rejected, and build dispatch `6/6`. Its process PIDs
were exit-0 `58864`, exit-7 `59204`, and timeout root `26912`; the
task-owned timeout conhost `39752` was stopped and awaited by that control
harness only.

### State-pair preflight and K/R disposition

The single authorized pair command created and retained the new candidate
`data/t8cs-8b878c71`; it did not reuse `t8cs-0c1223f5` or `t8cs-f00e5348`.
Owner PID `24356` started at `2026-09-15T13:06:54.5732963Z`. The copied
archive contained all `23387` source rows plus the exact `369`-byte W input
(`BF9B95A799A01367AC6E07F11E66F0F71BDB00935E28CFD1E982B71A2F63580F`).
Hard preflight recorded at `2026-09-15T13:07:08.7223685Z`: C: free
`7989039104` / total `999222640640` bytes, reserve `3221225472`,
`ReserveSatisfied=true`; LongPathsEnabled `0`; candidate absent before
creation; source/candidate containment true; and reparse checks true. The
read-only census saw unrelated user processes, including dm PID `28444` and
DreamMaker PIDs `44764`/`53888`, but no unknown process mentioning the
candidate/worktree. Installed expected identities were freshly verified:

```text
C:\Program Files (x86)\BYOND\bin\dm.exe        46080 bytes   8CAC7E8BD48219F8A7FB622535A1CE1A914D0A9A3E909BC9CEB84B3074709DC0
C:\Program Files (x86)\BYOND\bin\byondcore.dll 4481536 bytes 4FF6F320D0C63F006F9330CF2A8DDF855EE46C2D5952AAE2A0E38E2DA9AE1AA4
C:\Program Files (x86)\BYOND\bin\byondext.dll  1976320 bytes 99B64BD00D97A21CD3BC5252C52A49B991BF6292ABED16802BF035654F771912
```

After the authenticated source copy and W materialization, pre-K state
eligibility stopped with the exact error `Restart Manager ownership is not
clear before K-clean-W.` No `dm.exe` compiler PID, K stdout/stderr, active
module observation, native wait record, source-post record, output staging,
diagnostic gate, or R trial exists for this candidate. The preserved failure
record is `data/t8cs-8b878c71/failure.json` (`273` bytes, SHA256
`E27359CDD3510055FC54B473D1A3F987D722495A8A0044851A0DF8316A9231FB`), and
the preflight record is `data/t8cs-8b878c71/preflight.json` (`5460` bytes,
SHA256 `5CF6C15DE4627E8473B3230E0EBA6CAE5DCB390C7C9E4DC3E511DBACD3C95EE1`).
The old `t8cs-0c1223f5` K failure remains preserved historical evidence and is
not accepted retrospectively.

No task-owned live process remained after the stop: a read-only census found
zero processes referencing `t8cs-8b878c71` or the W input. The candidate's
scratch/cache/lock trees (`s`, `c`, `l`) each remain `0` files, `0`
directories and `0` bytes. The failed candidate and all inherited roots were
retained for recovery; no inherited file, shared BYOND resource, archive, or
user process was deleted or altered. Final read-only capacity at
`2026-09-15T13:28:29.9019931Z` was `7402184704` free of
`999222640640`, reserve satisfied, with target `dm.exe`/`dreamdaemon.exe`
count `0`.

### Final verification

The Windows PowerShell 5.1 AST parse reported `syntax_errors=0`. The raw
delete unit suite ran `107` tests and returned `OK`; the whole-source
`python -B tools/ci/check_raw_del.py` exited `0` with exact output
`Raw del policy passed.` The three scoped production/module residue scans
(`TEST_FOCUS(/datum/unit_test/apartment_`, `TASK8_CLAIM_PHASE`, and
`task8-warning-policy`) returned exit `1` with no matches. `git diff --check`
exited `0`. This wave is therefore explicitly paused at the K preflight/R
boundary pending new authority for any RM remediation or later runtime work.
