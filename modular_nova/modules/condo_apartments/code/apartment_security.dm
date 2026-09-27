/// Intrinsic bottom layer for every editable apartment floor coordinate.
/turf/open/floor/plating/apartment_structural
	name = "structural apartment plating"
	desc = "The permanent structural floor of an apartment unit. Decorative flooring can be installed above it."
	resistance_flags = INDESTRUCTIBLE | FIRE_PROOF | ACID_PROOF | LAVA_PROOF
	attachment_holes = FALSE
	upgradable = FALSE

/turf/open/floor/plating/apartment_structural/break_tile()
	return

/turf/open/floor/plating/apartment_structural/burn_tile()
	return

/turf/open/floor/plating/apartment_structural/rcd_vals(mob/user, obj/item/construction/rcd/the_rcd)
	if(the_rcd.mode == RCD_STRUCTURE)
		return ..()
	return FALSE

/// Coordinate-owned layout authority for one loaded apartment generation.
/datum/apartment_layout_policy
	var/datum/weakref/container_ref
	var/load_generation
	var/list/classification_by_turf = list()
	var/list/governed_turfs = list()
	var/list/added_resistance_by_turf = list()
	var/list/resistance_type_by_turf = list()
	var/list/finish_dirty_signals_by_turf = list()

/datum/apartment_layout_policy/New(container, load_generation)
	container_ref = container ? WEAKREF(container) : null
	src.load_generation = load_generation

/datum/apartment_layout_policy/Destroy()
	for(var/turf/governed as anything in governed_turfs)
		var/list/finish_dirty_signals = finish_dirty_signals_by_turf[governed]
		if(length(finish_dirty_signals))
			UnregisterSignal(governed, finish_dirty_signals)
		UnregisterSignal(governed, list(COMSIG_PREQDELETED, COMSIG_TURF_PRE_CHANGE, COMSIG_TURF_PRE_TILE_PLACEMENT, COMSIG_TURF_CHANGE))
		var/added_resistance = added_resistance_by_turf[governed]
		if(added_resistance && governed.type == resistance_type_by_turf[governed])
			governed.resistance_flags &= ~added_resistance
		if(SSapartments?.layout_policy_by_turf?[governed] == src)
			SSapartments.layout_policy_by_turf -= governed
	classification_by_turf = null
	governed_turfs = null
	added_resistance_by_turf = null
	resistance_type_by_turf = null
	finish_dirty_signals_by_turf = null
	return ..()

/datum/apartment_layout_policy/proc/capture(list/turfs)
	if(!length(turfs))
		return FALSE
	var/list/pending_classifications = list()
	for(var/turf/target as anything in turfs)
		var/classification = SSapartments.persistence_policy.classify_template_turf(target.type)
		if(!classification)
			return FALSE
		pending_classifications[target] = classification

	for(var/turf/target as anything in pending_classifications)
		var/classification = pending_classifications[target]
		if(classification == APARTMENT_OFFSET_FINISHABLE_FLOOR)
			target = normalize_structural_floor(target)
			if(!target)
				return FALSE
		classification_by_turf[target] = classification
		governed_turfs += target
		SSapartments.layout_policy_by_turf[target] = src
		RegisterSignal(target, COMSIG_PREQDELETED, PROC_REF(on_pre_delete))
		RegisterSignal(target, COMSIG_TURF_PRE_CHANGE, PROC_REF(on_pre_change))
		RegisterSignal(target, COMSIG_TURF_PRE_TILE_PLACEMENT, PROC_REF(on_pre_tile_placement))
		RegisterSignal(target, COMSIG_TURF_CHANGE, PROC_REF(on_turf_change))
		refresh_finish_dirty_signals(target)
		if(classification == APARTMENT_OFFSET_IMMUTABLE_SHELL)
			var/required_resistance = INDESTRUCTIBLE | FIRE_PROOF | ACID_PROOF | LAVA_PROOF
			var/added_resistance = required_resistance & ~target.resistance_flags
			added_resistance_by_turf[target] = added_resistance
			resistance_type_by_turf[target] = target.type
			target.resistance_flags |= required_resistance
	return validate_structural_floors()

/// Transfer only the resistance contribution still owned by the outgoing policy at surviving coordinates.
/datum/apartment_layout_policy/proc/inherit_resistance_ownership(datum/apartment_layout_policy/old_policy)
	for(var/turf/target as anything in governed_turfs)
		if(classification_by_turf[target] != APARTMENT_OFFSET_IMMUTABLE_SHELL \
			|| target.type != old_policy.resistance_type_by_turf[target])
			continue
		added_resistance_by_turf[target] |= old_policy.added_resistance_by_turf[target]
		old_policy.added_resistance_by_turf -= target
		old_policy.resistance_type_by_turf -= target

/// ChangeTurf owns ordinary turf disposal while changing_turf is set. Direct player qdel is never that handoff.
/datum/apartment_layout_policy/proc/on_pre_delete(turf/source, force)
	SIGNAL_HANDLER
	if(force || !source.changing_turf)
		return TRUE

/datum/apartment_layout_policy/proc/normalize_structural_floor(turf/target)
	if(target.type == /turf/open/floor/plating)
		target = target.ChangeTurf(
			/turf/open/floor/plating/apartment_structural,
			list(/turf/open/floor/plating/apartment_structural),
			CHANGETURF_INHERIT_AIR | CHANGETURF_INHERIT_MOUNTS | CHANGETURF_IGNORE_APARTMENT_SHELL,
		)
	if(!target)
		return null
	target.baseturfs = string_list(list(/turf/open/floor/plating/apartment_structural))
	return target

