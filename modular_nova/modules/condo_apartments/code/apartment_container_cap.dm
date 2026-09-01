// Live enforcement for the outer per-apartment object cap (reject at placement, not just at save) and the
// separate live per-container insertion cap.

/// Registers SSapartments as a listener on every given turf for both move-arrivals and new()-arrivals - Entered()
/// alone never fires for new()-instantiated atoms in this engine. A district slot's footprint never changes
/// identity for the round, so it registers exactly once and is never unregistered; a legacy floating apartment
/// registers per load instead.
/datum/controller/subsystem/apartments/proc/register_condo_cap_signals(list/turfs)
	for(var/turf/reserved_turf as anything in turfs)
		RegisterSignal(reserved_turf, COMSIG_ATOM_PRE_MOVABLE_ARRIVAL, PROC_REF(on_condo_turf_pre_arrival))
		RegisterSignal(reserved_turf, COMSIG_ATOM_ABSTRACT_ENTERED, PROC_REF(on_condo_turf_entered))
		RegisterSignal(reserved_turf, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON, PROC_REF(on_condo_turf_initialized))

/// Points the cap hooks at one district slot's own footprint, replacing whatever set they were on before.
///
/// These used to be registered across a whole block's ~5,772 turfs, once, at block registration time - roughly 11,544
/// RegisterSignal calls to answer a question that only ever comes back true inside a loaded, *owned* unit, since
/// handle_condo_cap_arrival() returns immediately unless the turf's area carries an owner_ckey. Scoping them to the
/// unit is both far cheaper and the point in the lifecycle where the answer can actually change.
///
/// Both signals stay turf-level. COMSIG_AREA_ENTERED looks like it would cover the movement half for a single
/// registration, but /area/Entered() only fires on an actual area change, so it would miss a drop from hands or a
/// removal from a container inside the apartment - cases this cap deliberately counts.
/datum/controller/subsystem/apartments/proc/register_slot_cap_signals(datum/district_slot/slot)
	unregister_slot_cap_signals(slot)
	if(!length(slot.footprint_turfs))
		return
	register_condo_cap_signals(slot.footprint_turfs)
	// Snapshot rather than re-deriving on the way out: a slot's footprint changes when its template does (owned ->
	// vacant shell), and unregistering the *new* footprint would leak hooks on turfs the old one covered.
	slot.cap_signal_turfs = slot.footprint_turfs.Copy()

/// Drops the cap hooks a slot currently holds. Safe to call when it holds none.
/datum/controller/subsystem/apartments/proc/unregister_slot_cap_signals(datum/district_slot/slot)
	if(!length(slot.cap_signal_turfs))
		return
	unregister_condo_cap_signals(slot.cap_signal_turfs)
	slot.cap_signal_turfs = null

/// Reverses register_condo_cap_signals() before a floating reservation is released, since its turfs get reused by
/// later reservations. Also used by unregister_slot_cap_signals() above.
/datum/controller/subsystem/apartments/proc/unregister_condo_cap_signals(list/turfs)
	for(var/turf/reserved_turf as anything in turfs)
		UnregisterSignal(reserved_turf, list(
			COMSIG_ATOM_PRE_MOVABLE_ARRIVAL,
			COMSIG_ATOM_ABSTRACT_ENTERED,
			COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON,
		))

/// True when `arrived` itself, or anything recursively travelling with it, is a living mob.
/proc/apartment_arrival_contains_living(atom/movable/arrived)
	return isliving(arrived) || length(arrived?.get_all_contents_type(/mob/living))

/// Short-lived authority over one exact frozen teardown footprint. It blocks every supported arrival funnel,
/// observes raw-loc moves that still call Moved(), and centrally catches new() inside nested containers. The
/// barrier remains registered across ChangeTurf because turf signal tables follow the coordinate replacement.
/datum/apartment_living_arrival_barrier
	var/list/guarded_turfs = list()
	var/list/guarded_turf_lookup = list()
	/// Frozen cardinality for constant-time structural validation between full phase-boundary scans.
	var/guarded_turf_count = 0
	var/turf/preferred_ejection_turf
	var/active = FALSE
	var/sealed = FALSE
	var/violation_reason
	var/handling_violation = FALSE

