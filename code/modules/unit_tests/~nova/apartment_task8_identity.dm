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
			PROC_REF(apply_mob_identity_drift),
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
			PROC_REF(apply_mob_identity_drift),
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

/datum/computer_file/program/real_estate/apartment_task8_identity_test
	var/datum/controller/subsystem/districts/apartment_task8_identity_test/test_districts
	var/finalization_calls = 0

/datum/computer_file/program/real_estate/apartment_task8_identity_test/get_district_controller()
	return test_districts

/// Storage is not the subject of this test. An absent record is the complete real response shape needed by the
/// purchase precondition, while avoiding creation of owner-shard files for deliberately aborted purchases.
/datum/computer_file/program/real_estate/apartment_task8_identity_test/get_operator_apartment_record(mob/user, datum/apartment_mob_identity/identity)
	return null

/// Observable payment seam: if stale authority reaches finalization, the exact account passed by production is
/// debited. Tests assert balances, not this helper's call count, so they fail on the unsafe consumer behavior.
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
	return payment_account && !QDELETED(payment_account) && payment_account.adjust_money(-base_price, "Task 8 stale purchase probe")

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield
	parent_type = /datum/unit_test/apartment_task8_identity_base

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/proc/mutate_purchase_during_top_up(
	mutation_kind,
	mob/living/user,
	datum/mind/replacement_mind,
	datum/computer_file/program/real_estate/apartment_task8_identity_test/program,
	obj/item/modular_computer/computer,
	obj/item/card/id/captured_card,
	obj/item/card/id/replacement_card,
	datum/bank_account/captured_account,
	datum/bank_account/replacement_account,
)
	callback_ran = TRUE
	switch(mutation_kind)
		if("account_replacement")
			computer.stored_id = replacement_card
			program.current_user = replacement_account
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

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/proc/run_purchase_case(mutation_kind, case_number)
	callback_ran = FALSE
	var/identity_key = "TaskEightPurchase[case_number]"
	var/slot_index = 40 + case_number
	var/list/user_fixture = make_identity_user(identity_key, slot_index, run_loc_floor_bottom_left)
	var/mob/living/user = user_fixture["user"]
	var/datum/mind/replacement_mind = allocate(/datum/mind, "TaskEightPurchaseReplacement[case_number]")
	replacement_mind.original_character_slot_index = slot_index

	var/datum/controller/subsystem/districts/apartment_task8_identity_test/test_districts = allocate(/datum/controller/subsystem/districts/apartment_task8_identity_test)
	var/datum/district_definition/definition = allocate(/datum/district_definition)
	definition.district_id = "task8_identity_[case_number]"
	definition.display_name = "Task 8 Identity District [case_number]"
	var/datum/map_template/condo/apartment_task8_identity_test/interior_template = allocate(/datum/map_template/condo/apartment_task8_identity_test)
	definition.interior_templates_by_room_type = list("normal" = interior_template)
	var/datum/district/district = allocate(/datum/district)
	district.district_id = definition.district_id
	district.vacant_count = 1
	district.total_units = 1
	var/datum/district_block_instance/block_instance = allocate(/datum/district_block_instance)
	block_instance.block_instance_id = "[definition.district_id]_1"
	block_instance.district_id = definition.district_id
	block_instance.building_number = 1
	var/datum/district_slot/target_slot = allocate(/datum/district_slot)
	target_slot.block_instance = block_instance
	target_slot.slot_index = 1
	target_slot.unit_number = 1
	block_instance.slots = list("1" = target_slot)
	district.block_instance_ids = list(block_instance.block_instance_id)
	test_districts.district_definitions[definition.district_id] = definition
	test_districts.districts[definition.district_id] = district
	test_districts.block_instances[block_instance.block_instance_id] = block_instance
	test_districts.blocks_by_building_number[definition.district_id] = list("1" = block_instance)

	var/datum/computer_file/program/real_estate/apartment_task8_identity_test/program = allocate(/datum/computer_file/program/real_estate/apartment_task8_identity_test)
	program.test_districts = test_districts
	var/datum/bank_account/captured_account = allocate(/datum/bank_account, "Captured Task 8 Account [case_number]", null, 1, FALSE)
	var/datum/bank_account/replacement_account = allocate(/datum/bank_account, "Replacement Task 8 Account [case_number]", null, 1, FALSE)
	captured_account.account_balance = interior_template.base_price * 2
	replacement_account.account_balance = interior_template.base_price * 3
	var/starting_captured_balance = captured_account.account_balance
	var/starting_replacement_balance = replacement_account.account_balance
	var/obj/item/card/id/advanced/captured_card = allocate(/obj/item/card/id/advanced, run_loc_floor_bottom_left)
	var/obj/item/card/id/advanced/replacement_card = allocate(/obj/item/card/id/advanced, run_loc_floor_bottom_left)
	captured_card.set_account(captured_account)
	replacement_card.set_account(replacement_account)
	var/obj/item/modular_computer/computer = allocate(/obj/item/modular_computer, run_loc_floor_bottom_left)
	computer.stored_id = captured_card
	program.computer = computer
	program.current_user = captured_account
	test_districts.during_top_up = CALLBACK(
		src,
		PROC_REF(mutate_purchase_during_top_up),
		mutation_kind,
		user,
		replacement_mind,
		program,
		computer,
		captured_card,
		replacement_card,
		captured_account,
		replacement_account,
	)

	program.buy_specific_unit(definition.district_id, block_instance.building_number, target_slot.unit_number, user)
	TEST_ASSERT(callback_ran, "The [mutation_kind] purchase fixture must mutate during the actual yielding buy_specific_unit claim.")
	TEST_ASSERT_EQUAL(test_districts.top_up_calls, 1, "The [mutation_kind] purchase must cross exactly one real claim top-up boundary.")
	TEST_ASSERT_EQUAL(program.finalization_calls, 0, "Stale [mutation_kind] authority must be rejected before entitlement/payment finalization.")
	if(mutation_kind == "account_deletion")
		TEST_ASSERT(QDELETED(captured_account), "The account-deletion fixture must delete the exact originally captured account during top-up.")
	else
		TEST_ASSERT_EQUAL(captured_account.account_balance, starting_captured_balance, "Rejected [mutation_kind] drift must not debit the originally captured account.")
	TEST_ASSERT_EQUAL(replacement_account.account_balance, starting_replacement_balance, "Rejected [mutation_kind] drift must never debit the replacement account.")
	TEST_ASSERT_EQUAL(test_districts.rollback_calls, 1, "A post-claim [mutation_kind] rejection must release the exact provisional unit through its CAS rollback.")
	TEST_ASSERT_NULL(target_slot.owner_ckey, "A post-claim [mutation_kind] rejection must leave no published unit owner.")
	TEST_ASSERT_NULL(test_districts.slots_by_owner[test_districts.owner_key(identity_key, slot_index)], "A post-claim [mutation_kind] rejection must remove the exact owner lookup.")

/datum/unit_test/apartment_specific_purchase_revalidates_after_yield/Run()
	var/case_number = 0
	for(var/mutation_kind in list("account_replacement", "account_deletion", "identity_slot", "identity_mind"))
		run_purchase_case(mutation_kind, ++case_number)

