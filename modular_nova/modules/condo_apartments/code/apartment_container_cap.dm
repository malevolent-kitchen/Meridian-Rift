// Live enforcement for the outer per-apartment object cap (reject at placement, not just at save) and the
// separate live per-container insertion cap.

/// Registers SSapartments as a listener on every given turf for both move-arrivals and new()-arrivals - Entered()
/// alone never fires for new()-instantiated atoms in this engine. A district slot's footprint never changes
/// identity for the round, so it registers exactly once and is never unregistered; a legacy floating apartment
/// registers per load instead.
/datum/controller/subsystem/apartments/proc/register_condo_cap_signals(list/turfs)
	for(var/turf/reserved_turf as anything in turfs)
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
		UnregisterSignal(reserved_turf, list(COMSIG_ATOM_ABSTRACT_ENTERED, COMSIG_ATOM_AFTER_SUCCESSFUL_INITIALIZED_ON))

/datum/controller/subsystem/apartments/proc/on_condo_turf_entered(turf/source, atom/movable/arrived, atom/old_loc)
	SIGNAL_HANDLER
	handle_condo_cap_arrival(source, arrived, old_loc)

/datum/controller/subsystem/apartments/proc/on_condo_turf_initialized(turf/source, atom/movable/arrived, mapload)
	SIGNAL_HANDLER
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
	// A turf-to-turf move within the same apartment can't change the top-level count - skip it. This also breaks
	// the recursion a bounce-back would otherwise cause (the bounced item re-arriving fires this handler again).
	// A drop from hands or a removal from a container still counts: old_loc isn't a turf for those.
	if(isturf(old_loc) && get_area(old_loc) == current_area)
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
	if(!counts_against_condo_cap(placed))
		return
	if(count_condo_persistable_objects(container) <= CONDO_APARTMENT_OBJECT_CAP)
		return

	cap_bounce_in_progress = TRUE

	// Tier 1 - return to source.
	var/mob/living/origin_mob = isliving(old_loc) ? old_loc : null
	if(origin_mob)
		if(isitem(placed) && condo_try_stash_in_mob(placed, origin_mob))
			to_chat(origin_mob, (span_notice("[placed] is returned - this apartment can't hold any more items!")))
			cap_bounce_in_progress = FALSE
			return
	else if(old_loc && !QDELETED(old_loc) && placed.forceMove(old_loc))
		placed.visible_message(span_warning("[placed] is sent back - this apartment can't hold any more!"))
		cap_bounce_in_progress = FALSE
		return

	// Tier 2 - stash on any other mob standing nearby.
	if(isitem(placed))
		for(var/mob/living/candidate as anything in condo_find_nearby_stash_candidates(source, origin_mob))
			if(!condo_try_stash_in_mob(placed, candidate))
				continue
			to_chat(candidate, (span_warning("[placed] is returned - this apartment can't hold any more items!")))
			cap_bounce_in_progress = FALSE
			return

	// Tier 3 - the owner's lost & found.
	if(SSapartments.stash_lost_item(current_area.owner_ckey, current_area.owner_slot_index, placed))
		placed.visible_message(span_warning("[placed] can't fit - it's been sent to the apartment's mailbox for later retrieval!"))
		cap_bounce_in_progress = FALSE
		return

	// Absolute last resort - the lost & found is also full.
	placed.visible_message(span_warning("This apartment can't hold any more and [placed] won't be saved."))
	cap_bounce_in_progress = FALSE

/// Whether `placed` should count against CONDO_APARTMENT_OBJECT_CAP right now - same predicate as what a save
/// would actually capture, so the live cap and the save-time cap can't drift apart.
/proc/counts_against_condo_cap(obj/placed)
	return condo_safe_to_persist(placed)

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
/proc/condo_container_insertion_allowed(obj/container)
	var/area/misc/condo/current_area = get_area(container)
	if(!istype(current_area) || isnull(current_area.owner_ckey))
		return TRUE
	return length(container.contents) < CONDO_CONTAINER_CONTENTS_CAP
