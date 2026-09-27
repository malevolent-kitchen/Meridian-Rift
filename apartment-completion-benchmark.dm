/// Included only by the task-owned benchmark DME, never by normal game or test builds.
/// The main unit-test include undefines assertions after its own files; this DME includes the benchmark afterward.
#define TEST_ASSERT(assertion, reason) if (!(assertion)) { return Fail("Assertion failed: [reason || "No reason"]", __FILE__, __LINE__) }
#define TEST_ASSERT_EQUAL(a, b, message) do { \
	var/lhs = ##a; \
	var/rhs = ##b; \
	if (lhs != rhs) { \
		return Fail("Expected [isnull(lhs) ? "null" : lhs] to be equal to [isnull(rhs) ? "null" : rhs].[message ? " [message]" : ""]", __FILE__, __LINE__); \
	} \
} while (FALSE)

/datum/apartment_benchmark_meter
	var/list/writes = list()
	var/commit_count = 0
	var/commit_microseconds = 0
	var/list/commit_world_times = list()

/datum/apartment_benchmark_meter/proc/reset()
	writes = list()
	commit_count = 0
	commit_microseconds = 0
	commit_world_times = list()

/datum/apartment_benchmark_meter/proc/record_write(kind, contents, path, error)
	writes += list(list("kind" = kind, "path" = path, "bytes" = length(contents), "success" = !error))

/datum/apartment_benchmark_meter/proc/sample()
	var/bytes = 0
	var/failures = 0
	for(var/list/write as anything in writes)
		if(write["success"])
			bytes += write["bytes"]
		else
			failures++
	return list(
		"write_calls" = length(writes),
		"successful_write_bytes" = bytes,
		"failed_write_calls" = failures,
		"writes" = writes.Copy(),
		"commit_calls" = commit_count,
		"commit_elapsed_us" = commit_microseconds,
		"commit_world_times" = commit_world_times.Copy(),
	)

/datum/apartment_content_store/unit_test/apartment_unload/benchmark
	var/datum/apartment_benchmark_meter/meter

/datum/apartment_content_store/unit_test/apartment_unload/benchmark/write_file(contents, path)
	. = ..()
	meter.record_write("content", contents, path, .)

/datum/apartment_content_store/unit_test/apartment_unload/benchmark/commit_prepared(ckey_value, slot_index, datum/json_database/apartment_authority/authority_database, list/trusted_authority, datum/apartment_prepared_envelope/prepared)
	rustg_time_reset("apartment-benchmark-commit")
	. = ..()
	meter.commit_microseconds += rustg_time_microseconds("apartment-benchmark-commit")
	meter.commit_count++
	meter.commit_world_times += world.time

/datum/json_database/apartment_authority/benchmark
	var/datum/apartment_benchmark_meter/meter

/datum/json_database/apartment_authority/benchmark/New(filepath, max_input_bytes = APARTMENT_AUTHORITY_MAX_INPUT_BYTES, datum/apartment_benchmark_meter/meter)
	src.meter = meter
	return ..(filepath, max_input_bytes)

/datum/json_database/apartment_authority/benchmark/write_file(contents, path)
	. = ..()
	meter.record_write("authority", contents, path, .)

/datum/unit_test/apartment_native_benchmark
	parent_type = /datum/unit_test/apartment_lifecycle
	var/datum/apartment_benchmark_meter/meter
	var/original_next_idle_sweep

/datum/unit_test/apartment_native_benchmark/Destroy()
	. = ..()
	if(!isnull(original_next_idle_sweep))
		SSapartments.next_idle_sweep = original_next_idle_sweep
	QDEL_NULL(meter)

