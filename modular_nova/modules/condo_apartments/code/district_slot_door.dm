/// A physical entrance to one district apartment unit - the front door, or a secondary/balcony door, wired to
/// the same resolved_slot by SSdistricts.register_block_instance(). Opening it ensures the unit's saved content
/// is loaded before the door's own open animation runs and the player walks through - never a teleport.
/obj/machinery/door/airlock/district_slot
	name = "unit airlock"
	/// Set once by SSdistricts.register_block_instance() - pushed, never lazily resolved.
	var/datum/district_slot/resolved_slot

/// The slot's front door - the one the interior template aligns to (and rotates/mirrors against, via the
/// orientation markers on its tile), and whose room_type picks which interior template the slot uses at all.
/obj/machinery/door/airlock/district_slot/front_door
	name = "unit front door"
	/// Which interior template this slot uses, resolved against its district's interior_template_keys_by_room_type.
	var/room_type = "normal"

/// A front door for a corner-positioned unit - place a district_unit_mirror marker on the tile to flip left/right.
/obj/machinery/door/airlock/district_slot/front_door/corner
	room_type = "corner"

/// A front door for a top-floor penthouse. Nothing enforces the floor or the count per building - that's the
/// mapper's call, same as which units are corners.
/obj/machinery/door/airlock/district_slot/front_door/penthouse
	room_type = "penthouse"

/// A vacant slot needs no load - the door just opens onto the block's own shell, so prospective buyers can look
/// around. Only an owned slot's load failure keeps the door shut (better than opening onto a missing interior).
/obj/machinery/door/airlock/district_slot/open(forced = DEFAULT_DOOR_CHECKS)
	if(SSapartments.is_district_slot_entry_blocked(resolved_slot))
		return FALSE
	if(resolved_slot?.owner_ckey && !SSapartments.ensure_slot_loaded(resolved_slot))
		return FALSE
	return ..()

/// Beyond the base airlock's own power/bolt/emag checks: a vacant unit opens for anyone (so it can be viewed
/// before buying), an unlocked owned unit opens for anyone, a locked one only for its owner.
/obj/machinery/door/airlock/district_slot/allowed(mob/accessor)
	. = ..()
	if(!. || !resolved_slot?.owner_ckey || !resolved_slot.owner_locked)
		return .
	return is_apartment_owner_identity(accessor, resolved_slot.owner_ckey, resolved_slot.owner_slot_index)

/// A unit door runs on the block's own supply from outside, so the unit's circuit breaker - which works by
/// cutting its area's power channels - never reaches it.
/obj/machinery/door/airlock/district_slot/power_change()
	SHOULD_CALL_PARENT(FALSE)
	return

/// Owner-only quick toggle, alt-click. The lock lives on the slot, not this door - every door of the unit
/// (front and balcony alike) locks and unlocks together, and the state survives the doors themselves being
/// destroyed and recreated by a district unload/reload.
/obj/machinery/door/airlock/district_slot/click_alt(mob/user)
	if(!resolved_slot?.owner_ckey || SSapartments.is_district_slot_entry_blocked(resolved_slot))
		return NONE
	if(!is_apartment_owner_identity(user, resolved_slot.owner_ckey, resolved_slot.owner_slot_index))
		return NONE
	resolved_slot.owner_locked = !resolved_slot.owner_locked
	SSdistricts.write_unit_to_registry(resolved_slot) // survives a restart too
	balloon_alert(user, resolved_slot.owner_locked ? "unit locked" : "unit unlocked")
	return CLICK_ACTION_SUCCESS
