/// Focused Task 8 admission tests. These intentionally do not inherit the apartment anti-grief mega-fixture:
/// identity/admission failures should remain independently runnable and understandable.

/datum/unit_test/apartment_task8_identity_base
	var/callback_ran = FALSE

/datum/unit_test/apartment_task8_identity_base/proc/make_identity_user(identity_key, slot_index, turf/location)
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, location)
	var/datum/mind/user_mind = allocate(/datum/mind, identity_key)
	user.mind = user_mind
	user_mind.set_current(user)
	user_mind.original_character_slot_index = slot_index
	var/datum/client_interface/user_client = allocate(/datum/client_interface)
	user.mock_client = user_client
	user_client.mob = user
	return list(
		"user" = user,
		"mind" = user_mind,
		"client" = user_client,
	)

/// Minimal coherent publication graph for claim-capability tests. The exact objects are returned in one associative
/// record to keep the test's local-symbol footprint bounded.
/datum/unit_test/apartment_task8_identity_base/proc/make_published_claim_fixture(case_number, controller_type = /datum/controller/subsystem/districts/apartment_task8_identity_test)
	var/list/fixture = list()
	var/datum/controller/subsystem/districts/controller = allocate(controller_type)
	var/datum/district/district = allocate(/datum/district)
	var/datum/district_block_instance/block_instance = allocate(/datum/district_block_instance)
	var/datum/district_slot/slot = allocate(/datum/district_slot)
	var/obj/structure/apartment_mailbox/mailbox = allocate(/obj/structure/apartment_mailbox, run_loc_floor_bottom_left)
	fixture["controller"] = controller
	fixture["district"] = district
	fixture["block"] = block_instance
	fixture["slot"] = slot
	fixture["mailbox"] = mailbox
	fixture["owner_ckey"] = ckey("TaskEightPublication[case_number]")
	fixture["owner_slot_index"] = 100 + case_number
	fixture["owner_display_name"] = "Task 8 Publication Owner [case_number]"
	fixture["owner_key"] = controller.owner_key(fixture["owner_ckey"], fixture["owner_slot_index"])

	district.district_id = "task8_publication_[case_number]"
	district.block_instance_ids = list("task8_publication_[case_number]_1")
	district.vacant_count = 0
	block_instance.block_instance_id = district.block_instance_ids[1]
	block_instance.district_id = district.district_id
	block_instance.building_number = 1
	block_instance.slots = list("1" = slot)
	slot.block_instance = block_instance
	slot.slot_index = 1
	slot.unit_number = 1
	slot.mailbox = mailbox
	slot.owner_ckey = fixture["owner_ckey"]
	slot.owner_slot_index = fixture["owner_slot_index"]
	slot.owner_display_name = fixture["owner_display_name"]
	mailbox.owner_ckey = fixture["owner_ckey"]
	mailbox.owner_slot_index = fixture["owner_slot_index"]
	var/datum/district_claim_transition/transition = allocate(
		/datum/district_claim_transition,
		controller,
		district,
		slot,
		fixture["owner_key"],
		fixture["owner_ckey"],
		fixture["owner_slot_index"],
		fixture["owner_display_name"],
	)
	fixture["transition"] = transition
	transition.phase = APARTMENT_CLAIM_PHASE_PUBLISHED
	transition.published_vacant_count = district.vacant_count
	publish_claim_fixture_in_controller(fixture, controller)
	return fixture

/datum/unit_test/apartment_task8_identity_base/proc/publish_claim_fixture_in_controller(list/fixture, datum/controller/subsystem/districts/controller)
	var/datum/district/district = fixture["district"]
	var/datum/district_block_instance/block_instance = fixture["block"]
	controller.districts[district.district_id] = district
	controller.block_instances[block_instance.block_instance_id] = block_instance
	controller.blocks_by_building_number[district.district_id] = list("1" = block_instance)
	controller.slots_by_owner[fixture["owner_key"]] = fixture["slot"]
	controller.claim_transitions_by_owner[fixture["owner_key"]] = fixture["transition"]
	district.claim_in_progress = fixture["transition"]

/datum/unit_test/apartment_task8_identity_base/proc/apply_mob_identity_drift(
	drift_kind,
	mob/living/user,
	datum/mind/replacement_mind,
	datum/client_interface/replacement_client,
)
	callback_ran = TRUE
	switch(drift_kind)
		if("slot")
			user.mind.original_character_slot_index++
		if("mind")
			user.mind.set_current(null)
			user.mind = replacement_mind
			replacement_mind.set_current(user)
		if("client")
			var/datum/client_interface/old_client = user.mock_client
			old_client.mob = null
			user.mock_client = replacement_client
			replacement_client.mob = user

/datum/unit_test/apartment_mob_identity_uses_mind_fallback_and_bounds_name
	parent_type = /datum/unit_test/apartment_task8_identity_base

/datum/unit_test/apartment_mob_identity_uses_mind_fallback_and_bounds_name/Run()
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	var/datum/mind/user_mind = allocate(/datum/mind, "TaskEightMindFallback")
	user.mind = user_mind
	user_mind.set_current(user)
	user_mind.original_character_slot_index = 17
	user.real_name = repeat_string(MAX_NAME_LEN + 10, "x")

	var/datum/apartment_mob_identity/identity = capture_apartment_mob_identity(user)
	allocated += identity
	TEST_ASSERT(identity, "A disconnected mob with a keyed mind must produce an apartment identity capture.")
	TEST_ASSERT_EQUAL(identity.owner_ckey, ckey(user_mind.key), "Mob identity must fall back to the mind key when mob.ckey is absent.")
	TEST_ASSERT_EQUAL(identity.owner_slot_index, 17, "Mob identity must capture the original character slot exactly.")
	TEST_ASSERT_EQUAL(length_char(identity.owner_display_name), MAX_NAME_LEN, "The persisted display name must be character-bounded at capture time.")
	TEST_ASSERT(identity.is_current(user), "An unchanged mob/mind/slot/client tuple must revalidate against its capture.")

	user_mind.original_character_slot_index++
	TEST_ASSERT(!identity.is_current(user), "Changing only the original character slot must invalidate the immutable capture.")

