/// A fresh server-authored pool and a fully released pool must both satisfy the same allocation policy.
/datum/unit_test/apartment_pool_repeated_real_allocation
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_pool_repeated_real_allocation/Run()
	for(var/iteration in 1 to 3)
		var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
		TEST_ASSERT(reservation, "Real allocation [iteration] must succeed after the preceding complete release.")
		tracked_reservations |= reservation
		TEST_ASSERT(reservation.Release(TRUE), "Real release [iteration] must succeed before allocating again.")
		TEST_ASSERT(release_and_qdel_turf_reservation(reservation), "An empty released reservation must delete cleanly.")

/datum/unit_test/apartment_pool_populated_real_release
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_pool_populated_real_release/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "A populated reservation must allocate normally.")
	tracked_reservations |= reservation
	var/turf/interior = reservation.bottom_left_turfs[1]
	interior = interior.ChangeTurf(/turf/open/floor/plating)
	allocate(/obj/item/pen, interior)
	TEST_ASSERT(reservation.Release(TRUE), "A real ordinary item and floor must release through the exact guard.")
	TEST_ASSERT(release_and_qdel_turf_reservation(reservation), "The completed populated release must delete cleanly.")

/// Callers comparing a completed operation with TRUE must not receive the qdel timestamp as its result.
/datum/unit_test/apartment_release_cleanup_returns_canonical_boolean
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_release_cleanup_returns_canonical_boolean/Run()
	for(var/cleanup_route in list("reservation", "staged_legacy"))
		var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
		TEST_ASSERT(reservation, "The [cleanup_route] boolean boundary needs an actual reservation.")
		tracked_reservations |= reservation
		var/completed = cleanup_route == "reservation" \
			? release_and_qdel_turf_reservation(reservation) \
			: SSapartments.release_staged_legacy_reservation(reservation, "canonical_boolean_test", list())
		TEST_ASSERT(QDELETED(reservation), "The [cleanup_route] boundary must finish physical release and exact datum cleanup before reporting completion.")
		if(completed != TRUE)
			TEST_FAIL("The [cleanup_route] boundary returned [completed]; completion must be canonical TRUE, never a world.time qdel timestamp.")

/datum/unit_test/apartment_district_real_allocation_area_identity
	parent_type = /datum/unit_test/apartment_district_failed_load_cleanup

/datum/unit_test/apartment_district_real_allocation_area_identity/Run()
	var/datum/turf_reservation/district_block/reservation = track_test_district_reservation(SSmapping.request_turf_block_reservation(13, 13, 1, reservation_type = /datum/turf_reservation/district_block))
	TEST_ASSERT(reservation, "A real padded district footprint must retain its frozen area identity during space-turf conversion.")
	TEST_ASSERT(dispose_test_district_reservation(reservation), "The district allocation must release its entire exact claim.")

/// Absence is meaningful only in a well-formed index. A scalar bucket cannot certify zero occurrences.
/datum/unit_test/apartment_area_index_rejects_malformed_absence

/datum/unit_test/apartment_area_index_rejects_malformed_absence/Run()
	var/turf/target = run_loc_floor_bottom_left
	var/area/misc/condo/foreign_area = new
	var/list/expected = list()
	expected[target] = 0
	LISTASSERTLEN(foreign_area.turfs_by_zlevel, target.z, null)
	LISTASSERTLEN(foreign_area.turfs_to_uncontain_by_zlevel, target.z, null)
	TEST_ASSERT(reservation_turf_area_index_expectations_are_exact(expected, foreign_area), "A lazily absent index and removal queue must certify actual absence.")
	foreign_area.turfs_by_zlevel[target.z] = "malformed index"
	var/accepted_bad_index = reservation_turf_area_index_expectations_are_exact(expected, foreign_area)
	foreign_area.turfs_by_zlevel[target.z] = null
	foreign_area.turfs_to_uncontain_by_zlevel[target.z] = "malformed removals"
	var/accepted_bad_removals = reservation_turf_area_index_expectations_are_exact(expected, foreign_area)
	foreign_area.turfs_to_uncontain_by_zlevel[target.z] = null
	qdel(foreign_area)
	if(accepted_bad_index)
		TEST_FAIL("A malformed non-null area index must never authenticate zero occurrences.")
	if(accepted_bad_removals)
		TEST_FAIL("A malformed non-null removal queue must never authenticate zero occurrences.")

/// The complete area preflight must finish before the first change_area, including the departing raw index.
/datum/unit_test/apartment_guarded_clear_rejects_malformed_area_before_relocation
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_guarded_clear_rejects_malformed_area_before_relocation/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "Malformed-area preflight needs one real exact reservation claim.")
	tracked_reservations |= reservation
	condo_force_areas(reservation)
	var/turf/target = reservation.bottom_left_turfs[1]
	var/area/source_area = target.loc
	var/list/original_index = source_area.turfs_by_zlevel[target.z]
	source_area.turfs_by_zlevel[target.z] = "malformed departing index"
	var/accepted = SSmapping.prepare_reservation_turfs_for_guarded_clear(list(target), reservation)
	var/moved_before_rejection = target.loc != source_area
	var/evidence_preserved = source_area.turfs_by_zlevel[target.z] == "malformed departing index"
	// Restore only the fixture-owned corruption before any assertion can return early.
	source_area.turfs_by_zlevel[target.z] = original_index
	if(target.loc != source_area)
		target.change_area(target.loc, source_area)
	TEST_ASSERT(!accepted, "Malformed departing area state must reject guarded preparation.")
	TEST_ASSERT(!moved_before_rejection, "Guarded preparation must reject the malformed departing index BEFORE relocation.")
	TEST_ASSERT(evidence_preserved, "Malformed raw-index evidence must not be normalized into an invented empty list.")

/obj/structure/apartment_mounted_release_probe
	var/deconstruction_count = 0

/obj/structure/apartment_mounted_release_probe/atom_deconstruct(disassembled)
	deconstruction_count++
	return ..()

/datum/unit_test/apartment_release_preserves_mount_until_exact_delete
	parent_type = /datum/unit_test/apartment_lifecycle
	var/list/exact_delete_tokens = list()
	var/list/collateral_types = list()

/datum/unit_test/apartment_release_preserves_mount_until_exact_delete/proc/observe_qdel(datum/source, atom/movable/target, force, token)
	SIGNAL_HANDLER
	for(var/active_token in GLOB.apartment_living_arrival_delete_guards)
		var/datum/apartment_living_arrival_barrier/guard = GLOB.apartment_living_arrival_delete_guards[active_token]
		if(!guard?.active_delete_target || QDELETED(target))
			continue
		if(guard.active_delete_target == target)
			exact_delete_tokens[target] = active_token
		else
			collateral_types |= "[guard.active_delete_target.type] -> [target.type]"

