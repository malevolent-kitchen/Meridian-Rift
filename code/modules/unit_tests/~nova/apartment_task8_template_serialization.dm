/// Shared observation state for the yielding template fixtures below. Two different template instances deliberately
/// share one probe so the tests can distinguish a per-template lock from an unnecessarily global one.
/datum/apartment_template_load_concurrency_probe
	var/active_loads = 0
	var/max_active_loads = 0

/datum/apartment_template_load_concurrency_probe/proc/enter_load()
	active_loads++
	max_active_loads = max(max_active_loads, active_loads)

/datum/apartment_template_load_concurrency_probe/proc/exit_load()
	active_loads--

/// A map-free template whose load yields at a deterministic point while reading and writing the exact mutable state
/// owned by load_condo_template(). This keeps the test focused on wrapper isolation rather than DMM parsing.
/datum/map_template/apartment_template_serialization_test
	width = 1
	height = 1
	keep_cached_map = TRUE
	var/datum/apartment_template_load_concurrency_probe/concurrency_probe
	var/list/delays_by_call = list()
	var/list/observed_before_yield = list()
	var/list/observed_after_yield = list()
	var/call_count = 0
	var/delete_after_first_load = FALSE

/datum/map_template/apartment_template_serialization_test/New()
	. = ..()
	cached_map = new /datum/parsed_map()
	// /datum/parsed_map/Destroy() owns these lists even when the fixture has no backing map file.
	cached_map.parsed_bounds = list()
	cached_map.bounds = list()

/datum/map_template/apartment_template_serialization_test/Destroy()
	QDEL_NULL(cached_map)
	concurrency_probe = null
	return ..()

/datum/map_template/apartment_template_serialization_test/proc/capture_wrapper_state()
	var/list/observation = list()
	observation["extra_changeturf_flags"] = extra_changeturf_flags
	observation["skip_same_type_turfs"] = skip_same_type_turfs
	observation["returns_created_atoms"] = returns_created_atoms
	observation["created_atoms"] = created_atoms
	observation["loaded_areas"] = cached_map?.loaded_areas
	return observation

/datum/map_template/apartment_template_serialization_test/load(turf/target, centered = FALSE)
	if(!target)
		return null
	var/call_index = ++call_count
	var/list/result_bounds = list(target.x, target.y, target.z, target.x, target.y, target.z)
	concurrency_probe?.enter_load()
	observed_before_yield[call_index] = capture_wrapper_state()
	var/load_delay = delays_by_call[call_index]
	if(load_delay)
		sleep(load_delay)
	observed_after_yield[call_index] = capture_wrapper_state()
	if(cached_map?.loaded_areas)
		cached_map.loaded_areas["call_[call_index]"] = TRUE
	if(returns_created_atoms)
		created_atoms += "created_[call_index]"
	concurrency_probe?.exit_load()
	if(delete_after_first_load && call_index == 1)
		qdel(src)
	return result_bounds

/datum/unit_test/apartment_template_load_serialization
	abstract_type = /datum/unit_test/apartment_template_load_serialization
	var/second_call_done = FALSE
	var/list/second_call_bounds
	var/list/second_call_created_atoms

/datum/unit_test/apartment_template_load_serialization/proc/run_second_load(
	datum/map_template/apartment_template_serialization_test/template,
	turf/target,
	skip_same_type,
	trusted_apartment_turf_change,
)
	sleep(1)
	second_call_created_atoms = list()
	second_call_bounds = load_condo_template(
		template,
		target,
		skip_same_type = skip_same_type,
		created_atoms = second_call_created_atoms,
		trusted_apartment_turf_change = trusted_apartment_turf_change,
	)
	second_call_done = TRUE

/datum/unit_test/apartment_template_load_serialization/proc/wait_for_second_load()
	var/deadline = world.time + 5 SECONDS
	UNTIL(second_call_done || world.time >= deadline)
	return second_call_done

/datum/unit_test/apartment_same_template_loads_are_serialized
	parent_type = /datum/unit_test/apartment_template_load_serialization

