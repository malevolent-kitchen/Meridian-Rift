/// Every possible random roll must be a constructible bounty.
/datum/unit_test/bounty_job_pool/Run()
	var/datum/id_trim/job/cargo_technician/trim = allocate(/datum/id_trim/job/cargo_technician)
	for(var/job in 1 to MAXIMUM_BOUNTY_JOBS)
		var/bounty_type = trim.get_random_bounty_type(job)
		TEST_ASSERT(ispath(bounty_type, /datum/bounty), "No bounty for job [job].")
		var/datum/bounty/bounty = allocate(bounty_type)
		TEST_ASSERT(istype(bounty), "Failed to build [bounty_type] for job [job].")
	TEST_ASSERT(ispath(trim.get_random_bounty_type(CIV_JOB_VIRO), /datum/bounty/virus), "Virology needs a virus bounty.")

/// A random roll always lands on a station job, and a trim with no job uses an off-station pool from the job on the bank account.
/datum/unit_test/bounty_off_station_pools/Run()
	var/datum/id_trim/jobless_trim = allocate(/datum/id_trim)
	var/list/off_station_bounties = typecacheof(list(
		/datum/bounty/item/ds2,
		/datum/bounty/item/ds2_engie,
		/datum/bounty/item/interdyne_med,
		/datum/bounty/item/interdyne_slime,
		/datum/bounty/item/shared_botany,
		/datum/bounty/item/shared_chef,
		/datum/bounty/item/tarkon,
		/datum/bounty/reagent/shared_chef,
		/datum/bounty/interdyne_pill,
		/datum/bounty/interdyne_reagent,
	))
	for(var/roll in 1 to 100)
		var/rolled_type = jobless_trim.get_random_bounty_type(CIV_JOB_RANDOM)
		TEST_ASSERT(!off_station_bounties[rolled_type], "A random roll gave the off-station bounty [rolled_type].")

	var/datum/job/tarkon/tarkon_job = SSjob.get_job_type(/datum/job/tarkon)
	var/list/datum/bounty/offered = jobless_trim.generate_bounty_list(bounty_rolls = 1, assistant_failsafe = FALSE, account_job = tarkon_job)
	TEST_ASSERT_EQUAL(length(offered), 1, "A trim with no job offered no bounty.")
	var/datum/bounty/offer = offered[1]
	TEST_ASSERT(istype(offer, /datum/bounty/item/tarkon) || istype(offer, /datum/bounty/item/shared_chef) || istype(offer, /datum/bounty/reagent/shared_chef), "The jobless trim ignored the account's Tarkon job and offered [offer.type].")
	QDEL_LIST(offered)

/// Credit only the requested chemical and stop accepting shipments once the order is full.
/datum/unit_test/bounty_interdyne_chemicals/Run()
	for(var/bounty_type in list(/datum/bounty/interdyne_reagent/chemical_simple, /datum/bounty/interdyne_reagent/chemical_complex))
		var/datum/bounty/interdyne_reagent/order = allocate(bounty_type)
		var/obj/item/reagent_containers/cup/beaker/sample = EASY_ALLOCATE()
		TEST_ASSERT(!order.ship(sample), "An empty beaker counted for [order].")
		sample.reagents.add_reagent(order.wanted_reagent.type, 5)
		TEST_ASSERT_EQUAL(order.contribution_amount(sample), 5, "The pad should credit units, not beakers.")
		TEST_ASSERT(order.ship(sample) && !order.can_claim(), "A partial shipment should leave [order] open.")
		var/obj/item/reagent_containers/cup/beaker/rest = EASY_ALLOCATE()
		rest.reagents.add_reagent(order.wanted_reagent.type, order.required_volume)
		TEST_ASSERT(order.ship(rest) && order.can_claim(), "A full shipment should pay out [order].")
		TEST_ASSERT_EQUAL(order.get_total(), order.required_volume, "Surplus units inflated progress.")
		TEST_ASSERT(!order.applies_to(rest), "A finished bounty still accepts chemicals.")

/datum/unit_test/bounty_interdyne_pills/Run()
	var/datum/bounty/interdyne_pill/simple_pill/order = allocate(/datum/bounty/interdyne_pill/simple_pill)
	var/obj/item/reagent_containers/applicator/pill/pill = EASY_ALLOCATE()
	TEST_ASSERT(order.wanted_vol <= pill.volume, "A pill cannot hold the requested dose.")
	pill.reagents.add_reagent(order.wanted_reagent.type, order.wanted_vol - 1)
	TEST_ASSERT(!order.ship(pill), "An underfilled pill counted.")
	pill.reagents.add_reagent(order.wanted_reagent.type, 1)
	order.required_count = 1
	TEST_ASSERT(!order.can_claim() && order.ship(pill) && order.can_claim(), "A correctly dosed pill did not complete the order.")
	TEST_ASSERT(!order.ship(pill), "A completed order accepted another pill.")