/datum/unit_test/apartment_release_preserves_mount_until_exact_delete/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "Mounted release needs an exact real claim.")
	tracked_reservations |= reservation
	var/turf/fixture_turf = reservation.bottom_left_turfs[1]
	fixture_turf = fixture_turf.ChangeTurf(/turf/open/floor/plating)
	var/obj/structure/decoration/decorative = allocate(/obj/structure/decoration, fixture_turf)
	var/obj/machinery/door/airlock/district_slot/front_door/district_door = allocate(/obj/machinery/door/airlock/district_slot/front_door, fixture_turf)
	var/obj/structure/wall_torch/mount_only/actual_torch = allocate(/obj/structure/wall_torch/mount_only, fixture_turf)
	var/obj/item/flashlight/flare/torch/actual_child = allocate(/obj/item/flashlight/flare/torch, fixture_turf)
	var/actual_mount_result = actual_torch.item_interaction(null, actual_child, list())
	var/obj/structure/wall_torch/lazy_torch = allocate(/obj/structure/wall_torch, fixture_turf)
	TEST_ASSERT(actual_mount_result, "The mixed release fixture must mount a real torch child through the ordinary interaction path.")
	TEST_ASSERT(actual_torch.mounted_torch == actual_child && actual_child.loc == actual_torch, "The mixed release fixture must retain the exact mounted child identity and parent.")
	TEST_ASSERT_EQUAL(lazy_torch.mounted_torch, TRUE, "The mixed release fixture must retain the mapped lazy TRUE sentinel before guarded preparation.")

	var/list/target_lookup = list()
	for(var/atom/movable/target as anything in list(decorative, district_door, actual_torch, actual_child, lazy_torch))
		target_lookup[target] = TRUE
	var/obj/structure/wall_torch/invalid_torch = allocate(/obj/structure/wall_torch, fixture_turf)
	var/obj/item/flashlight/flare/torch/invalid_child = allocate(/obj/item/flashlight/flare/torch, run_loc_floor_bottom_left)
	invalid_torch.mounted_torch = invalid_child
	var/list/invalid_lookup = list()
	invalid_lookup[invalid_torch] = TRUE
	var/invalid_prepare = apartment_clear_prepare_wall_torches(list(decorative, invalid_torch), invalid_lookup)
	TEST_ASSERT(!invalid_prepare, "A hostile sibling plus an invalid child parent must refuse wall-torch preparation before mutation.")
	TEST_ASSERT(invalid_torch.mounted_torch == invalid_child && !QDELETED(decorative), "Invalid-child refusal must preserve the foreign child and sibling identities.")
	invalid_torch.mounted_torch = null
	qdel(invalid_torch, force = TRUE)
	qdel(invalid_child, force = TRUE)

	var/no_torch_prepare = apartment_clear_prepare_wall_torches(list(decorative, district_door), target_lookup)
	TEST_ASSERT(no_torch_prepare, "A mixed target list with no wall torches must complete the filtered validation and preparation pass.")

	RegisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL, PROC_REF(observe_qdel))
	var/released = reservation.Release(TRUE)
	UnregisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL)
	TEST_ASSERT(released, "A mixed decorative, district-door, actual-torch and lazy-torch claim must release through the exact guard.")
	TEST_ASSERT(QDELETED(decorative) && QDELETED(district_door) && QDELETED(actual_torch) \
		&& QDELETED(actual_child) && QDELETED(lazy_torch), "Guarded mixed deletion must qdel each exact target identity.")
	TEST_ASSERT(!locate(/obj/item/flashlight/flare/torch) in fixture_turf, "Guarded wall-torch deletion must not late-spawn or drop a torch onto the released turf.")
	TEST_ASSERT(exact_delete_tokens[decorative] && exact_delete_tokens[district_door] \
		&& exact_delete_tokens[actual_torch] && exact_delete_tokens[actual_child] && exact_delete_tokens[lazy_torch], "Every mixed target must receive its own exact deletion token.")
	TEST_ASSERT_EQUAL(length(collateral_types), 0, "Mixed guarded deletion must not invoke a sibling's deletion token: [collateral_types.Join(",")].")

	var/obj/structure/wall_torch/ordinary_torch = allocate(/obj/structure/wall_torch, run_loc_floor_top_right)
	qdel(ordinary_torch)
	var/obj/item/flashlight/flare/torch/dropped_torch = locate(/obj/item/flashlight/flare/torch) in run_loc_floor_top_right
	TEST_ASSERT(dropped_torch && dropped_torch.loc == run_loc_floor_top_right, "An ordinary unguarded wall-torch destruction must still drop its lazy torch onto the floor.")
	if(dropped_torch)
		qdel(dropped_torch, force = TRUE)

/obj/structure/apartment_multitile_release_probe
	bound_width = 64

/datum/unit_test/apartment_ignored_capture_multitile_primary_identity
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_ignored_capture_multitile_primary_identity/Run()
	var/turf/primary = run_loc_floor_bottom_left
	var/turf/overlap = get_step(primary, EAST)
	var/obj/structure/apartment_multitile_release_probe/root = allocate(/obj/structure/apartment_multitile_release_probe, primary)
	var/obj/effect/landmark/child = allocate(/obj/effect/landmark, root)
	TEST_ASSERT(root in overlap.contents, "The engine must enumerate the actual multi-tile overlap.")
	var/list/captured = capture_reservation_ignored_roots(list(overlap, primary))
	TEST_ASSERT(captured && captured[primary][child] == root && !length(captured[overlap]), "Ignored descendants must be sealed once beneath their exact primary root, independent of footprint order.")
	TEST_ASSERT_NULL(capture_reservation_ignored_roots(list(overlap)), "An overlapping root whose primary location is outside the exact footprint must still fail closed.")

/// Real engine objects: the release owns each deletion individually, including constructor-owned auxiliaries.
/datum/unit_test/apartment_release_mapped_owned_helpers
	parent_type = /datum/unit_test/apartment_lifecycle
	var/object_type = /obj/item/compact_remote
	var/list/collateral_types = list()

/datum/unit_test/apartment_release_mapped_owned_helpers/microwave
	object_type = /obj/machinery/microwave/engineering/cell_included

/datum/unit_test/apartment_release_mapped_owned_helpers/produce
	object_type = /obj/item/food/grown/flower/poppy

/datum/unit_test/apartment_release_mapped_owned_helpers/gate
	object_type = /obj/structure/necropolis_gate

/datum/unit_test/apartment_release_mapped_owned_helpers/computer
	object_type = /obj/machinery/modular_computer/preset/civilian

/datum/unit_test/apartment_release_mapped_owned_helpers/closet
	object_type = /obj/structure/closet

/datum/unit_test/apartment_release_mapped_owned_helpers/inedible_plant
	object_type = /obj/item/grown/log

/datum/unit_test/apartment_release_mapped_owned_helpers/usb
	object_type = /obj/item/pen

/datum/unit_test/apartment_release_mapped_owned_helpers/golem_food
	object_type = /obj/item/stack/sheet/iron

/datum/unit_test/apartment_release_mapped_owned_helpers/proc/prepare_helper(atom/movable/original)
	return

/datum/unit_test/apartment_release_mapped_owned_helpers/closet/prepare_helper(atom/movable/original)
	var/obj/structure/closet/closet = original
	closet.animate_door()
	sleep(closet.door_anim_time + world.tick_lag)
	TEST_ASSERT(closet.door_obj && isnull(closet.door_obj.loc), "The actual door animation must create its lazy nullspace helper before release is tested.")

/datum/unit_test/apartment_release_mapped_owned_helpers/usb/prepare_helper(atom/movable/original)
	var/datum/component/usb_port/port = original.AddComponent(/datum/component/usb_port)
	port.set_circuit_components(list(/obj/item/circuit_component/compact_remote))

/datum/unit_test/apartment_release_mapped_owned_helpers/golem_food/prepare_helper(atom/movable/original)
	var/datum/component/golem_food/food = original.GetComponent(/datum/component/golem_food)
	TEST_ASSERT(food, "The real iron stack must expose its existing golem-food component.")
	food.create_golem_snack(original)

/datum/unit_test/apartment_release_mapped_owned_helpers/proc/observe_qdel(datum/source, atom/movable/target, force, token)
	SIGNAL_HANDLER
	for(var/active_token in GLOB.apartment_living_arrival_delete_guards)
		var/datum/apartment_living_arrival_barrier/guard = GLOB.apartment_living_arrival_delete_guards[active_token]
		if(guard.active_delete_target && target != guard.active_delete_target && !QDELETED(target))
			collateral_types |= "[guard.active_delete_target.type] -> [target.type]"

/datum/unit_test/apartment_release_mapped_owned_helpers/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "The mapped-helper regression needs one real bounded claim.")
	tracked_reservations |= reservation
	var/atom/movable/original = allocate(object_type, reservation.bottom_left_turfs[1])
	prepare_helper(original)
	RegisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL, PROC_REF(observe_qdel))
	var/released = reservation.Release(TRUE)
	UnregisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL)
	var/datum/apartment_living_arrival_barrier/guard = reservation.server_release_clear_guard
	TEST_ASSERT(released && QDELETED(original), "Actual [object_type] release must complete each exact dependency: [guard?.violation_reason]; [collateral_types.Join(",")].")
	TEST_ASSERT_EQUAL(length(collateral_types), 0, "No helper callback may borrow another identity's deletion token.")
	TEST_ASSERT_EQUAL(length(reservation.reserved_turfs) + length(reservation.cordon_turfs), 0, "Successful helper cleanup must release the complete exact claim.")

/// The actual stove Exited callback reads the pot's reagents, which atom.Destroy deletes before moveToNullspace.
/datum/unit_test/apartment_release_stove_detaches_child_exit_before_destroy
	parent_type = /datum/unit_test/apartment_lifecycle
	var/datum/component/stove/observed_stove
	var/observed_pot_qdel = FALSE
	var/exit_listener_still_attached = FALSE

