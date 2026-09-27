# Task 8: mechanical compiler correction brief

Date: 2026-09-14. Status: DIAGNOSIS COMPLETE; implementation and native verification pending.

The 17 errors and 5 warnings reduce to **8 independently necessary source corrections**, plus **3 expected build-configuration warnings**. Repeated references to a malformed declaration are cascades, not separate defects. Two warnings belong to real source defects: the unused reservation follows the invalid declaration, and the empty `if` changes rollback control flow.

Scope: read-only source diagnosis and this report only, in `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra`, branch `apartments`, HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d`. No production/test edit, compiler/runtime run, new worktree, parent-checkout operation, Task 9 work, commit, push, merge, reset, or discard was performed. The existing dirty worktree is preserved. No repository-local `AGENTS.md` was found by the hidden-file-inclusive scan; the supplied global/worktree instructions apply.

Authority: read the complete build diagnostic, the infrastructure-recovery addendum at Luna report lines 537-739, the Astra review, and the current orchestration ledger. The old review's line numbers and unresolved launcher attribution are historical; the later recovery addendum and current source control this brief. Systematic-debugging guided the source/API trace. Verification-before-completion limits this handoff to a checked report, not a successful build or accepted Task 8.

## Exact input and diagnostic accounting

The proven compiler run used DreamMaker 516.1687 outside the sandbox, PID 43984, 2026-09-14T14:27:43.5239562Z through 14:31:12.7478371Z, 209.224 seconds, with no timeout. It reached the terminal `17 errors, 5 warnings` result and emitted no DMB. The recorded child exit code is **null**, not zero; the wrapper exited 70. This is a completed source-error result, not a successful compile. The preserved complete stdout is in `2026-09-14-apartment-task8-luna-report.md:653-681`.

All diagnostic paths below are relative to the exact worktree prefix printed by that compiler. These aliases identify the full source files:

| Alias | Exact worktree-relative source path |
|---|---|
| anti | `code/modules/unit_tests/~nova/apartment_anti_grief.dm` |
| secure | `modular_nova/modules/condo_apartments/code/apartment_secure_reservation.dm` |
| clear | `modular_nova/modules/condo_apartments/code/apartment_turf_clear.dm` |
| auto | `modular_nova/modules/condo_apartments/code/apartment_autosave.dm` |
| save | `modular_nova/modules/condo_apartments/code/apartment_save_load.dm` |
| sub | `modular_nova/modules/condo_apartments/code/apartment_subsystem.dm` |
| cap | `modular_nova/modules/condo_apartments/code/apartment_container_cap.dm` |

This table preserves compiler order, including E17 after two later warnings. Diagnostic messages are exact; forward-slash path aliases are the only abbreviation.

| ID | Source:line | Exact diagnostic | Root/disposition |
|---|---|---|---|
| W1 | `code/_compile_options.dm:156` | `warning: #warn compiling in TESTING mode. testing() debug messages will be visible.` | B1: expected TESTING directive; retain |
| W2 | `code/__DEFINES/qdel.dm:26` | `warning: #warn TG0001 qdel REFERENCE_TRACKING enabled` | B2: expected reference-tracking directive; retain |
| E1 | anti:2717 | `error: get_apartment_turfs: undefined proc` | G1: missing subsystem receiver |
| E2 | anti:2717 | `error: get_apartment_turfs(): undefined var` | G1: cascade from the same unresolved call/index expression |
| E3 | anti:3436 | `error: reservation: undefined type: /datum/container` | G2: invalid declaration at anti:3434 |
| E4 | anti:3437 | `error: reservation: undefined type: /datum/container` | G2: same declaration |
| E5 | anti:3444 | `error: reservation: undefined type: /datum/container` | G2: same declaration |
| E6 | anti:3452 | `error: reservation: undefined type: /datum/container` | G2: same declaration |
| E7 | anti:3667 | `error: second_state.owner_key: undefined var` | G3: missing local declaration |
| E8 | anti:3668 | `error: second_state.unload_in_progress: undefined var` | G3: same declaration |
| E9 | anti:3672 | `error: second_state.fake_fingerprint: undefined var` | G4: obsolete synthetic-state write; G3 also leaves its receiver undeclared |
| E10 | anti:3676 | `error: second_state.owner_key: undefined var` | G3: same declaration |
| E11 | anti:3678 | `error: second_state.unload_in_progress: undefined var` | G3: same declaration |
| E12 | secure:2243 | `error: is_apartment_unload_in_progress: undefined proc` | G5: missing bound subsystem receiver |
| E13 | clear:340 | `error: UnregisterSignal: undefined proc` | G6: missing original subscriber receiver |
| E14 | clear:370 | `error: UnregisterSignal: undefined proc` | G6: same API misuse, reflection subscriber |
| E15 | clear:371 | `error: UnregisterSignal: undefined proc` | G6: same API misuse, reflection subscriber |
| E16 | clear:442 | `error: particle_component.particle_type: undefined var` | G7: field exists on two concrete sibling components, not their common base |
| W3 | `code/world.dm:23` | `warning (loop_checks): 0: Disabling loop_checks is dangerous and should only be used as a temporary debugging measure. Without these checks, an infinite loop in your code can cause the world to hang. Proceed with caution.` | B3: existing unit-test/reference-search configuration; retain and bound native runs |
| W4 | anti:3434 | `warning (unused_var): reservation: variable defined but not used` | G2: cascade; do not remove the needed variable |
| E17 | anti:3671 | `error: first_state.fake_fingerprint: undefined var` | G4: obsolete synthetic-state write |
| W5 | secure:2715 | `warning (no_effect): if: if statement has no effect` | G8: empty conditional and misplaced batch check |

