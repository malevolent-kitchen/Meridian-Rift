/datum/action/cooldown/mob_cooldown
	name = "Standard Mob Cooldown Ability"
	button_icon = 'icons/mob/actions/actions_items.dmi'
	button_icon_state = "sniper_zoom"
	desc = "Click this ability to attack."
	check_flags = AB_CHECK_CONSCIOUS | AB_CHECK_INCAPACITATED
	cooldown_time = 5 SECONDS
	text_cooldown = TRUE
	click_to_activate = TRUE
	shared_cooldown = MOB_SHARED_COOLDOWN_1
// @mod ADDITION START

/// Remember only the actions disabled by this move. The owner's action list can change during the wait.
/datum/action/cooldown/mob_cooldown/proc/disable_for_movement()
	var/list/disabled_actions = list()
	for(var/datum/action/cooldown/ability in owner.actions)
		if(ability.action_disabled)
			continue
		disabled_actions += ability
		ability.disable()
	return disabled_actions

/// Both sleeps and movement signals can remove or transfer the action.
/datum/action/cooldown/mob_cooldown/proc/has_movement_owner(mob/mover)
	return !QDELETED(src) && !QDELETED(mover) && owner == mover

/// Release surviving actions even if this one lost its owner.
/datum/action/cooldown/mob_cooldown/proc/finish_movement(mob/mover, list/disabled_actions)
	. = has_movement_owner(mover)
	if(.)
		StartCooldown()
	for(var/datum/action/cooldown/ability as anything in disabled_actions)
		if(!QDELETED(ability))
			ability.enable()
// @mod ADDITION END
