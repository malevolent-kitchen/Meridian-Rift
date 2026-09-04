#define APARTMENT_SELL_BACK_FRACTION 0.75

/// Exact, short-lived payment capability for one Real Estate operation. The account alone is not sufficient:
/// the same program must still live in the same computer, with the same inserted card resolving to that account.
/datum/apartment_payment_authority
	VAR_FINAL/datum/weakref/program_ref
	VAR_FINAL/datum/weakref/account_ref
	VAR_FINAL/datum/weakref/computer_ref
	VAR_FINAL/datum/weakref/id_card_ref

/datum/apartment_payment_authority/New(
	datum/computer_file/program/real_estate/program,
	datum/bank_account/account,
	obj/item/modular_computer/computer,
	obj/item/card/id/id_card,
)
	program_ref = WEAKREF(program)
	account_ref = WEAKREF(account)
	computer_ref = WEAKREF(computer)
	id_card_ref = WEAKREF(id_card)

/datum/apartment_payment_authority/proc/resolve_account()
	var/datum/bank_account/account = account_ref?.resolve()
	return QDELETED(account) ? null : account

/datum/apartment_payment_authority/proc/is_current(datum/computer_file/program/real_estate/expected_program)
	var/datum/computer_file/program/real_estate/program = program_ref?.resolve()
	var/datum/bank_account/account = resolve_account()
	var/obj/item/modular_computer/computer = computer_ref?.resolve()
	var/obj/item/card/id/id_card = id_card_ref?.resolve()
	return program && program == expected_program && !QDELETED(program) \
		&& account && computer && !QDELETED(computer) && id_card && !QDELETED(id_card) \
		&& program.current_user == account && program.computer == computer \
		&& computer.stored_id == id_card && id_card.registered_account == account

/datum/computer_file/program/real_estate
	filename = "realestate"
	filedesc = "Nanotrasen Real Estate Portal"
	downloader_category = PROGRAM_CATEGORY_SERVICE
	program_open_overlay = "generic"
	extended_desc = "An application for browsing, purchasing, and managing private housing."
	size = 2
	tgui_id = "RealEstate"
	program_icon = "house"
	can_run_on_flags = PROGRAM_ALL
	/// Reference to the account of whoever's ID is currently inserted - used only for payment, never for ownership identity.
	var/datum/bank_account/current_user
	/// Which district's unit listing to include in ui_data() - client-driven (see "select_district" below), stored
	/// server-side rather than trusted from the client on every poll, same reasoning as current_user above.
	var/selected_district_id

/datum/computer_file/program/real_estate/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	var/mob/user = ui.user
	current_user = computer.stored_id?.registered_account

	switch(action)
		if("buy_fresh")
			buy_fresh_apartment(params["template_key"], user)
		if("select_district")
			selected_district_id = params["district_id"]
		if("buy_specific_unit")
			buy_specific_unit(params["district_id"], text2num(params["building_number"]), text2num(params["unit_number"]), user)
		if("sell_apartment")
			sell_apartment(user)
		if("go_home")
			go_home(user)
		if("return_to_station")
			return_to_station(user)

/datum/computer_file/program/real_estate/ui_data(mob/user)
	var/list/data = list()

	current_user = computer.stored_id?.registered_account
	data["has_account"] = !isnull(current_user)
	data["balance"] = current_user?.account_balance

	var/datum/apartment_mob_identity/identity = capture_apartment_mob_identity(user)
	var/list/record = get_operator_apartment_record(user, identity)
	if(record)
		data["my_apartment"] = list(
			"template_key" = record["template_key"],
			"contents_version" = record["contents_version"] || 0,
			"last_saved_at" = record["last_saved_at"],
			"sell_back_price" = round(record["purchase_price_paid"] * APARTMENT_SELL_BACK_FRACTION),
		)
	else
		data["my_apartment"] = null

	var/list/fresh_listings = list()
	for(var/template_name in SScondos.condo_templates)
		var/datum/map_template/condo/current_template = SScondos.condo_templates[template_name]
		if(!current_template.purchasable)
			continue
		fresh_listings += list(list(
			"template_key" = template_name,
			"display_name" = current_template.name,
			"base_price" = current_template.base_price,
			"width" = current_template.width,
			"height" = current_template.height,
		))
	data["fresh_listings"] = fresh_listings

	var/list/district_summaries = list()
	for(var/district_id in SSdistricts.districts)
		var/datum/district/district = SSdistricts.districts[district_id]
		district_summaries += list(list(
			"district_id" = district_id,
			"display_name" = district.display_name,
			"vacant_count" = district.vacant_count,
			"total_units" = district.total_units,
		))
	data["districts"] = district_summaries
	data["selected_district_id"] = selected_district_id
	data["district_listing"] = selected_district_id ? SSdistricts.get_district_listing(selected_district_id) : null
	data["can_return_to_station"] = !isnull(SSapartments.get_return_location(user))

	return data