Accounting: G1 2 errors; G2 4 errors + 1 warning; G3 4 errors; G4 2 errors; G5 1 error; G6 3 errors; G7 1 error; G8 1 warning; B1-B3 3 warnings. Every diagnostic is counted once. E9's overlapping missing-receiver symptom does not add another diagnostic. G1 and G5 share a lookup mistake but remain separate corrections because their owning datums and authority requirements differ. G3 and G4 likewise require separate edits: declaring the receiver cannot create a missing subtype-only field.

## Root causes and smallest corrections

### G1 — test fixture calls an apartment-subsystem proc as its own/global proc

Classification: test-fixture defect. `anti:2679-2719`, `/datum/unit_test/apartment_lifecycle/proc/make_live_escrow_slot()`.

At line 2717 the fixture calls `get_apartment_turfs(container)?[1]` without a receiver. The proc is defined only as `/datum/controller/subsystem/apartments/proc/get_apartment_turfs(container)` at `save:144-149`. This unit-test datum does not inherit it. The same fixture family already uses `SSapartments.get_apartment_turfs(container)` at `anti:2571`; a separately supplied subsystem is qualified at `anti:2168`.

Replace only the value expression:

```dm
"turf" = SSapartments.get_apartment_turfs(container)?[1],
```

Keep the container-polymorphic API and null-safe list index. The API returns the cached district footprint only for a loaded template/bottom-left, or the legacy reservation's reserved turfs only for populated bounds. Do not introduce a global wrapper, add this proc to `/datum`, hard-code one container kind, or invent a fallback turf. Risk: changing the returned footprint semantics could move fixtures off the governed geometry and mask the intended lifecycle tests. This receiver correction does not do that.

### G2 — a variable name was accidentally incorporated into a nonexistent type path

Classification: test-fixture declaration/syntax defect. `anti:3430-3454`, `/datum/unit_test/apartment_unload_transaction_preflight_failure/Run()`.

`var/datum/container/reservation` declares `reservation` with type `/datum/container`; it does not mean a datum variable named `container` or a generic container interface. No such type is declared. The four errors are its references, and W4 is a consequential compiler warning.

Replace line 3434 with:

```dm
var/datum/reservation = fixture?["container"]
```

Keep the existing local name and both `/datum/turf_reservation/condo` and `/datum/district_slot` loop iterations. Both inherit `/datum`. The adjacent working pattern is `var/datum/container = live_fixture?["container"]` at `anti:3406`, also used at `anti:3466` and throughout production (`auto:2492`). A typed variable of `/datum/turf_reservation/condo` would be incorrect for the district iteration. Do not define `/datum/container`, erase the variable, or change dynamic field access to bypass checking. Risk: over-narrowing the variable or loop would silently restore the lost legacy/district coverage described in the earlier review.

### G3 — the second real save state is never declared in this Run proc

Classification: test-fixture defect. `anti:3648-3678`, `/datum/unit_test/apartment_district_unload_all_or_abort/Run()`.

