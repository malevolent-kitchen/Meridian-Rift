# Apartment Task 8: batched Astra source audit and implementation brief

Date: 2026-09-14. Status: audit complete; Task 8 remains incomplete.

## Scope, authority, and evidence boundary

This is an implementation brief, not a claim that the residuals are fixed. This audit changed only this report. No production/test edits, compilation, DreamDaemon runs, commits, branch operations, or parent-checkout changes were performed.

Audit artifact validation: the written appendix was reread and compared with the fresh source-derived selection: 289 entries, 289 unique, no missing or extra paths. No trailing whitespace was found; tracked git diff --check emitted no errors. These checks validate this handoff, not production behavior.

Worktree: C:/Users/Pol/Documents/Meridian-Rift/.worktrees/apartments-astra; branch: apartments. The inherited dirty tree, including Task 9 files, remains user-owned. The orchestration ledger records HEAD ba753dfefccab2f4f489119f1bdc3f5b6047c50d; line references below describe the current dirty source, not an upstream commit.

Read in order:

1. docs/superpowers/specs/2026-08-29-apartment-anti-grief-design.md, completely; binding.
2. docs/superpowers/plans/2026-08-29-apartment-anti-grief.md, Task 8 requirements.
3. docs/superpowers/plans/2026-09-09-apartment-astra-task8-finish.md, completely; recovery point.
4. docs/superpowers/plans/2026-09-14-apartment-task8-orchestration.md, completely; execution ownership.

Systematic-debugging guided the call-chain/ownership audit; writing-plans guided the ordered implementation/test brief. No new feature design or Task 9 implementation is authorized.

Fresh declaration inventory: 313 declarations, minus 23 exact abstract fixtures, minus the inactive normal-build debug case = exactly 289 concrete TESTING cases. Appendix A freezes their exact paths. Refine existing case bodies/subscenarios; do not create new concrete case types, focus abstract parents, or import Task 9 cases.

Recovery evidence, not fresh runtime evidence:

- Last complete focused source-forward run: 15 PASS / 2 FAIL out of 17. The animated-closet ownership and ignored legacy-room loader-return fixes were subsequently applied and compiled; their final GREEN cases were not reached.
- Last complete-selection attempt: 67 PASS / 5 FAIL / 217 unreached, bounded stop at 936.3704773 seconds during expensive reference searching. This is neither full-matrix nor clean-teardown success.
- Three observed failures used synthetic canonical baselines; the other two were full-context authorized debug unload and post-yield raw-living district failure cleanup.
- Nested-living rollback and retained real preview claims remain separate residuals. Reflection/shared ownership remains unproved by meaningful current fixtures.
- Normal and TESTING direct compiler results and the 107 raw-delete checker unit tests passed previously. The macro-aware whole-source checker stopped after 274.086691 seconds without a result. Repository BUILD.cmd test/lint evidence is not supplied by direct DreamMaker compilation.
- Previous task logs, binaries, data/tmp artifacts were removed at the recovery point. Therefore the original pre-qdel Mountainside refusal cannot be uniquely attributed from surviving runtime logs. Do not turn a later decorative GC reference into a fabricated original cause.

Source abbreviations used below:

| Name | Exact path |
|---|---|
| clear | modular_nova/modules/condo_apartments/code/apartment_turf_clear.dm |
| cap | modular_nova/modules/condo_apartments/code/apartment_container_cap.dm |
| auto | modular_nova/modules/condo_apartments/code/apartment_autosave.dm |
| secure | modular_nova/modules/condo_apartments/code/apartment_secure_reservation.dm |
| pool | modular_nova/modules/condo_apartments/code/apartment_reservation_pool.dm |
| save | modular_nova/modules/condo_apartments/code/apartment_save_load.dm |
| sub | modular_nova/modules/condo_apartments/code/apartment_subsystem.dm |
| district | modular_nova/modules/condo_apartments/code/district_subsystem.dm |
| anti tests | code/modules/unit_tests/~nova/apartment_anti_grief.dm |
| cleanup tests | code/modules/unit_tests/~nova/apartment_task8_cleanup.dm |
| pool tests | code/modules/unit_tests/~nova/apartment_task8_pool.dm |

## Batched disposition

| Residual | Classification | Required disposition |
|---|---|---|
| R1: exact nested-living rollback | Confirmed production authority gap at multiple destination listeners | One exact evacuation-abort operation, recognized by every relevant destination listener, without relaxing ordinary arrival/movement rules |
| R2: real preview retained claims | Real failure; exact original first refusal still unattributed. Existing closet and failed-loader fixes await GREEN. Wall-torch Destroy is an additional source-proven late-spawn hazard | Instrument the first failing predicate in existing preview cases; fix only demonstrated ownership/callback causes; rerun all nine actual templates |
| R3: failed-load and debug cleanup | Mixed: fixtures omit deterministic evacuation destinations; underlying raw-loc path remains runtime-unproved. Failed-root preflight also rejects nested living before evacuation | Refine success preconditions and unconditional test teardown first; retain security-negative cases. Implement only the production seam that the refined RED actually reaches |
| R4: reflection, cross-coordinate callbacks, shared helpers | Confirmed callback-order/ownership hazards; existing reflection fixture is insufficient. Shared particles are not exclusively owned auxiliaries | Freeze/retire exact owner-local callbacks at the appropriate reversible/committed boundary; handle shared pools through their own registry/count contract |
| R5: transaction canonical-baseline failures | Confirmed invalid fixtures, not evidence that snapshot authentication is too strict | Use real canonical snapshots for physical-success paths; retain synthetic fault fixtures where their early checkpoint seam is intentional |
| R6: lifecycle/allocation/retained-escrow coverage and stalls | Coverage gap plus unresolved runtime/checker completion; unreached is not production-defect proof | Execute the frozen matrix with ordinary cleanup/reference tracking; attribute stalls and clean fixture-owned leaks rather than bypassing GC or retained evidence |

## R1. Nested living: exact rollback must cross every listener

### Exact chain and failure

1. secure:172, evacuate_reservation_occupants(), freezes the escrow list, verifies it, recursively discovers living, and plans all safe destinations before moving anyone. Lines 229-242 capture each occupant's movable ancestor chain and original locations.
2. secure:253 calls occupant.forceMove(destination); lines 257-267 record every changed ancestor identity, not only the intended living identity. Lines 269-273 reject an ancestor-changing/deleting move and initiate rollback. Return keys and notifications are deferred until whole-batch success at 281-285.
3. secure:1967, rollback_reservation_evacuation_moves(), walks plans in reverse and observed ancestor moves outer-to-inner. At 1995, retained roots use auto:1021, restore_escaped_atom_for_evacuation_abort(). Ordinary living roots use forceMove at 2012. A root with an unmatched tracker lease refuses rather than downgrading to ordinary movement at 2004.
4. auto:1021 verifies exact transaction, retained snapshot/manifest, original parent/reference, source/destination, phase EVACUATING, no physical commit, tracker and lease. It invokes auto:3467, force_move_with_unload_lease(), with EVACUATION_ABORT_RESTORE.
5. That existing tuple authorizes the source-side pre-unconditional move. auto:3545 consumes it before callbacks. It does not authorize destination admission.
6. code/game/atoms_movable.dm:1210/1221 forceMove()/doMove() emits the source pre-unconditional signal at 1224, calls destination preflight at 1244 and the final preflight at 1262, then assigns loc at 1266.
7. cap:8, /atom/movable/proc/preflight_destination_arrival(), walks the destination and each enclosing movable to the turf. cap:435 on_pre_arrival() rejects living under an active barrier. The leased container's auto:3576 on_pre_arrival() independently rejects it and records a violation.
8. Even if both pre-arrival refusals are repaired, cap:447 post-arrival and auto:3667/3675 nested-entered/initialized listeners still eject or poison that same legitimate return.

Therefore a source-tracker-only fix cannot work. The earlier ordinary occupant returning into a leased container also needs exact rollback authority even though the occupant itself has no persistence lease. An escaped persistent ancestor carrying living needs both its existing source lease and destination rollback authority.

### Smallest production repair

Add a module-owned, evacuation-batch-owned abort-move capability; reuse existing source and destination signal boundaries. This is not a new public forceMove flag or a phase-wide bypass.

The operation must freeze:

- Exact evacuation batch/plan, moved root identity, original ancestor graph, captured current source and captured original destination.
- Exact retained escrow/lease/transaction identities for every persistent participant; exact original living identities being returned.
- Every applicable destination barrier and leased ancestor, including overlapping district-union protection.
- Abort action, EVACUATING phase, no physical mutation, one nonce, one synchronous operation, expected source-entry and destination-listener stages.

Consume source-entry authorization before callbacks. Validate both destination preflight stages and the legitimate post-arrival events against the same in-flight receipt. Do not consume the receipt once at the first destination listener and accidentally deny the second listener; conversely, a receipt must not be reusable by recursive movement, a second root, an extra nested living identity, a different destination, or a later call. Explicit stage/participant bookkeeping must distinguish expected multiple listeners from reentrancy.

