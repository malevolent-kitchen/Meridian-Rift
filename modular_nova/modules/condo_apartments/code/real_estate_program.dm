#define APARTMENT_SELL_BACK_FRACTION 0.75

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

	var/list/record = get_operator_apartment_record(user)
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
/datum/computer_file/program/real_estate/proc/get_operator_apartment_record(mob/user)
	if(!user?.mind)
		return null
	return SSapartments.get_apartment_record(user.ckey, user.mind.original_character_slot_index)

/datum/computer_file/program/real_estate/proc/buy_fresh_apartment(template_key, mob/user)
	if(!user?.mind)
		return
	if(get_operator_apartment_record(user))
		to_chat(user, span_warning("You already own an apartment."))
		return

	var/datum/map_template/condo/chosen_template = SScondos.condo_templates[template_key]
	if(!chosen_template || !chosen_template.purchasable)
		to_chat(user, span_warning("That listing isn't available."))
		return
	if(!current_user)
		to_chat(user, span_warning("No account found. Insert an ID card."))
		return
	if(!current_user.has_money(chosen_template.base_price))
		to_chat(user, span_warning("You can't afford that."))
		return

	finalize_apartment_purchase(user, template_key, chosen_template.base_price)
	to_chat(user, span_notice("You've purchased [chosen_template.name]!"))

/// District-based purchase - the player picks a specific district + unit number, not a template; the interior is
/// standardized per room_type. Claims the physical unit first (server-revalidated) and only charges/writes a
/// record if that succeeds, so losing a race to another buyer never costs anything.
/datum/computer_file/program/real_estate/proc/buy_specific_unit(district_id, building_number, unit_number, mob/user)
	if(!user?.mind)
		return
	if(get_operator_apartment_record(user))
		to_chat(user, span_warning("You already own an apartment."))
		return

	var/datum/district_definition/definition = SSdistricts.district_definitions[district_id]
	var/datum/district_slot/target_slot = SSdistricts.get_slot_by_unit_number(district_id, building_number, unit_number)
	var/datum/map_template/condo/interior_template = definition?.interior_templates_by_room_type?[target_slot?.room_type]
	if(!target_slot || !interior_template || !interior_template.district_interior)
		to_chat(user, span_warning("That unit isn't available."))
		return
	if(!current_user)
		to_chat(user, span_warning("No account found. Insert an ID card."))
		return
	if(!current_user.has_money(interior_template.base_price))
		to_chat(user, span_warning("You can't afford that."))
		return

	var/datum/district_slot/slot = SSdistricts.claim_specific_unit(district_id, building_number, unit_number, user.ckey, user.mind.original_character_slot_index, user.real_name)
	if(!slot)
		to_chat(user, span_warning("That unit's already taken - pick another."))
		return

	finalize_apartment_purchase(user, interior_template.name, interior_template.base_price, list(
		"district_id" = district_id,
		"block_instance_id" = slot.block_instance.block_instance_id,
		"slot_index" = slot.slot_index,
	))
	to_chat(user, span_notice("You've purchased [definition.display_name], [definition.building_display_name(building_number)], Unit [unit_number]!"))

/// Shared by buy_fresh_apartment() and buy_specific_unit() - identical payment + record write either way, only
/// how the template/unit was resolved differs. extra_record_fields lets the district path fold in its own
/// recovery breadcrumbs without this proc needing to know anything about districts.
/datum/computer_file/program/real_estate/proc/finalize_apartment_purchase(mob/user, template_key, base_price, list/extra_record_fields)
	current_user.adjust_money(-base_price, "Real Estate: purchased [template_key]")

	var/list/record = list(
		"template_key" = template_key,
		"owner_ckey" = user.ckey,
		"owner_slot_index" = user.mind.original_character_slot_index,
		"owner_display_name" = user.real_name,
		"base_price" = base_price,
		"purchase_price_paid" = base_price,
		"acquired_at" = time2text(world.realtime, "YYYY-MM-DD hh:mm:ss"),
		"acquired_round_id" = GLOB.round_id,
		"contents_version" = 0,
		"last_saved_at" = null,
		"last_saved_round_id" = null,
		"objects" = list(),
		"turfs" = list(),
	)
	if(extra_record_fields)
		for(var/field_key in extra_record_fields)
			record[field_key] = extra_record_fields[field_key]
	SSapartments.save_apartment_record(user.ckey, user.mind.original_character_slot_index, record)

/// Sells the apartment back to Nanotrasen for a fraction of what the owner paid - no player-to-player resale.
/// Deletes the registry record outright and force-unloads whatever's currently loaded, immediately. No occupancy
/// gate - unload_slot_apartment() already evacuates any living mob before the vacant shell loads over them.
/datum/computer_file/program/real_estate/proc/sell_apartment(mob/user)
	var/list/record = get_operator_apartment_record(user)
	if(!record)
		to_chat(user, span_warning("You don't own an apartment."))
		return
	if(!current_user)
		to_chat(user, span_warning("No account found. Insert an ID card."))
		return

	var/payout = round(record["purchase_price_paid"] * APARTMENT_SELL_BACK_FRACTION)
	current_user.adjust_money(payout, "Real Estate: sold back [record["template_key"]]")

	// Must run before delete_apartment_record()/release_slot() below - both unload paths key off the still-live
	// ownership fields to find what they're reclaiming.
	SSapartments.force_unload_apartment(user.ckey, user.mind.original_character_slot_index)

	SSapartments.delete_apartment_record(user.ckey, user.mind.original_character_slot_index)
	SSdistricts.release_slot(user.ckey, user.mind.original_character_slot_index) // no-op for a legacy owner
	SSapartments.clear_lost_and_found(user.ckey, user.mind.original_character_slot_index)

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