`first_state` is explicitly `/datum/apartment_save_state` at line 3655. `second_fixture` and `second` are created at lines 3656-3660, but no `second_state` local exists before its accesses. DM does not infer a parallel declaration from the first state or from an associative list key. The declaration in another Run proc at `anti:7635` is not in scope here.

After the second-slot existence guard and before the dirty-marking calls, add:

```dm
var/datum/apartment_save_state/second_state = second_fixture["state"]
```

This matches `first_state` and the working paired real-state declarations at `anti:7634-7636`. It exposes the remaining invalid `fake_fingerprint` write, which G4 removes. Keep owner-key and guard-release assertions against both exact returned states; do not substitute `first_state`, use an untyped dynamic variable, or cast the real state to a fake test subtype. Risk: a wrong fixture/state association would inspect another apartment's guard and produce false coverage. The smallest correction binds the second fixture's actual returned state.

### G4 — synthetic fingerprint assignments survived conversion to production save states

Classification: test-fixture defect, independently necessary after G3. Same Run proc, `anti:3671-3672`.

`make_live_escrow_slot()` explicitly passes `/datum/apartment_save_state` to `seed_unload_io_state()` at `anti:2708`. That helper constructs the requested state type through `make_lifecycle_state()` (`anti:2580-2581`, `2523-2543`). The base production state has `last_fingerprint` and `observed_fingerprint`, but no `fake_fingerprint` (`auto:3-30`). The fake field is declared on the separate `apartment_autosave_test` and `apartment_unload_io_test` subtypes (`anti:1548`, `1600`), and only the latter's overridden capture reads it (`anti:1614-1628`). A local annotation cannot turn a base instance into either subtype.

Delete these two assignments only:

```dm
first_state.fake_fingerprint = "baseline"
second_state.fake_fingerprint = "baseline"
```

Retain `unload_test_store.failure_mode = null` immediately before the retry, and retain the existing production dirty-marking and checkpoint calls. The production transaction calls `checkpoint_apartment_save_state(..., FALSE, TRUE, retained_snapshot_out=...)` (`auto:2479-2487`); that path recaptures canonical content and independently authenticates the retained generation (`auto:3106-3240`). It decides whether to commit from the real snapshot fingerprint and publication, not a fake reset. The store fault seam remains a real selected-path write failure (`anti:335-346`); `seed_unload_io_state()` selects its path/reset count at `anti:2635-2637`, and the district coordinator prepares slots in the supplied order (`sub:405-420`).

Do not replace the deleted writes with manual `last_fingerprint`, `observed_fingerprint`, or `saved_revision` assignments. Do not add a fake field to production, change the fixture back to a synthetic state, disable snapshot checks, or make an empty fake record authorize destruction. Risk: those alternatives would manufacture a clean generation rather than test the real checkpoint. The observed native retry/failure ordering is still unproved and must be checked by the frozen matrix; this compiler repair is not proof of the fixture's complete runtime behavior.

### G5 — abort-operation construction uses an unqualified subsystem-only policy query

Classification: production defect. `secure:2122-2267`, `/datum/apartment_evacuation_abort_operation/New()`, specifically line 2243.

The constructor runs on an abort-operation datum, not on the apartments subsystem. It stores `owner_subsystem` in `subsystem` at line 2134 and authenticates `batch.subsystem == subsystem` at line 2142. It already resolves governed containers through `subsystem.container_for_governed_apartment_turf()` at line 2237. `is_apartment_unload_in_progress()` is defined on `/datum/controller/subsystem/apartments` at `auto:3025-3031`.

Replace the query receiver only:

```dm
if(governed_container && subsystem.is_apartment_unload_in_progress(governed_container) \
	&& (is_exact_governed_container || barrier_covers_arrival))
```

Use the bound `subsystem`, not a new global proc or an unconditional shortcut through `SSapartments`. Preserve the exact-container/barrier participation predicate and registered listener. This policy query includes state and slot guard owners and quarantine, not merely `state.unload_in_progress`; replacing it with a Boolean field would change admission/security behavior. Risk: receiver substitution to a different subsystem or bypassing quarantine could register the wrong participant or omit required denial. The correction retains the constructor's existing authenticated owner and complete policy.

### G6 — global helpers omitted the datum that owns each signal subscription

Classification: production API/ownership defect. `/proc/apartment_clear_prepare_wall_torches()` at `clear:325-344` and `/proc/apartment_clear_prepare_reflection_component()` at `clear:349-372`.

