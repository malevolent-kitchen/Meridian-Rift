/// JSON database policy used only for server-private apartment authority shards.
/// Content-file authentication and the staged two-generation commit protocol are added below this type in Task 3.
/datum/json_database/apartment_authority
	var/max_input_bytes = APARTMENT_AUTHORITY_MAX_INPUT_BYTES
	/// Non-yielding revocation writes denial into backup before replacing main; ordinary checkpoints retain history.
	VAR_PRIVATE
		publishing_revocation = FALSE

/datum/json_database/apartment_authority/New(filepath, max_input_bytes = APARTMENT_AUTHORITY_MAX_INPUT_BYTES)
	src.max_input_bytes = max_input_bytes
	return ..(filepath)

/datum/json_database/apartment_authority/read_input(path)
	if(!isnull(max_input_bytes) && input_size(path) > max_input_bytes)
		return null
	return ..()

/datum/json_database/apartment_authority/should_retain_backup()
	return TRUE

/datum/json_database/apartment_authority/backup_contents_for_save(previous_contents)
	return publishing_revocation ? json_encode(get(), JSON_PRETTY_PRINT) : ..()

/datum/json_database/apartment_authority/proc/replace_and_save_revocation(list/sold_authority)
	SHOULD_NOT_SLEEP(TRUE)
	publishing_revocation = TRUE
	. = replace_and_save(sold_authority)
	publishing_revocation = FALSE

/// Typed content-store outcome. `content` and `authority` are fresh lists, never mutable database backing lists.
/datum/apartment_content_store_result
	var/success = FALSE
	var/reason = APARTMENT_CONTENT_STORE_MALFORMED
	var/recovered_previous = FALSE
	var/list/content
	var/list/authority
	/// Exact private database publication verified after a successful authority write.
	var/datum/weakref/authority_database_ref
	var/authority_load_status

/datum/apartment_content_store_result/New(
	success,
	reason,
	list/content,
	list/authority,
	recovered_previous = FALSE,
	datum/json_database/apartment_authority/authority_database,
	authority_load_status,
)
	src.success = success
	src.reason = reason
	src.content = content
	src.authority = authority?.Copy()
	src.recovered_previous = recovered_previous
	authority_database_ref = authority_database ? WEAKREF(authority_database) : null
	src.authority_load_status = authority_load_status

/datum/apartment_content_store_result/Destroy()
	authority_database_ref = null
	authority = null
	content = null
	return ..()

/// Two-generation, owner-bound apartment content store. Entitlement fields live only in the authority database.
/datum/apartment_content_store
	/// Successfully verified exact derived parent trees. A failed probe never populates this cache.
	var/list/provisioned_paths = list()

/// One detached canonical payload and the exact authority publication against which its generation was prepared.
/// This is runtime-owned, never decoded from player content or accepted as authority by itself.
/datum/apartment_prepared_envelope
	var/success = FALSE
	var/reason = APARTMENT_CONTENT_STORE_MALFORMED
	var/list/canonical_record
	var/list/authority_basis
	var/owner_key
	var/generation
	var/encoded_bytes
	var/byte_count = 0
	var/content_fingerprint
	var/bound_digest

/datum/apartment_prepared_envelope/Destroy()
	canonical_record = null
	authority_basis = null
	encoded_bytes = null
	return ..()

/// Pure preparation: no directories, probes, reads, or writes. The full envelope owns the byte budget.
/datum/apartment_content_store/proc/prepare_canonical_envelope(ckey_value, slot_index, list/authority_basis, list/record)
	var/datum/apartment_prepared_envelope/prepared = new
	var/list/owner = normalized_owner(ckey_value, slot_index)
	if(!owner || !islist(authority_basis) || !islist(record))
		return prepared
	prepared.owner_key = owner["key"]
	prepared.authority_basis = authority_basis.Copy()
	prepared.generation = max(authority_basis["generation_counter"] || 0, authority_basis["current_generation"] || 0) + 1
	var/list/canonical = build_canonical_content(record, prepared.generation, owner["key"])
	if(!is_valid_content(canonical, prepared.generation, owner["key"]))
		return prepared
	prepared.encoded_bytes = json_encode(canonical, JSON_PRETTY_PRINT)
	prepared.byte_count = length(prepared.encoded_bytes)
	if(prepared.byte_count > CONDO_APARTMENT_CONTENT_BYTE_CAP)
		prepared.reason = APARTMENT_CONTENT_STORE_OVERSIZED
		return prepared
	prepared.canonical_record = safe_json_decode(prepared.encoded_bytes)
	if(!is_valid_content(prepared.canonical_record, prepared.generation, owner["key"]))
		return prepared
	prepared.content_fingerprint = rustg_hash_string(RUSTG_HASH_SHA256, json_encode(list(
		"objects" = prepared.canonical_record["objects"],
		"turfs" = prepared.canonical_record["turfs"],
		APARTMENT_RECORD_ENVIRONMENT = prepared.canonical_record["environment"],
	), JSON_PRETTY_PRINT))
	prepared.bound_digest = hash_bound_bytes(owner["key"], prepared.encoded_bytes)
	prepared.success = TRUE
	prepared.reason = APARTMENT_CONTENT_STORE_SUCCESS
	return prepared

