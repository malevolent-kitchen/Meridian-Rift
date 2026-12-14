// This file contains defines allowing targeting byond versions newer than the supported

//Update this whenever you need to take advantage of more recent byond features
#define MIN_COMPILER_VERSION 516
#define MIN_COMPILER_BUILD 1689
#if (DM_VERSION < MIN_COMPILER_VERSION || DM_BUILD < MIN_COMPILER_BUILD) && !defined(SPACEMAN_DMM) && !defined(OPENDREAM)
//Don't forget to update this part
#error Your version of BYOND is too out-of-date to compile this project. Go to https://secure.byond.com/download and update.
#error You need version 516.1689 or higher
#endif

// 516.1660 broke (x in vars), which breaks a lot of things.
#if (DM_VERSION == 516 && DM_BUILD == 1660)
#error This version of BYOND (516.1660) has a bug which prevents this codebase from loading properly. If possible, update your BYOND version. Otherwise, visit www.byond.com/download/build to download an older release.
#endif

// Keep savefile compatibilty at minimum supported level
/savefile/byond_version = MIN_COMPILER_VERSION

// So we want to have compile time guarantees these methods exist on local type
// We use wrappers for this in case some part of the api ever changes, and to make their function more clear
// For the record: GLOBAL_VERB_REF would be useless as verbs can't be global.

// APHELION EDIT ADDITION START - PASCAL_PROCS
// Admin tools use source names. DM calls use compiled names.
#ifdef DEPLOY_PASCAL_PROCS
#define COMPILED_PROC_NAME(X) deployment_proc_name(X)
#define SOURCE_PROC_NAME(X) deployment_proc_name(X, 1)

// Keep this dispatch inside the caller. A public helper can bypass the permission check.
// The guard distinguishes a named null argument from the same text in a positional argument.
#define CALL_MOVED_METHOD(TARGET, NAME, ARGS) \
	var/static/alist/moved_owners; \
	if(isnull(moved_owners)) { moved_owners = DEPLOY_GLOBAL_OWNERS; } \
	var/moved_owner = moved_owners[NAME]; \
	if(moved_owner) { \
		if(!istype(TARGET, moved_owner)) { return; } \
		if(!length(ARGS)) { return call("/proc/[NAME]")(TARGET); } \
		var/list/forwarded = list(TARGET); \
		forwarded += ARGS; \
		if(DEPLOY_GLOBAL_RECEIVER in forwarded) { \
			var/list/guard = list(DEPLOY_GLOBAL_RECEIVER = TRUE); \
			guard += forwarded; \
			if(!isnull(forwarded[DEPLOY_GLOBAL_RECEIVER]) || isnull(guard[DEPLOY_GLOBAL_RECEIVER])) { return; } \
		} \
		return call("/proc/[NAME]")(arglist(forwarded)); \
	}
#else
#define COMPILED_PROC_NAME(X) (X)
#define SOURCE_PROC_NAME(X) (X)
#endif

// APHELION EDIT ADDITION END
/// Call by name proc references, checks if the proc exists on either this type () (AND ONLY THIS TYPE) or as a global proc.
#define PROC_REF(X) (nameof(.proc/##X))
/// Call by name verb references, checks if the verb exists on either this type or as a global verb.
#define VERB_REF(X) (nameof(.verb/##X))

/// Call by name proc reference, checks if the proc exists on either the given type or as a global proc
#define TYPE_PROC_REF(TYPE, X) (nameof(##TYPE.proc/##X))
/// Call by name verb reference, checks if the verb exists on either the given type or as a global verb
#define TYPE_VERB_REF(TYPE, X) (nameof(##TYPE.verb/##X))

/// Call by name proc reference, checks if the proc is an existing global proc
#define GLOBAL_PROC_REF(X) (/proc/##X)
