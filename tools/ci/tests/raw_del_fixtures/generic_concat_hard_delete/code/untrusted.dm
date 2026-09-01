#define JOIN(left, right) left##right

/datum/raw_del_policy_fixture/proc/delete_through_concat(datum/target)
	SSgarbage.JOIN(Hard, Delete)(target)
