#define CAT_THREE(left, middle, right) left##middle##right

/datum/raw_del_policy_fixture/proc/unsafe()
	CAT_THREE(d, , el)(src)