/datum/unit_test/apartment_release_stove_detaches_child_exit_before_destroy/proc/observe_pot_qdel(datum/source, force)
	SIGNAL_HANDLER
	observed_pot_qdel = TRUE
	var/list/parent_signals = observed_stove._signal_procs?[observed_stove.parent]
	exit_listener_still_attached = !!parent_signals?[COMSIG_ATOM_EXITED]

/datum/unit_test/apartment_release_stove_detaches_child_exit_before_destroy/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "Stove cleanup needs an actual bounded claim.")
	tracked_reservations |= reservation
	var/obj/machinery/oven/range/stove = allocate(/obj/machinery/oven/range, reservation.bottom_left_turfs[1])
	observed_stove = stove.GetComponent(/datum/component/stove)
	var/obj/item/reagent_containers/cup/soup_pot/pot = allocate(/obj/item/reagent_containers/cup/soup_pot, stove)
	observed_stove.add_container(pot)
	RegisterSignal(pot, COMSIG_PREQDELETED, PROC_REF(observe_pot_qdel))
	var/released = reservation.Release(TRUE)
	TEST_ASSERT(observed_pot_qdel && !exit_listener_still_attached, "Guarded cleanup must retire only the doomed stove's child-exit callback before the exact pot enters Destroy.")
	TEST_ASSERT(released && QDELETED(stove) && QDELETED(pot), "The pot and real stove must both complete their independent deletion phases.")

/datum/map_template/condo/apartment_preview_failed_loader_probe
	width = 1
	height = 1
	var/load_count = 0

/datum/map_template/condo/apartment_preview_failed_loader_probe/load(turf/target, centered)
	load_count++
	return FALSE

/datum/unit_test/apartment_preview_refuses_failed_loader
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_preview_refuses_failed_loader/Run()
	var/datum/map_template/condo/apartment_preview_failed_loader_probe/template = new
	var/list/baseline = SSmapping.turf_reservations.Copy()
	var/icon/photo = SScondos.photograph_interior(template)
	for(var/datum/turf_reservation/condo/claim in SSmapping.turf_reservations)
		if(!(claim in baseline))
			tracked_reservations |= claim
	TEST_ASSERT_EQUAL(template.load_count, 1, "The preview must execute the actual loader boundary exactly once.")
	qdel(template)
	TEST_ASSERT_NULL(photo, "A failed loader must never render or publish a misleading successful apartment preview.")
	TEST_ASSERT(!length(tracked_reservations), "The failed preview must await exact reservation cleanup.")

/datum/unit_test/apartment_legacy_room_refuses_failed_loader
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_legacy_room_refuses_failed_loader/Run()
	var/datum/map_template/condo/apartment_preview_failed_loader_probe/template = new
	var/list/baseline = SSmapping.turf_reservations.Copy()
	var/datum/condo_room/room = SScondos.create_room(template)
	var/room_was_published = room && SScondos.active_condos[room.id] == room
	for(var/datum/turf_reservation/condo/claim in SSmapping.turf_reservations)
		if(!(claim in baseline))
			tracked_reservations |= claim
	// Remove only the exact fixture publication before an assertion can return from Run.
	if(room)
		if(SScondos.active_condos[room.id] == room)
			SScondos.active_condos -= room.id
		qdel(room)
	var/load_count = template.load_count
	qdel(template)
	TEST_ASSERT_EQUAL(load_count, 1, "Legacy room creation must execute the actual failed loader once.")
	TEST_ASSERT(!room_was_published, "Failed legacy loading must never publish a live room.")
	TEST_ASSERT_NULL(room, "Failed legacy loading must return null, not a misleading room identity.")
	TEST_ASSERT(!length(tracked_reservations), "Failed legacy room creation must await exact claim cleanup.")

/datum/unit_test/apartment_release_machine_components
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_release_machine_components/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "Machine release needs a real claim.")
	tracked_reservations |= reservation
	var/obj/machinery/microwave/machine = allocate(/obj/machinery/microwave, reservation.bottom_left_turfs[1])
	var/obj/item/circuitboard/board = machine.circuit
	TEST_ASSERT(board && board.loc == machine && (board in machine.component_parts), "The real constructor must install its circuit before the release test.")
	var/released = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/guard = reservation.server_release_clear_guard
	TEST_ASSERT(released, "Real circuit deletion must not invoke collateral parent deconstruction: [guard?.violation_reason].")
	TEST_ASSERT(QDELETED(machine) && QDELETED(board), "Both exact machine and board identities must finish deletion.")

/datum/unit_test/apartment_release_emissive_auxiliary
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_release_emissive_auxiliary/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "Emissive release needs a real claim.")
	tracked_reservations |= reservation
	var/obj/machinery/door/window/door = allocate(/obj/machinery/door/window, reservation.bottom_left_turfs[1])
	var/atom/movable/render_step/emissive_blocker/blocker = door.em_block
	TEST_ASSERT(blocker && isnull(blocker.loc), "The real windoor must own a nullspace emissive blocker.")
	var/released = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/guard = reservation.server_release_clear_guard
	TEST_ASSERT(released && QDELETED(door) && QDELETED(blocker), "Release must dispose the exact constructor-owned blocker before its source: [guard?.violation_reason].")

/datum/unit_test/apartment_release_light_auxiliary
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_release_light_auxiliary/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "Light release needs a real claim.")
	tracked_reservations |= reservation
	var/obj/item/weldingtool/tool = allocate(/obj/item/weldingtool, reservation.bottom_left_turfs[1])
	var/obj/effect/abstract/light_middleman/light = tool.middleman?.primary_intercept
	TEST_ASSERT(light && isnull(light.loc), "The real welder must own its nullspace light interceptor.")
	var/released = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/guard = reservation.server_release_clear_guard
	TEST_ASSERT(released && QDELETED(tool) && QDELETED(light), "Release must individually dispose its exact light dependency: [guard?.violation_reason].")

/datum/unit_test/apartment_release_camera_auxiliary
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_release_camera_auxiliary/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "Camera release needs a real claim.")
	tracked_reservations |= reservation
	var/obj/machinery/computer/security/console = allocate(/obj/machinery/computer/security, reservation.bottom_left_turfs[1])
	var/atom/movable/screen/map_view/camera/screen = console.cam_screen
	var/atom/movable/screen/background/background = screen?.cam_background
	TEST_ASSERT(screen && background && isnull(screen.loc) && isnull(background.loc), "The real console must construct both nullspace screen dependencies.")
	var/released = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/guard = reservation.server_release_clear_guard
	TEST_ASSERT(released && QDELETED(console) && QDELETED(screen) && QDELETED(background), "Release must dispose the exact camera dependency chain: [guard?.violation_reason].")

/datum/unit_test/apartment_release_multitile_overlap_first
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_release_multitile_overlap_first/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "Multi-tile release needs a real claim.")
	tracked_reservations |= reservation
	var/turf/primary = reservation.bottom_left_turfs[1]
	var/turf/overlap = get_step(primary, EAST)
	var/obj/structure/apartment_multitile_release_probe/root = allocate(/obj/structure/apartment_multitile_release_probe, primary)
	TEST_ASSERT(root in overlap.contents, "The real engine must expose the overlap before clear.")
	reservation.reserved_turfs -= overlap
	reservation.reserved_turfs.Insert(1, overlap)
	var/released = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/guard = reservation.server_release_clear_guard
	TEST_ASSERT(released && QDELETED(root), "Overlap-first clear must defer the exact root to its primary phase: [guard?.violation_reason].")