/datum/apartment_content_store/proc/normalized_owner(ckey_value, slot_index)
	var/normalized_ckey = ckey("[ckey_value]")
	if(!normalized_ckey || !isnum(slot_index) || slot_index != round(slot_index) || slot_index < 0)
		return null
	return list(
		"ckey" = normalized_ckey,
		"slot" = slot_index,
		"key" = "[normalized_ckey]::[slot_index]",
	)

/datum/apartment_content_store/proc/authority_path(ckey_value, slot_index)
	var/list/owner = normalized_owner(ckey_value, slot_index)
	return owner ? "data/apartment_authority/[owner["ckey"][1]]/[owner["ckey"]]/[owner["slot"]].json" : null

/datum/apartment_content_store/proc/content_path(ckey_value, slot_index)
	var/list/owner = normalized_owner(ckey_value, slot_index)
	return owner ? "data/player_saves/[owner["ckey"][1]]/[owner["ckey"]]/condo_apartment_contents/[owner["slot"]].json" : null

/datum/apartment_content_store/proc/input_size(path)
	PROTECTED_PROC(TRUE)
	return length(file(path))

/datum/apartment_content_store/proc/read_file(path)
	PROTECTED_PROC(TRUE)
	return file2text(path)

/datum/apartment_content_store/proc/write_file(contents, path)
	PROTECTED_PROC(TRUE)
	return rustg_file_write(contents, path)

/datum/apartment_content_store/proc/delete_file(path)
	PROTECTED_PROC(TRUE)
	return fdel(path)

/datum/apartment_content_store/proc/hash_bound_bytes(owner_key, contents)
	PROTECTED_PROC(TRUE)
	return rustg_hash_string(RUSTG_HASH_SHA256, "[length(owner_key)]:[owner_key][contents]")

/datum/apartment_content_store/proc/owner_binding_digest(owner_key)
	PROTECTED_PROC(TRUE)
	return rustg_hash_string(RUSTG_HASH_SHA256, "apartment-content-binding:[length(owner_key)]:[owner_key]")

/datum/apartment_content_store/proc/verified_write(contents, path)
	if(write_file(contents, path))
		return FALSE
	if(input_size(path) > CONDO_APARTMENT_CONTENT_BYTE_CAP)
		return FALSE
	return read_file(path) == contents

/// rust-g creates missing parent directories. Verify that behavior for the exact derived tree before purchase/commit.
/datum/apartment_content_store/proc/ensure_store_parent(base_path)
	if(!base_path)
		return FALSE
	if(provisioned_paths[base_path])
		return TRUE
	var/probe_path = "[base_path].probe-[world.timeofday]-[rand(1, 1e9)]"
	var/probe_contents = "apartment-store-probe"
	if(!verified_write(probe_contents, probe_path))
		if(fexists(probe_path))
			delete_file(probe_path)
		return FALSE
	if(!delete_file(probe_path) || fexists(probe_path))
		return FALSE
	provisioned_paths[base_path] = TRUE
	return TRUE

/datum/apartment_content_store/proc/build_canonical_content(list/record, generation, owner_key)
	return list(
		"schema_version" = CONDO_APARTMENT_CONTENT_SCHEMA_VERSION,
		"generation" = generation,
		"owner_binding_sha256" = owner_binding_digest(owner_key),
		"objects" = islist(record?["objects"]) ? record["objects"] : list(),
		"turfs" = islist(record?["turfs"]) ? record["turfs"] : list(),
		"environment" = islist(record?[APARTMENT_RECORD_ENVIRONMENT]) ? record[APARTMENT_RECORD_ENVIRONMENT] : list(),
	)