/datum/apartment_layout_policy/proc/prospective_bottom(turf/source, list/new_baseturfs)
	var/prospective_baseturfs = isnull(new_baseturfs) ? source.baseturfs : new_baseturfs
	if(islist(prospective_baseturfs))
		return prospective_baseturfs[1]
	return prospective_baseturfs

/datum/apartment_layout_policy/proc/validate_turf_change(turf/source, path, list/new_baseturfs, flags)
	// Only audited lifecycle/restore callers can set this flag. They must remain able to replace a protected
	// coordinate while unload_in_progress keeps every untrusted path frozen around a yielding physical handoff.
	if(flags & CHANGETURF_IGNORE_APARTMENT_SHELL)
		return TRUE
	var/container = container_ref?.resolve()
	if(container && SSapartments.is_apartment_unload_in_progress(container))
		return FALSE
	var/classification = classification_by_turf[source]
	if(classification == APARTMENT_OFFSET_IMMUTABLE_SHELL)
		return FALSE
	if(classification != APARTMENT_OFFSET_FINISHABLE_FLOOR || (flags & CHANGETURF_SKIP))
		return FALSE
	if(path != /turf/open/floor/plating/apartment_structural && !SSapartments.persistence_policy.get_finish_adapter(path))
		return FALSE
	return prospective_bottom(source, new_baseturfs) == /turf/open/floor/plating/apartment_structural

/datum/apartment_layout_policy/proc/on_pre_change(turf/source, path, list/new_baseturfs, flags)
	SIGNAL_HANDLER
	if(!validate_turf_change(source, path, new_baseturfs, flags))
		return COMPONENT_BLOCK_TURF_CHANGE

/datum/apartment_layout_policy/proc/on_pre_tile_placement(turf/source, turf/placed_turf_path, mob/user, finish_dir = SOUTH)
	SIGNAL_HANDLER
	var/container = container_ref?.resolve()
	if(container && SSapartments.is_apartment_unload_in_progress(container))
		if(user)
			user.balloon_alert(user, "the apartment is unloading")
		return COMPONENT_BLOCK_TILE_PLACEMENT
	var/area/misc/condo/unit_area = get_area(source)
	if(istype(unit_area) && !isnull(unit_area.owner_ckey))
		var/datum/apartment_snapshot/projected = SSapartments.capture_apartment_snapshot(unit_area.owner_ckey, unit_area.owner_slot_index, container, prospective_finish = source, finish_type = placed_turf_path, finish_dir = finish_dir)
		if(!projected)
			if(user)
				user.balloon_alert(user, "the apartment cannot persist that finish")
			return COMPONENT_BLOCK_TILE_PLACEMENT
		qdel(projected)
	if(classification_by_turf[source] != APARTMENT_OFFSET_FINISHABLE_FLOOR || !SSapartments.persistence_policy.get_finish_adapter(placed_turf_path))
		if(user)
			user.balloon_alert(user, "that flooring is not approved here")
		return COMPONENT_BLOCK_TILE_PLACEMENT

/// ChangeTurf emits this only after its no-op fast path and supplies a post-change callback list. Rejected changes
/// never reach here, while trusted restore/repair explicitly opts out through CHANGETURF_IGNORE_APARTMENT_SHELL.
/datum/apartment_layout_policy/proc/on_turf_change(turf/source, path, list/new_baseturfs, flags, list/post_change_callbacks)
	SIGNAL_HANDLER
	if(classification_by_turf[source] != APARTMENT_OFFSET_FINISHABLE_FLOOR)
		// Even a same-type replacement owns its intrinsic flags; the outgoing coordinate contribution is gone.
		added_resistance_by_turf -= source
		resistance_type_by_turf -= source
		return
	if(flags & CHANGETURF_IGNORE_APARTMENT_SHELL)
		clear_finish_dirty_signals(source)
		post_change_callbacks += CALLBACK(src, PROC_REF(on_finish_restored))
		return
	if(path != /turf/open/floor/plating/apartment_structural && !SSapartments.persistence_policy.get_finish_adapter(path))
		return
	// Turf signal registrations survive ChangeTurf(). Drop the outgoing finish adapter before replacement so
	// initialization of the new turf cannot masquerade as a second player-authored saved-field change.
	clear_finish_dirty_signals(source)
	post_change_callbacks += CALLBACK(src, PROC_REF(on_finish_changed))

/datum/apartment_layout_policy/proc/on_finish_changed(turf/new_turf)
	var/datum/container = container_ref?.resolve()
	if(container && !QDELETED(container))
		SSapartments.mark_apartment_dirty(container, "floor_finish_changed")
	// ChangeTurf invokes post-change callbacks before baseturfs and AfterChange are finalized. Arm the new
	// adapter on the next tick so those initialization updates do not create another autosave revision.
	addtimer(CALLBACK(src, PROC_REF(refresh_finish_dirty_signals), new_turf), 0)

/datum/apartment_layout_policy/proc/on_finish_restored(turf/new_turf)
	// Trusted restore/repair must re-arm adapter tracking without creating a player-authored dirty revision.
	addtimer(CALLBACK(src, PROC_REF(refresh_finish_dirty_signals), new_turf), 0)

