#define CAT_INNER(left, right) left##right
#define CAT(left, right) CAT_INNER(left, right)
#if 0
#define STRINGIFY(value) #value
#endif

/datum/raw_del_policy_fixture/proc/unsafe()
	return STRINGIFY(/datum/proc/CAT(De, l))
