#define EMPTY
#define CAT_THREE_INNER(left, middle, right) left##middle##right
#define CAT_THREE(left, middle, right) CAT_THREE_INNER(left, middle, right)

/datum/raw_del_policy_fixture/proc/unsafe()
	CAT_THREE(d, EMPTY, el)(src)