`UnregisterSignal` is `/datum/proc/UnregisterSignal(datum/target, sig_type_or_types)` (`code/datums/signals.dm:71-107`), not a global proc. The receiver is the subscriber; the first argument is the emitter being unwatched. The method removes only that receiver's entries from `_signal_procs` and the target's `_listen_lookup`. A signal string **or list** is accepted. There is no need to invent `UnregisterSignals` or remove other listeners.

The exact replacements are:

```dm
torch.UnregisterSignal(torch.mounted_torch, COMSIG_QDELETING)
reflection.UnregisterSignal(watched, reflection.check_reflect_signals)
reflection.UnregisterSignal(watched, COMSIG_QDELETING)
```

Keep these at the existing sites, after their existing exact ownership validation. The torch registers itself as listener in `modular_nova/modules/primitive_structures/code/wall_torch.dm:59` and uses the same receiver implicitly in `remove_torch()`/`drop_torch()` beginning at lines 112 and 150. The reflection component registers itself on each watched movable in `code/datums/components/reflection.dm:135-146` and unregisters both signal sets in `nuke_reflection()` at lines 149-157. The existing owner-qualified module pattern is `stove?.UnregisterSignal(machine, COMSIG_ATOM_EXITED)` at `clear:490`. `connect_range.set_tracked(null)` already performs its own correct subscriber cleanup (`code/datums/components/connect_range.dm:52`, `101`); retain that call.

Do not call `watched.UnregisterSignal(...)`, `owner.UnregisterSignal(...)` for a reflection-owned subscription, or `mounted_torch.UnregisterSignal(...)` for the mount-owned subscription. Those could compile while leaving the dangerous callbacks active. Do not erase signal tables, qdel the watched neighbor, invoke `nuke_reflection()` merely to make the build pass, or add a global DCS workaround. Risk: subscriber mixups can retain a callback that deletes/recreates helpers during another target's deletion. Correct receiver selection is necessary but does not prove all callback timing safe: `signals.dm:119-128` explicitly preserves already queued deliveries, and this edit does not change that contract. Real reflection, mapped torch, hostile sibling, and cleanup cases remain required.

### G7 — the mixed component list loses access to sibling-specific fields

Classification: production static-type/API defect. `clear:389-452`, `/proc/apartment_clear_prepare_shared_particle_subscribers()`, lines 440-442.

`particle_component` is declared as `/datum/component`, whose fields do not include `particle_type` (`code/datums/components/_component.dm:11-32`). `burning` and `acid` are sibling subtypes that each declare their own field (`code/datums/components/burning.dm:14`, `code/datums/components/acid.dm:31`). Their initializers populate it from the corresponding shared-particle type, and both Destroy procs use it to unsubscribe (`burning.dm:29-47`, `acid.dm:71-90`). Shared spelling does not establish a field on their parent type.

Replace the generic two-line mutation loop with two **type-filtered** loops over the same exact collected list:

```dm
for(var/datum/component/burning/burning_component in components)
	burning_component.particle_type = null
for(var/datum/component/acid/acid_component in components)
	acid_component.particle_type = null
```

Deliberately omit `as anything`: this list contains sibling types, so each loop must filter to its declared subtype. Repository type-filtered component iteration is already used at `code/controllers/subsystem/persistence/engravings.dm:61` and `code/modules/station_goals/bsa.dm:360`. The list's producers here are exactly `owner.GetComponent(/datum/component/burning)` and `owner.GetComponent(/datum/component/acid)` (`clear:395-422`); a base-field addition, dynamic `vars["particle_type"]` assignment, or pretending all entries are burning would be a broader and less accurate change.

Retain the ordering and ownership around these loops:

1. Validate the collected subscriptions/pool shapes before mutation (`clear:397-430`).
2. Call `owner.remove_shared_particles(particle_key, FALSE)` once per **owner/key**, then verify the count decreased exactly once (`clear:433-439`).
3. Clear both concrete component fields for that owner/key so their subsequent Destroy procs do not decrement the same subscription again.
4. Retire holders/registry entry only for the existing zero-user branch (`clear:443-451`); positive-count pools remain shared.

