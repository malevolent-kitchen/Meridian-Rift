/// The input's abstract focus declarations propagate to descendants; record the actual runnable inventory.
/datum/unit_test/apartment_completion_selection
	priority = -1000

/datum/unit_test/apartment_completion_selection/Run()
	var/list/selected = list()
	for(var/datum/unit_test/test_path as anything in GLOB.focused_tests)
		if(initial(test_path.abstract_type) == test_path || ispath(test_path, /datum/unit_test/focus_only))
			continue
		selected["[test_path]"] = initial(test_path.times_to_run)
	var/encoded = json_encode(selected, JSON_PRETTY_PRINT)
	var/path = "data/apartment_completion_selection.json"
	var/error = rustg_file_write(encoded, path)
	TEST_ASSERT(!error && file2text(path) == encoded, "The focused run must record its complete runnable selection before assertions start.")
	log_world("APARTMENT_SELECTION runnable_types=[length(selected)]")

/datum/unit_test/apartment_turf_context_listener_lifecycle
	var/context_calls = 0

/datum/unit_test/apartment_turf_context_listener_lifecycle/proc/observe_context()
	SIGNAL_HANDLER
	context_calls++

/datum/unit_test/apartment_turf_context_listener_lifecycle/Run()
	var/turf/fixture = run_loc_floor_bottom_left
	var/original_type = fixture.type
	var/original_baseturfs = islist(fixture.baseturfs) ? fixture.baseturfs.Copy() : fixture.baseturfs
	RegisterSignal(fixture, COMSIG_ATOM_REQUESTING_CONTEXT_FROM_ITEM, PROC_REF(observe_context))
	var/registrations_correct = TRUE
	for(var/iteration in 1 to 3)
		for(var/turf_type in list(/turf/closed/wall, /turf/closed/indestructible/hoteldoor, /turf/closed/indestructible/hoteldoor/fakedoor))
			fixture = fixture.ChangeTurf(turf_type)
			registrations_correct &&= !!fixture._signal_procs?[fixture]?[COMSIG_ATOM_REQUESTING_CONTEXT_FROM_ITEM]
			fixture = fixture.ChangeTurf(/turf/open/floor/plating)
			registrations_correct &&= !fixture._signal_procs?[fixture]?[COMSIG_ATOM_REQUESTING_CONTEXT_FROM_ITEM]
			SEND_SIGNAL(fixture, COMSIG_ATOM_REQUESTING_CONTEXT_FROM_ITEM, list(), null, null)
	UnregisterSignal(fixture, COMSIG_ATOM_REQUESTING_CONTEXT_FROM_ITEM)
	fixture.ChangeTurf(original_type, original_baseturfs)
	TEST_ASSERT(registrations_correct, "Each old turf must retire its own context listener before the new turf initializes.")
	TEST_ASSERT_EQUAL(context_calls, 9, "An unrelated coordinate listener must survive every replacement.")

/// Direct ability calls bypass item signals, so the actual door mutation owners must enforce shell protection.
/datum/unit_test/apartment_shell_direct_emag

/datum/unit_test/apartment_shell_direct_emag/Run()
	for(var/door_type in list(/obj/machinery/door/airlock/instant, /obj/machinery/door/window, /obj/machinery/door/firedoor))
		var/obj/machinery/door/protected_door = allocate(door_type, run_loc_floor_bottom_left)
		var/obj/machinery/door/control = allocate(door_type, run_loc_floor_top_right)
		var/datum/component/apartment_shell_protection/protection = protected_door.AddComponent(/datum/component/apartment_shell_protection, run_loc_floor_bottom_left, 1)
		var/control_emagged = control.emag_act(null, null)
		var/protected_emagged = protected_door.emag_act(null, null)
		var/protected_flags = protected_door.obj_flags
		var/protected_operating = protected_door.operating
		// Always retire provenance before an assertion can return: ordinary test cleanup must be able to delete it.
		qdel(protection)
		TEST_ASSERT(control_emagged, "The unprotected [door_type] must exercise its real direct-emag path.")
		TEST_ASSERT(!protected_emagged, "A direct ability must not emag a template-protected [door_type].")
		TEST_ASSERT(!(protected_flags & EMAGGED) && !protected_operating, "Rejected emag must not mutate or schedule opening of [door_type].")

