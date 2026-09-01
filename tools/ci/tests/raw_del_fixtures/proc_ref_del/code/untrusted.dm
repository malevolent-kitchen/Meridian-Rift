/datum/raw_del_policy_fixture/proc/collect_unsafe_refs()
	var/local_ref = PROC_REF(Del)
	var/typed_ref = TYPE_PROC_REF(/datum, Del)
	var/global_ref = GLOBAL_PROC_REF(Del)
