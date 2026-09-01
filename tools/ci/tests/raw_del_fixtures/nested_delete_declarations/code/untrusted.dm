/datum/raw_del_policy_fixture
	Del()
		return ..()

	proc
		HardDelete(datum/target)
			return target