/// An immutable walkable template coordinate may hold content even though its turf may not be replaced.
/datum/unit_test/apartment_content_on_immutable_floor

/datum/unit_test/apartment_content_on_immutable_floor/Run()
	var/turf/fixture = run_loc_floor_bottom_left
	var/original_type = fixture.type
	var/original_baseturfs = islist(fixture.baseturfs) ? fixture.baseturfs.Copy() : fixture.baseturfs
	fixture = fixture.ChangeTurf(/turf/open/indestructible/hoteltile)
	var/datum/district_slot/slot = new
	var/datum/map_template/condo/template = new
	template.width = 1
	template.height = 1
	slot.bottom_left = fixture
	slot.loaded_template = template
	slot.footprint_turfs = list(fixture)
	var/captured = SSapartments.capture_apartment_layout(slot)
	var/obj/structure/chair/original = new(fixture)
	var/datum/apartment_snapshot/snapshot = SSapartments.capture_apartment_snapshot("immutablefloor", 1, slot)
	var/list/record = snapshot?.as_record()
	if(record)
		record["owner_ckey"] = "immutablefloor"
		record["owner_slot_index"] = 1
	var/restored = record && SSapartments.restore_apartment_content(slot, record)
	var/obj/structure/chair/restored_chair = locate(/obj/structure/chair) in fixture
	var/has_new_chair = restored_chair && restored_chair != original
	var/unchanged_floor = fixture.type == /turf/open/indestructible/hoteltile
	// Restore and cleanup are exercised before assertions so a failing regression cannot poison later cases.
	SSapartments.detach_apartment_layout(slot)
	qdel(snapshot)
	qdel(original)
	qdel(restored_chair)
	qdel(slot)
	qdel(template)
	fixture.ChangeTurf(original_type, original_baseturfs)
	TEST_ASSERT(captured && record, "A real mapped immutable floor and ordinary chair must have a valid snapshot.")
	TEST_ASSERT(restored && has_new_chair, "Admitted content saved on immutable hotel flooring must restore.")
	TEST_ASSERT(unchanged_floor, "Restoring content must not replace its immutable floor.")
	test_clear_mounted_contents()
	test_clear_rejects_residue()
	test_reuses_machine_components()
	test_rejects_missing_machine_component()
	test_emptied_prefilled_storage()
	test_child_initialization_notifications()

/// Deleting a support before its mounted noticeboard used to manufacture wood outside the clear snapshot.
/datum/unit_test/apartment_content_on_immutable_floor/proc/test_clear_mounted_contents()
	var/turf/fixture = run_loc_floor_bottom_left
	var/datum/district_slot/slot = allocate(/datum/district_slot)
	var/datum/map_template/condo/template = allocate(/datum/map_template/condo)
	template.width = 1
	template.height = 1
	slot.bottom_left = fixture
	slot.loaded_template = template
	slot.footprint_turfs = list(fixture)
	for(var/iteration in 1 to 2)
		var/obj/structure/table/wood/poker/support = allocate(/obj/structure/table/wood/poker, fixture)
		var/obj/structure/noticeboard/board = allocate(/obj/structure/noticeboard, fixture)
		TEST_ASSERT(board.find_and_mount_on_atom(), "The real noticeboard must attach to the table before bulk clear.")
		var/cleared = SSapartments.clear_template_placed_objects(slot)
		var/obj/item/stack/sheet/mineral/wood/debris = locate(/obj/item/stack/sheet/mineral/wood) in fixture
		var/spawned_debris = !!debris
		qdel(debris)
		TEST_ASSERT(cleared && QDELETED(support) && QDELETED(board), "Bulk clear must delete its exact table and mounted board on every reload.")
		TEST_ASSERT(!spawned_debris, "Deleting template supports must not manufacture persistent wood between reloads.")
	var/obj/structure/table/wood/poker/preserved_support = allocate(/obj/structure/table/wood/poker, fixture)
	var/obj/structure/noticeboard/preserved_board = allocate(/obj/structure/noticeboard, fixture)
	TEST_ASSERT(preserved_board.find_and_mount_on_atom(), "The preserved fixture must retain a real mounting dependency.")
	var/datum/component/apartment_shell_protection/protection = preserved_board.AddComponent(/datum/component/apartment_shell_protection, fixture, 1)
	var/rejected = !SSapartments.clear_template_placed_objects(slot)
	var/datum/component/atom_mounted/retained_mount = preserved_board.GetComponent(/datum/component/atom_mounted)
	var/retained_dependency = !QDELETED(preserved_support) && !QDELETED(preserved_board) && retained_mount?.hanging_support_atom == preserved_support
	qdel(protection)
	qdel(preserved_board)
	qdel(preserved_support)
	TEST_ASSERT(rejected && retained_dependency, "Clear must reject before destroying the support of a preserved mounted object.")

