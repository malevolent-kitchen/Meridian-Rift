/**
 *# Callback Datums
 *A datum that holds a proc to be called on another object, used to track proccalls to other objects
 *
 * ## USAGE
 *
 * ```
 * var/datum/callback/C = new(object|null, PROC_REF(procname), arg1, arg2, ... argn)
 * var/timerid = addtimer(C, time, timertype)
 * you can also use the compiler define shorthand
 * var/timerid = addtimer(CALLBACK(object|null, PROC_REF(procname), arg1, arg2, ... argn), time, timertype)
 * ```
 *
 * Note: proc strings can only be given for datum proc calls, global procs must be proc paths
 *
 * Also proc strings are strongly advised against because they don't compile error if the proc stops existing
 *
 * In some cases you can provide a shortform of the procname, see the proc typepath shortcuts documentation below
 *
 * ## INVOKING THE CALLBACK
 *`var/result = C.Invoke(args, to, add)` additional args are added after the ones given when the callback was created
 *
 * `var/result = C.InvokeAsync(args, to, add)` Asyncronous - returns . on the first sleep then continues on in the background
 * after the sleep/block ends, otherwise operates normally.
 *
 * ## PROC TYPEPATH SHORTCUTS
 * (these operate on paths, not types, so to these shortcuts, datum is NOT a parent of atom, etc...)
 *
 * ### proc defined on current(src) object OR overridden at src or any of its parents:
 * PROC_REF(procname)
 *
 * `CALLBACK(src, PROC_REF(some_proc_here))`
 *
 * ### global proc
 * GLOBAL_PROC_REF(procname)
 *
 * `CALLBACK(src, GLOBAL_PROC_REF(some_proc_here))`
 *
 *
 * ### proc defined on some type
 * TYPE_PROC_REF(/some/type/, some_proc_here)
 */
/datum/callback

	///The object we will be calling the proc on
	var/datum/object = GLOBAL_PROC
	///The proc we will be calling on the object
	var/delegate
	///A list of arguments to pass into the proc
	var/list/arguments
	///A weak reference to the user who triggered this callback
	var/datum/weakref/user
// APHELION EDIT ADDITION START - PROC_OPTIMIZATIONS

/// The preprocessor uses this type only if the method stays on the object.
/datum/callback/compiled

// Only this type skips the alias lookup in New(). Subtypes use the parent proc.
#define INVOKE_COMPILED_CALLBACK(...) \
	if((datum_flags & DF_VAR_EDITED) || object == GLOBAL_PROC || type != /datum/callback/compiled) { return ..(); } \
	if(user && !usr) { usr = user.resolve(); } \
	if(!object) { return; } \
	if(!length(args)) { return call(object, delegate)(arglist(arguments)); } \
	if(length(arguments)) { return call(object, delegate)(arglist(arguments + args)); } \
	return call(object, delegate)(arglist(args))

/datum/callback/compiled/Invoke(...)
	INVOKE_COMPILED_CALLBACK()

/datum/callback/compiled/InvokeAsync(...)
	set waitfor = FALSE
	INVOKE_COMPILED_CALLBACK()

#undef INVOKE_COMPILED_CALLBACK
// APHELION EDIT ADDITION END

/**
 * Create a new callback datum
 *
 * Arguments
 * * thingtocall the object to call the proc on
 * * proctocall the proc to call on the target object
 * * ... an optional list of extra arguments to pass to the proc
 */
/datum/callback/New(thingtocall, proctocall, ...)
	/* // APHELION EDIT REMOVAL START
	if (thingtocall)
		object = thingtocall
	*/ // APHELION EDIT REMOVAL END
	// APHELION EDIT ADDITION START - PROC_OPTIMIZATIONS
	object = thingtocall || GLOBAL_PROC
	#ifdef DEPLOY_PROC_OPTIMIZATIONS
	if(type != /datum/callback/compiled && object != GLOBAL_PROC)
		var/static/alist/aliases
		if(isnull(aliases))
			aliases = alist()
			for(var/original, compiled in json_decode(file2text('artifacts/proc-optimizations/aliases.json')))
				aliases[original] = compiled
		proctocall = aliases[proctocall] || proctocall
	#endif
	// APHELION EDIT ADDITION END
	delegate = proctocall
	if (length(args) > 2)
		arguments = args.Copy(3)
	if(usr)
		user = (ismob(usr) && !QDELING(usr) && usr.weak_reference) || WEAKREF(usr) // APHELION EDIT CHANGE - Reuse a live user's weak reference. ORIGINAL: user = WEAKREF(usr)

/**
 * Qdel a callback datum
 * This is not allowed and will stack trace. callback datums are structs, if they are referenced they exist
 *
 * Arguments
 * * force set to true to force the deletion to be allowed.
 * * ... an optional list of extra arguments to pass to the proc
 */
/datum/callback/Destroy(force=FALSE, ...)
	SHOULD_CALL_PARENT(FALSE)
	if (force)
		return ..()
	stack_trace("Callbacks can not be qdeleted. If they are referenced, they must exist. ([object == GLOBAL_PROC ? GLOBAL_PROC : object.type] [delegate])")
	return QDEL_HINT_LETMELIVE

/**
 * Invoke this callback
 *
 * Calls the registered proc on the registered object, if the user ref
 * can be resolved it also inclues that as an arg
 *
 * If the datum being called on is varedited, the call is wrapped via [WrapAdminProcCall][/proc/WrapAdminProcCall]
 */