/datum/apartment_layout_policy/proc/on_finish_saved_field_changed(atom/source)
	SIGNAL_HANDLER
	var/datum/container = container_ref?.resolve()
	if(container && !QDELETED(container))
		SSapartments.mark_apartment_dirty(container, "floor_finish_state_changed")

/datum/apartment_layout_policy/proc/on_finish_direction_changed(atom/source, old_direction, new_direction)
	SIGNAL_HANDLER
	if(old_direction != new_direction)
		on_finish_saved_field_changed(source)

/datum/apartment_layout_policy/proc/on_finish_color_updated(atom/source, color_changed)
	SIGNAL_HANDLER
	if(color_changed)
		on_finish_saved_field_changed(source)

/datum/apartment_layout_policy/proc/refresh_finish_dirty_signals(turf/target)
	// A zero-delay re-arm may outlive a same-tick apartment teardown. Never recreate registrations from a stale
	// layout callback after Destroy() has cleared its coordinate state.
	if(QDELETED(src) || !target || !finish_dirty_signals_by_turf)
		return
	clear_finish_dirty_signals(target)
	var/datum/apartment_finish_adapter/adapter = SSapartments.persistence_policy.get_finish_adapter(target.type)
	if(!length(adapter?.dirty_signals))
		return
	var/list/new_signals = adapter.dirty_signals.Copy()
	finish_dirty_signals_by_turf[target] = new_signals
	for(var/signal in new_signals)
		switch(signal)
			if(COMSIG_ATOM_DIR_CHANGE)
				RegisterSignal(target, signal, PROC_REF(on_finish_direction_changed))
			if(COMSIG_ATOM_COLOR_UPDATED)
				RegisterSignal(target, signal, PROC_REF(on_finish_color_updated))
			else
				RegisterSignal(target, signal, PROC_REF(on_finish_saved_field_changed))

/datum/apartment_layout_policy/proc/clear_finish_dirty_signals(turf/target)
	var/list/old_signals = finish_dirty_signals_by_turf[target]
	if(length(old_signals))
		UnregisterSignal(target, old_signals)
	finish_dirty_signals_by_turf -= target

/datum/apartment_layout_policy/proc/validate_structural_floors()
	for(var/turf/target as anything in governed_turfs)
		if(classification_by_turf[target] != APARTMENT_OFFSET_FINISHABLE_FLOOR)
			continue
		if(prospective_bottom(target, null) != /turf/open/floor/plating/apartment_structural)
			return FALSE
	return TRUE

/// Returns the captured coordinate policy for a currently governed turf.
/proc/get_apartment_layout_policy(turf/target)
	return SSapartments?.layout_policy_by_turf?[target]

/proc/is_immutable_apartment_turf(turf/target)
	var/datum/apartment_layout_policy/policy = get_apartment_layout_policy(target)
	return policy?.classification_by_turf?[target] == APARTMENT_OFFSET_IMMUTABLE_SHELL

/// Shared signal-name list for the established pre-tool-act boundary. The Nova tool constants are included explicitly
/// because they are dispatched by /atom/tool_act() but are not currently present in GLOB.all_tool_behaviours.
/proc/get_apartment_shell_tool_act_signals()
	var/static/list/tool_act_signals
	if(tool_act_signals)
		return tool_act_signals
	tool_act_signals = list()
	var/list/tool_behaviours = GLOB.all_tool_behaviours.Copy()
	tool_behaviours |= list(TOOL_BILLOW, TOOL_TONG, TOOL_HAMMER, TOOL_BLOWROD, TOOL_ALIEN_BONESET)
	for(var/tool_behaviour as anything in tool_behaviours)
		tool_act_signals += COMSIG_ATOM_TOOL_ACT(tool_behaviour)
		tool_act_signals += COMSIG_ATOM_SECONDARY_TOOL_ACT(tool_behaviour)
	return tool_act_signals

/// Runtime protection for one template-created door, window, or atmosphere barrier. The component is attached to
/// the concrete instance, not its type: a later player-built object of the same path remains ordinary content.
/datum/component/apartment_shell_protection
	dupe_mode = COMPONENT_DUPE_UNIQUE
	var/datum/weakref/expected_turf_ref
	var/expected_dir
	var/expected_anchored
	var/load_generation
	var/added_resistance_flags

/datum/component/apartment_shell_protection/Initialize(turf/expected_turf, load_generation)
	if(!isobj(parent) || !expected_turf || get_turf(parent) != expected_turf)
		return COMPONENT_INCOMPATIBLE
	var/obj/protected_object = parent
	expected_turf_ref = WEAKREF(expected_turf)
	expected_dir = protected_object.dir
	expected_anchored = protected_object.anchored
	src.load_generation = load_generation
	var/required_resistance = INDESTRUCTIBLE | FIRE_PROOF | ACID_PROOF | LAVA_PROOF
	added_resistance_flags = required_resistance & ~protected_object.resistance_flags
	protected_object.resistance_flags |= required_resistance
	ADD_TRAIT(protected_object, TRAIT_APARTMENT_SHELL, REF(src))

