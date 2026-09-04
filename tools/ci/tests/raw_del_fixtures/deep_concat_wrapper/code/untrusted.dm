#define JOIN(left, right) left##right
#define FORWARD_SIX(left, right) JOIN(left, right)
#define FORWARD_FIVE(left, right) FORWARD_SIX(left, right)
#define FORWARD_FOUR(left, right) FORWARD_FIVE(left, right)
#define FORWARD_THREE(left, right) FORWARD_FOUR(left, right)
#define FORWARD_TWO(left, right) FORWARD_THREE(left, right)
#define FORWARD_ONE(left, right) FORWARD_TWO(left, right)

/datum/raw_del_policy_fixture/proc/unsafe()
	FORWARD_ONE(d, el)(src)