/datum/apartment_content_store/proc/is_valid_content(list/content, expected_generation, expected_owner_key)
	if(!islist(content))
		return FALSE
	var/static/list/allowed_keys = list("schema_version", "generation", "owner_binding_sha256", "objects", "turfs", "environment")
	if(length(content) != length(allowed_keys))
		return FALSE
	for(var/key in content)
		if(!istext(key) || !(key in allowed_keys))
			return FALSE
	if(content["schema_version"] != CONDO_APARTMENT_CONTENT_SCHEMA_VERSION)
		return FALSE
	if(!isnum(content["generation"]) || content["generation"] != round(content["generation"]) || content["generation"] < 1)
		return FALSE
	if(!isnull(expected_generation) && content["generation"] != expected_generation)
		return FALSE
	if(!istext(content["owner_binding_sha256"]) || length(content["owner_binding_sha256"]) != 64)
		return FALSE
	if(!isnull(expected_owner_key) && content["owner_binding_sha256"] != owner_binding_digest(expected_owner_key))
		return FALSE
	return islist(content["objects"]) && islist(content["turfs"]) && islist(content["environment"])

/datum/apartment_content_store/proc/read_authenticated_candidate(path, owner_key, generation, expected_digest)
	if(!path || !isnum(generation) || !istext(expected_digest) || !fexists(path))
		return null
	if(input_size(path) > CONDO_APARTMENT_CONTENT_BYTE_CAP)
		return null
	var/raw_contents = read_file(path)
	if(isnull(raw_contents) || hash_bound_bytes(owner_key, raw_contents) != expected_digest)
		return null
	var/list/decoded = safe_json_decode(raw_contents)
	if(!is_valid_content(decoded, generation, owner_key))
		return null
	return list("raw" = raw_contents, "content" = decoded)

