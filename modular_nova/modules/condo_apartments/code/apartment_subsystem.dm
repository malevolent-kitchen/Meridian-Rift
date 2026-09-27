#define CONDO_APARTMENT_DATA_FORMAT_VERSION 1
#define APARTMENT_IDLE_SWEEP_INTERVAL (2 MINUTES)

SUBSYSTEM_DEF(apartments)
	name = "Apartments"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_KEEP_TIMING
	wait = 5 SECONDS
	dependencies = list(
		/datum/controller/subsystem/condos,
		/datum/controller/subsystem/persistence,
	)

	/// Legacy version-1 registries. Normal runtime never promotes these into trusted authority; migration is explicit.
	var/list/legacy_ckey_registries = list()

	/// owner_key -> private per-character authority database. Content commits update these synchronously.
	var/list/authority_registries = list()

	/// Owner-bound, two-generation content I/O and authentication policy.
	var/datum/apartment_content_store/content_store

	/// Shared opt-out object policy, exact finish registry, and graph/value sanitizer.
	var/datum/apartment_persistence_policy/persistence_policy

	/// Governed turf reference -> the loaded apartment's coordinate-owned layout policy.
	var/list/layout_policy_by_turf = list()
	var/next_layout_generation = 0

	/// "[ckey]::[slot_index]" -> currently-loaded apartment container - either a /datum/turf_reservation/condo
	/// (legacy) or a /datum/district_slot (district). resolve_apartment_bounds() tells the two apart.
	var/list/active_owned_apartments = list()
	/// Monotonic token invalidating callbacks from an unloaded/reloaded container.
	var/next_apartment_save_generation = 0

	/// Strong references to failed post-seizure handoffs. A holder may contain the only surviving exact originals,
	/// so unresolved evidence is intentionally retained until administrator recovery or round teardown.
	var/list/unresolved_content_escrows = list()
	/// Transaction identity -> active escrow. This private ownership edge is authoritative even if callback-owned
	/// item code corrupts the transaction's public convenience reference during canonicalization or teardown.
	var/list/active_content_escrows_by_transaction = list()
	/// Post-physical district failures keep the exact doomed-union arrival gate alive until administrator recovery.
	var/list/unresolved_living_arrival_barriers = list()
	/// Exact movable -> escrow, populated only while terminal cleanup can execute arbitrary Destroy() callbacks.
	var/list/terminal_cleanup_escrow_by_exact_atom = list()
	/// Escrow -> TRUE membership for every graph currently protected across staged district cleanup.
	var/list/terminal_cleanup_registered_escrows = list()
	/// One conditional global PRE-qdel listener owns this state machine while at least one graph is staged.
	var/terminal_cleanup_guard_mode = APARTMENT_TERMINAL_QDEL_NONE
	var/next_terminal_cleanup_auth_token = 0
	var/terminal_cleanup_active_token
	/// The sole exact identity qdel is currently authorized to destroy. Nested or cross-root attempts fail closed.
	var/atom/movable/terminal_cleanup_authorized_atom
	var/datum/apartment_content_escrow/terminal_cleanup_authorized_escrow
	var/terminal_cleanup_authorization_started_at
	var/terminal_cleanup_violation_baseline
	var/terminal_cleanup_entry_pending = FALSE
	var/terminal_cleanup_completed_token
	var/terminal_cleanup_completed_hint
	var/terminal_cleanup_signals_registered = FALSE

	/// One synchronous, batch-owned receipt may cross a leased destination during evacuation rollback. This is
	/// deliberately a single subsystem edge rather than a phase-wide EVACUATING bypass.
	var/datum/apartment_evacuation_abort_operation/evacuation_abort_operation

	/// "[ckey]::[slot_index]" -> TRUE while a legacy reservation load is mid-flight for that key - reentrancy
	/// guard mirroring /datum/district_slot's own is_loading.
	var/list/reservations_loading = list()

	/// FIFO queue of pending post-spawn relocations. See apartment_relocation_queue.dm.
	var/list/relocation_queue = list()

	/// world.time gate so the AFK idle-sweep only runs every APARTMENT_IDLE_SWEEP_INTERVAL, despite fire() itself
	/// running every 5s to keep the relocation queue responsive.
	var/next_idle_sweep = 0

	/// WEAKREF(mob) -> turf they were standing on immediately before being moved into an apartment, so the exit
	/// prompt can send them back where they actually came from.
	var/list/return_locations = list()

	/// owner_key -> list of /obj items sitting in that owner's lost & found (CONDO_APARTMENT_OBJECT_CAP overflow).
	/// In-memory only, never written to the JSON registry.
	var/list/lost_and_found = list()

	/// TRUE only while handle_condo_cap_arrival() is itself moving a rejected item - its own forceMove() lands
	/// somewhere with the same signals registered (another full apartment, in the worst case), and letting that
	/// arrival process would recurse until the stack blew.
	var/cap_bounce_in_progress = FALSE

