#ifdef DOGMOS_IN_PROCESS
/// Reserved compatibility flag; the in-process backend does not select stages from it.
/datum/config_entry/flag/dogmos_async_stages
	default = FALSE
	protection = CONFIG_ENTRY_LOCKED
#endif
