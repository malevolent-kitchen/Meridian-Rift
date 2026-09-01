# Apartment Anti-Grief Security Design

## Outcome

An owned apartment has an immutable structural envelope throughout its loaded lifetime. Normal gameplay may open its doors and may add, remove, break, or replace approved decorative floor finishes, but it may not create a hole through a wall, the structural floor, a protected door/window, or an atmospheric seal.

The same policy decides whether state may enter a live apartment, remain there, be serialized, and be restored. Ordinary edits autosave after 10 quiet seconds, continuous editing checkpoints at 60 seconds, and lifecycle boundaries synchronously verify and save before anything unloads.

This design covers both legacy floating condo reservations and fixed district slots. `SSapartments` owns apartment content, policy, and loaded-lifecycle state. `SSdistricts` continues to own district/block/slot allocation.

## Research Basis

The design was checked against the repository guidance and a full Meridian MCP parse of `tgstation.dme`, rather than inferred from type names alone.

| Evidence | Design consequence |
| --- | --- |
| `code/game/turfs/change_turf.dm` sends `COMSIG_TURF_CHANGE`, deletes the old turf, and copies the old signal tables to the replacement turf. It does not copy traits. | Per-coordinate policy belongs to the apartment container. A new cancellable pre-change signal is registered on each governed turf and survives legal finish replacement; a turf trait is not the source of truth. |
| `ScrapeAway()` and `place_on_top()` both converge on `ChangeTurf()`. `/obj/item/stack/tile/place_tile()` uses `place_on_top()`. | One central `ChangeTurf()` gate can preserve the structural bottom while still permitting carpet, wood, and glass. A blanket protected-turf check in `ScrapeAway()` would incorrectly block legal flooring. |
| `condo_rederive_baseturfs()` currently runs after district content restore and rebuilds a turf stack from the finish type's ordinary initial baseturf. | For an owned slot, re-derivation must run before layout normalization/capture and must not run after restore. A post-restore invariant checks every finishable bottom entry. |
| `code/game/atoms_movable.dm` sends `COMSIG_MOVABLE_PRE_MOVE` from normal `Move()`, but `doMove()` and `abstract_move()` assign `loc` without it. | Protected objects need a separate cancellable unconditional-move signal in both direct movement paths. Expanding the semantics of the existing signal would risk unrelated listeners. |
| `/obj/deconstruct()` runs `handle_deconstruct()` before the existing deconstruct signal. `qdel()`, including `force = TRUE`, honors `COMSIG_PREQDELETED`. | Add a pre-deconstruct cancellation point before debris or side effects, then retain pre-qdel as the final deletion gate. |
| `base_item_interaction()` invokes `tool_act()` before the generic local item-interaction signal, but `tool_act()` already emits behavior-specific primary and secondary tool-act signals before recipes or `*_act()` implementations. Existing local and ranged item-interaction signals cover the remaining item paths. `rcd_create()` rejects `INDESTRUCTIBLE` targets before delay, resource use, or `rcd_act()`. Nar'Sie and singularity overrides can still perform work before a reusable signal. | Reuse the existing tool/local/ranged interaction boundaries and the RCD indestructibility preflight instead of adding redundant atom or RCD signals. Keep explicit early guards only for supported perimeter-family overrides that mutate before those boundaries. |
| District map inspection found permanent district-slot airlocks and invisible fan barriers in the block maps, while apartment interior templates contain their own walls/windows. | Interior template provenance and district-block architecture are captured separately. Protecting only `created_atoms` from an interior template would leave the exterior door and atmospheric seal exposed. |
| `/datum/json_database/queue_save()` checks `save_queued` but never sets it, and the existing `save_now()` does not cancel the queued callback. | Generic save scheduling must be repaired before it is used for the trusted authority ledger or apartment lifecycle flushes. |
| `dependencies.sh` pins rust-g 6.2.0. Its official [file implementation](https://github.com/tgstation/rust-g/blob/6.2.0/src/file.rs) creates parent directories and syncs writes, but writes the target directly and reports errors to DM. | Capture the returned error, use an explicit `.new` content stage, and always read back/hash/validate before authority advances. |
| `.github/guides/STANDARDS.md` requires `PROC_REF`/`TYPE_PROC_REF` signal handlers and server-side TGUI validation; `.github/guides/STYLE.md` requires time macros and spaced bit flags. | All signal registrations and UI authorization remain typed and server-authoritative, and constants use `10 SECONDS` and `(1 << 11)` style. |
| `code/modules/unit_tests/README.md` and `.github/guides/RUNNING_A_SERVER.md` distinguish unit tests, compilation, and a live DreamDaemon server. | Automated attack-path tests are required, but the TESTING-only button and load/restart behavior also require live verification. |

The parsed map evidence includes 4 district-slot doors and 4 invisible fan barriers in `district_block_standard.dmm`, 160 of each in `megabuilding_block.dmm`, and 40 of each in `lower_district.dmm`. The purchasable `1br_lower.dmm` and `2br_lower.dmm` interiors contain ordinary rust walls plus indestructible full-tile windows; `district_interior_standard.dmm` contains indestructible iron walls. These are fixtures for the capture tests, not hard-coded production counts.

## Security Claim and Boundary

Within normal, player-accessible game code, every structural mutation must pass a fail-closed apartment guard. This includes explosions, damage, fire, acid, lava, EMP, bullets, tools, RCDs, deconstruction, `qdel()`, normal and forced movement, rotation, singularities, Nar'Sie conversion, and hostile restore data.

The save design detects edits to an untrusted apartment content file as long as the attacker cannot also modify the server-private authority ledger. The authority ledger must live outside the per-player content tree and be writable only by the game service account. The repository's rust-g interface exposes SHA-256 hashing but no HMAC primitive, so this design does not invent a home-grown keyed MAC. An attacker who can alter executable code, process memory, the private authority ledger, or its filesystem permissions is a server compromise and is outside this feature's security boundary. Protecting against that class requires a secret held outside the game process or an authenticated external store.

Raw `del()` and direct `loc =` assignments outside the audited engine paths cannot be intercepted generically in DM. Acceptance therefore includes a static audit proving that the supported shell type families have no player-reachable raw bypass. New mutation code touching those families must use the guarded APIs.

Administrator force operations and trusted template lifecycle operations are outside the player threat model. They use narrowly scoped bypass flags, detach protection only after a successful save, and log their reason.

## Invariants

The implementation is not acceptable unless all of these remain true:

1. Every loaded coordinate is classified by its owning apartment as immutable shell or finishable floor.
2. An immutable shell coordinate cannot change turf type or baseturf chain through an untrusted call.
3. A finishable coordinate always has `/turf/open/floor/plating/apartment_structural` at the bottom of its baseturf chain.
4. A finishable coordinate can become only structural plating or an exact approved finish type.
5. Every captured perimeter object remains the same live instance at its captured coordinate until trusted teardown.
6. An object created later with the same type as a shell object is not protected merely because of its type.
7. A state graph rejected by restore is also rejected by live placement, and admitted live state can be saved without truncation.
8. Server-owned identity, entitlement, template, price, and district allocation never come from the content file.
9. No restore entry is instantiated and no turf changes until the authenticated record's complete type/shape/value graph has passed structural validation and budget accounting; no saved field is applied until every field passes the new object's exact current `get_save_vars()` contract.
10. No unload, sale, template swap, district clear, or debug deload destroys live state before a synchronous verified content commit.

## Container-Owned Layout Policy

Each loaded reservation or district slot owns a `/datum/apartment_layout_policy` with:

- A normalized owner key built from ckey and `mind.original_character_slot_index`.
- A monotonically increasing `load_generation` unique to that load of the apartment.
- Bottom-left turf, width, height, and the loaded template identity.
- `offset_kinds["x,y"]`, containing `APARTMENT_OFFSET_IMMUTABLE_SHELL` or `APARTMENT_OFFSET_FINISHABLE_FLOOR`.
- Weak references and expected offsets for captured interior shell objects.
- References to any district-block shell protection associated with the slot.

Capture occurs after template load and rotation, but before content restore. Every closed structural turf is immutable. Every eligible open interior floor is finishable and is normalized so that the bottom of its baseturf chain is apartment structural plating. Unexpected space, openspace, lava, chasm, or an unclassified coordinate aborts the load instead of silently becoming editable.

For district interiors, the existing generic baseturf re-derivation runs before capture to remove inherited district-sky stacks. Layout normalization then installs apartment structural plating. The generic helper must not run again after saved finishes are restored, because doing so would replace the protected bottom with each finish type's ordinary initial plating. Restore ends with a complete bottom-baseturf assertion.

The container's offset table is authoritative. A helper resolves a live turf to `(container, offset, load_generation)` and rejects stale or ambiguous ownership. Signals attached to a turf are only an enforcement transport; they do not define membership.

## Turf Enforcement and Decorative Finishes

Add `COMSIG_TURF_PRE_CHANGE(path, new_baseturfs, flags)` and `COMPONENT_BLOCK_TURF_CHANGE`. `ChangeTurf()` emits it after resolving no-op/special paths but before the `CHANGETURF_SKIP` branch or any deletion. A nonzero blocking result returns the existing turf unchanged.

The apartment handler applies this policy:

- `CHANGETURF_IGNORE_APARTMENT_SHELL` permits only a trusted lifecycle caller. The flag value is `(1 << 11)` and its callers are statically audited.
- Any untrusted `CHANGETURF_SKIP` call is rejected on both immutable and finishable coordinates, even when the requested top type is approved; skip construction bypasses the prospective baseturf guarantees.
- An immutable offset rejects every untrusted change.
- A finishable offset accepts only `/turf/open/floor/plating/apartment_structural` or an exact key in `GLOB.apartment_finish_adapters`.
- The prospective bottom baseturf must still be `/turf/open/floor/plating/apartment_structural`; otherwise the change is rejected even when the top type is approved.
- Closed turfs, space, openspace, lava, chasms, and any path resolved only through a broad parent type are rejected.

Because `ChangeTurf()` copies signal tables, the same coordinate handler governs every replacement finish. `ScrapeAway()` needs no apartment-specific edit: it already preserves the bottommost baseturf and converges on the central gate. `make_plating()` therefore removes a finish only as far as apartment structural plating.

The layout policy also registers durability handlers and applies scoped resistance on governed turfs. Immutable coordinates cancel explosion, damage, bullet, fire/acid, EMP, and conversion effects before they can accumulate broken state or side effects; the structural plating type is itself indestructible. The lifecycle policy records and restores only resistance bits it added. Wall dismantling and other overrides that spawn girders/materials before `ChangeTurf()` receive an immutable-offset early return, so a canceled final replacement cannot duplicate debris. An approved visible finish on a finishable coordinate keeps its normal damage/burn/break behavior, while the central pre-change gate ensures the result cannot pass below structural plating. This distinction prevents ordinary mapped rust walls from becoming permanently zero-integrity husks while still allowing replaceable carpet or glass to wear normally.

The current `condo_constructible = TRUE` assignments on `/turf/open/floor` and `/turf/closed/wall` are removed. Approved finishes are explicit concrete paths, beginning with the purchasable templates' existing carpet and wood variants and the deliberately supported glass tiles. A compile/runtime fixture enumerates every purchasable template's starting floor types and fails if one is neither an approved finish nor immutable structure.

A preflight signal in tile placement runs before `/obj/item/stack/tile/place_tile()` consumes a tile. This uses the same finish registry as `ChangeTurf()`, preventing a denied tile from being consumed even though the central turf gate remains the final authority.

Decorative finishes are allowed to suffer their normal behavior. For example, a glass finish may break or a carpet may burn back to structural plating. That is not a perimeter breach because the structural bottom cannot be removed.

## Protected Perimeter Objects

Protection is provenance-based and instance-specific:

- Interior shell objects are selected from the map loader's `created_atoms` after rotation and linked to the layout policy before restore.
- District exterior `/obj/machinery/door/airlock/district_slot` and `/obj/structure/fans/tiny/invisible` instances are captured when `SSdistricts.register_block_instance()` registers a block. Their protection lasts until trusted whole-block teardown.
- Supported interior roots include every door family actually allowed in apartment templates (airlocks, windoors, and firedoors), windows/full-tile glass barriers, and atmospheric barrier objects. Exact shell adapters enumerate their tool/item/conversion entrypoints. A template coverage test rejects an unsupported mapped door or declared barrier rather than leaving it unprotected; poddoors/shutters, grilles, or real atmos machinery must gain an adapter before a template may use them as perimeter. A later same-type player construction is an unprotected control.

Each protected instance receives `/datum/component/apartment_shell_protection`, indestructible/fire/acid/lava resistance while attached, its expected turf, and its protection owner/generation. Normal door opening, closing, bolting, and access checks remain operational because they do not replace or move the instance. Construction tools, airlock wire/electronics removal, window/windoor frame disassembly, fan wrenching, repainting/conversion, RCD deconstruction, emag mutation, and other structural item interactions are denied on captured shell instances.

### Mutation Gate Matrix

| Mutation family | Required gate |
| --- | --- |
| Explosion | Existing `COMSIG_ATOM_PRE_EX_ACT`, returning `COMPONENT_CANCEL_EX_ACT`. |
| Damage and bullets | Existing damage/bullet signals plus temporary resistance, returning the appropriate cancellation flags. |
| Fire, acid, lava, and atmos heat | Resistance flags and the damage gate; representative type overrides are tested. |
| EMP | Existing pre-EMP signal, returning `EMP_PROTECT_ALL`. |
| Normal movement and rotation | Existing `COMSIG_MOVABLE_PRE_MOVE` and pre-direction-change signals. |
| `forceMove()`, `moveToNullspace()`, and `abstract_move()` | New `COMSIG_MOVABLE_PRE_UNCONDITIONAL_MOVE(destination, move_kind)` emitted before direct `loc` assignment. |
| Clean or violent deconstruction | New `COMSIG_OBJ_PRE_DECONSTRUCT(disassembled)` emitted before `handle_deconstruct()`. |
| Deletion | `COMSIG_PREQDELETED`; any nonzero return blocks even `qdel(force = TRUE)`. Trusted teardown detaches first. |
| Tool and item acts | Register every primary and secondary `COMSIG_ATOM_TOOL_ACT(tool_type)` plus the existing local and ranged item-interaction signals with `PROC_REF`; the behavior-specific tool signals fire before recipes and `*_act()` implementations. |
| RCD | Reuse the existing `INDESTRUCTIBLE` rejection in `rcd_create()` before cost, delay, or `rcd_act()`. Turf construction is additionally constrained by `rcd_vals()`, tile preflight, and the final `ChangeTurf()` policy. |
| Nar'Sie, singularity, rust/conversion, and emag overrides | Early `is_apartment_shell_protected(src)` returns in the supported wall/window/airlock/windoor/firedoor implementations before color, spawn, unanchor, debris, state mutation, or qdel side effects. |

Signals form the reusable defense. The explicit type-family early returns close override-specific side effects such as a cult replacement spawning even when a later qdel is canceled. Automated tests pair every protected target with an unprotected same-type control so the guards cannot accidentally make all station architecture indestructible.

## One Persistence Policy for Placement, Save, and Restore

`/datum/apartment_persistence_policy` deliberately uses two different eligibility models:

- Objects are opt-out. Any ordinary `/obj` may persist unless the shared type blacklist, contraband/hologram policy, transient classification, permanent district architecture rule, or another explicit deny rule rejects it.
- Turf finishes are opt-in. Only an exact concrete finish path in the finish-adapter registry may replace a finishable coordinate.

Object state remains implementation-owned through `get_save_vars()`. Apartment persistence removes structural/damage, atmos, direction, and raw icon-resource fields; stable-sorts the remaining field names; and canonicalizes bounded scalars, resolved typepaths, and acyclic bounded lists. Names, icon states, pixels, colors, stack counts, and common booleans receive shared semantic checks. Smoothing-derived `icon_state` is excluded. An unusual implementation can override `condo_validate_saved_var()` and `condo_after_state_restored()` without adding a datum to every object or maintaining a second type catalog.

Authentication precedes parsing and object construction. After authentication, the loader preflights the entire exact type/offset/container graph and shared budget before the first `new`. Because `get_save_vars()` is an instance proc and may be instance-sensitive, the permitted object is then constructed, its saved field names are intersected with its current contract, and all decoded values are validated before any field is applied. This is compatible with broad opt-out support; claiming pre-construction per-type field validation would require a duplicate schema registry and would be false.

The policy returns:

- `APARTMENT_PERSIST_TRANSIENT`: may pass through but is neither counted nor saved, including mobs, projectiles, smoke, and visual effects.
- `APARTMENT_PERSIST_ALLOWED`: the object passes the opt-out policy and the complete graph fits all budgets, or the turf has an exact finish adapter.
- `APARTMENT_PERSIST_DENIED`: blacklisted, contraband, unique, administrative, unsafe, or malformed state; it may not remain as apartment property.

One `/datum/apartment_persistence_budget` is used by live admission, snapshot, and restore:

- 200 top-level persistent objects.
- 20 direct persistent children in any container.
- 10 container levels.
- 1,000 persistent objects across the complete recursive graph.
- 2 MiB for one canonical apartment content file.

An already-live object crossing into apartment ownership is checked before location assignment by one opt-in destination signal emitted from base `Move()`, `doMove()`, and `abstract_move()`. Only governed apartment turfs and tracked persistent containers listen. The exact prospective graph removes the live root from its old apartment representation when applicable and inserts it once at the new destination/depth/offset/order, then prepares the complete next canonical envelope; it never relies on a subtree byte delta. A carried inventory moving with a mob is transient and does not dirty or consume apartment budget, while dropping its root validates the entire subtree. Nullspace removal has no destination signal. Non-apartment movement retains its behavior and pays only an empty listener lookup.

Storage and closet checks remain early-feedback paths; the destination signal is their final just-before-location authority. Tile placement extends the existing pre-tile signal with prospective direction and prepares the exact envelope before stack consumption, while `ChangeTurf()` remains the central bypass defense. Post-arrival/initialization hooks remain a synchronous fail-safe for `new(loc)`, engine-forced creation, later initializer mutation, and third-party paths: a denied object is returned to its prior safe turf or bounded lost-and-found under a recursion guard.

Exact construction bytes do not exist before an instance-sensitive object is created and finalized. Controlled construction therefore performs a no-instantiation type/destination/policy/budget check before delay or charge and after every yield, finalizes the actual result outside apartment ownership under a recoverable caller transaction, and prepares the exact six-key envelope from that live instance's `get_save_vars()` before admission and irreversible source/resource commit. Denial refunds/restores the source and disposes of the staged result; a family without a reliable rollback boundary is denied inside owned apartments. Family hooks contain no serialization schema. This explicitly replaces the impossible requirement to predict arbitrary item bytes before `new` without introducing per-item byte, footprint, or field adapters.

Lost-and-found is in-memory recovery, not a second unbounded store. Per owner it uses the same 200-root and 1,000-recursive-object ceiling. When full, an otherwise safe rejected item is ejected to the resolved exterior/safe turf; unsafe/contraband handling follows the existing blacklist policy. Repeated placement cannot grow an unbounded list.

Snapshot recomputes the complete canonical budget and fingerprint rather than trusting live counters. Invalid live state is a security fault: quarantine/drop it according to the same policy, log the discrepancy, and abort the save unless a second clean snapshot fits. Normal admitted state is never silently truncated.

## Authenticated Content and Server-Owned Authority

Apartment persistence is split into two stores.

### Private authority ledger

The authority ledger is sharded into small server-private files at `data/apartment_authority/<initial>/<ckey>/<slot>.json`. The path is derived only from normalized server-side identity; it is never accepted from content or UI input. A normal purchase authority contains:

- Owner ckey and original character slot.
- Entitlement, template, price/acquisition metadata, and district allocation reference.
- Current and previous content generation and SHA-256 digest.
- Last successful commit metadata and schema version.

Deployed schema-1 purchase authorities remain active. Schema 2 adds explicit active/pending/tombstone state and purchase/legacy origin. A migration-origin authority also binds immutable run/manifest/source/journal identity, prepared content identity, and a verified per-record receipt digest. Structural validation may recognize pending for recovery; every normal entry/load/commit/UI/sale/unload path uses active validation and rejects pending or tombstoned records; the migration transition validator permits only the exact receipt-backed pending-to-active transition. Later gameplay commits preserve immutable migration provenance and receipt binding.

All purchase, entry, sale, template, and district decisions read this ledger or the existing trusted district allocation. Browser data and per-player content never supply authority. District ownership must agree with both stores; disagreement fails closed and alerts administrators.

The private authority shard and district ownership registry are two durable stores and therefore cannot be updated safely by one synchronous write plus one fire-and-forget `json_database` timer. Every ordinary purchase, reassignment, and sale uses a normalized-owner lock, an exact slot lock, and an immutable operation journal containing the verified before/after bytes and identities for both stores. District registry writes become synchronous typed write/read-back operations at this boundary. Boot replay deterministically finishes or restores the journaled operation; any unjournaled disagreement is preserved as `CONFLICT`, never guessed from file timestamps. Payment is committed only after a purchase has a verified active authority and matching assignment. Sale checkpoints and unloads first, then commits a runtime-inaccessible sale tombstone and matching district release before credit; old content is garbage-collected only after that logical commit, so a delete failure is retryable evidence rather than partial data loss. A failure before the commit point leaves the exact prior authenticated apartment loadable and charges or credits nothing.

### Untrusted content files

Each character slot receives a separate bounded file beneath its player-save directory, for example `condo_apartment_contents/3.json`. It contains only:

```json
{
  "schema_version": 2,
  "generation": 42,
  "owner_binding_sha256": "...",
  "objects": [],
  "turfs": [],
  "environment": {}
}
```

The exact encoded bytes are hashed with rust-g SHA-256. The digest is stored only in the private authority ledger. The digest authenticates the complete byte representation; the owner key and generation are also checked against the authority entry, preventing cross-slot substitution.

### Commit protocol

1. Build a fresh canonical list in stable key and row-major order. Never mutate or round-trip an untrusted list. Provision and verify the derived content/authority parent directories; failure returns a typed commit error and creates no entitlement.
2. Encode once and reject more than 2 MiB before any disk write.
3. Write `<content>.new`; read it back, check the raw length, decode/shape, generation, and SHA-256.
4. Copy the currently authenticated main file to `.savebac`. Never overwrite a valid backup with an unauthenticated main.
5. Replace the main file from the verified `.new` data and verify the main bytes again.
6. Move the authority entry's current generation/digest to previous, install the new pair, and synchronously save/verify the private ledger.
7. Retain `.savebac` as the previous generation and remove `.new`.

If the process dies before step 6, the old authority digest still authenticates `.savebac`. If it dies after step 6, main authenticates as current and backup as previous. Load tries only those two declared generations. A main/backup pair with no matching authority digest is rejected and the apartment loads a safe empty content state without changing entitlement.

The generic `json_database` queue flag/timer bug is fixed first. The base constructor remains `/datum/json_database/New(filepath)` for every existing caller; generic code gains only stoppable scheduling, explicit load status, verified generations, typed write results, transactional replacement, and narrow protected I/O/backup-policy hooks. The condo module owns `/datum/json_database/apartment_authority`, whose constructor applies the 2 MiB `length(file(path))` gate before `file2text()` for both main and backup and retains the previous verified generation. A missing new shard and a corrupt main/backup pair are distinct states. Authority mutation refuses the corrupt state instead of treating it as an empty ledger. Save operations return a typed success/failure result after write/read-back/expected-content verification instead of crashing through `ASSERT`; failed transactional authority updates restore the prior cached authority entry. A synchronous `save_now()` cancels any pending stoppable timer so a stale callback cannot rewrite data after a lifecycle flush. Sharding prevents an ordinary apartment autosave from rewriting a global ledger whose cost grows with total player count.

Legacy version-1 data is imported only by an explicit one-time post-district-init migration from a frozen, server-owned input snapshot. Current DM/RustG reads are whole-file operations after a separate size check, so a run requires verified ACLs that deny concurrent writes, a fixed derived path root with no reparse-point escape, byte-identical source/backup bytes, pre/returned/post byte counts, and matching digests; otherwise migration refuses unless a true native read-at-most API is added. The generic legacy `json_database` is never constructed.

The v1 decoder validates exact shape and budgets before atom creation and uses one strict representation-level conversion rather than per-item adapters. Normal runtime persistence remains broad opt-out and continues to serialize each allowed live object's own `get_save_vars()`. Hostile legacy migration is narrower only at construction: an exact migration-safe type registry must approve constructor side effects before `new`, and any unsupported type rejects the entire owner record with zero initialization. A turf reservation is spatial staging, not a capability sandbox.

Each accepted owner advances monotonically through an immutable prepared journal, exact prepared content, a normal-runtime-inaccessible `migration_pending` authority, an immutable no-content receipt, and receipt-bound activation: `EMPTY -> PREPARED -> ORPHAN_CONTENT/PENDING -> CERTIFIED_PENDING -> ACTIVE`; mismatched artifacts are preserved as `CONFLICT`. The aggregate run report is derived evidence, not activation authority. District staging must use the current room-type template and reproduce real rotation/mirroring. Staging cleanup synchronously verifies the exact footprint and reservation return before another record. Runtime never silently creates authority from a legacy file. Pre-migration authenticity cannot be reconstructed cryptographically; security begins with the newly authenticated commit.

## Restore Sanitization

Load performs these phases in order:

1. Resolve authority by normalized ckey and original slot; reject missing/mismatched entitlement.
2. Read main and backup as bounded raw text. Match the exact-byte digest against an authority-declared current or previous generation before JSON decode of the selected candidate.
3. Decode the authenticated candidate, require its embedded generation to equal the matched authority generation, require schema version and exact dictionary/list shapes, and reject unknown top-level keys.
4. Validate all turf offsets, object offsets, types, vars, nesting, duplicates, and budgets into an isolated canonical in-memory graph.
5. Require every turf offset to be finishable and every prospective bottom baseturf to be apartment structural plating.
6. Resolve only exact allowed type paths. After construction, intersect saved field names with that exact live instance's current `get_save_vars()` contract and strictly sanitize common bounded values plus explicitly reviewed exceptional hooks; strip integrity, resistance, ownership, location, area, and executable/reference-like state. Do not maintain a duplicate per-item field registry.
7. Under lifecycle autosave suppression, apply approved finishes and then instantiate approved objects. Any unexpected application failure aborts and clears the partial content under the trusted teardown path.
8. Establish the successfully restored generation/fingerprint as the clean baseline.

Probable tampering is summarized once per apartment load, with per-reason counts. Invalid serialized types are never instantiated for quarantine or inspection.

## Autosave State Machine

Ten seconds is the recommended quiet period: it absorbs drag/rearrangement bursts without making a normal edit wait long enough to be surprising. A 60-second hard maximum bounds loss during continuous decorating, and a 30-second retry avoids a failed disk repeatedly hammering the server.

Each loaded owner key has one `/datum/apartment_dirty_state`:

- Container weak reference and `load_generation`.
- `revision`, `saved_revision`, and last canonical fingerprint.
- `first_dirty_at`, `last_dirty_at`, and one stoppable timer id.
- `save_in_progress`, `suppression_depth`, and `unload_in_progress` guards.
- Retry count/next retry time and rate-limited denial counters.

The first meaningful mutation increments the revision and schedules one callback for `min(last_dirty_at + 10 SECONDS, first_dirty_at + 60 SECONDS)`. Later mutations update the revision and due time without creating another timer. A callback carries owner key, weak container reference, load generation, and captured revision; any mismatch makes it a no-op. An early callback reschedules only the remaining interval.

A canonical build records owner key, container reference, load generation, and revision before and after traversal. If generation changes, the result is discarded. If revision changes before disk commit, an ordinary autosave reschedules from the newer state; a lifecycle deload blocks new persistent mutations and retries a stable snapshot. A successful authenticated commit clears dirty state only if its captured revision is still current. An edit that lands after a valid commit remains dirty. Failure preserves the last authenticated generation, keeps the apartment dirty, and retries after 30 seconds.

Dirty events are limited to state the canonical serializer actually persists:

- Approved object admission, removal, top-level/container movement, and deletion.
- Persisted direction and common state changes that expose an existing prompt signal.
- Approved finish changes.
- Committed environment-panel changes.

Mob movement, carried inventory motion, door open/close animation, bolts, atmos processing, damage/integrity, smoothing, generic icon refresh, projectiles, smoke, and visual effects do not dirty content. Persistence trackers use generic movement/deletion/direction/nesting signals for prompt scheduling. Arbitrary implementation-owned fields returned by `get_save_vars()` do not require per-item signal adapters: the bounded periodic canonical fingerprint audit detects them and enters the same 10/60 scheduler, while lifecycle flushes always rebuild and compare the fingerprint as the final backstop. Tests mutate both prompt-signal state and an otherwise unsignalled fixture field and require the expected revision/write timing.

Template load, rotation, restore, quarantine bounce-back, shell repair, and teardown use a scoped suppression counter with a single cleanup tail. Successful restore establishes a clean baseline; teardown never does.

## Lifecycle Save and Deload

The following call one shared synchronous checkpoint:

- Owner leaves the apartment, even when guests remain.
- Apartment becomes empty.
- Existing legacy reservation release.
- Existing district-slot and whole-district deload.
- Sale, entitlement deletion, or template change.
- Clean `SSapartments.Shutdown()`.
- The temporary debug button.

Owner identity requires normalized ckey and `mind.original_character_slot_index`; ckey alone is insufficient. An owner departure with guests saves/verifies but does not deload a fixed district unit. A guest departure does nothing. When the owner is also the final occupant, both lifecycle observations may call the checkpoint, but the second canonical comparison is a clean no-op.

The shared unload transaction is the only destructive loaded-apartment path:

1. Resolve identity and container entirely on the server and acquire `unload_in_progress`; live admission and persisted-state mutators reject/reschedule while this short critical section is active.
2. Cancel the pending autosave timer, take one canonical snapshot regardless of dirty hint, and synchronously commit and verify content plus the authority ledger. Retain that exact snapshot with a runtime-only root/origin/order/visited-identity map that is excluded from serialized bytes, bind every expected persistence tracker to the exact unload lease, and use the retained record for rollback planning rather than rereading a later store view. On failure, abort with protection, occupants, and dirty state intact.
3. Build the complete physical plan without mutation and preflight every target coordinate, replacement shell, and evacuation destination. Every destination must pass extended environmental and dense-atom safety checks outside the doomed union before anyone moves.
4. Recursively evacuate every living occupant while saved containers and the old layout/shell remain reachable and protected. Record origins, forbid a custom move from relocating a persistent ancestor as the occupant's moved root, defer return-key clearing/messages until the whole plan succeeds, treat deletion as failure, and roll every prior move back on an unexpected later failure; an unverifiable rollback quarantines the container.
5. Recanonicalize the complete persistent graph and require exact equality with the committed snapshot. Before any yielding physical replacement, synchronously move each snapshot top-level root into its own empty inert isolation cell under one transaction-owned, server-inaccessible nullspace holder; descendants travel once with their roots. Isolation prevents arbitrary stack-like roots from merging. Ordinary persistence trackers add only the existing source-side pre-move and unconditional-move signals while the exact unload lease owns them. One non-yielding operation tuple may authorize only the owning transaction's expected source, destination, phase, and seize/restore action, and is cleared immediately. The existing cancellable ordinary-Move signal is reached after `Exit()`/`Enter()` permission hooks, so a blocked attempt records a violation and forces abort/verification; it is not evidence that those hooks were side-effect-free. Before seizure and after any restore, verify exact canonical entries/fingerprint while roots occupy their original turfs. At every return from a yield while seized, verify exact owner/container/state/generation, holder/cell/root nullspace identities and order, the complete nested identity/parent graph, no extras, and intact tracker capabilities, without demanding off-turf canonical bytes from item implementations whose saved state legitimately depends on location. Qdel, direct `loc`, and timer/direct-var mutation are detected fail-closed: restore and recapture original locations/order only if the graph remains exact; otherwise discard divergent survivors and reconstruct from the retained authenticated record. Any failed cleanup or reconstruction preserves private recovery evidence and quarantines. After physical commit, destroy only surviving escrow originals. No generic item/attack signal or furniture-as-shell classification is introduced.
6. Physically clear a legacy reservation or establish a completely protected vacant district shell before retiring the exact old shell instances at each replaced coordinate.
7. Detach old runtime protection/tracking only after the old footprint is gone or the replacement has proven complete protection; commit unloaded metadata last. An irrecoverable post-mutation failure quarantines the slot and blocks entry/load.

A yielding load is itself an authority transition. It captures the normalized owner key, original character slot, district assignment, active authority generation/digest, exact container, and load generation before the first yield, and revalidates the complete tuple after every yield and immediately before restore/link/publication. Sale, release, reassignment, and another load cannot mutate that tuple while the transition owns its lock. A stale load removes only its staged result and never publishes active state. First ownership of a vacant district slot additionally derives its full unclipped footprint only from the registered front door/orientation and the authenticated template configured for that slot's room type, proves exact containment in the protected block, and transactionally transfers that footprint's layout/shell ownership from the block to the slot before overlay; rollback restores both ownership registries, and protected permanent block architecture outside the exact footprint is never retired.

A loaded save state is also an authority capability, not merely a dirty counter. Before capture, every checkpoint must prove its copied authority snapshot and exact weak database identity still match the active server-owned backing. A verified commit returns a typed copied authority and the exact database identity/status used for the write. The checkpoint accepts that result only while the container/load generation, database, district assignment, and live backing still match; the result is a non-recovery success with structurally valid canonical content; its content generation equals the returned/current backing authority and advances for a dirty commit; and its `objects`, `turfs`, and `environment` deeply equal the exact captured snapshot. It then atomically rebinds the save state before advancing the saved revision and fingerprint. A stale, malformed, non-advancing, recovered-previous, or content-mismatched outcome leaves the old binding and dirty revision intact, even when a lower layer wrote bytes, so later admission cannot silently adopt a replacement authority and a legitimate commit cannot make its own cached state appear stale. This semantic equality is the Task 8 checkpoint boundary; Task 9's prepared envelope additionally proves exact encoded bytes. Boolean compatibility save surfaces are removed when unused, or hard-reject any active owner/container publication so they cannot advance private authority without rebinding the loaded state.

District vacancy top-up is part of the claim transition because it may yield. The district owns one claim/top-up transaction token across that yield, or keeps owner/vacancy publication private until top-up verifies. A second claim, release, sale, or reassignment cannot observe or mutate provisional ownership. Failure restores only an exact compare-and-swap match of the provisional owner tuple and `slots_by_owner` identity; any disagreement quarantines rather than overwriting newer state. A failed or quarantined claim publishes neither an entitlement nor a chargeable slot.

The in-round purchase path captures the normalized owner ckey, original character slot, bounded display identity, and exact bank-account datum before claim/top-up can yield. It never rereads mutable UI, client, mind, or `current_user` state to decide the later owner, debit, rollback, or refund. Debit success is mandatory before entitlement completion; a later failure refunds only the captured account. This prevents free purchases and wrong-owner/wrong-account completion during a yield. The immutable cross-store journal and crash replay described above remain the durable Task 9 boundary.
8. Whole-district teardown checkpoints and preflights every target first, evacuates the union of doomed footprints, preserves protection on every not-yet-replaced coordinate, and commits metadata only after every block clears; partial post-commit failure quarantines the district. Persisted-block boot pinning and background vacancy seeding's create-then-unload route use the same coordinator, check its result, and never overwrite quarantine or loaded/unloading state after failure. Block registration performs a bounded footprint scan for immediate-initialize rotation/mirror landmarks that are omitted from `SSatoms.created_atoms`, records their metadata, and consumes them before the block can unload.
9. Release guards from one cleanup tail. A second concurrent unload fails the guard.

The existing `force_unload_apartment()` is explicitly unsaved and must not be called by a player-facing or debug path. It should be renamed or documented as trusted destructive recovery, and every call site audited.

## Temporary TESTING Deload Button

`ApartmentPanel` advertises `debug_unload_available` only inside `#ifdef TESTING`. The TGUI uses `Button.Confirm` with `Unload Apartment (Debug)`, but the backend is authoritative:

- It accepts no owner, slot, container, or area identity from the browser.
- It resolves the panel's current apartment and rechecks normalized ckey plus original character slot on every action.
- It rejects a stale panel, missing entitlement, mismatched load generation, or an active save/unload.
- It calls only `save_and_unload_loaded_apartment()` and logs the outcome.
- A production build neither advertises nor handles `debug_unload`.

The button is temporary. Module documentation records its explicit removal condition: remove it in the post-regression cleanup change after the live legacy/district evidence is accepted.

## Logging and Failure Policy

- Expected invalid legacy drift: aggregate `log_game` counts without per-entry spam.
- Probable tampering or a boundary denial: aggregate security log plus at most one `message_admins()` per apartment load/action window.
- Rejected whole record, authority mismatch, or save verification failure: `log_admin`, `log_runtime`, and an administrator message.
- Repeated identical gameplay denials are rate-limited per owner key/reason.

Logs include normalized owner key, container kind, district/block/slot when applicable, load generation, action, reason, type path, offset, budget totals, schema/generation, byte count, and which authenticated generation recovered. Logs never include secrets or raw content.

## Acceptance Matrix

Automated tests and live evidence must jointly prove:

- Every mapped shell category survives representative maximum explosions, damage, fire/acid/lava, EMP, bullets, each destructive tool, RCD, normal/forced/abstract movement, direction changes, deconstruction, qdel, singularity, Nar'Sie, and rust/conversion paths.
- The corresponding unprotected same-type controls retain normal behavior.
- Carpet, wood, and approved glass can be placed, replaced, removed, broken to structural plating, saved, restored, and changed again.
- Neither the base floor nor an immutable coordinate can become space, openspace, lava, chasm, ordinary plating, wall, or another unapproved type.
- Live preflight/post-arrival, snapshot, and hostile restore fixtures make identical policy and budget decisions.
- No invalid restore fixture reaches `new` or `ChangeTurf`.
- Main/backup/authority crash-state permutations recover only an authenticated current or previous generation.
- Content edits, cross-slot substitution, entitlement injection, oversized input, malformed JSON, unknown vars/types, invalid offsets, and recursive overflow fail closed.
- A single edit writes once after 10 quiet seconds; edits through second 59 checkpoint by second 60; failure retries no sooner than 30 seconds; 100 mob moves write nothing.
- Owner-with-guest exit invokes one checkpoint without deload; guest exit invokes none; owner-as-final-occupant produces one actual write at most.
- Debug deload and district deload save before protection detaches, evacuation occurs before clear/release, and save failure preserves the loaded apartment.
- Clean shutdown synchronously verifies all loaded apartment content and leaves no queued callback capable of a later stale write.

Compilation and unit tests are not live proof. Acceptance requires a local `TESTING` DreamDaemon session for one legacy reservation and one fixed district slot, followed by a process restart and exact state comparison.