/datum/unit_test/apartment_release_ignored_capture_failure_retains_guard
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_release_ignored_capture_failure_retains_guard/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(1, 1, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "Ignored-root rejection needs a real claim.")
	tracked_reservations |= reservation
	var/turf/target = reservation.reserved_turfs[1]
	var/turf/foreign_primary = get_step(target, WEST)
	// The west cordon is still inside this reservation: place the primary beyond the complete union instead.
	var/list/frozen_union = reservation.reserved_turfs + reservation.cordon_turfs
	while(foreign_primary in frozen_union)
		foreign_primary = get_step(foreign_primary, WEST)
	target = get_step(foreign_primary, EAST)
	TEST_ASSERT(target in frozen_union, "The foreign primary must overlap exactly the first edge of the real claim.")
	var/obj/structure/apartment_multitile_release_probe/foreign_root = allocate(/obj/structure/apartment_multitile_release_probe, foreign_primary)
	TEST_ASSERT(foreign_root in target.contents, "The engine must expose the foreign primary in the claimed edge.")
	var/released = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/guard = reservation.server_release_clear_guard
	var/retained_exact_claim = !released && reservation.quarantined && !QDELETED(foreign_root) \
		&& reservation.release_claim_is_intact(frozen_union)
	var/retained_guard = guard?.active && guard.matches_footprint(frozen_union)
	// Remove only the fixture's external obstruction before the ordinary owner-level disposal runs.
	foreign_root.moveToNullspace()
	TEST_ASSERT(retained_exact_claim, "Malformed ignored-root capture must preserve the exact claim and foreign root.")
	TEST_ASSERT(retained_guard, "Ignored-root traversal must not run before the release's retained arrival authority exists.")

/datum/unit_test/apartment_release_multitile_airlock_dependency
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_release_multitile_airlock_dependency/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "Multi-tile airlock release needs a real claim.")
	tracked_reservations |= reservation
	var/obj/machinery/door/airlock/multi_tile/door = allocate(/obj/machinery/door/airlock/multi_tile, reservation.bottom_left_turfs[1])
	var/obj/structure/fluff/airlock_filler/filler = door.filler
	TEST_ASSERT(filler && filler.filled_airlock == door && filler.loc != door.loc, "The real airlock must construct its neighboring paired filler.")
	var/released = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/guard = reservation.server_release_clear_guard
	TEST_ASSERT(released && QDELETED(door) && QDELETED(filler), "The exact paired filler must be independently deleted before its door callback: [guard?.violation_reason].")

/datum/unit_test/apartment_real_preview_releases_exact_claim
	parent_type = /datum/unit_test/apartment_lifecycle
	var/list/collateral_attempts = list()
	var/template_type = /datum/map_template/condo/apartment

/datum/unit_test/apartment_real_preview_releases_exact_claim/blueshift_dorms_four
	template_type = /datum/map_template/condo/blueshift_dorms_four

/datum/unit_test/apartment_real_preview_releases_exact_claim/deepspace_ship
	template_type = /datum/map_template/condo/deepspace_ship

/datum/unit_test/apartment_real_preview_releases_exact_claim/hilberts_hotel
	template_type = /datum/map_template/condo/hilberts_hotel

/datum/unit_test/apartment_real_preview_releases_exact_claim/necropolis
	template_type = /datum/map_template/condo/necropolis

/datum/unit_test/apartment_real_preview_releases_exact_claim/ship_bridge
	template_type = /datum/map_template/condo/ship_bridge

/datum/unit_test/apartment_real_preview_releases_exact_claim/mountainside_apartment
	template_type = /datum/map_template/condo/mountainside_apartment

/datum/unit_test/apartment_real_preview_releases_exact_claim/mountainside_skyscraper
	template_type = /datum/map_template/condo/mountainside_skyscraper

/datum/unit_test/apartment_real_preview_releases_exact_claim/proc/observe_qdel(datum/source, atom/movable/target, force, token)
	SIGNAL_HANDLER
	for(var/registered_token in GLOB.apartment_living_arrival_delete_guards)
		var/datum/apartment_living_arrival_barrier/guard = GLOB.apartment_living_arrival_delete_guards[registered_token]
		if(guard?.active_delete_target && target != guard.active_delete_target)
			collateral_attempts |= "[guard.active_delete_target.type] -> [target.type]"

/datum/unit_test/apartment_real_preview_releases_exact_claim/Run()
	begin_task8_cleanup_witness("real_preview_claim")
	var/datum/map_template/condo/template
	for(var/key in SScondos.condo_templates)
		var/datum/map_template/condo/candidate = SScondos.condo_templates[key]
		if(candidate.type == template_type)
			template = candidate
			break
	TEST_ASSERT(template, "The actual apartment preview template must be registered.")
	var/list/baseline = SSmapping.turf_reservations.Copy()
	RegisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL, PROC_REF(observe_qdel))
	var/icon/photo = SScondos.photograph_interior(template)
	UnregisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL)
	var/retained_claim_count = 0
	var/list/failure_evidence = list()
	for(var/datum/turf_reservation/condo/claim in SSmapping.turf_reservations)
		if(!(claim in baseline))
			retained_claim_count++
			tracked_reservations |= claim
			track_task8_cleanup_reservation(claim, "real_preview_claim")
			var/datum/apartment_living_arrival_barrier/guard = claim.vars["server_release_clear_guard"]
			var/atom/movable/next_target
			if(guard?.next_delete_target_index > 0 && guard.next_delete_target_index <= length(guard.prepared_delete_targets))
				next_target = guard.prepared_delete_targets[guard.next_delete_target_index]
			var/list/claim_footprint = claim.reserved_turfs + claim.cordon_turfs
			var/claim_identity = apartment_task8_reservation_identity(claim)
			var/claim_footprint_hash = apartment_task8_footprint_hash(claim_footprint)
			var/first_rejection = guard?.violation_reason || claim.vars["secure_allocation_failure_reason"] || "unknown"
			var/diagnostic_operation_id = apartment_task8_next_operation_id("preview_diagnostic")
			failure_evidence += "[claim_identity]; footprint=[claim_footprint_hash]; first=[first_rejection]; next=[next_target?.type]; active=[guard?.active]; sealed=[guard?.sealed]; allocation=[claim.secure_allocation_failure_reason]"
			apartment_task8_emit_event("unit_test", src.type, diagnostic_operation_id, "claim", claim_identity, claim_footprint_hash, "begin", "real_preview_claim_started", "real_preview_release", "photo=false,release=false,active=[guard?.active],sealed=[guard?.sealed],next=[next_target?.type],allocation=[claim.secure_allocation_failure_reason]")
			apartment_task8_emit_event("unit_test", src.type, diagnostic_operation_id, "claim", claim_identity, claim_footprint_hash, "expected_fault", first_rejection, "real_preview_release", "photo=false,release=false,active=[guard?.active],sealed=[guard?.sealed],next=[next_target?.type],allocation=[claim.secure_allocation_failure_reason]")
			apartment_task8_emit_event("unit_test", src.type, diagnostic_operation_id, "claim", claim_identity, claim_footprint_hash, "retained", first_rejection, "real_preview_release", "claim_retained=true")
	TEST_ASSERT(photo, "The real apartment preview must finish rendering and verified release: [failure_evidence.Join(", ")]; collateral=[collateral_attempts.Join(", ")].")
	TEST_ASSERT_EQUAL(retained_claim_count, 0, "Successful preview must not retain a new reservation or cleanup guard.")
	TEST_ASSERT_EQUAL(length(collateral_attempts), 0, "Normal preview cleanup must not attempt an unauthorized sibling deletion.")

/// Adds one deliberately sleeping post-ChangeTurf callback which raw-locs living onto the replacement coordinate.
/// Pool normalization must finish this callback before deciding whether the coordinate is reusable.
/datum/apartment_pool_late_living_injector
	var/turf/registered_turf
	var/mob/living/injected_living
	var/queue_count = 0
	var/callback_started_at
	var/callback_finished_at

/// An executable attack witness, not a new permission path: the helper is genuinely attached by render_step's
/// constructor, but its Destroy tries to spend its exact token on an exterior sibling.
/atom/movable/render_step/emissive_blocker/apartment_collateral_delete_probe
	var/atom/movable/collateral
	var/attack_armed = TRUE
	var/attack_attempted = FALSE

/atom/movable/render_step/emissive_blocker/apartment_collateral_delete_probe/Destroy(force)
	if(attack_armed && collateral)
		attack_attempted = TRUE
		qdel(collateral, force = TRUE)
	return ..()

/datum/unit_test/apartment_release_auxiliary_cannot_delete_sibling
	parent_type = /datum/unit_test/apartment_lifecycle

