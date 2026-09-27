// Guarded turf clearing is apartment-owned. The overridable root proc leaves the TG implementation untouched.
/turf/empty(turf_type = /turf/open/space, baseturf_type, list/ignore_typecache, flags, datum/turf_empty_guard/clear_guard)
	if(clear_guard)
		return empty_apartment_guarded(turf_type, baseturf_type, ignore_typecache, flags, clear_guard)
	return ..(turf_type, baseturf_type, ignore_typecache, flags)

/datum/turf_empty_guard

/// Runs once with the frozen deepest-first deletion graph before guarded turf clearing mutates anything.
/datum/turf_empty_guard/proc/prepare_turf(turf/target_turf, list/deletion_targets, list/auxiliary_owners)
	return TRUE

/// Owns one exact deletion attempt. Returning anything except TRUE aborts before the turf itself is replaced.
/datum/turf_empty_guard/proc/delete_target(turf/target_turf, atom/movable/target)
	qdel(target, force = TRUE)
	return QDELETED(target) ? TRUE : FALSE

/// Runs after every target was accepted and deleted, but before ChangeTurf().
/datum/turf_empty_guard/proc/finish_turf(turf/target_turf, list/deletion_targets)
	return TRUE

/// Restores any engine-owned carryover state after ChangeTurf() has completed, but before its deferred callbacks
/// can observe or mutate the replacement. Returning anything except exact TRUE aborts the guarded clear.
/datum/turf_empty_guard/proc/canonicalize_replacement_before_callbacks(turf/replacement)
	return TRUE

/// Verifies one complete, immutable footprint before a caller publishes ownership or starts clearing it. Ordinary
/// guards have no cross-coordinate state; apartment guards override this with their sealed living-arrival barrier.
/datum/turf_empty_guard/proc/footprint_is_ready(list/turf/expected_footprint)
	return TRUE

/// Opt-in provenance boundary for guarded apartment/district allocation and release. The generic guard deliberately
/// cannot authorize those transactions even though it remains source-compatible for ordinary guarded turf work.
/datum/turf_empty_guard/proc/is_secure_transaction_authority(list/turf/expected_footprint)
	return FALSE

/// Ends a successful guarded transaction without invoking qdel callbacks. Security-sensitive callers dispose the
/// now-inactive guard only after their final owner/claim compare. Generic guards are not safe retirement authority.
/datum/turf_empty_guard/proc/retire_after_success(list/turf/expected_footprint)
	return FALSE

/// Adds one guarded empty() target after every recursively contained target. A loc cycle is invalid rather than
/// permitting a partial or ambiguously ordered clear.
/turf/proc/append_guarded_empty_target(atom/movable/target, list/allowed_lookup, list/visit_state, list/deletion_targets, list/auxiliary_owners, datum/apartment_living_arrival_barrier/clear_guard)
	var/current_state = visit_state[target]
	if(current_state == 2)
		return TRUE
	if(current_state == 1)
		return FALSE
	visit_state[target] = 1
	var/preserve_dependencies = FALSE
	if(istype(clear_guard, /datum/apartment_failed_load_cleanup_barrier))
		var/datum/apartment_failed_load_cleanup_barrier/cleanup_guard = clear_guard
		preserve_dependencies = !isnull(cleanup_guard.preserved_target_locs[target])
	if(islist(auxiliary_owners) && !preserve_dependencies)
		var/list/dependencies = apartment_clear_owned_auxiliaries(target)
		if(!islist(dependencies))
			return FALSE
		for(var/atom/movable/dependency as anything in dependencies)
			// Admit only exact empty helpers (or a paired, in-footprint filler). No callback gains deletion authority.
			if(!dependency || QDELETED(dependency) \
				|| !apartment_clear_auxiliary_location_is_owned(target, dependency, clear_guard.guarded_turf_lookup) \
				|| (auxiliary_owners[dependency] && auxiliary_owners[dependency] != target))
				return FALSE
			auxiliary_owners[dependency] = target
			allowed_lookup[dependency] = TRUE
			if(!append_guarded_empty_target(dependency, allowed_lookup, visit_state, deletion_targets, auxiliary_owners, clear_guard))
				return FALSE
	for(var/atom/movable/child as anything in target.contents)
		if(!allowed_lookup[child])
			continue
		if(!append_guarded_empty_target(child, allowed_lookup, visit_state, deletion_targets, auxiliary_owners, clear_guard))
			return FALSE
	visit_state[target] = 2
	deletion_targets += target
	return TRUE

