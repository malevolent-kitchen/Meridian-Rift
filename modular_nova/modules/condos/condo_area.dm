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

/area/misc/condo/Exited(atom/movable/gone, direction)
	. = ..()
	if(ismob(gone))
		var/condo_still_rockin = FALSE
		var/list/living_mobs = get_all_contents_type(/mob/living) //Got to catch anyone hiding in anything
		for(var/mob/living/living_mob in living_mobs) //Check to see if theres any living mobs with a mind left.
			if(living_mob.mind)
				condo_still_rockin = TRUE
				break

		if(condo_still_rockin)
			dont_come_knockin(gone)
		else
			burn_the_sheets(gone)

/// Still somebody in the condo; just leave peacibly.
/area/misc/condo/proc/dont_come_knockin(atom/movable/gone)
	log_game("[gone] has left condo [condo_room?.id]")

/// Nobody left inside! For an owned apartment, hand off to SSapartments to save-then-release instead. Otherwise
/// (ordinary shared-room-number condo), remove this condo from the active list and unload it destructively.
/area/misc/condo/proc/burn_the_sheets(atom/movable/gone)
	if(!isnull(owner_ckey))
		// force_unload = FALSE - an ordinary exit only saves, it doesn't unload; a district apartment stays
		// loaded/furnished until sold or its whole district empty-times-out.
		SSapartments.reset_owned_apartment(src, gone, force_unload = FALSE)
		return
	// District block hallways and vacant unit shells are plain /area/misc/condo instances too, but they're permanent
	// architecture with nothing to tear down - and running the teardown below on one walks the whole block's contents
	// and force-moves to a null parent_object every time somebody steps out of a hallway.
	if(isnull(condo_room) && isnull(parent_object) && isnull(reservation))
		return
	log_game("[gone] has left condo [condo_room?.id]")
	eject_blacklisted_items(get_turf(parent_object))
	if(isnull(reservation))
		return
	var/datum/condo_room/room_to_delete = condo_room
	var/datum/turf_reservation/reservation_to_delete = reservation
	for(var/turf/turf_to_empty as anything in reservation_to_delete.reserved_turfs) //remove this once clearing turf reservations is actually reliable
		turf_to_empty.empty()
	condo_room = null
	reservation = null
	if(room_to_delete)
		SScondos.active_condos -= room_to_delete.id
		qdel(room_to_delete)
	parent_object = null
	qdel(reservation_to_delete)

/// Force-moves any blacklisted/contraband atoms out of the condo to the given destination, rescuing them from
/// deletion. Shared between the ordinary and owned-apartment reset paths. `destination` can arrive null (e.g.
/// `gone` already mid-Destroy()) - falls back to somewhere within the apartment itself, and skips ejection
/// entirely only if truly nothing resolves.
/area/misc/condo/proc/eject_blacklisted_items(destination)
	if(!destination)
		destination = owning_slot?.bottom_left
	if(!destination && reservation)
		destination = reservation.bottom_left_turfs[1]
	if(!destination)
		return
	var/list/all_atoms = get_all_contents()
	for(var/atom/movable/potential_blacklisted_atom in all_atoms)
		// /obj/effect/abstract specifically (not a blanket iseffect()) - a mirror's own reflection_holder, engine
		// rendering bookkeeping that must never be force-moved out from under its component.
		if(istype(potential_blacklisted_atom, /obj/effect/abstract))
			continue
		if(is_type_in_list(potential_blacklisted_atom, SScondos.item_blacklist) || HAS_TRAIT(potential_blacklisted_atom, TRAIT_CONTRABAND))
			potential_blacklisted_atom.forceMove(destination)