/obj/structure/chair/apartment_restore_clear_residue_test
	var/spawn_on_destroy = FALSE

/obj/structure/chair/apartment_restore_clear_residue_test/Destroy()
	if(spawn_on_destroy && loc)
		new /obj/item/wrench(loc)
	return ..()

/// Unexpected deletion side effects must fail the clear instead of becoming the next saved generation.
/datum/unit_test/apartment_content_on_immutable_floor/proc/test_clear_rejects_residue()
	var/turf/fixture = run_loc_floor_bottom_left
	var/original_type = fixture.type
	var/original_baseturfs = islist(fixture.baseturfs) ? fixture.baseturfs.Copy() : fixture.baseturfs
	fixture = fixture.ChangeTurf(/turf/open/indestructible/hoteltile)
	var/datum/district_slot/slot = allocate(/datum/district_slot)
	var/datum/map_template/condo/template = allocate(/datum/map_template/condo)
	template.width = 1
	template.height = 1
	slot.bottom_left = fixture
	slot.loaded_template = template
	slot.footprint_turfs = list(fixture)
	var/captured = SSapartments.capture_apartment_layout(slot)
	var/obj/structure/chair/apartment_restore_clear_residue_test/source = allocate(/obj/structure/chair/apartment_restore_clear_residue_test, fixture)
	source.spawn_on_destroy = TRUE
	var/list/record = list("owner_ckey" = "restoreresidue", "owner_slot_index" = 1, "objects" = list(), "turfs" = list())
	var/restored = SSapartments.restore_apartment_content(slot, record)
	var/obj/item/wrench/residue = locate(/obj/item/wrench) in fixture
	var/left_evidence = !!residue
	qdel(residue)
	SSapartments.detach_apartment_layout(slot)
	fixture.ChangeTurf(original_type, original_baseturfs)
	TEST_ASSERT(captured && !restored && left_evidence, "Unexpected residue must reject the whole restore without sweeping an unclaimed new object into deletion or persistence.")

/// A microwave circuit is an owned component: deleting it invokes Exited() and deconstructs the machine.
/datum/unit_test/apartment_content_on_immutable_floor/proc/test_reuses_machine_components()
	var/obj/machinery/microwave/machine = allocate(/obj/machinery/microwave, run_loc_floor_bottom_left)
	var/obj/item/circuitboard/original_board = machine.circuit
	var/list/original_parts = machine.component_parts
	var/original_part_count = length(original_parts)
	var/list/entries = list(list("type" = "[original_board.type]", "dir" = SOUTH, "vars" = list("name" = "Restored microwave board")))
	for(var/iteration in 1 to 2)
		var/list/created_objects = list()
		TEST_ASSERT(SSapartments.restore_canonical_container_contents(machine, entries, created_objects), "A canonical circuit must reconcile with its exact constructor-owned type.")
		TEST_ASSERT(!QDELETED(machine) && machine.circuit == original_board && original_board.loc == machine, "Restoration must preserve the live machine and its circuit identity.")
		TEST_ASSERT(machine.component_parts == original_parts && length(original_parts) == original_part_count && (original_board in original_parts), "Restoration must retain the complete machinery-owned part graph.")
		TEST_ASSERT_EQUAL(original_board.name, "Restored microwave board", "Reusing an owned child must still apply its canonical fields.")
		TEST_ASSERT_EQUAL(length(machine.contents), 1, "The circuit must not duplicate or become loose stock parts on repeated restore.")
		TEST_ASSERT(!length(created_objects), "Reused constructor children must remain owned by their parent, not become independent rollback targets.")

