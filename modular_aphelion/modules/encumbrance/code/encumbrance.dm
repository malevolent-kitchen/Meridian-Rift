/// Enables strength-based encumbrance for humans. Off by default until playtested.
/datum/config_entry/flag/encumbrance

/datum/movespeed_modifier/encumbrance
	variable = TRUE
	blacklisted_movetypes = FLOATING

/atom/movable/screen/alert/encumbered
	name = "Encumbered"
	desc = "You are carrying more than you can comfortably manage."
	icon_state = "weaken"

/mob/living/carbon/human/Initialize(mapload)
	. = ..()
	AddComponent(/datum/component/encumbrance)

/**
 * Slows a mob that carries more than its strength allows.
 *
 * Carried weight counts nested storage in full, so containers cannot hide weight; worn clothing counts only for what
 * it stores. Over capacity, the slowdown ramps through four tiers. Nothing is ever refused. Dragging a mob suspends the
 * slowdown, since pulling already has its own.
 */
/datum/component/encumbrance
	/// Carry weight at the last recalculation.
	var/load = 0
	/// Carry capacity at the last recalculation.
	var/capacity = 0
	/// Tier at the last recalculation, 0 through 4; 0 is unencumbered.
	var/tier = 0

/datum/component/encumbrance/Initialize()
	if(!isliving(parent))
		return COMPONENT_INCOMPATIBLE

/datum/component/encumbrance/RegisterWithParent()
	RegisterSignals(parent, list(
		COMSIG_MOB_EQUIPPED_ITEM,
		COMSIG_MOB_UNEQUIPPED_ITEM,
		COMSIG_ATOM_CONTENTS_WEIGHT_CLASS_CHANGED,
		COMSIG_LIVING_CARRIED_LOAD_CHANGED,
		COMSIG_LIVING_START_PULL,
		COMSIG_ATOM_NO_LONGER_PULLING,
		SIGNAL_ADDTRAIT(TRAIT_STURDY_FRAME),
		SIGNAL_REMOVETRAIT(TRAIT_STURDY_FRAME),
	), PROC_REF(queue_update))
	RegisterSignal(parent, COMSIG_MOB_GET_STATUS_TAB_ITEMS, PROC_REF(add_status_line))
	queue_update()

/datum/component/encumbrance/UnregisterFromParent()
	UnregisterSignal(parent, list(
		COMSIG_MOB_EQUIPPED_ITEM,
		COMSIG_MOB_UNEQUIPPED_ITEM,
		COMSIG_ATOM_CONTENTS_WEIGHT_CLASS_CHANGED,
		COMSIG_LIVING_CARRIED_LOAD_CHANGED,
		COMSIG_LIVING_START_PULL,
		COMSIG_ATOM_NO_LONGER_PULLING,
		SIGNAL_ADDTRAIT(TRAIT_STURDY_FRAME),
		SIGNAL_REMOVETRAIT(TRAIT_STURDY_FRAME),
		COMSIG_MOB_GET_STATUS_TAB_ITEMS,
	))
	var/mob/living/carrier = parent
	carrier.remove_movespeed_modifier(/datum/movespeed_modifier/encumbrance)
	carrier.clear_alert(ALERT_ENCUMBERED)

/// Recalculates once per tick, however many items moved; a kit spawning twenty items costs one pass. While the config
/// flag is off and nothing applies, there is nothing to recalculate or clear, so nothing is queued.
/datum/component/encumbrance/proc/queue_update()
	SIGNAL_HANDLER
	if(!tier && !CONFIG_GET(flag/encumbrance))
		return
	addtimer(CALLBACK(src, PROC_REF(update)), 0, TIMER_UNIQUE)

/**
 * Recalculates load and capacity, then applies the matching tier's slowdown and alert.
 */
/datum/component/encumbrance/proc/update()
	var/mob/living/carrier = parent
	if(!CONFIG_GET(flag/encumbrance))
		load = 0
		capacity = 0
		apply_tier(0)
		return
	load = carrier.get_carried_weight()
	capacity = carrier.get_carry_capacity()
	var/ratio = capacity > 0 ? load / capacity : (load > 0 ? INFINITY : 0)
	if(ratio > ENCUMBRANCE_TIER_4_RATIO)
		apply_tier(4)
	else if(ratio > ENCUMBRANCE_TIER_3_RATIO)
		apply_tier(3)
	else if(ratio > ENCUMBRANCE_TIER_2_RATIO)
		apply_tier(2)
	else if(ratio > ENCUMBRANCE_TIER_1_RATIO)
		apply_tier(1)
	else
		apply_tier(0)

/**
 * Applies a tier's slowdown and alert, or clears both at tier 0.
 *
 * Arguments:
 * - new_tier: 0 through 4.
 */
/datum/component/encumbrance/proc/apply_tier(new_tier)
	var/mob/living/carrier = parent
	tier = new_tier
	if(!tier)
		carrier.remove_movespeed_modifier(/datum/movespeed_modifier/encumbrance)
		carrier.clear_alert(ALERT_ENCUMBERED)
		return
	var/static/list/slowdowns = list(ENCUMBRANCE_TIER_1_SLOWDOWN, ENCUMBRANCE_TIER_2_SLOWDOWN, ENCUMBRANCE_TIER_3_SLOWDOWN, ENCUMBRANCE_TIER_4_SLOWDOWN)
	var/slowdown = slowdowns[tier]
	if(HAS_TRAIT(carrier, TRAIT_STURDY_FRAME))
		slowdown *= ENCUMBRANCE_STURDY_FRAME_MULTIPLIER
	if(ismob(carrier.pulling))
		carrier.remove_movespeed_modifier(/datum/movespeed_modifier/encumbrance)
	else
		carrier.add_or_update_variable_movespeed_modifier(/datum/movespeed_modifier/encumbrance, multiplicative_slowdown = slowdown)
	var/atom/movable/screen/alert/encumbered/alert = carrier.throw_alert(ALERT_ENCUMBERED, /atom/movable/screen/alert/encumbered)
	if(alert)
		alert.desc = "You are carrying [round(load, 0.1)] of [capacity]. Encumbrance tier [tier] of 4 slows you until you put something down."

/datum/component/encumbrance/proc/add_status_line(mob/living/source, list/items)
	SIGNAL_HANDLER
	if(CONFIG_GET(flag/encumbrance))
		items += "Load: [round(load, 0.1)] / [capacity]"

/datum/storage/handle_enter(datum/source, obj/item/arrived)
	. = ..()
	notify_carrier_load()

/datum/storage/handle_exit(datum/source, obj/item/gone)
	. = ..()
	notify_carrier_load()

/datum/storage/contents_changed_w_class(datum/source, obj/item/changed, old_w_class, new_w_class)
	. = ..()
	notify_carrier_load()

/// Tells whichever mob carries this storage, however deeply nested, that its load changed.
/datum/storage/proc/notify_carrier_load()
	var/mob/living/carrier = get(parent, /mob/living)
	if(carrier)
		SEND_SIGNAL(carrier, COMSIG_LIVING_CARRIED_LOAD_CHANGED)