/datum/apartment_living_arrival_barrier/New(list/turf/turfs, turf/preferred_destination)
	. = ..()
	if(!islist(turfs) || !length(turfs))
		return
	for(var/turf/target as anything in turfs)
		if(!target || guarded_turf_lookup[target])
			return
		guarded_turfs += target
		guarded_turf_lookup[target] = TRUE
	guarded_turf_count = length(guarded_turfs)
	preferred_ejection_turf = preferred_destination
	for(var/turf/target as anything in guarded_turfs)
		RegisterSignal(target, COMSIG_ATOM_PRE_MOVABLE_ARRIVAL, PROC_REF(on_pre_arrival))
		RegisterSignal(target, COMSIG_ATOM_ABSTRACT_ENTERED, PROC_REF(on_post_arrival))
	RegisterSignal(SSdcs, COMSIG_GLOB_ATOM_AFTER_POST_INIT, PROC_REF(on_atom_initialized))
	RegisterSignal(SSdcs, COMSIG_GLOB_MOVABLE_PRE_QDEL, PROC_REF(on_living_pre_qdel))
	active = TRUE

/datum/apartment_living_arrival_barrier/Destroy()
	release()
	guarded_turfs = null
	guarded_turf_lookup = null
	guarded_turf_count = 0
	preferred_ejection_turf = null
	return ..()

/datum/apartment_living_arrival_barrier/proc/release()
	if(!active)
		return
	for(var/turf/target as anything in guarded_turfs)
		UnregisterSignal(target, list(COMSIG_ATOM_PRE_MOVABLE_ARRIVAL, COMSIG_ATOM_ABSTRACT_ENTERED))
	UnregisterSignal(SSdcs, list(COMSIG_GLOB_ATOM_AFTER_POST_INIT, COMSIG_GLOB_MOVABLE_PRE_QDEL))
	active = FALSE

/datum/apartment_living_arrival_barrier/proc/matches_footprint(list/turf/expected_footprint)
	if(!active || !islist(guarded_turfs) || !islist(guarded_turf_lookup) \
		|| !apartment_same_turf_footprint(guarded_turfs, expected_footprint) \
		|| guarded_turf_count != length(guarded_turfs) \
		|| length(guarded_turf_lookup) != length(guarded_turfs))
		return FALSE
	for(var/turf/target as anything in guarded_turfs)
		if(!target || guarded_turf_lookup[target] != TRUE)
			return FALSE
	return TRUE

/datum/apartment_living_arrival_barrier/proc/is_intact(
	list/turf/expected_footprint,
	require_sealed = FALSE,
	scan_for_living = require_sealed,
)
	if(violation_reason || !matches_footprint(expected_footprint) || (require_sealed && !sealed))
		return FALSE
	return !scan_for_living || !apartment_footprint_contains_living(guarded_turfs)

/// Constant-time integrity check for a synchronous commit already enclosed by exact phase-boundary scans.
/datum/apartment_living_arrival_barrier/proc/is_continuation_intact(require_sealed = FALSE)
	if(!active || violation_reason || !islist(guarded_turfs) || !islist(guarded_turf_lookup) \
		|| guarded_turf_count <= 0 \
		|| length(guarded_turfs) != guarded_turf_count \
		|| length(guarded_turf_lookup) != guarded_turf_count \
		|| (require_sealed && !sealed))
		return FALSE
	return TRUE

/datum/apartment_living_arrival_barrier/proc/covers_footprint(list/turf/subset)
	if(!active || !islist(subset))
		return FALSE
	for(var/turf/target as anything in subset)
		if(!target || guarded_turf_lookup[target] != TRUE)
			return FALSE
	return TRUE

/datum/apartment_living_arrival_barrier/proc/seal_after_evacuation(list/turf/expected_footprint)
	if(!matches_footprint(expected_footprint) || violation_reason \
		|| apartment_footprint_contains_living(guarded_turfs))
		return FALSE
	sealed = TRUE
	return TRUE

/datum/apartment_living_arrival_barrier/proc/on_pre_arrival(
	atom/source,
	atom/movable/arrived,
	atom/old_loc,
	movement_kind,
	final_check,
)
	SIGNAL_HANDLER
	if(active && apartment_arrival_contains_living(arrived))
		return COMPONENT_ATOM_BLOCK_MOVABLE_ARRIVAL
	return NONE

/datum/apartment_living_arrival_barrier/proc/on_post_arrival(
	turf/source,
	atom/movable/arrived,
	atom/old_loc,
	list/old_locs,
)
	SIGNAL_HANDLER
	if(active && apartment_arrival_contains_living(arrived))
		handle_uncancellable_arrival(arrived, "post_arrival")