/datum/apartment_content_store/proc/is_valid_authority(list/authority, list/owner, allow_sold = FALSE)
	if(!islist(authority) || !islist(owner) || authority["authority_schema_version"] != APARTMENT_AUTHORITY_SCHEMA_VERSION)
		return FALSE
	var/static/list/allowed_keys = list(
		"authority_schema_version",
		"owner_ckey",
		"owner_slot_index",
		"owner_display_name",
		"template_key",
		"base_price",
		"purchase_price_paid",
		"acquired_at",
		"acquired_round_id",
		"has_saved_contents",
		"district_id",
		"block_instance_id",
		"district_slot_index",
		"generation_counter",
		"current_generation",
		"current_sha256",
		"previous_generation",
		"previous_sha256",
		"last_verified_save_at",
		"last_verified_save_round_id",
		"last_recovered_at",
		"last_recovered_round_id",
		"sold_at",
		"sold_round_id",
	)
	for(var/key in authority)
		if(!istext(key) || !(key in allowed_keys))
			return FALSE
	var/has_sale_time = ("sold_at" in authority)
	var/has_sale_round = ("sold_round_id" in authority)
	if(has_sale_time != has_sale_round || (has_sale_time && !allow_sold))
		return FALSE
	if(has_sale_time && (!istext(authority["sold_at"]) || !length(authority["sold_at"]) || length(authority["sold_at"]) > 64))
		return FALSE
	if(has_sale_round && !isnull(authority["sold_round_id"]) && !istext(authority["sold_round_id"]) && !isnum(authority["sold_round_id"]))
		return FALSE
	if(authority["owner_ckey"] != owner["ckey"] || authority["owner_slot_index"] != owner["slot"])
		return FALSE
	if(!istext(authority["owner_display_name"]) || length(authority["owner_display_name"]) > MAX_NAME_LEN)
		return FALSE
	if(!istext(authority["template_key"]) || !length(authority["template_key"]) || length(authority["template_key"]) > CONDO_PERSISTED_TYPEPATH_LENGTH_CAP)
		return FALSE
	if(!isnum(authority["base_price"]) || authority["base_price"] < 0 || !isnum(authority["purchase_price_paid"]) || authority["purchase_price_paid"] < 0)
		return FALSE
	if(!istext(authority["acquired_at"]) || !length(authority["acquired_at"]) || length(authority["acquired_at"]) > 64)
		return FALSE
	if(!isnull(authority["acquired_round_id"]) && !istext(authority["acquired_round_id"]) && !isnum(authority["acquired_round_id"]))
		return FALSE
	if(!("has_saved_contents" in authority) || !isnum(authority["has_saved_contents"]) || !(authority["has_saved_contents"] in list(FALSE, TRUE)))
		return FALSE
	if(!isnum(authority["generation_counter"]) || authority["generation_counter"] != round(authority["generation_counter"]) || authority["generation_counter"] < 1)
		return FALSE
	if(!isnum(authority["current_generation"]) || authority["current_generation"] != round(authority["current_generation"]) || authority["current_generation"] < 1)
		return FALSE
	if(authority["generation_counter"] < authority["current_generation"])
		return FALSE
	if(!istext(authority["current_sha256"]) || length(authority["current_sha256"]) != 64)
		return FALSE
	var/has_previous_generation = !isnull(authority["previous_generation"])
	var/has_previous_digest = !isnull(authority["previous_sha256"])
	if(has_previous_generation != has_previous_digest)
		return FALSE
	if(has_previous_generation && (!isnum(authority["previous_generation"]) || authority["previous_generation"] != round(authority["previous_generation"]) || authority["previous_generation"] < 1 || authority["previous_generation"] >= authority["current_generation"]))
		return FALSE
	if(has_previous_digest && (!istext(authority["previous_sha256"]) || length(authority["previous_sha256"]) != 64))
		return FALSE
	if(!istext(authority["last_verified_save_at"]) || !length(authority["last_verified_save_at"]) || length(authority["last_verified_save_at"]) > 64)
		return FALSE
	if(!isnull(authority["last_verified_save_round_id"]) && !istext(authority["last_verified_save_round_id"]) && !isnum(authority["last_verified_save_round_id"]))
		return FALSE
	var/has_recovery_time = ("last_recovered_at" in authority)
	var/has_recovery_round = ("last_recovered_round_id" in authority)
	if(has_recovery_time != has_recovery_round)
		return FALSE
	if(has_recovery_time && (!istext(authority["last_recovered_at"]) || !length(authority["last_recovered_at"]) || length(authority["last_recovered_at"]) > 64))
		return FALSE
	if(has_recovery_round && !isnull(authority["last_recovered_round_id"]) && !istext(authority["last_recovered_round_id"]) && !isnum(authority["last_recovered_round_id"]))
		return FALSE
	var/has_district_id = !isnull(authority["district_id"])
	var/has_block_id = !isnull(authority["block_instance_id"])
	var/has_district_slot = !isnull(authority["district_slot_index"])
	if(has_district_id != has_block_id || has_district_id != has_district_slot)
		return FALSE
	if(has_district_id && (!istext(authority["district_id"]) || !length(authority["district_id"]) || !istext(authority["block_instance_id"]) || !length(authority["block_instance_id"])))
		return FALSE
	if(has_district_slot && (!isnum(authority["district_slot_index"]) || authority["district_slot_index"] != round(authority["district_slot_index"]) || authority["district_slot_index"] < 1))
		return FALSE
	return TRUE

/// A sold shard is still private authority, but cannot authenticate an active apartment or content checkpoint.
/datum/apartment_content_store/proc/is_sold_authority(list/authority, list/owner)
	return is_valid_authority(authority, owner, TRUE) && ("sold_at" in authority)

/// One logical sale commit. Content remains recoverable evidence until a later trusted purchase replaces it.
/// Verify a sold backup before replacing main, so no acknowledged sale retains an active recovery generation.
/// Interrupted main publication can recover denial before acknowledgement; this requires operator recovery,
/// not resurrection of entitlement. A recoverable main-write failure restores active main for immediate retry.
/// This is process-visible recovery, not a claim of fsync or multi-file power-loss atomicity.
/datum/apartment_content_store/proc/commit_sale(ckey_value, slot_index, datum/json_database/apartment_authority/database)
	SHOULD_NOT_SLEEP(TRUE)
	var/list/owner = normalized_owner(ckey_value, slot_index)
	var/list/authority = database?.get()?.Copy()
	if(!database || database.get_load_status() == JSON_DB_LOAD_INVALID || !is_valid_authority(authority, owner))
		return FALSE
	authority["sold_at"] = time2text(world.realtime, "YYYY-MM-DD hh:mm:ss")
	authority["sold_round_id"] = GLOB.round_id
	var/datum/json_database_write_result/committed = database.replace_and_save_revocation(authority)
	var/success = committed.success
	qdel(committed)
	return success

