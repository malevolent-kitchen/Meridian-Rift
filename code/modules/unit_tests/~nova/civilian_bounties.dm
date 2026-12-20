/// Every possible random roll must be a constructible bounty.
/datum/unit_test/bounty_job_pool/Run()
	var/datum/id_trim/job/cargo_technician/trim = allocate(/datum/id_trim/job/cargo_technician)
	for(var/job in 1 to MAXIMUM_BOUNTY_JOBS)
		TEST_ASSERT(ispath(trim.get_random_bounty_type(job), /datum/bounty), "No bounty for job [job].")
	TEST_ASSERT(ispath(trim.get_random_bounty_type(CIV_JOB_VIRO), /datum/bounty/virus), "Virology needs a virus bounty.")
