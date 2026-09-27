/// Broad opt-out persistence, with instance-owned fields and no adapter registration.
/obj/apartment_envelope_text_test
	var/saved_text = ""

/obj/apartment_envelope_text_test/get_save_vars()
	return list("saved_text")

/// Linear-memory fixture generation; repeat_string() appends once per character and is quadratic at 2 MiB.
/proc/apartment_test_padding(byte_count)
	var/padding = "x"
	while(length(padding) < byte_count)
		padding += padding
	return copytext(padding, 1, byte_count + 1)

/datum/unit_test/apartment_envelope_boundary
	abstract_type = /datum/unit_test/apartment_envelope_boundary
	parent_type = /datum/unit_test/apartment_lifecycle
	var/area/original_fixture_area
	var/area/misc/condo/fixture_area
	var/turf/fixture_turf
	var/datum/apartment_security_reporter/original_reporter
	var/datum/apartment_security_reporter/test_reporter
	var/list/security_summaries = list()

/datum/unit_test/apartment_envelope_boundary/proc/capture_security_summary(list/summary, notify_admins)
	security_summaries += list(summary)

/datum/unit_test/apartment_envelope_boundary/Destroy()
	if(test_reporter)
		if(SSapartments.security_reporter == test_reporter)
			SSapartments.security_reporter = original_reporter
		qdel(test_reporter)
	if(fixture_turf && fixture_area && fixture_turf.loc == fixture_area)
		fixture_turf.change_area(fixture_area, original_fixture_area)
	QDEL_NULL(fixture_area)
	return ..()

/// Independent expected encoding, deliberately not the production envelope builder.
/datum/unit_test/apartment_envelope_boundary/proc/envelope_bytes(list/record, generation)
	return json_encode(list(
		"schema_version" = 2,
		"generation" = generation,
		"owner_binding_sha256" = repeat_string(64, "0"),
		"objects" = record["objects"],
		"turfs" = record["turfs"],
		"environment" = record["environment"],
	), JSON_PRETTY_PRINT)

/datum/unit_test/apartment_envelope_boundary/proc/make_byte_fixture()
	var/list/fixture = make_live_escrow_slot("exact_bytes")
	if(!fixture)
		return null
	var/datum/district_slot/slot = fixture["slot"]
	var/datum/apartment_save_state/state = fixture["state"]
	fixture_turf = fixture["turf"]
	original_fixture_area = fixture_turf.loc
	fixture_area = new
	fixture_area.owner_ckey = state.owner_ckey
	fixture_area.owner_slot_index = state.owner_slot_index
	fixture_area.owning_slot = slot
	fixture_turf.change_area(original_fixture_area, fixture_area)
	var/list/obj/apartment_envelope_text_test/roots = list()
	for(var/index in 1 to 130)
		var/obj/apartment_envelope_text_test/root = new(fixture_turf)
		track_atom(root)
		root.saved_text = "x"
		roots += root
	var/datum/apartment_snapshot/snapshot = SSapartments.capture_apartment_snapshot(state.owner_ckey, state.owner_slot_index, slot)
	if(!snapshot)
		return null
	var/remaining_bytes = 2097152 - length(envelope_bytes(snapshot.as_record(), 2))
	for(var/obj/apartment_envelope_text_test/root as anything in roots)
		var/extra_bytes = min(16383, remaining_bytes)
		root.saved_text += apartment_test_padding(extra_bytes)
		remaining_bytes -= extra_bytes
	fixture["roots"] = roots
	fixture["padding_remaining"] = remaining_bytes
	qdel(snapshot)
	return fixture

/datum/unit_test/apartment_exact_envelope_snapshot_and_arrival
	parent_type = /datum/unit_test/apartment_envelope_boundary

