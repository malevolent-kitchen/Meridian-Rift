## Player-owned apartments

Module ID: CONDO_APARTMENTS

Deployment status: the pre-client bounded automated gate passed (48/48 TESTING, 3/3 normal UNIT_TESTS including the
five-sample benchmark, and a 0-error/0-warning production compile). A later isolated legacy-client unload failed;
the initiating physical-clear failure remains unresolved despite a passing focused checkpoint safeguard. Deployment
still needs accepted client behavior and operator-verified private-authority ACL/export separation. Fresh tenancy
was chosen for this local trial; an actual deployment must verify its existing-owner cutover decision.
Unsupported construction families continue to fail closed; see the completion-plan ledger for the exact scope.

Ownership is per normalized account ckey and original character slot, not per connected mob or a shared condo
room number. The Real Estate program purchases private interiors in legacy reservations or registered district
units. Shared Ghost Cafe condos remain a separate system.

### Security and persistence

Template perimeter coordinates and captured doors, windows, and atmosphere barriers are immutable to ordinary
player operations. Approved carpet, wood, glass, and other explicitly registered finishes remain editable over
permanent apartment structural plating. A later player-created object of the same type is not template shell.

Ordinary objects remain broadly opt-out: the live instance owns its get_save_vars() contract. Blacklisted,
contraband, holographic, permanent district architecture, and transient objects are excluded or rejected by the
shared policy. There is no per-item serialization-adapter catalog. Graph limits are 200 roots, 20 direct children,
depth 10, 1,000 total objects, and 2,097,152 canonical encoded bytes. One detached prepared envelope supplies
the byte bound for arrival/finish projections, snapshots, restore preflight, and verbatim content commits.
Exact-cap and cap-plus-one tests pass; migration and live-client acceptance remain deployment checks. The default
apartment maps keep the authored freezer contents below the 20-child limit and map its physical capacity to 20.
Their fixed posters, books, bedsheet, and no-access jukebox avoid known saved-state
violations. A bounded emergency medkit replaces the wall-mounted medical vendor; it supplies medical items but
does not preserve the vending function. Map authors must validate generated contents and names against the same
live-placement and save limits.

Audited chair/table/rack/bed stack recipes and furniture-mode RCD construction stage their products on an inert
cell in the actual destination turf, then use the same final graph/envelope admission as ordinary placement.
Rejected construction preserves/refunds the exact source and awards no crafting XP. Mailsorter and flatpacker
flatpacks preserve their exact boards/parts on rollback; constructors that consume original parts and other
unaudited recipes still fail closed inside apartments. Exterior construction keeps its existing behavior.
This finite producer support is not a promise that every construction family is transactional.

Active content is one shard per owner slot:

- Content: data/player_saves/<initial>/<ckey>/condo_apartment_contents/<slot>.json.
- Private authority: data/apartment_authority/<initial>/<ckey>/<slot>.json.
- District assignment ledger: data/apartment_districts/<district_id>.json.

Content carries no entitlement, price, or assignment authority. Exact content bytes are sealed with SHA-256
using a length-prefixed owner binding. The private authority declares the permitted current and previous
content generations and hashes; a stale .new file never grants authority. Verified staging, backup, main,
and authority readbacks provide process-visible recovery evidence, not a demonstrated filesystem fsync guarantee.

The historical per-ckey condo_apartments.json is migration input only. It is not a runtime fallback. Existing
legacy files must not be presented as authenticated until explicit migration succeeds. Pre-cutover authenticity
cannot be reconstructed. Existing-owner cutover needs an operator-approved trusted entitlement inventory and a
frozen bounded content snapshot; neither is present in this worktree. Do not activate attacker-editable legacy
ownership automatically. The 2026-09-26 completion decision separates that explicit cutover from new-tenancy
runtime correctness; it does not claim that the historical migration machinery is implemented or accepted.

### Lifecycle

Meaningful persistent mutations schedule a save after 10 seconds quiet, at most 60 seconds into continuous
editing, with a 30-second retry after failure. Mob movement, carried inventory, ordinary door operation, atmos
processing, damage, and visual refreshes do not constitute persistent edits. Lifecycle fingerprint verification
is the backstop for saved-state changes that did not emit a dirty signal.

An owner leaving checkpoints before checking whether guests remain. Clean checkpoints verify without a new
content generation. Owner identity checks include the original character slot everywhere, including the panel,
mailbox, district door, and departure path.

