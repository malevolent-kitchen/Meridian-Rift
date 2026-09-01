/datum/raw_del_policy_fixture/proc/delete_dynamically(datum/target)
	call(SSgarbage, "HardDelete")(target)
