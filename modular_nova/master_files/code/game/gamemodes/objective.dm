// Bodies send death signals. The objective follows the mind, even when it changes bodies.
/datum/objective/assassinate/New()
	. = ..()
	// Special objectives such as replacing the captain have their own completion conditions.
	if(type != /datum/objective/assassinate)
		return
	RegisterSignal(SSdcs, COMSIG_GLOB_MOB_DEATH, PROC_REF(register_target_death))

/datum/objective/assassinate/proc/register_target_death(datum/source, mob/living/dead_guy, gibbed)
	SIGNAL_HANDLER
	if(!target || dead_guy.mind != target)
		return
	completed = TRUE
	UnregisterSignal(SSdcs, COMSIG_GLOB_MOB_DEATH)