/turf/proc/empty_apartment_guarded(turf_type=/turf/open/space, baseturf_type, list/ignore_typecache, flags, datum/turf_empty_guard/clear_guard)
	// Remove all atoms except observers, landmarks, docking ports
	var/static/list/ignored_atoms = typecacheof(list(/mob/dead, /obj/effect/landmark, /obj/docking_port))
	var/list/allowed_contents = typecache_filter_list_reverse(get_all_contents_ignoring(ignore_typecache), ignored_atoms)
	allowed_contents -= src
	if(!clear_guard)
		for(var/i in 1 to allowed_contents.len)
			var/thing = allowed_contents[i]
			qdel(thing, force=TRUE)
	else
		var/datum/apartment_living_arrival_barrier/apartment_guard
		if(istype(clear_guard, /datum/apartment_living_arrival_barrier))
			apartment_guard = clear_guard
			var/list/primary_contents = list()
			for(var/atom/movable/observed as anything in allowed_contents)
				if(get_turf(observed) == src)
					primary_contents += observed
				else if(!apartment_clear_is_owned_overlap(observed, src, apartment_guard.guarded_turf_lookup))
					return FALSE
			allowed_contents = primary_contents
		var/list/allowed_lookup = list()
		for(var/atom/movable/allowed_target as anything in allowed_contents)
			allowed_lookup[allowed_target] = TRUE
		var/list/visit_state = list()
		var/list/deletion_targets = list()
		var/list/auxiliary_owners = apartment_guard ? list() : null
		for(var/atom/movable/allowed_target as anything in allowed_contents)
			if(!append_guarded_empty_target(allowed_target, allowed_lookup, visit_state, deletion_targets, auxiliary_owners, apartment_guard))
				return FALSE
		var/list/frozen_targets = deletion_targets.Copy()
		if(clear_guard.prepare_turf(src, frozen_targets.Copy(), auxiliary_owners) != TRUE)
			return FALSE
		for(var/atom/movable/target as anything in frozen_targets)
			if(QDELETED(target) || clear_guard.delete_target(src, target) != TRUE)
				return FALSE
		if(clear_guard.finish_turf(src, frozen_targets.Copy()) != TRUE)
			return FALSE

	if(turf_type)
		// The exact deletion phase for a neighboring mount has not necessarily run yet. Preserve its existing
		// attachment through the wall replacement; never invoke collateral deconstruction outside that phase.
		flags |= CHANGETURF_INHERIT_MOUNTS
		// Guarded reservation work must not let COMSIG_TURF_CHANGE's nominally post-change work outlive the
		// transaction which validates this coordinate. The ordinary path supplies no list and retains ChangeTurf's
		// historical InvokeAsync behavior.
		var/list/deferred_post_change_callbacks = clear_guard ? list() : null
		var/turf/new_turf = ChangeTurf(turf_type, baseturf_type, flags, deferred_post_change_callbacks)
		if(clear_guard && !new_turf)
			return FALSE
		if(clear_guard)
			if(clear_guard.canonicalize_replacement_before_callbacks(new_turf) != TRUE)
				return FALSE
			var/guarded_blocks_air = new_turf.blocks_air
			// Do not return to the reservation's exact postcondition checks until every callback has settled.
			for(var/datum/callback/callback as anything in deferred_post_change_callbacks)
				callback.Invoke(new_turf)
			if(new_turf.blocks_air != guarded_blocks_air)
				// Reject the callback mutation, but first restore the pre-callback isolation contract so the failed,
				// still-withheld coordinate cannot join atmos while its owner moves it into recovery.
				new_turf.blocks_air = guarded_blocks_air
				SSair.remove_from_active(new_turf)
				CALCULATE_ADJACENT_TURFS(new_turf, KILL_EXCITED)
				return FALSE
		SSair.remove_from_active(new_turf)
		CALCULATE_ADJACENT_TURFS(new_turf, KILL_EXCITED)
		if(clear_guard)
			return new_turf
	if(clear_guard)
		return TRUE