/// A content checkpoint may rotate only the authenticated generation and its save metadata. Ownership,
/// entitlement, template, acquisition, district assignment, and recovery history remain byte-for-byte authority.
/datum/apartment_content_store/proc/is_valid_content_commit_transition(list/old_authority, list/new_authority, list/owner)
	if(!is_valid_authority(old_authority, owner) || !is_valid_authority(new_authority, owner))
		return FALSE
	var/static/list/immutable_fields = list(
		"authority_schema_version",
		"owner_ckey",
		"owner_slot_index",
		"owner_display_name",
		"template_key",
		"base_price",
		"purchase_price_paid",
		"acquired_at",
		"acquired_round_id",
		"district_id",
		"block_instance_id",
		"district_slot_index",
		"last_recovered_at",
		"last_recovered_round_id",
	)
	for(var/field_name in immutable_fields)
		if((field_name in old_authority) != (field_name in new_authority) \
			|| old_authority[field_name] != new_authority[field_name])
			return FALSE
	var/expected_generation = max(old_authority["generation_counter"], old_authority["current_generation"]) + 1
	return new_authority["has_saved_contents"] == TRUE \
		&& new_authority["generation_counter"] == expected_generation \
		&& new_authority["current_generation"] == expected_generation \
		&& new_authority["previous_generation"] == old_authority["current_generation"] \
		&& new_authority["previous_sha256"] == old_authority["current_sha256"]

/datum/apartment_content_store/proc/load_authenticated(ckey_value, slot_index, datum/json_database/apartment_authority/authority_database)
	var/list/owner = normalized_owner(ckey_value, slot_index)
	if(!owner || !authority_database || authority_database.get_load_status() == JSON_DB_LOAD_INVALID)
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_INVALID_AUTHORITY)
	var/list/authority_backing = authority_database.get()
	var/list/authority = authority_backing?.Copy()
	if(!is_valid_authority(authority, owner))
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_INVALID_AUTHORITY)
	var/main_path = content_path(owner["ckey"], owner["slot"])
	var/list/candidate = read_authenticated_candidate(main_path, owner["key"], authority["current_generation"], authority["current_sha256"])
	if(candidate)
		return new /datum/apartment_content_store_result(TRUE, APARTMENT_CONTENT_STORE_SUCCESS, candidate["content"], authority)
	var/backup_path = "[main_path].savebac"
	// Crash window: content N+1 reached main, but authority still names N. commit() installed N as the verified
	// backup before replacing main, so restore that still-current generation without changing private authority.
	candidate = read_authenticated_candidate(backup_path, owner["key"], authority["current_generation"], authority["current_sha256"])
	if(candidate)
		if(!verified_write(candidate["raw"], main_path) || !read_authenticated_candidate(main_path, owner["key"], authority["current_generation"], authority["current_sha256"]))
			return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_RECOVERY_FAILED, null, authority)
		return new /datum/apartment_content_store_result(TRUE, APARTMENT_CONTENT_STORE_SUCCESS, candidate["content"], authority)
	candidate = read_authenticated_candidate(backup_path, owner["key"], authority["previous_generation"], authority["previous_sha256"])
	if(candidate)
		return new /datum/apartment_content_store_result(TRUE, APARTMENT_CONTENT_STORE_SUCCESS, candidate["content"], authority, TRUE)
	return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_NO_AUTHENTICATED_GENERATION, null, authority)