/datum/unit_test/apartment_release_auxiliary_cannot_delete_sibling/Run()
	var/datum/turf_reservation/condo/reservation = SSmapping.request_turf_block_reservation(3, 3, 1, reservation_type = /datum/turf_reservation/condo)
	TEST_ASSERT(reservation, "The auxiliary attack needs one exact real claim.")
	tracked_reservations |= reservation
	var/obj/machinery/door/window/door = allocate(/obj/machinery/door/window, reservation.bottom_left_turfs[1])
	qdel(door.em_block)
	var/atom/movable/render_step/emissive_blocker/apartment_collateral_delete_probe/helper = new(null, door)
	door.em_block = helper
	var/obj/item/pen/sibling = allocate(/obj/item/pen, run_loc_floor_top_right)
	helper.collateral = sibling
	var/list/frozen_union = reservation.reserved_turfs + reservation.cordon_turfs
	var/released = reservation.Release(TRUE)
	var/datum/apartment_living_arrival_barrier/guard = reservation.server_release_clear_guard
	helper.attack_armed = FALSE
	TEST_ASSERT(helper.attack_attempted, "The exact owned auxiliary must reach its actual Destroy callback.")
	TEST_ASSERT(!released && !QDELETED(sibling), "An auxiliary's exact token must never authorize its callback's exterior sibling deletion.")
	TEST_ASSERT(guard?.active && guard.violation_reason && reservation.quarantined \
		&& reservation.release_claim_is_intact(frozen_union), "Unauthorized auxiliary callbacks must retain the full claim and exact active recovery guard.")
	TEST_ASSERT(guard.recovery_only_delete_target == helper && !QDELETED(helper), "The cancelled auxiliary must remain exact recovery-only evidence, not a published success.")

/datum/apartment_pool_late_living_injector/New(turf/target, mob/living/living_target)
	. = ..()
	registered_turf = target
	injected_living = living_target
	RegisterSignal(registered_turf, COMSIG_TURF_CHANGE, PROC_REF(on_turf_change))

/datum/apartment_pool_late_living_injector/Destroy()
	UnregisterSignal(registered_turf, COMSIG_TURF_CHANGE)
	registered_turf = null
	injected_living = null
	return ..()

/datum/apartment_pool_late_living_injector/proc/on_turf_change(
	turf/source,
	path,
	list/new_baseturfs,
	flags,
	list/post_change_callbacks,
)
	SIGNAL_HANDLER
	if(source != registered_turf || queue_count)
		return
	queue_count++
	post_change_callbacks += CALLBACK(src, PROC_REF(insert_living_after_sleep))

/datum/apartment_pool_late_living_injector/proc/insert_living_after_sleep(turf/new_turf)
	callback_started_at = world.time
	sleep(1)
	if(injected_living && !QDELETED(injected_living))
		injected_living.loc = new_turf
	callback_finished_at = world.time

/// A later packet member poisons an already staged earlier member. Only the packet-wide final scan can detect this.
/datum/apartment_pool_later_member_mutator
	var/turf/registered_turf
	var/turf/earlier_turf
	var/queue_count = 0

/datum/apartment_pool_later_member_mutator/New(turf/later_turf, turf/earlier_turf)
	. = ..()
	registered_turf = later_turf
	src.earlier_turf = earlier_turf
	RegisterSignal(registered_turf, COMSIG_TURF_CHANGE, PROC_REF(on_turf_change))

/datum/apartment_pool_later_member_mutator/Destroy()
	UnregisterSignal(registered_turf, COMSIG_TURF_CHANGE)
	registered_turf = null
	earlier_turf = null
	return ..()

/datum/apartment_pool_later_member_mutator/proc/on_turf_change(
	turf/source,
	path,
	list/new_baseturfs,
	flags,
	list/post_change_callbacks,
)
	SIGNAL_HANDLER
	if(source != registered_turf || queue_count)
		return
	queue_count++
	post_change_callbacks += CALLBACK(src, PROC_REF(poison_earlier_member))

/datum/apartment_pool_later_member_mutator/proc/poison_earlier_member(turf/new_turf)
	if(earlier_turf)
		earlier_turf.density = TRUE

/// Removes the packet's registry entry after ChangeTurf. Missing authority must quarantine; a different owner must
/// not be overwritten.
/datum/apartment_pool_registry_remover
	var/turf/registered_turf
	var/queue_count = 0

/datum/apartment_pool_registry_remover/New(turf/target)
	. = ..()
	registered_turf = target
	RegisterSignal(registered_turf, COMSIG_TURF_CHANGE, PROC_REF(on_turf_change))

/datum/apartment_pool_registry_remover/Destroy()
	UnregisterSignal(registered_turf, COMSIG_TURF_CHANGE)
	registered_turf = null
	return ..()

/datum/apartment_pool_registry_remover/proc/on_turf_change(
	turf/source,
	path,
	list/new_baseturfs,
	flags,
	list/post_change_callbacks,
)
	SIGNAL_HANDLER
	if(source != registered_turf || queue_count)
		return
	queue_count++
	post_change_callbacks += CALLBACK(src, PROC_REF(remove_registry_entry))

/datum/apartment_pool_registry_remover/proc/remove_registry_entry(turf/new_turf)
	SSmapping.reservation_turfs_normalizing -= new_turf

/// A callback may compact the worker's current sequence while the yielded normalization still holds its head.
/datum/apartment_pool_pending_compactor
	parent_type = /datum/apartment_pool_registry_remover

/datum/apartment_pool_pending_compactor/remove_registry_entry(turf/new_turf)
	var/datum/reservation_pool_packet/packet = SSmapping.reservation_turfs_normalizing[new_turf]
	packet.pending_turfs.Cut()

/datum/apartment_pool_change_counter
	var/turf/registered_turf
	var/change_count = 0

/datum/apartment_pool_change_counter/New(turf/target)
	. = ..()
	registered_turf = target
	RegisterSignal(registered_turf, COMSIG_TURF_CHANGE, PROC_REF(on_turf_change))

/datum/apartment_pool_change_counter/Destroy()
	UnregisterSignal(registered_turf, COMSIG_TURF_CHANGE)
	registered_turf = null
	return ..()

/datum/apartment_pool_change_counter/proc/on_turf_change(datum/source)
	SIGNAL_HANDLER
	change_count++

/// Does not run SUBSYSTEM_DEF(mapping)'s global replacement New(); used only to exercise the extracted recovery
/// state transfer against isolated lists.
/datum/controller/subsystem/mapping/apartment_pool_recovery_fixture
	ss_flags = SS_NO_INIT | SS_NO_FIRE

/datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/New()
	return

/datum/unit_test/apartment_reservation_pool
	abstract_type = /datum/unit_test/apartment_reservation_pool
	var/list/turf/claimed_pool_turfs = list()
	var/list/datum/test_signal_handlers = list()
	var/list/mob/living/protected_living = list()
	var/list/datum/reservation_pool_packet/test_packets = list()
	var/list/datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/test_mapping_controllers = list()

/datum/unit_test/apartment_reservation_pool/proc/count_identity_occurrences(list/haystack, datum/needle)
	if(!islist(haystack))
		return 0
	var/count = 0
	for(var/entry as anything in haystack)
		if(entry == needle)
			count++
	return count

/// Claims canonical coordinates from the tail of one real reservation pool list. Restoring them in this same order
/// leaves allocator ordering unchanged and avoids mutating the unit-test room into reservation space.
/datum/unit_test/apartment_reservation_pool/proc/claim_pool_turfs(amount)
	var/area/world_area = GLOB.areas_by_type[world.area]
	for(var/z_key in SSmapping.unused_turfs)
		var/list/unused_on_z = SSmapping.unused_turfs[z_key]
		if(!islist(unused_on_z) || length(unused_on_z) < amount)
			continue
		var/list/turf/candidates = list()
		for(var/index in length(unused_on_z) to 1 step -1)
			var/turf/candidate = unused_on_z[index]
			var/list/world_turfs_on_z = world_area.turfs_by_zlevel[candidate.z]
			var/list/world_pending_removals = world_area.turfs_to_uncontain_by_zlevel[candidate.z]
			if(!reservation_turf_matches_canonical_physics(
				candidate,
				/turf/open/space,
				RESERVED_TURF_TYPE,
				world_area,
				UNUSED_RESERVATION_TURF,
				TRUE,
			) \
				|| SSmapping.used_turfs[candidate] \
				|| SSmapping.reservation_turfs_normalizing[candidate] \
				|| length(candidate.contents) \
				|| count_identity_occurrences(unused_on_z, candidate) != 1 \
				|| count_identity_occurrences(world_turfs_on_z, candidate) != 1 \
				|| count_identity_occurrences(world_pending_removals, candidate))
				continue
			candidates.Insert(1, candidate)
			if(length(candidates) == amount)
				break
		if(length(candidates) != amount)
			continue
		for(var/turf/candidate as anything in candidates)
			unused_on_z -= candidate
			candidate.turf_flags &= ~UNUSED_RESERVATION_TURF
		claimed_pool_turfs += candidates
		return candidates
	return null

