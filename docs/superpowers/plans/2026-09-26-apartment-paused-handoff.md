# Apartment completion pause — 2026-09-26 15:51 UTC

**Historical pause, superseded by explicit user continuation.** At 2026-09-27 04:04 UTC the narrow immersion correction and its two in-contract regressions were written and source-frozen; native verification is delegated. Current state and hash are at the top of the completion plan's execution ledger. The historical results and residual limits below remain evidence, not current acceptance.

The user explicitly requested a pause after the current change. Do not compile, test, benchmark, investigate new fixes, or mutate product source until they signal continuation. All current changes remain uncommitted in `.worktrees/apartments-astra`; the parent checkout and its processes were untouched. The task-owned broad DD was stopped deliberately by verified PID/command/start identity, and its launcher returned the result below.

## Current change

Sale backup-first revocation is complete in source, not verified: `code/datums/json_database.dm` gains a protected backup-byte selection hook with unchanged default semantics; `apartment_content_store.dm` uses that hook only during synchronous sale revocation so backup denial verifies before main publication. Successful return requires both generations sold. The new four-mode fault/reopen test is in `code/modules/unit_tests/~nova/apartment_completion.dm`.

Backup refusal leaves active main untouched. Recoverable main failure restores active main for retry. Interruption or irrecoverable main loss after the sold backup is written can recover denial before acknowledgement; content remains evidence, but entitlement/payment reconciliation then requires operator recovery. No cross-restart bank credit or fsync guarantee is claimed. District projection replay and a repurchase guard preserve a pending sale tombstone until its matching old district assignment is absent.

## Verification at pause

- Latest source: `git diff --check` PASS; no compile since the backup-first/other current batch changes.
- Most recent earlier v2 native compile: 0 errors, 3 configuration warnings, native exit 0; source SHA `D5FFCF4265669102C58F201121515888339388DB7B89DDD9053BB464C484284E`.
- Earlier v2 broad run: **234 started; 233 terminal; 213 PASS; 20 FAIL; 1 in flight**. Total selection/unreached unavailable because inherited focus flags were not inventoried. Do not call this a 77-test run or a complete matrix.
- Stopped after 2,359.085 seconds during a long fixture-related reference scan; native exit -1 is intentional. CPU 1,688.078 seconds; sampled peak working set 2,917,892,096 bytes. These are diagnostic process observations, not benchmark results.
- Evidence: `data/apartment-completion/20260926T150912320Z-Run-apartment-completion-contracts-v2/result.json`; logs beneath `data/ac-20260926T150912320Z/data/logs/apartment-completion-contracts-v2-20260926T150912320Z/`.
- All four construction tests, original sale tombstone/main-failure tests and loaded/unloaded sale route passed in v2. Later source is not covered by those results.
- Independent checks: raw-delete Python suite 107 PASS; raw-delete checker PASS; generated behavior trees 392 current; native parser differential shared state 10/40 failures, private state 0/40 failures. Full integrated parser/preview correction remains unverified.
- No benchmark has run. No native-client, deployment ACL, or migration proof exists.

## Fixed continuation, only after permission

1. Close the already-demonstrated Dragon Lair preview teardown defect: `/datum/element/immerse` owns a per-object `generated_visual_overlays` relay. Its qdel listener tries to delete that exact helper during parent destruction; the exact auxiliary inventory omits it. Do not delete the shared element. The worker applied **no patch** before pause.
2. Compile the frozen `apartment-completion-critical.dme` (TESTING+UNIT_TESTS), `apartment-completion-normal-contracts.dme` (UNIT_TESTS only), and `apartment-completion-production.dme` (neither). Use `tools/apartment_native_check.ps1` with new absent output basenames if an output exists. No current final-gate DMB exists.
3. Run exactly the 48 TESTING and 2 normal cases listed in `2026-09-26-apartment-critical-acceptance.md`; the first case records the actual runtime selection. No further additions to the gate. The old v3 broad wrapper was prepared but is superseded and must not be run as the completion gate.
4. If accepted, benchmark real save/write frequency, warmed load/unload/save latency and process memory. Retain raw samples and distinguish unavailable comparable before-data from measured after-data. Do not turn the historical 289-name inventory into another moving acceptance target.

Broader fixture failures remain visible in the execution ledger. Four dense-destination fixtures and the mixed-mount release were not corrected; six allocation-plan fixtures and release sentinels were corrected but not rerun. Fixture-owned area/slot references are not demonstrated production leakage. Preserve all inherited and task-owned artifacts.

Research and ownership rationale are in `2026-09-26-apartment-primary-source-review.md`, `2026-09-26-apartment-completion-decision.md`, and `2026-09-26-apartment-core-necessity-audit.md`. Production private-authority ACL/export separation and trusted legacy-owner migration are explicit operator dependencies, not local passes.
