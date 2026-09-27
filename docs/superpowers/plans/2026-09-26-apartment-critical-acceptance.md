# Apartment critical acceptance — fixed scope, completed 2026-09-27

Product scope is frozen to shell/finish protection, symmetric content and private owner-bound authority, 10/60 autosave, owner exit/deload, real legacy and district lifecycle, sale revocation, and the four supported construction contracts. This replaces the broad matrix as the completion gate; the historical 289-name inventory and current diagnostic failures remain reported coverage, not erased evidence.

## Fixed runs

- TESTING: `apartment-completion-final-v7.dme`, **48 runnable tests** below, including the selection manifest and nested atom-collector regression. The native run reached and passed all 48; no abstract parent is focused. Runtime `data/apartment_completion_selection.json` confirmed the inventory.
- Normal UNIT_TESTS: `apartment-completion-normal-contracts-v6.dme`, **3 runnable tests**: `apartment_completion_selection`, `apartment_debug_unload_normal_build`, and `apartment_native_benchmark`. The native run reached and passed all three, including five accepted warmed benchmark samples.
- Production compile: `apartment-completion-production-v6.dme`, without TESTING or UNIT_TESTS; native compiler exit 0 with 0 errors/0 warnings.
- Native launcher: `tools/apartment_native_check.ps1`; unique task-owned artifacts, explicit unoccupied port, fresh short runtime directory, retained native process handle, source/binary hashes, native exit and terminal assertions separately recorded. No custom collector or user process changes.

## TESTING inventory

All paths below have prefix `/datum/unit_test/`.

- `apartment_completion_selection`
- `apartment_json_database_write_failures`
- `apartment_json_database_backup_policy`
- `apartment_layout_security`
- `apartment_shell_object_security`
- `apartment_shell_family_classification`
- `apartment_shell_direct_emag`
- `apartment_content_on_immutable_floor`
- `apartment_content_owner_binding_and_tamper`
- `apartment_content_two_generation_recovery`
- `apartment_authority_schema_validation`
- `apartment_content_crash_before_authority_update`
- `apartment_content_uncommitted_main_rejected`
- `apartment_persistence_exactness`
- `apartment_persistence_saved_state_contract`
- `apartment_symmetric_live_admission`
- `apartment_persistence_shared_budget`
- `apartment_exact_envelope_snapshot_and_arrival`
- `apartment_exact_envelope_restore_preflight`
- `apartment_autosave_scheduler`
- `apartment_autosave_dirty_filters`
- `apartment_autosave_finish_boundary`
- `apartment_autosave_fingerprint_and_flush`
- `apartment_autosave_stale_callbacks`
- `apartment_owner_exit_allocated_reservation`
- `apartment_owner_exit_nested_container`
- `apartment_legacy_unload_physical_replacement`
- `apartment_district_first_owner_load_establishes_footprint`
- `apartment_district_slot_unload_reentry`
- `apartment_district_unload_all_or_abort`
- `apartment_sale_loaded_and_unloaded_routes`
- `apartment_sale_tombstone_recovery`
- `apartment_sale_revocation_write_boundaries`
- `apartment_sale_district_projection_recovery`
- `apartment_sale_boot_reconciles_tombstone`
- `apartment_sale_transaction_outcomes`
- `apartment_stack_construction_admits_and_preserves_denied_source`
- `apartment_rcd_construction_admits_and_rechecks_after_delay`
- `apartment_stack_construction_final_state_rejection_refunds`
- `apartment_flatpack_construction_preserves_source`
- `apartment_template_model_integrity`
- `apartment_tgm_cache_publication_is_atomic`
- `apartment_dmm_cache_publication_is_atomic`
- `apartment_parser_overlap_vacant_penthouse`
- `apartment_turf_context_listener_lifecycle`
- `apartment_real_preview_releases_exact_claim/hilberts_hotel`
- `apartment_debug_unload_authorization`
- `apartment_initializeatoms_nested_collector_isolation`

## Interpretation

The final TESTING run selected/reached/passed 48/48/48, with 0 failures or unreached cases; the normal UNIT_TESTS run selected/reached/passed 3/3/3. Both DreamDaemon runs exited 0. The previous broad diagnostic has known unreachable fixtures, unsupported raw-loc callback bookkeeping warnings, and a GC reference scan rooted by fixture-owned area/slot state; those do not substitute for a demonstrated live-product failure. Dragon Lair is expressly excluded from this acceptance gate at the owner's direction. Its earlier fake-lava map mismatch is corrected here, but final startup logs still show `unauthorized_qdel_while_active` and a retained quarantined preview claim; the exact refused target is not established by those logs.

The post-correctness benchmark ran under normal UNIT_TESTS, not a production binary; its raw five-sample report and summarized limitations are in `2026-09-26-apartment-completion-plan.md`. Production ACL/export separation, trusted existing-owner migration input, cross-restart economy, power-loss flush guarantees, and native-client visuals remain explicit limits rather than implied passes.