/datum/unit_test/apartment_reservation_pool/proc/restore_pool_turf(turf/target)
	if(!target)
		return
	for(var/z_key in SSmapping.unused_turfs)
		var/list/unused_on_z = SSmapping.unused_turfs[z_key]
		if(islist(unused_on_z))
			unused_on_z -= target
	SSmapping.quarantined_reservation_turfs -= target
	SSmapping.reservation_turfs_normalizing -= target
	SSmapping.used_turfs -= target
	var/x = target.x
	var/y = target.y
	var/z = target.z
	var/static/datum/turf_empty_guard/reservation_pool_normalization/restore_guard = new
	var/turf/restored_turf = target.empty(RESERVED_TURF_TYPE, RESERVED_TURF_TYPE, null, TRUE, restore_guard)
	if(!restored_turf)
		SSmapping.quarantine_reservation_turf(target, "unit-test cleanup refused a guarded clear")
		return
	target = locate(x, y, z)
	if(canonicalize_reservation_turf_before_callbacks(target) != TRUE)
		SSmapping.quarantine_reservation_turf(target, "unit-test cleanup could not restore canonical reservation physics")
		return
	var/area/world_area = GLOB.areas_by_type[world.area]
	var/area/old_area = target.loc
	if(old_area != world_area)
		target.change_area(old_area, world_area)
	LISTASSERTLEN(world_area.turfs_by_zlevel, z, list())
	LISTASSERTLEN(world_area.turfs_to_uncontain_by_zlevel, z, list())
	world_area.turfs_to_uncontain_by_zlevel[z] -= target
	world_area.turfs_by_zlevel[z] -= target
	world_area.turfs_by_zlevel[z] += target
	target.turf_flags = UNUSED_RESERVATION_TURF
	target.blocks_air = TRUE
	SSair.remove_from_active(target)
	CALCULATE_ADJACENT_TURFS(target, KILL_EXCITED)
	LAZYINITLIST(SSmapping.unused_turfs["[z]"])
	SSmapping.unused_turfs["[z]"] += target

/datum/unit_test/apartment_reservation_pool/proc/wait_for_packets(list/datum/reservation_pool_packet/packets, timeout = 5 SECONDS)
	var/deadline = world.time + timeout
	while(world.time < deadline)
		var/all_complete = TRUE
		for(var/datum/reservation_pool_packet/packet as anything in packets)
			if(!packet.complete)
				all_complete = FALSE
				break
		if(all_complete)
			return TRUE
		sleep(1)
	return FALSE

/datum/unit_test/apartment_reservation_pool/proc/copy_recovery_state(
	datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/destination,
	datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/source,
)
	destination.unused_turfs = source.unused_turfs
	destination.used_turfs = source.used_turfs
	destination.quarantined_reservation_turfs = source.quarantined_reservation_turfs
	destination.lists_to_reserve = source.lists_to_reserve
	destination.reservation_turfs_normalizing = source.reservation_turfs_normalizing
	destination.active_reservation_pool_packet = source.active_reservation_pool_packet

/datum/unit_test/apartment_reservation_pool/Destroy()
	for(var/mob/living/living_target as anything in protected_living)
		if(living_target && !QDELETED(living_target) && (get_turf(living_target) in claimed_pool_turfs))
			living_target.forceMove(run_loc_floor_bottom_left)
	QDEL_LIST(test_signal_handlers)
	QDEL_LIST(test_packets)
	QDEL_LIST(test_mapping_controllers)
	for(var/turf/target as anything in claimed_pool_turfs)
		restore_pool_turf(target)
	claimed_pool_turfs = null
	protected_living = null
	return ..()

/datum/unit_test/apartment_pool_rejects_malformed_before_relocation
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_rejects_malformed_before_relocation/Run()
	var/list/fixtures = claim_pool_turfs(1)
	TEST_ASSERT_EQUAL(length(fixtures), 1, "Malformed ordinary-pool preparation needs a canonical coordinate.")
	var/turf/target = fixtures[1]
	var/area/world_area = target.loc
	var/area/misc/condo/source_area = new
	target.change_area(world_area, source_area)
	var/list/original_index = source_area.turfs_by_zlevel[target.z]
	source_area.turfs_by_zlevel[target.z] = "malformed source index"
	var/datum/reservation_pool_packet/packet = new(SSmapping, list(target), TRUE)
	SSmapping.prepare_reservation_pool_packet(packet)
	var/moved = target.loc != source_area
	var/rejected = !!packet.failures[target]
	var/preserved = source_area.turfs_by_zlevel[target.z] == "malformed source index"
	source_area.turfs_by_zlevel[target.z] = original_index
	SSmapping.abort_reservation_pool_packet(packet, "fixture cleanup")
	qdel(packet)
	if(target.loc != world_area)
		target.change_area(target.loc, world_area)
	qdel(source_area)
	TEST_ASSERT(rejected && !moved && preserved, "Ordinary normalization must quarantine malformed departing indexes before relocation and preserve the evidence.")

/datum/unit_test/apartment_cordon_rejects_malformed_destination
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_cordon_rejects_malformed_destination/Run()
	var/list/fixtures = claim_pool_turfs(1)
	TEST_ASSERT_EQUAL(length(fixtures), 1, "Malformed cordon preparation needs a canonical coordinate.")
	var/turf/target = fixtures[1]
	var/area/world_area = target.loc
	var/area/misc/cordon/destination = new
	var/datum/turf_reservation/condo/reservation = new
	target.turf_flags = RESERVATION_TURF
	SSmapping.used_turfs[target] = reservation
	var/list/initial_states = list()
	initial_states[target] = list("area" = world_area, "type" = target.type)
	var/list/plan = list("expected_cordon" = list(target), "initial_states_by_turf" = initial_states)
	LISTASSERTLEN(destination.turfs_by_zlevel, target.z, null)
	destination.turfs_by_zlevel[target.z] = "malformed destination index"
	var/result
	var/raised = FALSE
	try
		result = reservation.prepare_secure_allocation_cordon_area(plan, destination)
	catch(var/exception/error)
		raised = !isnull(error)
	var/moved = target.loc != world_area
	var/preserved = destination.turfs_by_zlevel[target.z] == "malformed destination index"
	destination.turfs_by_zlevel[target.z] = list()
	if(target.loc != world_area)
		target.change_area(target.loc, world_area)
	SSmapping.used_turfs -= target
	qdel(reservation)
	qdel(destination)
	TEST_ASSERT(!result && !raised && !moved && preserved, "Cordon preflight must reject malformed destination state before mutation, not runtime or invent an empty index.")

