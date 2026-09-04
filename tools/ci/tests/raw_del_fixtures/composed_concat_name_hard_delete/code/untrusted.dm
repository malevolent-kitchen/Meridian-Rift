#define CAT_INNER(left, right) left##right
#define CAT(left, right) CAT_INNER(left, right)
#define NAME "HardDelete"

/datum/raw_del_policy_fixture/proc/unsafe()
	return CAT(c, all)(src, NAME)()