/datum/component/apartment_shell_protection/RegisterWithParent()
	RegisterSignal(parent, COMSIG_PREQDELETED, PROC_REF(block_delete))
	RegisterSignal(parent, COMSIG_MOVABLE_PRE_MOVE, PROC_REF(block_move))
	RegisterSignal(parent, COMSIG_MOVABLE_PRE_UNCONDITIONAL_MOVE, PROC_REF(block_unconditional_move))
	RegisterSignal(parent, COMSIG_ATOM_PRE_DIR_CHANGE, PROC_REF(block_direction_change))
	RegisterSignal(parent, COMSIG_MOVABLE_PRE_SET_ANCHORED, PROC_REF(block_anchored_change))
	RegisterSignal(parent, COMSIG_OBJ_PRE_DECONSTRUCT, PROC_REF(block_deconstruct))
	RegisterSignal(parent, COMSIG_ATOM_TAKE_DAMAGE, PROC_REF(block_damage))
	RegisterSignal(parent, COMSIG_ATOM_PRE_EX_ACT, PROC_REF(block_explosion))
	RegisterSignal(parent, COMSIG_ATOM_PRE_EMP_ACT, PROC_REF(block_emp))
	RegisterSignal(parent, COMSIG_ATOM_PRE_BULLET_ACT, PROC_REF(block_bullet))
	RegisterSignal(parent, COMSIG_ATOM_BLOB_ACT, PROC_REF(block_blob))
	RegisterSignal(parent, COMSIG_ATOM_PRE_PRESSURE_PUSH, PROC_REF(block_pressure))
	RegisterSignals(parent, list(
		COMSIG_ATOM_ITEM_INTERACTION,
		COMSIG_ATOM_ITEM_INTERACTION_SECONDARY,
		COMSIG_ATOM_RANGED_ITEM_INTERACTION,
		COMSIG_ATOM_RANGED_ITEM_INTERACTION_SECONDARY,
	), PROC_REF(block_item_interaction))
	RegisterSignals(parent, get_apartment_shell_tool_act_signals(), PROC_REF(block_item_interaction))

/datum/component/apartment_shell_protection/UnregisterFromParent()
	UnregisterSignal(parent, list(
		COMSIG_PREQDELETED,
		COMSIG_MOVABLE_PRE_MOVE,
		COMSIG_MOVABLE_PRE_UNCONDITIONAL_MOVE,
		COMSIG_ATOM_PRE_DIR_CHANGE,
		COMSIG_MOVABLE_PRE_SET_ANCHORED,
		COMSIG_OBJ_PRE_DECONSTRUCT,
		COMSIG_ATOM_TAKE_DAMAGE,
		COMSIG_ATOM_PRE_EX_ACT,
		COMSIG_ATOM_PRE_EMP_ACT,
		COMSIG_ATOM_PRE_BULLET_ACT,
		COMSIG_ATOM_BLOB_ACT,
		COMSIG_ATOM_PRE_PRESSURE_PUSH,
		COMSIG_ATOM_ITEM_INTERACTION,
		COMSIG_ATOM_ITEM_INTERACTION_SECONDARY,
		COMSIG_ATOM_RANGED_ITEM_INTERACTION,
		COMSIG_ATOM_RANGED_ITEM_INTERACTION_SECONDARY,
	))
	UnregisterSignal(parent, get_apartment_shell_tool_act_signals())
	if(isobj(parent) && !QDELETED(parent))
		var/obj/protected_object = parent
		REMOVE_TRAIT(protected_object, TRAIT_APARTMENT_SHELL, REF(src))
		protected_object.resistance_flags &= ~added_resistance_flags

/datum/component/apartment_shell_protection/Destroy()
	expected_turf_ref = null
	return ..()

/datum/component/apartment_shell_protection/proc/block_delete(datum/source, force)
	SIGNAL_HANDLER
	return TRUE

/datum/component/apartment_shell_protection/proc/block_move(atom/movable/source, atom/destination)
	SIGNAL_HANDLER
	return COMPONENT_MOVABLE_BLOCK_PRE_MOVE

/datum/component/apartment_shell_protection/proc/block_unconditional_move(atom/movable/source, atom/destination, movement_kind)
	SIGNAL_HANDLER
	return COMPONENT_MOVABLE_BLOCK_UNCONDITIONAL_MOVE

/datum/component/apartment_shell_protection/proc/block_direction_change(atom/source, old_dir, new_dir)
	SIGNAL_HANDLER
	if(new_dir != expected_dir)
		return COMPONENT_ATOM_BLOCK_DIR_CHANGE

/datum/component/apartment_shell_protection/proc/block_anchored_change(atom/movable/source, old_value, new_value)
	SIGNAL_HANDLER
	if(new_value != expected_anchored)
		return COMPONENT_MOVABLE_BLOCK_SET_ANCHORED

/datum/component/apartment_shell_protection/proc/block_deconstruct(obj/source, disassembled)
	SIGNAL_HANDLER
	return COMPONENT_BLOCK_OBJ_DECONSTRUCT

/datum/component/apartment_shell_protection/proc/block_damage(atom/source, damage_amount, damage_type, damage_flag, sound_effect, attack_dir, armour_penetration)
	SIGNAL_HANDLER
	return COMPONENT_NO_TAKE_DAMAGE

/datum/component/apartment_shell_protection/proc/block_explosion(atom/source, severity, target)
	SIGNAL_HANDLER
	return COMPONENT_CANCEL_EX_ACT

/datum/component/apartment_shell_protection/proc/block_emp(atom/source, severity)
	SIGNAL_HANDLER
	return EMP_PROTECT_ALL

/datum/component/apartment_shell_protection/proc/block_bullet(atom/source, obj/projectile/projectile, def_zone, piercing_hit)
	SIGNAL_HANDLER
	return COMPONENT_BULLET_BLOCKED

