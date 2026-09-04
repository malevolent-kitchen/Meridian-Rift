#define RAW_D d
#define RAW_EL el
#define CAT_INNER(left, right) left##right
#define CAT(left, right) CAT_INNER(left, right)

/datum/raw_del_policy_fixture/proc/unsafe()
	CAT(RAW_D, RAW_EL)(src)