/datum/unit_test/apartment_same_template_loads_are_serialized/Run()
	var/datum/apartment_template_load_concurrency_probe/probe = allocate(/datum/apartment_template_load_concurrency_probe)
	var/datum/map_template/apartment_template_serialization_test/template = allocate(/datum/map_template/apartment_template_serialization_test)
	template.concurrency_probe = probe
	template.delays_by_call = list(3, 1)

	var/original_extra_changeturf_flags = CHANGETURF_IGNORE_AIR
	var/original_skip_same_type_turfs = TRUE
	var/original_returns_created_atoms = FALSE
	var/list/original_created_atoms = list("preexisting-created")
	var/list/original_loaded_areas = list("preexisting-area" = TRUE)
	template.extra_changeturf_flags = original_extra_changeturf_flags
	template.skip_same_type_turfs = original_skip_same_type_turfs
	template.returns_created_atoms = original_returns_created_atoms
	template.created_atoms = original_created_atoms
	template.cached_map.loaded_areas = original_loaded_areas

	var/list/first_call_created_atoms = list()
	INVOKE_ASYNC(src, TYPE_PROC_REF(/datum/unit_test/apartment_template_load_serialization, run_second_load), template, run_loc_floor_top_right, TRUE, TRUE)
	var/list/first_call_bounds = load_condo_template(
		template,
		run_loc_floor_bottom_left,
		skip_same_type = FALSE,
		created_atoms = first_call_created_atoms,
		trusted_apartment_turf_change = FALSE,
	)
	var/second_finished = wait_for_second_load()

	var/list/first_before = template.observed_before_yield[1]
	var/list/first_after = template.observed_after_yield[1]
	var/list/second_before = template.observed_before_yield[2]
	var/list/second_after = template.observed_after_yield[2]
	var/first_expected_flags = CHANGETURF_INHERIT_MOUNTS
	var/second_expected_flags = CHANGETURF_INHERIT_MOUNTS | CHANGETURF_IGNORE_APARTMENT_SHELL

	TEST_ASSERT(first_call_bounds && second_finished && second_call_bounds, "Both queued loads of one live template must complete.")
	TEST_ASSERT_EQUAL(probe.max_active_loads, 1, "Two loads of the exact same cached template must never overlap across the yielding load boundary.")
	TEST_ASSERT(first_before && first_after \
		&& first_before["extra_changeturf_flags"] == first_expected_flags \
		&& first_after["extra_changeturf_flags"] == first_expected_flags \
		&& !first_before["skip_same_type_turfs"] \
		&& !first_after["skip_same_type_turfs"], "The first call must retain only its own turf-change configuration across the yield.")
	TEST_ASSERT(second_before && second_after \
		&& second_before["extra_changeturf_flags"] == second_expected_flags \
		&& second_after["extra_changeturf_flags"] == second_expected_flags \
		&& second_before["skip_same_type_turfs"] \
		&& second_after["skip_same_type_turfs"], "The queued call must observe only its own turf-change configuration after acquiring the template.")
	TEST_ASSERT(deep_compare_list(first_call_created_atoms, list("created_1")), "The first caller must receive only atoms recorded by its own template load.")
	TEST_ASSERT(deep_compare_list(second_call_created_atoms, list("created_2")), "The queued caller must receive only atoms recorded by its own template load.")
	TEST_ASSERT(template.extra_changeturf_flags == original_extra_changeturf_flags \
		&& template.skip_same_type_turfs == original_skip_same_type_turfs \
		&& template.returns_created_atoms == original_returns_created_atoms, "The wrapper must restore every preexisting scalar template option after both calls.")
	TEST_ASSERT(template.created_atoms == original_created_atoms \
		&& deep_compare_list(template.created_atoms, list("preexisting-created")), "The wrapper must restore the exact preexisting created_atoms list and its contents.")
	TEST_ASSERT(template.cached_map.loaded_areas == original_loaded_areas \
		&& deep_compare_list(template.cached_map.loaded_areas, list("preexisting-area" = TRUE)), "The wrapper must restore the exact preexisting cached area list and its contents.")

/datum/unit_test/apartment_different_template_loads_can_overlap
	parent_type = /datum/unit_test/apartment_template_load_serialization

/datum/unit_test/apartment_different_template_loads_can_overlap/Run()
	var/datum/apartment_template_load_concurrency_probe/probe = allocate(/datum/apartment_template_load_concurrency_probe)
	var/datum/map_template/apartment_template_serialization_test/first_template = allocate(/datum/map_template/apartment_template_serialization_test)
	var/datum/map_template/apartment_template_serialization_test/second_template = allocate(/datum/map_template/apartment_template_serialization_test)
	first_template.concurrency_probe = probe
	second_template.concurrency_probe = probe
	first_template.delays_by_call = list(3)
	second_template.delays_by_call = list(1)

	var/list/first_created_atoms = list()
	INVOKE_ASYNC(src, TYPE_PROC_REF(/datum/unit_test/apartment_template_load_serialization, run_second_load), second_template, run_loc_floor_top_right, TRUE, TRUE)
	var/list/first_bounds = load_condo_template(first_template, run_loc_floor_bottom_left, created_atoms = first_created_atoms)
	var/second_finished = wait_for_second_load()

	TEST_ASSERT(first_bounds && second_finished && second_call_bounds, "Both independent template loads must complete.")
	TEST_ASSERT_EQUAL(probe.max_active_loads, 2, "The serialization boundary must be per exact template instance, not a global apartment-loader lock.")
	TEST_ASSERT(deep_compare_list(first_created_atoms, list("created_1")), "The first independent template must return its own created atom marker.")
	TEST_ASSERT(deep_compare_list(second_call_created_atoms, list("created_1")), "The second independent template must return its own created atom marker.")

/datum/unit_test/apartment_serialized_condo_load_can_preserve_existing_turf_options
	parent_type = /datum/unit_test/apartment_template_load_serialization