/// Only the slow apartment preparation seam is controlled. The inherited admission proc still owns both identity
/// checks, the move, return-location publication, and every ordering decision under test.
/datum/controller/subsystem/apartments/apartment_task8_identity_test
	dependencies = list()
	ss_flags = SS_NO_INIT | SS_NO_FIRE
	var/datum/callback/during_prepare
	var/turf/prepared_landing
	var/prepare_calls = 0

/datum/controller/subsystem/apartments/apartment_task8_identity_test/New()
	return

/datum/controller/subsystem/apartments/apartment_task8_identity_test/capture_apartment_entry_authority(datum/apartment_mob_identity/identity)
	return new /datum/apartment_entry_authority

/datum/controller/subsystem/apartments/apartment_task8_identity_test/revalidate_apartment_entry_authority(
	datum/apartment_entry_authority/authority,
	turf/landing_turf,
)
	return !!authority && landing_turf == prepared_landing

/datum/controller/subsystem/apartments/apartment_task8_identity_test/prepare_apartment_reservation(ckey_value, slot_index)
	prepare_calls++
	if(during_prepare)
		var/datum/callback/pending_callback = during_prepare
		during_prepare = null
		addtimer(pending_callback, 1)
		sleep(2)
	return prepared_landing

/datum/unit_test/apartment_entry_rejects_slot_mind_and_client_drift
	parent_type = /datum/unit_test/apartment_task8_identity_base

/datum/unit_test/apartment_entry_rejects_slot_mind_and_client_drift/Run()
	for(var/drift_kind in list("slot", "mind", "client"))
		callback_ran = FALSE
		var/turf/origin = run_loc_floor_bottom_left
		var/turf/landing = get_step(origin, EAST)
		var/list/user_fixture = make_identity_user("TaskEightEntry[drift_kind]", 20, origin)
		var/mob/living/user = user_fixture["user"]
		var/datum/mind/replacement_mind = allocate(/datum/mind, "TaskEightEntryReplacement[drift_kind]")
		replacement_mind.original_character_slot_index = 20
		var/datum/client_interface/replacement_client = allocate(/datum/client_interface)
		var/datum/apartment_mob_identity/identity = capture_apartment_mob_identity(user)
		allocated += identity
		var/datum/controller/subsystem/apartments/apartment_task8_identity_test/test_apartments = allocate(/datum/controller/subsystem/apartments/apartment_task8_identity_test)
		test_apartments.prepared_landing = landing
		test_apartments.during_prepare = CALLBACK(
			src,
			TYPE_PROC_REF(/datum/unit_test/apartment_task8_identity_base, apply_mob_identity_drift),
			drift_kind,
			user,
			replacement_mind,
			replacement_client,
		)

		TEST_ASSERT(!test_apartments.enter_owned_apartment(identity.owner_ckey, identity.owner_slot_index, user, identity), "Apartment entry must reject [drift_kind] drift after its yielding prepare.")
		TEST_ASSERT(callback_ran, "The [drift_kind] entry fixture must mutate during the real yielding boundary.")
		TEST_ASSERT_EQUAL(test_apartments.prepare_calls, 1, "The [drift_kind] fixture must reach preparation exactly once before rejection.")
		TEST_ASSERT_EQUAL(get_turf(user), origin, "A mob with [drift_kind] drift must never move to the prepared landing turf.")

/datum/unit_test/apartment_relocation_rejects_slot_mind_and_client_drift
	parent_type = /datum/unit_test/apartment_task8_identity_base

/datum/unit_test/apartment_relocation_rejects_slot_mind_and_client_drift/Run()
	for(var/drift_kind in list("slot", "mind", "client"))
		callback_ran = FALSE
		var/turf/origin = run_loc_floor_bottom_left
		var/turf/landing = get_step(origin, EAST)
		var/list/user_fixture = make_identity_user("TaskEightRelocation[drift_kind]", 30, origin)
		var/mob/living/user = user_fixture["user"]
		var/datum/mind/replacement_mind = allocate(/datum/mind, "TaskEightRelocationReplacement[drift_kind]")
		replacement_mind.original_character_slot_index = 30
		var/datum/client_interface/replacement_client = allocate(/datum/client_interface)
		var/datum/apartment_mob_identity/identity = capture_apartment_mob_identity(user, GET_CLIENT(user))
		allocated += identity
		var/datum/controller/subsystem/apartments/apartment_task8_identity_test/test_apartments = allocate(/datum/controller/subsystem/apartments/apartment_task8_identity_test)
		test_apartments.prepared_landing = landing
		test_apartments.during_prepare = CALLBACK(
			src,
			TYPE_PROC_REF(/datum/unit_test/apartment_task8_identity_base, apply_mob_identity_drift),
			drift_kind,
			user,
			replacement_mind,
			replacement_client,
		)
		test_apartments.relocation_queue = list(list(
			"mob" = WEAKREF(user),
			"identity" = identity,
			"owner_ckey" = identity.owner_ckey,
			"owner_slot_index" = identity.owner_slot_index,
			"attempts" = 0,
		))

		test_apartments.process_relocation_queue()
		TEST_ASSERT(callback_ran, "The [drift_kind] relocation fixture must mutate during the real yielding boundary.")
		TEST_ASSERT_EQUAL(test_apartments.prepare_calls, 1, "Invalid [drift_kind] relocation identity must be dropped after one preparation, not retried.")
		TEST_ASSERT_EQUAL(get_turf(user), origin, "A queued mob with [drift_kind] drift must never move to the prepared landing turf.")
		TEST_ASSERT_NULL(user.screens["apartment_relocation"], "Rejected [drift_kind] relocation must always clear its loading overlay.")
		TEST_ASSERT_EQUAL(length(test_apartments.relocation_queue), 0, "An identity-stale relocation must be discarded rather than retried under obsolete authority.")