/datum/unit_test/apartment_pool_worker_quarantines_failed_coordinate
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_worker_quarantines_failed_coordinate/Run()
	var/list/turf/fixtures = claim_pool_turfs(2)
	TEST_ASSERT_EQUAL(length(fixtures), 2, "The reservation pool must expose two canonical test coordinates.")
	if(length(fixtures) != 2)
		return
	var/turf/failed_turf = fixtures[1]
	var/turf/healthy_turf = fixtures[2]
	var/mob/living/carbon/human/consistent/failed_turf_living = allocate(/mob/living/carbon/human/consistent, failed_turf)
	protected_living += failed_turf_living
	failed_turf.blocks_air = FALSE
	SSair.active_turfs |= failed_turf
	var/list/source_packet = list(failed_turf, healthy_turf)

	var/awaited_result = SSmapping.reserve_turfs(source_packet, await = TRUE)

	var/list/failed_pool = SSmapping.unused_turfs["[failed_turf.z]"]
	var/list/healthy_pool = SSmapping.unused_turfs["[healthy_turf.z]"]
	TEST_ASSERT(awaited_result != TRUE, "An awaited packet must report aggregate failure when one coordinate is quarantined.")
	TEST_ASSERT(!length(source_packet), "Packet completion must consume the compatibility input list exactly once.")
	TEST_ASSERT(!QDELETED(failed_turf_living) && failed_turf_living.loc == failed_turf, "The guarded pre-clear failure must not delete living.")
	TEST_ASSERT(failed_turf in SSmapping.quarantined_reservation_turfs, "A failed coordinate must retain explicit quarantine evidence.")
	TEST_ASSERT(!(failed_turf in failed_pool) && !(failed_turf.turf_flags & (RESERVATION_TURF | UNUSED_RESERVATION_TURF)), "A failed coordinate must be unlisted with both allocator flags cleared.")
	TEST_ASSERT_EQUAL(failed_turf.blocks_air, TRUE, "A pre-clear quarantine must remain atmos-isolated.")
	TEST_ASSERT(!(failed_turf in SSair.active_turfs), "A quarantined pre-clear failure must be removed from active atmos processing.")
	TEST_ASSERT(healthy_turf in healthy_pool, "A failed packet member must not prevent an independently valid sibling from returning to the pool.")
	TEST_ASSERT(reservation_turf_matches_canonical_physics(healthy_turf, /turf/open/space, RESERVED_TURF_TYPE, GLOB.areas_by_type[world.area], UNUSED_RESERVATION_TURF, TRUE), "The healthy packet member must publish only in canonical reusable state.")


/datum/unit_test/apartment_pool_waits_for_late_change_callback
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_waits_for_late_change_callback/Run()
	var/list/turf/fixtures = claim_pool_turfs(1)
	TEST_ASSERT_EQUAL(length(fixtures), 1, "The reservation pool must expose one canonical test coordinate.")
	if(length(fixtures) != 1)
		return
	var/turf/target = fixtures[1]
	target = target.ChangeTurf(/turf/open/floor/plating, RESERVED_TURF_TYPE)
	var/mob/living/carbon/human/consistent/injected_living = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	protected_living += injected_living
	var/datum/apartment_pool_late_living_injector/injector = new(target, injected_living)
	test_signal_handlers += injector
	var/list/source_packet = list(target)

	var/normalization_result = SSmapping.reserve_turfs(source_packet, await = TRUE)
	var/callback_finished_before_return = injector.callback_finished_at && injected_living.loc == target

	TEST_ASSERT_EQUAL(injector.queue_count, 1, "The fixture must queue exactly one sleeping post-change callback.")
	TEST_ASSERT(callback_finished_before_return, "Awaited normalization must not return before its post-change callback finishes.")
	TEST_ASSERT(normalization_result != TRUE, "Living inserted by a post-change callback must reject normalization.")
	TEST_ASSERT(!QDELETED(injected_living) && injected_living.loc == target, "Rejected late-arriving living must survive on the quarantined coordinate.")
	TEST_ASSERT(target in SSmapping.quarantined_reservation_turfs, "A callback-poisoned coordinate must retain quarantine evidence.")
	TEST_ASSERT(!(target.turf_flags & (RESERVATION_TURF | UNUSED_RESERVATION_TURF)) && target.blocks_air == TRUE, "A callback-poisoned coordinate must be unallocatable and atmos-isolated.")


/datum/unit_test/apartment_pool_revalidates_earlier_staged_member
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_revalidates_earlier_staged_member/Run()
	var/list/turf/fixtures = claim_pool_turfs(2)
	TEST_ASSERT_EQUAL(length(fixtures), 2, "The reservation pool must expose two canonical test coordinates.")
	if(length(fixtures) != 2)
		return
	var/turf/earlier_turf = fixtures[1]
	var/turf/later_turf = fixtures[2]
	var/datum/apartment_pool_later_member_mutator/mutator = new(later_turf, earlier_turf)
	test_signal_handlers += mutator
	var/list/source_packet = list(earlier_turf, later_turf)

	var/normalization_result = SSmapping.reserve_turfs(source_packet, await = TRUE)

	TEST_ASSERT_EQUAL(mutator.queue_count, 1, "The later member must run its deliberate mutation callback exactly once.")
	TEST_ASSERT(normalization_result != TRUE, "Packet result must report a later callback poisoning an earlier staged member.")
	TEST_ASSERT_EQUAL(earlier_turf.density, TRUE, "Final rejection must preserve the callback mutation as quarantine evidence rather than silently repairing it.")
	TEST_ASSERT(earlier_turf in SSmapping.quarantined_reservation_turfs, "The poisoned earlier member must be quarantined.")
	TEST_ASSERT(!(earlier_turf.turf_flags & (RESERVATION_TURF | UNUSED_RESERVATION_TURF)), "The poisoned earlier member must have both allocator flags cleared.")
	TEST_ASSERT(later_turf in SSmapping.unused_turfs["[later_turf.z]"], "The independently valid later member must still publish.")


/datum/unit_test/apartment_pool_canonicalizes_duplicate_input_and_area_index
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_canonicalizes_duplicate_input_and_area_index/Run()
	var/list/turf/fixtures = claim_pool_turfs(1)
	TEST_ASSERT_EQUAL(length(fixtures), 1, "The reservation pool must expose one canonical test coordinate.")
	if(length(fixtures) != 1)
		return
	var/turf/target = fixtures[1]
	var/area/world_area = GLOB.areas_by_type[world.area]
	var/list/world_index = world_area.turfs_by_zlevel[target.z]
	var/list/world_pending_removals = world_area.turfs_to_uncontain_by_zlevel[target.z]
	world_index += target
	world_index += target
	world_pending_removals += target
	world_pending_removals += target
	SSmapping.quarantined_reservation_turfs[target] = "historical quarantine evidence"
	var/datum/apartment_pool_change_counter/counter = new(target)
	test_signal_handlers += counter
	var/list/source_packet = list(target, target)

	var/normalization_result = SSmapping.reserve_turfs(source_packet, await = TRUE)
	var/list/unused_on_z = SSmapping.unused_turfs["[target.z]"]

	TEST_ASSERT_EQUAL(normalization_result, TRUE, "Current packet success must not be poisoned by historical quarantine evidence.")
	TEST_ASSERT_EQUAL(counter.change_count, 1, "Duplicate input identities must be frozen and normalized only once.")
	TEST_ASSERT_EQUAL(count_identity_occurrences(world_index, target), 1, "Preparation must collapse duplicate world-area index membership exactly once.")
	TEST_ASSERT_EQUAL(count_identity_occurrences(world_pending_removals, target), 0, "Preparation must cancel every stale world-area pending removal.")
	TEST_ASSERT_EQUAL(count_identity_occurrences(unused_on_z, target), 1, "A deduplicated successful packet must publish exactly one allocator entry.")
	TEST_ASSERT(!(target in SSmapping.quarantined_reservation_turfs), "Successful current normalization must clear historical quarantine evidence for that coordinate.")


/datum/unit_test/apartment_pool_queue_removes_exact_completed_head
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_queue_removes_exact_completed_head/Run()
	var/queue_deadline = world.time + 5 SECONDS
	while(length(SSmapping.lists_to_reserve) && world.time < queue_deadline)
		sleep(1)
	TEST_ASSERT(!length(SSmapping.lists_to_reserve), "The queue-removal fixture requires an idle reservation worker.")
	if(length(SSmapping.lists_to_reserve))
		return
	var/list/turf/fixtures = claim_pool_turfs(2)
	TEST_ASSERT_EQUAL(length(fixtures), 2, "The reservation pool must expose two canonical test coordinates.")
	if(length(fixtures) != 2)
		return
	var/list/first_source = list(fixtures[1])
	var/list/second_source = list(fixtures[2])
	var/datum/reservation_pool_packet/first_packet = new(SSmapping, first_source, TRUE)
	var/datum/reservation_pool_packet/second_packet = new(SSmapping, second_source, TRUE)
	test_packets += first_packet
	test_packets += second_packet
	SSmapping.lists_to_reserve += first_packet
	SSmapping.lists_to_reserve += second_packet

	var/completed = wait_for_packets(list(first_packet, second_packet))

	TEST_ASSERT(completed, "Both queued packet datums must reach explicit completion.")
	TEST_ASSERT(first_packet.result == TRUE && second_packet.result == TRUE, "Both canonical queue-head packets must report exact TRUE.")
	TEST_ASSERT(!SSmapping.lists_to_reserve.Find(first_packet) && !SSmapping.lists_to_reserve.Find(second_packet), "Cut(1, 2) must remove each exact completed queue head without leaving a spin entry.")
	TEST_ASSERT(!length(first_source) && !length(second_source), "Each completed packet must consume only its own compatibility input list.")


