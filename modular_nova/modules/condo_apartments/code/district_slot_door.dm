/// A physical entrance to one district apartment unit - the front door, or a secondary/balcony door, wired to
/// the same resolved_slot by SSdistricts.register_block_instance(). Opening it ensures the unit's saved content
/// is loaded before the door's own open animation runs and the player walks through - never a teleport.
/obj/machinery/door/airlock/district_slot
	name = "unit airlock"
	/// Set once by SSdistricts.register_block_instance() - pushed, never lazily resolved.
	var/datum/district_slot/resolved_slot
	/// Whether this door currently requires the owner's own identity to open - independent per door.
	var/owner_locked = FALSE

/// The slot's front door - the one whose position/dir the interior template aligns/rotates against, and whose
/// room_type picks which interior template the slot uses at all.
/obj/machinery/door/airlock/district_slot/front_door
	name = "unit front door"
	/// Which interior template this slot uses, resolved against its district's interior_template_keys_by_room_type.
	var/room_type = "normal"

/// A front door for a corner-positioned unit - place a district_unit_mirror marker on the tile to flip left/right.
/obj/machinery/door/airlock/district_slot/front_door/corner
	room_type = "corner"

/// Refuses to open (rather than onto an unpopulated footprint) if ensure_slot_loaded() actually fails.
/obj/machinery/door/airlock/district_slot/open(forced = DEFAULT_DOOR_CHECKS)
	if(resolved_slot && !SSapartments.ensure_slot_loaded(resolved_slot))
		return FALSE
	return ..()

/// Whether `accessor` may open this door right now, beyond the base airlock's own power/bolt/emag checks.
/obj/machinery/door/airlock/district_slot/allowed(mob/accessor)
	. = ..()
	if(!. || !resolved_slot)
		return .
	if(!resolved_slot.owner_ckey)
		return FALSE
	if(!owner_locked)
		return .
	return accessor?.ckey == resolved_slot.owner_ckey

/// Owner-only quick toggle, alt-click.
/obj/machinery/door/airlock/district_slot/click_alt(mob/user)
	if(!resolved_slot || user.ckey != resolved_slot.owner_ckey)
		return NONE
	owner_locked = !owner_locked
	to_chat(user, span_notice("You [owner_locked ? "lock" : "unlock"] the door."))
	return CLICK_ACTION_SUCCESS