/datum/controller/subsystem/apartments/Initialize()
	content_store = new
	persistence_policy = new
	validate_purchasable_template_footprints()
	resolve_district_interior_entrance_offsets()
	return SS_INIT_SUCCESS

/// Defensive boot-time warning (not a hard failure) if a purchasable template exceeds the configured footprint cap.
/datum/controller/subsystem/apartments/proc/validate_purchasable_template_footprints()
	var/max_tiles = CONFIG_GET(number/max_purchasable_apartment_tiles)
	for(var/template_name in SScondos.condo_templates)
		var/datum/map_template/condo/current_template = SScondos.condo_templates[template_name]
		if(!current_template.purchasable)
			continue
		if((current_template.width * current_template.height) > max_tiles)
			stack_trace("Purchasable condo template '[template_name]' is [current_template.width]x[current_template.height] ([current_template.width * current_template.height] tiles), exceeding the configured max_purchasable_apartment_tiles ([max_tiles]).")

/// Resolves each district_interior template's landing_zone_x/y_offset from its own apartment_entrance marker, if
/// it has one - overwrites any hand-authored value. A template with no marker keeps its hand-authored offsets.
/datum/controller/subsystem/apartments/proc/resolve_district_interior_entrance_offsets()
	var/marker_type = /obj/effect/landmark/apartment_entrance
	for(var/template_name in SScondos.condo_templates)
		var/datum/map_template/condo/current_template = SScondos.condo_templates[template_name]
		if(!current_template.district_interior)
			continue

		var/already_cached = current_template.cached_map
		if(!already_cached)
			current_template.preload_size(current_template.mappath, TRUE)
		if(!current_template.cached_map)
			log_game("District interior template '[template_name]' failed to parse for entrance-marker resolution.")
			continue

		var/marker_present = FALSE
		for(var/key in current_template.cached_map.grid_models)
			if(findtext(current_template.cached_map.grid_models[key], "[marker_type]"))
				marker_present = TRUE
				break

		if(!marker_present)
			log_game("District interior template '[template_name]' has no apartment_entrance marker placed yet - falling back to its hand-authored landing_zone_x_offset/y_offset.")
		else
			var/list/offset = current_template.discover_offset(marker_type)
			var/discovered_x = offset[1] - 1
			var/discovered_y = offset[2] - 1
			var/x_mismatch = !isnull(current_template.landing_zone_x_offset) && current_template.landing_zone_x_offset != discovered_x
			var/y_mismatch = !isnull(current_template.landing_zone_y_offset) && current_template.landing_zone_y_offset != discovered_y
			if(x_mismatch || y_mismatch)
				stack_trace("District interior template '[template_name]' has both a hand-authored landing_zone_x_offset/y_offset AND an apartment_entrance marker at a different position - the marker wins; remove the hand-authored offset.")
			current_template.landing_zone_x_offset = discovered_x
			current_template.landing_zone_y_offset = discovered_y

		if(!already_cached && !current_template.keep_cached_map)
			current_template.cached_map = null

/datum/controller/subsystem/apartments/fire(resumed)
	process_relocation_queue()
	process_apartment_fingerprint_audits()
	if(world.time >= next_idle_sweep)
		next_idle_sweep = world.time + APARTMENT_IDLE_SWEEP_INTERVAL
		run_idle_sweep()

/// Force-saves every currently-loaded apartment on a clean reboot, regardless of occupancy or client state.
/// Reservations are deliberately not released - the world is about to fully restart.
/datum/controller/subsystem/apartments/Shutdown()
	for(var/key in active_owned_apartments)
		if(!flush_apartment_checkpoint(key, "shutdown", TRUE, TRUE))
			log_runtime("Apartment ([key]) failed its clean shutdown checkpoint.")
	for(var/key in authority_registries)
		var/datum/json_database/apartment_authority/database = authority_registries[key]
		save_authority_database_for_shutdown(key, database)