/datum/component/apartment_shell_protection/proc/block_blob(atom/source, obj/structure/blob/blob)
	SIGNAL_HANDLER
	return COMPONENT_CANCEL_BLOB_ACT

/datum/component/apartment_shell_protection/proc/block_pressure(atom/source)
	SIGNAL_HANDLER
	return COMSIG_ATOM_BLOCKS_PRESSURE

/datum/component/apartment_shell_protection/proc/block_item_interaction(atom/source, mob/living/user, obj/item/tool, list/modifiers)
	SIGNAL_HANDLER
	user?.balloon_alert(user, "part of the apartment shell")
	return ITEM_INTERACT_BLOCKING

/// Inheritance roots that become immutable shell only when trusted template provenance proves the concrete instance.
/proc/is_apartment_shell_type(type_path)
	return ispath(type_path, /obj/machinery/door) \
		|| ispath(type_path, /obj/structure/window) \
		|| ispath(type_path, /obj/structure/fans/tiny) \
		|| ispath(type_path, /obj/structure/fluff/airlock_filler)

/proc/is_supported_apartment_shell_object(obj/thing)
	return thing && is_apartment_shell_type(thing.type)

/proc/is_apartment_shell_protected(atom/thing)
	return HAS_TRAIT(thing, TRAIT_APARTMENT_SHELL)

/// Whether this component still describes the exact protected instance and coordinate it was created for.
/datum/component/apartment_shell_protection/proc/matches_capture(obj/protected_object, turf/expected_turf)
	return !QDELETED(src) \
		&& parent == protected_object \
		&& expected_turf_ref?.resolve() == expected_turf \
		&& get_turf(protected_object) == expected_turf \
		&& protected_object.dir == expected_dir \
		&& protected_object.anchored == expected_anchored \
		&& is_apartment_shell_protected(protected_object)

/// A short-lived provenance window around one trusted template load. The initialization signal is turf-local, so
/// dynamically initialized shell dependencies (notably multi-tile airlock fillers) are protected before they can be
/// omitted from map_template.load()'s created_atoms list.
/datum/apartment_shell_capture_window
	var/list/footprint_turfs = list()
	var/list/observed_shell_objects = list()
	var/list/attached_components = list()
	var/active = FALSE
	var/failed = FALSE
	var/finished = FALSE
	var/rebase_active = FALSE
	var/committed = FALSE

/datum/apartment_shell_capture_window/New(list/footprint)
	. = ..()
	if(!islist(footprint) || !length(footprint))
		failed = TRUE
		return
	var/list/seen_turfs = list()
	for(var/footprint_entry as anything in footprint)
		if(!isturf(footprint_entry))
			failed = TRUE
			return
		var/turf/target = footprint_entry
		if(seen_turfs[target])
			continue
		seen_turfs[target] = TRUE
		footprint_turfs += target
	for(var/turf/target as anything in footprint_turfs)
		RegisterSignal(target, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON, PROC_REF(on_atom_initialized))
	active = TRUE

/datum/apartment_shell_capture_window/Destroy()
	stop_listening()
	footprint_turfs = null
	observed_shell_objects = null
	// Component lifetime transfers to the caller after finish(). Destroy is intentionally not an implicit rollback.
	attached_components = null
	return ..()

/datum/apartment_shell_capture_window/proc/stop_listening()
	if(!active)
		return
	for(var/turf/target as anything in footprint_turfs)
		UnregisterSignal(target, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON)
	active = FALSE

/datum/apartment_shell_capture_window/proc/on_atom_initialized(turf/source, atom/initialized_atom, mapload)
	SIGNAL_HANDLER
	if(!active || failed || !isobj(initialized_atom))
		return
	if(rebase_active)
		failed = TRUE
		return
	var/obj/initialized_object = initialized_atom
	if(!is_supported_apartment_shell_object(initialized_object))
		return
	if(QDELETED(initialized_object) || get_turf(initialized_object) != source || !(source in footprint_turfs))
		failed = TRUE
		return
	if(initialized_object in observed_shell_objects)
		return
	// Never claim protection owned by another load generation.
	if(initialized_object.GetComponent(/datum/component/apartment_shell_protection) || is_apartment_shell_protected(initialized_object))
		failed = TRUE
		return
	var/datum/component/apartment_shell_protection/protection = initialized_object.AddComponent(
		/datum/component/apartment_shell_protection, \
		source, \
		++SSapartments.next_layout_generation, \
	)
	if(!protection?.matches_capture(initialized_object, source))
		if(protection && !QDELETED(protection))
			qdel(protection)
		failed = TRUE
		return
	observed_shell_objects += initialized_object
	attached_components += protection

/// Opens a strictly synchronous trusted transform bracket. Only components owned by this capture window are
/// suppressed; callers must not yield before end_synchronous_rebase() reinstalls protection at the new loc/dir.
/datum/apartment_shell_capture_window/proc/begin_synchronous_rebase()
	if(finished || failed || rebase_active)
		return FALSE
	for(var/obj/observed as anything in observed_shell_objects)
		var/turf/object_turf = get_turf(observed)
		var/datum/component/apartment_shell_protection/protection = observed.GetComponent(/datum/component/apartment_shell_protection)
		if(!(protection in attached_components) || !protection.matches_capture(observed, object_turf))
			failed = TRUE
			return FALSE
	rebase_active = TRUE
	SSapartments.detach_apartment_shell_component_list(attached_components)
	attached_components = list()
	return TRUE

