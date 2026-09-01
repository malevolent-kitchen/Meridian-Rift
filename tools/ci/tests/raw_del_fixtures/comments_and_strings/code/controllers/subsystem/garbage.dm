/datum/controller/subsystem/garbage/proc/HardDelete(datum/D)
	del(D)
	// del(D)
	/*
	del(D)
	*/
	var/fake_call = "del(D)"
	fdel("del(D)")
	qdel(D)

/proc/qdel(datum/to_delete)
	del(to_delete)
