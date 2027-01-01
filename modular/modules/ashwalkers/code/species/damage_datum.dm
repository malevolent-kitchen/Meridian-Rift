/datum/status_effect/ashwalker_damage //tracks the damage dealt to this mob by ashwalkers
	id = "ashwalker_damage"
	duration = -1
	tick_interval = -1
	status_type = STATUS_EFFECT_UNIQUE
	alert_type = null
	/// How much damage has been dealt to the mob
	var/total_damage = 0

/datum/status_effect/ashwalker_damage/on_apply()
	RegisterSignal(owner, COMSIG_MOB_APPLY_DAMAGE, PROC_REF(calculate_total))
	return TRUE

/datum/status_effect/ashwalker_damage/on_remove()
	UnregisterSignal(owner, COMSIG_MOB_APPLY_DAMAGE)

/// Count the killing blow before the health update triggers the trophy roll.
/datum/status_effect/ashwalker_damage/proc/calculate_total(datum/source, damage, damagetype, def_zone, blocked, wound_bonus, exposed_wound_bonus, sharpness, attack_direction, attacking_item)
	SIGNAL_HANDLER

	if(damagetype != STAMINA && isitem(attacking_item) && isashwalker(GET_ASSAILANT(attacking_item)))
		total_damage += damage