/// Ends the no-yield transform bracket and transactionally reattaches this window's complete observed shell set.
/// Failure leaves no partial replacement components; the caller still owns rollback/physical-load cleanup.
/datum/apartment_shell_capture_window/proc/end_synchronous_rebase()
	if(finished || failed || !rebase_active)
		return FALSE
	rebase_active = FALSE
	var/list/components = SSapartments.build_apartment_shell_components(observed_shell_objects, footprint_turfs)
	if(isnull(components))
		failed = TRUE
		return FALSE
	attached_components = components
	return TRUE

/// Whether this observed shell is an exact loader-returned object or is contained by one. Turf/area entries never
/// establish provenance: accepting them would let an unrelated object initialized on a replaced coordinate inherit
/// the template's authority.
/datum/apartment_shell_capture_window/proc/is_created_root_or_descendant(obj/candidate, list/created_object_lookup)
	var/obj/current = candidate
	while(current)
		if(created_object_lookup[current])
			return TRUE
		if(!isobj(current.loc))
			break
		current = current.loc
	return FALSE

/// Returns the finite set of observed objects attributable to the loader. Doors, windows, tiny fans, and fillers
/// may be exact created roots or descendants of a created object; the only inferred shell dependency is the
/// reciprocal door/filler pair created by a multi-tile airlock's Initialize().
/datum/apartment_shell_capture_window/proc/build_provenance_authorized_shells(list/template_created_atoms)
	var/list/created_object_lookup = list()
	for(var/created_entry as anything in template_created_atoms)
		if(!isobj(created_entry))
			continue
		var/obj/created_object = created_entry
		if(!QDELETED(created_object))
			created_object_lookup[created_object] = TRUE

	var/list/authorized = list()
	for(var/obj/observed as anything in observed_shell_objects)
		if(!QDELETED(observed) && is_created_root_or_descendant(observed, created_object_lookup))
			authorized[observed] = TRUE

	// Resolve the one supported dependency family in both directions so a directly mapped filler is as strict as
	// a directly mapped airlock. The reciprocal references and multi_tile bit are required; proximity is insufficient.
	var/added_dependency = TRUE
	while(added_dependency)
		added_dependency = FALSE
		for(var/obj/observed as anything in observed_shell_objects)
			if(QDELETED(observed) || authorized[observed])
				continue
			if(istype(observed, /obj/structure/fluff/airlock_filler))
				var/obj/structure/fluff/airlock_filler/filler = observed
				var/obj/machinery/door/door = filler.filled_airlock
				if(authorized[door] && door.multi_tile && door.filler == filler)
					authorized[filler] = TRUE
					added_dependency = TRUE
				continue
			if(istype(observed, /obj/machinery/door))
				var/obj/machinery/door/door = observed
				var/obj/structure/fluff/airlock_filler/filler = door.filler
				if(door.multi_tile && authorized[filler] && filler.filled_airlock == door)
					authorized[door] = TRUE
					added_dependency = TRUE
	return authorized

/// Removes every provisional candidate that the completed loader result cannot authorize. Existing block-owned
/// architecture predates this turf-local window and is never observed here. A qdel blocker fails the whole handoff;
/// finish() may not turn an unrelated survivor into ordinary mutable architecture.
/datum/apartment_shell_capture_window/proc/retire_unauthorized_observed_shells(list/authorized)
	var/list/unauthorized = list()
	for(var/obj/observed as anything in observed_shell_objects)
		if(!authorized[observed])
			unauthorized += observed
	if(!length(unauthorized))
		return TRUE

	for(var/datum/component/apartment_shell_protection/protection as anything in attached_components.Copy())
		if(protection?.parent in unauthorized)
			attached_components -= protection
			qdel(protection)
	for(var/obj/unrelated as anything in unauthorized)
		if(!QDELETED(unrelated))
			qdel(unrelated)
	for(var/obj/unrelated as anything in unauthorized)
		if(!QDELETED(unrelated))
			return FALSE
	observed_shell_objects -= unauthorized
	return TRUE

/// Closes the window and verifies every observed or template-returned shell object as one complete component set.
/// A null result leaves window-owned components attached so the caller can explicitly rollback() its failed load.
/// Success irrevocably transfers component ownership to the returned list.
/datum/apartment_shell_capture_window/proc/finish(list/template_created_atoms)
	if(finished)
		return null
	finished = TRUE
	stop_listening()
	if(failed || rebase_active || !islist(template_created_atoms))
		return null
	var/list/authorized_observed = build_provenance_authorized_shells(template_created_atoms)
	if(!retire_unauthorized_observed_shells(authorized_observed))
		failed = TRUE
		return null
	var/list/all_created_atoms = template_created_atoms.Copy()
	for(var/obj/observed as anything in observed_shell_objects)
		if(!(observed in all_created_atoms))
			all_created_atoms += observed
	var/list/components = SSapartments.build_apartment_shell_components(all_created_atoms, footprint_turfs, attached_components)
	if(isnull(components))
		return null
	attached_components = null
	observed_shell_objects = null
	committed = TRUE
	return components

/// Explicitly abandons a failed or uncommitted capture. Destroy() alone never strips protection.
/datum/apartment_shell_capture_window/proc/rollback()
	if(committed)
		return FALSE
	stop_listening()
	SSapartments.detach_apartment_shell_component_list(attached_components)
	attached_components = null
	observed_shell_objects = null
	rebase_active = FALSE
	finished = TRUE
	return TRUE

