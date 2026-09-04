/area/misc/condo
	name = "Condo"
	icon = 'modular_nova/modules/condos/icons/area.dmi'
	icon_state = "condo"
	requires_power = FALSE
	default_gravity = STANDARD_GRAVITY
	area_flags = NOTELEPORT | HIDDEN_AREA | UNLIMITED_FISHING | NO_DEATH_MESSAGE
	area_flags_mapping = NONE
	static_lighting = TRUE
	mood_bonus = /area/centcom/holding::mood_bonus
	mood_message = /area/centcom/holding::mood_message
	var/datum/condo_room/condo_room
	var/obj/machinery/cafe_condo_teleporter/parent_object
	var/datum/turf_reservation/reservation
	/// Set only for apartments prepared by SSapartments - null for ordinary shared-room-number condos, which is
	/// how burn_the_sheets() tells the two flows apart.
	var/owner_ckey
	var/owner_slot_index
	/// Set instead of `reservation` for an apartment living in a district block slot - null otherwise.
	/// reset_owned_apartment() branches on this to decide whether leaving means save-and-release or save-only.
	var/datum/district_slot/owning_slot
	/// This unit's lighting/breaker/climate state, driven by the wall panels inside it. Lives here because an
	/// interior template load stamps a fresh area instance over exactly one unit's footprint.
	var/datum/apartment_environment/environment

/area/misc/condo/Destroy()
	QDEL_NULL(environment)
	return ..()

/// Immutable, short-lived authority capture for a player-facing apartment operation. Keeping weak identities here
/// prevents a queued relocation or yielding map load from retaining a mob, mind, or client merely to detect drift.
/datum/apartment_mob_identity
	VAR_FINAL/datum/weakref/mob_ref
	VAR_FINAL/datum/weakref/mind_ref
	VAR_FINAL/datum/weakref/client_ref
	VAR_FINAL/had_client = FALSE
	VAR_FINAL/owner_ckey
	VAR_FINAL/owner_slot_index
	VAR_FINAL/owner_display_name

/datum/apartment_mob_identity/New(mob/user, datum/mind/captured_mind, captured_client, normalized_ckey, slot_index, display_name)
	mob_ref = WEAKREF(user)
	mind_ref = WEAKREF(captured_mind)
	client_ref = captured_client ? WEAKREF(captured_client) : null
	had_client = !isnull(captured_client)
	owner_ckey = normalized_ckey
	owner_slot_index = slot_index
	owner_display_name = copytext_char("[display_name]", 1, MAX_NAME_LEN + 1)

/// The exact player tuple is part of the capability, not just its ckey/slot values: a mind transfer, reconnect,
/// client handoff, or slot edit while a callee sleeps invalidates the operation.
/datum/apartment_mob_identity/proc/is_current(mob/user)
	var/mob/captured_mob = mob_ref?.resolve()
	var/datum/mind/captured_mind = mind_ref?.resolve()
	if(!captured_mob || captured_mob != user || QDELETED(user) || !captured_mind || user.mind != captured_mind)
		return FALSE
	var/current_client = GET_CLIENT(user)
	var/captured_client = client_ref?.resolve()
	if(had_client ? (!captured_client || current_client != captured_client) : !isnull(current_client))
		return FALSE
	return ckey(user.ckey || user.mind?.key) == owner_ckey \
		&& user.mind.original_character_slot_index == owner_slot_index

/datum/apartment_mob_identity/proc/matches_owner(ckey_value, slot_index)
	return owner_ckey == ckey(ckey_value) && owner_slot_index == slot_index

/// The one normalization boundary for every apartment admission/UI operation. expected_client is used by the
/// roundstart relocation path to prove the spawning mob is still controlled by the exact client being enqueued.
/proc/capture_apartment_mob_identity(mob/user, expected_client)
	if(!user || QDELETED(user) || !user.mind)
		return null
	var/normalized_ckey = ckey(user.ckey || user.mind?.key)
	var/slot_index = user.mind.original_character_slot_index
	var/captured_client = GET_CLIENT(user)
	if(!normalized_ckey || isnull(slot_index) || (!isnull(expected_client) && captured_client != expected_client))
		return null
	var/display_name = user.real_name || user.name || "Someone"
	return new /datum/apartment_mob_identity(user, user.mind, captured_client, normalized_ckey, slot_index, display_name)

/// Apartment ownership is per account and original character slot. Container-owned gates such as district doors
/// and mailboxes can use this without loading an interior merely to recover its area.
/proc/is_apartment_owner_identity(mob/user, owner_ckey, owner_slot_index)
	if(!user?.mind || isnull(owner_ckey) || isnull(owner_slot_index))
		return FALSE
	var/user_ckey = ckey(user.ckey || user.mind?.key)
	return user_ckey == ckey(owner_ckey) && user.mind.original_character_slot_index == owner_slot_index

