#ifdef DEPLOY_PASCAL_PROCS
/// Exercise the generated deployment map through the same paths used by admin tools and Lua.
/datum/unit_test/pascal_procs
	var/allow_call = FALSE
	var/checked_name
	var/call_count = 0

/datum/unit_test/pascal_procs/CanProcCall(procname)
	checked_name = procname
	return allow_call

/datum/unit_test/pascal_procs/p_they(temp_gender)
	call_count++
	return "child [..()]"

/datum/unit_test/pascal_procs/Run()
	// Construct the name like an external caller. Literal call targets are excluded by the scanner.
	var/original = "p_" + "they"
	var/compiled = TYPE_PROC_REF(/datum, p_they)
	TEST_ASSERT_NOTEQUAL(original, compiled, "Deployment aliases were not applied")
	TEST_ASSERT_EQUAL(PROC_REF(p_they), compiled, "PROC_REF disagrees with TYPE_PROC_REF")
	TEST_ASSERT_EQUAL(COMPILED_PROC_NAME(original), compiled, "Original name did not resolve")
	TEST_ASSERT_EQUAL(SOURCE_PROC_NAME(compiled), original, "Could not recover source name")
	TEST_ASSERT_EQUAL(COMPILED_PROC_NAME(compiled), compiled, "Compiled name translated twice")
	TEST_ASSERT_EQUAL(SOURCE_PROC_NAME(original), original, "Source name translated twice")
	TEST_ASSERT_EQUAL(COMPILED_PROC_NAME("Del"), "Del", "Changed a native proc")
	TEST_ASSERT(!hascall(src, original), "Original name is still callable")
	TEST_ASSERT(_hascall(src, original), "SDQL could not resolve the source name")
	for(var/spelling in list(original, compiled))
		allow_call = FALSE
		checked_name = null
		var/previous_calls = call_count
		HandleUserlessProcCall("alias test", src, spelling, list())
		TEST_ASSERT_EQUAL(checked_name, original, "Permission check received an alias")
		TEST_ASSERT_EQUAL(call_count, previous_calls, "Denied call reached the override")
		allow_call = TRUE
		TEST_ASSERT_EQUAL(HandleUserlessProcCall("alias test", src, spelling, list()), "child it", "Allowed call missed its parent")
		TEST_ASSERT_EQUAL(call_count, previous_calls + 1, "Wrong dispatch count")
	var/datum/callback/cb = CALLBACK(src, original)
	TEST_ASSERT_EQUAL(cb.Invoke(), "child it", "Callback did not translate its delegate")
	TEST_ASSERT_EQUAL(p_they(), "child it", "Direct call missed the override")
	var/frame = "/datum (/datum): [compiled](\"[compiled]\")"
	var/expected_frame = "/datum (/datum): [original](\"[compiled]\")"
	for(var/owner in list("/datum/proc", "/datum/unit_test/pascal_procs"))
		var/trace = "proc name: [compiled] ([owner]/[compiled])\n  src: [compiled]()\n  call stack:\n[frame]\n[frame]\nworld: New()\n"
		var/expected = "proc name: [original] ([owner]/[original])\n  src: [compiled]()\n  call stack:\n[expected_frame]\n[expected_frame]\nworld: New()\n"
		TEST_ASSERT_EQUAL(decode_proc_trace(trace), expected, "Wrong proc path, stack frame, or argument")
		TEST_ASSERT_EQUAL(decode_proc_trace(expected), expected, "Changed a source trace")
	TEST_ASSERT_EQUAL(decode_proc_trace("message [compiled]"), "message [compiled]", "Changed non-frame text")
#endif