/datum/unit_test/apartment_exact_envelope_snapshot_and_arrival/Run()
	var/list/fixture = make_byte_fixture()
	TEST_ASSERT(fixture, "Byte tests require a real governed apartment and authority.")
	TEST_ASSERT_EQUAL(fixture["padding_remaining"], 0, "Fill exactly the canonical 2 MiB envelope.")
	var/datum/district_slot/slot = fixture["slot"]
	var/datum/apartment_save_state/state = fixture["state"]
	var/list/obj/apartment_envelope_text_test/roots = fixture["roots"]
	var/obj/apartment_envelope_text_test/last_root = roots[length(roots)]
	var/datum/apartment_snapshot/at_cap = SSapartments.capture_apartment_snapshot(state.owner_ckey, state.owner_slot_index, slot)
	TEST_ASSERT(at_cap, "Exactly 2,097,152 canonical bytes must be saveable.")
	TEST_ASSERT_EQUAL(length(envelope_bytes(at_cap.as_record(), 2)), 2097152, "Count metadata and all three content sections.")
	var/datum/apartment_persistence_result/at_cap_admission = SSapartments.validate_apartment_admission(last_root, fixture_turf, fixture_turf)
	TEST_ASSERT(at_cap_admission.classification != APARTMENT_PERSIST_DENIED, "Admit an internal move at the exact cap.")
	last_root.saved_text += "x"
	var/datum/apartment_snapshot/over_cap = SSapartments.capture_apartment_snapshot(state.owner_ckey, state.owner_slot_index, slot)
	var/datum/apartment_persistence_result/over_cap_admission = SSapartments.validate_apartment_admission(last_root, fixture_turf, fixture_turf)
	if(over_cap)
		TEST_FAIL("2,097,153 envelope bytes must fail capture even when the three content sections fit.")
	TEST_ASSERT(over_cap_admission.classification == APARTMENT_PERSIST_DENIED, "Admission must reject the same over-cap graph.")
	TEST_ASSERT_EQUAL(over_cap_admission.reason, APARTMENT_CONTENT_STORE_OVERSIZED, "Live projection must preserve the prepared envelope's exact byte-denial reason.")
	qdel(at_cap)
	qdel(over_cap)

/datum/unit_test/apartment_exact_envelope_tile_preconsumption
	parent_type = /datum/unit_test/apartment_envelope_boundary

/datum/unit_test/apartment_exact_envelope_tile_preconsumption/Run()
	var/list/fixture = make_byte_fixture()
	TEST_ASSERT(fixture, "The tile-budget fixture needs a real apartment.")
	TEST_ASSERT_EQUAL(fixture["padding_remaining"], 0, "Begin exactly at the canonical cap.")
	var/obj/item/stack/tile/carpet/tiles = allocate(/obj/item/stack/tile/carpet, run_loc_floor_bottom_left, 2)
	var/before_amount = tiles.amount
	tiles.turf_dir = NORTH
	tiles.place_tile(fixture_turf, null)
	TEST_ASSERT_EQUAL(tiles.amount, before_amount, "An over-budget finish must be denied before consuming a tile.")
	TEST_ASSERT_EQUAL(fixture_turf.type, /turf/open/floor/plating/apartment_structural, "A rejected finish must leave the structural turf unchanged.")

/datum/apartment_content_store/unit_test/physical_counts
	var/list/writes = list()
	var/list/reads = list()
	var/list/deletes = list()

/datum/apartment_content_store/unit_test/physical_counts/write_file(contents, path)
	writes[path] = (writes[path] || 0) + 1
	return ..()

/datum/apartment_content_store/unit_test/physical_counts/read_file(path)
	reads[path] = (reads[path] || 0) + 1
	return ..()

/datum/apartment_content_store/unit_test/physical_counts/delete_file(path)
	deletes[path] = (deletes[path] || 0) + 1
	return ..()

/datum/json_database/apartment_authority/apartment_physical_counts
	var/list/writes = list()
	var/list/reads = list()
	var/list/deletes = list()

/datum/json_database/apartment_authority/apartment_physical_counts/write_file(contents, path)
	writes[path] = (writes[path] || 0) + 1
	return ..()

/datum/json_database/apartment_authority/apartment_physical_counts/read_file(path)
	reads[path] = (reads[path] || 0) + 1
	return ..()

/datum/json_database/apartment_authority/apartment_physical_counts/delete_file(path)
	deletes[path] = (deletes[path] || 0) + 1
	return ..()