/// Area-facing owner gate used by apartment interiors. A disconnected body may have lost its mob key, but its
/// mind retains the identity that entered the round.
/proc/is_apartment_owner(mob/user, area/misc/condo/unit_area)
	return istype(unit_area) && is_apartment_owner_identity(user, unit_area.owner_ckey, unit_area.owner_slot_index)

/area/misc/condo/Exited(atom/movable/gone, direction)
	. = ..()
	var/list/departing_living = gone.get_all_contents_type(/mob/living)
	if(isliving(gone))
		departing_living |= gone
	if(!length(departing_living))
		return
	var/container = owning_slot || reservation
	if(container && SSapartments.is_apartment_unload_in_progress(container))
		return
	var/owner_checkpoint_failed = FALSE
	for(var/mob/living/departing_mob as anything in departing_living)
		if(!is_apartment_owner(departing_mob, src))
			continue
		var/owner_key = SSapartments.owner_key(owner_ckey, owner_slot_index)
		if(owner_key && !SSapartments.flush_apartment_checkpoint(owner_key, "owner_departure", TRUE, TRUE))
			log_runtime("Apartment ([owner_key]) owner-departure checkpoint failed; destructive empty-area handling will remain blocked.")
			owner_checkpoint_failed = TRUE
		break
	var/condo_still_rockin = FALSE
	var/list/living_mobs = get_all_contents_type(/mob/living) //Got to catch anyone hiding in anything
	for(var/mob/living/living_mob in living_mobs) //Check to see if theres any living mobs with a mind left.
		if(living_mob.mind)
			condo_still_rockin = TRUE
			break

	if(condo_still_rockin)
		dont_come_knockin(gone)
	else if(owner_checkpoint_failed)
		// The owner is already outside, but the still-live apartment remains protected and registered so the
		// authenticated checkpoint can be retried by autosave/the bounded legacy idle sweep.
		return
	else
		burn_the_sheets(gone)

/// Still somebody in the condo; just leave peacibly.
/area/misc/condo/proc/dont_come_knockin(atom/movable/gone)
	log_game("[gone] has left condo [condo_room?.id]")