/datum/unit_test/apartment_content_on_immutable_floor/proc/test_rejects_missing_machine_component()
	var/obj/machinery/microwave/machine = allocate(/obj/machinery/microwave, run_loc_floor_bottom_left)
	var/obj/item/circuitboard/original_board = machine.circuit
	var/list/original_parts = machine.component_parts
	TEST_ASSERT(!SSapartments.restore_canonical_container_contents(machine, list(), list()), "An absent owned circuit must fail closed, not deconstruct its still-live owner.")
	TEST_ASSERT(!QDELETED(machine) && machine.circuit == original_board && original_board.loc == machine && machine.component_parts == original_parts, "Reject an unsupported component mismatch before mutating ownership.")

/// Ordinary constructor stock is removable cargo, unlike a machine's circuit.
/datum/unit_test/apartment_content_on_immutable_floor/proc/test_emptied_prefilled_storage()
	var/obj/item/storage/box/medipens/box = allocate(/obj/item/storage/box/medipens, run_loc_floor_bottom_left)
	TEST_ASSERT(length(box.contents), "The real box constructor must supply stock for this regression.")
	TEST_ASSERT(SSapartments.restore_canonical_container_contents(box, list(), list()), "A legitimately emptied prefilled container must restore without restoring constructor stock.")
	TEST_ASSERT(!QDELETED(box) && !length(box.contents), "Empty canonical contents must leave the live prefilled box empty.")
	var/obj/structure/chair/apartment_restore_clear_residue_test/source = allocate(/obj/structure/chair/apartment_restore_clear_residue_test, box)
	source.spawn_on_destroy = TRUE
	var/list/entries = list(list("type" = "/obj/item/screwdriver", "dir" = SOUTH))
	TEST_ASSERT(!SSapartments.restore_canonical_container_contents(box, entries, list()), "Unmatched-child deletion residue must reject before canonical children are created.")
	TEST_ASSERT((locate(/obj/item/wrench) in box) && !(locate(/obj/item/screwdriver) in box), "Retain unexpected child evidence without proceeding to canonical child construction.")

/obj/item/storage/box/apartment_restore_entered_test
	var/entered_count = 0

/obj/item/storage/box/apartment_restore_entered_test/Entered(atom/movable/arrived, atom/old_loc, list/atom/old_locs)
	. = ..()
	if(istype(arrived, /obj/item/wrench))
		entered_count++