/datum/apartment_living_arrival_barrier/proc/on_atom_initialized(datum/source, atom/initialized_atom)
	SIGNAL_HANDLER
	if(!active || !ismovable(initialized_atom) || !guarded_turf_lookup[get_turf(initialized_atom)])
		return
	var/atom/movable/initialized_movable = initialized_atom
	if(apartment_arrival_contains_living(initialized_movable))
		handle_uncancellable_arrival(initialized_movable, "initialized_in_guarded_footprint")

/// Raw loc writes can bypass every movement signal. If destructive cleanup subsequently reaches the injected
/// living identity, veto qdel before Destroy() and leave evacuation to the outer barrier owner.
/datum/apartment_living_arrival_barrier/proc/on_living_pre_qdel(
	datum/source,
	atom/movable/target,
	force,
)
	SIGNAL_HANDLER
	if(!active || !isliving(target) || !guarded_turf_lookup[get_turf(target)])
		return
	violation_reason ||= "living_qdel_in_guarded_footprint"
	return COMPONENT_GLOB_BLOCK_MOVABLE_QDEL

/datum/apartment_living_arrival_barrier/proc/resolve_ejection_turf()
	if(is_verified_reservation_evacuation_destination(preferred_ejection_turf, guarded_turf_lookup))
		return preferred_ejection_turf
	for(var/attempt in 1 to 5)
		var/turf/candidate = find_safe_turf(extended_safety_checks = TRUE, dense_atoms = FALSE)
		if(is_verified_reservation_evacuation_destination(candidate, guarded_turf_lookup))
			return candidate
	return null

/// new(loc) and raw loc followed by Moved() cannot be cancelled before existence. Evacuate every living identity,
/// retain a violation for the coordinator, and never delete the arriving root as a recovery shortcut.
/datum/apartment_living_arrival_barrier/proc/handle_uncancellable_arrival(atom/movable/arrived, reason)
	if(handling_violation || !active || !arrived || QDELETED(arrived))
		return FALSE
	handling_violation = TRUE
	violation_reason ||= reason
	var/all_evacuated = TRUE
	var/list/living_arrivals = list()
	if(isliving(arrived))
		living_arrivals += arrived
	for(var/mob/living/nested as anything in arrived.get_all_contents_type(/mob/living))
		living_arrivals |= nested
	for(var/mob/living/occupant as anything in living_arrivals)
		var/turf/safe_destination = resolve_ejection_turf()
		if(!safe_destination || !occupant.forceMove(safe_destination) \
			|| guarded_turf_lookup[get_turf(occupant)])
			all_evacuated = FALSE
	handling_violation = FALSE
	return all_evacuated

/// Keeps a quarantined teardown barrier alive until explicit administrator recovery or round teardown. Retention
/// must not depend on its integrity result: a damaged token is exactly the case where releasing its remaining hooks
/// would be unsafe. The Boolean return is diagnostic only.
/datum/controller/subsystem/apartments/proc/retain_unresolved_living_arrival_barrier(
	datum/apartment_living_arrival_barrier/barrier,
	list/turf/expected_footprint,
	reason,
)
	if(!barrier || QDELETED(barrier))
		return FALSE
	unresolved_living_arrival_barriers ||= list()
	unresolved_living_arrival_barriers |= barrier
	var/intact = barrier.matches_footprint(expected_footprint)
	var/intact_text = intact ? "yes" : "no"
	var/violation_text = barrier.violation_reason || "none"
	log_runtime("Retained an unresolved apartment living-arrival barrier after '[reason || APARTMENT_UNLOAD_FAILURE_PHYSICAL]' (footprint intact: [intact_text]; violation: [violation_text]).")
	return intact

/// Resolves the server-owned container from coordinate authority first. Area ownership is only a compatibility
/// fallback because a yielding template replacement can change a turf's area before the unload guard is released.
/datum/controller/subsystem/apartments/proc/container_for_governed_apartment_turf(turf/location)
	var/datum/apartment_layout_policy/layout = layout_policy_by_turf[location]
	var/datum/container = layout?.container_ref?.resolve()
	return container || container_for_owned_apartment_turf(location)

