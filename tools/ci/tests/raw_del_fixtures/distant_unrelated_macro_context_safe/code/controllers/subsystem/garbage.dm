/datum/controller/subsystem/garbage/proc/HandleQueue(datum/D, level)
	if(level == HARDDELETE_LEVEL)
		HardDelete(D)