/// Synchronously retains only a complete owner-bound authority shard. Merely looking up an unowned character
/// creates a pristine NEW database datum, which must not become an on-disk `{}` file at shutdown. Invalid or
/// schema-invalid shards are likewise left byte-for-byte untouched so shutdown cannot rotate hostile main bytes
/// over a recoverable backup or erase evidence that must remain fail-closed on the next boot.
/datum/controller/subsystem/apartments/proc/save_authority_database_for_shutdown(key, datum/json_database/apartment_authority/database)
	if(!database)
		log_runtime("Apartment ([key]) authority shard was missing during synchronous shutdown save.")
		return FALSE
	var/load_status = database.get_load_status()
	var/authority_backing = database.get()
	if(load_status == JSON_DB_LOAD_NEW && islist(authority_backing) && !length(authority_backing))
		return TRUE
	if(load_status == JSON_DB_LOAD_INVALID || !islist(authority_backing))
		log_runtime("Apartment ([key]) authority shard is invalid; shutdown preserved its on-disk evidence without rewriting it.")
		return FALSE
	var/list/authority_list = authority_backing
	var/list/authority = authority_list.Copy()
	var/list/owner = content_store?.normalized_owner(authority["owner_ckey"], authority["owner_slot_index"])
	if(!owner || owner["key"] != key || !content_store.is_valid_authority(authority, owner, TRUE))
		log_runtime("Apartment ([key]) authority shard failed owner-bound schema validation; shutdown preserved its on-disk evidence without rewriting it.")
		return FALSE
	var/datum/json_database_write_result/result = database.save_now()
	if(!result.success)
		log_runtime("Apartment ([key]) authority shard failed its synchronous shutdown save: [result.reason].")
		return FALSE
	return TRUE

/// Returns the legacy version-1 per-ckey registry. Only explicit migration code may call this.
/datum/controller/subsystem/apartments/proc/get_legacy_ckey_registry(ckey_value)
	var/normalized_ckey = ckey("[ckey_value]")
	if(!normalized_ckey)
		return null
	if(legacy_ckey_registries[normalized_ckey])
		return legacy_ckey_registries[normalized_ckey]
	var/datum/json_database/player_registry = new("data/player_saves/[normalized_ckey[1]]/[normalized_ckey]/condo_apartments.json")
	legacy_ckey_registries[normalized_ckey] = player_registry
	return player_registry

/// Builds the active_owned_apartments lookup key for a given ckey + character slot index.
/datum/controller/subsystem/apartments/proc/owner_key(ckey_value, slot_index)
	return content_store?.normalized_owner(ckey_value, slot_index)?["key"]

/datum/controller/subsystem/apartments/proc/get_authority_database(ckey_value, slot_index)
	var/key = owner_key(ckey_value, slot_index)
	if(!key)
		return null
	if(authority_registries[key])
		return authority_registries[key]
	var/path = content_store.authority_path(ckey_value, slot_index)
	var/datum/json_database/apartment_authority/database = new(path)
	authority_registries[key] = database
	return database

/// Fresh read-only view of server-owned entitlement and authentication state.
/datum/controller/subsystem/apartments/proc/get_apartment_authority(ckey_value, slot_index)
	// A prepared district sale keeps its entitlement physically present until the exact delete capability is used,
	// but no ordinary read/load/save path may treat that in-flight authority as available.
	if(SSdistricts?.get_owner_sale_transition(ckey_value, slot_index))
		return null
	var/datum/json_database/apartment_authority/database = get_authority_database(ckey_value, slot_index)
	if(!database || database.get_load_status() == JSON_DB_LOAD_INVALID)
		return null
	// load_status records how this datum was constructed, not whether a later synchronous replace_and_save()
	// succeeded. A pristine NEW shard is still rejected by is_valid_authority(); a newly purchased shard becomes
	// readable in this process only after the content store has verified and committed its complete authority list.
	var/list/authority_backing = database.get()
	var/list/authority = authority_backing?.Copy()
	var/list/owner = content_store.normalized_owner(ckey_value, slot_index)
	return content_store.is_valid_authority(authority, owner) ? authority : null