The existing API is `/atom/proc/remove_shared_particles(particle_key, delete_on_empty = TRUE)` in `code/game/objects/effects/shared_particle_holder.dm:72-94`. The registry shape is `GLOB.shared_particles[key] = list(list(holders), user_count)` (lines 1-4, 43-63). `add_shared_particles()` returns an existing holder without adding a second count when the same owner already subscribes (lines 49-52). Thus burning and acid can intentionally use the same key on one atom; do not move the decrement into the per-component loops. The two index macros in that source are undefined at its end, so referencing those private macros from the apartment module would introduce another compile failure.

Risk: decrementing once per component instead of owner/key can free an external user's holder; clearing fields before a verified detach can leak a live subscription; assigning shared holders to `auxiliary_owners` or granting nullspace qdel authority would cross the security boundary. The correction changes only field access. The existing real mixed-subscriber fixture at `anti:8163-8214` exercises two components sharing one key plus an external user and final retirement; it has not run in this continuation. Last-user deletion and callback containment remain runtime gates, not properties proved by the compiler.

### G8 — the final whole-batch escrow check is inside the loop and has an empty body

Classification: production syntax/control-flow defect, not a benign warning. `secure:2627-2720`, `/proc/rollback_reservation_evacuation_moves()`.

The current indentation at lines 2713-2716 is:

```text
2 tabs: if(QDELETED(occupant) || ...)
3 tabs:     rollback_verified = FALSE
2 tabs: if(!verify_reservation_evacuation_content_escrows(content_escrows, TRUE))
2 tabs: rollback_verified = FALSE
```

The second `if` has no body. Its following assignment executes unconditionally for each outer moved-plan iteration, and the whole-batch check is skipped when that loop has no iterations. DM accepts this shape with W5; `git diff --check` cannot detect its meaning. The earlier review correctly required a post-loop conditional; the current diff still shows that line moved inward from its previous function-level indentation.

Dedent **only the `if`** at current line 2715 to one tab, leaving its assignment at two tabs:

```dm
		if(QDELETED(occupant) || get_turf(occupant) != moved_plan["origin_turf"] || !danger_lookup[get_turf(occupant)])
			rollback_verified = FALSE
	if(!verify_reservation_evacuation_content_escrows(content_escrows, TRUE))
		rollback_verified = FALSE
	if(!rollback_verified)
		log_runtime("Reservation occupant evacuation failed and could not restore every previously moved root/occupant to its exact protected origin.")
	qdel(evacuation_batch)
	return FALSE
```

The code block's indentation is literal DM tabs. Preserve `allow_recorded_violation = TRUE`, the verifier itself (`secure:2599-2620`), all per-move checks, batch disposal, and the final `FALSE` return. This is rollback of a failed evacuation: successful restoration does not turn the original evacuation into success. Risk: merely deleting the condition would drop the final integrity check; merely indenting its assignment would leave the check per-plan instead of after the entire batch; changing the return to TRUE would report a failed evacuation as successful. The correction restores the stated whole-batch postcondition without changing any permission.

## Expected warnings: retain rather than suppress

- B1/W1 comes from `#ifdef TESTING` at `code/_compile_options.dm:155-157` and the exact `-DTESTING` invocation.
- B2/W2 comes from `#ifdef REFERENCE_TRACKING` at `code/__DEFINES/qdel.dm:21-26`. `-DCIBUILDING` defines `UNIT_TESTS` (`code/_compile_options.dm:159-160`), and the unit-test block defines reference tracking at lines 167-172.
- B3/W3 follows the same block's `FIND_REF_NO_CHECK_TICK`, which enables `world.loop_checks = FALSE` at `code/world.dm:22-24`. It is expected existing configuration, not an apartment correction. Its warning describes a real execution risk, so keep the existing bounded-run/process-attribution policy. Do not change loop/reference-search/GC defines or suppress the warning to obtain an artificial clean result.

For the same focused configuration, the expected post-correction diagnostic set is **0 errors, these 3 warnings**. This is a prediction to check, not a result. W4 and W5 must disappear. Different normal/BUILD define sets can legitimately produce different warning counts; compare their exact configurations rather than demanding this same count everywhere.

## Ordered implementation instructions

One Luna worker applies this as a single consolidated mechanical batch; no concurrent source worker or additional correction loop.