/// Multi-tile enumeration is not ownership. Defer an overlapping root and its descendants only when its exact
/// primary belongs to this same frozen transaction; an exterior primary still fails closed before mutation.
/proc/apartment_clear_is_owned_overlap(atom/movable/target, turf/observed_turf, list/footprint_lookup)
	var/atom/movable/root = target
	var/list/visited = list()
	while(ismovable(root?.loc))
		if(visited[root])
			return FALSE
		visited[root] = TRUE
		root = root.loc
	return root && isobj(root) && is_multi_tile_object(root) && isturf(root.loc) \
		&& root.loc != observed_turf && footprint_lookup[root.loc] == TRUE && (root in observed_turf.contents)

/// Private per-coordinate normalization may still observe a multi-tile primary due later in the same clear.
/// The complete union verifier remains strict and runs only after every primary phase, before pool publication.
/proc/apartment_clear_has_only_owned_overlap_residue(turf/target, list/footprint_lookup)
	var/static/list/ignored_atoms = typecacheof(list(/mob/dead, /obj/effect/landmark, /obj/docking_port))
	for(var/atom/movable/remaining as anything in target.get_all_contents())
		if(remaining == target || ignored_atoms[remaining.type])
			continue
		if(isliving(remaining) || !apartment_clear_is_owned_overlap(remaining, target, footprint_lookup))
			return FALSE
	return TRUE

/// The finite light-middleman owners in the executable. This is cleanup ownership, not an item save adapter:
/// persistence continues to use each instance's get_save_vars(). No vars reflection or listener invocation occurs.
/proc/apartment_clear_light_middleman(atom/movable/owner)
	if(istype(owner, /obj/item/weldingtool))
		var/obj/item/weldingtool/tool = owner
		return tool.middleman
	if(istype(owner, /obj/item/lighter))
		var/obj/item/lighter/lighter = owner
		return lighter.middleman
	if(istype(owner, /obj/item/flashlight/flare))
		var/obj/item/flashlight/flare/flare = owner
		return flare.middleman
	if(istype(owner, /obj/item/flashlight/lantern/heretic))
		var/obj/item/flashlight/lantern/heretic/lantern = owner
		return lantern.middleman
	if(istype(owner, /obj/structure/life_candle))
		var/obj/structure/life_candle/candle = owner
		return candle.middleman
	if(istype(owner, /obj/machinery/minimap_table))
		var/obj/machinery/minimap_table/table = owner
		return table.middleman
	if(istype(owner, /obj/effect/particle_effect/sparks))
		var/obj/effect/particle_effect/sparks/sparks = owner
		return sparks.middleman
	return null