/// Aquarium owners consume initialized-on; other owners still require their Entered-only bookkeeping.
/datum/unit_test/apartment_content_on_immutable_floor/proc/test_child_initialization_notifications()
	var/obj/item/storage/box/box = allocate(/obj/item/storage/box, run_loc_floor_bottom_left)
	var/list/item_entries = list(list("type" = "/obj/item/wrench", "dir" = SOUTH))
	TEST_ASSERT(SSapartments.restore_canonical_container_contents(box, item_entries, list()), "Restore a new item through the real storage initialization path.")
	var/obj/item/wrench/stored = locate(/obj/item/wrench) in box
	TEST_ASSERT(stored && (stored.item_flags & IN_STORAGE), "Restored storage contents must retain the real storage flag.")
	var/obj/structure/aquarium/tank = allocate(/obj/structure/aquarium, run_loc_floor_top_right)
	var/list/fish_entries = list(list("type" = "/obj/item/fish/goldfish", "dir" = SOUTH))
	TEST_ASSERT(SSapartments.restore_canonical_container_contents(tank, fish_entries, list()), "Restore a fish through the real aquarium initialization path.")
	var/obj/item/fish/goldfish/fish = locate(/obj/item/fish/goldfish) in tank
	var/datum/component/aquarium/aquarium = tank.GetComponent(/datum/component/aquarium)
	var/list/tracked_fish = aquarium.tracked_fish_by_type[/obj/item/fish/goldfish]
	TEST_ASSERT(fish && length(tracked_fish) == 1 && tracked_fish[1] == fish, "One restored fish must have exactly one aquarium registration.")
	TEST_ASSERT(SSapartments.restore_canonical_container_contents(tank, fish_entries, list()), "Repeated reconciliation must reuse the existing fish without replaying arrival.")
	TEST_ASSERT_EQUAL(length(aquarium.tracked_fish_by_type[/obj/item/fish/goldfish]), 1, "Reusing a child must not duplicate aquarium tracking.")
	var/obj/item/fish_tank/portable = allocate(/obj/item/fish_tank, run_loc_floor_top_right)
	TEST_ASSERT(SSapartments.restore_canonical_container_contents(portable, fish_entries, list()), "Portable tanks must also consume initialization exactly once.")
	var/obj/item/fish/goldfish/portable_fish = locate(/obj/item/fish/goldfish) in portable
	var/datum/component/aquarium/portable_aquarium = portable.GetComponent(/datum/component/aquarium)
	TEST_ASSERT(portable_fish && length(portable_aquarium.tracked_fish_by_type[/obj/item/fish/goldfish]) == 1, "Portable tank fish tracking must not receive a duplicate arrival.")
	TEST_ASSERT_EQUAL(portable.current_summed_size, portable_fish.size, "Portable tank size accounting must count the fish once.")
	TEST_ASSERT_EQUAL(portable.current_summed_weight, portable_fish.weight, "Portable tank weight accounting must count the fish once.")
	var/obj/item/storage/box/apartment_restore_entered_test/entered_box = allocate(/obj/item/storage/box/apartment_restore_entered_test, run_loc_floor_bottom_left)
	TEST_ASSERT(SSapartments.restore_canonical_container_contents(entered_box, item_entries, list()), "Entered-only container behavior must remain supported for allowed contents.")
	TEST_ASSERT_EQUAL(entered_box.entered_count, 1, "A newly restored child must invoke its owner's Entered handler once.")
	TEST_ASSERT(SSapartments.restore_canonical_container_contents(entered_box, item_entries, list()), "Repeated reconciliation must reuse an allowed child without replaying arrival.")
	TEST_ASSERT_EQUAL(entered_box.entered_count, 1, "A reused child must not invoke its owner's Entered handler again.")
	var/datum/apartment_persistence_result/id_classification = SSapartments.persistence_policy.classify_saved_type(/obj/item/card/id)
	var/id_denied = id_classification.classification == APARTMENT_PERSIST_DENIED && id_classification.reason == APARTMENT_PERSIST_REASON_UNSAFE
	qdel(id_classification)
	TEST_ASSERT(id_denied, "ID cards must remain excluded by the existing persistence blacklist.")

/// Mirrors own reflection components, which in turn own their range listeners (not the visible atom).
/datum/unit_test/apartment_reflection_clear_owner

/datum/unit_test/apartment_reflection_clear_owner/Run()
	var/obj/structure/mirror/mirror = allocate(/obj/structure/mirror, run_loc_floor_bottom_left)
	var/datum/component/reflection/reflection = mirror.GetComponent(/datum/component/reflection)
	TEST_ASSERT(reflection, "The real mirror must initialize its production reflection component.")
	var/list/targets = list()
	for(var/atom/movable/target as anything in mirror.get_all_contents())
		targets[target] = TRUE
	TEST_ASSERT(apartment_clear_prepare_reflection_component(mirror, targets), "Guarded clear must retire the reflection-owned range listener.")
	var/datum/component/connect_range/listener = reflection.GetComponent(/datum/component/connect_range)
	TEST_ASSERT(listener && isnull(listener.tracked), "Preparation must disconnect callbacks without deleting unrelated watched objects.")

/// Every registered condo's declared grid cells must resolve before runtime placement touches a reservation.
/datum/unit_test/apartment_template_model_integrity

/datum/unit_test/apartment_template_model_integrity/Run()
	for(var/template_name in SScondos.condo_templates)
		var/datum/map_template/condo/template = SScondos.condo_templates[template_name]
		if(!template.mappath)
			continue
		var/datum/parsed_map/parsed = new(file(template.mappath))
		var/valid_geometry = parsed.key_len > 0 && length(parsed.grid_models) > 0 && length(parsed.gridSets) > 0 \
			&& length(parsed.parsed_bounds) == 6
		if(valid_geometry)
			for(var/bound in parsed.parsed_bounds)
				if(!isnum(bound) || !IS_FINITE(bound))
					valid_geometry = FALSE
			for(var/axis in 1 to 3)
				if(parsed.parsed_bounds[axis] < 1 || parsed.parsed_bounds[axis] > parsed.parsed_bounds[axis + 3])
					valid_geometry = FALSE
		var/list/models = parsed.build_cache(FALSE)
		var/missing_model
		for(var/datum/grid_set/grid as anything in parsed.gridSets)
			for(var/model_key in grid.gridLines)
				if(!models[model_key])
					missing_model = model_key
		// Destroy expects lists even when the parse failed before establishing valid bounds.
		parsed.bounds ||= list()
		parsed.parsed_bounds ||= list()
		qdel(parsed)
		TEST_ASSERT(valid_geometry && length(models), "[template.type] must parse nonempty models and grid cells within finite, ordered bounds.")
		TEST_ASSERT(!missing_model, "[template.type] must resolve every parsed cell, missing [missing_model].")