/// Destination-side unload gate shared by ordinary Move(), forceMove(), and abstract_move(). Egress has no
/// listener because its destination lies outside the governed footprint; arrivals into nested containers are
/// caught when the base movement funnel walks the destination's ancestor chain to this turf.
/datum/controller/subsystem/apartments/proc/on_condo_turf_pre_arrival(
	turf/source,
	atom/movable/arrived,
	atom/old_loc,
	movement_kind,
	final_check,
)
	SIGNAL_HANDLER
	var/datum/container = container_for_governed_apartment_turf(source)
	if(!container || !is_apartment_unload_in_progress(container) || !apartment_arrival_contains_living(arrived))
		return NONE
	return COMPONENT_ATOM_BLOCK_MOVABLE_ARRIVAL

/datum/controller/subsystem/apartments/proc/on_condo_turf_entered(turf/source, atom/movable/arrived, atom/old_loc)
	SIGNAL_HANDLER
	handle_condo_cap_arrival(source, arrived, old_loc)

/datum/controller/subsystem/apartments/proc/on_condo_turf_initialized(turf/source, atom/movable/arrived, mapload)
	SIGNAL_HANDLER
	var/datum/container = container_for_governed_apartment_turf(source)
	if(container && is_apartment_unload_in_progress(container) && apartment_arrival_contains_living(arrived))
		var/turf/ejection_turf = resolve_apartment_exterior_turf(container) || find_safe_turf()
		if(!ejection_turf || !arrived.forceMove(ejection_turf))
			quarantine_apartment_container(container, APARTMENT_UNLOAD_FAILURE_EVACUATION)
			log_runtime("Apartment unload could not eject newly initialized living contents from [AREACOORD(source)]; physical clearing remains blocked.")
		return
	if(mapload)
		return
	handle_condo_cap_arrival(source, arrived, null)

/// Silently tries to stash `thing` into `candidate`'s hands, then pockets/worn slots, then worn/held storage -
/// the same fallback chain equip_to_best_slot() walks, minus its own chat message.
/proc/condo_try_stash_in_mob(obj/item/thing, mob/living/candidate)
	if(QDELETED(candidate) || QDELETED(thing))
		return FALSE
	if(candidate.put_in_active_hand(thing, ignore_animation = TRUE))
		return TRUE
	var/hand = candidate.get_empty_held_index_for_side(LEFT_HANDS) || candidate.get_empty_held_index_for_side(RIGHT_HANDS)
	if(hand && candidate.put_in_hand(thing, hand, ignore_anim = TRUE))
		return TRUE
	if(candidate.equip_to_appropriate_slot(thing, indirect_action = TRUE))
		return TRUE
	if(candidate.active_storage?.attempt_insert(thing, candidate, messages = FALSE))
		return TRUE
	for(var/obj/item/held as anything in candidate.held_items)
		if(held?.atom_storage?.attempt_insert(thing, candidate, messages = FALSE))
			return TRUE
	var/static/list/worn_storage_priority = list(
		ITEM_SLOT_BELT,
		ITEM_SLOT_BACK,
		ITEM_SLOT_DEX_STORAGE,
		ITEM_SLOT_OCLOTHING,
		ITEM_SLOT_ICLOTHING,
	)
	for(var/slot in worn_storage_priority)
		var/obj/item/worn = candidate.get_item_by_slot(slot)
		if(worn?.atom_storage?.attempt_insert(thing, candidate, messages = FALSE))
			return TRUE
	return FALSE

/// Living mobs within view(1) of `source`, minus `exclude` - "someone standing right here," not the whole room.
/proc/condo_find_nearby_stash_candidates(turf/source, mob/living/exclude)
	var/list/candidates = list()
	for(var/mob/living/candidate in view(1, source))
		if(candidate == exclude)
			continue
		candidates += candidate
	return candidates