/datum/unit_test/apartment_established_generation_physical_writes
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_established_generation_physical_writes/Run()
	qdel(store)
	var/datum/apartment_content_store/unit_test/physical_counts/counting_store = new("data/unit_tests/apartment_anti_grief/five_writes")
	store = counting_store
	var/datum/json_database/apartment_authority/initial_database = make_database("fivewrites", 1)
	tracked_databases -= initial_database
	qdel(initial_database)
	var/authority_path = store.authority_path("fivewrites", 1)
	var/content_path = store.content_path("fivewrites", 1)
	var/datum/json_database/apartment_authority/apartment_physical_counts/database = new(authority_path)
	tracked_databases += database
	var/datum/apartment_content_store_result/initial_commit = store.commit("fivewrites", 1, database, trusted_authority("fivewrites", 1), content_fixture("one"))
	TEST_ASSERT(initial_commit.success, "The physical I/O fixture must establish one verified generation.")
	TEST_ASSERT_EQUAL(length(counting_store.provisioned_paths), 2, "Both exact parent trees must be provisioned once.")
	counting_store.writes.Cut()
	database.writes.Cut()
	var/datum/apartment_prepared_envelope/prepared = store.prepare_canonical_envelope("fivewrites", 1, database.get(), content_fixture("two"))
	var/expected_bytes = prepared.encoded_bytes
	var/datum/apartment_content_store_result/committed = store.commit_prepared("fivewrites", 1, database, initial_commit.authority, prepared)
	TEST_ASSERT(committed.success, "An established changed generation must commit.")
	TEST_ASSERT_EQUAL(length(counting_store.writes), 3, "No directory probe may repeat for an established generation.")
	for(var/path in list("[content_path].new", "[content_path].savebac", content_path))
		TEST_ASSERT_EQUAL(counting_store.writes[path], 1, "Each content protocol path must be written exactly once.")
	TEST_ASSERT_EQUAL(length(database.writes), 2, "Authority publication must write only backup and main.")
	TEST_ASSERT_EQUAL(database.writes["[authority_path].savebac"], 1, "Authority backup is one physical write.")
	TEST_ASSERT_EQUAL(database.writes[authority_path], 1, "Authority main is one physical write.")
	TEST_ASSERT_EQUAL(file2text(content_path), expected_bytes, "The physical main must contain the prepared bytes verbatim.")
	qdel(initial_commit)
	qdel(committed)
	qdel(prepared)

/datum/unit_test/apartment_envelope_rejection_has_zero_io
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_envelope_rejection_has_zero_io/Run()
	qdel(store)
	var/datum/apartment_content_store/unit_test/physical_counts/counting_store = new("data/unit_tests/apartment_anti_grief/envelope_counts")
	store = counting_store
	var/datum/json_database/apartment_authority/database = make_database("envelopecount", 1)
	var/list/record = list("objects" = list(), "turfs" = list(), "environment" = list("padding" = apartment_test_padding(2097153)))
	var/datum/apartment_content_store_result/result = store.commit("envelopecount", 1, database, trusted_authority("envelopecount", 1), record)
	TEST_ASSERT(!result.success && result.reason == APARTMENT_CONTENT_STORE_OVERSIZED, "An oversized envelope must return the typed denial.")
	TEST_ASSERT_EQUAL(length(counting_store.writes), 0, "Byte denial must perform no content, authority, or provisioning writes.")

/datum/unit_test/apartment_prepared_envelope_contract
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_prepared_envelope_contract/Run()
	TEST_ASSERT(hascall(store, "prepare_canonical_envelope"), "The store must expose one pure exact-envelope preparation operation.")
	var/list/record = list("objects" = list(), "turfs" = list(), "environment" = list("label" = "é"))
	var/datum/prepared = call(store, "prepare_canonical_envelope")("preparedowner", 1, list(), record)
	TEST_ASSERT(prepared.vars["success"], "A valid multibyte record must prepare without a database or filesystem.")
	var/list/canonical = prepared.vars["canonical_record"]
	var/bytes = prepared.vars["encoded_bytes"]
	TEST_ASSERT_EQUAL(bytes, json_encode(canonical, JSON_PRETTY_PRINT), "Preparation must retain the exact complete canonical bytes.")
	TEST_ASSERT_EQUAL(prepared.vars["byte_count"], length(bytes), "Measure UTF-8 bytes, not display characters.")
	var/multibyte_input = record["environment"]["label"]
	TEST_ASSERT(length(multibyte_input) > length_char(multibyte_input), "The fixture must actually contain multibyte UTF-8 before canonical JSON escaping.")
	var/datum/second = call(store, "prepare_canonical_envelope")("preparedowner", 1, list("current_generation" = 1, "generation_counter" = 1), record)
	TEST_ASSERT_EQUAL(prepared.vars["content_fingerprint"], second.vars["content_fingerprint"], "Content fingerprints must not change merely because generation advances.")
	record["environment"]["label"] = "changed after prepare"
	TEST_ASSERT_EQUAL(prepared.vars["encoded_bytes"], bytes, "Caller mutation must not alter the prepared payload.")
	TEST_ASSERT_EQUAL(canonical["environment"]["label"], "é", "Preparation must detach the entire nested graph from caller-owned lists.")
	qdel(prepared)
	qdel(second)