/datum/unit_test/apartment_serialized_condo_load_can_preserve_existing_turf_options/Run()
	var/datum/apartment_template_load_concurrency_probe/probe = allocate(/datum/apartment_template_load_concurrency_probe)
	var/datum/map_template/apartment_template_serialization_test/template = allocate(/datum/map_template/apartment_template_serialization_test)
	template.concurrency_probe = probe
	var/original_extra_changeturf_flags = CHANGETURF_IGNORE_AIR
	var/original_skip_same_type_turfs = TRUE
	template.extra_changeturf_flags = original_extra_changeturf_flags
	template.skip_same_type_turfs = original_skip_same_type_turfs

	var/list/bounds = load_condo_template(
		template,
		run_loc_floor_bottom_left,
		apply_apartment_turf_change_options = FALSE,
	)
	var/list/observed_before = template.observed_before_yield[1]
	var/list/observed_after = template.observed_after_yield[1]

	TEST_ASSERT(bounds && observed_before && observed_after, "The serialized legacy-condo mode must still invoke and complete the template load.")
	TEST_ASSERT(observed_before["extra_changeturf_flags"] == original_extra_changeturf_flags \
		&& observed_after["extra_changeturf_flags"] == original_extra_changeturf_flags \
		&& observed_before["skip_same_type_turfs"] == original_skip_same_type_turfs \
		&& observed_after["skip_same_type_turfs"] == original_skip_same_type_turfs, "Legacy condo callers must retain the exact turf-change options their former direct load used.")
	TEST_ASSERT(template.extra_changeturf_flags == original_extra_changeturf_flags \
		&& template.skip_same_type_turfs == original_skip_same_type_turfs, "The serialized legacy-condo mode must restore the exact preexisting turf options after loading.")

/datum/unit_test/apartment_queued_template_load_revalidates_template
	parent_type = /datum/unit_test/apartment_template_load_serialization

/datum/unit_test/apartment_queued_template_load_revalidates_template/Run()
	var/datum/apartment_template_load_concurrency_probe/probe = allocate(/datum/apartment_template_load_concurrency_probe)
	var/datum/map_template/apartment_template_serialization_test/template = allocate(/datum/map_template/apartment_template_serialization_test)
	template.concurrency_probe = probe
	template.delays_by_call = list(3, 3)
	template.delete_after_first_load = TRUE

	var/list/first_created_atoms = list()
	INVOKE_ASYNC(src, TYPE_PROC_REF(/datum/unit_test/apartment_template_load_serialization, run_second_load), template, run_loc_floor_top_right, TRUE, TRUE)
	var/list/first_bounds = load_condo_template(template, run_loc_floor_bottom_left, created_atoms = first_created_atoms)
	var/second_finished = wait_for_second_load()

	TEST_ASSERT(first_bounds && second_finished, "The first load and the queued caller must both return after template deletion.")
	TEST_ASSERT(QDELETED(template), "The fixture's first load must delete the shared template before releasing its queued caller.")
	TEST_ASSERT_NULL(second_call_bounds, "A queued call must reject a template which was deleted while it waited for the lock.")
	TEST_ASSERT_EQUAL(template.call_count, 1, "Post-wait template rejection must happen before invoking the deleted template again.")

/obj/apartment_initializeatoms_collector_probe/inner

/obj/apartment_initializeatoms_collector_probe/outer
	var/obj/apartment_initializeatoms_collector_probe/inner/nested_atom
	var/list/nested_atoms_to_return

/obj/apartment_initializeatoms_collector_probe/outer/Initialize(mapload)
	. = ..()
	nested_atoms_to_return = list()
	var/nested_source = "[REF(src)] nested InitializeAtoms collector probe"
	SSatoms.map_loader_begin(nested_source)
	nested_atom = new /obj/apartment_initializeatoms_collector_probe/inner
	SSatoms.map_loader_stop(nested_source)
	SSatoms.InitializeAtoms(list(nested_atom), nested_atoms_to_return)

/datum/unit_test/apartment_initializeatoms_nested_collector_isolation/Run()
	var/list/outer_atoms_to_return = list()
	var/outer_source = "[REF(src)] outer InitializeAtoms collector probe"
	SSatoms.map_loader_begin(outer_source)
	var/obj/apartment_initializeatoms_collector_probe/outer/outer_atom = new
	SSatoms.map_loader_stop(outer_source)

	SSatoms.InitializeAtoms(list(outer_atom), outer_atoms_to_return)
	var/obj/apartment_initializeatoms_collector_probe/inner/inner_atom = outer_atom.nested_atom
	var/list/inner_atoms_to_return = outer_atom.nested_atoms_to_return
	var/outer_collector_isolated = length(outer_atoms_to_return) == 1 && outer_atoms_to_return[1] == outer_atom
	var/inner_collector_isolated = length(inner_atoms_to_return) == 1 && inner_atoms_to_return[1] == inner_atom

	qdel(inner_atom)
	qdel(outer_atom)

	TEST_ASSERT(outer_collector_isolated, "The outer InitializeAtoms call must return only the atom initialized by its own collector.")
	TEST_ASSERT(inner_collector_isolated, "The reentrant InitializeAtoms call must return only the atom initialized by its own collector.")