/// Only entitlement creation path. Every trusted value is re-derived or checked against server-side state.
/datum/controller/subsystem/apartments/proc/create_apartment_entitlement(ckey_value, slot_index, owner_display_name, template_key, list/district_identity, captured_base_price)
	var/list/owner = content_store.normalized_owner(ckey_value, slot_index)
	var/datum/map_template/condo/chosen_template = SScondos.condo_templates[template_key]
	var/base_price = isnull(captured_base_price) ? chosen_template?.base_price : captured_base_price
	if(!owner || QDELETED(chosen_template) || !chosen_template.purchasable \
		|| !isnum(base_price) || base_price < 0 || chosen_template.base_price != base_price)
		return FALSE
	var/finalizing_exact_district_claim = district_identity \
		&& SSdistricts.can_finalize_claim_transition(owner["ckey"], owner["slot"], district_identity)
	if(is_apartment_ownership_transition_active(owner["ckey"], owner["slot"]) && !finalizing_exact_district_claim)
		return FALSE
	if(get_apartment_authority(owner["ckey"], owner["slot"]))
		return FALSE
	var/list/trusted_authority = list(
		"authority_schema_version" = APARTMENT_AUTHORITY_SCHEMA_VERSION,
		"owner_ckey" = owner["ckey"],
		"owner_slot_index" = owner["slot"],
		"owner_display_name" = copytext_char("[owner_display_name]", 1, MAX_NAME_LEN + 1),
		"template_key" = template_key,
		"base_price" = base_price,
		"purchase_price_paid" = base_price,
		"acquired_at" = time2text(world.realtime, "YYYY-MM-DD hh:mm:ss"),
		"acquired_round_id" = GLOB.round_id,
		"has_saved_contents" = FALSE,
	)
	if(district_identity)
		var/datum/district_slot/assigned_slot = SSdistricts.get_slot_for_owner(owner["ckey"], owner["slot"])
		var/datum/district_block_instance/assigned_block = assigned_slot?.block_instance
		if(!assigned_slot || QDELETED(assigned_slot) || !assigned_block || QDELETED(assigned_block) \
			|| SSdistricts.block_instances[assigned_block.block_instance_id] != assigned_block \
			|| assigned_block.slots["[assigned_slot.slot_index]"] != assigned_slot \
			|| assigned_block.district_id != district_identity["district_id"] \
			|| assigned_block.block_instance_id != district_identity["block_instance_id"] \
			|| assigned_slot.slot_index != district_identity["slot_index"])
			return FALSE
		trusted_authority["district_id"] = assigned_block.district_id
		trusted_authority["block_instance_id"] = assigned_block.block_instance_id
		trusted_authority["district_slot_index"] = assigned_slot.slot_index
	if(!authority_matches_district_assignment(trusted_authority))
		return FALSE
	var/datum/json_database/apartment_authority/database = get_authority_database(owner["ckey"], owner["slot"])
	if(!database || (database.get_load_status() != JSON_DB_LOAD_NEW && !content_store.is_sold_authority(database.get(), owner)))
		log_runtime("Apartment entitlement ([owner["key"]]) rejected a non-new authority shard (status [database?.get_load_status()]).")
		return FALSE
	if(content_store.is_sold_authority(database.get(), owner) && !SSdistricts.sale_projection_is_absent(database.get()))
		// Do not overwrite the only recovery tombstone while an old district assignment is still on disk.
		return FALSE
	var/datum/apartment_content_store_result/result = content_store.commit(owner["ckey"], owner["slot"], database, trusted_authority, list("objects" = list(), "turfs" = list(), APARTMENT_RECORD_ENVIRONMENT = list()))
	var/success = !!result?.success
	if(!success)
		log_runtime("Apartment entitlement ([owner["key"]]) failed its authenticated initial commit: [result?.reason].")
	qdel(result)
	return success

/// Synchronous content-only update with the exact verified authority publication required to rebind a live save
/// state. Authority values are copied from the private database, never from `record`.
/datum/controller/subsystem/apartments/proc/commit_apartment_content_result(ckey_value, slot_index, list/record, datum/apartment_prepared_envelope/prepared)
	var/datum/json_database/apartment_authority/database = get_authority_database(ckey_value, slot_index)
	var/list/trusted_authority = get_apartment_authority(ckey_value, slot_index)
	if(!database || !trusted_authority || !authority_matches_district_assignment(trusted_authority))
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_INVALID_AUTHORITY)
	trusted_authority["has_saved_contents"] = TRUE
	var/datum/apartment_content_store_result/result = prepared \
		? content_store.commit_prepared(ckey_value, slot_index, database, trusted_authority, prepared) \
		: content_store.commit(ckey_value, slot_index, database, trusted_authority, record)
	if(!result.success)
		log_runtime("Apartment ([owner_key(ckey_value, slot_index)]) authenticated content commit failed: [result.reason].")
	return result

