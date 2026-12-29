/// A config entry resets to default on construction, including when its key is absent.
/datum/unit_test/nova_config_defaults/Run()
	TEST_ASSERT_EQUAL(/datum/config_entry/number/vote_autotransfer_initial::default, 2 HOURS, "Missing first vote delay.")
	TEST_ASSERT_EQUAL(/datum/config_entry/number/vote_autotransfer_interval::default, 30 MINUTES, "Missing repeat vote delay.")
	TEST_ASSERT_EQUAL(/datum/config_entry/number/vote_autotransfer_maximum::default, 4, "Missing vote cap.")
	for(var/datum/security_level/level as anything in subtypesof(/datum/security_level))
		for(var/datum/config_entry/entry as anything in list(initial(level.elevating_to_configuration_key), initial(level.lowering_to_configuration_key)))
			if(entry)
				TEST_ASSERT(length(initial(entry.default)), "Missing announcement for [entry].")
