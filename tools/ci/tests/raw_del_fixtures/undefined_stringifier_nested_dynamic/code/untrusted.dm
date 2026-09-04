#define CAT_INNER(left, right) left##right
#define CAT(left, right) CAT_INNER(left, right)
#define STRINGIFY(value) #value
#undef STRINGIFY

/datum/raw_del_policy_fixture/proc/unsafe()
	return STRINGIFY(/datum/proc/CAT(De, l))
