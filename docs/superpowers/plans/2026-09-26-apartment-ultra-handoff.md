# Apartment completion handoff — 2026-09-26

## Assignment

Reassess the apartment anti-grief and persistence project as a whole, then finish the smallest defensible implementation and benchmark it after correctness is established. The user rejects another sequence of narrow test-gate repair waves. Challenge the plan, current architecture, and acceptance harness before following them. Use primary technical sources for comparable persistence, integrity, lifecycle, and security patterns; record links and what each source actually supports.

## User requirements that remain binding

- Template-authored perimeter walls, structural floors, doors, and atmosphere barriers must withstand every player-accessible demolition, explosion, construction, and in-round mutation path. Decorative interior floor finishes such as carpet and glass remain editable.
- Save-file tampering must not let content alter trusted identity, entitlement, template, district placement, or perimeter. Placement, saving, and restore must enforce symmetric limits. Ordinary items are broadly persistable, with object-owned `get_save_vars()` and a blacklist rather than a narrow per-item adapter registry.
- Save on meaningful interior changes with a trailing quiet period and bounded checkpoint, on owner exit, and before deload; do not save for mob movement alone. A TESTING-only debug deload action was requested.
- Keep changes modular where possible; justify every shared core hook. Preserve all unrelated work and leave changes uncommitted unless separately asked.

## Repository and state

- Work only in `C:\Users\Pol\Documents\Meridian-Rift\.worktrees\apartments-astra` (branch `apartments`, HEAD `ba753dfefccab2f4f489119f1bdc3f5b6047c50d` at handoff). The parent checkout is on unrelated dirty branch `native-grid-inventory`.
- The apartment worktree currently has a large uncommitted diff: 52 tracked files, roughly 3,796 insertions and 427 deletions, plus untracked tests/reports. Inventory and protect those bytes before changing anything. Do not treat untracked files as disposable.
- Authoritative design: `docs/superpowers/specs/2026-08-29-apartment-anti-grief-design.md`.
- Original nine-task plan: `docs/superpowers/plans/2026-08-29-apartment-anti-grief.md`. Tasks 1–7 are marked done; Task 8 is incomplete, and Task 9 is not accepted. Verify these claims against code rather than assuming the plan is optimal.
- Ongoing evidence: `docs/superpowers/plans/2026-09-14-apartment-task8-orchestration.md`, `2026-09-14-apartment-task8-luna-report.md`, and the dated diagnostic files in the same directory. Read the latest sections first; older reports show how the project reached this state.
- Project memory: `C:\Users\Pol\.codex\memories\MEMORY.md`, especially the apartment Task Group near lines 911–953 and the earlier apartment architecture group near lines 1247–1282. Memory is historical context, not current proof. The relevant rollout summary is `C:\Users\Pol\.codex\memories\rollout_summaries\2026-08-29T07-06-56-AxNw-meridian_rift_apartment_antigrief_task8_partial.md`.

## Verified historical evidence, not a completion claim

- One native focused run reached four terminal PASS results, with zero fake-lava burning errors after a map correction. Its overall gate still rejected real retained preview claims and a nonzero DreamDaemon exit; the full 289-case matrix, forged-content check, bootstrap, and four BUILD gates were never completed.
- Subsequent compiles against identical source inventories failed in unchanged core files (`status_display.dm` in focus input; `color_adapter.dm` in canonical input). The cause is unresolved. Do not patch those files to silence the compiler without a causal demonstration.
- The latest bounded collector probe was paused at `K_PREFLIGHT`: Restart Manager could not establish clear ownership of BYOND resources. No compiler launched in that probe. Collector controls, raw-delete 107/107, policy, syntax, and diff checks passed. See `2026-09-15-apartment-task8-collector-correction.md` and the ledger's final section.
- Previous percentages such as 88% were subjective. Re-estimate from accepted evidence and remaining requirements.

## Required change in approach

1. Audit whether the current plan, expansive test harness, freeze/seal/escrow machinery, and numerous core edits are necessary for the actual threat model. Identify what can be simplified or removed without losing the stated invariants. Separate production defects from test-harness or environment failures.
2. Research comparable shipped systems and authoritative primitives (BYOND/tgstation lifecycle and serialization, secure persistence/atomic replacement and integrity, resource ownership, bounded autosave, adversarial content handling). Cite primary sources and explain transfer limits.
3. Write one decision record with a small architecture, exact security boundary, minimal core hooks, a proportionate acceptance suite, and a completion plan. Explicitly state what the existing design does well, what is overengineered, what is missing, and what must be retained for security.
4. Execute the resulting plan in this isolated worktree. Use a small number of coherent verification passes. Investigate a real failure once at its cause; avoid warning-by-warning or log-line-by-log-line loops. Preserve user processes and inherited artifacts.
5. After correctness is demonstrated, benchmark save frequency and write volume under burst edits, quiet intervals, and sustained editing; load/deload latency; runtime/tick impact and memory where measurable. Record baseline, method, sample size, and before/after results. A benchmark cannot substitute for security evidence.

## Communication and stop conditions

Return decisive milestone reports, not recurring percentage guesses. If evidence shows a necessary change outside the apartment worktree or a genuinely destructive action, provide a concrete reviewable proposal first. Otherwise use the authorization already given to finish the work. Keep all source changes uncommitted and leave a concise final report with passing/failing gates and residual risk.