/// Unsaved administrator-recovery primitive. Ordinary lifecycle, sale, district, and TGUI paths must use
/// save_and_unload_loaded_apartment() instead.
/datum/controller/subsystem/apartments/proc/administrator_recovery_unload_apartment_without_save(ckey_value, slot_index)
	var/key = owner_key(ckey_value, slot_index)
	var/container = key ? active_owned_apartments[key] : null
	if(!container)
		return FALSE
	log_admin_private("Administrator recovery is destroying loaded apartment ([key]) without a new content checkpoint.")
	var/datum/apartment_save_state/state = get_apartment_save_state(container)
	var/datum/apartment_unload_transaction/transaction = new(src, ckey_value, slot_index, "administrator_recovery_without_save", container, state?.load_generation)
	var/success = transaction.prepare_without_checkpoint_for_administrator_recovery() && transaction.finalize()
	qdel(transaction)
	return success

/// The only ordinary destructive apartment boundary. Identity and generation expectations are optional for
/// server-owned lifecycle callers and mandatory for a UI holding an already-resolved context.
/datum/controller/subsystem/apartments/proc/save_and_unload_loaded_apartment(ckey_value, slot_index, reason, expected_container, expected_generation)
	var/datum/apartment_unload_transaction/transaction = new(src, ckey_value, slot_index, reason, expected_container, expected_generation)
	var/success = transaction.execute()
	qdel(transaction)
	return success

/// Authenticates the authority-declared current main generation. A recoverable previous generation is useful for
/// entry recovery, but cannot authorize destruction of the currently loaded live apartment.
/datum/controller/subsystem/apartments/proc/validate_apartment_unload_authority(ckey_value, slot_index, expected_container)
	var/datum/json_database/apartment_authority/database = get_authority_database(ckey_value, slot_index)
	var/list/authority = get_apartment_authority(ckey_value, slot_index)
	if(!database || !authority || !authority_matches_district_assignment(authority))
		return FALSE
	if(expected_container)
		var/datum/district_slot/assigned_slot = SSdistricts.get_slot_for_owner(ckey_value, slot_index)
		if(istype(expected_container, /datum/district_slot))
			var/datum/district_slot/expected_slot = expected_container
			if(assigned_slot != expected_slot \
				|| authority["district_id"] != expected_slot.block_instance?.district_id \
				|| authority["block_instance_id"] != expected_slot.block_instance?.block_instance_id \
				|| authority["district_slot_index"] != expected_slot.slot_index)
				return FALSE
		else if(!istype(expected_container, /datum/turf_reservation/condo) || assigned_slot)
			return FALSE
	var/datum/apartment_content_store_result/result = content_store.load_authenticated(ckey_value, slot_index, database)
	if(!result.success || result.recovered_previous)
		return FALSE
	var/list/authenticated_authority = result.authority
	return authenticated_authority?["owner_ckey"] == ckey(ckey_value) \
		&& authenticated_authority?["owner_slot_index"] == slot_index \
		&& authenticated_authority?["current_generation"] == authority["current_generation"]

/// A sale has already established the operator's server-private record. If its apartment is loaded, cross the
/// shared destructive transaction; if not, authenticate the current private generation before deletion/payment.
/datum/controller/subsystem/apartments/proc/save_loaded_apartment_for_sale(ckey_value, slot_index)
	var/key = owner_key(ckey_value, slot_index)
	if(!key || is_apartment_ownership_transition_active(ckey_value, slot_index))
		return FALSE
	if(key && active_owned_apartments[key])
		return save_and_unload_loaded_apartment(ckey_value, slot_index, "apartment_sale")
	return validate_apartment_unload_authority(ckey_value, slot_index)

