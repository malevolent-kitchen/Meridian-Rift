#define ERASE SSgarbage.HardDelete

/datum/raw_del_policy_fixture/proc/delete_through_alias(datum/target)
	ERASE(target)