/datum/controller/subsystem/apartments/proc/begin_apartment_shell_capture_window(list/footprint)
	var/datum/apartment_shell_capture_window/window = new(footprint)
	if(window.failed)
		qdel(window)
		return null
	return window

/// Builds a provenance-bounded component list transactionally. Existing components are reusable only when the
/// caller proves ownership through reusable_components; a failed attempt removes only components created here.
/datum/controller/subsystem/apartments/proc/build_apartment_shell_components(list/template_created_atoms, list/footprint_turfs, list/reusable_components)
	if(!islist(template_created_atoms) || !islist(footprint_turfs) || !length(footprint_turfs))
		return null
	var/list/footprint_lookup = list()
	for(var/footprint_entry as anything in footprint_turfs)
		if(!isturf(footprint_entry))
			return null
		var/turf/footprint_turf = footprint_entry
		footprint_lookup[footprint_turf] = TRUE

	var/list/candidates = list()
	for(var/created_entry as anything in template_created_atoms)
		if(!isobj(created_entry))
			continue
		var/obj/created_object = created_entry
		if(!is_supported_apartment_shell_object(created_object))
			continue
		if(QDELETED(created_object))
			return null
		if(!(created_object in candidates))
			candidates += created_object

	// map_template.load() does not report atoms dynamically created inside another atom's Initialize().
	var/list/template_candidates = candidates.Copy()
	for(var/obj/candidate as anything in template_candidates)
		if(!istype(candidate, /obj/machinery/door))
			continue
		var/obj/machinery/door/door = candidate
		if(!door.multi_tile)
			continue
		var/obj/structure/fluff/airlock_filler/filler = door.filler
		if(QDELETED(filler) || filler.filled_airlock != door)
			return null
		if(!(filler in candidates))
			candidates += filler

	// Complete preflight occurs before the first new component is attached.
	for(var/obj/candidate as anything in candidates)
		if(QDELETED(candidate))
			return null
		var/turf/object_turf = get_turf(candidate)
		if(!footprint_lookup[object_turf])
			return null
		var/datum/component/apartment_shell_protection/existing = candidate.GetComponent(/datum/component/apartment_shell_protection)
		if(existing)
			if(!length(reusable_components) || !(existing in reusable_components) || !existing.matches_capture(candidate, object_turf))
				return null
		else if(is_apartment_shell_protected(candidate))
			return null

	var/list/components = list()
	var/list/created_components = list()
	for(var/obj/candidate as anything in candidates)
		var/turf/object_turf = get_turf(candidate)
		var/datum/component/apartment_shell_protection/protection = candidate.GetComponent(/datum/component/apartment_shell_protection)
		if(!protection)
			protection = candidate.AddComponent(/datum/component/apartment_shell_protection, object_turf, ++next_layout_generation)
			if(protection)
				created_components += protection
		if(!protection?.matches_capture(candidate, object_turf))
			detach_apartment_shell_component_list(created_components)
			return null
		components += protection
	if(length(components) != length(candidates))
		detach_apartment_shell_component_list(created_components)
		return null
	return components

/// Protects supported instances from one template load, bounded to the container's actual footprint.
/datum/controller/subsystem/apartments/proc/capture_apartment_shell_objects(container, list/template_created_atoms)
	var/list/bounds = resolve_apartment_bounds(container)
	if(!bounds)
		return FALSE
	var/list/old_components
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		old_components = slot.apartment_shell_components
	else
		var/datum/turf_reservation/condo/reservation = container
		if(!istype(reservation))
			return FALSE
		old_components = reservation.apartment_shell_components
	var/list/components = build_apartment_shell_components(template_created_atoms, bounds[APARTMENT_BOUNDS_TURFS], old_components)
	if(isnull(components))
		return FALSE
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		slot.apartment_shell_components = components
	else
		var/datum/turf_reservation/condo/reservation = container
		reservation.apartment_shell_components = components
	detach_apartment_shell_component_list(old_components, components)
	return TRUE

/datum/controller/subsystem/apartments/proc/detach_apartment_shell_component_list(list/components, list/retained_components)
	for(var/datum/component/apartment_shell_protection/protection as anything in components)
		if(length(retained_components) && (protection in retained_components))
			continue
		qdel(protection)

/datum/controller/subsystem/apartments/proc/detach_apartment_shell_objects(container)
	var/list/components
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		components = slot.apartment_shell_components
		slot.apartment_shell_components = null
	else
		var/datum/turf_reservation/condo/reservation = container
		if(!istype(reservation))
			return
		components = reservation.apartment_shell_components
		reservation.apartment_shell_components = null
	detach_apartment_shell_component_list(components)

/// Non-mutating authentication of the currently installed shell component set before destructive lifecycle work.
/datum/controller/subsystem/apartments/proc/validate_apartment_shell_objects(container, list/footprint_turfs)
	var/list/components
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		components = slot.apartment_shell_components
	else if(istype(container, /datum/turf_reservation/condo))
		var/datum/turf_reservation/condo/reservation = container
		components = reservation.apartment_shell_components
	else if(istype(container, /datum/district_block_instance))
		var/datum/district_block_instance/instance = container
		components = instance.apartment_shell_components
	else
		return FALSE
	var/list/footprint_lookup = list()
	for(var/turf/current as anything in footprint_turfs)
		if(!current)
			return FALSE
		footprint_lookup[current] = TRUE
	for(var/datum/component/apartment_shell_protection/protection as anything in components)
		var/obj/protected_object = protection?.parent
		var/turf/object_turf = get_turf(protected_object)
		if(!footprint_lookup[object_turf] || !protection.matches_capture(protected_object, object_turf))
			return FALSE
	return TRUE

