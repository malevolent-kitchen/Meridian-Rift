/datum/raw_del_policy_fixture/proc/safe()
	var/message = "del(src) and Hard\
Delete(src) are text"
	// The following continued token remains part of this comment. \
	del(src)
	return message