Ordinary occupant rollback must enter this same operation before calling forceMove; leased-root rollback composes it with the existing source lease rather than replacing that lease. Validate exact participant/graph identity and no unexpected move state on completion; clear every temporary field on both success and failure, before any yield. World-time expiry alone is not sufficient reentrancy protection.

Restore outer-to-inner exact parents, verify the original living locations, then recanonicalize the restored persistent graph against the authenticated snapshot before ordinary leases are released. If that cannot be proved, preserve private recovery evidence and quarantine. Never clear an unrelated recorded violation to make rollback succeed.

Do not unregister the living barrier, suspend leased-container arrival protection, allow all EVACUATING arrivals, turn living into an auxiliary, or authorize generic turf/move/qdel operations. Existing TG movement hooks are sufficient.

### Focused existing RED/GREEN cases

Refine /datum/unit_test/apartment_escrow_nested_living_evacuation_boundary (anti tests:7257; Run:7260), keeping its success and both guarded_force_move/direct_loc ancestor-escape variants. It must prove:

- A nested occupant evacuates without carrying its persistent parent.
- When a later occupant fails, every prior ordinary living identity returns into its exact leased parent.
- Escaped ancestors return outer-to-inner before their occupants; deeper ancestor chains work.
- Every destination turf/container listener stays registered; exact rollback is not ejected afterward.
- Wrong root/destination/lease/token, added living, recursive self/sibling moves and expired authorization fail.
- No return key/message is committed on batch failure; no living qdel; exact canonical snapshot after successful abort.

Use subscenarios in the same frozen case and /datum/unit_test/apartment_recursive_verified_evacuation. Recheck /datum/unit_test/apartment_district_later_escrow_seizure_restores_batch and /datum/unit_test/apartment_escrow_load_window_phase_membership for overlapping/batch authority. No new test path is necessary.

## R2. Real previews: diagnose the first refusal, not a later garbage symptom

### Exact release chain

modular_nova/modules/condos/condo_preview.dm:103 photograph_interior() allocates a real condo claim, checks the real template loader, renders, then requires release_and_qdel_turf_reservation(). A failed loader also uses checked release and returns no photo. The fixed create_room() path at modular_nova/modules/condos/condo_subsystem.dm:65-81 now checks loader success before creating/publishing a room.

secure:976 release_and_qdel_turf_reservation() -> reservation.Release() -> secure:11 release_apartment_guarded_reservation():

- Acquire the server-owned exact barrier and evacuate before destructive clear.
- Capture ignored identity/overlap evidence and prepare the complete claim.
- pool:595 prepares exact owner/area/flags/blocks_air and complete area indices before callback-visible clearing.
- secure:108-117 invokes pool:779 normalize_reservation_turf() per coordinate.
- pool:796-800 rejects a wrong area, owner, normalization registry, flags or blocks_air before guarded empty begins.
- clear:78 empty_apartment_guarded() enumerates exact primary contents. Lines 91-97 reject unproved primary-versus-overlap identities.
- clear:44 append_guarded_empty_target() performs cycle/ownership/location/dependency checks before guard.prepare_turf(). Several failures here return FALSE before cap receives a prepared target or violation reason.
- cap:568 prepares exact targets; cap:616 deletes one target at a time; clear:124-133 performs guarded ChangeTurf, canonicalization, callbacks, and verification.
- Final union/ignored/area/physics checks, publication and exact guard retirement must all succeed before claim metadata is released. Retention on refusal is intentional security behavior.

A report saying only "no prepared target" does not identify qdel as the cause. It may be normalize's entry predicate, unproved overlap, a duplicate/cycle, or an auxiliary ownership/location refusal.

### Mountainside and Dragon's Lair source evidence

modular_nova/modules/condos/_maps/apartment_mountainside.dmm contains three /turf/open/floor/vault/rock models:

- ez, lines 783-800: decorative borgmat/yoga mat and decals.
- hp, lines 1223-1250: decorative yoga mat, carp plush, physical speakers and decals.
- yW, lines 4328-4336: decals only.

The rock definition in code/game/turfs/open/floor/misc_floor.dm:492 is a name-only subtype, not a specialized teardown override. A later decorative reference-search entry cannot distinguish these models or prove its destructor blocked the original clear.

Additional exact source hazard, not yet attribution of the original failure:

- Both Mountainside and modular_nova/modules/condos/_maps/apartment_dragonslair.dmm contain pre-lit wall torches; Dragon's Lair includes /obj/structure/wall_torch/spawns_lit/south at line 1548.
- modular_nova/modules/primitive_structures/code/wall_torch.dm:10-17 stores mounted_torch = TRUE as a lazy sentinel, not necessarily a live child.
- Initialize():23 lights/mounts it. Destroy():33 calls drop_torch().
- drop_torch():150 materializes a new torch when mounted_torch is the sentinel, may light it, and forceMoves it to the drop location. Thus a doomed mapped mount can create/drop a new movable (and lighting dependencies) after exact deletion inventory is frozen.
- When mounted_torch is an actual child, its registered deletion listener and field must agree with deepest-first child cleanup.

This is a demonstrated late-spawn mechanism that needs focused RED confirmation in the existing helper/preview family. Do not label it the Mountainside rock failure without the first-predicate evidence.

### Required edits and focused proof

1. Refine the existing real-preview observer to retain the earliest failure stage and exact coordinate/type/owner/auxiliary edge. Include source predicate, helper field/back-reference, actual loc, contents/visited membership, guard phase and prepared index. Do not log arbitrary saved values or credentials. Avoid retaining unnecessary strong references in long-lived diagnostic state.
2. Cover the pre-prepare returns, not just unauthorized-qdel notifications. A small module-owned failure-reason helper at those existing returns is preferable to a generic global probe or a permission change. Remove temporary extra diagnostics after attribution or keep only concise actionable failure reasons.
3. For a prevalidated doomed wall torch, use module-owned disposal preparation after the destructive boundary: suppress only the lazy drop sentinel; for an actual child, prove it is an exact doomed child and retire the field/deletion listener in the correct order before child deletion. Ordinary gameplay Destroy must still drop its torch. Reversible prephysical escrow preparation must not silently remove/recreate an original persisted child.
4. Use the shared ownership/callback preparation from R4 for actual reflection/shared effects; do not patch each template or remove decorations from the DMM.
5. Preserve existing animated closet door_obj and checked legacy-loader fixes. Obtain their missing fresh GREEN rather than rewriting them.

Exact focused cases:

- /datum/unit_test/apartment_release_mapped_owned_helpers/closet
- /datum/unit_test/apartment_preview_refuses_failed_loader
- /datum/unit_test/apartment_legacy_room_refuses_failed_loader
- /datum/unit_test/apartment_release_preserves_mount_until_exact_delete, refined with sentinel/actual-child wall-torch and ordinary-gameplay control subscenarios
- All nine /datum/unit_test/apartment_real_preview_releases_exact_claim cases in Appendix A, especially /mountainside_apartment and /mountainside_dragonlair

Each real preview must render through photograph_interior(), release exactly the newly allocated claim, leave no added unresolved barrier/normalization owner/quarantine, and preserve an exterior collateral control. Track every new claim before assertions so failure teardown owns it. Do not accept a cached photo as proof of the load/clear path. Normal subsystem preview initialization must still run in final matrix execution.

## R3. Failed-load/raw-loc cleanup and full-context debug unload

### Production chain and fixture preconditions

district:356 load_block_instance() installs its LIVING_ONLY window before stamp mutation, checks it immediately after the yielding loader at 439, after capture at 460 and registration at 491, retires at 497, and only then publishes is_loaded at 502. These boundaries are necessary and already present.

district:276 cleanup_failed_district_block_load() acquires an EXCLUSIVE barrier at 291 before rollback of capture ownership. Lines 296-303 require exact sky/footprint, contained and guard-clearable roots, verified evacuation, contained roots again, seal, and ready footprint. Each clear is followed by exact sky/baseturfs/flags/blocks_air/physics/survivor checks. Lines 331-351 retire both barriers only on canonical success; otherwise retain and quarantine.

The raw-arrival probes in cleanup tests:687 and registration callbacks deliberately use raw loc to bypass movement bookkeeping. The post-yield case at 948 and post-registration case at 990 each allocate a safe turf and a human at 968-969/1009-1010, but never record that turf with remember_return_location() or give it to the evacuation planner. The presence of a locally named safe_turf does not make it a configured production destination. The fallback is bounded and rejects unsafe/duplicate locations.

The TESTING debug case at anti tests:3615 correctly uses a real 1x1 claim, actual authority/save state and area binding. It then places three minded humans (owner, wrong-slot, guest) on that one coordinate at 3632-3634 without distinct remembered safe destinations. The real planner reserves distinct safe destinations for all three. A previous focused pass therefore does not establish valid evacuation preconditions in a changed full-context map.