1. Revalidate the worktree/branch and preserve inherited dirty changes. The only source targets needed for these compiler corrections are `anti`, `secure`, and `clear`. Read the current hunks before editing; line numbers above identify the diagnosed snapshot.
2. In `anti`, apply G1's subsystem receiver, G2's `/datum/reservation` declaration, G3's explicit second production-state declaration, and G4's deletion of both fake fingerprint assignments. Preserve all concrete test type paths, both container-kind branches, failure seams, assertions, and failure-independent cleanup.
3. In `secure`, apply G5's bound subsystem receiver and G8's single-line dedent. Preserve authority/identity checks, listener participation rules, verifier arguments, final `FALSE`, and the existing paired APHELION markers.
4. In `clear`, apply G6's three receiver qualifications and G7's two type-filtered field-reset loops. Leave the generic component hierarchy, DCS API, registry representation, subscription counts, shared-holder deletion policy, and ownership checks unchanged.
5. Inspect the exact incremental diff and `git diff --check`. Confirm the eight corrections are represented and no production/test API, fake base field, global wrapper, broad permission, test path, or Task 9 change has been introduced. Preserve a before/after source-hash index in the Luna addendum.
6. Recreate the minimal task-local runner and unique root-local four-focus DME below using `apply_patch`, since the prior recovery runner/DME were deliberately removed. Obtain the native compile result through the approved outside-sandbox route before interpreting test behavior. Do not reuse an absent runner or a stale DMB.
7. Only after the compile gate passes, run the exact four-case native gate. Only after that succeeds may the frozen 289-case matrix, separate normal forged-debug case, and literal repository gates proceed under the existing diagnostic/ledger acceptance rules. Retain complete/unreached accounting and ordinary cleanup/reference tracking.

## Exact compile gate and approved execution

Use `sandbox_permissions: "require_escalated"` for native BYOND/build/bootstrap execution. This is the proven execution-context remedy, not permission to alter BYOND registry/config, unmask sandbox proxies, broaden ACLs, install another BYOND, or weaken test settings. Direct sandbox PowerShell startup also failed during this read-only diagnosis; approved read-only execution succeeded. The recorded robust shell route is `shell: "cmd.exe", login: false`, launching the absolute Windows PowerShell executable.

Create `task8-compile-errors-focus.dme` **beside** `tgstation.dme` with exactly:

```dm
#define FORCE_MAP "runtimestation_minimal"
#include "tgstation.dme"
TEST_FOCUS(/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_order)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_preflight_failure)
TEST_FOCUS(/datum/unit_test/apartment_unload_transaction_post_physical_failures)
```

The basename is new to distinguish this source-correction evidence from the stopped infrastructure run. The selection remains exactly its four concrete cases. Preserve the checked wrapper contents/hash. Construct the argument array **inside** the runner; do not pass a comma-delimited array through `powershell.exe -File`.

```text
cwd=C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
executable=C:\Program Files (x86)\BYOND\bin\dm.exe
argv=["-full_paths","-DCBT","-DCIBUILDING","-DTESTING","task8-compile-errors-focus.dme"]
compile_bound_seconds=900
```

Equivalent literal child command:

```bat
C:\PROGRA~2\BYOND\bin\dm.exe -full_paths -DCBT -DCIBUILDING -DTESTING task8-compile-errors-focus.dme
```

Invoke the recreated bounded runner with the proven approved tool configuration:

```text
tool: exec_command
sandbox_permissions: require_escalated
shell: cmd.exe
login: false
workdir: C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra
cmd: C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File data\task8-compile-errors-run.ps1 -Mode Compile -TimeoutSeconds 900
```

Runner requirements inherited from the authoritative infrastructure addendum:

- Resolve executable paths via `Get-Item`, canonicalize live paths with `GetFullPath`, and compare exact PID/StartTime. Start hidden, with explicit worktree cwd and unique stdout/stderr/evidence paths. Never terminate by process name.
- Require the selected DMB/RSC basenames and evidence directory absent before launch; check exact ownership/reparse/containment before any task-artifact removal. Preserve pre-existing `tgstation.rsc.lk`, inherited source, and user evidence.
- Capture actual argv, DME text/hash, compiler path/hash/version, process metadata, stdout/stderr, timeout status, and actual **child** exit code. Wait for child completion/stream flush; do not equate wrapper exit with compiler exit. Avoid the prior nested JSON property named `Input` and inline `InputText = if (...)` serializer problems; use `InputFile` and precomputed scalar text.
- Poll at 30 seconds or less and keep progress visible. A source-processing compile lasting more than 30 seconds is not a stall; the previous complete attempt took 209.224 seconds. If there is no output after 30 seconds, inspect the exact owned process for the folder picker. At a declared timeout, validate task process identity/descendants before stopping only owned processes; uncertainty is a stop/report boundary.
- Require child exit 0, a fresh DMB with captured hash/mtime, no errors, and only the expected warnings. A partial RSC, missing/unknown exit, or missing DMB fails this gate.

