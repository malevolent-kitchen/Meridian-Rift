# Apartment Anti-Grief Implementation Plan

> **For implementers:** Execute this plan task by task with `superpowers:test-driven-development`; use `superpowers:subagent-driven-development` or `superpowers:executing-plans` for the implementation session and `superpowers:verification-before-completion` before claiming success. Do not commit, push, or discard unrelated work unless the user separately authorizes it.

**Goal:** Make the template-authored apartment perimeter and structural floor impossible to remove through player-accessible gameplay or hostile content files, while keeping approved decorative floor replacement and ordinary apartment furnishing functional.

**Architecture:** Store immutable/finishable coordinate policy on each loaded apartment container; carry a cancellable handler across legal turf replacements; attach provenance-based protection to captured doors, windows, and atmospheric barriers; route live admission, snapshot, and restore through exact adapters and one recursive budget; separate server-owned authority from authenticated per-slot content; and use generation-safe 10/60/30-second autosaving plus one save-before-deload lifecycle operation.

**Research basis:** Meridian MCP parsed `tgstation.dme` and traced the relevant turf, movement, deconstruction, RCD, apartment lifecycle, JSON, and TGUI call chains. Repository guidance consulted: `.github/guides/STYLE.md`, `.github/guides/STANDARDS.md`, `.github/guides/CI.md`, `.github/guides/RUNNING_A_SERVER.md`, and `code/modules/unit_tests/README.md`. The official [BYOND DM reference](https://www.byond.com/docs/ref/info.html) documents `length(file(...))` as the file byte length while `file2text()` reads a complete file. The apartment authority subtype therefore rejects an oversized protected main or backup before decode, but a size check followed by a whole-file read is not atomic against a concurrently replaced hostile migration input; Task 9 requires a frozen ACL-protected migration snapshot unless a true native read-at-most primitive is added. The local interface exposes `rustg_hash_file(RUSTG_HASH_SHA256, path)`. `dependencies.sh` pins rust-g 6.2.0; its official [file module](https://github.com/tgstation/rust-g/blob/6.2.0/src/file.rs) creates parent directories and syncs a write but writes the target directly and reports errors, so the apartment store needs its own verified staging protocol. An external review of the official [rust-g repository](https://github.com/tgstation/rust-g) found no HMAC primitive, so this plan uses a private digest ledger and an explicit filesystem trust boundary instead of a home-grown MAC.

**Design:** `docs/superpowers/specs/2026-08-29-apartment-anti-grief-design.md`

## Non-Negotiable Constraints

- Protect template-authored structural turfs and captured perimeter object instances, not every object of the same type globally.
- Keep normal door operation. Deny removal, movement, rotation, deconstruction, structural conversion, repainting, and destructive item/tool actions on protected instances.
- Keep carpet, wood, approved glass, and every explicitly approved template finish usable above apartment structural plating.
- Do not use a turf trait as coordinate ownership. `ChangeTurf()` carries signal tables but not traits.
- Do not add an apartment guard to `ScrapeAway()`. It already converges on `ChangeTurf()` and preserves the bottom baseturf.
- Remove the broad `/turf/open/floor` and `/turf/closed/wall` `condo_constructible` assignments.
- Exact type keys and typed adapters only. No broad `ispath(entry_type, /obj)` followed by `new entry_type`.
- Enforce the same 200 top-level, 20 direct-child, depth-10, 1,000-recursive-object, and 2 MiB limits during placement, snapshot, and restore.
- Never accept identity, entitlement, template, price, or district assignment from an apartment content file or TGUI payload.
- Never instantiate or change a turf until the complete untrusted graph has passed validation.
- Use a 10-second trailing quiet period, 60-second continuous-edit checkpoint, and 30-second failure retry.
- Owner identity is normalized ckey plus `mind.original_character_slot_index` everywhere, including panel access.
- Every destructive lifecycle path saves and verifies first. Save failure aborts deload.
- The debug deload action exists only with `TESTING`, reauthorizes on the server, and never calls the existing unsaved `force_unload_apartment()`.
- Preserve APHELION/NOVA edit tags and module boundaries. Core edits must be the smallest central hooks required by the verified call chain.

## Planned File Layout and Include Order

Create these module files:

- `modular_nova/modules/condo_apartments/code/apartment_persistence_policy.dm`
- `modular_nova/modules/condo_apartments/code/apartment_security.dm`
- `modular_nova/modules/condo_apartments/code/apartment_content_store.dm`
- `modular_nova/modules/condo_apartments/code/apartment_autosave.dm`
- `code/modules/unit_tests/~nova/apartment_anti_grief.dm`

Replace `apartment_constructible_allowlist.dm` with `apartment_persistence_policy.dm` in the condo-apartment block of `tgstation.dme`, then include the new files in this exact order before the existing `apartment_container_cap.dm` line:

```dm
#include "modular_nova\modules\condo_apartments\code\apartment_persistence_policy.dm"
#include "modular_nova\modules\condo_apartments\code\apartment_security.dm"
#include "modular_nova\modules\condo_apartments\code\apartment_content_store.dm"
#include "modular_nova\modules\condo_apartments\code\apartment_autosave.dm"
#include "modular_nova\modules\condo_apartments\code\apartment_container_cap.dm"
```

Add `#include "~nova\apartment_anti_grief.dm"` inside the existing NOVA block in `code/modules/unit_tests/_unit_tests.dm`. `TEST_FOCUS()` may be used locally while iterating but must not remain in the final diff.

---

## Task 1: Repair and Test JSON Save Scheduling

This is first because the current `/datum/json_database/queue_save()` returns early when `save_queued` is true but never sets that flag, so every mutation schedules a callback. `save_now()` also leaves that callback alive.

**Files:**

- Modify: `code/datums/json_database.dm`
- Modify: `modular_nova/master_files/code/datums/json_database.dm`
- Create initially: `modular_nova/modules/condo_apartments/code/apartment_content_store.dm`
- Modify initially: `code/__DEFINES/~nova_defines/condo_apartments.dm`
- Modify initially: `tgstation.dme`
- Create initially: `code/modules/unit_tests/~nova/apartment_anti_grief.dm`
- Modify initially: `code/modules/unit_tests/_unit_tests.dm`

**Interfaces:**

- Keep `/datum/json_database/New(filepath)` source-compatible with every existing caller.
- Add `/datum/json_database_write_result` with `success`, a bounded reason enum, and whether backup recovery remains available.
- Add only generic `save_timer_id` and verified-generation state to `/datum/json_database`; expose narrow protected I/O and backup-policy hooks needed for verification and fault injection.
- Add `/datum/json_database/apartment_authority` in the condo module. Its constructor owns the 2 MiB pre-read limit, applies it to main and backup through `length(file(path))` before `file2text()`, and opts into retained verified backups.
- Record `JSON_DB_LOAD_NEW`, `JSON_DB_LOAD_MAIN`, `JSON_DB_LOAD_BACKUP`, or `JSON_DB_LOAD_INVALID`, exposed through a read-only `get_load_status()` proc.
- Make `queue_save()` set `save_queued = TRUE` and store a `TIMER_STOPPABLE` callback id.
- Add a single private queued callback that clears its timer id before calling `save()`.
- Make modular `save_now()` cancel a pending timer, clear the queued state, and return exactly one synchronous write result.
- Add a transactional synchronous replace/update API that restores the prior cached data when its write result fails.

- [x] **Write failing scheduler tests.** Use a unique file below the unit-test data directory. After two `set_key()` calls in one tick, assert one queued state/timer. Call `save_now()`, assert valid JSON is already on disk, advance past the callback, and prove no stale second write occurred. Destroying a queued database must also flush exactly once.

- [x] **Write failing bounded-read/backup tests.** Construct an oversized main with a valid bounded backup and require apartment-authority backup recovery without `file2text()` reading main. Construct oversized main and backup and require `JSON_DB_LOAD_INVALID`, not the same status as a genuinely new/missing file. Require the apartment-authority subtype to retain the last verified old generation after a successful new write; default callers must retain the current delete-after-success behavior.

- [x] **Write failing write-result tests.** Add a narrow overridable file-write/read seam for the unit-test subtype. Inject failure for backup write, main write, read-back, JSON validation, and expected-byte comparison. Require a non-crashing typed failure result, preserved last verified disk data, and restored prior in-memory data after a transactional update.

- [x] **Run the focused test and record the expected failure.** Run `.\BUILD.cmd test`. The scheduler test should expose `save_queued == FALSE` or the stale callback before implementation. Do not accept a test that passes against the known-broken code.

- [x] **Implement the smallest generic fix and modular policy boundary.** Use `addtimer(..., TIMER_STOPPABLE)` and `deltimer(save_timer_id)`. Clear timer/flag state on every save entry and destruction tail. Set generic load status on every constructor/recovery branch. Capture the pinned rust-g writer's returned error, then replace the current post-write `ASSERT` with write/read-back/expected-content verification and a typed result; queued failures log but do not crash the process. Put only the authority shard's pre-read ceiling and retained-backup choice on `/datum/json_database/apartment_authority` in the condo module.

- [x] **Keep synchronous and queued paths coherent.** `save_now()` must not call a public mutation API, queue another callback, or permit an older timer to run after it returns. A failed write must preserve the verified backup.

- [x] **Verify.** Run `.\BUILD.cmd test`, then `.\BUILD.cmd dm`. Review every `new /datum/json_database` call and confirm the unchanged one-argument base constructor preserves existing behavior.

**Task 1 evidence (2026-08-30):** The scheduler test first failed against the old implementation because the queued state was never set. The bounded-read test independently failed when the production pre-read gate was removed, proving it observes reads of still-oversized files rather than merely successful recovery. The final focused matrix recorded all nine Task 1 unit tests with status `0`: coalescing/stale-timer cancellation, destroy flush, load policy, default/retained backup policy, five typed write failures, damaged-backup revocation, restoration/deletion failures, asynchronous failure reporting, and transactional timer cancellation. The ordinary current-tree build completed as `tgstation.dmb - 0 errors, 0 warnings`. A focus-free unit-test runtime was attempted but was swamped by 180,346+ pre-existing condo space-turf failures at `mapload_space_verification.dm:40`; this unrelated blocker remains and is not represented as Task 1 coverage.

---

## Task 2: Build Broad Object Persistence, Exact Finishes, and a Shared Budget

Object persistence is intentionally opt-out: every ordinary `/obj` is eligible unless the shared blacklist/policy denies it. Preserve that scope and harden the existing object-owned `get_save_vars()` contract. Turf finishes remain opt-in and exact because changing a turf affects the protected perimeter.

**Files:**

- Create: `modular_nova/modules/condo_apartments/code/apartment_persistence_policy.dm`
- Remove after DME replacement: `modular_nova/modules/condo_apartments/code/apartment_constructible_allowlist.dm`
- Modify: `code/__DEFINES/~nova_defines/condo_apartments.dm`
- Modify: `tgstation.dme`
- Test: `code/modules/unit_tests/~nova/apartment_anti_grief.dm`

**Constants:**

```dm
#define CONDO_APARTMENT_CONTENT_SCHEMA_VERSION 2
#define CONDO_APARTMENT_TOTAL_OBJECT_CAP 1000
#define CONDO_APARTMENT_CONTENT_BYTE_CAP (2 * 1024 * 1024)

#define APARTMENT_PERSIST_TRANSIENT 1
#define APARTMENT_PERSIST_ALLOWED 2
#define APARTMENT_PERSIST_DENIED 3

#define APARTMENT_OFFSET_IMMUTABLE_SHELL 1
#define APARTMENT_OFFSET_FINISHABLE_FLOOR 2

#define APARTMENT_AUTOSAVE_QUIET_PERIOD (10 SECONDS)
#define APARTMENT_AUTOSAVE_MAX_DELAY (60 SECONDS)
#define APARTMENT_AUTOSAVE_RETRY_DELAY (30 SECONDS)
```

Keep existing 200, 20, and depth-10 constants, but route all comparisons through the new budget.

**Interfaces:**

- `/datum/apartment_persistence_policy`
- `/datum/apartment_persistence_budget`
- `/datum/apartment_finish_adapter`
- `SSapartments.persistence_policy`
- `classify_live_atom(atom/target)`
- `condo_get_save_vars(atom/target)`, removing integrity, damage, resource-icon, and atmos fields
- `get_finish_adapter(typepath)`, exact associative lookup only
- `/atom/proc/condo_validate_saved_var(var_name, value)` for exceptional semantic bounds
- `/atom/proc/condo_after_state_restored(list/restored_fields)` for implementation-specific refresh
- `measure_live_subtree(obj/root, depth, top_level, budget, visited)`
- `sanitize_saved_entry(list/raw, depth, top_level, budget, visited)`

- [x] **Write failing scope tests.** Require ordinary furniture, an unfamiliar ordinary subtype, and a plain `/obj` to be allowed without registration. Require contraband, command-unique/admin objects, district block architecture, and holograms to be denied. A mob/projectile/effect must be transient, not allowed. Keep exact allow/deny assertions for carpet, wood, safe glass, plasma glass, and cult glass finishes.

- [x] **Write the shared-budget fixture once.** Exercise top-level 200/201, direct children 20/21, depth 10/11, recursive total 1,000/1,001, duplicate references, and a cyclic list fixture. Run the same fixture through live measurement and saved-entry sanitization and compare classification, reason, and counters.

- [x] **Audit the object-owned contract.** Use `rg` and Meridian MCP symbol/source inspection to enumerate `get_save_vars()` implementations. Retain instance-sensitive calls rather than caching one schema per type: existing implementations conditionally add/remove fields and some snapshot current machine state as a side effect. Do not create a helper datum or adapter for every item.

- [x] **Canonicalize object-owned state defensively.** Stable-sort field names from the live object's `get_save_vars()`. Remove `dir`, raw `icon`, atmos, integrity/damage, and resistance fields. Encode only bounded scalars, resolved typepaths, and bounded acyclic lists in a tagged canonical form. Apply common name/icon-state/pixel/color/stack/boolean checks and permit subtype hooks for exceptional semantic validation and refresh. Smoothing-derived icon state is never saved.

- [x] **Keep authentication and field validation in the correct order.** Task 3 authenticates the complete raw content bytes before decode. Task 2 then preflights the complete type/offset/container graph and all budgets before the first `new`; after each allowed type initializes, intersect saved fields with that exact object's current `get_save_vars()` and validate every field before applying any of them. A blacklist-only, all-`/obj` design cannot safely call an instance proc without constructing the permitted type, so do not claim otherwise.

- [x] **Define exact finish adapters.** Include every purchasable template's current carpet/wood finish and the deliberately supported glass tiles. Exclude cult, plasma, lava/chasm, airless/environment-specific, and other hazardous variants unless individually reviewed. Structural plating is handled by layout policy, not as an ordinary finish.

- [x] **Add a template coverage test.** Iterate every purchasable condo template and require every interior open-floor type to have an exact finish adapter. Require closed/space-like template coordinates to be classified as immutable during capture. This test prevents a newly mapped template from silently creating an ungoverned tile.

- [x] **Run the expected failure, implement, and verify.** The revised contract first failed all three object-policy tests against the exact-adapter draft. Meridian MCP CIBUILDING compilation then completed with `0 errors`; the final focused artifact reports status `0` for scope, saved-state round trip, shared budgets, and template turf coverage, with `clean_run.lk` present and no runtime error. The Windows wrapper surfaced DreamDaemon exit code `192` before its success banner, so the structured artifacts are the stated runtime evidence. Remove focus before final verification.

---

## Task 3: Split Trusted Authority from Authenticated Content

Bounds and field-contract validation prevent malformed state but cannot detect a user adding another otherwise policy-eligible object or changing an entitlement field. Move authority out of per-player content and authenticate exact content bytes against the private ledger before decoding or instantiating it.

**Files:**

- Extend the Task 1 foundation: `modular_nova/modules/condo_apartments/code/apartment_content_store.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_subsystem.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_save_load.dm`
- Modify: `modular_nova/modules/condo_apartments/code/real_estate_program.dm`
- Modify: `modular_nova/modules/condo_apartments/code/district_subsystem.dm`
- Modify: `modular_nova/modules/condo_apartments/code/district_datums.dm`
- Modify: `code/__DEFINES/~nova_defines/condo_apartments.dm`
- Modify: `tgstation.dme`
- Test: `code/modules/unit_tests/~nova/apartment_anti_grief.dm`

**Store layout:**

- Private per-character authority: `data/apartment_authority/<initial>/<ckey>/<slot>.json`.
- Untrusted per-slot content: `data/player_saves/<initial>/<ckey>/condo_apartment_contents/<slot>.json`.
- Content staging: `<slot>.json.new`.
- Authenticated previous content: `<slot>.json.savebac`.

**Authority entry:**

- Canonical owner ckey and original character slot.
- Entitlement/template/acquisition data and district allocation identity.
- `current_generation`, `current_sha256`, `previous_generation`, `previous_sha256`.
- Last verified save time/round and authority schema version.

**Interfaces:**

- `owner_key(ckey, slot_index)` remains the only identity-key constructor.
- `get_apartment_authority(ckey, slot_index)` returns a copy/read-only view.
- `create_apartment_entitlement(...)`, `update_apartment_entitlement(...)`, and `delete_apartment_entitlement(...)` are the only authority mutation APIs.
- `load_authenticated_apartment_content(authority_entry)` returns canonical content or a typed recovery failure.
- `commit_authenticated_apartment_content(owner_key, list/canonical_content)` performs the complete two-generation protocol synchronously when requested.
- `build_apartment_ui_record(...)` may compose server-owned authority and sanitized display data without returning a mutable backing list.
- `ensure_apartment_store_parent(path_kind, ckey, slot_index)` provisions only the derived private/content parent and verifies a staging write; it returns a typed failure.

- [x] **Write authority-separation tests.** Inject owner, slot, price, template, district, acquisition, and schema keys into content and prove none affect the authority/API result. Swap valid content files between two slots and require both to fail authentication because owner key/generation do not match authority.

- [x] **Write the raw-tamper foundation.** Starting from a committed record, edit one approved object's state, one byte of a string/whitespace, the generation, and digest-looking fields. Exact-byte authentication rejects those edits unless they are a newly committed generation, and a content file cannot carry its own accepted digest. Task 9 completes the hostile-file matrix, including an explicit key-order-only rewrite and fresh-process recovery evidence.

- [x] **Implement and focus-test the crash-recovery primitives.** Establish current/previous generations, reject an uncommitted main without authority, ignore stale `.new`, recover the authority-declared previous content after current corruption, reject two corrupt candidates, and recover the old current generation when content main advances before authority. Task 9 owns the exhaustive fresh-process content/authority crash table, bounded-read proof, recovery-write faults, and exact prior-byte assertions.

- [x] **Implement canonical, owner-bound content encoding.** Build a new dictionary with only `schema_version`, `generation`, `owner_binding_sha256`, `objects`, `turfs`, and `environment`. Keep stable key order and row-major/object order. The private digest is SHA-256 over a length-prefixed normalized owner key plus the exact encoded bytes, so a byte-identical cross-slot file swap still fails authentication. The store rejects an encoded envelope over 2 MiB before its generation write; Task 9 makes that exact envelope calculation symmetrical with live placement and snapshot preflight.

- [x] **Provision both new directory trees fail-closed.** Derive normalized content and private-authority paths on the server. Use the pinned `rustg_file_write()` behavior to create parents through a uniquely named staging/probe file, inspect its returned error, read it back, and remove it; never infer success from the call alone. Refuse purchase/commit if either tree cannot perform the verified write. Task 9 adds direct permission-denial, probe-cleanup, and regular-file path-collision tests and proves that successful first-time provisioning probes are not repeated on every established autosave.

- [x] **Implement the commit sequence exactly.** Write/read/validate `.new`; preserve only an authenticated current main as `.savebac`; replace and reverify main; synchronously update the small per-character authority shard's current/previous digest and generation; retain backup; remove staging. If any verification fails, leave the old authority generation valid and report failure. Never rewrite a global all-player ledger during autosave.

- [x] **Implement fail-closed load.** Resolve private authority first and refuse entry/mutation when its JSON database reports `JSON_DB_LOAD_INVALID`; only an explicit purchase may initialize a genuinely `JSON_DB_LOAD_NEW` shard. Match raw main/backup bytes to an authority-declared current/previous digest before JSON decode or recursive sanitize; after decode, require the embedded generation to equal the matched authority generation. If neither digest matches, return safe empty content while retaining entitlement, log the rejection, and do not overwrite evidence during that load.

- [x] **Refactor every entitlement caller.** `real_estate_program.dm`, apartment entry, sale, template selection, district claim/release, panel data, and relocation use authority APIs. District ownership must agree with `SSdistricts`; mismatch blocks entry/change. Task 9 routes those faults through the rate-limited administrator security-audit boundary rather than relying on an unthrottled runtime line.

- [x] **Establish the explicit version-1 migration boundary.** Keep legacy `condo_apartments.json` access isolated behind `get_legacy_ckey_registry()` and prove normal runtime reads only private authority plus authenticated per-slot content; it never mints trusted authority from a legacy player file. The one-time operator mode, backup verification, bounded import, canonical sanitization, transactional writes, idempotency, report, and migration fixtures are intentionally open release work in Task 9. Pre-cutover authenticity cannot be reconstructed cryptographically and remains an explicit operational precondition.

- [x] **Verify call-site closure.** Run `rg -n "get_apartment_record|save_apartment_record|text2path|new entry_type|owner_ckey|owner_slot_index" modular_nova/modules/condo_apartments modular_nova/modules/condos`. Review every hit. Run `.\BUILD.cmd test` and `.\BUILD.cmd dm`.

---

## Task 4: Enforce Coordinate-Owned Structural Floors and Legal Finishes

This task replaces the unsafe turf-trait design. The central pre-change gate must execute before `CHANGETURF_SKIP`, and its signal must survive every allowed replacement.

**Files:**

- Create/add to: `modular_nova/modules/condo_apartments/code/apartment_security.dm`
- Modify: `code/__DEFINES/dcs/signals/signals_turf.dm`
- Modify: `code/__DEFINES/turfs.dm`
- Modify: `code/game/turfs/change_turf.dm`
- Modify: `code/game/objects/items/stacks/tiles/tile_types.dm`
- Modify: `code/game/turfs/closed/walls.dm`
- Modify: `modular_nova/modules/condos/condo_reservation.dm`
- Modify: `modular_nova/modules/condo_apartments/code/district_datums.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_save_load.dm`
- Test: `code/modules/unit_tests/~nova/apartment_anti_grief.dm`

**Core definitions:**

- `COMSIG_TURF_PRE_CHANGE` with `(path, new_baseturfs, flags)`.
- `COMPONENT_BLOCK_TURF_CHANGE`.
- `CHANGETURF_IGNORE_APARTMENT_SHELL (1 << 11)`.
- Tile-placement preflight signal emitted before `use(1)`.

**Module interfaces:**

- `/turf/open/floor/plating/apartment_structural`
- `/datum/apartment_layout_policy`
- `capture_apartment_layout(container, created_atoms)`
- `load_condo_template(..., trusted_apartment_turf_change = FALSE)` with scoped flag restoration
- `classify_apartment_offset(turf/target)`
- `normalize_apartment_structural_baseturf(turf/target)`
- `validate_apartment_turf_change(turf/source, path, new_baseturfs, flags)`
- `protect_apartment_turf_effect(turf/source, effect_kind, ...)`
- `is_protected_apartment_offset(container, x_offset, y_offset)`

- [x] **Write failing central-gate tests.** On an immutable captured coordinate, call `ChangeTurf()` to space, openspace, plating, lava, an ordinary wall, and with `CHANGETURF_SKIP`; require the original turf. On a finishable coordinate, require untrusted `CHANGETURF_SKIP` to fail even for an approved top finish. Repeat through direct damage, maximum explosion, bullet, fire/acid, EMP, singularity/conversion behavior, `ScrapeAway(INFINITY)`, RCD, and wall deconstruction. Require unchanged integrity/type and no girder/material/debris side effects. Prove the trusted flag works only in the explicit lifecycle fixture.

- [x] **Write failing legal-finish tests.** Starting on apartment structural plating, place real approved carpet, wood, and glass tile stacks. Replace/remove them through their normal tool paths, break/burn the finish where supported, and require structural plating at the bottom after each operation. Verify denied tile preflight does not consume a stack item.

- [x] **Add the cancellable signal at the verified point.** In `ChangeTurf()`, resolve special/no-op paths first, then send `COMSIG_TURF_PRE_CHANGE` before the `CHANGETURF_SKIP` branch and before copying state/qdel. On block, return `src`. Preserve the existing `COMSIG_TURF_CHANGE` behavior for all current listeners.

- [x] **Make trusted template flags scoped, not sticky.** Extend `load_condo_template()` to save the template's previous `extra_changeturf_flags`, add `CHANGETURF_IGNORE_APARTMENT_SHELL` only for an explicit trusted lifecycle argument, invoke the load through one cleanup tail, and restore the previous flags even on failure. Use it only for template/vacant-shell replacement and teardown/normalization that must cross an existing guard. Sanitized decorative restore should pass the ordinary exact finish gate without the bypass.

- [x] **Capture a complete offset table.** After template load and rotation but before restore, classify every footprint coordinate. Closed/structural coordinates are immutable. Approved open interior floors are finishable. Any unexpected/unclassified coordinate aborts the load and invokes trusted cleanup.

- [x] **Normalize every finishable baseturf chain.** Ensure its bottom entry is exactly apartment structural plating while preserving the visible approved top finish. Do not rewrite immutable wall chains. Register the pre-change handler on every governed turf after normalization.

- [x] **Reorder the existing baseturf repair.** For an owned district slot, run `condo_rederive_baseturfs()` immediately after template load/rotation and before capture/normalization. Remove or parameterize the current post-restore call so it cannot replace apartment structural plating with a finish type's ordinary initial baseturf. Keep block/vacant-shell re-derivation where no owned layout is active.

- [x] **Implement prospective-chain validation.** Immutable offsets always block untrusted change. Finishable offsets allow only structural plating or an exact finish adapter and only when the resulting bottom remains structural. Use container+offset+load generation as authority; do not add a turf ownership trait.

- [x] **Protect immutable turf state as well as replacement.** Register layout-owned handlers and apply scoped indestructible/fire/acid/lava resistance for explosion, damage, bullets, fire/acid, EMP, and supported conversion effects on immutable offsets; record and later remove only bits added by apartment protection. Make `/turf/open/floor/plating/apartment_structural` intrinsically indestructible. On finishable offsets, allow an approved visible finish to break/burn normally but cancel those effects once structural plating is exposed. Add early type-family guards where an override ignores the base signal/resistance path.

- [x] **Block wall side effects before dismantling.** Add an immutable-apartment-offset return before `dismantle_wall()` or any supported wall override creates sheets, rods, girders, debris, colours, or damage state. Test tool dismantling, hulk, blob, acid, singularity, explosion, and conversion for both wall survival and zero spawned byproducts.

- [x] **Add tile preflight before consumption.** The handler calls the same finish registry and offset policy. The final `ChangeTurf()` gate remains mandatory because not every mutation originates from a tile stack.

- [x] **Assert the final structural invariant.** After restore and before suppression ends, walk every finishable coordinate and require its bottom baseturf to be apartment structural plating. Abort/clean the load on the first mismatch. Include a regression fixture that would fail if the old post-restore `condo_rederive_baseturfs()` call returns.

- [x] **Audit trusted bypasses.** Run `rg -n "CHANGETURF_IGNORE_APARTMENT_SHELL" .`. Every caller must be template load/rotation, normalization, restore, vacant-shell installation, repair, or teardown under suppression. No gameplay tool receives the flag.

- [x] **Verify.** Run `.\BUILD.cmd test` and `.\BUILD.cmd dm`. Explicitly confirm no edit was added to `code/game/turfs/baseturfs.dm`.

---

## Task 5: Capture and Protect Every Perimeter Object Path

A component-only design is insufficient because several overrides spawn/colour/unanchor before a cancellable qdel. Add central cancellation points and early guards only where MCP showed a gap.

**Files:**

- Add to: `modular_nova/modules/condo_apartments/code/apartment_security.dm`
- Modify: `code/__DEFINES/traits/declarations.dm`
- Modify: `code/__DEFINES/dcs/signals/signals_atom/signals_atom_movable.dm`
- Modify: `code/__DEFINES/dcs/signals/signals_object.dm`
- Modify: `code/game/atoms_movable.dm`
- Modify: `code/game/objects/obj_defense.dm`
- Modify: `code/game/objects/structures/window.dm`
- Modify: `code/game/objects/structures/fans.dm` only if its override needs an early guard beyond tool signals
- Modify: `code/game/machinery/doors/airlock.dm`
- Modify: `code/game/machinery/doors/windowdoor.dm`
- Modify: `code/game/machinery/doors/firedoor.dm`
- Modify: `code/game/turfs/closed/walls.dm`
- Modify: `modular_nova/modules/condo_apartments/code/district_subsystem.dm`
- Modify: `modular_nova/modules/condo_apartments/code/district_datums.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_save_load.dm`
- Test: `code/modules/unit_tests/~nova/apartment_anti_grief.dm`

**New cancellation points:**

- `COMSIG_MOVABLE_PRE_UNCONDITIONAL_MOVE(destination, move_kind)` and block flag, sent by `doMove()` and `abstract_move()` before direct `loc` assignment.
- `COMSIG_OBJ_PRE_DECONSTRUCT(disassembled)` and block flag, sent before `handle_deconstruct()`.
- `TRAIT_APARTMENT_SHELL` on protected objects only, added/removed by the component with a module-specific trait source. The layout/district capture remains authoritative.

**Existing interaction boundaries reused after attack-chain audit:**

- Register `COMSIG_ATOM_TOOL_ACT(tool_behaviour)` and `COMSIG_ATOM_SECONDARY_TOOL_ACT(tool_behaviour)` for every known tool behavior. These fire before recipes and every `*_act()` implementation, so a new generic pre-item signal is unnecessary.
- Register the existing atom item-interaction and ranged-item-interaction signals for non-tool and remote paths. Keep type-specific guards only where an override mutates before reaching those shared boundaries.
- RCD deconstruction uses the existing `INDESTRUCTIBLE` rejection in `rcd_create()` before delay or resource use; structural turf construction remains constrained by `rcd_vals()`, tile preflight, and the final `ChangeTurf()` policy.

- [x] **Write provenance tests first.** Capture one mapped door, window/full-tile glass barrier, and invisible fan, then create a same-type object afterward. Require only captured instances to receive the component/trait and expected-coordinate metadata.

- [x] **Write the complete protected/control matrix.** For every category, exercise maximum explosion via the repository's `explosion_action` unit-test pattern, direct damage, bullet, fire, acid, lava/heat where applicable, EMP, every destructive tool, RCD, `Move()`, `forceMove()`, `moveToNullspace()`, `abstract_move()`, `setDir()`, `deconstruct(TRUE/FALSE)`, `qdel(force = FALSE/TRUE)`, singularity pull, Nar'Sie, rust/conversion, and type-specific emag/item behavior. Protected instance and offset remain unchanged; unprotected controls behave normally.

- [x] **Add central hooks before side effects.** `doMove()` and `abstract_move()` return false before `loc` changes. `/obj/deconstruct()` returns before `handle_deconstruct()`. RCD denial uses its existing `INDESTRUCTIBLE` preflight before resource consumption or delay. Do not change the meaning of existing `COMSIG_MOVABLE_PRE_MOVE` for unrelated listeners.

- [x] **Implement the protection component with typed handlers.** Register all signals with `PROC_REF` as required by `STANDARDS.md`: pre-qdel, normal/unconditional movement, pre-dir, pre-deconstruct, pre-explosion, pre-EMP, bullet, damage, established tool-act signals, and established local/ranged item-interaction signals. Store and restore only the resistance flags the component itself added.

- [x] **Cover type-specific construction entrypoints before mutation.** Airlocks must reject protected screwdriver/wirecutter/crowbar/welder work, wire/electronics removal, painter/seal changes, RCD, and emag while keeping normal open/close/access/bolt behavior. Windoors reject screwdriver/crowbar/RCD/emag; windows reject screwdriver/crowbar/wrench/RCD; invisible fans reject inherited wrench deconstruction. Put the helper before resource use, state mutation, debris, or qdel in each override rather than relying on a later generic item signal.

- [x] **Guard override-specific side effects at entry.** Add `is_apartment_shell_protected(src)` returns before window singularity unanchor/deconstruct; window Nar'Sie colour/qdel/spawn; airlock Nar'Sie spawn/qdel and airlock emag mutation; windoor Nar'Sie/rust/emag mutations; firedoor emag mutation; and wall conversion side effects. Search each supported root for `narsie_act`, `singularity_pull`, `rust_heretic_act`, `rcd_act`, `emag_act`, `deconstruct`, raw `qdel`, raw `del`, and direct `loc =`.

- [x] **Capture interior provenance.** Use `created_atoms` after rotation and before restore. Select exact supported roots and record each instance's expected offset/generation. Do not protect panels, furniture, or later player construction.

- [x] **Fail unsupported mapped perimeter families closed.** The template coverage test enumerates every captured `/obj/machinery/door`, window/full-tile barrier, and declared atmospheric barrier family. Airlocks, windoors, firedoors, windows, and invisible fans must have their complete early-guard fixture. Any poddoor/shutter, grille, real atmos machinery, or other mapped perimeter family aborts template validation until its tool/RCD/emag/conversion/movement paths receive an exact shell adapter and tests.

- [x] **Capture district-block architecture separately.** In `SSdistricts.register_block_instance()`, attach block-lifetime protection to exact district-slot airlocks and invisible fan barriers from `created_atoms`/registered bounds. Do not detach them when one unit changes interior; detach only during trusted whole-block teardown after saves succeed.

- [x] **Preserve normal door operation.** Add explicit tests for open, close, access, bolt/cycle behavior, and atmospheric sealing. These state changes do not dirty apartment content and must not be mistaken for structural movement.

- [x] **Verify bypass closure.** Run the attack tests, `.\BUILD.cmd dm`, and a static `rg` audit over the supported roots. Document any raw engine primitive that cannot be intercepted and prove it has no player-accessible caller.

---

## Task 6: Enforce Symmetric Live Admission and Hostile Restore

Placement must not admit a graph that saving later truncates, and restore must never initialize a graph placement would deny.

**Files:**

- Modify: `modular_nova/modules/condo_apartments/code/apartment_container_cap.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_persistence_policy.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_save_load.dm`
- Modify: `modular_nova/master_files/code/datums/storage/storage.dm`
- Modify: `modular_nova/master_files/code/game/objects/structures/crates_lockers/closets.dm`
- Modify controlled construction/placement call sites identified by the implementation audit
- Test: `code/modules/unit_tests/~nova/apartment_anti_grief.dm`

**Interfaces:**

- `validate_apartment_admission(obj/root, atom/old_loc, atom/new_loc)`
- `validate_apartment_container_insertion(obj/container, obj/inserted)`
- `apply_apartment_budget_delta(...)`
- `build_canonical_apartment_snapshot(container)`
- `sanitize_apartment_content(list/raw, layout_policy)`
- `restore_sanitized_apartment_content(container, canonical_graph)`

- [x] **Write one cross-path decision table.** Include legal inert furniture; unknown subtype; contraband; prefilled legal container; 21st child; depth 11; recursive object 1,001; top-level 201; internal turf move at cap; floor-to-container; container-to-floor; cross-apartment move; multi-tile object; protected offset; invalid/fractional/negative/out-of-bounds offsets; overlong/unknown vars; duplicate/cyclic serialized structures; and more than 2 MiB canonical output. Require identical live/snapshot/restore results and reason codes. Fill lost-and-found to the same 200-root/1,000-recursive ceiling and prove another rejection is ejected safely without growing it.

- [x] **Preflight controlled paths before state changes.** Storage and closets call the shared subtree validator before moving an item. Identified construction/UI/RCD/tile paths validate before cost, delay, or creation. Return their existing failure sentinel and user feedback without duplicating cap logic.

- [x] **Keep synchronous post-arrival containment.** Existing turf entered/initialization hooks validate engine-forced and third-party moves. A denied root is returned to its prior safe turf or bounded lost-and-found under the existing recursion guard. Apply the same 200-root/1,000-recursive ceiling to in-memory lost-and-found; when full, eject an otherwise safe item to the resolved exterior/safe turf instead of growing memory. Never leave it until the next save.

- [x] **Compute net deltas correctly.** Internal turf-to-turf movement is zero total delta. Floor-to-container decreases top-level count but retains total count. Container-to-floor increases top-level. Cross-apartment movement measures the entire subtree against the destination independently.

- [x] **Make snapshot a verifier, not a truncator.** Rewalk the complete graph in canonical row-major order and recompute budgets/fingerprint. If invalid state escaped admission, quarantine according to policy, log a security fault, and retry the snapshot once. If it remains invalid, fail the save and keep the old authenticated generation; do not silently write a partial apartment.

- [x] **Sanitize everything before application.** Parse raw entries into an isolated canonical graph using exact adapter lookup and visited sets. Validate every object/turf/var/budget first. Only then enter lifecycle suppression, apply finish turfs, and instantiate objects. Count `new` and `ChangeTurf` calls in the hostile tests and require zero for rejected graphs.

- [x] **Handle application failure transactionally.** If an allowed object's `Initialize()` unexpectedly fails, trusted cleanup removes all objects/finishes created by that restore attempt and leaves structural shell protection intact. Do not save the failed partial state over the authenticated content.

- [x] **Verify.** Run `.\BUILD.cmd test` and `.\BUILD.cmd dm`. Search all apartment `text2path()` calls and require exact adapter lookup before path use.

---

## Task 7: Add Meaningful Mutation Tracking and Generation-Safe Autosave

The timer must coalesce edit bursts without stale callbacks saving a newly loaded apartment under an old generation.

**Files:**

- Add to: `modular_nova/modules/condo_apartments/code/apartment_autosave.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_subsystem.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_container_cap.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_environment.dm`
- Modify adapter-owned mutation call sites identified in Task 2
- Modify: `tgstation.dme`
- Test: `code/modules/unit_tests/~nova/apartment_anti_grief.dm`

**Interfaces:**

- `/datum/apartment_dirty_state`
- `/datum/component/apartment_persistence_tracker`
- `mark_apartment_dirty(container, reason)`
- `schedule_apartment_autosave(owner_key)`
- `run_apartment_autosave(owner_key, weak_container, load_generation, captured_revision)`
- `flush_apartment_checkpoint(owner_key, reason, force_disk, verify_clean = FALSE)`
- `begin_apartment_save_suppression(container)` / `end_apartment_save_suppression(container, establish_clean)`

**Dirty state:**

```dm
/datum/apartment_dirty_state
	var/datum/weakref/container_ref
	var/load_generation
	var/revision = 0
	var/saved_revision = 0
	var/first_dirty_at
	var/last_dirty_at
	var/timer_id
	var/save_in_progress = FALSE
	var/suppression_depth = 0
	var/unload_in_progress = FALSE
```

- [x] **Write deterministic scheduler tests with an explicit `now` seam.** One edit is due at second 10. An edit at second 9 moves the quiet due time to 19. Continuous edits through second 59 still save at 60. Failure schedules no earlier than 30 seconds later. Only one timer id exists throughout.

- [x] **Write stale-callback tests.** Unload/reload the same owner key to a new `load_generation`, then invoke the old callback. Repeat after container qdel and after a later revision. Every stale callback is a no-op and cannot clear current dirty state.

- [x] **Write dirty-filter tests.** Persistent object enter/exit/move/delete, container insertion/removal, saved direction/adapter var, finish change, and successful environment commit increment revision. One hundred mob moves, carried inventory motion, door operation, atmos processing, damage, smoothing/icon refresh, and projectiles do not.

- [x] **Implement trailing quiet plus hard maximum.** First dirty event records both timestamps and schedules one stoppable timer at `min(last_dirty_at + 10 SECONDS, first_dirty_at + 60 SECONDS)`. Later events update state. An early callback reschedules remaining time; it does not write early.

- [x] **Make save completion revision-aware.** Build/commit a captured revision. Clear dirty state only if the same container generation still owns the key and no later revision exists. On failure, retain old authenticated content and schedule the 30-second retry.

- [x] **Require a stable canonical snapshot.** Compare owner key, container weakref, load generation, and revision before and after traversal. Discard/reschedule an ordinary autosave if generation or revision changed before commit. If a later edit occurs after a valid commit, leave its newer revision dirty rather than clearing it.

- [x] **Attach trackers only to admitted/restored persistent objects.** Register movement, pre-qdel, post-direction, storage/content, and adapter-declared saved-state signals. Do not attach to mobs or transient effects. The component must detach during trusted teardown without generating a dirty event.

- [x] **Mark environment changes at the transaction boundary.** Breaker, fixture, light, temperature, gases, and climate actions dirty once only after a successful server-side commit. Rejected and no-op UI actions do not dirty.

- [x] **Implement scoped suppression with one cleanup tail.** Template load, rotation, layout normalization, restore, quarantine bounce, repair, and teardown increment suppression before work and decrement it on every success/failure return. Successful restore records canonical fingerprint/generation as clean.

- [x] **Use fingerprint verification on lifecycle boundaries.** `verify_clean = TRUE` rebuilds canonical state even when no dirty signal fired; differing fingerprint creates/commits a revision. This makes owner exit and deload a backstop without writing when genuinely unchanged.

- [x] **Verify disk behavior.** Instrument the content-store commit count in unit tests. A burst writes once, continuous editing checkpoints at 60 seconds, failure backs off, mob movement writes zero, and synchronous flush cancels its timer. Run `.\BUILD.cmd test` and `.\BUILD.cmd dm`.

**Task 7 completion evidence (2026-08-30):** the focused Task 7 runtime suite passed all seven scheduler, stale-callback, revision/fingerprint, dirty-filter, finish, and environment tests. The final normal `BUILD.cmd dm` completed with 0 errors and 0 warnings. Meridian MCP force-reparse retained only the 127-error/14-warning repository baseline and reported no diagnostics in the Task 7 source/test files. Focus flags were removed after the run.

---

## Task 8: Unify Owner Exit, Existing Deload, Shutdown, and Debug Deload

Current `/area/misc/condo/Exited()` saves only after no living mind remains, so an owner leaving guests behind is missed. Current `force_unload_apartment()` explicitly performs no save. Replace player/debug lifecycle composition with one guarded operation.

**Files:**

- Modify: `modular_nova/modules/condos/condo_area.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_autosave.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_container_cap.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_environment.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_security.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_save_load.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_subsystem.dm`
- Modify: `modular_nova/modules/condo_apartments/code/district_subsystem.dm`
- Modify: `modular_nova/modules/condo_apartments/code/real_estate_program.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_panel.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_lost_and_found.dm`
- Modify: `modular_nova/modules/condo_apartments/code/district_slot_door.dm`
- Modify: `tgui/packages/tgui/interfaces/ApartmentPanel.tsx`
- Test: `code/modules/unit_tests/~nova/apartment_anti_grief.dm`

**Interfaces:**

- `is_apartment_owner(mob/user, area/misc/condo/unit_area)`
- `save_and_unload_loaded_apartment(ckey, slot_index, reason)`
- `save_and_clear_slot_for_district_unload(slot)` delegates to the same save checkpoint
- TGUI data `debug_unload_available`
- TGUI action `debug_unload`

- [x] **Write real movement/Exited tests.** Move an owner out while a guest remains, a guest out while owner remains, and owner out as final occupant. Do not call callbacks directly. After a persisted mutation, require checkpoint/write counts of 1, 0, and 1. Repeat with clean state and require checkpoint verification but zero disk write. Evidence: `apartment_owner_exit_checkpoint`, `apartment_owner_exit_allocated_reservation`, and `apartment_owner_exit_nested_container` passed in the 2026-09-09 concrete Task 8 run; that run's overall result remains incomplete (see Task 8 finish report).

- [ ] **Fix identity everywhere.** Normalize `user.ckey || user.mind?.key` and require `mind.original_character_slot_index == area.owner_slot_index`. Reuse one helper for the panel, mailbox, district unit-door owner gates, owner departure, and every other owner-only path; ckey-only authorization is insufficient.

- [x] **Invoke owner checkpoint before the empty-area branch.** Owner departure always calls `flush_apartment_checkpoint(..., force_disk = TRUE, verify_clean = TRUE)`, even with guests. Then retain final-occupant behavior. If both conditions occur, the second checkpoint compares clean and performs no second write. The same fresh movement tests prove dirty/clean owner, guest, and final-occupant counts; unload/recovery requirements below remain open.

- [ ] **Write unload ordering/failure tests for both container kinds.** Instrument `checkpoint`, non-mutating physical preflight, verified recursive evacuation, physical apply, runtime-protection detach, and metadata commit. Require that exact protected order. Inject failure at every content staging/main/read-back and authority backup/main/read-back operation; require a typed failed checkpoint, restored prior in-memory authority, and no later phase. Inject physical-preflight and evacuation failures and require no physical apply, detach, or metadata commit. Concurrent second deload must fail the guard.

- [ ] **Implement the one destructive operation.** Resolve server-owned authority/container, acquire `unload_in_progress`, make live admission and persisted mutations reject/reschedule during the short critical section, cancel autosave, obtain a stable canonical snapshot, and synchronously authenticate content. Build the complete physical plan without mutation, recursively evacuate every living occupant to a verified destination while the old layout/shell remains protected, and then synchronously clear the legacy reservation or perform a build-before-retire protected vacant-shell handoff. Detach the old runtime trackers only after the old footprint is physically gone or the replacement has complete layout/shell protection; commit unloaded metadata last. A post-mutation failure that cannot restore the authenticated old shell quarantines the slot and blocks every entry/load route. Release ordinary guards from one cleanup tail.

- [ ] **Route all existing boundaries through it.** Legacy empty release, forced district-slot deload, district-wide deload, persisted-block replay followed by boot pinning, background vacancy seeding's create-then-unload path, sale, and any owner-facing deload call the shared operation. Boot/top-up callers must check the unload result and must not overwrite quarantine, loadedness, or `is_unloading` after a failed physical commit; a failed instance and its district must remain consistently fail-closed. `district_unit_rotation`/`district_unit_mirror` landmarks initialize immediately and are therefore absent from a nonempty `SSatoms.created_atoms` result: registration must always discover those exact marker types through a bounded scan of the block's own footprint, record their metadata, and qdel them before unload rather than weakening the no-live-object postcondition. Add a real standard-block regression for marker direction/consumption and the production `replay_blocks() -> pin_founding_blocks() -> unload_block_instance()` path, plus an injected failure-state test. No template-change action exists in the audited source; document that any future one must use this boundary rather than inventing it here. Clean shutdown checkpoints every loaded apartment and synchronously saves the authority ledger. Whole-district teardown first checkpoints and physically preflights every target slot/block, then recursively evacuates the union of all doomed block footprints. Only after every controllable phase succeeds may it clear coordinates, retiring shell components only at the coordinate being replaced while every remaining coordinate stays protected. Metadata finalizes after every block clears; an unexpected post-commit failure leaves the district quarantined/unload-gated rather than reopening a partial teardown.

- [ ] **Close the audited first-load and transition races.** A newly registered/replayed vacant district slot has no per-slot footprint yet. For its first owned load, require the authenticated record's template to be configured for the registered `room_type`, derive a complete unclipped footprint from the live registered front door/orientation and server-owned template, require exact containment in the protected live block footprint, then transactionally carve that footprint's layout and shell components out of block ownership into slot ownership before overlay. Roll back both registries on any pre-commit failure; prove a real standard block has no duplicate protected doors/windows and both block and slot validate before and after load/unload. Every yielding legacy/district load captures an owner/assignment/authority generation and revalidates it after every yield and immediately before restore/link/publish. A loaded save state remains bound to the exact authority snapshot and weak database identity it authenticated: every checkpoint revalidates that binding before capture, and a successful content-store commit returns a typed copied authority plus exact database identity/status that must still agree with the live server-owned backing before the state atomically rebinds and advances its saved revision/fingerprint. The result must also be a non-recovery success with structurally valid canonical content, a current generation equal to the returned/backing authority and strictly advanced for a dirty commit, and `objects`/`turfs`/`environment` deeply equal to the exact captured snapshot. A stale, missing, malformed, non-advancing, recovered-previous, content-mismatched, or authority-mismatched result advances neither clean state nor binding, even if a lower-level disk write occurred. Remove the zero-caller boolean compatibility save surfaces; if compatibility must remain, they hard-reject any active owner/container publication so they cannot advance authority without rebinding a loaded save state. Sale, release, reassignment, entry, and claim reject or defer while load/unload transitions are active; claims also reject quarantined district/block/slot state before money, vacancy, ledger, authority, or top-up changes. Claim/top-up holds a district-scoped transaction token across every yield, or defers owner/vacancy publication until the top-up has verified: another claim, release, sale, or reassignment cannot observe or mutate provisional ownership. Failure rolls back only when the exact provisional owner tuple and `slots_by_owner` identity still match; disagreement quarantines instead of clobbering newer state, and no failed claim exposes a chargeable slot or entitlement. District block unload uses an exclusive guard, boot pinning batches every excess replayed block through one global coordinator, district reload reports failure unless every required block loads, waiters break immediately on quarantine, and the empty scheduler never requeues quarantined work. The AFK sweep uses every `district.z_values` level. Add deterministic yield/sale/reclaim, same-owner authority-only drift, direct checkpoint/unload authority replacement, successful checkpoint rebind/cached re-entry, stale-success/no-commit, wrong reason/recovery flag, missing/mismatched content, non-advancing generation, every admission flag, two simultaneous claims during a yielding top-up (including quarantine/failure), two-block pin failure, partial reload, waiter/quarantine, and upper-floor AFK tests.

- [ ] **Bind the yielding purchase to immutable identity and payment captures.** Before claim/top-up can yield, capture the normalized owner ckey, original character slot, bounded display name, and exact bank-account datum. Every later admission, entitlement, debit, rollback, and completion check uses only those captured values; mutable UI, client, mind, and `current_user` state are never reread as authority. A debit must synchronously return success before entitlement completion, and any later failure refunds only that same captured account. Insufficient funds, account deletion/replacement, identity drift, entitlement failure, and exact-refund fixtures must prove no free unit, wrong-owner entitlement, or wrong-account refund. Task 9 still supplies the durable cross-store journal and crash replay around this in-round boundary.

- [ ] **Make snapshot-to-handoff contents and evacuation failure-atomic.** The dirty tracker is post-mutation evidence and cannot freeze ordinary items while a protected template replacement yields. Commit and retain the exact authenticated snapshot plus a runtime-only, non-serialized map of its top-level roots, original locations/order, and complete visited identity set; feed this retained record into physical planning instead of rereading a later store view. Immediately bind every expected object's existing persistence tracker to the exact owner/container/generation unload lease, then build the complete physical/destination preflight and recursively evacuate every living occupant while saved containers remain reachable; otherwise a mob nested inside a saved closet could be carried into escrow and missed. Validate every destination with extended hazard and dense-atom checks before moving anyone, forbid an evacuation callback from moving a persistent ancestor as the occupant's moved root, treat deletion as failure, defer return-key clearing/messages until the whole batch verifies, and roll every prior move back to its exact origin on a later failure. Immediately after evacuation and before any yielding physical replacement, recanonicalize the complete persistent graph and require exact equality with the committed snapshot, then synchronously move each top-level root into its own empty inert isolation cell beneath one transaction-owned, server-inaccessible nullspace holder; descendants travel with their root and remain represented once. Per-root cells are required because arbitrary persistable roots may merge when they share a location, while other implementations legitimately change save vars merely because their root is no longer turf-located. Extend the existing persistence tracker with only its source-side cancellable pre-move/unconditional-move signals while that exact unload lease owns the object, plus a one-operation tuple authorizing only the transaction's expected source, destination, phase, and seize/restore action. Clear every bypass before a yield. The existing cancellable ordinary-Move signal runs after `Exit()`/`Enter()` permission hooks, so a blocked attempt is violation evidence that aborts and verifies/restores the transaction; it is not represented as proof that those hooks had no side effects. Do not add generic attack/item signals or classify furnishings as shell architecture. Before seizure, require exact canonical entries/fingerprint. At every yield while roots are seized, require exact owner/container/state/generation, holder/cell/root identities and order, nullspace location, no extras, the complete nested identity/parent graph, and intact tracker capabilities; do not demand off-turf canonical bytes from arbitrary items. After any restore, recanonicalize on the original turfs and require exact equality with the authenticated snapshot before releasing the lease. Qdel, direct `loc`, and timer/direct-var mutation are detected fail-closed rather than falsely claimed preventable: a pre-physical-commit abort restores and recaptures original locations/order only when the graph verifies exactly; divergent survivors are discarded and reconstructed from the retained authenticated record, and any failed cleanup/reconstruction quarantines while preserving private recovery evidence. A committed path destroys only surviving escrow originals, so no reachable duplicate can replace the snapshot. Whole-district teardown checkpoints/freezes and preflights every slot, evacuates the union with the union forbidden-root set, seizes every slot before the first sky clear, restores every earlier escrow if a later seizure fails, and resolves holders only after all metadata commits. Cover mixed evacuation success-then-failure, nested occupants, persistent-ancestor movement, qdelete-on-move, dense/hazard destinations, return-key preservation, root/descendant single representation, stack-root isolation, loc-sensitive saved state, escape attempts through ordinary/forced/unconditional movement, direct-`loc` escape, qdelete and saved-state mutation during each yield, exact restore and reconstruction verification, quarantine-on-divergence, two-slot seize failure, and committed cleanup.

- [ ] **Audit the unsaved force helper.** Rename it to make destructive recovery explicit or add a hard warning/comment and restrict it to administrator recovery. Run `rg -n "force_unload_apartment" modular_nova` and prove neither TGUI nor ordinary sale/deload uses it.

- [ ] **Add the TESTING-only backend.** In `ui_data()`, advertise the flag only under `#ifdef TESTING`. In `ui_act()`, compile the action under the same guard, rerun `can_access_panel(user)`, resolve area/owner/slot/container/load generation from `src`, accept no identity parameters, then call the shared operation.

- [ ] **Add `Button.Confirm`.** Render `Unload Apartment (Debug)` only when the server advertises it, with confirmation text that it will save and deload. Record its removal condition in module documentation: remove it in the post-regression cleanup change after Task 9's legacy/district evidence is accepted.

- [ ] **Verify compile guards and backend authorization.** Run `.\BUILD.cmd test`, `.\BUILD.cmd lint`, normal `.\BUILD.cmd dm`, and `.\BUILD.cmd dm -DTESTING`. A forged `debug_unload` action in the normal build must be unhandled; backend tests must reject wrong slot, guest, stale panel, and repeat click. Actual button visibility is proved only by Task 9's live server test.

---

## Task 9: Integrated Security Regression, Live Proof, and Documentation

This task is a release gate, not a cleanup suggestion. Compile success cannot prove map provenance, runtime signal carryover, TGUI visibility, process-restart persistence, or host ACL separation. Tasks 1-7 remain completed implementation milestones; the post-implementation audit deliberately records the exhaustive migration, byte-symmetry, audit-evidence, crash/fault, and physical-I/O work below instead of retroactively claiming that release evidence in an earlier task.

**Files:**

- Add: `modular_nova/modules/condo_apartments/code/apartment_legacy_migration.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_content_store.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_persistence_policy.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_container_cap.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_security.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_environment.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_save_load.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_autosave.dm`
- Modify: `modular_nova/modules/condo_apartments/code/apartment_subsystem.dm`
- Modify: `code/__DEFINES/~nova_defines/condo_apartments.dm`
- Modify: `modular_nova/master_files/code/controllers/configuration/entries/config_entries.dm`
- Modify: `code/__DEFINES/dcs/signals/signals_atom/signals_atom_movable.dm`
- Modify: `code/game/atoms_movable.dm`
- Modify: `code/__DEFINES/dcs/signals/signals_turf.dm`
- Modify: `code/game/objects/items/stacks/tiles/tile_types.dm`
- Modify: `code/modules/mapping/space_management/space_reservation.dm` only if the migration cleanup contract cannot remain module-local; expose a bounded awaited release rather than relying on the current asynchronous `Release()` tail
- Modify: the family-level construction entrypoints in the Task 9 construction brief below; they call shared apartment admission/finalization helpers and contain no serialization schema
- Complete: `code/modules/unit_tests/~nova/apartment_anti_grief.dm`
- Modify: `modular_nova/modules/condo_apartments/readme.md`
- Modify: `tgstation.dme`
- Modify this plan/spec only for an explicitly reviewed implementation deviation

- [ ] **Make one prepared canonical envelope the byte authority.** Add a pure `prepare_canonical_envelope()`-style operation that builds the exact six-key, owner-bound content envelope for one explicit next trusted generation and returns the canonical record, exact encoded bytes, owner-bound digest, byte count, a copied authority basis, a generation-neutral content fingerprint, and one typed reason. Snapshot prepares once. `commit_prepared()` compares the saved counter/current-generation/current-digest basis before any write; a stale basis writes nothing and retries on the ordinary 30-second path. A successful commit writes the prepared bytes verbatim and never silently re-encodes them as another generation. Live admission, post-arrival containment, snapshot, strict restore, version-1 migration, and commit all call this operation and return its reason; none may measure `snapshot.as_record()` separately or estimate only an incoming subtree delta. Test exactly 2,097,152 encoded bytes accepted and 2,097,153 rejected, multibyte UTF-8 by bytes rather than characters, metadata tipping an otherwise-fitting graph over the limit, and a stale basis producing zero writes. Item state remains the live object's instance-sensitive `get_save_vars()` contract. Do not add per-item byte, footprint, predicted-field, or duplicate serialization adapters.

- [ ] **Make ordinary purchase, reassignment, and sale one recoverable owner transaction.** The current district registry queues an unverified later write while private authority commits synchronously, and sale deletes content/authority files one at a time before it knows the whole operation can finish. Acquire a normalized-owner lock plus the exact district-slot lock before any ownership transition, and reject loading, unloading, or quarantined districts/blocks/slots before reserving money or mutating vacancy. Prepare an immutable transaction record containing the exact prior and intended district assignment, authority bytes/state, content identities, and operation id; verified-write it before either store changes. District registry changes must use a synchronous typed write/read-back path. Purchase publishes an active entitlement and chargeable slot only after both stores verify; any pre-commit failure restores the exact prior cached/on-disk states and charges nothing. Sale first checkpoints/unloads, then advances authority to a normal-runtime-inaccessible `sale_pending`/tombstone state, synchronously releases the district assignment, and only then credits/finalizes; content/backup deletion is post-commit garbage collection, so a late delete failure retains quarantined evidence for retry instead of cancelling a sale after destroying the apartment. On boot, replay the immutable transaction to one deterministic before-or-after state; an unmatched artifact is `CONFLICT`, preserved, and unusable. Tests inject failure and simulated crash before/after every journal, district-main/backup/read-back, authority-main/backup/read-back, content-GC, payment, and cleanup boundary and prove no authority-without-assignment, assignment-without-authority, duplicate charge/credit, stranded owner, or inaccessible paid unit.

- [ ] **Add one opt-in destination-side pre-arrival authority for already-live objects.** No existing destination hook covers ordinary `Move()`, `forceMove()`/`doMove()`, and `abstract_move()` together: `Enter()`/`CanPass()` are ordinary passage-only, while the existing cancellable pre-move signals are emitted by the exterior source object and therefore have no apartment listener. Define one cancellable `COMSIG_ATOM_PRE_MOVABLE_ARRIVAL`-style signal on the destination and dispatch it immediately before `loc` assignment in those three base funnels; a nullspace removal has no destination and sends nothing. Register it only on owned apartment turfs and tracked persistent containers; non-apartment movement pays one null-safe listener lookup, while canonical encoding runs only for registered destinations. The handler cheap-rejects mobs/transients, models an internal move as removing the live root from its old representation and inserting it once at its exact destination/depth/offset/order, prepares the complete prospective envelope, and blocks without changing `loc`. Keep storage/closet checks for early feedback and keep post-arrival/post-initialize bounce or quarantine for `new(loc)`, direct engine creation, caller mutation after `Initialize()`, and third-party code. Preserve scoped trusted lifecycle suppression and explicitly test ordinary, forced, abstract, cardinal/diagonal non-duplication, internal, nested, current primary-`loc` multi-tile ownership, non-apartment, raw-`loc` limitation, and post-arrival mutation cases. Do not alter `CanPass()` semantics, introduce a generic attack/item-interaction signal, or register listeners on every movable.

- [ ] **Make tile finishes exact before stack consumption.** Extend the existing apartment pre-tile signal with the prospective `turf_dir`, replace that finish entry in the complete graph, and prepare the exact next envelope before `use(1)`. A denial leaves both stack amount and turf unchanged. The central `ChangeTurf()` protection remains the final authority for uncooperative turf mutation.

- [ ] **Use a reviewed live-instance boundary for construction rather than inventing item schemas.** Exact rejection before `new` is impossible for arbitrary items whose final persistent fields are selected by instance-sensitive `get_save_vars()` and populated by `Initialize()`, transferred parts/electronics/materials, direction, reagents, or completion callbacks. For each controlled construction family below, call one no-instantiation type/destination/policy/structural-budget check before any delay or charge and again after every yield; create and fully finalize the real result outside apartment ownership under a recoverable transaction; then run the exact prepared-envelope check on that live result before apartment arrival and before irreversible source deletion/resource commitment. On denial, delete only the staged result and leave, restore, or refund the family-owned source resources. If a family cannot provide that rollback/escrow boundary, deny that construction inside owned apartments rather than spend resources and guess. The shared helper owns apartment policy; family hooks contain no item-state fields. Unsupported `new(apartment_loc)` remains covered by synchronous post-initialize bounce/quarantine, and a final save/checkpoint still fails closed if an unaudited raw assignment bypasses lifecycle callbacks. This is the explicit reviewed deviation from the earlier literal “exact before creation” wording, while preserving symmetric enforcement at the first point where exact item bytes actually exist.

  | Construction family | Audited family-level entrypoints |
  |---|---|
  | RCD and RCD floor/structure modes | `code/game/objects/items/rcd/RCD.dm`, `code/game/turfs/open/floor.dm`, `code/game/objects/structures/grille.dm` |
  | Stack recipes and personal/slap/manufactorio crafting | `code/game/objects/items/stacks/stack.dm`, `code/datums/components/crafting/_crafting.dm` |
  | Generic and mecha construction components | `code/datums/components/construction.dm`, `code/modules/vehicles/mecha/mecha_construction_paths.dm` |
  | Machine/computer frames | `code/game/machinery/machine_frame.dm`, `code/game/machinery/computer/buildandrepair.dm` |
  | Door/windoor assemblies and flatpacks | `code/game/objects/structures/door_assembly.dm`, `code/game/objects/structures/windoor_assembly.dm`, `code/game/objects/items/flatpacks.dm` |
  | Charging design producers | `code/game/machinery/autolathe.dm`, `code/modules/research/machinery/_production.dm`, `code/modules/hydroponics/biogenerator.dm`, `code/modules/manufactorio/machines/lathe.dm`, `code/modules/mining/machine_redemption.dm`, `code/modules/vehicles/mecha/mech_fabricator.dm`, `code/modules/wiremod/core/component_printer.dm` |

- [ ] **Freeze and bound the legacy migration input before the game reads it.** Current DM/RustG APIs expose whole-file reads only; `length(file(path))` followed by `file2text()` has a replacement/growth race and is not a hostile-concurrency-safe bounded read. The supported migration run therefore consumes only a game-stopped or writer-quiesced, server-owned snapshot below one fixed migration root whose ACL denies writes to the game service during the run and to every player/upload/editor/web/export identity, and whose operator preflight rejects reparse points/path aliases. The manifest contains normalized ckeys and digests, not arbitrary paths; paths are derived server-side. Require a byte-identical source/backup pair, pre-size, returned-byte-size, post-size, and digest equality, a 64 KiB manifest cap, an operator-configured source cap defaulting to 16 MiB and hard-limited to 256 MiB, and preserve both inputs. Record the verified freeze/ACL assumption in the immutable journal and derived run report. If that immutable ACL boundary cannot be demonstrated, migration refuses to run unless a true native read-at-most API is added and tested. Never construct the generic legacy `json_database`, because its fallback can whole-read input and rewrite main. Explicitly document that cryptographic authenticity of content created before this boundary cannot be reconstructed; the importer treats it as hostile and security begins with the newly authenticated commit.

- [ ] **Decode version 1 without granting untrusted constructors broad runtime authority.** A dedicated strict v1 decoder validates exact root/record key sets, integer and text bounds, graph shape/count/depth, offsets, finishes, environment, all-or-none district fields, and `contents_version`; version 0 requires an empty graph and preserves “no saved contents.” Convert historical raw v1 values to the current tagged canonical representation through one bounded representation adapter, resolving paths only for an audited field contract and never applying blanket `text2path()`. Structurally rejected records and object types outside the migration-specific constructor-safety registry must execute zero `New()`/`Initialize()` calls. This migration registry is a central audited safety decision about constructor side effects, not a per-item serialization or byte adapter, and it does not narrow normal live persistence: current apartments still persist every object allowed by the ordinary opt-out/blacklist policy through that instance's `get_save_vars()`. Inventory mode reports unsupported legacy type counts; one unsafe type rejects the whole owner record. A broader import is permitted only under a separately documented independently authenticated trusted-source mode, never by silently weakening hostile-input mode.

- [ ] **Implement crash-resumable, receipt-bound migration authority.** Run migration from a separate post-district-init service or guarded administrator entry so `SSdistricts.slots_by_owner` is authoritative. Acquire a global staging lock plus an owner transaction lock honored by purchase, entry, save, sale, shutdown, and migration. Require pristine content main/backup/`.new`, authority main/backup and cached backing data, journal, receipt, and owner state; `JSON_DB_LOAD_NEW` alone is not proof. Resolve a current purchasable template and server-derived price; for district imports require the complete legacy tuple to match the current slot, require the room type's current interior template, and reproduce the slot's rotation/mirroring in scratch state without mutating the authoritative slot. Use a migration-owned template instance or hold a lock around the mutable shared template during staging. Use a fresh non-player staging reservation only for migration-safe types, track constructor-attributable state, canonicalize the finished live result through the shared prepared envelope, synchronously empty/normalize the exact footprint, and await and verify reservation return before another record; cleanup failure quarantines the staging block and stops the run. If a core change is needed, make it a backward-compatible `Release(await = FALSE)` path that delegates the requested awaited return to the existing mapping primitive; ordinary callers retain asynchronous behavior.

  Add authority schema 2 with explicit `migration_pending`/`active` state, purchase/legacy origin, immutable run/manifest/source/journal identity, prepared content identity, and a receipt digest required for active legacy origins; keep deployed schema-1 purchase authorities readable as active. Split validation into structural, active-runtime, and pending-to-active transition predicates. Every normal load/commit/UI/entry/sale/recovery path rejects pending, shutdown preserves a structurally valid pending shard without invoking normal save, later gameplay commits preserve immutable migration provenance/receipt binding, and a migration-origin active authority is usable only while its immutable per-record receipt validates and hashes to the bound digest. Bounded-read and cache the first successful receipt verification keyed by authority/receipt digest. Use monotonic states `EMPTY -> PREPARED -> ORPHAN_CONTENT/PENDING -> CERTIFIED_PENDING -> ACTIVE`; any unmatched pre-existing artifact is `CONFLICT` and is preserved. Verified-write the immutable per-owner journal and exact prepared payload, commit only `migration_pending`, verified-write an immutable no-content receipt, bind its digest while activating, and treat the aggregate report as derived evidence rather than the security boundary. A completed identical rerun writes nothing even after later gameplay generations. Focused fault tests cover every state transition/readback, pending recovery from backup, missing/mismatched receipt, purchase races, unsafe constructors with zero initialization, strict raw-v1 conversion, all district orientations, cleanup/release failure, aggregate-report failure, and no active partial target.

- [ ] **Add aggregated, rate-limited apartment security evidence.** Route rejected whole records, authority/district disagreement, authentication failure, hostile restore/snapshot state, and repeated gameplay boundary denials through one subsystem-owned reporter. Aggregate per-reason counts for one load/action window; write a structured `log_admin` plus `log_runtime` summary; send at most one `message_admins()` per window; and suppress repeated identical owner-key/reason notifications for a defined cooldown (start with 5 minutes) while retaining counters for the next summary. Include normalized owner key, container kind, district/block/unit when present, load generation, action, reason, type/offset, budget totals, schema/generation, byte count, and recovered generation. Never include raw content or secrets. Test same-window coalescing, different reasons, a new load generation/action window, cooldown expiry, counter carry-forward, and redaction.

- [ ] **Add a full round-trip fixture.** Load a real or minimal representative template, rotate it, capture layout/shell, place approved carpet/wood/glass, furniture, nested storage, and environment settings, save, trusted-deload, restore, and compare shell instances/offsets, structural baseturfs, finish types, object graph/offsets/dirs, and environment.

- [ ] **Run the entire automated attack matrix.** Cover every row from Tasks 4-6 against protected and unprotected controls. Use readable mechanism-specific assertions. Deliberately mutate one guard/adapter fixture locally to prove the relevant test fails, restore the mutation, and rerun.

- [ ] **Complete the authenticated-store and migration crash/filesystem-fault tables.** Reopen fresh database/store datums after each simulated crash and cover: no files; legacy/uncommitted main without authority; content main N+1 before authority advances; authority/current main committed; missing, corrupt, and oversized content main with an authority-declared good backup; both content candidates bad; stale `.new`; and missing, corrupt, and oversized authority main with a valid authority backup whose declared content generation must also authenticate. Inject failure before and after content provision, stage, backup, main, read-back, recovery rewrite, previous-generation promotion, authority backup/main/read-back, rollback, and cleanup/delete. For migration, separately inject before/after failure at immutable journal, prepared payload, content install, pending authority, immutable receipt, active-authority transition, derived aggregate report, object/layout/shell/turf cleanup, and awaited reservation return. Require pending recovered from backup to remain unusable, an active legacy authority with a missing/mismatched receipt to fail closed, a completed rerun to write nothing even after later gameplay generations, an unsafe type to execute zero initialization, all entrance direction/mirroring combinations to reproduce current slot layout, a wrong room-type template to reject, and cleanup failure to quarantine and stop the run. Add a regular-file parent-path collision. Assert typed reasons, exact preservation/recovery of prior bytes, restored prior cached authority, size gates before whole-file reads, no unauthorized generation, no destructive apartment teardown, and process-visible verified readback without claiming filesystem `fsync` unless separately demonstrated. Key-order-only tampering belongs in this table as an exact-byte failure.

- [ ] **Measure physical I/O and rerun scheduler stress.** Extend the content-store and authority-database test seams with per-path read/write/delete counters; do not treat the autosave test datum's logical `commit_count` as a disk-write count. A successful established changed generation should perform only the five protocol writes (`.new`, content backup, content main, authority backup, authority main); the two directory-provision probes run only for first-time provisioning, not every autosave. Record exact counts for a quiet burst, continuous edits at the 60-second maximum, concurrent revision during capture/commit, failed save plus 30-second backoff, stale timers after reload, mob movement, clean and dirty owner exit, clean and dirty deload, and clean shutdown. Clean fingerprint boundaries perform zero content writes; separately record any required synchronous authority writes at shutdown.

- [ ] **Run repository verification commands.** In this order:

```powershell
.\BUILD.cmd test
.\BUILD.cmd lint
.\BUILD.cmd build
.\BUILD.cmd dm -DTESTING
```

`lint` covers TGUI Biome/TypeScript rather than the complete repository CI lint surface; report that distinction. `test` compiles the test DME and runs DreamDaemon/TGUI tests. Remove any local `TEST_FOCUS` before the final run.

- [ ] **Start a real TESTING server.** Following `.github/guides/RUNNING_A_SERVER.md`, launch the compiled `tgstation.dmb` in DreamDaemon, use the configured test port, set DreamDaemon Security to `Safe`, and join with a test client. Compilation alone does not prove the button is present or usable.

- [ ] **Live-test a legacy reservation.** Try maximum explosion, every representative tool/RCD, forced movement/conversion abilities, and deletion against walls/base floors/door/window/barrier. Change carpet, wood, and glass repeatedly. Rearrange/nest content and observe one save after 10 quiet seconds. Keep a guest inside while owner exits. Use debug deload, re-enter, restart DreamDaemon, and compare exact state.

- [ ] **Live-test a fixed district slot.** Repeat the legacy matrix. Confirm permanent exterior district door/fan remain protected while normal door traversal works. Confirm guest behavior, district empty/deload timer, save-before-vacant-shell ordering, whole-district reload, and restart persistence.

- [ ] **Live-test hostile files with the server stopped.** Preserve test backups, then try malformed/oversized content, an allowed-object edit, a key-order-only rewrite, unknown type/var, shell offset, recursive overflow, swapped slot files, corrupt/missing main with good authenticated backup, corrupt authority main with good private backup, pending migration authority from backup, active migration authority with a missing/mismatched receipt, and edits to entitlement-looking content keys. Restart and verify safe recovery, unchanged authority, no unapproved initialization, protected-file size gates before whole reads, and the expected aggregated/rate-limited administrator evidence without raw content. Test legacy migration only from the separately frozen input snapshot; do not label a mutable size-check/whole-read pair as concurrently bounded.

- [ ] **Validate live deployment permissions, frozen migration input, and export isolation.** Under the actual game service identity, prove verified create/read/replace/delete behavior for content, staging, backups, authority shards, immutable migration journals/receipts, and derived reports. For a migration run, separately prove the fixed snapshot root is frozen against the game identity and every player/upload/editor/web/export identity, source/backup bytes and digests match, and the inspected tree contains no reparse-point escape; migration must refuse without this evidence. Under every player-facing identity, prove writes to `data/apartment_authority/` and its `.savebac` files fail and prove private authority/journal/receipt paths are absent from exported/downloadable artifacts; inspect inherited ACLs rather than relying on the intended directory owner. Preserve command/output evidence with identities and paths but no secrets. This is an operational acceptance item that cannot be replaced by an injected unit-test failure: SHA-256 separation provides no save-tamper boundary if the same attacker can write both stores.

- [ ] **Replace the stale module overview and add the operator runbook.** Correct the active per-slot content/private-authority paths and explain that the old per-ckey `condo_apartments.json` is migration input only; existing owners do not continue until that explicit migration succeeds. Document immutable perimeter coordinates/shell objects versus allowlisted floor finishes, structural baseturfs, object/offset ownership, the live-instance `get_save_vars()` contract, construction staging/rollback boundary, 200-root/20-child/10-depth/1,000-total/2-MiB caps, the length-prefixed owner-bound digest, two-generation crash recovery, and the exact frozen-snapshot/manifest/journal/receipt/activation/report/idempotency procedure. State that migration's constructor-safety registry is migration-only and that pre-cutover legacy authenticity cannot be reconstructed; broad normal item persistence remains unchanged. Also document 10/60/30 timing, fingerprint fallback, dirty exclusions, owner-exit checkpoint, verified evacuation and save-before-deload failure behavior, trusted bypass audit, physical write expectations, security-log throttling/redaction, TESTING button and its post-evidence removal condition, deployment ACL/export checks, verified readback versus any separately demonstrated `fsync` guarantee, and the player/content-file versus server-compromise boundary. Update the TG/modular file-change inventory so it no longer claims the active save path or recursive evacuation implementation is unchanged.

- [ ] **Final static review.** Run:

```powershell
git diff --check
git status --short
git diff --stat
rg -n "CHANGETURF_IGNORE_APARTMENT_SHELL|force_unload_apartment|text2path|new entry_type|condo_constructible|TEST_FOCUS" code modular_nova
```

Review every hit, preserve unrelated worktree changes, and report exact automated/live evidence. Do not claim “complete security” outside the defined player/content-file threat boundary, and do not claim a live scenario that was not actually exercised.

## Required Handoff Evidence

The implementation handoff must include:

- The exact commit-free working-tree files changed.
- MCP reparse status after the final DM edits and any unresolved symbol/compile diagnostics.
- Exact test/build commands and their exit status.
- The mutation-test failure and subsequent passing rerun.
- Legacy and district live-test results separately.
- Exact 2,097,152/2,097,153-byte canonical-envelope results for live preflight, tile placement, controlled-construction finalization, snapshot, restore/migration sanitization, and verbatim prepared commit.
- The frozen-input ACL/reparse-point evidence, verified legacy source/backup/manifest, immutable per-record journal and receipt, receipt-bound activation, idempotent no-write rerun, awaited reservation cleanup, and any rejected legacy entries by aggregate reason.
- Content authentication/crash-recovery matrix results.
- Disk-write counts for quiet burst, continuous edit, mob movement, owner exit, deload, and shutdown.
- Aggregated/rate-limited security-log evidence, including administrator-message counts and raw-content redaction.
- Actual deployment service identities, inherited ACL/export checks, and successful/failed write attempts for the content and private-authority trees.
- Any remaining threat-boundary limitation or untested engine path stated plainly.
