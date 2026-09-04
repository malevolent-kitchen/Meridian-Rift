#define CAT_INNER(left, right) left##right
#define CAT(left, right) CAT_INNER(left, right)
#define STRINGIFY(value) #value

/datum/raw_del_policy_fixture/proc/safe()
	return STRINGIFY(CAT(Hard, Delete))