/// Read-only inventory of the actual references Destroy/QDELETING will consume. Unknown dependencies still fail
/// closed at the unchanged exact-qdel barrier; they are never inferred from arbitrary callback descendants.
/proc/apartment_clear_owned_auxiliaries(atom/movable/owner)
	if(!owner || QDELETED(owner))
		return null
	var/list/dependencies = list()
	if(owner.em_block && !QDELETED(owner.em_block))
		dependencies += owner.em_block
	// Immersion is a shared turf element, but its QDELETING listener consumes one exact relay per owner.
	// Inventory that relay only: the shared element and every other subscriber remain outside the deletion graph.
	var/qdel_listeners = owner._listen_lookup?[COMSIG_QDELETING]
	var/list/listeners = islist(qdel_listeners) ? qdel_listeners : list(qdel_listeners)
	for(var/datum/element/immerse/immersion in listeners)
		if(immersion._signal_procs?[owner]?[COMSIG_QDELETING] != TYPE_PROC_REF(/datum/element/immerse, on_movable_qdel))
			continue
		var/atom/movable/immerse_mask/mask = immersion.generated_visual_overlays[owner]
		if(!mask || QDELETED(mask))
			continue
		if(!istype(mask) || !(mask in owner.vis_contents))
			return null
		dependencies |= mask
	var/datum/component/shell/shell = owner.GetComponent(/datum/component/shell)
	if(shell && !QDELETED(shell))
		if(shell.parent != owner || !islist(shell.unremovable_circuit_components))
			return null
		for(var/entry as anything in shell.unremovable_circuit_components)
			if(!istype(entry, /obj/item/circuit_component))
				return null
			var/obj/item/circuit_component/component = entry
			// Attached circuit children already enter through containment; only the constructor's detached helpers
			// need this additional ownership edge. Foreign physical components never gain a deletion capability.
			if(!QDELETED(component) && isnull(component.loc))
				dependencies += component
	var/datum/component/usb_port/usb_port = owner.GetComponent(/datum/component/usb_port)
	if(usb_port && !QDELETED(usb_port))
		if(usb_port.parent != owner || (!isnull(usb_port.circuit_components) && !islist(usb_port.circuit_components)))
			return null
		for(var/entry as anything in usb_port.circuit_components)
			if(!istype(entry, /obj/item/circuit_component))
				return null
			var/obj/item/circuit_component/component = entry
			if(!QDELETED(component) && isnull(component.loc))
				dependencies += component
	var/datum/component/golem_food/golem_food = owner.GetComponent(/datum/component/golem_food)
	if(golem_food && !QDELETED(golem_food))
		if(golem_food.parent != owner)
			return null
		var/obj/item/food/golem_food/snack = golem_food.golem_snack
		if(snack && !QDELETED(snack))
			if(snack.owner != owner)
				return null
			dependencies += snack
	if(istype(owner, /obj/machinery/microwave))
		var/obj/machinery/microwave/microwave = owner
		if(microwave.cell && !QDELETED(microwave.cell) && isnull(microwave.cell.loc))
			dependencies += microwave.cell
	if(istype(owner, /obj/item/food/grown))
		var/obj/item/food/grown/produce = owner
		if(istype(produce.seed) && !QDELETED(produce.seed))
			dependencies += produce.seed
	if(istype(owner, /obj/item/grown))
		var/obj/item/grown/plant = owner
		if(istype(plant.seed) && !QDELETED(plant.seed))
			dependencies += plant.seed
	if(istype(owner, /obj/structure/closet))
		var/obj/structure/closet/closet = owner
		if(closet.door_obj && !QDELETED(closet.door_obj))
			dependencies += closet.door_obj
	if(istype(owner, /obj/structure/necropolis_gate))
		var/obj/structure/necropolis_gate/gate = owner
		if(gate.sight_blocker && !QDELETED(gate.sight_blocker))
			dependencies += gate.sight_blocker
	if(istype(owner, /obj/structure/wall_torch))
		var/obj/structure/wall_torch/torch = owner
		// TRUE is the mapped lazy sentinel. It is retired by the committed prepare hook below rather than
		// materialized by wall_torch.Destroy(). A real child is admitted only as this exact contained edge.
		if(torch.mounted_torch != TRUE && torch.mounted_torch && !QDELETED(torch.mounted_torch))
			dependencies += torch.mounted_torch
	var/datum/component/aquarium_content/aquarium_content = owner.GetComponent(/datum/component/aquarium_content)
	if(aquarium_content && !QDELETED(aquarium_content))
		if(aquarium_content.parent != owner)
			return null
		if(aquarium_content.vc_obj && !QDELETED(aquarium_content.vc_obj))
			dependencies += aquarium_content.vc_obj
	var/datum/light_middleman/middleman = apartment_clear_light_middleman(owner)
	if(middleman && !QDELETED(middleman))
		if(middleman.parent != owner)
			return null
		if(middleman.primary_intercept && !QDELETED(middleman.primary_intercept))
			dependencies += middleman.primary_intercept
		if(middleman.cone_intercept && !QDELETED(middleman.cone_intercept))
			dependencies += middleman.cone_intercept
	if(istype(owner, /obj/machinery/computer/security))
		var/obj/machinery/computer/security/console = owner
		if(console.cam_screen && !QDELETED(console.cam_screen))
			dependencies += console.cam_screen
	if(istype(owner, /atom/movable/screen/map_view/camera))
		var/atom/movable/screen/map_view/camera/camera = owner
		if(camera.cam_background && !QDELETED(camera.cam_background))
			dependencies += camera.cam_background
	if(istype(owner, /obj/machinery/door))
		var/obj/machinery/door/door = owner
		if(door.filler && !QDELETED(door.filler))
			dependencies += door.filler
	return dependencies

