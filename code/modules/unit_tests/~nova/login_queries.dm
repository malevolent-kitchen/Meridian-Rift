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
		TEST_FAIL("The player query was deleted before the client could read the result.")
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
	if(QDELETED(flags))
		TEST_FAIL("The flags query was deleted before it finished.")
	if(QDELETED(cid))
		TEST_FAIL("The CID query was deleted before it finished.")

	flags.status = DB_QUERY_FINISHED
	cid.status = DB_QUERY_BROKEN
	var/deadline = world.time + 5 SECONDS
	UNTIL((QDELETED(flags) && QDELETED(ip) && QDELETED(cid)) || world.time >= deadline)
	for(var/query_name, result in list("flags" = flags, "IP" = ip, "CID" = cid))
		var/datum/db_query/query = result
		TEST_ASSERT(QDELETED(query), "The [query_name] query wasn't deleted after logout.")
		TEST_ASSERT(!(query in SSdbcore.all_queries), "The deleted [query_name] query is still in SSdbcore.all_queries.")
