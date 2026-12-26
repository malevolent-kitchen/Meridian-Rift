// Bodies send death signals. The objective follows the mind, even when it changes bodies.
/datum/objective/assassinate/New()
	. = ..()
	// Special objectives such as replacing the captain have their own completion conditions.
	if(type != /datum/objective/assassinate)
		return
	RegisterSignal(SSdcs, COMSIG_GLOB_MOB_DEATH, PROC_REF(register_target_death))

/datum/objective/assassinate/proc/register_target_death(datum/source, mob/living/dead_guy, gibbed)
	SIGNAL_HANDLER
	if(completed || !target)
		return
	if(dead_guy.mind != target)
		// A dying shapeshift can kill the caster before transferring their mind back.
		var/datum/status_effect/shapechange_mob/shift = locate() in target.current?.status_effects
		if(shift?.caster_mob != dead_guy)
			return
	completed = TRUE

/datum/objective/assassinate/admin_edit(mob/admin)
	var/datum/mind/previous_target = target
	. = ..()
	if(type == /datum/objective/assassinate && target != previous_target)
		completed = FALSE