/// Ownership is stable while a physical apartment load/unload is in flight. User-facing sale, deletion, claim,
/// and entitlement paths reject synchronously instead of waiting across a yield and applying stale authority.
/datum/controller/subsystem/apartments/proc/is_apartment_ownership_transition_active(ckey_value, slot_index)
	var/key = owner_key(ckey_value, slot_index)
	if(!key)
		return TRUE
	if(has_unresolved_apartment_content_escrow(key))
		return TRUE
	if(SSdistricts.is_owner_claim_transition_active(ckey_value, slot_index))
		return TRUE
	if(reservations_loading[key])
		return TRUE
	var/datum/active_container = active_owned_apartments[key]
	var/datum/apartment_save_state/state = get_apartment_save_state(active_container)
	if(state?.unload_in_progress)
		return TRUE
	var/datum/turf_reservation/condo/reservation = active_container
	if(istype(reservation) && reservation.quarantined)
		return TRUE
	var/datum/district_slot/slot = SSdistricts.get_slot_for_owner(ckey_value, slot_index)
	if(!slot)
		return FALSE
	var/datum/district/district = SSdistricts.districts[slot.block_instance?.district_id]
	return slot.is_loading \
		|| slot.unload_in_progress \
		|| slot.quarantined \
		|| slot.block_instance?.is_loading \
		|| district?.is_loading \
		|| district?.is_unloading \
		|| district?.quarantined \
		|| district?.claim_in_progress

/// Resolves every partially prepared transaction before guard release/disposal. Failure to prove containment
/// quarantines the affected container rather than dropping its retained recovery evidence.
/datum/controller/subsystem/apartments/proc/abort_prepared_apartment_unloads(list/prepared, reason)
	var/all_contained = TRUE
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		transaction.failure_reason ||= reason || APARTMENT_UNLOAD_FAILURE_ESCROW
		if(!transaction.finalized && transaction.resolve_content_escrow_failure(transaction.failure_reason) != TRUE)
			all_contained = FALSE
			var/datum/container = transaction.resolve_pinned_container()
			if(container && !QDELETED(container))
				quarantine_apartment_container(container, transaction.failure_reason)
		transaction.release_guard(FALSE)
		qdel(transaction)
	return all_contained

/// Acquires and checkpoints every loaded owned slot before any district physical state is detached.
/datum/controller/subsystem/apartments/proc/prepare_district_unload_transactions(list/slots, reason)
	var/list/prepared = list()
	for(var/datum/district_slot/slot as anything in slots)
		if(slot?.is_loading)
			abort_prepared_apartment_unloads(prepared, APARTMENT_UNLOAD_FAILURE_BUSY)
			return null
		if(!slot?.is_loaded || !slot.owner_ckey)
			continue
		var/datum/apartment_save_state/state = get_apartment_save_state(slot)
		var/datum/apartment_unload_transaction/transaction = new(src, slot.owner_ckey, slot.owner_slot_index, reason, slot, state?.load_generation)
		if(!transaction.prepare())
			prepared += transaction
			abort_prepared_apartment_unloads(prepared, transaction.failure_reason || APARTMENT_UNLOAD_FAILURE_CHECKPOINT)
			return null
		prepared += transaction
	return prepared

/datum/controller/subsystem/apartments/proc/finalize_prepared_apartment_unloads(list/prepared, district_clear_only = FALSE)
	for(var/datum/apartment_unload_transaction/transaction as anything in prepared)
		if(!transaction.finalize(district_clear_only))
			abort_prepared_apartment_unloads(prepared, transaction.failure_reason || APARTMENT_UNLOAD_FAILURE_ESCROW)
			return FALSE
	return TRUE

/datum/controller/subsystem/apartments/proc/dispose_apartment_unload_transactions(list/transactions)
	for(var/datum/apartment_unload_transaction/transaction as anything in transactions)
		if(!transaction.finalized)
			transaction.resolve_content_escrow_failure(transaction.failure_reason || "transaction_disposed")
		transaction.release_guard(FALSE)
		qdel(transaction)

