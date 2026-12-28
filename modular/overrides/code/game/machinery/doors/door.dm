/obj/machinery/door/proc/try_manual_override(mob/user)
	if(density && !welded && !operating)
		balloon_alert(user, "opening...")
		if(do_after(user, 5 SECONDS, target = src))
			try_to_crowbar(null, user)
			return TRUE
	return FALSE
