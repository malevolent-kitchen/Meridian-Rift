/// Captures the actual reporter output rather than searching source text for logging calls.
/datum/unit_test/apartment_security_reporting
	var/list/summaries = list()
	var/list/notifications = list()

/datum/unit_test/apartment_security_reporting/proc/receive_summary(list/summary, notify_admins)
	summaries += list(summary)
	if(notify_admins)
		notifications += list(summary)

/datum/unit_test/apartment_security_reporting/Run()
	var/reporter_type = text2path("/datum/apartment_security_reporter")
	TEST_ASSERT(reporter_type, "Security reporting must have an implemented bounded aggregation mechanism.")
	var/datum/reporter = new reporter_type(CALLBACK(src, PROC_REF(receive_summary)))
	TEST_ASSERT(hascall(reporter, "record_event") && hascall(reporter, "flush_window"), "Reporting must expose event accumulation and an explicit action-window flush.")
	var/list/details = list("byte_count" = 2097153, "content" = "PRIVATE CONTENT SENTINEL", "secret" = "PRIVATE SECRET SENTINEL")
	var/window = call(reporter, "record_event")("RePort Owner", 1, 4, "restore", "byte_cap", details, 0)
	call(reporter, "record_event")("reportowner", 1, 4, "restore", "byte_cap", details, 1)
	call(reporter, "record_event")("reportowner", 1, 4, "restore", "unknown_type", list("type" = "/obj/item"), 2)
	call(reporter, "flush_window")(window, 2)
	TEST_ASSERT_EQUAL(length(summaries), 1, "One action window emits one aggregate summary.")
	TEST_ASSERT_EQUAL(length(notifications), 1, "Different reasons within one window still notify administrators only once.")
	var/list/first = summaries[1]
	TEST_ASSERT_EQUAL(first["owner_key"], "reportowner::1", "Report identity must use the same normalized owner binding.")
	TEST_ASSERT_EQUAL(first["counts"]["byte_cap"], 2, "Repeated reasons retain exact counts.")
	var/encoded = json_encode(first)
	TEST_ASSERT(!findtext(encoded, "PRIVATE CONTENT SENTINEL") && !findtext(encoded, "PRIVATE SECRET SENTINEL"), "Unknown/raw content fields must not reach the log sink.")
	window = call(reporter, "record_event")("reportowner", 1, 5, "restore", "byte_cap", list(), 3)
	call(reporter, "flush_window")(window, 3)
	TEST_ASSERT_EQUAL(length(notifications), 1, "A new generation must not bypass owner/reason notification cooldown.")
	// The first notification was emitted at time 2, so its five-minute cooldown expires at 3002.
	window = call(reporter, "record_event")("reportowner", 1, 6, "restore", "byte_cap", list(), 3003)
	call(reporter, "flush_window")(window, 3003)
	TEST_ASSERT_EQUAL(length(notifications), 2, "Cooldown expiry permits the next aggregate notification.")
	var/list/last = notifications[2]
	TEST_ASSERT_EQUAL(last["counts"]["byte_cap"], 2, "Suppressed counters must carry into the next notification summary.")
	qdel(reporter)
