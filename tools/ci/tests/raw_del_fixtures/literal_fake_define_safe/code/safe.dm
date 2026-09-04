/datum/raw_del_policy_fixture/proc/safe()
	var/ordinary = "#define NAME \"Del\""
	var/document = {"
#define CALL call
"}
	var/raw_document = @{"
#define NAME "HardDelete"
"}
	return CALL(src, NAME)() || ordinary || document || raw_document