/// Promotes only the private-ledger-declared previous generation after current authentication fails.
/// If the authority write fails, the old main bytes are restored so the old authority/backup pair remains usable.
/datum/apartment_content_store/proc/promote_previous(ckey_value, slot_index, datum/json_database/apartment_authority/authority_database)
	var/list/owner = normalized_owner(ckey_value, slot_index)
	if(!owner || !authority_database)
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_INVALID_AUTHORITY)
	var/datum/apartment_content_store_result/loaded = load_authenticated(owner["ckey"], owner["slot"], authority_database)
	if(!loaded.success || !loaded.recovered_previous)
		return loaded
	var/main_path = content_path(owner["ckey"], owner["slot"])
	var/backup_path = "[main_path].savebac"
	var/list/candidate = read_authenticated_candidate(backup_path, owner["key"], loaded.authority["previous_generation"], loaded.authority["previous_sha256"])
	if(!candidate)
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_RECOVERY_FAILED, null, loaded.authority)
	var/had_main = fexists(main_path)
	var/old_main_contents
	if(had_main && input_size(main_path) <= CONDO_APARTMENT_CONTENT_BYTE_CAP)
		old_main_contents = read_file(main_path)
	if(!verified_write(candidate["raw"], main_path))
		if(had_main && !isnull(old_main_contents))
			verified_write(old_main_contents, main_path)
		else if(!had_main && fexists(main_path))
			delete_file(main_path)
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_RECOVERY_FAILED, null, loaded.authority)
	var/list/recovered_authority = loaded.authority.Copy()
	recovered_authority["generation_counter"] = max(recovered_authority["generation_counter"] || 0, recovered_authority["current_generation"])
	recovered_authority["current_generation"] = recovered_authority["previous_generation"]
	recovered_authority["current_sha256"] = recovered_authority["previous_sha256"]
	recovered_authority["previous_generation"] = null
	recovered_authority["previous_sha256"] = null
	recovered_authority["last_recovered_at"] = time2text(world.realtime, "YYYY-MM-DD hh:mm:ss")
	recovered_authority["last_recovered_round_id"] = GLOB.round_id
	var/datum/json_database_write_result/authority_result = authority_database.replace_and_save(recovered_authority)
	if(!authority_result.success)
		if(had_main && !isnull(old_main_contents))
			verified_write(old_main_contents, main_path)
		else if(!had_main && fexists(main_path))
			delete_file(main_path)
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_RECOVERY_FAILED, null, loaded.authority)
	return new /datum/apartment_content_store_result(TRUE, APARTMENT_CONTENT_STORE_SUCCESS, candidate["content"], recovered_authority, TRUE)

/// Synchronously commits content and then the private authority pointer. On failure, old authority remains valid.
/datum/apartment_content_store/proc/commit(ckey_value, slot_index, datum/json_database/apartment_authority/authority_database, list/trusted_authority, list/record)
	var/list/basis = authority_database?.get()
	var/datum/apartment_prepared_envelope/prepared = prepare_canonical_envelope(ckey_value, slot_index, basis || list(), record)
	var/datum/apartment_content_store_result/result = commit_prepared(ckey_value, slot_index, authority_database, trusted_authority, prepared)
	qdel(prepared)
	return result