/datum/unit_test/apartment_pool_missing_registry_fails_closed
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_missing_registry_fails_closed/Run()
	var/list/turf/fixtures = claim_pool_turfs(1)
	TEST_ASSERT_EQUAL(length(fixtures), 1, "The reservation pool must expose one canonical test coordinate.")
	if(length(fixtures) != 1)
		return
	var/turf/target = fixtures[1]
	var/datum/apartment_pool_registry_remover/remover = new(target)
	test_signal_handlers += remover
	var/list/source_packet = list(target)

	var/normalization_result = SSmapping.reserve_turfs(source_packet, await = TRUE)

	TEST_ASSERT_EQUAL(remover.queue_count, 1, "The fixture must remove the live normalization registry entry exactly once.")
	TEST_ASSERT(normalization_result != TRUE, "A missing registry entry after callbacks must fail the awaited packet.")
	TEST_ASSERT(!SSmapping.reservation_turfs_normalizing[target], "The removed registry entry must not be silently recreated after callbacks.")
	TEST_ASSERT(target in SSmapping.quarantined_reservation_turfs, "An unowned frozen coordinate with missing authority must retain quarantine evidence.")
	TEST_ASSERT(!(target.turf_flags & (RESERVATION_TURF | UNUSED_RESERVATION_TURF)) && target.blocks_air == TRUE, "Registry-loss quarantine must clear both allocator flags while preserving atmos isolation.")

/datum/unit_test/apartment_pool_compacted_pending_fails_closed
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_compacted_pending_fails_closed/Run()
	var/list/turf/fixtures = claim_pool_turfs(1)
	TEST_ASSERT_EQUAL(length(fixtures), 1, "The compaction test requires a canonical pool coordinate.")
	var/turf/target = fixtures[1]
	var/datum/apartment_pool_pending_compactor/compactor = new(target)
	test_signal_handlers += compactor
	var/list/source_packet = list(target)
	var/datum/reservation_pool_packet/packet = new(SSmapping, source_packet, TRUE)
	test_packets += packet
	SSmapping.lists_to_reserve += packet
	TEST_ASSERT(wait_for_packets(list(packet)), "A compacted pending list must complete fail-closed rather than runtime and strand its waiter.")
	TEST_ASSERT(packet.result != TRUE && !length(source_packet), "The failed packet must wake its compatibility waiter exactly once.")
	TEST_ASSERT(target in SSmapping.quarantined_reservation_turfs, "The exact failed coordinate must remain quarantined.")


/datum/unit_test/apartment_pool_recovery_preserves_or_aborts_exact_state
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_recovery_preserves_or_aborts_exact_state/Run()
	var/list/turf/fixtures = claim_pool_turfs(2)
	TEST_ASSERT_EQUAL(length(fixtures), 2, "The reservation pool must expose two canonical test coordinates.")
	if(length(fixtures) != 2)
		return
	var/turf/pending_turf = fixtures[1]
	var/turf/old_quarantine_turf = fixtures[2]
	var/datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/old_mapping = new
	var/datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/recovered_mapping = new
	var/datum/controller/subsystem/mapping/apartment_pool_recovery_fixture/active_recovery_mapping = new
	test_mapping_controllers += old_mapping
	test_mapping_controllers += recovered_mapping
	test_mapping_controllers += active_recovery_mapping
	old_mapping.unused_turfs = list()
	old_mapping.used_turfs = list()
	old_mapping.quarantined_reservation_turfs = list()
	old_mapping.reservation_turfs_normalizing = list()
	old_mapping.lists_to_reserve = list()
	old_mapping.quarantined_reservation_turfs[old_quarantine_turf] = "older unrelated quarantine"
	var/list/source_packet = list(pending_turf)
	var/datum/reservation_pool_packet/packet = new(old_mapping, source_packet, TRUE)
	test_packets += packet
	packet.prepared = TRUE
	packet.pending_turfs += pending_turf
	old_mapping.reservation_turfs_normalizing[pending_turf] = packet
	old_mapping.lists_to_reserve += packet
	pending_turf.turf_flags = RESERVATION_TURF

	copy_recovery_state(recovered_mapping, old_mapping)
	var/coherent_recovery_result = recovered_mapping.recover_reservation_pool_state(old_mapping)
	var/coherent_state_preserved = coherent_recovery_result == TRUE \
		&& packet.controller == recovered_mapping \
		&& !packet.complete \
		&& recovered_mapping.lists_to_reserve[1] == packet \
		&& recovered_mapping.reservation_turfs_normalizing[pending_turf] == packet
	var/old_evidence_preserved = recovered_mapping.quarantined_reservation_turfs[old_quarantine_turf] == "older unrelated quarantine"

	recovered_mapping.active_reservation_pool_packet = packet
	packet.active_turf = pending_turf
	copy_recovery_state(active_recovery_mapping, recovered_mapping)
	var/active_recovery_result = active_recovery_mapping.recover_reservation_pool_state(recovered_mapping)

	TEST_ASSERT(coherent_state_preserved, "Recover must rebind a coherent idle packet and its exact normalizing registry without replaying work.")
	TEST_ASSERT(old_evidence_preserved, "Recover must preserve unrelated historical quarantine evidence.")
	TEST_ASSERT_EQUAL(active_recovery_result, TRUE, "Recovery must handle an in-flight packet through explicit fail-closed cancellation.")
	TEST_ASSERT(packet.complete && packet.result != TRUE && !length(source_packet), "An in-flight packet cannot be replayed after recovery and must complete FALSE for its waiter.")
	TEST_ASSERT(!active_recovery_mapping.reservation_turfs_normalizing[pending_turf] && !length(active_recovery_mapping.lists_to_reserve), "Recovery cancellation must remove only the exact packet registry and queue entry.")
	TEST_ASSERT(pending_turf in active_recovery_mapping.quarantined_reservation_turfs, "The exact unowned in-flight coordinate must retain recovery quarantine evidence.")
	TEST_ASSERT(!(pending_turf.turf_flags & (RESERVATION_TURF | UNUSED_RESERVATION_TURF)) && pending_turf.blocks_air == TRUE, "Recovery quarantine must remain unallocatable and atmos-isolated.")


/datum/unit_test/apartment_pool_packet_destroy_fails_closed_without_deleting_living
	parent_type = /datum/unit_test/apartment_reservation_pool

/datum/unit_test/apartment_pool_packet_destroy_fails_closed_without_deleting_living/Run()
	var/list/turf/fixtures = claim_pool_turfs(1)
	TEST_ASSERT_EQUAL(length(fixtures), 1, "The reservation pool must expose one canonical test coordinate.")
	if(length(fixtures) != 1)
		return
	var/turf/target = fixtures[1]
	var/list/source_packet = list(target)
	var/datum/reservation_pool_packet/packet = new(SSmapping, source_packet, TRUE)
	test_packets += packet
	var/prepared = SSmapping.prepare_reservation_pool_packet(packet)
	var/mob/living/carbon/human/consistent/protected_mob = allocate(/mob/living/carbon/human/consistent, target)
	protected_living += protected_mob

	qdel(packet)

	TEST_ASSERT_EQUAL(prepared, TRUE, "The teardown fixture must reach the pending registered state before packet destruction.")
	TEST_ASSERT(QDELETED(packet), "The explicitly destroyed packet datum must complete deletion.")
	TEST_ASSERT(!QDELETED(protected_mob) && protected_mob.loc == target, "Incomplete packet destruction must never clear or delete living.")
	TEST_ASSERT(!length(source_packet), "Fail-closed packet destruction must wake compatibility/await state by consuming its source list.")
	TEST_ASSERT(!SSmapping.reservation_turfs_normalizing[target], "Packet destruction must remove its exact pending registry entry.")
	TEST_ASSERT(target in SSmapping.quarantined_reservation_turfs, "Packet destruction must retain explicit evidence for its unowned pending coordinate.")
	TEST_ASSERT(!(target.turf_flags & (RESERVATION_TURF | UNUSED_RESERVATION_TURF)) && target.blocks_air == TRUE, "Destroyed packet state must remain unallocatable and atmos-isolated.")