/// Nullspace helpers have no physical contents. The two audited physical helpers must match their constructor's
/// exact ownership field and configured neighboring turf inside the already sealed footprint.
/proc/apartment_clear_auxiliary_location_is_owned(atom/movable/owner, atom/movable/target, list/footprint_lookup)
	if(!owner || !target || length(target.contents))
		return FALSE
	if(istype(target, /atom/movable/immerse_mask))
		return isnull(target.loc) || target.loc == owner
	if(istype(target, /obj/structure/fluff/airlock_filler))
		if(!istype(owner, /obj/machinery/door))
			return FALSE
		var/obj/machinery/door/door = owner
		var/obj/structure/fluff/airlock_filler/filler = target
		return door.multi_tile && door.filler == filler && filler.filled_airlock == door \
			&& isturf(filler.loc) && footprint_lookup?[filler.loc] == TRUE \
			&& filler.loc == get_step(door, door.get_adjusted_dir(door.dir))
	if(istype(owner, /obj/structure/necropolis_gate))
		var/obj/structure/necropolis_gate/gate = owner
		if(gate.sight_blocker != target || !istype(target, /obj/structure/opacity_blocker) \
			|| !isturf(target.loc) || footprint_lookup?[target.loc] != TRUE \
			|| !isnum(gate.sight_blocker_distance) || gate.sight_blocker_distance < 0 \
			|| gate.sight_blocker_distance != round(gate.sight_blocker_distance) \
			|| gate.sight_blocker_distance > length(footprint_lookup))
			return FALSE
		var/turf/expected_location = get_turf(gate)
		for(var/step_index = 1; step_index <= gate.sight_blocker_distance; step_index++)
			expected_location = get_step(expected_location, NORTH)
		return target.loc == expected_location
	if(istype(owner, /obj/structure/wall_torch))
		var/obj/structure/wall_torch/torch = owner
		return torch.mounted_torch == target && target.loc == torch
	return isnull(target.loc)

/// Mapped wall torches use TRUE as a lazy child sentinel. Once this exact target list is committed, retire that
/// sentinel (or the exact contained child signal) before qdel starts so Destroy cannot create a late movable.
/// Ordinary gameplay still uses wall_torch.Destroy()/drop_torch() unchanged because this hook is only called by the
/// apartment-owned guarded clear.
/proc/apartment_clear_prepare_wall_torches(list/deletion_targets, list/target_lookup)
	if(!islist(deletion_targets) || !islist(target_lookup))
		return FALSE
	for(var/obj/structure/wall_torch/torch in deletion_targets)
		if(!torch || QDELETED(torch) || !torch.mounted_torch)
			continue
		if(torch.mounted_torch == TRUE)
			continue
		var/obj/item/flashlight/flare/torch/child = torch.mounted_torch
		if(QDELETED(child) || child.loc != torch || !target_lookup[child])
			return FALSE
	for(var/obj/structure/wall_torch/torch in deletion_targets)
		if(!torch || QDELETED(torch) || !torch.mounted_torch)
			continue
		if(torch.mounted_torch != TRUE)
			torch.UnregisterSignal(torch.mounted_torch, COMSIG_QDELETING)
		torch.mounted_torch = null
		torch.burning = FALSE
		torch.set_light(0)
	return TRUE

/// Freeze callback-capable reflection/range bookkeeping for an exact reflecting owner before its Destroy chain.
/// The watched movables are not granted deletion authority; only their callbacks are retired, while the component's
/// own holder/sprites remain ordinary contained descendants in the frozen deletion graph.
/proc/apartment_clear_prepare_reflection_component(atom/movable/owner, list/target_lookup)
	if(!owner || QDELETED(owner) || !islist(target_lookup))
		return FALSE
	var/datum/component/reflection/reflection = owner.GetComponent(/datum/component/reflection)
	if(!reflection || QDELETED(reflection) || reflection.parent != owner || !reflection.reflection_holder \
		|| QDELETED(reflection.reflection_holder) || reflection.reflection_holder.loc != owner \
		|| !target_lookup[reflection.reflection_holder] || (!isnull(reflection.reflected_movables) && !islist(reflection.reflected_movables)))
		return FALSE
	// Reflection owns its range listener; the reflecting atom is only its tracked target.
	var/datum/component/connect_range/range_component = reflection.GetComponent(/datum/component/connect_range)
	if(!range_component || QDELETED(range_component) || range_component.parent != reflection \
		|| range_component.tracked != owner || !islist(range_component.connections))
		return FALSE
	for(var/atom/movable/watched as anything in reflection.reflected_movables)
		if(!watched || QDELETED(watched))
			return FALSE
		var/obj/effect/abstract/sprite = reflection.reflected_movables[watched]
		if(sprite && (QDELETED(sprite) || sprite.loc != owner || !target_lookup[sprite]))
			return FALSE
	// set_tracked(null) removes the connect-range turf/container callbacks without destroying any watched movable.
	range_component.set_tracked(null)
	for(var/atom/movable/watched as anything in reflection.reflected_movables)
		reflection.UnregisterSignal(watched, reflection.check_reflect_signals)
		reflection.UnregisterSignal(watched, COMSIG_QDELETING)
	return TRUE