Classification: missing deterministic destination preconditions are verified fixture deficiencies, but they are not yet proof of the exact earlier runtime failure. Both cases must be rerun with explicit valid destinations and first-seam evidence. Raw loc may expose a real bookkeeping/cleanup defect; do not repair the raw write before the behavior under test.

### A separate pre-evacuation root-order issue

save:1249 cleanup_roots_are_guard_clearable() rejects a root containing living at 1256, before district:300 evacuation can rescue it. This is source-confirmed conservative refusal for legitimate loader roots that contain pre-existing living. It is not the direct explanation for a raw mob placed on the turf and absent from created_atoms.

Do not simply remove the no-living check. If the refined failed-load case proves a legitimate contained loader-root branch must clean successfully, split structural/ignored-root eligibility from the post-evacuation no-living check: establish exact root evidence and containment first, evacuate recursively under the active barrier, then require roots guard-clearable/no-living, contained and sealed before any qdel. Any late living inserted during Destroy must still cancel and retain the original root.

The existing /datum/unit_test/apartment_failed_cleanup_slot_retains_raw_nested_living intentionally injects under the active Destroy target at cleanup tests:533-544. Its expected outcome is retained quarantine, not successful rescue-and-repeat-Destroy. Preserve that negative expectation.

### Smallest ordered work

- Give every success-path fixture occupant a distinct, bounded, verified safe destination via SSapartments.remember_return_location(); assert it is outside the entire doomed union and passes the production safety validator before invoking the real operation.
- Keep the real backend, loader, registration, allocator, guards and shared transaction. Do not mock successful unload or turn an unauthorized request into a success fixture.
- Capture the earliest false seam and transaction failure_reason/escrow or load-window violation on the refined RED. A load-window case must distinguish evacuation failure from canonical cleanup or retirement failure.
- Move fixture cleanup ownership into the existing test family's Destroy()/tracked fixture teardown, so early TEST_ASSERT returns cannot strand a custom districts subsystem, template, instance, witnesses or retained guards. cleanup tests:824 raw-loc grid repair and 832 fixture disposal currently appear after assertions in the affected Run bodies; that is insufficient on a failed assertion.
- Repair raw-loc spatial-grid membership only in teardown, after all behavior/evidence assertions. Preserve the original living identity; no qdel for convenience.
- Change production only if the refined RED reaches a demonstrated production refusal. Keep false return plus retained evidence/quarantine for genuinely unavailable safe evacuation destinations.

Focused existing cases:

- apartment_debug_unload_authorization
- apartment_district_load_window_rejects_post_yield_raw_arrival
- apartment_district_load_window_rejects_post_registration_raw_arrival
- apartment_district_load_window_spans_yield_registration_and_retires
- apartment_district_load_window_guards_registration_marker_destroy
- apartment_failed_cleanup_district_blocks_destroy_arrival_and_retires
- apartment_failed_cleanup_slot_retains_raw_nested_living
- The two apartment_task8_load_integration cases in Appendix A

For GREEN, assert no living deletion; exact canonical sky/metadata; both barriers retired only on success; quarantined evidence retained on late injection; wrong-slot/guest/stale/repeat debug requests rejected. Separately run the existing apartment_debug_unload_normal_build case without TESTING: forged debug_unload must be unhandled. It replaces the TESTING-only variant for that build and does not enlarge the 289-case manifest.

## R4. Exact helper ownership and callback order

### Existing inventory: retain its narrow contract

clear:200 apartment_clear_owned_auxiliaries() is a finite constructor/field inventory, not a get_save_vars schema or arbitrary variable scan. Current edges include emissive blocker, detached unremovable shell circuits, USB circuits, golem snack, microwave cell, edible/inedible plant seed, closet door_obj, necropolis sight blocker, aquarium visual contents object, light middleman/interceptors, security-console screen/background and airlock filler.

clear:287 validates the exact helper location. Nullspace helpers require empty contents. The physical exceptions are individually proven: reciprocal airlock filler within the owned footprint, and exact necropolis blocker at its bounded configured offset. clear:314 rechecks live owner fields/edge order. An appearance, shared vis_contents membership, matching type, or nearby coordinate is not ownership.

clear:332 prevalidates the complete machine-parts set, then detaches exact machinery/stove child-exit bookkeeping before deepest-first part deletion. clear:363 prevalidates doomed mount supports across the footprint and retires only the exact base atom_mounted bookkeeping component. The mounted object itself is still deleted only under its own target token. These fixes remain necessary; do not replace them with unguarded clear_components() or qdel(owner).

auto:337 reuses the finite inventory for terminal cleanup but intentionally rejects physical auxiliaries. auto:360 freezes exact transient descendants/empty nullspace dependencies before the first terminal Destroy. Strong reference registries stay until verified resolution. A nullspace helper can be exclusively owned; nullspace alone does not prove it.

### Reflection: exact component ownership, cross-coordinate notification hazards

code/datums/components/reflection.dm:

- Initialize creates a connect_range component on the reflection component, watching the movable parent and surrounding entered/initialized/exited signals.
- reflection_holder and each lazily created reflected sprite are new(parent). Sprites are physical siblings under the reflecting owner; holder.vis_contents is the rendering link, not their loc.
- reflected_movables maps watched real movables to sprites, sometimes null for a not-yet-visible target.
- track_reflection() registers the watched target's QDELETING signal. nuke_reflection() removes its entry, qdels the sprite, then unregisters signals.
- on_movable_exited() may nuke a sprite; get_reflection_targets(), called on parent Moved, nukes all old reflections before rebuilding.
- copy_appearance_to_reflection() sends externally callback-capable reflection signals.
- Destroy() nukes every reflected entry and the holder.

This creates two independent hazards:

1. A neighboring coordinate's target deletes/moves first and its notification tries to qdel a sprite owned on another coordinate while the neighbor's exact token is active.
2. Escrow seizure/restoration Moved and range notifications can destroy/recreate transient sprites before terminal graph registration or during another escrow's active deletion.

An exclusive owner edge can authorize the sprite's own eventual deletion; it cannot authorize the neighbor's nested qdel. Per-turf deepest-first ordering alone cannot solve a cross-coordinate callback.

Existing apartment_terminal_cleanup_supports_reflection_component (anti tests:8050) creates a component and holder without a real instantiated watched neighbor/sprite. It does not exercise these edges. Refine it, do not treat that vacuous pass as reflection coverage.

Smallest shared fix shape:

- Add module-local procs on the exact reflection component to inspect its private fields and prevalidate the base component, parent, holder, reflected map and exact connect_range ownership. Avoid reaching into private vars via a broad generic vars scan.
- Capture all relevant observers across the complete destructive union before the first coordinate deletion; a later-coordinate owner must stop responding before an earlier watched target is destroyed.
- Retire only the known reflection/range/target-watch callbacks at the committed physical/terminal boundary. code/datums/components/connect_range.dm:52 set_tracked(null) detaches tracked/range bookkeeping without destroying a movable.
- Preserve a recorded reversible suspension across exact prephysical seizure/abort if those callbacks would otherwise mutate the frozen graph. Restore the exact callbacks when the original world graph is verified; do not recreate persisted objects or grant new qdel permission.
- Keep holder/sprite identities in the exact ordinary descendant or owner-validated helper inventory. Delete each under its own existing token, then let normal component teardown finish against already-deleted effects.
- Do not qdel the reflection component as an unvalidated preparation shortcut: its Destroy itself qdels those still-protected effects. Do not freeze only the current turf, ignore exterior watched targets, or globally mute reflection signals.

Use the existing terminal reflection case for real reflected neighbors, both cleanup orders, cross-escrow and exterior-neighbor controls, seizure and abort. Refine an existing physical helper/mount case for cross-coordinate clear. Wrong-parent/holder/map substitutions, late sprites, living-bearing helpers and sibling deletion must still fail.

### Particles: do not confuse two ownership models

code/game/objects/effects/particle_holder.dm is the exclusive form: Initialize captures parent = loc, then loc = null, registers parent QDELETING -> parent_deleted() -> qdel(src). That constructor/back-reference is a possible exact auxiliary edge. Mere presence in vis_contents is insufficient.

code/game/objects/effects/shared_particle_holder.dm is different:

- GLOB.shared_particles[key] = list(list(holders), user_count).
- add_shared_particles():41 creates up to the bounded pool size and then shares holders across users; holders have no exclusive parent.
- remove_shared_particles():72 removes one subscriber's vis membership, decrements the count, and by default QDEL_LISTs all holders only when the pool becomes empty.
- burning Initialize/Destroy at code/datums/components/burning.dm:34/42-48 and acid at code/datums/components/acid.dm:75/88-90 use this shared API and a stored particle_type-derived key.

Deleting the last burning/acid owner can therefore qdel several shared nullspace holders under the object's active exact token. Adding those holders to apartment_clear_owned_auxiliaries(owner) would be an invalid ownership claim, and can delete another surviving user's pool.

Required bounded design, only for demonstrated existing producers:

1. Separately prevalidate the exact component/parent/key, registry-entry identity, holder list and subscriber membership, plus coherent positive count. Do not infer an exclusive edge from count == 1 or from the visually selected holder.
2. Detach only each doomed subscriber using the existing remove_shared_particles(key, FALSE) behavior, and retire its particle_type bookkeeping so its later component Destroy cannot decrement twice. Preserve all unrelated subscribers and every nonempty pool.
3. If the exact registry is now coherently zero-user, cleanup is owned by that frozen pool record, not by the last object. Capture the exact pool holders as a separate registry-owned target set; verify unchanged key/entry/list/count before each independently guarded deletion. Reuse the existing exact pre/post-qdel token mechanics and living/reentrancy checks; do not authorize nested QDEL_LIST or a generic nullspace exemption.
4. Retain the exact zero-user pool record and unresolved deletion evidence on failure; remove the registry entry only after all its own targets finish and the record still matches. A mismatched or corrupted count/registry is a fail-closed condition, not permission to scan/delete arbitrary effects.
5. Do not delete zero-user pools outside the guard merely to avoid its global active-target embargo. Keep the same sibling/cross-escrow/late-living protections.
6. In reversible prephysical phases, do not irreversibly remove subscriptions just to suppress callbacks; defer to committed cleanup or retain an exact reversible receipt.

If this requires a new module-local record, keep it specific to the existing shared-particle registry contract and integrate it with the existing clear/terminal owner phases. Do not build a generic arbitrary-helper ownership framework or modify the shared TG API to exempt apartments.

Refine existing apartment_release_mapped_owned_helpers and apartment_release_auxiliary_cannot_delete_sibling subscenarios with actual burning/acid constructors: another surviving user, multiple holders, last-user cleanup, identity/count substitution and hostile sibling qdel. Refine an existing terminal helper case for the same lifecycle. No new concrete manifest type. A fixture which directly fabricates pool counts instead of creating subscribers cannot prove normal shared ownership.

## R5. Canonical-baseline fixture corrections

### Exact mismatch

anti tests:1590 /datum/apartment_save_state/apartment_unload_io_test supplies synthetic capture_snapshot() behavior at 1605, with empty objects/turfs/environment and controlled fake fingerprints. This intentionally isolates content/authority I/O fault semantics.

seed_unload_io_state() at 2533 defaults to that type and authenticates an empty record at 2586, then binds authority. make_bounded_unload_container() at 2598, however, makes a real governed 1x1 floor/template/layout. A real canonical floor is not represented by an empty turf array.

auto:2469 transaction.prepare() checkpoints then installs the escrow. auto:391 configure(), including line 424, calls save:643 verify_retained_snapshot_for_escrow() and validates exact geometry, identities, authority and canonical recapture. Failure here correctly occurs before physical preflight.

Observed invalid fixtures:

- apartment_unload_transaction_order, anti tests:3334.
- apartment_unload_transaction_preflight_failure, 3363.
- apartment_unload_transaction_post_physical_failures, 3390.

Each uses default synthetic state on real bounds, so an assertion about a later ordering/failure seam is not testing that seam.

Additional source-forward mismatches in existing success branches:

- apartment_legacy_idle_unload_failure, 3309: retry is expected to reach real unload.
- apartment_district_unload_all_or_abort, 3576: both bounded slots use fake state at 3585/3591; the success retry at 3607 expects two prepared escrows.
- apartment_sale_loaded_and_unloaded_routes, 6967: loaded real-reservation branch at 7000-7004 expects shared physical unload using fake state.
- apartment_district_slot_unload_reentry, 7024: real slot at 7029, fake state at 7033, prepare/finalize expected at 7043/7046.

These are source-predicted invalid success fixtures, not additional claimed observed runtime failures.

### Smallest test-only fix

Opt physical-success/rollback fixtures into the existing real /datum/apartment_save_state parameter. Use make_live_escrow_slot() at 2631 where appropriate; add the actual graph first, capture/checkpoint it, then begin the measured operation. Change typed locals to the real/base type.

For a clean-zero-write test, establish one genuine canonical authenticated baseline before resetting write counters. anti tests:3843-3861 already demonstrate the correct real-state checkpoint/reset/execute(TRUE) pattern. For dirty-write assertions, mutate real admitted state and mark it dirty; do not change a fake fingerprint and pretend real canonical state changed.

For mixed failure/success cases, use a real snapshot with the existing fault-injecting content store where the physical branch must eventually succeed, or split setup subscenarios within the same case. Keep all staging/main/read-back and authority backup/main/read-back failures and typed phase assertions. Do not change the fake state globally: early I/O-only, authority-replacement/recovery, and unloaded-sale fixtures intentionally do not require a live physical shell.

Require that each injected failure reaches its intended seam; assert no later phase and exact earlier state preservation. Never loosen snapshot authentication, manufacture an empty canonical turf record, or add a test-only production bypass.

GREEN reruns the seven named cases plus apartment_unload_transaction_failures and existing canonical/authenticated-content/checkpoint cases, all unchanged in count.

## R6. Lifecycle, allocator, escrow resolution and completion stalls

### Proactive production call-chain checks

No new production defect is established merely because these cases were unreached. Preserve and verify the existing contracts:

| Boundary | Current exact source chain and invariant |
|---|---|
| Secure allocation | secure:1810 reserve_secure() validates the candidate and registration, freezes the plan, revalidates after guard creation/allocator-lock wait, publishes the complete exact union without yielding, then physically applies. secure:1687 apply_secure_reservation_plan() verifies initial/earlier coordinates, complete area indices, cordon and final canonical physics. A failure restores/withholds exact original claim evidence. |
| Guarded release | secure:11 and pool:595/779 retain metadata through clear/callback/final validation and exact retirement. Direct qdel and supplied fake guards cannot replace the server's authority. |
| Ordinary async pool | pool:10 worker binds packet.active_turf and active_reservation_pool_packet, then at 48-53 revalidates packet/controller/active turf/pending head/queue head after possibly yielding normalization. Only then consumes pending. Exact completed head removal is Cut(1,2), not Cut(1,1). |
| Pool packet ownership | pool:330 preparation withholds exact frozen identities and stages canonical area state; pool:449 finalization reacquires authoritative lists and rechecks ownership, every staged coordinate, contents, indices, duplicate publication and missing registry membership before setting UNUSED. |
| Cancellation/recovery | pool:563 abort acts only on exact registry-owned identities and finishes awaiters FALSE; pool:841 recovery rebinds coherent packets and aborts active/yielded or incoherent ones. Missing/malformed state disables/withholds rather than publishing possible in-flight coordinates. |
| District transaction union | district:1138 coordinator captures membership, prepares all checkpoints and physical plans, binds all escrow modes, evacuates the union at 1290, seizes every slot at 1337, completes reversible prep at 1364, starts physical work only afterward, clears at 1440, detaches at 1468, then metadata at 1491/1515. One later seizure cannot leave an earlier escrow stranded. |
| Escrow postphysical failure | auto:1495 containment uses exact retained original/transient identity registries, evacuates living, and never repeats Destroy on a recovery-only target. Failed reconstruction or uncertain identity retains private evidence and quarantine. |
| Terminal resolution | auto:1586 preparation, 1599 exact-original cleanup, 1620 final verification, then living-window retirement, terminal/active registry release and snapshot/holder disposal. Do not clear strong refs or mark resolved merely because metadata finalized. |
| Finalized abort/disposal | sub:387 abort skips finalized transactions and sub:425 disposal does not reenter their finalization; existing finalized-abort and retained-finalized wrapper cases require fresh whole-context coverage. |
| Reload/scheduling | district:1924 wait/reload breaks on quarantine and verifies every required block before loaded publication; 1992 schedule refuses busy/quarantined work; 2026 fire checks all z_values. |
| Claim/top-up lifecycle | district:2405 claim captures token/identity graph, validates after yielding top-up, and publishes only an exact live tuple; 2565 top-up rechecks its token and shared unload result. This audit does not add Task 9 journal/replay work. |

Revalidate all these source invariants while integrating R1/R4. Do not weaken a guard because a callback now needs proper owner-local preparation. Preserve one cleanup tail and retained evidence for failures at every stage.

### Why the runtime matrix can stall

code/modules/unit_tests/unit_test.dm:92 performs ordinary QDEL_LIST(allocated) and subsequent per-test turf cleanup. code/controllers/subsystem/garbage.dm:185 and 199-215 enters reference tracking/find_references when expected refcounts do not match, including GC_FAILURE_HARD_LOOKUP. Both must remain enabled.

A failed preview or early TEST_ASSERT can leave a test-owned reservation/barrier/witness/subsystem with strong references. A successfully qdeleted identity intentionally retained by an unresolved production guard can also be expensive to search. These are different causes:

- Fix test-owned lifetime leaks by always disposing exact fixture owners and observers after evidence collection.
- Resolve production guards only when their actual transaction succeeds or verified recovery finishes.
- Never drop retained_delete_targets, clear exact original registries, replace them with weakrefs, skip fixture Destroy, increase ignored refcounts, disable REFERENCE_TRACKING/GC hard lookup, or blanket whitelist decorative/reflection/particle types to make the run finish.

Before stopping a stalled process, preserve last completed case, active case, raw runtime, exact target/ref source, elapsed time and process-tree attribution. A decorative target in a reference search is a lead, not proof that decorative Destroy caused an earlier refusal. If no runtime trace survives, record the attribution as unknown.

The existing test disposal helpers may disarm their own malicious probes and clean only their exact retained fixtures after assertions. Do not broaden their special hard-delete recovery allowances or make those test escape hatches reachable by production.

### Frozen complete-matrix strategy

1. Record the current branch, dirty/deleted paths, exact 289 paths, exclusions, tool versions, build flags and process label. The manifest in Appendix A is the acceptance contract.
2. Batch fixture refinements and RED instrumentation before production edits. Reproduce each confirmed residual on the correct seam, then implement the smallest owner-local changes together in the order below.
3. Run focused GREEN for those existing cases plus their negative controls. Obtain the missing closet and legacy-loader GREEN. Run actual preview loading, not only cached images.
4. Compile and run the complete frozen TESTING selection with ordinary initialization, preview bootstrap, actual scheduler/allocator, test teardown and reference tracking intact. Use the supported minimal map identifier `FORCE_MAP "runtimestation_minimal"`, not a .json-suffixed identifier that previously fell back to another map.
5. Use a temporary uniquely named DME including tgstation.dme and only exact concrete TEST_FOCUS paths; preserve UNIT_TESTS/TESTING/REFERENCE_TRACKING/CIBUILDING semantics from the established harness. Never focus apartment_lifecycle or another abstract parent: inherited focus can select Task 9 descendants.
6. Assert selection/result set equality, not just numerical counts. Every selected case must emit a terminal result once, no unknown paths, no duplicates, no Task 9 types; separately account for infrastructure/runtime/teardown failures and process exit.
7. If the whole run is bounded by a newly attributed stall, fix the specific fixture/production owner first. Disjoint exact-manifest shards may be used to reach all 217 previously unreached cases while keeping ordinary cleanup/reference tracking unchanged. Record each shard's selected/results/unreached paths and prove union = 289 with no intersection. Do not call accumulated prefixes a successful full-context run.
8. After shard completion, rerun the full selection as the final order/context regression, especially the debug and preview bootstrap paths. If a single complete run still cannot finish, report exactly that limitation even if disjoint shards cover every case. Do not mark Task 8 complete on a partial prefix or hide an unresolved stall behind sharding.
9. Run the normal-build forged debug case separately. Compile-only evidence cannot establish that the backend action is absent at runtime; live-client button visibility remains explicitly Task 9 evidence and is not requested here.
10. Run required repository commands individually from this worktree: `BUILD.cmd test`, `BUILD.cmd lint`, `BUILD.cmd dm`, `BUILD.cmd dm -DTESTING`. Record exit status/results and distinguish frontend/repository checks from the frozen BYOND runtime matrix.
11. Run `python -B -m unittest discover -s tools/ci/tests -p test_check_raw_del.py` and the complete `python -B tools/ci/check_raw_del.py`. The 107 unit cases are not a substitute for the macro-aware whole-source result.

The raw-delete checker builds macro contexts by source group (tools/ci/check_raw_del.py audit/source-group flow around 2174 and main at 2227). Its previous 274-second active stop proves only incompletion. Do not use --allow-partial-inventory for acceptance, drop include contexts, bypass budgets or narrow the source root. Attribute any repeated hot path before considering a bounded checker-performance repair; do not turn this task into an unrelated parser rewrite.

## Ordered batched implementation work

All work below is still TODO. Execution belongs to the orchestration's implementation/verification workers; Astra reviews the resulting diff against this brief. No commits or Task 9 edits are implied.

### 1. Establish valid fixtures and diagnostic ownership

Files: anti tests, cleanup tests, pool tests; optionally concise module failure reasons at the already identified clear/normalize predicates.

- [ ] Preserve Appendix A path/count equality.
- [ ] Repair real-state success fixtures from R5; establish genuine canonical baselines and reset counters only after baseline creation.
- [ ] Give R3 success occupants distinct verified remembered destinations without repairing raw-loc attack state early.
- [ ] Make affected fixtures unconditionally own teardown; record earliest failure reasons in existing cases.
- [ ] Refine reflection/shared/wall-torch subscenarios within current concrete cases.
- [ ] Run grouped RED. Record which alleged failures vanish as fixture defects and which fail at a production seam.

### 2. Close exact evacuation-abort authority

Files: secure, cap, auto; module-local definitions only if needed.

- [ ] Implement the one-operation batch capability from R1 for ordinary and leased roots.
- [ ] Cover every destination pre/post listener and overlapping union; consume staged authorization without reusable reentrant authority.
- [ ] Restore exact graph/canonical state before lease release; preserve quarantine on unverifiable abort.
- [ ] GREEN nested rollback/recursive evacuation/batch controls; no new TG movement API.

### 3. Prepare proven dependency callbacks and exact helper disposal

Files: clear, cap, auto; module-local procs on the existing concrete owner/component types.

- [ ] Integrate full-union reflection callback preparation and exact reversible seizure suspension where required.
- [ ] Integrate committed wall-torch sentinel/real-child preparation demonstrated by RED.
- [ ] Treat exclusive particle holders and shared pool records separately; no multi-owner particles in auxiliary_owners.
- [ ] Independently token-delete every exact helper/pool target; preserve active sibling embargo and post-Destroy living checks.
- [ ] GREEN real reflection neighbors/orderings, shared external/last-user controls, existing mapped auxiliaries/closet/stove/mount, and all nine previews.

Do not add a generic framework when a module-owned proc for an existing constructor/registry edge suffices. If the first Mountainside refusal is instead an exact area/overlap/inventory predicate, fix that demonstrated predicate, not a speculative decorative destructor.

### 4. Finish failed-load/debug and lifecycle integration

Files: district/save/sub/auto only if refined RED demonstrates a remaining production seam; tests otherwise.

- [ ] Separate pre-evacuation structural root eligibility from post-evacuation no-living validation only when the contained-loader-root requirement is proved by a real fixture.
- [ ] Preserve late-Destroy raw-living retention and all exact load-window retirement/post-yield checks.
- [ ] GREEN full-context debug, both raw-arrival cleanup cases, normal forged action and existing finalized-retained transaction cases.
- [ ] Verify release/allocator/packet/district union callers still see exact boolean outcomes and do not clear quarantine/loadedness on failure.
- [ ] Do not rewrite already-verified owner-exit checkpoint behavior or enter Task 9.

### 5. Complete matrix, static verification, and cleanup

- [ ] Execute the complete strategy above; fix exact attributed stalls, preserving normal reference tracking and teardown.
- [ ] Record every one of the 289 terminal outcomes and process/teardown status; normal debug separately.
- [ ] Run repository checks and full raw-delete audit; report any incomplete check as incomplete.
- [ ] Astra reviews only the residual implementation diff and touched core hooks for necessity/security.
- [ ] Remove only task-created transient artifacts after scope/tracked/reparse validation. Leave source changes and durable reports uncommitted.

## Core TG necessity audit for this residual solution

The smallest expected residual patch is module/test-owned. No new generic TG permission hook is justified.

| Existing touched core surface | Why retain it for these residuals; limit |
|---|---|
| atoms_movable.dm and movement signal definitions | Existing cancellable source pre-unconditional hook plus both destination checks cover forceMove/doMove paths. R1 should compose module-owned authority here, not add flags or skip destinations. |
| garbage.dm exact pre/post-Destroy callbacks | Preauthorization alone cannot detect newly nested living, reentrant sibling qdel or expired Destroy. Post-Destroy and exact hard-delete completion remain needed for individual helper/pool tokens. Do not exempt shared particle qdel. |
| change_turf.dm and forwarding overrides | Apartment policy admission plus opt-in callback completion/forwarding let the module normalize before callbacks and revalidate afterward. Ordinary ChangeTurf callbacks must remain async. No rock-specific TG change follows from a name-only rock subtype. |
| mapping.dm / space_management/space_reservation.dm | Central workers dispatch to module-owned packet/release completion and secure registry ownership. R6 depends on exact await/result/queue semantics; the module owns the security policy. |
| _component.dm | Previously removed obsolete positional qdel arguments must remain compatible with the current callback signature; no new apartment ownership policy belongs here. |

This is a necessity check where the proposed residual solution touches existing core behavior, not a claim that every historical feature edit was freshly minimized. Preserve unrelated core/user changes. Any additional core change requires a concrete call-chain reason, paired APHELION edit markers, and normal-path controls; do not opportunistically revert core changes.

## Security invariants and refusal rules