/// Nothing in this engine can block a placement before it lands, so this reacts after the fact: bounces `arrived`
/// back to its source, then to a nearby mob, then to the owner's lost & found, in that order, if accepting it
/// would exceed CONDO_APARTMENT_OBJECT_CAP.
/datum/controller/subsystem/apartments/proc/handle_condo_cap_arrival(turf/source, atom/movable/arrived, atom/old_loc)
	if(cap_bounce_in_progress || QDELETED(arrived) || !isobj(arrived))
		return
	var/obj/placed = arrived
	var/area/misc/condo/current_area = get_area(source)
	if(!istype(current_area) || isnull(current_area.owner_ckey))
		return
	var/container = current_area.owning_slot || current_area.reservation
	if(!container)
		return
	// A restore instantiates up to the cap's worth of objects back-to-back - never over it, so counting each one
	// (a full footprint scan per object) is pure waste.
	if(istype(container, /datum/district_slot))
		var/datum/district_slot/slot = container
		if(slot.is_loading)
			return
	if(is_apartment_runtime_architecture(placed))
		return
	var/datum/apartment_persistence_result/admission = validate_apartment_admission(placed, old_loc, source)
	if(admission.classification == APARTMENT_PERSIST_TRANSIENT)
		return
	if(admission.classification == APARTMENT_PERSIST_ALLOWED)
		var/datum/apartment_save_state/state = get_apartment_save_state(container)
		if(state)
			attach_apartment_persistence_trackers(placed, state)
			mark_apartment_dirty(container, "object_admitted")
		return

	cap_bounce_in_progress = TRUE

	// Tier 1 - return to source.
	var/mob/living/origin_mob = isliving(old_loc) ? old_loc : null
	if(origin_mob)
		if(isitem(placed) && condo_try_stash_in_mob(placed, origin_mob))
			to_chat(origin_mob, (span_notice("[placed] is returned - this apartment cannot persist it safely ([admission.reason]).")))
			cap_bounce_in_progress = FALSE
			return
	else if(old_loc && !QDELETED(old_loc) && placed.forceMove(old_loc))
		placed.visible_message(span_warning("[placed] is sent back - this apartment cannot persist it safely ([admission.reason])!"))
		cap_bounce_in_progress = FALSE
		return

	// Tier 2 - stash on any other mob standing nearby.
	if(isitem(placed))
		for(var/mob/living/candidate as anything in condo_find_nearby_stash_candidates(source, origin_mob))
			if(!condo_try_stash_in_mob(placed, candidate))
				continue
			to_chat(candidate, (span_warning("[placed] is returned - this apartment cannot persist it safely ([admission.reason])!")))
			cap_bounce_in_progress = FALSE
			return

	// Tier 3 - the owner's lost & found.
	if(SSapartments.stash_lost_item(current_area.owner_ckey, current_area.owner_slot_index, placed))
		placed.visible_message(span_warning("[placed] can't fit - it's been sent to the apartment's mailbox for later retrieval!"))
		cap_bounce_in_progress = FALSE
		return

	// Absolute last resort - the lost & found is also full.
	var/turf/ejection_turf = resolve_apartment_exterior_turf(container) || find_safe_turf()
	if(ejection_turf)
		placed.forceMove(ejection_turf)
	placed.visible_message(span_warning("[placed] was ejected because this apartment cannot persist it safely ([admission.reason])."))
	log_runtime("Apartment ([current_area.owner_ckey]::[current_area.owner_slot_index]) rejected [placed.type] after arrival: [admission.reason].")
	cap_bounce_in_progress = FALSE

/// Whether `placed` should count against CONDO_APARTMENT_OBJECT_CAP right now - same predicate as what a save
/// would actually capture, so the live cap and the save-time cap can't drift apart.
/proc/counts_against_condo_cap(obj/placed)
	return condo_safe_to_persist(placed)

/// Runtime-only architecture is owned by the template/layout rather than the owner's content graph.
/proc/is_apartment_runtime_architecture(obj/placed)
	return is_apartment_shell_protected(placed) \
		|| is_district_block_architecture(placed) \
		|| istype(placed, /obj/structure/apartment_panel) \
		|| istype(placed, /obj/structure/apartment_mailbox)

/// Follows only object containment to a turf. Items carried by mobs are inventory, not apartment content.
/proc/get_apartment_content_turf(atom/location)
	var/atom/cursor = location
	while(isobj(cursor))
		cursor = cursor.loc
	return isturf(cursor) ? cursor : null

/datum/controller/subsystem/apartments/proc/container_for_owned_apartment_turf(turf/location)
	if(!location)
		return null
	var/area/misc/condo/current_area = get_area(location)
	if(!istype(current_area) || isnull(current_area.owner_ckey))
		return null
	var/container = current_area.owning_slot || current_area.reservation
	if(!container)
		return null
	if(!(location in get_apartment_turfs(container)))
		return null
	return container

/// Depth the incoming root will have after placement. A top-level turf placement is depth zero.
/proc/apartment_destination_depth(atom/new_loc)
	var/depth = 0
	var/atom/cursor = new_loc
	while(isobj(cursor))
		depth++
		cursor = cursor.loc
	return depth