After that gate passes, the exact native command is:

```bat
C:\PROGRA~2\BYOND\bin\dreamdaemon.exe task8-compile-errors-focus.dmb -close -trusted -verbose -params log-directory=task8-compile-errors-focus
```

Use the same approved hidden bounded runner, 1800-second focused-runtime bound, unique logs, and preserve existing `data/unit_tests.json` before the native runner can overwrite it. Require four terminal identities, no failures, and ordinary teardown/clean-run evidence. Compiling all included unit-test source does not mean all included tests ran; the four flags control execution only.

The full 289-case wrapper must match the audit's frozen Appendix A by exact set equality; use the prior 3600-second runtime bound. The normal forged-debug case remains separate and omits `-DTESTING`. Only under the existing downstream gate criteria, use the repository pinned Bun 1.3.5 bootstrap and the literal commands `BUILD.cmd dm`, `BUILD.cmd dm -DTESTING`, `BUILD.cmd test`, and `BUILD.cmd lint` sequentially, with preserved cleanup targets and evidence. The detailed pinned bootstrap/process commands remain authoritative in `2026-09-14-apartment-task8-build-diagnostic.md`; do not replace a literal gate with a narrower target and relabel it successful.

## Stop criteria and evidence limits

- Any remaining/new DM error, unexpected warning, absent fresh DMB, missing child exit, folder picker, unverifiable process ownership, or timeout stops progression to runtime. Preserve exact diagnostics; do not improvise a second source-fix loop.
- Any new production runtime/assertion/cleanup failure stops at its evidence boundary. Record its exact case, call chain, logs, retained state, and PASS/FAIL/unreached counts; this brief does not authorize a speculative runtime fix, broad guard exception, priority change, disabled reference search, or another batch.
- The mixed-target wall-torch preparation remains an adjacent source-level risk outside these diagnostic edits: `clear:328` and `336` use `as anything` on a mixed deletion-target list supplied at `cap:600`, while dereferencing torch-specific fields. The proposed signal receiver correction does not validate that loop's runtime type filtering. Likewise, queued reflection deliveries and zero-user shared-holder qdel/registry retirement require native evidence. Do not treat these as proved safe because G6/G7 compile; preserve any resulting native failure for the stated stop boundary. No extra production correction is bundled here.
- Do not suppress W4/W5 or change baseline flags to make the count smaller. Do not classify W5 as harmless formatting: its repair is one of the required production corrections.
- Frozen test paths/count, both container kinds, owner-exit/checkpoint behavior, secure/perimeter invariants, exact abort authority, and Task 9 boundaries remain binding. No compile result alone closes any original runtime finding.
- A task report can be complete while Task 8 remains incomplete. Current native evidence for this source snapshot is still four selected / zero terminal / four unreached; the 289-case matrix and downstream BUILD gates were not attempted by the recovery pass. This diagnostician ran none of them.
- At the implementing handoff, run the required raw-delete unit suite, whole-source raw-delete policy, and `git diff --check`; record exact results. Archive reproducible inputs, source/compiler hashes, outputs, case identities, and cleanup evidence before removing only validated task-owned temporary artifacts. A future gate may stop earlier; report each unattempted check explicitly.

## Diagnostic snapshot verification

The three diagnosed source files were hashed before writing this report; these hashes identify the current uncorrected source, not fixed artifacts:

```text
anti   A1675AED680CD6B5D2CC84D0472C62AA09707EC27A435A79CA232643C49992F7
secure 6702F65D27C29DCF5605EF79F55096E9558145F2A270F14A1895C6435D2E84AA
clear  CCC062CBD99313F09B148E846CE3642D9D1B4342ACB8ABC7B73BCF35AE2489E8
```

Final report checks: an ordered, case-sensitive comparison matched all 22 table messages to the authoritative compiler stdout (17 error rows, 5 warning rows, 8 correction groups). The three source hashes remained identical. `git diff --check` exited 0; a separate trailing-whitespace scan of this untracked report was clean. No compiler/runtime result is claimed by these report checks.