- One broad per-instance persistence opt-out/admission/save/restore policy; no per-item schema and no arbitrary helper admission through saved vars.
- Exact immutable shell provenance/coordinates, approved finish allowlist, ordinary furnishings never reclassified as architecture.
- Authenticated canonical record, exact database/authority/load generation and immutable unload mode remain required.
- Complete physical preflight and recursive evacuation precede destructive mutation; saved roots remain reachable until living is evacuated.
- Each root has its own escrow cell; complete original/descendant identities and parent order remain authenticated. Source lease authority is not destination arrival authority.
- Every authorized movement/deletion is one exact synchronous operation; no token reuse, sibling/cross-escrow qdel, generic nullspace permission, or phase-wide admission.
- No living deletion, including living inserted by raw loc or callbacks under already-qdeleted ancestry. An uncertain identity or partial Destroy is recovery evidence, not permission to repeat Destroy.
- Whole-union callback dependencies are prepared before the first destructive coordinate; later coordinate protection remains active.
- Metadata follows complete physical success and protection handoff. Failures retain exact evidence/claims/quarantine; no stale loadedness or requeued quarantined district.
- Shared resources remain registry-owned; a last user is not their exclusive owner. Outside users and unrelated registry entries are preserved.
- Ordinary cleanup, reference tracking, initialization and normal gameplay controls remain enabled. Test fixture recovery is never production permission.

## Cleanup and handoff requirements

Before every heavyweight execution, snapshot this worktree's tracked/deleted state and establish unique task paths/process labels. Check immediately after and after a settled interval. If tracked deletion occurs, stop and report; do not restore or discard it automatically.

Launch background helpers Hidden when supported. Stop only an exact revalidated task PID/process tree after checking absolute binary, cwd, label, parent and children. ERROR_DDE_FAIL/launcher failure is infrastructure evidence, not apartment behavior.

Do not place worktrees/probes under server-managed tmp. Use task-specific paths in this worktree and preserve pre-existing ignored/user data. Before deleting task artifacts, resolve absolute paths, reject reparse traversal, verify containment and that no tracked/pre-existing user file is included. Never recursively delete the workspace/worktree root, parent data/tmp, or a computed broad directory.

Remove task-created temporary DME/DMB/RSC, focus wrappers, compiler/runtime/checker logs, generated caches and diagnostics only after preserving the necessary result evidence and validating exact ownership. Report what was removed; generated transient artifacts need not be recoverable, source/user data must remain. Durable audit/orchestration/recovery reports and all implementation edits stay uncommitted.

Fixture cleanup must remove only its own observers, return-key registrations, malicious probes, custom subsystems/templates, claims, packet identities and test-created data paths. Save failure evidence before dropping test-local diagnostic references. Retained production recovery evidence cannot be discarded merely to improve GC.

## Blockers and acceptance boundary

There is no blocker to implementing the source-confirmed R1 repair and R5 fixture corrections, or to refining the frozen R2/R3/R4 fixtures. This audit itself is complete.

Runtime attribution still required before claiming all residual causes fixed:

- Earliest Mountainside/Dragon's Lair refusal, including whether the mapped wall-torch hazard is actually reached.
- Refined deterministic-destination debug/raw-loc outcomes and any remaining production cleanup seam.
- Real reflection/cross-coordinate/shared last-user behavior under exact tokens.
- Full 289-case completion and clean teardown; normal-build forged backend action.
- Whole-source macro-aware raw-delete audit completion.

No heavyweight verification was run in this audit wave. Static call-chain conclusions above do not substitute for those gates. Task 8 must remain unchecked/incomplete until the implementation, focused GREEN, complete matrix, normal guard and required repository/static verification are actually evidenced. Task 9 journaling, migration, new construction/envelope work and live-client proof remain out of scope.

## Appendix A. Frozen concrete TESTING manifest

This is the fresh source-derived selection, not a proposed expansion. Paths are grouped by source file. Declaration counts are 132 + 23 + 8 + 23 + 7 + 2 + 29 + 48 + 4 + 5 + 8 = 289. Keep exact path-set equality after fixture refinements.

### code/modules/unit_tests/~nova/apartment_anti_grief.dm (132)

~~~text
/datum/unit_test/apartment_json_database_scheduler
/datum/unit_test/apartment_json_database_destroy_flush
/datum/unit_test/apartment_json_database_load_policy
/datum/unit_test/apartment_json_database_backup_policy
/datum/unit_test/apartment_json_database_write_failures
/datum/unit_test/apartment_json_database_backup_damage
/datum/unit_test/apartment_json_database_restore_and_delete_failures
/datum/unit_test/apartment_json_database_async_failures
/datum/unit_test/apartment_json_database_transaction_cancels_timer
/datum/unit_test/apartment_content_owner_binding_and_tamper
/datum/unit_test/apartment_content_two_generation_recovery
/datum/unit_test/apartment_authority_schema_validation
/datum/unit_test/apartment_content_crash_before_authority_update
/datum/unit_test/apartment_content_uncommitted_main_rejected
/datum/unit_test/apartment_retained_snapshot_owner_binding
/datum/unit_test/apartment_layout_security
/datum/unit_test/apartment_layout_recapture_preserves_resistance
/datum/unit_test/apartment_restore_transaction
/datum/unit_test/apartment_shell_object_security
/datum/unit_test/apartment_shell_family_classification
/datum/unit_test/apartment_shell_capture_transaction
/datum/unit_test/apartment_shell_capture_window
/datum/unit_test/apartment_persistence_exactness
/datum/unit_test/apartment_persistence_saved_state_contract
/datum/unit_test/apartment_symmetric_live_admission
/datum/unit_test/apartment_persistence_shared_budget
/datum/unit_test/apartment_persistence_template_turf_coverage
/datum/unit_test/apartment_autosave_scheduler
/datum/unit_test/apartment_autosave_stale_callbacks
/datum/unit_test/apartment_autosave_revision_completion
/datum/unit_test/apartment_autosave_fingerprint_and_flush
/datum/unit_test/apartment_autosave_dirty_filters
/datum/unit_test/apartment_autosave_finish_boundary
/datum/unit_test/apartment_autosave_environment_boundary
/datum/unit_test/apartment_owner_identity
/datum/unit_test/apartment_owner_exit_checkpoint
/datum/unit_test/apartment_owner_exit_allocated_reservation
/datum/unit_test/apartment_owner_exit_nested_container
/datum/unit_test/apartment_recursive_verified_evacuation
/datum/unit_test/apartment_legacy_unload_physical_replacement
/datum/unit_test/apartment_legacy_partial_replacement_recaptures_shell
/datum/unit_test/apartment_vacant_replacement_failure_quarantine
/datum/unit_test/apartment_vacant_replacement_retires_old_shell
/datum/unit_test/apartment_legacy_idle_unload_failure
/datum/unit_test/apartment_unload_transaction_order
/datum/unit_test/apartment_unload_transaction_preflight_failure
/datum/unit_test/apartment_unload_transaction_post_physical_failures
/datum/unit_test/apartment_unload_transaction_failures
/datum/unit_test/apartment_unload_mutation_gates
/datum/unit_test/apartment_district_unload_all_or_abort
/datum/unit_test/apartment_debug_unload_authorization
/datum/unit_test/apartment_unload_authority_validation
/datum/unit_test/apartment_shutdown_authority_policy
/datum/unit_test/apartment_authority_district_write_gates
/datum/unit_test/apartment_district_duplicate_claim
/datum/unit_test/apartment_public_ownership_transition_gates
/datum/unit_test/apartment_claim_admission_gates
/datum/unit_test/apartment_claim_top_up_failure_rolls_back_provisional_owner
/datum/unit_test/apartment_claim_top_up_capability_allows_exact_transition
/datum/unit_test/apartment_claim_top_up_capability_rejects_token_swap
/datum/unit_test/apartment_claim_topup_yield_serializes_ownership
/datum/unit_test/apartment_claim_topup_failure_restores_real_spawn_state
/datum/unit_test/apartment_district_failed_load_cleanup_contract
/datum/unit_test/apartment_claim_private_rollback_is_cas_guarded
/datum/unit_test/apartment_purchase_uses_captured_payment_and_owner_identity
/datum/unit_test/apartment_protected_load_phase_cleanup_ownership
/datum/unit_test/apartment_district_registration_consumes_immediate_markers
/datum/unit_test/apartment_district_first_owner_load_establishes_footprint
/datum/unit_test/apartment_legacy_load_authority_race
/datum/unit_test/apartment_cached_slot_reentry_revalidates_authority
/datum/unit_test/apartment_cached_legacy_reentry_revalidates_authority
/datum/unit_test/apartment_load_authority_token_compares_full_document
/datum/unit_test/apartment_district_wait_revalidates_initial_authority
/datum/unit_test/apartment_shell_capture_rejects_unrelated_yield_spawn
/datum/unit_test/apartment_checkpoint_rejects_authority_replacement
/datum/unit_test/apartment_checkpoint_rebinds_committed_authority
/datum/unit_test/apartment_checkpoint_rejects_unverifiable_commit_result
/datum/unit_test/apartment_district_boot_pin_failure_state
/datum/unit_test/apartment_district_boot_pin_batches_excess_blocks
/datum/unit_test/apartment_block_unload_rejects_active_transition
/datum/unit_test/apartment_district_reload_failure_stays_gated
/datum/unit_test/apartment_district_preload_propagates_unload_failure
/datum/unit_test/apartment_sale_loaded_and_unloaded_routes
/datum/unit_test/apartment_district_slot_unload_reentry
/datum/unit_test/apartment_district_unload_route_failure
/datum/unit_test/apartment_snapshot_manifest_completeness
/datum/unit_test/apartment_escrow_lease_rejects_unauthorized_movement
/datum/unit_test/apartment_escrow_isolates_stack_roots_and_balloon
/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary
/datum/unit_test/apartment_escrow_prephysical_divergence_reconstructs_authenticated_state
/datum/unit_test/apartment_escrow_rejects_post_checkpoint_authority_drift
/datum/unit_test/apartment_escrow_postphysical_direct_loc_escape_is_contained
/datum/unit_test/apartment_escrow_staged_cleanup_deletes_exact_originals
/datum/unit_test/apartment_district_later_escrow_seizure_restores_batch
/datum/unit_test/apartment_district_checkpoint_slot_membership_mutation
/datum/unit_test/apartment_unload_blocks_living_arrival_before_loc_change
/datum/unit_test/apartment_escrow_lease_blocks_living_container_arrival
/datum/unit_test/apartment_physical_clear_refuses_living_occupants
/datum/unit_test/apartment_district_physical_unload_bounds_barrier_validation
/datum/unit_test/apartment_district_physical_unload_stops_for_reentrant_living
/datum/unit_test/apartment_terminal_cleanup_never_qdels_late_living
/datum/unit_test/apartment_terminal_cleanup_pre_token_beats_earlier_listener
/datum/unit_test/apartment_terminal_cleanup_blocks_external_living_qdel
/datum/unit_test/apartment_terminal_cleanup_finds_living_in_qdeleted_child
/datum/unit_test/apartment_terminal_finalize_rechecks_qdeleted_identities
/datum/unit_test/apartment_terminal_cleanup_deletes_registered_transients
/datum/unit_test/apartment_terminal_cleanup_supports_reflection_component
/datum/unit_test/apartment_terminal_cleanup_harddel_identity_is_cas_owned
/datum/unit_test/apartment_terminal_cleanup_harddel_evidence_survives_later_failure
/datum/unit_test/apartment_terminal_cleanup_rejects_unproven_null_identity
/datum/unit_test/apartment_single_slot_wrapper_disposes_finalized_retained_transaction
/datum/unit_test/apartment_terminal_cleanup_blocks_sibling_qdel
/datum/unit_test/apartment_terminal_cleanup_blocks_cross_escrow_qdel
/datum/unit_test/apartment_terminal_cleanup_blocks_late_staged_descendant
/datum/unit_test/apartment_terminal_cleanup_blocks_recursive_self_qdel
/datum/unit_test/apartment_terminal_cleanup_blocks_target_signal_qdels
/datum/unit_test/apartment_terminal_cleanup_blocks_forced_unrelated_qdel
/datum/unit_test/apartment_terminal_cleanup_expires_sleeping_destroy
/datum/unit_test/apartment_terminal_cleanup_rejects_stale_auth_token
/datum/unit_test/apartment_terminal_cleanup_cancels_harddel_with_living
/datum/unit_test/apartment_unload_guard_release_is_cas_owned
/datum/unit_test/apartment_secure_condo_rejects_caller_guard
/datum/unit_test/apartment_secure_district_rejects_caller_guard
/datum/unit_test/apartment_release_signal_living_residue_is_withheld
/datum/unit_test/apartment_release_signal_nonliving_residue_is_withheld
/datum/unit_test/apartment_allocation_revalidates_earlier_coordinates
/datum/unit_test/apartment_allocation_disposal_callback_cancels_success
/datum/unit_test/apartment_release_registry_removal_is_withheld
/datum/unit_test/apartment_allocation_metadata_mutation_is_withheld
/datum/unit_test/apartment_ignored_nested_identity_substitution_is_rejected
/datum/unit_test/apartment_release_false_retirement_is_withheld
/datum/unit_test/apartment_release_disposal_registry_mutation_is_withheld
~~~

