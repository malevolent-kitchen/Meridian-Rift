#ifndef DISABLE_DREAMLUAU
/datum/unit_test/lua_new_without_user/Run()
	var/datum/callback/created = wrap_lua_new(/datum/callback, list(src, PROC_REF(Run)))
	TEST_ASSERT(istype(created), "Lua did not create the callback")
	TEST_ASSERT_EQUAL(created.object, src, "Lua lost the constructor arguments")
	TEST_ASSERT(created.datum_flags & DF_VAR_EDITED, "Lua did not mark the callback as edited")
#endif

#ifdef DEPLOY_PROC_OPTIMIZATIONS
/datum/unit_test/proc_optimizations
	var/allow_call = FALSE
	var/checked_name
	var/call_count = 0

/datum/unit_test/proc_optimizations/CanProcCall(procname)
	checked_name = procname
	return allow_call

/datum/unit_test/proc_optimizations/p_they(temp_gender)
	call_count++
	return "child [..()]"

/datum/unit_test/proc_optimizations/proc/CallbackUser()
	return usr

/datum/unit_test/proc_optimizations/proc/CallbackArguments(first = "default", second = "default")
	return "[first]|[second]"

/datum/unit_test/proc_optimizations/proc/CallbackSleep()
	call_count++
	sleep(world.tick_lag)
	call_count++
	return TRUE

