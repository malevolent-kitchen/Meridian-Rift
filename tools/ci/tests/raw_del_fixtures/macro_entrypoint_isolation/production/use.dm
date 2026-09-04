#define JOIN(left, right) harmless_join(left, right)

/proc/harmless_join(left, right)
	return list(left, right)

/datum/raw_del_policy_fixture/proc/safe()
	var/d = 1
	var/el = 2
	return JOIN(d, el)