/datum/controller/subsystem/apartments/proc/capture_district_block_shell(datum/district_block_instance/instance, list/template_created_atoms, list/block_turfs)
	if(!instance)
		return FALSE
	var/list/old_components = instance?.apartment_shell_components
	var/list/components = build_apartment_shell_components(template_created_atoms, block_turfs, old_components)
	if(isnull(components))
		return FALSE
	instance.apartment_shell_components = components
	detach_apartment_shell_component_list(old_components, components)
	return TRUE

/datum/controller/subsystem/apartments/proc/detach_district_block_shell(datum/district_block_instance/instance)
	if(!instance)
		return
	var/list/components = instance.apartment_shell_components
	instance.apartment_shell_components = null
	detach_apartment_shell_component_list(components)

/// Relinquishes protection owned by one exact physical coordinate before trusted teardown clears that turf.
/// Returns the number of retired components and preserves every component captured for another coordinate.
/datum/controller/subsystem/apartments/proc/retire_apartment_shell_components_at_turf(container, turf/target)
	if(!container || !target)
		return 0
	var/list/components
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		components = slot.apartment_shell_components
	else if(istype(container, /datum/turf_reservation/condo))
		var/datum/turf_reservation/condo/reservation = container
		components = reservation.apartment_shell_components
	else if(istype(container, /datum/district_block_instance))
		var/datum/district_block_instance/instance = container
		components = instance.apartment_shell_components
	else
		return 0
	if(!length(components))
		return 0

	var/list/remaining_components = components.Copy()
	var/list/retired_components = list()
	for(var/datum/component/apartment_shell_protection/protection as anything in components)
		if(protection.expected_turf_ref?.resolve() != target)
			continue
		remaining_components -= protection
		retired_components += protection

	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		slot.apartment_shell_components = remaining_components
	else if(istype(container, /datum/turf_reservation/condo))
		var/datum/turf_reservation/condo/reservation = container
		reservation.apartment_shell_components = remaining_components
	else
		var/datum/district_block_instance/instance = container
		instance.apartment_shell_components = remaining_components
	var/retired_count = length(retired_components)
	detach_apartment_shell_component_list(retired_components)
	return retired_count

/// Snapshots the exact protected parents a coordinate retirement is about to relinquish.
/datum/controller/subsystem/apartments/proc/get_apartment_shell_objects_at_turf(container, turf/target)
	var/list/components
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		components = slot.apartment_shell_components
	else if(istype(container, /datum/turf_reservation/condo))
		var/datum/turf_reservation/condo/reservation = container
		components = reservation.apartment_shell_components
	else if(istype(container, /datum/district_block_instance))
		var/datum/district_block_instance/instance = container
		components = instance.apartment_shell_components
	else
		return list()
	var/list/parents = list()
	for(var/datum/component/apartment_shell_protection/protection as anything in components)
		if(protection.expected_turf_ref?.resolve() == target && protection.parent)
			parents |= protection.parent
	return parents

/atom/movable/set_anchored(anchorvalue)
	if(anchored != anchorvalue \
		&& (SEND_SIGNAL(src, COMSIG_MOVABLE_PRE_SET_ANCHORED, anchored, anchorvalue) & COMPONENT_MOVABLE_BLOCK_SET_ANCHORED))
		return
	return ..(anchorvalue)

// These wall-owned proc definitions support the same modular override pattern used by storage.can_insert.
// Keep their apartment-only preflight here; core overrides of inherited turf verbs still require their narrow hook.
/turf/closed/wall/dismantle_wall(devastated = FALSE, explode = FALSE)
	if(is_immutable_apartment_turf(src))
		return FALSE
	..(devastated, explode)
	return TRUE

/turf/closed/wall/wall_singularity_pull(current_size)
	if(is_immutable_apartment_turf(src))
		return
	return ..(current_size)

/turf/closed/wall/add_dent(denttype, x = rand(-8, 8), y = rand(-8, 8))
	if(is_immutable_apartment_turf(src))
		return
	return ..(denttype, x, y)

/// Restores protection for old shell parents that unexpectedly survived their trusted coordinate replacement.
/// Other coordinates keep their existing component list untouched.
/datum/controller/subsystem/apartments/proc/recapture_apartment_shell_objects_at_turf(container, turf/target, list/old_parents)
	var/list/survivors = list()
	for(var/obj/old_parent as anything in old_parents)
		if(!QDELETED(old_parent) && get_turf(old_parent) == target && is_supported_apartment_shell_object(old_parent))
			survivors += old_parent
	if(!length(survivors))
		return TRUE
	var/list/new_components = build_apartment_shell_components(survivors, list(target))
	if(isnull(new_components))
		return FALSE
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		slot.apartment_shell_components ||= list()
		slot.apartment_shell_components += new_components
	else if(istype(container, /datum/turf_reservation/condo))
		var/datum/turf_reservation/condo/reservation = container
		reservation.apartment_shell_components ||= list()
		reservation.apartment_shell_components += new_components
	else if(istype(container, /datum/district_block_instance))
		var/datum/district_block_instance/instance = container
		instance.apartment_shell_components ||= list()
		instance.apartment_shell_components += new_components
	else
		detach_apartment_shell_component_list(new_components)
		return FALSE
	return TRUE
