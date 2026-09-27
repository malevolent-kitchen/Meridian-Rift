# Apartment completion decision

Date: 2026-09-26. Status: assessment complete; execution and acceptance pending.

## Product and security boundary

The deliverable is usable apartments with an immutable template-authored shell, editable approved floor finishes, broad object-owned persistence, bounded autosave, and safe save-before-unload. It must work for both reserved legacy interiors and fixed district slots. A client or editor of a content file must not choose ownership, purchase entitlement, template, district assignment, shell geometry, or an unauthenticated object graph.

Server code, the service account, private authority files and their backups are trusted. A compromised service account or a newly malicious server-side proc is outside this boundary. Existing player-accessible procs and ordinary item callbacks are inside it. Direct `loc` and raw `del` paths therefore need an audit of real callers; a test-only adversarial override is useful fault injection, but its existence does not establish a player exploit.

The two-generation file protocol provides verified process-visible recovery. It is not an atomic multi-file filesystem transaction or a demonstrated power-loss guarantee. Private-ledger SHA-256 authentication depends on the ledger and backups being outside the content attacker's write/export capability. Local tests cannot establish production ACLs or recover the authenticity of old attacker-editable entitlement files.

## What remains

Retain these six units and their existing interfaces:

1. `apartment_security.dm`: coordinate policy plus provenance-bound shell components. Trusted templates own structure; content files own only finishes and ordinary contents.
2. `apartment_persistence_policy.dm`: common object/graph/value limits, exact floor-finish registry, and current-instance `get_save_vars()` contracts.
3. `apartment_content_store.dm`: one detached canonical envelope, owner-bound digests, private authority and recoverable current/previous generations.
4. `apartment_autosave.dm`: a generation-bound dirty state with one timer, 10-second quiet delay, 60-second maximum and 30-second failure retry; lifecycle capture remains the unsignalled-field backstop.
5. The load/unload coordinator: reserve authority across yields; checkpoint before destructive work; evacuate living occupants; prohibit publication of an incompletely cleared/replaced footprint. Preserve quarantine and retained recovery state on real partial failure.
6. District ownership: server-controlled assignment and purchase identity; content authentication never creates entitlement.

These boundaries fit the shipped-system comparisons in [the primary-source review](2026-09-26-apartment-primary-source-review.md). In particular, upstream turf replacement requires an early cancellation point, automatic BYOND object serialization is too broad for the trust boundary, and SQLite's recovery ordering supports retaining a verified old generation without pretending DM has a database transaction primitive.

## What changes in the approach

The old verification runner is 5,422 lines and its final stop occurred before compilation because a resource collector could not prove ownership. Its strict logging machinery is not part of the apartment product. Replace its use with a small task-owned launcher: unique output names, retained process handle, bounded execution, raw logs, exit code, source fingerprint and fresh artifact checks. Never stop or remove inherited processes, locks or artifacts. Old reports remain evidence, not executable policy.

The frozen 289 test names are a historical inventory, not a product definition. Keep useful tests, classify their coverage, run real bootstrap plus coherent contract groups, and report every failure/unreached case. Require both container kinds and real templates. A passing prefix, synthetic cleanup bypass or disabled reference tracking cannot establish success. One large source-driven correction batch follows the first complete diagnostic pass; there is no approval loop for every new log line.

Do not replace the existing escrow and guarded-clear system wholesale before obtaining a current native baseline. Its snapshot isolation, arrival barrier and quarantine prevent real duplicate/loss and living-deletion hazards across yielding map replacement. Conversely, arbitrary callback rollback, multiple identity copies and per-target cleanup authorizations must justify themselves against a real lifecycle path. Simplify at the owner when the actual native evidence identifies a false refusal; do not keep widening a generic capability for every decoration type. Full non-yielding map teardown is rejected: item destruction and map loading can yield, and removing scheduling would transfer the cost into a long server stall.

Durable purchase/payment replay and hostile legacy import are different trust transitions from ordinary content saves. They cannot be declared complete by passing unload tests. Keep the existing fail-closed runtime treatment of unauthenticated legacy files; do not silently mint entitlement from them. Finish the bounded product paths first, then explicitly disposition the remaining transition work with evidence. Changing existing-owner data or deployment permissions requires the actual operator context; no inherited data is migration input for this run.

