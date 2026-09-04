#define IDENTITY(value) value

/datum/raw_del_policy_fixture/proc/unsafe()
	return IDENTITY(call)(src, IDENTITY("Del"))()