/// The apartment record owned by whoever's currently operating this program, or null - identity comes from the
/// mob's own ckey + character slot, never from whichever ID happens to be inserted (that's only used for payment).
/datum/computer_file/program/real_estate/proc/get_operator_apartment_record(mob/user, datum/apartment_mob_identity/identity)
	identity ||= capture_apartment_mob_identity(user)
	if(!identity?.is_current(user))
		return null
	var/list/record = SSapartments.get_apartment_record(identity.owner_ckey, identity.owner_slot_index)
	return identity.is_current(user) ? record : null

/// Captures the exact account-bearing container chain. This rejects direct/server-side calls that do not originate
/// from an installed program with a concrete ID card, rather than treating mutable current_user as authority alone.
/datum/computer_file/program/real_estate/proc/capture_payment_authority()
	var/obj/item/modular_computer/captured_computer = computer
	var/obj/item/card/id/captured_id = captured_computer?.stored_id
	var/datum/bank_account/captured_account = current_user
	if(!captured_computer || QDELETED(captured_computer) || !captured_id || QDELETED(captured_id) \
		|| !captured_account || QDELETED(captured_account) || captured_id.registered_account != captured_account)
		return null
	return new /datum/apartment_payment_authority(src, captured_account, captured_computer, captured_id)

/// Injectable only for the focused transaction tests; production always resolves the live district subsystem.
/datum/computer_file/program/real_estate/proc/get_district_controller()
	return SSdistricts

/// Reauthenticates the exact target plus the district subsystem's private in-flight publication after top-up.
/datum/computer_file/program/real_estate/proc/claimed_slot_authority_is_current(
	datum/controller/subsystem/districts/district_controller,
	datum/district_slot/slot,
	datum/district_slot/expected_slot,
	datum/apartment_mob_identity/identity,
)
	if(!district_controller || !slot || slot != expected_slot || !identity)
		return FALSE
	var/key = district_controller.owner_key(identity.owner_ckey, identity.owner_slot_index)
	var/datum/district_claim_transition/transition = key ? district_controller.claim_transitions_by_owner[key] : null
	return key && district_controller.slots_by_owner[key] == slot \
		&& slot.owner_ckey == identity.owner_ckey \
		&& slot.owner_slot_index == identity.owner_slot_index \
		&& slot.owner_display_name == identity.owner_display_name \
		&& transition?.slot == slot \
		&& district_controller.claim_transition_matches_publication(transition)

/datum/computer_file/program/real_estate/proc/buy_fresh_apartment(template_key, mob/user)
	var/datum/apartment_mob_identity/identity = capture_apartment_mob_identity(user)
	if(!identity)
		return
	var/datum/apartment_payment_authority/payment_authority = capture_payment_authority()
	var/datum/bank_account/payment_account = payment_authority?.resolve_account()
	if(get_operator_apartment_record(user, identity))
		to_chat(user, span_warning("You already own an apartment."))
		return

	var/datum/map_template/condo/chosen_template = SScondos.condo_templates[template_key]
	if(!chosen_template || !chosen_template.purchasable)
		to_chat(user, span_warning("That listing isn't available."))
		return
	if(!payment_authority?.is_current(src) || !identity.is_current(user))
		to_chat(user, span_warning("No account found. Insert an ID card."))
		return
	if(!payment_account.has_money(chosen_template.base_price))
		to_chat(user, span_warning("You can't afford that."))
		return

	if(finalize_apartment_purchase(identity.owner_ckey, identity.owner_slot_index, identity.owner_display_name, payment_account, template_key, chosen_template.base_price))
		to_chat(user, span_notice("You've purchased [chosen_template.name]!"))
	else
		to_chat(user, span_warning("The apartment records could not be committed. You were not charged."))