/// Nobody left inside! For an owned apartment, hand off to SSapartments to save-then-release instead. Otherwise
/// (ordinary shared-room-number condo), remove this condo from the active list and unload it destructively.
/area/misc/condo/proc/burn_the_sheets(atom/movable/gone)
	if(!isnull(owner_ckey))
		// force_unload = FALSE keeps a district apartment loaded/furnished until sale or district timeout. A legacy
		// floating reservation still saves and unloads when empty so the reservation can be released.
		SSapartments.reset_owned_apartment(src, gone, force_unload = FALSE)
		return
	// District block hallways and vacant unit shells are plain /area/misc/condo instances too, but they're permanent
	// architecture with nothing to tear down - and running the teardown below on one walks the whole block's contents
	// and force-moves to a null parent_object every time somebody steps out of a hallway.
	if(isnull(condo_room) && isnull(parent_object) && isnull(reservation))
		return
	var/datum/condo_room/room_to_delete = condo_room
	var/datum/turf_reservation/condo/reservation_to_delete = reservation
	var/obj/machinery/cafe_condo_teleporter/parent_to_clear = parent_object
	var/room_id = room_to_delete?.id
	var/turf/claim_anchor = reservation_to_delete?.bottom_left_turfs?[1]
	var/turf/ejection_destination = get_turf(parent_to_clear)
	if(!reservation_to_delete || QDELETED(reservation_to_delete))
		log_runtime("Condo room teardown found a deleted reservation publication and refused to mutate any remaining room metadata.")
		return
	if(!room_to_delete || QDELETED(room_to_delete) || !room_id \
		|| room_to_delete.reservation != reservation_to_delete \
		|| SScondos.active_condos[room_id] != room_to_delete \
		|| !claim_anchor || !(claim_anchor in reservation_to_delete.reserved_turfs) || get_area(claim_anchor) != src \
		|| QDELETED(parent_to_clear) || !ejection_destination \
		|| (ejection_destination in reservation_to_delete.reserved_turfs) \
		|| (ejection_destination in reservation_to_delete.cordon_turfs))
		reservation_to_delete.quarantined = TRUE
		reservation_to_delete.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_AUTHORITY
		log_runtime("Condo room teardown refused stale room/reservation publication; the physical claim remains withheld for recovery.")
		return
	log_game("[gone] has left condo [room_id]")
	var/ejection_succeeded = eject_blacklisted_items(ejection_destination)
	// Ejection is callback-capable. Reauthenticate every published edge before giving the reservation its release
	// capability, including the area's coordinate-level relationship to the claimed footprint.
	if(QDELETED(reservation_to_delete))
		log_runtime("Condo room '[room_id]' lost its reservation capability during denied-item ejection.")
		return
	if(QDELETED(room_to_delete))
		reservation_to_delete.quarantined = TRUE
		reservation_to_delete.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_AUTHORITY
		log_runtime("Condo room '[room_id]' lost its room capability during denied-item ejection; the physical claim remains withheld for recovery.")
		return
	if(reservation != reservation_to_delete || condo_room != room_to_delete || parent_object != parent_to_clear \
		|| room_to_delete.id != room_id || room_to_delete.reservation != reservation_to_delete \
		|| SScondos.active_condos[room_id] != room_to_delete \
		|| reservation_to_delete.bottom_left_turfs?[1] != claim_anchor \
		|| !(claim_anchor in reservation_to_delete.reserved_turfs) || get_area(claim_anchor) != src \
		|| QDELETED(parent_to_clear) || get_turf(parent_to_clear) != ejection_destination \
		|| (ejection_destination in reservation_to_delete.reserved_turfs) \
		|| (ejection_destination in reservation_to_delete.cordon_turfs))
		reservation_to_delete.quarantined = TRUE
		reservation_to_delete.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_AUTHORITY
		log_runtime("Condo room '[room_id]' changed publication during denied-item ejection; its physical claim remains withheld for recovery.")
		return
	if(ejection_succeeded != TRUE)
		reservation_to_delete.quarantined = TRUE
		reservation_to_delete.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PROTECTION
		log_runtime("Condo room '[room_id]' could not evacuate every denied object; its physical claim remains published and withheld for recovery.")
		return
	// Keep every room/area authority edge published until the guarded synchronous release has either committed the
	// complete claim to the mapping pool or retained its own quarantine evidence.
	if(reservation_to_delete.Release(TRUE) != TRUE)
		log_runtime("Condo room '[room_id]' remained published after guarded reservation release refused; administrator recovery is required.")
		return
	if(QDELETED(reservation_to_delete))
		log_runtime("Condo room '[room_id]' lost its reservation capability during guarded release; room publication was left untouched.")
		return
	if(reservation_to_delete.quarantined || reservation_to_delete.server_release_clear_guard \
		|| length(reservation_to_delete.reserved_turfs) \
		|| length(reservation_to_delete.cordon_turfs) || reservation_to_delete.release_in_progress \
		|| reservation != reservation_to_delete || condo_room != room_to_delete || parent_object != parent_to_clear \
		|| QDELETED(room_to_delete) || room_to_delete.id != room_id \
		|| room_to_delete.reservation != reservation_to_delete || SScondos.active_condos[room_id] != room_to_delete)
		reservation_to_delete.quarantined = TRUE
		reservation_to_delete.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_AUTHORITY
		log_runtime("Condo room '[room_id]' changed publication during guarded release; its empty reservation datum remains quarantined.")
		return
	condo_room = null
	reservation = null
	if(room_to_delete)
		SScondos.active_condos -= room_id
	parent_object = null
	if(!release_and_qdel_turf_reservation(reservation_to_delete))
		reservation_to_delete.quarantined = TRUE
		reservation_to_delete.quarantine_reason ||= APARTMENT_UNLOAD_FAILURE_PHYSICAL
		log_runtime("Condo room '[room_id]' released its physical claim but retained its reservation datum after final deletion refused.")
		return
	qdel(room_to_delete)

/// Force-moves any object the shared persistence policy denies out of the condo, rescuing it from deletion and
/// preventing a force-inserted unsafe object from permanently blocking a guarded unload. Runtime architecture is
/// template-owned and remains in place. Shared between ordinary and owned-apartment reset paths. `destination` can arrive null (e.g.
/// `gone` already mid-Destroy()) - falls back to somewhere within the apartment itself, and skips ejection
/// entirely only if truly nothing resolves.
/area/misc/condo/proc/eject_blacklisted_items(destination)
	if(!destination)
		destination = owning_slot?.bottom_left
	if(!destination && reservation)
		destination = reservation.bottom_left_turfs[1]
	if(!destination)
		return FALSE
	var/all_ejected = TRUE
	var/list/all_atoms = get_all_contents()
	for(var/atom/movable/potential_blacklisted_atom in all_atoms)
		// /obj/effect/abstract specifically (not a blanket iseffect()) - a mirror's own reflection_holder, engine
		// rendering bookkeeping that must never be force-moved out from under its component.
		if(istype(potential_blacklisted_atom, /obj/effect/abstract))
			continue
		if(!isobj(potential_blacklisted_atom))
			continue
		// Inventory follows a mob branch and is not apartment content; unloading must never strip a resident. A
		// multi-tile object whose primary loc belongs to another area is likewise owned by that other footprint.
		var/turf/content_turf = get_apartment_content_turf(potential_blacklisted_atom)
		if(!content_turf || get_area(content_turf) != src \
			|| is_apartment_runtime_architecture(potential_blacklisted_atom))
			continue
		var/datum/apartment_persistence_result/classification = SSapartments?.persistence_policy?.classify_live_atom(potential_blacklisted_atom)
		if(classification?.classification != APARTMENT_PERSIST_DENIED)
			continue
		if(!potential_blacklisted_atom.forceMove(destination) || potential_blacklisted_atom.loc != destination)
			all_ejected = FALSE
	return all_ejected
