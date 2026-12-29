/// One after_spawn call should grant one linked account, even when no client is present.
/datum/unit_test/cargo_gorilla_account
	/// Account cleanup leaves an empty job list if this was the first grant.
	var/had_accounts

/datum/unit_test/cargo_gorilla_account/Destroy()
	. = ..()
	if(had_accounts == FALSE && !length(SSeconomy.bank_accounts_by_job[/datum/job/cargo_gorilla]))
		SSeconomy.bank_accounts_by_job -= /datum/job/cargo_gorilla

/datum/unit_test/cargo_gorilla_account/Run()
	var/mob/living/basic/gorilla/cargorilla/gorilla = allocate(__IMPLIED_TYPE__)
	gorilla.mind_initialize()
	allocated += gorilla.mind
	var/datum/job/cargo_gorilla/job = allocate(__IMPLIED_TYPE__)
	gorilla.mind.set_assigned_role(job)

	had_accounts = (job.type in SSeconomy.bank_accounts_by_job)
	var/previous_target = SSeconomy.station_target
	job.after_spawn(gorilla, null)
	SSeconomy.station_target = previous_target

	// A second grant replaces the first account memory. Count accounts for this job instance.
	var/list/accounts = list()
	for(var/datum/bank_account/candidate as anything in SSeconomy.bank_accounts_by_job[job.type])
		if(candidate.account_job == job)
			accounts += candidate
			// The account needs a valid job during cleanup.
			allocated.Insert(allocated.len, candidate)

	TEST_ASSERT_EQUAL(length(accounts), 1, "A Cargo Gorilla should have one bank account.")
	var/datum/bank_account/account = accounts[1]
	var/obj/item/card/id/advanced/cargo_gorilla/card = gorilla.is_holding_item_of_type(/obj/item/card/id/advanced/cargo_gorilla)
	TEST_ASSERT_EQUAL(card?.registered_account, account, "The ID should use the new account.")
	TEST_ASSERT(card in account.bank_cards, "The account should track the ID.")
	TEST_ASSERT_EQUAL(account.account_balance, job.paycheck * STARTING_PAYCHECKS, "The account should receive one starting payment.")