/// The sale commit is retained authority, not a sequence of destructive file removals.
/datum/unit_test/apartment_sale_tombstone_recovery
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_sale_tombstone_recovery/Run()
	var/datum/json_database/apartment_authority/database = make_database("soldowner", 1)
	var/datum/apartment_content_store_result/created = store.commit("soldowner", 1, database, trusted_authority("soldowner", 1), content_fixture("old tenancy"))
	TEST_ASSERT(created.success, "Establish real authority and content before selling.")
	var/old_generation = created.authority["current_generation"]
	var/old_content = file2text(store.content_path("soldowner", 1))
	TEST_ASSERT(store.commit_sale("soldowner", 1, database), "The sale must synchronously commit its owner-bound tombstone.")
	TEST_ASSERT_EQUAL(file2text(store.content_path("soldowner", 1)), old_content, "Logical sale must not destroy contents before recovery can observe the commit.")
	TEST_ASSERT(!store.commit_sale("soldowner", 1, database), "The same tenancy cannot sell twice.")
	var/datum/apartment_content_store_result/sold_load = store.load_authenticated("soldowner", 1, database)
	TEST_ASSERT(!sold_load.success, "A sold authority must never authorize even unchanged authenticated contents.")
	tracked_databases -= database
	qdel(database)
	var/path = store.authority_path("soldowner", 1)
	// Simulate loss of main after a completed sale: its retained backup must also mean sold.
	fdel(path)
	database = new(path)
	tracked_databases += database
	TEST_ASSERT(store.is_sold_authority(database.get(), store.normalized_owner("soldowner", 1)), "Backup recovery must preserve the sale, not resurrect the prior active entitlement.")
	var/datum/apartment_content_store_result/repurchased = store.commit("soldowner", 1, database, trusted_authority("soldowner", 1), content_fixture("new tenancy"))
	TEST_ASSERT(repurchased.success, "A trusted new purchase can replace the completed tombstone.")
	TEST_ASSERT_EQUAL(repurchased.authority["current_generation"], old_generation + 1, "Tenancy reuse must advance the private monotonic generation.")
	TEST_ASSERT_NULL(repurchased.authority["previous_generation"], "A new tenancy must not inherit a sold tenancy's content recovery pointer.")
	qdel(created)
	qdel(sold_load)
	qdel(repurchased)

/datum/unit_test/apartment_sale_commit_write_failure
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_sale_commit_write_failure/Run()
	var/datum/json_database/apartment_authority/initial_database = make_database("salefailure", 1)
	var/datum/apartment_content_store_result/created = store.commit("salefailure", 1, initial_database, trusted_authority("salefailure", 1), content_fixture("retained"))
	TEST_ASSERT(created.success, "Create a real active tenancy before fault injection.")
	var/path = store.authority_path("salefailure", 1)
	var/before_authority = file2text(path)
	var/before_content = file2text(store.content_path("salefailure", 1))
	tracked_databases -= initial_database
	qdel(initial_database)
	var/datum/apartment_json_test_probe/probe = new
	var/datum/json_database/apartment_authority/apartment_anti_grief_test/database = new(path, APARTMENT_AUTHORITY_MAX_INPUT_BYTES, probe)
	tracked_databases += database
	database.failure_mode = "main"
	TEST_ASSERT(!store.commit_sale("salefailure", 1, database), "A partial authority write must refuse the sale.")
	TEST_ASSERT_EQUAL(file2text(path), before_authority, "A refused sale must restore its prior verified authority.")
	TEST_ASSERT_EQUAL(file2text(store.content_path("salefailure", 1)), before_content, "A refused sale must not delete or alter contents.")
	TEST_ASSERT(store.is_valid_authority(database.get(), store.normalized_owner("salefailure", 1)), "Failed sale must retain active entitlement for retry.")
	qdel(created)
	qdel(probe)

