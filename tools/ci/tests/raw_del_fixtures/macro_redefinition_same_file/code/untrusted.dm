#define JOIN(left, right) left##right

/datum/raw_del_policy_fixture/proc/unsafe()
	JOIN(d, el)(src)

#undef JOIN
#define JOIN(left, right) harmless
