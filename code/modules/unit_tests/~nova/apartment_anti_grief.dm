#define APARTMENT_JSON_TEST_MAX_BYTES 32

GLOBAL_LIST_EMPTY(apartment_task8_lifecycle_events)
GLOBAL_VAR_INIT(apartment_task8_lifecycle_event_sequence, 0)
GLOBAL_VAR_INIT(apartment_task8_lifecycle_operation_sequence, 0)

/// Task-local, observation-only evidence for the cleanup/status gate. The stream is deliberately scalar: callers
/// capture identities before release or qdel, and the runner correlates the same values through terminal cleanup.
/proc/apartment_task8_next_operation_id(prefix = "operation")
	return "[prefix]-[++GLOB.apartment_task8_lifecycle_operation_sequence]"

/proc/apartment_task8_event_scalar(value, fallback = "null")
	if(isnull(value))
		return fallback
	var/text = "[value]"
	text = replacetext(text, ";", "%3B")
	text = replacetext(text, "\n", "%0A")
	text = replacetext(text, ascii2text(13), "%0D")
	return text

/proc/apartment_task8_event_run_id()
	var/static/run_id
	if(run_id)
		return run_id
	run_id = world.params?["task8-run-id"]
	if(!run_id)
		run_id = "world-[world.realtime]-[world.time]"
	return apartment_task8_event_scalar(run_id, "unknown")

/proc/apartment_task8_footprint_hash(list/turf/footprint)
	if(!islist(footprint) || !length(footprint))
		return null
	var/list/coordinates = list()
	for(var/turf/current as anything in footprint)
		if(!current)
			return null
		coordinates += "[current.x],[current.y],[current.z]"
	return rustg_hash_string(RUSTG_HASH_SHA256, coordinates.Join("|"))

/proc/apartment_task8_reservation_identity(datum/turf_reservation/reservation)
	if(!reservation)
		return null
	var/turf/bottom_left = reservation.bottom_left_turfs?[1]
	return "[REF(reservation)]@[bottom_left?.x],[bottom_left?.y],[bottom_left?.z]"

/proc/apartment_task8_emit_event(
	owner_kind,
	test_path,
	operation_id,
	kind,
	identity,
	footprint_hash,
	event,
	reason,
	expected_fault,
	assertions,
)
	var/path_text = isnull(test_path) ? "null" : "[test_path]"
	var/line = "TASK8_EVENT;Schema=1;RunId=[apartment_task8_event_run_id()];Sequence=[++GLOB.apartment_task8_lifecycle_event_sequence]"
	line += ";OwnerKind=[apartment_task8_event_scalar(owner_kind)]"
	line += ";TestPath=[apartment_task8_event_scalar(path_text)]"
	line += ";OperationId=[apartment_task8_event_scalar(operation_id)]"
	line += ";Kind=[apartment_task8_event_scalar(kind)]"
	line += ";Identity=[apartment_task8_event_scalar(identity)]"
	line += ";FootprintHash=[apartment_task8_event_scalar(footprint_hash)]"
	line += ";Event=[apartment_task8_event_scalar(event)]"
	line += ";Reason=[apartment_task8_event_scalar(reason)]"
	line += ";ExpectedFault=[apartment_task8_event_scalar(expected_fault)]"
	line += ";Assertions=[apartment_task8_event_scalar(assertions)]"
	log_runtime(line)
	GLOB.apartment_task8_lifecycle_events += list(list(
		"run_id" = apartment_task8_event_run_id(),
		"sequence" = GLOB.apartment_task8_lifecycle_event_sequence,
		"owner_kind" = owner_kind,
		"test_path" = path_text,
		"operation_id" = operation_id,
		"kind" = kind,
		"identity" = identity,
		"footprint_hash" = footprint_hash,
		"event" = event,
		"reason" = reason,
		"expected_fault" = expected_fault,
		"assertions" = assertions,
	))

/proc/apartment_task8_emit_final_witness()
	var/terminal_fixture_count = 0
	for(var/list/event as anything in GLOB.apartment_task8_lifecycle_events)
		if(event["owner_kind"] == "unit_test" && event["event"] == "terminal" && event["test_path"] != "null")
			terminal_fixture_count++
	apartment_task8_emit_event(
		"unit_test",
		null,
		apartment_task8_next_operation_id("final"),
		"pool",
		"run",
		null,
		"terminal",
		"final_witness",
		null,
		"final=true,fixture_terminals=[terminal_fixture_count]",
	)

/datum/apartment_json_test_probe
	var/list/read_counts = list()
	var/list/oversized_read_counts = list()
	var/list/write_counts = list()
	var/list/delete_counts = list()
	var/list/failure_contexts = list()

/datum/json_database/apartment_authority/apartment_anti_grief_test
	var/datum/apartment_json_test_probe/probe
	var/main_path
	var/backup_path
	var/failure_mode
	var/main_write_attempts = 0
	var/configured_max_input_bytes

/datum/json_database/apartment_authority/apartment_anti_grief_test/New(filepath, max_input_bytes, datum/apartment_json_test_probe/probe)
	src.probe = probe
	main_path = filepath
	backup_path = "[filepath].savebac"
	configured_max_input_bytes = max_input_bytes
	return ..(filepath, max_input_bytes)

/datum/json_database/apartment_authority/apartment_anti_grief_test/input_size(path)
	return length(file(path))

/datum/json_database/apartment_authority/apartment_anti_grief_test/read_file(path)
	probe.read_counts[path] = (probe.read_counts[path] || 0) + 1
	if(!isnull(configured_max_input_bytes) && input_size(path) > configured_max_input_bytes)
		probe.oversized_read_counts[path] = (probe.oversized_read_counts[path] || 0) + 1
	if(path == main_path && failure_mode == "readback" && main_write_attempts == 1)
		return null
	return ..()

/datum/json_database/apartment_authority/apartment_anti_grief_test/write_file(contents, path)
	probe.write_counts[path] = (probe.write_counts[path] || 0) + 1
	if(path == backup_path && failure_mode == "backup")
		rustg_file_write("not json", path)
		return "forced backup write failure"
	if(path == main_path)
		main_write_attempts++
		if(failure_mode == "main" && main_write_attempts == 1)
			rustg_file_write("{\"partial\":true}", path)
			return "forced main write failure"
		if(failure_mode == "restore")
			rustg_file_write("{\"partial\":true}", path)
			return "forced main and restore write failure"
		if(failure_mode == "invalid" && main_write_attempts == 1)
			return rustg_file_write("not json", path)
		if(failure_mode == "mismatch" && main_write_attempts == 1)
			return rustg_file_write("{\"different\":true}", path)
	return ..()

/datum/json_database/apartment_authority/apartment_anti_grief_test/report_save_failure(datum/json_database_write_result/result, context)
	probe.failure_contexts += "[context]:[result.reason]"

/datum/json_database/apartment_anti_grief_delete_test
	var/datum/apartment_json_test_probe/probe

/datum/json_database/apartment_anti_grief_delete_test/New(filepath, datum/apartment_json_test_probe/probe)
	src.probe = probe
	return ..(filepath)

/datum/json_database/apartment_anti_grief_delete_test/delete_file(path)
	probe.delete_counts[path] = (probe.delete_counts[path] || 0) + 1
	return FALSE

/datum/unit_test/apartment_json_database
	abstract_type = /datum/unit_test/apartment_json_database
	var/list/tracked_databases
	var/list/tracked_paths

/datum/unit_test/apartment_json_database/New()
	tracked_databases = list()
	tracked_paths = list()
	return ..()

/datum/unit_test/apartment_json_database/Destroy()
	QDEL_LIST(tracked_databases)
	for(var/path in tracked_paths)
		fdel(path)
		fdel("[path].savebac")
		fdel("[path].new")
	return ..()

/datum/unit_test/apartment_json_database/proc/test_path(suffix)
	var/path = "data/unit_tests/apartment_anti_grief/[suffix].json"
	tracked_paths |= path
	fdel(path)
	fdel("[path].savebac")
	fdel("[path].new")
	return path

/datum/unit_test/apartment_json_database/proc/track_database(datum/json_database/database)
	tracked_databases += database
	return database

/datum/unit_test/apartment_json_database/proc/destroy_database(datum/json_database/database)
	tracked_databases -= database
	qdel(database)

/datum/unit_test/apartment_json_database/proc/make_apartment_database(filepath, max_input_bytes = 1024, datum/apartment_json_test_probe/probe)
	probe ||= new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/database = new(filepath, max_input_bytes, probe)
	return track_database(database)

/datum/unit_test/apartment_json_database_scheduler
	parent_type = /datum/unit_test/apartment_json_database

/datum/unit_test/apartment_json_database_scheduler/Run()
	var/filepath = test_path("scheduler")
	var/datum/apartment_json_test_probe/probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/database = make_apartment_database(filepath, 1024, probe)

	database.set_key("first", "one")
	database.set_key("second", "two")
	sleep(1 SECONDS)
	TEST_ASSERT_EQUAL(probe.write_counts[filepath], 1, "Two mutations in one tick must coalesce into one disk write.")

	database.set_key("third", "three")
	var/datum/json_database_write_result/result = database.save_now()
	TEST_ASSERT(result.success && result.reason == JSON_DB_WRITE_SUCCESS, "save_now() must synchronously return one successful typed result.")
	var/write_count_after_save_now = probe.write_counts[filepath]
	var/sentinel = "{\"stale_callback\":true}"
	rustg_file_write(sentinel, filepath)
	sleep(1 SECONDS)
	TEST_ASSERT_EQUAL(probe.write_counts[filepath], write_count_after_save_now, "save_now() must cancel the older queued callback.")
	TEST_ASSERT_EQUAL(file2text(filepath), sentinel, "A stale queued callback must not rewrite the file after save_now().")

/datum/unit_test/apartment_json_database_destroy_flush
	parent_type = /datum/unit_test/apartment_json_database

/datum/unit_test/apartment_json_database_destroy_flush/Run()
	var/filepath = test_path("destroy_flush")
	var/datum/apartment_json_test_probe/probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/database = make_apartment_database(filepath, 1024, probe)
	database.set_key("flush", "once")
	destroy_database(database)
	TEST_ASSERT_EQUAL(probe.write_counts[filepath], 1, "Destroying a queued database must synchronously write exactly once.")
	TEST_ASSERT(!isnull(safe_json_decode(file2text(filepath))), "The destruction flush must leave valid JSON on disk.")
	sleep(1 SECONDS)
	TEST_ASSERT_EQUAL(probe.write_counts[filepath], 1, "Destroying a queued database must cancel its pending callback.")

/datum/unit_test/apartment_json_database_load_policy
	parent_type = /datum/unit_test/apartment_json_database

/datum/unit_test/apartment_json_database_load_policy/Run()
	var/new_path = test_path("load_new")
	var/datum/json_database/new_database = make_apartment_database(new_path, APARTMENT_JSON_TEST_MAX_BYTES)
	TEST_ASSERT_EQUAL(new_database.get_load_status(), JSON_DB_LOAD_NEW, "A genuinely missing file must report NEW.")

	var/main_path = test_path("load_main")
	rustg_file_write("{\"source\":\"main\"}", main_path)
	var/datum/json_database/main_database = make_apartment_database(main_path, APARTMENT_JSON_TEST_MAX_BYTES)
	TEST_ASSERT_EQUAL(main_database.get_load_status(), JSON_DB_LOAD_MAIN, "A valid bounded main file must report MAIN.")

	var/backup_path = test_path("load_backup")
	var/oversized = "{\"oversized\":\"this text exceeds the small test limit\"}"
	rustg_file_write(oversized, backup_path)
	rustg_file_write("{\"source\":\"backup\"}", "[backup_path].savebac")
	var/datum/apartment_json_test_probe/backup_probe = new
	var/datum/json_database/backup_database = make_apartment_database(backup_path, APARTMENT_JSON_TEST_MAX_BYTES, backup_probe)
	TEST_ASSERT_EQUAL(backup_database.get_load_status(), JSON_DB_LOAD_BACKUP, "An oversized main with a bounded valid backup must report BACKUP.")
	TEST_ASSERT_EQUAL(backup_database.get_key("source"), "backup", "Recovery must load the bounded backup generation.")
	TEST_ASSERT_EQUAL(backup_probe.oversized_read_counts[backup_path] || 0, 0, "An oversized main must be rejected before file2text() reads it.")

	var/invalid_path = test_path("load_invalid")
	rustg_file_write(oversized, invalid_path)
	rustg_file_write(oversized, "[invalid_path].savebac")
	var/datum/apartment_json_test_probe/invalid_probe = new
	var/datum/json_database/invalid_database = make_apartment_database(invalid_path, APARTMENT_JSON_TEST_MAX_BYTES, invalid_probe)
	TEST_ASSERT_EQUAL(invalid_database.get_load_status(), JSON_DB_LOAD_INVALID, "Oversized main and backup files must report INVALID, not NEW.")
	TEST_ASSERT_EQUAL(invalid_probe.oversized_read_counts[invalid_path] || 0, 0, "An oversized main must not be read into memory.")
	TEST_ASSERT_EQUAL(invalid_probe.oversized_read_counts["[invalid_path].savebac"] || 0, 0, "An oversized backup must not be read into memory.")

/datum/unit_test/apartment_json_database_backup_policy
	parent_type = /datum/unit_test/apartment_json_database

/datum/unit_test/apartment_json_database_backup_policy/Run()
	var/default_path = test_path("backup_default")
	rustg_file_write("{\"generation\":\"old\"}", default_path)
	var/datum/json_database/default_database = track_database(new /datum/json_database(default_path))
	default_database.set_key("generation", "new")
	var/datum/json_database_write_result/default_result = default_database.save_now()
	TEST_ASSERT(default_result.success && default_result.reason == JSON_DB_WRITE_SUCCESS, "The default database save must succeed.")
	TEST_ASSERT(!fexists("[default_path].savebac"), "Default JSON database callers must retain delete-after-success behavior.")
	TEST_ASSERT(!default_result.backup_recovery_available, "A deleted default backup must not be reported as available.")

	var/retained_path = test_path("backup_retained")
	rustg_file_write("{\"generation\":\"old\"}", retained_path)
	var/datum/json_database/retained_database = make_apartment_database(retained_path)
	retained_database.set_key("generation", "new")
	var/datum/json_database_write_result/retained_result = retained_database.save_now()
	TEST_ASSERT(retained_result.success && retained_result.reason == JSON_DB_WRITE_SUCCESS, "The apartment authority save must succeed.")
	TEST_ASSERT_EQUAL(file2text("[retained_path].savebac"), "{\"generation\":\"old\"}", "Apartment authority saves must retain the prior verified generation.")
	TEST_ASSERT(retained_result.backup_recovery_available, "A retained verified backup must be reported as available.")

/datum/unit_test/apartment_json_database_write_failures
	parent_type = /datum/unit_test/apartment_json_database

/datum/unit_test/apartment_json_database_write_failures/Run()
	var/list/cases = list(
		"backup" = JSON_DB_WRITE_BACKUP,
		"main" = JSON_DB_WRITE_MAIN,
		"readback" = JSON_DB_WRITE_READBACK,
		"invalid" = JSON_DB_WRITE_INVALID_JSON,
		"mismatch" = JSON_DB_WRITE_CONTENT_MISMATCH,
	)
	for(var/mode in cases)
		var/filepath = test_path("failure_[mode]")
		rustg_file_write("{\"generation\":\"old\"}", filepath)
		var/datum/apartment_json_test_probe/probe = new
		var/datum/json_database/apartment_authority/apartment_anti_grief_test/database = make_apartment_database(filepath, 1024, probe)
		database.failure_mode = mode
		var/datum/json_database_write_result/result = database.replace_and_save(list("generation" = "new"))
		TEST_ASSERT(!result.success && result.reason == cases[mode], "[mode] must return its exact typed failure reason.")
		TEST_ASSERT_EQUAL(file2text(filepath), "{\"generation\":\"old\"}", "[mode] must restore the verified main generation.")
		TEST_ASSERT_EQUAL(database.get_key("generation"), "old", "[mode] must roll back the in-memory transaction.")
		TEST_ASSERT(result.backup_recovery_available == (mode != "backup"), "[mode] must report only a currently verified backup.")

/datum/unit_test/apartment_json_database_backup_damage
	parent_type = /datum/unit_test/apartment_json_database

/datum/unit_test/apartment_json_database_backup_damage/Run()
	var/filepath = test_path("backup_damage")
	rustg_file_write("{\"generation\":\"zero\"}", filepath)
	var/datum/apartment_json_test_probe/probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/database = make_apartment_database(filepath, 1024, probe)
	var/datum/json_database_write_result/first_result = database.replace_and_save(list("generation" = "one"))
	TEST_ASSERT(first_result.success && first_result.backup_recovery_available, "The first save must establish a verified retained backup.")
	database.failure_mode = "backup"
	var/datum/json_database_write_result/failed_result = database.replace_and_save(list("generation" = "two"))
	TEST_ASSERT(!failed_result.success && failed_result.reason == JSON_DB_WRITE_BACKUP, "A partial backup overwrite must return BACKUP failure.")
	TEST_ASSERT(!failed_result.backup_recovery_available, "A partially damaged backup must revoke prior recovery availability.")
	TEST_ASSERT_EQUAL(file2text(filepath), json_encode(list("generation" = "one"), JSON_PRETTY_PRINT), "Backup failure must leave the verified main generation untouched.")
	TEST_ASSERT_EQUAL(database.get_key("generation"), "one", "Backup failure must roll back the cached transaction.")

/datum/unit_test/apartment_json_database_restore_and_delete_failures
	parent_type = /datum/unit_test/apartment_json_database

/datum/unit_test/apartment_json_database_restore_and_delete_failures/Run()
	var/restore_path = test_path("restore_failure")
	rustg_file_write("{\"generation\":\"old\"}", restore_path)
	var/datum/apartment_json_test_probe/restore_probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/restore_database = make_apartment_database(restore_path, 1024, restore_probe)
	restore_database.failure_mode = "restore"
	var/datum/json_database_write_result/restore_result = restore_database.replace_and_save(list("generation" = "new"))
	TEST_ASSERT(!restore_result.success && restore_result.reason == JSON_DB_WRITE_MAIN, "A main-and-restore failure must preserve the primary MAIN reason.")
	TEST_ASSERT(restore_result.backup_recovery_available, "A failed main restoration must still report the separately verified backup.")
	TEST_ASSERT_EQUAL(file2text("[restore_path].savebac"), "{\"generation\":\"old\"}", "A failed main restoration must preserve the verified backup bytes.")
	TEST_ASSERT_EQUAL(restore_database.get_key("generation"), "old", "A failed restoration must roll back cached authority data.")

	var/delete_path = test_path("delete_failure")
	rustg_file_write("{\"generation\":\"old\"}", delete_path)
	var/datum/apartment_json_test_probe/delete_probe = new
	var/datum/json_database/apartment_anti_grief_delete_test/delete_database = new(delete_path, delete_probe)
	track_database(delete_database)
	delete_database.set_key("generation", "new")
	var/datum/json_database_write_result/delete_result = delete_database.save_now()
	TEST_ASSERT(delete_result.success, "A verified main write remains successful when only default-backup cleanup fails.")
	TEST_ASSERT_EQUAL(delete_probe.delete_counts["[delete_path].savebac"], 1, "Default backup cleanup must attempt exactly one deletion.")
	TEST_ASSERT(delete_result.backup_recovery_available, "A verified backup left by failed cleanup must remain reported as available.")
	TEST_ASSERT_EQUAL(file2text("[delete_path].savebac"), "{\"generation\":\"old\"}", "Failed cleanup must not misreport or corrupt the remaining backup.")

/datum/unit_test/apartment_json_database_async_failures
	parent_type = /datum/unit_test/apartment_json_database

/datum/unit_test/apartment_json_database_async_failures/Run()
	var/queued_path = test_path("queued_failure")
	rustg_file_write("{\"generation\":\"old\"}", queued_path)
	var/datum/apartment_json_test_probe/queued_probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/queued_database = make_apartment_database(queued_path, 1024, queued_probe)
	queued_database.failure_mode = "main"
	queued_database.set_key("generation", "new")
	sleep(1 SECONDS)
	TEST_ASSERT_EQUAL(length(queued_probe.failure_contexts), 1, "A queued failure must be reported exactly once without crashing.")
	TEST_ASSERT(findtext(queued_probe.failure_contexts[1], "queued:"), "A queued failure report must identify its context.")
	TEST_ASSERT_EQUAL(file2text(queued_path), "{\"generation\":\"old\"}", "A queued failure must restore the verified main generation.")

	var/destroy_path = test_path("destroy_failure")
	rustg_file_write("{\"generation\":\"old\"}", destroy_path)
	var/datum/apartment_json_test_probe/destroy_probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/destroyed_database = make_apartment_database(destroy_path, 1024, destroy_probe)
	destroyed_database.failure_mode = "main"
	destroyed_database.set_key("generation", "new")
	destroy_database(destroyed_database)
	TEST_ASSERT_EQUAL(length(destroy_probe.failure_contexts), 1, "A destruction flush failure must be reported exactly once without crashing.")
	TEST_ASSERT(findtext(destroy_probe.failure_contexts[1], "destroy:"), "A destruction failure report must identify its context.")

/datum/unit_test/apartment_json_database_transaction_cancels_timer
	parent_type = /datum/unit_test/apartment_json_database

/datum/unit_test/apartment_json_database_transaction_cancels_timer/Run()
	var/filepath = test_path("transaction_timer")
	rustg_file_write("{\"generation\":\"old\"}", filepath)
	var/datum/apartment_json_test_probe/probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/database = make_apartment_database(filepath, 1024, probe)
	database.set_key("queued", "value")
	var/datum/json_database_write_result/result = database.replace_and_save(list("generation" = "new"))
	TEST_ASSERT(result.success, "The transactional replacement must save synchronously.")
	var/write_count_after_transaction = probe.write_counts[filepath]
	var/sentinel = "{\"transaction_stale\":true}"
	rustg_file_write(sentinel, filepath)
	sleep(1 SECONDS)
	TEST_ASSERT_EQUAL(probe.write_counts[filepath], write_count_after_transaction, "Transactional replacement must cancel the older queued callback.")
	TEST_ASSERT_EQUAL(file2text(filepath), sentinel, "No stale callback may rewrite the file after a transaction returns.")

#undef APARTMENT_JSON_TEST_MAX_BYTES

/datum/apartment_content_store/unit_test
	var/root_path

/datum/apartment_content_store/unit_test/New(root_path)
	src.root_path = root_path

/datum/apartment_content_store/unit_test/authority_path(ckey_value, slot_index)
	var/list/owner = normalized_owner(ckey_value, slot_index)
	return owner ? "[root_path]/authority/[owner["ckey"]]-[owner["slot"]].json" : null

/datum/apartment_content_store/unit_test/content_path(ckey_value, slot_index)
	var/list/owner = normalized_owner(ckey_value, slot_index)
	return owner ? "[root_path]/content/[owner["ckey"]]-[owner["slot"]].json" : null

/// Failure injection for the unload checkpoint tests. The production commit protocol still owns staging,
/// authentication, rollback, and authority replacement; only the requested filesystem operation is failed.
/datum/apartment_content_store/unit_test/apartment_unload
	var/failure_mode
	var/content_main_path
	var/content_main_write_attempts = 0
	/// Optional one-shot interleaving seam for a coordinator test. Initial fixture commits leave this null; the test
	/// arms it only immediately before the real unload checkpoint begins.
	var/datum/callback/during_next_write

/datum/apartment_content_store/unit_test/apartment_unload/write_file(contents, path)
	var/datum/callback/write_callback = during_next_write
	if(write_callback)
		during_next_write = null
		write_callback.Invoke()
	if(path == "[content_main_path].new" && failure_mode == "content_stage")
		return "forced content staging write failure"
	if(path == content_main_path)
		content_main_write_attempts++
		if(failure_mode == "content_main" && content_main_write_attempts == 1)
			return "forced content main write failure"
	return ..()

/datum/apartment_content_store/unit_test/apartment_unload/read_file(path)
	if(path == content_main_path && failure_mode == "content_readback" && content_main_write_attempts == 1)
		return null
	return ..()

/datum/apartment_content_store/unit_test/apartment_unload/Destroy()
	during_next_write = null
	return ..()

/datum/unit_test/apartment_authenticated_content_store
	abstract_type = /datum/unit_test/apartment_authenticated_content_store
	var/datum/apartment_content_store/unit_test/store
	var/list/tracked_databases
	var/list/tracked_paths

/datum/unit_test/apartment_authenticated_content_store/New()
	tracked_databases = list()
	tracked_paths = list()
	store = new("data/unit_tests/apartment_anti_grief/content_store")
	return ..()

/datum/unit_test/apartment_authenticated_content_store/Destroy()
	QDEL_LIST(tracked_databases)
	for(var/path in tracked_paths)
		fdel(path)
		fdel("[path].savebac")
		fdel("[path].new")
	QDEL_NULL(store)
	return ..()

/datum/unit_test/apartment_authenticated_content_store/proc/make_database(owner_ckey, slot_index)
	var/authority_path = store.authority_path(owner_ckey, slot_index)
	var/content_path = store.content_path(owner_ckey, slot_index)
	tracked_paths |= authority_path
	tracked_paths |= content_path
	fdel(authority_path)
	fdel("[authority_path].savebac")
	fdel(content_path)
	fdel("[content_path].savebac")
	fdel("[content_path].new")
	var/datum/json_database/apartment_authority/database = new(authority_path)
	tracked_databases += database
	return database

/datum/unit_test/apartment_authenticated_content_store/proc/trusted_authority(owner_ckey, slot_index)
	return list(
		"authority_schema_version" = APARTMENT_AUTHORITY_SCHEMA_VERSION,
		"owner_ckey" = owner_ckey,
		"owner_slot_index" = slot_index,
		"owner_display_name" = "Store Test",
		"template_key" = "trusted-template",
		"base_price" = 500,
		"purchase_price_paid" = 500,
		"acquired_at" = "2026-08-30 00:00:00",
		"acquired_round_id" = "unit-test",
		"has_saved_contents" = FALSE,
	)

/datum/unit_test/apartment_authenticated_content_store/proc/content_fixture(label)
	return list(
		"objects" = list(list("type" = "/obj/item", "dir" = SOUTH, "offset_x" = 1, "offset_y" = 1, "vars" = list("name" = label))),
		"turfs" = list(),
		APARTMENT_RECORD_ENVIRONMENT = list("label" = label),
	)

/datum/unit_test/apartment_content_owner_binding_and_tamper
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_content_owner_binding_and_tamper/Run()
	var/datum/json_database/apartment_authority/first_database = make_database("storetest", 1)
	var/datum/json_database/apartment_authority/second_database = make_database("storetest", 2)
	var/list/same_content = content_fixture("same")
	var/datum/apartment_content_store_result/first_commit = store.commit("storetest", 1, first_database, trusted_authority("storetest", 1), same_content)
	var/datum/apartment_content_store_result/second_commit = store.commit("storetest", 2, second_database, trusted_authority("storetest", 2), same_content)
	TEST_ASSERT(first_commit.success && second_commit.success, "Two initial authenticated commits must succeed.")
	TEST_ASSERT(first_commit.authority["current_sha256"] != second_commit.authority["current_sha256"], "Identical bytes in different owner slots must have different owner-bound digests.")

	var/first_path = store.content_path("storetest", 1)
	var/second_path = store.content_path("storetest", 2)
	var/first_raw = file2text(first_path)
	var/second_raw = file2text(second_path)
	var/datum/apartment_content_store_result/initial_load = store.load_authenticated("storetest", 1, first_database)
	TEST_ASSERT(initial_load.success, "The committed first generation must authenticate.")

	rustg_file_write(second_raw, first_path)
	var/datum/apartment_content_store_result/swapped = store.load_authenticated("storetest", 1, first_database)
	TEST_ASSERT(!swapped.success, "Swapping another slot's valid content file must fail owner-bound authentication.")
	rustg_file_write("[first_raw] ", first_path)
	var/datum/apartment_content_store_result/whitespace_tamper = store.load_authenticated("storetest", 1, first_database)
	TEST_ASSERT(!whitespace_tamper.success, "A one-byte whitespace edit must fail exact-byte authentication.")
	var/object_tampered_raw = replacetext(first_raw, "\"name\": \"same\"", "\"name\": \"changed\"")
	TEST_ASSERT(object_tampered_raw != first_raw, "The object-state tamper fixture must change committed bytes.")
	rustg_file_write(object_tampered_raw, first_path)
	var/datum/apartment_content_store_result/object_tamper = store.load_authenticated("storetest", 1, first_database)
	TEST_ASSERT(!object_tamper.success, "Editing one otherwise-approved object's state must fail authentication.")
	var/generation_tampered_raw = replacetext(first_raw, "\"generation\": 1", "\"generation\": 2")
	TEST_ASSERT(generation_tampered_raw != first_raw, "The generation tamper fixture must change committed bytes.")
	rustg_file_write(generation_tampered_raw, first_path)
	var/datum/apartment_content_store_result/generation_tamper = store.load_authenticated("storetest", 1, first_database)
	TEST_ASSERT(!generation_tamper.success, "Editing the content generation must fail authority authentication.")
	rustg_file_write(first_raw, first_path)
	var/datum/apartment_content_store_result/restored_load = store.load_authenticated("storetest", 1, first_database)
	TEST_ASSERT(restored_load.success, "Restoring the exact committed bytes must authenticate again.")

	var/list/injected_content = safe_json_decode(first_raw)
	injected_content["current_sha256"] = first_commit.authority["current_sha256"]
	TEST_ASSERT(!store.is_valid_content(injected_content, 1, "storetest::1"), "Content must reject digest-looking or authority keys even if private metadata were copied into it.")
	rustg_file_write(json_encode(injected_content, JSON_PRETTY_PRINT), first_path)
	var/datum/apartment_content_store_result/digest_field_tamper = store.load_authenticated("storetest", 1, first_database)
	TEST_ASSERT(!digest_field_tamper.success, "A digest copied into content cannot authenticate itself.")
	rustg_file_write(first_raw, first_path)

	var/datum/json_database/apartment_authority/separation_database = make_database("storetest", 5)
	var/list/forged_record = content_fixture("authority-forgery")
	forged_record["owner_ckey"] = "attacker"
	forged_record["owner_slot_index"] = 999
	forged_record["template_key"] = "forged-template"
	forged_record["purchase_price_paid"] = 999999
	forged_record["district_id"] = "forged-district"
	forged_record["acquired_at"] = "forged-time"
	forged_record["authority_schema_version"] = 999
	var/datum/apartment_content_store_result/separation_commit = store.commit("storetest", 5, separation_database, trusted_authority("storetest", 5), forged_record)
	TEST_ASSERT(separation_commit.success, "Content-only commits must ignore authority-looking caller keys.")
	TEST_ASSERT_EQUAL(separation_commit.authority["owner_ckey"], "storetest", "Content cannot replace the trusted owner.")
	TEST_ASSERT_EQUAL(separation_commit.authority["owner_slot_index"], 5, "Content cannot replace the trusted character slot.")
	TEST_ASSERT_EQUAL(separation_commit.authority["template_key"], "trusted-template", "Content cannot replace the trusted template.")
	TEST_ASSERT_EQUAL(separation_commit.authority["purchase_price_paid"], 500, "Content cannot replace the trusted price.")
	TEST_ASSERT_EQUAL(length(separation_commit.content), 6, "Canonical content must contain only the six authenticated content-envelope keys.")

/datum/unit_test/apartment_content_two_generation_recovery
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_content_two_generation_recovery/Run()
	var/datum/json_database/apartment_authority/database = make_database("storetest", 3)
	var/datum/apartment_content_store_result/first_commit = store.commit("storetest", 3, database, trusted_authority("storetest", 3), content_fixture("generation-one"))
	TEST_ASSERT(first_commit.success, "The first generation must commit.")
	var/datum/apartment_content_store_result/second_commit = store.commit("storetest", 3, database, first_commit.authority, content_fixture("generation-two"))
	TEST_ASSERT(second_commit.success, "The second generation must commit and authenticate its predecessor as backup.")
	var/content_path = store.content_path("storetest", 3)
	rustg_file_write("{\"tampered\":true}", "[content_path].new")
	var/datum/apartment_content_store_result/stale_stage = store.load_authenticated("storetest", 3, database)
	TEST_ASSERT(stale_stage.success && !stale_stage.recovered_previous, "A stale staging file must not supersede an authenticated current main.")
	rustg_file_write("{\"tampered\":true}", content_path)
	var/datum/apartment_content_store_result/recovered = store.load_authenticated("storetest", 3, database)
	TEST_ASSERT(recovered.success && recovered.recovered_previous, "A corrupt current main must recover only the authority-declared previous generation.")
	var/list/recovered_environment = recovered.content?["environment"]
	TEST_ASSERT_EQUAL(recovered_environment?["label"], "generation-one", "Recovery must return the authenticated previous bytes, not empty or current data.")
	var/datum/apartment_content_store_result/promoted = store.promote_previous("storetest", 3, database)
	TEST_ASSERT(promoted.success && promoted.recovered_previous, "Authenticated previous content must be promoted through a verified authority update.")
	var/datum/apartment_content_store_result/post_promotion = store.load_authenticated("storetest", 3, database)
	TEST_ASSERT(post_promotion.success && !post_promotion.recovered_previous, "A promoted generation must authenticate as current on the next read.")
	var/datum/apartment_content_store_result/post_recovery_commit = store.commit("storetest", 3, database, promoted.authority, content_fixture("generation-three"))
	TEST_ASSERT(post_recovery_commit.success, "Saving after recovery must produce a new authenticated current generation.")
	TEST_ASSERT_EQUAL(post_recovery_commit.authority["current_generation"], 3, "Recovery must not reuse an already-issued generation number.")
	content_path = store.content_path("storetest", 3)
	rustg_file_write("{\"tampered\":true}", content_path)
	rustg_file_write("{\"also_tampered\":true}", "[content_path].savebac")
	var/datum/apartment_content_store_result/both_bad = store.load_authenticated("storetest", 3, database)
	TEST_ASSERT(!both_bad.success && both_bad.reason == APARTMENT_CONTENT_STORE_NO_AUTHENTICATED_GENERATION, "Corrupt current and previous candidates must fail closed.")

/datum/unit_test/apartment_authority_schema_validation
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_authority_schema_validation/Run()
	var/datum/json_database/apartment_authority/database = make_database("authorityschema", 1)
	var/list/owner = store.normalized_owner("authorityschema", 1)
	var/datum/apartment_content_store_result/committed = store.commit("authorityschema", 1, database, trusted_authority("authorityschema", 1), content_fixture("valid"))
	TEST_ASSERT(committed.success && store.is_valid_authority(committed.authority, owner), "A complete committed authority document must pass strict validation.")

	var/list/malformed = committed.authority.Copy()
	malformed["generation_counter"] = malformed["current_generation"] - 1
	TEST_ASSERT(!store.is_valid_authority(malformed, owner), "An authority counter behind its current generation must fail validation.")
	malformed = committed.authority.Copy()
	malformed["previous_generation"] = 1
	malformed["previous_sha256"] = null
	TEST_ASSERT(!store.is_valid_authority(malformed, owner), "Previous generation and digest must be present as one coherent pair.")
	malformed = committed.authority.Copy()
	malformed["district_id"] = "partial"
	TEST_ASSERT(!store.is_valid_authority(malformed, owner), "District identity must be absent or contain all three server-owned fields.")
	malformed = committed.authority.Copy()
	malformed -= "base_price"
	TEST_ASSERT(!store.is_valid_authority(malformed, owner), "A required entitlement field cannot be omitted from private authority.")
	malformed = committed.authority.Copy()
	malformed["content_sha256"] = malformed["current_sha256"]
	TEST_ASSERT(!store.is_valid_authority(malformed, owner), "Unknown or content-looking keys cannot extend the private authority schema.")

/datum/unit_test/apartment_content_crash_before_authority_update
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_content_crash_before_authority_update/Run()
	var/owner_ckey = "crashwindow"
	var/slot_index = 2
	var/datum/json_database/apartment_authority/database = make_database(owner_ckey, slot_index)
	var/datum/apartment_content_store_result/first = store.commit(owner_ckey, slot_index, database, trusted_authority(owner_ckey, slot_index), content_fixture("generation-one"))
	TEST_ASSERT(first.success, "The crash-window fixture must establish generation one.")
	var/first_content_bytes = file2text(store.content_path(owner_ckey, slot_index))
	var/datum/apartment_content_store_result/second = store.commit(owner_ckey, slot_index, database, first.authority, content_fixture("generation-two"))
	TEST_ASSERT(second.success, "The crash-window fixture must install generation two and retain generation one as backup.")
	var/authority_path = store.authority_path(owner_ckey, slot_index)
	rustg_file_write(json_encode(first.authority, JSON_PRETTY_PRINT), authority_path)
	tracked_databases -= database
	qdel(database)
	database = new /datum/json_database/apartment_authority(authority_path)
	tracked_databases += database
	TEST_ASSERT_EQUAL(database.get_load_status(), JSON_DB_LOAD_MAIN, "A fresh authority datum must observe the pre-advance generation after the simulated crash.")
	var/datum/apartment_content_store_result/recovered = store.load_authenticated(owner_ckey, slot_index, database)
	TEST_ASSERT(recovered.success && !recovered.recovered_previous, "Backup content matching authority.current must recover as the current generation, not as an older promotion.")
	var/list/recovered_environment = recovered.content?["environment"]
	TEST_ASSERT_EQUAL(recovered_environment?["label"], "generation-one", "Crash recovery must return the authority-declared generation.")
	TEST_ASSERT_EQUAL(file2text(store.content_path(owner_ckey, slot_index)), first_content_bytes, "Crash recovery must restore the authenticated current bytes from backup to main.")

/datum/unit_test/apartment_content_uncommitted_main_rejected
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_content_uncommitted_main_rejected/Run()
	var/datum/json_database/apartment_authority/database = make_database("storetest", 4)
	var/content_path = store.content_path("storetest", 4)
	var/list/uncommitted = store.build_canonical_content(content_fixture("uncommitted"), 1, "storetest::4")
	rustg_file_write(json_encode(uncommitted, JSON_PRETTY_PRINT), content_path)
	var/datum/apartment_content_store_result/result = store.load_authenticated("storetest", 4, database)
	TEST_ASSERT(!result.success && result.reason == APARTMENT_CONTENT_STORE_INVALID_AUTHORITY, "A valid-looking main written before authority commit must not mint an entitlement.")

/datum/unit_test/apartment_retained_snapshot_owner_binding
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_retained_snapshot_owner_binding/Run()
	var/owner_ckey = "retainedowner"
	var/owner_slot_index = 6
	var/datum/json_database/apartment_authority/database = make_database(owner_ckey, owner_slot_index)
	var/list/retained_authority = trusted_authority(owner_ckey, owner_slot_index)
	retained_authority["has_saved_contents"] = TRUE
	var/datum/apartment_content_store_result/committed = store.commit(
		owner_ckey,
		owner_slot_index,
		database,
		retained_authority,
		content_fixture("retained-owner"),
	)
	TEST_ASSERT(committed.success, "The retained-owner fixture must establish a real authenticated content result.")
	if(!committed.success)
		qdel(committed)
		return
	var/obj/item/exact_live_root = new
	var/datum/apartment_snapshot/snapshot = new
	snapshot.objects = safe_json_decode(json_encode(committed.content["objects"], JSON_PRETTY_PRINT))
	snapshot.turfs = safe_json_decode(json_encode(committed.content["turfs"], JSON_PRETTY_PRINT))
	snapshot.environment = safe_json_decode(json_encode(committed.content["environment"], JSON_PRETTY_PRINT))
	snapshot.live_roots = list(exact_live_root)
	snapshot.manifest_complete = TRUE
	snapshot.fingerprint = rustg_hash_string(RUSTG_HASH_SHA256, json_encode(snapshot.as_record(), JSON_PRETTY_PRINT))
	var/list/normalized_owner = store.normalized_owner(owner_ckey, owner_slot_index)
	var/expected_owner_key = normalized_owner["key"]
	var/wrong_owner_retained = snapshot.retain_authenticated_content_result(committed, store, "different-owner::6", committed.authority)
	TEST_ASSERT(!wrong_owner_retained, "An otherwise valid retained result must reject a transaction owner key that is not the authority-bound owner.")
	TEST_ASSERT_NULL(snapshot.authenticated_generation, "A rejected owner binding must not partially retain a generation.")
	TEST_ASSERT_NULL(snapshot.authenticated_owner_key, "A rejected owner binding must not partially retain an owner key.")
	TEST_ASSERT_NULL(snapshot.authenticated_authority, "A rejected owner binding must not partially retain authority.")
	var/exact_owner_retained = snapshot.retain_authenticated_content_result(committed, store, expected_owner_key, committed.authority)
	TEST_ASSERT(exact_owner_retained, "The same independently authenticated result must bind when the exact normalized owner key is supplied.")
	qdel(snapshot)
	qdel(exact_live_root)
	qdel(committed)

/obj/item/stack/tile/apartment_denied_test
	name = "denied apartment test tile"
	singular_name = "denied apartment test tile"
	turf_type = /turf/open/floor/glass/cult
	merge_type = /obj/item/stack/tile/apartment_denied_test

/datum/unit_test/apartment_layout_security

/datum/unit_test/apartment_layout_security/Run()
	var/turf/floor_coordinate = run_loc_floor_bottom_left
	var/turf/wall_coordinate = get_step(run_loc_floor_bottom_left, EAST)
	var/original_floor_type = floor_coordinate.type
	var/original_wall_type = wall_coordinate.type
	var/original_floor_baseturfs = islist(floor_coordinate.baseturfs) ? floor_coordinate.baseturfs.Copy() : floor_coordinate.baseturfs
	var/original_wall_baseturfs = islist(wall_coordinate.baseturfs) ? wall_coordinate.baseturfs.Copy() : wall_coordinate.baseturfs
	floor_coordinate = floor_coordinate.ChangeTurf(/turf/open/floor/plating)
	wall_coordinate = wall_coordinate.ChangeTurf(/turf/closed/wall)
	var/datum/apartment_layout_policy/layout = new(null, 1)
	TEST_ASSERT(layout.capture(list(floor_coordinate, wall_coordinate)), "A normal plating plus wall fixture must capture as a complete apartment layout.")
	floor_coordinate = run_loc_floor_bottom_left
	wall_coordinate = get_step(run_loc_floor_bottom_left, EAST)
	TEST_ASSERT_EQUAL(floor_coordinate.type, /turf/open/floor/plating/apartment_structural, "Captured base plating must normalize to permanent apartment structural plating.")
	TEST_ASSERT_EQUAL(layout.classification_by_turf[floor_coordinate], APARTMENT_OFFSET_FINISHABLE_FLOOR, "The structural floor coordinate must remain finishable.")
	TEST_ASSERT_EQUAL(layout.classification_by_turf[wall_coordinate], APARTMENT_OFFSET_IMMUTABLE_SHELL, "The template wall coordinate must be immutable.")
	TEST_ASSERT(wall_coordinate.resistance_flags & INDESTRUCTIBLE, "An immutable wall must gain indestructible resistance while captured.")
	qdel(wall_coordinate)
	TEST_ASSERT(!QDELETED(wall_coordinate) && wall_coordinate.type == /turf/closed/wall, "Direct qdel cannot dispose a captured wall.")
	qdel(wall_coordinate, force = TRUE)
	TEST_ASSERT(!QDELETED(wall_coordinate) && wall_coordinate.type == /turf/closed/wall, "Forced qdel cannot bypass the captured coordinate policy.")
	qdel(floor_coordinate)
	TEST_ASSERT(!QDELETED(floor_coordinate), "Direct qdel cannot dispose the structural floor.")

	wall_coordinate.ChangeTurf(/turf/open/space)
	TEST_ASSERT_EQUAL(wall_coordinate.type, /turf/closed/wall, "An untrusted direct ChangeTurf must not replace an immutable apartment wall.")
	wall_coordinate.ChangeTurf(/turf/open/floor/plating, flags = CHANGETURF_SKIP)
	TEST_ASSERT_EQUAL(wall_coordinate.type, /turf/closed/wall, "CHANGETURF_SKIP must not bypass an immutable apartment coordinate.")
	var/turf/closed/wall/protected_wall = wall_coordinate
	TEST_ASSERT(isnull(locate(/obj/item/stack/sheet/iron) in protected_wall), "The wall fixture must begin without loose iron sheets.")
	TEST_ASSERT(isnull(locate(/obj/structure/girder) in protected_wall), "The wall fixture must begin without a girder.")
	protected_wall.dismantle_wall(TRUE, TRUE)
	TEST_ASSERT_EQUAL(wall_coordinate.type, /turf/closed/wall, "Wall dismantling must leave an immutable apartment wall intact.")
	TEST_ASSERT(isnull(locate(/obj/item/stack/sheet/iron) in wall_coordinate), "Blocked wall dismantling must not create sheets.")
	TEST_ASSERT(isnull(locate(/obj/structure/girder) in wall_coordinate), "Blocked wall dismantling must not create a girder.")

	floor_coordinate.ChangeTurf(/turf/open/floor/glass/cult)
	TEST_ASSERT_EQUAL(floor_coordinate.type, /turf/open/floor/plating/apartment_structural, "An unregistered floor finish must be rejected.")
	floor_coordinate.ChangeTurf(/turf/open/floor/carpet, flags = CHANGETURF_SKIP)
	TEST_ASSERT_EQUAL(floor_coordinate.type, /turf/open/floor/plating/apartment_structural, "CHANGETURF_SKIP must be rejected even for an approved apartment finish.")

	var/obj/item/stack/tile/apartment_denied_test/denied_tiles = new(floor_coordinate, 2)
	var/denied_amount = denied_tiles.get_amount()
	denied_tiles.place_tile(floor_coordinate, null)
	TEST_ASSERT_EQUAL(denied_tiles.get_amount(), denied_amount, "Denied tile preflight must run before consuming a stack item.")
	var/obj/item/stack/tile/wood/approved_tiles = new(floor_coordinate, 2)
	approved_tiles.place_tile(floor_coordinate, null)
	floor_coordinate = run_loc_floor_bottom_left
	TEST_ASSERT_EQUAL(floor_coordinate.type, /turf/open/floor/wood, "An approved wood tile must place through its normal stack path.")
	TEST_ASSERT_EQUAL(layout.prospective_bottom(floor_coordinate, null), /turf/open/floor/plating/apartment_structural, "An approved finish must retain apartment structural plating at the bottom.")
	floor_coordinate.ScrapeAway(INFINITY, CHANGETURF_INHERIT_AIR)
	TEST_ASSERT_EQUAL(floor_coordinate.type, /turf/open/floor/plating/apartment_structural, "Removing a finish must stop at apartment structural plating.")
	TEST_ASSERT(layout.validate_structural_floors(), "Every finishable coordinate must satisfy the final structural-bottom invariant.")

	qdel(denied_tiles)
	qdel(approved_tiles)
	qdel(layout)
	wall_coordinate.ChangeTurf(/turf/open/space)
	TEST_ASSERT_EQUAL(wall_coordinate.type, /turf/open/space, "Detaching the layout must restore ordinary turf replacement behavior.")
	floor_coordinate.ChangeTurf(original_floor_type, original_floor_baseturfs)
	wall_coordinate.ChangeTurf(original_wall_type, original_wall_baseturfs)

/obj/apartment_restore_failure_test

/// Build-before-retire must transfer only the outgoing policy's contributed resistance bits.
/datum/unit_test/apartment_layout_recapture_preserves_resistance

/datum/unit_test/apartment_layout_recapture_preserves_resistance/Run()
	var/turf/target = run_loc_floor_bottom_left
	var/original_type = target.type
	var/original_baseturfs = islist(target.baseturfs) ? target.baseturfs.Copy() : target.baseturfs
	target = target.ChangeTurf(/turf/closed/wall)
	var/original_resistance = target.resistance_flags
	var/datum/apartment_layout_policy/old_policy = new(null, 1)
	var/datum/apartment_layout_policy/new_policy = new(null, 2)
	TEST_ASSERT(old_policy.capture(list(target)) && new_policy.capture(list(target)), "Both complete policies must capture the same live wall.")
	new_policy.inherit_resistance_ownership(old_policy)
	qdel(old_policy)
	TEST_ASSERT(target.resistance_flags & INDESTRUCTIBLE, "Retiring the predecessor must not strip successor protection.")
	qdel(new_policy)
	TEST_ASSERT_EQUAL(target.resistance_flags, original_resistance, "Final detach removes only policy-owned contributions.")
	target.ChangeTurf(original_type, original_baseturfs)

/obj/apartment_restore_failure_test

/obj/apartment_restore_failure_test/Initialize(mapload)
	. = ..()
	return INITIALIZE_HINT_QDEL

/obj/machinery/door/airlock/multi_tile/apartment_shell_test

/datum/unit_test/apartment_restore_transaction

/datum/unit_test/apartment_restore_transaction/Run()
	var/turf/fixture = run_loc_floor_bottom_left
	var/original_type = fixture.type
	var/original_baseturfs = islist(fixture.baseturfs) ? fixture.baseturfs.Copy() : fixture.baseturfs
	fixture = fixture.ChangeTurf(/turf/open/floor/plating)
	var/datum/district_slot/test_slot = new
	var/datum/map_template/condo/test_template = new
	test_template.width = 1
	test_template.height = 1
	test_slot.bottom_left = fixture
	test_slot.loaded_template = test_template
	test_slot.footprint_turfs = list(fixture)
	TEST_ASSERT(SSapartments.capture_apartment_layout(test_slot), "The restore transaction fixture must capture one governed floor.")
	fixture = run_loc_floor_bottom_left

	var/obj/structure/chair/baseline = new(fixture)
	var/list/hostile_record = list(
		"owner_ckey" = "restoretest",
		"owner_slot_index" = 1,
		"turfs" = list(list("type" = "/turf/open/floor/carpet", "dir" = SOUTH, "offset_x" = 0, "offset_y" = 0)),
		"objects" = list(list("type" = "/obj/effect/decal/cleanable", "dir" = SOUTH, "offset_x" = 0, "offset_y" = 0)),
	)
	TEST_ASSERT(!SSapartments.restore_apartment_content(test_slot, hostile_record), "A denied object graph must reject the complete restore transaction.")
	TEST_ASSERT_EQUAL(fixture.type, /turf/open/floor/plating/apartment_structural, "Hostile object preflight must occur before an approved finish is applied.")
	TEST_ASSERT(!QDELETED(baseline), "Hostile object preflight must occur before template content is cleared.")

	var/list/failing_record = list(
		"owner_ckey" = "restoretest",
		"owner_slot_index" = 1,
		"turfs" = list(list("type" = "/turf/open/floor/carpet", "dir" = SOUTH, "offset_x" = 0, "offset_y" = 0)),
		"objects" = list(list("type" = "/obj/apartment_restore_failure_test", "dir" = SOUTH, "offset_x" = 0, "offset_y" = 0)),
	)
	TEST_ASSERT(!SSapartments.restore_apartment_content(test_slot, failing_record), "An unexpected Initialize() deletion must fail the restore transaction.")
	fixture = run_loc_floor_bottom_left
	TEST_ASSERT_EQUAL(fixture.type, /turf/open/floor/plating/apartment_structural, "A failed application must roll every attempted finish back to structural plating.")
	TEST_ASSERT(isnull(locate(/obj/apartment_restore_failure_test) in fixture), "A failed application must leave no attempted object behind.")

	SSapartments.detach_apartment_layout(test_slot)
	qdel(test_slot)
	qdel(test_template)
	qdel(baseline)
	fixture.ChangeTurf(original_type, original_baseturfs)

/datum/unit_test/apartment_shell_object_security

/datum/unit_test/apartment_shell_object_security/Run()
	var/turf/origin = run_loc_floor_bottom_left
	var/turf/destination = get_step(origin, NORTH)
	var/obj/structure/window/protected_window = new(origin)
	var/obj/structure/window/control_window = new(destination)
	var/datum/component/apartment_shell_protection/protection = protected_window.AddComponent(/datum/component/apartment_shell_protection, origin, 1)
	TEST_ASSERT(protection, "A template-provenance component must attach to a supported shell object on its expected turf.")
	TEST_ASSERT(is_apartment_shell_protected(protected_window), "The protected instance must carry the runtime apartment-shell trait.")
	TEST_ASSERT(!is_apartment_shell_protected(control_window), "An identical type without template provenance must remain ordinary.")

	var/original_dir = protected_window.dir
	var/original_anchored = protected_window.anchored
	var/original_integrity = protected_window.get_integrity()
	TEST_ASSERT(!protected_window.Move(destination), "Ordinary Move() must not relocate an apartment shell object.")
	TEST_ASSERT(!protected_window.forceMove(destination), "forceMove() must not bypass apartment shell provenance.")
	TEST_ASSERT(!protected_window.moveToNullspace(), "moveToNullspace() must not deload an apartment shell object.")
	TEST_ASSERT(!protected_window.abstract_move(destination), "abstract_move() must not bypass apartment shell provenance.")
	TEST_ASSERT_EQUAL(protected_window.loc, origin, "Every movement API must leave the protected object on its captured coordinate.")
	protected_window.setDir(turn(original_dir, 90))
	TEST_ASSERT_EQUAL(protected_window.dir, original_dir, "setDir() must not rotate a protected shell object.")
	protected_window.set_anchored(!original_anchored)
	TEST_ASSERT_EQUAL(protected_window.anchored, original_anchored, "set_anchored() must not loosen a protected shell object.")

	protected_window.take_damage(100, BRUTE, MELEE, FALSE)
	TEST_ASSERT_EQUAL(protected_window.get_integrity(), original_integrity, "Direct integrity damage must be canceled.")
	EX_ACT(protected_window, EXPLODE_DEVASTATE)
	TEST_ASSERT(!QDELETED(protected_window), "A devastating explosion must not delete a protected shell object.")
	protected_window.deconstruct(TRUE)
	TEST_ASSERT(!QDELETED(protected_window), "Clean deconstruction must stop before debris creation or deletion.")
	qdel(protected_window, force = TRUE)
	TEST_ASSERT(!QDELETED(protected_window), "Even force-qdel from an in-round teardown path must be denied while provenance is active.")
	TEST_ASSERT(SEND_SIGNAL(protected_window, COMSIG_ATOM_TOOL_ACT(TOOL_WRENCH), null, null, list()) & ITEM_INTERACT_BLOCKING, "The established primary tool-act signal must block shell tool use before the wrench act runs.")
	TEST_ASSERT(SEND_SIGNAL(protected_window, COMSIG_ATOM_SECONDARY_TOOL_ACT(TOOL_WRENCH), null, null) & ITEM_INTERACT_BLOCKING, "The established secondary tool-act signal must block shell tool use before the wrench act runs.")
	TEST_ASSERT(SEND_SIGNAL(protected_window, COMSIG_ATOM_RANGED_ITEM_INTERACTION, null, null, list()) & ITEM_INTERACT_BLOCKING, "The established ranged item-interaction signal must block remote shell interactions.")
	var/obj/item/construction/rcd/test_rcd = new(origin)
	test_rcd.mode = RCD_DECONSTRUCT
	TEST_ASSERT(test_rcd.rcd_create(protected_window, null) & ITEM_INTERACT_BLOCKING, "The RCD's existing INDESTRUCTIBLE preflight must reject a protected shell object before delay or resource use.")
	qdel(test_rcd)

	var/datum/apartment_persistence_result/persistence_result = SSapartments.persistence_policy.classify_live_atom(protected_window)
	TEST_ASSERT_EQUAL(persistence_result.classification, APARTMENT_PERSIST_DENIED, "A live shell object must never be serialized as owner content.")
	qdel(protection)
	TEST_ASSERT(!is_apartment_shell_protected(protected_window), "Trusted teardown must remove only the instance component and trait.")
	TEST_ASSERT(protected_window.forceMove(destination), "Once trusted teardown detaches protection, ordinary movement must work again.")
	TEST_ASSERT(!is_apartment_shell_protected(control_window), "Detaching one instance must not alter same-type controls.")
	qdel(protected_window)
	qdel(control_window)

	var/obj/machinery/door/airlock/instant/protected_door = new(origin)
	var/datum/component/apartment_shell_protection/door_protection = protected_door.AddComponent(/datum/component/apartment_shell_protection, origin, 2)
	TEST_ASSERT(protected_door.open(), "Shell protection must preserve a door's normal open operation.")
	TEST_ASSERT(protected_door.close(), "Shell protection must preserve a door's normal close operation.")
	qdel(door_protection)
	qdel(protected_door)

/datum/unit_test/apartment_shell_family_classification

/datum/unit_test/apartment_shell_family_classification/Run()
	TEST_ASSERT(is_apartment_shell_type(/obj/machinery/door/morgue), "Every machinery door subtype, including mapped morgue doors, must be a template-provenance shell family.")
	TEST_ASSERT(is_apartment_shell_type(/obj/machinery/door/poddoor), "A machinery door subtype outside the currently mapped set must inherit shell-family classification.")
	TEST_ASSERT(is_apartment_shell_type(/obj/structure/window), "Structure windows must be a template-provenance shell family.")
	TEST_ASSERT(is_apartment_shell_type(/obj/structure/fans/tiny/shield), "Every tiny-fan atmosphere barrier subtype must inherit shell-family classification.")
	TEST_ASSERT(is_apartment_shell_type(/obj/structure/fluff/airlock_filler), "A multi-tile airlock filler must be classified as shell architecture.")
	TEST_ASSERT(!is_apartment_shell_type(/obj/structure/fans), "The broad destructible fan root must remain ordinary content outside template shell provenance.")
	TEST_ASSERT(!is_apartment_shell_type(/obj/structure/chair), "Unrelated furniture must remain outside shell-family classification.")

/datum/unit_test/apartment_shell_capture_transaction

/datum/unit_test/apartment_shell_capture_transaction/Run()
	var/turf/origin = run_loc_floor_bottom_left
	var/turf/outside = get_step(origin, NORTH)
	var/obj/structure/window/old_shell = new(origin)
	var/obj/structure/window/outside_candidate = new(outside)
	var/datum/component/apartment_shell_protection/old_protection = old_shell.AddComponent(/datum/component/apartment_shell_protection, origin, 1)
	var/datum/district_slot/test_slot = new
	var/datum/map_template/condo/test_template = new
	test_template.width = 1
	test_template.height = 1
	test_slot.bottom_left = origin
	test_slot.loaded_template = test_template
	test_slot.footprint_turfs = list(origin)
	test_slot.apartment_shell_components = list(old_protection)

	TEST_ASSERT(!SSapartments.capture_apartment_shell_objects(test_slot, list(outside_candidate)), "A supported shell candidate outside the exact footprint must fail the complete recapture.")
	TEST_ASSERT(is_apartment_shell_protected(old_shell), "A failed replacement capture must leave the prior shell protection active.")
	TEST_ASSERT(old_protection in test_slot.apartment_shell_components, "A failed replacement capture must retain the prior component in its container registry.")
	TEST_ASSERT(!is_apartment_shell_protected(outside_candidate), "A failed capture must not leave partial protection on a rejected candidate.")

	SSapartments.detach_apartment_shell_objects(test_slot)
	qdel(old_shell)
	qdel(outside_candidate)
	qdel(test_slot)
	qdel(test_template)

/datum/unit_test/apartment_shell_capture_window

/datum/unit_test/apartment_shell_capture_window/Run()
	var/turf/door_turf = run_loc_floor_bottom_left
	var/turf/filler_turf = get_step(door_turf, EAST)
	var/datum/apartment_shell_capture_window/window = SSapartments.begin_apartment_shell_capture_window(list(door_turf, filler_turf))
	TEST_ASSERT(window, "A valid footprint must open a short-lived shell capture window.")
	if(!window)
		return
	var/obj/structure/window/rebased_window = new(door_turf)
	var/obj/machinery/door/airlock/multi_tile/apartment_shell_test/door = new(door_turf)
	var/obj/structure/fluff/airlock_filler/filler = door.filler
	TEST_ASSERT(filler, "A multi-tile airlock must initialize its paired filler.")
	TEST_ASSERT(is_apartment_shell_protected(door), "A door initialized during the trusted load window must be protected immediately.")
	TEST_ASSERT(is_apartment_shell_protected(filler), "A dynamically initialized filler absent from template_created_atoms must be protected immediately.")
	TEST_ASSERT(window.begin_synchronous_rebase(), "A trusted no-yield transform must temporarily release only this window's components.")
	TEST_ASSERT(!is_apartment_shell_protected(rebased_window), "The synchronous transform bracket must suppress its own component before movement.")
	rebased_window.forceMove(filler_turf)
	rebased_window.setDir(EAST)
	TEST_ASSERT(window.end_synchronous_rebase(), "Ending the trusted transform must reinstall the complete shell set at its new loc and dir.")
	TEST_ASSERT(is_apartment_shell_protected(rebased_window), "A synchronously rebased object must regain shell protection.")
	TEST_ASSERT(!rebased_window.forceMove(door_turf), "Rebased protection must capture and enforce the object's new exact turf.")
	var/rebased_dir = rebased_window.dir
	rebased_window.setDir(turn(rebased_dir, 90))
	TEST_ASSERT_EQUAL(rebased_window.dir, rebased_dir, "Rebased protection must capture and enforce the object's new direction.")

	var/list/components = window.finish(list(door, rebased_window))
	TEST_ASSERT_EQUAL(length(components), 3, "Finishing capture must return the template objects plus the multi-tile door's required filler protection.")
	if(isnull(components))
		window.rollback()
		qdel(window)
		qdel(door)
		qdel(rebased_window)
		return
	TEST_ASSERT(!window.rollback(), "A successful finish must irrevocably transfer component ownership out of the capture window.")
	TEST_ASSERT(is_apartment_shell_protected(door), "Rollback after a successful finish must not strip transferred door protection.")
	TEST_ASSERT(is_apartment_shell_protected(filler), "Rollback after a successful finish must not strip transferred filler protection.")
	qdel(window)
	TEST_ASSERT(is_apartment_shell_protected(door), "Destroying a successfully finished capture window must not strip committed protection.")
	TEST_ASSERT(is_apartment_shell_protected(filler), "Committed filler protection must outlive its short-lived capture window.")

	var/datum/district_slot/test_slot = new
	test_slot.apartment_shell_components = components
	TEST_ASSERT_EQUAL(SSapartments.retire_apartment_shell_components_at_turf(test_slot, filler_turf), 2, "Exact-turf retirement must retire every protection captured for the filler coordinate.")
	TEST_ASSERT(!is_apartment_shell_protected(filler), "Retiring the filler coordinate must remove only its runtime protection.")
	TEST_ASSERT(!is_apartment_shell_protected(rebased_window), "Exact-turf retirement must include a synchronously rebased object now anchored on that coordinate.")
	TEST_ASSERT(is_apartment_shell_protected(door), "Retiring the filler coordinate must preserve the adjacent door's protection.")
	TEST_ASSERT_EQUAL(SSapartments.retire_apartment_shell_components_at_turf(test_slot, door_turf), 1, "Exact-turf retirement must retire the door's one remaining protection component.")
	TEST_ASSERT(!length(test_slot.apartment_shell_components), "Retiring both exact coordinates must empty the container registry.")
	SSapartments.detach_apartment_shell_objects(test_slot)
	qdel(door)
	qdel(rebased_window)
	qdel(test_slot)

	var/datum/apartment_shell_capture_window/aborted_window = SSapartments.begin_apartment_shell_capture_window(list(door_turf))
	TEST_ASSERT(aborted_window, "A second valid footprint must open an independently owned capture window.")
	if(!aborted_window)
		return
	var/obj/structure/window/aborted_shell = new(door_turf)
	TEST_ASSERT(is_apartment_shell_protected(aborted_shell), "An unfinished window must own protection attached during its trusted load interval.")
	aborted_window.rollback()
	TEST_ASSERT(!is_apartment_shell_protected(aborted_shell), "Explicit rollback must strip every component still owned by the abandoned capture window.")
	qdel(aborted_window)
	qdel(aborted_shell)

/obj/structure/chair/apartment_policy_unknown_test

/particles/apartment_task8_shared
	icon = 'icons/effects/particles/generic.dmi'
	icon_state = "cross"
	width = 100
	height = 100
	count = 1
	spawning = 0
	lifespan = 1 SECONDS

/obj/apartment_policy_test_node
	name = "policy node"
	icon_state = "idle"
	var/custom_state = "idle"
	var/list/custom_sequence = list()
	var/custom_type = /obj/item
	var/list/custom_associations = list()

/obj/apartment_policy_test_node/get_save_vars()
	. = ..()
	. += NAMEOF(src, custom_state)
	. += NAMEOF(src, custom_sequence)
	. += NAMEOF(src, custom_type)
	. += NAMEOF(src, custom_associations)

/obj/apartment_policy_test_node/container

/// Inserts a persistent atom only after an earlier root has already completed its canonical traversal. The
/// snapshot seal must detect this implementation-owned get_save_vars() side effect instead of authenticating a
/// graph that no longer matches the traversal.
/obj/apartment_policy_test_node/manifest_mutator
	var/atom/side_effect_parent
	var/obj/apartment_policy_test_node/spawned_side_effect

/obj/apartment_policy_test_node/manifest_mutator/get_save_vars()
	. = ..()
	if(side_effect_parent && !spawned_side_effect)
		spawned_side_effect = new /obj/apartment_policy_test_node(side_effect_parent)

/// Deterministically fails only the escrow's turf-to-cell move. This leaves any earlier reverse-order seizures
/// intact so the production failure resolver has to restore them through the exact leased identities.
/obj/apartment_policy_test_node/escrow_move_blocked
	var/block_escrow_cell_move = FALSE

/obj/apartment_policy_test_node/escrow_move_blocked/forceMove(atom/destination)
	if(block_escrow_cell_move && istype(destination, /obj/effect/abstract/apartment_content_escrow_cell))
		return FALSE
	return ..()

/// The last captured root is seized first. Its movement callback mutates an earlier still-unseized root so the
/// per-root trailing canonical check has to abort the batch instead of blessing a mixed-time snapshot.
/obj/apartment_policy_test_node/seizure_mutator
	var/obj/apartment_policy_test_node/mutation_target
	var/mutate_during_seizure = FALSE

/obj/apartment_policy_test_node/seizure_mutator/forceMove(atom/destination)
	. = ..()
	if(. && mutate_during_seizure && istype(destination, /obj/effect/abstract/apartment_content_escrow_cell) \
		&& mutation_target && !QDELETED(mutation_target))
		mutate_during_seizure = FALSE
		mutation_target.custom_state = "mutated-by-earlier-seizure-callback"

/// Deleting this root at terminal cleanup attempts an unauthorized relocation of a later escrow's exact root.
/// The later escrow must preserve its authenticated evidence and refuse terminal cleanup.
/obj/apartment_policy_test_node/terminal_poisoner
	var/obj/apartment_policy_test_node/poison_target
	var/atom/poison_destination

/obj/apartment_policy_test_node/terminal_poisoner/Destroy(force)
	if(poison_target && !QDELETED(poison_target) && poison_destination)
		poison_target.forceMove(poison_destination)
	poison_target = null
	poison_destination = null
	return ..()

/// Simulates an implementation-owned teardown callback that bypasses every movement funnel after the escrow's
/// final external living scan. Terminal cleanup must not let the parent Destroy() recursively delete this mob.
/obj/apartment_policy_test_node/terminal_living_injector
	var/mob/living/injected_living

/obj/apartment_policy_test_node/terminal_living_injector/Destroy(force)
	if(injected_living && !QDELETED(injected_living))
		injected_living.loc = src
	injected_living = null
	return ..()

/obj/apartment_policy_test_node/terminal_external_living_qdeler
	var/mob/living/external_living

/obj/apartment_policy_test_node/terminal_external_living_qdeler/Destroy(force)
	if(external_living && !QDELETED(external_living))
		qdel(external_living)
	external_living = null
	return ..()

/obj/apartment_policy_test_node/terminal_qdel_poisoner
	var/atom/movable/qdel_target
	var/qdel_force = FALSE

/obj/apartment_policy_test_node/terminal_qdel_poisoner/Destroy(force)
	if(qdel_target && !QDELETED(qdel_target))
		qdel(qdel_target, qdel_force)
	qdel_target = null
	return ..()

/// Exercises the otherwise-crashing qdel(src) recursion after the authorized entry has already been consumed.
/obj/apartment_policy_test_node/terminal_recursive_self_qdeler
	var/destroy_call_count = 0
	/// Armed only around the exact cleanup call so ordinary unit-test teardown cannot recurse into qdel(src).
	var/recursive_qdel_armed = FALSE

/obj/apartment_policy_test_node/terminal_recursive_self_qdeler/Destroy(force)
	destroy_call_count++
	if(recursive_qdel_armed)
		recursive_qdel_armed = FALSE
		qdel(src, force)
	return ..()

/// Owns a target-local PREQDELETED or QDELETING callback which attempts an unrelated nested qdel. The global
/// apartment guard must have consumed the exact outer entry before either target-local signal can run.
/datum/apartment_terminal_signal_qdel_attacker
	var/atom/movable/signal_source
	var/listened_signal
	var/atom/movable/qdel_target
	var/qdel_force = FALSE
	var/attempt_count = 0

/datum/apartment_terminal_signal_qdel_attacker/New(
	atom/movable/source,
	registered_signal,
	atom/movable/target,
	force_nested = FALSE,
)
	signal_source = source
	listened_signal = registered_signal
	qdel_target = target
	qdel_force = force_nested
	RegisterSignal(signal_source, listened_signal, PROC_REF(attempt_nested_qdel))
	return ..()

/datum/apartment_terminal_signal_qdel_attacker/Destroy(force)
	if(signal_source && !QDELETED(signal_source))
		UnregisterSignal(signal_source, listened_signal)
	signal_source = null
	listened_signal = null
	qdel_target = null
	return ..()

/datum/apartment_terminal_signal_qdel_attacker/proc/attempt_nested_qdel(datum/source, force)
	SIGNAL_HANDLER
	attempt_count++
	if(qdel_target && !QDELETED(qdel_target))
		qdel(qdel_target, qdel_force)

/// Registers before the apartment terminal listener, then re-enters qdel on the exact outer target while global
/// PRE is still multicasting. Only a token consumed before multicast can keep this earlier listener from stealing it.
/datum/apartment_terminal_global_pre_qdel_attacker
	var/atom/movable/qdel_target
	var/attempt_count = 0
	var/reentered = FALSE

/datum/apartment_terminal_global_pre_qdel_attacker/New(atom/movable/target)
	qdel_target = target
	RegisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL, PROC_REF(attempt_nested_qdel))
	return ..()

/datum/apartment_terminal_global_pre_qdel_attacker/Destroy(force)
	UnregisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL)
	qdel_target = null
	return ..()

/datum/apartment_terminal_global_pre_qdel_attacker/proc/attempt_nested_qdel(
	datum/source,
	atom/movable/target,
	force,
	pre_destroy_token,
)
	SIGNAL_HANDLER
	if(target != qdel_target || reentered)
		return
	reentered = TRUE
	attempt_count++
	qdel(target)

/obj/apartment_policy_test_node/terminal_ordering_probe
	var/destroy_call_count = 0

/obj/apartment_policy_test_node/terminal_ordering_probe/Destroy(force)
	destroy_call_count++
	return ..()

/// After crossing world.time, EXPIRED mode must allow unrelated nonliving cleanup but keep living and every
/// registered exact identity behind the fail-closed fence. The outer target itself is then recovery-only.
/obj/apartment_policy_test_node/terminal_sleeping_qdeler
	var/atom/movable/unrelated_nonliving
	var/atom/movable/unrelated_living_container
	var/mob/living/external_living
	var/atom/movable/registered_target

/obj/apartment_policy_test_node/terminal_sleeping_qdeler/proc/sleep_during_terminal_cleanup_test()
	sleep(1)

/obj/apartment_policy_test_node/terminal_sleeping_qdeler/Destroy(force)
	// Destroy() is intentionally sleeping in this adversarial fixture. Keep the dynamic test seam opaque to the
	// no-sleep static contract inherited by production atom Destroy() implementations.
	call(src, PROC_REF(sleep_during_terminal_cleanup_test))()
	if(unrelated_nonliving && !QDELETED(unrelated_nonliving))
		qdel(unrelated_nonliving)
	if(unrelated_living_container && !QDELETED(unrelated_living_container))
		qdel(unrelated_living_container)
	if(external_living && !QDELETED(external_living))
		qdel(external_living)
	if(registered_target && !QDELETED(registered_target))
		qdel(registered_target)
	unrelated_nonliving = null
	unrelated_living_container = null
	external_living = null
	registered_target = null
	return ..()

/obj/apartment_policy_test_node/terminal_qdeleted_child_sink
	var/atom/movable/qdeleted_sink
	var/mob/living/injected_living

/obj/apartment_policy_test_node/terminal_qdeleted_child_sink/Destroy(force)
	var/atom/movable/captured_sink = qdeleted_sink
	var/mob/living/captured_living = injected_living
	qdeleted_sink = null
	injected_living = null
	. = ..()
	if(captured_sink && QDELETED(captured_sink) \
		&& captured_living && !QDELETED(captured_living))
		captured_living.loc = captured_sink
	return .

/obj/apartment_policy_test_node/terminal_harddel_now

/obj/apartment_policy_test_node/terminal_harddel_now/Destroy(force)
	. = ..()
	return QDEL_HINT_HARDDEL_NOW

/// HARDDEL_NOW must remain cancellable when Destroy introduces living into the exact target. The call counter
/// proves postphysical recovery retains the torn-down husk instead of invoking its non-idempotent Destroy twice.
/obj/apartment_policy_test_node/terminal_harddel_living
	var/mob/living/injected_living
	var/destroy_call_count = 0

/obj/apartment_policy_test_node/terminal_harddel_living/Destroy(force)
	destroy_call_count++
	if(injected_living && !QDELETED(injected_living))
		injected_living.loc = src
	injected_living = null
	. = ..()
	return QDEL_HINT_HARDDEL_NOW

/mob/apartment_policy_transient_test

/obj/projectile/apartment_policy_transient_test

/obj/effect/apartment_policy_transient_test

/datum/unit_test/apartment_persistence_policy
	abstract_type = /datum/unit_test/apartment_persistence_policy
	var/list/tracked_atoms

/datum/unit_test/apartment_persistence_policy/New()
	tracked_atoms = list()
	return ..()

/datum/unit_test/apartment_persistence_policy/Destroy()
	QDEL_LIST(tracked_atoms)
	return ..()

/datum/unit_test/apartment_persistence_policy/proc/track_atom(atom/movable/target)
	tracked_atoms += target
	return target

/datum/unit_test/apartment_persistence_policy/proc/make_live_node(container = FALSE, atom/location)
	var/obj/node_type = container ? /obj/apartment_policy_test_node/container : /obj/apartment_policy_test_node
	return track_atom(new node_type(location))

/datum/unit_test/apartment_persistence_policy/proc/make_saved_node(container = FALSE)
	return list(
		"type" = container ? "/obj/apartment_policy_test_node/container" : "/obj/apartment_policy_test_node",
		"dir" = SOUTH,
	)

/datum/unit_test/apartment_persistence_policy/proc/assert_same_budget(datum/apartment_persistence_budget/live_budget, datum/apartment_persistence_budget/saved_budget, context)
	TEST_ASSERT_EQUAL(live_budget.top_level_count, saved_budget.top_level_count, "[context]: live/saved top-level counters diverged.")
	TEST_ASSERT_EQUAL(live_budget.total_count, saved_budget.total_count, "[context]: live/saved recursive counters diverged.")
	TEST_ASSERT_EQUAL(live_budget.max_depth_seen, saved_budget.max_depth_seen, "[context]: live/saved depth counters diverged.")

/datum/unit_test/apartment_persistence_exactness
	parent_type = /datum/unit_test/apartment_persistence_policy

/datum/unit_test/apartment_persistence_exactness/Run()
	var/datum/apartment_persistence_policy/policy = new
	TEST_ASSERT(policy.get_finish_adapter(/turf/open/floor/carpet), "Ordinary carpet must resolve an exact finish adapter.")
	TEST_ASSERT(policy.get_finish_adapter(/turf/open/floor/wood/parquet), "A purchasable template's wood floor must resolve an exact finish adapter.")
	TEST_ASSERT(policy.get_finish_adapter(/turf/open/floor/glass), "Ordinary glass tile must resolve an exact finish adapter.")
	TEST_ASSERT(policy.get_finish_adapter(/turf/open/floor/glass/reinforced), "Reinforced glass tile must resolve an exact finish adapter.")
	TEST_ASSERT(!policy.get_finish_adapter(/turf/open/floor/glass/plasma), "Plasma glass must remain outside the apartment finish registry.")
	TEST_ASSERT(!policy.get_finish_adapter(/turf/open/floor/glass/cult), "Cult glass must remain outside the apartment finish registry.")

	var/obj/structure/chair/known_chair = track_atom(new /obj/structure/chair)
	var/datum/apartment_persistence_result/result = policy.classify_live_atom(known_chair)
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_ALLOWED, "An ordinary furniture object must be allowed without a per-type adapter.")

	var/obj/structure/chair/apartment_policy_unknown_test/unknown_chair = track_atom(new /obj/structure/chair/apartment_policy_unknown_test)
	result = policy.classify_live_atom(unknown_chair)
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_ALLOWED, "A new ordinary item subtype must default to persistable unless policy denies it.")

	known_chair.flags_1 |= HOLOGRAM_1
	result = policy.classify_live_atom(known_chair)
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_DENIED, "A registered hologram object must still be denied.")
	known_chair.flags_1 &= ~HOLOGRAM_1
	ADD_TRAIT(known_chair, TRAIT_CONTRABAND, REF(src))
	result = policy.classify_live_atom(known_chair)
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_DENIED, "A registered contraband object must still be denied.")
	REMOVE_TRAIT(known_chair, TRAIT_CONTRABAND, REF(src))

	var/obj/item/blackbox/command_unique = track_atom(new /obj/item/blackbox)
	result = policy.classify_live_atom(command_unique)
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_DENIED, "Command-unique/admin objects must be denied.")
	var/obj/structure/fans/tiny/invisible/block_barrier = track_atom(new /obj/structure/fans/tiny/invisible)
	result = policy.classify_live_atom(block_barrier)
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_DENIED, "District block architecture must be denied as apartment content.")
	var/obj/structure/fluff/airlock_filler/airlock_filler = track_atom(new /obj/structure/fluff/airlock_filler)
	result = policy.classify_live_atom(airlock_filler)
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_DENIED, "An unpaired live airlock filler must be globally denied rather than relying on a runtime shell trait.")
	result = policy.classify_saved_type(/obj/structure/fluff/airlock_filler)
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_DENIED, "A forged saved airlock filler type must be rejected before construction.")
	var/obj/arbitrary_object = track_atom(new /obj)
	result = policy.classify_live_atom(arbitrary_object)
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_ALLOWED, "Object persistence is opt-out, not an exact-type allowlist.")

	var/mob/apartment_policy_transient_test/transient_mob = track_atom(new /mob/apartment_policy_transient_test)
	var/obj/projectile/apartment_policy_transient_test/transient_projectile = track_atom(new /obj/projectile/apartment_policy_transient_test)
	var/obj/effect/apartment_policy_transient_test/transient_effect = track_atom(new /obj/effect/apartment_policy_transient_test)
	for(var/atom/transient_target as anything in list(transient_mob, transient_projectile, transient_effect))
		result = policy.classify_live_atom(transient_target)
		TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_TRANSIENT, "[transient_target.type] must be transient rather than persistable.")

/datum/unit_test/apartment_persistence_saved_state_contract
	parent_type = /datum/unit_test/apartment_persistence_policy

/datum/unit_test/apartment_persistence_saved_state_contract/Run()
	var/datum/apartment_persistence_policy/policy = new
	var/obj/apartment_policy_test_node/source = track_atom(new /obj/apartment_policy_test_node)
	source.name = "renamed policy node"
	source.icon_state = "active"
	source.custom_state = "armed"
	source.custom_sequence = list("alpha", 2)
	source.custom_type = /obj/item/stack
	source.custom_associations = list("mode" = "active", "count" = 3)
	source.setDir(EAST)
	var/datum/apartment_persistence_result/live_result = policy.measure_live_subtree(source, 0, TRUE, new /datum/apartment_persistence_budget, list())
	TEST_ASSERT_EQUAL(live_result.classification, APARTMENT_PERSIST_ALLOWED, "An ordinary object with bounded get_save_vars() state must serialize.")
	var/list/live_entry = live_result.canonical_entry
	var/list/live_vars = live_entry["vars"]
	TEST_ASSERT(islist(live_vars), "Changed get_save_vars() state must produce a canonical vars object.")
	if(islist(live_vars))
		TEST_ASSERT_EQUAL(live_vars["name"], "renamed policy node", "The inherited name field must be preserved.")
		TEST_ASSERT_EQUAL(live_vars["icon_state"], "active", "The inherited icon_state field must be preserved.")
		TEST_ASSERT_EQUAL(live_vars["custom_state"], "armed", "A subtype-specific get_save_vars() field must be preserved.")
		TEST_ASSERT(islist(live_vars["custom_sequence"]), "A bounded JSON-safe list field must use the canonical tagged representation.")
		TEST_ASSERT(islist(live_vars["custom_type"]), "A typepath field must use the canonical tagged representation.")
		TEST_ASSERT(islist(live_vars["custom_associations"]), "A bounded associative-list field must use the canonical tagged representation.")

	var/datum/apartment_persistence_budget/budget = new
	var/datum/apartment_persistence_result/result = policy.sanitize_saved_entry(live_entry, 0, TRUE, budget, list())
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_ALLOWED, "The canonical live entry must pass hostile-input structural validation.")
	var/obj/apartment_policy_test_node/restored = track_atom(new /obj/apartment_policy_test_node)
	TEST_ASSERT(policy.apply_canonical_entry(restored, result.canonical_entry), "The exact live object's get_save_vars() contract must accept the canonical state.")
	TEST_ASSERT_EQUAL(restored.name, source.name, "Name must round-trip through the object-owned state contract.")
	TEST_ASSERT_EQUAL(restored.icon_state, source.icon_state, "Icon state must round-trip through the object-owned state contract.")
	TEST_ASSERT_EQUAL(restored.custom_state, source.custom_state, "Subtype-specific scalar state must round-trip.")
	TEST_ASSERT(deep_compare_list(restored.custom_sequence, source.custom_sequence), "Subtype-specific bounded list state must round-trip.")
	TEST_ASSERT_EQUAL(restored.custom_type, source.custom_type, "Subtype-specific typepath state must round-trip without degrading to text.")
	TEST_ASSERT(deep_compare_list(restored.custom_associations, source.custom_associations), "Subtype-specific bounded associative state must round-trip.")

	var/list/entry = list(
		"type" = "/obj/structure/chair/apartment_policy_unknown_test",
		"dir" = EAST,
		"offset_x" = 2,
		"offset_y" = 3,
		"vars" = list("name" = "reading chair", "color" = "#123456"),
	)
	result = policy.sanitize_saved_entry(entry, 0, TRUE, new /datum/apartment_persistence_budget, list())
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_ALLOWED, "A new ordinary subtype must pass structural validation without a catalog entry.")
	TEST_ASSERT_EQUAL(result.canonical_entry["type"], entry["type"], "Structural sanitization must retain the resolved exact type.")

	entry["vars"] = list("resistance_flags" = INDESTRUCTIBLE)
	result = policy.sanitize_saved_entry(entry, 0, TRUE, new /datum/apartment_persistence_budget, list())
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_DENIED, "Integrity/resistance state must be rejected during structural preflight.")
	TEST_ASSERT_EQUAL(result.reason, APARTMENT_PERSIST_REASON_UNKNOWN_FIELD, "A globally forbidden saved var must report an unknown field.")

	entry["vars"] = list("name" = repeat_string(MAX_NAME_LEN + 1, "x"))
	result = policy.sanitize_saved_entry(entry, 0, TRUE, new /datum/apartment_persistence_budget, list())
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_DENIED, "An overlong name must be rejected rather than truncated.")
	TEST_ASSERT_EQUAL(result.reason, APARTMENT_PERSIST_REASON_FIELD_BOUNDS, "An overlong name must report a field bound failure.")

	entry["type"] = "/obj/apartment_policy_test_node"
	entry["vars"] = list("not_in_contract" = "forged")
	result = policy.sanitize_saved_entry(entry, 0, TRUE, new /datum/apartment_persistence_budget, list())
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_ALLOWED, "Structural validation need not maintain a second copy of every subtype's field contract.")
	var/obj/apartment_policy_test_node/contract_target = track_atom(new /obj/apartment_policy_test_node)
	TEST_ASSERT(!policy.apply_canonical_entry(contract_target, result.canonical_entry), "A field absent from the instantiated object's get_save_vars() must be rejected before any saved field is applied.")
	TEST_ASSERT_EQUAL(contract_target.custom_state, initial(contract_target.custom_state), "A rejected field set must not partially mutate its target.")

	source.smoothing_flags = SMOOTH_BITMASK
	live_result = policy.measure_live_subtree(source, 0, TRUE, new /datum/apartment_persistence_budget, list())
	var/list/smoothed_vars = live_result.canonical_entry["vars"]
	TEST_ASSERT(!smoothed_vars || isnull(smoothed_vars["icon_state"]), "A smoothing-derived icon_state must not be serialized as player state.")

/datum/unit_test/apartment_symmetric_live_admission
	parent_type = /datum/unit_test/apartment_persistence_policy

/datum/unit_test/apartment_symmetric_live_admission/Run()
	var/turf/first_turf = run_loc_floor_bottom_left
	var/turf/second_turf = get_step(first_turf, EAST)
	var/area/old_first_area = first_turf.loc
	var/area/old_second_area = second_turf.loc
	var/area/misc/condo/test_area = new
	first_turf.change_area(old_first_area, test_area)
	second_turf.change_area(old_second_area, test_area)
	var/datum/district_slot/test_slot = new
	var/datum/map_template/condo/test_template = new
	// The shared admission envelope walks real template bounds, not just the cached turf list.
	test_template.width = 2
	test_template.height = 1
	test_slot.bottom_left = first_turf
	test_slot.loaded_template = test_template
	test_slot.footprint_turfs = list(first_turf, second_turf)
	test_area.owner_ckey = "admissiontest"
	test_area.owner_slot_index = 1
	test_area.owning_slot = test_slot

	var/obj/apartment_policy_test_node/ordinary = make_live_node(FALSE)
	var/datum/apartment_persistence_result/result = SSapartments.validate_apartment_admission(ordinary, null, first_turf)
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_ALLOWED, "An unfamiliar ordinary object must receive the same allow decision at live placement as at save.")
	ADD_TRAIT(ordinary, TRAIT_CONTRABAND, REF(src))
	result = SSapartments.validate_apartment_admission(ordinary, null, first_turf)
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_DENIED, "Contraband must be rejected during placement instead of silently omitted at save.")
	REMOVE_TRAIT(ordinary, TRAIT_CONTRABAND, REF(src))

	var/obj/apartment_policy_test_node/container/full_container = make_live_node(TRUE, first_turf)
	for(var/index in 1 to CONDO_CONTAINER_CONTENTS_CAP)
		make_live_node(FALSE, full_container)
	var/obj/apartment_policy_test_node/incoming_child = make_live_node(FALSE)
	result = SSapartments.validate_apartment_container_insertion(full_container, incoming_child)
	TEST_ASSERT_EQUAL(result.reason, APARTMENT_PERSIST_REASON_CHILD_CAP, "The 21st persistent child must be rejected before insertion.")

	qdel(full_container)
	qdel(incoming_child)
	var/list/top_level_roots = list()
	for(var/index in 1 to CONDO_APARTMENT_OBJECT_CAP)
		var/obj/apartment_policy_test_node/root = make_live_node(index == 1, first_turf)
		top_level_roots += root
	var/obj/apartment_policy_test_node/overflow_root = make_live_node(FALSE)
	result = SSapartments.validate_apartment_admission(overflow_root, null, first_turf)
	TEST_ASSERT_EQUAL(result.reason, APARTMENT_PERSIST_REASON_TOP_LEVEL_CAP, "The 201st top-level root must be rejected before placement.")

	var/obj/apartment_policy_test_node/container/top_container = top_level_roots[1]
	var/obj/apartment_policy_test_node/moving_root = top_level_roots[2]
	result = SSapartments.validate_apartment_admission(moving_root, first_turf, top_container)
	TEST_ASSERT_EQUAL(result.classification, APARTMENT_PERSIST_ALLOWED, "Floor-to-container movement at the root cap must apply a net minus-one top-level delta.")
	moving_root.forceMove(top_container)
	var/obj/apartment_policy_test_node/replacement_root = make_live_node(FALSE, first_turf)
	result = SSapartments.validate_apartment_admission(moving_root, top_container, second_turf)
	TEST_ASSERT_EQUAL(result.reason, APARTMENT_PERSIST_REASON_TOP_LEVEL_CAP, "Container-to-floor movement at the root cap must apply a net plus-one top-level delta.")

	qdel(overflow_root)
	qdel(replacement_root)
	for(var/obj/root as anything in top_level_roots)
		qdel(root)
	first_turf.change_area(test_area, old_first_area)
	second_turf.change_area(test_area, old_second_area)
	qdel(test_slot)
	qdel(test_template)
	qdel(test_area)

/datum/unit_test/apartment_persistence_shared_budget
	parent_type = /datum/unit_test/apartment_persistence_policy

/datum/unit_test/apartment_persistence_shared_budget/Run()
	var/datum/apartment_persistence_policy/policy = new

	var/datum/apartment_persistence_budget/live_budget = new
	var/datum/apartment_persistence_budget/saved_budget = new
	var/list/live_visited = list()
	var/list/saved_visited = list()
	var/datum/apartment_persistence_result/live_result
	var/datum/apartment_persistence_result/saved_result
	for(var/index in 1 to CONDO_APARTMENT_OBJECT_CAP)
		live_result = policy.measure_live_subtree(make_live_node(), 0, TRUE, live_budget, live_visited)
		saved_result = policy.sanitize_saved_entry(make_saved_node(), 0, TRUE, saved_budget, saved_visited)
		TEST_ASSERT_EQUAL(live_result.classification, APARTMENT_PERSIST_ALLOWED, "Live top-level entry [index] at the cap must pass.")
		TEST_ASSERT_EQUAL(saved_result.classification, APARTMENT_PERSIST_ALLOWED, "Saved top-level entry [index] at the cap must pass.")
	live_result = policy.measure_live_subtree(make_live_node(), 0, TRUE, live_budget, live_visited)
	saved_result = policy.sanitize_saved_entry(make_saved_node(), 0, TRUE, saved_budget, saved_visited)
	TEST_ASSERT_EQUAL(live_result.reason, APARTMENT_PERSIST_REASON_TOP_LEVEL_CAP, "Live top-level entry 201 must fail the root cap.")
	TEST_ASSERT_EQUAL(saved_result.reason, APARTMENT_PERSIST_REASON_TOP_LEVEL_CAP, "Saved top-level entry 201 must fail the root cap.")
	assert_same_budget(live_budget, saved_budget, "top-level cap")

	var/obj/apartment_policy_test_node/container/live_container = make_live_node(TRUE)
	var/list/saved_container = make_saved_node(TRUE)
	var/list/saved_children = list()
	saved_container["contents"] = saved_children
	for(var/index in 1 to CONDO_CONTAINER_CONTENTS_CAP)
		make_live_node(FALSE, live_container)
		saved_children += list(make_saved_node())
	live_budget = new
	saved_budget = new
	live_result = policy.measure_live_subtree(live_container, 0, TRUE, live_budget, list())
	saved_result = policy.sanitize_saved_entry(saved_container, 0, TRUE, saved_budget, list())
	TEST_ASSERT_EQUAL(live_result.classification, APARTMENT_PERSIST_ALLOWED, "Twenty direct live children must pass.")
	TEST_ASSERT_EQUAL(saved_result.classification, APARTMENT_PERSIST_ALLOWED, "Twenty direct saved children must pass.")
	make_live_node(FALSE, live_container)
	saved_children += list(make_saved_node())
	live_budget = new
	saved_budget = new
	live_result = policy.measure_live_subtree(live_container, 0, TRUE, live_budget, list())
	saved_result = policy.sanitize_saved_entry(saved_container, 0, TRUE, saved_budget, list())
	TEST_ASSERT_EQUAL(live_result.reason, APARTMENT_PERSIST_REASON_CHILD_CAP, "Twenty-one direct live children must fail.")
	TEST_ASSERT_EQUAL(saved_result.reason, APARTMENT_PERSIST_REASON_CHILD_CAP, "Twenty-one direct saved children must fail.")
	assert_same_budget(live_budget, saved_budget, "direct-child cap")

	var/obj/live_chain = make_live_node(TRUE)
	var/obj/live_tail = live_chain
	var/list/saved_chain = make_saved_node(TRUE)
	var/list/saved_tail = saved_chain
	for(var/depth in 1 to CONDO_CONTAINER_MAX_NESTING_DEPTH)
		var/obj/new_live_tail = make_live_node(TRUE, live_tail)
		live_tail = new_live_tail
		var/list/new_saved_tail = make_saved_node(TRUE)
		saved_tail["contents"] = list(new_saved_tail)
		saved_tail = new_saved_tail
	live_budget = new
	saved_budget = new
	live_result = policy.measure_live_subtree(live_chain, 0, TRUE, live_budget, list())
	saved_result = policy.sanitize_saved_entry(saved_chain, 0, TRUE, saved_budget, list())
	TEST_ASSERT_EQUAL(live_result.classification, APARTMENT_PERSIST_ALLOWED, "A live depth of ten must pass.")
	TEST_ASSERT_EQUAL(saved_result.classification, APARTMENT_PERSIST_ALLOWED, "A saved depth of ten must pass.")
	var/obj/too_deep_live = make_live_node(TRUE, live_tail)
	var/list/too_deep_saved = make_saved_node(TRUE)
	saved_tail["contents"] = list(too_deep_saved)
	live_budget = new
	saved_budget = new
	live_result = policy.measure_live_subtree(live_chain, 0, TRUE, live_budget, list())
	saved_result = policy.sanitize_saved_entry(saved_chain, 0, TRUE, saved_budget, list())
	TEST_ASSERT_EQUAL(live_result.reason, APARTMENT_PERSIST_REASON_DEPTH_CAP, "A live depth of eleven must fail.")
	TEST_ASSERT_EQUAL(saved_result.reason, APARTMENT_PERSIST_REASON_DEPTH_CAP, "A saved depth of eleven must fail.")
	assert_same_budget(live_budget, saved_budget, "depth cap")
	TEST_ASSERT(too_deep_live && too_deep_saved, "Keep depth fixtures strongly referenced through the assertions.")

	var/obj/apartment_policy_test_node/container/live_root = make_live_node(TRUE)
	var/list/live_queue = list(live_root)
	var/list/saved_root = make_saved_node(TRUE)
	var/list/saved_queue = list(saved_root)
	var/live_created = 1
	while(live_created < CONDO_APARTMENT_TOTAL_OBJECT_CAP)
		var/obj/apartment_policy_test_node/container/live_parent = live_queue[1]
		live_queue.Cut(1, 2)
		var/list/saved_parent = saved_queue[1]
		saved_queue.Cut(1, 2)
		var/list/parent_saved_children = list()
		saved_parent["contents"] = parent_saved_children
		for(var/child_index in 1 to min(CONDO_CONTAINER_CONTENTS_CAP, CONDO_APARTMENT_TOTAL_OBJECT_CAP - live_created))
			var/obj/apartment_policy_test_node/container/live_child = make_live_node(TRUE, live_parent)
			live_queue += live_child
			var/list/saved_child = make_saved_node(TRUE)
			parent_saved_children += list(saved_child)
			saved_queue += list(saved_child)
			live_created++
	live_budget = new
	saved_budget = new
	live_result = policy.measure_live_subtree(live_root, 0, TRUE, live_budget, list())
	saved_result = policy.sanitize_saved_entry(saved_root, 0, TRUE, saved_budget, list())
	TEST_ASSERT_EQUAL(live_result.classification, APARTMENT_PERSIST_ALLOWED, "Exactly 1,000 live recursive objects must pass.")
	TEST_ASSERT_EQUAL(saved_result.classification, APARTMENT_PERSIST_ALLOWED, "Exactly 1,000 saved recursive objects must pass.")
	var/obj/apartment_policy_test_node/container/live_extra_parent = live_queue[1]
	var/list/saved_extra_parent = saved_queue[1]
	make_live_node(TRUE, live_extra_parent)
	saved_extra_parent["contents"] ||= list()
	saved_extra_parent["contents"] += list(make_saved_node(TRUE))
	live_budget = new
	saved_budget = new
	live_result = policy.measure_live_subtree(live_root, 0, TRUE, live_budget, list())
	saved_result = policy.sanitize_saved_entry(saved_root, 0, TRUE, saved_budget, list())
	TEST_ASSERT_EQUAL(live_result.reason, APARTMENT_PERSIST_REASON_TOTAL_CAP, "A 1,001-object live graph must fail the recursive cap.")
	TEST_ASSERT_EQUAL(saved_result.reason, APARTMENT_PERSIST_REASON_TOTAL_CAP, "A 1,001-object saved graph must fail the recursive cap.")
	assert_same_budget(live_budget, saved_budget, "recursive total cap")

	var/obj/duplicate_live = make_live_node(TRUE)
	live_budget = new
	live_visited = list()
	policy.measure_live_subtree(duplicate_live, 0, TRUE, live_budget, live_visited)
	live_result = policy.measure_live_subtree(duplicate_live, 0, TRUE, live_budget, live_visited)
	var/list/cyclic_saved = make_saved_node(TRUE)
	cyclic_saved["contents"] = list(cyclic_saved)
	saved_budget = new
	saved_result = policy.sanitize_saved_entry(cyclic_saved, 0, TRUE, saved_budget, list())
	TEST_ASSERT_EQUAL(live_result.reason, APARTMENT_PERSIST_REASON_DUPLICATE, "A duplicate live reference must be rejected without recounting.")
	TEST_ASSERT_EQUAL(saved_result.reason, APARTMENT_PERSIST_REASON_DUPLICATE, "A cyclic saved list must be rejected without unbounded recursion.")
	assert_same_budget(live_budget, saved_budget, "duplicate/cycle")

/datum/unit_test/apartment_persistence_template_turf_coverage
	parent_type = /datum/unit_test/apartment_persistence_policy

/datum/unit_test/apartment_persistence_template_turf_coverage/Run()
	var/datum/apartment_persistence_policy/policy = new
	for(var/template_name in SScondos.condo_templates)
		var/datum/map_template/condo/current_template = SScondos.condo_templates[template_name]
		if(!current_template.purchasable)
			continue
		var/map_text = file2text(current_template.mappath)
		TEST_ASSERT(!isnull(map_text), "Purchasable template [template_name] must be readable for turf-policy coverage.")
		var/regex/turf_path = regex(@"(/turf(?:/[A-Za-z0-9_]+)+)", "g")
		while(turf_path.Find(map_text))
			var/type_text = turf_path.group[1]
			var/turf/type_path = text2path(type_text)
			TEST_ASSERT(type_path, "Purchasable template [template_name] contains unresolved turf path [type_text].")
			var/offset_kind = policy.classify_template_turf(type_path)
			TEST_ASSERT(offset_kind == APARTMENT_OFFSET_IMMUTABLE_SHELL || offset_kind == APARTMENT_OFFSET_FINISHABLE_FLOOR, "Purchasable template [template_name] turf [type_text] has no exact finish or immutable-shell classification.")
			if(ispath(type_path, /turf/open/floor) && offset_kind == APARTMENT_OFFSET_FINISHABLE_FLOOR && type_path != /turf/open/floor/plating)
				TEST_ASSERT(policy.get_finish_adapter(type_path), "Purchasable template [template_name] open floor [type_text] must resolve through the exact finish registry.")

/// A save-state seam that exercises the real scheduler/state machine without touching player data or starting
/// real timers. The production save state owns these operations, so callbacks still traverse the same code paths.
/datum/apartment_save_state/apartment_autosave_test
	var/fake_fingerprint = "baseline"
	var/capture_count = 0
	var/commit_count = 0
	var/timer_start_count = 0
	var/timer_cancel_count = 0
	var/fail_capture = FALSE
	var/fail_commit = FALSE
	var/mutate_during_capture = FALSE
	var/mutate_during_commit = FALSE

/datum/apartment_save_state/apartment_autosave_test/capture_snapshot(datum/controller/subsystem/apartments/subsystem)
	capture_count++
	if(fail_capture)
		return null
	if(mutate_during_capture)
		mutate_during_capture = FALSE
		subsystem.mark_apartment_dirty(container_ref?.resolve(), "test_capture_mutation", 1 SECONDS)
	var/datum/apartment_snapshot/snapshot = new
	snapshot.fingerprint = fake_fingerprint
	return snapshot

/datum/apartment_save_state/apartment_autosave_test/commit_snapshot(datum/controller/subsystem/apartments/subsystem, datum/apartment_snapshot/snapshot)
	commit_count++
	if(mutate_during_commit)
		mutate_during_commit = FALSE
		subsystem.mark_apartment_dirty(container_ref?.resolve(), "test_commit_mutation", 1 SECONDS)
	return !fail_commit

/datum/apartment_save_state/apartment_autosave_test/checkpoint_authority_matches(datum/controller/subsystem/apartments/subsystem)
	return TRUE

/datum/apartment_save_state/apartment_autosave_test/accept_committed_snapshot_result(
	datum/controller/subsystem/apartments/subsystem,
	commit_result,
	datum/json_database/apartment_authority/expected_database,
	expected_load_status,
)
	if(istype(commit_result, /datum/apartment_content_store_result))
		var/datum/apartment_content_store_result/typed_result = commit_result
		return typed_result.success
	return !!commit_result

/datum/apartment_save_state/apartment_autosave_test/start_timer(datum/controller/subsystem/apartments/subsystem, key, delay, captured_revision)
	timer_start_count++
	return timer_start_count

/datum/apartment_save_state/apartment_autosave_test/cancel_timer(timer_to_cancel)
	if(timer_to_cancel)
		timer_cancel_count++

/// Uses a deterministic snapshot but retains the production authenticated content-store commit.
/datum/apartment_save_state/apartment_unload_io_test
	var/fake_fingerprint = "baseline"
	var/list/fake_objects = list()
	var/list/fake_turfs = list()
	var/list/fake_environment = list()
	var/capture_count = 0
	var/commit_count = 0

/datum/apartment_save_state/apartment_unload_io_test/proc/current_fake_record()
	return safe_json_decode(json_encode(list(
		"objects" = fake_objects,
		"turfs" = fake_turfs,
		APARTMENT_RECORD_ENVIRONMENT = fake_environment,
	), JSON_PRETTY_PRINT))

/datum/apartment_save_state/apartment_unload_io_test/capture_snapshot(datum/controller/subsystem/apartments/subsystem)
	capture_count++
	var/list/frozen_record = current_fake_record()
	if(!islist(frozen_record))
		return null
	var/datum/apartment_snapshot/snapshot = new
	snapshot.objects = frozen_record["objects"]
	snapshot.turfs = frozen_record["turfs"]
	snapshot.environment = frozen_record[APARTMENT_RECORD_ENVIRONMENT]
	var/canonical_fingerprint = rustg_hash_string(RUSTG_HASH_SHA256, json_encode(snapshot.as_record(), JSON_PRETTY_PRINT))
	// Existing checkpoint-failure fixtures use fake_fingerprint solely to force a disk-write attempt. A retained
	// escrow fixture must leave it at baseline (or provide non-empty canonical content) so its fingerprint remains
	// the hash of the exact bytes subsequently verified against the live apartment.
	snapshot.fingerprint = !length(snapshot.objects) && !length(snapshot.turfs) && !length(snapshot.environment) \
		&& fake_fingerprint != "baseline" ? fake_fingerprint : canonical_fingerprint
	// Transaction fixtures use an empty persistent graph. That is a complete identity manifest, not an unsealed one.
	snapshot.manifest_complete = !length(snapshot.objects)
	return snapshot

/datum/apartment_save_state/apartment_unload_io_test/commit_snapshot(datum/controller/subsystem/apartments/subsystem, datum/apartment_snapshot/snapshot)
	commit_count++
	return ..()

/datum/apartment_save_state/apartment_unload_io_test/start_timer(datum/controller/subsystem/apartments/subsystem, key, delay, captured_revision)
	return 1

/datum/apartment_save_state/apartment_unload_io_test/cancel_timer(timer_to_cancel)
	return

/// Runs the real authenticated disk commit, then corrupts only the returned publication basis. This proves the
/// checkpoint does not infer/re-read authority after a commit whose typed outcome cannot be authenticated.
/datum/apartment_save_state/apartment_checkpoint_result_test
	parent_type = /datum/apartment_save_state/apartment_unload_io_test
	var/result_mode
	var/datum/json_database/apartment_authority/alternate_database
	var/authority_mutation_succeeded = FALSE

/datum/apartment_save_state/apartment_checkpoint_result_test/commit_snapshot(datum/controller/subsystem/apartments/subsystem, datum/apartment_snapshot/snapshot)
	var/datum/apartment_content_store_result/commit_outcome = ..()
	if(!commit_outcome?.success)
		return commit_outcome
	authority_mutation_succeeded = FALSE
	if(result_mode == "missing_database_ref")
		commit_outcome.authority_database_ref = null
	else if(result_mode == "wrong_database_ref")
		commit_outcome.authority_database_ref = WEAKREF(alternate_database)
	else if(result_mode == "missing_load_status")
		commit_outcome.authority_load_status = null
	else if(result_mode == "wrong_load_status")
		commit_outcome.authority_load_status = JSON_DB_LOAD_INVALID
	else if(result_mode == "missing_authority")
		commit_outcome.authority = null
	else if(result_mode == "mismatched_authority")
		commit_outcome.authority["owner_display_name"] = "Mismatched returned authority"
	else if(result_mode == "missing_content")
		commit_outcome.content = null
	else if(result_mode == "mismatched_objects")
		commit_outcome.content["objects"]["unexpected"] = TRUE
	else if(result_mode == "mismatched_turfs")
		commit_outcome.content["turfs"]["unexpected"] = TRUE
	else if(result_mode == "mismatched_environment")
		commit_outcome.content["environment"]["unexpected"] = TRUE
	else if(result_mode == "mismatched_content_generation")
		commit_outcome.content["generation"]--
	else if(result_mode == "wrong_reason")
		commit_outcome.reason = APARTMENT_CONTENT_STORE_MALFORMED
	else if(result_mode == "recovered_previous")
		commit_outcome.recovered_previous = TRUE
	else if(result_mode == "mutated_state_database_ref")
		authority_database_ref = WEAKREF(alternate_database)
	else if(result_mode == "mutated_state_load_status")
		authority_load_status = JSON_DB_LOAD_INVALID
	else if(result_mode == "mutated_state_authority")
		authority_snapshot["owner_display_name"] = "Mutated lower-seam binding"
	else if(result_mode == "mutated_snapshot_fingerprint")
		snapshot.fingerprint = "mutated-lower-seam-fingerprint"
	else if(result_mode == "mutated_state_authority_and_fingerprint")
		authority_snapshot["owner_display_name"] = "Mutated bypass binding"
		snapshot.fingerprint = "mutated-bypass-fingerprint"
	else if(result_mode == "mutated_state_authority_and_container")
		authority_snapshot["owner_display_name"] = "Mutated container-bypass binding"
		container_ref = null
	else if(result_mode == "mutated_immutable_authority" || result_mode == "mutated_previous_digest")
		var/datum/json_database/apartment_authority/database = commit_outcome.authority_database_ref?.resolve()
		var/list/mutated_authority = commit_outcome.authority.Copy()
		if(result_mode == "mutated_immutable_authority")
			mutated_authority["owner_display_name"] = "Mutated immutable authority"
		else
			mutated_authority["previous_sha256"] = "0000000000000000000000000000000000000000000000000000000000000000"
		var/datum/json_database_write_result/replacement = database?.replace_and_save(mutated_authority)
		authority_mutation_succeeded = !!replacement?.success
		commit_outcome.authority = mutated_authority
	return commit_outcome

/// Forces the only rejection point after bind_apartment_save_state_authority() has installed the candidate.
/datum/controller/subsystem/apartments/apartment_checkpoint_post_bind_failure_test
	dependencies = list()
	ss_flags = SS_NO_INIT | SS_NO_FIRE
	var/reject_bound_authority = FALSE

/datum/controller/subsystem/apartments/apartment_checkpoint_post_bind_failure_test/New()
	return

/datum/controller/subsystem/apartments/apartment_checkpoint_post_bind_failure_test/apartment_save_state_authority_matches(datum/apartment_save_state/state)
	if(reject_bound_authority)
		return FALSE
	return ..()

/datum/unit_test/apartment_autosave
	abstract_type = /datum/unit_test/apartment_autosave
	var/list/tracked_slots
	var/list/tracked_states
	var/list/tracked_atoms

/datum/unit_test/apartment_autosave/New()
	tracked_slots = list()
	tracked_states = list()
	tracked_atoms = list()
	return ..()

/datum/unit_test/apartment_autosave/Destroy()
	for(var/datum/district_slot/slot as anything in tracked_slots)
		var/key = SSapartments.owner_key(slot.owner_ckey, slot.owner_slot_index)
		if(SSapartments.active_owned_apartments[key] == slot)
			SSapartments.active_owned_apartments -= key
		slot.apartment_save_state = null
	QDEL_LIST(tracked_states)
	QDEL_LIST(tracked_atoms)
	QDEL_LIST(tracked_slots)
	return ..()

/datum/unit_test/apartment_autosave/proc/make_state(suffix = "main", fingerprint = "baseline")
	var/datum/district_slot/slot = new
	slot.owner_ckey = ckey("autosave_[type]_[suffix]")
	slot.owner_slot_index = 1
	slot.is_loaded = TRUE
	var/key = SSapartments.owner_key(slot.owner_ckey, slot.owner_slot_index)
	var/datum/apartment_save_state/apartment_autosave_test/state = new(slot, key, slot.owner_ckey, slot.owner_slot_index, ++SSapartments.next_apartment_save_generation)
	state.last_fingerprint = fingerprint
	state.observed_fingerprint = fingerprint
	state.next_fingerprint_audit = world.time + APARTMENT_FINGERPRINT_AUDIT_INTERVAL
	slot.apartment_save_state = state
	SSapartments.active_owned_apartments[key] = slot
	tracked_slots += slot
	tracked_states += state
	return state

/datum/unit_test/apartment_autosave/proc/track_atom(atom/movable/target)
	tracked_atoms += target
	return target

/datum/unit_test/apartment_autosave_scheduler
	parent_type = /datum/unit_test/apartment_autosave

/datum/unit_test/apartment_autosave_scheduler/Run()
	var/datum/apartment_save_state/apartment_autosave_test/state = make_state("quiet")
	var/datum/district_slot/slot = state.container_ref.resolve()
	var/key = state.owner_key
	SSapartments.mark_apartment_dirty(slot, "first", 0)
	TEST_ASSERT_EQUAL(state.timer_due_at, 10 SECONDS, "One edit at second zero must be due at second ten.")
	var/first_timer = state.timer_id
	SSapartments.mark_apartment_dirty(slot, "second", 9 SECONDS)
	TEST_ASSERT_EQUAL(state.timer_due_at, 19 SECONDS, "An edit at second nine must move the trailing-quiet deadline to second nineteen.")
	TEST_ASSERT_EQUAL(state.timer_id, first_timer, "Coalescing must keep exactly one active timer.")
	SSapartments.run_apartment_autosave(key, state.container_ref, state.load_generation, 1, 10 SECONDS)
	TEST_ASSERT_EQUAL(state.commit_count, 0, "The early callback captured before the second edit must not write.")
	TEST_ASSERT_EQUAL(state.timer_due_at, 19 SECONDS, "The early callback must preserve the later quiet deadline.")
	TEST_ASSERT(state.timer_id, "The early callback must leave one replacement timer active.")

	var/datum/apartment_save_state/apartment_autosave_test/hard_max = make_state("hard_max")
	var/datum/district_slot/hard_slot = hard_max.container_ref.resolve()
	hard_max.fake_fingerprint = "continuous_changed"
	SSapartments.mark_apartment_dirty(hard_slot, "first", 0)
	var/hard_timer_revision = hard_max.timer_revision
	SSapartments.mark_apartment_dirty(hard_slot, "continuous", 59 SECONDS)
	TEST_ASSERT_EQUAL(hard_max.timer_due_at, 60 SECONDS, "Continuous edits through second fifty-nine must still checkpoint at second sixty.")
	TEST_ASSERT(SSapartments.run_apartment_autosave(hard_max.owner_key, hard_max.container_ref, hard_max.load_generation, hard_timer_revision, 60 SECONDS), "The active callback must checkpoint the latest revision at its hard deadline despite intervening edits.")
	TEST_ASSERT_EQUAL(hard_max.capture_count, 1, "The hard-deadline callback must capture immediately instead of deferring to another timer.")
	TEST_ASSERT_EQUAL(hard_max.commit_count, 1, "The hard-deadline callback must commit the changed snapshot exactly once.")
	TEST_ASSERT_EQUAL(hard_max.saved_revision, 2, "The hard-deadline checkpoint must include the later edit.")
	TEST_ASSERT(!hard_max.timer_id && isnull(hard_max.first_dirty_at), "A completed hard-deadline checkpoint must leave no deferred dirty generation.")

	var/datum/apartment_save_state/apartment_autosave_test/retry = make_state("retry")
	var/datum/district_slot/retry_slot = retry.container_ref.resolve()
	retry.fake_fingerprint = "changed"
	retry.fail_commit = TRUE
	SSapartments.mark_apartment_dirty(retry_slot, "fail", 0)
	SSapartments.run_apartment_autosave(retry.owner_key, retry.container_ref, retry.load_generation, retry.revision, 10 SECONDS)
	TEST_ASSERT_EQUAL(retry.commit_count, 1, "The due callback must attempt exactly one commit.")
	TEST_ASSERT_EQUAL(retry.timer_due_at, 40 SECONDS, "A failed save at second ten must retry no earlier than second forty.")
	TEST_ASSERT(retry.revision > retry.saved_revision, "A failed save must preserve dirty state.")

	var/datum/apartment_save_state/apartment_autosave_test/capture_retry = make_state("capture_retry")
	var/datum/district_slot/capture_retry_slot = capture_retry.container_ref.resolve()
	capture_retry.fail_capture = TRUE
	SSapartments.mark_apartment_dirty(capture_retry_slot, "capture_fail", 0)
	SSapartments.run_apartment_autosave(capture_retry.owner_key, capture_retry.container_ref, capture_retry.load_generation, capture_retry.revision, 10 SECONDS)
	TEST_ASSERT_EQUAL(capture_retry.capture_count, 1, "A due callback must attempt one canonical capture.")
	TEST_ASSERT_EQUAL(capture_retry.commit_count, 0, "A failed canonical capture must never reach the content store.")
	TEST_ASSERT_EQUAL(capture_retry.timer_due_at, 40 SECONDS, "A failed canonical capture at second ten must use the thirty-second retry backoff.")
	TEST_ASSERT(capture_retry.revision > capture_retry.saved_revision, "A failed canonical capture must remain dirty.")

/datum/unit_test/apartment_autosave_stale_callbacks
	parent_type = /datum/unit_test/apartment_autosave

/datum/unit_test/apartment_autosave_stale_callbacks/Run()
	var/datum/apartment_save_state/apartment_autosave_test/old_state = make_state("reload")
	var/datum/district_slot/slot = old_state.container_ref.resolve()
	SSapartments.mark_apartment_dirty(slot, "old", 0)
	var/datum/weakref/old_ref = old_state.container_ref
	var/old_generation = old_state.load_generation
	var/old_revision = old_state.revision
	var/datum/apartment_save_state/apartment_autosave_test/new_state = new(slot, old_state.owner_key, slot.owner_ckey, slot.owner_slot_index, ++SSapartments.next_apartment_save_generation)
	new_state.last_fingerprint = "new"
	new_state.observed_fingerprint = "new"
	slot.apartment_save_state = new_state
	tracked_states += new_state
	SSapartments.run_apartment_autosave(old_state.owner_key, old_ref, old_generation, old_revision, 10 SECONDS)
	TEST_ASSERT_EQUAL(new_state.commit_count, 0, "An old-generation callback must not save a reloaded apartment.")
	TEST_ASSERT_EQUAL(new_state.revision, 0, "An old-generation callback must not clear or mutate the new generation.")

	var/datum/apartment_save_state/apartment_autosave_test/later_revision = make_state("later_revision")
	var/datum/district_slot/later_slot = later_revision.container_ref.resolve()
	SSapartments.mark_apartment_dirty(later_slot, "one", 0)
	var/captured_revision = later_revision.revision
	SSapartments.mark_apartment_dirty(later_slot, "two", 1 SECONDS)
	SSapartments.run_apartment_autosave(later_revision.owner_key, later_revision.container_ref, later_revision.load_generation, captured_revision, 10 SECONDS)
	TEST_ASSERT_EQUAL(later_revision.commit_count, 0, "A stale-revision callback must not commit older content.")
	TEST_ASSERT_EQUAL(later_revision.saved_revision, 0, "A stale-revision callback must not clear the later edit.")
	TEST_ASSERT(later_revision.timer_id, "A stale-revision callback must keep the later revision scheduled.")

	var/datum/apartment_save_state/apartment_autosave_test/deleted = make_state("deleted")
	var/datum/district_slot/deleted_slot = deleted.container_ref.resolve()
	SSapartments.mark_apartment_dirty(deleted_slot, "delete_container", 0)
	var/datum/weakref/deleted_ref = deleted.container_ref
	var/deleted_generation = deleted.load_generation
	var/deleted_revision = deleted.revision
	qdel(deleted_slot)
	SSapartments.run_apartment_autosave(deleted.owner_key, deleted_ref, deleted_generation, deleted_revision, 10 SECONDS)
	TEST_ASSERT_EQUAL(deleted.commit_count, 0, "A callback whose container was qdeleted must not commit.")
	tracked_slots -= deleted_slot

/datum/unit_test/apartment_autosave_revision_completion
	parent_type = /datum/unit_test/apartment_autosave

/datum/unit_test/apartment_autosave_revision_completion/Run()
	var/datum/apartment_save_state/apartment_autosave_test/state = make_state("stable")
	var/datum/district_slot/slot = state.container_ref.resolve()
	state.fake_fingerprint = "stable_changed"
	SSapartments.mark_apartment_dirty(slot, "stable", 0)
	SSapartments.run_apartment_autosave(state.owner_key, state.container_ref, state.load_generation, state.revision, 10 SECONDS)
	TEST_ASSERT_EQUAL(state.commit_count, 1, "A stable due revision must commit exactly once.")
	TEST_ASSERT_EQUAL(state.saved_revision, state.revision, "A stable successful revision must become clean.")
	TEST_ASSERT_EQUAL(state.last_fingerprint, "stable_changed", "The committed fingerprint must become the clean baseline.")
	TEST_ASSERT_NULL(state.timer_id, "A successful save must leave no queued timer.")

	var/datum/apartment_save_state/apartment_autosave_test/during_capture = make_state("capture")
	var/datum/district_slot/capture_slot = during_capture.container_ref.resolve()
	during_capture.fake_fingerprint = "capture_changed"
	during_capture.mutate_during_capture = TRUE
	SSapartments.mark_apartment_dirty(capture_slot, "capture", 0)
	SSapartments.run_apartment_autosave(during_capture.owner_key, during_capture.container_ref, during_capture.load_generation, during_capture.revision, 10 SECONDS)
	TEST_ASSERT_EQUAL(during_capture.commit_count, 0, "A revision changed during traversal must discard the unstable snapshot.")
	TEST_ASSERT(during_capture.revision > during_capture.saved_revision && during_capture.timer_id, "A traversal-time edit must remain dirty and scheduled.")
	TEST_ASSERT_EQUAL(during_capture.timer_due_at, 11 SECONDS, "A traversal invalidated by a newer revision must retain that revision's ordinary quiet deadline.")
	TEST_ASSERT_NULL(during_capture.retry_at, "A newer revision during traversal is not an I/O failure and must not enter retry backoff.")

	var/datum/apartment_save_state/apartment_autosave_test/during_commit = make_state("commit")
	var/datum/district_slot/commit_slot = during_commit.container_ref.resolve()
	during_commit.fake_fingerprint = "commit_changed"
	during_commit.mutate_during_commit = TRUE
	SSapartments.mark_apartment_dirty(commit_slot, "commit", 0)
	var/committed_revision = during_commit.revision
	SSapartments.run_apartment_autosave(during_commit.owner_key, during_commit.container_ref, during_commit.load_generation, committed_revision, 10 SECONDS)
	TEST_ASSERT_EQUAL(during_commit.commit_count, 1, "A stable captured revision may commit once.")
	TEST_ASSERT(during_commit.revision > committed_revision, "The commit seam must have delivered the later edit.")
	TEST_ASSERT(during_commit.saved_revision < during_commit.revision && during_commit.timer_id, "An edit during commit must remain dirty and scheduled.")

/datum/unit_test/apartment_autosave_fingerprint_and_flush
	parent_type = /datum/unit_test/apartment_autosave

/datum/unit_test/apartment_autosave_fingerprint_and_flush/Run()
	var/datum/apartment_save_state/apartment_autosave_test/unchanged = make_state("unchanged")
	unchanged.next_fingerprint_audit = 0
	SSapartments.process_apartment_fingerprint_audits(0)
	TEST_ASSERT_EQUAL(unchanged.capture_count, 1, "A due fingerprint audit must rebuild canonical state in memory.")
	TEST_ASSERT_EQUAL(unchanged.commit_count, 0, "An unchanged fingerprint audit must perform zero disk writes.")
	TEST_ASSERT_EQUAL(unchanged.revision, 0, "An unchanged fingerprint audit must keep the apartment clean.")

	var/datum/apartment_save_state/apartment_autosave_test/fallback = make_state("fallback")
	fallback.fake_fingerprint = "unsignalled_change"
	fallback.next_fingerprint_audit = 0
	SSapartments.process_apartment_fingerprint_audits(0)
	TEST_ASSERT_EQUAL(fallback.commit_count, 0, "Fingerprint detection itself must remain an in-memory comparison.")
	TEST_ASSERT(fallback.revision > fallback.saved_revision && fallback.timer_id, "An unsignalled canonical change must enter the ordinary autosave scheduler.")

	var/datum/apartment_save_state/apartment_autosave_test/already_dirty = make_state("already_dirty")
	var/datum/district_slot/already_dirty_slot = already_dirty.container_ref.resolve()
	already_dirty.fake_fingerprint = "signalled_change"
	already_dirty.next_fingerprint_audit = 0
	SSapartments.mark_apartment_dirty(already_dirty_slot, "prompt_signal", 0)
	var/prompt_revision = already_dirty.revision
	var/prompt_due_at = already_dirty.timer_due_at
	SSapartments.process_apartment_fingerprint_audits(0)
	TEST_ASSERT_EQUAL(already_dirty.revision, prompt_revision, "The audit must not double-count a change already reported by a prompt signal.")
	TEST_ASSERT_EQUAL(already_dirty.timer_due_at, prompt_due_at, "The audit must not push an already-dirty quiet deadline.")

	var/datum/apartment_save_state/apartment_autosave_test/clean_flush = make_state("clean_flush")
	TEST_ASSERT(SSapartments.flush_apartment_checkpoint(clean_flush.owner_key, "clean", FALSE, TRUE, 0), "A clean verified checkpoint must succeed.")
	TEST_ASSERT_EQUAL(clean_flush.capture_count, 1, "verify_clean must fingerprint even without a dirty hint.")
	TEST_ASSERT_EQUAL(clean_flush.commit_count, 0, "An unchanged verified checkpoint must perform zero writes.")

	var/datum/apartment_save_state/apartment_autosave_test/forced_clean_flush = make_state("forced_clean_flush")
	TEST_ASSERT(SSapartments.flush_apartment_checkpoint(forced_clean_flush.owner_key, "forced_clean", TRUE, TRUE, 0), "A forced lifecycle verification of clean state must succeed.")
	TEST_ASSERT_EQUAL(forced_clean_flush.capture_count, 1, "A forced clean lifecycle checkpoint must still verify canonical state.")
	TEST_ASSERT_EQUAL(forced_clean_flush.commit_count, 0, "verify_clean must avoid a disk write when the canonical fingerprint is unchanged, even at a forced lifecycle boundary.")

	var/datum/apartment_save_state/apartment_autosave_test/dirty_flush = make_state("dirty_flush")
	var/datum/district_slot/dirty_slot = dirty_flush.container_ref.resolve()
	dirty_flush.fake_fingerprint = "flush_changed"
	SSapartments.mark_apartment_dirty(dirty_slot, "flush", 0)
	TEST_ASSERT(SSapartments.flush_apartment_checkpoint(dirty_flush.owner_key, "flush", FALSE, TRUE, 1 SECONDS), "A dirty synchronous checkpoint must succeed.")
	TEST_ASSERT_EQUAL(dirty_flush.timer_cancel_count, 1, "A synchronous checkpoint must cancel its queued timer.")
	TEST_ASSERT_EQUAL(dirty_flush.commit_count, 1, "A changed synchronous checkpoint must commit exactly once.")
	TEST_ASSERT_NULL(dirty_flush.timer_id, "A successful synchronous checkpoint must leave no stale callback.")

/datum/unit_test/apartment_autosave_dirty_filters
	parent_type = /datum/unit_test/apartment_autosave

/datum/unit_test/apartment_autosave_dirty_filters/Run()
	var/datum/apartment_save_state/apartment_autosave_test/state = make_state("filters")
	var/datum/district_slot/slot = state.container_ref.resolve()
	var/obj/apartment_policy_test_node/container/root = track_atom(new /obj/apartment_policy_test_node/container)
	TEST_ASSERT_EQUAL(SSapartments.attach_apartment_persistence_trackers(root, state), 1, "An admitted persistent object must receive one tracker.")
	root.setDir(EAST)
	TEST_ASSERT_EQUAL(state.revision, 1, "A persisted direction change must dirty exactly once.")
	var/revision_after_direction = state.revision
	root.take_damage(1, BRUTE)
	root.update_appearance()
	TEST_ASSERT_EQUAL(state.revision, revision_after_direction, "Damage and generic appearance refreshes are not persisted dirty events.")

	var/obj/apartment_policy_test_node/child = track_atom(new /obj/apartment_policy_test_node)
	child.forceMove(root)
	TEST_ASSERT(child.GetComponent(/datum/component/apartment_persistence_tracker), "A nested object arrival must attach a persistence tracker.")
	TEST_ASSERT_EQUAL(state.revision, revision_after_direction + 1, "A nested persistent arrival must dirty once.")
	var/revision_after_insert = state.revision
	child.moveToNullspace()
	TEST_ASSERT_EQUAL(state.revision, revision_after_insert + 1, "A nested persistent exit must dirty once.")

	var/mob/apartment_policy_transient_test/transient_mob = track_atom(new /mob/apartment_policy_transient_test)
	var/obj/projectile/apartment_policy_transient_test/transient_projectile = track_atom(new /obj/projectile/apartment_policy_transient_test)
	TEST_ASSERT_EQUAL(SSapartments.attach_apartment_persistence_trackers(transient_mob, state), 0, "Mobs must never receive persistence trackers.")
	TEST_ASSERT_EQUAL(SSapartments.attach_apartment_persistence_trackers(transient_projectile, state), 0, "Projectiles must never receive persistence trackers.")
	var/revision_before_transients = state.revision
	for(var/index in 1 to 100)
		transient_mob.forceMove(index % 2 ? run_loc_floor_bottom_left : run_loc_floor_top_right)
	TEST_ASSERT_EQUAL(state.revision, revision_before_transients, "One hundred mob moves must not dirty apartment content.")

	qdel(root)
	tracked_atoms -= root
	TEST_ASSERT_EQUAL(state.revision, revision_before_transients + 1, "Deleting a tracked persistent object must dirty once.")

	var/turf/admission_turf = run_loc_floor_bottom_left
	var/area/original_area = admission_turf.loc
	var/area/misc/condo/admission_area = new
	admission_turf.change_area(original_area, admission_area)
	var/datum/map_template/condo/admission_template = new
	admission_template.width = 1
	admission_template.height = 1
	slot.bottom_left = admission_turf
	slot.loaded_template = admission_template
	slot.footprint_turfs = list(admission_turf)
	admission_area.owner_ckey = slot.owner_ckey
	admission_area.owner_slot_index = slot.owner_slot_index
	admission_area.owning_slot = slot
	var/obj/apartment_policy_test_node/container/admission_root = track_atom(new /obj/apartment_policy_test_node/container(admission_turf))
	for(var/index in 1 to CONDO_CONTAINER_CONTENTS_CAP)
		track_atom(new /obj/apartment_policy_test_node(admission_root))
	var/attached_graph_count = SSapartments.attach_apartment_persistence_trackers(admission_root, state)
	var/revision_before_denied_nested = state.revision
	var/obj/apartment_policy_test_node/denied_nested = track_atom(new /obj/apartment_policy_test_node)
	denied_nested.forceMove(admission_root)
	var/denied_nested_location = denied_nested.loc
	var/denied_nested_tracker = denied_nested.GetComponent(/datum/component/apartment_persistence_tracker)
	var/revision_after_denied_nested = state.revision
	var/obj/apartment_policy_test_node/container/source_root = track_atom(new /obj/apartment_policy_test_node/container(admission_turf))
	var/obj/apartment_policy_test_node/tracked_denied_nested = track_atom(new /obj/apartment_policy_test_node(source_root))
	var/source_graph_attached = SSapartments.attach_apartment_persistence_trackers(source_root, state)
	var/revision_before_transient_nested = state.revision
	transient_projectile.forceMove(source_root)
	var/transient_nested_arrival_allowed = transient_projectile.loc == source_root
	var/transient_nested_arrival_tracker = transient_projectile.GetComponent(/datum/component/apartment_persistence_tracker)
	var/revision_after_transient_nested = state.revision
	transient_projectile.moveToNullspace()
	var/obj/apartment_policy_test_node/container/allowed_source_root = track_atom(new /obj/apartment_policy_test_node/container(admission_turf))
	var/obj/apartment_policy_test_node/container/allowed_destination_root = track_atom(new /obj/apartment_policy_test_node/container(admission_turf))
	var/obj/apartment_policy_test_node/allowed_tracked_nested = track_atom(new /obj/apartment_policy_test_node(allowed_source_root))
	var/allowed_source_graph_attached = SSapartments.attach_apartment_persistence_trackers(allowed_source_root, state)
	var/allowed_destination_graph_attached = SSapartments.attach_apartment_persistence_trackers(allowed_destination_root, state)
	var/datum/component/apartment_persistence_tracker/allowed_tracker_before = allowed_tracked_nested.GetComponent(/datum/component/apartment_persistence_tracker)
	var/revision_before_allowed_move = state.revision
	allowed_tracked_nested.forceMove(allowed_destination_root)
	var/allowed_nested_reached_destination = allowed_tracked_nested.loc == allowed_destination_root
	var/datum/component/apartment_persistence_tracker/allowed_tracker_after = allowed_tracked_nested.GetComponent(/datum/component/apartment_persistence_tracker)
	var/allowed_tracker_retained = allowed_tracker_before && allowed_tracker_after == allowed_tracker_before && !QDELETED(allowed_tracker_after)
	var/revision_after_allowed_move = state.revision
	var/revision_before_tracked_denial = state.revision
	var/timer_due_before_tracked_denial = state.timer_due_at
	var/first_dirty_before_tracked_denial = state.first_dirty_at
	var/last_dirty_before_tracked_denial = state.last_dirty_at
	tracked_denied_nested.forceMove(admission_root)
	var/tracked_denied_rolled_back = tracked_denied_nested.loc == source_root
	var/datum/component/apartment_persistence_tracker/tracked_denied_tracker = tracked_denied_nested.GetComponent(/datum/component/apartment_persistence_tracker)
	var/tracked_denied_tracker_retained = tracked_denied_tracker && !QDELETED(tracked_denied_tracker)
	var/revision_after_tracked_denial = state.revision
	var/timer_due_after_tracked_denial = state.timer_due_at
	var/first_dirty_after_tracked_denial = state.first_dirty_at
	var/last_dirty_after_tracked_denial = state.last_dirty_at

	qdel(admission_root)
	tracked_atoms -= admission_root
	qdel(denied_nested)
	tracked_atoms -= denied_nested
	qdel(source_root)
	tracked_atoms -= source_root
	qdel(tracked_denied_nested)
	tracked_atoms -= tracked_denied_nested
	qdel(allowed_source_root)
	tracked_atoms -= allowed_source_root
	qdel(allowed_destination_root)
	tracked_atoms -= allowed_destination_root
	qdel(allowed_tracked_nested)
	tracked_atoms -= allowed_tracked_nested
	admission_turf.change_area(admission_area, original_area)
	slot.bottom_left = null
	slot.loaded_template = null
	slot.footprint_turfs = null
	qdel(admission_template)
	qdel(admission_area)

	TEST_ASSERT_EQUAL(attached_graph_count, CONDO_CONTAINER_CONTENTS_CAP + 1, "A fully admitted container graph must attach trackers to its root and every persistent child.")
	TEST_ASSERT(denied_nested_location != admission_root, "A custom nested arrival beyond the child cap must be rejected from the live graph.")
	TEST_ASSERT_NULL(denied_nested_tracker, "A nested graph rejected by full admission must never receive a persistence tracker.")
	TEST_ASSERT_EQUAL(revision_after_denied_nested, revision_before_denied_nested, "Rejecting a nested arrival must not dirty unchanged canonical state.")
	TEST_ASSERT_EQUAL(source_graph_attached, 2, "The denial fixture must begin with an already-tracked source container and child.")
	TEST_ASSERT(transient_nested_arrival_allowed, "A transient nested arrival must remain allowed in the destination container.")
	TEST_ASSERT_NULL(transient_nested_arrival_tracker, "A transient nested arrival must remain untracked.")
	TEST_ASSERT_EQUAL(revision_after_transient_nested, revision_before_transient_nested, "A transient nested arrival through the destination hook must not dirty apartment content.")
	TEST_ASSERT_EQUAL(allowed_source_graph_attached, 2, "The allowed-move fixture must track its source container and child.")
	TEST_ASSERT_EQUAL(allowed_destination_graph_attached, 1, "The allowed-move fixture must track its destination container.")
	TEST_ASSERT(allowed_nested_reached_destination, "An allowed move between tracked containers in one apartment must reach its destination.")
	TEST_ASSERT(allowed_tracker_retained, "An allowed move between tracked containers must retain the child's existing persistence tracker.")
	TEST_ASSERT_EQUAL(revision_after_allowed_move, revision_before_allowed_move + 1, "An allowed move between tracked containers in one apartment must dirty exactly once.")
	TEST_ASSERT(tracked_denied_rolled_back, "A denied move of an already-tracked child must roll it back to its original container.")
	TEST_ASSERT(tracked_denied_tracker_retained, "A rolled-back child must retain its original generation's tracker.")
	TEST_ASSERT_EQUAL(revision_after_tracked_denial, revision_before_tracked_denial, "A denied nested move and its rollback leave canonical state unchanged and must not dirty.")
	TEST_ASSERT_EQUAL(timer_due_after_tracked_denial, timer_due_before_tracked_denial, "A denied nested move and rollback must not move the active autosave deadline.")
	TEST_ASSERT_EQUAL(first_dirty_after_tracked_denial, first_dirty_before_tracked_denial, "A denied nested move and rollback must not replace the first-dirty timestamp.")
	TEST_ASSERT_EQUAL(last_dirty_after_tracked_denial, last_dirty_before_tracked_denial, "A denied nested move and rollback must not move the last-dirty timestamp.")

/datum/unit_test/apartment_autosave_finish_boundary
	parent_type = /datum/unit_test/apartment_autosave

/datum/unit_test/apartment_autosave_finish_boundary/Run()
	var/datum/apartment_save_state/apartment_autosave_test/state = make_state("finish")
	var/datum/district_slot/slot = state.container_ref.resolve()
	var/turf/fixture = run_loc_floor_bottom_left
	var/original_type = fixture.type
	var/original_baseturfs = islist(fixture.baseturfs) ? fixture.baseturfs.Copy() : fixture.baseturfs
	fixture = fixture.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/apartment_layout_policy/layout = new(slot, ++SSapartments.next_layout_generation)
	if(!layout.capture(list(fixture)))
		qdel(layout)
		fixture = run_loc_floor_bottom_left
		fixture.ChangeTurf(original_type, original_baseturfs)
		TEST_FAIL("The finish autosave fixture must install one finishable coordinate.")
		return
	fixture = run_loc_floor_bottom_left
	var/revision_before_finish = state.revision
	var/list/post_change_callbacks = list()
	fixture = fixture.ChangeTurf(/turf/open/floor/carpet, list(/turf/open/floor/plating/apartment_structural), NONE, post_change_callbacks)
	for(var/datum/callback/callback as anything in post_change_callbacks)
		callback.Invoke(fixture)
	var/revision_after_finish = state.revision
	layout.refresh_finish_dirty_signals(fixture)
	fixture.update_atom_colour()
	var/revision_before_noop_refresh = state.revision
	fixture.setDir(fixture.dir)
	fixture.update_atom_colour()
	var/revision_after_noop_refresh = state.revision
	fixture.ChangeTurf(/turf/open/space)
	var/revision_after_rejected_change = state.revision
	fixture.ChangeTurf(
		/turf/open/floor/plating/apartment_structural,
		list(/turf/open/floor/plating/apartment_structural),
		CHANGETURF_IGNORE_APARTMENT_SHELL,
	)
	var/revision_after_trusted_restore = state.revision
	qdel(layout)
	fixture = run_loc_floor_bottom_left
	fixture.ChangeTurf(original_type, original_baseturfs)

	TEST_ASSERT_EQUAL(revision_after_finish, revision_before_finish + 1, "One successful legal finish replacement must dirty exactly once.")
	TEST_ASSERT_EQUAL(revision_after_noop_refresh, revision_before_noop_refresh, "No-op direction and color refreshes must not count as persistent edits.")
	TEST_ASSERT_EQUAL(revision_after_rejected_change, revision_after_noop_refresh, "A rejected perimeter change must not dirty autosave state.")
	TEST_ASSERT_EQUAL(revision_after_trusted_restore, revision_after_noop_refresh, "A trusted restore/repair turf change must not dirty autosave state.")

/datum/unit_test/apartment_autosave_environment_boundary
	parent_type = /datum/unit_test/apartment_autosave

/datum/unit_test/apartment_autosave_environment_boundary/Run()
	var/datum/apartment_save_state/apartment_autosave_test/state = make_state("environment")
	var/datum/district_slot/slot = state.container_ref.resolve()
	var/area/misc/condo/test_area = new
	var/datum/apartment_environment/environment = new(slot, test_area)

	TEST_ASSERT(environment.set_breaker(FALSE), "A breaker transition must report a committed change.")
	TEST_ASSERT_EQUAL(state.revision, 1, "A serialized breaker transition must dirty exactly once.")
	TEST_ASSERT(!environment.set_breaker(FALSE), "Repeating the breaker state must be a no-op.")
	TEST_ASSERT_EQUAL(state.revision, 1, "A breaker no-op must not dirty.")

	TEST_ASSERT(environment.set_gas_preset("nitrogen"), "A valid pending gas choice must update the panel state.")
	TEST_ASSERT(environment.set_temperature(T20C + APARTMENT_CLIMATE_TEMP_STEP), "A valid pending temperature must update the panel state.")
	TEST_ASSERT_EQUAL(state.revision, 1, "Pending, uncommitted climate controls must not dirty serialized state.")
	TEST_ASSERT(environment.begin_climate_cycle(), "Committing pending climate controls must succeed.")
	TEST_ASSERT_EQUAL(state.revision, 2, "Gas and temperature must dirty once at their shared commit boundary.")
	TEST_ASSERT(!environment.begin_climate_cycle(), "Committing unchanged climate controls must be a no-op.")
	TEST_ASSERT_EQUAL(state.revision, 2, "A climate no-op must not dirty.")

	test_area.lightswitch = FALSE
	TEST_ASSERT(environment.set_lights_master(TRUE), "The transient master light switch may still change live state.")
	TEST_ASSERT_EQUAL(state.revision, 2, "The unsaved master light switch must not dirty apartment content.")

	var/obj/machinery/light/small/fixture = track_atom(new /obj/machinery/light/small(run_loc_floor_bottom_left))
	environment.light_refs = list("fixture" = WEAKREF(fixture))
	TEST_ASSERT(environment.update_fixture("fixture", list("on" = FALSE)), "A saved fixture override must commit.")
	TEST_ASSERT_EQUAL(state.revision, 3, "A serialized fixture change must dirty exactly once.")
	TEST_ASSERT(!environment.update_fixture("fixture", list("on" = FALSE)), "Repeating the same canonical fixture state must be a no-op.")
	TEST_ASSERT_EQUAL(state.revision, 3, "A fixture no-op must not dirty.")

	qdel(environment)
	qdel(test_area)

/// Records the physical phases while retaining the production transaction's real resolution, guard, checkpoint,
/// and cleanup tail. These methods are the same phase methods the live transaction executes.
/datum/apartment_unload_transaction/apartment_lifecycle_test
	var/list/observed_phases = list()
	var/observed_ejection_result
	var/observed_checkpoint_result
	var/observed_escrow_install_result
	var/ejection_parent_call_count = 0
	var/checkpoint_parent_call_count = 0
	var/escrow_install_parent_call_count = 0
	var/observed_area_reservation_matches
	var/observed_area_owning_slot_matches
	var/turf/observed_exterior_turf
	var/fail_physical_preflight = FALSE
	var/fail_physical_apply = FALSE
	var/fail_runtime_detach = FALSE
	var/fail_metadata_commit = FALSE

/datum/apartment_unload_transaction/apartment_lifecycle_test/checkpoint_apartment(list/retained_snapshot_out)
	observed_phases += "checkpoint"
	checkpoint_parent_call_count++
	. = ..(retained_snapshot_out)
	observed_checkpoint_result = .

/datum/apartment_unload_transaction/apartment_lifecycle_test/eject_denied_contents_before_checkpoint()
	ejection_parent_call_count++
	var/datum/container = guard_container_ref?.resolve()
	var/turf/bottom_left = subsystem?.get_apartment_bottom_left(container)
	var/area/misc/condo/current_area = bottom_left ? get_area(bottom_left) : null
	observed_area_reservation_matches = istype(current_area) && current_area.reservation == container
	observed_area_owning_slot_matches = istype(current_area) && current_area.owning_slot == container
	observed_exterior_turf = subsystem?.resolve_apartment_exterior_turf(container)
	. = ..()
	observed_ejection_result = .

/datum/apartment_unload_transaction/apartment_lifecycle_test/install_content_escrow(datum/apartment_snapshot/snapshot, require_authenticated)
	escrow_install_parent_call_count++
	. = ..(snapshot, require_authenticated)
	observed_escrow_install_result = .

/datum/apartment_unload_transaction/apartment_lifecycle_test/preflight_physical_unload()
	observed_phases += "physical preflight"
	if(fail_physical_preflight)
		return FALSE
	var/datum/apartment_content_escrow/escrow = resolve_registered_content_escrow()
	if(!prepared || finalized || !unload_mode_configured || physical_plan \
		|| !escrow || content_escrow != escrow \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_BOUND))
		return FALSE
	var/datum/apartment_physical_unload_plan/candidate_plan = new
	candidate_plan.container_ref = escrow.container_ref
	candidate_plan.mode = "unit_test"
	candidate_plan.footprint_turfs = subsystem.get_apartment_turfs(escrow.container_ref?.resolve()).Copy()
	physical_plan = candidate_plan
	if(!escrow.bind_physical_plan(src, candidate_plan) \
		|| !escrow.transition_phase(APARTMENT_ESCROW_PHASE_BOUND, APARTMENT_ESCROW_PHASE_PREFLIGHTED) \
		|| !escrow.verify_integrity(APARTMENT_ESCROW_PHASE_PREFLIGHTED))
		if(physical_plan == candidate_plan)
			physical_plan = null
		qdel(candidate_plan)
		return FALSE
	return TRUE

/datum/apartment_unload_transaction/apartment_lifecycle_test/evacuate_living_occupants()
	observed_phases += "evacuation"
	// Keep the real evacuation-and-seal boundary: the next escrow phase requires its exact sealed capability.
	return ..()

/datum/apartment_unload_transaction/apartment_lifecycle_test/apply_physical_unload()
	observed_phases += "physical apply"
	return !fail_physical_apply

/datum/apartment_unload_transaction/apartment_lifecycle_test/detach_runtime_tracking()
	observed_phases += "runtime detach"
	return !fail_runtime_detach

/datum/apartment_unload_transaction/apartment_lifecycle_test/commit_unloaded_metadata()
	observed_phases += "metadata commit"
	return !fail_metadata_commit

/// Invokes one adversarial callback immediately after a physical plan has been bound. The ordinary finalize tail
/// then proves every subsequent phase revalidates the frozen transaction/plan capability.
/datum/apartment_unload_transaction/apartment_handoff_mutation_test
	parent_type = /datum/apartment_unload_transaction/apartment_lifecycle_test
	var/datum/callback/after_preflight_callback

/datum/apartment_unload_transaction/apartment_handoff_mutation_test/preflight_physical_unload()
	. = ..()
	if(. && after_preflight_callback)
		after_preflight_callback.Invoke(src)

/datum/apartment_unload_transaction/apartment_handoff_mutation_test/Destroy()
	after_preflight_callback = null
	return ..()

/// Observes the exact ordering boundary: denied floor content must already be outside before checkpoint capture,
/// while an equally denied object owned by a mob inventory must remain with that mob.
/datum/apartment_unload_transaction/apartment_precheckpoint_ejection_test
	parent_type = /datum/apartment_unload_transaction/apartment_lifecycle_test
	var/obj/denied_floor_object
	var/obj/denied_inventory_object
	var/mob/living/inventory_owner
	var/turf/apartment_turf
	var/saw_floor_object_ejected = FALSE
	var/saw_inventory_untouched = FALSE

/datum/apartment_unload_transaction/apartment_precheckpoint_ejection_test/checkpoint_apartment(list/retained_snapshot_out)
	saw_floor_object_ejected = denied_floor_object?.loc != apartment_turf
	saw_inventory_untouched = denied_inventory_object?.loc == inventory_owner
	return ..(retained_snapshot_out)

/mob/living/carbon/human/consistent/apartment_evacuation_blocked
	var/block_apartment_evacuation = TRUE

/mob/living/carbon/human/consistent/apartment_evacuation_blocked/forceMove(atom/destination)
	if(block_apartment_evacuation)
		return FALSE
	return ..()

/mob/living/carbon/human/consistent/apartment_evacuation_deleted/forceMove(atom/destination)
	qdel(src)
	return TRUE

/mob/living/carbon/human/consistent/apartment_evacuation_parent_mover/forceMove(atom/destination)
	var/atom/movable/parent_container = loc
	if(!ismovable(parent_container))
		return FALSE
	return parent_container.forceMove(destination)

/// Models an implementation-owned movement callback that bypasses both ordinary and unconditional movement signals.
/// The evacuation transaction must still notice that a captured persistent ancestor escaped and restore or
/// reconstruct the authenticated graph before returning failure.
/mob/living/carbon/human/consistent/apartment_evacuation_parent_direct_loc/forceMove(atom/destination)
	var/atom/movable/parent_container = loc
	if(!ismovable(parent_container))
		return FALSE
	parent_container.loc = destination
	return TRUE

/// Counts the two barrier validation strengths at the real district physical-commit boundary. The optional raw-loc
/// injection models an unsupported reentrant write without teaching production code a test-only callback.
/datum/apartment_living_arrival_barrier/apartment_physical_unload_test
	var/full_integrity_check_count = 0
	var/continuation_integrity_check_count = 0
	var/inject_living_at_continuation_check
	var/mob/living/injected_living
	var/turf/injection_turf

/datum/apartment_living_arrival_barrier/apartment_physical_unload_test/is_intact(
	list/turf/expected_footprint,
	require_sealed = FALSE,
	scan_for_living = require_sealed,
)
	full_integrity_check_count++
	return ..()

/datum/apartment_living_arrival_barrier/apartment_physical_unload_test/is_continuation_intact(require_sealed = FALSE)
	continuation_integrity_check_count++
	if(continuation_integrity_check_count == inject_living_at_continuation_check && injected_living && injection_turf)
		injected_living.loc = injection_turf
	return ..()

/// A one-coordinate template used to exercise the real protected template handoff without reading a DMM.
/datum/map_template/condo/apartment_lifecycle_test
	width = 1
	height = 1
	var/create_out_of_bounds_shell = FALSE
	var/fail_after_create = FALSE
	var/list/test_created_atoms = list()
	var/datum/callback/during_load_callback

/datum/map_template/condo/apartment_lifecycle_test/load(turf/target, centered = FALSE)
	if(!target)
		return null
	if(during_load_callback)
		sleep(1)
		during_load_callback.Invoke()
	target.empty(
		/turf/open/floor/plating,
		list(/turf/open/floor/plating),
		flags = extra_changeturf_flags,
	)
	var/obj/structure/window/reinforced/inside_shell = new(target)
	test_created_atoms = list(inside_shell)
	if(create_out_of_bounds_shell)
		var/turf/outside = get_step(target, EAST)
		if(outside)
			test_created_atoms += new /obj/structure/window/reinforced(outside)
	if(returns_created_atoms)
		created_atoms = test_created_atoms.Copy()
	if(fail_after_create)
		return null
	return list(target.x, target.y, target.z, target.x, target.y, target.z)

/datum/map_template/condo/apartment_lifecycle_test/Destroy()
	QDEL_LIST(test_created_atoms)
	during_load_callback = null
	return ..()

/datum/component/apartment_lifecycle_second_qdel_block
	dupe_mode = COMPONENT_DUPE_UNIQUE

/datum/component/apartment_lifecycle_second_qdel_block/RegisterWithParent()
	RegisterSignal(parent, COMSIG_PREQDELETED, PROC_REF(block_delete))

/datum/component/apartment_lifecycle_second_qdel_block/UnregisterFromParent()
	UnregisterSignal(parent, COMSIG_PREQDELETED)

/datum/component/apartment_lifecycle_second_qdel_block/proc/block_delete(datum/source, force)
	SIGNAL_HANDLER
	return TRUE

/datum/unit_test/apartment_lifecycle
	abstract_type = /datum/unit_test/apartment_lifecycle
	parent_type = /datum/unit_test/apartment_autosave
	var/list/tracked_reservations
	var/list/tracked_legacy_cap_signal_turfs
	var/list/tracked_minded_humans
	var/datum/apartment_content_store/original_content_store
	var/datum/apartment_content_store/unit_test/apartment_unload/unload_test_store
	var/list/tracked_unload_databases
	var/list/tracked_unload_paths
	var/list/tracked_test_block_instances
	var/list/tracked_test_districts
	var/list/tracked_district_definitions
	var/list/tracked_escrow_templates
	var/list/tracked_unload_transactions
	var/list/tracked_terminal_attackers
	/// Exact actors/roots and temporary reservation claims used by the nested cleanup witness. These are captured while
	/// the assertions still require them to remain alive, then disposed by the owner before reservation teardown.
	var/list/tracked_task8_cleanup_atoms
	var/list/tracked_task8_cleanup_atom_records
	var/list/tracked_task8_cleanup_reservations
	var/list/tracked_task8_cleanup_reservation_records
	var/list/tracked_task8_cleanup_failures
	var/task8_cleanup_operation_id
	var/task8_cleanup_identity
	// Custom subsystem/witness owners are registered before any assertion can return from Run().
	var/list/tracked_test_subsystems
	var/list/tracked_cleanup_witnesses
	var/list/tracked_cleanup_datums
	/// Exact prior live-registry entries displaced by a fixture. Restoration is presence-aware and occurs only while
	/// the fixture still owns the installed value, so teardown cannot erase or overwrite unrelated state.
	var/list/tracked_authority_registry_entries
	var/list/tracked_owner_registry_entries
	var/list/tracked_block_registry_entries
	var/list/tracked_district_registry_entries
	var/list/tracked_district_definition_registry_entries
	var/next_lifecycle_owner_id = 0

/datum/unit_test/apartment_lifecycle/New()
	tracked_reservations = list()
	tracked_legacy_cap_signal_turfs = list()
	tracked_minded_humans = list()
	tracked_unload_databases = list()
	tracked_unload_paths = list()
	tracked_test_block_instances = list()
	tracked_test_districts = list()
	tracked_district_definitions = list()
	tracked_escrow_templates = list()
	tracked_unload_transactions = list()
	tracked_terminal_attackers = list()
	tracked_task8_cleanup_atoms = list()
	tracked_task8_cleanup_atom_records = list()
	tracked_task8_cleanup_reservations = list()
	tracked_task8_cleanup_reservation_records = list()
	tracked_task8_cleanup_failures = list()
	tracked_test_subsystems = list()
	tracked_cleanup_witnesses = list()
	tracked_cleanup_datums = list()
	tracked_authority_registry_entries = list()
	tracked_owner_registry_entries = list()
	tracked_block_registry_entries = list()
	tracked_district_registry_entries = list()
	tracked_district_definition_registry_entries = list()
	return ..()

/datum/unit_test/apartment_lifecycle/proc/track_current_registry_entry(list/tracker, list/registry, key)
	if(!islist(tracker[key]))
		tracker[key] = list(
			"was_present" = (key in registry),
			"old_value" = registry[key],
		)
	var/list/entry = tracker[key]
	entry["installed_present"] = (key in registry)
	entry["installed_value"] = registry[key]
	return entry

/datum/unit_test/apartment_lifecycle/proc/install_tracked_registry_entry(list/tracker, list/registry, key, value)
	track_current_registry_entry(tracker, registry, key)
	registry[key] = value
	track_current_registry_entry(tracker, registry, key)

/datum/unit_test/apartment_lifecycle/proc/restore_tracked_registry_entries(list/tracker, list/registry)
	for(var/key in tracker)
		var/list/entry = tracker[key]
		var/currently_present = (key in registry)
		if(currently_present != entry["installed_present"] \
			|| (currently_present && registry[key] != entry["installed_value"]))
			continue
		if(entry["was_present"])
			registry[key] = entry["old_value"]
		else
			registry -= key

/datum/unit_test/apartment_lifecycle/proc/track_task8_cleanup_atom(atom/movable/target, role)
	if(!target)
		return null
	tracked_task8_cleanup_atoms |= target
	tracked_task8_cleanup_atom_records += list(list(
		"identity" = REF(target),
		"role" = role,
		"type" = target.type,
	))
	return target

/datum/unit_test/apartment_lifecycle/proc/track_task8_cleanup_reservation(datum/turf_reservation/reservation, role)
	if(!reservation)
		return null
	tracked_task8_cleanup_reservations |= reservation
	tracked_task8_cleanup_reservation_records += list(list(
		"identity" = apartment_task8_reservation_identity(reservation),
		"role" = role,
		"type" = reservation.type,
		"footprint_hash" = apartment_task8_footprint_hash(reservation.reserved_turfs + reservation.cordon_turfs),
	))
	return reservation

/datum/unit_test/apartment_lifecycle/proc/track_task8_new_reservations(list/before, role)
	for(var/datum/turf_reservation/reservation as anything in tracked_reservations)
		if(reservation && !(reservation in before))
			track_task8_cleanup_reservation(reservation, role)

/datum/unit_test/apartment_lifecycle/proc/begin_task8_cleanup_witness(identity, expected_fault = null)
	task8_cleanup_operation_id = apartment_task8_next_operation_id("fixture")
	task8_cleanup_identity = identity
	apartment_task8_emit_event(
		"unit_test",
		src.type,
		task8_cleanup_operation_id,
		"pool",
		identity,
		null,
		"begin",
		"fixture_started",
		expected_fault,
		"captured=true",
	)

/datum/unit_test/apartment_lifecycle/proc/task8_escrow_terminal_assertions(
	datum/apartment_unload_transaction/transaction,
	datum/apartment_content_escrow/escrow,
)
	if(!escrow || !QDELETED(escrow))
		return "escrow_deleted=false"
	var/unresolved_absent = !(escrow in SSapartments.unresolved_content_escrows)
	var/terminal_absent = !(escrow in SSapartments.terminal_cleanup_registered_escrows)
	var/active_absent = !transaction || SSapartments.active_content_escrows_by_transaction[transaction] != escrow
	var/transaction_links_clear = !transaction || (!transaction.content_escrow && !transaction.physical_plan)
	return "escrow_deleted=true,unresolved_absent=[unresolved_absent],terminal_absent=[terminal_absent],active_absent=[active_absent],transaction_links_clear=[transaction_links_clear]"

/datum/unit_test/apartment_lifecycle/proc/task8_reservation_terminal_absence(datum/turf_reservation/condo/reservation, list/frozen_union)
	if(!reservation || !QDELETED(reservation) || !SSmapping || !islist(SSmapping.turf_reservations) \
		|| (reservation in SSmapping.turf_reservations) || reservation.vars["server_release_clear_guard"] \
		|| reservation.quarantined || length(reservation.reserved_turfs) || length(reservation.cordon_turfs))
		return FALSE
	for(var/turf/original_turf as anything in frozen_union)
		if(!original_turf)
			return FALSE
		var/turf/current_turf = locate(original_turf.x, original_turf.y, original_turf.z)
		if(!current_turf || SSmapping.used_turfs[current_turf] \
			|| SSmapping.reservation_turfs_normalizing[current_turf] \
			|| SSmapping.quarantined_reservation_turfs[current_turf])
			return FALSE
	return TRUE

/datum/unit_test/apartment_lifecycle/proc/dispose_task8_cleanup_atoms()
	var/succeeded = TRUE
	// Living identities are the reason the reservation release was refused. Delete only these exact captured actors
	// before their roots, so the secure release path can retry with the original owner graph now empty.
	for(var/atom/movable/target as anything in tracked_task8_cleanup_atoms)
		if(!target || QDELETED(target) || !isliving(target))
			continue
		SSapartments.clear_return_location(target)
		if(ismob(target))
			var/mob/living/living_target = target
			living_target.key = null
		qdel(target)
		if(!QDELETED(target))
			succeeded = FALSE
		else
			tracked_atoms -= target
			tracked_task8_cleanup_atoms -= target
	// Roots are retired only after every captured living child has been removed. A failed qdel remains tracked for
	// diagnosis; it is never hidden by cutting the reservation or root list.
	for(var/atom/movable/target as anything in tracked_task8_cleanup_atoms)
		if(!target || QDELETED(target) || isliving(target))
			continue
		qdel(target)
		if(!QDELETED(target))
			succeeded = FALSE
		else
			tracked_atoms -= target
			tracked_task8_cleanup_atoms -= target
	return succeeded

/// Secure reservation Destroy() deliberately refuses to erase a live claim. Unit-test teardown must therefore use
/// the same explicit release-before-qdel path, while retaining a narrow last-resort normalizer so an intentional
/// fail-closed fixture cannot consume the shared reservation pool for every test that follows it.
/datum/unit_test/apartment_lifecycle/proc/dispose_tracked_reservation(datum/turf_reservation/condo/reservation)
	if(!reservation || QDELETED(reservation))
		return TRUE
	var/list/frozen_union = list()
	frozen_union += reservation.reserved_turfs
	frozen_union += reservation.cordon_turfs
	var/list/cap_signal_turfs = tracked_legacy_cap_signal_turfs?[reservation]
	if(length(cap_signal_turfs))
		SSapartments.unregister_condo_cap_signals(cap_signal_turfs)
		tracked_legacy_cap_signal_turfs -= reservation
	SSapartments.detach_apartment_layout(reservation)
	SSapartments.detach_apartment_shell_objects(reservation)
	// A failed guarded release owns its barrier until an exact retry is possible. The nested-living fixture deletes its
	// captured actors before reaching this owner-level method; only then may the old barrier/quarantine be retired and
	// the same release primitive retried. No mapping claim or quarantine entry is cleared by hand.
	var/datum/apartment_living_arrival_barrier/retained_barrier = reservation.vars["server_release_clear_guard"]
	if(retained_barrier)
		retained_barrier.release()
		retained_barrier.recovery_only_delete_target = null
		qdel(retained_barrier)
		if(!QDELETED(retained_barrier))
			return FALSE
		reservation.vars["server_release_clear_guard"] = null
	reservation.quarantined = FALSE
	reservation.quarantine_reason = null
	if(!release_and_qdel_turf_reservation(reservation))
		return FALSE
	return task8_reservation_terminal_absence(reservation, frozen_union)

/datum/unit_test/apartment_lifecycle/Destroy()
	// TEST_ASSERT returns from Run(). A red escrow fixture therefore needs owner-level cleanup independent of its
	// local success tail or the subsystem's strong transaction registry would contaminate every following test.
	for(var/datum/apartment_unload_transaction/transaction as anything in tracked_unload_transactions)
		if(!transaction || QDELETED(transaction))
			continue
		var/datum/apartment_content_escrow/escrow = find_retained_content_escrow(transaction, transaction.owner_key)
		if(escrow && !escrow.resolved)
			if(!escrow.retained_as_unresolved)
				transaction.resolve_content_escrow_failure("unit_test_fail_safe_cleanup")
			if(escrow.retained_as_unresolved)
				if(!dispose_retained_content_escrow(transaction, escrow))
					tracked_task8_cleanup_failures += "escrow:[REF(escrow)]"
		transaction.release_guard(FALSE)
		qdel(transaction)
	for(var/datum/apartment_content_escrow/retained_escrow as anything in SSapartments.unresolved_content_escrows.Copy())
		var/datum/tracked_container = retained_escrow?.container_ref?.resolve()
		if(!retained_escrow || retained_escrow.resolved \
			|| (!(tracked_container in tracked_slots) && !(tracked_container in tracked_reservations)))
			continue
		if(!dispose_retained_content_escrow(retained_escrow.transaction_ref?.resolve(), retained_escrow))
			tracked_task8_cleanup_failures += "escrow:[REF(retained_escrow)]"
	tracked_unload_transactions = null
	QDEL_LIST(tracked_terminal_attackers)
	QDEL_LIST(tracked_cleanup_witnesses)
	if(original_content_store)
		SSapartments.content_store = original_content_store
	restore_tracked_registry_entries(tracked_authority_registry_entries, SSapartments.authority_registries)
	restore_tracked_registry_entries(tracked_owner_registry_entries, SSdistricts.slots_by_owner)
	restore_tracked_registry_entries(tracked_block_registry_entries, SSdistricts.block_instances)
	restore_tracked_registry_entries(tracked_district_registry_entries, SSdistricts.districts)
	restore_tracked_registry_entries(tracked_district_definition_registry_entries, SSdistricts.district_definitions)
	for(var/datum/json_database/apartment_authority/database as anything in tracked_unload_databases)
		if(istype(database, /datum/json_database/apartment_authority/apartment_anti_grief_test))
			var/datum/json_database/apartment_authority/apartment_anti_grief_test/test_database = database
			test_database.failure_mode = null
	QDEL_LIST(tracked_unload_databases)
	for(var/path in tracked_unload_paths)
		fdel(path)
		fdel("[path].savebac")
		fdel("[path].new")
	QDEL_NULL(unload_test_store)
	for(var/datum/district_block_instance/block_instance as anything in tracked_test_block_instances)
		if(SSdistricts.block_instances[block_instance.block_instance_id] == block_instance)
			SSdistricts.block_instances -= block_instance.block_instance_id
	for(var/datum/district/district as anything in tracked_test_districts)
		if(SSdistricts.districts[district.district_id] == district)
			SSdistricts.districts -= district.district_id
	for(var/datum/district_slot/slot as anything in tracked_slots)
		SSapartments.unregister_slot_cap_signals(slot)
		SSapartments.detach_apartment_layout(slot)
	QDEL_LIST(tracked_test_block_instances)
	QDEL_LIST(tracked_test_districts)
	QDEL_LIST(tracked_district_definitions)
	QDEL_LIST(tracked_escrow_templates)
	QDEL_LIST(tracked_test_subsystems)
	QDEL_LIST(tracked_cleanup_datums)
	for(var/mob/living/carbon/human/consistent/human as anything in tracked_minded_humans)
		SSapartments.clear_return_location(human)
		human.key = null
		QDEL_NULL(human.mind)
	tracked_minded_humans = null
	for(var/mob/living/tracked_mob as anything in tracked_atoms)
		SSapartments.clear_return_location(tracked_mob)
	var/task8_atoms_clean = dispose_task8_cleanup_atoms()
	if(!task8_atoms_clean)
		tracked_task8_cleanup_failures += "captured-atom-cleanup"
	for(var/datum/turf_reservation/condo/reservation as anything in tracked_reservations)
		var/datum/apartment_save_state/state = reservation.apartment_save_state
		if(state)
			tracked_states -= state
			reservation.apartment_save_state = null
		var/key = state?.owner_key
		if(key && SSapartments.active_owned_apartments[key] == reservation)
			SSapartments.active_owned_apartments -= key
		if(!dispose_tracked_reservation(reservation))
			tracked_task8_cleanup_failures += "reservation:[apartment_task8_reservation_identity(reservation)]"
		else
			tracked_task8_cleanup_reservations -= reservation
	var/task8_parent_result = ..()
	if(task8_cleanup_operation_id)
		var/task8_failure_text = length(tracked_task8_cleanup_failures) \
			? tracked_task8_cleanup_failures.Join(",") \
			: "none"
		var/task8_terminal_atoms = 0
		for(var/list/atom_record as anything in tracked_task8_cleanup_atom_records)
			if(atom_record["identity"])
				task8_terminal_atoms++
		var/task8_terminal_reservations = 0
		for(var/list/reservation_record as anything in tracked_task8_cleanup_reservation_records)
			if(reservation_record["identity"])
				task8_terminal_reservations++
		var/task8_cleanup_succeeded = !length(tracked_task8_cleanup_failures) \
			&& !length(tracked_task8_cleanup_atoms) \
			&& !length(tracked_task8_cleanup_reservations)
		apartment_task8_emit_event(
			"unit_test",
			src.type,
			task8_cleanup_operation_id,
			"pool",
			task8_cleanup_identity,
			null,
			task8_cleanup_succeeded ? "resolved" : "retained",
			task8_cleanup_succeeded ? "fixture_cleanup_complete" : task8_failure_text,
			null,
			"atoms=[task8_terminal_atoms],reservations=[task8_terminal_reservations],failures=[task8_failure_text]",
		)
		apartment_task8_emit_event(
			"unit_test",
			src.type,
			task8_cleanup_operation_id,
			"pool",
			task8_cleanup_identity,
			null,
			"terminal",
			task8_cleanup_succeeded ? "fixture_terminal_absence" : "fixture_terminal_failure",
			null,
			"atoms_absent=[task8_cleanup_succeeded],reservations_absent=[task8_cleanup_succeeded],failures=[task8_failure_text]",
		)
	tracked_reservations = null
	tracked_legacy_cap_signal_turfs = null
	return task8_parent_result

/datum/unit_test/apartment_lifecycle/proc/make_lifecycle_state(container, suffix, fingerprint = "baseline", state_type = /datum/apartment_save_state/apartment_autosave_test)
	// Keep the identity-distinguishing serial at the front: BYOND keys are bounded, while test type paths are long.
	var/owner_ckey = ckey("lifecycle_[++next_lifecycle_owner_id]_[copytext(suffix, 1, 13)]")
	var/owner_slot_index = 7
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		slot.owner_ckey = owner_ckey
		slot.owner_slot_index = owner_slot_index
		slot.is_loaded = TRUE
		tracked_slots |= slot
	else
		var/datum/turf_reservation/condo/reservation = container
		tracked_reservations |= reservation
	var/key = SSapartments.owner_key(owner_ckey, owner_slot_index)
	var/datum/apartment_save_state/state = new state_type(container, key, owner_ckey, owner_slot_index, ++SSapartments.next_apartment_save_generation)
	state.last_fingerprint = fingerprint
	state.observed_fingerprint = fingerprint
	SSapartments.set_apartment_save_state(container, state)
	SSapartments.active_owned_apartments[key] = container
	tracked_states |= state
	return state

/datum/unit_test/apartment_lifecycle/proc/install_unload_test_store()
	if(unload_test_store)
		return
	original_content_store = SSapartments.content_store
	unload_test_store = new("data/unit_tests/apartment_anti_grief/unload_transaction")
	SSapartments.content_store = unload_test_store

/datum/unit_test/apartment_lifecycle/proc/track_test_subsystem(datum/test_subsystem)
	if(test_subsystem)
		tracked_test_subsystems |= test_subsystem
	return test_subsystem

/datum/unit_test/apartment_lifecycle/proc/track_cleanup_witness(datum/witness)
	if(witness)
		tracked_cleanup_witnesses |= witness
	return witness

/datum/unit_test/apartment_lifecycle/proc/track_cleanup_datum(datum/owner)
	if(owner)
		tracked_cleanup_datums |= owner
	return owner

/datum/unit_test/apartment_lifecycle/proc/safe_evacuation_destination_is_valid(datum/container, turf/candidate)
	if(!container || !candidate)
		return FALSE
	var/list/danger_lookup = list()
	var/list/footprint = SSapartments.get_apartment_turfs(container)
	if(!islist(footprint) || !length(footprint))
		return FALSE
	for(var/turf/doomed_turf as anything in footprint)
		if(!doomed_turf)
			return FALSE
		danger_lookup[doomed_turf] = TRUE
	return is_verified_reservation_evacuation_destination(candidate, danger_lookup)

/datum/unit_test/apartment_lifecycle/proc/seed_unload_io_state(datum/container, suffix, save_state_type = /datum/apartment_save_state/apartment_unload_io_test, district_slot_index = 1)
	var/datum/apartment_save_state/state = make_lifecycle_state(container, suffix, "baseline", save_state_type)
	if(istype(state, /datum/apartment_save_state/apartment_unload_io_test))
		var/datum/apartment_save_state/apartment_unload_io_test/io_state = state
		var/list/baseline_record = io_state.current_fake_record()
		var/baseline_fingerprint = rustg_hash_string(RUSTG_HASH_SHA256, json_encode(baseline_record, JSON_PRETTY_PRINT))
		state.last_fingerprint = baseline_fingerprint
		state.observed_fingerprint = baseline_fingerprint
	var/datum/district_slot/district_slot = istype(container, /datum/district_slot) ? container : null
	if(district_slot)
		var/datum/district/test_district = new
		var/datum/district_block_instance/block_instance = new
		test_district.district_id = "unit_test_[ckey(suffix)]"
		block_instance.district_id = test_district.district_id
		block_instance.block_instance_id = "block_[ckey(suffix)]"
		block_instance.slots["[district_slot_index]"] = district_slot
		test_district.block_instance_ids = list(block_instance.block_instance_id)
		district_slot.block_instance = block_instance
		district_slot.slot_index = district_slot_index
		tracked_test_block_instances |= block_instance
		tracked_test_districts |= test_district
		install_tracked_registry_entry(tracked_district_registry_entries, SSdistricts.districts, test_district.district_id, test_district)
		install_tracked_registry_entry(tracked_block_registry_entries, SSdistricts.block_instances, block_instance.block_instance_id, block_instance)
		install_tracked_registry_entry(tracked_owner_registry_entries, SSdistricts.slots_by_owner, state.owner_key, district_slot)
	var/authority_path = unload_test_store.authority_path(state.owner_ckey, state.owner_slot_index)
	var/content_path = unload_test_store.content_path(state.owner_ckey, state.owner_slot_index)
	tracked_unload_paths |= authority_path
	tracked_unload_paths |= content_path
	fdel(authority_path)
	fdel("[authority_path].savebac")
	fdel(content_path)
	fdel("[content_path].savebac")
	fdel("[content_path].new")
	var/datum/apartment_json_test_probe/probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/database = new(authority_path, 1024 * 1024, probe)
	tracked_unload_databases |= database
	install_tracked_registry_entry(tracked_authority_registry_entries, SSapartments.authority_registries, state.owner_key, database)
	var/list/trusted_authority = list(
		"authority_schema_version" = APARTMENT_AUTHORITY_SCHEMA_VERSION,
		"owner_ckey" = state.owner_ckey,
		"owner_slot_index" = state.owner_slot_index,
		"owner_display_name" = "Unload Test",
		"template_key" = "trusted-template",
		"base_price" = 500,
		"purchase_price_paid" = 500,
		"acquired_at" = "2026-08-30 00:00:00",
		"acquired_round_id" = "unit-test",
		"has_saved_contents" = FALSE,
	)
	if(district_slot)
		trusted_authority["district_id"] = district_slot.block_instance.district_id
		trusted_authority["block_instance_id"] = district_slot.block_instance.block_instance_id
		trusted_authority["district_slot_index"] = district_slot.slot_index
	var/datum/apartment_content_store_result/initial = unload_test_store.commit(state.owner_ckey, state.owner_slot_index, database, trusted_authority, list("objects" = list(), "turfs" = list(), APARTMENT_RECORD_ENVIRONMENT = list()))
	TEST_ASSERT(initial.success, "The [suffix] unload I/O fixture must establish an authenticated prior generation.")
	unload_test_store.content_main_path = content_path
	unload_test_store.content_main_write_attempts = 0
	database.main_write_attempts = 0
	var/list/current_authority = database.get()
	TEST_ASSERT(SSapartments.bind_apartment_save_state_authority(state, database, database.get_load_status(), current_authority), "The [suffix] fixture must bind its loaded save state to the exact committed authority publication.")
	return list("state" = state, "database" = database, "authority" = current_authority.Copy())

/// Produces the smallest real apartment geometry accepted by the authenticated escrow verifier. Legacy lifecycle
/// tests previously used bare datums because their transaction seam never retained a live snapshot; the escrow
/// boundary now intentionally requires exact bounds and a captured immutable-shell layout.
/datum/unit_test/apartment_lifecycle/proc/make_bounded_unload_container(container_type)
	if(container_type == /datum/turf_reservation/condo)
		var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
		if(!reservation)
			return null
		tracked_reservations |= reservation
		condo_force_areas(reservation)
		for(var/turf/current as anything in reservation.reserved_turfs)
			current.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
		if(!SSapartments.capture_apartment_layout(reservation))
			return null
		return reservation
	if(container_type == /datum/district_slot)
		var/turf/apartment_turf = allocate_safe_evacuation_turf()
		if(!apartment_turf)
			return null
		var/datum/district_slot/slot = new
		var/datum/map_template/condo/template = new
		template.width = 1
		template.height = 1
		tracked_escrow_templates |= template
		slot.bottom_left = apartment_turf
		slot.loaded_template = template
		slot.footprint_turfs = list(apartment_turf)
		tracked_slots |= slot
		if(!SSapartments.capture_apartment_layout(slot))
			return null
		return slot
	return null

/// Allocates one real, governed one-tile district apartment backed by a production save state and authenticated
/// unit-test store. Callers add their object graph, then prepare_live_escrow_transaction() crosses the real
/// checkpoint-to-escrow boundary.

/datum/unit_test/apartment_lifecycle/proc/make_live_escrow_slot(suffix, container_type = /datum/district_slot)
	install_unload_test_store()
	var/datum/container
	var/datum/map_template/condo/template = new
	template.width = 1
	template.height = 1
	tracked_escrow_templates |= template
	if(container_type == /datum/turf_reservation/condo)
		var/datum/turf_reservation/condo/legacy_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
		if(!legacy_reservation)
			return null
		tracked_reservations |= legacy_reservation
		legacy_reservation.condo_template = template
		condo_force_areas(legacy_reservation)
		for(var/turf/current as anything in legacy_reservation.reserved_turfs)
			current.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
		if(!SSapartments.capture_apartment_layout(legacy_reservation))
			return null
		container = legacy_reservation
	else
		var/turf/apartment_turf = allocate_safe_evacuation_turf()
		if(!apartment_turf)
			return null
		apartment_turf = apartment_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
		var/datum/district_slot/slot = new
		slot.bottom_left = apartment_turf
		slot.loaded_template = template
		slot.footprint_turfs = list(apartment_turf)
		tracked_slots |= slot
		container = slot
	var/list/io_fixture = seed_unload_io_state(container, suffix, /datum/apartment_save_state)
	var/datum/apartment_save_state/state = io_fixture?["state"]
	if(!state || !SSapartments.capture_apartment_layout(container))
		return null
	if(istype(container, /datum/turf_reservation/condo))
		var/area/misc/condo/unit_area = get_area(SSapartments.get_apartment_bottom_left(container))
		if(!istype(unit_area))
			return null
		unit_area.reservation = container
		unit_area.owner_ckey = state.owner_ckey
		unit_area.owner_slot_index = state.owner_slot_index
	return list(
		"slot" = container,
		"container" = container,
		"state" = state,
		"database" = io_fixture?["database"],
		"turf" = SSapartments.get_apartment_turfs(container)?[1],
		"template" = template,
	)

/datum/unit_test/apartment_lifecycle/proc/assert_live_legacy_fixture(list/fixture, label)
	var/datum/turf_reservation/condo/reservation = fixture?["container"]
	if(!istype(reservation))
		return TRUE
	var/datum/apartment_save_state/state = fixture?["state"]
	var/datum/map_template/condo/template = fixture?["template"]
	var/turf/bottom_left = SSapartments.get_apartment_bottom_left(reservation)
	var/turf/expected_top_right = bottom_left && template \
		? locate(bottom_left.x + template.width - 1, bottom_left.y + template.height - 1, bottom_left.z) \
		: null
	var/turf/top_right = reservation.top_right_turfs?[1]
	var/list/reserved_turfs = SSapartments.get_apartment_turfs(reservation)
	var/area/misc/condo/unit_area = bottom_left ? get_area(bottom_left) : null
	var/linkage_valid = istype(unit_area) && unit_area.reservation == reservation \
		&& unit_area.owner_ckey == state?.owner_ckey \
		&& unit_area.owner_slot_index == state?.owner_slot_index \
		&& isnull(unit_area.owning_slot)
	var/bounds_valid = template && bottom_left && top_right && expected_top_right == top_right \
		&& reservation.width == template.width \
		&& reservation.height == template.height \
		&& length(reservation.bottom_left_turfs) == reservation.z_size \
		&& length(reservation.top_right_turfs) == reservation.z_size \
		&& length(reserved_turfs) == reservation.width * reservation.height * reservation.z_size \
		&& reservation.bottom_left_turfs[1] == fixture?["turf"]
	var/fallback_ejection_valid = istype(unit_area) && unit_area.eject_blacklisted_items(null) == TRUE
	TEST_ASSERT_EQUAL(reservation.condo_template, template, "[label] must bind the exact generated template to its legacy reservation.")
	TEST_ASSERT(linkage_valid, "[label] must bind the legacy condo area to its reservation and authenticated owner without an owning-slot alias.")
	TEST_ASSERT(bounds_valid, "[label] must preserve the exact legacy reservation/template bounds and bottom-left identity.")
	TEST_ASSERT(fallback_ejection_valid, "[label] empty-content ejection must pass through the linked legacy area's null-destination fallback.")
	return reservation.condo_template == template && linkage_valid && bounds_valid && fallback_ejection_valid

/datum/unit_test/apartment_lifecycle/proc/prepare_live_escrow_transaction(
	list/fixture,
	reason,
	transaction_type = /datum/apartment_unload_transaction,
)
	var/datum/container = fixture?["container"] || fixture?["slot"]
	var/datum/apartment_save_state/state = fixture?["state"]
	if(!container || !state)
		return null
	if(istype(container, /datum/district_slot))
		SSapartments.register_slot_cap_signals(container)
	else if(istype(container, /datum/turf_reservation/condo))
		var/datum/turf_reservation/condo/reservation = container
		var/list/cap_signal_turfs = reservation.reserved_turfs.Copy()
		SSapartments.unregister_condo_cap_signals(cap_signal_turfs)
		SSapartments.register_condo_cap_signals(cap_signal_turfs)
		tracked_legacy_cap_signal_turfs[reservation] = cap_signal_turfs
	SSapartments.attach_apartment_container_trackers(container, state)
	var/datum/apartment_unload_transaction/transaction = new transaction_type(
		SSapartments,
		state.owner_ckey,
		state.owner_slot_index,
		reason,
		container,
		state.load_generation,
	)
	tracked_unload_transactions |= transaction
	if(!transaction.prepare())
		fixture["last_prepare_failure"] = transaction.failure_reason
		qdel(transaction)
		return null
	return transaction

/// Advances an already checkpointed fixture to the last callback-free boundary before terminal qdel. Returning
/// the exact failed phase keeps adversarial tests compact without hiding which production transition rejected.
/datum/unit_test/apartment_lifecycle/proc/advance_live_escrow_to_terminal_cleanup(
	datum/apartment_unload_transaction/transaction,
)
	if(!transaction.configure_physical_mode(TRUE))
		return "configure physical mode"
	if(!transaction.preflight_physical_unload())
		return "physical preflight"
	if(!transaction.transition_to_evacuation())
		return "evacuation transition"
	if(!transaction.seal_living_arrival_barrier())
		return "arrival barrier seal"
	if(!transaction.eject_blacklisted_contents())
		return "denied-content ejection"
	if(!transaction.seize_content_escrow())
		return "exact graph seizure"
	if(!transaction.mark_physical_commit_started())
		return "physical commit publication"
	if(!transaction.transition_to_metadata())
		return "metadata transition"
	if(!transaction.prepare_content_escrow_success())
		return "terminal cleanup preparation"
	return null

/// Test-only terminal cleanup for a deliberately retained nonliving escrow fixture. Production leaves these
/// globally reachable for administrator recovery; unit tests must remove both strong registries after assertions.
/datum/unit_test/apartment_lifecycle/proc/find_retained_content_escrow(
	datum/apartment_unload_transaction/transaction,
	owner_key,
)
	var/datum/apartment_content_escrow/active_escrow = transaction ? SSapartments.resolve_active_apartment_content_escrow(transaction) : null
	if(active_escrow && !QDELETED(active_escrow))
		return active_escrow
	for(var/datum/apartment_content_escrow/candidate as anything in SSapartments.unresolved_content_escrows)
		if(!candidate || QDELETED(candidate) || candidate.resolved)
			continue
		if((transaction && candidate.transaction_ref?.resolve() == transaction) \
			|| (owner_key && candidate.owner_key == owner_key))
			return candidate
	return null

/datum/unit_test/apartment_lifecycle/proc/dispose_retained_content_escrow(
	datum/apartment_unload_transaction/transaction,
	datum/apartment_content_escrow/known_escrow,
)
	var/datum/apartment_content_escrow/escrow = known_escrow || find_retained_content_escrow(transaction, transaction?.owner_key)
	if(!escrow?.retained_as_unresolved)
		return FALSE
	var/active_registry_owned = transaction && SSapartments.active_content_escrows_by_transaction[transaction] == escrow
	var/registry_already_removed = FALSE
	var/originals_destroyed = escrow.originals_destroyed
	if(!originals_destroyed && length(escrow.terminal_cleanup_recovery_only_atoms))
		// Production deliberately retains post-Destroy husks forever. Unit-test teardown may remove the qdel fence
		// and hard-delete those exact identities without invoking their non-idempotent Destroy chains again.
		if(!SSapartments.unregister_terminal_cleanup_escrow(escrow))
			return FALSE
		registry_already_removed = TRUE
		var/list/recovery_only_atoms = escrow.terminal_cleanup_recovery_only_atoms.Copy()
		for(var/atom_index = length(escrow.terminal_cleanup_ephemeral_atoms); atom_index >= 1; atom_index--)
			var/atom/movable/ephemeral_atom = escrow.terminal_cleanup_ephemeral_atoms[atom_index]
			if(!ephemeral_atom || QDELETED(ephemeral_atom))
				continue
			if(ephemeral_atom in recovery_only_atoms)
				SSgarbage.HardDelete(ephemeral_atom)
			else
				qdel(ephemeral_atom)
		for(var/atom_index = length(escrow.retained_snapshot.live_atoms); atom_index >= 1; atom_index--)
			var/atom/movable/captured_atom = escrow.retained_snapshot.live_atoms[atom_index]
			if(!captured_atom || QDELETED(captured_atom))
				continue
			if(captured_atom in recovery_only_atoms)
				SSgarbage.HardDelete(captured_atom)
			else
				qdel(captured_atom)
		escrow.terminal_cleanup_recovery_only_atoms.Cut()
		originals_destroyed = escrow.destroy_empty_cells_and_holder()
		escrow.originals_destroyed = originals_destroyed
	else if(!originals_destroyed)
		originals_destroyed = escrow.destroy_exact_originals()
	if(!originals_destroyed \
		|| (!registry_already_removed && !SSapartments.unregister_terminal_cleanup_escrow(escrow)) \
		|| (active_registry_owned && !SSapartments.unregister_active_apartment_content_escrow(transaction, escrow)))
		return FALSE
	SSapartments.unresolved_content_escrows -= escrow
	escrow.phase = APARTMENT_ESCROW_PHASE_RESOLVED
	escrow.configured = FALSE
	escrow.resolved = TRUE
	escrow.retained_as_unresolved = FALSE
	if(transaction && !QDELETED(transaction))
		transaction.content_escrow = null
		transaction.physical_plan = null
	qdel(escrow)
	return TRUE

/datum/unit_test/apartment_lifecycle/proc/make_minded_human(key, slot_index, atom/location, set_mob_key = TRUE)
	var/mob/living/carbon/human/consistent/human = allocate(/mob/living/carbon/human/consistent, location)
	tracked_minded_humans |= human
	if(set_mob_key)
		human.key = key
	human.mind = new /datum/mind(key)
	human.mind.set_current(human)
	human.mind.original_character_slot_index = slot_index
	return human

/datum/unit_test/apartment_lifecycle/proc/allocate_safe_evacuation_turf()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	if(!reservation)
		return null
	tracked_reservations |= reservation
	var/list/prepared_turfs = list()
	for(var/turf/current as anything in reservation.reserved_turfs)
		var/turf/prepared = current.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
		var/datum/gas_mixture/air = prepared.return_air()
		air.moles.Cut()
		air.moles_archive.Cut()
		air.set_gas(/datum/gas/oxygen, MOLES_O2STANDARD)
		air.set_gas(/datum/gas/nitrogen, MOLES_N2STANDARD)
		air.set_temperature(T20C)
		prepared_turfs += prepared
	return prepared_turfs[1]

/datum/unit_test/apartment_owner_identity
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_owner_identity/Run()
	var/area/misc/condo/unit_area = new
	unit_area.owner_ckey = ckey("ApartmentIdentity")
	unit_area.owner_slot_index = 4
	var/mob/living/carbon/human/consistent/owner = make_minded_human("ApartmentIdentity", 4, run_loc_floor_bottom_left)
	var/mob/living/carbon/human/consistent/wrong_slot = make_minded_human("ApartmentIdentity", 5, run_loc_floor_bottom_left)
	var/mob/living/carbon/human/consistent/guest = make_minded_human("ApartmentGuest", 4, run_loc_floor_bottom_left)
	var/mob/living/carbon/human/consistent/mind_fallback = make_minded_human("ApartmentIdentity", 4, run_loc_floor_bottom_left, FALSE)

	TEST_ASSERT(is_apartment_owner(owner, unit_area), "The exact ckey and original character slot must authorize the owner.")
	TEST_ASSERT(!is_apartment_owner(wrong_slot, unit_area), "The same ckey on another character slot must not authorize apartment ownership.")
	TEST_ASSERT(!is_apartment_owner(guest, unit_area), "A different ckey must not authorize apartment ownership.")
	TEST_ASSERT(is_apartment_owner(mind_fallback, unit_area), "A disconnected body must fall back to its mind key while retaining the exact slot check.")
	TEST_ASSERT(is_apartment_owner_identity(owner, unit_area.owner_ckey, unit_area.owner_slot_index), "A container-owned gate must authorize from the same normalized ckey and exact slot without loading an area.")
	TEST_ASSERT(!is_apartment_owner_identity(wrong_slot, unit_area.owner_ckey, unit_area.owner_slot_index), "A container-owned gate must retain the exact slot check without depending on a loaded area.")
	var/datum/apartment_save_state/first_long_state = make_lifecycle_state(new /datum/district_slot, "long_common_prefix_first")
	var/datum/apartment_save_state/second_long_state = make_lifecycle_state(new /datum/district_slot, "long_common_prefix_second")
	TEST_ASSERT(first_long_state.owner_key != second_long_state.owner_key, "Long lifecycle fixture names must retain distinct bounded owner identities.")
	qdel(unit_area)

/datum/unit_test/apartment_owner_exit_checkpoint
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_owner_exit_checkpoint/Run()
	var/turf/apartment_turf = run_loc_floor_bottom_left
	var/turf/outside_turf = run_loc_floor_top_right
	var/area/original_area = apartment_turf.loc
	var/area/misc/condo/unit_area = new
	apartment_turf.change_area(original_area, unit_area)

	var/datum/district_slot/slot = new
	var/datum/apartment_save_state/apartment_autosave_test/state = make_lifecycle_state(slot, "owner_guest")
	slot.bottom_left = apartment_turf
	slot.footprint_turfs = list(apartment_turf)
	unit_area.owner_ckey = state.owner_ckey
	unit_area.owner_slot_index = state.owner_slot_index
	unit_area.owning_slot = slot
	state.fake_fingerprint = "owner_guest_dirty"
	SSapartments.mark_apartment_dirty(slot, "fixture", 0)
	var/mob/living/carbon/human/consistent/owner = make_minded_human(state.owner_ckey, state.owner_slot_index, apartment_turf)
	var/mob/living/carbon/human/consistent/guest = make_minded_human("ApartmentExitGuest", state.owner_slot_index, apartment_turf)
	owner.forceMove(outside_turf)
	TEST_ASSERT_EQUAL(state.capture_count, 1, "An owner leaving a guest behind must synchronously verify one checkpoint.")
	TEST_ASSERT_EQUAL(state.commit_count, 1, "A dirty owner departure with a guest remaining must write exactly once.")

	guest.forceMove(outside_turf)
	apartment_turf.change_area(unit_area, original_area)
	qdel(unit_area)

	unit_area = new
	apartment_turf.change_area(original_area, unit_area)
	slot = new
	state = make_lifecycle_state(slot, "clean_owner_guest")
	slot.bottom_left = apartment_turf
	slot.footprint_turfs = list(apartment_turf)
	unit_area.owner_ckey = state.owner_ckey
	unit_area.owner_slot_index = state.owner_slot_index
	unit_area.owning_slot = slot
	owner = make_minded_human(state.owner_ckey, state.owner_slot_index, apartment_turf)
	guest = make_minded_human("ApartmentExitCleanGuest", state.owner_slot_index, apartment_turf)
	owner.forceMove(outside_turf)
	TEST_ASSERT_EQUAL(state.capture_count, 1, "A clean owner leaving a guest must still verify one checkpoint.")
	TEST_ASSERT_EQUAL(state.commit_count, 0, "A clean owner leaving a guest must write zero content generations.")
	guest.forceMove(outside_turf)
	apartment_turf.change_area(unit_area, original_area)
	qdel(unit_area)

	unit_area = new
	apartment_turf.change_area(original_area, unit_area)
	slot = new
	state = make_lifecycle_state(slot, "clean_guest_owner")
	slot.bottom_left = apartment_turf
	slot.footprint_turfs = list(apartment_turf)
	unit_area.owner_ckey = state.owner_ckey
	unit_area.owner_slot_index = state.owner_slot_index
	unit_area.owning_slot = slot
	owner = make_minded_human(state.owner_ckey, state.owner_slot_index, apartment_turf)
	guest = make_minded_human("ApartmentExitCleanGuestTwo", state.owner_slot_index, apartment_turf)
	guest.forceMove(outside_turf)
	TEST_ASSERT_EQUAL(state.capture_count, 0, "A clean guest leaving its owner must perform no checkpoint.")
	TEST_ASSERT_EQUAL(state.commit_count, 0, "A clean guest departure must write zero content generations.")
	owner.forceMove(outside_turf)
	apartment_turf.change_area(unit_area, original_area)
	qdel(unit_area)

	unit_area = new
	apartment_turf.change_area(original_area, unit_area)
	slot = new
	state = make_lifecycle_state(slot, "guest_owner")
	slot.bottom_left = apartment_turf
	slot.footprint_turfs = list(apartment_turf)
	unit_area.owner_ckey = state.owner_ckey
	unit_area.owner_slot_index = state.owner_slot_index
	unit_area.owning_slot = slot
	owner = make_minded_human(state.owner_ckey, state.owner_slot_index, apartment_turf)
	guest = make_minded_human("ApartmentExitGuestTwo", state.owner_slot_index, apartment_turf)
	guest.forceMove(outside_turf)
	TEST_ASSERT_EQUAL(state.capture_count, 0, "A guest leaving while the owner remains must not checkpoint the apartment.")
	TEST_ASSERT_EQUAL(state.commit_count, 0, "A guest departure must write zero apartment content generations.")

	owner.forceMove(outside_turf)
	apartment_turf.change_area(unit_area, original_area)
	qdel(unit_area)

	unit_area = new
	apartment_turf.change_area(original_area, unit_area)
	slot = new
	state = make_lifecycle_state(slot, "final_owner")
	slot.bottom_left = apartment_turf
	slot.footprint_turfs = list(apartment_turf)
	unit_area.owner_ckey = state.owner_ckey
	unit_area.owner_slot_index = state.owner_slot_index
	unit_area.owning_slot = slot
	state.fake_fingerprint = "final_owner_dirty"
	SSapartments.mark_apartment_dirty(slot, "fixture", 0)
	owner = make_minded_human(state.owner_ckey, state.owner_slot_index, apartment_turf)
	owner.forceMove(outside_turf)
	TEST_ASSERT_EQUAL(state.capture_count, 2, "A final owner departure may verify at both owner and empty-area boundaries.")
	TEST_ASSERT_EQUAL(state.commit_count, 1, "A final dirty owner departure must perform one content write despite the second clean verification.")

	apartment_turf.change_area(unit_area, original_area)
	qdel(unit_area)

	unit_area = new
	apartment_turf.change_area(original_area, unit_area)
	slot = new
	state = make_lifecycle_state(slot, "clean_final_owner")
	slot.bottom_left = apartment_turf
	slot.footprint_turfs = list(apartment_turf)
	unit_area.owner_ckey = state.owner_ckey
	unit_area.owner_slot_index = state.owner_slot_index
	unit_area.owning_slot = slot
	owner = make_minded_human(state.owner_ckey, state.owner_slot_index, apartment_turf)
	owner.forceMove(outside_turf)
	TEST_ASSERT_EQUAL(state.capture_count, 2, "A clean final owner departure must still verify both lifecycle boundaries.")
	TEST_ASSERT_EQUAL(state.commit_count, 0, "A genuinely clean owner departure must write zero bytes.")

	apartment_turf.change_area(unit_area, original_area)
	qdel(unit_area)

/datum/unit_test/apartment_owner_exit_allocated_reservation
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_owner_exit_allocated_reservation/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(2, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "The owner-exit integration fixture must allocate a real condo reservation.")
	if(!reservation)
		return
	tracked_reservations |= reservation
	condo_force_areas(reservation)
	var/turf/apartment_turf = reservation.bottom_left_turfs[1]
	var/area/misc/condo/unit_area = get_area(apartment_turf)
	TEST_ASSERT(istype(unit_area), "The allocated reservation must use a real condo area.")
	var/datum/apartment_save_state/apartment_autosave_test/state = make_lifecycle_state(reservation, "allocated_owner_guest")
	unit_area.reservation = reservation
	unit_area.owner_ckey = state.owner_ckey
	unit_area.owner_slot_index = state.owner_slot_index
	state.fake_fingerprint = "allocated_dirty"
	SSapartments.mark_apartment_dirty(reservation, "fixture", 0)
	var/mob/living/carbon/human/consistent/owner = make_minded_human(state.owner_ckey, state.owner_slot_index, apartment_turf)
	var/mob/living/carbon/human/consistent/guest = make_minded_human("AllocatedApartmentGuest", state.owner_slot_index, apartment_turf)
	owner.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT_EQUAL(state.capture_count, 1, "A real allocated condo owner exit with a guest must checkpoint once.")
	TEST_ASSERT_EQUAL(state.commit_count, 1, "A real allocated dirty condo owner exit with a guest must write once.")

	owner.forceMove(apartment_turf)
	state.unload_in_progress = TRUE
	var/captures_before_evacuation = state.capture_count
	owner.forceMove(run_loc_floor_bottom_left)
	TEST_ASSERT_EQUAL(state.capture_count, captures_before_evacuation, "Server-owned unload evacuation must not recurse into an owner checkpoint or reset.")
	state.unload_in_progress = FALSE
	guest.forceMove(run_loc_floor_bottom_left)

/datum/unit_test/apartment_owner_exit_nested_container
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_owner_exit_nested_container/Run()
	var/turf/apartment_turf = run_loc_floor_bottom_left
	var/turf/outside_turf = run_loc_floor_top_right
	var/area/original_area = apartment_turf.loc
	var/area/misc/condo/unit_area = new
	apartment_turf.change_area(original_area, unit_area)
	var/datum/district_slot/slot = new
	var/datum/apartment_save_state/apartment_autosave_test/state = make_lifecycle_state(slot, "nested_owner_exit")
	slot.bottom_left = apartment_turf
	slot.footprint_turfs = list(apartment_turf)
	unit_area.owner_ckey = state.owner_ckey
	unit_area.owner_slot_index = state.owner_slot_index
	unit_area.owning_slot = slot
	state.fake_fingerprint = "nested_owner_dirty"
	SSapartments.mark_apartment_dirty(slot, "fixture", 0)
	var/obj/structure/closet/carrier = track_atom(new /obj/structure/closet(apartment_turf))
	var/mob/living/carbon/human/consistent/owner = make_minded_human(state.owner_ckey, state.owner_slot_index, carrier)
	var/mob/living/carbon/human/consistent/guest = make_minded_human("NestedExitGuest", state.owner_slot_index, apartment_turf)
	carrier.forceMove(outside_turf)
	TEST_ASSERT_EQUAL(get_turf(owner), outside_turf, "The owner must leave recursively with the moved outer container.")
	TEST_ASSERT_EQUAL(state.capture_count, 1, "Carrying the owner out inside another movable must trigger one owner-departure checkpoint.")
	TEST_ASSERT_EQUAL(state.commit_count, 1, "A dirty nested owner departure with a guest remaining must write exactly once.")
	guest.forceMove(outside_turf)
	apartment_turf.change_area(unit_area, original_area)
	qdel(unit_area)

/datum/unit_test/apartment_recursive_verified_evacuation
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_recursive_verified_evacuation/Run()
	var/turf/apartment_turf = run_loc_floor_bottom_left
	var/turf/outside_turf = allocate_safe_evacuation_turf()
	TEST_ASSERT(is_verified_reservation_evacuation_destination(outside_turf, list()), "The evacuation fixture must resolve an actually habitable, unobstructed destination.")
	if(!is_verified_reservation_evacuation_destination(outside_turf, list()))
		return
	var/datum/district_slot/slot = new
	var/datum/map_template/condo/template = new
	template.width = 1
	template.height = 1
	slot.bottom_left = apartment_turf
	slot.loaded_template = template
	slot.footprint_turfs = list(apartment_turf)
	tracked_slots |= slot
	var/obj/structure/closet/carrier = track_atom(new /obj/structure/closet(apartment_turf))
	var/mob/living/carbon/human/consistent/occupant = make_minded_human("RecursiveEvacuation", 1, carrier)
	SSapartments.remember_return_location(occupant, outside_turf)
	TEST_ASSERT(SSapartments.evacuate_apartment_for_unload(slot), "Recursive evacuation must move an occupant nested inside apartment furniture.")
	TEST_ASSERT_EQUAL(occupant.loc, outside_turf, "Recursive evacuation must remove the occupant from its enclosing object to the remembered turf.")
	TEST_ASSERT_NULL(SSapartments.get_return_location(occupant), "Successful unload evacuation must consume the remembered return location.")

	carrier = track_atom(new /obj/structure/closet(apartment_turf))
	var/mob/living/carbon/human/consistent/apartment_evacuation_blocked/blocked = allocate(/mob/living/carbon/human/consistent/apartment_evacuation_blocked, carrier)
	tracked_minded_humans |= blocked
	blocked.key = "BlockedEvacuation"
	blocked.mind = new /datum/mind(blocked.key)
	blocked.mind.set_current(blocked)
	blocked.mind.original_character_slot_index = 2
	SSapartments.remember_return_location(blocked, outside_turf)
	TEST_ASSERT(!SSapartments.evacuate_apartment_for_unload(slot), "Unload evacuation must fail when any living occupant cannot be moved out of the footprint.")
	TEST_ASSERT_EQUAL(blocked.loc, carrier, "A failed forceMove must leave the blocked nested occupant intact for a later retry.")
	blocked.block_apartment_evacuation = FALSE
	blocked.forceMove(outside_turf)

	var/obj/structure/closet/first_carrier = track_atom(new /obj/structure/closet(apartment_turf))
	var/obj/structure/closet/second_carrier = track_atom(new /obj/structure/closet(apartment_turf))
	var/mob/living/carbon/human/consistent/first_occupant = make_minded_human("EvacuationRollbackFirst", 3, first_carrier)
	var/mob/living/carbon/human/consistent/apartment_evacuation_blocked/second_occupant = allocate(/mob/living/carbon/human/consistent/apartment_evacuation_blocked, second_carrier)
	tracked_minded_humans |= second_occupant
	SSapartments.remember_return_location(first_occupant, outside_turf)
	SSapartments.remember_return_location(second_occupant, outside_turf)
	TEST_ASSERT(!SSapartments.evacuate_apartment_for_unload(slot), "A later occupant move failure must abort the complete apartment evacuation transaction.")
	TEST_ASSERT_EQUAL(first_occupant.loc, first_carrier, "A later move failure must roll every previously moved live occupant back to its exact recorded origin.")
	TEST_ASSERT_EQUAL(second_occupant.loc, second_carrier, "The failed occupant must remain at its exact protected origin.")
	TEST_ASSERT_EQUAL(SSapartments.get_return_location(first_occupant), outside_turf, "A failed all-occupant evacuation must not clear an earlier occupant's return key.")
	TEST_ASSERT_EQUAL(SSapartments.get_return_location(second_occupant), outside_turf, "A failed all-occupant evacuation must not clear the failed occupant's return key.")
	second_occupant.block_apartment_evacuation = FALSE
	first_occupant.forceMove(outside_turf)
	second_occupant.forceMove(outside_turf)

	var/obj/structure/closet/parent_moved_carrier = track_atom(new /obj/structure/closet(apartment_turf))
	var/obj/structure/closet/parent_blocked_carrier = track_atom(new /obj/structure/closet(apartment_turf))
	var/mob/living/carbon/human/consistent/apartment_evacuation_parent_mover/parent_moved_occupant = allocate(/mob/living/carbon/human/consistent/apartment_evacuation_parent_mover, parent_moved_carrier)
	var/mob/living/carbon/human/consistent/apartment_evacuation_blocked/parent_blocked_occupant = allocate(/mob/living/carbon/human/consistent/apartment_evacuation_blocked, parent_blocked_carrier)
	tracked_minded_humans |= parent_moved_occupant
	tracked_minded_humans |= parent_blocked_occupant
	SSapartments.remember_return_location(parent_moved_occupant, outside_turf)
	SSapartments.remember_return_location(parent_blocked_occupant, outside_turf)
	TEST_ASSERT(!SSapartments.evacuate_apartment_for_unload(slot), "A parent-moving living override followed by a blocked occupant must abort and rollback.")
	TEST_ASSERT_EQUAL(parent_moved_carrier.loc, apartment_turf, "Rollback must identify and restore the actual outer movable root changed by the living override.")
	TEST_ASSERT_EQUAL(parent_moved_occupant.loc, parent_moved_carrier, "Root rollback must preserve the contained occupant's exact internal location.")
	TEST_ASSERT_EQUAL(get_turf(parent_moved_occupant), apartment_turf, "Root rollback must restore the contained occupant to the protected origin turf.")
	parent_blocked_occupant.block_apartment_evacuation = FALSE
	parent_moved_carrier.forceMove(outside_turf)
	parent_blocked_occupant.forceMove(outside_turf)

	var/obj/structure/closet/deleted_carrier = track_atom(new /obj/structure/closet(apartment_turf))
	var/mob/living/carbon/human/consistent/apartment_evacuation_deleted/deleted_occupant = allocate(/mob/living/carbon/human/consistent/apartment_evacuation_deleted, deleted_carrier)
	SSapartments.remember_return_location(deleted_occupant, outside_turf)
	TEST_ASSERT(!SSapartments.evacuate_apartment_for_unload(slot), "An occupant deleted by its movement override must fail evacuation instead of counting as safely removed.")
	TEST_ASSERT(QDELETED(deleted_occupant), "The deleted-on-move seam must exercise the exact destructive override.")

	var/obj/structure/closet/hazard_carrier = track_atom(new /obj/structure/closet(apartment_turf))
	var/mob/living/carbon/human/consistent/hazard_occupant = make_minded_human("EvacuationDenseDestination", 5, hazard_carrier)
	var/obj/structure/closet/dense_obstacle = track_atom(new /obj/structure/closet(outside_turf))
	SSapartments.remember_return_location(hazard_occupant, outside_turf)
	TEST_ASSERT(SSapartments.evacuate_apartment_for_unload(slot), "A dense remembered destination must be rejected in favor of another prevalidated safe turf.")
	TEST_ASSERT(hazard_occupant.loc != outside_turf, "Evacuation must reject a turf occupied by a dense atom even when it is the remembered return destination.")
	TEST_ASSERT(get_turf(hazard_occupant) != apartment_turf, "Rejecting the dense candidate must still move the occupant outside the doomed footprint.")
	qdel(dense_obstacle)

	var/datum/district_slot/missing_bounds = new
	TEST_ASSERT(!SSapartments.evacuate_apartment_for_unload(missing_bounds), "Missing apartment bounds must fail evacuation instead of authorizing clear.")
	qdel(missing_bounds)
	qdel(template)


/datum/unit_test/apartment_legacy_unload_physical_replacement
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_legacy_unload_physical_replacement/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "The legacy physical replacement fixture must allocate a real reservation.")
	if(!reservation)
		return
	tracked_reservations |= reservation
	var/turf/apartment_turf = reservation.bottom_left_turfs[1]
	apartment_turf = apartment_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/map_template/condo/apartment_lifecycle_test/template = new
	reservation.condo_template = template
	var/obj/structure/window/reinforced/shell = new(apartment_turf)
	TEST_ASSERT(SSapartments.capture_apartment_layout(reservation), "The legacy replacement fixture must begin with a protected layout.")
	TEST_ASSERT(SSapartments.capture_apartment_shell_objects(reservation, list(shell)), "The legacy replacement fixture must begin with a protected shell object.")
	var/datum/apartment_layout_policy/old_layout = reservation.apartment_layout
	var/datum/apartment_save_state/state = make_lifecycle_state(reservation, "legacy_physical")
	state.unload_in_progress = TRUE
	var/datum/apartment_physical_unload_plan/plan = SSapartments.build_apartment_physical_unload_plan(reservation)
	TEST_ASSERT(plan, "A loaded legacy reservation must pass physical unload preflight.")
	var/datum/apartment_living_arrival_barrier/barrier = new(plan.footprint_turfs)
	var/barrier_sealed = barrier.seal_after_evacuation(plan.footprint_turfs)
	var/physical_applied = barrier_sealed && SSapartments.apply_apartment_physical_unload(plan, barrier)
	var/turf/replaced_turf = locate(apartment_turf.x, apartment_turf.y, apartment_turf.z)
	var/replaced_type = replaced_turf?.type
	var/shell_deleted = QDELETED(shell)
	var/layout_retained = reservation.apartment_layout == old_layout
	var/reservation_still_owned_turf = reservation.reserved_turfs.Find(replaced_turf)
	state.unload_in_progress = FALSE
	barrier.release()
	barrier.recovery_only_delete_target = null
	qdel(barrier)
	qdel(plan)
	qdel(template)

	TEST_ASSERT(barrier_sealed, "Legacy physical apply must begin under a sealed exact-footprint living-arrival barrier.")
	TEST_ASSERT(physical_applied, "Legacy physical apply must synchronously replace the protected reservation footprint.")
	TEST_ASSERT_EQUAL(replaced_type, reservation.turf_type, "Legacy physical apply must install the reservation's release turf before guarded synchronous Release().")
	TEST_ASSERT(shell_deleted, "Legacy physical apply must clear template shell objects synchronously.")
	TEST_ASSERT(layout_retained, "Old layout authority must remain attached until runtime detach after physical replacement.")
	TEST_ASSERT(reservation_still_owned_turf, "The physical replacement assertion must occur while the reservation still owns its turf.")

/datum/unit_test/apartment_legacy_partial_replacement_recaptures_shell
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_legacy_partial_replacement_recaptures_shell/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "The legacy partial replacement fixture must allocate a real reservation.")
	if(!reservation)
		return
	tracked_reservations |= reservation
	var/turf/apartment_turf = reservation.bottom_left_turfs[1]
	apartment_turf = apartment_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/map_template/condo/apartment_lifecycle_test/template = new
	reservation.condo_template = template
	var/obj/structure/window/reinforced/surviving_shell = new(apartment_turf)
	surviving_shell.AddComponent(/datum/component/apartment_lifecycle_second_qdel_block)
	TEST_ASSERT(SSapartments.capture_apartment_layout(reservation), "The legacy partial replacement fixture must begin with a protected layout.")
	TEST_ASSERT(SSapartments.capture_apartment_shell_objects(reservation, list(surviving_shell)), "The legacy partial replacement fixture must begin with a protected shell object.")
	var/datum/apartment_save_state/state = make_lifecycle_state(reservation, "legacy_partial")
	state.unload_in_progress = TRUE
	var/datum/apartment_physical_unload_plan/plan = SSapartments.build_apartment_physical_unload_plan(reservation)
	TEST_ASSERT(plan, "A loaded legacy reservation must pass partial-replacement preflight.")
	var/datum/apartment_living_arrival_barrier/barrier = new(plan.footprint_turfs)
	var/barrier_sealed = barrier.seal_after_evacuation(plan.footprint_turfs)
	var/physical_applied = barrier_sealed && SSapartments.apply_apartment_physical_unload(plan, barrier)
	var/reservation_quarantined = reservation.quarantined
	var/shell_survived_protected = !QDELETED(surviving_shell) && is_apartment_shell_protected(surviving_shell)
	var/quarantine_reason = reservation.quarantine_reason
	state.unload_in_progress = FALSE
	var/datum/turf_reservation/landing_result = SSapartments.prepare_apartment_reservation(state.owner_ckey, state.owner_slot_index)
	// Remove callback-capable fixture state and protection registrations while the exact footprint is still guarded.
	qdel(surviving_shell.GetComponent(/datum/component/apartment_lifecycle_second_qdel_block))
	SSapartments.detach_apartment_layout(reservation)
	SSapartments.detach_apartment_shell_objects(reservation)
	barrier.release()
	barrier.recovery_only_delete_target = null
	qdel(barrier)
	qdel(surviving_shell)
	qdel(plan)
	qdel(template)

	TEST_ASSERT(barrier_sealed, "The partial-replacement fixture must begin under a sealed exact-footprint living-arrival barrier.")
	TEST_ASSERT(!physical_applied, "A second pre-qdel blocker must make the physical replacement fail its empty-coordinate postcondition.")
	TEST_ASSERT(reservation_quarantined, "A legacy failure after coordinate mutation must quarantine the reservation.")
	TEST_ASSERT(shell_survived_protected, "A shell object surviving failed coordinate replacement must be immediately recaptured and protected.")
	TEST_ASSERT_EQUAL(quarantine_reason, APARTMENT_UNLOAD_FAILURE_PHYSICAL, "Successful survivor recapture must retain the typed physical-failure quarantine reason.")
	TEST_ASSERT_NULL(landing_result, "A quarantined legacy reservation must block its landing route.")

/datum/unit_test/apartment_vacant_replacement_failure_quarantine
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_vacant_replacement_failure_quarantine/Run()
	var/datum/turf_reservation/condo/physical_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(physical_reservation, "The vacant replacement failure fixture must allocate a real physical coordinate.")
	if(!physical_reservation)
		return
	tracked_reservations |= physical_reservation
	var/turf/apartment_turf = physical_reservation.bottom_left_turfs[1]
	apartment_turf = apartment_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/district_slot/slot = new
	tracked_slots |= slot
	var/datum/district_block_instance/block_instance = new
	tracked_test_block_instances |= block_instance
	block_instance.district_id = "vacant_failure"
	block_instance.block_instance_id = "vacant_failure_block"
	slot.block_instance = block_instance
	slot.bottom_left = apartment_turf
	slot.footprint_turfs = list(apartment_turf)
	var/datum/map_template/condo/apartment_lifecycle_test/old_template = new
	slot.loaded_template = old_template
	var/obj/structure/window/reinforced/old_shell = new(apartment_turf)
	TEST_ASSERT(SSapartments.capture_apartment_layout(slot), "The vacant replacement failure fixture must begin with a protected layout.")
	TEST_ASSERT(SSapartments.capture_apartment_shell_objects(slot, list(old_shell)), "The vacant replacement failure fixture must begin with a protected shell object.")
	var/datum/apartment_save_state/state = make_lifecycle_state(slot, "vacant_failure")
	state.unload_in_progress = TRUE
	var/datum/map_template/condo/apartment_lifecycle_test/failing_vacant = new
	failing_vacant.create_out_of_bounds_shell = TRUE
	var/datum/apartment_physical_unload_plan/plan = new
	plan.container_ref = WEAKREF(slot)
	plan.mode = "district_vacant_shell"
	plan.footprint_turfs = list(apartment_turf)
	plan.vacant_template = failing_vacant
	plan.vacant_bottom_left = apartment_turf
	plan.vacant_footprint = list(apartment_turf)
	var/list/barrier_baseline = SSapartments.unresolved_living_arrival_barriers.Copy()
	// Deliberately omit rollback authority: the post-mutation capture failure must fail closed into quarantine.
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new(plan.vacant_footprint, allocate_safe_evacuation_turf())
	TEST_ASSERT(load_window.load_window_is_safe(plan.vacant_footprint), "The failed handoff must enter through a valid exact load-window guard.")
	var/replacement_succeeded = SSapartments.install_vacant_shell_for_unload(slot, plan, load_window)
	qdel(load_window)
	TEST_ASSERT(!replacement_succeeded, "A vacant template whose returned shell escapes its footprint must fail replacement.")
	TEST_ASSERT(slot.quarantined, "A post-mutation vacant replacement failure without an authenticated rollback must quarantine the slot.")
	TEST_ASSERT(SSapartments.is_district_slot_entry_blocked(slot), "A quarantined slot must reject every load/door entry route, including while vacant.")
	TEST_ASSERT_NULL(SSapartments.ensure_slot_loaded(slot), "ensure_slot_loaded must reject a quarantined slot before considering loadedness or ownership.")
	var/obj/machinery/door/airlock/district_slot/door = track_atom(new /obj/machinery/door/airlock/district_slot(get_step(apartment_turf, NORTH)))
	door.resolved_slot = slot
	TEST_ASSERT(!door.open(), "A district slot door must remain shut for a quarantined vacant slot.")
	var/datum/apartment_failed_load_cleanup_barrier/retained_barrier
	for(var/datum/apartment_failed_load_cleanup_barrier/candidate as anything in SSapartments.unresolved_living_arrival_barriers)
		if(!(candidate in barrier_baseline))
			retained_barrier = candidate
			break
	for(var/obj/created as anything in failing_vacant.test_created_atoms)
		TEST_ASSERT(!QDELETED(created) && retained_barrier && (created in retained_barrier.cleanup_roots), "An escaped failed-load root must retain every exact created identity as guarded recovery evidence.")
	TEST_ASSERT(retained_barrier?.active, "A failed vacant-shell handoff must retain one exact arrival barrier instead of overlaying an unguarded rollback template.")
	TEST_ASSERT(!QDELETED(old_shell) && is_apartment_shell_protected(old_shell), "Containment refusal must preserve the exact old shell rather than attempting a competing rollback overlay.")
	state.unload_in_progress = FALSE
	if(retained_barrier)
		SSapartments.unresolved_living_arrival_barriers -= retained_barrier
		retained_barrier.release()
		retained_barrier.recovery_only_delete_target = null
		qdel(retained_barrier)
	qdel(plan)
	qdel(failing_vacant)
	qdel(old_template)

/datum/unit_test/apartment_vacant_replacement_retires_old_shell
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_vacant_replacement_retires_old_shell/Run()
	var/datum/turf_reservation/condo/physical_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(physical_reservation, "The successful vacant replacement fixture must allocate a real coordinate.")
	if(!physical_reservation)
		return
	tracked_reservations |= physical_reservation
	var/turf/apartment_turf = physical_reservation.bottom_left_turfs[1]
	apartment_turf = apartment_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/district_slot/slot = new
	tracked_slots |= slot
	var/datum/district_block_instance/block_instance = new
	tracked_test_block_instances |= block_instance
	block_instance.district_id = "vacant_success"
	block_instance.block_instance_id = "vacant_success_block"
	slot.block_instance = block_instance
	slot.bottom_left = apartment_turf
	slot.footprint_turfs = list(apartment_turf)
	var/datum/map_template/condo/apartment_lifecycle_test/old_template = new
	slot.loaded_template = old_template
	var/obj/structure/window/reinforced/old_shell = new(apartment_turf)
	TEST_ASSERT(SSapartments.capture_apartment_layout(slot), "The successful vacant replacement fixture must begin with a protected layout.")
	TEST_ASSERT(SSapartments.capture_apartment_shell_objects(slot, list(old_shell)), "The successful vacant replacement fixture must begin with one protected old shell object.")
	var/datum/apartment_save_state/state = make_lifecycle_state(slot, "vacant_success")
	state.unload_in_progress = TRUE
	var/datum/map_template/condo/apartment_lifecycle_test/vacant_template = new
	var/datum/apartment_physical_unload_plan/plan = new
	plan.container_ref = WEAKREF(slot)
	plan.mode = "district_vacant_shell"
	plan.footprint_turfs = list(apartment_turf)
	plan.vacant_template = vacant_template
	plan.vacant_bottom_left = apartment_turf
	plan.vacant_footprint = list(apartment_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new(plan.vacant_footprint, allocate_safe_evacuation_turf())
	TEST_ASSERT(load_window.load_window_is_safe(plan.vacant_footprint), "The successful handoff must enter through a valid exact load-window guard.")
	var/replacement_succeeded = SSapartments.install_vacant_shell_for_unload(slot, plan, load_window)
	qdel(load_window)
	TEST_ASSERT(replacement_succeeded, "A valid vacant template must complete its protected handoff.")
	TEST_ASSERT(QDELETED(old_shell), "The old protected shell object must be retired and deleted only after the replacement validates.")
	TEST_ASSERT_EQUAL(length(vacant_template.test_created_atoms), 1, "The valid one-coordinate template must leave exactly one replacement shell object.")
	var/obj/replacement_shell = vacant_template.test_created_atoms[1]
	TEST_ASSERT(!QDELETED(replacement_shell) && is_apartment_shell_protected(replacement_shell), "The surviving vacant shell object must be the newly captured protected replacement.")
	TEST_ASSERT_EQUAL(length(slot.apartment_shell_components), 1, "Only the replacement shell protection may remain attached after handoff.")
	state.unload_in_progress = FALSE
	SSapartments.detach_apartment_layout(slot)
	SSapartments.detach_apartment_shell_objects(slot)
	qdel(plan)
	qdel(vacant_template)
	qdel(old_template)

/datum/unit_test/apartment_legacy_idle_unload_failure
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_legacy_idle_unload_failure/Run()
	install_unload_test_store()
	var/datum/turf_reservation/condo/reservation = make_bounded_unload_container(/datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "The legacy idle failure fixture must allocate a real reservation.")
	if(!reservation)
		return
	var/turf/apartment_turf = reservation.bottom_left_turfs[1]
	var/area/misc/condo/unit_area = get_area(apartment_turf)
	var/list/io_fixture = seed_unload_io_state(reservation, "idle_failure")
	var/datum/apartment_save_state/apartment_unload_io_test/state = io_fixture["state"]
	unit_area.reservation = reservation
	unit_area.owner_ckey = state.owner_ckey
	unit_area.owner_slot_index = state.owner_slot_index
	state.revision++
	var/mob/living/carbon/human/consistent/occupant = make_minded_human(state.owner_ckey, state.owner_slot_index, apartment_turf)
	unload_test_store.failure_mode = "content_main"
	occupant.forceMove(run_loc_floor_top_right)
	TEST_ASSERT_EQUAL(SSapartments.active_owned_apartments[state.owner_key], reservation, "A failed authenticated idle unload must leave its reservation active.")
	unload_test_store.failure_mode = null
	SSapartments.run_legacy_idle_sweep()
	TEST_ASSERT_NULL(SSapartments.active_owned_apartments[state.owner_key], "The idle sweep must retry and release an empty legacy reservation after a transient exit-save failure clears.")

/datum/unit_test/apartment_unload_transaction_order
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_unload_transaction_order/Run()
	install_unload_test_store()
	for(var/container_type in list(/datum/turf_reservation/condo, /datum/district_slot))
		for(var/suffix in list("order_first", "order_second"))
			var/list/live_fixture = make_live_escrow_slot("[container_type]_[suffix]", container_type)
			var/datum/container = live_fixture?["container"]
			var/datum/apartment_save_state/state = live_fixture?["state"]
			TEST_ASSERT(container && state, "Every transaction-order fixture must allocate a real governed apartment and save state.")
			if(!container || !state)
				continue
			TEST_ASSERT(assert_live_legacy_fixture(live_fixture, "[container.type] transaction-order fixture"), "The legacy transaction-order fixture must be fully linked before checkpoint.")
			SSapartments.mark_apartment_dirty(container, "fixture", 0)
			var/datum/apartment_unload_transaction/apartment_lifecycle_test/transaction = new(
				SSapartments,
				state.owner_ckey,
				state.owner_slot_index,
				"unit_test",
				container,
				state.load_generation,
			)
			tracked_unload_transactions |= transaction
			var/transaction_completed = transaction.execute()
			var/observed_phase_text = transaction.observed_phases.Join(",")
			TEST_ASSERT(transaction_completed, "A stable [container.type] transaction must complete. ejection=[transaction.observed_ejection_result]; checkpoint=[transaction.observed_checkpoint_result]; escrow=[transaction.observed_escrow_install_result]; checkpoint_reason=[state.vars["checkpoint_failure_reason"]]; failure=[transaction.failure_reason]; phases=[observed_phase_text]; area_reservation=[transaction.observed_area_reservation_matches]; area_owning_slot=[transaction.observed_area_owning_slot_matches]; exterior=[transaction.observed_exterior_turf]")
			TEST_ASSERT(transaction.observed_ejection_result == TRUE \
				&& transaction.observed_checkpoint_result == TRUE \
				&& transaction.observed_escrow_install_result == TRUE \
				&& transaction.ejection_parent_call_count == 1 \
				&& transaction.checkpoint_parent_call_count == 1 \
				&& transaction.escrow_install_parent_call_count == 1, "A stable [container.type] transaction must observe each production phase result and invoke each parent seam exactly once.")
			TEST_ASSERT(deep_compare_list(transaction.observed_phases, list("checkpoint", "physical preflight", "evacuation", "physical apply", "runtime detach", "metadata commit")), "[container.type] teardown must checkpoint, preflight, evacuate while protected, physically replace, detach runtime tracking, then commit metadata.")
			TEST_ASSERT(!state.unload_in_progress, "The shared cleanup tail must release the unload guard after success.")
			qdel(transaction)

/datum/unit_test/apartment_unload_transaction_preflight_failure
	parent_type = /datum/unit_test/apartment_lifecycle


/datum/unit_test/apartment_unload_transaction_preflight_failure/Run()
	install_unload_test_store()
	for(var/container_type in list(/datum/turf_reservation/condo, /datum/district_slot))
		var/list/fixture = make_live_escrow_slot("preflight_failure_[container_type]", container_type)
		var/datum/reservation = fixture?["container"]
		var/datum/apartment_save_state/state = fixture?["state"]
		TEST_ASSERT(reservation && state, "The [container_type] preflight-failure fixture must allocate a real governed apartment and save state.")
		if(!reservation || !state)
			continue
		TEST_ASSERT(assert_live_legacy_fixture(fixture, "[container_type] preflight-failure fixture"), "The legacy preflight-failure fixture must be fully linked before checkpoint.")
		var/datum/apartment_unload_transaction/apartment_lifecycle_test/transaction = new(
			SSapartments,
			state.owner_ckey,
			state.owner_slot_index,
			"preflight_failure",
			reservation,
			state.load_generation,
		)
		tracked_unload_transactions |= transaction
		transaction.fail_physical_preflight = TRUE
		TEST_ASSERT(!transaction.execute(), "A [container_type] failed physical preflight must abort the unload transaction.")
		var/observed_phase_text = transaction.observed_phases.Join(",")
		TEST_ASSERT_EQUAL(transaction.failure_reason, APARTMENT_UNLOAD_FAILURE_PREFLIGHT, "[container_type] physical preflight failure must retain its typed failure reason. ejection=[transaction.observed_ejection_result]; checkpoint=[transaction.observed_checkpoint_result]; escrow=[transaction.observed_escrow_install_result]; checkpoint_reason=[state.vars["checkpoint_failure_reason"]]; failure=[transaction.failure_reason]; phases=[observed_phase_text]; area_reservation=[transaction.observed_area_reservation_matches]; area_owning_slot=[transaction.observed_area_owning_slot_matches]; exterior=[transaction.observed_exterior_turf]")
		TEST_ASSERT(transaction.observed_ejection_result == TRUE \
				&& transaction.observed_checkpoint_result == TRUE \
				&& transaction.observed_escrow_install_result == TRUE \
				&& transaction.ejection_parent_call_count == 1 \
				&& transaction.checkpoint_parent_call_count == 1 \
				&& transaction.escrow_install_parent_call_count == 1, "A [container_type] preflight failure must still observe each production preparation result and invoke each parent seam exactly once.")
		TEST_ASSERT(deep_compare_list(transaction.observed_phases, list("checkpoint", "physical preflight")), "A [container_type] physical preflight failure must run no evacuation, physical apply, runtime detach, or metadata commit.")
		TEST_ASSERT_EQUAL(SSapartments.active_owned_apartments[state.owner_key], reservation, "A [container_type] physical preflight failure must leave the exact loaded container active.")
		TEST_ASSERT(!state.unload_in_progress, "A [container_type] physical preflight failure must release the unload guard through the shared cleanup tail.")
		qdel(transaction)

/datum/unit_test/apartment_unload_transaction_post_physical_failures
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_unload_transaction_post_physical_failures/Run()
	install_unload_test_store()
	begin_task8_cleanup_witness("post_physical_failure_fixtures", "post_physical_failure")
	var/list/failure_cases = list("runtime detach", "metadata commit")
	for(var/container_type in list(/datum/turf_reservation/condo, /datum/district_slot))
		for(var/failure_case in failure_cases)
			for(var/suffix in list("post_[failure_case]_first", "post_[failure_case]_second"))
				var/list/fixture = make_live_escrow_slot("[container_type]_[suffix]", container_type)
				var/datum/container = fixture?["container"]
				var/datum/apartment_save_state/state = fixture?["state"]
				TEST_ASSERT(container && state, "The [failure_case] fixture must allocate a real governed apartment and save state.")
				if(!container || !state)
					continue
				var/is_legacy_container = istype(container, /datum/turf_reservation/condo)
				var/branch_name = "[is_legacy_container ? "legacy" : "district"]|[failure_case == "runtime detach" ? "runtime_detach" : "metadata_commit"]|[findtext(suffix, "first") ? "first" : "second"]"
				var/operation_id = apartment_task8_next_operation_id("escrow")
				var/footprint_hash = apartment_task8_footprint_hash(SSapartments.get_apartment_turfs(container))
				var/operation_identity = "owner:[state.owner_key]"
				apartment_task8_emit_event("unit_test", src.type, operation_id, "escrow", operation_identity, footprint_hash, "begin", "post_physical_fixture_started", branch_name, "container=[container.type],suffix=[suffix]")
				TEST_ASSERT(assert_live_legacy_fixture(fixture, "[container.type] [failure_case] fixture"), "The legacy [failure_case] fixture must be fully linked before checkpoint.")
				var/datum/apartment_unload_transaction/apartment_lifecycle_test/transaction = new(
					SSapartments,
					state.owner_ckey,
					state.owner_slot_index,
					"post_physical_failure",
					container,
					state.load_generation,
				)
				tracked_unload_transactions |= transaction
				if(failure_case == "runtime detach")
					transaction.fail_runtime_detach = TRUE
				else
					transaction.fail_metadata_commit = TRUE
				TEST_ASSERT(!transaction.execute(), "A [suffix] [failure_case] failure after physical apply must fail the transaction.")
				var/expected_reason = failure_case == "runtime detach" ? APARTMENT_UNLOAD_FAILURE_RUNTIME_DETACH : APARTMENT_UNLOAD_FAILURE_METADATA
				var/datum/apartment_content_escrow/retained_escrow = find_retained_content_escrow(transaction, state.owner_key)
				var/escrow_identity = retained_escrow ? REF(retained_escrow) : null
				var/retained_assertions = "retained=[!!retained_escrow],quarantined=[SSapartments.is_apartment_container_quarantined(container)],admission_closed=[SSapartments.is_apartment_unload_in_progress(container)],escrow_id=[escrow_identity]"
				apartment_task8_emit_event("unit_test", src.type, operation_id, "escrow", operation_identity, footprint_hash, "expected_fault", expected_reason, branch_name, "failure_reason=[expected_reason]")
				apartment_task8_emit_event("unit_test", src.type, operation_id, "escrow", operation_identity, footprint_hash, "retained", expected_reason, branch_name, retained_assertions)
				var/observed_phase_text = transaction.observed_phases.Join(",")
				TEST_ASSERT_EQUAL(transaction.failure_reason, expected_reason, "A post-physical [failure_case] must retain its typed failure reason. ejection=[transaction.observed_ejection_result]; checkpoint=[transaction.observed_checkpoint_result]; escrow=[transaction.observed_escrow_install_result]; checkpoint_reason=[state.vars["checkpoint_failure_reason"]]; failure=[transaction.failure_reason]; phases=[observed_phase_text]; area_reservation=[transaction.observed_area_reservation_matches]; area_owning_slot=[transaction.observed_area_owning_slot_matches]; exterior=[transaction.observed_exterior_turf]")
				TEST_ASSERT(transaction.observed_ejection_result == TRUE \
						&& transaction.observed_checkpoint_result == TRUE \
						&& transaction.observed_escrow_install_result == TRUE \
						&& transaction.ejection_parent_call_count == 1 \
						&& transaction.checkpoint_parent_call_count == 1 \
						&& transaction.escrow_install_parent_call_count == 1, "A post-physical [failure_case] must observe each production preparation result and invoke each parent seam exactly once.")
				TEST_ASSERT(SSapartments.is_apartment_container_quarantined(container), "A post-physical [failure_case] must quarantine the container before releasing its guard.")
				TEST_ASSERT(SSapartments.is_apartment_unload_in_progress(container), "Quarantine must keep admission closed after the short unload guard releases.")
				var/list/expected_phases = list("checkpoint", "physical preflight", "evacuation", "physical apply", "runtime detach")
				if(failure_case == "metadata commit")
					expected_phases += "metadata commit"
				TEST_ASSERT(deep_compare_list(transaction.observed_phases, expected_phases), "A [failure_case] must stop at its real post-physical seam.")
				var/disposed = dispose_retained_content_escrow(transaction, retained_escrow)
				var/disposal_assertions = task8_escrow_terminal_assertions(transaction, retained_escrow)
				if(disposed)
					apartment_task8_emit_event("unit_test", src.type, operation_id, "escrow", operation_identity, footprint_hash, "resolved", "exact_escrow_disposal", branch_name, disposal_assertions)
				else
					apartment_task8_emit_event("unit_test", src.type, operation_id, "escrow", operation_identity, footprint_hash, "retained", "exact_escrow_disposal_failed", branch_name, disposal_assertions)
				TEST_ASSERT(disposed, "The [failure_case] fixture must remove its deliberately retained empty escrow from both strong test-process registries.")
				qdel(transaction)
				apartment_task8_emit_event("unit_test", src.type, operation_id, "escrow", operation_identity, footprint_hash, "terminal", disposed ? "exact_escrow_terminal_absence" : "exact_escrow_terminal_failure", branch_name, disposal_assertions)

/datum/unit_test/apartment_quarantined_checkpoint_preserves_content
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_quarantined_checkpoint_preserves_content/Run()
	install_unload_test_store()
	for(var/container_type in list(/datum/turf_reservation/condo, /datum/district_slot))
		var/list/fixture = make_live_escrow_slot("quarantine_checkpoint_[container_type]", container_type)
		var/datum/container = fixture?["container"]
		var/datum/apartment_save_state/state = fixture?["state"]
		TEST_ASSERT(container && state, "The checkpoint regression must allocate a governed apartment.")
		if(!container || !state)
			continue
		track_atom(new /obj/item/stack/sheet/iron(fixture["turf"], 3, FALSE))
		var/datum/apartment_unload_transaction/apartment_lifecycle_test/transaction = prepare_live_escrow_transaction(
			fixture,
			"quarantined_checkpoint",
			/datum/apartment_unload_transaction/apartment_lifecycle_test,
		)
		TEST_ASSERT(transaction, "A normal guarded unload must checkpoint its contents before the injected failure.")
		if(!transaction)
			continue
		transaction.fail_runtime_detach = TRUE
		TEST_ASSERT(!transaction.finalize(), "The injected post-physical failure must retain the seized contents.")
		var/datum/apartment_content_escrow/escrow = find_retained_content_escrow(transaction, state.owner_key)
		TEST_ASSERT(escrow && !state.unload_in_progress, "The failed unload must retain its escrow after releasing the short unload guard.")
		if(!escrow)
			continue
		TEST_ASSERT_EQUAL(length(escrow.retained_snapshot.objects), 1, "The last authenticated snapshot must contain the stack seized out of the live footprint.")
		var/content_path = unload_test_store.content_path(state.owner_ckey, state.owner_slot_index)
		var/authority_path = unload_test_store.authority_path(state.owner_ckey, state.owner_slot_index)
		var/content_before = file2text(content_path)
		var/content_backup_before = file2text("[content_path].savebac")
		var/authority_before = file2text(authority_path)
		var/authority_backup_before = file2text("[authority_path].savebac")
		var/revision_before = state.revision
		var/fingerprint_before = state.last_fingerprint
		var/now = world.time
		state.next_fingerprint_audit = 0
		SSapartments.process_apartment_fingerprint_audits(now)
		TEST_ASSERT_EQUAL(state.revision, revision_before, "The fingerprint audit must not treat a quarantined, emptied footprint as an owner edit.")
		TEST_ASSERT_NULL(state.timer_id, "Quarantined fingerprint audits must not enqueue a replacement checkpoint.")
		TEST_ASSERT(!SSapartments.mark_apartment_dirty(container, "quarantined_edit", now), "Quarantined state must not accept new dirty events.")
		TEST_ASSERT(!SSapartments.flush_apartment_checkpoint(state.owner_key, "shutdown", TRUE, TRUE, now), "Shutdown must reject a quarantined live snapshot.")
		TEST_ASSERT(!SSapartments.flush_apartment_checkpoint(state.owner_key, "clean_flush", FALSE, FALSE, now), "A clean-state shortcut must not report quarantine as a successful checkpoint.")
		TEST_ASSERT(!SSapartments.checkpoint_apartment_save_state(state, TRUE, TRUE, now), "Direct checkpoint callers must not overwrite retained recovery content.")
		TEST_ASSERT_EQUAL(state.checkpoint_failure_reason, APARTMENT_UNLOAD_FAILURE_QUARANTINED, "The checkpoint boundary must report its quarantine refusal.")
		state.cancel_queued_timer()
		state.timer_revision = state.revision
		state.timer_due_at = now
		TEST_ASSERT(!SSapartments.run_apartment_autosave(state.owner_key, state.container_ref, state.load_generation, state.revision, now), "An already queued callback must not save the quarantined footprint.")
		state.revision++
		TEST_ASSERT(!SSapartments.schedule_apartment_autosave(state.owner_key, now, TRUE), "A failed quarantined checkpoint must not start a retry loop.")
		if(istype(container, /datum/turf_reservation/condo))
			var/datum/turf_reservation/condo/reservation = container
			reservation.quarantined = FALSE
		else
			var/datum/district_slot/slot = container
			slot.quarantined = FALSE
		TEST_ASSERT(!SSapartments.checkpoint_apartment_save_state(state, TRUE, TRUE, now), "Retained escrow must independently block writes even if a quarantine flag is cleared.")
		TEST_ASSERT_EQUAL(state.checkpoint_failure_reason, APARTMENT_UNLOAD_FAILURE_ESCROW, "The retained escrow registry must remain an independent checkpoint refusal.")
		SSapartments.quarantine_apartment_container(container, APARTMENT_UNLOAD_FAILURE_RUNTIME_DETACH)
		TEST_ASSERT_EQUAL(state.last_fingerprint, fingerprint_before, "Blocked saves must retain the last authenticated fingerprint.")
		TEST_ASSERT_EQUAL(file2text(content_path), content_before, "The authenticated main contents must remain byte-identical after every blocked save route.")
		TEST_ASSERT_EQUAL(file2text("[content_path].savebac"), content_backup_before, "Blocked saves must not rotate the authenticated content backup.")
		TEST_ASSERT_EQUAL(file2text(authority_path), authority_before, "Blocked saves must not advance the authority generation.")
		TEST_ASSERT_EQUAL(file2text("[authority_path].savebac"), authority_backup_before, "Blocked saves must not rotate the authority backup.")
		TEST_ASSERT(dispose_retained_content_escrow(transaction, escrow), "The regression must dispose its retained test escrow after verifying persistence.")
		qdel(transaction)

/datum/unit_test/apartment_unload_transaction_failures
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_unload_transaction_failures/Run()
	install_unload_test_store()
	var/list/failure_modes = list("content_stage", "content_main", "content_readback", "authority_backup", "authority_main", "authority_readback")
	var/list/container_types = list(/datum/turf_reservation/condo, /datum/district_slot)
	for(var/container_type in container_types)
		for(var/failure_mode in failure_modes)
			unload_test_store.failure_mode = null
			var/datum/container = new container_type
			var/list/io_fixture = seed_unload_io_state(container, "[container_type]_[failure_mode]")
			var/datum/apartment_save_state/apartment_unload_io_test/state = io_fixture["state"]
			var/datum/json_database/apartment_authority/apartment_anti_grief_test/database = io_fixture["database"]
			var/list/prior_authority = io_fixture["authority"]
			state.fake_fingerprint = "changed_[failure_mode]"
			state.revision++
			if(findtext(failure_mode, "content_") == 1)
				unload_test_store.failure_mode = failure_mode
			else
				database.failure_mode = copytext(failure_mode, length("authority_") + 1)
			var/datum/apartment_unload_transaction/apartment_lifecycle_test/transaction = new(
				SSapartments,
				state.owner_ckey,
				state.owner_slot_index,
				failure_mode,
				container,
				state.load_generation,
			)
			tracked_unload_transactions |= transaction
			TEST_ASSERT(!transaction.execute(), "A [container_type] [failure_mode] checkpoint failure must abort the destructive transaction.")
			TEST_ASSERT_EQUAL(transaction.failure_reason, APARTMENT_UNLOAD_FAILURE_CHECKPOINT, "A [container_type] [failure_mode] failure must report the typed checkpoint failure.")
			TEST_ASSERT(deep_compare_list(transaction.observed_phases, list("checkpoint")), "A [container_type] [failure_mode] failure must not detach, evacuate, or clear.")
			TEST_ASSERT(!state.unload_in_progress, "A [container_type] [failure_mode] failure must release the unload guard.")
			TEST_ASSERT_EQUAL(SSapartments.active_owned_apartments[state.owner_key], container, "A [container_type] [failure_mode] failure must leave the exact container active.")
			TEST_ASSERT(deep_compare_list(database.get(), prior_authority), "A [container_type] [failure_mode] failure must restore the prior in-memory authority generation.")
			qdel(transaction)
			database.failure_mode = null
			unload_test_store.failure_mode = null

	var/datum/district_slot/concurrent_slot = new
	var/datum/apartment_save_state/apartment_autosave_test/concurrent_state = make_lifecycle_state(concurrent_slot, "concurrent")
	concurrent_state.unload_in_progress = TRUE
	var/datum/apartment_unload_transaction/apartment_lifecycle_test/concurrent = new(
		SSapartments,
		concurrent_state.owner_ckey,
		concurrent_state.owner_slot_index,
		"concurrent",
		concurrent_slot,
		concurrent_state.load_generation,
	)
	TEST_ASSERT(!concurrent.execute(), "A concurrent apartment unload must fail its guard.")
	TEST_ASSERT_EQUAL(concurrent.failure_reason, APARTMENT_UNLOAD_FAILURE_BUSY, "A concurrent unload must report the typed busy failure.")
	TEST_ASSERT_EQUAL(length(concurrent.observed_phases), 0, "A transaction rejected by the guard must run no phases.")
	concurrent_state.unload_in_progress = FALSE
	qdel(concurrent)

	var/datum/district_slot/stale_slot = new
	var/datum/apartment_save_state/apartment_autosave_test/stale_state = make_lifecycle_state(stale_slot, "stale")
	var/datum/apartment_unload_transaction/apartment_lifecycle_test/stale_generation = new(
		SSapartments,
		stale_state.owner_ckey,
		stale_state.owner_slot_index,
		"stale_generation",
		stale_slot,
		stale_state.load_generation + 1,
	)
	TEST_ASSERT(!stale_generation.execute(), "A stale apartment generation must fail before checkpoint or teardown.")
	TEST_ASSERT_EQUAL(stale_generation.failure_reason, APARTMENT_UNLOAD_FAILURE_STALE, "A stale generation must report the typed stale failure.")
	TEST_ASSERT_EQUAL(length(stale_generation.observed_phases), 0, "A stale generation must run no transaction phases.")
	qdel(stale_generation)

	var/datum/district_slot/wrong_container = new
	var/datum/apartment_unload_transaction/apartment_lifecycle_test/stale_container = new(
		SSapartments,
		stale_state.owner_ckey,
		stale_state.owner_slot_index,
		"stale_container",
		wrong_container,
		stale_state.load_generation,
	)
	TEST_ASSERT(!stale_container.execute(), "A stale apartment container must fail before checkpoint or teardown.")
	TEST_ASSERT_EQUAL(stale_container.failure_reason, APARTMENT_UNLOAD_FAILURE_STALE, "A stale container must report the typed stale failure.")
	TEST_ASSERT_EQUAL(length(stale_container.observed_phases), 0, "A stale container must run no transaction phases.")
	qdel(stale_container)
	qdel(wrong_container)

/datum/unit_test/apartment_unload_mutation_gates
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_unload_mutation_gates/Run()
	var/datum/district_slot/slot = new
	var/datum/apartment_save_state/apartment_autosave_test/state = make_lifecycle_state(slot, "mutation_gates")
	var/turf/fixture_turf = run_loc_floor_bottom_left
	var/area/original_area = fixture_turf.loc
	var/area/misc/condo/unit_area = new
	fixture_turf.change_area(original_area, unit_area)
	slot.bottom_left = fixture_turf
	slot.footprint_turfs = list(fixture_turf)
	unit_area.owner_ckey = state.owner_ckey
	unit_area.owner_slot_index = state.owner_slot_index
	unit_area.owning_slot = slot
	var/datum/map_template/condo/template = new
	slot.loaded_template = template

	var/original_type = fixture_turf.type
	var/original_baseturfs = islist(fixture_turf.baseturfs) ? fixture_turf.baseturfs.Copy() : fixture_turf.baseturfs
	fixture_turf = fixture_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/apartment_layout_policy/layout = new(slot, ++SSapartments.next_layout_generation)
	TEST_ASSERT(layout.capture(list(fixture_turf)), "The unload mutation fixture must install a finishable coordinate.")
	fixture_turf = run_loc_floor_bottom_left
	var/datum/apartment_environment/environment = new(slot, unit_area)
	var/obj/machinery/light/small/light = track_atom(new /obj/machinery/light/small(fixture_turf))
	environment.light_refs = list("fixture" = WEAKREF(light))
	environment.pending_gas_preset = "nitrogen"
	state.unload_in_progress = TRUE

	var/obj/apartment_policy_test_node/incoming = track_atom(new /obj/apartment_policy_test_node)
	var/datum/apartment_persistence_result/admission = SSapartments.validate_apartment_admission(incoming, null, fixture_turf)
	TEST_ASSERT_EQUAL(admission.reason, APARTMENT_PERSIST_REASON_UNLOADING, "Live admission must reject before movement while unload is guarded.")
	fixture_turf.ChangeTurf(/turf/open/floor/carpet, list(/turf/open/floor/plating/apartment_structural))
	TEST_ASSERT_EQUAL(fixture_turf.type, /turf/open/floor/plating/apartment_structural, "A finish change must be rejected before ChangeTurf while unload is guarded.")
	TEST_ASSERT(!environment.set_breaker(FALSE), "A serialized breaker mutation must reject during unload.")
	TEST_ASSERT(environment.breaker_on, "A rejected breaker mutation must not change state.")
	TEST_ASSERT(!environment.update_fixture("fixture", list("on" = FALSE)), "A serialized fixture mutation must reject during unload.")
	TEST_ASSERT(!environment.light_settings["fixture"], "A rejected fixture mutation must not change serialized state.")
	var/original_lightswitch = unit_area.lightswitch
	TEST_ASSERT(!environment.set_lights_master(!original_lightswitch), "The master light mutation must reject during unload.")
	TEST_ASSERT_EQUAL(unit_area.lightswitch, original_lightswitch, "A rejected master light mutation must not change area state.")
	TEST_ASSERT(!environment.set_gas_preset("standard"), "The pending gas preset mutation must reject during unload.")
	TEST_ASSERT_EQUAL(environment.pending_gas_preset, "nitrogen", "A rejected pending gas mutation must not change state.")
	var/original_pending_temperature = environment.pending_temperature
	TEST_ASSERT(!environment.set_temperature(original_pending_temperature + APARTMENT_CLIMATE_TEMP_STEP), "The pending temperature mutation must reject during unload.")
	TEST_ASSERT_EQUAL(environment.pending_temperature, original_pending_temperature, "A rejected pending temperature mutation must not change state.")
	TEST_ASSERT(!environment.begin_climate_cycle(), "A serialized climate commit must reject during unload.")
	TEST_ASSERT_EQUAL(environment.gas_preset, "standard", "A rejected climate commit must not change serialized state.")

	state.unload_in_progress = FALSE
	qdel(environment)
	qdel(layout)
	fixture_turf = run_loc_floor_bottom_left
	fixture_turf.ChangeTurf(original_type, original_baseturfs)
	fixture_turf.change_area(unit_area, original_area)
	slot.bottom_left = null
	slot.footprint_turfs = null
	slot.loaded_template = null
	qdel(template)
	qdel(unit_area)

/datum/unit_test/apartment_district_unload_all_or_abort
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_district_unload_all_or_abort/Run()
	install_unload_test_store()
	var/list/first_fixture = make_live_escrow_slot("district_first", /datum/district_slot)
	var/datum/district_slot/first = first_fixture?["slot"]
	TEST_ASSERT(first, "The district all-or-abort fixture must allocate its first governed slot.")
	if(!first)
		return
	var/datum/apartment_save_state/first_state = first_fixture["state"]
	var/list/second_fixture = make_live_escrow_slot("district_second", /datum/district_slot)
	var/datum/district_slot/second = second_fixture?["slot"]
	TEST_ASSERT(second, "The district all-or-abort fixture must allocate its second governed slot.")
	if(!second)
		return
	var/datum/apartment_save_state/second_state = second_fixture["state"]
	SSapartments.mark_apartment_dirty(first, "fixture", 0)
	SSapartments.mark_apartment_dirty(second, "fixture", 0)
	unload_test_store.failure_mode = "content_main"
	var/list/prepared = SSapartments.prepare_district_unload_transactions(list(first, second), "district_test")
	TEST_ASSERT_NULL(prepared, "A failed slot checkpoint must abort the whole district preflight.")
	TEST_ASSERT_EQUAL(SSapartments.active_owned_apartments[first_state.owner_key], first, "A later preflight failure must leave the first slot loaded.")
	TEST_ASSERT_EQUAL(SSapartments.active_owned_apartments[second_state.owner_key], second, "A failed slot must remain loaded.")
	TEST_ASSERT(!first_state.unload_in_progress && !second_state.unload_in_progress, "Aborting district preflight must release every acquired guard.")

	unload_test_store.failure_mode = null
	prepared = SSapartments.prepare_district_unload_transactions(list(first, second), "district_test_success")
	TEST_ASSERT_EQUAL(length(prepared), 2, "A successful district preflight must acquire and checkpoint every owned loaded slot.")
	TEST_ASSERT_EQUAL(SSapartments.active_owned_apartments[first_state.owner_key], first, "Successful preflight alone must not clear the first slot.")
	TEST_ASSERT_EQUAL(SSapartments.active_owned_apartments[second_state.owner_key], second, "Successful preflight alone must not clear the second slot.")
	SSapartments.dispose_apartment_unload_transactions(prepared)
	TEST_ASSERT(!first_state.unload_in_progress && !second_state.unload_in_progress, "Disposing a checkpoint-only district preflight must release both guards without physical mutation.")

#ifdef TESTING
/datum/unit_test/apartment_debug_unload_authorization
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_debug_unload_authorization/Run()
	install_unload_test_store()
	// Backend authorization reaches the real destructive operation. A bare district datum with an empty template
	// has neither a captured shell nor a vacant replacement and cannot represent its successful branch.
	var/datum/turf_reservation/condo/reservation = make_bounded_unload_container(/datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "The debug backend fixture must own a real guarded allocator claim.")
	var/turf/panel_turf = reservation.reserved_turfs[1]
	var/area/misc/condo/unit_area = get_area(panel_turf)
	var/list/io_fixture = seed_unload_io_state(reservation, "debug", /datum/apartment_save_state)
	var/datum/apartment_save_state/state = io_fixture["state"]
	unit_area.owner_ckey = state.owner_ckey
	unit_area.owner_slot_index = state.owner_slot_index
	unit_area.reservation = reservation
	var/obj/structure/apartment_panel/panel = track_atom(new /obj/structure/apartment_panel(panel_turf))
	var/mob/living/carbon/human/consistent/owner = make_minded_human(state.owner_ckey, state.owner_slot_index, panel_turf)
	var/mob/living/carbon/human/consistent/wrong_slot = make_minded_human(state.owner_ckey, state.owner_slot_index + 1, panel_turf)
	var/mob/living/carbon/human/consistent/guest = make_minded_human("ApartmentDebugGuest", state.owner_slot_index, panel_turf)
	var/turf/owner_destination = allocate_safe_evacuation_turf()
	var/turf/wrong_slot_destination = allocate_safe_evacuation_turf()
	var/turf/guest_destination = allocate_safe_evacuation_turf()
	var/debug_destinations_are_valid = owner_destination != wrong_slot_destination \
		&& owner_destination != guest_destination \
		&& wrong_slot_destination != guest_destination \
		&& safe_evacuation_destination_is_valid(reservation, owner_destination) \
		&& safe_evacuation_destination_is_valid(reservation, wrong_slot_destination) \
		&& safe_evacuation_destination_is_valid(reservation, guest_destination)
	TEST_ASSERT(debug_destinations_are_valid, "The debug authorization fixture must use distinct production-safe destinations outside the complete doomed reservation.")
	if(!debug_destinations_are_valid)
		return
	SSapartments.remember_return_location(owner, owner_destination)
	SSapartments.remember_return_location(wrong_slot, wrong_slot_destination)
	SSapartments.remember_return_location(guest, guest_destination)

	var/list/data = panel.ui_data(owner)
	TEST_ASSERT(data["debug_unload_available"], "A TESTING panel must advertise the debug unload only to its slot-aware owner.")
	TEST_ASSERT_NULL(panel.resolve_debug_unload_context(wrong_slot), "The TESTING backend must reject the same ckey on the wrong character slot.")
	TEST_ASSERT_NULL(panel.resolve_debug_unload_context(guest), "The TESTING backend must reject a guest.")
	var/list/context = panel.resolve_debug_unload_context(owner)
	TEST_ASSERT_EQUAL(context?["container"], reservation, "The TESTING backend must derive the exact active container from the panel's own area.")
	TEST_ASSERT_EQUAL(context?["generation"], state.load_generation, "The TESTING backend must derive the active generation from server state.")

	var/datum/tgui/ui = new(owner, panel, "ApartmentPanel", panel.name)
	TEST_ASSERT(panel.ui_act("debug_unload", list("owner_ckey" = "forged", "slot_index" = 999), ui), "The authorized TESTING debug action must ignore browser identity parameters and use server-derived identity.")
	TEST_ASSERT(owner.loc == owner_destination && wrong_slot.loc == wrong_slot_destination && guest.loc == guest_destination, "The TESTING debug unload must evacuate every living occupant to its own remembered safe destination.")
	TEST_ASSERT(!panel.ui_act("debug_unload", list(), ui), "A repeated debug click after unload must be rejected as stale.")
	qdel(ui)
#endif

/datum/unit_test/apartment_debug_unload_normal_build
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_debug_unload_normal_build/Run()
#ifndef TESTING
	var/turf/panel_turf = run_loc_floor_bottom_left
	var/area/original_area = panel_turf.loc
	var/area/misc/condo/unit_area = new
	panel_turf.change_area(original_area, unit_area)
	unit_area.owner_ckey = "normaldebugowner"
	unit_area.owner_slot_index = 6
	var/obj/structure/apartment_panel/panel = track_atom(new /obj/structure/apartment_panel(panel_turf))
	var/mob/living/carbon/human/consistent/owner = make_minded_human(unit_area.owner_ckey, unit_area.owner_slot_index, panel_turf)
	var/datum/tgui/ui = new(owner, panel, "ApartmentPanel", panel.name)
	TEST_ASSERT(!panel.ui_act("debug_unload", list("owner_ckey" = unit_area.owner_ckey, "slot_index" = unit_area.owner_slot_index), ui), "A forged debug_unload action must be unhandled in a normal build.")
	qdel(ui)
	panel_turf.change_area(unit_area, original_area)
	qdel(unit_area)
#endif

/datum/controller/subsystem/districts/apartment_unit_test_base
	dependencies = list()
	ss_flags = SS_NO_INIT | SS_NO_FIRE

/datum/controller/subsystem/districts/apartment_unit_test_base/New()
	return

/datum/controller/subsystem/districts/apartment_lifecycle_test
	parent_type = /datum/controller/subsystem/districts/apartment_unit_test_base
	var/turf/fallback_fixture_turf
	var/failing_preflight_block_id
	var/failing_physical_block_id
	var/fail_evacuation = FALSE
	var/unload_coordinator_attempts = 0
	var/list/observed_unload_phases = list()
	var/list/test_owned_living_arrival_barriers = list()

/datum/controller/subsystem/districts/apartment_lifecycle_test/Destroy()
	for(var/datum/apartment_living_arrival_barrier/barrier as anything in test_owned_living_arrival_barriers)
		if(!barrier || QDELETED(barrier))
			continue
		SSapartments.unresolved_living_arrival_barriers -= barrier
		barrier.release()
		barrier.recovery_only_delete_target = null
		qdel(barrier)
	test_owned_living_arrival_barriers = null
	return ..()

/datum/controller/subsystem/districts/apartment_lifecycle_test/unload_district_block_set(
	datum/district/district,
	list/instances,
	reason,
	datum/district_claim_transition/claim_transition,
)
	unload_coordinator_attempts++
	return ..()

/datum/controller/subsystem/districts/apartment_lifecycle_test/build_district_block_physical_unload_plan(
	datum/district_block_instance/instance,
	datum/district_unload_slot_manifest/slot_manifest,
)
	observed_unload_phases += "preflight:[instance.block_instance_id]"
	if(instance.block_instance_id == failing_preflight_block_id)
		return null
	var/turf/fixture_turf = instance.footprint_turfs?[1]
	if(!fixture_turf)
		fixture_turf = fallback_fixture_turf
	if(!fixture_turf)
		return null
	var/datum/district_block_physical_unload_plan/plan = new
	plan.instance_ref = WEAKREF(instance)
	plan.footprint_turfs = list(fixture_turf)
	plan.slots = list()
	plan.sky_turf_type = /turf/open/district_sky
	return plan

/datum/controller/subsystem/districts/apartment_lifecycle_test/evacuate_district_physical_unload(
	list/block_plans,
	list/content_escrows,
	datum/district_unload_slot_manifest/slot_manifest,
)
	observed_unload_phases += "evacuation"
	if(!slot_manifest || slot_manifest.living_arrival_barrier || slot_manifest.living_arrival_barrier_footprint)
		return FALSE
	var/list/union_footprint = list()
	for(var/datum/district_block_physical_unload_plan/plan as anything in block_plans)
		if(!plan || !length(plan.footprint_turfs))
			return FALSE
		union_footprint |= plan.footprint_turfs
	if(!length(union_footprint))
		return FALSE
	var/datum/apartment_living_arrival_barrier/union_barrier = new(union_footprint)
	test_owned_living_arrival_barriers |= union_barrier
	slot_manifest.living_arrival_barrier = union_barrier
	slot_manifest.living_arrival_barrier_footprint = union_footprint.Copy()
	if(fail_evacuation || !union_barrier.is_intact(slot_manifest.living_arrival_barrier_footprint))
		return FALSE
	if(!union_barrier.seal_after_evacuation(slot_manifest.living_arrival_barrier_footprint))
		return FALSE
	slot_manifest.living_arrival_barrier_sealed = TRUE
	for(var/datum/apartment_content_escrow/content_escrow as anything in content_escrows)
		if(!content_escrow?.seal_living_arrival_barrier())
			return FALSE
	return union_barrier.is_intact(slot_manifest.living_arrival_barrier_footprint, TRUE)

/datum/controller/subsystem/districts/apartment_lifecycle_test/apply_district_block_physical_unload(
	datum/district_block_physical_unload_plan/plan,
	datum/apartment_living_arrival_barrier/living_arrival_barrier,
	list/living_arrival_barrier_footprint,
)
	var/datum/district_block_instance/instance = plan.instance_ref.resolve()
	if(!instance || !length(plan.footprint_turfs) || !living_arrival_barrier \
		|| !living_arrival_barrier.is_intact(living_arrival_barrier_footprint, TRUE) \
		|| !living_arrival_barrier.covers_footprint(plan.footprint_turfs))
		plan.failure_reason = APARTMENT_UNLOAD_FAILURE_PHYSICAL
		return FALSE
	observed_unload_phases += "physical:[instance.block_instance_id]"
	if(instance.block_instance_id == failing_physical_block_id)
		plan.failure_reason = APARTMENT_UNLOAD_FAILURE_PHYSICAL
		return FALSE
	return TRUE

/datum/controller/subsystem/districts/apartment_preload_unload_test
	parent_type = /datum/controller/subsystem/districts/apartment_unit_test_base
	var/datum/district_block_instance/spawn_result
	var/unload_attempted = FALSE

/datum/controller/subsystem/districts/apartment_preload_unload_test/spawn_block_instance(district_id)
	return spawn_result

/datum/controller/subsystem/districts/apartment_preload_unload_test/unload_block_instance(datum/district_block_instance/instance)
	unload_attempted = TRUE
	quarantine_district_unload(districts[instance.district_id], list(instance), APARTMENT_UNLOAD_FAILURE_PHYSICAL)
	return FALSE

/datum/controller/subsystem/districts/apartment_reload_test
	parent_type = /datum/controller/subsystem/districts/apartment_unit_test_base
	var/failing_load_block_id
	var/list/load_attempts = list()

/datum/controller/subsystem/districts/apartment_reload_test/load_block_instance(datum/district_block_instance/instance)
	load_attempts += instance.block_instance_id
	if(instance.block_instance_id == failing_load_block_id)
		return FALSE
	instance.is_loaded = TRUE
	return TRUE

/datum/unit_test/apartment_unload_authority_validation
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_unload_authority_validation/Run()
	install_unload_test_store()
	var/list/cases = list("missing", "corrupt", "owner", "slot", "generation")
	for(var/failure_case in cases)
		var/datum/district_slot/slot = new
		var/datum/apartment_save_state/state
		if(failure_case == "missing")
			state = make_lifecycle_state(slot, "authority_[failure_case]")
		else
			var/list/io_fixture = seed_unload_io_state(slot, "authority_[failure_case]")
			state = io_fixture["state"]
			var/datum/json_database/apartment_authority/apartment_anti_grief_test/database = io_fixture["database"]
			var/list/current_authority = database.get()
			var/list/broken_authority = current_authority.Copy()
			switch(failure_case)
				if("corrupt")
					broken_authority = list("not" = "authority")
				if("owner")
					broken_authority["owner_ckey"] = "somebody_else"
				if("slot")
					broken_authority["owner_slot_index"] = state.owner_slot_index + 1
				if("generation")
					broken_authority["current_generation"]++
			var/datum/json_database_write_result/broken_write = database.replace_and_save(broken_authority)
			TEST_ASSERT(broken_write.success, "The [failure_case] authority fixture must reach disk before unload validation.")
		var/datum/apartment_unload_transaction/apartment_lifecycle_test/transaction = new(
			SSapartments,
			state.owner_ckey,
			state.owner_slot_index,
			"authority_[failure_case]",
			slot,
			state.load_generation,
		)
		TEST_ASSERT(!transaction.execute(), "A clean snapshot with [failure_case] private authority must fail closed.")
		TEST_ASSERT_EQUAL(transaction.failure_reason, APARTMENT_UNLOAD_FAILURE_AUTHORITY, "A [failure_case] entitlement failure must be typed as authority failure.")
		TEST_ASSERT_EQUAL(length(transaction.observed_phases), 0, "Authority must validate before checkpoint or any destructive phase for [failure_case].")
		TEST_ASSERT_EQUAL(SSapartments.active_owned_apartments[state.owner_key], slot, "An authority failure must leave the [failure_case] container active.")
		qdel(transaction)

	var/datum/district_slot/valid_slot = make_bounded_unload_container(/datum/district_slot)
	TEST_ASSERT(valid_slot, "The valid-authority transaction fixture must allocate real governed slot bounds.")
	if(!valid_slot)
		return
	var/list/valid_fixture = seed_unload_io_state(valid_slot, "authority_valid_clean", /datum/apartment_save_state)
	var/datum/apartment_save_state/valid_state = valid_fixture["state"]
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/valid_database = valid_fixture["database"]
	// Unlike the synthetic I/O states, this fixture captures actual structural floor records. Establish that
	// actual clean baseline before measuring unload, rather than comparing it with the seed's empty record.
	TEST_ASSERT(SSapartments.checkpoint_apartment_save_state(valid_state, FALSE, TRUE), "The clean-unload fixture must commit its actual governed geometry before measurement.")
	unload_test_store.content_main_write_attempts = 0
	var/list/valid_authority = SSapartments.get_apartment_authority(valid_state.owner_ckey, valid_state.owner_slot_index)
	TEST_ASSERT_EQUAL(valid_database.get_load_status(), JSON_DB_LOAD_NEW, "A same-process first commit must retain its construction-time NEW provenance.")
	TEST_ASSERT(valid_authority, "The valid-clean fixture must resolve its private authority.")
	TEST_ASSERT_EQUAL(SSdistricts.get_slot_for_owner(valid_state.owner_ckey, valid_state.owner_slot_index), valid_slot, "The valid-clean fixture must resolve the exact assigned district slot.")
	TEST_ASSERT(SSapartments.authority_matches_district_assignment(valid_authority), "The valid-clean fixture authority must agree with the district ledger.")
	var/datum/apartment_content_store_result/valid_current = unload_test_store.load_authenticated(valid_state.owner_ckey, valid_state.owner_slot_index, valid_database)
	TEST_ASSERT(valid_current.success && !valid_current.recovered_previous, "The valid-clean fixture must authenticate its declared current main generation.")
	TEST_ASSERT(SSapartments.validate_apartment_unload_authority(valid_state.owner_ckey, valid_state.owner_slot_index, valid_slot), "The valid-clean fixture must satisfy container-bound authority validation.")
	var/datum/apartment_unload_transaction/apartment_lifecycle_test/valid_transaction = new(SSapartments, valid_state.owner_ckey, valid_state.owner_slot_index, "authority_valid_clean", valid_slot, valid_state.load_generation)
	tracked_unload_transactions |= valid_transaction
	TEST_ASSERT(valid_transaction.execute(TRUE), "A clean current-main-authenticated apartment must unload successfully: [valid_transaction.failure_reason]; phases=[valid_transaction.observed_phases.Join(",")].")
	TEST_ASSERT_EQUAL(unload_test_store.content_main_write_attempts, 0, "A clean authenticated unload must write no new content generation.")
	qdel(valid_transaction)

	var/datum/district_slot/recovery_slot = new
	var/list/recovery_fixture = seed_unload_io_state(recovery_slot, "authority_recovered_previous")
	var/datum/apartment_save_state/apartment_unload_io_test/recovery_state = recovery_fixture["state"]
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/recovery_database = recovery_fixture["database"]
	var/list/current_recovery_authority = recovery_database.get()
	var/list/recovery_authority = current_recovery_authority.Copy()
	var/datum/apartment_content_store_result/second_generation = unload_test_store.commit(recovery_state.owner_ckey, recovery_state.owner_slot_index, recovery_database, recovery_authority, list("objects" = list(), "turfs" = list(), APARTMENT_RECORD_ENVIRONMENT = list()))
	TEST_ASSERT(second_generation.success, "The recovered-previous fixture must establish two authenticated generations.")
	rustg_file_write("{\"tampered\":true}", unload_test_store.content_path(recovery_state.owner_ckey, recovery_state.owner_slot_index))
	var/datum/apartment_unload_transaction/apartment_lifecycle_test/recovered_transaction = new(SSapartments, recovery_state.owner_ckey, recovery_state.owner_slot_index, "authority_recovered_previous", recovery_slot, recovery_state.load_generation)
	TEST_ASSERT(!recovered_transaction.execute(), "An authenticated backup must not authorize destructive unload when the declared current main is corrupt.")
	TEST_ASSERT_EQUAL(recovered_transaction.failure_reason, APARTMENT_UNLOAD_FAILURE_AUTHORITY, "Recovered-previous validation must fail as an authority error.")
	TEST_ASSERT_EQUAL(length(recovered_transaction.observed_phases), 0, "Recovered-previous validation must fail before checkpoint or teardown.")
	qdel(recovered_transaction)

	var/datum/district_slot/bound_district_slot = new
	var/list/bound_district_fixture = seed_unload_io_state(bound_district_slot, "authority_bound_district")
	var/datum/apartment_save_state/bound_district_state = bound_district_fixture["state"]
	var/datum/turf_reservation/condo/wrong_legacy_container = new
	tracked_reservations |= wrong_legacy_container
	TEST_ASSERT(!SSapartments.validate_apartment_unload_authority(bound_district_state.owner_ckey, bound_district_state.owner_slot_index, wrong_legacy_container), "District authority must not authorize a legacy reservation container.")

	var/datum/turf_reservation/condo/bound_legacy_reservation = new
	var/list/bound_legacy_fixture = seed_unload_io_state(bound_legacy_reservation, "authority_bound_legacy")
	var/datum/apartment_save_state/bound_legacy_state = bound_legacy_fixture["state"]
	var/datum/district_slot/wrong_district_container = new
	TEST_ASSERT(!SSapartments.validate_apartment_unload_authority(bound_legacy_state.owner_ckey, bound_legacy_state.owner_slot_index, wrong_district_container), "Legacy authority must not authorize a district slot container.")
	qdel(wrong_district_container)

/datum/unit_test/apartment_shutdown_authority_policy
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_shutdown_authority_policy/Run()
	install_unload_test_store()
	var/datum/turf_reservation/condo/valid_reservation = new
	tracked_reservations |= valid_reservation
	var/list/valid_fixture = seed_unload_io_state(valid_reservation, "shutdown_valid")
	var/datum/apartment_save_state/valid_state = valid_fixture["state"]
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/valid_database = valid_fixture["database"]
	valid_database.main_write_attempts = 0
	TEST_ASSERT(SSapartments.save_authority_database_for_shutdown(valid_state.owner_key, valid_database), "Shutdown must synchronously retain a valid committed authority shard, including same-process NEW provenance.")
	TEST_ASSERT_EQUAL(valid_database.main_write_attempts, 1, "A valid committed authority shard must receive exactly one synchronous shutdown write.")
	TEST_ASSERT(SSapartments.get_apartment_authority(valid_state.owner_ckey, valid_state.owner_slot_index), "The shutdown write must preserve a valid owner-bound authority shard.")

	var/pristine_path = unload_test_store.authority_path("shutdownpristine", 1)
	tracked_unload_paths |= pristine_path
	fdel(pristine_path)
	fdel("[pristine_path].savebac")
	var/datum/apartment_json_test_probe/pristine_probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/pristine_database = new(pristine_path, 1024 * 1024, pristine_probe)
	tracked_unload_databases |= pristine_database
	TEST_ASSERT_EQUAL(pristine_database.get_load_status(), JSON_DB_LOAD_NEW, "The pristine shutdown fixture must begin as an uncommitted NEW shard.")
	TEST_ASSERT(SSapartments.save_authority_database_for_shutdown("shutdownpristine::1", pristine_database), "Shutdown must treat a pristine NEW lookup shard as a successful no-op.")
	TEST_ASSERT_EQUAL(pristine_database.main_write_attempts, 0, "Shutdown must not create an authority file for a read-only lookup of an unowned slot.")
	TEST_ASSERT(!fexists(pristine_path), "A pristine NEW authority shard must remain absent after shutdown.")

	var/invalid_path = unload_test_store.authority_path("shutdowninvalid", 2)
	tracked_unload_paths |= invalid_path
	fdel(invalid_path)
	fdel("[invalid_path].savebac")
	var/invalid_bytes = "{definitely-not-json"
	rustg_file_write(invalid_bytes, invalid_path)
	var/datum/apartment_json_test_probe/invalid_probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/invalid_database = new(invalid_path, 1024 * 1024, invalid_probe)
	tracked_unload_databases |= invalid_database
	TEST_ASSERT_EQUAL(invalid_database.get_load_status(), JSON_DB_LOAD_INVALID, "The tampered shutdown fixture must load as INVALID.")
	TEST_ASSERT(!SSapartments.save_authority_database_for_shutdown("shutdowninvalid::2", invalid_database), "Shutdown must fail closed for an INVALID private authority shard.")
	TEST_ASSERT_EQUAL(invalid_database.main_write_attempts, 0, "Shutdown must not overwrite an INVALID private authority shard.")
	TEST_ASSERT_EQUAL(file2text(invalid_path), invalid_bytes, "Shutdown must preserve corrupt private-authority bytes as tamper evidence.")

	var/malformed_path = unload_test_store.authority_path("shutdownmalformed", 3)
	tracked_unload_paths |= malformed_path
	fdel(malformed_path)
	fdel("[malformed_path].savebac")
	var/malformed_bytes = "{}"
	rustg_file_write(malformed_bytes, malformed_path)
	var/list/valid_authority_record = valid_fixture["authority"]
	var/list/recoverable_authority = valid_authority_record.Copy()
	recoverable_authority["owner_ckey"] = "shutdownmalformed"
	recoverable_authority["owner_slot_index"] = 3
	var/list/recoverable_owner = unload_test_store.normalized_owner("shutdownmalformed", 3)
	TEST_ASSERT(unload_test_store.is_valid_authority(recoverable_authority, recoverable_owner), "The schema-invalid main fixture must have a schema-valid owner-bound recovery document.")
	var/recoverable_backup_bytes = json_encode(recoverable_authority, JSON_PRETTY_PRINT)
	rustg_file_write(recoverable_backup_bytes, "[malformed_path].savebac")
	var/datum/apartment_json_test_probe/malformed_probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/malformed_database = new(malformed_path, 1024 * 1024, malformed_probe)
	tracked_unload_databases |= malformed_database
	TEST_ASSERT_EQUAL(malformed_database.get_load_status(), JSON_DB_LOAD_MAIN, "The malformed-authority fixture must distinguish valid JSON provenance from valid authority.")
	TEST_ASSERT(!SSapartments.save_authority_database_for_shutdown("shutdownmalformed::3", malformed_database), "Shutdown must fail closed for structurally invalid authority even when its JSON decoded.")
	TEST_ASSERT_EQUAL(malformed_database.main_write_attempts, 0, "Shutdown must not rewrite a structurally invalid authority shard.")
	TEST_ASSERT_EQUAL(file2text(malformed_path), malformed_bytes, "Shutdown must preserve malformed authority bytes for diagnosis.")
	TEST_ASSERT_EQUAL(file2text("[malformed_path].savebac"), recoverable_backup_bytes, "Shutdown must not rotate a schema-invalid main over a recoverable authority backup.")

/datum/unit_test/apartment_authority_district_write_gates
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_authority_district_write_gates/Run()
	install_unload_test_store()
	var/datum/district_slot/slot = new
	var/list/fixture = seed_unload_io_state(slot, "district_write_gate")
	var/datum/apartment_save_state/state = fixture["state"]
	var/list/authority = fixture["authority"]
	SSdistricts.slots_by_owner -= state.owner_key
	unload_test_store.content_main_write_attempts = 0
	var/datum/apartment_content_store_result/rejected_commit = SSapartments.commit_apartment_content_result(state.owner_ckey, state.owner_slot_index, list("objects" = list(), "turfs" = list(), APARTMENT_RECORD_ENVIRONMENT = list()))
	TEST_ASSERT(!rejected_commit.success, "A missing district assignment must block content overwrite even when private authority is otherwise valid.")
	qdel(rejected_commit)
	TEST_ASSERT_EQUAL(unload_test_store.content_main_write_attempts, 0, "District-ledger mismatch must fail before any content write.")
	SSdistricts.slots_by_owner[state.owner_key] = slot
	slot.owner_slot_index = state.owner_slot_index + 1
	TEST_ASSERT(!SSapartments.authority_matches_district_assignment(authority), "The district lookup value must carry the same owner identity as its map key and private authority.")
	slot.owner_slot_index = state.owner_slot_index
	var/datum/district_slot/deleted_slot = new
	SSdistricts.slots_by_owner[state.owner_key] = deleted_slot
	qdel(deleted_slot)
	TEST_ASSERT(QDELETED(deleted_slot), "The deleted-slot fixture must retain a QDELETED map value for the authority guard.")
	TEST_ASSERT(!SSapartments.authority_matches_district_assignment(authority), "A QDELETED district slot retained in the owner lookup must fail closed rather than runtime during authority validation.")
	SSdistricts.slots_by_owner[state.owner_key] = slot
	var/datum/district_block_instance/bound_block = slot.block_instance
	slot.block_instance = null
	TEST_ASSERT(!SSapartments.authority_matches_district_assignment(authority), "A partial live district slot with no block identity must fail closed rather than runtime during authority validation.")
	slot.block_instance = bound_block
	var/datum/district_block_instance/deleted_block = new
	slot.block_instance = deleted_block
	qdel(deleted_block)
	TEST_ASSERT(QDELETED(deleted_block), "The deleted-block fixture must leave the owner slot pointing at a QDELETED block.")
	TEST_ASSERT(!SSapartments.authority_matches_district_assignment(authority), "A district slot pointing at a QDELETED block must fail closed before consulting its destroyed registry fields.")
	slot.block_instance = bound_block
	SSdistricts.block_instances -= bound_block.block_instance_id
	TEST_ASSERT(!SSapartments.authority_matches_district_assignment(authority), "A district slot whose block is absent from the live registry must not authenticate.")
	SSdistricts.block_instances[bound_block.block_instance_id] = bound_block

	var/template_key
	for(var/candidate_key in SScondos.condo_templates)
		var/datum/map_template/condo/candidate = SScondos.condo_templates[candidate_key]
		if(candidate.purchasable)
			template_key = candidate_key
			break
	TEST_ASSERT(template_key, "The stale-assignment purchase fixture requires one registered purchasable apartment template.")
	if(template_key)
		var/purchase_ckey = "staleassignmentpurchase"
		var/purchase_slot_index = 4
		var/purchase_key = SSapartments.owner_key(purchase_ckey, purchase_slot_index)
		var/datum/district_slot/stale_assignment = new
		stale_assignment.owner_ckey = purchase_ckey
		stale_assignment.owner_slot_index = purchase_slot_index
		tracked_slots |= stale_assignment
		install_tracked_registry_entry(tracked_owner_registry_entries, SSdistricts.slots_by_owner, purchase_key, stale_assignment)
		track_current_registry_entry(tracked_authority_registry_entries, SSapartments.authority_registries, purchase_key)
		var/authority_path = unload_test_store.authority_path(purchase_ckey, purchase_slot_index)
		var/content_path = unload_test_store.content_path(purchase_ckey, purchase_slot_index)
		tracked_unload_paths |= authority_path
		tracked_unload_paths |= content_path
		fdel(authority_path)
		fdel("[authority_path].savebac")
		fdel(content_path)
		fdel("[content_path].savebac")
		TEST_ASSERT(!SSapartments.create_apartment_entitlement(purchase_ckey, purchase_slot_index, "Stale Assignment", template_key, null), "A legacy purchase must reject an owner who already has a district assignment.")
		var/list/purchase_authority_entry = track_current_registry_entry(tracked_authority_registry_entries, SSapartments.authority_registries, purchase_key)
		var/datum/json_database/apartment_authority/purchase_database = SSapartments.authority_registries[purchase_key]
		if(purchase_database && purchase_database != purchase_authority_entry["old_value"])
			tracked_unload_databases |= purchase_database
		TEST_ASSERT(!fexists(authority_path) && !fexists(content_path), "A rejected stale-assignment purchase must write neither private authority nor content.")


/datum/controller/subsystem/districts/apartment_claim_test
	parent_type = /datum/controller/subsystem/districts/apartment_unit_test_base
	var/registry_write_count = 0
	var/last_registry_owner_ckey

/datum/controller/subsystem/districts/apartment_claim_test/write_unit_to_registry(datum/district_slot/slot)
	registry_write_count++
	last_registry_owner_ckey = slot.owner_ckey

/datum/controller/subsystem/districts/apartment_claim_test/maybe_top_up_district(district_id, prospective_vacant_count)
	return TRUE

/datum/controller/subsystem/districts/apartment_claim_topup_failure_test
	parent_type = /datum/controller/subsystem/districts/apartment_claim_test

/datum/controller/subsystem/districts/apartment_claim_topup_failure_test/maybe_top_up_district(district_id, prospective_vacant_count)
	var/datum/district/district = districts[district_id]
	district.quarantined = TRUE
	district.quarantine_reason = "unit_test_top_up_failure"
	return FALSE

/// Owns the exceptional cleanup needed by tests which deliberately leave a secure district reservation quarantined.
/// Production must retain that evidence; test teardown may release or, as a last resort, reset only claims it created.
/datum/unit_test/apartment_district_failed_load_cleanup
	abstract_type = /datum/unit_test/apartment_district_failed_load_cleanup
	parent_type = /datum/unit_test/apartment_lifecycle
	var/list/test_owned_district_reservations

/datum/unit_test/apartment_district_failed_load_cleanup/New()
	test_owned_district_reservations = list()
	return ..()

/datum/unit_test/apartment_district_failed_load_cleanup/proc/track_test_district_reservation(datum/turf_reservation/district_block/reservation)
	if(reservation && !QDELETED(reservation))
		test_owned_district_reservations |= reservation
	return reservation

/datum/unit_test/apartment_district_failed_load_cleanup/proc/dispose_test_district_reservation(datum/turf_reservation/district_block/reservation)
	if(!reservation || QDELETED(reservation))
		return TRUE
	var/datum/apartment_living_arrival_barrier/retained_barrier = reservation.server_release_clear_guard
	if(retained_barrier)
		retained_barrier.release()
		retained_barrier.recovery_only_delete_target = null
		qdel(retained_barrier)
		reservation.server_release_clear_guard = null
	reservation.quarantined = FALSE
	reservation.quarantine_reason = null
	if(release_and_qdel_turf_reservation(reservation))
		return TRUE

	// The production failure has already been asserted. Reset only this test-owned claim so it cannot poison the
	// shared allocator; qdel occurs only after every live claim list and exact used-turf entry have been removed.
	retained_barrier = reservation.server_release_clear_guard
	if(retained_barrier && !QDELETED(retained_barrier))
		retained_barrier.release()
		retained_barrier.recovery_only_delete_target = null
		qdel(retained_barrier)
	reservation.server_release_clear_guard = null
	var/list/turf/frozen_union = list()
	frozen_union += reservation.reserved_turfs
	frozen_union += reservation.cordon_turfs
	for(var/turf/claimed_turf as anything in frozen_union)
		if(SSmapping.used_turfs[claimed_turf] == reservation)
			SSmapping.used_turfs -= claimed_turf
		SSmapping.normalize_reservation_turf(claimed_turf)
	reservation.reserved_turfs.Cut()
	reservation.cordon_turfs.Cut()
	reservation.pre_cordon_turfs.Cut()
	reservation.bottom_left_turfs.Cut()
	reservation.top_right_turfs.Cut()
	reservation.quarantined = FALSE
	reservation.quarantine_reason = null
	qdel(reservation)
	return QDELETED(reservation)

/datum/unit_test/apartment_district_failed_load_cleanup/Destroy()
	for(var/datum/turf_reservation/district_block/reservation as anything in test_owned_district_reservations)
		dispose_test_district_reservation(reservation)
	test_owned_district_reservations = null
	return ..()

/datum/map_template/district_block/apartment_claim_topup_test
	name = "Apartment claim top-up test block"
	width = 1
	height = 1
	depth = 1

/// Uses the production maybe_top_up_district() and spawn_block_instance() paths. Only the expensive block load is
/// controlled so a timer can deterministically interleave public ownership operations with the real top-up.
/datum/controller/subsystem/districts/apartment_claim_yield_test
	parent_type = /datum/controller/subsystem/districts/apartment_unit_test_base
	var/datum/callback/during_first_load
	var/fail_first_load = FALSE
	var/topup_load_count = 0
	var/registry_write_count = 0
	var/last_registry_owner_ckey

/datum/controller/subsystem/districts/apartment_claim_yield_test/load_block_instance(datum/district_block_instance/instance)
	topup_load_count++
	if(topup_load_count == 1)
		if(during_first_load)
			addtimer(during_first_load, 1)
		sleep(2)
	if(fail_first_load && topup_load_count == 1)
		quarantine_district_unload(districts[instance.district_id], list(instance), APARTMENT_UNLOAD_FAILURE_PHYSICAL)
		return FALSE
	instance.is_loaded = TRUE
	return TRUE

/datum/controller/subsystem/districts/apartment_claim_yield_test/maybe_top_up_district(district_id, prospective_vacant_count)
	// The first call remains the production maybe_top_up -> spawn path. A vulnerable nested competitor must not
	// allocate another real reservation merely to prove that the missing claim lock admitted it.
	if(topup_load_count)
		return TRUE
	return ..()

/datum/controller/subsystem/districts/apartment_claim_yield_test/write_unit_to_registry(datum/district_slot/slot)
	registry_write_count++
	last_registry_owner_ckey = slot.owner_ckey

/datum/controller/subsystem/districts/apartment_claim_concurrency_test
	parent_type = /datum/controller/subsystem/districts/apartment_unit_test_base
	var/datum/callback/during_topup
	var/topup_load_count = 0
	var/registry_write_count = 0
	var/last_registry_owner_ckey

/datum/controller/subsystem/districts/apartment_claim_concurrency_test/maybe_top_up_district(district_id, prospective_vacant_count)
	topup_load_count++
	if(topup_load_count == 1 && during_topup)
		// Apartment entitlement APIs resolve through the live subsystem. Mirror the exact synthetic token into that
		// boundary before invoking them; production claims already originate there and need no such bridge.
		for(var/transition_owner_key in claim_transitions_by_owner)
			SSdistricts.claim_transitions_by_owner[transition_owner_key] = claim_transitions_by_owner[transition_owner_key]
		// Invoke re-entrantly while the production claim token is held, then retain a real yield before publication.
		// This is deterministic under focused CI and exercises the same public entry points a scheduled callback uses.
		during_topup.Invoke()
		sleep(1)
	return TRUE

/datum/controller/subsystem/districts/apartment_claim_concurrency_test/write_unit_to_registry(datum/district_slot/slot)
	registry_write_count++
	last_registry_owner_ckey = slot.owner_ckey

/// Exercises the real claim -> top-up -> exact-capability unload coordinator while replacing only the expensive
/// reservation/template-load seam with one already-constructed fresh block and its complete runtime registry graph.
/datum/controller/subsystem/districts/apartment_claim_top_up_capability_test
	parent_type = /datum/controller/subsystem/districts/apartment_lifecycle_test
	var/datum/district_block_instance/synthetic_spawn_result
	var/datum/callback/during_plan_build
	var/spawn_count = 0
	var/registry_write_count = 0
	var/datum/district_claim_transition/observed_claim_transition
	var/datum/district_block_instance/observed_top_up_instance
	var/observed_claim_transition_was_authorized = FALSE

/datum/controller/subsystem/districts/apartment_claim_top_up_capability_test/spawn_block_instance(district_id)
	var/datum/district/district = districts[district_id]
	var/datum/district_block_instance/instance = synthetic_spawn_result
	if(spawn_count || !district || !instance || instance.district_id != district_id \
		|| !instance.block_instance_id || block_instances[instance.block_instance_id] \
		|| (instance.block_instance_id in district.block_instance_ids))
		return null
	spawn_count++
	block_instances[instance.block_instance_id] = instance
	if(!islist(blocks_by_building_number[district_id]))
		blocks_by_building_number[district_id] = list()
	blocks_by_building_number[district_id]["[instance.building_number]"] = instance
	district.block_instance_ids += instance.block_instance_id
	for(var/local_index in instance.slots)
		district.total_units++
		district.vacant_count++
	instance.is_loaded = TRUE
	return instance

/datum/controller/subsystem/districts/apartment_claim_top_up_capability_test/unload_district_block_set(
	datum/district/district,
	list/instances,
	reason,
	datum/district_claim_transition/claim_transition,
)
	observed_claim_transition = claim_transition
	observed_top_up_instance = instances?[1]
	observed_claim_transition_was_authorized = is_claim_top_up_unload_authorized(claim_transition, district, observed_top_up_instance)
	return ..()

/datum/controller/subsystem/districts/apartment_claim_top_up_capability_test/build_district_block_physical_unload_plan(
	datum/district_block_instance/instance,
	datum/district_unload_slot_manifest/slot_manifest,
)
	var/datum/district_block_physical_unload_plan/plan = ..(instance, slot_manifest)
	if(!plan || !during_plan_build)
		return plan
	var/datum/callback/pending_callback = during_plan_build
	during_plan_build = null
	addtimer(pending_callback, 1)
	sleep(2)
	return plan

/datum/controller/subsystem/districts/apartment_claim_top_up_capability_test/write_unit_to_registry(datum/district_slot/slot)
	registry_write_count++

/datum/unit_test/apartment_district_duplicate_claim
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_district_duplicate_claim/Run()
	var/datum/controller/subsystem/districts/apartment_claim_test/test_districts = new
	var/datum/district/district = new
	district.district_id = "duplicate_claim"
	district.vacant_count = 1
	var/datum/district_block_instance/block_instance = new
	block_instance.district_id = district.district_id
	block_instance.building_number = 1
	var/datum/district_slot/existing = new
	existing.block_instance = block_instance
	existing.slot_index = 1
	existing.unit_number = 1
	existing.owner_ckey = "duplicateowner"
	existing.owner_slot_index = 5
	var/datum/district_slot/target = new
	target.block_instance = block_instance
	target.slot_index = 2
	target.unit_number = 2
	block_instance.slots = list("1" = existing, "2" = target)
	test_districts.districts[district.district_id] = district
	test_districts.blocks_by_building_number[district.district_id] = list("1" = block_instance)
	var/key = test_districts.owner_key(existing.owner_ckey, existing.owner_slot_index)
	test_districts.slots_by_owner[key] = existing
	TEST_ASSERT_NULL(test_districts.claim_specific_unit(district.district_id, 1, 2, "DuplicateOwner", 5, "Duplicate Owner"), "A district owner mapping must prevent a second unit claim even when the target is vacant.")
	TEST_ASSERT_EQUAL(test_districts.slots_by_owner[key], existing, "A rejected duplicate claim must preserve the original owner mapping.")
	TEST_ASSERT_NULL(target.owner_ckey, "A rejected duplicate claim must leave the target unit vacant.")
	TEST_ASSERT_EQUAL(district.vacant_count, 1, "A rejected duplicate claim must not alter district vacancy accounting.")
	qdel(target)
	qdel(existing)
	qdel(block_instance)
	qdel(district)
	qdel(test_districts)

/datum/unit_test/apartment_public_ownership_transition_gates
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_public_ownership_transition_gates/Run()
	install_unload_test_store()
	var/template_key
	for(var/candidate_key in SScondos.condo_templates)
		var/datum/map_template/condo/candidate = SScondos.condo_templates[candidate_key]
		if(candidate.purchasable)
			template_key = candidate_key
			break
	TEST_ASSERT(template_key, "The public ownership-gate fixture requires one server-configured purchasable template.")
	if(!template_key)
		return

	var/prospective_ckey = "transitioncreate"
	var/prospective_slot = 31
	var/prospective_key = SSapartments.owner_key(prospective_ckey, prospective_slot)
	SSapartments.reservations_loading[prospective_key] = TRUE
	TEST_ASSERT(!SSapartments.create_apartment_entitlement(prospective_ckey, prospective_slot, "Transition Create", template_key, null), "The public entitlement path must reject creation while the owner's physical load transition is active.")
	TEST_ASSERT_NULL(SSapartments.authority_registries[prospective_key], "A transition-gated create must not instantiate or publish an authority shard.")
	SSapartments.reservations_loading -= prospective_key

	var/datum/turf_reservation/condo/sale_reservation = new
	tracked_reservations |= sale_reservation
	var/list/sale_fixture = seed_unload_io_state(sale_reservation, "public_sale_transition")
	var/datum/apartment_save_state/sale_state = sale_fixture["state"]
	SSapartments.active_owned_apartments -= sale_state.owner_key
	sale_reservation.apartment_save_state = null
	tracked_states -= sale_state
	qdel(sale_state)
	TEST_ASSERT(SSapartments.validate_apartment_unload_authority(sale_fixture["authority"]["owner_ckey"], sale_fixture["authority"]["owner_slot_index"]), "The sale gate fixture must begin as a valid unloaded authority that would otherwise authorize sale.")
	var/sale_key = SSapartments.owner_key(sale_fixture["authority"]["owner_ckey"], sale_fixture["authority"]["owner_slot_index"])
	SSapartments.reservations_loading[sale_key] = TRUE
	TEST_ASSERT(!SSapartments.save_loaded_apartment_for_sale(sale_fixture["authority"]["owner_ckey"], sale_fixture["authority"]["owner_slot_index"]), "The public sale checkpoint must reject a valid unloaded owner while its load transition is active.")
	TEST_ASSERT(SSapartments.authority_registries[sale_key] == sale_fixture["database"], "A transition-rejected unloaded sale must preserve the exact private authority database.")
	SSapartments.reservations_loading -= sale_key

	var/datum/turf_reservation/condo/delete_reservation = new
	tracked_reservations |= delete_reservation
	var/list/delete_fixture = seed_unload_io_state(delete_reservation, "public_delete_transition")
	var/datum/apartment_save_state/delete_state = delete_fixture["state"]
	SSapartments.active_owned_apartments -= delete_state.owner_key
	delete_reservation.apartment_save_state = null
	tracked_states -= delete_state
	qdel(delete_state)
	var/delete_authority_path = unload_test_store.authority_path(delete_fixture["authority"]["owner_ckey"], delete_fixture["authority"]["owner_slot_index"])
	var/delete_content_path = unload_test_store.content_path(delete_fixture["authority"]["owner_ckey"], delete_fixture["authority"]["owner_slot_index"])
	var/delete_authority_bytes = file2text(delete_authority_path)
	var/delete_content_bytes = file2text(delete_content_path)
	TEST_ASSERT(length(delete_authority_bytes) && length(delete_content_bytes), "The delete gate fixture must begin with valid on-disk authority and authenticated content bytes.")
	var/delete_key = SSapartments.owner_key(delete_fixture["authority"]["owner_ckey"], delete_fixture["authority"]["owner_slot_index"])
	SSapartments.reservations_loading[delete_key] = TRUE
	TEST_ASSERT(!SSapartments.delete_apartment_record(delete_fixture["authority"]["owner_ckey"], delete_fixture["authority"]["owner_slot_index"]), "The public authority deletion path must reject valid bytes while the owner's load transition is active.")
	TEST_ASSERT_EQUAL(file2text(delete_authority_path), delete_authority_bytes, "A transition-rejected delete must preserve authority bytes exactly.")
	TEST_ASSERT_EQUAL(file2text(delete_content_path), delete_content_bytes, "A transition-rejected delete must preserve content bytes exactly.")
	SSapartments.reservations_loading -= delete_key


/datum/unit_test/apartment_claim_admission_gates
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_claim_admission_gates/Run()
	var/owner_ckey = "admissionowner"
	var/owner_slot_index = 8
	var/list/gate_cases = list(
		"slot loading",
		"slot unload",
		"slot quarantine",
		"block loading",
		"district loading",
		"district unloading",
		"district quarantine",
	)
	for(var/gate_case in gate_cases)
		var/datum/controller/subsystem/districts/apartment_claim_test/test_districts = new
		var/datum/district/district = new
		district.district_id = "claim_admission_[ckey(gate_case)]"
		district.vacant_count = 1
		var/datum/district_block_instance/block_instance = new
		block_instance.district_id = district.district_id
		block_instance.building_number = 1
		var/datum/district_slot/claim_slot = new
		claim_slot.block_instance = block_instance
		claim_slot.slot_index = 1
		claim_slot.unit_number = 1
		var/datum/district_slot/release_slot = new
		release_slot.block_instance = block_instance
		release_slot.slot_index = 2
		release_slot.unit_number = 2
		release_slot.owner_ckey = "releaseowner"
		release_slot.owner_slot_index = 12
		block_instance.slots = list("1" = claim_slot, "2" = release_slot)
		test_districts.districts[district.district_id] = district
		test_districts.blocks_by_building_number[district.district_id] = list("1" = block_instance)
		var/claim_owner_key = test_districts.owner_key(owner_ckey, owner_slot_index)
		var/release_owner_key = test_districts.owner_key(release_slot.owner_ckey, release_slot.owner_slot_index)
		test_districts.slots_by_owner[release_owner_key] = release_slot
		switch(gate_case)
			if("slot loading")
				claim_slot.is_loading = TRUE
				release_slot.is_loading = TRUE
			if("slot unload")
				claim_slot.unload_in_progress = TRUE
				release_slot.unload_in_progress = TRUE
			if("slot quarantine")
				claim_slot.quarantined = TRUE
				release_slot.quarantined = TRUE
			if("block loading")
				block_instance.is_loading = TRUE
			if("district loading")
				district.is_loading = TRUE
			if("district unloading")
				district.is_unloading = TRUE
			if("district quarantine")
				district.quarantined = TRUE
		TEST_ASSERT_NULL(test_districts.claim_specific_unit(district.district_id, 1, 1, owner_ckey, owner_slot_index, "Admission Owner"), "A public claim must reject the fresh non-vacuous [gate_case] fixture before provisional ownership.")
		TEST_ASSERT(!test_districts.release_slot(release_slot.owner_ckey, release_slot.owner_slot_index), "A public release must reject the fresh non-vacuous [gate_case] fixture before ownership mutation.")
		TEST_ASSERT_NULL(claim_slot.owner_ckey, "A [gate_case] claim rejection must leave the target slot vacant.")
		TEST_ASSERT_NULL(test_districts.slots_by_owner[claim_owner_key], "A [gate_case] claim rejection must not publish an owner lookup.")
		TEST_ASSERT_EQUAL(test_districts.slots_by_owner[release_owner_key], release_slot, "A [gate_case] release rejection must preserve the existing owner lookup.")
		TEST_ASSERT_EQUAL(release_slot.owner_ckey, "releaseowner", "A [gate_case] release rejection must preserve exact slot ownership.")
		TEST_ASSERT_EQUAL(district.vacant_count, 1, "A [gate_case] rejection must not change vacancy accounting.")
		TEST_ASSERT_EQUAL(test_districts.registry_write_count, 0, "A [gate_case] claim/release rejection must perform zero registry writes.")
		test_districts.slots_by_owner -= release_owner_key
		qdel(claim_slot)
		qdel(release_slot)
		qdel(block_instance)
		qdel(district)
		qdel(test_districts)

	var/datum/controller/subsystem/districts/apartment_claim_test/clear_districts = new
	var/datum/district/clear_district = new
	clear_district.district_id = "claim_admission_clear"
	clear_district.vacant_count = 1
	var/datum/district_block_instance/clear_block = new
	clear_block.district_id = clear_district.district_id
	clear_block.block_instance_id = "claim_admission_clear_1"
	clear_block.building_number = 1
	var/datum/district_slot/clear_slot = new
	clear_slot.block_instance = clear_block
	clear_slot.slot_index = 1
	clear_slot.unit_number = 1
	clear_block.slots = list("1" = clear_slot)
	clear_district.block_instance_ids = list(clear_block.block_instance_id)
	clear_districts.districts[clear_district.district_id] = clear_district
	clear_districts.block_instances[clear_block.block_instance_id] = clear_block
	clear_districts.blocks_by_building_number[clear_district.district_id] = list("1" = clear_block)
	var/clear_owner_key = clear_districts.owner_key(owner_ckey, owner_slot_index)
	track_current_registry_entry(tracked_owner_registry_entries, SSdistricts.slots_by_owner, clear_owner_key)
	track_current_registry_entry(tracked_authority_registry_entries, SSapartments.authority_registries, clear_owner_key)
	SSapartments.authority_registries -= clear_owner_key
	track_current_registry_entry(tracked_authority_registry_entries, SSapartments.authority_registries, clear_owner_key)
	install_tracked_registry_entry(tracked_district_registry_entries, SSdistricts.districts, clear_district.district_id, clear_district)
	install_tracked_registry_entry(tracked_block_registry_entries, SSdistricts.block_instances, clear_block.block_instance_id, clear_block)
	var/datum/district_slot/claimed = clear_districts.claim_specific_unit(clear_district.district_id, 1, 1, owner_ckey, owner_slot_index, "Admission Owner")
	install_tracked_registry_entry(tracked_owner_registry_entries, SSdistricts.slots_by_owner, clear_owner_key, clear_slot)
	tracked_test_districts |= clear_district
	tracked_test_block_instances |= clear_block
	tracked_slots |= clear_slot
	TEST_ASSERT_EQUAL(claimed, clear_slot, "The admission fixture must be genuinely chargeable when every gate is clear.")
	TEST_ASSERT_EQUAL(clear_districts.registry_write_count, 1, "A gate-free claim must write its owner registry exactly once after top-up succeeds.")
	var/datum/district_claim_transition/clear_transition = clear_district.claim_in_progress
	TEST_ASSERT(clear_districts.claim_transition_matches_publication(clear_transition), "The missing-entitlement fixture must reach completion with an exact coherent published claim transition.")
	TEST_ASSERT(SSapartments.authority_matches_district_assignment(list(
		"owner_ckey" = ckey(owner_ckey),
		"owner_slot_index" = owner_slot_index,
		"district_id" = clear_district.district_id,
		"block_instance_id" = clear_block.block_instance_id,
		"district_slot_index" = clear_slot.slot_index,
	)), "The missing-entitlement fixture must expose a coherent live district graph before private authority is checked.")
	TEST_ASSERT_NULL(SSapartments.authority_registries[clear_owner_key], "The completion rejection fixture must be missing only its private entitlement.")
	if(hascall(clear_districts, "complete_claim_transition"))
		TEST_ASSERT(!call(clear_districts, "complete_claim_transition")(claimed, owner_ckey, owner_slot_index), "Claim completion must reject a published slot that has no matching authenticated entitlement.")
	TEST_ASSERT(clear_district.claim_in_progress, "Rejected completion must retain the exact claim token for private recovery.")
	TEST_ASSERT(clear_districts.rollback_claim_transition(claimed, owner_ckey, owner_slot_index), "The exact claim-owned rollback must compensate a completion rejected for missing entitlement.")
	TEST_ASSERT_NULL(clear_districts.slots_by_owner[clear_owner_key], "Private compensation must remove the exact provisional owner lookup.")
	TEST_ASSERT_EQUAL(clear_districts.registry_write_count, 2, "Private compensation must write the vacant registry exactly once.")
	TEST_ASSERT_EQUAL(clear_district.vacant_count, 1, "A rejected completion plus exact compensation must restore vacancy exactly.")
	qdel(clear_districts)


/datum/unit_test/apartment_claim_top_up_failure_rolls_back_provisional_owner
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_claim_top_up_failure_rolls_back_provisional_owner/Run()
	var/datum/controller/subsystem/districts/apartment_claim_topup_failure_test/test_districts = new
	var/datum/district/district = new
	district.district_id = "claim_topup_failure"
	district.vacant_count = 1
	var/datum/district_block_instance/block_instance = new
	block_instance.district_id = district.district_id
	block_instance.building_number = 1
	var/datum/district_slot/slot = new
	slot.block_instance = block_instance
	slot.slot_index = 1
	slot.unit_number = 1
	var/obj/structure/apartment_mailbox/mailbox = new
	slot.mailbox = mailbox
	block_instance.slots = list("1" = slot)
	test_districts.districts[district.district_id] = district
	test_districts.blocks_by_building_number[district.district_id] = list("1" = block_instance)
	var/owner_ckey = "topupfailureowner"
	var/owner_slot_index = 9
	var/owner_key = test_districts.owner_key(owner_ckey, owner_slot_index)
	TEST_ASSERT_NULL(test_districts.claim_specific_unit(district.district_id, 1, 1, owner_ckey, owner_slot_index, "Top-up Failure Owner"), "A top-up teardown failure must not return a chargeable provisional slot.")
	TEST_ASSERT(district.quarantined && district.quarantine_reason == "unit_test_top_up_failure", "Claim rollback must preserve the top-up failure's district quarantine truth.")
	TEST_ASSERT_NULL(slot.owner_ckey, "Top-up failure must privately restore the provisional slot owner ckey.")
	TEST_ASSERT_NULL(slot.owner_slot_index, "Top-up failure must privately restore the provisional slot owner index.")
	TEST_ASSERT_NULL(slot.owner_display_name, "Top-up failure must privately restore the provisional display name.")
	TEST_ASSERT_NULL(mailbox.owner_ckey, "Top-up failure must restore provisional mailbox ownership.")
	TEST_ASSERT_NULL(mailbox.owner_slot_index, "Top-up failure must restore provisional mailbox slot ownership.")
	TEST_ASSERT_NULL(test_districts.slots_by_owner[owner_key], "Top-up failure must remove the provisional owner registry mapping without calling quarantine-rejecting public release.")
	TEST_ASSERT_EQUAL(district.vacant_count, 1, "Top-up failure must restore exact vacancy accounting before returning null.")
	TEST_ASSERT_EQUAL(test_districts.registry_write_count, 0, "A top-up failure should defer the provisional owner registry write and leave no persisted owner transition to compensate.")
	TEST_ASSERT_NULL(test_districts.last_registry_owner_ckey, "A failed top-up must never expose a provisional owner to the registry writer.")
	TEST_ASSERT(!test_districts.release_slot(owner_ckey, owner_slot_index), "Public release must remain blocked after top-up quarantine; rollback must therefore be the claim's private in-memory compensation.")
	qdel(mailbox)
	qdel(slot)
	qdel(block_instance)
	qdel(district)
	qdel(test_districts)


/datum/unit_test/apartment_claim_top_up_capability
	abstract_type = /datum/unit_test/apartment_claim_top_up_capability
	parent_type = /datum/unit_test/apartment_lifecycle
	var/datum/controller/subsystem/districts/apartment_claim_top_up_capability_test/test_districts
	var/datum/district/test_district
	var/datum/district_block_instance/main_instance
	var/datum/district_block_instance/fresh_instance
	var/datum/district_slot/claim_slot
	var/datum/district_slot/fresh_slot
	var/claim_owner_ckey
	var/claim_owner_slot_index
	var/datum/district_claim_transition/replacement_transition
	var/swap_callback_ran = FALSE
	var/replacement_authorized_during_plan = FALSE
	var/original_rejected_during_plan = FALSE

/datum/unit_test/apartment_claim_top_up_capability/proc/build_top_up_capability_fixture(suffix, owner_ckey, owner_slot_index)
	claim_owner_ckey = owner_ckey
	claim_owner_slot_index = owner_slot_index
	test_districts = new
	test_district = new
	test_district.district_id = "claim_top_up_capability_[suffix]"
	var/vacancy_floor = CONFIG_GET(number/district_vacancy_floor)
	test_district.vacant_count = vacancy_floor
	test_district.total_units = vacancy_floor

	main_instance = new
	main_instance.block_instance_id = "[test_district.district_id]_1"
	main_instance.district_id = test_district.district_id
	main_instance.building_number = 1
	main_instance.slots = list()
	for(var/local_index in 1 to vacancy_floor)
		var/datum/district_slot/vacant_slot = new
		vacant_slot.block_instance = main_instance
		vacant_slot.slot_index = local_index
		vacant_slot.unit_number = local_index
		main_instance.slots["[local_index]"] = vacant_slot
		tracked_slots |= vacant_slot
		if(local_index == 1)
			claim_slot = vacant_slot
			claim_slot.mailbox = track_atom(new /obj/structure/apartment_mailbox)

	// This is the exact graph a completed spawn publishes, but without reserving or parsing an otherwise irrelevant
	// map. One new vacant slot keeps the district's incremental counters faithful to register_block_instance().
	fresh_instance = new
	fresh_instance.block_instance_id = "[test_district.district_id]_2"
	fresh_instance.district_id = test_district.district_id
	fresh_instance.building_number = 2
	fresh_instance.footprint_turfs = list(run_loc_floor_bottom_left)
	fresh_slot = new
	fresh_slot.block_instance = fresh_instance
	fresh_slot.slot_index = 1
	fresh_slot.unit_number = 1
	fresh_slot.bottom_left = run_loc_floor_bottom_left
	fresh_slot.footprint_turfs = list(run_loc_floor_bottom_left)
	fresh_instance.slots = list("1" = fresh_slot)
	tracked_slots |= fresh_slot

	test_district.block_instance_ids = list(main_instance.block_instance_id)
	test_districts.districts[test_district.district_id] = test_district
	test_districts.block_instances[main_instance.block_instance_id] = main_instance
	test_districts.blocks_by_building_number[test_district.district_id] = list("1" = main_instance)
	test_districts.synthetic_spawn_result = fresh_instance
	return TRUE

/datum/unit_test/apartment_claim_top_up_capability/proc/swap_claim_token_during_plan_build()
	swap_callback_ran = TRUE
	var/datum/district_claim_transition/original_transition = test_districts?.observed_claim_transition
	if(!original_transition || QDELETED(original_transition))
		return
	replacement_transition = new(
		test_districts,
		test_district,
		claim_slot,
		original_transition.owner_key,
		original_transition.owner_ckey,
		original_transition.owner_slot_index,
		original_transition.owner_display_name,
	)
	replacement_transition.top_up_block_instance = original_transition.top_up_block_instance
	replacement_transition.phase = original_transition.phase
	replacement_transition.published_vacant_count = original_transition.published_vacant_count
	// Replace both exact token holders atomically from the fixture callback's point of view. All copied fields remain
	// coherent, so only an identity/CAS check can distinguish the stale coordinator from this replacement.
	test_district.claim_in_progress = replacement_transition
	test_districts.claim_transitions_by_owner[original_transition.owner_key] = replacement_transition
	replacement_authorized_during_plan = test_districts.is_claim_top_up_unload_authorized(replacement_transition, test_district, fresh_instance)
	original_rejected_during_plan = !test_districts.is_claim_top_up_unload_authorized(original_transition, test_district, fresh_instance)

/datum/unit_test/apartment_claim_top_up_capability/Destroy()
	var/datum/district_claim_transition/original_transition = test_districts?.observed_claim_transition
	var/owner_key = test_districts?.owner_key(claim_owner_ckey, claim_owner_slot_index)
	if(test_district?.claim_in_progress == original_transition || test_district?.claim_in_progress == replacement_transition)
		test_district.claim_in_progress = null
	if(test_districts && owner_key && (test_districts.claim_transitions_by_owner[owner_key] == original_transition \
		|| test_districts.claim_transitions_by_owner[owner_key] == replacement_transition))
		test_districts.claim_transitions_by_owner -= owner_key
	if(test_districts && owner_key && test_districts.slots_by_owner[owner_key] == claim_slot)
		test_districts.slots_by_owner -= owner_key
	if(test_districts && main_instance && test_districts.block_instances[main_instance.block_instance_id] == main_instance)
		test_districts.block_instances -= main_instance.block_instance_id
	if(test_districts && fresh_instance && test_districts.block_instances[fresh_instance.block_instance_id] == fresh_instance)
		test_districts.block_instances -= fresh_instance.block_instance_id
	var/list/buildings
	if(test_districts && test_district)
		buildings = test_districts.blocks_by_building_number[test_district.district_id]
	if(buildings?["1"] == main_instance)
		buildings -= "1"
	if(buildings?["2"] == fresh_instance)
		buildings -= "2"
	if(test_districts && test_district && test_districts.blocks_by_building_number[test_district.district_id] == buildings && !length(buildings))
		test_districts.blocks_by_building_number -= test_district.district_id
	if(test_districts && test_district && test_districts.districts[test_district.district_id] == test_district)
		test_districts.districts -= test_district.district_id
	if(test_districts && test_districts.synthetic_spawn_result == fresh_instance)
		test_districts.synthetic_spawn_result = null
	if(replacement_transition && replacement_transition != original_transition && !QDELETED(replacement_transition))
		qdel(replacement_transition)
	if(original_transition && !QDELETED(original_transition))
		qdel(original_transition)
	replacement_transition = null
	qdel(test_districts)
	qdel(fresh_instance)
	qdel(main_instance)
	qdel(test_district)
	test_districts = null
	fresh_instance = null
	main_instance = null
	test_district = null
	return ..()

/datum/unit_test/apartment_claim_top_up_capability_allows_exact_transition
	parent_type = /datum/unit_test/apartment_claim_top_up_capability

/datum/unit_test/apartment_claim_top_up_capability_allows_exact_transition/Run()
	var/vacancy_floor = CONFIG_GET(number/district_vacancy_floor)
	TEST_ASSERT(vacancy_floor > 0, "The exact top-up capability fixture requires a positive configured vacancy floor.")
	if(vacancy_floor <= 0)
		return
	build_top_up_capability_fixture("success", "topupcapabilitysuccess", 91)
	var/initial_vacancy = test_district.vacant_count
	var/datum/district_slot/claimed = test_districts.claim_specific_unit(
		test_district.district_id,
		main_instance.building_number,
		claim_slot.unit_number,
		claim_owner_ckey,
		claim_owner_slot_index,
		"Top-up Capability Success",
	)
	var/datum/district_claim_transition/transition = test_district.claim_in_progress
	var/claim_key = test_districts.owner_key(claim_owner_ckey, claim_owner_slot_index)

	TEST_ASSERT_EQUAL(test_districts.spawn_count, 1, "A below-floor production claim must request exactly one fresh top-up block.")
	TEST_ASSERT_EQUAL(test_districts.unload_coordinator_attempts, 1, "The exact fresh block must enter one and only one production unload coordinator.")
	TEST_ASSERT_EQUAL(test_districts.block_instances[fresh_instance.block_instance_id], fresh_instance, "The synthetic spawn seam must publish the exact fresh block in the runtime block registry.")
	TEST_ASSERT_EQUAL(test_districts.blocks_by_building_number[test_district.district_id]["2"], fresh_instance, "The synthetic spawn seam must publish the exact fresh block at its permanent building address.")
	TEST_ASSERT(fresh_instance.block_instance_id in test_district.block_instance_ids, "The synthetic spawn seam must append the exact fresh block ID to district order.")
	TEST_ASSERT_EQUAL(claimed, claim_slot, "The exact server-owned top-up capability must let the original production claim publish its selected slot.")
	TEST_ASSERT(transition && test_districts.observed_claim_transition == transition, "The unload coordinator must receive the same exact transition token that remains attached to the published claim.")
	TEST_ASSERT(test_districts.observed_claim_transition_was_authorized, "The exact transition/fresh-block tuple must authenticate at the otherwise-closed unload boundary.")
	TEST_ASSERT_EQUAL(test_districts.observed_top_up_instance, fresh_instance, "The capability must authorize only the exact fresh block returned by the top-up spawn.")
	TEST_ASSERT("preflight:[fresh_instance.block_instance_id]" in test_districts.observed_unload_phases, "An authorized top-up must enter physical preflight for the exact fresh block.")
	TEST_ASSERT("evacuation" in test_districts.observed_unload_phases, "An authorized top-up must reach evacuation after its exact capability is revalidated.")
	TEST_ASSERT("physical:[fresh_instance.block_instance_id]" in test_districts.observed_unload_phases, "An authorized top-up must reach the physical commit seam for the exact fresh block.")
	TEST_ASSERT(!fresh_instance.is_loaded && isnull(fresh_slot.bottom_left), "A successful top-up unload must retire the fresh block's loaded runtime metadata.")
	TEST_ASSERT(!test_district.quarantined && !test_district.is_unloading, "A valid exact capability must leave the district open after the fresh block unload completes.")
	TEST_ASSERT_NULL(transition?.top_up_block_instance, "The fresh-block capability must be cleared immediately after the top-up unload succeeds.")
	TEST_ASSERT_EQUAL(test_districts.slots_by_owner[claim_key], claim_slot, "Successful publication must install only the original claimant's exact owner lookup.")
	TEST_ASSERT_EQUAL(test_district.vacant_count, initial_vacancy, "One synthetic vacancy added by top-up and one published claim must balance exactly.")
	TEST_ASSERT_EQUAL(test_districts.registry_write_count, 1, "The successful capability path must publish ownership exactly once.")
	TEST_ASSERT(test_districts.rollback_claim_transition(claimed, claim_owner_ckey, claim_owner_slot_index), "Fixture cleanup must release the exact published claim through its CAS-guarded private rollback.")

/datum/unit_test/apartment_claim_top_up_capability_rejects_token_swap
	parent_type = /datum/unit_test/apartment_claim_top_up_capability

/datum/unit_test/apartment_claim_top_up_capability_rejects_token_swap/Run()
	var/vacancy_floor = CONFIG_GET(number/district_vacancy_floor)
	TEST_ASSERT(vacancy_floor > 0, "The token-swap top-up capability fixture requires a positive configured vacancy floor.")
	if(vacancy_floor <= 0)
		return
	build_top_up_capability_fixture("swap", "topupcapabilityswap", 92)
	var/initial_vacancy = test_district.vacant_count
	test_districts.during_plan_build = CALLBACK(src, TYPE_PROC_REF(/datum/unit_test/apartment_claim_top_up_capability, swap_claim_token_during_plan_build))
	var/datum/district_slot/claimed = test_districts.claim_specific_unit(
		test_district.district_id,
		main_instance.building_number,
		claim_slot.unit_number,
		claim_owner_ckey,
		claim_owner_slot_index,
		"Top-up Capability Swap",
	)
	var/datum/district_claim_transition/original_transition = test_districts.observed_claim_transition
	var/claim_key = test_districts.owner_key(claim_owner_ckey, claim_owner_slot_index)

	TEST_ASSERT(swap_callback_ran, "The token-swap fixture must run inside a real yielding physical-plan build.")
	TEST_ASSERT_EQUAL(test_districts.spawn_count, 1, "The token-swap claim must create exactly one fresh top-up block before the controlled yield.")
	TEST_ASSERT_EQUAL(test_districts.unload_coordinator_attempts, 1, "The stale original capability must enter exactly one unload coordinator before being revoked.")
	TEST_ASSERT(test_districts.observed_claim_transition_was_authorized, "The original token must be valid at coordinator entry so only the later identity swap causes rejection.")
	TEST_ASSERT_EQUAL(test_districts.observed_top_up_instance, fresh_instance, "The revoked original token must have named the exact same fresh block as the coherent replacement.")
	TEST_ASSERT(original_transition && replacement_transition && replacement_transition != original_transition, "The plan-build callback must replace the original token with a distinct datum.")
	TEST_ASSERT(replacement_authorized_during_plan, "The replacement token must be a fully coherent same-fields capability before the stale coordinator resumes.")
	TEST_ASSERT(original_rejected_during_plan, "Replacing both token holders must immediately revoke the original token by identity.")
	TEST_ASSERT_EQUAL(replacement_transition?.owner_subsystem, original_transition?.owner_subsystem, "The replacement must retain the same owning subsystem while changing identity.")
	TEST_ASSERT_EQUAL(replacement_transition?.district, original_transition?.district, "The replacement must retain the same district while changing identity.")
	TEST_ASSERT_EQUAL(replacement_transition?.block_instance, original_transition?.block_instance, "The replacement must retain the same selected block while changing identity.")
	TEST_ASSERT_EQUAL(replacement_transition?.top_up_block_instance, original_transition?.top_up_block_instance, "The replacement must retain the same fresh top-up block while changing identity.")
	TEST_ASSERT_EQUAL(replacement_transition?.slot, original_transition?.slot, "The replacement must retain the same selected slot while changing identity.")
	TEST_ASSERT_EQUAL(replacement_transition?.mailbox, original_transition?.mailbox, "The replacement must retain the same mailbox while changing identity.")
	TEST_ASSERT_EQUAL(replacement_transition?.owner_key, original_transition?.owner_key, "The replacement must retain the same owner key while changing identity.")
	TEST_ASSERT_EQUAL(replacement_transition?.owner_ckey, original_transition?.owner_ckey, "The replacement must retain the same normalized owner ckey while changing identity.")
	TEST_ASSERT_EQUAL(replacement_transition?.owner_slot_index, original_transition?.owner_slot_index, "The replacement must retain the same owner slot while changing identity.")
	TEST_ASSERT_EQUAL(replacement_transition?.owner_display_name, original_transition?.owner_display_name, "The replacement must retain the same display name while changing identity.")
	TEST_ASSERT_EQUAL(replacement_transition?.phase, original_transition?.phase, "The replacement must retain the same TOP_UP phase while changing identity.")
	TEST_ASSERT_EQUAL(replacement_transition?.phase, APARTMENT_CLAIM_PHASE_TOP_UP, "Both same-fields tokens must remain in TOP_UP phase at the yield boundary.")
	TEST_ASSERT_EQUAL(replacement_transition?.published_vacant_count, original_transition?.published_vacant_count, "The replacement must retain the same unpublished vacancy state while changing identity.")
	TEST_ASSERT_NULL(claimed, "A coordinator holding the revoked original token must fail the claim instead of publishing after its yield.")
	TEST_ASSERT(test_district.quarantined && test_district.is_unloading, "A coherent token identity swap must quarantine and keep the district admission gate closed.")
	TEST_ASSERT_EQUAL(test_district.quarantine_reason, APARTMENT_CLAIM_FAILURE_STALE, "The identity swap must retain the typed stale-capability quarantine reason.")
	TEST_ASSERT_EQUAL(test_district.claim_in_progress, replacement_transition, "Claim failure must preserve the replacement token in the district registry for diagnosis/recovery.")
	TEST_ASSERT_EQUAL(test_districts.claim_transitions_by_owner[claim_key], replacement_transition, "Claim failure must preserve the replacement token in the owner registry instead of clearing it with the stale token.")
	TEST_ASSERT_EQUAL(test_districts.block_instances[fresh_instance.block_instance_id], fresh_instance, "Precommit abort must preserve the exact fresh runtime block registry entry.")
	TEST_ASSERT_EQUAL(test_districts.blocks_by_building_number[test_district.district_id]["2"], fresh_instance, "Precommit abort must preserve the fresh block's exact building address.")
	TEST_ASSERT("preflight:[fresh_instance.block_instance_id]" in test_districts.observed_unload_phases, "The swap must occur only after the exact fresh block reaches plan construction.")
	TEST_ASSERT(!("evacuation" in test_districts.observed_unload_phases), "A post-yield token mismatch must abort before occupant evacuation.")
	for(var/phase in test_districts.observed_unload_phases)
		TEST_ASSERT(!findtext(phase, "physical:"), "A post-yield token mismatch must abort before physical mutation; saw '[phase]'.")
	TEST_ASSERT(fresh_instance.is_loaded && fresh_slot.bottom_left == run_loc_floor_bottom_left, "A stale coordinator must leave the fresh block's exact loaded metadata untouched.")
	TEST_ASSERT_NULL(test_districts.slots_by_owner[claim_key], "A stale coordinator must publish no claimant lookup.")
	TEST_ASSERT_NULL(claim_slot.owner_ckey, "A stale coordinator must leave the selected slot vacant.")
	TEST_ASSERT_NULL(claim_slot.mailbox?.owner_ckey, "A stale coordinator must leave the selected mailbox vacant.")
	TEST_ASSERT_EQUAL(test_district.vacant_count, initial_vacancy + 1, "The failed claim must retain only the fresh block's one registered vacancy and perform no ownership decrement.")
	TEST_ASSERT_EQUAL(test_districts.registry_write_count, 0, "The token-swap failure must perform no owner-ledger write.")

/datum/unit_test/apartment_claim_topup_yield_serializes_ownership
	parent_type = /datum/unit_test/apartment_lifecycle
	var/datum/controller/subsystem/districts/apartment_claim_concurrency_test/test_districts
	var/datum/district/test_district
	var/datum/district_slot/claim_slot
	var/datum/district_slot/competing_slot
	var/datum/district_slot/existing_slot
	var/claim_owner_ckey
	var/claim_owner_slot_index
	var/existing_owner_ckey
	var/existing_owner_slot_index
	var/template_key
	var/callback_ran = FALSE
	var/datum/district_slot/competing_claim_result
	var/datum/district_slot/reclaim_result
	var/release_result = FALSE
	var/sale_result = FALSE
	var/delete_result = FALSE
	var/entitlement_during_topup_result = FALSE
	var/existing_gate_during_topup = FALSE
	var/global_existing_slot_matches = FALSE
	var/global_existing_district_matches = FALSE
	var/global_existing_district_has_token = FALSE
	var/datum/controller/subsystem/districts/swapped_district_controller

/datum/unit_test/apartment_claim_topup_yield_serializes_ownership/Destroy()
	if(swapped_district_controller && SSdistricts == test_districts)
		SSdistricts = swapped_district_controller
	return ..()

/datum/unit_test/apartment_claim_topup_yield_serializes_ownership/proc/interleave_public_ownership_operations()
	callback_ran = TRUE
	var/global_claim_key = SSdistricts.owner_key(claim_owner_ckey, claim_owner_slot_index)
	SSdistricts.claim_transitions_by_owner[global_claim_key] = test_district.claim_in_progress
	var/list/claim_identity = list(
		"district_id" = test_district.district_id,
		"block_instance_id" = claim_slot.block_instance.block_instance_id,
		"slot_index" = claim_slot.slot_index,
	)
	entitlement_during_topup_result = SSapartments.create_apartment_entitlement(
		claim_owner_ckey,
		claim_owner_slot_index,
		"Claim Top-up Owner",
		template_key,
		claim_identity,
	)
	var/datum/district_slot/global_existing_slot = SSdistricts.get_slot_for_owner(existing_owner_ckey, existing_owner_slot_index)
	var/datum/district/global_existing_district = SSdistricts.districts[global_existing_slot?.block_instance?.district_id]
	global_existing_slot_matches = global_existing_slot == existing_slot
	global_existing_district_matches = global_existing_district == test_district
	global_existing_district_has_token = !!global_existing_district?.claim_in_progress
	existing_gate_during_topup = SSapartments.is_apartment_ownership_transition_active(existing_owner_ckey, existing_owner_slot_index)
	sale_result = SSapartments.save_loaded_apartment_for_sale(existing_owner_ckey, existing_owner_slot_index)
	delete_result = SSapartments.delete_apartment_record(existing_owner_ckey, existing_owner_slot_index)
	release_result = test_districts.release_slot(existing_owner_ckey, existing_owner_slot_index)
	reclaim_result = test_districts.claim_specific_unit(
		test_district.district_id,
		1,
		existing_slot.unit_number,
		"reclaimduringtopup",
		44,
		"Reclaim During Top-up",
	)
	competing_claim_result = test_districts.claim_specific_unit(
		test_district.district_id,
		1,
		competing_slot.unit_number,
		"competingtopupowner",
		45,
		"Competing Top-up Owner",
	)

/datum/unit_test/apartment_claim_topup_yield_serializes_ownership/Run()
	install_unload_test_store()
	for(var/candidate_key in SScondos.condo_templates)
		var/datum/map_template/condo/candidate = SScondos.condo_templates[candidate_key]
		if(candidate.purchasable)
			template_key = candidate_key
			break
	TEST_ASSERT(template_key, "The yielding claim fixture requires one configured purchasable interior template.")
	if(!template_key)
		return

	existing_slot = new
	tracked_slots |= existing_slot
	var/list/existing_fixture = seed_unload_io_state(existing_slot, "claim_yield_existing", district_slot_index = 3)
	var/datum/apartment_save_state/existing_state = existing_fixture["state"]
	existing_owner_ckey = existing_state.owner_ckey
	existing_owner_slot_index = existing_state.owner_slot_index
	SSapartments.active_owned_apartments -= existing_state.owner_key
	existing_slot.apartment_save_state = null
	tracked_states -= existing_state
	qdel(existing_state)
	existing_slot.is_loaded = FALSE

	var/datum/district_block_instance/main_instance = existing_slot.block_instance
	main_instance.building_number = 1
	claim_slot = new
	claim_slot.block_instance = main_instance
	claim_slot.slot_index = 1
	claim_slot.unit_number = 1
	claim_slot.mailbox = track_atom(new /obj/structure/apartment_mailbox)
	tracked_slots |= claim_slot
	competing_slot = new
	competing_slot.block_instance = main_instance
	competing_slot.slot_index = 2
	competing_slot.unit_number = 2
	competing_slot.mailbox = track_atom(new /obj/structure/apartment_mailbox)
	tracked_slots |= competing_slot
	existing_slot.slot_index = 3
	existing_slot.unit_number = 3
	main_instance.slots = list("1" = claim_slot, "2" = competing_slot, "3" = existing_slot)

	test_district = new
	test_district.district_id = main_instance.district_id
	test_district.is_loaded = TRUE
	test_district.vacant_count = CONFIG_GET(number/district_vacancy_floor)
	test_district.block_instance_ids = list(main_instance.block_instance_id)

	test_districts = new
	test_districts.districts[test_district.district_id] = test_district
	test_districts.block_instances[main_instance.block_instance_id] = main_instance
	test_districts.blocks_by_building_number[test_district.district_id] = list("1" = main_instance)
	// Public apartment authority gates resolve through global SSDistricts. Publish this uniquely-named exact graph,
	// but keep the synthetic subsystem's owner and transition maps private.
	var/had_global_district = (test_district.district_id in SSdistricts.districts)
	var/old_global_district = SSdistricts.districts[test_district.district_id]
	var/had_global_instance = (main_instance.block_instance_id in SSdistricts.block_instances)
	var/old_global_instance = SSdistricts.block_instances[main_instance.block_instance_id]
	var/had_global_buildings = (test_district.district_id in SSdistricts.blocks_by_building_number)
	var/old_global_buildings = SSdistricts.blocks_by_building_number[test_district.district_id]
	var/list/installed_global_buildings = list("1" = main_instance)
	SSdistricts.districts[test_district.district_id] = test_district
	SSdistricts.block_instances[main_instance.block_instance_id] = main_instance
	SSdistricts.blocks_by_building_number[test_district.district_id] = installed_global_buildings

	claim_owner_ckey = "claimtopupyielder"
	claim_owner_slot_index = 41
	var/claim_key = test_districts.owner_key(claim_owner_ckey, claim_owner_slot_index)
	var/had_global_claim_slot = (claim_key in SSdistricts.slots_by_owner)
	var/old_global_claim_slot = SSdistricts.slots_by_owner[claim_key]
	var/had_global_claim_transition = (claim_key in SSdistricts.claim_transitions_by_owner)
	var/old_global_claim_transition = SSdistricts.claim_transitions_by_owner[claim_key]
	var/claim_authority_path = unload_test_store.authority_path(claim_owner_ckey, claim_owner_slot_index)
	var/claim_content_path = unload_test_store.content_path(claim_owner_ckey, claim_owner_slot_index)
	track_current_registry_entry(tracked_authority_registry_entries, SSapartments.authority_registries, claim_key)
	tracked_unload_paths |= claim_authority_path
	tracked_unload_paths |= claim_content_path
	fdel(claim_authority_path)
	fdel("[claim_authority_path].savebac")
	fdel(claim_content_path)
	fdel("[claim_content_path].savebac")
	fdel("[claim_content_path].new")
	var/existing_key = test_districts.owner_key(existing_owner_ckey, existing_owner_slot_index)
	var/had_global_existing_slot = (existing_key in SSdistricts.slots_by_owner)
	var/old_global_existing_slot = SSdistricts.slots_by_owner[existing_key]
	test_districts.slots_by_owner[existing_key] = existing_slot
	SSdistricts.slots_by_owner[existing_key] = existing_slot
	var/installed_global_existing_slot_present = TRUE
	var/initial_vacancy = test_district.vacant_count
	test_districts.during_topup = CALLBACK(src, PROC_REF(interleave_public_ownership_operations))
	var/datum/district_slot/claimed = test_districts.claim_specific_unit(
		test_district.district_id,
		1,
		claim_slot.unit_number,
		claim_owner_ckey,
		claim_owner_slot_index,
		"Claim Top-up Owner",
	)
	var/installed_global_claim_slot_present = FALSE
	if(claimed)
		SSdistricts.slots_by_owner[claim_key] = claimed
		installed_global_claim_slot_present = TRUE
	var/installed_global_claim_transition_present = (claim_key in SSdistricts.claim_transitions_by_owner)
	var/installed_global_claim_transition = SSdistricts.claim_transitions_by_owner[claim_key]

	TEST_ASSERT(callback_ran, "The controlled top-up seam must genuinely yield before claim publication.")
	TEST_ASSERT(global_existing_slot_matches, "The district-wide claim gate fixture must preserve the global exact owner-to-slot lookup during top-up.")
	TEST_ASSERT(global_existing_district_matches, "The district-wide claim gate fixture must resolve the exact shared district datum during top-up.")
	TEST_ASSERT(global_existing_district_has_token, "The globally resolved existing-owner district must expose the active claim token during top-up.")
	TEST_ASSERT(existing_gate_during_topup, "The exact existing owner must resolve the district-wide claim token during top-up before sale/delete checks run.")
	TEST_ASSERT_NULL(competing_claim_result, "A second claimant must not enter another top-up while the district claim transaction is yielded.")
	TEST_ASSERT_NULL(reclaim_result, "A release/reclaim attempt must not mutate another unit while the district claim transaction is yielded.")
	TEST_ASSERT(!release_result, "Public release must reject every owner in a district whose claim/top-up transaction is active.")
	TEST_ASSERT(!sale_result, "Public sale must reject a valid existing owner while its district claim/top-up transaction is active.")
	TEST_ASSERT(!delete_result, "Public authority deletion must reject a valid existing owner while its district claim/top-up transaction is active.")
	TEST_ASSERT(!entitlement_during_topup_result, "The provisional claimant must not create entitlement before top-up succeeds and publication begins.")
	TEST_ASSERT_EQUAL(test_districts.topup_load_count, 1, "A yielded district claim lock must prevent a competing claim from starting a second top-up.")
	TEST_ASSERT_EQUAL(claimed, claim_slot, "After its sole top-up succeeds, the original claimant must receive the exact selected slot.")
	TEST_ASSERT_EQUAL(test_districts.slots_by_owner[claim_key], claim_slot, "Successful publication must install the exact owner lookup once.")
	TEST_ASSERT_EQUAL(test_districts.slots_by_owner[existing_key], existing_slot, "Blocked public operations must preserve the existing owner's exact lookup.")
	TEST_ASSERT_EQUAL(test_district.vacant_count, initial_vacancy - 1, "Only the original successful claim may change vacancy accounting.")
	TEST_ASSERT_EQUAL(test_districts.registry_write_count, 1, "Successful claim publication must write exactly one owner registry entry before entitlement.")
	TEST_ASSERT_EQUAL(test_districts.last_registry_owner_ckey, ckey(claim_owner_ckey), "The sole registry write must contain the original claimant, never a yielded competitor.")

	var/post_topup_entitlement = FALSE
	var/claim_completed = FALSE
	if(hascall(test_districts, "complete_claim_transition"))
		// The token belongs to this exact synthetic controller. Publishing some of its lookup lists into the
		// live controller does not transfer that ownership; bind the owner for this real commit boundary.
		swapped_district_controller = SSdistricts
		SSdistricts = test_districts
		var/list/claim_identity = list(
			"district_id" = test_district.district_id,
			"block_instance_id" = claim_slot.block_instance.block_instance_id,
			"slot_index" = claim_slot.slot_index,
		)
		TEST_ASSERT_EQUAL(SSdistricts.get_slot_for_owner(claim_owner_ckey, claim_owner_slot_index), claim_slot, "Published claim entitlement must resolve the exact claimant slot through the live district subsystem.")
		TEST_ASSERT(SSdistricts.can_finalize_claim_transition(claim_owner_ckey, claim_owner_slot_index, claim_identity), "Published claim entitlement must match the exact live server-owned transition tuple before disk commit.")
		TEST_ASSERT(SSapartments.authority_matches_district_assignment(list(
			"owner_ckey" = ckey(claim_owner_ckey),
			"owner_slot_index" = claim_owner_slot_index,
			"district_id" = claim_identity["district_id"],
			"block_instance_id" = claim_identity["block_instance_id"],
			"district_slot_index" = claim_identity["slot_index"],
		)), "Published claim entitlement must satisfy the independent district-assignment authority predicate.")
		TEST_ASSERT_NULL(SSapartments.authority_registries[claim_key], "The blocked pre-publication entitlement attempt must not instantiate an authority shard before the real commit.")
		post_topup_entitlement = SSapartments.create_apartment_entitlement(
			claim_owner_ckey,
			claim_owner_slot_index,
			"Claim Top-up Owner",
			template_key,
			claim_identity,
		)
		TEST_ASSERT(post_topup_entitlement, "Only the published original claim may commit its exact entitlement.")
		if(post_topup_entitlement)
			claim_completed = call(test_districts, "complete_claim_transition")(claim_slot, claim_owner_ckey, claim_owner_slot_index)
		SSdistricts = swapped_district_controller
		swapped_district_controller = null
	TEST_ASSERT(claim_completed, "Only a successfully committed exact entitlement may release its claim transition token.")
	TEST_ASSERT_NULL(test_district.claim_in_progress, "Entitlement completion must release the district claim gate exactly once.")

	var/list/claim_authority_entry = track_current_registry_entry(tracked_authority_registry_entries, SSapartments.authority_registries, claim_key)
	var/datum/json_database/apartment_authority/claim_database = SSapartments.authority_registries[claim_key]
	if(claim_database && claim_database != claim_authority_entry["old_value"])
		tracked_unload_databases |= claim_database
	if((claim_key in SSdistricts.slots_by_owner) == installed_global_claim_slot_present \
		&& (!installed_global_claim_slot_present || SSdistricts.slots_by_owner[claim_key] == claimed))
		if(had_global_claim_slot)
			SSdistricts.slots_by_owner[claim_key] = old_global_claim_slot
		else
			SSdistricts.slots_by_owner -= claim_key
	if((claim_key in SSdistricts.claim_transitions_by_owner) == installed_global_claim_transition_present \
		&& (!installed_global_claim_transition_present || SSdistricts.claim_transitions_by_owner[claim_key] == installed_global_claim_transition))
		if(had_global_claim_transition)
			SSdistricts.claim_transitions_by_owner[claim_key] = old_global_claim_transition
		else
			SSdistricts.claim_transitions_by_owner -= claim_key
	if((existing_key in SSdistricts.slots_by_owner) == installed_global_existing_slot_present \
		&& SSdistricts.slots_by_owner[existing_key] == existing_slot)
		if(had_global_existing_slot)
			SSdistricts.slots_by_owner[existing_key] = old_global_existing_slot
		else
			SSdistricts.slots_by_owner -= existing_key
	if((test_district.district_id in SSdistricts.districts) && SSdistricts.districts[test_district.district_id] == test_district)
		if(had_global_district)
			SSdistricts.districts[test_district.district_id] = old_global_district
		else
			SSdistricts.districts -= test_district.district_id
	if((main_instance.block_instance_id in SSdistricts.block_instances) && SSdistricts.block_instances[main_instance.block_instance_id] == main_instance)
		if(had_global_instance)
			SSdistricts.block_instances[main_instance.block_instance_id] = old_global_instance
		else
			SSdistricts.block_instances -= main_instance.block_instance_id
	if((test_district.district_id in SSdistricts.blocks_by_building_number) \
		&& SSdistricts.blocks_by_building_number[test_district.district_id] == installed_global_buildings)
		if(had_global_buildings)
			SSdistricts.blocks_by_building_number[test_district.district_id] = old_global_buildings
		else
			SSdistricts.blocks_by_building_number -= test_district.district_id
	qdel(test_district)
	qdel(test_districts)


/datum/unit_test/apartment_claim_topup_failure_restores_real_spawn_state
	parent_type = /datum/unit_test/apartment_district_failed_load_cleanup
	var/datum/controller/subsystem/districts/apartment_claim_yield_test/test_districts
	var/datum/district/test_district

/datum/unit_test/apartment_claim_topup_failure_restores_real_spawn_state/Run()
	var/datum/turf_reservation/condo/z_fixture = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(z_fixture, "The failed real top-up fixture must allocate an actual reservation z.")
	if(!z_fixture)
		return
	tracked_reservations |= z_fixture
	var/turf/z_fixture_turf = z_fixture.bottom_left_turfs[1]
	test_district = new
	test_district.district_id = "claim_topup_real_failure"
	test_district.z_value = z_fixture_turf.z
	test_district.z_values = list(test_district.z_value)
	test_district.is_loaded = TRUE
	test_district.vacant_count = CONFIG_GET(number/district_vacancy_floor)
	var/datum/district_block_instance/main_instance = new
	main_instance.block_instance_id = "claim_topup_real_failure_1"
	main_instance.district_id = test_district.district_id
	main_instance.building_number = 1
	main_instance.is_loaded = TRUE
	var/datum/district_slot/claim_slot = new
	claim_slot.block_instance = main_instance
	claim_slot.slot_index = 1
	claim_slot.unit_number = 1
	var/obj/structure/apartment_mailbox/claim_mailbox = track_atom(new /obj/structure/apartment_mailbox)
	claim_slot.mailbox = claim_mailbox
	tracked_slots |= claim_slot
	var/datum/district_slot/competing_slot = new
	competing_slot.block_instance = main_instance
	competing_slot.slot_index = 2
	competing_slot.unit_number = 2
	var/obj/structure/apartment_mailbox/competing_mailbox = track_atom(new /obj/structure/apartment_mailbox)
	competing_slot.mailbox = competing_mailbox
	tracked_slots |= competing_slot
	main_instance.slots = list("1" = claim_slot, "2" = competing_slot)
	test_district.block_instance_ids = list(main_instance.block_instance_id)

	var/datum/map_template/district_block/apartment_claim_topup_test/topup_template = new
	var/datum/district_definition/definition = new
	definition.district_id = test_district.district_id
	definition.block_templates = list(topup_template)
	definition.sky_turf_type = /turf/open/district_sky
	var/registry_path = "data/unit_tests/apartment_anti_grief/claim_topup_failure_registry.json"
	fdel(registry_path)
	fdel("[registry_path].savebac")
	var/datum/json_database/registry = new(registry_path)
	var/list/initial_registry_blocks = list(list(
		"block_instance_id" = main_instance.block_instance_id,
		"block_template" = "[topup_template.type]",
	))
	registry.set_key("blocks", initial_registry_blocks.Copy())

	test_districts = new
	test_districts.district_definitions[test_district.district_id] = definition
	test_districts.districts[test_district.district_id] = test_district
	test_districts.block_instances[main_instance.block_instance_id] = main_instance
	test_districts.blocks_by_building_number[test_district.district_id] = list("1" = main_instance)
	test_districts.district_registries[test_district.district_id] = registry
	test_districts.next_overflow_index[test_district.district_id] = 1
	test_districts.fail_first_load = TRUE
	var/claim_owner_ckey = "failedtopupowner"
	var/claim_owner_slot_index = 51
	var/claim_key = test_districts.owner_key(claim_owner_ckey, claim_owner_slot_index)
	var/initial_vacancy = test_district.vacant_count

	TEST_ASSERT_NULL(test_districts.claim_specific_unit(
		test_district.district_id,
		1,
		claim_slot.unit_number,
		claim_owner_ckey,
		claim_owner_slot_index,
		"Failed Top-up Owner",
	), "A real yielding top-up load failure must not return a chargeable slot.")
	var/retained_block_id = "[test_district.district_id]_2"
	var/datum/district_block_instance/retained_spawn = test_districts.block_instances[retained_block_id]
	if(!retained_spawn)
		retained_spawn = test_districts.blocks_by_building_number[test_district.district_id]?["2"]
	var/datum/turf_reservation/district_block/retained_reservation = track_test_district_reservation(retained_spawn?.reservation)
	TEST_ASSERT_EQUAL(test_districts.topup_load_count, 1, "The failed production top-up fixture must reach exactly one controlled yielding block load.")
	TEST_ASSERT(deep_compare_list(registry.get_key("blocks"), initial_registry_blocks), "A retained failed spawn must leave the persistent block ledger byte-for-byte equivalent to its pre-top-up state.")
	TEST_ASSERT(test_district.quarantined && test_district.is_unloading, "A real top-up physical load failure must leave the district quarantined and admission-gated.")
	TEST_ASSERT_NULL(test_district.claim_in_progress, "The failed claim must release its own transition token while quarantine remains the district gate.")
	TEST_ASSERT_NULL(test_districts.slots_by_owner[claim_key], "A failed top-up must publish no original claimant lookup.")
	TEST_ASSERT_NULL(claim_slot.owner_ckey, "A failed real top-up must leave the selected slot vacant.")
	TEST_ASSERT_NULL(competing_slot.owner_ckey, "A failed real top-up must leave the competing slot vacant.")
	TEST_ASSERT_NULL(claim_mailbox.owner_ckey, "A failed real top-up must leave the selected mailbox vacant.")
	TEST_ASSERT_NULL(competing_mailbox.owner_ckey, "A failed real top-up must leave the competing mailbox vacant.")
	TEST_ASSERT_EQUAL(test_district.vacant_count, initial_vacancy, "A failed real top-up and blocked competitor must preserve exact vacancy accounting.")
	TEST_ASSERT_EQUAL(test_districts.registry_write_count, 0, "No owner registry write may expose either failed in-flight claim.")
	TEST_ASSERT_EQUAL(length(test_districts.block_instances), 2, "A quarantined failed top-up must retain both the original block and the exact failed spawned block as runtime evidence.")
	TEST_ASSERT_EQUAL(test_districts.block_instances[retained_block_id], retained_spawn, "The failed spawned block must retain its exact block-ID registry entry.")
	TEST_ASSERT_EQUAL(test_districts.blocks_by_building_number[test_district.district_id]?["2"], retained_spawn, "The failed spawned block must retain its exact building-number registry entry.")
	TEST_ASSERT(retained_block_id in test_district.block_instance_ids, "The quarantined district must retain the failed spawned block ID in its runtime metadata.")
	TEST_ASSERT_EQUAL(length(test_district.block_instance_ids), 2, "A quarantined failed top-up must retain the complete two-block runtime ID set.")
	TEST_ASSERT(retained_spawn && !retained_spawn.is_loaded, "The retained failed spawned block must preserve its truthful partially-loaded state.")
	TEST_ASSERT(retained_reservation && !QDELETED(retained_reservation), "The failed spawned block must retain its live reservation evidence.")
	TEST_ASSERT_EQUAL(retained_spawn?.reservation, retained_reservation, "The retained block must still own the exact reservation which backed its failed load.")
	TEST_ASSERT(retained_reservation?.quarantined, "The retained failed-load reservation must remain quarantined against reuse.")
	TEST_ASSERT_EQUAL(retained_reservation?.block_template, topup_template, "The retained reservation must preserve the exact failed block-template evidence.")
	TEST_ASSERT_EQUAL(test_districts.next_overflow_index[test_district.district_id], 2, "A retained failed spawn must keep its permanent building number reserved.")
	var/list/turf/retained_claim = list()
	retained_claim += retained_reservation?.reserved_turfs
	retained_claim += retained_reservation?.cordon_turfs
	TEST_ASSERT(length(retained_claim), "The retained failed-load reservation must still own a non-empty physical claim.")
	for(var/turf/claimed_turf as anything in retained_claim)
		TEST_ASSERT_EQUAL(SSmapping.used_turfs[claimed_turf], retained_reservation, "Every retained failed-load coordinate must still name the exact reservation as allocator owner.")

	test_districts.slots_by_owner -= claim_key
	if(retained_spawn && dispose_test_district_reservation(retained_reservation))
		retained_spawn.reservation = null
		test_districts.block_instances -= retained_block_id
		test_districts.blocks_by_building_number[test_district.district_id] -= "2"
		test_district.block_instance_ids -= retained_block_id
		qdel(retained_spawn)
	qdel(registry)
	fdel(registry_path)
	fdel("[registry_path].savebac")
	qdel(definition)
	qdel(topup_template)
	qdel(main_instance)
	qdel(test_district)
	qdel(test_districts)


/datum/unit_test/apartment_district_failed_load_cleanup_contract
	parent_type = /datum/unit_test/apartment_district_failed_load_cleanup

/datum/unit_test/apartment_district_failed_load_cleanup_contract/Run()
	var/datum/controller/subsystem/districts/apartment_unit_test_base/test_districts = new
	var/datum/district/district = new
	district.district_id = "failed_load_cleanup_contract"
	test_districts.districts[district.district_id] = district
	test_districts.blocks_by_building_number[district.district_id] = list()

	var/datum/turf_reservation/district_block/clean_reservation = track_test_district_reservation(SSmapping.request_turf_block_reservation(
		1,
		1,
		1,
		reservation_type = /datum/turf_reservation/district_block,
	))
	TEST_ASSERT(clean_reservation, "The clean failed-load cleanup fixture must allocate a real secure reservation.")
	if(!clean_reservation)
		qdel(district)
		qdel(test_districts)
		return
	var/datum/district_block_instance/clean_instance = new
	clean_instance.block_instance_id = "failed_load_cleanup_contract_1"
	clean_instance.district_id = district.district_id
	clean_instance.building_number = 1
	clean_instance.reservation = clean_reservation
	test_districts.block_instances[clean_instance.block_instance_id] = clean_instance
	test_districts.blocks_by_building_number[district.district_id]["1"] = clean_instance
	district.block_instance_ids += clean_instance.block_instance_id
	test_districts.pending_sky_paint += clean_instance.block_instance_id

	TEST_ASSERT(test_districts.cleanup_failed_new_block_instance(district, clean_instance, "unit-test clean failure"), "A clean failed load must complete guarded reservation release.")
	TEST_ASSERT(QDELETED(clean_reservation), "A clean failed load must delete its reservation through the explicit release path.")
	TEST_ASSERT(QDELETED(clean_instance), "A clean failed load may delete its instance only after reservation release succeeds.")
	TEST_ASSERT_NULL(test_districts.block_instances["failed_load_cleanup_contract_1"], "Verified clean release must unpublish the block-ID entry.")
	TEST_ASSERT_NULL(test_districts.blocks_by_building_number[district.district_id]["1"], "Verified clean release must unpublish the building-number entry.")
	TEST_ASSERT(!("failed_load_cleanup_contract_1" in district.block_instance_ids), "Verified clean release must unpublish district runtime metadata.")
	TEST_ASSERT(!("failed_load_cleanup_contract_1" in test_districts.pending_sky_paint), "Verified clean release must remove the stale deferred-paint entry.")

	var/datum/turf_reservation/district_block/refused_reservation = track_test_district_reservation(SSmapping.request_turf_block_reservation(
		1,
		1,
		1,
		reservation_type = /datum/turf_reservation/district_block,
	))
	TEST_ASSERT(refused_reservation, "The refused failed-load cleanup fixture must allocate a real secure reservation.")
	if(!refused_reservation)
		qdel(district)
		qdel(test_districts)
		return
	var/datum/district_block_instance/refused_instance = new
	refused_instance.block_instance_id = "failed_load_cleanup_contract_2"
	refused_instance.district_id = district.district_id
	refused_instance.building_number = 2
	refused_instance.reservation = refused_reservation
	test_districts.block_instances[refused_instance.block_instance_id] = refused_instance
	test_districts.blocks_by_building_number[district.district_id]["2"] = refused_instance
	district.block_instance_ids += refused_instance.block_instance_id
	test_districts.pending_sky_paint += refused_instance.block_instance_id
	var/list/frozen_reserved_turfs = refused_reservation.reserved_turfs
	var/list/frozen_cordon_turfs = refused_reservation.cordon_turfs
	var/turf/refused_claim_turf = refused_reservation.reserved_turfs[1]
	if(!refused_claim_turf)
		refused_claim_turf = refused_reservation.cordon_turfs[1]
	TEST_ASSERT_EQUAL(SSmapping.used_turfs[refused_claim_turf], refused_reservation, "The refusal fixture must begin with an exact allocator claim.")
	SSmapping.used_turfs -= refused_claim_turf
	var/released = test_districts.cleanup_failed_new_block_instance(district, refused_instance, "unit-test refused failure")
	if(!QDELETED(refused_reservation))
		SSmapping.used_turfs[refused_claim_turf] = refused_reservation

	TEST_ASSERT(!released, "A guarded release whose allocator claim is no longer intact must refuse cleanup.")
	TEST_ASSERT(!QDELETED(refused_reservation) && refused_reservation.quarantined, "Refused guarded release must retain and quarantine the exact reservation.")
	TEST_ASSERT_EQUAL(refused_reservation.reserved_turfs, frozen_reserved_turfs, "Refused guarded release must retain the exact reserved-turf evidence list.")
	TEST_ASSERT_EQUAL(refused_reservation.cordon_turfs, frozen_cordon_turfs, "Refused guarded release must retain the exact cordon evidence list.")
	TEST_ASSERT_EQUAL(refused_instance.reservation, refused_reservation, "Refused guarded release must retain the instance-to-reservation evidence edge.")
	TEST_ASSERT_EQUAL(test_districts.block_instances[refused_instance.block_instance_id], refused_instance, "Refused guarded release must retain the block-ID registry entry.")
	TEST_ASSERT_EQUAL(test_districts.blocks_by_building_number[district.district_id]["2"], refused_instance, "Refused guarded release must retain the building-number registry entry.")
	TEST_ASSERT(refused_instance.block_instance_id in district.block_instance_ids, "Refused guarded release must retain district runtime metadata.")
	TEST_ASSERT(refused_instance.block_instance_id in test_districts.pending_sky_paint, "Refused guarded release must retain deferred physical-work evidence.")

	if(dispose_test_district_reservation(refused_reservation))
		refused_instance.reservation = null
		test_districts.block_instances -= refused_instance.block_instance_id
		test_districts.blocks_by_building_number[district.district_id] -= "2"
		district.block_instance_ids -= refused_instance.block_instance_id
		test_districts.pending_sky_paint -= refused_instance.block_instance_id
		qdel(refused_instance)
	qdel(district)
	qdel(test_districts)


/datum/unit_test/apartment_claim_private_rollback_is_cas_guarded
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_claim_private_rollback_is_cas_guarded/proc/build_claim_fixture(suffix)
	var/datum/controller/subsystem/districts/apartment_claim_test/test_districts = new
	var/datum/district/district = new
	district.district_id = "claim_private_rollback_[suffix]"
	district.vacant_count = 1
	var/datum/district_block_instance/block_instance = new
	block_instance.district_id = district.district_id
	block_instance.building_number = 1
	var/datum/district_slot/slot = new
	slot.block_instance = block_instance
	slot.slot_index = 1
	slot.unit_number = 1
	var/obj/structure/apartment_mailbox/mailbox = new
	slot.mailbox = mailbox
	block_instance.slots = list("1" = slot)
	test_districts.districts[district.district_id] = district
	test_districts.blocks_by_building_number[district.district_id] = list("1" = block_instance)
	return list(
		"subsystem" = test_districts,
		"district" = district,
		"block" = block_instance,
		"slot" = slot,
		"mailbox" = mailbox,
	)

/datum/unit_test/apartment_claim_private_rollback_is_cas_guarded/proc/destroy_claim_fixture(list/fixture)
	qdel(fixture["mailbox"])
	qdel(fixture["slot"])
	qdel(fixture["block"])
	qdel(fixture["district"])
	qdel(fixture["subsystem"])

/datum/unit_test/apartment_claim_private_rollback_is_cas_guarded/Run()
	var/list/exact_fixture = build_claim_fixture("exact")
	var/datum/controller/subsystem/districts/apartment_claim_test/exact_districts = exact_fixture["subsystem"]
	var/datum/district/exact_district = exact_fixture["district"]
	var/datum/district_slot/exact_slot = exact_fixture["slot"]
	var/obj/structure/apartment_mailbox/exact_mailbox = exact_fixture["mailbox"]
	var/exact_ckey = "exactrollbackowner"
	var/exact_slot_index = 61
	var/exact_key = exact_districts.owner_key(exact_ckey, exact_slot_index)
	TEST_ASSERT_EQUAL(exact_districts.claim_specific_unit(exact_district.district_id, 1, 1, exact_ckey, exact_slot_index, "Exact Rollback Owner"), exact_slot, "The exact private rollback fixture must publish one claim first.")
	exact_district.quarantined = TRUE
	exact_district.quarantine_reason = "entitlement_failure_after_claim"
	TEST_ASSERT(!exact_districts.release_slot(exact_ckey, exact_slot_index), "Public release must remain blocked once the claim's district quarantines.")
	var/exact_rollback = hascall(exact_districts, "rollback_claim_transition") \
		&& call(exact_districts, "rollback_claim_transition")(exact_slot, exact_ckey, exact_slot_index)
	TEST_ASSERT(exact_rollback, "The claim-owned private rollback must remain legal under quarantine for the exact provisional tuple.")
	TEST_ASSERT_NULL(exact_districts.slots_by_owner[exact_key], "Exact private rollback must remove only its own owner lookup.")
	TEST_ASSERT_NULL(exact_slot.owner_ckey, "Exact private rollback must restore the slot to vacant.")
	TEST_ASSERT_NULL(exact_mailbox.owner_ckey, "Exact private rollback must restore mailbox ownership.")
	TEST_ASSERT_EQUAL(exact_district.vacant_count, 1, "Exact private rollback must restore vacancy once.")
	TEST_ASSERT_EQUAL(exact_districts.registry_write_count, 2, "A published owner registry entry requires exactly one compensating vacant write on entitlement failure.")
	TEST_ASSERT_NULL(exact_district.claim_in_progress, "Exact private rollback must release its transition token while preserving quarantine.")
	destroy_claim_fixture(exact_fixture)

	var/list/mismatch_fixture = build_claim_fixture("mismatch")
	var/datum/controller/subsystem/districts/apartment_claim_test/mismatch_districts = mismatch_fixture["subsystem"]
	var/datum/district/mismatch_district = mismatch_fixture["district"]
	var/datum/district_slot/mismatch_slot = mismatch_fixture["slot"]
	var/obj/structure/apartment_mailbox/mismatch_mailbox = mismatch_fixture["mailbox"]
	var/mismatch_ckey = "mismatchrollbackowner"
	var/mismatch_slot_index = 62
	var/mismatch_key = mismatch_districts.owner_key(mismatch_ckey, mismatch_slot_index)
	TEST_ASSERT_EQUAL(mismatch_districts.claim_specific_unit(mismatch_district.district_id, 1, 1, mismatch_ckey, mismatch_slot_index, "Mismatch Rollback Owner"), mismatch_slot, "The CAS-mismatch fixture must publish one claim first.")
	mismatch_mailbox.owner_slot_index = mismatch_slot_index + 1
	var/mismatch_rollback = hascall(mismatch_districts, "rollback_claim_transition") \
		&& call(mismatch_districts, "rollback_claim_transition")(mismatch_slot, mismatch_ckey, mismatch_slot_index)
	TEST_ASSERT(!mismatch_rollback, "Private rollback must refuse to clobber a mailbox/owner tuple that no longer matches its exact claim token.")
	TEST_ASSERT(mismatch_district.quarantined, "A claim rollback CAS mismatch must quarantine the district instead of exposing conflicting ownership.")
	TEST_ASSERT_EQUAL(mismatch_districts.slots_by_owner[mismatch_key], mismatch_slot, "CAS mismatch must preserve the conflicting lookup for diagnosis/recovery.")
	TEST_ASSERT_EQUAL(mismatch_slot.owner_ckey, ckey(mismatch_ckey), "CAS mismatch must preserve the conflicting slot owner instead of clearing it.")
	TEST_ASSERT_EQUAL(mismatch_mailbox.owner_slot_index, mismatch_slot_index + 1, "CAS mismatch must not overwrite the conflicting mailbox tuple.")
	TEST_ASSERT_EQUAL(mismatch_districts.registry_write_count, 1, "CAS mismatch must perform no compensating registry write for state it cannot authenticate.")
	destroy_claim_fixture(mismatch_fixture)


/datum/unit_test/apartment_purchase_uses_captured_payment_and_owner_identity
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_purchase_uses_captured_payment_and_owner_identity/proc/prepare_owner_files(owner_ckey, owner_slot_index)
	var/owner_key = SSapartments.owner_key(owner_ckey, owner_slot_index)
	var/authority_path = unload_test_store.authority_path(owner_ckey, owner_slot_index)
	var/content_path = unload_test_store.content_path(owner_ckey, owner_slot_index)
	track_current_registry_entry(tracked_authority_registry_entries, SSapartments.authority_registries, owner_key)
	SSapartments.authority_registries -= owner_key
	track_current_registry_entry(tracked_authority_registry_entries, SSapartments.authority_registries, owner_key)
	tracked_unload_paths |= authority_path
	tracked_unload_paths |= content_path
	fdel(authority_path)
	fdel("[authority_path].savebac")
	fdel(content_path)
	fdel("[content_path].savebac")
	fdel("[content_path].new")
	return list("key" = owner_key, "authority_path" = authority_path, "content_path" = content_path)

/datum/unit_test/apartment_purchase_uses_captured_payment_and_owner_identity/proc/track_current_purchase_database(owner_key)
	var/list/entry = track_current_registry_entry(tracked_authority_registry_entries, SSapartments.authority_registries, owner_key)
	var/datum/json_database/apartment_authority/database = SSapartments.authority_registries[owner_key]
	if(database && database != entry["old_value"])
		tracked_unload_databases |= database
	return database

/datum/unit_test/apartment_purchase_uses_captured_payment_and_owner_identity/Run()
	install_unload_test_store()
	var/template_key
	var/datum/map_template/condo/chosen_template
	for(var/candidate_key in SScondos.condo_templates)
		var/datum/map_template/condo/candidate = SScondos.condo_templates[candidate_key]
		if(candidate.purchasable)
			template_key = candidate_key
			chosen_template = candidate
			break
	TEST_ASSERT(template_key && chosen_template, "The purchase identity fixture requires one configured purchasable template.")
	if(!template_key || !chosen_template)
		return

	var/datum/computer_file/program/real_estate/program = new
	var/datum/bank_account/captured_account = new("Captured Account", null, 1, FALSE)
	var/datum/bank_account/swapped_account = new("Swapped Account", null, 1, FALSE)
	var/price = chosen_template.base_price
	captured_account.account_balance = price
	swapped_account.account_balance = price * 3
	program.current_user = swapped_account

	var/success_ckey = "purchasecapturedsuccess"
	var/success_slot = 71
	var/list/success_paths = prepare_owner_files(success_ckey, success_slot)
	TEST_ASSERT(program.finalize_apartment_purchase(success_ckey, success_slot, "Captured Owner", captured_account, template_key, price), "Purchase finalization must debit and entitle the exact captured owner/account even if mutable program state points elsewhere.")
	TEST_ASSERT_EQUAL(captured_account.account_balance, 0, "Successful purchase must debit the exact captured account once.")
	TEST_ASSERT_EQUAL(swapped_account.account_balance, price * 3, "Successful purchase must never debit the account currently stored on mutable UI state.")
	var/datum/json_database/apartment_authority/success_database = track_current_purchase_database(success_paths["key"])
	TEST_ASSERT(success_database && SSapartments.get_apartment_authority(success_ckey, success_slot), "Successful captured purchase must publish the exact captured owner's authenticated entitlement.")

	var/insufficient_ckey = "purchasecapturedinsufficient"
	var/insufficient_slot = 72
	var/list/insufficient_paths = prepare_owner_files(insufficient_ckey, insufficient_slot)
	captured_account.account_balance = price - 1
	TEST_ASSERT(!program.finalize_apartment_purchase(insufficient_ckey, insufficient_slot, "Insufficient Owner", captured_account, template_key, price), "A balance drained before final debit must fail without creating a free entitlement.")
	track_current_purchase_database(insufficient_paths["key"])
	TEST_ASSERT_EQUAL(captured_account.account_balance, price - 1, "A rejected debit must preserve the captured account balance exactly.")
	TEST_ASSERT_EQUAL(swapped_account.account_balance, price * 3, "A rejected debit must not fall back to mutable UI account state.")
	TEST_ASSERT_NULL(SSapartments.authority_registries[insufficient_paths["key"]], "A rejected debit must not instantiate an authority shard.")

	var/refund_ckey = "purchasecapturedrefund"
	var/refund_slot = 73
	var/list/refund_paths = prepare_owner_files(refund_ckey, refund_slot)
	captured_account.account_balance = price
	unload_test_store.content_main_path = refund_paths["content_path"]
	unload_test_store.failure_mode = "content_stage"
	TEST_ASSERT(!program.finalize_apartment_purchase(refund_ckey, refund_slot, "Refund Owner", captured_account, template_key, price), "A failed entitlement commit must fail the purchase after debiting only the captured account.")
	TEST_ASSERT_EQUAL(captured_account.account_balance, price, "A failed entitlement commit must refund the exact captured account in full.")
	TEST_ASSERT_EQUAL(swapped_account.account_balance, price * 3, "A failed entitlement commit must never refund mutable UI account state.")
	track_current_purchase_database(refund_paths["key"])
	unload_test_store.failure_mode = null
	qdel(program)
	qdel(captured_account)
	qdel(swapped_account)


/datum/unit_test/apartment_protected_load_phase_cleanup_ownership
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_protected_load_phase_cleanup_ownership/Run()
	var/datum/turf_reservation/condo/capture_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(capture_reservation, "The capture-open cleanup fixture must allocate one isolated coordinate.")
	if(!capture_reservation)
		return
	tracked_reservations |= capture_reservation
	var/turf/capture_turf = capture_reservation.bottom_left_turfs[1]
	capture_turf = capture_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/district_slot/capture_slot = new
	tracked_slots |= capture_slot
	capture_slot.bottom_left = capture_turf
	capture_slot.footprint_turfs = list(capture_turf)
	var/datum/map_template/condo/apartment_lifecycle_test/capture_template = new
	capture_template.fail_after_create = TRUE
	var/datum/apartment_protected_template_load/capture_result = new
	var/datum/apartment_living_arrival_barrier/living_only/capture_load_window = new(capture_slot.footprint_turfs)
	TEST_ASSERT(capture_load_window.load_window_is_safe(capture_slot.footprint_turfs), "The capture-open fixture must establish its exact living-arrival load window.")
	TEST_ASSERT(!SSapartments.load_protected_slot_template(capture_slot, capture_template, capture_turf, capture_slot.footprint_turfs, capture_result, capture_load_window), "A capture-open injection must fail before ownership transfers out of the capture window.")
	TEST_ASSERT_NULL(capture_result.phase, "Capture-open cleanup must close the phase after its sole cleanup owner runs.")
	for(var/obj/capture_root as anything in capture_template.test_created_atoms)
		TEST_ASSERT(!QDELETED(capture_root) && (capture_root in capture_result.created_atoms), "Capture-open rollback must carry every exact staged root alive until a full-footprint guard owns cleanup.")
		TEST_ASSERT(!is_apartment_shell_protected(capture_root), "Capture-open cleanup must not leave provisional protection attached to a staged root.")
	TEST_ASSERT(SSapartments.retire_successful_apartment_load_window(capture_load_window, capture_slot.footprint_turfs, "capture-open unit-test cleanup"), "The capture-open fixture must retire its still-safe load window explicitly.")
	qdel(capture_result)
	qdel(capture_template)

	var/datum/turf_reservation/condo/uninstalled_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(uninstalled_reservation, "The loaded-not-installed cleanup fixture must allocate one isolated coordinate.")
	if(!uninstalled_reservation)
		return
	tracked_reservations |= uninstalled_reservation
	var/turf/uninstalled_turf = uninstalled_reservation.bottom_left_turfs[1]
	uninstalled_turf = uninstalled_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/district_slot/uninstalled_slot = new
	tracked_slots |= uninstalled_slot
	uninstalled_slot.bottom_left = uninstalled_turf
	uninstalled_slot.footprint_turfs = list(uninstalled_turf)
	var/datum/map_template/condo/apartment_lifecycle_test/uninstalled_template = new
	var/datum/apartment_protected_template_load/uninstalled_result = new
	var/datum/apartment_living_arrival_barrier/living_only/uninstalled_load_window = new(uninstalled_slot.footprint_turfs)
	TEST_ASSERT(uninstalled_load_window.load_window_is_safe(uninstalled_slot.footprint_turfs), "The loaded-not-installed fixture must establish its exact living-arrival load window.")
	TEST_ASSERT(SSapartments.load_protected_slot_template(uninstalled_slot, uninstalled_template, uninstalled_turf, uninstalled_slot.footprint_turfs, uninstalled_result, uninstalled_load_window), "The loaded-not-installed fixture must complete a protected staged load.")
	TEST_ASSERT_EQUAL(uninstalled_result.phase, APARTMENT_PROTECTED_LOAD_LOADED_NOT_INSTALLED, "A completed protected load must explicitly transfer to loaded-not-installed ownership.")
	var/obj/uninstalled_root = uninstalled_template.test_created_atoms[1]
	var/datum/component/apartment_shell_protection/uninstalled_component = uninstalled_result.shell_components?[1]
	TEST_ASSERT(SSapartments.discard_uninstalled_protected_template_load(uninstalled_result), "The loaded-not-installed owner must retire its exact staged result once.")
	TEST_ASSERT(!SSapartments.discard_uninstalled_protected_template_load(uninstalled_result), "A loaded-not-installed result must reject a second cleanup owner.")
	TEST_ASSERT(!QDELETED(uninstalled_root) && (uninstalled_root in uninstalled_result.created_atoms), "Loaded-not-installed rollback must carry its exact root alive for guarded outer cleanup.")
	TEST_ASSERT(QDELETED(uninstalled_component), "Loaded-not-installed rollback must retire only its exact provisional protection component.")
	TEST_ASSERT(SSapartments.retire_successful_apartment_load_window(uninstalled_load_window, uninstalled_slot.footprint_turfs, "loaded-not-installed unit-test cleanup"), "The loaded-not-installed fixture must retire its still-safe load window explicitly.")
	qdel(uninstalled_result)
	qdel(uninstalled_template)

	var/datum/turf_reservation/condo/installed_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(installed_reservation, "The installed-slot-owned cleanup fixture must allocate one isolated coordinate.")
	if(!installed_reservation)
		return
	tracked_reservations |= installed_reservation
	var/turf/installed_turf = installed_reservation.bottom_left_turfs[1]
	installed_turf = installed_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/district_slot/installed_staging_slot = new
	tracked_slots |= installed_staging_slot
	installed_staging_slot.bottom_left = installed_turf
	installed_staging_slot.footprint_turfs = list(installed_turf)
	var/datum/map_template/condo/apartment_lifecycle_test/installed_template = new
	var/datum/apartment_protected_template_load/installed_result = new
	var/list/installed_footprint = installed_staging_slot.footprint_turfs.Copy()
	var/datum/apartment_living_arrival_barrier/living_only/installed_load_window = new(installed_footprint)
	TEST_ASSERT(installed_load_window.load_window_is_safe(installed_footprint), "The installed-slot-owned fixture must establish its exact living-arrival load window.")
	TEST_ASSERT(SSapartments.load_protected_slot_template(installed_staging_slot, installed_template, installed_turf, installed_footprint, installed_result, installed_load_window), "The installed-slot-owned fixture must complete a protected staged load.")
	installed_reservation.condo_template = installed_template
	TEST_ASSERT(SSapartments.capture_apartment_layout(installed_reservation), "The installed-slot-owned fixture must establish its container-owned structural layout.")
	installed_reservation.apartment_shell_components = installed_result.shell_components
	installed_result.shell_components = null
	installed_result.phase = APARTMENT_PROTECTED_LOAD_INSTALLED_SLOT_OWNED
	var/obj/installed_root = installed_template.test_created_atoms[1]
	var/datum/component/apartment_shell_protection/installed_component = installed_reservation.apartment_shell_components?[1]
	var/obj/structure/apartment_mailbox/installed_mailbox = new(installed_turf)
	installed_reservation.mailbox = installed_mailbox
	var/installed_cleanup_succeeded = SSapartments.discard_installed_legacy_template_load(installed_reservation, installed_result)
	TEST_ASSERT(installed_cleanup_succeeded, "The installed-slot-owned container must retire its exact shell, roots, mailbox, and reservation once.")
	TEST_ASSERT(SSapartments.resolve_failed_apartment_load_window(installed_load_window, installed_footprint, installed_cleanup_succeeded, "installed-slot-owned unit-test cleanup"), "Verified installed cleanup must release the overlapping living-arrival window.")
	TEST_ASSERT(!SSapartments.discard_installed_legacy_template_load(installed_reservation, installed_result), "An installed-slot-owned result must reject a second cleanup owner.")
	TEST_ASSERT(QDELETED(installed_root) && QDELETED(installed_component) && QDELETED(installed_mailbox) && QDELETED(installed_reservation), "Installed-slot-owned cleanup must delete every resource owned by that phase exactly once.")
	qdel(installed_result)
	qdel(installed_template)

	var/datum/turf_reservation/condo/published_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(published_reservation, "The published ownership fixture must allocate one isolated coordinate.")
	if(!published_reservation)
		return
	tracked_reservations |= published_reservation
	var/turf/published_turf = published_reservation.bottom_left_turfs[1]
	published_turf = published_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/district_slot/published_slot = new
	tracked_slots |= published_slot
	published_slot.bottom_left = published_turf
	published_slot.footprint_turfs = list(published_turf)
	var/datum/map_template/condo/apartment_lifecycle_test/published_template = new
	var/datum/apartment_protected_template_load/published_result = new
	var/datum/apartment_living_arrival_barrier/living_only/published_load_window = new(published_slot.footprint_turfs)
	TEST_ASSERT(published_load_window.load_window_is_safe(published_slot.footprint_turfs), "The published fixture must establish its exact living-arrival load window.")
	TEST_ASSERT(SSapartments.load_protected_slot_template(published_slot, published_template, published_turf, published_slot.footprint_turfs, published_result, published_load_window), "The published ownership fixture must complete a protected staged load.")
	var/obj/published_root = published_template.test_created_atoms[1]
	var/list/published_components = published_result.shell_components.Copy()
	published_result.phase = APARTMENT_PROTECTED_LOAD_PUBLISHED
	TEST_ASSERT(!SSapartments.discard_uninstalled_protected_template_load(published_result), "Generic staged cleanup must not steal a published container's resources.")
	TEST_ASSERT(!SSapartments.discard_installed_legacy_template_load(published_reservation, published_result), "Installed cleanup must not steal a published container's resources.")
	TEST_ASSERT(!QDELETED(published_root) && is_apartment_shell_protected(published_root), "Rejected cleanup owners must leave a published root and its protection intact.")
	qdel(published_result)
	TEST_ASSERT(!QDELETED(published_root) && is_apartment_shell_protected(published_root), "Destroying published transition bookkeeping must not detach or delete resources now owned by the live container.")
	TEST_ASSERT(SSapartments.retire_successful_apartment_load_window(published_load_window, published_slot.footprint_turfs, "published unit-test cleanup"), "The published fixture must retire its still-safe load window explicitly.")
	SSapartments.detach_apartment_shell_component_list(published_components)
	qdel(published_root)
	qdel(published_template)

	var/datum/turf_reservation/condo/quarantine_success_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(quarantine_success_reservation, "The district quarantine success fixture must allocate one isolated coordinate.")
	if(quarantine_success_reservation)
		tracked_reservations |= quarantine_success_reservation
		var/turf/quarantine_success_turf = quarantine_success_reservation.bottom_left_turfs[1]
		quarantine_success_turf = quarantine_success_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
		var/datum/district_slot/quarantine_success_slot = new
		tracked_slots |= quarantine_success_slot
		var/datum/district_block_instance/quarantine_success_block = new
		tracked_test_block_instances |= quarantine_success_block
		quarantine_success_block.district_id = "phase_quarantine_success"
		quarantine_success_slot.block_instance = quarantine_success_block
		quarantine_success_slot.bottom_left = quarantine_success_turf
		quarantine_success_slot.footprint_turfs = list(quarantine_success_turf)
		var/datum/map_template/condo/apartment_lifecycle_test/quarantine_success_template = new
		quarantine_success_slot.loaded_template = quarantine_success_template
		quarantine_success_slot.is_loaded = TRUE
		var/obj/structure/window/reinforced/quarantine_success_shell = track_atom(new /obj/structure/window/reinforced(quarantine_success_turf))
		TEST_ASSERT(SSapartments.capture_apartment_layout(quarantine_success_slot), "The district quarantine success fixture must begin with an authenticated layout.")
		TEST_ASSERT(SSapartments.capture_apartment_shell_objects(quarantine_success_slot, list(quarantine_success_shell)), "The district quarantine success fixture must begin with protected shell architecture.")
		var/mob/living/carbon/human/consistent/quarantine_occupant = make_minded_human("PhaseQuarantineOccupant", 14, quarantine_success_turf)
		var/turf/quarantine_destination = allocate_safe_evacuation_turf()
		SSapartments.remember_return_location(quarantine_occupant, quarantine_destination)
		TEST_ASSERT(SSapartments.quarantine_failed_apartment_slot(quarantine_success_slot, list(quarantine_success_turf), "phase success fixture"), "District quarantine may clear only after its living occupant reaches a verified destination.")
		TEST_ASSERT_EQUAL(get_turf(quarantine_occupant), quarantine_destination, "Successful district quarantine must evacuate its occupant before physical clear.")
		TEST_ASSERT(QDELETED(quarantine_success_shell) && !quarantine_success_slot.is_loaded, "Successful district quarantine must retire shell ownership and loaded state only after evacuation.")
		qdel(quarantine_success_template)

	var/datum/turf_reservation/condo/quarantine_blocked_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(quarantine_blocked_reservation, "The blocked district quarantine fixture must allocate one isolated coordinate.")
	if(quarantine_blocked_reservation)
		tracked_reservations |= quarantine_blocked_reservation
		var/turf/quarantine_blocked_turf = quarantine_blocked_reservation.bottom_left_turfs[1]
		quarantine_blocked_turf = quarantine_blocked_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
		var/datum/district_slot/quarantine_blocked_slot = new
		tracked_slots |= quarantine_blocked_slot
		var/datum/district_block_instance/quarantine_blocked_block = new
		tracked_test_block_instances |= quarantine_blocked_block
		quarantine_blocked_block.district_id = "phase_quarantine_blocked"
		quarantine_blocked_slot.block_instance = quarantine_blocked_block
		quarantine_blocked_slot.bottom_left = quarantine_blocked_turf
		quarantine_blocked_slot.footprint_turfs = list(quarantine_blocked_turf)
		var/datum/map_template/condo/apartment_lifecycle_test/quarantine_blocked_template = new
		quarantine_blocked_slot.loaded_template = quarantine_blocked_template
		quarantine_blocked_slot.is_loaded = TRUE
		var/obj/structure/window/reinforced/quarantine_blocked_shell = track_atom(new /obj/structure/window/reinforced(quarantine_blocked_turf))
		TEST_ASSERT(SSapartments.capture_apartment_layout(quarantine_blocked_slot), "The blocked district quarantine fixture must begin with an authenticated layout.")
		TEST_ASSERT(SSapartments.capture_apartment_shell_objects(quarantine_blocked_slot, list(quarantine_blocked_shell)), "The blocked district quarantine fixture must begin with protected shell architecture.")
		var/mob/living/carbon/human/consistent/apartment_evacuation_blocked/blocked_occupant = allocate(/mob/living/carbon/human/consistent/apartment_evacuation_blocked, quarantine_blocked_turf)
		tracked_minded_humans |= blocked_occupant
		blocked_occupant.mind = new /datum/mind("PhaseBlockedOccupant")
		blocked_occupant.mind.set_current(blocked_occupant)
		blocked_occupant.mind.original_character_slot_index = 15
		SSapartments.remember_return_location(blocked_occupant, allocate_safe_evacuation_turf())
		var/list/barrier_baseline = SSapartments.unresolved_living_arrival_barriers.Copy()
		TEST_ASSERT(!SSapartments.quarantine_failed_apartment_slot(quarantine_blocked_slot, list(quarantine_blocked_turf), "phase blocked fixture"), "District quarantine must retain the loaded footprint when any occupant cannot be safely evacuated.")
		TEST_ASSERT(!QDELETED(blocked_occupant) && get_turf(blocked_occupant) == quarantine_blocked_turf, "Blocked quarantine must leave the living occupant intact at its origin.")
		TEST_ASSERT(quarantine_blocked_slot.is_loaded && quarantine_blocked_slot.bottom_left == quarantine_blocked_turf, "Blocked quarantine must preserve loaded physical metadata.")
		TEST_ASSERT(!QDELETED(quarantine_blocked_shell) && is_apartment_shell_protected(quarantine_blocked_shell), "Blocked quarantine must preserve the exact old shell protection without atmos/preclear mutation.")
		var/datum/apartment_failed_load_cleanup_barrier/retained_barrier
		for(var/datum/apartment_failed_load_cleanup_barrier/candidate as anything in SSapartments.unresolved_living_arrival_barriers)
			if(!(candidate in barrier_baseline))
				retained_barrier = candidate
				break
		TEST_ASSERT(retained_barrier?.active && retained_barrier.matches_footprint(list(quarantine_blocked_turf)), "Blocked evacuation must retain its exact live barrier as recovery evidence.")
		blocked_occupant.block_apartment_evacuation = FALSE
		blocked_occupant.forceMove(allocate_safe_evacuation_turf())
		if(retained_barrier)
			SSapartments.unresolved_living_arrival_barriers -= retained_barrier
			retained_barrier.release()
			retained_barrier.recovery_only_delete_target = null
			qdel(retained_barrier)
		SSapartments.detach_apartment_layout(quarantine_blocked_slot)
		SSapartments.detach_apartment_shell_objects(quarantine_blocked_slot)
		qdel(quarantine_blocked_template)


/datum/unit_test/apartment_district_registration_consumes_immediate_markers
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_district_registration_consumes_immediate_markers/Run()
	var/datum/controller/subsystem/districts/apartment_lifecycle_test/test_districts = new
	test_districts.fallback_fixture_turf = run_loc_floor_bottom_left
	var/datum/district_definition/definition = new
	definition.district_id = "marker_discovery"
	var/datum/district/district = new
	district.district_id = definition.district_id
	district.z_values = list(run_loc_floor_bottom_left.z)
	test_districts.district_definitions[definition.district_id] = definition
	test_districts.districts[definition.district_id] = district
	var/datum/district_block_instance/instance = new
	instance.block_instance_id = "marker_discovery_1"
	instance.district_id = definition.district_id
	var/turf/door_turf = run_loc_floor_bottom_left
	var/turf/outside_turf = get_step(door_turf, EAST)
	var/obj/machinery/door/airlock/district_slot/front_door/test_front_door = track_atom(new /obj/machinery/door/airlock/district_slot/front_door(door_turf))
	var/obj/effect/landmark/district_unit_rotation/rotation_marker = track_atom(new /obj/effect/landmark/district_unit_rotation(door_turf))
	var/obj/effect/landmark/district_unit_mirror/mirror_marker = track_atom(new /obj/effect/landmark/district_unit_mirror(door_turf))
	var/obj/effect/landmark/district_unit_rotation/outside_marker = track_atom(new /obj/effect/landmark/district_unit_rotation(outside_turf))
	rotation_marker.dir = EAST
	outside_marker.dir = NORTH

	// INITIALIZE_IMMEDIATE landmarks are already initialized before map-template atom collection. Reproduce the
	// real loader contract: created_atoms is nonempty but omits the marker still present on the scan turf.
	var/list/template_created_atoms = list(test_front_door)
	var/list/turf/registration_footprint = list(door_turf)
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new(registration_footprint)
	var/registration_succeeded = test_districts.register_block_instance(
		instance,
		null,
		registration_footprint,
		template_created_atoms,
		load_window,
		registration_footprint,
	)
	var/load_window_retired = registration_succeeded \
		&& SSapartments.retire_successful_apartment_load_window(load_window, registration_footprint, "registration marker unit test")
	var/datum/district_slot/slot = instance.slots["1"]
	TEST_ASSERT(registration_succeeded && load_window_retired, "Block registration must consume trusted markers beneath one exact LIVING_ONLY window and retire it explicitly.")
	TEST_ASSERT(slot, "Registration must still discover the front door from the template-created atom list.")
	TEST_ASSERT_EQUAL(slot?.entrance_dir, EAST, "Registration must discover an immediate rotation marker from the authenticated block turf even when created_atoms omits it.")
	TEST_ASSERT(slot?.mirrored, "Registration must discover an immediate mirror marker from the authenticated block turf even when created_atoms omits it.")
	TEST_ASSERT(QDELETED(rotation_marker), "Registration must consume the immediate rotation marker so physical unload has no live landmark survivor.")
	TEST_ASSERT(QDELETED(mirror_marker), "Registration must consume the immediate mirror marker so physical unload has no live landmark survivor.")
	TEST_ASSERT(!QDELETED(outside_marker), "Registration must not consume an immediate marker outside the authenticated block scan turfs.")
	TEST_ASSERT((test_front_door in template_created_atoms) \
		&& (rotation_marker in template_created_atoms) \
		&& (mirror_marker in template_created_atoms) \
		&& !(outside_marker in template_created_atoms), "Registration must add only its exact consumed markers to caller-owned cleanup evidence before their guarded qdel begins.")
	if(!load_window_retired && load_window && !QDELETED(load_window))
		load_window.release()
		load_window.recovery_only_delete_target = null
		qdel(load_window)

	qdel(slot)
	qdel(instance)
	qdel(district)
	qdel(definition)
	qdel(test_districts)

/datum/unit_test/apartment_district_first_owner_load_establishes_footprint
	parent_type = /datum/unit_test/apartment_lifecycle
	var/race_sale_authorized = FALSE
	var/race_release_succeeded = FALSE
	var/datum/district_slot/race_reassigned_slot
	var/race_authority_invalidated = FALSE
	var/race_mutated_authority_was_valid = FALSE

/datum/unit_test/apartment_district_first_owner_load_establishes_footprint/proc/attempt_ownership_transition_during_load(datum/district_slot/slot)
	race_sale_authorized = SSapartments.save_loaded_apartment_for_sale(slot.owner_ckey, slot.owner_slot_index)
	var/old_ckey = slot.owner_ckey
	var/old_slot_index = slot.owner_slot_index
	SSdistricts.release_slot(old_ckey, old_slot_index)
	race_release_succeeded = isnull(slot.owner_ckey)
	if(race_release_succeeded)
		race_reassigned_slot = SSdistricts.claim_specific_unit(
			slot.block_instance.district_id,
			slot.block_instance.building_number,
			slot.unit_number,
			"replacementowner",
			old_slot_index + 1,
			"Replacement Owner",
		)

/datum/unit_test/apartment_district_first_owner_load_establishes_footprint/proc/invalidate_authority_during_load(datum/district_slot/slot)
	var/datum/json_database/apartment_authority/database = SSapartments.get_authority_database(slot.owner_ckey, slot.owner_slot_index)
	var/list/mutated_authority = database?.get()?.Copy()
	mutated_authority["owner_display_name"] = "Schema-valid district race mutation"
	var/list/owner = SSapartments.content_store.normalized_owner(slot.owner_ckey, slot.owner_slot_index)
	race_mutated_authority_was_valid = SSapartments.content_store.is_valid_authority(mutated_authority, owner)
	var/datum/json_database_write_result/result = database?.replace_and_save(mutated_authority)
	race_authority_invalidated = !!result?.success

/datum/unit_test/apartment_district_first_owner_load_establishes_footprint/Run()
	install_unload_test_store()
	var/turf/fixture_turf = allocate_safe_evacuation_turf()
	TEST_ASSERT(fixture_turf, "The first-owner fixture must own an isolated reservation even when a later assertion returns early.")
	var/turf/original_turf = fixture_turf
	var/original_turf_type = fixture_turf.type
	var/original_baseturfs = islist(fixture_turf.baseturfs) ? fixture_turf.baseturfs.Copy() : fixture_turf.baseturfs
	var/area/original_area = fixture_turf.loc
	var/area/misc/condo/apartment_area = new
	fixture_turf.change_area(original_area, apartment_area)
	fixture_turf = fixture_turf.ChangeTurf(
		/turf/open/floor/plating,
		list(/turf/open/floor/plating),
		CHANGETURF_IGNORE_APARTMENT_SHELL,
	)

	var/datum/district_slot/slot = new
	tracked_slots |= slot
	var/list/io_fixture = seed_unload_io_state(slot, "first_owner")
	var/datum/apartment_save_state/old_state = io_fixture["state"]
	var/old_owner_key = old_state.owner_key
	// A genuine never-loaded district entitlement has authority and ledger assignment, but no active container or
	// save state yet. seed_unload_io_state() starts active because most teardown fixtures need the opposite state.
	SSapartments.active_owned_apartments -= old_owner_key
	slot.apartment_save_state = null
	tracked_states -= old_state
	qdel(old_state)
	var/datum/district_block_instance/instance = slot.block_instance
	var/district_id = instance.district_id
	instance.is_loaded = TRUE
	instance.building_number = 1
	instance.footprint_turfs = list(fixture_turf)
	instance.slots = list("1" = slot)
	slot.unit_number = 1
	slot.room_type = "normal"
	slot.is_loaded = FALSE
	slot.bottom_left = null
	slot.loaded_template = null
	slot.footprint_turfs = null

	var/datum/map_template/condo/apartment_lifecycle_test/interior_template = new
	interior_template.name = "First owner configured interior"
	var/datum/map_template/condo/apartment_lifecycle_test/vacant_template = new
	vacant_template.name = "First owner configured vacant shell"
	var/had_old_template = ("trusted-template" in SScondos.condo_templates)
	var/old_template = SScondos.condo_templates["trusted-template"]
	SScondos.condo_templates["trusted-template"] = interior_template
	var/datum/district_definition/definition = new
	definition.district_id = district_id
	definition.interior_templates_by_room_type = list("normal" = interior_template)
	definition.vacant_templates_by_room_type = list("normal" = vacant_template)
	var/datum/district/district = new
	district.district_id = district_id
	district.z_value = fixture_turf.z
	district.z_values = list(fixture_turf.z)
	district.block_instance_ids = list(instance.block_instance_id)
	district.is_loaded = TRUE
	district.vacant_count = CONFIG_GET(number/district_vacancy_floor)
	var/had_old_definition = (district_id in SSdistricts.district_definitions)
	var/old_definition = SSdistricts.district_definitions[district_id]
	var/had_old_district = (district_id in SSdistricts.districts)
	var/old_district = SSdistricts.districts[district_id]
	var/had_old_instance = (instance.block_instance_id in SSdistricts.block_instances)
	var/old_instance = SSdistricts.block_instances[instance.block_instance_id]
	SSdistricts.district_definitions[district_id] = definition
	SSdistricts.districts[district_id] = district
	SSdistricts.block_instances[instance.block_instance_id] = instance
	var/had_old_buildings = (district_id in SSdistricts.blocks_by_building_number)
	var/old_buildings = SSdistricts.blocks_by_building_number[district_id]
	var/list/installed_buildings = list("1" = instance)
	SSdistricts.blocks_by_building_number[district_id] = installed_buildings

	var/obj/machinery/door/airlock/district_slot/front_door/front_door = track_atom(new /obj/machinery/door/airlock/district_slot/front_door(fixture_turf))
	var/obj/structure/window/reinforced/old_vacant_shell = track_atom(new /obj/structure/window/reinforced(fixture_turf))
	front_door.resolved_slot = slot
	slot.front_door = front_door
	TEST_ASSERT(SSapartments.capture_district_block_shell(instance, list(front_door, old_vacant_shell), instance.footprint_turfs), "The first-owner fixture must begin with authenticated live block protection around the vacant slot.")
	TEST_ASSERT(SSapartments.validate_apartment_shell_objects(instance, instance.footprint_turfs), "The block-level shell registry must authenticate both permanent architecture and the embedded vacant shell before first ownership.")

	interior_template.during_load_callback = CALLBACK(src, PROC_REF(attempt_ownership_transition_during_load), slot)
	var/turf/landing = SSapartments.ensure_slot_loaded(slot)
	interior_template.during_load_callback = null
	TEST_ASSERT(!race_sale_authorized, "Apartment sale verification must reject an owner transition while its district slot load is yielding.")
	TEST_ASSERT(!race_release_succeeded, "District ownership release must reject a slot whose old-owner load is still in flight.")
	TEST_ASSERT_NULL(race_reassigned_slot, "A replacement claimant must never acquire a slot until the old-owner load transition has ended.")
	TEST_ASSERT_EQUAL(landing, fixture_turf, "A first owner must load the configured interior into a registered vacant slot whose runtime interior footprint has not existed yet.")
	TEST_ASSERT(slot.is_loaded, "A successful first-owner load must publish loaded state only after protected installation.")
	TEST_ASSERT(apartment_same_turf_footprint(slot.footprint_turfs, list(fixture_turf)), "A first-owner load must establish the exact configured interior footprint.")
	TEST_ASSERT(SSapartments.validate_apartment_shell_objects(slot, slot.footprint_turfs), "The first loaded owned shell must be protected before the slot publishes loaded state.")
	TEST_ASSERT(SSapartments.validate_apartment_shell_objects(instance, instance.footprint_turfs), "First ownership must preserve valid block-level protection for permanent district architecture.")
	TEST_ASSERT(QDELETED(old_vacant_shell), "The block-owned embedded vacant shell must be retired after replacement instead of surviving as an ordinary duplicate.")
	var/live_owned_windows = 0
	for(var/obj/structure/window/reinforced/window in fixture_turf)
		if(!QDELETED(window))
			live_owned_windows++
	TEST_ASSERT_EQUAL(live_owned_windows, 1, "First ownership must leave exactly one protected replacement window in the interior footprint.")

	var/datum/apartment_save_state/loaded_state = SSapartments.get_apartment_save_state(slot)
	TEST_ASSERT(SSapartments.save_and_unload_loaded_apartment(slot.owner_ckey, slot.owner_slot_index, "first-owner lifecycle test", slot, loaded_state?.load_generation), "The first owned interior must unload through the real protected vacant-shell transaction.")
	TEST_ASSERT(!slot.is_loaded, "A successful owned unload must publish the slot as vacant.")
	TEST_ASSERT(SSapartments.validate_apartment_shell_objects(slot, slot.footprint_turfs), "The replacement vacant shell must remain slot-protected after owned unload.")
	TEST_ASSERT(SSapartments.validate_apartment_shell_objects(instance, instance.footprint_turfs), "Owned unload must retain independent protection for permanent block architecture.")
	var/live_vacant_windows = 0
	for(var/obj/structure/window/reinforced/window in fixture_turf)
		if(!QDELETED(window))
			live_vacant_windows++
	TEST_ASSERT_EQUAL(live_vacant_windows, 1, "Owned unload must replace the interior with exactly one protected vacant-shell window.")

	interior_template.during_load_callback = CALLBACK(src, PROC_REF(invalidate_authority_during_load), slot)
	var/turf/stale_landing = SSapartments.ensure_slot_loaded(slot)
	interior_template.during_load_callback = null
	TEST_ASSERT(race_mutated_authority_was_valid, "The district race must alter a schema-valid authority document rather than taking the generic malformed-authority rejection path.")
	TEST_ASSERT(race_authority_invalidated, "The race fixture must invalidate the authenticated authority generation while the replacement load is yielded.")
	TEST_ASSERT_NULL(stale_landing, "A district load whose captured authority generation disappears during yield must publish no stale landing.")
	TEST_ASSERT_NULL(SSapartments.active_owned_apartments[old_owner_key], "A stale district load must not publish its old owner's container after authority revalidation fails.")
	TEST_ASSERT(slot.quarantined, "A physically mutated district load that loses authority mid-yield must fail closed behind the slot quarantine gate.")
	TEST_ASSERT(!slot.is_loading, "A stale district load must release its sole per-slot loading gate after cleanup.")
	for(var/obj/created as anything in interior_template.test_created_atoms)
		TEST_ASSERT(QDELETED(created), "A stale district load must delete every exact staged template root before releasing the loading gate.")

	SSapartments.unregister_slot_cap_signals(slot)
	SSapartments.detach_apartment_layout(slot)
	SSapartments.detach_apartment_shell_objects(slot)
	SSapartments.detach_district_block_shell(instance)
	SSapartments.active_owned_apartments -= old_owner_key
	if((district_id in SSdistricts.district_definitions) && SSdistricts.district_definitions[district_id] == definition)
		if(had_old_definition)
			SSdistricts.district_definitions[district_id] = old_definition
		else
			SSdistricts.district_definitions -= district_id
	if((district_id in SSdistricts.districts) && SSdistricts.districts[district_id] == district)
		if(had_old_district)
			SSdistricts.districts[district_id] = old_district
		else
			SSdistricts.districts -= district_id
	if((instance.block_instance_id in SSdistricts.block_instances) && SSdistricts.block_instances[instance.block_instance_id] == instance)
		if(had_old_instance)
			SSdistricts.block_instances[instance.block_instance_id] = old_instance
		else
			SSdistricts.block_instances -= instance.block_instance_id
	if((district_id in SSdistricts.blocks_by_building_number) && SSdistricts.blocks_by_building_number[district_id] == installed_buildings)
		if(had_old_buildings)
			SSdistricts.blocks_by_building_number[district_id] = old_buildings
		else
			SSdistricts.blocks_by_building_number -= district_id
	if(SScondos.condo_templates["trusted-template"] == interior_template)
		if(had_old_template)
			SScondos.condo_templates["trusted-template"] = old_template
		else
			SScondos.condo_templates -= "trusted-template"
	qdel(interior_template)
	qdel(vacant_template)
	qdel(district)
	qdel(definition)
	fixture_turf = locate(original_turf.x, original_turf.y, original_turf.z)
	fixture_turf.ChangeTurf(original_turf_type, original_baseturfs, CHANGETURF_IGNORE_APARTMENT_SHELL)
	fixture_turf = locate(original_turf.x, original_turf.y, original_turf.z)
	fixture_turf.change_area(apartment_area, original_area)
	qdel(apartment_area)


/datum/unit_test/apartment_legacy_load_authority_race
	parent_type = /datum/unit_test/apartment_lifecycle
	var/owner_ckey
	var/owner_slot_index
	var/sale_authorized = FALSE
	var/authority_invalidated = FALSE
	var/mutated_authority_was_valid = FALSE

/datum/unit_test/apartment_legacy_load_authority_race/proc/invalidate_legacy_authority_during_load()
	sale_authorized = SSapartments.save_loaded_apartment_for_sale(owner_ckey, owner_slot_index)
	var/datum/json_database/apartment_authority/database = SSapartments.get_authority_database(owner_ckey, owner_slot_index)
	var/list/mutated_authority = database?.get()?.Copy()
	mutated_authority["owner_display_name"] = "Schema-valid legacy race mutation"
	var/list/owner = SSapartments.content_store.normalized_owner(owner_ckey, owner_slot_index)
	mutated_authority_was_valid = SSapartments.content_store.is_valid_authority(mutated_authority, owner)
	var/datum/json_database_write_result/result = database?.replace_and_save(mutated_authority)
	authority_invalidated = !!result?.success

/datum/unit_test/apartment_legacy_load_authority_race/Run()
	install_unload_test_store()
	var/datum/turf_reservation/condo/seed_reservation = new
	tracked_reservations |= seed_reservation
	var/list/io_fixture = seed_unload_io_state(seed_reservation, "legacy_load_race")
	var/datum/apartment_save_state/old_state = io_fixture["state"]
	owner_ckey = old_state.owner_ckey
	owner_slot_index = old_state.owner_slot_index
	var/owner_key = old_state.owner_key
	SSapartments.active_owned_apartments -= owner_key
	seed_reservation.apartment_save_state = null
	tracked_states -= old_state
	qdel(old_state)

	var/datum/map_template/condo/apartment_lifecycle_test/template = new
	template.name = "Yielding legacy authority fixture"
	var/old_template = SScondos.condo_templates["trusted-template"]
	SScondos.condo_templates["trusted-template"] = template
	template.during_load_callback = CALLBACK(src, PROC_REF(invalidate_legacy_authority_during_load))
	var/turf/landing = SSapartments.prepare_apartment_reservation(owner_ckey, owner_slot_index)
	template.during_load_callback = null
	var/datum/turf_reservation/condo/published_reservation = SSapartments.active_owned_apartments[owner_key]
	if(published_reservation)
		tracked_reservations |= published_reservation

	TEST_ASSERT(!sale_authorized, "Apartment sale verification must reject a legacy owner transition while reservation loading is yielded.")
	TEST_ASSERT(mutated_authority_was_valid, "The legacy race must alter a schema-valid authority document rather than taking the generic malformed-authority rejection path.")
	TEST_ASSERT(authority_invalidated, "The legacy race fixture must invalidate its server-owned authority inside the yielding loader.")
	TEST_ASSERT_NULL(landing, "A legacy load must not return a landing after its captured authority changes during template load.")
	TEST_ASSERT_NULL(published_reservation, "A stale legacy load must not publish its isolated reservation to the old owner.")
	TEST_ASSERT(!SSapartments.reservations_loading[owner_key], "Every stale legacy-load failure must release the per-owner loading gate through one tail.")
	for(var/obj/created as anything in template.test_created_atoms)
		TEST_ASSERT(QDELETED(created), "A stale legacy template result must delete every exact staged created root.")
		TEST_ASSERT(!is_apartment_shell_protected(created), "A stale legacy staged root must not retain provisional protection after cleanup.")

	if(old_template)
		SScondos.condo_templates["trusted-template"] = old_template
	else
		SScondos.condo_templates -= "trusted-template"
	qdel(template)


/datum/unit_test/apartment_cached_slot_reentry_revalidates_authority
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_cached_slot_reentry_revalidates_authority/Run()
	install_unload_test_store()
	var/datum/turf_reservation/condo/physical_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(physical_reservation, "The cached reentry fixture must allocate an isolated physical coordinate.")
	if(!physical_reservation)
		return
	tracked_reservations |= physical_reservation
	var/turf/apartment_turf = physical_reservation.bottom_left_turfs[1]
	apartment_turf = apartment_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/district_slot/slot = new
	tracked_slots |= slot
	var/list/io_fixture = seed_unload_io_state(slot, "cached_reentry")
	var/datum/apartment_save_state/state = io_fixture["state"]
	var/owner_key = state.owner_key
	var/datum/map_template/condo/apartment_lifecycle_test/template = new
	template.name = "Cached reentry authority fixture"
	var/had_old_template = ("trusted-template" in SScondos.condo_templates)
	var/old_template = SScondos.condo_templates["trusted-template"]
	SScondos.condo_templates["trusted-template"] = template
	slot.bottom_left = apartment_turf
	slot.loaded_template = template
	slot.footprint_turfs = list(apartment_turf)
	var/obj/structure/window/reinforced/shell = new(apartment_turf)
	TEST_ASSERT(SSapartments.capture_apartment_layout(slot), "The cached reentry fixture must begin with an authenticated structural layout.")
	TEST_ASSERT(SSapartments.capture_apartment_shell_objects(slot, list(shell)), "The cached reentry fixture must begin with a protected live shell.")
	var/obj/structure/closet/carrier = track_atom(new /obj/structure/closet(apartment_turf))
	var/mob/living/carbon/human/consistent/occupant = make_minded_human("CachedReentryOccupant", 4, carrier)
	var/turf/original_return_location = allocate_safe_evacuation_turf()
	SSapartments.remember_return_location(occupant, original_return_location)
	SSapartments.active_owned_apartments -= owner_key

	TEST_ASSERT_NULL(SSapartments.ensure_slot_loaded(slot), "Cached loaded reentry must reject a slot whose active container/save-state tuple is stale.")
	TEST_ASSERT(slot.quarantined, "A cached loaded slot whose authenticated publication tuple disappeared must fail closed.")
	TEST_ASSERT_NULL(SSapartments.active_owned_apartments[owner_key], "Cached stale reentry must never republish from mutable slot owner fields.")
	TEST_ASSERT(slot.is_loaded && slot.bottom_left == apartment_turf && (apartment_turf in slot.footprint_turfs), "Cached authority quarantine must retain the loaded physical publication until a fresh checkpoint and controlled unload can succeed.")
	TEST_ASSERT(!QDELETED(occupant) && occupant.loc == carrier, "Cached authority quarantine must not move a nested occupant or destructively clear its live apartment in the admission path.")
	TEST_ASSERT_EQUAL(SSapartments.get_return_location(occupant), original_return_location, "Cached in-place quarantine must preserve the occupant's return key.")
	TEST_ASSERT(!QDELETED(shell) && is_apartment_shell_protected(shell), "Cached in-place quarantine must preserve the exact authenticated shell protection.")
	TEST_ASSERT(SSapartments.get_apartment_layout(slot)?.validate_structural_floors(), "Cached in-place quarantine must preserve the authenticated structural layout.")
	var/obj/machinery/door/airlock/district_slot/door = track_atom(new /obj/machinery/door/airlock/district_slot(run_loc_floor_bottom_left))
	door.resolved_slot = slot
	TEST_ASSERT(!door.open(), "The public slot door must remain shut while the cached apartment is quarantined in place.")

	SSapartments.detach_apartment_layout(slot)
	SSapartments.detach_apartment_shell_objects(slot)
	if(SScondos.condo_templates["trusted-template"] == template)
		if(had_old_template)
			SScondos.condo_templates["trusted-template"] = old_template
		else
			SScondos.condo_templates -= "trusted-template"
	qdel(template)


/datum/unit_test/apartment_cached_legacy_reentry_revalidates_authority
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_cached_legacy_reentry_revalidates_authority/proc/publish_waiting_stale_reservation(owner_key, datum/turf_reservation/condo/reservation)
	SSapartments.active_owned_apartments[owner_key] = reservation
	SSapartments.reservations_loading -= owner_key

/datum/unit_test/apartment_cached_legacy_reentry_revalidates_authority/proc/mutate_cached_authority(datum/json_database/apartment_authority/database, owner_ckey, owner_slot_index, display_name)
	var/list/mutated_authority = database?.get()?.Copy()
	mutated_authority["owner_display_name"] = display_name
	var/list/owner = SSapartments.content_store.normalized_owner(owner_ckey, owner_slot_index)
	TEST_ASSERT(SSapartments.content_store.is_valid_authority(mutated_authority, owner), "A cached legacy rejection fixture must retain a structurally valid private authority document.")
	var/datum/json_database_write_result/result = database?.replace_and_save(mutated_authority)
	return !!result?.success

/datum/unit_test/apartment_cached_legacy_reentry_revalidates_authority/Run()
	install_unload_test_store()
	var/datum/map_template/condo/apartment_lifecycle_test/template = new
	template.name = "Cached legacy reentry fixture"

	var/datum/turf_reservation/condo/direct_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(direct_reservation, "The direct cached legacy fixture must allocate an isolated physical reservation.")
	if(!direct_reservation)
		qdel(template)
		return
	tracked_reservations |= direct_reservation
	var/had_old_template = ("trusted-template" in SScondos.condo_templates)
	var/old_template = SScondos.condo_templates["trusted-template"]
	SScondos.condo_templates["trusted-template"] = template
	var/turf/direct_turf = direct_reservation.bottom_left_turfs[1]
	direct_turf = direct_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	direct_reservation.condo_template = template
	var/list/direct_fixture = seed_unload_io_state(direct_reservation, "cached_legacy_direct")
	var/datum/apartment_save_state/direct_state = direct_fixture["state"]
	var/datum/json_database/apartment_authority/direct_database = direct_fixture["database"]
	var/obj/structure/window/reinforced/direct_shell = track_atom(new /obj/structure/window/reinforced(direct_turf))
	TEST_ASSERT(SSapartments.capture_apartment_layout(direct_reservation), "The cached legacy fixture must start with an authenticated structural layout.")
	TEST_ASSERT(SSapartments.capture_apartment_shell_objects(direct_reservation, list(direct_shell)), "The cached legacy fixture must start with protected live shell architecture.")
	TEST_ASSERT(mutate_cached_authority(direct_database, direct_state.owner_ckey, direct_state.owner_slot_index, "Direct stale cached legacy"), "The direct cached legacy fixture must commit its schema-valid authority mutation.")
	TEST_ASSERT_NULL(SSapartments.prepare_apartment_reservation(direct_state.owner_ckey, direct_state.owner_slot_index), "A directly cached legacy reservation must reject current authority drift before returning its landing turf.")
	TEST_ASSERT(direct_reservation.quarantined, "A cached legacy reservation whose live publication tuple is stale must remain quarantined and inaccessible.")
	TEST_ASSERT(!QDELETED(direct_shell) && is_apartment_shell_protected(direct_shell), "Cached legacy rejection must retain the authenticated loaded shell instead of exposing ordinary mutable architecture.")

	var/datum/turf_reservation/condo/waiting_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(waiting_reservation, "The queued cached legacy fixture must allocate an isolated physical reservation.")
	if(waiting_reservation)
		tracked_reservations |= waiting_reservation
		var/turf/waiting_turf = waiting_reservation.bottom_left_turfs[1]
		waiting_turf = waiting_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
		waiting_reservation.condo_template = template
		var/list/waiting_fixture = seed_unload_io_state(waiting_reservation, "cached_legacy_wait")
		var/datum/apartment_save_state/waiting_state = waiting_fixture["state"]
		var/datum/json_database/apartment_authority/waiting_database = waiting_fixture["database"]
		var/waiting_key = waiting_state.owner_key
		var/obj/structure/window/reinforced/waiting_shell = track_atom(new /obj/structure/window/reinforced(waiting_turf))
		TEST_ASSERT(SSapartments.capture_apartment_layout(waiting_reservation), "The queued cached legacy fixture must start with an authenticated structural layout.")
		TEST_ASSERT(SSapartments.capture_apartment_shell_objects(waiting_reservation, list(waiting_shell)), "The queued cached legacy fixture must start with protected live shell architecture.")
		SSapartments.active_owned_apartments -= waiting_key
		TEST_ASSERT(mutate_cached_authority(waiting_database, waiting_state.owner_ckey, waiting_state.owner_slot_index, "Queued stale cached legacy"), "The queued cached legacy fixture must commit its schema-valid authority mutation.")
		SSapartments.reservations_loading[waiting_key] = TRUE
		addtimer(CALLBACK(src, PROC_REF(publish_waiting_stale_reservation), waiting_key, waiting_reservation), 1)
		TEST_ASSERT_NULL(SSapartments.prepare_apartment_reservation(waiting_state.owner_ckey, waiting_state.owner_slot_index), "A waiter must reauthenticate the just-published legacy reservation before draining to its landing turf.")
		TEST_ASSERT(waiting_reservation.quarantined, "A stale reservation published while a waiter is queued must be quarantined before the queue drains.")
		TEST_ASSERT(!SSapartments.reservations_loading[waiting_key], "The queued legacy entry path must release its owner loading gate exactly once.")
		TEST_ASSERT(!QDELETED(waiting_shell) && is_apartment_shell_protected(waiting_shell), "Queued cached rejection must retain authenticated shell protection.")

	var/datum/turf_reservation/condo/relocation_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(relocation_reservation, "The relocation-queue cached legacy fixture must allocate an isolated physical reservation.")
	if(relocation_reservation)
		tracked_reservations |= relocation_reservation
		var/turf/relocation_turf = relocation_reservation.bottom_left_turfs[1]
		relocation_turf = relocation_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
		relocation_reservation.condo_template = template
		var/list/relocation_fixture = seed_unload_io_state(relocation_reservation, "cached_legacy_queue")
		var/datum/apartment_save_state/relocation_state = relocation_fixture["state"]
		var/datum/json_database/apartment_authority/relocation_database = relocation_fixture["database"]
		var/obj/structure/window/reinforced/relocation_shell = track_atom(new /obj/structure/window/reinforced(relocation_turf))
		TEST_ASSERT(SSapartments.capture_apartment_layout(relocation_reservation), "The relocation-queue fixture must start with an authenticated structural layout.")
		TEST_ASSERT(SSapartments.capture_apartment_shell_objects(relocation_reservation, list(relocation_shell)), "The relocation-queue fixture must start with protected live shell architecture.")
		var/turf/relocation_origin = allocate_safe_evacuation_turf()
		var/mob/living/carbon/human/consistent/relocating = make_minded_human(relocation_state.owner_ckey, relocation_state.owner_slot_index, relocation_origin, FALSE)
		var/datum/client_interface/mock_client = new
		relocating.mock_client = mock_client
		mock_client.mob = relocating
		var/list/old_relocation_queue = SSapartments.relocation_queue
		var/list/relocation_entry = list(
			"mob" = WEAKREF(relocating),
			"owner_ckey" = relocation_state.owner_ckey,
			"owner_slot_index" = relocation_state.owner_slot_index,
			"attempts" = 0,
		)
		SSapartments.relocation_queue = list(relocation_entry)
		TEST_ASSERT(mutate_cached_authority(relocation_database, relocation_state.owner_ckey, relocation_state.owner_slot_index, "Relocation stale cached legacy"), "The relocation-queue fixture must commit its schema-valid authority mutation after enqueue and before drain.")
		SSapartments.process_relocation_queue()
		TEST_ASSERT_EQUAL(get_turf(relocating), relocation_origin, "A relocation queue drain must not move a claimant into a cached reservation whose authority changed after enqueue.")
		TEST_ASSERT_NULL(relocating.screens["apartment_relocation"], "A rejected relocation queue attempt must always clear its loading fullscreen.")
		TEST_ASSERT_EQUAL(relocation_entry["attempts"], 3, "The bounded drain must record each rejected retry instead of treating stale authority as a successful relocation.")
		TEST_ASSERT_EQUAL(length(SSapartments.relocation_queue), 0, "The configured three-attempt drain must eventually drop one persistently stale relocation entry.")
		TEST_ASSERT(relocation_reservation.quarantined, "Relocation drain must leave the stale cached reservation quarantined.")
		TEST_ASSERT(SSapartments.get_apartment_layout(relocation_reservation)?.validate_structural_floors(), "Relocation rejection must retain the cached reservation's authenticated structural layout.")
		TEST_ASSERT(!QDELETED(relocation_shell) && is_apartment_shell_protected(relocation_shell), "Relocation rejection must retain authenticated cached shell protection.")
		SSapartments.relocation_queue = old_relocation_queue
		relocating.mock_client = null
		mock_client.mob = null
		qdel(mock_client)

	if(SScondos.condo_templates["trusted-template"] == template)
		if(had_old_template)
			SScondos.condo_templates["trusted-template"] = old_template
		else
			SScondos.condo_templates -= "trusted-template"
	qdel(template)


/datum/unit_test/apartment_load_authority_token_compares_full_document
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_load_authority_token_compares_full_document/Run()
	install_unload_test_store()
	var/datum/turf_reservation/condo/reservation = new
	tracked_reservations |= reservation
	var/list/fixture = seed_unload_io_state(reservation, "full_authority")
	var/datum/apartment_save_state/state = fixture["state"]
	var/datum/json_database/apartment_authority/database = fixture["database"]
	var/list/baseline = fixture["authority"]
	var/datum/apartment_content_store_result/second_generation = unload_test_store.commit(
		state.owner_ckey,
		state.owner_slot_index,
		database,
		baseline.Copy(),
		list("objects" = list(), "turfs" = list(), APARTMENT_RECORD_ENVIRONMENT = list()),
	)
	TEST_ASSERT(second_generation.success, "The full-authority token fixture must establish a real current+previous content generation pair.")
	if(!second_generation.success)
		return
	baseline = second_generation.authority.Copy()
	var/list/mutation_rows = list(
		list("name" = "presentation", "changes" = list("owner_display_name" = "Changed display name")),
		list("name" = "template", "changes" = list("template_key" = "other-schema-valid-template-key")),
		list("name" = "price and acquisition", "changes" = list(
			"base_price" = baseline["base_price"] + 1,
			"purchase_price_paid" = baseline["purchase_price_paid"] + 2,
			"acquired_at" = "2026-08-31 01:00:00",
			"acquired_round_id" = "schema-valid-mutated-round",
		)),
		list("name" = "previous and recovery", "changes" = list(
			"previous_sha256" = repeat_string(64, "a"),
			"last_recovered_at" = "2026-08-31 01:00:02",
			"last_recovered_round_id" = "schema-valid-recovery-round",
		)),
	)
	var/list/owner = SSapartments.content_store.normalized_owner(state.owner_ckey, state.owner_slot_index)
	for(var/list/row as anything in mutation_rows)
		var/datum/json_database_write_result/restored = database.replace_and_save(baseline.Copy())
		TEST_ASSERT(restored?.success, "The full-authority token fixture must restore its authenticated baseline before the [row["name"]] row.")
		var/list/record = SSapartments.get_apartment_record(state.owner_ckey, state.owner_slot_index)
		var/datum/apartment_load_authority_token/token = SSapartments.capture_apartment_load_authority_token(record, reservation, TRUE)
		TEST_ASSERT(token, "The full-authority token fixture must capture a valid baseline token before the [row["name"]] row.")
		TEST_ASSERT(SSapartments.revalidate_apartment_load_authority_token(token), "A freshly captured [row["name"]] token must validate immediately before mutation.")
		var/list/mutated = baseline.Copy()
		var/list/changes = row["changes"]
		for(var/field in changes)
			mutated[field] = changes[field]
		TEST_ASSERT(SSapartments.content_store.is_valid_authority(mutated, owner), "The [row["name"]] mutation must remain schema-valid so the test reaches exact-copy comparison.")
		var/datum/json_database_write_result/changed = database.replace_and_save(mutated)
		TEST_ASSERT(changed?.success, "The full-authority token fixture must commit its [row["name"]] mutation.")
		TEST_ASSERT(!SSapartments.revalidate_apartment_load_authority_token(token), "A captured load token must reject schema-valid [row["name"]] authority drift.")
		qdel(token)

	// Real authenticated content commit: both current and previous generation/digest fields change coherently.
	database.replace_and_save(baseline.Copy())
	var/list/generation_record = SSapartments.get_apartment_record(state.owner_ckey, state.owner_slot_index)
	var/datum/apartment_load_authority_token/generation_token = SSapartments.capture_apartment_load_authority_token(generation_record, reservation, TRUE)
	TEST_ASSERT(SSapartments.revalidate_apartment_load_authority_token(generation_token), "The real-generation token must validate immediately before a new authenticated commit.")
	var/datum/apartment_content_store_result/third_generation = unload_test_store.commit(
		state.owner_ckey,
		state.owner_slot_index,
		database,
		baseline.Copy(),
		list("objects" = list(list("type" = "/obj/item/paper", "offset_x" = 0, "offset_y" = 0)), "turfs" = list(), APARTMENT_RECORD_ENVIRONMENT = list()),
	)
	TEST_ASSERT(third_generation.success, "The token fixture must commit a real third content generation.")
	TEST_ASSERT(!SSapartments.revalidate_apartment_load_authority_token(generation_token), "A token must reject a coherent real content-generation/current+previous digest advance.")
	qdel(generation_token)
	baseline = third_generation.authority.Copy()

	// Database identity is part of the token even if the replacement contains byte-equivalent authority.
	var/list/identity_record = SSapartments.get_apartment_record(state.owner_ckey, state.owner_slot_index)
	var/datum/apartment_load_authority_token/database_token = SSapartments.capture_apartment_load_authority_token(identity_record, reservation, TRUE)
	var/replacement_database_path = "[unload_test_store.authority_path(state.owner_ckey, state.owner_slot_index)].identity"
	tracked_unload_paths |= replacement_database_path
	fdel(replacement_database_path)
	fdel("[replacement_database_path].savebac")
	var/datum/apartment_json_test_probe/identity_probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/identity_database = new(replacement_database_path, 1024 * 1024, identity_probe)
	tracked_unload_databases |= identity_database
	identity_database.replace_and_save(baseline.Copy())
	SSapartments.authority_registries[state.owner_key] = identity_database
	TEST_ASSERT(!SSapartments.revalidate_apartment_load_authority_token(database_token), "A byte-equivalent replacement authority database must fail exact database identity.")
	SSapartments.authority_registries[state.owner_key] = database
	qdel(database_token)

	// Active-container identity, save-state identity, and load generation are independent publication authorities.
	var/list/container_record = SSapartments.get_apartment_record(state.owner_ckey, state.owner_slot_index)
	var/datum/apartment_load_authority_token/container_token = SSapartments.capture_apartment_load_authority_token(container_record, reservation, TRUE)
	var/datum/turf_reservation/condo/other_reservation = new
	tracked_reservations |= other_reservation
	SSapartments.active_owned_apartments[state.owner_key] = other_reservation
	TEST_ASSERT(!SSapartments.revalidate_apartment_load_authority_token(container_token), "A token must reject replacement of its exact active container identity.")
	SSapartments.active_owned_apartments[state.owner_key] = reservation
	qdel(container_token)

	var/list/state_record = SSapartments.get_apartment_record(state.owner_ckey, state.owner_slot_index)
	var/datum/apartment_load_authority_token/state_token = SSapartments.capture_apartment_load_authority_token(state_record, reservation, TRUE)
	var/datum/apartment_save_state/replacement_state = new(reservation, state.owner_key, state.owner_ckey, state.owner_slot_index, state.load_generation)
	SSapartments.set_apartment_save_state(reservation, replacement_state)
	TEST_ASSERT(!SSapartments.revalidate_apartment_load_authority_token(state_token), "A field-equivalent replacement save-state datum must fail exact save-state identity.")
	SSapartments.set_apartment_save_state(reservation, state)
	qdel(replacement_state)
	qdel(state_token)

	var/list/generation_state_record = SSapartments.get_apartment_record(state.owner_ckey, state.owner_slot_index)
	var/datum/apartment_load_authority_token/state_generation_token = SSapartments.capture_apartment_load_authority_token(generation_state_record, reservation, TRUE)
	state.load_generation++
	TEST_ASSERT(!SSapartments.revalidate_apartment_load_authority_token(state_generation_token), "A token must reject an in-place save-state load-generation advance.")
	state.load_generation--
	qdel(state_generation_token)

	// District identity remains exact even when both private authority and the live owner ledger move together.
	var/datum/district_slot/district_slot = new
	tracked_slots |= district_slot
	var/list/district_fixture = seed_unload_io_state(district_slot, "full_district_tuple")
	var/datum/apartment_save_state/district_state = district_fixture["state"]
	var/datum/json_database/apartment_authority/district_database = district_fixture["database"]
	var/list/original_district_authority = district_fixture["authority"].Copy()
	var/datum/district_block_instance/original_instance = district_slot.block_instance
	var/list/district_record = SSapartments.get_apartment_record(district_state.owner_ckey, district_state.owner_slot_index)
	var/datum/apartment_load_authority_token/district_token = SSapartments.capture_apartment_load_authority_token(district_record, district_slot, TRUE)
	TEST_ASSERT(SSapartments.revalidate_apartment_load_authority_token(district_token), "A freshly captured district-tuple token must validate immediately.")
	var/datum/district_block_instance/reassigned_instance = new
	reassigned_instance.district_id = "schema_valid_reassigned_district"
	reassigned_instance.block_instance_id = "schema_valid_reassigned_block"
	reassigned_instance.building_number = 1
	reassigned_instance.slots["[district_slot.slot_index]"] = district_slot
	var/datum/district/reassigned_district = new
	reassigned_district.district_id = reassigned_instance.district_id
	reassigned_district.block_instance_ids = list(reassigned_instance.block_instance_id)
	var/had_reassigned_district = (reassigned_district.district_id in SSdistricts.districts)
	var/old_reassigned_district = SSdistricts.districts[reassigned_district.district_id]
	var/had_reassigned_instance = (reassigned_instance.block_instance_id in SSdistricts.block_instances)
	var/old_reassigned_instance = SSdistricts.block_instances[reassigned_instance.block_instance_id]
	var/had_reassigned_buildings = (reassigned_district.district_id in SSdistricts.blocks_by_building_number)
	var/old_reassigned_buildings = SSdistricts.blocks_by_building_number[reassigned_district.district_id]
	var/list/reassigned_buildings = list("1" = reassigned_instance)
	SSdistricts.districts[reassigned_district.district_id] = reassigned_district
	SSdistricts.block_instances[reassigned_instance.block_instance_id] = reassigned_instance
	SSdistricts.blocks_by_building_number[reassigned_district.district_id] = reassigned_buildings
	district_slot.block_instance = reassigned_instance
	var/list/reassigned_authority = district_database.get().Copy()
	reassigned_authority["district_id"] = reassigned_instance.district_id
	reassigned_authority["block_instance_id"] = reassigned_instance.block_instance_id
	var/datum/json_database_write_result/reassigned_write = district_database.replace_and_save(reassigned_authority)
	TEST_ASSERT(reassigned_write?.success, "The coherent district reassignment fixture must commit its schema-valid private authority mutation.")
	TEST_ASSERT(SSapartments.authority_matches_district_assignment(reassigned_authority), "The district tuple mutation must keep the live owner ledger and private authority mutually consistent.")
	TEST_ASSERT(!SSapartments.revalidate_apartment_load_authority_token(district_token), "A token must reject a coherent district tuple plus matching-ledger reassignment.")
	district_slot.block_instance = original_instance
	var/datum/json_database_write_result/restored_district_write = district_database.replace_and_save(original_district_authority)
	TEST_ASSERT(restored_district_write?.success, "The district reassignment fixture must restore its exact original private authority document.")
	if((reassigned_district.district_id in SSdistricts.districts) && SSdistricts.districts[reassigned_district.district_id] == reassigned_district)
		if(had_reassigned_district)
			SSdistricts.districts[reassigned_district.district_id] = old_reassigned_district
		else
			SSdistricts.districts -= reassigned_district.district_id
	if((reassigned_instance.block_instance_id in SSdistricts.block_instances) && SSdistricts.block_instances[reassigned_instance.block_instance_id] == reassigned_instance)
		if(had_reassigned_instance)
			SSdistricts.block_instances[reassigned_instance.block_instance_id] = old_reassigned_instance
		else
			SSdistricts.block_instances -= reassigned_instance.block_instance_id
	if((reassigned_district.district_id in SSdistricts.blocks_by_building_number) \
		&& SSdistricts.blocks_by_building_number[reassigned_district.district_id] == reassigned_buildings)
		if(had_reassigned_buildings)
			SSdistricts.blocks_by_building_number[reassigned_district.district_id] = old_reassigned_buildings
		else
			SSdistricts.blocks_by_building_number -= reassigned_district.district_id
	qdel(reassigned_instance)
	qdel(reassigned_district)
	qdel(district_token)


/datum/unit_test/apartment_district_wait_revalidates_initial_authority
	parent_type = /datum/unit_test/apartment_lifecycle
	var/wait_mutation_succeeded = FALSE
	var/wait_mutation_was_valid = FALSE
	var/replacement_ckey = "districtwaitreplacement"
	var/replacement_slot_index = 18
	var/replacement_owner_key

/datum/unit_test/apartment_district_wait_revalidates_initial_authority/proc/finish_district_wait_with_authority_mutation(
	datum/json_database/apartment_authority/database,
	datum/district_slot/slot,
	datum/district/district,
)
	var/old_owner_key = SSapartments.owner_key(slot.owner_ckey, slot.owner_slot_index)
	replacement_owner_key = SSapartments.owner_key(replacement_ckey, replacement_slot_index)
	var/authority_path = unload_test_store.authority_path(replacement_ckey, replacement_slot_index)
	var/content_path = unload_test_store.content_path(replacement_ckey, replacement_slot_index)
	tracked_unload_paths |= authority_path
	tracked_unload_paths |= content_path
	fdel(authority_path)
	fdel("[authority_path].savebac")
	fdel(content_path)
	fdel("[content_path].savebac")
	var/datum/apartment_json_test_probe/probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/replacement_database = new(authority_path, 1024 * 1024, probe)
	tracked_unload_databases |= replacement_database
	install_tracked_registry_entry(tracked_authority_registry_entries, SSapartments.authority_registries, replacement_owner_key, replacement_database)
	var/list/replacement_authority = database?.get()?.Copy()
	replacement_authority["owner_ckey"] = replacement_ckey
	replacement_authority["owner_slot_index"] = replacement_slot_index
	replacement_authority["owner_display_name"] = "Replacement district wait owner"
	var/list/replacement_owner = SSapartments.content_store.normalized_owner(replacement_ckey, replacement_slot_index)
	wait_mutation_was_valid = SSapartments.content_store.is_valid_authority(replacement_authority, replacement_owner)
	var/datum/apartment_content_store_result/result = unload_test_store.commit(
		replacement_ckey,
		replacement_slot_index,
		replacement_database,
		replacement_authority,
		list("objects" = list(), "turfs" = list(), APARTMENT_RECORD_ENVIRONMENT = list()),
	)
	wait_mutation_succeeded = result.success
	if(wait_mutation_succeeded)
		track_current_registry_entry(tracked_owner_registry_entries, SSdistricts.slots_by_owner, old_owner_key)
		SSdistricts.slots_by_owner -= old_owner_key
		track_current_registry_entry(tracked_owner_registry_entries, SSdistricts.slots_by_owner, old_owner_key)
		slot.owner_ckey = replacement_ckey
		slot.owner_slot_index = replacement_slot_index
		slot.owner_display_name = "Replacement district wait owner"
		install_tracked_registry_entry(tracked_owner_registry_entries, SSdistricts.slots_by_owner, replacement_owner_key, slot)
	district.is_loaded = TRUE
	district.is_loading = FALSE

/datum/unit_test/apartment_district_wait_revalidates_initial_authority/Run()
	install_unload_test_store()
	var/datum/turf_reservation/condo/physical_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(physical_reservation, "The district-wait authority fixture must allocate an isolated physical coordinate.")
	if(!physical_reservation)
		return
	tracked_reservations |= physical_reservation
	var/turf/fixture_turf = physical_reservation.bottom_left_turfs[1]
	fixture_turf = fixture_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/fixture_x = fixture_turf.x
	var/fixture_y = fixture_turf.y
	var/fixture_z = fixture_turf.z
	var/area/original_area = fixture_turf.loc
	var/area/misc/condo/apartment_area = new
	fixture_turf.change_area(original_area, apartment_area)

	var/datum/district_slot/slot = new
	tracked_slots |= slot
	var/list/io_fixture = seed_unload_io_state(slot, "district_wait")
	var/datum/apartment_save_state/old_state = io_fixture["state"]
	var/datum/json_database/apartment_authority/database = io_fixture["database"]
	var/owner_key = old_state.owner_key
	SSapartments.active_owned_apartments -= owner_key
	slot.apartment_save_state = null
	tracked_states -= old_state
	qdel(old_state)
	var/datum/district_block_instance/instance = slot.block_instance
	var/district_id = instance.district_id
	instance.is_loaded = TRUE
	instance.building_number = 1
	instance.footprint_turfs = list(fixture_turf)
	instance.slots = list("1" = slot)
	slot.unit_number = 1
	slot.room_type = "normal"
	slot.is_loaded = FALSE

	var/datum/map_template/condo/apartment_lifecycle_test/interior_template = new
	interior_template.name = "District wait configured interior"
	var/datum/map_template/condo/apartment_lifecycle_test/vacant_template = new
	var/had_old_template = ("trusted-template" in SScondos.condo_templates)
	var/old_template = SScondos.condo_templates["trusted-template"]
	SScondos.condo_templates["trusted-template"] = interior_template
	var/datum/district_definition/definition = new
	definition.district_id = district_id
	definition.interior_templates_by_room_type = list("normal" = interior_template)
	definition.vacant_templates_by_room_type = list("normal" = vacant_template)
	var/datum/district/district = new
	district.district_id = district_id
	district.z_value = fixture_turf.z
	district.z_values = list(fixture_turf.z)
	district.block_instance_ids = list(instance.block_instance_id)
	district.is_loaded = FALSE
	district.is_loading = TRUE
	district.vacant_count = CONFIG_GET(number/district_vacancy_floor)
	var/had_old_definition = (district_id in SSdistricts.district_definitions)
	var/old_definition = SSdistricts.district_definitions[district_id]
	var/had_old_district = (district_id in SSdistricts.districts)
	var/old_district = SSdistricts.districts[district_id]
	var/had_old_instance = (instance.block_instance_id in SSdistricts.block_instances)
	var/old_instance = SSdistricts.block_instances[instance.block_instance_id]
	var/had_old_buildings = (district_id in SSdistricts.blocks_by_building_number)
	var/old_buildings = SSdistricts.blocks_by_building_number[district_id]
	var/list/installed_buildings = list("1" = instance)
	SSdistricts.district_definitions[district_id] = definition
	SSdistricts.districts[district_id] = district
	SSdistricts.block_instances[instance.block_instance_id] = instance
	SSdistricts.blocks_by_building_number[district_id] = installed_buildings

	var/obj/machinery/door/airlock/district_slot/front_door/front_door = track_atom(new /obj/machinery/door/airlock/district_slot/front_door(fixture_turf))
	var/obj/structure/window/reinforced/vacant_shell = track_atom(new /obj/structure/window/reinforced(fixture_turf))
	front_door.resolved_slot = slot
	slot.front_door = front_door
	TEST_ASSERT(SSapartments.capture_district_block_shell(instance, list(front_door, vacant_shell), instance.footprint_turfs), "The district-wait fixture must begin with authenticated block-owned shell architecture.")
	addtimer(CALLBACK(src, PROC_REF(finish_district_wait_with_authority_mutation), database, slot, district), 1)
	var/turf/landing = SSapartments.ensure_slot_loaded(slot)
	TEST_ASSERT(wait_mutation_was_valid && wait_mutation_succeeded, "The district wait must atomically establish a schema-valid replacement authority and ledger assignment while ensure_district_loaded yields.")
	TEST_ASSERT_EQUAL(slot.owner_ckey, replacement_ckey, "The district-wait callback must leave the slot assigned to the replacement owner for the subsequent legitimate entry attempt.")
	TEST_ASSERT_NULL(landing, "The stale requester must not inherit a district slot that was reassigned while its district was loading.")
	TEST_ASSERT(!slot.is_loading, "A pre-template district authority failure must release the public slot loading gate.")
	TEST_ASSERT(!slot.is_loaded, "A pre-template district authority failure must not publish loaded slot state.")
	TEST_ASSERT_NULL(SSapartments.active_owned_apartments[owner_key], "A pre-template district authority failure must not publish an active container.")
	TEST_ASSERT_NULL(SSapartments.active_owned_apartments[replacement_owner_key], "The stale request must not publish even the replacement owner's container before that owner enters.")
	TEST_ASSERT_EQUAL(length(interior_template.test_created_atoms), 0, "Authority must be revalidated immediately after district load, before any owned template root is created.")
	TEST_ASSERT(!QDELETED(vacant_shell) && is_apartment_shell_protected(vacant_shell), "A pre-template rejection must leave the original authenticated vacant shell protected.")
	TEST_ASSERT(!slot.quarantined, "A pre-template authority rejection must not quarantine unchanged physical slot state.")
	var/turf/replacement_landing = SSapartments.ensure_slot_loaded(slot)
	TEST_ASSERT_EQUAL(replacement_landing, fixture_turf, "The legitimately reassigned owner must be able to load the unchanged protected slot after the stale request is rejected.")
	TEST_ASSERT_EQUAL(SSapartments.active_owned_apartments[replacement_owner_key], slot, "The replacement owner's own request must publish only its exact active slot.")

	SSapartments.active_owned_apartments -= owner_key
	SSapartments.active_owned_apartments -= replacement_owner_key
	var/datum/apartment_save_state/published_state = SSapartments.get_apartment_save_state(slot)
	if(published_state)
		tracked_states -= published_state
		slot.apartment_save_state = null
		qdel(published_state)
	SSapartments.unregister_slot_cap_signals(slot)
	SSapartments.detach_apartment_layout(slot)
	SSapartments.detach_apartment_shell_objects(slot)
	SSapartments.detach_district_block_shell(instance)
	if((district_id in SSdistricts.district_definitions) && SSdistricts.district_definitions[district_id] == definition)
		if(had_old_definition)
			SSdistricts.district_definitions[district_id] = old_definition
		else
			SSdistricts.district_definitions -= district_id
	if((district_id in SSdistricts.districts) && SSdistricts.districts[district_id] == district)
		if(had_old_district)
			SSdistricts.districts[district_id] = old_district
		else
			SSdistricts.districts -= district_id
	if((instance.block_instance_id in SSdistricts.block_instances) && SSdistricts.block_instances[instance.block_instance_id] == instance)
		if(had_old_instance)
			SSdistricts.block_instances[instance.block_instance_id] = old_instance
		else
			SSdistricts.block_instances -= instance.block_instance_id
	if((district_id in SSdistricts.blocks_by_building_number) && SSdistricts.blocks_by_building_number[district_id] == installed_buildings)
		if(had_old_buildings)
			SSdistricts.blocks_by_building_number[district_id] = old_buildings
		else
			SSdistricts.blocks_by_building_number -= district_id
	if(SScondos.condo_templates["trusted-template"] == interior_template)
		if(had_old_template)
			SScondos.condo_templates["trusted-template"] = old_template
		else
			SScondos.condo_templates -= "trusted-template"
	qdel(interior_template)
	qdel(vacant_template)
	fixture_turf = locate(fixture_x, fixture_y, fixture_z)
	fixture_turf.change_area(apartment_area, original_area)
	qdel(apartment_area)
	qdel(district)
	qdel(definition)


/datum/unit_test/apartment_shell_capture_rejects_unrelated_yield_spawn
	parent_type = /datum/unit_test/apartment_lifecycle
	var/turf/spawn_turf
	var/obj/structure/window/reinforced/unrelated_shell

/datum/unit_test/apartment_shell_capture_rejects_unrelated_yield_spawn/proc/spawn_unrelated_supported_shell()
	unrelated_shell = track_atom(new /obj/structure/window/reinforced(spawn_turf))

/datum/unit_test/apartment_shell_capture_rejects_unrelated_yield_spawn/Run()
	var/datum/turf_reservation/condo/physical_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(physical_reservation, "The capture provenance fixture must allocate an isolated physical coordinate.")
	if(!physical_reservation)
		return
	tracked_reservations |= physical_reservation
	spawn_turf = physical_reservation.bottom_left_turfs[1]
	spawn_turf = spawn_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	var/datum/district_slot/slot = new
	tracked_slots |= slot
	slot.bottom_left = spawn_turf
	slot.footprint_turfs = list(spawn_turf)
	var/datum/map_template/condo/apartment_lifecycle_test/template = new
	template.during_load_callback = CALLBACK(src, PROC_REF(spawn_unrelated_supported_shell))
	var/datum/apartment_protected_template_load/result = new
	var/datum/apartment_living_arrival_barrier/living_only/load_window = new(slot.footprint_turfs)
	TEST_ASSERT(load_window.load_window_is_safe(slot.footprint_turfs), "The unrelated-shell fixture must establish its exact living-arrival load window.")
	TEST_ASSERT(SSapartments.load_protected_slot_template(slot, template, spawn_turf, slot.footprint_turfs, result, load_window), "The trusted template root must still complete its protected capture when an unrelated supported object initializes during the yield.")
	TEST_ASSERT(QDELETED(unrelated_shell), "A supported object absent from the loader's exact created roots/dependencies must be removed instead of inheriting provisional shell protection.")
	TEST_ASSERT_EQUAL(length(result.shell_components), 1, "Only the trusted template-created shell family may leave the capture window protected.")
	var/obj/trusted_shell = template.test_created_atoms[1]
	TEST_ASSERT(!QDELETED(trusted_shell) && is_apartment_shell_protected(trusted_shell), "The exact trusted template-created shell must retain committed protection.")
	TEST_ASSERT(SSapartments.discard_uninstalled_protected_template_load(result), "The uninstalled trusted result must retain sole cleanup ownership after provenance filtering.")
	TEST_ASSERT(SSapartments.retire_successful_apartment_load_window(load_window, slot.footprint_turfs, "unrelated-shell unit-test cleanup"), "The unrelated-shell fixture must retire its still-safe load window explicitly.")
	qdel(result)
	qdel(template)


/datum/unit_test/apartment_checkpoint_rejects_authority_replacement
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_checkpoint_rejects_authority_replacement/proc/replace_with_schema_valid_authority(
	datum/json_database/apartment_authority/database,
	datum/apartment_save_state/state,
	display_name,
)
	var/list/replacement = database?.get()?.Copy()
	replacement["owner_display_name"] = display_name
	var/list/owner = SSapartments.content_store.normalized_owner(state.owner_ckey, state.owner_slot_index)
	TEST_ASSERT(SSapartments.content_store.is_valid_authority(replacement, owner), "The checkpoint authority-race fixture must remain schema-valid.")
	var/datum/json_database_write_result/result = database?.replace_and_save(replacement)
	return !!result?.success

/datum/unit_test/apartment_checkpoint_rejects_authority_replacement/Run()
	install_unload_test_store()

	var/datum/district_slot/direct_slot = new
	tracked_slots |= direct_slot
	var/list/direct_fixture = seed_unload_io_state(direct_slot, "checkpoint_auth_direct")
	var/datum/apartment_save_state/apartment_unload_io_test/direct_state = direct_fixture["state"]
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/direct_database = direct_fixture["database"]
	var/list/direct_bound_authority = direct_state.authority_snapshot.Copy()
	TEST_ASSERT(replace_with_schema_valid_authority(direct_database, direct_state, "Hostile checkpoint replacement"), "The direct checkpoint fixture must replace its private authority before capture.")
	direct_database.main_write_attempts = 0
	unload_test_store.content_main_write_attempts = 0
	direct_state.fake_fingerprint = "dirty-after-authority-replacement"
	SSapartments.mark_apartment_dirty(direct_slot, "checkpoint authority replacement", 0)
	var/direct_saved_revision = direct_state.saved_revision
	var/direct_last_fingerprint = direct_state.last_fingerprint
	TEST_ASSERT(!SSapartments.checkpoint_apartment_save_state(direct_state, FALSE, TRUE, 0), "A dirty checkpoint must reject a schema-valid authority replacement instead of adopting it.")
	TEST_ASSERT_EQUAL(direct_state.vars["checkpoint_failure_reason"], APARTMENT_UNLOAD_FAILURE_AUTHORITY, "Authority replacement must return the typed authority checkpoint failure.")
	TEST_ASSERT_EQUAL(direct_state.capture_count, 0, "Authority must be revalidated before canonical live capture begins.")
	TEST_ASSERT_EQUAL(direct_state.commit_count, 0, "Authority replacement must fail before the authenticated content commit seam.")
	TEST_ASSERT_EQUAL(unload_test_store.content_main_write_attempts, 0, "A hostile replacement checkpoint must write no content generation.")
	TEST_ASSERT_EQUAL(direct_database.main_write_attempts, 0, "A hostile replacement checkpoint must write no authority generation.")
	TEST_ASSERT(deep_compare_list(direct_state.authority_snapshot, direct_bound_authority), "Rejected authority replacement must preserve the exact old bound state publication.")
	TEST_ASSERT_EQUAL(direct_state.saved_revision, direct_saved_revision, "Rejected authority replacement must not claim its dirty revision was saved.")
	TEST_ASSERT_EQUAL(direct_state.last_fingerprint, direct_last_fingerprint, "Rejected authority replacement must not advance the clean fingerprint.")

	var/datum/district_slot/unload_slot = new
	tracked_slots |= unload_slot
	var/list/unload_fixture = seed_unload_io_state(unload_slot, "checkpoint_auth_unload")
	var/datum/apartment_save_state/apartment_unload_io_test/unload_state = unload_fixture["state"]
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/unload_database = unload_fixture["database"]
	var/list/unload_bound_authority = unload_state.authority_snapshot.Copy()
	TEST_ASSERT(replace_with_schema_valid_authority(unload_database, unload_state, "Hostile unload replacement"), "The unload checkpoint fixture must replace its private authority before prepare.")
	unload_database.main_write_attempts = 0
	unload_test_store.content_main_write_attempts = 0
	unload_state.fake_fingerprint = "dirty-unload-after-authority-replacement"
	SSapartments.mark_apartment_dirty(unload_slot, "unload authority replacement", 0)
	var/datum/apartment_unload_transaction/transaction = new(
		SSapartments,
		unload_state.owner_ckey,
		unload_state.owner_slot_index,
		"authority replacement regression",
		unload_slot,
		unload_state.load_generation,
	)
	TEST_ASSERT(!transaction.prepare(), "Unload preparation must reject a loaded state whose complete bound authority was replaced.")
	TEST_ASSERT_EQUAL(transaction.failure_reason, APARTMENT_UNLOAD_FAILURE_AUTHORITY, "Unload preparation must preserve the typed authority failure instead of collapsing it into a generic checkpoint failure.")
	TEST_ASSERT_EQUAL(unload_state.capture_count, 0, "Unload authority rejection must happen before canonical capture.")
	TEST_ASSERT_EQUAL(unload_state.commit_count, 0, "Unload authority rejection must happen before content commit.")
	TEST_ASSERT_EQUAL(unload_test_store.content_main_write_attempts, 0, "Rejected unload authority must write no content generation.")
	TEST_ASSERT_EQUAL(unload_database.main_write_attempts, 0, "Rejected unload authority must write no authority generation.")
	TEST_ASSERT(deep_compare_list(unload_state.authority_snapshot, unload_bound_authority), "Rejected unload authority must preserve the old bound state publication.")
	qdel(transaction)


/datum/unit_test/apartment_checkpoint_rebinds_committed_authority
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_checkpoint_rebinds_committed_authority/Run()
	install_unload_test_store()
	var/datum/map_template/condo/apartment_lifecycle_test/template = new
	template.name = "Checkpoint rebind cached fixture"
	var/old_template = SScondos.condo_templates["trusted-template"]
	SScondos.condo_templates["trusted-template"] = template

	var/datum/turf_reservation/condo/legacy_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(legacy_reservation, "The legitimate legacy checkpoint fixture must allocate an isolated reservation.")
	if(!legacy_reservation)
		if(old_template)
			SScondos.condo_templates["trusted-template"] = old_template
		else
			SScondos.condo_templates -= "trusted-template"
		qdel(template)
		return
	tracked_reservations |= legacy_reservation
	var/turf/legacy_turf = legacy_reservation.bottom_left_turfs[1]
	legacy_turf = legacy_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
	legacy_reservation.condo_template = template
	var/list/legacy_fixture = seed_unload_io_state(legacy_reservation, "checkpoint_rebind_legacy")
	var/datum/apartment_save_state/apartment_unload_io_test/legacy_state = legacy_fixture["state"]
	var/datum/json_database/apartment_authority/legacy_database = legacy_fixture["database"]
	var/list/expected_objects = list(list(
		"type" = "/obj/item/storage/box",
		"dir" = EAST,
		"offset_x" = 0,
		"offset_y" = 0,
		"vars" = list("name" = "Nested checkpoint root", "icon_state" = "box"),
		"contents" = list(list(
			"type" = "/obj/item/paper",
			"dir" = SOUTH,
			"vars" = list("name" = "Nested checkpoint child"),
		)),
	))
	var/list/expected_turfs = list(list(
		"type" = "/turf/open/floor/carpet",
		"dir" = NORTH,
		"offset_x" = 0,
		"offset_y" = 0,
	))
	var/list/expected_environment = list(
		"breaker" = FALSE,
		"gas_preset" = "nitrogen",
		"temperature" = 290,
		"lights" = list("0,0,2" = list("on" = FALSE, "color" = "#AABBCC", "level" = 3)),
	)
	// Persisted content is read back through JSON. Freeze the expectation through the same representation so
	// order-sensitive deep_compare_list() does not confuse associative-key reordering with a content mutation.
	var/list/expected_record = safe_json_decode(json_encode(list(
		"objects" = expected_objects,
		"turfs" = expected_turfs,
		APARTMENT_RECORD_ENVIRONMENT = expected_environment,
	), JSON_PRETTY_PRINT))
	TEST_ASSERT(islist(expected_record), "The non-empty checkpoint expectation must have a valid canonical JSON representation.")
	legacy_state.fake_objects = expected_objects
	legacy_state.fake_turfs = expected_turfs
	legacy_state.fake_environment = expected_environment
	var/obj/structure/window/reinforced/legacy_shell = track_atom(new /obj/structure/window/reinforced(legacy_turf))
	TEST_ASSERT(SSapartments.capture_apartment_layout(legacy_reservation), "The legitimate legacy checkpoint fixture must begin with authenticated layout.")
	TEST_ASSERT(SSapartments.capture_apartment_shell_objects(legacy_reservation, list(legacy_shell)), "The legitimate legacy checkpoint fixture must begin with protected shell.")
	legacy_state.fake_fingerprint = "legitimate-legacy-change"
	SSapartments.mark_apartment_dirty(legacy_reservation, "legitimate legacy checkpoint", 0)
	TEST_ASSERT(SSapartments.checkpoint_apartment_save_state(legacy_state, FALSE, TRUE, 0), "A legitimate legacy content change must commit successfully.")
	TEST_ASSERT(deep_compare_list(legacy_state.authority_snapshot, legacy_database.get()), "A successful checkpoint must atomically bind the exact committed legacy authority backing copy.")
	var/datum/apartment_content_store_result/legacy_committed = unload_test_store.load_authenticated(legacy_state.owner_ckey, legacy_state.owner_slot_index, legacy_database)
	TEST_ASSERT(legacy_committed.success && !legacy_committed.recovered_previous, "The non-empty checkpoint fixture must authenticate from the current committed generation.")
	TEST_ASSERT(deep_compare_list(legacy_committed.content?["objects"], expected_record?["objects"]), "A successful checkpoint must bind the exact non-empty nested object graph captured before the commit seam.")
	TEST_ASSERT(deep_compare_list(legacy_committed.content?["turfs"], expected_record?["turfs"]), "A successful checkpoint must bind the exact non-empty turf finish list captured before the commit seam.")
	TEST_ASSERT(deep_compare_list(legacy_committed.content?["environment"], expected_record?[APARTMENT_RECORD_ENVIRONMENT]), "A successful checkpoint must bind the exact non-empty nested environment state captured before the commit seam.")
	qdel(legacy_committed)
	TEST_ASSERT(SSapartments.apartment_save_state_authority_matches(legacy_state), "The newly committed legacy state must immediately authenticate against its rebound publication.")
	TEST_ASSERT_EQUAL(legacy_state.saved_revision, legacy_state.revision, "Only a successfully rebound legacy commit may mark its revision clean.")
	TEST_ASSERT_EQUAL(SSapartments.prepare_apartment_reservation(legacy_state.owner_ckey, legacy_state.owner_slot_index), legacy_turf, "Immediate cached legacy reentry must remain healthy after a legitimate autosave commit.")
	TEST_ASSERT(!legacy_reservation.quarantined, "A legitimate autosave commit must not make cached legacy reentry quarantine itself.")

	var/datum/turf_reservation/condo/district_reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(district_reservation, "The legitimate district checkpoint fixture must allocate an isolated coordinate.")
	if(district_reservation)
		tracked_reservations |= district_reservation
		var/turf/district_turf = district_reservation.bottom_left_turfs[1]
		district_turf = district_turf.ChangeTurf(/turf/open/floor/plating, list(/turf/open/floor/plating))
		var/datum/district_slot/slot = new
		tracked_slots |= slot
		var/list/district_fixture = seed_unload_io_state(slot, "checkpoint_rebind_district")
		var/datum/apartment_save_state/apartment_unload_io_test/district_state = district_fixture["state"]
		var/datum/json_database/apartment_authority/district_database = district_fixture["database"]
		slot.bottom_left = district_turf
		slot.loaded_template = template
		slot.footprint_turfs = list(district_turf)
		var/obj/structure/window/reinforced/district_shell = track_atom(new /obj/structure/window/reinforced(district_turf))
		TEST_ASSERT(SSapartments.capture_apartment_layout(slot), "The legitimate district checkpoint fixture must begin with authenticated layout.")
		TEST_ASSERT(SSapartments.capture_apartment_shell_objects(slot, list(district_shell)), "The legitimate district checkpoint fixture must begin with protected shell.")
		district_state.fake_fingerprint = "legitimate-district-change"
		SSapartments.mark_apartment_dirty(slot, "legitimate district checkpoint", 0)
		TEST_ASSERT(SSapartments.checkpoint_apartment_save_state(district_state, FALSE, TRUE, 0), "A legitimate district content change must commit successfully.")
		TEST_ASSERT(deep_compare_list(district_state.authority_snapshot, district_database.get()), "A successful checkpoint must atomically bind the exact committed district authority backing copy.")
		TEST_ASSERT(SSapartments.apartment_save_state_authority_matches(district_state), "The newly committed district state must immediately authenticate against its rebound publication.")
		TEST_ASSERT_EQUAL(district_state.saved_revision, district_state.revision, "Only a successfully rebound district commit may mark its revision clean.")
		TEST_ASSERT_EQUAL(SSapartments.ensure_slot_loaded(slot), district_turf, "Immediate cached district reentry must remain healthy after a legitimate autosave commit.")
		TEST_ASSERT(!slot.quarantined, "A legitimate autosave commit must not make cached district reentry quarantine itself.")

	if(old_template)
		SScondos.condo_templates["trusted-template"] = old_template
	else
		SScondos.condo_templates -= "trusted-template"
	qdel(template)


/datum/unit_test/apartment_checkpoint_rejects_unverifiable_commit_result
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_checkpoint_rejects_unverifiable_commit_result/Run()
	install_unload_test_store()
	var/alternate_database_path = unload_test_store.authority_path("checkpointwrongdatabase", 99)
	tracked_unload_paths |= alternate_database_path
	fdel(alternate_database_path)
	fdel("[alternate_database_path].savebac")
	var/datum/apartment_json_test_probe/alternate_probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/alternate_database = new(alternate_database_path, 1024 * 1024, alternate_probe)
	tracked_unload_databases |= alternate_database
	for(var/result_mode in list(
		"missing_database_ref",
		"wrong_database_ref",
		"missing_load_status",
		"wrong_load_status",
		"missing_authority",
		"mismatched_authority",
		"missing_content",
		"mismatched_objects",
		"mismatched_turfs",
		"mismatched_environment",
		"mismatched_content_generation",
		"wrong_reason",
		"recovered_previous",
		"mutated_state_database_ref",
		"mutated_state_load_status",
		"mutated_state_authority",
		"mutated_snapshot_fingerprint",
		"mutated_state_authority_and_fingerprint",
		"mutated_state_authority_and_container",
		"mutated_immutable_authority",
		"mutated_previous_digest",
	))
		var/datum/district_slot/slot = new
		tracked_slots |= slot
		var/list/io_fixture = seed_unload_io_state(slot, "checkpoint_result_[result_mode]", /datum/apartment_save_state/apartment_checkpoint_result_test)
		var/datum/apartment_save_state/apartment_checkpoint_result_test/state = io_fixture["state"]
		var/datum/json_database/apartment_authority/database = io_fixture["database"]
		state.result_mode = result_mode
		state.alternate_database = alternate_database
		var/datum/weakref/bound_database_ref = state.authority_database_ref
		var/bound_load_status = state.authority_load_status
		var/datum/weakref/bound_container_ref = state.container_ref
		var/list/bound_authority = state.authority_snapshot.Copy()
		var/old_disk_generation = database.get()["current_generation"]
		var/old_saved_revision = state.saved_revision
		var/old_fingerprint = state.last_fingerprint
		state.fake_fingerprint = "changed-[result_mode]"
		SSapartments.mark_apartment_dirty(slot, "unverifiable commit result", 0)

		var/checkpoint_succeeded = SSapartments.checkpoint_apartment_save_state(state, FALSE, TRUE, 0)
		if(result_mode == "mutated_state_authority_and_container")
			// The container mismatch represents a concurrent lifecycle change and is not part of the authority
			// rollback contract. Restore only the test seam so the shared fixture teardown still owns this state.
			state.container_ref = bound_container_ref
		TEST_ASSERT(!checkpoint_succeeded, "A disk-successful commit with [result_mode] must fail closed instead of claiming a saved revision.")
		TEST_ASSERT(database.get()["current_generation"] > old_disk_generation, "The [result_mode] fixture must prove the authenticated disk commit completed before its returned basis was rejected.")
		if(result_mode == "mutated_immutable_authority" || result_mode == "mutated_previous_digest")
			TEST_ASSERT(state.authority_mutation_succeeded, "The [result_mode] fixture must replace the committed backing with a separately schema-valid authority before testing transition rejection.")
		TEST_ASSERT_EQUAL(state.vars["checkpoint_failure_reason"], APARTMENT_UNLOAD_FAILURE_AUTHORITY, "An unverifiable [result_mode] commit result must surface the typed authority failure.")
		TEST_ASSERT_EQUAL(state.saved_revision, old_saved_revision, "An unverifiable [result_mode] result must not advance saved revision.")
		TEST_ASSERT_EQUAL(state.last_fingerprint, old_fingerprint, "An unverifiable [result_mode] result must not advance the clean fingerprint.")
		TEST_ASSERT_EQUAL(state.authority_database_ref, bound_database_ref, "An unverifiable [result_mode] result must restore the exact pre-commit private-database weakref.")
		TEST_ASSERT_EQUAL(state.authority_load_status, bound_load_status, "An unverifiable [result_mode] result must restore the exact pre-commit database load status.")
		TEST_ASSERT(deep_compare_list(state.authority_snapshot, bound_authority), "An unverifiable [result_mode] result must preserve the prior bound authority instead of recapturing arbitrary current state.")

	var/datum/district_slot/nonadvancing_slot = new
	tracked_slots |= nonadvancing_slot
	var/list/nonadvancing_fixture = seed_unload_io_state(nonadvancing_slot, "checkpoint_result_nonadvancing")
	var/datum/apartment_save_state/nonadvancing_state = nonadvancing_fixture["state"]
	var/datum/json_database/apartment_authority/nonadvancing_database = nonadvancing_fixture["database"]
	var/datum/apartment_content_store_result/current_result = unload_test_store.load_authenticated(nonadvancing_state.owner_ckey, nonadvancing_state.owner_slot_index, nonadvancing_database)
	TEST_ASSERT(current_result.success && !current_result.recovered_previous, "The non-advancing fixture must begin with one authenticated current generation.")
	var/current_generation = current_result.authority?["current_generation"]
	var/list/current_record = list(
		"objects" = current_result.content?["objects"],
		"turfs" = current_result.content?["turfs"],
		APARTMENT_RECORD_ENVIRONMENT = current_result.content?["environment"],
	)
	var/datum/apartment_content_store_result/nonadvancing_success = new(
		TRUE,
		APARTMENT_CONTENT_STORE_SUCCESS,
		current_result.content,
		current_result.authority,
		FALSE,
		nonadvancing_database,
		nonadvancing_database.get_load_status(),
	)
	TEST_ASSERT(!nonadvancing_state.accept_committed_snapshot_result(
		SSapartments,
		nonadvancing_success,
		nonadvancing_database,
		nonadvancing_database.get_load_status(),
		nonadvancing_state.authority_database_ref,
		nonadvancing_state.authority_snapshot.Copy(),
		current_record,
		current_generation,
	), "A success result that merely republishes the already-bound generation must not mark a dirty checkpoint clean.")
	TEST_ASSERT_EQUAL(nonadvancing_database.get()["current_generation"], current_generation, "The non-advancing row must prove no new generation was committed.")
	qdel(nonadvancing_success)
	qdel(current_result)

	var/datum/district_slot/post_bind_slot = new
	tracked_slots |= post_bind_slot
	var/list/post_bind_fixture = seed_unload_io_state(post_bind_slot, "checkpoint_post_bind_rollback")
	var/datum/apartment_save_state/post_bind_state = post_bind_fixture["state"]
	var/datum/json_database/apartment_authority/post_bind_database = post_bind_fixture["database"]
	var/datum/weakref/post_bind_old_database_ref = post_bind_state.authority_database_ref
	var/post_bind_old_load_status = post_bind_state.authority_load_status
	var/list/post_bind_old_authority = post_bind_state.authority_snapshot.Copy()
	var/post_bind_old_generation = post_bind_old_authority["current_generation"]
	var/list/post_bind_record = list("objects" = list(), "turfs" = list(), APARTMENT_RECORD_ENVIRONMENT = list())
	var/datum/apartment_content_store_result/post_bind_commit = unload_test_store.commit(
		post_bind_state.owner_ckey,
		post_bind_state.owner_slot_index,
		post_bind_database,
		post_bind_old_authority,
		post_bind_record,
	)
	TEST_ASSERT(post_bind_commit.success, "The post-bind rollback fixture must first commit a valid authenticated successor generation.")
	var/datum/controller/subsystem/apartments/apartment_checkpoint_post_bind_failure_test/post_bind_subsystem = new
	post_bind_subsystem.content_store = unload_test_store
	post_bind_subsystem.authority_registries[post_bind_state.owner_key] = post_bind_database
	post_bind_subsystem.reject_bound_authority = TRUE
	TEST_ASSERT(!post_bind_state.accept_committed_snapshot_result(
		post_bind_subsystem,
		post_bind_commit,
		post_bind_database,
		post_bind_old_load_status,
		post_bind_old_database_ref,
		post_bind_old_authority,
		post_bind_record,
		post_bind_old_generation,
	), "A failure after candidate binding must reject the checkpoint instead of exposing the unverified publication.")
	TEST_ASSERT_EQUAL(post_bind_state.authority_database_ref, post_bind_old_database_ref, "Post-bind failure must atomically restore the exact prior database weakref.")
	TEST_ASSERT_EQUAL(post_bind_state.authority_load_status, post_bind_old_load_status, "Post-bind failure must atomically restore the exact prior database status.")
	TEST_ASSERT(deep_compare_list(post_bind_state.authority_snapshot, post_bind_old_authority), "Post-bind failure must atomically restore the exact prior authority document.")
	TEST_ASSERT(post_bind_database.get()["current_generation"] > post_bind_old_generation, "Post-bind rollback must not disguise that the authenticated disk generation itself advanced.")
	post_bind_subsystem.content_store = null
	post_bind_subsystem.authority_registries -= post_bind_state.owner_key
	qdel(post_bind_subsystem)
	qdel(post_bind_commit)

	var/datum/district_slot/clean_mismatch_slot = new
	tracked_slots |= clean_mismatch_slot
	var/list/clean_mismatch_fixture = seed_unload_io_state(clean_mismatch_slot, "checkpoint_clean_district_mismatch")
	var/datum/apartment_save_state/clean_mismatch_state = clean_mismatch_fixture["state"]
	SSdistricts.slots_by_owner -= clean_mismatch_state.owner_key
	unload_test_store.content_main_write_attempts = 0
	TEST_ASSERT(!SSapartments.checkpoint_apartment_save_state(clean_mismatch_state, FALSE, TRUE, 0), "A clean no-write checkpoint must fail closed when the district ledger no longer matches its bound private authority.")
	TEST_ASSERT_EQUAL(clean_mismatch_state.checkpoint_failure_reason, APARTMENT_UNLOAD_FAILURE_AUTHORITY, "A clean district mismatch must surface the typed authority failure.")
	TEST_ASSERT_EQUAL(unload_test_store.content_main_write_attempts, 0, "A clean district mismatch must fail before any content write.")
	SSdistricts.slots_by_owner[clean_mismatch_state.owner_key] = clean_mismatch_slot


/datum/unit_test/apartment_district_boot_pin_failure_state
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_district_boot_pin_failure_state/Run()
	var/datum/controller/subsystem/districts/apartment_lifecycle_test/test_districts = new
	test_districts.fallback_fixture_turf = run_loc_floor_bottom_left
	var/datum/district_definition/definition = new
	definition.district_id = "boot_pin_failure"
	definition.preload_block_count = 0
	var/datum/district/district = new
	district.district_id = definition.district_id
	var/datum/district_block_instance/instance = new
	instance.block_instance_id = "boot_pin_failure_1"
	instance.district_id = definition.district_id
	instance.is_loaded = TRUE
	district.block_instance_ids = list(instance.block_instance_id)
	test_districts.districts[definition.district_id] = district
	test_districts.block_instances[instance.block_instance_id] = instance
	test_districts.failing_physical_block_id = instance.block_instance_id

	TEST_ASSERT(!test_districts.pin_founding_blocks(definition), "Boot pinning must propagate a replayed block's protected unload failure.")
	TEST_ASSERT(district.quarantined, "A post-commit boot pin failure must quarantine the district.")
	TEST_ASSERT(district.is_unloading, "Boot pinning must preserve the quarantine unload gate instead of reopening the district.")
	TEST_ASSERT(district.is_loaded, "Boot pinning must preserve loaded runtime state when the replayed block remains physically present.")
	TEST_ASSERT(instance.is_loaded, "A failed boot pin unload must leave the surviving block tracked as loaded.")
	TEST_ASSERT_EQUAL(district.quarantine_reason, APARTMENT_UNLOAD_FAILURE_PHYSICAL, "Boot pinning must preserve the typed physical failure reason.")

	qdel(instance)
	qdel(district)
	qdel(definition)
	qdel(test_districts)

/datum/unit_test/apartment_district_boot_pin_batches_excess_blocks
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_district_boot_pin_batches_excess_blocks/Run()
	var/datum/controller/subsystem/districts/apartment_lifecycle_test/test_districts = new
	test_districts.fallback_fixture_turf = run_loc_floor_bottom_left
	var/datum/district_definition/definition = new
	definition.district_id = "boot_pin_batch_failure"
	definition.preload_block_count = 1
	var/datum/district/district = new
	district.district_id = definition.district_id
	district.is_loaded = TRUE
	var/datum/district_block_instance/pinned_instance = new
	pinned_instance.block_instance_id = "boot_pin_batch_failure_1"
	pinned_instance.district_id = definition.district_id
	pinned_instance.is_loaded = TRUE
	var/datum/district_block_instance/first_excess = new
	first_excess.block_instance_id = "boot_pin_batch_failure_2"
	first_excess.district_id = definition.district_id
	first_excess.is_loaded = TRUE
	var/datum/district_block_instance/second_excess = new
	second_excess.block_instance_id = "boot_pin_batch_failure_3"
	second_excess.district_id = definition.district_id
	second_excess.is_loaded = TRUE
	district.block_instance_ids = list(
		pinned_instance.block_instance_id,
		first_excess.block_instance_id,
		second_excess.block_instance_id,
	)
	test_districts.districts[definition.district_id] = district
	test_districts.block_instances[pinned_instance.block_instance_id] = pinned_instance
	test_districts.block_instances[first_excess.block_instance_id] = first_excess
	test_districts.block_instances[second_excess.block_instance_id] = second_excess
	test_districts.failing_preflight_block_id = second_excess.block_instance_id

	TEST_ASSERT(!test_districts.pin_founding_blocks(definition), "Boot pinning must batch every excess replay block so a later preflight failure aborts the whole set.")
	TEST_ASSERT(pinned_instance.is_pinned, "The first configured founding block must retain the deterministic pinned selection on batch failure.")
	TEST_ASSERT(first_excess.is_loaded, "A block before the failing excess block must remain physically/runtime loaded after the global precommit abort.")
	TEST_ASSERT(second_excess.is_loaded, "The failing excess block must remain loaded after its preflight rejects the batch.")
	TEST_ASSERT(district.is_loaded, "A precommit boot-pin failure must preserve loaded district truth while every replayed block remains standing.")
	TEST_ASSERT(!district.quarantined && !district.is_unloading, "A controllable precommit boot-pin failure may reopen the district only after proving every excess block remained loaded.")
	TEST_ASSERT_EQUAL(test_districts.unload_coordinator_attempts, 1, "Every excess replay block must enter one global unload coordinator, not one coordinator per block.")
	for(var/phase in test_districts.observed_unload_phases)
		TEST_ASSERT(!findtext(phase, "physical:"), "No block may physically commit when any excess block fails global preflight; saw '[phase]'.")

	qdel(second_excess)
	qdel(first_excess)
	qdel(pinned_instance)
	qdel(district)
	qdel(definition)
	qdel(test_districts)


/datum/unit_test/apartment_block_unload_rejects_active_transition
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_block_unload_rejects_active_transition/Run()
	for(var/transition_case in list("district_unloading", "instance_loading"))
		var/datum/controller/subsystem/districts/apartment_lifecycle_test/test_districts = new
		test_districts.fallback_fixture_turf = run_loc_floor_bottom_left
		var/datum/district/district = new
		district.district_id = "block_unload_guard_[transition_case]"
		var/datum/district_block_instance/instance = new
		instance.block_instance_id = "block_unload_guard_instance_[transition_case]"
		instance.district_id = district.district_id
		instance.is_loaded = TRUE
		district.block_instance_ids = list(instance.block_instance_id)
		test_districts.districts[district.district_id] = district
		test_districts.block_instances[instance.block_instance_id] = instance
		if(transition_case == "district_unloading")
			district.is_unloading = TRUE
		else
			instance.is_loading = TRUE

		TEST_ASSERT(!test_districts.unload_block_instance(instance), "A block unload must reject the active [transition_case] transition instead of entering a second coordinator.")
		TEST_ASSERT_EQUAL(test_districts.unload_coordinator_attempts, 0, "The [transition_case] guard must reject before any unload coordinator work.")
		TEST_ASSERT(instance.is_loaded, "The [transition_case] guard must leave exact loaded block state unchanged.")

		qdel(instance)
		qdel(district)
		qdel(test_districts)


/datum/unit_test/apartment_district_reload_failure_stays_gated
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_district_reload_failure_stays_gated/Run()
	var/datum/controller/subsystem/districts/apartment_reload_test/test_districts = new
	var/datum/district/district = new
	district.district_id = "district_reload_failure"
	var/datum/district_block_instance/first_instance = new
	first_instance.block_instance_id = "district_reload_failure_1"
	first_instance.district_id = district.district_id
	var/datum/district_block_instance/second_instance = new
	second_instance.block_instance_id = "district_reload_failure_2"
	second_instance.district_id = district.district_id
	district.block_instance_ids = list(first_instance.block_instance_id, second_instance.block_instance_id)
	test_districts.districts[district.district_id] = district
	test_districts.block_instances[first_instance.block_instance_id] = first_instance
	test_districts.block_instances[second_instance.block_instance_id] = second_instance
	test_districts.failing_load_block_id = second_instance.block_instance_id

	TEST_ASSERT(!test_districts.ensure_district_loaded(district.district_id), "A partial district reload must return failure instead of publishing a loaded district.")
	TEST_ASSERT(first_instance.is_loaded, "The reload failure path must preserve exact truth for the block that physically loaded before the failure.")
	TEST_ASSERT(!second_instance.is_loaded, "The reload failure path must preserve exact truth for the block whose physical load failed.")
	TEST_ASSERT(!district.is_loaded, "A partial reload must never publish district loadedness.")
	TEST_ASSERT(district.quarantined && district.is_unloading, "A partial physical reload must remain behind quarantine and unload gates.")
	TEST_ASSERT_EQUAL(district.quarantine_reason, "district_block_load_failed", "A partial reload must retain a typed physical-load quarantine reason.")
	TEST_ASSERT(!district.is_loading, "The failed reload must release the loading flag while quarantine remains the admission gate.")
	TEST_ASSERT(!test_districts.ensure_district_loaded(district.district_id), "A repeated ensure must reject the quarantined partial reload instead of short-circuiting success.")
	TEST_ASSERT_EQUAL(length(test_districts.load_attempts), 2, "A quarantined repeat ensure must not start another block load attempt.")

	qdel(second_instance)
	qdel(first_instance)
	qdel(district)
	qdel(test_districts)


/datum/unit_test/apartment_district_preload_propagates_unload_failure
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_district_preload_propagates_unload_failure/Run()
	var/datum/controller/subsystem/districts/apartment_preload_unload_test/test_districts = new
	var/datum/district_definition/definition = new
	definition.district_id = "preload_unload_failure"
	definition.preload_block_count = 0
	var/datum/district/district = new
	district.district_id = definition.district_id
	district.z_value = run_loc_floor_bottom_left.z
	district.vacant_count = CONFIG_GET(number/district_vacancy_floor) - 1
	var/datum/district_block_instance/instance = new
	instance.block_instance_id = "preload_unload_failure_1"
	instance.district_id = definition.district_id
	instance.is_loaded = TRUE
	test_districts.district_definitions[definition.district_id] = definition
	test_districts.districts[definition.district_id] = district
	test_districts.spawn_result = instance

	TEST_ASSERT(!test_districts.run_block_preload(), "A create-then-unload preload must propagate its protected physical unload failure instead of reporting work success.")
	TEST_ASSERT(test_districts.unload_attempted, "The preload fixture must reach the create-then-unload route.")
	TEST_ASSERT(district.quarantined && district.is_unloading, "A failed preload teardown must retain quarantine and the unload gate.")
	TEST_ASSERT(instance.is_loaded, "A failed preload teardown must leave the surviving block tracked as loaded.")

	qdel(instance)
	qdel(district)
	qdel(definition)
	qdel(test_districts)

/datum/unit_test/apartment_sale_loaded_and_unloaded_routes
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_sale_loaded_and_unloaded_routes/Run()
	install_unload_test_store()
	var/datum/district_slot/unloaded_slot = new
	var/list/unloaded_fixture = seed_unload_io_state(unloaded_slot, "already_unloaded")
	var/datum/apartment_save_state/unloaded_state = unloaded_fixture["state"]
	SSapartments.active_owned_apartments -= unloaded_state.owner_key
	unloaded_slot.apartment_save_state = null
	tracked_states -= unloaded_state
	qdel(unloaded_state)
	unloaded_slot.is_loaded = FALSE
	TEST_ASSERT(SSapartments.save_loaded_apartment_for_sale(unloaded_slot.owner_ckey, unloaded_slot.owner_slot_index), "A real authenticated entitlement with no active container must sell without requiring a loaded transaction.")
	TEST_ASSERT(!SSapartments.save_loaded_apartment_for_sale("missing_sale_authority", 3), "An unloaded sale with missing private authority must fail closed.")

	var/datum/district_slot/corrupt_slot = new
	var/list/corrupt_fixture = seed_unload_io_state(corrupt_slot, "corrupt_unloaded_sale")
	var/datum/apartment_save_state/corrupt_state = corrupt_fixture["state"]
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/corrupt_database = corrupt_fixture["database"]
	SSapartments.active_owned_apartments -= corrupt_state.owner_key
	corrupt_slot.apartment_save_state = null
	tracked_states -= corrupt_state
	qdel(corrupt_state)
	corrupt_slot.is_loaded = FALSE
	var/datum/json_database_write_result/corrupt_write = corrupt_database.replace_and_save(list("not" = "authority"))
	TEST_ASSERT(corrupt_write.success, "The corrupt unloaded-sale authority fixture must reach disk.")
	TEST_ASSERT(!SSapartments.save_loaded_apartment_for_sale(corrupt_slot.owner_ckey, corrupt_slot.owner_slot_index), "An unloaded sale with corrupt private authority must fail closed.")

	var/list/loaded_fixture = make_live_escrow_slot("loaded_sale", /datum/turf_reservation/condo)
	var/datum/turf_reservation/condo/slot = loaded_fixture?["container"]
	TEST_ASSERT(slot, "The loaded-sale transaction fixture must allocate real governed legacy bounds.")
	if(!slot)
		return
	var/datum/apartment_save_state/state = loaded_fixture?["state"]
	SSapartments.mark_apartment_dirty(slot, "fixture", 0)
	TEST_ASSERT(SSapartments.save_loaded_apartment_for_sale(state.owner_ckey, state.owner_slot_index), "A loaded sale must cross the shared authenticated unload transaction.")
	TEST_ASSERT_NULL(SSapartments.active_owned_apartments[state.owner_key], "A loaded sale must clear its active container only after the transaction succeeds.")

	var/datum/turf_reservation/condo/recovery_reservation = new
	var/list/recovery_fixture = seed_unload_io_state(recovery_reservation, "loaded_sale_recovery")
	var/datum/apartment_save_state/apartment_unload_io_test/recovery_state = recovery_fixture["state"]
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/recovery_database = recovery_fixture["database"]
	var/list/current_recovery_authority = recovery_database.get()
	var/datum/apartment_content_store_result/recovery_second = unload_test_store.commit(recovery_state.owner_ckey, recovery_state.owner_slot_index, recovery_database, current_recovery_authority.Copy(), list("objects" = list(), "turfs" = list(), APARTMENT_RECORD_ENVIRONMENT = list()))
	TEST_ASSERT(recovery_second.success, "The loaded-sale recovery fixture must establish an authenticated backup.")
	rustg_file_write("{\"tampered\":true}", unload_test_store.content_path(recovery_state.owner_ckey, recovery_state.owner_slot_index))
	var/mob/living/carbon/human/consistent/recovery_owner = make_minded_human(recovery_state.owner_ckey, recovery_state.owner_slot_index, run_loc_floor_bottom_left)
	var/datum/computer_file/program/real_estate/program = new
	var/list/pre_sale_record = program.get_operator_apartment_record(recovery_owner)
	TEST_ASSERT(pre_sale_record && !pre_sale_record["content_available"], "The actual sale pre-read must not promote a backup while a newer live generation is active.")
	var/datum/apartment_content_store_result/still_recovered = unload_test_store.load_authenticated(recovery_state.owner_ckey, recovery_state.owner_slot_index, recovery_database)
	TEST_ASSERT(still_recovered.recovered_previous, "The actual sale pre-read must leave recovered_previous visible to the transaction.")
	TEST_ASSERT(!SSapartments.save_loaded_apartment_for_sale(recovery_state.owner_ckey, recovery_state.owner_slot_index), "A loaded sale must cancel instead of unloading newer live state against promoted older content.")
	TEST_ASSERT_EQUAL(SSapartments.active_owned_apartments[recovery_state.owner_key], recovery_reservation, "A recovery-blocked loaded sale must leave the live apartment active.")
	qdel(program)

/datum/unit_test/apartment_district_slot_unload_reentry
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_district_slot_unload_reentry/Run()
	install_unload_test_store()
	var/list/slot_fixture = make_live_escrow_slot("slot_reentry", /datum/district_slot)
	var/datum/district_slot/slot = slot_fixture?["slot"]
	TEST_ASSERT(slot, "The slot-reentry fixture must allocate real governed slot bounds.")
	if(!slot)
		return
	var/datum/apartment_save_state/state = slot_fixture?["state"]
	var/datum/apartment_unload_transaction/apartment_lifecycle_test/transaction = new(
		SSapartments,
		state.owner_ckey,
		state.owner_slot_index,
		"slot_reentry",
		slot,
		state.load_generation,
	)
	TEST_ASSERT(transaction.prepare(), "A valid district transaction must acquire its preflight guard.")
	TEST_ASSERT(slot.unload_in_progress, "The district slot itself must advertise unload before any possibly-yielding physical phase.")
	TEST_ASSERT_NULL(SSapartments.ensure_slot_loaded(slot), "ensure_slot_loaded must reject reentry while slot unload is active, even when is_loaded is already true.")
	TEST_ASSERT(transaction.finalize(TRUE), "The prepared district transaction must finalize through its shared cleanup tail.")
	TEST_ASSERT(!slot.unload_in_progress, "The shared cleanup tail must release the district slot unload gate.")
	qdel(transaction)

/datum/unit_test/apartment_district_unload_route_failure
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_district_unload_route_failure/Run()
	var/datum/controller/subsystem/districts/apartment_lifecycle_test/test_districts = new
	test_districts.fallback_fixture_turf = run_loc_floor_bottom_left
	var/datum/district/district = new
	district.district_id = "lifecycle_route"
	district.is_loaded = TRUE
	var/datum/district_block_instance/first = new
	first.block_instance_id = "first"
	first.district_id = district.district_id
	first.is_loaded = TRUE
	var/datum/district_block_instance/second = new
	second.block_instance_id = "second"
	second.district_id = district.district_id
	second.is_loaded = TRUE
	district.block_instance_ids = list(first.block_instance_id, second.block_instance_id)
	test_districts.districts[district.district_id] = district
	test_districts.block_instances[first.block_instance_id] = first
	test_districts.block_instances[second.block_instance_id] = second
	district.is_unloading = TRUE
	TEST_ASSERT(!test_districts.unload_district_blocks(district.district_id), "A second whole-district unload must reject while the first unload owns the district guard.")
	TEST_ASSERT(district.is_unloading, "A rejected concurrent unload must not clear the first unload's district guard.")
	TEST_ASSERT_EQUAL(length(test_districts.observed_unload_phases), 0, "A rejected concurrent unload must run no block teardown phase.")
	district.is_unloading = FALSE
	var/datum/district_slot/loading_slot = new
	loading_slot.owner_ckey = "districtloadingowner"
	loading_slot.owner_slot_index = 2
	loading_slot.is_loading = TRUE
	first.slots["1"] = loading_slot
	TEST_ASSERT(!test_districts.unload_district_blocks(district.district_id), "The production district route must abort while any owned slot load is in progress.")
	TEST_ASSERT_EQUAL(length(test_districts.observed_unload_phases), 0, "A slot load in progress must prevent every block teardown phase.")
	TEST_ASSERT(district.is_loaded && !district.is_unloading, "A load-race abort must leave the district loaded and release its unload gate.")
	first.slots = list()
	qdel(loading_slot)

	test_districts.failing_preflight_block_id = second.block_instance_id
	TEST_ASSERT(!test_districts.unload_district_blocks(district.district_id), "A later block preflight failure must abort the whole district before evacuation.")
	TEST_ASSERT(deep_compare_list(test_districts.observed_unload_phases, list("preflight:first", "preflight:second")), "Every target block up to the failure must preflight before any evacuation or physical commit.")
	TEST_ASSERT(district.is_loaded && !district.is_unloading && !district.quarantined, "A controllable preflight failure must leave the district loaded and reopen only its unload gate.")

	test_districts.observed_unload_phases = list()
	test_districts.failing_preflight_block_id = null
	test_districts.fail_evacuation = TRUE
	TEST_ASSERT(!test_districts.unload_district_blocks(district.district_id), "A union evacuation failure must abort before the first physical block commit.")
	TEST_ASSERT(deep_compare_list(test_districts.observed_unload_phases, list("preflight:first", "preflight:second", "evacuation")), "All block preflights must finish before one union evacuation, with no physical commit on evacuation failure.")
	TEST_ASSERT(!district.is_unloading && !district.quarantined, "A pre-commit evacuation failure must release the district unload gate without quarantine.")

	test_districts.observed_unload_phases = list()
	test_districts.fail_evacuation = FALSE
	TEST_ASSERT(test_districts.unload_district_blocks(district.district_id), "A fully preflighted and evacuated multi-block district must physically commit every block.")
	TEST_ASSERT(deep_compare_list(test_districts.observed_unload_phases, list("preflight:first", "preflight:second", "evacuation", "physical:first", "physical:second")), "No block may physically commit until every block preflight and the union evacuation have completed.")
	TEST_ASSERT(!district.is_loaded && !district.is_unloading, "A successful all-block commit must finalize district metadata and release its gate.")

	first.is_loaded = TRUE
	second.is_loaded = TRUE
	district.is_loaded = TRUE
	test_districts.observed_unload_phases = list()
	test_districts.failing_physical_block_id = second.block_instance_id
	TEST_ASSERT(!test_districts.unload_district_blocks(district.district_id), "An unexpected failure after physical commit begins must fail the district route.")
	TEST_ASSERT(deep_compare_list(test_districts.observed_unload_phases, list("preflight:first", "preflight:second", "evacuation", "physical:first", "physical:second")), "A second-block physical failure may occur only after global preflight and evacuation.")
	TEST_ASSERT(district.is_loaded && district.is_unloading && district.quarantined, "A post-commit district failure must remain unload-gated and quarantined rather than reopening.")
	qdel(test_districts)
	qdel(first)
	qdel(second)
	qdel(district)

/datum/unit_test/apartment_snapshot_manifest_completeness
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_snapshot_manifest_completeness/Run()
	for(var/mutation_kind in list("child", "root"))
		var/turf/fixture_turf = allocate_safe_evacuation_turf()
		TEST_ASSERT(fixture_turf, "The [mutation_kind] manifest fixture must allocate an isolated footprint turf.")
		if(!fixture_turf)
			continue
		var/obj/apartment_policy_test_node/container/first_root = track_atom(new /obj/apartment_policy_test_node/container(fixture_turf))
		var/obj/apartment_policy_test_node/manifest_mutator/mutating_root = track_atom(new /obj/apartment_policy_test_node/manifest_mutator(fixture_turf))
		mutating_root.side_effect_parent = mutation_kind == "child" ? first_root : fixture_turf
		var/datum/apartment_snapshot/snapshot = new
		var/datum/apartment_persistence_budget/budget = new
		var/list/visited = list()
		var/list/captured_roots = list(first_root, mutating_root)
		var/traversal_succeeded = TRUE
		for(var/root_index = 1; root_index <= length(captured_roots); root_index++)
			var/obj/root = captured_roots[root_index]
			var/datum/apartment_persistence_result/result = SSapartments.persistence_policy.measure_live_subtree(
				root,
				0,
				TRUE,
				budget,
				visited,
				manifest = snapshot,
				manifest_parent = fixture_turf,
				persistent_sibling_ordinal = root_index,
			)
			if(result.classification != APARTMENT_PERSIST_ALLOWED)
				traversal_succeeded = FALSE
				break
			snapshot.objects += list(result.canonical_entry)
			snapshot.live_roots += root
		TEST_ASSERT(traversal_succeeded, "The [mutation_kind] fixture's captured roots must themselves pass canonical traversal.")
		TEST_ASSERT(mutating_root.spawned_side_effect, "The controlled get_save_vars() fixture must introduce its persistent [mutation_kind] after the first root traversal.")
		if(mutating_root.spawned_side_effect)
			track_atom(mutating_root.spawned_side_effect)
		var/manifest_finalized = snapshot.finalize_live_manifest(visited, budget, list(fixture_turf), SSapartments.persistence_policy)
		TEST_ASSERT(!manifest_finalized, "Manifest finalization must reject a persistent [mutation_kind] introduced after its parent or footprint was traversed.")
		TEST_ASSERT(!snapshot.manifest_complete, "A graph changed by a late persistent [mutation_kind] must never become a sealed runtime manifest.")
		qdel(snapshot)

/datum/unit_test/apartment_escrow_lease_rejects_unauthorized_movement
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_escrow_lease_rejects_unauthorized_movement/Run()
	var/datum/district_slot/slot = new
	var/datum/apartment_save_state/state = make_lifecycle_state(slot, "lease_movement")
	var/turf/origin = run_loc_floor_bottom_left
	var/turf/destination = get_step(origin, EAST)

	var/obj/apartment_policy_test_node/ordinary_root = track_atom(new /obj/apartment_policy_test_node(origin))
	var/datum/component/apartment_persistence_tracker/ordinary_tracker = ordinary_root.AddComponent(/datum/component/apartment_persistence_tracker, state)
	var/datum/apartment_content_escrow/ordinary_escrow = new(APARTMENT_ESCROW_PHASE_BOUND)
	TEST_ASSERT(ordinary_tracker, "The ordinary-movement fixture must attach a real persistence tracker.")
	var/ordinary_lease_bound = ordinary_tracker?.bind_unload_lease(ordinary_escrow, ordinary_escrow.lease_id, APARTMENT_ESCROW_PHASE_BOUND)
	TEST_ASSERT(ordinary_lease_bound, "The ordinary-movement fixture must bind the exact escrow capability.")
	TEST_ASSERT(!ordinary_root.Move(destination), "Ordinary Move() must be blocked while the exact root is escrow-leased.")
	TEST_ASSERT_EQUAL(ordinary_root.loc, origin, "A blocked ordinary movement attempt must leave the exact root at its captured location.")
	var/ordinary_lease_poisoned = ordinary_tracker?.unload_lease_has_violation(ordinary_escrow, ordinary_escrow.lease_id, APARTMENT_ESCROW_PHASE_BOUND)
	TEST_ASSERT(ordinary_lease_poisoned, "A blocked ordinary movement attempt must poison the lease instead of disappearing as a harmless failed move.")
	var/ordinary_violation_reason = ordinary_tracker?.get_unload_lease_violation_reason(ordinary_escrow, ordinary_escrow.lease_id, APARTMENT_ESCROW_PHASE_BOUND)
	TEST_ASSERT_EQUAL(ordinary_violation_reason, "ordinary_move_attempt", "The first ordinary movement attempt must remain the lease's evidence reason.")
	var/ordinary_poisoned_move = ordinary_tracker?.force_move_with_unload_lease(ordinary_escrow, ordinary_escrow.lease_id, APARTMENT_ESCROW_PHASE_BOUND, origin, destination, APARTMENT_ESCROW_ACTION_SEIZE, "poisoned-ordinary-lease")
	TEST_ASSERT(!ordinary_poisoned_move, "A poisoned ordinary-movement lease must abort the later authorized handoff.")
	ordinary_tracker?.clear_unload_lease(ordinary_escrow, ordinary_escrow.lease_id, APARTMENT_ESCROW_PHASE_BOUND)
	qdel(ordinary_escrow)

	var/obj/apartment_policy_test_node/forced_root = track_atom(new /obj/apartment_policy_test_node(origin))
	var/datum/component/apartment_persistence_tracker/forced_tracker = forced_root.AddComponent(/datum/component/apartment_persistence_tracker, state)
	var/datum/apartment_content_escrow/forced_escrow = new(APARTMENT_ESCROW_PHASE_BOUND)
	TEST_ASSERT(forced_tracker, "The unconditional-movement fixture must attach a real persistence tracker.")
	var/forced_lease_bound = forced_tracker?.bind_unload_lease(forced_escrow, forced_escrow.lease_id, APARTMENT_ESCROW_PHASE_BOUND)
	TEST_ASSERT(forced_lease_bound, "The unconditional-movement fixture must bind the exact escrow capability.")
	TEST_ASSERT(!forced_root.forceMove(destination), "An unscoped forceMove() must be blocked while the exact root is escrow-leased.")
	TEST_ASSERT_EQUAL(forced_root.loc, origin, "A blocked forceMove() must leave the exact root at its captured location.")
	var/forced_lease_poisoned = forced_tracker?.unload_lease_has_violation(forced_escrow, forced_escrow.lease_id, APARTMENT_ESCROW_PHASE_BOUND)
	TEST_ASSERT(forced_lease_poisoned, "A blocked unconditional movement attempt must poison the lease.")
	var/forced_violation_reason = forced_tracker?.get_unload_lease_violation_reason(forced_escrow, forced_escrow.lease_id, APARTMENT_ESCROW_PHASE_BOUND)
	TEST_ASSERT_EQUAL(forced_violation_reason, "unconditional_move_attempt", "An unscoped forceMove() must retain the unconditional-movement violation reason.")
	var/forced_poisoned_move = forced_tracker?.force_move_with_unload_lease(forced_escrow, forced_escrow.lease_id, APARTMENT_ESCROW_PHASE_BOUND, origin, destination, APARTMENT_ESCROW_ACTION_SEIZE, "poisoned-force-lease")
	TEST_ASSERT(!forced_poisoned_move, "A poisoned unconditional-movement lease must abort the later authorized handoff.")
	forced_tracker?.clear_unload_lease(forced_escrow, forced_escrow.lease_id, APARTMENT_ESCROW_PHASE_BOUND)
	qdel(forced_escrow)

/datum/unit_test/apartment_escrow_isolates_stack_roots_and_balloon
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_escrow_isolates_stack_roots_and_balloon/Run()
	var/list/fixture = make_live_escrow_slot("root_cells")
	TEST_ASSERT(fixture, "The root-isolation fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/turf/apartment_turf = fixture["turf"]
	var/obj/item/stack/sheet/iron/first_stack = track_atom(new /obj/item/stack/sheet/iron(apartment_turf, 3, FALSE))
	var/obj/item/stack/sheet/iron/second_stack = track_atom(new /obj/item/stack/sheet/iron(apartment_turf, 7, FALSE))
	var/obj/item/toy/balloon/balloon = track_atom(new /obj/item/toy/balloon(apartment_turf))
	var/first_amount = first_stack.get_amount()
	var/second_amount = second_stack.get_amount()
	var/ground_balloon_icon_state = balloon.icon_state
	TEST_ASSERT(first_stack != second_stack && !QDELETED(first_stack) && !QDELETED(second_stack), "The fixture must begin with two distinct same-type stack roots.")

	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "root_cell_isolation")
	TEST_ASSERT(transaction, "The root-isolation fixture must cross a real authenticated checkpoint into escrow.")
	if(!transaction)
		return
	TEST_ASSERT(transaction.configure_physical_mode(TRUE), "The root-isolation fixture must freeze district-clear physical mode into the escrow capability.")
	TEST_ASSERT(transaction.preflight_physical_unload(), "The root-isolation fixture must pass real non-mutating physical preflight.")
	TEST_ASSERT(transaction.transition_to_evacuation(), "The root-isolation escrow must enter the exact evacuation phase.")
	TEST_ASSERT(transaction.seal_living_arrival_barrier(), "The empty root-isolation footprint must seal before exact-content processing.")
	TEST_ASSERT(transaction.eject_blacklisted_contents(), "A fixture containing only allowed roots must pass blacklisted-content ejection.")
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	TEST_ASSERT(transaction.seize_content_escrow(), "Distinct root cells must allow the complete reverse-order seizure to succeed.")
	TEST_ASSERT_EQUAL(escrow?.phase, APARTMENT_ESCROW_PHASE_SEIZED, "A successful root handoff must publish the fully seized phase.")
	var/obj/effect/abstract/apartment_content_escrow_cell/first_cell = escrow?.root_cells_by_ref?[REF(first_stack)]
	var/obj/effect/abstract/apartment_content_escrow_cell/second_cell = escrow?.root_cells_by_ref?[REF(second_stack)]
	var/obj/effect/abstract/apartment_content_escrow_cell/balloon_cell = escrow?.root_cells_by_ref?[REF(balloon)]
	TEST_ASSERT(first_cell && second_cell && balloon_cell, "Every exact retained root must own one lookup-addressable isolation cell.")
	TEST_ASSERT(first_cell != second_cell && first_cell != balloon_cell && second_cell != balloon_cell, "No two retained roots may share an isolation cell.")
	TEST_ASSERT_EQUAL(length(first_cell?.contents), 1, "The first stack cell must contain exactly one root.")
	TEST_ASSERT_EQUAL(length(second_cell?.contents), 1, "The second stack cell must contain exactly one root.")
	TEST_ASSERT_EQUAL(first_stack.loc, first_cell, "The first stack must remain the exact identity seized into its own cell.")
	TEST_ASSERT_EQUAL(second_stack.loc, second_cell, "The second stack must remain the exact identity seized into its own cell.")
	TEST_ASSERT_EQUAL(first_stack.get_amount(), first_amount, "Root isolation must not merge or alter the first stack amount.")
	TEST_ASSERT_EQUAL(second_stack.get_amount(), second_amount, "Root isolation must not merge or alter the second stack amount.")
	TEST_ASSERT(balloon.icon_state != ground_balloon_icon_state, "The real balloon fixture must demonstrate its loc-sensitive off-turf icon state while seized.")
	var/seized_integrity_valid = escrow?.verify_integrity(APARTMENT_ESCROW_PHASE_SEIZED, TRUE, TRUE)
	TEST_ASSERT(seized_integrity_valid, "A loc-sensitive balloon must not falsely fail seized identity verification merely because its canonical icon state changes off-turf.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_restore"), "A pre-physical cancellation must restore every exact seized root.")
	TEST_ASSERT_EQUAL(first_stack.loc, apartment_turf, "The exact first stack identity must return to its captured turf.")
	TEST_ASSERT_EQUAL(second_stack.loc, apartment_turf, "The exact second stack identity must return to its captured turf.")
	TEST_ASSERT_EQUAL(balloon.loc, apartment_turf, "The exact balloon identity must return to its captured turf.")
	TEST_ASSERT_EQUAL(first_stack.get_amount(), first_amount, "The restored first stack must retain its captured amount.")
	TEST_ASSERT_EQUAL(second_stack.get_amount(), second_amount, "The restored second stack must retain its captured amount.")
	TEST_ASSERT_EQUAL(balloon.icon_state, ground_balloon_icon_state, "Canonical loc-sensitive balloon state must match again only after restoration to its turf.")
	transaction.release_guard()
	qdel(transaction)

/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_escrow_nested_living_evacuation_boundary/Run()
	begin_task8_cleanup_witness("nested_living_fixture")
	var/list/initial_task8_reservations = tracked_reservations.Copy()
	var/list/success_fixture = make_live_escrow_slot("nested_success")
	TEST_ASSERT(success_fixture, "The nested-living success fixture must establish one authenticated live apartment.")
	if(!success_fixture)
		return
	var/turf/success_apartment_turf = success_fixture["turf"]
	var/turf/success_destination = allocate_safe_evacuation_turf()
	track_task8_new_reservations(initial_task8_reservations, "success_fixture_and_destination")
	var/success_destination_is_valid = safe_evacuation_destination_is_valid(success_fixture["container"], success_destination)
	TEST_ASSERT(success_destination_is_valid, "The nested-living success fixture must use a distinct production-safe destination outside its complete doomed footprint.")
	if(!success_destination_is_valid)
		return
	var/obj/apartment_policy_test_node/container/success_root = track_atom(new /obj/apartment_policy_test_node/container(success_apartment_turf))
	var/mob/living/carbon/human/consistent/success_occupant = track_atom(allocate(/mob/living/carbon/human/consistent, success_root))
	track_task8_cleanup_atom(success_root, "success_root")
	track_task8_cleanup_atom(success_occupant, "success_occupant")
	SSapartments.remember_return_location(success_occupant, success_destination)
	var/list/input_chain = list(success_occupant, success_root)
	var/list/input_original_locs = list()
	input_original_locs[success_occupant] = success_root
	input_original_locs[success_root] = success_apartment_turf
	var/list/input_original_root_graphs = list()
	for(var/atom/movable/planned_root as anything in input_chain)
		var/list/input_root_graph = list()
		TEST_ASSERT(apartment_evacuation_abort_capture_root_graph(planned_root, input_root_graph), "The nested batch-shape fixture must capture every exact input root graph.")
		input_original_root_graphs[planned_root] = input_root_graph
	var/list/input_plan = list(
		"occupant" = success_occupant,
		"origin_turf" = success_apartment_turf,
		"destination" = success_destination,
		"movable_chain" = input_chain,
		"original_locs" = input_original_locs,
		"original_root_graphs" = input_original_root_graphs,
	)
	var/list/input_plans = list(input_plan)
	var/datum/apartment_evacuation_batch/test_batch = new(
		SSapartments,
		input_plans,
		list(success_occupant),
		list(),
		list(),
		list(),
	)
	var/list/copied_plan = test_batch?.move_plans?[1]
	var/list/copied_chain = copied_plan?["movable_chain"]
	TEST_ASSERT(test_batch && test_batch.authority_is_intact(), "The nested batch-shape fixture must construct an authoritative evacuation batch.")
	TEST_ASSERT_EQUAL(length(test_batch?.move_plans), 1, "One input evacuation plan must remain one outer list record.")
	TEST_ASSERT(islist(copied_plan) && copied_plan != input_plan, "The evacuation batch must retain one copied associative plan record, not the caller's record identity.")
	TEST_ASSERT(islist(copied_chain) && copied_chain != input_chain \
		&& length(copied_chain) == 2 \
		&& copied_chain[1] == success_occupant \
		&& copied_chain[2] == success_root \
		&& test_batch.plan_for(success_root) == copied_plan, "The copied batch must retain the exact occupant/ancestor chain and root lookup.")
	input_chain.Cut()
	input_original_locs[success_occupant] = success_apartment_turf
	TEST_ASSERT(length(copied_chain) == 2 \
		&& copied_chain[1] == success_occupant \
		&& copied_chain[2] == success_root \
		&& copied_plan["original_locs"][success_occupant] == success_root, "Caller chain and location mutations must not alter the frozen batch record.")
	qdel(test_batch)
	var/datum/apartment_unload_transaction/success_transaction = prepare_live_escrow_transaction(success_fixture, "nested_success")
	TEST_ASSERT(success_transaction, "The nested-living success fixture must cross a real authenticated checkpoint into escrow.")
	if(!success_transaction)
		return
	TEST_ASSERT(success_transaction.configure_physical_mode(TRUE), "The nested-living success fixture must freeze district-clear physical mode before planning.")
	TEST_ASSERT(success_transaction.preflight_physical_unload(), "The nested-living success fixture must pass physical preflight before evacuation.")
	TEST_ASSERT(success_transaction.transition_to_evacuation(), "The nested-living success escrow must enter the exact evacuation phase.")
	var/datum/apartment_content_escrow/success_escrow = success_transaction.content_escrow
	var/datum/apartment_living_arrival_barrier/success_barrier = success_escrow?.living_arrival_barrier
	var/datum/component/apartment_persistence_tracker/success_root_tracker = success_root?.GetComponent(/datum/component/apartment_persistence_tracker)
	var/datum/district_slot/success_slot = success_fixture["container"]
	var/success_runtime_capability_is_live = istype(success_slot) \
		&& length(success_slot.cap_signal_turfs) == length(success_slot.footprint_turfs) \
		&& length(success_slot.cap_signal_turfs) \
		&& success_barrier && !QDELETED(success_barrier) && success_barrier.active \
		&& success_root_tracker && !QDELETED(success_root_tracker) \
		&& success_escrow?.bound_trackers_by_atom[success_root] == success_root_tracker \
		&& success_root_tracker.has_unload_lease_state() == TRUE
	TEST_ASSERT(success_runtime_capability_is_live, "The nested-living success fixture must use the real SSapartments cap hooks, arrival barrier, and leased persistent-root tracker.")
	TEST_ASSERT(success_transaction.content_escrow?.has_persistent_ancestor(success_occupant), "The recursive guard must identify the captured furnishing above a nested occupant without treating that fact alone as a failure.")
	TEST_ASSERT(success_transaction.evacuate_living_occupants(), "A normal nested living occupant must evacuate itself without moving its persistent container.")
	TEST_ASSERT_EQUAL(success_occupant.loc, success_destination, "Successful nested evacuation must move the mob itself to its remembered safe turf.")
	TEST_ASSERT_EQUAL(success_root.loc, success_apartment_turf, "Successful nested evacuation must leave the exact persistent root in the protected footprint.")
	TEST_ASSERT_NULL(SSapartments.get_return_location(success_occupant), "A fully verified nested evacuation may consume its remembered return key.")
	TEST_ASSERT(success_transaction.resolve_content_escrow_failure("unit_test_evacuation_only"), "Cancelling after a verified occupant-only evacuation must release the unchanged content escrow.")
	success_transaction.release_guard()
	qdel(success_transaction)

	for(var/ancestor_move_kind in list("guarded_force_move", "direct_loc"))
		var/list/rollback_task8_reservations_before = tracked_reservations.Copy()
		var/list/rollback_fixture = make_live_escrow_slot("nested_[ancestor_move_kind]")
		TEST_ASSERT(rollback_fixture, "The [ancestor_move_kind] nested-living rollback fixture must establish one authenticated live apartment.")
		if(!rollback_fixture)
			continue
		var/turf/rollback_apartment_turf = rollback_fixture["turf"]
		var/obj/apartment_policy_test_node/container/first_root = track_atom(new /obj/apartment_policy_test_node/container(rollback_apartment_turf))
		var/mob/living/carbon/human/consistent/first_occupant = track_atom(allocate(/mob/living/carbon/human/consistent, first_root))
		var/obj/apartment_policy_test_node/container/second_root = track_atom(new /obj/apartment_policy_test_node/container(rollback_apartment_turf))
		var/mob/living/carbon/human/consistent/ancestor_mover
		if(ancestor_move_kind == "direct_loc")
			ancestor_mover = track_atom(allocate(/mob/living/carbon/human/consistent/apartment_evacuation_parent_direct_loc, second_root))
		else
			ancestor_mover = track_atom(allocate(/mob/living/carbon/human/consistent/apartment_evacuation_parent_mover, second_root))
		var/turf/first_destination = allocate_safe_evacuation_turf()
		var/turf/ancestor_destination = allocate_safe_evacuation_turf()
		track_task8_new_reservations(rollback_task8_reservations_before, "[ancestor_move_kind]_fixture_and_destinations")
		track_task8_cleanup_atom(first_root, "[ancestor_move_kind]_first_root")
		track_task8_cleanup_atom(first_occupant, "[ancestor_move_kind]_first_occupant")
		track_task8_cleanup_atom(second_root, "[ancestor_move_kind]_second_root")
		track_task8_cleanup_atom(ancestor_mover, "[ancestor_move_kind]_ancestor_mover")
		var/rollback_destinations_are_valid = first_destination != ancestor_destination \
			&& safe_evacuation_destination_is_valid(rollback_fixture["container"], first_destination) \
			&& safe_evacuation_destination_is_valid(rollback_fixture["container"], ancestor_destination)
		TEST_ASSERT(rollback_destinations_are_valid, "The [ancestor_move_kind] fixture must use distinct production-safe destinations outside its complete doomed footprint.")
		if(!rollback_destinations_are_valid)
			continue
		SSapartments.remember_return_location(first_occupant, first_destination)
		SSapartments.remember_return_location(ancestor_mover, ancestor_destination)
		var/datum/apartment_unload_transaction/rollback_transaction = prepare_live_escrow_transaction(rollback_fixture, "nested_[ancestor_move_kind]")
		TEST_ASSERT(rollback_transaction, "The [ancestor_move_kind] nested-living fixture must cross a real authenticated checkpoint into escrow.")
		if(!rollback_transaction)
			continue
		TEST_ASSERT(rollback_transaction.configure_physical_mode(TRUE), "The [ancestor_move_kind] fixture must freeze district-clear physical mode before planning.")
		TEST_ASSERT(rollback_transaction.preflight_physical_unload(), "The [ancestor_move_kind] nested-living fixture must pass physical preflight before evacuation.")
		TEST_ASSERT(rollback_transaction.transition_to_evacuation(), "The [ancestor_move_kind] nested-living escrow must enter the exact evacuation phase.")
		var/datum/apartment_content_escrow/rollback_escrow = rollback_transaction.content_escrow
		var/datum/apartment_living_arrival_barrier/rollback_barrier = rollback_escrow?.living_arrival_barrier
		var/datum/component/apartment_persistence_tracker/first_root_tracker = first_root?.GetComponent(/datum/component/apartment_persistence_tracker)
		var/datum/component/apartment_persistence_tracker/second_root_tracker = second_root?.GetComponent(/datum/component/apartment_persistence_tracker)
		var/datum/district_slot/rollback_slot = rollback_fixture["container"]
		var/rollback_runtime_capability_is_live = istype(rollback_slot) \
				&& length(rollback_slot.cap_signal_turfs) == length(rollback_slot.footprint_turfs) \
				&& length(rollback_slot.cap_signal_turfs) \
				&& rollback_barrier && !QDELETED(rollback_barrier) && rollback_barrier.active \
				&& first_root_tracker && !QDELETED(first_root_tracker) \
				&& second_root_tracker && !QDELETED(second_root_tracker) \
				&& rollback_escrow?.bound_trackers_by_atom[first_root] == first_root_tracker \
				&& rollback_escrow?.bound_trackers_by_atom[second_root] == second_root_tracker \
				&& first_root_tracker.has_unload_lease_state() == TRUE \
				&& second_root_tracker.has_unload_lease_state() == TRUE
		TEST_ASSERT(rollback_runtime_capability_is_live, "The [ancestor_move_kind] fixture must use the real SSapartments cap hooks, arrival barrier, and leases for both persistent roots.")
		var/rollback_evacuated = rollback_transaction.evacuate_living_occupants()
		TEST_ASSERT(!rollback_evacuated, "A [ancestor_move_kind] callback that relocates its persistent ancestor must abort the complete occupant evacuation batch.")
		var/list/rollback_failure_evidence = rollback_escrow?.failure_evidence
		var/rollback_receipt_completed = islist(rollback_failure_evidence) \
				&& !rollback_failure_evidence.Find("evacuation_abort_restore_precondition_failed") \
				&& !rollback_failure_evidence.Find("evacuation_abort_restore_operation_precondition_failed") \
				&& !rollback_failure_evidence.Find("evacuation_abort_restore_move_failed")
		var/rollback_move_tuples_cleared = first_root_tracker && !QDELETED(first_root_tracker) \
				&& second_root_tracker && !QDELETED(second_root_tracker) \
				&& !first_root_tracker.has_unload_move_operation_state() \
				&& !second_root_tracker.has_unload_move_operation_state()
		var/rollback_return_locations_survived = SSapartments.get_return_location(first_occupant) == first_destination \
				&& SSapartments.get_return_location(ancestor_mover) == ancestor_destination
		var/rollback_living_identities_survived = !QDELETED(first_occupant) && !QDELETED(ancestor_mover)
		var/rollback_saved_roots_survived = !QDELETED(first_root) && first_root.loc == rollback_apartment_turf \
				&& !QDELETED(second_root) && second_root.loc == rollback_apartment_turf
		TEST_ASSERT(rollback_receipt_completed, "The [ancestor_move_kind] abort must complete its exact SSapartments/barrier receipt without a restore-stage failure: [rollback_failure_evidence.Join(",")].")
		TEST_ASSERT(rollback_move_tuples_cleared, "The [ancestor_move_kind] abort receipt must consume and clear both persistent-root move tuples.")
		TEST_ASSERT(rollback_return_locations_survived, "The [ancestor_move_kind] aborted batch must preserve both living return locations until whole-batch success.")
		TEST_ASSERT(rollback_living_identities_survived, "The [ancestor_move_kind] aborted batch must not QDEL either living identity.")
		TEST_ASSERT(rollback_saved_roots_survived, "The [ancestor_move_kind] abort must preserve both exact saved roots on their original turf.")
		TEST_ASSERT_NULL(SSapartments.evacuation_abort_operation, "The [ancestor_move_kind] abort must clear the global evacuation receipt after every terminal path.")
		TEST_ASSERT_EQUAL(first_occupant.loc, first_root, "A later [ancestor_move_kind] ancestor move must roll an earlier occupant back into its exact original container.")
		TEST_ASSERT_EQUAL(ancestor_mover.loc, second_root, "The [ancestor_move_kind] callback's occupant must end inside the authenticated persistent root.")
		TEST_ASSERT_EQUAL(first_root.loc, rollback_apartment_turf, "[ancestor_move_kind] rollback must leave the first exact persistent root on its captured turf.")
		TEST_ASSERT_EQUAL(second_root.loc, rollback_apartment_turf, "[ancestor_move_kind] rollback or reconstruction must leave no reachable escaped saved root.")
		var/rollback_resolved = rollback_transaction.resolve_content_escrow_failure(APARTMENT_UNLOAD_FAILURE_EVACUATION)
		TEST_ASSERT(rollback_resolved, "The [ancestor_move_kind] failure must resolve only through exact rollback or authenticated reconstruction.")
		TEST_ASSERT_NULL(SSapartments.evacuation_abort_operation, "The [ancestor_move_kind] failure resolver must leave no global evacuation receipt after cleanup.")
		TEST_ASSERT(!QDELETED(first_root) && first_root.loc == rollback_apartment_turf \
				&& !QDELETED(second_root) && second_root.loc == rollback_apartment_turf, "The [ancestor_move_kind] failure resolver must retain both exact saved roots at their original turf.")
		rollback_transaction.release_guard()
		qdel(rollback_transaction)

/datum/unit_test/apartment_escrow_prephysical_divergence_reconstructs_authenticated_state
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_escrow_prephysical_divergence_reconstructs_authenticated_state/Run()
	for(var/mutation_kind in list("direct_loc", "qdel", "saved_var"))
		var/list/fixture = make_live_escrow_slot("reconstruct_[mutation_kind]")
		TEST_ASSERT(fixture, "The [mutation_kind] reconstruction fixture must establish one authenticated live apartment.")
		if(!fixture)
			continue
		var/turf/apartment_turf = fixture["turf"]
		var/obj/apartment_policy_test_node/original_root = track_atom(new /obj/apartment_policy_test_node(apartment_turf))
		var/sealed_custom_state = "sealed_[mutation_kind]"
		original_root.custom_state = sealed_custom_state
		var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "reconstruct_[mutation_kind]")
		TEST_ASSERT(transaction, "The [mutation_kind] fixture must cross a real authenticated checkpoint into escrow.")
		if(!transaction)
			continue
		var/datum/apartment_content_escrow/escrow = transaction.content_escrow
		switch(mutation_kind)
			if("direct_loc")
				original_root.loc = allocate_safe_evacuation_turf()
			if("qdel")
				qdel(original_root)
			if("saved_var")
				original_root.custom_state = "tampered-after-checkpoint"
		var/divergent_integrity_valid = escrow?.verify_integrity(APARTMENT_ESCROW_PHASE_BOUND)
		TEST_ASSERT(!divergent_integrity_valid, "A [mutation_kind] divergence must invalidate the exact retained runtime graph before physical commit.")
		var/divergence_recovered = transaction.resolve_content_escrow_failure("unit_test_[mutation_kind]")
		TEST_ASSERT(divergence_recovered, "A [mutation_kind] divergence before physical commit must recover only from the retained authenticated snapshot.")
		TEST_ASSERT(escrow?.resolved && !escrow.retained_as_unresolved, "Successful authenticated [mutation_kind] reconstruction must resolve rather than retain quarantine evidence: [escrow?.failure_evidence.Join(",")].")
		TEST_ASSERT(QDELETED(original_root), "Authenticated [mutation_kind] reconstruction must retire the divergent original identity instead of blessing it as saved state.")
		var/obj/apartment_policy_test_node/reconstructed_root = locate(/obj/apartment_policy_test_node) in apartment_turf
		TEST_ASSERT(reconstructed_root && reconstructed_root != original_root, "Authenticated [mutation_kind] reconstruction must install a fresh allowed root at the captured coordinate.")
		if(reconstructed_root)
			track_atom(reconstructed_root)
			TEST_ASSERT_EQUAL(reconstructed_root.custom_state, sealed_custom_state, "Authenticated [mutation_kind] reconstruction must restore the checkpointed saved-var value.")
		transaction.release_guard()
		qdel(transaction)

/datum/unit_test/apartment_escrow_rejects_post_checkpoint_authority_drift
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_escrow_rejects_post_checkpoint_authority_drift/Run()
	var/list/fixture = make_live_escrow_slot("authority_drift")
	TEST_ASSERT(fixture, "The authority-drift fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/turf/apartment_turf = fixture["turf"]
	var/datum/apartment_save_state/state = fixture["state"]
	var/datum/json_database/apartment_authority/database = fixture["database"]
	var/obj/apartment_policy_test_node/root = track_atom(new /obj/apartment_policy_test_node(apartment_turf))
	root.custom_state = "authenticated-before-authority-drift"
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "authority_drift")
	TEST_ASSERT(transaction, "The authority-drift fixture must cross a real authenticated checkpoint into escrow.")
	if(!transaction)
		return
	TEST_ASSERT(transaction.configure_physical_mode(TRUE), "The authority-drift fixture must bind its physical mode before the live publication changes.")
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	var/list/live_authority = database.get()
	var/list/drifted_authority = live_authority.Copy()
	drifted_authority["owner_display_name"] = "Drifted After Checkpoint"
	var/list/normalized_owner = unload_test_store.normalized_owner(state.owner_ckey, state.owner_slot_index)
	TEST_ASSERT(unload_test_store.is_valid_authority(drifted_authority, normalized_owner), "The replacement authority must remain schema-valid so only publication drift causes rejection.")
	var/datum/json_database_write_result/drift_result = database.replace_and_save(drifted_authority)
	TEST_ASSERT(drift_result?.success, "The fixture must publish a distinct schema-valid authority backing after escrow checkpoint.")
	qdel(drift_result)
	TEST_ASSERT(!deep_compare_list(database.get(), state.authority_snapshot), "The live authority publication must differ from the exact snapshot bound into the transaction.")
	TEST_ASSERT(!state.checkpoint_authority_matches(SSapartments), "The production authority matcher must independently observe the post-checkpoint drift.")

	TEST_ASSERT(!transaction.preflight_physical_unload(), "Authority drift after checkpoint must invalidate escrow before physical preflight can publish success.")
	TEST_ASSERT(!escrow?.physical_commit_started, "A stale authority publication must never cross the irreversible physical boundary.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure(APARTMENT_UNLOAD_FAILURE_AUTHORITY), "The stale-authority failure must preserve or safely reconstruct the authenticated prephysical contents.")
	var/obj/apartment_policy_test_node/surviving_root = !QDELETED(root) ? root : locate(/obj/apartment_policy_test_node) in apartment_turf
	TEST_ASSERT(surviving_root && surviving_root.loc == apartment_turf, "Authority drift must not delete the only saved contents or leave them outside the protected footprint.")
	TEST_ASSERT_EQUAL(surviving_root?.custom_state, "authenticated-before-authority-drift", "The retained or reconstructed root must match the authenticated checkpoint, never the drifted publication.")
	if(surviving_root && surviving_root != root)
		track_atom(surviving_root)

	if(escrow?.retained_as_unresolved)
		TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must delete the retained authority-drift originals and remove both strong escrow registries.")
	transaction.release_guard(FALSE)
	qdel(transaction)

/datum/unit_test/apartment_escrow_postphysical_direct_loc_escape_is_contained
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_escrow_postphysical_direct_loc_escape_is_contained/Run()
	var/list/fixture = make_live_escrow_slot("postphysical_escape")
	TEST_ASSERT(fixture, "The postphysical-escape fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/turf/apartment_turf = fixture["turf"]
	var/turf/accessible_turf = allocate_safe_evacuation_turf()
	var/obj/apartment_policy_test_node/root = track_atom(new /obj/apartment_policy_test_node(apartment_turf))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "postphysical_escape")
	TEST_ASSERT(transaction, "The postphysical-escape fixture must cross a real authenticated checkpoint into escrow.")
	if(!transaction)
		return
	TEST_ASSERT(transaction.configure_physical_mode(TRUE), "The postphysical-escape fixture must freeze district-clear physical mode before planning.")
	TEST_ASSERT(transaction.preflight_physical_unload(), "The postphysical-escape fixture must pass non-mutating preflight.")
	TEST_ASSERT(transaction.transition_to_evacuation(), "The postphysical-escape escrow must enter evacuation.")
	TEST_ASSERT(transaction.seal_living_arrival_barrier(), "The empty postphysical-escape footprint must seal before exact-content processing.")
	TEST_ASSERT(transaction.eject_blacklisted_contents(), "The postphysical-escape fixture contains no blacklisted object to eject.")
	TEST_ASSERT(transaction.seize_content_escrow(), "The exact root must first be isolated in its per-root cell.")
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	var/obj/effect/abstract/apartment_content_escrow_cell/exact_cell = escrow?.root_cells_by_ref?[REF(root)]
	TEST_ASSERT(exact_cell && root.loc == exact_cell, "The fixture must begin the physical phase with the exact root inside its recorded cell.")
	TEST_ASSERT(transaction.mark_physical_commit_started(), "The fixture must cross the irreversible physical boundary before the direct-loc escape.")

	root.loc = accessible_turf
	TEST_ASSERT_EQUAL(root.loc, accessible_turf, "The adversarial direct loc assignment must place the still-authenticated original on a reachable turf.")
	TEST_ASSERT(!escrow?.verify_integrity(APARTMENT_ESCROW_PHASE_PHYSICAL, TRUE, TRUE), "A postphysical root outside its exact cell must invalidate escrow integrity.")
	var/reported_contained = transaction.resolve_content_escrow_failure("unit_test_postphysical_direct_loc_escape")
	TEST_ASSERT(reported_contained, "Postphysical failure resolution may report containment only after recapturing every surviving exact original.")
	TEST_ASSERT(escrow?.retained_as_unresolved && (escrow in SSapartments.unresolved_content_escrows), "A safely recaptured postphysical failure must remain retained as unresolved evidence.")
	TEST_ASSERT_EQUAL(root.loc, exact_cell, "Container quarantine alone is insufficient: the escaped original must return to its exact inaccessible cell.")
	TEST_ASSERT_EQUAL(length(exact_cell?.contents), 1, "The exact recovery cell must contain only its one authenticated root after recapture.")
	var/contained_structure_valid = escrow?.verify_structural_integrity(APARTMENT_ESCROW_PHASE_PHYSICAL, TRUE, TRUE, TRUE, TRUE)
	TEST_ASSERT(contained_structure_valid, "A resolver reporting containment must prove the complete exact cell topology with the retained violation allowed.")

	// The production state intentionally remains retained for administrator recovery. Dispose this isolated fixture
	// explicitly so the unit-test process does not leak a strong global escrow or a nullspace holder.
	TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must delete the recaptured postphysical original and remove both strong escrow registries.")
	transaction.release_guard(FALSE)
	qdel(transaction)

/datum/unit_test/apartment_escrow_staged_cleanup_deletes_exact_originals
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_escrow_staged_cleanup_deletes_exact_originals/Run()
	var/list/fixture = make_live_escrow_slot("staged_cleanup")
	TEST_ASSERT(fixture, "The staged-cleanup fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/turf/apartment_turf = fixture["turf"]
	var/obj/apartment_policy_test_node/container/root = track_atom(new /obj/apartment_policy_test_node/container(apartment_turf))
	var/obj/apartment_policy_test_node/child = track_atom(new /obj/apartment_policy_test_node(root))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "staged_cleanup")
	TEST_ASSERT(transaction, "The staged-cleanup fixture must cross a real authenticated checkpoint into escrow.")
	if(!transaction)
		return
	TEST_ASSERT(transaction.configure_physical_mode(TRUE), "The staged-cleanup fixture must freeze district-clear physical mode before planning.")
	TEST_ASSERT(transaction.preflight_physical_unload(), "The staged-cleanup fixture must pass non-mutating physical preflight.")
	TEST_ASSERT(transaction.transition_to_evacuation(), "The staged-cleanup escrow must enter evacuation.")
	TEST_ASSERT(transaction.seal_living_arrival_barrier(), "The empty staged-cleanup footprint must seal before exact-content processing.")
	TEST_ASSERT(transaction.eject_blacklisted_contents(), "The staged-cleanup fixture contains no blacklisted object to eject.")
	TEST_ASSERT(transaction.seize_content_escrow(), "The staged-cleanup fixture must seize its exact root graph.")
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	var/obj/effect/abstract/apartment_content_escrow_holder/holder = escrow?.holder
	var/list/root_cells = escrow?.root_cells?.Copy()
	TEST_ASSERT(transaction.mark_physical_commit_started(), "The staged-cleanup escrow must cross the irreversible physical boundary before cleanup.")
	TEST_ASSERT(transaction.transition_to_metadata(), "The staged-cleanup escrow must enter metadata only after the physical boundary begins.")
	TEST_ASSERT(transaction.prepare_content_escrow_success(), "Terminal preparation must validate every exact original without deleting it.")
	TEST_ASSERT(!QDELETED(root) && !QDELETED(child), "Terminal preparation must preserve the exact root graph until every escrow is ready.")
	TEST_ASSERT(!QDELETED(holder) && length(holder.contents), "Terminal preparation must preserve the holder and isolation cells.")
	TEST_ASSERT(SSapartments.terminal_cleanup_registered_escrows[escrow] == TRUE, "Terminal preparation must publish the exact escrow registry membership.")
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_escrow_by_exact_atom[root], escrow, "The captured root must remain protected by the staged qdel registry.")
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_escrow_by_exact_atom[child], escrow, "The captured child must remain protected by the staged qdel registry.")
	TEST_ASSERT(SSapartments.terminal_cleanup_signals_registered, "The conditional global PRE-qdel boundary must remain installed throughout staged cleanup.")
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_guard_mode, APARTMENT_TERMINAL_QDEL_STAGED, "Registration must publish STAGED mode before any exact deletion is authorized.")
	TEST_ASSERT(transaction.cleanup_content_escrow_success(), "The staged cleanup step must delete the complete exact original graph and release its holder.")
	TEST_ASSERT(QDELETED(root), "Staged cleanup must delete the exact captured root identity.")
	TEST_ASSERT(QDELETED(child), "Staged cleanup must delete every exact captured descendant identity.")
	TEST_ASSERT(QDELETED(holder) && !length(holder?.contents), "Staged cleanup must empty and delete the runtime escrow holder.")
	for(var/obj/effect/abstract/apartment_content_escrow_cell/cell as anything in root_cells)
		TEST_ASSERT(QDELETED(cell), "Staged cleanup must delete every now-empty per-root isolation cell.")
	TEST_ASSERT(SSapartments.terminal_cleanup_registered_escrows[escrow] == TRUE, "Exact qdel protection must remain staged after deletion until terminal publication.")
	TEST_ASSERT(SSapartments.terminal_cleanup_signals_registered, "The single global PRE-qdel listener must remain installed across the cleanup-to-finalize gap.")
	TEST_ASSERT(transaction.can_finalize_content_escrow_success(), "Finalization may publish only after exact-original cleanup succeeds.")
	TEST_ASSERT(transaction.finalize_content_escrow_success(), "The no-yield terminal publication must resolve the cleaned escrow.")
	TEST_ASSERT(escrow?.resolved && escrow.phase == APARTMENT_ESCROW_PHASE_RESOLVED, "Staged cleanup must leave the escrow terminally resolved.")
	TEST_ASSERT(!SSapartments.terminal_cleanup_registered_escrows[escrow], "Terminal publication must remove the resolved escrow's registry membership.")
	for(var/registered_atom in SSapartments.terminal_cleanup_escrow_by_exact_atom)
		TEST_ASSERT(SSapartments.terminal_cleanup_escrow_by_exact_atom[registered_atom] != escrow, "Terminal publication must incrementally remove every exact key owned by the resolved escrow.")
	TEST_ASSERT(!length(SSapartments.terminal_cleanup_registered_escrows), "The isolated successful fixture must leave no staged cleanup escrow behind.")
	TEST_ASSERT(!SSapartments.terminal_cleanup_signals_registered, "The last finalized escrow must remove the conditional global PRE-qdel listener.")
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_guard_mode, APARTMENT_TERMINAL_QDEL_NONE, "Removing the last staged escrow must return the guard to NONE.")
	transaction.release_guard()
	qdel(transaction)

/datum/unit_test/apartment_district_later_escrow_seizure_restores_batch
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_district_later_escrow_seizure_restores_batch/Run()
	var/list/first_fixture = make_live_escrow_slot("batch_first")
	var/list/second_fixture = make_live_escrow_slot("batch_second")
	TEST_ASSERT(first_fixture && second_fixture, "The district escrow batch fixture must establish two authenticated live apartments.")
	if(!first_fixture || !second_fixture)
		return
	var/turf/first_turf = first_fixture["turf"]
	var/turf/second_turf = second_fixture["turf"]
	var/obj/item/stack/sheet/iron/first_stack = track_atom(new /obj/item/stack/sheet/iron(first_turf, 3, FALSE))
	var/obj/item/stack/sheet/iron/second_stack = track_atom(new /obj/item/stack/sheet/iron(first_turf, 7, FALSE))
	var/first_stack_amount = first_stack.get_amount()
	var/second_stack_amount = second_stack.get_amount()
	var/obj/apartment_policy_test_node/escrow_move_blocked/failing_root = track_atom(new /obj/apartment_policy_test_node/escrow_move_blocked(second_turf))
	var/datum/apartment_unload_transaction/first_transaction = prepare_live_escrow_transaction(first_fixture, "batch_first")
	var/datum/apartment_unload_transaction/second_transaction = prepare_live_escrow_transaction(second_fixture, "batch_second")
	TEST_ASSERT(first_transaction && second_transaction, "Both district escrow transactions must checkpoint and bind before batch seizure.")
	if(!first_transaction || !second_transaction)
		first_transaction?.release_guard()
		second_transaction?.release_guard()
		qdel(first_transaction)
		qdel(second_transaction)
		return
	for(var/datum/apartment_unload_transaction/transaction as anything in list(first_transaction, second_transaction))
		TEST_ASSERT(transaction.configure_physical_mode(TRUE), "Every batch transaction must freeze the same district-clear physical mode before planning.")
		TEST_ASSERT(transaction.preflight_physical_unload(), "Every batch transaction must preflight before any root is seized.")
		TEST_ASSERT(transaction.transition_to_evacuation(), "Every batch transaction must enter evacuation before seizure.")
		TEST_ASSERT(transaction.seal_living_arrival_barrier(), "Every empty batch footprint must seal before exact-content processing.")
		TEST_ASSERT(transaction.eject_blacklisted_contents(), "Every allowed-only batch transaction must pass blacklisted-content ejection.")
	TEST_ASSERT(first_transaction.seize_content_escrow(), "The first transaction must fully seize before the later injected failure.")
	failing_root.block_escrow_cell_move = TRUE
	TEST_ASSERT(!second_transaction.seize_content_escrow(), "The second transaction's injected turf-to-cell failure must abort before any district coordinate is cleared.")
	var/datum/district/batch_district = new
	var/batch_abort_result = SSdistricts.abort_district_unload(batch_district, list(), list(first_transaction, second_transaction), null, APARTMENT_UNLOAD_FAILURE_ESCROW, null)
	TEST_ASSERT(!batch_abort_result, "The shared pre-commit district abort tail must report failure after resolving every prepared escrow.")
	TEST_ASSERT(!QDELETED(first_stack) && first_stack.loc == first_turf, "A later transaction's seizure failure must restore the first exact already-seized stack root.")
	TEST_ASSERT(!QDELETED(second_stack) && second_stack.loc == first_turf, "A later transaction's seizure failure must restore the second exact already-seized stack root.")
	TEST_ASSERT_EQUAL(first_stack.get_amount(), first_stack_amount, "Batch rollback must not merge or alter the first co-located stack root.")
	TEST_ASSERT_EQUAL(second_stack.get_amount(), second_stack_amount, "Batch rollback must not merge or alter the second co-located stack root.")
	TEST_ASSERT(!QDELETED(failing_root) && failing_root.loc == second_turf, "The failed later transaction must retain its exact unseized root on the captured turf.")
	var/datum/apartment_save_state/first_state = first_fixture["state"]
	var/datum/apartment_save_state/second_state = second_fixture["state"]
	TEST_ASSERT(!first_state.unload_in_progress && !second_state.unload_in_progress, "The shared district abort tail must release every save-state unload guard.")
	var/datum/district_slot/first_slot = first_fixture["slot"]
	var/datum/district_slot/second_slot = second_fixture["slot"]
	TEST_ASSERT(!first_slot.unload_in_progress && !second_slot.unload_in_progress, "The shared district abort tail must release every slot unload guard.")
	qdel(batch_district)

/datum/unit_test/apartment_district_checkpoint_slot_membership_mutation
	parent_type = /datum/unit_test/apartment_lifecycle
	var/datum/district_block_instance/target_instance
	var/datum/district_slot/injected_slot
	var/checkpoint_callback_ran = FALSE

/datum/unit_test/apartment_district_checkpoint_slot_membership_mutation/proc/add_owned_slot_during_checkpoint()
	checkpoint_callback_ran = TRUE
	if(target_instance && injected_slot)
		target_instance.slots["2"] = injected_slot

/datum/unit_test/apartment_district_checkpoint_slot_membership_mutation/Run()
	var/list/fixture = make_live_escrow_slot("membership_race")
	TEST_ASSERT(fixture, "The checkpoint-mutation fixture must establish one authenticated loaded district apartment.")
	if(!fixture)
		return
	var/datum/district_slot/captured_slot = fixture["slot"]
	var/datum/apartment_save_state/captured_state = fixture["state"]
	var/turf/captured_turf = fixture["turf"]
	target_instance = captured_slot.block_instance
	var/datum/district/target_district = SSdistricts.districts[target_instance?.district_id]
	TEST_ASSERT(target_instance && target_district, "The checkpoint-mutation fixture must retain its registered block and district identities.")
	if(!target_instance || !target_district)
		return
	target_instance.is_loaded = TRUE
	target_instance.footprint_turfs = list(captured_turf)
	target_district.is_loaded = TRUE

	var/obj/apartment_policy_test_node/container/captured_root = track_atom(new /obj/apartment_policy_test_node/container(captured_turf))
	var/mob/living/carbon/human/consistent/captured_occupant = track_atom(allocate(/mob/living/carbon/human/consistent, captured_root))
	var/turf/remembered_destination = allocate_safe_evacuation_turf()
	SSapartments.remember_return_location(captured_occupant, remembered_destination)
	SSapartments.attach_apartment_container_trackers(captured_slot, captured_state)
	var/datum/component/apartment_persistence_tracker/captured_tracker = captured_root.GetComponent(/datum/component/apartment_persistence_tracker)
	TEST_ASSERT(captured_tracker, "The captured root must carry the exact tracker whose lease proves abort resolution.")

	var/turf/injected_turf = allocate_safe_evacuation_turf()
	injected_slot = new
	injected_slot.block_instance = target_instance
	injected_slot.slot_index = 2
	injected_slot.bottom_left = injected_turf
	injected_slot.footprint_turfs = list(injected_turf)
	injected_slot.loaded_template = new /datum/map_template/condo
	injected_slot.loaded_template.width = 1
	injected_slot.loaded_template.height = 1
	tracked_escrow_templates |= injected_slot.loaded_template
	var/datum/apartment_save_state/injected_state = make_lifecycle_state(injected_slot, "membership_added", "baseline", /datum/apartment_save_state)
	install_tracked_registry_entry(tracked_owner_registry_entries, SSdistricts.slots_by_owner, injected_state.owner_key, injected_slot)

	var/original_turf_type = captured_turf.type
	var/captured_x = captured_turf.x
	var/captured_y = captured_turf.y
	var/captured_z = captured_turf.z
	unload_test_store.during_next_write = CALLBACK(src, PROC_REF(add_owned_slot_during_checkpoint))
	var/unload_succeeded = SSdistricts.unload_district_blocks(target_district.district_id)
	unload_test_store.during_next_write = null
	var/turf/current_captured_turf = locate(captured_x, captured_y, captured_z)

	TEST_ASSERT(checkpoint_callback_ran, "The membership mutation must run inside the earlier slot's real checkpoint write boundary.")
	TEST_ASSERT(!unload_succeeded, "Adding a loaded owned slot after the coordinator captured membership must abort the stale district unload.")
	TEST_ASSERT_EQUAL(target_instance.slots["2"], injected_slot, "The stale-capability check must observe the exact injected slot identity rather than normalizing it away.")
	TEST_ASSERT(target_district.quarantined && target_district.is_unloading, "A post-checkpoint slot membership mutation must quarantine the district and keep admission closed.")
	TEST_ASSERT_EQUAL(target_district.quarantine_reason, APARTMENT_CLAIM_FAILURE_STALE, "The membership race must retain the typed stale-capability quarantine reason.")
	TEST_ASSERT(target_instance.is_loaded && captured_slot.is_loaded, "The stale coordinator must abort before retiring block or slot loadedness.")
	TEST_ASSERT_EQUAL(current_captured_turf?.type, original_turf_type, "The stale coordinator must abort before replacing any block turf.")
	TEST_ASSERT_EQUAL(captured_root.loc, current_captured_turf, "The captured persistent root must remain at its exact pre-checkpoint coordinate.")
	TEST_ASSERT_EQUAL(captured_occupant.loc, captured_root, "The coordinator must reject stale membership before evacuating a nested living occupant.")
	TEST_ASSERT_EQUAL(SSapartments.get_return_location(captured_occupant), remembered_destination, "A pre-evacuation stale abort must not consume the occupant's remembered destination.")
	TEST_ASSERT(!captured_state.unload_in_progress && !captured_slot.unload_in_progress, "The captured transaction must release both unload guards through the shared abort tail.")
	TEST_ASSERT(!captured_tracker?.has_unload_lease_state(), "The captured transaction's escrow must resolve and clear its exact root lease before disposal.")

/datum/unit_test/apartment_unload_blocks_living_arrival_before_loc_change
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_unload_blocks_living_arrival_before_loc_change/Run()
	var/list/fixture = make_live_escrow_slot("living_arrival")
	TEST_ASSERT(fixture, "The living-arrival fixture must establish a governed loaded apartment.")
	if(!fixture)
		return
	var/datum/district_slot/slot = fixture["slot"]
	var/datum/apartment_save_state/state = fixture["state"]
	var/turf/apartment_turf = fixture["turf"]
	var/turf/source_turf = allocate_safe_evacuation_turf()
	TEST_ASSERT(source_turf, "The living-arrival fixture must allocate a safe exterior source turf.")
	if(!source_turf)
		return
	SSapartments.register_slot_cap_signals(slot)
	state.unload_in_progress = TRUE

	var/list/arrival_results = list()
	for(var/movement_kind in list("ordinary", "forced", "abstract"))
		var/mob/living/carbon/human/consistent/entrant = track_atom(allocate(/mob/living/carbon/human/consistent, source_turf))
		switch(movement_kind)
			if("ordinary")
				entrant.Move(apartment_turf, get_dir(source_turf, apartment_turf))
			if("forced")
				entrant.forceMove(apartment_turf)
			if("abstract")
				entrant.abstract_move(apartment_turf)
		arrival_results[movement_kind] = entrant.loc

	state.unload_in_progress = FALSE
	SSapartments.unregister_slot_cap_signals(slot)
	for(var/movement_kind in arrival_results)
		TEST_ASSERT_EQUAL(arrival_results[movement_kind], source_turf, "A [movement_kind] living arrival must be rejected before loc changes while the destination apartment is unloading.")


/datum/unit_test/apartment_escrow_lease_blocks_living_container_arrival
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_escrow_lease_blocks_living_container_arrival/Run()
	var/datum/district_slot/slot = new
	var/datum/apartment_save_state/state = make_lifecycle_state(slot, "lease_arrival")
	var/turf/destination_turf = allocate_safe_evacuation_turf()
	var/turf/source_turf = allocate_safe_evacuation_turf()
	TEST_ASSERT(destination_turf && source_turf, "The leased-container arrival fixture must allocate isolated safe turfs.")
	if(!destination_turf || !source_turf)
		return
	var/obj/apartment_policy_test_node/container/destination = track_atom(new /obj/apartment_policy_test_node/container(destination_turf))
	var/mob/living/carbon/human/consistent/entrant = track_atom(allocate(/mob/living/carbon/human/consistent, source_turf))
	var/datum/component/apartment_persistence_tracker/tracker = destination.AddComponent(/datum/component/apartment_persistence_tracker, state)
	var/datum/apartment_content_escrow/escrow = new(APARTMENT_ESCROW_PHASE_BOUND)
	var/lease_bound = tracker?.bind_unload_lease(escrow, escrow.lease_id, APARTMENT_ESCROW_PHASE_BOUND)
	var/move_result = entrant.forceMove(destination)
	var/atom/final_location = entrant.loc
	if(lease_bound)
		tracker.clear_unload_lease(escrow, escrow.lease_id, APARTMENT_ESCROW_PHASE_BOUND, TRUE)
	qdel(escrow)

	TEST_ASSERT(lease_bound, "The destination container must carry a real active escrow lease before the arrival attempt.")
	TEST_ASSERT(!move_result, "A forced living arrival into an escrow-leased persistent container must be rejected.")
	TEST_ASSERT_EQUAL(final_location, source_turf, "A rejected living arrival must never enter the root that terminal cleanup will qdel.")


/datum/unit_test/apartment_physical_clear_refuses_living_occupants
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_physical_clear_refuses_living_occupants/Run()
	var/datum/turf_reservation/condo/legacy_reservation = make_bounded_unload_container(/datum/turf_reservation/condo)
	TEST_ASSERT(legacy_reservation, "The legacy pre-clear fixture must allocate governed reservation geometry.")
	if(!legacy_reservation)
		return
	var/turf/source_turf = allocate_safe_evacuation_turf()
	var/turf/district_turf = allocate_safe_evacuation_turf()
	TEST_ASSERT(source_turf && district_turf, "The living pre-clear fixtures must allocate safe exterior and district coordinates.")
	if(!source_turf || !district_turf)
		return
	legacy_reservation.turf_type = /turf/open/space
	var/turf/legacy_turf = legacy_reservation.reserved_turfs[1]
	var/legacy_type_before = legacy_turf.type
	var/list/legacy_footprint = list(legacy_turf)
	var/mob/living/carbon/human/consistent/legacy_occupant = track_atom(allocate(/mob/living/carbon/human/consistent, source_turf))
	var/datum/apartment_living_arrival_barrier/legacy_barrier = new(legacy_footprint)
	var/legacy_barrier_sealed = legacy_barrier.seal_after_evacuation(legacy_footprint)
	// Raw loc deliberately models a living race after the empty footprint has sealed.
	legacy_occupant.loc = legacy_turf
	var/legacy_result = SSapartments.replace_legacy_footprint_for_unload(legacy_reservation, legacy_footprint, legacy_barrier)
	var/legacy_survived = !QDELETED(legacy_occupant)
	var/turf/legacy_after = locate(legacy_turf.x, legacy_turf.y, legacy_turf.z)
	var/legacy_type_after = legacy_after?.type
	legacy_barrier.release()
	if(!QDELETED(legacy_occupant) && SSspatial_grid && legacy_occupant.spatial_grid_key)
		SSspatial_grid.find_hanging_cell_refs_for_movable(legacy_occupant, remove_from_cells = TRUE)
	if(!QDELETED(legacy_occupant))
		legacy_occupant.forceMove(source_turf)
	legacy_barrier.recovery_only_delete_target = null
	qdel(legacy_barrier)

	var/district_type_before = district_turf.type
	var/list/district_footprint = list(district_turf)
	var/mob/living/carbon/human/consistent/district_occupant = track_atom(allocate(/mob/living/carbon/human/consistent, source_turf))
	var/datum/district_block_instance/instance = new
	var/datum/district_block_physical_unload_plan/plan = new
	plan.instance_ref = WEAKREF(instance)
	plan.footprint_turfs = district_footprint
	plan.slots = list()
	plan.sky_turf_type = /turf/open/space
	var/datum/apartment_living_arrival_barrier/district_barrier = new(district_footprint)
	var/district_barrier_sealed = district_barrier.seal_after_evacuation(district_footprint)
	district_occupant.loc = district_turf
	var/district_result = SSdistricts.apply_district_block_physical_unload(plan, district_barrier, district_footprint)
	var/district_survived = !QDELETED(district_occupant)
	var/turf/district_after = locate(district_turf.x, district_turf.y, district_turf.z)
	var/district_type_after = district_after?.type
	district_barrier.release()
	if(!QDELETED(district_occupant) && SSspatial_grid && district_occupant.spatial_grid_key)
		SSspatial_grid.find_hanging_cell_refs_for_movable(district_occupant, remove_from_cells = TRUE)
	if(!QDELETED(district_occupant))
		district_occupant.forceMove(source_turf)
	district_barrier.recovery_only_delete_target = null
	qdel(district_barrier)
	qdel(plan)
	qdel(instance)

	TEST_ASSERT(legacy_barrier_sealed, "Legacy physical clear must receive a real sealed exact-footprint authority.")
	TEST_ASSERT(!legacy_result, "Legacy physical clear must refuse a footprint containing a living mob instead of invoking turf.empty().")
	TEST_ASSERT(legacy_survived, "A refused legacy clear must never qdelete the living occupant.")
	TEST_ASSERT_EQUAL(legacy_type_after, legacy_type_before, "A refused legacy clear must leave the protected turf type unchanged.")
	TEST_ASSERT(district_barrier_sealed, "District physical clear must receive a real sealed union-footprint authority.")
	TEST_ASSERT(!district_result, "District physical clear must refuse a footprint containing a living mob instead of invoking turf.empty().")
	TEST_ASSERT(district_survived, "A refused district clear must never qdelete the living occupant.")
	TEST_ASSERT_EQUAL(district_type_after, district_type_before, "A refused district clear must leave the protected turf type unchanged.")


/datum/unit_test/apartment_district_physical_unload_bounds_barrier_validation
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_district_physical_unload_bounds_barrier_validation/Run()
	var/list/footprint = list(
		allocate_safe_evacuation_turf(),
		allocate_safe_evacuation_turf(),
		allocate_safe_evacuation_turf(),
	)
	TEST_ASSERT(!(null in footprint), "The bounded barrier-validation fixture must allocate three real district coordinates.")
	if(null in footprint)
		return
	var/datum/district_block_instance/instance = new
	var/datum/district_block_physical_unload_plan/plan = new
	plan.instance_ref = WEAKREF(instance)
	plan.footprint_turfs = footprint
	plan.slots = list()
	plan.sky_turf_type = /turf/open/space
	var/datum/apartment_living_arrival_barrier/apartment_physical_unload_test/barrier = new(footprint)
	var/datum/apartment_living_arrival_barrier/passive_overlapping_barrier = new(footprint)
	var/obj/effect/apartment_physical_qdel_race_sibling/cleared_object = track_atom(new(footprint[1]))
	var/sealed = barrier.seal_after_evacuation(footprint) \
		&& passive_overlapping_barrier.seal_after_evacuation(footprint)
	barrier.full_integrity_check_count = 0
	var/unload_succeeded = sealed && SSdistricts.apply_district_block_physical_unload(plan, barrier, footprint)
	var/full_integrity_check_count = barrier.full_integrity_check_count
	var/continuation_integrity_check_count = barrier.continuation_integrity_check_count
	var/passive_barrier_remained_intact = isnull(passive_overlapping_barrier.violation_reason)
	var/nonliving_object_was_cleared = QDELETED(cleared_object)
	qdel(passive_overlapping_barrier)
	qdel(barrier)
	qdel(plan)
	qdel(instance)

	TEST_ASSERT(sealed && unload_succeeded, "A sealed living-free district footprint must complete its physical clear.")
	TEST_ASSERT(passive_barrier_remained_intact, "An overlapping sealed barrier must accept only the exact nonliving deletion token owned by the active union clear guard.")
	TEST_ASSERT(nonliving_object_was_cleared, "The active district clear guard must delete a nonliving target even while an overlapping arrival barrier remains sealed.")
	TEST_ASSERT_EQUAL(full_integrity_check_count, 2, "District physical clear must perform exactly one full barrier validation before mutation and one terminal validation, independent of coordinate count.")
	// Each coordinate checks the outer boundary, prepare, finish, and pre-callback canonicalization. The one
	// exact object additionally checks delete entry, qdel authorization, post-Destroy, and delete completion.
	TEST_ASSERT_EQUAL(continuation_integrity_check_count, 4 * length(footprint) + 4, "Coordinate and exact-object boundaries must use only the audited linear number of constant-time checks.")


/datum/unit_test/apartment_district_physical_unload_stops_for_reentrant_living
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_district_physical_unload_stops_for_reentrant_living/Run()
	var/list/footprint = list(
		allocate_safe_evacuation_turf(),
		allocate_safe_evacuation_turf(),
		allocate_safe_evacuation_turf(),
	)
	var/turf/exterior_turf = allocate_safe_evacuation_turf()
	TEST_ASSERT(!(null in footprint) && exterior_turf, "The reentrant-living fixture must allocate three district coordinates and one exterior coordinate.")
	if((null in footprint) || !exterior_turf)
		return
	var/turf/first = footprint[1]
	var/turf/second = footprint[2]
	var/turf/third = footprint[3]
	var/third_type_before = third.type
	var/mob/living/carbon/human/consistent/injected = track_atom(allocate(/mob/living/carbon/human/consistent, exterior_turf))
	var/datum/district_block_instance/instance = new
	var/datum/district_block_physical_unload_plan/plan = new
	plan.instance_ref = WEAKREF(instance)
	plan.footprint_turfs = footprint
	plan.slots = list()
	plan.sky_turf_type = /turf/open/space
	var/datum/apartment_living_arrival_barrier/apartment_physical_unload_test/barrier = new(footprint)
	barrier.inject_living_at_continuation_check = 2
	barrier.injected_living = injected
	barrier.injection_turf = third
	var/sealed = barrier.seal_after_evacuation(footprint)
	var/unload_succeeded = sealed && SSdistricts.apply_district_block_physical_unload(plan, barrier, footprint)
	var/injected_survived = !QDELETED(injected)
	var/injected_location = injected.loc
	var/first_type_after = first.type
	var/second_type_after = second.type
	var/third_type_after = third.type
	var/continuation_integrity_check_count = barrier.continuation_integrity_check_count
	barrier.release()
	if(!QDELETED(injected) && SSspatial_grid && injected.spatial_grid_key)
		SSspatial_grid.find_hanging_cell_refs_for_movable(injected, remove_from_cells = TRUE)
		injected.forceMove(exterior_turf)
	qdel(barrier)
	qdel(plan)
	qdel(instance)

	TEST_ASSERT(sealed && !unload_succeeded, "A raw living injection onto a future coordinate must fail closed at that coordinate boundary.")
	TEST_ASSERT(injected_survived && injected_location == third, "A reentrant living arrival must survive in place for outer recovery; physical clear must never qdelete it.")
	TEST_ASSERT_EQUAL(first_type_after, /turf/open/space, "Coordinates committed before the reentrant arrival remain exact committed truth.")
	TEST_ASSERT_EQUAL(second_type_after, /turf/open/space, "The continuation boundary that injected a future occupant may complete only its already-checked current coordinate.")
	TEST_ASSERT_EQUAL(third_type_after, third_type_before, "The living arrival's future coordinate must remain uncleared and recoverable.")
	TEST_ASSERT_EQUAL(continuation_integrity_check_count, 4 * 2, "The two completed coordinates perform four constant-time checks each; the living scan must stop before any third-coordinate continuation check.")


/datum/unit_test/apartment_terminal_cleanup_never_qdels_late_living
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_never_qdels_late_living/Run()
	var/list/fixture = make_live_escrow_slot("terminal_living")
	TEST_ASSERT(fixture, "The terminal-living fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/turf/apartment_turf = fixture["turf"]
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/obj/apartment_policy_test_node/terminal_living_injector/root = track_atom(new /obj/apartment_policy_test_node/terminal_living_injector(apartment_turf))
	var/mob/living/carbon/human/consistent/injected = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_living")
	TEST_ASSERT(transaction && safe_turf, "The terminal-living fixture must bind an escrow and a verified exterior turf.")
	if(!transaction || !safe_turf)
		return
	TEST_ASSERT(transaction.configure_physical_mode(TRUE), "Terminal-living cleanup must freeze district-clear mode.")
	TEST_ASSERT(transaction.preflight_physical_unload(), "Terminal-living cleanup must pass physical preflight.")
	TEST_ASSERT(transaction.transition_to_evacuation(), "Terminal-living cleanup must acquire its destination barrier.")
	TEST_ASSERT(transaction.seal_living_arrival_barrier(), "A no-occupant fixture must seal before seizure.")
	TEST_ASSERT(transaction.eject_blacklisted_contents(), "The allowed terminal-living root must pass denied-content ejection.")
	TEST_ASSERT(transaction.seize_content_escrow(), "The terminal-living root must enter its exact escrow cell.")
	TEST_ASSERT(transaction.mark_physical_commit_started(), "The fixture must cross the irreversible boundary before terminal cleanup.")
	TEST_ASSERT(transaction.transition_to_metadata(), "The terminal-living fixture must reach metadata state.")
	TEST_ASSERT(transaction.prepare_content_escrow_success(), "The terminal-living fixture must pass the last external pre-delete scan.")

	root.injected_living = injected
	var/cleanup_succeeded = transaction.cleanup_content_escrow_success()
	TEST_ASSERT(!cleanup_succeeded, "A living mob injected during Destroy() must veto terminal success cleanup.")
	TEST_ASSERT(!QDELETED(injected), "Terminal cleanup must never qdelete a late living occupant, including through force-qdel recursion.")
	TEST_ASSERT(!QDELETED(root), "The late-injected root must remain recoverable until the outer escrow resolver runs.")
	TEST_ASSERT(!transaction.can_finalize_content_escrow_success(), "A vetoed cleanup must never publish terminal success.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_terminal_living_injection"), "Postphysical recovery must evacuate the surviving mob and contain or delete only the exact original graph.")
	TEST_ASSERT(!QDELETED(injected) && get_turf(injected) != apartment_turf, "Recovery must leave the injected mob alive outside the doomed apartment footprint.")
	TEST_ASSERT(!SSspatial_grid.untracked_movable_error(injected), "Recovery must repair raw-loc spatial-grid membership before moving the living occupant.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must remove its deliberately retained postphysical evidence.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_pre_token_beats_earlier_listener
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_pre_token_beats_earlier_listener/Run()
	var/list/fixture = make_live_escrow_slot("terminal_pre_token")
	TEST_ASSERT(fixture, "The pre-token ordering fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/terminal_ordering_probe/root = track_atom(new /obj/apartment_policy_test_node/terminal_ordering_probe(fixture["turf"]))
	var/datum/apartment_terminal_global_pre_qdel_attacker/attacker = new(root)
	tracked_terminal_attackers |= attacker
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_pre_token")
	TEST_ASSERT(transaction, "The pre-token ordering fixture must bind an exact escrow after its hostile listener is already registered.")
	if(!transaction)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The pre-token ordering fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow

	TEST_ASSERT(!transaction.cleanup_content_escrow_success(), "An earlier global listener's nested qdel must poison, not steal, the already-consumed exact entry token.")
	TEST_ASSERT_EQUAL(attacker.attempt_count, 1, "The earlier listener must attempt exactly one nested qdel during the outer PRE multicast.")
	TEST_ASSERT_EQUAL(root.destroy_call_count, 1, "Only the authorized outer qdel may run the target's Destroy chain.")
	TEST_ASSERT(!QDELETED(root) && (root in escrow.terminal_cleanup_recovery_only_atoms), "The poisoned outer target must survive only as recovery evidence after its single Destroy.")
	TEST_ASSERT(escrow.terminal_cleanup_violation_count > 0, "The tokenless nested qdel must poison the active escrow.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_pre_token_ordering"), "The earlier-listener race must remain contained for recovery.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction, escrow), "Fixture teardown must hard-clean the retained single-Destroy husk.")
	qdel(attacker)
	tracked_terminal_attackers -= attacker
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_blocks_external_living_qdel
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_blocks_external_living_qdel/Run()
	var/list/fixture = make_live_escrow_slot("terminal_external_living")
	TEST_ASSERT(fixture, "The external-living fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/terminal_external_living_qdeler/root = track_atom(new /obj/apartment_policy_test_node/terminal_external_living_qdeler(fixture["turf"]))
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/victim = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_external_living")
	TEST_ASSERT(transaction && safe_turf, "The external-living fixture must bind an escrow and exterior victim location.")
	if(!transaction || !safe_turf)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The external-living fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	root.external_living = victim
	TEST_ASSERT(!transaction.cleanup_content_escrow_success(), "An authorized item Destroy() must not qdel a living mob outside its exact registered graph.")
	TEST_ASSERT(!QDELETED(victim) && victim.loc == safe_turf, "The external living target must remain alive at its original safe location.")
	TEST_ASSERT(!QDELETED(root), "A callback that attempts an unrelated living qdel must leave the exact root recoverable.")
	TEST_ASSERT(escrow.terminal_cleanup_violation_count > 0, "The blocked nested qdel must poison the active exact cleanup capability.")
	TEST_ASSERT(!transaction.can_finalize_content_escrow_success(), "A poisoned exact cleanup capability must never publish terminal success.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_external_living_qdel"), "The poisoned postphysical escrow must remain safely contained for recovery.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must dispose only the retained exact graph.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_finds_living_in_qdeleted_child
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_finds_living_in_qdeleted_child/Run()
	var/list/fixture = make_live_escrow_slot("terminal_qdeleted_sink")
	TEST_ASSERT(fixture, "The qdeleted-child fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/terminal_qdeleted_child_sink/root = track_atom(new /obj/apartment_policy_test_node/terminal_qdeleted_child_sink(fixture["turf"]))
	var/obj/apartment_policy_test_node/child = track_atom(new /obj/apartment_policy_test_node(root))
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/injected = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_qdeleted_sink")
	TEST_ASSERT(transaction && safe_turf, "The qdeleted-child fixture must bind an escrow and exterior living identity.")
	if(!transaction || !safe_turf)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The qdeleted-child fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	root.qdeleted_sink = child
	root.injected_living = injected
	TEST_ASSERT(!transaction.cleanup_content_escrow_success(), "A living mob hidden in an already-qdeleted captured child must veto its parent's terminal qdel.")
	TEST_ASSERT(QDELETED(child), "The controlled child must be qdeleted before the parent injects the living identity into it.")
	TEST_ASSERT(!QDELETED(injected) && injected.loc == child, "The qdeleted identity must remain strongly retained so the hidden living occupant is observable.")
	TEST_ASSERT(!QDELETED(root), "The outer root must remain recoverable after the complete-graph post-Destroy scan vetoes it.")
	TEST_ASSERT(!transaction.can_finalize_content_escrow_success(), "A graph containing living under a qdeleted identity must never finalize.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_qdeleted_child_living"), "Recovery must evacuate living from qdeleted retained identities.")
	TEST_ASSERT(!QDELETED(injected) && injected.loc != child && get_turf(injected), "Recovery must leave the hidden living occupant alive on a real safe turf.")
	TEST_ASSERT(!SSspatial_grid.untracked_movable_error(injected), "Recovery must reconcile spatial-grid membership after the raw-loc child injection.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must dispose the retained nonliving graph after evacuation.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_terminal_finalize_rechecks_qdeleted_identities
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_finalize_rechecks_qdeleted_identities/Run()
	var/list/fixture = make_live_escrow_slot("terminal_finalize_gap")
	TEST_ASSERT(fixture, "The finalize-gap fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/container/root = track_atom(new /obj/apartment_policy_test_node/container(fixture["turf"]))
	var/obj/apartment_policy_test_node/child = track_atom(new /obj/apartment_policy_test_node(root))
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/mob/living/carbon/human/consistent/injected = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_finalize_gap")
	TEST_ASSERT(transaction && safe_turf, "The finalize-gap fixture must bind an escrow and exterior living identity.")
	if(!transaction || !safe_turf)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The finalize-gap fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	TEST_ASSERT(transaction.cleanup_content_escrow_success(), "The clean control graph must complete exact deletion before the staged-gap mutation.")
	TEST_ASSERT(QDELETED(root) && QDELETED(child), "The staged-gap mutation must target strongly retained qdeleted identities.")
	injected.loc = child
	TEST_ASSERT(!transaction.can_finalize_content_escrow_success(), "Terminal publication must rescan qdeleted identities after cleanup and reject a late living arrival.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_finalize_gap_living"), "Failure resolution must evacuate a staged-gap living arrival without recreating deleted content.")
	TEST_ASSERT(!QDELETED(injected) && injected.loc != child && get_turf(injected), "Staged-gap recovery must leave the living identity alive on a real turf.")
	TEST_ASSERT(!SSspatial_grid.untracked_movable_error(injected), "Staged-gap recovery must repair the raw-loc spatial-grid divergence.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must remove the retained deleted-identity evidence.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_deletes_registered_transients
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_deletes_registered_transients/Run()
	var/list/fixture = make_live_escrow_slot("terminal_transient")
	TEST_ASSERT(fixture, "The transient-cleanup fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/container/root = track_atom(new /obj/apartment_policy_test_node/container(fixture["turf"]))
	var/obj/effect/apartment_policy_transient_test/transient = track_atom(new /obj/effect/apartment_policy_transient_test(root))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_transient")
	TEST_ASSERT(transaction, "The transient-cleanup fixture must bind an exact escrow.")
	if(!transaction)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	TEST_ASSERT(!(transient in escrow.retained_snapshot.live_atoms), "A runtime-only effect must remain excluded from authenticated persistent content.")
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The transient-cleanup fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	TEST_ASSERT(transaction.cleanup_content_escrow_success(), "A frozen transient subtree must be deleted through its own exact capability before its persistent parent.")
	TEST_ASSERT(transient in escrow.terminal_cleanup_ephemeral_atoms, "The transient identity must be strongly registered until terminal publication.")
	TEST_ASSERT(QDELETED(transient) && QDELETED(root), "Exact cleanup must delete both runtime-only helpers and the persistent root.")
	TEST_ASSERT_EQUAL(escrow.terminal_cleanup_violation_count, 0, "Legitimate registered transient teardown must not poison the cleanup capability.")
	TEST_ASSERT(transaction.can_finalize_content_escrow_success(), "A clean transient subtree teardown must remain finalizable.")
	TEST_ASSERT(transaction.finalize_content_escrow_success(), "The clean transient fixture must publish terminal success.")
	transaction.release_guard()
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_supports_reflection_component
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_supports_reflection_component/Run()
	var/list/fixture = make_live_escrow_slot("terminal_reflection")
	TEST_ASSERT(fixture, "The reflection fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/root = track_atom(new /obj/apartment_policy_test_node(fixture["turf"]))
	root.dir = NORTH
	var/turf/reflection_neighbor_turf = get_step(fixture["turf"], SOUTH)
	var/obj/apartment_policy_test_node/reflection_neighbor = track_atom(new /obj/apartment_policy_test_node(reflection_neighbor_turf))
	var/datum/component/reflection/reflection = root.AddComponent(/datum/component/reflection)
	var/obj/effect/abstract/reflection_holder = locate(/obj/effect/abstract) in root
	var/obj/effect/abstract/reflection_sprite
	if(reflection && islist(reflection.reflected_movables))
		reflection_sprite = reflection.reflected_movables[reflection_neighbor]
	var/turf/shared_external_turf = get_step(fixture["turf"], EAST)
	var/obj/apartment_policy_test_node/shared_external = track_atom(new /obj/apartment_policy_test_node(shared_external_turf))
	root.resistance_flags |= FLAMMABLE
	shared_external.resistance_flags |= FLAMMABLE
	var/datum/component/burning/root_burning = root.AddComponent(/datum/component/burning, fire_particles = /particles/apartment_task8_shared)
	var/datum/component/acid/root_acid = root.AddComponent(/datum/component/acid, acid_particles = /particles/apartment_task8_shared)
	var/datum/component/burning/external_burning = shared_external.AddComponent(/datum/component/burning, fire_particles = /particles/apartment_task8_shared)
	var/datum/component/acid/external_acid = shared_external.AddComponent(/datum/component/acid, acid_particles = /particles/apartment_task8_shared)
	var/root_burning_key = root_burning ? "[root_burning.particle_type]_[isitem(root)]" : null
	var/root_acid_key = root_acid ? "[root_acid.particle_type]_[isitem(root)]" : null
	var/list/root_burning_pool = root_burning_key ? GLOB.shared_particles?[root_burning_key] : null
	var/list/root_acid_pool = root_acid_key ? GLOB.shared_particles?[root_acid_key] : null
	var/obj/effect/abstract/shared_particle_holder/external_burning_holder
	var/obj/effect/abstract/shared_particle_holder/external_acid_holder
	if(islist(root_burning_pool))
		for(var/obj/effect/abstract/shared_particle_holder/candidate as anything in root_burning_pool[1])
			if(candidate in shared_external.vis_contents)
				external_burning_holder = candidate
	if(islist(root_acid_pool))
		for(var/obj/effect/abstract/shared_particle_holder/candidate as anything in root_acid_pool[1])
			if(candidate in shared_external.vis_contents)
				external_acid_holder = candidate
	TEST_ASSERT(reflection && reflection_holder && reflection_neighbor && reflection_sprite, "The production reflection component must instantiate a holder and a real watched-neighbor sprite.")
	TEST_ASSERT(shared_external_turf && shared_external && root_burning && root_acid && external_burning && external_acid \
		&& external_burning_holder && external_acid_holder, "The shared-particle fixture must establish burning and acid subscribers with an external user.")
	if(!reflection || !reflection_holder || !reflection_neighbor || !reflection_sprite \
		|| !shared_external_turf || !shared_external || !root_burning || !root_acid || !external_burning || !external_acid \
		|| !external_burning_holder || !external_acid_holder)
		return
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_reflection")
	TEST_ASSERT(transaction, "The reflection fixture must bind an exact escrow.")
	if(!transaction)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	TEST_ASSERT(!(reflection_holder in escrow.retained_snapshot.live_atoms), "The production reflection holder must remain transient rather than serialized.")
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The reflection fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	TEST_ASSERT(transaction.cleanup_content_escrow_success(), "Pre-registering transient identities must preserve the production reflection component's teardown contract.")
	TEST_ASSERT(reflection_holder in escrow.terminal_cleanup_ephemeral_atoms, "The production holder must receive exact transient cleanup authorization.")
	TEST_ASSERT(QDELETED(reflection_holder) && QDELETED(root), "Reflection cleanup must delete its transient holder before the persistent owner.")
	TEST_ASSERT_EQUAL(escrow.terminal_cleanup_violation_count, 0, "Normal reflection component teardown must not be misclassified as hostile nested qdel.")
	var/list/post_root_burning_pool = GLOB.shared_particles?[root_burning_key]
	var/list/post_root_acid_pool = GLOB.shared_particles?[root_acid_key]
	TEST_ASSERT(!QDELETED(shared_external) && !QDELETED(external_burning) && !QDELETED(external_acid), "External shared-particle subscribers must survive deletion of the escrow owner.")
	TEST_ASSERT(islist(post_root_burning_pool) && post_root_burning_pool[2] > 0 && external_burning_holder in shared_external.vis_contents, "Owner-local burning cleanup must preserve the external pool user and its holder.")
	TEST_ASSERT(islist(post_root_acid_pool) && post_root_acid_pool[2] > 0 && external_acid_holder in shared_external.vis_contents, "Owner-local acid cleanup must preserve the external pool user and its holder.")
	TEST_ASSERT(transaction.can_finalize_content_escrow_success() && transaction.finalize_content_escrow_success(), "The reflection fixture must remain terminally finalizable.")
	transaction.release_guard()
	qdel(transaction)
	qdel(shared_external)
	TEST_ASSERT(QDELETED(shared_external), "The external shared-particle subscriber must be independently disposable after the owner transaction.")
	TEST_ASSERT(!GLOB.shared_particles?[root_burning_key] && !GLOB.shared_particles?[root_acid_key], "The registry-owned shared-particle pools must retire after their final user is removed.")


/datum/unit_test/apartment_terminal_cleanup_harddel_identity_is_cas_owned
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_harddel_identity_is_cas_owned/Run()
	var/list/fixture = make_live_escrow_slot("terminal_harddel")
	TEST_ASSERT(fixture, "The HARDDEL_NOW fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/terminal_harddel_now/first = track_atom(new /obj/apartment_policy_test_node/terminal_harddel_now(fixture["turf"]))
	var/obj/apartment_policy_test_node/terminal_harddel_now/second = track_atom(new /obj/apartment_policy_test_node/terminal_harddel_now(fixture["turf"]))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_harddel")
	TEST_ASSERT(transaction, "The HARDDEL_NOW fixture must bind an exact escrow.")
	if(!transaction)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The HARDDEL_NOW fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	var/first_ref = REF(first)
	var/second_ref = REF(second)
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_escrow_by_exact_atom[first], escrow, "The first hard-delete identity must be registered before cleanup.")
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_escrow_by_exact_atom[second], escrow, "The second hard-delete identity must be registered before cleanup.")
	TEST_ASSERT(transaction.cleanup_content_escrow_success(), "HARDDEL_NOW nulling must not lose the monotonic exact authorization between consecutive roots.")
	TEST_ASSERT(escrow.terminal_cleanup_completed_harddel_refs[first_ref] && escrow.terminal_cleanup_completed_harddel_refs[second_ref], "Each raw-nullified identity must retain its own frozen REF completion evidence.")
	TEST_ASSERT(SSapartments.terminal_cleanup_registry_intact(escrow), "Completed HARDDEL_NOW nulls must remain distinguishable from unexpected missing identities.")
	TEST_ASSERT_NULL(SSapartments.terminal_cleanup_authorized_atom, "Hard-delete cleanup must close its pointer authorization.")
	TEST_ASSERT_NULL(SSapartments.terminal_cleanup_authorized_escrow, "Hard-delete cleanup must close its escrow authorization.")
	TEST_ASSERT_NULL(SSapartments.terminal_cleanup_active_token, "Hard-delete cleanup must close its monotonic authorization token.")
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_guard_mode, APARTMENT_TERMINAL_QDEL_STAGED, "The completed exact hard-delete must return the shared guard to staged mode.")
	TEST_ASSERT(transaction.can_finalize_content_escrow_success(), "A clean two-root hard-delete must remain finalizable.")
	TEST_ASSERT(transaction.finalize_content_escrow_success(), "The two-root hard-delete fixture must publish terminal success.")
	for(var/registered_atom in SSapartments.terminal_cleanup_escrow_by_exact_atom)
		TEST_ASSERT(SSapartments.terminal_cleanup_escrow_by_exact_atom[registered_atom] != escrow, "Incremental CAS removal must leave no nullified HARDDEL_NOW key owned by the resolved escrow.")
	transaction.release_guard()
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_harddel_evidence_survives_later_failure
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_harddel_evidence_survives_later_failure/Run()
	var/list/fixture = make_live_escrow_slot("terminal_harddel_failure")
	TEST_ASSERT(fixture, "The mixed HARDDEL_NOW fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/terminal_qdel_poisoner/poisoner = track_atom(new /obj/apartment_policy_test_node/terminal_qdel_poisoner(fixture["turf"]))
	var/obj/apartment_policy_test_node/terminal_harddel_now/harddel_target = track_atom(new /obj/apartment_policy_test_node/terminal_harddel_now(fixture["turf"]))
	var/obj/effect/apartment_policy_transient_test/external_victim = track_atom(new /obj/effect/apartment_policy_transient_test(allocate_safe_evacuation_turf()))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_harddel_failure")
	TEST_ASSERT(transaction && external_victim.loc, "The mixed HARDDEL_NOW fixture must bind an escrow and exterior victim.")
	if(!transaction || !external_victim.loc)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The mixed HARDDEL_NOW fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	TEST_ASSERT(escrow.retained_snapshot.live_atoms.Find(harddel_target) > escrow.retained_snapshot.live_atoms.Find(poisoner), "Reverse cleanup must complete the HARDDEL_NOW identity before the later poisoner fails.")
	var/harddel_ref = REF(harddel_target)
	poisoner.qdel_target = external_victim

	TEST_ASSERT(!transaction.cleanup_content_escrow_success(), "A later tokenless nested qdel must fail the transaction after an earlier HARDDEL_NOW completion.")
	TEST_ASSERT(QDELETED(harddel_target), "The earlier exact HARDDEL_NOW identity must already be raw-deleted.")
	TEST_ASSERT(escrow.terminal_cleanup_completed_harddel_refs[harddel_ref], "The failed escrow must retain exact REF evidence for the earlier clean hard delete.")
	TEST_ASSERT(SSapartments.terminal_cleanup_registry_intact(escrow), "A clean recorded hard-delete null must remain auditable after a sibling poisons the transaction.")
	TEST_ASSERT(!QDELETED(external_victim), "The tokenless unrelated qdel must remain blocked.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_harddel_then_failure"), "The partially cleaned graph must remain retained and contained.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction, escrow), "Fixture teardown must use the retained completion ledger without rerunning Destroy.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_rejects_unproven_null_identity
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_rejects_unproven_null_identity/Run()
	var/list/fixture = make_live_escrow_slot("terminal_unproven_null")
	TEST_ASSERT(fixture, "The missing-identity fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/terminal_ordering_probe/root = track_atom(new /obj/apartment_policy_test_node/terminal_ordering_probe(fixture["turf"]))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_unproven_null")
	TEST_ASSERT(transaction, "The missing-identity fixture must bind an exact escrow.")
	if(!transaction)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The missing-identity fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	var/registered_index = escrow.terminal_cleanup_registered_atoms.Find(root)
	TEST_ASSERT(registered_index, "The frozen identity ledger must contain the exact persistent root.")
	escrow.terminal_cleanup_registered_atoms[registered_index] = null

	TEST_ASSERT(!transaction.cleanup_content_escrow_success(), "A null ledger entry without exact HARDDEL_NOW completion evidence must fail before Destroy runs.")
	TEST_ASSERT_EQUAL(root.destroy_call_count, 0, "Registry corruption must be detected before invoking the affected target's Destroy chain.")
	TEST_ASSERT(escrow.terminal_cleanup_violation_count > 0, "An unexplained frozen-identity null must poison terminal finalization.")
	TEST_ASSERT(!transaction.can_finalize_content_escrow_success(), "An unexplained missing identity must never become finalizable.")
	// Restore only the deliberately corrupted test mirror so normal retained-evidence teardown can clean the live root.
	escrow.terminal_cleanup_registered_atoms[registered_index] = root
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_unproven_null"), "The poisoned but still-live graph must remain contained for recovery.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction, escrow), "Fixture teardown must dispose the restored live identity without weakening the production validator.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_single_slot_wrapper_disposes_finalized_retained_transaction
	parent_type = /datum/unit_test/apartment_lifecycle
	var/list/tracked_template_registry_entries = list()

/datum/unit_test/apartment_single_slot_wrapper_disposes_finalized_retained_transaction/Destroy()
	restore_tracked_registry_entries(tracked_template_registry_entries, SScondos.condo_templates)
	tracked_template_registry_entries = null
	return ..()

/datum/unit_test/apartment_single_slot_wrapper_disposes_finalized_retained_transaction/Run()
	var/list/fixture = make_live_escrow_slot("wrapper_retained")
	TEST_ASSERT(fixture, "The wrapper-retention fixture must establish one authenticated live district apartment.")
	if(!fixture)
		return
	var/datum/district_slot/slot = fixture["slot"]
	var/datum/apartment_save_state/state = fixture["state"]
	var/datum/map_template/condo/old_template = fixture["template"]
	var/datum/district_block_instance/instance = slot.block_instance
	old_template.name = "trusted-template"
	install_tracked_registry_entry(tracked_template_registry_entries, SScondos.condo_templates, "trusted-template", old_template)
	instance.is_loaded = TRUE
	instance.footprint_turfs = slot.footprint_turfs.Copy()
	var/obj/machinery/door/airlock/district_slot/front_door/front_door = track_atom(new(slot.bottom_left))
	front_door.resolved_slot = slot
	slot.front_door = front_door
	TEST_ASSERT(SSapartments.capture_district_block_shell(instance, list(front_door), instance.footprint_turfs), "The real wrapper fixture must protect its permanent district door before physical replacement.")
	var/datum/map_template/condo/apartment_lifecycle_test/vacant_template = new
	tracked_escrow_templates |= vacant_template
	var/datum/district_definition/definition = new
	tracked_district_definitions |= definition
	definition.district_id = instance.district_id
	definition.vacant_templates_by_room_type = list()
	definition.vacant_templates_by_room_type[slot.room_type] = vacant_template
	install_tracked_registry_entry(tracked_district_definition_registry_entries, SSdistricts.district_definitions, definition.district_id, definition)
	var/obj/apartment_policy_test_node/terminal_recursive_self_qdeler/root = track_atom(new(slot.bottom_left))
	SSapartments.attach_apartment_container_trackers(slot, state)
	var/datum/component/apartment_persistence_tracker/root_tracker = root.GetComponent(/datum/component/apartment_persistence_tracker)
	TEST_ASSERT_EQUAL(root_tracker?.resolve_state(), state, "The wrapper fixture's hostile root must carry the exact current state and generation before terminal cleanup.")
	var/owner_key = state.owner_key
	var/owner_ckey = state.owner_ckey
	var/owner_slot_index = state.owner_slot_index
	var/expected_generation = state.load_generation
	var/active_count_before = length(SSapartments.active_content_escrows_by_transaction)

	root.recursive_qdel_armed = TRUE
	var/unload_succeeded = SSapartments.save_and_unload_loaded_apartment(owner_ckey, owner_slot_index, "unit_test_wrapper_retained", slot, expected_generation)
	root?.recursive_qdel_armed = FALSE
	TEST_ASSERT(!unload_succeeded, "The real single-slot wrapper must report terminal failure from the recursive Destroy fixture.")
	TEST_ASSERT_EQUAL(root.destroy_call_count, 1, "The wrapper must reach the hostile root's terminal Destroy exactly once before unresolved-registry assertions.")
	var/datum/apartment_content_escrow/escrow = find_retained_content_escrow(null, owner_key)
	TEST_ASSERT(escrow?.retained_as_unresolved, "The wrapper must leave the exact failed escrow in the unresolved registry.")
	if(!escrow)
		return
	TEST_ASSERT_EQUAL(length(SSapartments.active_content_escrows_by_transaction), active_count_before, "Retaining the failed escrow must atomically remove the wrapper's private active transaction entry.")
	for(var/datum/apartment_unload_transaction/active_transaction as anything in SSapartments.active_content_escrows_by_transaction)
		TEST_ASSERT(SSapartments.active_content_escrows_by_transaction[active_transaction] != escrow, "No active transaction key may retain the unresolved escrow.")
	var/datum/apartment_unload_transaction/finalized_transaction = escrow?.transaction_ref?.resolve()
	TEST_ASSERT(!finalized_transaction || QDELETED(finalized_transaction), "The wrapper's finalized transaction must be safely disposable after ownership transfers to unresolved recovery.")
	TEST_ASSERT(root in escrow.terminal_cleanup_recovery_only_atoms, "The wrapper must preserve its torn-down root only as recovery evidence.")
	TEST_ASSERT(dispose_retained_content_escrow(finalized_transaction, escrow), "Fixture teardown must clean the unresolved escrow without requiring its former active transaction key.")


/datum/unit_test/apartment_terminal_cleanup_blocks_sibling_qdel
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_blocks_sibling_qdel/Run()
	var/list/fixture = make_live_escrow_slot("terminal_sibling")
	TEST_ASSERT(fixture, "The sibling-qdel fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/terminal_qdel_poisoner/first = track_atom(new /obj/apartment_policy_test_node/terminal_qdel_poisoner(fixture["turf"]))
	var/obj/apartment_policy_test_node/terminal_qdel_poisoner/second = track_atom(new /obj/apartment_policy_test_node/terminal_qdel_poisoner(fixture["turf"]))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_sibling")
	TEST_ASSERT(transaction, "The sibling-qdel fixture must bind an exact escrow.")
	if(!transaction)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The sibling-qdel fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	var/first_index = escrow.retained_snapshot.live_atoms.Find(first)
	var/second_index = escrow.retained_snapshot.live_atoms.Find(second)
	var/obj/apartment_policy_test_node/terminal_qdel_poisoner/attacker = first_index > second_index ? first : second
	var/obj/apartment_policy_test_node/terminal_qdel_poisoner/victim = attacker == first ? second : first
	attacker.qdel_target = victim
	TEST_ASSERT(!transaction.cleanup_content_escrow_success(), "One authorized root must not qdel a separately captured sibling identity.")
	TEST_ASSERT(!QDELETED(attacker) && !QDELETED(victim), "A blocked sibling qdel must leave both exact roots recoverable.")
	TEST_ASSERT(escrow.terminal_cleanup_violation_count > 0, "The sibling qdel attempt must poison terminal cleanup.")
	TEST_ASSERT(!transaction.can_finalize_content_escrow_success(), "A poisoned sibling teardown must never finalize.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_sibling_qdel"), "Sibling-qdel failure must retain a completely contained exact graph.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must dispose both retained sibling identities exactly.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_blocks_cross_escrow_qdel
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_blocks_cross_escrow_qdel/Run()
	var/list/first_fixture = make_live_escrow_slot("terminal_cross_first")
	var/list/second_fixture = make_live_escrow_slot("terminal_cross_second")
	TEST_ASSERT(first_fixture && second_fixture, "The cross-escrow fixture must establish two authenticated live apartments.")
	if(!first_fixture || !second_fixture)
		return
	var/obj/apartment_policy_test_node/terminal_qdel_poisoner/attacker = track_atom(new /obj/apartment_policy_test_node/terminal_qdel_poisoner(first_fixture["turf"]))
	var/obj/apartment_policy_test_node/terminal_qdel_poisoner/victim = track_atom(new /obj/apartment_policy_test_node/terminal_qdel_poisoner(second_fixture["turf"]))
	var/datum/apartment_unload_transaction/first_transaction = prepare_live_escrow_transaction(first_fixture, "terminal_cross_first")
	var/datum/apartment_unload_transaction/second_transaction = prepare_live_escrow_transaction(second_fixture, "terminal_cross_second")
	TEST_ASSERT(first_transaction && second_transaction, "Both cross-escrow transactions must bind exact private escrows.")
	if(!first_transaction || !second_transaction)
		return
	var/first_failure_phase = advance_live_escrow_to_terminal_cleanup(first_transaction)
	var/list/registry_identity = SSapartments.terminal_cleanup_escrow_by_exact_atom
	var/second_failure_phase = advance_live_escrow_to_terminal_cleanup(second_transaction)
	TEST_ASSERT_NULL(first_failure_phase, "The first cross-escrow fixture must reach terminal cleanup; failed at [first_failure_phase].")
	TEST_ASSERT_NULL(second_failure_phase, "The second cross-escrow fixture must reach terminal cleanup; failed at [second_failure_phase].")
	if(first_failure_phase || second_failure_phase)
		return
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_escrow_by_exact_atom, registry_identity, "Registering a second escrow must incrementally mutate the existing registry instead of replacing its list identity.")
	var/datum/apartment_content_escrow/first_escrow = first_transaction.content_escrow
	var/datum/apartment_content_escrow/second_escrow = second_transaction.content_escrow
	attacker.qdel_target = victim
	TEST_ASSERT(!first_transaction.cleanup_content_escrow_success(), "An authorized root must not qdel an exact identity owned by another staged escrow.")
	TEST_ASSERT(!QDELETED(attacker) && !QDELETED(victim), "Cross-escrow qdel rejection must preserve both owners' exact roots.")
	TEST_ASSERT(first_escrow.terminal_cleanup_violation_count > 0, "The active attacker escrow must record the cross-escrow violation.")
	TEST_ASSERT(second_escrow.terminal_cleanup_violation_count > 0, "The target-owner escrow must independently record the cross-escrow violation.")
	TEST_ASSERT(!first_transaction.can_finalize_content_escrow_success(), "The active cross-escrow attacker must never finalize.")
	TEST_ASSERT(!second_transaction.cleanup_content_escrow_success(), "The poisoned target escrow must reject cleanup before deleting its root.")
	TEST_ASSERT(!second_transaction.can_finalize_content_escrow_success(), "The poisoned target escrow must never finalize.")
	TEST_ASSERT(first_transaction.resolve_content_escrow_failure("unit_test_cross_escrow_attacker"), "The attacker escrow must remain safely contained.")
	TEST_ASSERT(second_transaction.resolve_content_escrow_failure("unit_test_cross_escrow_target"), "The target escrow must remain safely contained.")
	TEST_ASSERT(dispose_retained_content_escrow(first_transaction), "Fixture teardown must dispose the attacker graph exactly.")
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_escrow_by_exact_atom, registry_identity, "Removing one escrow must preserve the shared registry list identity and the other escrow's exact entries.")
	TEST_ASSERT(dispose_retained_content_escrow(second_transaction), "Fixture teardown must dispose the target graph exactly.")
	first_transaction.release_guard(FALSE)
	second_transaction.release_guard(FALSE)
	qdel(first_transaction)
	qdel(second_transaction)


/datum/unit_test/apartment_terminal_cleanup_blocks_late_staged_descendant
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_blocks_late_staged_descendant/Run()
	var/list/fixture = make_live_escrow_slot("terminal_staged_descendant")
	TEST_ASSERT(fixture, "The staged-descendant fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/container/root = track_atom(new /obj/apartment_policy_test_node/container(fixture["turf"]))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_staged_descendant")
	TEST_ASSERT(transaction, "The staged-descendant fixture must bind an exact escrow.")
	if(!transaction)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The staged-descendant fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	var/obj/effect/apartment_policy_transient_test/late_descendant = track_atom(new /obj/effect/apartment_policy_transient_test(root))
	TEST_ASSERT_NULL(SSapartments.terminal_cleanup_escrow_by_exact_atom[late_descendant], "A post-registration descendant must begin outside the frozen exact registry.")

	qdel(late_descendant)

	TEST_ASSERT(!QDELETED(late_descendant) && late_descendant.loc == root, "STAGED mode must block an unregistered target whose loc ancestry reaches a registered exact identity.")
	TEST_ASSERT(escrow.terminal_cleanup_violation_count > 0, "The staged descendant qdel attempt must poison its owning escrow.")
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_guard_mode, APARTMENT_TERMINAL_QDEL_STAGED, "A staged denial must not open a cleanup authorization.")
	TEST_ASSERT(!transaction.cleanup_content_escrow_success(), "A poisoned staged graph must not enter terminal destruction.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_staged_descendant_qdel"), "The poisoned postphysical graph must remain safely retained for recovery.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must dispose the retained staged-descendant graph.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_blocks_recursive_self_qdel
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_blocks_recursive_self_qdel/Run()
	var/list/fixture = make_live_escrow_slot("terminal_recursive_self")
	TEST_ASSERT(fixture, "The recursive-self fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/terminal_recursive_self_qdeler/root = track_atom(new /obj/apartment_policy_test_node/terminal_recursive_self_qdeler(fixture["turf"]))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_recursive_self")
	TEST_ASSERT(transaction, "The recursive-self fixture must bind an exact escrow.")
	if(!transaction)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The recursive-self fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow

	root.recursive_qdel_armed = TRUE
	var/cleanup_succeeded = transaction.cleanup_content_escrow_success()
	root?.recursive_qdel_armed = FALSE
	TEST_ASSERT(!cleanup_succeeded, "qdel(src) from Destroy must be denied before the generic recursive-qdel crash path.")
	TEST_ASSERT(!QDELETED(root), "The poisoned outer target must be cancelled into recovery instead of crashing or being queued.")
	TEST_ASSERT_EQUAL(root.destroy_call_count, 1, "Recursive self-qdel denial must never re-enter Destroy.")
	TEST_ASSERT(root in escrow.terminal_cleanup_recovery_only_atoms, "A torn-down outer target must be explicitly classified as recovery-only.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_recursive_self_qdel"), "The recovery-only self-qdel husk must remain contained.")
	TEST_ASSERT_EQUAL(root.destroy_call_count, 1, "Postphysical recovery must not invoke Destroy twice on a recovery-only husk.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must hard-clean the retained self-qdel husk without rerunning Destroy.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_blocks_target_signal_qdels
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_blocks_target_signal_qdels/Run()
	for(var/registered_signal in list(COMSIG_PREQDELETED, COMSIG_QDELETING))
		var/list/fixture = make_live_escrow_slot("terminal_signal_attack")
		TEST_ASSERT(fixture, "The [registered_signal] fixture must establish one authenticated live apartment.")
		if(!fixture)
			continue
		var/obj/apartment_policy_test_node/root = track_atom(new /obj/apartment_policy_test_node(fixture["turf"]))
		var/obj/effect/apartment_policy_transient_test/victim = track_atom(new /obj/effect/apartment_policy_transient_test(allocate_safe_evacuation_turf()))
		var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_signal_attack")
		TEST_ASSERT(transaction && victim.loc, "The [registered_signal] fixture must bind an escrow and unrelated victim.")
		if(!transaction || !victim.loc)
			continue
		var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
		TEST_ASSERT_NULL(failure_phase, "The [registered_signal] fixture must reach terminal cleanup; failed at [failure_phase].")
		if(failure_phase)
			continue
		var/datum/apartment_content_escrow/escrow = transaction.content_escrow
		var/datum/apartment_terminal_signal_qdel_attacker/attacker = new(root, registered_signal, victim)

		TEST_ASSERT(!transaction.cleanup_content_escrow_success(), "A [registered_signal] listener must not escape the already-active global qdel boundary.")
		TEST_ASSERT_EQUAL(attacker.attempt_count, 1, "The [registered_signal] attack callback must run exactly once.")
		TEST_ASSERT(!QDELETED(victim), "The unrelated nested [registered_signal] qdel target must survive.")
		TEST_ASSERT(!QDELETED(root), "The poisoned outer [registered_signal] target must remain recovery-only.")
		TEST_ASSERT(root in escrow.terminal_cleanup_recovery_only_atoms, "The torn-down [registered_signal] outer target must never be republished.")
		qdel(attacker)
		TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_[registered_signal]_qdel"), "The [registered_signal] attack must retain a contained recovery graph.")
		TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must dispose the retained [registered_signal] graph.")
		transaction.release_guard(FALSE)
		qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_blocks_forced_unrelated_qdel
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_blocks_forced_unrelated_qdel/Run()
	var/list/fixture = make_live_escrow_slot("terminal_forced_nested")
	TEST_ASSERT(fixture, "The forced-nested fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/terminal_qdel_poisoner/root = track_atom(new /obj/apartment_policy_test_node/terminal_qdel_poisoner(fixture["turf"]))
	var/obj/effect/apartment_policy_transient_test/victim = track_atom(new /obj/effect/apartment_policy_transient_test(allocate_safe_evacuation_turf()))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_forced_nested")
	TEST_ASSERT(transaction && victim.loc, "The forced-nested fixture must bind an escrow and unrelated victim.")
	if(!transaction || !victim.loc)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The forced-nested fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	root.qdel_target = victim
	root.qdel_force = TRUE

	TEST_ASSERT(!transaction.cleanup_content_escrow_success(), "ACTIVE mode must block a forced nested qdel even when its target is unrelated nonliving content.")
	TEST_ASSERT(!QDELETED(victim), "Force must not bypass the active apartment cleanup capability.")
	TEST_ASSERT(!QDELETED(root) && (root in escrow.terminal_cleanup_recovery_only_atoms), "The forced-attack outer target must be retained recovery-only.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_forced_nested_qdel"), "The forced nested-qdel failure must remain contained.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must dispose the forced-attack graph.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_expires_sleeping_destroy
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_expires_sleeping_destroy/Run()
	var/list/fixture = make_live_escrow_slot("terminal_sleep")
	TEST_ASSERT(fixture, "The sleeping-Destroy fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/registered_sibling = track_atom(new /obj/apartment_policy_test_node(fixture["turf"]))
	var/obj/apartment_policy_test_node/terminal_sleeping_qdeler/root = track_atom(new /obj/apartment_policy_test_node/terminal_sleeping_qdeler(fixture["turf"]))
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/obj/effect/apartment_policy_transient_test/unrelated_nonliving = track_atom(new /obj/effect/apartment_policy_transient_test(safe_turf))
	var/obj/apartment_policy_test_node/container/unrelated_living_container = track_atom(new /obj/apartment_policy_test_node/container(safe_turf))
	var/mob/living/carbon/human/consistent/nested_external_living = track_atom(allocate(/mob/living/carbon/human/consistent, unrelated_living_container))
	var/mob/living/carbon/human/consistent/external_living = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_sleep")
	TEST_ASSERT(transaction && safe_turf, "The sleeping-Destroy fixture must bind an escrow and exterior targets.")
	if(!transaction || !safe_turf)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The sleeping-Destroy fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	TEST_ASSERT(escrow.retained_snapshot.live_atoms.Find(root) > escrow.retained_snapshot.live_atoms.Find(registered_sibling), "The sleeping attacker must run before its registered sibling in the reverse terminal-cleanup order.")
	root.unrelated_nonliving = unrelated_nonliving
	root.unrelated_living_container = unrelated_living_container
	root.external_living = external_living
	root.registered_target = registered_sibling

	TEST_ASSERT(!transaction.cleanup_content_escrow_success(), "A Destroy crossing world.time must expire and cancel its exact outer cleanup authorization.")
	TEST_ASSERT(QDELETED(unrelated_nonliving), "EXPIRED mode may allow unrelated nonliving cleanup so a sleeping Destroy can unwind.")
	TEST_ASSERT(!QDELETED(unrelated_living_container), "EXPIRED mode must block an unrelated container whose recursive contents include living.")
	TEST_ASSERT(!QDELETED(nested_external_living) && nested_external_living.loc == unrelated_living_container, "Blocking the exterior container must preserve its nested living identity in place.")
	TEST_ASSERT(!QDELETED(external_living), "EXPIRED mode must continue blocking every living qdel.")
	TEST_ASSERT(!QDELETED(registered_sibling), "EXPIRED mode must continue blocking registered exact identities.")
	TEST_ASSERT(!QDELETED(root) && (root in escrow.terminal_cleanup_recovery_only_atoms), "The slept outer target must be retained as a recovery-only husk.")
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_guard_mode, APARTMENT_TERMINAL_QDEL_STAGED, "Finishing a cancelled slept qdel must restore the shared staged fence.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_sleeping_destroy"), "The expired outer graph must remain contained after living evacuation.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must dispose the slept recovery-only graph.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_rejects_stale_auth_token
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_rejects_stale_auth_token/Run()
	var/list/fixture = make_live_escrow_slot("terminal_stale_token")
	TEST_ASSERT(fixture, "The stale-token fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/obj/apartment_policy_test_node/first = track_atom(new /obj/apartment_policy_test_node(fixture["turf"]))
	var/obj/apartment_policy_test_node/second = track_atom(new /obj/apartment_policy_test_node(fixture["turf"]))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_stale_token")
	TEST_ASSERT(transaction, "The stale-token fixture must bind an exact escrow.")
	if(!transaction)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The stale-token fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	var/first_token = SSapartments.authorize_terminal_cleanup_atom(escrow, first)
	var/datum/callback/first_pre_guard = CALLBACK(SSapartments, TYPE_PROC_REF(/datum/controller/subsystem/apartments, terminal_cleanup_pre_destroy_guard), escrow, first, first_token)
	var/datum/callback/first_guard = CALLBACK(SSapartments, TYPE_PROC_REF(/datum/controller/subsystem/apartments, terminal_cleanup_post_destroy_guard), escrow, first, first_token)
	qdel(first, post_destroy_guard = first_guard, pre_destroy_guard = first_pre_guard)
	TEST_ASSERT(SSapartments.finish_terminal_cleanup_atom(escrow, first_token), "The first exact token must close only its completed deletion.")
	var/second_token = SSapartments.authorize_terminal_cleanup_atom(escrow, second)
	TEST_ASSERT(second_token > first_token, "Every exact cleanup authorization must receive a strictly monotonic token.")

	TEST_ASSERT(!SSapartments.finish_terminal_cleanup_atom(escrow, first_token), "A completed stale token must not close a later active authorization.")
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_active_token, second_token, "Rejecting a stale token must preserve the newer active token.")
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_authorized_atom, second, "Rejecting a stale token must preserve the newer exact pointer.")
	var/datum/callback/second_pre_guard = CALLBACK(SSapartments, TYPE_PROC_REF(/datum/controller/subsystem/apartments, terminal_cleanup_pre_destroy_guard), escrow, second, second_token)
	var/datum/callback/second_guard = CALLBACK(SSapartments, TYPE_PROC_REF(/datum/controller/subsystem/apartments, terminal_cleanup_post_destroy_guard), escrow, second, second_token)
	qdel(second, post_destroy_guard = second_guard, pre_destroy_guard = second_pre_guard)
	TEST_ASSERT(SSapartments.finish_terminal_cleanup_atom(escrow, second_token), "The current token must still close after a stale-token attempt.")
	TEST_ASSERT_EQUAL(escrow.terminal_cleanup_violation_count, 0, "Rejecting a stale close token must not poison either otherwise-valid exact deletion.")
	// This test manually drove both exact qdel capabilities instead of calling cleanup_success_originals(). Record
	// the equivalent test-only terminal state only after every cell is proven empty and destroyed.
	TEST_ASSERT(escrow.destroy_empty_cells_and_holder(), "The manually completed token probe must leave every private escrow cell empty.")
	escrow.originals_destroyed = TRUE
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_manual_token_probe"), "The test's deliberate out-of-band exact deletions must remain safely contained as failed transaction evidence.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown must dispose the manually completed token probe.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_terminal_cleanup_cancels_harddel_with_living
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_terminal_cleanup_cancels_harddel_with_living/Run()
	var/list/fixture = make_live_escrow_slot("terminal_harddel_living")
	TEST_ASSERT(fixture, "The HARDDEL_NOW-living fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/obj/apartment_policy_test_node/terminal_harddel_living/root = track_atom(new /obj/apartment_policy_test_node/terminal_harddel_living(fixture["turf"]))
	var/mob/living/carbon/human/consistent/injected = track_atom(allocate(/mob/living/carbon/human/consistent, safe_turf))
	var/datum/apartment_unload_transaction/transaction = prepare_live_escrow_transaction(fixture, "terminal_harddel_living")
	TEST_ASSERT(transaction && safe_turf, "The HARDDEL_NOW-living fixture must bind an escrow and exterior living identity.")
	if(!transaction || !safe_turf)
		return
	var/failure_phase = advance_live_escrow_to_terminal_cleanup(transaction)
	TEST_ASSERT_NULL(failure_phase, "The HARDDEL_NOW-living fixture must reach terminal cleanup; failed at [failure_phase].")
	if(failure_phase)
		return
	var/datum/apartment_content_escrow/escrow = transaction.content_escrow
	root.injected_living = injected

	TEST_ASSERT(!transaction.cleanup_content_escrow_success(), "Late living must cancel the explicit callback before core qdel acts on HARDDEL_NOW.")
	TEST_ASSERT(!QDELETED(root) && isnull(root.loc), "The cancelled HARDDEL_NOW target must survive only as a torn-down nullspace husk.")
	TEST_ASSERT(!QDELETED(injected) && injected.loc == root, "The living identity must survive under the strongly retained cancelled target.")
	TEST_ASSERT(root in escrow.terminal_cleanup_recovery_only_atoms, "The cancelled hard-delete target must be permanently recovery-only.")
	TEST_ASSERT_EQUAL(SSapartments.terminal_cleanup_escrow_by_exact_atom[root], escrow, "A cancelled hard-delete must retain its exact staged qdel fence.")
	TEST_ASSERT_EQUAL(root.destroy_call_count, 1, "The initial hard-delete attempt must invoke Destroy exactly once.")
	TEST_ASSERT(transaction.resolve_content_escrow_failure("unit_test_harddel_living"), "Recovery must evacuate living while retaining the torn-down exact husk.")
	TEST_ASSERT(!QDELETED(injected) && get_turf(injected), "Recovery must move the injected living identity back to a real turf.")
	TEST_ASSERT_EQUAL(root.destroy_call_count, 1, "Recovery must never retry Destroy on the recovery-only husk.")
	TEST_ASSERT(!transaction.can_finalize_content_escrow_success(), "An escrow containing a recovery-only husk must never publish terminal success.")
	TEST_ASSERT(dispose_retained_content_escrow(transaction), "Fixture teardown may hard-clean the retained husk without invoking Destroy again.")
	transaction.release_guard(FALSE)
	qdel(transaction)


/datum/unit_test/apartment_unload_guard_release_is_cas_owned
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_unload_guard_release_is_cas_owned/Run()
	var/list/fixture = make_live_escrow_slot("guard_cas")
	TEST_ASSERT(fixture, "The unload-guard fixture must establish one authenticated live apartment.")
	if(!fixture)
		return
	var/datum/district_slot/slot = fixture["slot"]
	var/datum/apartment_save_state/state = fixture["state"]
	var/datum/apartment_unload_transaction/first = new(
		SSapartments,
		state.owner_ckey,
		state.owner_slot_index,
		"guard_cas_first",
		slot,
		state.load_generation,
	)
	var/datum/apartment_unload_transaction/replacement = new(
		SSapartments,
		state.owner_ckey,
		state.owner_slot_index,
		"guard_cas_replacement",
		slot,
		state.load_generation,
	)
	tracked_unload_transactions |= first
	tracked_unload_transactions |= replacement
	TEST_ASSERT(first.acquire_guard(), "The first transaction must acquire both exact unload-guard edges.")
	var/datum/weakref/replacement_owner = replacement.guard_owner_ref
	state.unload_guard_owner_ref = replacement_owner
	slot.unload_guard_owner_ref = replacement_owner
	var/release_succeeded = first.release_guard(FALSE)
	TEST_ASSERT(!release_succeeded, "A stale transaction must report that its unload-guard release lost ownership.")
	TEST_ASSERT(state.unload_in_progress && slot.unload_in_progress, "A stale release must not clear a replacement transaction's boolean gates.")
	TEST_ASSERT(state.unload_guard_owner_ref == replacement_owner, "A stale release must preserve the replacement save-state owner token.")
	TEST_ASSERT(slot.unload_guard_owner_ref == replacement_owner, "A stale release must preserve the replacement slot owner token.")
	TEST_ASSERT_NULL(state.timer_id, "A mismatched release must not schedule deferred autosave work.")
	TEST_ASSERT(slot.quarantined, "Losing exact guard ownership must quarantine the apartment instead of reopening admission.")

	state.unload_in_progress = FALSE
	state.unload_guard_owner_ref = null
	slot.unload_in_progress = FALSE
	slot.unload_guard_owner_ref = null




/// A deliberately permissive generic guard. Secure reservation types must reject this caller-selected authority
/// before invoking any of its lifecycle methods, even though every method would otherwise accept mutation.
/datum/turf_empty_guard/apartment_untrusted_release_guard
	var/footprint_ready_call_count = 0
	var/prepare_call_count = 0
	var/delete_call_count = 0
	var/finish_call_count = 0
	var/retire_call_count = 0

/datum/turf_empty_guard/apartment_untrusted_release_guard/footprint_is_ready(list/turf/expected_footprint)
	footprint_ready_call_count++
	return TRUE

/datum/turf_empty_guard/apartment_untrusted_release_guard/prepare_turf(turf/target_turf, list/deletion_targets, list/auxiliary_owners)
	prepare_call_count++
	return TRUE

/datum/turf_empty_guard/apartment_untrusted_release_guard/delete_target(turf/target_turf, atom/movable/target)
	delete_call_count++
	return ..()

/datum/turf_empty_guard/apartment_untrusted_release_guard/finish_turf(turf/target_turf, list/deletion_targets)
	finish_call_count++
	return TRUE

/datum/turf_empty_guard/apartment_untrusted_release_guard/retire_after_success(list/turf/expected_footprint)
	retire_call_count++
	return TRUE

/datum/unit_test/apartment_secure_reservation_rejects_caller_guard
	abstract_type = /datum/unit_test/apartment_secure_reservation_rejects_caller_guard
	parent_type = /datum/unit_test/apartment_physical_atomicity
	var/reservation_type

/datum/unit_test/apartment_secure_reservation_rejects_caller_guard/Run()
	var/datum/turf_reservation/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = reservation_type,
	)
	TEST_ASSERT(reservation, "[reservation_type] must allocate a real claim for caller-guard rejection.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/list/obj/effect/apartment_physical_release_sentinel/sentinels = seed_release_sentinels(frozen_union)
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/datum/turf_empty_guard/apartment_untrusted_release_guard/caller_guard = new
	var/list/results = list()

	results["release_result"] = reservation.Release(TRUE, caller_guard)
	results["caller_guard_was_never_used"] = caller_guard.footprint_ready_call_count == 0 \
		&& caller_guard.prepare_call_count == 0 \
		&& caller_guard.delete_call_count == 0 \
		&& caller_guard.finish_call_count == 0 \
		&& caller_guard.retire_call_count == 0
	results["all_contents_survived"] = TRUE
	for(var/obj/effect/apartment_physical_release_sentinel/sentinel as anything in sentinels)
		if(QDELETED(sentinel))
			results["all_contents_survived"] = FALSE
			break
	results["claim_retained"] = union_is_claimed_by(reservation, frozen_union)
	results["claim_withheld"] = union_is_withheld(frozen_union)
	results["was_quarantined"] = !!reservation.vars["quarantined"]
	results["caller_guard_was_not_retained"] = reservation.vars["server_release_clear_guard"] != caller_guard
	results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, sentinels)
	if(!QDELETED(caller_guard))
		qdel(caller_guard)

	TEST_ASSERT(isnum(results["release_result"]) && results["release_result"] == FALSE, "[reservation_type] Release(TRUE, caller_guard) must reject caller-selected generic authority exactly.")
	TEST_ASSERT(results["caller_guard_was_never_used"] && results["all_contents_survived"], "[reservation_type] must reject the generic guard before any guard callback or coordinate mutation.")
	TEST_ASSERT(results["claim_retained"] && results["claim_withheld"] && results["was_quarantined"], "[reservation_type] caller-guard rejection must retain and quarantine the complete exact claim.")
	TEST_ASSERT(results["caller_guard_was_not_retained"], "[reservation_type] must never promote caller-selected generic authority into its retained server barrier slot.")
	TEST_ASSERT(results["no_packet_was_queued"] && results["queue_restored"], "[reservation_type] caller-guard rejection must not publish or enqueue any claimed coordinate.")

/datum/unit_test/apartment_secure_condo_rejects_caller_guard
	parent_type = /datum/unit_test/apartment_secure_reservation_rejects_caller_guard
	reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test

/datum/unit_test/apartment_secure_district_rejects_caller_guard
	parent_type = /datum/unit_test/apartment_secure_reservation_rejects_caller_guard
	reservation_type = /datum/turf_reservation/district_block/apartment_physical_production_guard_test

/// Injects one raw-loc identity from the public release notification and records whether every listener observed
/// physically normalized coordinates that were still owned and withheld by the exact reservation transaction.
/datum/apartment_release_signal_injector
	var/datum/turf_reservation/expected_reservation
	var/list/turf/expected_union
	var/atom/movable/injected_identity
	var/injected = FALSE
	var/signal_count = 0
	var/observed_only_staged_state = TRUE

/datum/apartment_release_signal_injector/New(
	datum/turf_reservation/reservation,
	list/turf/frozen_union,
	atom/movable/injected_identity,
)
	. = ..()
	expected_reservation = reservation
	expected_union = frozen_union.Copy()
	src.injected_identity = injected_identity
	for(var/turf/target as anything in expected_union)
		RegisterSignal(target, COMSIG_TURF_RESERVATION_RELEASED, PROC_REF(on_released))

/datum/apartment_release_signal_injector/Destroy()
	for(var/turf/target as anything in expected_union)
		UnregisterSignal(target, COMSIG_TURF_RESERVATION_RELEASED)
	expected_reservation = null
	expected_union = null
	injected_identity = null
	return ..()

/datum/apartment_release_signal_injector/proc/on_released(turf/source, datum/turf_reservation/released_reservation)
	SIGNAL_HANDLER
	signal_count++
	var/list/current_union = list()
	current_union += expected_reservation?.reserved_turfs
	current_union += expected_reservation?.cordon_turfs
	var/list/unused_on_z = SSmapping.unused_turfs["[source.z]"]
	if(released_reservation != expected_reservation || !(source in expected_union) \
		|| !expected_reservation.release_in_progress \
		|| !apartment_same_turf_footprint(current_union, expected_union) \
		|| SSmapping.used_turfs[source] != expected_reservation \
		|| source.turf_flags != RESERVATION_TURF || (source in unused_on_z))
		observed_only_staged_state = FALSE
	if(!injected && injected_identity)
		injected = TRUE
		injected_identity.loc = source

/datum/unit_test/apartment_release_signal_residue_is_withheld
	abstract_type = /datum/unit_test/apartment_release_signal_residue_is_withheld
	parent_type = /datum/unit_test/apartment_physical_atomicity
	var/inject_living = FALSE

/datum/unit_test/apartment_release_signal_residue_is_withheld/Run()
	var/datum/turf_reservation/condo/apartment_physical_atomicity_test/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test,
	)
	TEST_ASSERT(reservation, "The release-signal residue fixture must allocate a real secure condo claim.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/atom/movable/injected_identity
	if(inject_living)
		injected_identity = allocate(/mob/living/carbon/human/consistent, safe_turf)
	else
		injected_identity = new /obj/effect/apartment_physical_release_sentinel(safe_turf)
	var/datum/apartment_release_signal_injector/injector = new(reservation, frozen_union, injected_identity)
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	results["release_result"] = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/retained_barrier = reservation.server_release_clear_guard
	results["all_signals_saw_staged_state"] = injector.injected \
		&& injector.signal_count == length(frozen_union) \
		&& injector.observed_only_staged_state
	results["residue_survived_in_claim"] = injected_identity && !QDELETED(injected_identity) \
		&& (get_turf(injected_identity) in frozen_union)
	results["claim_retained"] = union_is_claimed_by(reservation, frozen_union)
	results["claim_withheld"] = union_is_withheld(frozen_union)
	results["was_quarantined"] = reservation.quarantined
	results["server_barrier_retained"] = retained_barrier \
		&& !QDELETED(retained_barrier) \
		&& retained_barrier.matches_footprint(frozen_union) \
		&& reservation.server_release_clear_guard == retained_barrier
	results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)
	qdel(injector)
	if(retained_barrier && !QDELETED(retained_barrier))
		retained_barrier.release()
		retained_barrier.recovery_only_delete_target = null
		qdel(retained_barrier)
	reservation.server_release_clear_guard = null
	if(isliving(injected_identity) && SSspatial_grid && injected_identity.spatial_grid_key)
		SSspatial_grid.find_hanging_cell_refs_for_movable(injected_identity, remove_from_cells = TRUE)
	if(injected_identity && !QDELETED(injected_identity))
		injected_identity.forceMove(safe_turf)
		qdel(injected_identity, force = TRUE)
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	var/residue_kind = inject_living ? "living" : "nonliving"
	TEST_ASSERT(safe_turf && injected_identity, "The [residue_kind] release-signal fixture must create one exterior injection identity.")
	TEST_ASSERT(results["all_signals_saw_staged_state"], "Every release listener must observe normalized coordinates while the exact claim remains owned and withheld.")
	TEST_ASSERT(isnum(results["release_result"]) && results["release_result"] == FALSE, "Raw-loc [residue_kind] residue from COMSIG_TURF_RESERVATION_RELEASED must prevent release success.")
	TEST_ASSERT(results["residue_survived_in_claim"], "Release failure must preserve the callback-injected [residue_kind] identity for explicit recovery.")
	TEST_ASSERT(results["claim_retained"] && results["claim_withheld"] && results["was_quarantined"], "A [residue_kind] release callback race must retain and quarantine the complete withheld claim.")
	TEST_ASSERT(results["server_barrier_retained"], "A [residue_kind] release callback race must retain the exact server-created barrier as recovery evidence.")
	TEST_ASSERT(results["no_packet_was_queued"] && results["queue_restored"], "A [residue_kind] release callback race must never expose the claim to queued or reusable pool work.")

/datum/unit_test/apartment_release_signal_living_residue_is_withheld
	parent_type = /datum/unit_test/apartment_release_signal_residue_is_withheld
	inject_living = TRUE

/datum/unit_test/apartment_release_signal_nonliving_residue_is_withheld
	parent_type = /datum/unit_test/apartment_release_signal_residue_is_withheld

/// A later coordinate's guarded qdel creates residue on a coordinate already cleared by the same allocation. The
/// final whole-union postcondition must detect the earlier-coordinate mutation before allocation reports success.
/obj/effect/apartment_allocation_late_mutator
	var/datum/turf_reservation/condo/apartment_allocation_late_mutation_test/owner_reservation
	var/armed = TRUE

/obj/effect/apartment_allocation_late_mutator/Destroy(force)
	if(armed && owner_reservation?.earlier_cleared_turf)
		owner_reservation.mutation_fired = TRUE
		owner_reservation.injected_residue = new /obj/effect/apartment_physical_release_sentinel(owner_reservation.earlier_cleared_turf)
	return ..()

/datum/turf_reservation/condo/apartment_allocation_late_mutation_test
	parent_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test
	var/list/turf/candidate_union
	var/turf/earlier_cleared_turf
	var/turf/later_callback_turf
	var/obj/effect/apartment_allocation_late_mutator/mutation_target
	var/obj/effect/apartment_physical_release_sentinel/injected_residue
	var/mutation_fired = FALSE

/datum/turf_reservation/condo/apartment_allocation_late_mutation_test/publish_secure_reservation_plan(
	list/plan_bundle,
	candidate_width,
	candidate_height,
	candidate_z_size,
)
	. = ..()
	if(. != TRUE)
		return
	var/list/turf/full_union = plan_bundle?["union"]
	candidate_union = full_union?.Copy()
	var/list/layer_plans = plan_bundle?["layers"]
	var/list/first_layer = layer_plans?[1]
	var/list/turf/planned_reserved = first_layer?["reserved_turfs"]
	earlier_cleared_turf = planned_reserved?[1]
	later_callback_turf = planned_reserved?[2]
	if(earlier_cleared_turf && later_callback_turf)
		mutation_target = new(later_callback_turf)
		mutation_target.owner_reservation = src

/datum/unit_test/apartment_allocation_revalidates_earlier_coordinates
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_allocation_revalidates_earlier_coordinates/Run()
	var/datum/turf_reservation/condo/apartment_allocation_late_mutation_test/reservation = new
	var/zlevel = find_secure_allocation_fixture_z(reservation, 2, 1)
	if(!zlevel)
		qdel(reservation)
	TEST_ASSERT(zlevel, "The late allocation mutation fixture requires a complete admissible 2x1 plan for its actual reservation subtype.")
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	results["reserve_result"] = reservation.reserve(2, 1, 1, zlevel)
	var/list/turf/frozen_union = islist(reservation.candidate_union) ? reservation.candidate_union.Copy() : list()
	var/allocation_witness = "z=[zlevel], failure=[reservation.secure_allocation_failure_reason], union=[length(frozen_union)]"
	var/datum/apartment_living_arrival_barrier/retained_barrier = reservation.server_release_clear_guard
	results["fixture_reached_later_callback"] = reservation.earlier_cleared_turf \
		&& reservation.later_callback_turf \
		&& reservation.mutation_fired \
		&& QDELETED(reservation.mutation_target)
	results["earlier_coordinate_contains_residue"] = reservation.injected_residue \
		&& !QDELETED(reservation.injected_residue) \
		&& get_turf(reservation.injected_residue) == reservation.earlier_cleared_turf
	results["claim_retained"] = union_is_claimed_by(reservation, frozen_union)
	results["claim_withheld"] = union_is_withheld(frozen_union)
	results["was_quarantined"] = reservation.quarantined
	results["server_barrier_retained"] = retained_barrier \
		&& !QDELETED(retained_barrier) \
		&& retained_barrier.matches_footprint(frozen_union)
	results["failure_was_diagnostic"] = !!reservation.secure_allocation_failure_reason
	results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)
	if(retained_barrier && !QDELETED(retained_barrier))
		retained_barrier.release()
		retained_barrier.recovery_only_delete_target = null
		qdel(retained_barrier)
	reservation.server_release_clear_guard = null
	if(reservation.mutation_target && !QDELETED(reservation.mutation_target))
		reservation.mutation_target.armed = FALSE
		qdel(reservation.mutation_target, force = TRUE)
	if(reservation.injected_residue && !QDELETED(reservation.injected_residue))
		qdel(reservation.injected_residue, force = TRUE)
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(results["fixture_reached_later_callback"], "The allocation fixture must mutate the first cleared coordinate from a later coordinate's real guarded qdel callback ([allocation_witness]).")
	TEST_ASSERT(results["earlier_coordinate_contains_residue"], "The later callback must leave observable nonliving residue on the already-cleared coordinate until recovery.")
	TEST_ASSERT(isnum(results["reserve_result"]) && results["reserve_result"] == FALSE, "Secure allocation must not return TRUE after an earlier cleared coordinate is mutated by a later callback.")
	TEST_ASSERT(results["claim_retained"] && results["claim_withheld"] && results["was_quarantined"], "Late cross-coordinate mutation must retain and quarantine the full published allocation claim.")
	TEST_ASSERT(results["server_barrier_retained"] && results["failure_was_diagnostic"], "Late cross-coordinate mutation must retain its exact barrier and typed allocation failure evidence.")
	TEST_ASSERT(results["no_packet_was_queued"] && results["queue_restored"], "Failed late-mutation allocation must never enqueue or expose any candidate coordinate.")

/// Invokes an actual callback while reserve_secure() owns its allocation lease. The callback's forced qdel must be
/// denied and make cancellation sticky so the outer allocation cannot later report success.
/datum/turf_reservation/condo/apartment_allocation_disposal_test
	parent_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test
	var/list/turf/candidate_union
	var/list/candidate_initial_states
	var/disposal_callback_invoked = FALSE
	var/disposal_was_blocked = FALSE

/datum/turf_reservation/condo/apartment_allocation_disposal_test/create_allocation_clear_guard(
	list/layer_plans,
	list/turf/frozen_union,
)
	candidate_union = frozen_union?.Copy()
	candidate_initial_states = list()
	for(var/turf/candidate as anything in candidate_union)
		var/list/unused_on_z = SSmapping.unused_turfs["[candidate.z]"]
		var/unused_membership_count = 0
		for(var/turf/unused_turf as anything in unused_on_z)
			if(unused_turf == candidate)
				unused_membership_count++
		candidate_initial_states += list(list(
			"turf" = candidate,
			"type" = candidate.type,
			"baseturfs" = islist(candidate.baseturfs) ? candidate.baseturfs.Copy() : candidate.baseturfs,
			"area" = candidate.loc,
			"turf_flags" = candidate.turf_flags,
			"blocks_air" = candidate.blocks_air,
			"unused_membership_count" = unused_membership_count,
			"used_owner" = SSmapping.used_turfs[candidate],
		))
	var/datum/turf_empty_guard/clear_guard = ..()
	var/datum/callback/disposal_callback = CALLBACK(src, PROC_REF(attempt_disposal_during_allocation))
	disposal_callback.Invoke()
	qdel(disposal_callback)
	return clear_guard

/datum/turf_reservation/condo/apartment_allocation_disposal_test/proc/attempt_disposal_during_allocation()
	disposal_callback_invoked = TRUE
	qdel(src, force = TRUE)
	disposal_was_blocked = !QDELETED(src) && isnull(gc_destroyed)

/datum/unit_test/apartment_allocation_disposal_callback_cancels_success
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_allocation_disposal_callback_cancels_success/Run()
	var/datum/turf_reservation/condo/apartment_allocation_disposal_test/reservation = new
	var/zlevel = find_secure_allocation_fixture_z(reservation, 2, 1)
	if(!zlevel)
		qdel(reservation)
	TEST_ASSERT(zlevel, "The allocation-disposal fixture requires a complete admissible 2x1 plan for its actual reservation subtype.")
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	results["reserve_result"] = reservation.reserve(2, 1, 1, zlevel)
	var/list/turf/frozen_union = islist(reservation.candidate_union) ? reservation.candidate_union.Copy() : list()
	var/allocation_witness = "z=[zlevel], failure=[reservation.secure_allocation_failure_reason], union=[length(frozen_union)]"
	results["callback_attempt_was_blocked"] = reservation.disposal_callback_invoked \
		&& reservation.disposal_was_blocked \
		&& !QDELETED(reservation)
	results["cancellation_was_sticky"] = reservation.secure_allocation_cancelled
	results["no_claim_was_published"] = !length(reservation.reserved_turfs) \
		&& !length(reservation.cordon_turfs) \
		&& !length(reservation.bottom_left_turfs) \
		&& !length(reservation.top_right_turfs)
	results["candidate_state_was_unchanged"] = length(frozen_union) > 0 \
		&& length(reservation.candidate_initial_states) == length(frozen_union)
	for(var/list/initial_state as anything in reservation.candidate_initial_states)
		var/turf/candidate = initial_state["turf"]
		var/list/unused_on_z = SSmapping.unused_turfs["[candidate.z]"]
		var/current_unused_membership_count = 0
		for(var/turf/unused_turf as anything in unused_on_z)
			if(unused_turf == candidate)
				current_unused_membership_count++
		if(candidate.type != initial_state["type"] \
			|| !baseturfs_match(candidate.baseturfs, initial_state["baseturfs"]) \
			|| candidate.loc != initial_state["area"] \
			|| candidate.turf_flags != initial_state["turf_flags"] \
			|| candidate.blocks_air != initial_state["blocks_air"] \
			|| current_unused_membership_count != initial_state["unused_membership_count"] \
			|| SSmapping.used_turfs[candidate] != initial_state["used_owner"])
			results["candidate_state_was_unchanged"] = FALSE
			break
	results["was_quarantined"] = reservation.quarantined
	results["no_server_barrier_was_retained"] = isnull(reservation.server_release_clear_guard)
	results["queue_was_unchanged"] = release_queue_matches_snapshot(queue_snapshot)
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(results["callback_attempt_was_blocked"], "A forced-qdel callback during secure allocation must not destroy its live reservation datum ([allocation_witness]).")
	TEST_ASSERT(results["cancellation_was_sticky"], "The rejected disposal attempt must make allocation cancellation sticky through the outer return boundary.")
	TEST_ASSERT(isnum(results["reserve_result"]) && results["reserve_result"] == FALSE, "The outer secure allocation must return exact FALSE after its reservation was targeted for disposal.")
	TEST_ASSERT(results["no_claim_was_published"] && results["candidate_state_was_unchanged"], "Prepublication disposal cancellation must leave every candidate exactly as found and publish no partial claim.")
	TEST_ASSERT(results["was_quarantined"] && results["no_server_barrier_was_retained"], "A blocked prepublication disposal must quarantine the reservation without retaining a barrier for an unpublished claim.")
	TEST_ASSERT(results["queue_was_unchanged"] && results["queue_restored"], "Allocation-disposal cancellation must not enqueue or disturb candidate pool work.")

/// Removes the exact reservation from the mapping registry during the staged public release notification. Used to
/// prove that turf ownership alone is not enough to authenticate a live claim.
/datum/apartment_release_registry_remover
	var/datum/turf_reservation/expected_reservation
	var/turf/signal_turf
	var/removal_fired = FALSE

/datum/apartment_release_registry_remover/New(datum/turf_reservation/reservation, turf/target)
	. = ..()
	expected_reservation = reservation
	signal_turf = target
	RegisterSignal(signal_turf, COMSIG_TURF_RESERVATION_RELEASED, PROC_REF(on_released))

/datum/apartment_release_registry_remover/Destroy()
	UnregisterSignal(signal_turf, COMSIG_TURF_RESERVATION_RELEASED)
	expected_reservation = null
	signal_turf = null
	return ..()

/datum/apartment_release_registry_remover/proc/on_released(turf/source, datum/turf_reservation/released_reservation)
	SIGNAL_HANDLER
	if(removal_fired || source != signal_turf || released_reservation != expected_reservation)
		return
	removal_fired = TRUE
	SSmapping.turf_reservations -= expected_reservation

/datum/unit_test/apartment_release_registry_removal_is_withheld
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_release_registry_removal_is_withheld/Run()
	var/datum/turf_reservation/condo/apartment_physical_atomicity_test/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test,
	)
	TEST_ASSERT(reservation, "The release-registry fixture must allocate a real secure condo claim.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/datum/apartment_release_registry_remover/remover = new(reservation, frozen_union[1])
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	results["release_result"] = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/retained_barrier = reservation.server_release_clear_guard
	results["registry_removal_fired"] = remover.removal_fired
	results["registry_restored"] = reservation in SSmapping.turf_reservations
	results["claim_retained"] = union_is_claimed_by(reservation, frozen_union)
	results["claim_withheld"] = union_is_withheld(frozen_union)
	results["was_quarantined"] = reservation.quarantined
	results["server_barrier_retained"] = retained_barrier && !QDELETED(retained_barrier) \
		&& retained_barrier.matches_footprint(frozen_union)
	results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)
	qdel(remover)
	SSmapping.turf_reservations |= reservation
	if(retained_barrier && !QDELETED(retained_barrier))
		retained_barrier.release()
		retained_barrier.recovery_only_delete_target = null
		qdel(retained_barrier)
	reservation.server_release_clear_guard = null
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(results["registry_removal_fired"], "The hostile release listener must remove the exact reservation registry entry.")
	TEST_ASSERT(isnum(results["release_result"]) && results["release_result"] == FALSE, "Guarded Release() must not report success after its reservation registry identity is removed.")
	TEST_ASSERT(results["registry_restored"] && results["claim_retained"] && results["claim_withheld"] && results["was_quarantined"], "Registry removal must restore, retain, and quarantine the complete physical claim.")
	TEST_ASSERT(results["server_barrier_retained"], "Registry removal must retain the still-active server barrier as recovery authority.")
	TEST_ASSERT(results["no_packet_was_queued"] && results["queue_restored"], "Registry removal must not publish or enqueue any claimed coordinate.")

/// Mutates every published allocation metadata family from a later real deletion callback. The secure allocator
/// must use its pre-callback snapshot for all remaining work and restore that exact metadata before quarantine.
/obj/effect/apartment_allocation_metadata_mutator
	var/datum/turf_reservation/condo/apartment_allocation_metadata_mutation_test/owner_reservation
	var/mutation_fired = FALSE

/obj/effect/apartment_allocation_metadata_mutator/Destroy(force)
	if(owner_reservation)
		mutation_fired = TRUE
		owner_reservation.mutation_fired = TRUE
		owner_reservation.width++
		owner_reservation.height++
		owner_reservation.z_size++
		owner_reservation.reserved_turfs = owner_reservation.reserved_turfs.Copy()
		if(length(owner_reservation.reserved_turfs) > 1)
			owner_reservation.reserved_turfs.Swap(1, length(owner_reservation.reserved_turfs))
		owner_reservation.cordon_turfs = owner_reservation.cordon_turfs.Copy()
		owner_reservation.pre_cordon_turfs = list()
		owner_reservation.bottom_left_turfs = list()
		owner_reservation.top_right_turfs = list()
		owner_reservation.turf_type = /turf/cordon
		owner_reservation.turf_type_is_baseturf = !owner_reservation.turf_type_is_baseturf
		owner_reservation.fill_inset++
		owner_reservation.pre_cordon_distance++
	return ..()

/datum/turf_reservation/condo/apartment_allocation_metadata_mutation_test
	parent_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test
	var/list/turf/candidate_union
	var/obj/effect/apartment_allocation_metadata_mutator/mutation_target
	var/mutation_fired = FALSE
	var/expected_width
	var/expected_height
	var/expected_z_size
	var/list/expected_reserved_identity
	var/list/expected_reserved_order
	var/list/expected_cordon_identity
	var/list/expected_cordon_order
	var/list/expected_pre_cordon_identity
	var/list/expected_pre_cordon_order
	var/list/expected_bottom_left_identity
	var/list/expected_bottom_left_order
	var/list/expected_top_right_identity
	var/list/expected_top_right_order
	var/expected_turf_type
	var/expected_turf_type_is_baseturf
	var/expected_fill_inset
	var/expected_pre_cordon_distance

/datum/turf_reservation/condo/apartment_allocation_metadata_mutation_test/publish_secure_reservation_plan(
	list/plan_bundle,
	candidate_width,
	candidate_height,
	candidate_z_size,
)
	. = ..()
	if(. != TRUE)
		return
	var/list/turf/full_union = plan_bundle?["union"]
	candidate_union = full_union?.Copy()
	expected_width = width
	expected_height = height
	expected_z_size = z_size
	expected_reserved_identity = reserved_turfs
	expected_reserved_order = reserved_turfs.Copy()
	expected_cordon_identity = cordon_turfs
	expected_cordon_order = cordon_turfs.Copy()
	expected_pre_cordon_identity = pre_cordon_turfs
	expected_pre_cordon_order = pre_cordon_turfs.Copy()
	expected_bottom_left_identity = bottom_left_turfs
	expected_bottom_left_order = bottom_left_turfs.Copy()
	expected_top_right_identity = top_right_turfs
	expected_top_right_order = top_right_turfs.Copy()
	expected_turf_type = turf_type
	expected_turf_type_is_baseturf = turf_type_is_baseturf
	expected_fill_inset = fill_inset
	expected_pre_cordon_distance = pre_cordon_distance
	var/list/layer_plans = plan_bundle?["layers"]
	var/list/first_layer = layer_plans?[1]
	var/list/turf/planned_reserved = first_layer?["reserved_turfs"]
	var/turf/callback_turf = planned_reserved?[2]
	if(callback_turf)
		mutation_target = new(callback_turf)
		mutation_target.owner_reservation = src

/datum/unit_test/apartment_allocation_metadata_mutation_is_withheld
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_allocation_metadata_mutation_is_withheld/Run()
	var/datum/turf_reservation/condo/apartment_allocation_metadata_mutation_test/reservation = new
	var/zlevel = find_secure_allocation_fixture_z(reservation, 2, 1)
	if(!zlevel)
		qdel(reservation)
	TEST_ASSERT(zlevel, "The allocation-metadata fixture requires a complete admissible 2x1 plan for its actual reservation subtype.")
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	results["reserve_result"] = reservation.reserve(2, 1, 1, zlevel)
	var/list/turf/frozen_union = islist(reservation.candidate_union) ? reservation.candidate_union.Copy() : list()
	var/allocation_witness = "z=[zlevel], failure=[reservation.secure_allocation_failure_reason], union=[length(frozen_union)]"
	var/datum/apartment_living_arrival_barrier/retained_barrier = reservation.server_release_clear_guard
	results["mutation_fired"] = reservation.mutation_fired
	results["metadata_restored"] = reservation.width == reservation.expected_width \
		&& reservation.height == reservation.expected_height \
		&& reservation.z_size == reservation.expected_z_size \
		&& reservation.reserved_turfs == reservation.expected_reserved_identity \
		&& ordered_lists_match(reservation.reserved_turfs, reservation.expected_reserved_order) \
		&& reservation.cordon_turfs == reservation.expected_cordon_identity \
		&& ordered_lists_match(reservation.cordon_turfs, reservation.expected_cordon_order) \
		&& reservation.pre_cordon_turfs == reservation.expected_pre_cordon_identity \
		&& ordered_lists_match(reservation.pre_cordon_turfs, reservation.expected_pre_cordon_order) \
		&& reservation.bottom_left_turfs == reservation.expected_bottom_left_identity \
		&& ordered_lists_match(reservation.bottom_left_turfs, reservation.expected_bottom_left_order) \
		&& reservation.top_right_turfs == reservation.expected_top_right_identity \
		&& ordered_lists_match(reservation.top_right_turfs, reservation.expected_top_right_order) \
		&& reservation.turf_type == reservation.expected_turf_type \
		&& reservation.turf_type_is_baseturf == reservation.expected_turf_type_is_baseturf \
		&& reservation.fill_inset == reservation.expected_fill_inset \
		&& reservation.pre_cordon_distance == reservation.expected_pre_cordon_distance
	results["claim_retained"] = union_is_claimed_by(reservation, frozen_union)
	results["claim_withheld"] = union_is_withheld(frozen_union)
	results["was_quarantined"] = reservation.quarantined
	results["server_barrier_retained"] = retained_barrier && !QDELETED(retained_barrier) \
		&& retained_barrier.matches_footprint(frozen_union)
	results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)
	if(retained_barrier && !QDELETED(retained_barrier))
		retained_barrier.release()
		retained_barrier.recovery_only_delete_target = null
		qdel(retained_barrier)
	reservation.server_release_clear_guard = null
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(results["mutation_fired"], "A real later target Destroy() must mutate the live allocation metadata and behavioral configuration ([allocation_witness]).")
	TEST_ASSERT(isnum(results["reserve_result"]) && results["reserve_result"] == FALSE, "Secure allocation must not report success after callback-time metadata/config mutation.")
	TEST_ASSERT(results["metadata_restored"], "Failed secure allocation must restore the exact published scalar values, list identities, list ordering, and behavioral configuration.")
	TEST_ASSERT(results["claim_retained"] && results["claim_withheld"] && results["was_quarantined"], "Metadata mutation must retain and quarantine the complete published claim.")
	TEST_ASSERT(results["server_barrier_retained"], "Metadata mutation must retain exact recovery authority for the frozen allocation footprint.")
	TEST_ASSERT(results["no_packet_was_queued"] && results["queue_restored"], "Metadata mutation must not enqueue or expose any candidate coordinate.")

/datum/unit_test/apartment_ignored_nested_identity_substitution_is_rejected
	parent_type = /datum/unit_test/apartment_physical_atomicity

/datum/unit_test/apartment_ignored_nested_identity_substitution_is_rejected/Run()
	var/datum/turf_reservation/condo/apartment_physical_atomicity_test/reservation = SSmapping.request_turf_block_reservation(
		1,
		1,
		1,
		reservation_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test,
	)
	TEST_ASSERT(reservation, "The nested ignored-identity fixture must allocate a real secure condo claim.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/turf/target = reservation.reserved_turfs[1]
	var/turf/safe_turf = allocate_safe_evacuation_turf()
	var/obj/effect/landmark/root = track_atom(new /obj/effect/landmark(target))
	var/obj/effect/landmark/original_nested = track_atom(new /obj/effect/landmark(root))
	var/obj/effect/landmark/substitute = track_atom(new /obj/effect/landmark(safe_turf))
	var/list/captured_by_turf = capture_reservation_ignored_roots(list(target))
	var/list/captured_graph = captured_by_turf?[target]
	var/fixture_was_ready = target && safe_turf && root && original_nested && substitute
	var/captured_exact_graph = islist(captured_graph) \
		&& captured_graph[root] == target \
		&& captured_graph[original_nested] == root \
		&& reservation_ignored_roots_are_exact(target, captured_graph)

	original_nested.loc = safe_turf
	substitute.loc = root
	var/substitution_rejected = !reservation_ignored_roots_are_exact(target, captured_graph)
	original_nested.loc = root
	substitute.loc = safe_turf
	qdel(substitute, force = TRUE)
	qdel(original_nested, force = TRUE)
	qdel(root, force = TRUE)
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/queue_restored = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, list())

	TEST_ASSERT(fixture_was_ready, "The nested ignored-identity fixture must create exact original and substitute identities.")
	TEST_ASSERT(captured_exact_graph, "Ignored-content capture must freeze every recursive ignored identity and its exact parent, not only direct roots.")
	TEST_ASSERT(substitution_rejected, "A same-type nested ignored identity must not substitute for the captured original graph.")
	TEST_ASSERT(queue_restored, "Nested ignored-identity teardown must preserve the reservation queue baseline.")

/// First factory authority deliberately becomes inactive while returning FALSE from retirement. The second factory
/// result is the fresh barrier which a failed post-publication commit must retain after rolling the claim back.
/datum/turf_empty_guard/apartment_release_atomicity_test/secure/false_retirement
	var/authority_active = TRUE

/datum/turf_empty_guard/apartment_release_atomicity_test/secure/false_retirement/is_secure_transaction_authority(list/turf/expected_footprint)
	return authority_active && ..()

/datum/turf_empty_guard/apartment_release_atomicity_test/secure/false_retirement/retire_after_success(list/turf/expected_footprint)
	authority_active = FALSE
	if(expected_reservation && "retirement_failure_fired" in expected_reservation.vars)
		expected_reservation.vars["retirement_failure_fired"] = TRUE
	return FALSE

/datum/turf_reservation/condo/apartment_release_false_retirement_test
	parent_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test/factory
	var/datum/turf_empty_guard/apartment_release_atomicity_test/secure/false_retirement/failed_retirement_guard
	var/retirement_failure_fired = FALSE

/datum/turf_reservation/condo/apartment_release_false_retirement_test/create_release_clear_guard(list/turf/frozen_union)
	factory_call_count++
	factory_union = frozen_union?.Copy()
	if(factory_call_count == 1)
		failed_retirement_guard = new(src, frozen_union)
		factory_guard = failed_retirement_guard
	else
		factory_guard = new /datum/turf_empty_guard/apartment_release_atomicity_test/secure(src, frozen_union)
	return factory_guard

/// Removes the owner registry entry only when the successfully retired first guard is disposed. The release must
/// detect that post-disposal callback, reclaim the unused publication, and retain fresh recovery authority.
/datum/turf_empty_guard/apartment_release_atomicity_test/secure/disposal_registry_remover
	var/removal_fired = FALSE

/datum/turf_empty_guard/apartment_release_atomicity_test/secure/disposal_registry_remover/Destroy()
	if(expected_reservation)
		removal_fired = TRUE
		if("disposal_mutation_fired" in expected_reservation.vars)
			expected_reservation.vars["disposal_mutation_fired"] = TRUE
		SSmapping.turf_reservations -= expected_reservation
	return ..()

/datum/turf_reservation/condo/apartment_release_disposal_registry_test
	parent_type = /datum/turf_reservation/condo/apartment_physical_atomicity_test/factory
	var/datum/turf_empty_guard/apartment_release_atomicity_test/secure/disposal_registry_remover/disposed_guard
	var/disposal_mutation_fired = FALSE

/datum/turf_reservation/condo/apartment_release_disposal_registry_test/create_release_clear_guard(list/turf/frozen_union)
	factory_call_count++
	factory_union = frozen_union?.Copy()
	if(factory_call_count == 1)
		disposed_guard = new(src, frozen_union)
		factory_guard = disposed_guard
	else
		factory_guard = new /datum/turf_empty_guard/apartment_release_atomicity_test/secure(src, frozen_union)
	return factory_guard

/datum/unit_test/apartment_release_authority_loss_is_withheld
	abstract_type = /datum/unit_test/apartment_release_authority_loss_is_withheld
	parent_type = /datum/unit_test/apartment_physical_atomicity
	var/reservation_type
	var/disposal_case = FALSE

/datum/unit_test/apartment_release_authority_loss_is_withheld/Run()
	var/datum/turf_reservation/condo/apartment_physical_atomicity_test/factory/reservation = SSmapping.request_turf_block_reservation(
		2,
		2,
		1,
		reservation_type = reservation_type,
	)
	TEST_ASSERT(reservation, "The release-authority-loss fixture must allocate a real secure condo claim.")
	if(!reservation)
		return
	var/list/turf/frozen_union = reservation_union(reservation)
	var/list/obj/effect/apartment_physical_release_sentinel/sentinels = seed_release_sentinels(frozen_union)
	var/list/expected_reserved = reservation.reserved_turfs.Copy()
	var/list/expected_cordon = reservation.cordon_turfs.Copy()
	var/list/queue_snapshot = capture_release_queue_snapshot()
	var/list/results = list()

	results["release_result"] = reservation.Release(TRUE)
	var/datum/turf_empty_guard/retained_guard = reservation.server_release_clear_guard
	if(disposal_case)
		results["trigger_fired"] = reservation.vars["disposal_mutation_fired"]
	else
		results["trigger_fired"] = reservation.vars["retirement_failure_fired"]
	results["replacement_created"] = reservation.factory_call_count == 2 \
		&& retained_guard == reservation.factory_guard \
		&& retained_guard != reservation.vars[disposal_case ? "disposed_guard" : "failed_retirement_guard"] \
		&& !QDELETED(retained_guard)
	results["registry_restored"] = reservation in SSmapping.turf_reservations
	results["metadata_restored"] = ordered_lists_match(reservation.reserved_turfs, expected_reserved) \
		&& ordered_lists_match(reservation.cordon_turfs, expected_cordon)
	results["claim_retained"] = union_is_claimed_by(reservation, frozen_union)
	results["claim_withheld"] = union_is_withheld(frozen_union)
	results["was_quarantined"] = reservation.quarantined
	results["no_packet_was_queued"] = release_queue_matches_snapshot(queue_snapshot)
	if(retained_guard && !QDELETED(retained_guard))
		qdel(retained_guard)
	reservation.server_release_clear_guard = null
	results["queue_restored"] = cleanup_test_reservation(reservation, frozen_union, queue_snapshot, sentinels)

	var/failure_kind = disposal_case ? "guard-disposal registry mutation" : "failed authority retirement"
	TEST_ASSERT(results["trigger_fired"], "The [failure_kind] fixture must reach its intended post-publication failure boundary.")
	TEST_ASSERT(isnum(results["release_result"]) && results["release_result"] == FALSE, "Release() must report exact FALSE after [failure_kind].")
	TEST_ASSERT(results["replacement_created"], "Release() must replace lost server authority with a fresh exact-footprint recovery guard.")
	TEST_ASSERT(results["registry_restored"] && results["metadata_restored"], "Post-publication recovery must restore the exact registry and reservation metadata claim.")
	TEST_ASSERT(results["claim_retained"] && results["claim_withheld"] && results["was_quarantined"], "Post-publication authority loss must reclaim and quarantine the complete used claim.")
	TEST_ASSERT(results["no_packet_was_queued"] && results["queue_restored"], "Post-publication authority loss must leave no reusable or queued coordinate behind.")

/datum/unit_test/apartment_release_false_retirement_is_withheld
	parent_type = /datum/unit_test/apartment_release_authority_loss_is_withheld
	reservation_type = /datum/turf_reservation/condo/apartment_release_false_retirement_test

/datum/unit_test/apartment_release_disposal_registry_mutation_is_withheld
	parent_type = /datum/unit_test/apartment_release_authority_loss_is_withheld
	reservation_type = /datum/turf_reservation/condo/apartment_release_disposal_registry_test
	disposal_case = TRUE
