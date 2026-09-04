#define DESTROY "Del"

/datum/raw_del_policy_fixture/proc/unsafe()
	call(src, DESTROY)()