### code/modules/unit_tests/~nova/apartment_task8_cleanup.dm (23)

~~~text
/datum/unit_test/apartment_nested_invalid_graph_is_rejected_before_mutation
/datum/unit_test/apartment_failed_purchase_refund_preserves_debt
/datum/unit_test/apartment_terminal_cleanup_owns_nullspace_light
/datum/unit_test/apartment_legacy_metadata_preserves_terminal_identity
/datum/unit_test/apartment_terminal_cleanup_owns_machine_components
/datum/unit_test/apartment_escrow_mounted_machine_survives_seize_and_abort
/datum/unit_test/apartment_finalized_abort_is_idempotent
/datum/unit_test/apartment_district_routine_checkpoint_failure_never_unloads
/datum/unit_test/apartment_clear_only_refuses_living_without_mutation
/datum/unit_test/apartment_failed_cleanup_capture_carries_observed_roots
/datum/unit_test/apartment_failed_cleanup_legacy_has_guard_before_mailbox_qdel
/datum/unit_test/apartment_failed_cleanup_legacy_rejects_escaped_root
/datum/unit_test/apartment_failed_cleanup_slot_preserves_architecture_and_retires
/datum/unit_test/apartment_failed_cleanup_slot_retains_raw_nested_living
/datum/unit_test/apartment_failed_cleanup_district_blocks_destroy_arrival_and_retires
/datum/unit_test/apartment_failed_cleanup_district_rejects_escaped_root
/datum/unit_test/apartment_escrow_load_window_phase_membership
/datum/unit_test/apartment_load_window_retirement_returns_boolean
/datum/unit_test/apartment_released_reservation_has_no_footprint
/datum/unit_test/apartment_district_load_window_spans_yield_registration_and_retires
/datum/unit_test/apartment_district_load_window_rejects_post_yield_raw_arrival
/datum/unit_test/apartment_district_load_window_rejects_post_registration_raw_arrival
/datum/unit_test/apartment_district_load_window_guards_registration_marker_destroy
~~~

### code/modules/unit_tests/~nova/apartment_task8_exact_delete.dm (8)

~~~text
/datum/unit_test/apartment_load_window_exact_delete_retains_until_retirement
/datum/unit_test/apartment_load_window_exact_delete_cancels_raw_living_injection
/datum/unit_test/apartment_load_window_exact_delete_rejects_abnormal_hints
/datum/unit_test/apartment_load_window_exact_delete_rejects_target_substitution
/datum/unit_test/apartment_load_window_exact_delete_rejects_retained_identity_swap
/datum/unit_test/apartment_load_window_exact_delete_rejects_nonmovable_retention_corruption
/datum/unit_test/apartment_load_window_exact_delete_blocks_nested_sibling_qdel
/datum/unit_test/apartment_load_window_exact_delete_harddel_clears_retention
~~~

### code/modules/unit_tests/~nova/apartment_task8_identity.dm (23)

~~~text
/datum/unit_test/apartment_task8_identity_base
/datum/unit_test/apartment_mob_identity_uses_mind_fallback_and_bounds_name
/datum/unit_test/apartment_entry_rejects_slot_mind_and_client_drift
/datum/unit_test/apartment_relocation_rejects_slot_mind_and_client_drift
/datum/unit_test/apartment_owner_actions_use_captured_mind_identity
/datum/unit_test/apartment_sale_revalidates_identity_after_checkpoint
/datum/unit_test/apartment_district_sale_transition_is_exclusive_and_reversible
/datum/unit_test/apartment_district_sale_transition_commits_exact_publication
/datum/unit_test/apartment_sale_transaction_outcomes
/datum/unit_test/apartment_specific_purchase_revalidates_after_yield
/datum/unit_test/apartment_specific_purchase_revalidates_payment_container_chain
/datum/unit_test/apartment_specific_purchase_revalidates_quote_after_yield
/datum/unit_test/apartment_specific_purchase_rejects_initial_unpurchasable_template
/datum/unit_test/apartment_specific_purchase_revalidates_controller_and_target_after_yield
/datum/unit_test/apartment_specific_purchase_uses_captured_district_controller
/datum/unit_test/apartment_specific_purchase_uses_mind_key_fallback
/datum/unit_test/apartment_specific_purchase_uses_registry_key_not_template_name
/datum/unit_test/apartment_specific_purchase_keeps_captured_owner_display_name
/datum/unit_test/apartment_specific_purchase_persists_captured_registry_key
/datum/unit_test/apartment_specific_purchase_persists_bounded_owner_display_name
/datum/unit_test/apartment_claim_publication_rejects_deleted_and_foreign_graph
/datum/unit_test/apartment_claimed_slot_authority_rejects_qdeleted_capabilities
/datum/unit_test/apartment_claim_completion_quarantines_failed_token_release
~~~