/// A district entitlement is usable only while the independently persisted slot ledger agrees exactly.
/datum/controller/subsystem/apartments/proc/authority_matches_district_assignment(list/authority)
	var/datum/district_slot/assigned_slot = SSdistricts.get_slot_for_owner(authority["owner_ckey"], authority["owner_slot_index"])
	var/has_district_identity = !isnull(authority["district_id"]) || !isnull(authority["block_instance_id"]) || !isnull(authority["district_slot_index"])
	if(!has_district_identity)
		return isnull(assigned_slot)
	if(!assigned_slot || QDELETED(assigned_slot))
		return FALSE
	var/datum/district_block_instance/assigned_block = assigned_slot.block_instance
	if(!assigned_block || QDELETED(assigned_block) \
		|| SSdistricts.block_instances[assigned_block.block_instance_id] != assigned_block \
		|| assigned_block.slots["[assigned_slot.slot_index]"] != assigned_slot)
		return FALSE
	var/datum/district/assigned_district = SSdistricts.districts[assigned_block.district_id]
	if(!assigned_district || QDELETED(assigned_district) || !(assigned_block.block_instance_id in assigned_district.block_instance_ids))
		return FALSE
	if(ckey(assigned_slot.owner_ckey) != authority["owner_ckey"] || assigned_slot.owner_slot_index != authority["owner_slot_index"])
		return FALSE
	if(assigned_block.district_id != authority["district_id"])
		return FALSE
	if(assigned_block.block_instance_id != authority["block_instance_id"])
		return FALSE
	return assigned_slot.slot_index == authority["district_slot_index"]

/// Composes a fresh compatibility view from private authority plus authenticated content.
/datum/controller/subsystem/apartments/proc/get_apartment_record(ckey_value, slot_index)
	var/key = owner_key(ckey_value, slot_index)
	if(!key || has_unresolved_apartment_content_escrow(key))
		var/log_key = key || "invalid owner"
		log_runtime("Apartment ([log_key]) entry is blocked by unresolved content escrow evidence.")
		return null
	var/datum/json_database/apartment_authority/database = get_authority_database(ckey_value, slot_index)
	var/list/authority = get_apartment_authority(ckey_value, slot_index)
	if(!database || !authority)
		return null
	if(!authority_matches_district_assignment(authority))
		log_runtime("Apartment ([owner_key(ckey_value, slot_index)]) authority and district assignment disagree; entry and overwrite are blocked.")
		return null
	var/datum/apartment_content_store_result/result = content_store.load_authenticated(ckey_value, slot_index, database)
	if(result.success && result.recovered_previous)
		if(active_owned_apartments[key])
			// Never rewrite a loaded generation's authority behind its back. The live snapshot may be newer than
			// the authenticated backup; its unload transaction must still observe recovered_previous and fail closed.
			result = new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_CURRENT_INVALID, null, authority)
		else
			result = content_store.promote_previous(ckey_value, slot_index, database)
	var/list/record = authority.Copy()
	if(result.authority)
		authority = result.authority.Copy()
		record = authority.Copy()
	record["contents_version"] = authority["has_saved_contents"] ? authority["current_generation"] : 0
	record["last_saved_at"] = authority["last_verified_save_at"]
	record["last_saved_round_id"] = authority["last_verified_save_round_id"]
	record["content_available"] = result.success
	if(result.success)
		record["objects"] = result.content["objects"]
		record["turfs"] = result.content["turfs"]
		record[APARTMENT_RECORD_ENVIRONMENT] = result.content["environment"]
		record["content_recovered_previous"] = result.recovered_previous
	else
		record["objects"] = list()
		record["turfs"] = list()
		record[APARTMENT_RECORD_ENVIRONMENT] = list()
		log_runtime("Apartment ([owner_key(ckey_value, slot_index)]) has entitlement but no authenticated content generation; entry and overwrite are blocked.")
	return record