/datum/callback/proc/Invoke(...)
	/* // APHELION EDIT REMOVAL START
	if(!usr)
		var/datum/weakref/W = user
		if(W)
			var/mob/M = W.resolve()
			if(M)
				if (length(args))
					return world.push_usr(arglist(list(M, src) + args))
				return world.push_usr(M, src)
	*/ // APHELION EDIT REMOVAL END
	// APHELION EDIT ADDITION START - BYOND keeps usr local to this call.
	if(user && !usr)
		usr = user.resolve()
		// The subtype needs the saved user in its Invoke() override.
		if(usr && type != /datum/callback && type != /datum/callback/compiled)
			return length(args) ? Invoke(arglist(args)) : Invoke()
	// APHELION EDIT ADDITION END

	if (!object)
		return

	var/list/calling_arguments = arguments
	if (length(args))
		if (length(arguments))
			calling_arguments = calling_arguments + args //not += so that it creates a new list so the arguments list stays clean
		else
			calling_arguments = args
	if(datum_flags & DF_VAR_EDITED)
		if(usr != GLOB.AdminProcCallHandler && !(usr && usr?.client?.ckey)) //This happens when a timer or the MC invokes a callback
			return HandleUserlessProcCall(usr, object, delegate, calling_arguments)
		return WrapAdminProcCall(object, delegate, calling_arguments)
	if (object == GLOBAL_PROC)
		return call(delegate)(arglist(calling_arguments))
	// APHELION EDIT ADDITION START - PROC_OPTIMIZATIONS
	#ifdef DEPLOY_PROC_OPTIMIZATIONS
	CALL_MOVED_METHOD(object, delegate, calling_arguments)
	#endif
	if(isnull(calling_arguments))
		return call(object, delegate)()
	// APHELION EDIT ADDITION END
	return call(object, delegate)(arglist(calling_arguments))

/**
 * Invoke this callback async (waitfor=false)
 *
 * Calls the registered proc on the registered object, if the user ref
 * can be resolved it also inclues that as an arg
 *
 * If the datum being called on is varedited, the call is wrapped via WrapAdminProcCall
 */
/datum/callback/proc/InvokeAsync(...)
	set waitfor = FALSE

	/* // APHELION EDIT REMOVAL START
	if(!usr)
		var/datum/weakref/W = user
		if(W)
			var/mob/M = W.resolve()
			if(M)
				if (length(args))
					return world.push_usr(arglist(list(M, src) + args))
				return world.push_usr(M, src)
	*/ // APHELION EDIT REMOVAL END
	// APHELION EDIT ADDITION START - BYOND keeps usr local to this call.
	if(user && !usr)
		usr = user.resolve()
		// The subtype needs the saved user in its Invoke() override.
		if(usr && type != /datum/callback && type != /datum/callback/compiled)
			return length(args) ? Invoke(arglist(args)) : Invoke()
	// APHELION EDIT ADDITION END

	if (!object)
		return

	var/list/calling_arguments = arguments
	if (length(args))
		if (length(arguments))
			calling_arguments = calling_arguments + args //not += so that it creates a new list so the arguments list stays clean
		else
			calling_arguments = args
	if(datum_flags & DF_VAR_EDITED)
		if(usr != GLOB.AdminProcCallHandler && !(usr && usr?.client?.ckey)) //This happens when a timer or the MC invokes a callback
			return HandleUserlessProcCall(usr, object, delegate, calling_arguments)
		return WrapAdminProcCall(object, delegate, calling_arguments)
	if (object == GLOBAL_PROC)
		return call(delegate)(arglist(calling_arguments))
	// APHELION EDIT ADDITION START - PROC_OPTIMIZATIONS
	#ifdef DEPLOY_PROC_OPTIMIZATIONS
	CALL_MOVED_METHOD(object, delegate, calling_arguments)
	#endif
	if(isnull(calling_arguments))
		return call(object, delegate)()
	// APHELION EDIT ADDITION END
	return call(object, delegate)(arglist(calling_arguments))

/**
	Helper datum for the select callbacks proc
 */
/datum/callback_select
	var/list/finished
	var/pendingcount
	var/total

/datum/callback_select/New(count, savereturns)
	total = count
	if (savereturns)
		finished = new(count)


/datum/callback_select/proc/invoke_callback(index, datum/callback/callback, list/callback_args, savereturn = TRUE)
	set waitfor = FALSE
	if (!callback || !istype(callback))
		//This check only exists because the alternative is callback_select would block forever if given invalid data
		CRASH("invalid callback passed to invoke_callback")
	if (!length(callback_args))
		callback_args = list()
	pendingcount++
	var/rtn = callback.Invoke(arglist(callback_args))
	pendingcount--
	if (savereturn)
		finished[index] = rtn

/**
 * Runs a list of callbacks asyncronously, returning only when all have finished
 *
 * Callbacks can be repeated, to call it multiple times
 *
 * Arguments:
 * * list/callbacks the list of callbacks to be called
 * * list/callback_args the list of lists of arguments to pass into each callback
 * * savereturns Optionally save and return the list of returned values from each of the callbacks
 * * resolution The number of byond ticks between each time you check if all callbacks are complete
 */
/proc/callback_select(list/callbacks, list/callback_args, savereturns = TRUE, resolution = 1)
	if (!callbacks)
		return
	var/count = length(callbacks)
	if (!count)
		return
	if (!callback_args)
		callback_args = list()

	callback_args.len = count

	var/datum/callback_select/CS = new(count, savereturns)
	for (var/i in 1 to count)
		CS.invoke_callback(i, callbacks[i], callback_args[i], savereturns)

	while(CS.pendingcount)
		sleep(resolution*world.tick_lag)
	return CS.finished