/datum/unit_test/apartment_native_benchmark/Run()
	var/bootstrap_deadline = world.time + 8 MINUTES
	UNTIL(Master?.init_stage_completed >= INITSTAGE_MAX || world.time >= bootstrap_deadline)
	TEST_ASSERT(Master?.init_stage_completed >= INITSTAGE_MAX, "Benchmark requires completed native subsystem initialization before measuring apartment work.")
	meter = new
	original_next_idle_sweep = SSapartments.next_idle_sweep
	SSapartments.next_idle_sweep = INFINITY
	original_content_store = SSapartments.content_store
	var/datum/apartment_content_store/unit_test/apartment_unload/benchmark/store = new("data/unit_tests/apartment_native_benchmark")
	store.meter = meter
	unload_test_store = store
	SSapartments.content_store = store
	var/owner = "nativebenchmark"
	var/owner_slot = 1
	var/key = SSapartments.owner_key(owner, owner_slot)
	var/authority_path = store.authority_path(owner, owner_slot)
	var/content_path = store.content_path(owner, owner_slot)
	TEST_ASSERT(!fexists(authority_path) && !fexists(content_path), "Benchmark requires fresh task-owned files.")
	tracked_unload_paths |= authority_path
	tracked_unload_paths |= content_path
	var/datum/json_database/apartment_authority/benchmark/database = new(authority_path, APARTMENT_AUTHORITY_MAX_INPUT_BYTES, meter)
	tracked_unload_databases |= database
	install_tracked_registry_entry(tracked_authority_registry_entries, SSapartments.authority_registries, key, database)
	var/template_key = "Condo - Apartment"
	var/datum/map_template/condo/template = SScondos.condo_templates[template_key]
	TEST_ASSERT(template && template.purchasable, "Benchmark must use the existing purchasable real apartment map.")
	TEST_ASSERT(SSapartments.create_apartment_entitlement(owner, owner_slot, "Native benchmark", template_key), "Benchmark must establish real private entitlement.")
	rustg_time_reset("apartment-benchmark-load")
	var/turf/landing = SSapartments.prepare_apartment_reservation(owner, owner_slot)
	var/initial_load_us = rustg_time_microseconds("apartment-benchmark-load")
	var/datum/turf_reservation/condo/container = SSapartments.active_owned_apartments[key]
	if(container)
		tracked_reservations |= container
	TEST_ASSERT(landing && container, "Real template must load through the production legacy loader.")
	for(var/index in 1 to 16)
		new /obj/item/wrench(landing)
	var/datum/apartment_save_state/state = SSapartments.get_apartment_save_state(container)
	TEST_ASSERT(state, "Real load must establish its production save state.")
	SSapartments.attach_apartment_container_trackers(container, state)
	TEST_ASSERT(SSapartments.flush_apartment_checkpoint(key, "benchmark setup", FALSE, TRUE), "Fixture contents must reach a verified disk baseline.")
	var/mob/apartment_policy_transient_test/mover = track_atom(new /mob/apartment_policy_transient_test(run_loc_floor_bottom_left))
	var/list/samples = list()
	var/list/warmup
	for(var/repetition in 0 to 5)
		state = SSapartments.get_apartment_save_state(container)
		TEST_ASSERT(state && !state.timer_id, "Each repetition must begin with a clean current generation.")
		meter.reset()
		var/revision_before_moves = state.revision
		for(var/movement in 1 to 100)
			mover.forceMove(movement % 2 ? landing : run_loc_floor_bottom_left)
		TEST_ASSERT_EQUAL(state.revision, revision_before_moves, "Mob-only moves must not dirty the real loaded apartment.")
		TEST_ASSERT(SSapartments.flush_apartment_checkpoint(key, "benchmark unchanged control", FALSE, TRUE), "Unchanged real content must pass a verified checkpoint.")
		TEST_ASSERT_EQUAL(length(meter.writes), 0, "Mob-only moves and an unchanged verified checkpoint must write nothing.")
		var/obj/item/wrench/changed_item = locate(/obj/item/wrench) in landing
		TEST_ASSERT(changed_item, "The real saved workload must retain a wrench on its landing tile.")
		meter.reset()
		rustg_time_reset("apartment-benchmark-burst")
		var/burst_start = world.time
		for(var/edit in 1 to 25)
			changed_item.setDir(changed_item.dir == EAST ? WEST : EAST)
		var/expected_direction = changed_item.dir
		var/target_revision = state.revision
		TEST_ASSERT(target_revision > revision_before_moves && state.timer_id, "Persisted item edits must schedule the real autosave timer.")
		rustg_time_reset("apartment-benchmark-capture")
		var/datum/apartment_snapshot/snapshot = state.capture_snapshot(SSapartments)
		var/capture_us = rustg_time_microseconds("apartment-benchmark-capture")
		TEST_ASSERT(snapshot, "Capture timing must measure a successful real canonical snapshot.")
		var/root_count = length(snapshot.objects)
		var/object_count = length(snapshot.live_atoms)
		var/payload_bytes = snapshot.prepared_envelope.byte_count
		qdel(snapshot)
		while(state.saved_revision < target_revision && world.time < burst_start + 20 SECONDS)
			sleep(1)
		var/autosave_elapsed_us = rustg_time_microseconds("apartment-benchmark-burst")
		TEST_ASSERT(state.saved_revision >= target_revision && !state.timer_id, "The real quiet-period callback must checkpoint within the bounded wait.")
		var/list/sample = meter.sample()
		TEST_ASSERT_EQUAL(sample["commit_calls"], 1, "Twenty-five burst edits must coalesce into one real content commit.")
		TEST_ASSERT_EQUAL(sample["failed_write_calls"], 0, "A benchmark sample cannot contain refused filesystem writes.")
		TEST_ASSERT_EQUAL(sample["write_calls"], 5, "A warmed generation must write staging, content backup/main, and authority backup/main.")
		sample["repetition"] = repetition
		sample["capture_elapsed_us"] = capture_us
		sample["autosave_elapsed_us"] = autosave_elapsed_us
		sample["root_count"] = root_count
		sample["object_count"] = object_count
		sample["payload_bytes"] = payload_bytes
		sample["mob_moves"] = 100
		sample["unchanged_control_write_calls"] = 0
		meter.reset()
		rustg_time_reset("apartment-benchmark-unload")
		var/unloaded = SSapartments.save_and_unload_loaded_apartment(owner, owner_slot, "native benchmark", container, state.load_generation)
		sample["unload_elapsed_us"] = rustg_time_microseconds("apartment-benchmark-unload")
		TEST_ASSERT(unloaded && !SSapartments.active_owned_apartments[key], "The real unload must complete before its latency is reported.")
		sample["unload_io"] = meter.sample()
		meter.reset()
		rustg_time_reset("apartment-benchmark-load")
		landing = SSapartments.prepare_apartment_reservation(owner, owner_slot)
		sample["reload_elapsed_us"] = rustg_time_microseconds("apartment-benchmark-load")
		container = SSapartments.active_owned_apartments[key]
		if(container)
			tracked_reservations |= container
		TEST_ASSERT(landing && container, "Every measured reload must publish a real active legacy apartment.")
		changed_item = locate(/obj/item/wrench) in landing
		TEST_ASSERT(changed_item && changed_item.dir == expected_direction, "Reload must restore the persisted edit before the sample is accepted.")
		sample["reload_io"] = meter.sample()
		if(repetition)
			samples += list(sample)
		else
			warmup = sample
		log_world("APARTMENT_BENCHMARK_SAMPLE [json_encode(sample)]")
	var/area/misc/condo/owned_area = get_area(landing)
	TEST_ASSERT(owned_area?.owner_ckey == owner && owned_area.owner_slot_index == owner_slot, "The sustained sample must use the real owned apartment area.")
	var/mob/living/carbon/human/consistent/owner_body = make_minded_human(owner, owner_slot, landing)
	var/mob/living/carbon/human/consistent/guest_body = make_minded_human("NativeBenchmarkGuest", owner_slot, landing)
	var/list/sustained_items = list()
	for(var/obj/item/wrench/wrench in landing)
		sustained_items += wrench
	state = SSapartments.get_apartment_save_state(container)
	TEST_ASSERT(state && length(sustained_items) >= 14 && !state.timer_id, "Sustained editing must begin loaded with at least fourteen distinct landing wrenches.")
	meter.reset()
	var/sustained_start = world.time
	var/sustained_start_saved_revision = state.saved_revision
	var/first_sustained_saved_at
	var/list/sustained_edit_times = list()
	for(var/sustained_edit in 1 to 14)
		var/obj/item/wrench/edited_item = sustained_items[sustained_edit]
		edited_item.setDir(edited_item.dir == EAST ? WEST : EAST)
		sustained_edit_times += world.time
		if(sustained_edit < 14)
			var/next_sustained_edit_at = world.time + 5 SECONDS
			while(world.time < next_sustained_edit_at)
				sleep(1 SECONDS)
				if(isnull(first_sustained_saved_at) && state.saved_revision > sustained_start_saved_revision)
					first_sustained_saved_at = world.time
		if(isnull(first_sustained_saved_at) && state.saved_revision > sustained_start_saved_revision)
			first_sustained_saved_at = world.time
	var/sustained_last_revision = state.revision
	var/sustained_last_edit_at = sustained_edit_times[length(sustained_edit_times)]
	while((state.saved_revision < sustained_last_revision || state.timer_id) && world.time < sustained_last_edit_at + 20 SECONDS)
		sleep(1)
		if(isnull(first_sustained_saved_at) && state.saved_revision > sustained_start_saved_revision)
			first_sustained_saved_at = world.time
	var/list/sustained_io = meter.sample()
	var/list/sustained_commit_times = sustained_io["commit_world_times"]
	var/first_sustained_commit_at = length(sustained_commit_times) ? sustained_commit_times[1] : null
	var/list/sustained_state = list(
		"start" = sustained_start,
		"edit_times" = sustained_edit_times,
		"first_saved_at" = first_sustained_saved_at,
		"observed_at" = world.time,
		"target_revision" = sustained_last_revision,
		"current_revision" = state.revision,
		"saved_revision" = state.saved_revision,
		"first_dirty_at" = state.first_dirty_at,
		"last_dirty_at" = state.last_dirty_at,
		"timer_due_at" = state.timer_due_at,
		"timer_revision" = state.timer_revision,
		"timer_timeleft" = state.timer_id ? timeleft(state.timer_id) : null,
		"retry_at" = state.retry_at,
		"save_in_progress" = state.save_in_progress,
		"checkpoint_failure_reason" = state.checkpoint_failure_reason,
		"authority_matches" = state.checkpoint_authority_matches(SSapartments),
		"io" = sustained_io,
	)
	log_world("APARTMENT_BENCHMARK_SUSTAINED_STATE [json_encode(sustained_state)]")
	TEST_ASSERT(SSapartments.active_owned_apartments[key] == container && SSapartments.get_apartment_save_state(container) == state && owner_body.loc == landing && guest_body.loc == landing, "The exact apartment, save state, and occupants must remain loaded through the sustained deadline check.")
	TEST_ASSERT(!isnull(first_sustained_commit_at) && first_sustained_commit_at <= sustained_start + 65 SECONDS && !isnull(first_sustained_saved_at) && first_sustained_saved_at <= sustained_start + 66 SECONDS, "A continuously edited apartment must accept its checkpoint within the sixty-second maximum-delay window plus five seconds of server scheduling latency and one second of observation latency.")
	TEST_ASSERT(state.saved_revision >= sustained_last_revision && !state.timer_id, "The final sustained edit must also reach a quiet-period checkpoint before any new edit.")
	var/additional_edit_count = 0
	var/final_quiet_edit_at
	if(sustained_io["commit_calls"] < 2)
		var/obj/item/wrench/final_quiet_item = sustained_items[1]
		final_quiet_item.setDir(final_quiet_item.dir == EAST ? WEST : EAST)
		additional_edit_count = 1
		final_quiet_edit_at = world.time
		var/final_quiet_revision = state.revision
		TEST_ASSERT(final_quiet_revision > state.saved_revision && state.timer_id, "A separate final quiet sample must start from a persisted edit made after the deadline checkpoint.")
		while((state.saved_revision < final_quiet_revision || state.timer_id) && world.time < final_quiet_edit_at + 20 SECONDS)
			sleep(1)
		TEST_ASSERT(state.saved_revision >= final_quiet_revision && !state.timer_id, "The separate final edit must reach its quiet-period checkpoint.")
		sustained_io = meter.sample()
	TEST_ASSERT(sustained_io["commit_calls"] >= 2 && sustained_io["failed_write_calls"] == 0, "Sustained editing must produce verified deadline and final-quiet commits without failed writes.")
	var/list/sustained_report = list(
		"edit_count" = 14 + additional_edit_count,
		"edit_spacing_deciseconds" = 5 SECONDS,
		"additional_edit_count" = additional_edit_count,
		"final_quiet_edit_at" = final_quiet_edit_at,
		"first_commit_elapsed_deciseconds" = first_sustained_commit_at - sustained_start,
		"total_elapsed_deciseconds" = world.time - sustained_start,
		"io" = sustained_io,
	)
	owned_area = get_area(landing)
	TEST_ASSERT(owned_area?.owner_ckey == owner && owned_area.owner_slot_index == owner_slot, "The owner-exit sample must use the real owned apartment area.")
	var/obj/item/wrench/owner_exit_item = sustained_items[1]
	owner_exit_item.setDir(owner_exit_item.dir == EAST ? WEST : EAST)
	var/owner_exit_revision = state.revision
	TEST_ASSERT(state.timer_id && owner_exit_revision > sustained_last_revision, "Owner-exit timing must begin with a real dirty generation.")
	meter.reset()
	rustg_time_reset("apartment-benchmark-owner-exit")
	owner_body.forceMove(run_loc_floor_bottom_left)
	var/owner_exit_us = rustg_time_microseconds("apartment-benchmark-owner-exit")
	var/list/owner_exit_io = meter.sample()
	TEST_ASSERT(state.saved_revision >= owner_exit_revision && !state.timer_id, "Owner departure must synchronously checkpoint the dirty apartment.")
	TEST_ASSERT(SSapartments.active_owned_apartments[key] == container, "The guest must keep the apartment loaded during owner-departure timing.")
	TEST_ASSERT(owner_exit_io["commit_calls"] == 1 && owner_exit_io["failed_write_calls"] == 0, "Dirty owner departure must perform one verified commit without failed writes.")
	meter.reset()
	rustg_time_reset("apartment-benchmark-guest-exit")
	guest_body.forceMove(run_loc_floor_bottom_left)
	var/guest_exit_unload_us = rustg_time_microseconds("apartment-benchmark-guest-exit")
	TEST_ASSERT(!SSapartments.active_owned_apartments[key], "The last guest departure must use the real legacy save-and-unload path.")
	var/list/owner_exit_report = list(
		"checkpoint_elapsed_us" = owner_exit_us,
		"checkpoint_io" = owner_exit_io,
		"last_guest_unload_elapsed_us" = guest_exit_unload_us,
		"last_guest_unload_io" = meter.sample(),
	)
	var/list/report = list(
		"schema" = 1,
		"template" = template_key,
		"template_width" = template.width,
		"template_height" = template.height,
		"initial_load_elapsed_us" = initial_load_us,
		"warmup" = warmup,
		"samples" = samples,
		"sustained" = sustained_report,
		"owner_exit" = owner_exit_report,
		"semantics" = "Application filesystem write calls and bytes; elapsed microseconds include yields and I/O. Capture is a separate pre-autosave canonical traversal; commit measures commit_prepared. Autosave elapsed includes the ten-second quiet wait. Sustained editing spaces fourteen changes five seconds apart and first proves their final revision settled; if the deadline commit also included the last edit, one additional edit proves a separate quiet-period commit. Owner exit measures the actual area callback with a guest keeping the room loaded. All five samples reuse warmed native process, map and OS caches.",
		"unmeasured" = list("per-phase CPU", "isolated per-apartment memory", "physical device writes", "fsync durability", "district performance", "failure retry latency"),
	)
	var/encoded = json_encode(report, JSON_PRETTY_PRINT)
	var/report_path = "data/apartment_native_benchmark.json"
	var/error = rustg_file_write(encoded, report_path)
	TEST_ASSERT(!error && file2text(report_path) == encoded, "Raw benchmark evidence must be retained with verified readback.")
	log_world("APARTMENT_BENCHMARK_COMPLETE samples=[length(samples)] report=[report_path]")

#undef TEST_ASSERT
#undef TEST_ASSERT_EQUAL
