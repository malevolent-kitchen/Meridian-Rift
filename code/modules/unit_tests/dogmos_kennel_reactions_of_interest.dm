#ifdef DOGMOS_IN_PROCESS
/// A fire should leave room for other reactions in the event history.
/datum/unit_test/dogmos_kennel_reactions_of_interest
	parent_type = /datum/unit_test/dogmos_diagnostics_fixture
	var/list/original_results
	var/list/original_seen
	var/turf/open/site

/datum/unit_test/dogmos_kennel_reactions_of_interest/Run()
	site = run_loc_floor_bottom_left
	original_results = site.air.reaction_results
	original_seen = site.kennel_last_reaction_results
	SSair.diagnostics.kennel_reaction_magnitude_threshold = 100
	for(var/amount in list(50, 500, 500, 700))
		site.air.reaction_results = list("plasmafire" = amount)
		SSair.diagnostics.check_kennel_reaction_of_interest(site)
		SSair.diagnostics.check_kennel_reaction_of_interest(site)
	var/datum/dogmos_diagnostics/owner = SSair.diagnostics
	TEST_ASSERT_EQUAL(length(owner.recent_reactions_of_interest), 1, "A fire repeated within the same area and air cycle.")
	TEST_ASSERT_EQUAL(owner.recent_reactions_of_interest[1]["amount"], 500, "The first qualifying reaction was lost.")
	site.air.reaction_results = list("tritfire" = 300)
	owner.check_kennel_reaction_of_interest(site)
	TEST_ASSERT_EQUAL(length(owner.recent_reactions_of_interest), 2, "A separate reaction was suppressed.")

	owner.kennel_reaction_cycle--
	site.air.reaction_results = list("plasmafire" = 500)
	owner.check_kennel_reaction_of_interest(site)
	TEST_ASSERT_EQUAL(length(owner.recent_reactions_of_interest), 3, "The next cycle could not record the same reaction.")
	TEST_ASSERT_EQUAL(owner.kennel_logged_events, 3, "The event log included duplicate reactions.")

/datum/unit_test/dogmos_kennel_reactions_of_interest/Destroy()
	if(site)
		site.air.reaction_results = original_results
		site.kennel_last_reaction_results = original_seen
	site = null
	original_results = null
	original_seen = null
	return ..()
#endif