/// Uses the production claim_specific_unit() implementation. Only maybe_top_up_district() is replaced so a timer
/// can deterministically mutate the purchaser while the real claim token is held across a real sleep.
/datum/controller/subsystem/districts/apartment_task8_identity_test
	dependencies = list()
	ss_flags = SS_NO_INIT | SS_NO_FIRE
	var/datum/callback/during_top_up
	/// Lets the caller observe a compromised claim implementation returning a different slot after the real target
	/// was published. The production parent still performs the entire claim and top-up transaction.
	var/datum/district_slot/claim_return_override
	var/top_up_calls = 0
	var/rollback_calls = 0
	var/completion_calls = 0

/datum/controller/subsystem/districts/apartment_task8_identity_test/New()
	return

/datum/controller/subsystem/districts/apartment_task8_identity_test/maybe_top_up_district(district_id, prospective_vacant_count)
	top_up_calls++
	if(during_top_up)
		var/datum/callback/pending_callback = during_top_up
		during_top_up = null
		addtimer(pending_callback, 1)
		sleep(2)
	return TRUE

/datum/controller/subsystem/districts/apartment_task8_identity_test/write_unit_to_registry(datum/district_slot/slot)
	return

/datum/controller/subsystem/districts/apartment_task8_identity_test/claim_specific_unit(
	district_id,
	building_number,
	unit_number,
	ckey_value,
	owner_slot_index,
	display_name,
)
	var/datum/district_slot/claimed_slot = ..()
	if(!claimed_slot)
		return null
	return claim_return_override || claimed_slot

/datum/controller/subsystem/districts/apartment_task8_identity_test/rollback_claim_transition(datum/district_slot/slot, ckey_value, owner_slot_index)
	rollback_calls++
	return ..()

/// The test replaces the external entitlement store below, so successful pre-hardening execution needs an equally
/// narrow completion seam. The real claim token/publication logic remains exercised on both sides of the yield.
/datum/controller/subsystem/districts/apartment_task8_identity_test/complete_claim_transition(datum/district_slot/slot, ckey_value, owner_slot_index)
	completion_calls++
	var/key = owner_key(ckey_value, owner_slot_index)
	var/datum/district_claim_transition/transition = claim_transitions_by_owner[key]
	if(!transition || transition.slot != slot || !claim_transition_matches_publication(transition))
		return FALSE
	return release_claim_transition_token(transition)

/datum/map_template/condo/apartment_task8_identity_test
	name = "Task 8 identity test apartment"
	district_interior = TRUE
	purchasable = TRUE
	base_price = 100

/datum/map_template/condo/apartment_task8_identity_test/replacement
	name = "Task 8 replacement identity test apartment"

/datum/computer_file/program/real_estate/apartment_task8_identity_test
	var/datum/controller/subsystem/districts/apartment_task8_identity_test/test_districts
	var/finalization_calls = 0
	var/finalized_owner_display_name
	var/finalized_template_key
	var/finalized_base_price
	var/datum/weakref/finalized_account_ref

/datum/computer_file/program/real_estate/apartment_task8_identity_test/get_district_controller()
	return test_districts

/// Storage is not the subject of this test. An absent record is the complete real response shape needed by the
/// purchase precondition, while avoiding creation of owner-shard files for deliberately aborted purchases.
/datum/computer_file/program/real_estate/apartment_task8_identity_test/get_operator_apartment_record(mob/user, datum/apartment_mob_identity/identity)
	return null

