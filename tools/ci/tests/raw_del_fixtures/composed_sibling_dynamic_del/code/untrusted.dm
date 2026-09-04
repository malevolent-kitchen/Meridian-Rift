#define CALL call
#define NAME "Del"

/datum/raw_del_policy_fixture/proc/unsafe()
	return CALL(src, NAME)()
