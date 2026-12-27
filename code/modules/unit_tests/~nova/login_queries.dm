/// Use real query tracking and sync() with completion controlled by the test.
/datum/db_query/login_test/Execute(async = TRUE, log_error = TRUE)
	sync()
	return status == DB_QUERY_FINISHED

/// Stand in for a client that disappears immediately on disconnect.
/datum/login_query_caller/Destroy()
	. = ..()
	return QDEL_HINT_HARDDEL_NOW

/datum/unit_test/login_query_disconnect/Run()
	var/datum/login_query_caller/requester = new
	var/datum/db_query/login_test/player = allocate(/datum/db_query/login_test)
	player.status = DB_QUERY_FINISHED
	SSdbcore.ExecuteForClient(requester, player, warn = TRUE)
	if(QDELETED(player))
		TEST_FAIL("The connected client must retain its result until it reads it.")
	qdel(player)

	// The IP lookup finishes before disconnect, while the other two reads are still waiting.
	var/datum/db_query/login_test/flags = allocate(/datum/db_query/login_test)
	var/datum/db_query/login_test/ip = allocate(/datum/db_query/login_test)
	var/datum/db_query/login_test/cid = allocate(/datum/db_query/login_test)
	flags.status = DB_QUERY_STARTED
	ip.status = DB_QUERY_FINISHED
	cid.status = DB_QUERY_STARTED
	ASYNC
		SSdbcore.ExecuteForClient(requester, flags)
	ASYNC
		SSdbcore.QuerySelectForClient(requester, list(ip, cid))
	qdel(requester)
	if(QDELETED(flags) || QDELETED(cid))
		TEST_FAIL("Disconnect discarded an in-flight query.")

	flags.status = DB_QUERY_FINISHED
	cid.status = DB_QUERY_BROKEN
	var/deadline = world.time + 5 SECONDS
	UNTIL((QDELETED(flags) && QDELETED(ip) && QDELETED(cid)) || world.time >= deadline)
	for(var/datum/db_query/query as anything in list(flags, ip, cid))
		TEST_ASSERT(QDELETED(query) && !(query in SSdbcore.all_queries), "A completed login query outlived its caller.")