/// A revocation must never report success while either recovery generation still grants ownership.
/datum/unit_test/apartment_sale_revocation_write_boundaries
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_sale_revocation_write_boundaries/Run()
	for(var/fault in list("backup", "main", "restore", "none"))
		var/owner_ckey = "saleboundary[fault]"
		var/datum/json_database/apartment_authority/initial_database = make_database(owner_ckey, 1)
		var/datum/apartment_content_store_result/created = store.commit(owner_ckey, 1, initial_database, trusted_authority(owner_ckey, 1), content_fixture("retained"))
		TEST_ASSERT(created.success, "Seed an active authority before [fault] revocation fault.")
		var/path = store.authority_path(owner_ckey, 1)
		var/content_before = file2text(store.content_path(owner_ckey, 1))
		tracked_databases -= initial_database
		qdel(initial_database)
		var/datum/apartment_json_test_probe/probe = new
		var/datum/json_database/apartment_authority/apartment_anti_grief_test/database = new(path, APARTMENT_AUTHORITY_MAX_INPUT_BYTES, probe)
		database.failure_mode = fault
		var/committed = store.commit_sale(owner_ckey, 1, database)
		var/list/owner = store.normalized_owner(owner_ckey, 1)
		var/list/main = safe_json_decode(file2text(path))
		var/list/backup = safe_json_decode(file2text("[path].savebac"))
		var/main_remained_active = store.is_valid_authority(main, owner)
		var/both_replicas_sold = store.is_sold_authority(main, owner) && store.is_sold_authority(backup, owner)
		var/backup_writes = probe.write_counts["[path].savebac"]
		var/main_writes = probe.write_counts[path] || 0
		var/content_unchanged = file2text(store.content_path(owner_ckey, 1)) == content_before
		qdel(database)
		// Once backup-first publication succeeds, interruption or later loss of main must recover denial.
		if(fault != "backup")
			fdel(path)
		var/datum/json_database/apartment_authority/reopened = new(path)
		tracked_databases += reopened
		var/reopened_is_sold = store.is_sold_authority(reopened.get(), owner)
		qdel(created)
		qdel(probe)
		TEST_ASSERT(content_unchanged, "No sale write boundary may destroy content evidence.")
		TEST_ASSERT_EQUAL(committed, fault == "none", "Only a verified two-replica revocation may report sale success.")
		TEST_ASSERT_EQUAL(backup_writes, 1, "Revocation publishes backup once, before main, without a second rotation window.")
		if(fault == "backup")
			TEST_ASSERT(main_remained_active && !reopened_is_sold && main_writes == 0, "Backup refusal must leave active main untouched and permit retry.")
		else
			TEST_ASSERT(reopened_is_sold, "Verified sold backup must deny ownership after main failure/loss.")
			if(fault == "main")
				TEST_ASSERT(main_remained_active, "Recoverable main failure must restore active main for same-round retry before main is removed by the probe.")
			if(fault == "none")
				TEST_ASSERT(both_replicas_sold && main_writes == 1, "Acknowledged sale must have two sold generations with exactly one main publication.")

/datum/unit_test/apartment_sale_district_projection_recovery
	parent_type = /datum/unit_test/apartment_task8_identity_base