/// Commits a retained sold tombstone. District records require the
/// exact prepared sale capability; a legacy record must have no district tuple and accepts no district token.
/datum/controller/subsystem/apartments/proc/delete_apartment_record(ckey_value, slot_index, datum/district_sale_transition/sale_transition)
	SHOULD_NOT_SLEEP(TRUE)
	var/key = owner_key(ckey_value, slot_index)
	var/datum/controller/subsystem/districts/district_controller = sale_transition?.owner_subsystem
	var/sale_transition_is_current = sale_transition \
		&& !QDELETED(district_controller) \
		&& SSdistricts == district_controller \
		&& district_controller.sale_transition_matches_publication(sale_transition) \
		&& sale_transition.owner_key == key
	// The sale capability exempts only its own district ownership mutex. It cannot bypass an apartment load,
	// unresolved escrow, or a still-published live interior left behind by a false checkpoint success.
	if(!key || has_unresolved_apartment_content_escrow(key) || reservations_loading[key] || active_owned_apartments[key])
		return FALSE
	if(!sale_transition_is_current && is_apartment_ownership_transition_active(ckey_value, slot_index))
		return FALSE
	var/datum/json_database/apartment_authority/database = get_authority_database(ckey_value, slot_index)
	var/list/authority_backing = database?.get()
	var/list/authority = authority_backing?.Copy()
	var/list/owner = content_store.normalized_owner(ckey_value, slot_index)
	if(!database || database.get_load_status() == JSON_DB_LOAD_INVALID \
		|| !content_store.is_valid_authority(authority, owner) \
		|| !authority_matches_district_assignment(authority))
		return FALSE
	var/has_district_identity = !isnull(authority["district_id"]) \
		|| !isnull(authority["block_instance_id"]) \
		|| !isnull(authority["district_slot_index"])
	if(has_district_identity)
		if(!sale_transition_is_current \
			|| authority["district_id"] != sale_transition.expected_district_id \
			|| authority["block_instance_id"] != sale_transition.expected_block_instance_id \
			|| authority["district_slot_index"] != sale_transition.expected_slot_index)
			return FALSE
	else if(sale_transition)
		return FALSE
	return content_store.commit_sale(ckey_value, slot_index, database)

/// Boot recovery only releases the exact tuple named by a private sold authority. Missing/invalid authority is
/// not evidence of sale: those district records stay reserved for operator investigation.
/datum/controller/subsystem/apartments/proc/is_committed_district_sale(ckey_value, slot_index, district_id, block_id, district_slot_index)
	var/datum/json_database/apartment_authority/database = get_authority_database(ckey_value, slot_index)
	var/list/authority = database?.get()
	return database?.get_load_status() != JSON_DB_LOAD_INVALID \
		&& content_store.is_sold_authority(authority, content_store.normalized_owner(ckey_value, slot_index)) \
		&& authority["district_id"] == district_id \
		&& authority["block_instance_id"] == block_id \
		&& authority["district_slot_index"] == district_slot_index

/// Records where a mob was standing right before being moved into an apartment. Always overwrites.
/datum/controller/subsystem/apartments/proc/remember_return_location(mob/user, turf/from)
	if(!from)
		return
	return_locations[WEAKREF(user)] = from

/// Returns the remembered pre-entry turf for a mob, or null if none is recorded.
/datum/controller/subsystem/apartments/proc/get_return_location(mob/user)
	var/turf/remembered = return_locations[WEAKREF(user)]
	return istype(remembered) ? remembered : null

/// Clears a mob's remembered return location - called once it's actually been used to leave.
/datum/controller/subsystem/apartments/proc/clear_return_location(mob/user)
	return_locations -= WEAKREF(user)

/// Parks `thing` in the given owner's lost & found if there's room. Returns FALSE without moving anything if full.
/datum/controller/subsystem/apartments/proc/stash_lost_item(ckey, slot_index, obj/thing)
	var/key = owner_key(ckey, slot_index)
	if(!key || QDELETED(thing))
		return FALSE
	var/datum/apartment_persistence_budget/budget = new
	var/list/visited = list()
	for(var/obj/existing as anything in lost_and_found[key])
		var/datum/apartment_persistence_result/existing_result = persistence_policy.measure_live_subtree(existing, 0, TRUE, budget, visited, FALSE, thing)
		if(existing_result.classification != APARTMENT_PERSIST_ALLOWED)
			return FALSE
	var/datum/apartment_persistence_result/incoming_result = persistence_policy.measure_live_subtree(thing, 0, TRUE, budget, visited, FALSE)
	if(incoming_result.classification != APARTMENT_PERSIST_ALLOWED)
		return FALSE
	if(!thing.moveToNullspace())
		return FALSE
	LAZYADD(lost_and_found[key], thing)
	return TRUE

/// Wipes a given owner's lost & found outright, qdel()ing whatever's still parked in it.
/datum/controller/subsystem/apartments/proc/clear_lost_and_found(ckey, slot_index)
	var/key = owner_key(ckey, slot_index)
	if(!key)
		return
	for(var/obj/thing as anything in lost_and_found[key])
		qdel(thing)
	lost_and_found -= key

#undef APARTMENT_IDLE_SWEEP_INTERVAL
#undef CONDO_APARTMENT_DATA_FORMAT_VERSION