/datum/unit_test/proc_optimizations/Run()
	// Make the name at runtime. The preprocessor skips literal proc names.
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
	var/stored = PROC_REF(p_they)
	TEST_ASSERT_EQUAL(call(src, stored)(), "child it", "A stored reference missed the override")
	TEST_ASSERT_EQUAL(call(src, /datum::p_they())(), "it", "A proc path must call the specified implementation")
	TEST_ASSERT_EQUAL(call_async(src, stored, list()), "child it", "The async wrapper missed the override")
	var/before_async = call_count
	INVOKE_ASYNC(src, stored)
	TEST_ASSERT_EQUAL(call_count, before_async + 1, "INVOKE_ASYNC lost the stored reference")

	var/datum/callback/direct = CALLBACK(src, TYPE_PROC_REF(/datum, p_they))
	TEST_ASSERT_EQUAL(direct.InvokeAsync(), "child it", "A typed callback missed the override")
	var/timer = addtimer(cb, 1 MINUTES, TIMER_UNIQUE | TIMER_STOPPABLE)
	var/duplicate = addtimer(direct, 1 MINUTES, TIMER_UNIQUE | TIMER_STOPPABLE)
	deltimer(timer)
	if(duplicate != timer)
		deltimer(duplicate)
	TEST_ASSERT(timer && duplicate == timer, "A source name and a typed reference must share a timer")
	direct.datum_flags |= DF_VAR_EDITED
	allow_call = FALSE
	checked_name = null
	TEST_ASSERT_NULL(direct.Invoke(), "An edited callback bypassed CanProcCall")
	TEST_ASSERT_EQUAL(checked_name, original, "An edited callback lost the source name")
	allow_call = TRUE

	var/datum/callback/compiled/unbound = new(src, PROC_REF(CallbackArguments))
	TEST_ASSERT_EQUAL(unbound.Invoke(), "default|default", "The callback lost the default arguments")
	TEST_ASSERT_EQUAL(unbound.InvokeAsync("first", FALSE), "first|0", "The callback lost the arguments from InvokeAsync")
	unbound.object = null
	TEST_ASSERT_EQUAL(unbound.Invoke(), null, "The callback ran without a target")
	unbound.object = src
	unbound.datum_flags |= DF_VAR_EDITED
	TEST_ASSERT_EQUAL(unbound.Invoke("edited"), "edited|default", "The admin call lost an argument")
	TEST_ASSERT_EQUAL(checked_name, PROC_REF(CallbackArguments), "The edited callback bypassed CanProcCall")
	var/datum/callback/compiled/bound = new(src, PROC_REF(CallbackArguments), "stored")
	TEST_ASSERT_EQUAL(bound.Invoke("extra"), "stored|extra", "The callback changed the argument order")
	TEST_ASSERT_EQUAL(bound.InvokeAsync(), "stored|default", "The callback kept an argument from the previous call")
	var/datum/callback/compiled/global_call = new(GLOBAL_PROC, GLOBAL_PROC_REF(reverse_text))
	TEST_ASSERT_EQUAL(global_call.InvokeAsync("abc"), "cba", "The global call lost its argument")

	var/datum/callback/compiled/sleeper = new(src, PROC_REF(CallbackSleep))
	var/before_sleep = call_count
	TEST_ASSERT_EQUAL(sleeper.InvokeAsync(), null, "InvokeAsync waited for the proc to finish")
	TEST_ASSERT_EQUAL(call_count, before_sleep + 1, "InvokeAsync did not return at the first sleep")
	sleep(2 * world.tick_lag)
	TEST_ASSERT_EQUAL(call_count, before_sleep + 2, "The proc did not resume after sleep")

	var/mob/saved_user = allocate(/mob/living/carbon/human/consistent)
	var/mob/initial_user = usr
	usr = saved_user
	var/datum/callback/with_user = CALLBACK(src, PROC_REF(CallbackUser))
	usr = GLOB.AdminProcCallHandler
	TEST_ASSERT_EQUAL(with_user.Invoke(), usr, "Callback replaced the active user")
	usr = null
	TEST_ASSERT_EQUAL(with_user.Invoke(), saved_user, "Callback lost its user")
	TEST_ASSERT_NULL(usr, "Callback changed the caller's user")
	TEST_ASSERT_EQUAL(with_user.InvokeAsync(), saved_user, "Async callback lost its user")
	TEST_ASSERT_NULL(usr, "Async callback changed the caller's user")
	qdel(saved_user)
	TEST_ASSERT_NULL(with_user.Invoke(), "Callback restored a deleted user")
	usr = initial_user
	TEST_ASSERT_EQUAL(p_they(), "child it", "Direct call missed the override")
	TEST_ASSERT_EQUAL(p_They(), "Child it", "Capitalization helper missed the override")
	var/frame = "/datum (/datum): [compiled](\"[compiled]\")"
	var/expected_frame = "/datum (/datum): [original](\"[compiled]\")"
	for(var/owner in list("/datum/proc", "/datum/unit_test/proc_optimizations"))
		var/trace = "proc name: [compiled] ([owner]/[compiled])\n  src: [compiled]()\n  call stack:\n[frame]\n[frame]\nworld: New()\n"
		var/expected = "proc name: [original] ([owner]/[original])\n  src: [compiled]()\n  call stack:\n[expected_frame]\n[expected_frame]\nworld: New()\n"
		TEST_ASSERT_EQUAL(decode_proc_trace(trace), expected, "Wrong proc path, stack frame, or argument")
		TEST_ASSERT_EQUAL(decode_proc_trace(expected), expected, "Changed a source trace")
	TEST_ASSERT_EQUAL(decode_proc_trace("message [compiled]"), "message [compiled]", "Changed non-frame text")

	original = "get_filter_" + "data"
	compiled = COMPILED_PROC_NAME(original)
	if(deployment_proc_owner(compiled))
		TEST_ASSERT(!hascall(src, compiled), "Expected a global implementation")
		TEST_ASSERT(_hascall(src, original), "Source method not discoverable")
		TEST_ASSERT(_hascall(src, compiled), "Compiled method not discoverable")
		TEST_ASSERT(!_hascall(src, "get_" + "clamped_volume"), "Item method exposed on a datum")
		// Compare the original list by reference to detect a call on the wrong object.
		var/list/expected_filter = list("name" = "deployment test")
		filter_data = list(expected_filter)
		var/list/named_args = list("copy_data" = FALSE, "name" = expected_filter["name"])
		allow_call = FALSE
		checked_name = null
		TEST_ASSERT_NULL(HandleUserlessProcCall("global test", src, compiled, named_args), "Denied method returned data")
		TEST_ASSERT_EQUAL(checked_name, original, "Wrong name in CanProcCall")
		TEST_ASSERT_NULL(HandleUserlessProcCall("global test", GLOBAL_PROC, compiled, list(src, expected_filter["name"], FALSE)), "Moved proc bypassed permission checks")
		allow_call = TRUE
		TEST_ASSERT_EQUAL(HandleUserlessProcCall("global test", src, original, named_args), expected_filter, "Named call lost its receiver or arguments")
		#ifndef DISABLE_DREAMLUAU
		TEST_ASSERT_EQUAL(wrap_lua_datum_proc_call(src, original, named_args), expected_filter, "Lua lost the receiver or named arguments")
		#endif
		TEST_ASSERT_EQUAL(length(named_args), 2, "Dynamic dispatch changed the argument list")
		named_args[DEPLOY_GLOBAL_RECEIVER] = FALSE
		TEST_ASSERT_NULL(HandleUserlessProcCall("global test", src, original, named_args), "A named argument replaced the receiver")
		named_args[DEPLOY_GLOBAL_RECEIVER] = null
		TEST_ASSERT_NULL(HandleUserlessProcCall("global test", src, original, named_args), "A null argument replaced the receiver")
		var/datum/callback/moved = CALLBACK(src, original, expected_filter["name"], FALSE)
		TEST_ASSERT_EQUAL(moved.object, src, "The callback changed the timer target")
		TEST_ASSERT_EQUAL(moved.delegate, compiled, "The timer needs the compiled name for both spellings")
		TEST_ASSERT_EQUAL(moved.Invoke(), expected_filter, "Moved callback failed")
		TEST_ASSERT_EQUAL(moved.InvokeAsync(), expected_filter, "Async callback failed")
		var/datum/callback/lookup = CALLBACK(src, original)
		var/datum/callback/partial = CALLBACK(src, original, expected_filter["name"])
		TEST_ASSERT_EQUAL(partial.Invoke(FALSE), expected_filter, "Callback lost an argument at the call site")
		TEST_ASSERT_EQUAL(length(partial.arguments), 1, "Callback changed its stored arguments")
		expected_filter["name"] = DEPLOY_GLOBAL_RECEIVER
		TEST_ASSERT_EQUAL(lookup.Invoke(DEPLOY_GLOBAL_RECEIVER, FALSE), expected_filter, "The receiver name is valid as a positional argument")
		filter_data = null
		var/global_trace = "proc name: [compiled] (/proc/[compiled])\n  source file: artifacts/proc-optimizations/code/test.dm,17\n  call stack:\n[compiled](null, \"[compiled]\")\n"
		var/source_trace = "proc name: [original] (/datum/proc/[original])\n  source file: code/test.dm,17\n  call stack:\n[original](null, \"[compiled]\")\n"
		TEST_ASSERT_EQUAL(decode_proc_trace(global_trace), source_trace, "Lost the source type or changed a stack argument")
		TEST_ASSERT_EQUAL(decode_proc_trace(source_trace), source_trace, "Source stack was translated twice")

	var/obj/item/crowbar/item = allocate(/obj/item/crowbar)
	var/datum/callback/components = CALLBACK(item, TYPE_PROC_REF(/datum, GetComponents), /datum/component)
	TEST_ASSERT(islist(components.Invoke()), "The callback lost the component list")
	TEST_ASSERT_EQUAL(REPLACE_PRONOUNS("%PRONOUN_They %PRONOUN_are", item, PLURAL), "They are", "Pronoun lookup lost the target or gender")
	var/obj/item/missing_item
	var/evaluations = 0
	TEST_ASSERT_NULL(missing_item?.get_filter_data(++evaluations), "Expected null from an optional call on null")
	TEST_ASSERT_EQUAL(evaluations, 0, "An optional call on null evaluated its arguments")
	try
		missing_item.get_filter_data(++evaluations)
		TEST_FAIL("The caller continued after a null call")
	catch(var/exception/failure)
		TEST_ASSERT_EQUAL(evaluations, 1, "A null call must evaluate its arguments once")
		if(deployment_proc_owner(compiled))
			TEST_ASSERT(findtextEx(failure.name, original), "The null call lost the source name")
	var/list/expected_results = list()
	expected_results["p_" + "they"] = item.p_they()
	expected_results["get_" + "clamped_volume"] = item.get_clamped_volume()
	expected_results["isin" + "space"] = item.isinspace()
	for(var/source_name, expected_result in expected_results)
		TEST_ASSERT(_hascall(item, source_name), "Atom ProcCall could not resolve [source_name]")
		TEST_ASSERT_EQUAL(HandleUserlessProcCall("atom test", item, source_name, list()), expected_result, "Atom ProcCall failed for [source_name]")
		var/list/parsed = SDQL_parse(SDQL2_tokenize("CALL [source_name]() ON /obj/item"))
		TEST_ASSERT_EQUAL(length(parsed), 1, "Could not parse an SDQL call to [source_name]")
		var/list/tree = parsed[1]
		for(var/is_superuser in list(FALSE, TRUE))
			var/datum/sdql2_query/query = new(tree, is_superuser)
			var/previous_usr = usr
			usr = GLOB.AdminProcCallHandler
			var/result = world.SDQL_var(item, tree["call"][1], 1, item, is_superuser, query)
			usr = previous_usr
			qdel(query)
			TEST_ASSERT_EQUAL(result, expected_result, "SDQL failed for [source_name] with superuser=[is_superuser]")
#endif
