#define JOIN(left, right) left##right

/datum/raw_del_policy_fixture/proc/delete_through_concat(datum/target)
	JOIN(d, el)(target)
