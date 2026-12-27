/// Hold a real tracked query at sync() until the test supplies a terminal status. No SQL connection is needed.
/datum/db_query/login_test/Execute(async = TRUE, log_error = TRUE)
	sync()
	return status == DB_QUERY_FINISHED

/// Like /client, this caller disappears immediately on disconnect.
/datum/login_query_caller/Destroy()
	. = ..()
	return QDEL_HINT_HARDDEL_NOW

/datum/login_query_caller/proc/read(datum/db_query/single, list/parallel)
	set waitfor = FALSE
	if(single)
		SSdbcore.ExecuteAndDelete(single)
	else
		SSdbcore.QuerySelectRowsAndDelete(parallel)

/datum/unit_test/login_query_disconnect/Run()
	var/datum/db_query/login_test/flags = allocate(/datum/db_query/login_test)
	var/datum/db_query/login_test/ip = allocate(/datum/db_query/login_test)
	var/datum/db_query/login_test/cid = allocate(/datum/db_query/login_test)
	flags.status = DB_QUERY_STARTED
	ip.status = DB_QUERY_STARTED
	cid.status = DB_QUERY_STARTED
	var/datum/login_query_caller/requester = new
	requester.read(flags)
	requester.read(null, list(ip, cid))
	qdel(requester)
	if(requester)
		TEST_FAIL("The caller must disappear before the reads finish.")
	for(var/datum/db_query/query as anything in list(flags, ip, cid))
		if(!(query in SSdbcore.all_queries))
			TEST_FAIL("Disconnect discarded an in-flight query.")

	flags.status = DB_QUERY_FINISHED
	cid.status = DB_QUERY_BROKEN
	ip.status = DB_QUERY_FINISHED
	var/deadline = world.time + 5 SECONDS
	UNTIL((QDELETED(flags) && QDELETED(ip) && QDELETED(cid)) || world.time >= deadline)
	for(var/datum/db_query/query as anything in list(flags, ip, cid))
		TEST_ASSERT(QDELETED(query) && !(query in SSdbcore.all_queries), "A completed login query outlived its caller.")

/datum/unit_test/login_query_results/Run()
	var/datum/db_query/login_test/player = allocate(/datum/db_query/login_test)
	player.status = DB_QUERY_FINISHED
	player.rows = list()
	var/list/rows = SSdbcore.ExecuteAndDelete(player, warn = TRUE)
	TEST_ASSERT(islist(rows) && !length(rows), "A missing player row is a successful empty result.")
	TEST_ASSERT(QDELETED(player), "The empty lookup was retained.")

	var/datum/db_query/login_test/failed = allocate(/datum/db_query/login_test)
	failed.status = DB_QUERY_BROKEN
	rows = SSdbcore.ExecuteAndDelete(failed)
	TEST_ASSERT_NULL(rows, "A failed lookup must not look like a new player.")
	TEST_ASSERT(QDELETED(failed), "The failed lookup was retained.")

	var/datum/db_query/login_test/write = allocate(/datum/db_query/login_test)
	write.status = DB_QUERY_FINISHED
	rows = SSdbcore.ExecuteAndDelete(write)
	TEST_ASSERT(islist(rows) && !length(rows) && QDELETED(write), "A successful write can return no rows.")

	var/datum/db_query/login_test/ip = allocate(/datum/db_query/login_test)
	var/datum/db_query/login_test/cid = allocate(/datum/db_query/login_test)
	ip.status = DB_QUERY_FINISHED
	ip.rows = list(list("first"), list("second"))
	cid.status = DB_QUERY_FINISHED
	cid.rows = list(list("third"))
	var/list/related = SSdbcore.QuerySelectRowsAndDelete(list(ip, cid))
	TEST_ASSERT(QDELETED(ip) && QDELETED(cid), "The related-account queries were retained.")
	TEST_ASSERT_EQUAL(related[1][2][1], "second", "The first lookup lost its second row.")
	TEST_ASSERT_EQUAL(related[2][1][1], "third", "The two result sets must stay in input order.")

	ip = allocate(/datum/db_query/login_test)
	cid = allocate(/datum/db_query/login_test)
	ip.status = DB_QUERY_BROKEN
	cid.status = DB_QUERY_FINISHED
	cid.rows = list(list("third"))
	related = SSdbcore.QuerySelectRowsAndDelete(list(ip, cid))
	TEST_ASSERT_NULL(related, "One failed read must invalidate both results.")
	TEST_ASSERT(QDELETED(ip) && QDELETED(cid), "A failed first query must not prevent cleanup of its partner.")