## Current concrete failures and gaps

- The last native four-case run passed its selected assertions, but real startup previews retained claims. The fake-lava map correction removed one demonstrated initializer defect; it did not prove cleanup or native shutdown.
- Later full-project compilations reported invalid static-variable accesses in unchanged `status_display.dm` and `color_adapter.dm`. The source pattern is ordinary. Reproduce with the normal native compiler and isolate compile profile/toolchain effects before editing those victims. The repository pins BYOND 516.1685; previous diagnostics used 516.1687.
- The module currently refuses stack/RCD/flatpack construction in apartments. This is an explicit security fallback, not working controlled construction.
- The module overview itself says legacy migration and durable ownership/payment/sale replay are unfinished. No estimate overrides those facts.
- A native test process is server evidence, not native client interaction evidence. The debug button and visual finish behavior require a client trial if a usable client surface is available.

## Minimum acceptance

Acceptance is five contracts, rather than a fixed number of test names:

1. Shell: all mapped supported wall/floor/door/window/barrier families survive representative real player attack entrypoints; same-type unprotected controls still work; approved finishes remain editable and cannot remove the structural bottom.
2. Content: admission, canonical save and restore agree on graph and byte limits; forged bytes never reach constructors or turf replacement; owner/slot substitution fails; current/previous crash states recover only a ledger-authorized generation.
3. Timing: burst edits coalesce, sustained edits checkpoint within 60 seconds, failed saves retry at 30 seconds, mob-only movement writes nothing, owner exit checkpoints while guests remain, and stale generation callbacks cannot save a new load.
4. Lifecycle: actual legacy and district load/save/unload/reload work, all real previews release their claims, living occupants survive, a failed save preserves the live apartment, and partial destructive failure withholds the footprint instead of republishing it.
5. Product: ordinary admitted item construction and TESTING deload work, normal builds reject forged debug actions, and ownership changes cannot create a free or cross-owner apartment. Existing-owner cutover and deployment authority permissions are separately explicit, never assumed.

Only after these correctness contracts pass, measure physical write count/bytes, capture/commit CPU and wall time, real load/unload time, and memory where the process permits it. Report baseline and repeated samples. A scheduler simulation is useful timing evidence but not a native performance benchmark.

## Sale commit refinement

Sale is load-bearing, not deferred payment infrastructure. The previous implementation deleted content and authority before asynchronously updating the district ledger; partial deletion could orphan an otherwise active entitlement. Replace that sequence with one verified owner-bound `sold_at`/`sold_round_id` tombstone in the existing private authority shard. Ordinary load/save/sale reads reject sold shards. Retain contents as recovery evidence; a later trusted purchase advances the same generation counter but never inherits the sold content's previous-generation pointer.

The tombstone is the logical commit. Write and verify the sold backup before publishing the sold main; report success only after both deny ownership. Then credit the captured in-round bank account once and synchronously remove the exact district assignment before publishing vacancy. If district publication fails, retain/quarantine its exact ownership token; boot replay releases only a matching owner/slot/district/block tuple backed by the private tombstone. Missing or invalid authority is not evidence of sale. Replaying an already removed projection is idempotent; a newer owner's assignment is never removed. Repurchase cannot overwrite a tombstone while its old district projection still needs recovery.

This applies the single-commit/idempotent-projection principle from [Microsoft's transactional-outbox sample](https://learn.microsoft.com/en-us/samples/azure-samples/cosmos-db-design-patterns/transactional-outbox/), not its Cosmos transaction guarantee. [Stripe's idempotency contract](https://docs.stripe.com/api/idempotent_requests) likewise motivates rejecting repeated operations, not pretending the local bank has durable replay. `bank_account.adjust_money()` only updates a round-local balance/history: cross-process exactly-once bank credits require a wider durable economy and are outside current economy semantics. [SQLite's failure model](https://www.sqlite.org/atomiccommit.html) further distinguishes readback from ordered durable flushes; BYOND/rust-g here exposes no demonstrated fsync transaction. Backup-write refusal leaves active main untouched; recoverable main-write failure restores active main for same-round retry. An interrupted or irrecoverably torn main after sold-backup publication can recover denial before sale acknowledgement: content evidence remains intact, but entitlement/payment reconciliation requires operator recovery. Deployment must preserve private authority main, backup, and sold records together.