Every destructive lifecycle operation uses the shared authenticated save-and-unload transaction: legacy empty
release, district slot/block/district teardown, replay/pinning cleanup, sale, and any future template change.
Checkpoint and complete physical preflight precede recursive evacuation. The transaction retains its exact
snapshot, freezes and isolates the saved graph, applies the protected physical replacement, detaches obsolete
protection only after the handoff, and publishes metadata last. Failure preserves the old protected state or
quarantines an unprovable partial result. Ordinary callers must not invoke administrator recovery without save.
The selected real Hotel preview releases its exact claim after auxiliary ownership cleanup. The earlier Dragon
Lair fake-lava map mismatch is corrected, but its startup preview still retains a quarantined claim after an
`unauthorized_qdel_while_active` guard refusal. Its exact refused target has not been identified in the final
logs, and that preview is excluded from the bounded acceptance; no pass is claimed for it.
The exact-target guard must not be widened to make a failing preview appear successful.

The lost-and-found is in-memory, per owner slot. It survives an apartment unload within the round, but not a
server restart. Rejected arrival first attempts to return the object to its source, then reachable storage,
then the owner's mailbox; unsupported raw-loc/constructor paths require containment and a fail-closed checkpoint.

The Unload Apartment (Debug) panel action and button are TESTING-only temporary regression tooling. Remove both
only after the plan's live legacy and district save/deload/reload evidence has been accepted. Compilation and
unit tests alone are not that removal condition.

### Ownership and file boundaries

The apartment subsystem owns private authority, content policy, autosave, and the shared unload transaction.
The district subsystem owns registered blocks/slots and the assignment ledger. Runtime transition tokens protect
in-round load/claim/sale interactions. Sale writes a retained private sold tombstone before paying the captured
round-local bank account. The district projection is removed synchronously before vacancy is published; boot
replay idempotently releases only the exact assignment named by a valid tombstone. Failed projection remains
quarantined, not reissued. Sold contents remain recovery evidence until a later trusted purchase replaces them;
new tenancy advances generation without inheriting the sold content recovery pointer. The bank has no durable
cross-restart balance store, so this does not provide cross-process payment replay. Tombstone backup refresh
failure is logged and requires preservation of its main authority; simultaneous main loss is not guaranteed.
A future reassignment or template-change feature must reuse those boundaries rather than add a direct clear.

Core hooks are narrowly scoped to movable arrival/unconditional movement, turf replacement/tile pre-consumption,
object deconstruction, exact guarded qdel/turf.empty(), and reservation allocation/normalization. Existing specific
tool/item signals protect captured shell instances. APHELION edit tags preserve ownership at core boundaries;
serialization and apartment policy remain module-owned. TGUI interfaces remain in the repository's shared TGUI
interface tree. Instance get_save_vars() and saved-field hooks remain implementation-owned.

### Operator acceptance

The revised completion plan records the bounded automated suite and application I/O benchmark. Before
deployment, follow the [operator acceptance checklist](../../../docs/superpowers/plans/2026-09-27-apartment-operator-acceptance.md)
for the remaining operator and native-client checks. Verify actual service-identity
create/read/replace/delete permissions and inherited ACLs. Every
player/upload/editor/web/export identity must be unable to alter private authority, journals, or receipts, and
those artifacts must never enter exports. A mutable size-check followed by whole-file read is not a hostile-
concurrency-safe bounded read. Migration must refuse without a proven frozen snapshot or a tested native bound.
Do not claim live client behavior, fsync, migration freeze, or deployment ACL guarantees from compilation.

Never place a linked worktree beneath a running server's tmp directory: Server Tasks deletes tmp/ recursively
on startup and shutdown. The isolated apartment verification worktree belongs outside runtime scratch.

The player/content-file threat model does not cover executable, running-process, or private-ledger compromise.
Snapshot/restore rejection reporting uses bounded per-reason aggregates, redacted structured logs, and a
five-minute owner/reason notification cooldown with carried suppressed counts. Coalescing, cooldown and
redaction tests pass; complete authentication/ownership routing and context fields remain Task 9 requirements.

### References

- docs/superpowers/specs/2026-08-29-apartment-anti-grief-design.md — authoritative design.
- docs/superpowers/plans/2026-08-29-apartment-anti-grief.md — implementation and acceptance matrix.
- docs/superpowers/plans/2026-09-08-apartment-astra-pass-3.md — prior reconstruction and verification.
- docs/superpowers/plans/2026-09-08-apartment-astra-pass-4.md — final authorized review, verification and blockers.
- docs/superpowers/plans/2026-09-26-apartment-completion-decision.md — revised architecture and sale failure model.
- docs/superpowers/plans/2026-09-26-apartment-completion-plan.md — current execution and acceptance ledger.
- docs/superpowers/plans/2026-09-26-apartment-core-necessity-audit.md — file-by-file shared-hook assessment.

### Credits

Original design and implementation: Claude (Anthropic), working with vinylspiders.
