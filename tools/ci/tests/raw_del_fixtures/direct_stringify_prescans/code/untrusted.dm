#define CAT_INNER(left, right) left##right
#define CAT(left, right) CAT_INNER(left, right)
#define STRINGIFY(value) #value

/datum/raw_del_policy_fixture/proc/unsafe()
	call(SSgarbage, STRINGIFY(CAT(Hard, Delete)))(src)