/// Observable payment seam: if stale authority reaches finalization, the exact account passed by production is
/// debited. The tests assert both invocation count and balances so a stale call cannot hide behind a failed debit.
/datum/computer_file/program/real_estate/apartment_task8_identity_test/finalize_apartment_purchase(
	owner_ckey,
	owner_slot_index,
	owner_display_name,
	datum/bank_account/payment_account,
	template_key,
	base_price,
	list/extra_record_fields,
)
	finalization_calls++
	finalized_owner_display_name = owner_display_name
	finalized_template_key = template_key
	finalized_base_price = base_price
	finalized_account_ref = WEAKREF(payment_account)
	return payment_account && !QDELETED(payment_account) && payment_account.adjust_money(-base_price, "Task 8 stale purchase probe")

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield
	parent_type = /datum/unit_test/apartment_task8_identity_base
	var/list/active_purchase_context

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/Destroy()
	if(active_purchase_context)
		restore_purchase_template_registry(active_purchase_context)
		active_purchase_context = null
	return ..()

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/proc/populate_purchase_identity_context(list/context, case_number, use_mob_key)
	var/identity_key = "TaskEightPurchase[case_number]"
	var/slot_index = 40 + case_number
	var/list/user_fixture = make_identity_user(identity_key, slot_index, run_loc_floor_bottom_left)
	var/mob/living/user = user_fixture["user"]
	user.real_name = "Original Task 8 Owner [case_number]"
	if(use_mob_key)
		user.key = identity_key
	var/datum/mind/replacement_mind = allocate(/datum/mind, "TaskEightPurchaseReplacement[case_number]")
	replacement_mind.original_character_slot_index = slot_index
	context["identity_key"] = identity_key
	context["slot_index"] = slot_index
	context["user"] = user
	context["replacement_mind"] = replacement_mind
	context["replacement_client"] = allocate(/datum/client_interface)
	context["original_owner_display_name"] = user.real_name

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/proc/populate_purchase_template_context(list/context, case_number)
	var/datum/district_definition/definition = allocate(/datum/district_definition)
	definition.district_id = "task8_identity_[case_number]"
	definition.display_name = "Task 8 Identity District [case_number]"
	var/datum/map_template/condo/apartment_task8_identity_test/interior_template = allocate(/datum/map_template/condo/apartment_task8_identity_test)
	var/datum/map_template/condo/apartment_task8_identity_test/replacement/replacement_template = allocate(/datum/map_template/condo/apartment_task8_identity_test/replacement)
	var/template_key = "task8_identity_template_[case_number]"
	var/replacement_template_key = "task8_identity_template_replacement_[case_number]"
	definition.interior_template_keys_by_room_type = list(
		"normal" = template_key,
		"replacement" = template_key,
	)
	definition.interior_templates_by_room_type = list(
		"normal" = interior_template,
		"replacement" = interior_template,
	)
	var/datum/district_definition/replacement_definition = allocate(/datum/district_definition)
	replacement_definition.district_id = definition.district_id
	replacement_definition.display_name = definition.display_name
	replacement_definition.interior_template_keys_by_room_type = definition.interior_template_keys_by_room_type.Copy()
	replacement_definition.interior_templates_by_room_type = definition.interior_templates_by_room_type.Copy()
	context["definition"] = definition
	context["replacement_definition"] = replacement_definition
	context["interior_template"] = interior_template
	context["replacement_template"] = replacement_template
	context["template_key"] = template_key
	context["replacement_template_key"] = replacement_template_key
	context["quoted_price"] = interior_template.base_price
	context["had_template_key"] = template_key in SScondos.condo_templates
	context["old_template"] = SScondos.condo_templates[template_key]
	context["had_replacement_template_key"] = replacement_template_key in SScondos.condo_templates
	context["old_replacement_template"] = SScondos.condo_templates[replacement_template_key]
	SScondos.condo_templates[template_key] = interior_template
	SScondos.condo_templates[replacement_template_key] = interior_template

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/proc/populate_purchase_district_context(list/context)
	var/datum/district_definition/definition = context["definition"]
	var/datum/controller/subsystem/districts/apartment_task8_identity_test/controller = allocate(/datum/controller/subsystem/districts/apartment_task8_identity_test)
	var/datum/district/district = allocate(/datum/district)
	var/datum/district_block_instance/block_instance = allocate(/datum/district_block_instance)
	var/datum/district_slot/target_slot = allocate(/datum/district_slot)
	var/datum/district_slot/wrong_slot = allocate(/datum/district_slot)
	district.district_id = definition.district_id
	district.vacant_count = 1
	district.total_units = 1
	block_instance.block_instance_id = "[definition.district_id]_1"
	block_instance.district_id = definition.district_id
	block_instance.building_number = 1
	target_slot.block_instance = block_instance
	target_slot.slot_index = 1
	target_slot.unit_number = 1
	target_slot.room_type = "normal"
	block_instance.slots = list("1" = target_slot)
	wrong_slot.block_instance = block_instance
	wrong_slot.slot_index = 2
	wrong_slot.unit_number = 2
	wrong_slot.room_type = "normal"
	district.block_instance_ids = list(block_instance.block_instance_id)
	controller.district_definitions[definition.district_id] = definition
	controller.districts[definition.district_id] = district
	controller.block_instances[block_instance.block_instance_id] = block_instance
	controller.blocks_by_building_number[definition.district_id] = list("1" = block_instance)
	context["district_controller"] = controller
	context["replacement_district_controller"] = allocate(/datum/controller/subsystem/districts/apartment_task8_identity_test)
	context["district"] = district
	context["block"] = block_instance
	context["target_slot"] = target_slot
	context["wrong_slot"] = wrong_slot

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/proc/populate_purchase_payment_context(list/context, case_number)
	var/datum/computer_file/program/real_estate/apartment_task8_identity_test/program = allocate(/datum/computer_file/program/real_estate/apartment_task8_identity_test)
	var/datum/bank_account/captured_account = allocate(/datum/bank_account, "Captured Task 8 Account [case_number]", null, 1, FALSE)
	var/datum/bank_account/replacement_account = allocate(/datum/bank_account, "Replacement Task 8 Account [case_number]", null, 1, FALSE)
	var/obj/item/card/id/advanced/captured_card = allocate(/obj/item/card/id/advanced, run_loc_floor_bottom_left)
	var/obj/item/card/id/advanced/replacement_card = allocate(/obj/item/card/id/advanced, run_loc_floor_bottom_left)
	var/obj/item/modular_computer/computer = allocate(/obj/item/modular_computer, run_loc_floor_bottom_left)
	var/obj/item/modular_computer/replacement_computer = allocate(/obj/item/modular_computer, run_loc_floor_bottom_left)
	program.test_districts = context["district_controller"]
	captured_account.account_balance = context["quoted_price"] * 2
	replacement_account.account_balance = context["quoted_price"] * 3
	captured_card.set_account(captured_account)
	replacement_card.set_account(replacement_account)
	computer.stored_id = captured_card
	program.computer = computer
	program.current_user = captured_account
	context["program"] = program
	context["captured_account"] = captured_account
	context["replacement_account"] = replacement_account
	context["starting_captured_balance"] = captured_account.account_balance
	context["starting_replacement_balance"] = replacement_account.account_balance
	context["captured_card"] = captured_card
	context["replacement_card"] = replacement_card
	context["computer"] = computer
	context["replacement_computer"] = replacement_computer

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/proc/make_purchase_context(case_number, use_mob_key)
	var/list/context = list()
	populate_purchase_identity_context(context, case_number, use_mob_key)
	populate_purchase_template_context(context, case_number)
	populate_purchase_district_context(context)
	populate_purchase_payment_context(context, case_number)
	return context

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/proc/restore_purchase_template_registry(list/context)
	var/template_key = context["template_key"]
	var/replacement_template_key = context["replacement_template_key"]
	if(context["had_template_key"])
		SScondos.condo_templates[template_key] = context["old_template"]
	else
		SScondos.condo_templates -= template_key
	if(context["had_replacement_template_key"])
		SScondos.condo_templates[replacement_template_key] = context["old_replacement_template"]
	else
		SScondos.condo_templates -= replacement_template_key

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/proc/mutate_purchase_during_top_up(
	mutation_kind,
	list/context,
)
	callback_ran = TRUE
	var/mob/living/user = context["user"]
	var/datum/mind/replacement_mind = context["replacement_mind"]
	var/datum/client_interface/replacement_client = context["replacement_client"]
	var/datum/computer_file/program/real_estate/apartment_task8_identity_test/program = context["program"]
	var/obj/item/modular_computer/computer = context["computer"]
	var/obj/item/modular_computer/replacement_computer = context["replacement_computer"]
	var/obj/item/card/id/captured_card = context["captured_card"]
	var/obj/item/card/id/replacement_card = context["replacement_card"]
	var/datum/bank_account/captured_account = context["captured_account"]
	var/datum/bank_account/replacement_account = context["replacement_account"]
	var/datum/controller/subsystem/districts/apartment_task8_identity_test/test_districts = context["district_controller"]
	var/datum/controller/subsystem/districts/apartment_task8_identity_test/replacement_districts = context["replacement_district_controller"]
	var/datum/district_definition/definition = context["definition"]
	var/datum/district_definition/replacement_definition = context["replacement_definition"]
	var/datum/district_slot/target_slot = context["target_slot"]
	var/datum/district_slot/wrong_slot = context["wrong_slot"]
	var/datum/map_template/condo/interior_template = context["interior_template"]
	var/datum/map_template/condo/replacement_template = context["replacement_template"]
	var/template_key = context["template_key"]
	var/replacement_template_key = context["replacement_template_key"]
	switch(mutation_kind)
		if("account_replacement")
			computer.stored_id = replacement_card
			program.current_user = replacement_account
		if("same_account_card_replacement")
			replacement_card.set_account(captured_account)
			computer.stored_id = replacement_card
		if("current_user_replacement")
			program.current_user = replacement_account
		if("computer_replacement")
			replacement_computer.stored_id = captured_card
			program.computer = replacement_computer
		if("card_account_mutation")
			captured_card.set_account(replacement_account)
		if("account_deletion")
			captured_card.clear_account()
			qdel(captured_account)
			computer.stored_id = replacement_card
			program.current_user = replacement_account
		if("identity_slot")
			user.mind.original_character_slot_index++
		if("identity_mind")
			user.mind.set_current(null)
			user.mind = replacement_mind
			replacement_mind.set_current(user)
		if("identity_client")
			var/datum/client_interface/old_client = user.mock_client
			old_client.mob = null
			user.mock_client = replacement_client
			replacement_client.mob = user
		if("controller_replacement")
			program.test_districts = replacement_districts
		if("definition_replacement")
			test_districts.district_definitions[definition.district_id] = replacement_definition
		if("room_type")
			target_slot.room_type = "replacement"
		if("template_key_mapping")
			definition.interior_template_keys_by_room_type["normal"] = replacement_template_key
		if("template_ref_mapping")
			definition.interior_templates_by_room_type["normal"] = replacement_template
		if("template_registry_mapping")
			SScondos.condo_templates[template_key] = replacement_template
		if("template_type_replacement")
			definition.interior_templates_by_room_type["normal"] = replacement_template
			SScondos.condo_templates[template_key] = replacement_template
		if("template_price")
			interior_template.base_price++
		if("template_purchasable")
			interior_template.purchasable = !interior_template.purchasable
		if("template_district_interior")
			interior_template.district_interior = !interior_template.district_interior
		if("template_display_name")
			interior_template.name = "Mutated display-only template name"
		if("owner_display_name")
			user.real_name = "Mutated display-only owner name"
		if("wrong_slot_return")
			test_districts.claim_return_override = wrong_slot
		if("target_deletion")
			qdel(target_slot)

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/proc/run_purchase_case(mutation_kind, case_number, use_mob_key = TRUE)
	callback_ran = FALSE
	var/list/context = make_purchase_context(case_number, use_mob_key)
	active_purchase_context = context
	var/datum/controller/subsystem/districts/apartment_task8_identity_test/test_districts = context["district_controller"]
	var/datum/computer_file/program/real_estate/apartment_task8_identity_test/program = context["program"]
	var/datum/district_definition/definition = context["definition"]
	var/datum/district_block_instance/block_instance = context["block"]
	var/datum/district_slot/target_slot = context["target_slot"]
	test_districts.during_top_up = CALLBACK(
		src,
		PROC_REF(mutate_purchase_during_top_up),
		mutation_kind,
		context,
	)

	program.buy_specific_unit(definition.district_id, block_instance.building_number, target_slot.unit_number, context["user"])
	restore_purchase_template_registry(context)
	active_purchase_context = null
	var/datum/bank_account/captured_account = context["captured_account"]
	var/datum/bank_account/replacement_account = context["replacement_account"]
	var/datum/district/district = context["district"]
	TEST_ASSERT(callback_ran, "The [mutation_kind] purchase fixture must reach the actual yielding buy_specific_unit claim.")
	TEST_ASSERT_EQUAL(test_districts.top_up_calls, 1, "The [mutation_kind] purchase must cross exactly one real claim top-up boundary.")
	var/expect_success = (mutation_kind == "stable" || mutation_kind == "template_display_name" || mutation_kind == "owner_display_name")
	if(expect_success)
		TEST_ASSERT_EQUAL(program.finalization_calls, 1, "A stable [mutation_kind] purchase must finalize exactly once after the controlled claim.")
		TEST_ASSERT_EQUAL(program.finalized_account_ref?.resolve(), context["captured_account"], "A stable [mutation_kind] purchase must finalize only against the captured account identity.")
		TEST_ASSERT_EQUAL(program.finalized_template_key, context["template_key"], "A stable [mutation_kind] purchase must commit the captured server registry key, never mutable template display text.")
		TEST_ASSERT_EQUAL(program.finalized_base_price, context["quoted_price"], "A stable [mutation_kind] purchase must commit the captured quoted price.")
		TEST_ASSERT_EQUAL(program.finalized_owner_display_name, context["original_owner_display_name"], "A stable [mutation_kind] purchase must retain the old bounded owner display name captured with identity.")
		TEST_ASSERT_EQUAL(captured_account.account_balance, context["starting_captured_balance"] - context["quoted_price"], "A successful purchase must debit the captured account exactly once at its quoted price.")
		TEST_ASSERT_EQUAL(replacement_account.account_balance, context["starting_replacement_balance"], "A successful purchase must not debit an unrelated account.")
		TEST_ASSERT_EQUAL(test_districts.rollback_calls, 0, "A successful purchase must not roll back its published claim.")
		TEST_ASSERT_EQUAL(test_districts.completion_calls, 1, "A successful purchase must complete its exact claim transition.")
		TEST_ASSERT_EQUAL(target_slot.owner_ckey, ckey(context["identity_key"]), "A successful purchase must retain the captured owner's published unit.")
		TEST_ASSERT(!district.quarantined, "A successful purchase must not quarantine its district.")
		TEST_ASSERT_NULL(district.claim_in_progress, "A successful purchase must release its completed claim token.")
		return
	TEST_ASSERT_EQUAL(program.finalization_calls, 0, "Stale [mutation_kind] authority must be rejected before entitlement/payment finalization.")
	if(mutation_kind == "account_deletion")
		TEST_ASSERT(QDELETED(context["captured_account"]), "The account-deletion fixture must delete the exact originally captured account during top-up.")
	else
		TEST_ASSERT_EQUAL(captured_account.account_balance, context["starting_captured_balance"], "Rejected [mutation_kind] drift must not debit the originally captured account.")
	TEST_ASSERT_EQUAL(replacement_account.account_balance, context["starting_replacement_balance"], "Rejected [mutation_kind] drift must never debit the replacement account.")
	if(mutation_kind == "target_deletion")
		TEST_ASSERT(QDELETED(target_slot), "The target-deletion fixture must remove the exact captured slot during top-up.")
		TEST_ASSERT_EQUAL(test_districts.rollback_calls, 0, "A claim that detects its QDELETED target before publication must not enter the post-claim rollback path.")
		TEST_ASSERT(district.quarantined, "A QDELETED target makes exact rollback unprovable and must quarantine the claim district.")
		TEST_ASSERT(district.claim_in_progress, "A quarantined QDELETED target must retain its recovery evidence token.")
		return
	TEST_ASSERT_EQUAL(test_districts.rollback_calls, 1, "A post-claim [mutation_kind] rejection must release the exact provisional unit through its CAS rollback.")
	TEST_ASSERT_NULL(target_slot.owner_ckey, "A post-claim [mutation_kind] rejection must leave no published unit owner.")
	TEST_ASSERT_NULL(test_districts.slots_by_owner[test_districts.owner_key(context["identity_key"], context["slot_index"])], "A post-claim [mutation_kind] rejection must remove the exact owner lookup.")
	TEST_ASSERT(!district.quarantined, "A safely compensated [mutation_kind] rejection must not quarantine its district.")

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/Run()
	var/case_number = 0
	for(var/mutation_kind in list("account_replacement", "account_deletion", "identity_slot", "identity_mind", "identity_client"))
		run_purchase_case(mutation_kind, ++case_number)

