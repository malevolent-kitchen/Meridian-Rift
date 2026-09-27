# Apartment shared-core necessity audit

Date: 2026-09-26. Scope: `git diff 680c0df7596d -- code ':!code/modules/unit_tests'`, then current-session corrections. This base captures the apartment hardening delta, not unrelated earlier map-performance work. Existing worktree changes are retained; this is a necessity assessment, not a blanket approval of untested behavior.

| Core file(s), relative to `code/` | Why the shared edit exists | Disposition |
| --- | --- | --- |
| `__DEFINES/dcs/signals/signals_turf.dm` | Cancellable pre-change signal before replacement, including `CHANGETURF_SKIP`; callback completion contract. | Keep: ordinary post-change notification is too late. |
| `__DEFINES/qdel.dm` | Distinguish pre-entry rejection from post-`Destroy()` cancellation. | Keep with garbage owner below; no apartment-specific type policy here. |
| `__DEFINES/~nova_defines/condo_apartments.dm` | Apartment policy/result constants and module-owned signal declarations. | Keep in Nova namespace; no generic define duplication needed. |
| `controllers/subsystem/garbage.dm` | Exact pre-qdel and post-Destroy veto/receipt boundaries used while leased contents and living descendants must survive teardown. | Keep: destruction callbacks can reenter and mutate other roots. Most policy remains modular and conditional. High-risk integration surface. |
| `datums/components/_component.dm` | Forward the actual qdel completion callback instead of the former ignored extra boolean argument. | Keep: component teardown must participate in the same exact completion boundary. |
| `controllers/subsystem/mapping.dm` | Await guarded wipe completion, retain failed reservations, and return verified clear results from the reusable worker. | Keep: publication cannot treat queued work as completed destruction. Packet/guard policy remains module-owned. |
| `datums/json_database.dm` | Typed synchronous write/readback result, verified recovery generation, cache rollback, bounded-read seams and genuinely coalesced queued saves. | Keep: content authority needs a real synchronous result; `save_queued` previously never became true. This affects all JSON clients and needs broader regression scrutiny, not an apartment-only success claim. |
| `game/atoms_movable.dm` | Fence force/abstract/nullspace moves and final destination mutation, including nested living/leased roots and multi-tile bounds. | Keep: gameplay and teardown bypass `Move()`; source-level direct-loc audit remains necessary. |
| `game/machinery/doors/airlock.dm` | Pre-side-effect conversion protection and direct `emag_act()` protection. | Keep: abilities call the mutation owner without an item interaction signal. |
| `game/machinery/doors/windowdoor.dm` | Same direct-emag and pre-conversion protection. | Keep with same-type unprotected controls. |
| `game/machinery/doors/firedoor.dm` | Direct-emag protection. | Keep: signal-only protection missed a real mutation entrypoint. |
| `game/objects/items/stacks/stack.dm` | Stage audited furniture construction, validate final admitted state, refund the exact source on rejection, defer XP/log publication until success. | Keep owner-local producer boundary; unsupported recipes explicitly refuse inside governed interiors. |
| `game/objects/items/flatpacks.dm` | Stage only the two reversible audited constructors and preserve exact board/parts for rollback. | Keep: generic constructors can consume original parts, so no blanket support claim. |
| `game/objects/items/stacks/tiles/tile_types.dm` | Full-envelope placement check before consuming a floor tile. | Keep: admission after consumption cannot preserve the user's item. |
| `game/objects/obj_defense.dm` | Early deconstruction/singularity protection before debris and queued destruction. | Keep: qdel refusal alone does not undo those side effects. |
| `game/objects/structures/window.dm` | Conversion preflight before destructive source changes. | Keep. |
| `game/turfs/change_turf.dm` | Earliest cancellable replacement hook plus optional complete-chain callback for guarded physical clear. | Keep: the baseline is coordinate-owned and trusted clear must observe the actual replacement outcome. |
| `game/turfs/closed/walls.dm` | Item, dent, rust and related side-effect gates at real attack owners; retire the old turf's self-owned context listener during Destroy. | Keep narrow guards; proc implementations that can live as module overrides have already moved there. Self-listener cleanup precedes ChangeTurf's table transfer and preserves external listeners. |
| `game/turfs/open/floor.dm` | RCD construction staging/final admission and protection before turf/debris side effects. | Keep; structure mode remains available on structural plating. |
| `game/turfs/open/floor/light_floor.dm` | Forward replacement callback through this override. | Keep plumbing only. |
| `game/turfs/open/floor/reinforced_floor.dm` | Forward replacement callback through this override. | Keep plumbing only. |
| `game/turfs/open/lava.dm` | Forward replacement callback through this override. | Keep plumbing only. |
| `game/turfs/open/openspace.dm` | Forward replacement callback through this override. | Keep plumbing only. |
| `game/turfs/open/space/space.dm` | Forward replacement callback through this override. | Keep plumbing only. |
| `modules/mapfluff/ruins/spaceruin_code/hilbertshotel.dm` | Forward replacement callback through hotel override; retire its self-owned context listener before signal-table transfer. | Keep owner-local teardown; never suppress duplicate registration with override=TRUE. |
| `modules/mapping/reader.dm` | Yielding builders publish only complete model caches; each yielding parse owns its global-mode regex cursor. | Keep: native 516.1687 differential reproduces cursor interference with nonzero explicit start offsets, fixed by private regex instances without grammar changes. |
| `modules/mapping/space_management/space_reservation.dm` | Generic allocation stops after failed occupant evacuation; apartment Release/reserve policy moved to the module. | Keep the shared safety result check. |
| `modules/admin/verbs/debug.dm` | Report verified wipe success/failure rather than claiming success while a footprint is retained. | Keep truthful feedback. |
| `game/world.dm` | UNIT_TESTS-only final witness after shutdown. | Test evidence only; not production behavior. |

The map-reader corrections are now backed by a separate installed-engine differential: 40 overlapping parses produce 10 failures with shared regex state and zero with per-reader state. An EOF-only guard still produces 10 failures. A deterministic one-yield pair loses the first model on all four real condo maps with shared state and preserves both parses with private state. Exact evidence and transfer limits are in the completion plan. Full-world preview acceptance remains distinct from that isolated proof.

## Complexity decision

Do not replace the admitted-graph/escrow/physical-clear owners with a second generic transaction framework. Their live roots, yielding lifecycle callbacks, living evacuation and quarantined footprints are real ownership responsibilities. The normal producer path is deliberately smaller: a finite supported construction family, one staging cell and the common final admission validator. The sale path uses the existing authority shard plus an idempotent district projection; no separate journal database or outbox framework was added.

The old 5,422-line verification runner and its collector rules remain historical evidence but are no longer the execution path. The small launcher records exact source/binary/process identities and uses fresh task-owned data. Abstract test focus flags propagate to descendants: 72/77 explicit focus declarations are not a count of executed tests. Final results must come from terminal native records, with runtime errors reported separately from assertion passes.

## Explicit limits

This audit does not prove every game constructor is inert, every arbitrary raw `loc` assignment sends a signal, or every shared JSON consumer passes. Operator ACL/export separation, trusted existing-owner migration input and a native client trial are not available in this worktree. Correctness and benchmark acceptance remain pending their actual evidence; compile-only evidence is insufficient.
