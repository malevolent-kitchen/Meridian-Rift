/// The retrieval point for an owned apartment's lost & found - a UI kiosk onto SSapartments.lost_and_found, not a
/// real container. Legacy apartments spawn one fresh per reservation load; district apartments map one in
/// permanently, matched to its nearest front door, with ownership kept in sync by claim_specific_unit()/release_slot().
/obj/structure/apartment_mailbox
	name = "apartment mailbox"
	desc = "A small mailbox. Anything that couldn't fit in the apartment ends up here instead."
	icon = 'icons/obj/machines/wallmounts.dmi'
	icon_state = "req_comp_off"
	anchored = TRUE
	density = FALSE
	resistance_flags = INDESTRUCTIBLE | LAVA_PROOF | FIRE_PROOF | UNACIDABLE | ACID_PROOF
	/// Whose lost & found this mailbox exposes - see the type's own doc comment for how/when this gets set,
	/// which differs between the legacy and district ownership paths.
	var/owner_ckey
	var/owner_slot_index

MAPPING_DIRECTIONAL_HELPERS(/obj/structure/apartment_mailbox, 30)

/obj/structure/apartment_mailbox/Initialize(mapload)
	. = ..()
	if(mapload)
		find_and_mount_on_atom()

/// Whether `user` is this mailbox's own owner - an unlocked unit's door doesn't imply access to its mailbox too.
/obj/structure/apartment_mailbox/proc/can_access_mailbox(mob/user)
	return is_apartment_owner_identity(user, owner_ckey, owner_slot_index)

/obj/structure/apartment_mailbox/attack_hand(mob/user, list/modifiers)
	. = ..()
	if(.)
		return
	if(!can_access_mailbox(user))
		to_chat(user, span_warning("This isn't your mailbox."))
		return
	ui_interact(user)

/obj/structure/apartment_mailbox/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "ApartmentMailbox", name)
		ui.open()

/obj/structure/apartment_mailbox/ui_data(mob/user)
	var/list/data = list()
	var/list/stored = list()
	// Re-checked here, not just at the gates below - ownership can change mid-session while the UI stays open.
	if(!can_access_mailbox(user))
		data["items"] = stored
		return data
	var/key = SSapartments.owner_key(owner_ckey, owner_slot_index)
	var/list/lost_items = SSapartments.lost_and_found[key]
	for(var/obj/thing as anything in lost_items?.Copy()) // copy - pruning mutates the source mid-iteration
		// The list holds hard refs to nullspace items - something deleted from under it (decay, admin cleanup)
		// would otherwise linger as a listed-but-unretrievable husk forever.
		if(QDELETED(thing))
			lost_items -= thing
			continue
		stored += list(list(
			"name" = thing.name,
			"ref" = REF(thing),
		))
	if(lost_items && !length(lost_items))
		SSapartments.lost_and_found -= key
	data["items"] = stored
	return data

/obj/structure/apartment_mailbox/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/user = ui.user
	switch(action)
		if("retrieve")
			if(!can_access_mailbox(user))
				return
			var/key = SSapartments.owner_key(owner_ckey, owner_slot_index)
			var/obj/thing = key ? (locate(params["ref"]) in SSapartments.lost_and_found[key]) : null
			if(!istype(thing) || QDELETED(thing))
				return
			SSapartments.lost_and_found[key] -= thing
			if(!length(SSapartments.lost_and_found[key]))
				SSapartments.lost_and_found -= key
			user.put_in_hands(thing)
			. = TRUE