/datum/unit_test/apartment_specific_purchase_revalidates_payment_container_chain
	parent_type = /datum/unit_test/apartment_specific_purchase_revalidates_after_yield

/datum/unit_test/apartment_specific_purchase_revalidates_payment_container_chain/Run()
	var/case_number = 20
	for(var/mutation_kind in list("same_account_card_replacement", "current_user_replacement", "computer_replacement", "card_account_mutation"))
		run_purchase_case(mutation_kind, ++case_number)

/datum/unit_test/apartment_specific_purchase_revalidates_quote_after_yield
	parent_type = /datum/unit_test/apartment_specific_purchase_revalidates_after_yield

/datum/unit_test/apartment_specific_purchase_revalidates_quote_after_yield/Run()
	var/case_number = 40
	for(var/mutation_kind in list(
		"definition_replacement",
		"room_type",
		"template_key_mapping",
		"template_ref_mapping",
		"template_registry_mapping",
		"template_type_replacement",
		"template_price",
		"template_purchasable",
		"template_district_interior",
	))
		run_purchase_case(mutation_kind, ++case_number)

/datum/unit_test/apartment_specific_purchase_revalidates_controller_and_target_after_yield
	parent_type = /datum/unit_test/apartment_specific_purchase_revalidates_after_yield

/datum/unit_test/apartment_specific_purchase_revalidates_controller_and_target_after_yield/Run()
	var/case_number = 60
	for(var/mutation_kind in list("controller_replacement", "wrong_slot_return", "target_deletion"))
		run_purchase_case(mutation_kind, ++case_number)

