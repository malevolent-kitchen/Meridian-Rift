#define CAT_INNER(left, right) left##right
#define CAT(left, right) CAT_INNER(left, right)

/datum/raw_del_policy_fixture/proc/consume_proc_path(proc_path)
	return proc_path

/datum/raw_del_policy_fixture/proc/unsafe()
	return consume_proc_path(/datum/proc/CAT(De, l))
