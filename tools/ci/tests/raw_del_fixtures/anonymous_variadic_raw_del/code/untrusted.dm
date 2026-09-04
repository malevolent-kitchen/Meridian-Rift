#define CAT_INNER(left, right) left##right
#define CAT(left, right) CAT_INNER(left, right)
#define DISPATCH(...) CAT(c, all)(src, "Del")

/datum/raw_del_policy_fixture/proc/unsafe()
	DISPATCH(src, "reason")()