/datum/unit_test/apartment_specific_purchase_uses_captured_district_controller
	parent_type = /datum/unit_test/apartment_specific_purchase_revalidates_after_yield

/datum/unit_test/apartment_specific_purchase_uses_captured_district_controller/Run()
	run_purchase_case("stable", 0)

/datum/unit_test/apartment_specific_purchase_uses_mind_key_fallback
	parent_type = /datum/unit_test/apartment_specific_purchase_revalidates_after_yield

/datum/unit_test/apartment_specific_purchase_uses_mind_key_fallback/Run()
	run_purchase_case("stable", 6, FALSE)

/// Template names are display text, not entitlement authority. A rename during top-up may change the eventual UI
/// wording, but it cannot redirect the server registry key or the price captured before the yield.
/datum/unit_test/apartment_specific_purchase_uses_registry_key_not_template_name
	parent_type = /datum/unit_test/apartment_specific_purchase_revalidates_after_yield

/datum/unit_test/apartment_specific_purchase_uses_registry_key_not_template_name/Run()
	run_purchase_case("template_display_name", 70)

/// The bounded owner display name is deliberately historical metadata. A mid-transaction rename does not revoke
/// account/character authority and must commit the old value captured alongside the immutable owner tuple.
/datum/unit_test/apartment_specific_purchase_keeps_captured_owner_display_name
	parent_type = /datum/unit_test/apartment_specific_purchase_revalidates_after_yield