/// District-based purchase - the player picks a specific district + unit number, not a template; the interior is
/// standardized per room_type. Claims the physical unit first (server-revalidated) and only charges/writes a
/// record if that succeeds, so losing a race to another buyer never costs anything.
/datum/computer_file/program/real_estate/proc/buy_specific_unit(district_id, building_number, unit_number, mob/user)
	var/datum/apartment_mob_identity/identity = capture_apartment_mob_identity(user)
	if(!identity)
		return
	// Everything below the claim can cross a yielding district top-up. Capture every player/account identity once;
	// UI polling, ID swaps, disconnects, and mind transfer must not redirect payment, entitlement, or rollback.
	var/datum/apartment_payment_authority/payment_authority = capture_payment_authority()
	var/datum/bank_account/payment_account = payment_authority?.resolve_account()
	if(get_operator_apartment_record(user, identity))
		to_chat(user, span_warning("You already own an apartment."))
		return

	var/datum/controller/subsystem/districts/district_controller = get_district_controller()
	if(!district_controller)
		to_chat(user, span_warning("That unit isn't available."))
		return
	var/datum/district_definition/definition = district_controller.district_definitions[district_id]
	var/datum/district_slot/target_slot = district_controller.get_slot_by_unit_number(district_id, building_number, unit_number)
	var/datum/map_template/condo/interior_template = definition?.interior_templates_by_room_type?[target_slot?.room_type]
	if(!target_slot || !interior_template || !interior_template.district_interior)
		to_chat(user, span_warning("That unit isn't available."))
		return
	if(!payment_authority?.is_current(src) || !identity.is_current(user))
		to_chat(user, span_warning("No account found. Insert an ID card."))
		return
	if(!payment_account.has_money(interior_template.base_price))
		to_chat(user, span_warning("You can't afford that."))
		return

	var/datum/district_slot/slot = district_controller.claim_specific_unit(
		district_id,
		building_number,
		unit_number,
		identity.owner_ckey,
		identity.owner_slot_index,
		identity.owner_display_name,
	)
	if(!slot)
		to_chat(user, span_warning("That unit's already taken - pick another."))
		return
	if(!identity.is_current(user) \
		|| !payment_authority.is_current(src) \
		|| !claimed_slot_authority_is_current(district_controller, slot, target_slot, identity))
		if(district_controller.rollback_claim_transition(slot, identity.owner_ckey, identity.owner_slot_index))
			to_chat(user, span_warning("Your apartment purchase authorization changed. You were not charged, and the unit was released."))
		else
			to_chat(user, span_warning("Your apartment purchase authorization changed. You were not charged, and the unit was quarantined for administrator recovery."))
		return

	if(!finalize_apartment_purchase(identity.owner_ckey, identity.owner_slot_index, identity.owner_display_name, payment_account, interior_template.name, interior_template.base_price, list(
		"district_id" = district_id,
		"block_instance_id" = slot.block_instance.block_instance_id,
		"slot_index" = slot.slot_index,
	)))
		if(district_controller.rollback_claim_transition(slot, identity.owner_ckey, identity.owner_slot_index))
			to_chat(user, span_warning("The apartment records could not be committed. You were not charged, and the unit was released."))
		else
			to_chat(user, span_warning("The apartment records could not be committed. You were not charged, and the unit was quarantined for administrator recovery."))
		return
	if(!district_controller.complete_claim_transition(slot, identity.owner_ckey, identity.owner_slot_index))
		to_chat(user, span_warning("Your apartment record was committed, but the unit failed its final ownership check and was quarantined. Contact an administrator."))
		return
	to_chat(user, span_notice("You've purchased [definition.display_name], [definition.building_display_name(building_number)], Unit [unit_number]!"))