/datum/unit_test/apartment_prepared_stale_basis_writes_nothing
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_prepared_stale_basis_writes_nothing/Run()
	TEST_ASSERT(hascall(store, "prepare_canonical_envelope") && hascall(store, "commit_prepared"), "Prepared commit must compare the captured authority basis before I/O.")
	qdel(store)
	var/datum/apartment_content_store/unit_test/physical_counts/counting_store = new("data/unit_tests/apartment_anti_grief/prepared_stale")
	store = counting_store
	var/datum/json_database/apartment_authority/database = make_database("preparedstale", 1)
	var/list/authority = trusted_authority("preparedstale", 1)
	var/datum/apartment_content_store_result/first = store.commit("preparedstale", 1, database, authority, content_fixture("first"))
	TEST_ASSERT(first.success, "The stale-basis fixture must commit generation one.")
	var/datum/prepared = call(store, "prepare_canonical_envelope")("preparedstale", 1, database.get(), content_fixture("prepared"))
	var/datum/apartment_content_store_result/other = store.commit("preparedstale", 1, database, first.authority, content_fixture("concurrent"))
	TEST_ASSERT(other.success, "Another complete commit must advance the authoritative basis.")
	counting_store.writes.Cut()
	var/datum/apartment_content_store_result/stale = call(store, "commit_prepared")("preparedstale", 1, database, other.authority, prepared)
	TEST_ASSERT(!stale.success, "A prepared prior generation cannot be silently re-encoded as the next generation.")
	TEST_ASSERT_EQUAL(length(counting_store.writes), 0, "A stale basis must reject before every physical write, including provisioning.")
	qdel(first)
	qdel(other)
	qdel(stale)
	qdel(prepared)

/datum/unit_test/apartment_exact_envelope_restore_preflight
	parent_type = /datum/unit_test/apartment_envelope_boundary

/datum/unit_test/apartment_exact_envelope_restore_preflight/Run()
	var/list/fixture = make_byte_fixture()
	TEST_ASSERT(fixture, "Restore boundary tests require real governed bounds and the exact canonical byte fixture.")
	original_reporter = SSapartments.security_reporter
	test_reporter = new(CALLBACK(src, TYPE_PROC_REF(/datum/unit_test/apartment_envelope_boundary, capture_security_summary)))
	SSapartments.security_reporter = test_reporter
	var/datum/district_slot/slot = fixture["slot"]
	var/datum/apartment_save_state/state = fixture["state"]
	var/datum/apartment_snapshot/snapshot = SSapartments.capture_apartment_snapshot(state.owner_ckey, state.owner_slot_index, slot)
	TEST_ASSERT(snapshot, "The exact-cap snapshot must remain valid.")
	var/list/record = snapshot.as_record()
	record["owner_ckey"] = state.owner_ckey
	record["owner_slot_index"] = state.owner_slot_index
	record["contents_version"] = 2
	var/datum/apartment_restore_plan/at_cap = SSapartments.build_apartment_restore_plan(slot, record)
	TEST_ASSERT(at_cap, "Strict restore must accept the same exact 2,097,152-byte canonical graph.")
	// Change only one encoded string byte, preserving every structural/type/field bound.
	var/list/last_entry = record["objects"][length(record["objects"])]
	var/saved_value = last_entry["vars"]["saved_text"]
	TEST_ASSERT(istext(saved_value), "The fixture must retain the actual canonical scalar text field.")
	last_entry["vars"]["saved_text"] = "[saved_value]x"
	TEST_ASSERT_EQUAL(length(envelope_bytes(record, 2)), 2097153, "The hostile restore differs by exactly one full-envelope byte.")
	var/datum/apartment_restore_plan/over_cap = SSapartments.build_apartment_restore_plan(slot, record)
	TEST_ASSERT_NULL(over_cap, "Over-cap restore must reject before any constructor or template clearing.")
	TEST_ASSERT_EQUAL(length(security_summaries), 1, "The actual restore rejection must emit one structured action summary.")
	var/list/summary = security_summaries[1]
	TEST_ASSERT_EQUAL(summary["action"], "restore", "The live rejection must retain its actual action boundary.")
	TEST_ASSERT_EQUAL(summary["counts"]["byte_cap"], 1, "The live byte denial must retain its typed reason.")
	qdel(at_cap)
	qdel(snapshot)