/datum/unit_test/apartment_specific_purchase_keeps_captured_owner_display_name/Run()
	run_purchase_case("owner_display_name", 71)

/datum/unit_test/apartment_claim_publication_rejects_deleted_and_foreign_graph
	parent_type = /datum/unit_test/apartment_task8_identity_base

/datum/unit_test/apartment_claim_publication_rejects_deleted_and_foreign_graph/proc/run_publication_case(mutation_kind, case_number)
	var/list/fixture = make_published_claim_fixture(case_number)
	var/datum/controller/subsystem/districts/controller = fixture["controller"]
	var/datum/district_claim_transition/transition = fixture["transition"]
	TEST_ASSERT(controller.claim_transition_matches_publication(transition), "The [mutation_kind] publication fixture must begin as one coherent live graph.")
	switch(mutation_kind)
		if("foreign_owner_subsystem")
			var/datum/controller/subsystem/districts/apartment_task8_identity_test/replacement = allocate(/datum/controller/subsystem/districts/apartment_task8_identity_test)
			transition.owner_subsystem = replacement
			publish_claim_fixture_in_controller(fixture, replacement)
		if("controller_qdel")
			qdel(controller)
		if("transition_qdel")
			qdel(transition)
		if("district_qdel")
			qdel(fixture["district"])
		if("slot_qdel")
			qdel(fixture["slot"])
		if("block_qdel")
			qdel(fixture["block"])
		if("mailbox_qdel")
			qdel(fixture["mailbox"])
	TEST_ASSERT(!controller.claim_transition_matches_publication(transition), "A published claim must reject [mutation_kind] instead of authenticating a stale or foreign graph.")

/datum/unit_test/apartment_claim_publication_rejects_deleted_and_foreign_graph/Run()
	var/case_number = 80
	for(var/mutation_kind in list("foreign_owner_subsystem", "controller_qdel", "transition_qdel", "district_qdel", "slot_qdel", "block_qdel", "mailbox_qdel"))
		run_publication_case(mutation_kind, ++case_number)

/datum/unit_test/apartment_claimed_slot_authority_rejects_qdeleted_capabilities
	parent_type = /datum/unit_test/apartment_task8_identity_base

/datum/unit_test/apartment_claimed_slot_authority_rejects_qdeleted_capabilities/proc/run_capability_case(mutation_kind, case_number)
	var/list/fixture = make_published_claim_fixture(case_number)
	var/list/user_fixture = make_identity_user("TaskEightPublication[case_number]", 100 + case_number, run_loc_floor_bottom_left)
	var/mob/living/user = user_fixture["user"]
	user.real_name = "Task 8 Publication Owner [case_number]"
	var/datum/apartment_mob_identity/identity = capture_apartment_mob_identity(user)
	allocated += identity
	var/datum/computer_file/program/real_estate/apartment_task8_identity_test/program = allocate(/datum/computer_file/program/real_estate/apartment_task8_identity_test)
	program.test_districts = fixture["controller"]
	TEST_ASSERT(program.claimed_slot_authority_is_current(fixture["controller"], fixture["slot"], fixture["slot"], identity), "The [mutation_kind] capability fixture must begin as one coherent live graph.")
	switch(mutation_kind)
		if("controller_qdel")
			qdel(fixture["controller"])
		if("identity_qdel")
			qdel(identity)
		if("slot_qdel")
			qdel(fixture["slot"])
		if("transition_qdel")
			qdel(fixture["transition"])
	TEST_ASSERT(!program.claimed_slot_authority_is_current(fixture["controller"], fixture["slot"], fixture["slot"], identity), "Post-yield slot authority must reject the QDELETED [mutation_kind] capability.")

/datum/unit_test/apartment_claimed_slot_authority_rejects_qdeleted_capabilities/Run()
	var/case_number = 90
	for(var/mutation_kind in list("controller_qdel", "identity_qdel", "slot_qdel", "transition_qdel"))
		run_capability_case(mutation_kind, ++case_number)

/// External entitlement state is reduced to its already-validated response so this test can exercise the real
/// complete_claim_transition() tail without writing owner shards. Publication validation, token release, and
/// quarantine remain the production district implementation under test.
/datum/controller/subsystem/apartments/apartment_task8_completion_test
	dependencies = list()
	ss_flags = SS_NO_INIT | SS_NO_FIRE
	var/list/test_authority

/datum/controller/subsystem/apartments/apartment_task8_completion_test/New()
	return

/datum/controller/subsystem/apartments/apartment_task8_completion_test/get_apartment_authority(ckey_value, slot_index)
	return test_authority?.Copy()

/datum/controller/subsystem/apartments/apartment_task8_completion_test/validate_apartment_unload_authority(ckey_value, slot_index, expected_container)
	return TRUE

/datum/json_database/apartment_authority/apartment_task8_completion_test

/datum/json_database/apartment_authority/apartment_task8_completion_test/New()
	return

/datum/controller/subsystem/districts/apartment_task8_completion_test
	dependencies = list()
	ss_flags = SS_NO_INIT | SS_NO_FIRE
	var/release_attempts = 0

/datum/controller/subsystem/districts/apartment_task8_completion_test/New()
	return

/datum/controller/subsystem/districts/apartment_task8_completion_test/release_claim_transition_token(datum/district_claim_transition/transition)
	release_attempts++
	return FALSE

/datum/unit_test/apartment_claim_completion_quarantines_failed_token_release
	// Reuse the established lifecycle teardown because this test temporarily installs exact subsystem globals.
	parent_type = /datum/unit_test/apartment_lifecycle
	var/datum/controller/subsystem/apartments/original_apartments
	var/datum/controller/subsystem/districts/original_districts
	var/datum/controller/subsystem/apartments/installed_apartments
	var/datum/controller/subsystem/districts/installed_districts

