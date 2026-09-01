/datum/controller/subsystem/garbage/proc/HardDelete(datum/D)
	del(D)
	var/simple_raw = @#del(src) target.Del() SSgarbage.HardDelete(src) GENERAL_PROTECT_DATUM(/obj/item)#
	var/quoted_raw = @"del(src) target.Del() SSgarbage.HardDelete(src) GENERAL_PROTECT_DATUM(/obj/item)"
	var/document = {"first " del(src) target.Del() SSgarbage.HardDelete(src) GENERAL_PROTECT_DATUM(/obj/item) " last"}
	var/raw_document = @{"first " del(src) target.Del() SSgarbage.HardDelete(src) GENERAL_PROTECT_DATUM(/obj/item) " last"}
	var/delimited_raw = @(END)del(src) target.Del() SSgarbage.HardDelete(src) GENERAL_PROTECT_DATUM(/obj/item)END

/proc/qdel(datum/to_delete)
	del(to_delete)