/// Shared live-placement decision: destination graph without the moving subtree, followed by that subtree at its
/// prospective depth. Existing roots use budget-only traversal, avoiding get_save_vars() calls on every item.
/datum/controller/subsystem/apartments/proc/validate_apartment_admission(obj/root, atom/old_loc, atom/new_loc)
	if(!root || QDELETED(root))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_UNKNOWN_TYPE)
	var/turf/destination_turf = get_apartment_content_turf(new_loc)
	var/container = container_for_owned_apartment_turf(destination_turf)
	if(!container)
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_ALLOWED, APARTMENT_PERSIST_REASON_ALLOWED)
	if(is_apartment_unload_in_progress(container))
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_UNLOADING)
	var/top_level = isturf(new_loc)
	var/destination_depth = apartment_destination_depth(new_loc)

	if(isobj(new_loc))
		var/obj/destination_container = new_loc
		var/persistent_children = 0
		for(var/atom/existing_child as anything in destination_container.contents)
			if(existing_child == root)
				continue
			var/datum/apartment_persistence_result/child_classification = persistence_policy.classify_live_atom(existing_child)
			if(child_classification.classification == APARTMENT_PERSIST_TRANSIENT)
				continue
			if(child_classification.classification != APARTMENT_PERSIST_ALLOWED)
				return child_classification
			persistent_children++
		if(persistent_children >= CONDO_CONTAINER_CONTENTS_CAP)
			return new /datum/apartment_persistence_result(APARTMENT_PERSIST_DENIED, APARTMENT_PERSIST_REASON_CHILD_CAP)

	var/datum/apartment_persistence_budget/budget = new
	var/list/visited = list()
	for(var/turf/current_turf as anything in get_apartment_turfs(container))
		for(var/obj/existing_root as anything in current_turf)
			if(is_multi_tile_object(existing_root) && existing_root.loc != current_turf)
				continue
			if(is_apartment_runtime_architecture(existing_root))
				continue
			var/datum/apartment_persistence_result/existing_classification = persistence_policy.classify_live_atom(existing_root)
			if(existing_classification.classification == APARTMENT_PERSIST_TRANSIENT)
				continue
			if(existing_classification.classification != APARTMENT_PERSIST_ALLOWED)
				return existing_classification
			var/datum/apartment_persistence_result/existing_result = persistence_policy.measure_live_subtree(existing_root, 0, TRUE, budget, visited, FALSE, root)
			if(existing_result.classification != APARTMENT_PERSIST_ALLOWED)
				return existing_result
	return persistence_policy.measure_live_subtree(root, destination_depth, top_level, budget, visited)

/datum/controller/subsystem/apartments/proc/validate_apartment_container_insertion(obj/container, obj/inserted)
	if(!container || !inserted)
		return new /datum/apartment_persistence_result(APARTMENT_PERSIST_ALLOWED, APARTMENT_PERSIST_REASON_ALLOWED)
	return validate_apartment_admission(inserted, inserted.loc, container)

/// A bounded emergency destination outside the governed footprint.
/datum/controller/subsystem/apartments/proc/resolve_apartment_exterior_turf(container)
	var/list/footprint = get_apartment_turfs(container)
	if(!length(footprint))
		return null
	var/list/footprint_lookup = list()
	for(var/turf/current as anything in footprint)
		footprint_lookup[current] = TRUE
	for(var/turf/current as anything in footprint)
		for(var/direction in GLOB.cardinals)
			var/turf/candidate = get_step(current, direction)
			if(!candidate || footprint_lookup[candidate] || candidate.density || isspaceturf(candidate))
				continue
			return candidate
	return null

/// Live count of everything currently counting against the outer object cap. Runs on every qualifying arrival in
/// an owned apartment, so it takes the turf list directly rather than building a full bounds list to read one field.
/datum/controller/subsystem/apartments/proc/count_condo_persistable_objects(container)
	var/list/footprint = get_apartment_turfs(container)
	if(!footprint)
		return 0
	var/count = 0
	for(var/turf/current_turf as anything in footprint)
		for(var/obj/placed as anything in current_turf)
			// Same multi-tile dedupe as the save-time scan, or one big object counts once per overlapped turf.
			if(is_multi_tile_object(placed) && placed.loc != current_turf)
				continue
			if(counts_against_condo_cap(placed))
				count++
	return count

/// The separate live per-container insertion cap - layered on top of (never replacing) each container's own base
/// max_slots/storage_capacity, and a no-op for anything not currently inside an owned apartment.
/proc/condo_container_insertion_allowed(obj/container, obj/inserted)
	var/datum/apartment_persistence_result/result = SSapartments?.validate_apartment_container_insertion(container, inserted)
	return !result || result.classification == APARTMENT_PERSIST_ALLOWED