/datum/unit_test/apartment_claim_completion_quarantines_failed_token_release/Destroy()
	if(SSapartments == installed_apartments)
		SSapartments = original_apartments
	if(SSdistricts == installed_districts)
		SSdistricts = original_districts
	return ..()

/datum/unit_test/apartment_claim_completion_quarantines_failed_token_release/Run()
	var/list/fixture = list()
	var/datum/controller/subsystem/districts/apartment_task8_completion_test/controller = allocate(/datum/controller/subsystem/districts/apartment_task8_completion_test)
	var/datum/controller/subsystem/apartments/apartment_task8_completion_test/apartments = allocate(/datum/controller/subsystem/apartments/apartment_task8_completion_test)
	fixture["district"] = allocate(/datum/district)
	fixture["block"] = allocate(/datum/district_block_instance)
	fixture["slot"] = allocate(/datum/district_slot)
	fixture["owner_ckey"] = ckey("TaskEightCompletion")
	fixture["owner_slot_index"] = 188
	fixture["owner_display_name"] = "Task 8 Completion Owner"
	fixture["owner_key"] = controller.owner_key(fixture["owner_ckey"], fixture["owner_slot_index"])
	var/datum/district/district = fixture["district"]
	var/datum/district_block_instance/block_instance = fixture["block"]
	var/datum/district_slot/slot = fixture["slot"]
	district.district_id = "task8_completion"
	district.block_instance_ids = list("task8_completion_1")
	district.vacant_count = 0
	block_instance.block_instance_id = district.block_instance_ids[1]
	block_instance.district_id = district.district_id
	block_instance.building_number = 1
	block_instance.slots = list("1" = slot)
	slot.block_instance = block_instance
	slot.slot_index = 1
	slot.unit_number = 1
	slot.owner_ckey = fixture["owner_ckey"]
	slot.owner_slot_index = fixture["owner_slot_index"]
	slot.owner_display_name = fixture["owner_display_name"]
	var/datum/district_claim_transition/transition = allocate(
		/datum/district_claim_transition,
		controller,
		district,
		slot,
		fixture["owner_key"],
		fixture["owner_ckey"],
		fixture["owner_slot_index"],
		fixture["owner_display_name"],
	)
	transition.phase = APARTMENT_CLAIM_PHASE_PUBLISHED
	transition.published_vacant_count = district.vacant_count
	controller.districts[district.district_id] = district
	controller.block_instances[block_instance.block_instance_id] = block_instance
	controller.blocks_by_building_number[district.district_id] = list("1" = block_instance)
	controller.slots_by_owner[fixture["owner_key"]] = slot
	controller.claim_transitions_by_owner[fixture["owner_key"]] = transition
	district.claim_in_progress = transition
	var/datum/json_database/apartment_authority/apartment_task8_completion_test/database = allocate(/datum/json_database/apartment_authority/apartment_task8_completion_test)
	apartments.authority_registries[fixture["owner_key"]] = database
	apartments.test_authority = list("owner_display_name" = fixture["owner_display_name"])

	original_apartments = SSapartments
	original_districts = SSdistricts
	installed_apartments = apartments
	installed_districts = controller
	SSapartments = apartments
	SSdistricts = controller
	TEST_ASSERT(controller.claim_transition_matches_publication(transition), "The completion fixture must begin as one coherent live publication owned by the exact controller under test.")
	var/completion_result = controller.complete_claim_transition(slot, fixture["owner_ckey"], fixture["owner_slot_index"])
	SSapartments = original_apartments
	SSdistricts = original_districts

	TEST_ASSERT_EQUAL(controller.release_attempts, 1, "Completion must reach exactly one attempted release of its authenticated claim token.")
	TEST_ASSERT(!completion_result, "Completion must report failure when its exact published token cannot be released.")
	TEST_ASSERT(district.quarantined, "A failed exact completion-token release must quarantine the district instead of failing silently.")
	TEST_ASSERT_EQUAL(district.quarantine_reason, APARTMENT_CLAIM_FAILURE_COMPLETION, "Completion release failure must preserve the dedicated recovery reason.")
	TEST_ASSERT_EQUAL(district.claim_in_progress, transition, "Failed completion release must retain the exact transition as recovery evidence.")

// Temporary Task 8 RED/GREEN focus set. Remove at the coordinated verification boundary.
TEST_FOCUS(/datum/unit_test/apartment_mob_identity_uses_mind_fallback_and_bounds_name)
TEST_FOCUS(/datum/unit_test/apartment_entry_rejects_slot_mind_and_client_drift)
TEST_FOCUS(/datum/unit_test/apartment_relocation_rejects_slot_mind_and_client_drift)
TEST_FOCUS(/datum/unit_test/apartment_specific_purchase_revalidates_after_yield)
TEST_FOCUS(/datum/unit_test/apartment_specific_purchase_revalidates_payment_container_chain)
TEST_FOCUS(/datum/unit_test/apartment_specific_purchase_revalidates_quote_after_yield)
TEST_FOCUS(/datum/unit_test/apartment_specific_purchase_revalidates_controller_and_target_after_yield)
TEST_FOCUS(/datum/unit_test/apartment_specific_purchase_uses_captured_district_controller)
TEST_FOCUS(/datum/unit_test/apartment_specific_purchase_uses_mind_key_fallback)
TEST_FOCUS(/datum/unit_test/apartment_specific_purchase_uses_registry_key_not_template_name)
TEST_FOCUS(/datum/unit_test/apartment_specific_purchase_keeps_captured_owner_display_name)
TEST_FOCUS(/datum/unit_test/apartment_claim_publication_rejects_deleted_and_foreign_graph)
TEST_FOCUS(/datum/unit_test/apartment_claimed_slot_authority_rejects_qdeleted_capabilities)
TEST_FOCUS(/datum/unit_test/apartment_claim_completion_quarantines_failed_token_release)