/datum/unit_test/apartment_sale_district_projection_recovery/Run()
	var/list/fixture = make_owned_sale_fixture(98)
	var/datum/controller/subsystem/districts/controller = fixture["controller"]
	var/datum/district/district = fixture["district"]
	var/datum/district_block_instance/block_instance = fixture["block"]
	var/datum/district_slot/slot = fixture["slot"]
	var/path = "data/unit_tests/apartment_sale_projection.json"
	fdel(path)
	fdel("[path].savebac")
	var/datum/json_database/registry = new(path)
	controller.district_registries[district.district_id] = registry
	var/list/entry = list("owner_ckey" = fixture["owner_ckey"], "owner_slot_index" = fixture["owner_slot_index"])
	var/datum/json_database_write_result/seeded = registry.replace_and_save(list("units" = list("[block_instance.block_instance_id]" = list("1" = entry))))
	var/removed = seeded.success && controller.persist_sale_release(slot, fixture["owner_ckey"], fixture["owner_slot_index"])
	var/replayed = removed && controller.persist_sale_release(slot, fixture["owner_ckey"], fixture["owner_slot_index"])
	var/list/on_disk = safe_json_decode(file2text(path))
	entry["owner_ckey"] = "replacementowner"
	var/datum/json_database_write_result/replaced = registry.replace_and_save(list("units" = list("[block_instance.block_instance_id]" = list("1" = entry))))
	var/refused_replacement = replaced.success && !controller.persist_sale_release(slot, fixture["owner_ckey"], fixture["owner_slot_index"])
	controller.district_registries -= district.district_id
	qdel(registry)
	qdel(seeded)
	qdel(replaced)
	fdel(path)
	fdel("[path].savebac")
	TEST_ASSERT(removed && replayed && !length(on_disk?["units"]), "District removal must reach disk synchronously and replay idempotently.")
	TEST_ASSERT(refused_replacement, "Recovery must not remove a different owner's newer assignment.")

/datum/unit_test/apartment_sale_boot_reconciles_tombstone
	parent_type = /datum/unit_test/apartment_authenticated_content_store

/datum/unit_test/apartment_sale_boot_reconciles_tombstone/Run()
	var/datum/json_database/apartment_authority/database = make_database("soldboot", 1)
	var/list/authority = trusted_authority("soldboot", 1)
	authority["district_id"] = "soldbootdistrict"
	authority["block_instance_id"] = "soldbootblock"
	authority["district_slot_index"] = 1
	var/datum/apartment_content_store_result/created = store.commit("soldboot", 1, database, authority, content_fixture("retained"))
	TEST_ASSERT(created.success && store.commit_sale("soldboot", 1, database), "Establish the durable tombstone before simulating restart between stores.")
	var/datum/controller/subsystem/districts/apartment_task8_identity_test/controller = allocate(/datum/controller/subsystem/districts/apartment_task8_identity_test)
	var/datum/district/district = allocate(/datum/district)
	var/datum/district_block_instance/block_instance = allocate(/datum/district_block_instance)
	var/datum/district_slot/slot = allocate(/datum/district_slot)
	district.district_id = "soldbootdistrict"
	district.vacant_count = 1
	block_instance.district_id = district.district_id
	block_instance.block_instance_id = "soldbootblock"
	block_instance.slots["1"] = slot
	slot.block_instance = block_instance
	slot.slot_index = 1
	slot.unit_number = 1
	controller.districts[district.district_id] = district
	controller.block_instances[block_instance.block_instance_id] = block_instance
	var/path = "data/unit_tests/apartment_sale_boot_projection.json"
	tracked_paths |= path
	fdel(path)
	fdel("[path].savebac")
	var/datum/json_database/registry = new(path)
	controller.district_registries[district.district_id] = registry
	var/datum/json_database_write_result/seeded = registry.replace_and_save(list("units" = list("soldbootblock" = list("1" = list("owner_ckey" = "soldboot", "owner_slot_index" = 1)))))
	var/pending_projection_blocks_repurchase = !controller.sale_projection_is_absent(database.get())
	var/key = SSapartments.owner_key("soldboot", 1)
	var/datum/json_database/prior_database = SSapartments.authority_registries[key]
	SSapartments.authority_registries[key] = database
	controller.reconcile_district_ledger(district.district_id)
	SSapartments.authority_registries -= key
	if(prior_database)
		SSapartments.authority_registries[key] = prior_database
	var/list/on_disk = safe_json_decode(file2text(path))
	var/recovered = seeded.success && !slot.owner_ckey && !controller.slots_by_owner[key] && district.vacant_count == 1 && !length(on_disk?["units"]) && controller.sale_projection_is_absent(database.get())
	controller.district_registries -= district.district_id
	qdel(registry)
	qdel(seeded)
	qdel(created)
	TEST_ASSERT(pending_projection_blocks_repurchase, "A new purchase must not overwrite a tombstone whose old district assignment still requires recovery.")
	TEST_ASSERT(recovered, "Real boot replay must consume the matching committed sale without resurrecting ownership or double-counting vacancy.")