/// Shared particle holders are registry-owned, never exclusive auxiliaries. Before a committed owner deletion,
/// detach only the exact burning/acid subscriber and retire its bookkeeping so its later component Destroy cannot
/// decrement another user's pool. The registry and all unrelated subscribers remain untouched.
/proc/apartment_clear_shared_particle_subscription_is_valid(atom/movable/owner, particle_type)
	if(!owner || !particle_type)
		return FALSE
	var/particle_key = "[particle_type]_[isitem(owner)]"
	var/list/pool = GLOB.shared_particles?[particle_key]
	if(!islist(pool) || length(pool) != 2 || !islist(pool[1]) || !isnum(pool[2]) || pool[2] <= 0)
		return FALSE
	for(var/obj/effect/abstract/shared_particle_holder/holder as anything in pool[1])
		if(holder && holder in owner.vis_contents)
			return TRUE
	return FALSE

/proc/apartment_clear_prepare_shared_particle_subscribers(list/deletion_targets)
	SHOULD_NOT_SLEEP(TRUE)
	if(!islist(deletion_targets))
		return FALSE
	var/list/subscribers_by_key = list()
	for(var/atom/movable/owner as anything in deletion_targets)
		var/datum/component/burning/burning = owner.GetComponent(/datum/component/burning)
		var/datum/component/acid/acid = owner.GetComponent(/datum/component/acid)
		if(burning?.particle_type)
			if(!apartment_clear_shared_particle_subscription_is_valid(owner, burning.particle_type))
				return FALSE
			var/burning_key = "[burning.particle_type]_[isitem(owner)]"
			var/list/burning_users = subscribers_by_key[burning_key]
			if(!burning_users)
				burning_users = list()
				subscribers_by_key[burning_key] = burning_users
			var/list/burning_components = burning_users[owner]
			if(!burning_components)
				burning_components = list()
				burning_users[owner] = burning_components
			burning_components |= burning
		if(acid?.particle_type)
			if(!apartment_clear_shared_particle_subscription_is_valid(owner, acid.particle_type))
				return FALSE
			var/acid_key = "[acid.particle_type]_[isitem(owner)]"
			var/list/acid_users = subscribers_by_key[acid_key]
			if(!acid_users)
				acid_users = list()
				subscribers_by_key[acid_key] = acid_users
			var/list/acid_components = acid_users[owner]
			if(!acid_components)
				acid_components = list()
				acid_users[owner] = acid_components
			acid_components |= acid
	// All validation, including one decrement per exact owner/key subscription and pool shape, completes before the
	// first detach. A malformed later pool therefore cannot leave a partially detached clear transaction.
	for(var/particle_key in subscribers_by_key)
		var/list/users = subscribers_by_key[particle_key]
		var/list/pool = GLOB.shared_particles?[particle_key]
		if(!islist(users) || !length(users) || !islist(pool) || length(pool) != 2 \
			|| !islist(pool[1]) || !isnum(pool[2]) || pool[2] < length(users))
			return FALSE
	for(var/particle_key in subscribers_by_key)
		var/list/users = subscribers_by_key[particle_key]
		for(var/atom/movable/owner as anything in users)
			var/list/pre_pool = GLOB.shared_particles?[particle_key]
			var/pre_count = islist(pre_pool) && isnum(pre_pool[2]) ? pre_pool[2] : -1
			owner.remove_shared_particles(particle_key, FALSE)
			var/list/post_owner_pool = GLOB.shared_particles?[particle_key]
			if(!islist(pre_pool) || pre_count <= 0 || !islist(post_owner_pool) || post_owner_pool[2] != pre_count - 1)
				return FALSE
			var/list/components = users[owner]
			for(var/datum/component/burning/burning_component in components)
				burning_component.particle_type = null
			for(var/datum/component/acid/acid_component in components)
				acid_component.particle_type = null
		var/list/pool = GLOB.shared_particles?[particle_key]
		if(!islist(pool) || length(pool) != 2 || !islist(pool[1]) || !isnum(pool[2]) || pool[2] < 0)
			return FALSE
		if(pool[2] == 0)
			// The registry owns zero-user holders. Do not leave a stale pool/count for the next owner, and do not
			// qdel a holder while an external subscriber is still represented by a positive count.
			var/list/empty_pool_holders = pool[1]
			QDEL_LIST(empty_pool_holders)
			GLOB.shared_particles -= particle_key
	return TRUE