/// Consumes the prepared bytes verbatim. In particular, it cannot silently advance a stale payload's generation.
/datum/apartment_content_store/proc/commit_prepared(ckey_value, slot_index, datum/json_database/apartment_authority/authority_database, list/trusted_authority, datum/apartment_prepared_envelope/prepared)
	var/list/owner = normalized_owner(ckey_value, slot_index)
	if(!owner || !authority_database || authority_database.get_load_status() == JSON_DB_LOAD_INVALID)
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_INVALID_AUTHORITY)
	var/list/old_authority_backing = authority_database.get()
	var/list/old_authority = old_authority_backing?.Copy() || list()
	var/new_tenancy = is_sold_authority(old_authority, owner)
	if(length(old_authority) && !new_tenancy && !is_valid_authority(old_authority, owner))
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_INVALID_AUTHORITY)
	if(!islist(trusted_authority) || trusted_authority["owner_ckey"] != owner["ckey"] || trusted_authority["owner_slot_index"] != owner["slot"])
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_INVALID_AUTHORITY)
	if(!prepared?.success)
		return new /datum/apartment_content_store_result(FALSE, prepared?.reason || APARTMENT_CONTENT_STORE_MALFORMED)
	var/new_generation = max(old_authority["generation_counter"] || 0, old_authority["current_generation"] || 0) + 1
	if(prepared.owner_key != owner["key"] || prepared.generation != new_generation \
		|| !deep_compare_list(prepared.authority_basis, old_authority))
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_INVALID_AUTHORITY)
	var/encoded_content = prepared.encoded_bytes
	if(!istext(encoded_content) || prepared.byte_count != length(encoded_content) \
		|| prepared.byte_count > CONDO_APARTMENT_CONTENT_BYTE_CAP \
		|| prepared.bound_digest != hash_bound_bytes(owner["key"], encoded_content) \
		|| !is_valid_content(prepared.canonical_record, new_generation, owner["key"]) \
		|| encoded_content != json_encode(prepared.canonical_record, JSON_PRETTY_PRINT))
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_MALFORMED)

	var/main_path = content_path(owner["ckey"], owner["slot"])
	var/authority_file = authority_path(owner["ckey"], owner["slot"])
	if(!ensure_store_parent(main_path) || !ensure_store_parent(authority_file))
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_PROVISION_FAILED)
	var/staging_path = "[main_path].new"
	if(!verified_write(encoded_content, staging_path))
		if(fexists(staging_path))
			delete_file(staging_path)
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_STAGE_FAILED)
	var/list/staged_decoded = safe_json_decode(read_file(staging_path))
	if(!is_valid_content(staged_decoded, new_generation, owner["key"]))
		delete_file(staging_path)
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_STAGE_FAILED)
	var/new_digest = prepared.bound_digest

	var/old_main_contents
	if(old_authority["current_generation"] && !new_tenancy)
		var/list/old_candidate = read_authenticated_candidate(main_path, owner["key"], old_authority["current_generation"], old_authority["current_sha256"])
		if(!old_candidate)
			delete_file(staging_path)
			return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_CURRENT_INVALID)
		old_main_contents = old_candidate["raw"]
		var/backup_path = "[main_path].savebac"
		if(!verified_write(old_main_contents, backup_path) || !read_authenticated_candidate(backup_path, owner["key"], old_authority["current_generation"], old_authority["current_sha256"]))
			delete_file(staging_path)
			return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_BACKUP_FAILED)
	else if(!new_tenancy && fexists(main_path))
		delete_file(staging_path)
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_CURRENT_INVALID)

	var/list/committed_candidate
	if(verified_write(encoded_content, main_path))
		committed_candidate = read_authenticated_candidate(main_path, owner["key"], new_generation, new_digest)
	if(!committed_candidate)
		if(!isnull(old_main_contents))
			verified_write(old_main_contents, main_path)
		else if(fexists(main_path))
			delete_file(main_path)
		delete_file(staging_path)
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_MAIN_FAILED)

	var/list/new_authority = trusted_authority.Copy()
	new_authority["authority_schema_version"] = APARTMENT_AUTHORITY_SCHEMA_VERSION
	new_authority["owner_ckey"] = owner["ckey"]
	new_authority["owner_slot_index"] = owner["slot"]
	new_authority["previous_generation"] = new_tenancy ? null : old_authority["current_generation"]
	new_authority["previous_sha256"] = new_tenancy ? null : old_authority["current_sha256"]
	new_authority["generation_counter"] = new_generation
	new_authority["current_generation"] = new_generation
	new_authority["current_sha256"] = new_digest
	new_authority["last_verified_save_at"] = time2text(world.realtime, "YYYY-MM-DD hh:mm:ss")
	new_authority["last_verified_save_round_id"] = GLOB.round_id
	var/datum/json_database_write_result/authority_result = authority_database.replace_and_save(new_authority)
	if(!authority_result.success)
		if(!isnull(old_main_contents))
			verified_write(old_main_contents, main_path)
		else if(fexists(main_path))
			delete_file(main_path)
		delete_file(staging_path)
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_AUTHORITY_FAILED)
	delete_file(staging_path)
	// The caller may advance a live save state's authority binding only from the exact backing copy observed after
	// the verified write. Never reconstruct or recapture this publication in a later checkpoint phase.
	var/committed_load_status = authority_database.get_load_status()
	var/list/committed_authority = authority_database.get()?.Copy()
	if(committed_load_status == JSON_DB_LOAD_INVALID \
		|| !is_valid_authority(committed_authority, owner) \
		|| !deep_compare_list(committed_authority, new_authority))
		return new /datum/apartment_content_store_result(FALSE, APARTMENT_CONTENT_STORE_AUTHORITY_FAILED)
	return new /datum/apartment_content_store_result(
		TRUE,
		APARTMENT_CONTENT_STORE_SUCCESS,
		committed_candidate["content"],
		committed_authority,
		FALSE,
		authority_database,
		committed_load_status,
	)