### code/modules/unit_tests/~nova/apartment_task8_load_barrier.dm (7)

~~~text
/datum/unit_test/apartment_load_window_mode_is_immutable
/datum/unit_test/apartment_load_window_allows_nonliving_qdel_after_yield
/datum/unit_test/apartment_load_window_blocks_direct_and_recursive_living_arrivals
/datum/unit_test/apartment_load_window_ejects_initialized_direct_and_nested_living
/datum/unit_test/apartment_load_window_phase_scan_detects_raw_nested_living
/datum/unit_test/apartment_load_window_blocks_qdel_of_recursive_living_graph
/datum/unit_test/apartment_load_window_late_destroy_injection_requires_phase_scan
~~~

### code/modules/unit_tests/~nova/apartment_task8_load_integration.dm (2)

~~~text
/datum/unit_test/apartment_protected_load_rechecks_window_after_yield
/datum/unit_test/apartment_protected_load_blocks_supported_arrival_across_yield
~~~

### code/modules/unit_tests/~nova/apartment_task8_physical.dm (29)

~~~text
/datum/unit_test/turf_reservation_unguarded_release_remains_async
/datum/unit_test/turf_reservation_empty_unguarded_release_enqueues_nothing
/datum/unit_test/apartment_guarded_release_retains_claim_until_later_clear_failure
/datum/unit_test/apartment_guarded_release_rejects_blocked_turf_replacement
/datum/unit_test/apartment_guarded_release_success_is_synchronous_and_single_shot
/datum/unit_test/apartment_secure_reservation_release_selects_server_guard
/datum/unit_test/apartment_secure_condo_release_uses_production_guard
/datum/unit_test/apartment_secure_district_release_uses_production_guard
/datum/unit_test/apartment_secure_condo_direct_qdel_is_nonmutating
/datum/unit_test/apartment_secure_district_direct_qdel_is_nonmutating
/datum/unit_test/apartment_secure_reservation_forced_qdel_retains_empty_failure_evidence
/datum/unit_test/apartment_physical_cleanup_preserves_unrelated_mixed_packet_members
/datum/unit_test/apartment_allocation_cordon_refusal_rolls_back_candidate_union
/datum/unit_test/apartment_physical_guard_blocks_nonliving_root_with_recursive_living
/datum/unit_test/apartment_release_guard_blocks_recursive_self_qdel
/datum/unit_test/apartment_release_guard_blocks_tokenless_sibling_qdel
/datum/unit_test/apartment_physical_guard_blocks_active_exterior_qdel
/datum/unit_test/apartment_physical_guard_expires_after_pre_qdel_sleep
/datum/unit_test/apartment_physical_guard_retains_qdeleted_ancestry_across_turfs
/datum/unit_test/apartment_guarded_changeturf_callbacks_finish_before_retirement
/datum/unit_test/ordinary_changeturf_callbacks_remain_async
/datum/unit_test/apartment_canonical_turf_helper_rejects_every_security_drift
/datum/unit_test/apartment_secure_plan_rejects_prepoisoned_fill_inset_candidate
/datum/unit_test/apartment_secure_publication_rechecks_fill_inset_candidate_under_lock
/datum/unit_test/apartment_secure_allocation_rejects_callback_area_index_mutation
/datum/unit_test/apartment_guarded_release_scrubs_carryovers_before_callbacks
/datum/unit_test/apartment_guarded_release_rejects_callback_physics_mutation
/datum/unit_test/apartment_guarded_release_rejects_callback_area_index_mutation
/datum/unit_test/apartment_guarded_release_reisolates_callback_blocks_air_mutation
~~~

### code/modules/unit_tests/~nova/apartment_task8_pool.dm (48)

~~~text
/datum/unit_test/apartment_pool_repeated_real_allocation
/datum/unit_test/apartment_pool_populated_real_release
/datum/unit_test/apartment_release_cleanup_returns_canonical_boolean
/datum/unit_test/apartment_district_real_allocation_area_identity
/datum/unit_test/apartment_area_index_rejects_malformed_absence
/datum/unit_test/apartment_guarded_clear_rejects_malformed_area_before_relocation
/datum/unit_test/apartment_release_preserves_mount_until_exact_delete
/datum/unit_test/apartment_ignored_capture_multitile_primary_identity
/datum/unit_test/apartment_release_mapped_owned_helpers
/datum/unit_test/apartment_release_mapped_owned_helpers/microwave
/datum/unit_test/apartment_release_mapped_owned_helpers/produce
/datum/unit_test/apartment_release_mapped_owned_helpers/gate
/datum/unit_test/apartment_release_mapped_owned_helpers/computer
/datum/unit_test/apartment_release_mapped_owned_helpers/closet
/datum/unit_test/apartment_release_mapped_owned_helpers/inedible_plant
/datum/unit_test/apartment_release_mapped_owned_helpers/usb
/datum/unit_test/apartment_release_mapped_owned_helpers/golem_food
/datum/unit_test/apartment_release_stove_detaches_child_exit_before_destroy
/datum/unit_test/apartment_preview_refuses_failed_loader
/datum/unit_test/apartment_legacy_room_refuses_failed_loader
/datum/unit_test/apartment_release_machine_components
/datum/unit_test/apartment_release_emissive_auxiliary
/datum/unit_test/apartment_release_light_auxiliary
/datum/unit_test/apartment_release_camera_auxiliary
/datum/unit_test/apartment_release_multitile_overlap_first
/datum/unit_test/apartment_release_ignored_capture_failure_retains_guard
/datum/unit_test/apartment_release_multitile_airlock_dependency
/datum/unit_test/apartment_real_preview_releases_exact_claim
/datum/unit_test/apartment_real_preview_releases_exact_claim/blueshift_dorms_four
/datum/unit_test/apartment_real_preview_releases_exact_claim/deepspace_ship
/datum/unit_test/apartment_real_preview_releases_exact_claim/hilberts_hotel
/datum/unit_test/apartment_real_preview_releases_exact_claim/necropolis
/datum/unit_test/apartment_real_preview_releases_exact_claim/ship_bridge
/datum/unit_test/apartment_real_preview_releases_exact_claim/mountainside_apartment
/datum/unit_test/apartment_real_preview_releases_exact_claim/mountainside_skyscraper
/datum/unit_test/apartment_real_preview_releases_exact_claim/mountainside_dragonlair
/datum/unit_test/apartment_release_auxiliary_cannot_delete_sibling
/datum/unit_test/apartment_pool_rejects_malformed_before_relocation
/datum/unit_test/apartment_cordon_rejects_malformed_destination
/datum/unit_test/apartment_pool_worker_quarantines_failed_coordinate
/datum/unit_test/apartment_pool_waits_for_late_change_callback
/datum/unit_test/apartment_pool_revalidates_earlier_staged_member
/datum/unit_test/apartment_pool_canonicalizes_duplicate_input_and_area_index
/datum/unit_test/apartment_pool_queue_removes_exact_completed_head
/datum/unit_test/apartment_pool_missing_registry_fails_closed
/datum/unit_test/apartment_pool_compacted_pending_fails_closed
/datum/unit_test/apartment_pool_recovery_preserves_or_aborts_exact_state
/datum/unit_test/apartment_pool_packet_destroy_fails_closed_without_deleting_living
~~~

### code/modules/unit_tests/~nova/apartment_task8_template_serialization.dm (4)

~~~text
/datum/unit_test/apartment_same_template_loads_are_serialized
/datum/unit_test/apartment_different_template_loads_can_overlap
/datum/unit_test/apartment_serialized_condo_load_can_preserve_existing_turf_options
/datum/unit_test/apartment_queued_template_load_revalidates_template
~~~

### code/modules/unit_tests/qdel_post_destroy_guard.dm (5)

~~~text
/datum/unit_test/qdel_post_destroy_guard_observes_exact_destroy_result
/datum/unit_test/qdel_post_destroy_guard_cancel_beats_forced_harddel_now
/datum/unit_test/qdel_without_post_destroy_guard_preserves_legacy_hint
/datum/unit_test/qdel_pre_destroy_guard_forwards_exact_token
/datum/unit_test/qdel_recursive_target_can_be_blocked_before_crash
~~~

### code/modules/unit_tests/turf_empty_guard.dm (8)

~~~text
/datum/unit_test/turf_empty_guard_prepare_failure_is_non_mutating
/datum/unit_test/turf_empty_guard_delete_failure_stops_before_turf_change
/datum/unit_test/turf_empty_guard_finish_failure_stops_before_turf_change
/datum/unit_test/turf_empty_guard_success_changes_only_after_finish
/datum/unit_test/turf_empty_unguarded_path_preserves_legacy_behavior
/datum/unit_test/turf_empty_guard_requires_exact_true
/datum/unit_test/turf_empty_guard_delete_requires_exact_true
/datum/unit_test/turf_empty_guard_finish_requires_exact_true
~~~