/// Authenticate every exact owner edge back to a physical target in this prepared phase. A field swap, relocated
/// helper, missing owner, or cycle cannot turn an arbitrary nullspace object into a deletion capability.
/proc/apartment_clear_target_matches_turf(atom/movable/target, turf/expected_turf, list/auxiliary_owners, list/target_lookup, list/footprint_lookup)
	if(!target || !expected_turf)
		return FALSE
	var/atom/movable/current = target
	var/list/visited = list()
	while(auxiliary_owners?[current])
		var/atom/movable/owner = auxiliary_owners[current]
		if(visited[current] || !target_lookup[owner] \
			|| !apartment_clear_auxiliary_location_is_owned(owner, current, footprint_lookup) \
			|| !(current in apartment_clear_owned_auxiliaries(owner)))
			return FALSE
		visited[current] = TRUE
		current = owner
	return get_turf(current) == expected_turf

/// Machinery.Exited deconstructs its parent when a component leaves. Detach only the exact atom parts already
/// present in the sealed deletion plan, after validating every machine, before the first component can enter qdel.
/// Non-atom stock-part datums remain owned by clear_components() in the ordinary machinery Destroy chain.
/proc/apartment_clear_detach_machine_components(list/deletion_targets, list/target_lookup)
	for(var/obj/machinery/machine in deletion_targets)
		if(!isnull(machine.component_parts) && !islist(machine.component_parts))
			return FALSE
		for(var/atom/movable/part in machine.component_parts)
			if(!QDELETED(part) && (part.loc != machine || !target_lookup[part]))
				return FALSE
		var/datum/component/stove/stove = machine.GetComponent(/datum/component/stove)
		if(stove && (QDELETED(stove) || stove.parent != machine \
			|| (stove.container && !QDELETED(stove.container) \
				&& (stove.container.loc != machine || !target_lookup[stove.container]))))
			return FALSE
	for(var/obj/machinery/machine in deletion_targets)
		// atom.Destroy clears the pot's reagents before moveToNullspace invokes this Exited listener. Its
		// ordinary removal path is no longer valid once both exact identities are committed to deletion.
		var/datum/component/stove/stove = machine.GetComponent(/datum/component/stove)
		stove?.UnregisterSignal(machine, COMSIG_ATOM_EXITED)
		if(!islist(machine.component_parts))
			continue
		var/list/remaining_parts = machine.component_parts.Copy()
		for(var/atom/movable/part in machine.component_parts)
			if(part == machine.circuit)
				machine.circuit = null
			remaining_parts -= part
		machine.component_parts = remaining_parts
	return TRUE

/// Object supports notify atom_mounted before Destroy: a table can deconstruct a telescreen on the next turf.
/// Retire only the exact known bookkeeping component whose support is in this phase and whose parent remains
/// inside the sealed clear. The mounted object itself still requires its own exact deletion phase. No callback
/// receives permission to qdel a sibling, and apartment shell-protection components are never detached here.
/proc/apartment_clear_detach_doomed_supports(list/target_lookup, datum/apartment_living_arrival_barrier/clear_guard)
	var/list/pending_mounts = list()
	for(var/turf/current_turf as anything in clear_guard.guarded_turf_lookup)
		for(var/obj/mounted in current_turf.contents)
			if(mounted.loc != current_turf || QDELETED(mounted))
				continue
			var/datum/component/atom_mounted/mount = mounted.GetComponent(/datum/component/atom_mounted)
			if(!mount || !target_lookup[mount.hanging_support_atom])
				continue
			if(mount.type != /datum/component/atom_mounted || mount.parent != mounted || QDELETED(mount))
				return FALSE
			if(istype(clear_guard, /datum/apartment_failed_load_cleanup_barrier))
				var/datum/apartment_failed_load_cleanup_barrier/cleanup_guard = clear_guard
				if(!isnull(cleanup_guard.preserved_target_locs[mounted]))
					return FALSE
			pending_mounts += mount
	for(var/datum/component/atom_mounted/mount as anything in pending_mounts)
		// This exact component's Destroy only unregisters support signals and its parent bookkeeping.
		qdel(mount)
		if(!QDELETED(mount))
			return FALSE
	return TRUE