/// Shared by buy_fresh_apartment() and buy_specific_unit() - identical payment + record write either way, only
/// how the template/unit was resolved differs. extra_record_fields lets the district path fold in its own
/// recovery breadcrumbs without this proc needing to know anything about districts.
/datum/computer_file/program/real_estate/proc/finalize_apartment_purchase(owner_ckey, owner_slot_index, owner_display_name, datum/bank_account/payment_account, template_key, base_price, list/extra_record_fields)
	if(!payment_account || QDELETED(payment_account) || !payment_account.adjust_money(-base_price, "Real Estate: purchased [template_key]"))
		return FALSE
	if(SSapartments.create_apartment_entitlement(owner_ckey, owner_slot_index, owner_display_name, template_key, extra_record_fields))
		return TRUE
	if(!QDELETED(payment_account))
		payment_account.adjust_money(base_price, "Real Estate: apartment record commit failed")
	return FALSE

/// Sells the apartment back to Nanotrasen for a fraction of what the owner paid - no player-to-player resale.
/// Checkpoints and unloads before deleting the entitlement. Payment is last, after every destructive step succeeds.
/datum/computer_file/program/real_estate/proc/sell_apartment(mob/user)
	if(!user?.mind)
		return
	var/owner_ckey = ckey(user.ckey)
	var/owner_slot_index = user.mind.original_character_slot_index
	var/datum/bank_account/payment_account = current_user
	var/list/record = get_operator_apartment_record(user)
	if(!record)
		to_chat(user, span_warning("You don't own an apartment."))
		return
	if(!payment_account || QDELETED(payment_account))
		to_chat(user, span_warning("No account found. Insert an ID card."))
		return

	if(!SSapartments.save_loaded_apartment_for_sale(owner_ckey, owner_slot_index))
		to_chat(user, span_warning("Your apartment could not be verified and saved, so the sale was cancelled."))
		return
	if(QDELETED(payment_account))
		to_chat(user, span_warning("The selected payment account disappeared, so the saved apartment sale was cancelled."))
		return
	if(!SSapartments.delete_apartment_record(owner_ckey, owner_slot_index))
		to_chat(user, span_warning("The apartment records could not be removed safely, so the sale was cancelled. Contact an administrator."))
		return

	SSdistricts.release_slot(owner_ckey, owner_slot_index) // no-op for a legacy owner
	SSapartments.clear_lost_and_found(owner_ckey, owner_slot_index)
	var/payout = round(record["purchase_price_paid"] * APARTMENT_SELL_BACK_FRACTION)
	payment_account.adjust_money(payout, "Real Estate: sold back [record["template_key"]]")

	to_chat(user, span_notice("You've sold your apartment back for [payout] credits."))

/// Mid-round "return to my apartment" action - the primary re-entry point, since the only physical condo
/// teleporter lives in the Centcom ghost-role lobby and is unreachable by living crew.
/datum/computer_file/program/real_estate/proc/go_home(mob/user)
	if(!get_operator_apartment_record(user))
		to_chat(user, span_warning("You don't own an apartment."))
		return
	if(!SSapartments.enter_owned_apartment(user.ckey, user.mind.original_character_slot_index, user))
		to_chat(user, span_warning("Your apartment couldn't be prepared right now. Try again in a moment."))

/// A way to leave a district and get back to the station without walking to a specific door's own exit prompt -
/// usable from anywhere. Falls back to find_safe_turf() if nothing's remembered.
/datum/computer_file/program/real_estate/proc/return_to_station(mob/user)
	var/turf/destination = SSapartments.get_return_location(user) || find_safe_turf()
	if(!destination)
		to_chat(user, span_warning("Nowhere to send you back to - try again in a moment."))
		return
	if(!user.forceMove(destination))
		return
	SSapartments.clear_return_location(user)
	do_sparks(3, FALSE, get_turf(user))
	to_chat(user, span_notice("You're sent back to the station."))

#undef APARTMENT_SELL_BACK_FRACTION
