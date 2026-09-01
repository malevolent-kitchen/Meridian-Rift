#define JOIN(left, right) left##right
#define ERASE(target) JOIN(d, el)(target)

/datum/raw_del_policy_fixture/proc/delete_through_wrapper(datum/target)
	ERASE(target)
