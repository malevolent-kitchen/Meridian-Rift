/// Basetype for belly actions.
/datum/action/item_action/belly_menu
	name = "Belly Action Core"
	desc = "You shouldn't see this! Yell at an admin!"
	button_icon = 'modular_nova/modules/tums/icons/helpers.dmi'
	button_icon_state = "bwelly"
	// APHELION EDIT CHANGE START - Use the item action's target, ownership and trigger checks.
	can_be_shared = FALSE

/// The host can configure the helper or interact with all current guests.
/datum/action/item_action/belly_menu/access
	name = "Belly Access Helper"
	desc = "LMB: Activate the belly-config menu without needing to alt-click, or release guests. RMB: Knead into your belly and make it noisy!"

	/// Squish interact messages, displayed to the owner.
	var/static/list/squish_messages_owner = list(
		"You press into your belly!",
		"You knead into your belly!",
		"You squish into your belly!",
		"You rub over your belly!",
		"You shift your belly about in your grasp!",
		"You jostle your belly!"
	)
	/// Squish interact messages, displayed to the guests.
	var/static/list/squish_messages_guest = list(
		"You feel %USER% pressing into %THEIR% belly around you!",
		"You feel %USER% kneading into %THEIR% belly around you!",
		"You feel %USER% squishing into %THEIR% belly around you!",
		"You feel %USER% rubbing over %THEIR% belly around you!",
		"You feel %USER% shifting %THEIR% belly about around you!",
		"You feel %USER% jostling %THEIR% belly around you!"
	)

/datum/action/item_action/belly_menu/access/do_effect(trigger_flags)
	var/obj/item/belly_function/belly = target
	if(QDELETED(belly) || QDELETED(owner) || belly.lastuser != owner || belly.loc != owner)
		return FALSE
	if(!(trigger_flags & TRIGGER_SECONDARY_ACTION))
		belly.config_menu(owner)
		return TRUE

	var/message_index = rand(1, length(squish_messages_owner))
	to_chat(owner, span_notice(squish_messages_owner[message_index]))
	var/message_guest = replacetext(squish_messages_guest[message_index], "%THEIR%", owner.p_their())
	message_guest = span_notice(replacetext(message_guest, "%USER%", owner.name))
	for(var/mob/living/carbon/human/guest as anything in belly.escape_helpers)
		to_chat(guest, message_guest)
	belly.play_jostle_sounds()
	return TRUE

/// One action owns the state for a single visit.
/datum/action/item_action/belly_menu/escape
	name = "Belly Escape Helper"
	desc = "LMB: Squirm around and make your host's belly noisy. RMB: Escape immediately."
	button_icon_state = "escape_icon"
	// Leaving must remain available while restrained or incapacitated.
	check_flags = NONE
	/// This guest's contribution to total_endo_size.
	var/guest_size
	/// Each breath takes a fresh copy.
	var/datum/gas_mixture/breath_template
	/// Per-guest fallback if the host and helper have both entered nullspace.
	var/turf/entry_turf
	/// An existing stay cannot transfer to another player logging into the guest body.
	var/guest_ckey

	/// Squirm interact messages, displayed to the guest.
	var/static/list/squirm_messages_owner = list(
		"You press into %USER%'s bellywalls!",
		"You knead into %USER%'s bellywalls!",
		"You squish into %USER%'s bellywalls!",
		"You squirm around in %USER%'s belly!",
		"You shift about in %USER%'s belly!",
		"You jostle %USER%'s belly from within!"
	)
	/// Squirm interact messages, displayed to the host.
	var/static/list/squirm_messages_host = list(
		"You feel %USER% pressing into your bellywalls!",
		"You feel %USER% kneading into your bellywalls!",
		"You feel %USER% squishing into your bellywalls!",
		"You feel %USER% squirming around in your belly!",
		"You feel %USER% shifting about in your belly!",
		"You feel %USER% jostling your belly about from within!"
	)

/datum/action/item_action/belly_menu/escape/do_effect(trigger_flags)
	var/obj/item/belly_function/belly = target
	if(QDELETED(belly) || !belly.owns_guest_action(src))
		return FALSE
	if(trigger_flags & TRIGGER_SECONDARY_ACTION)
		return belly.free_target(owner)

	if(belly.lastuser)
		var/message_index = rand(1, length(squirm_messages_owner))
		to_chat(owner, span_notice(replacetext(squirm_messages_owner[message_index], "%USER%", belly.lastuser.name)))
		to_chat(belly.lastuser, span_notice(replacetext(squirm_messages_host[message_index], "%USER%", owner.name)))
	belly.play_jostle_sounds()
	return TRUE

/datum/action/item_action/belly_menu/escape/Remove(mob/remove_from)
	. = ..()
	// Removing or deleting the only escape action ends this stay. Ordinary exits clear the entry first.
	var/obj/item/belly_function/belly = target
	if(remove_from && belly && LAZYACCESS(belly.escape_helpers, remove_from) == src)
		belly.free_target(remove_from)

/datum/action/item_action/belly_menu/escape/Destroy()
	// The parent calls Remove while the entry turf is still available.
	. = ..()
	QDEL_NULL(breath_template)
	entry_turf = null

/// Both participants must be directly reachable, including after a prompt.
/obj/item/belly_function/proc/can_reach_guest(mob/living/carbon/human/target, mob/living/carbon/human/user)
	if(QDELETED(src) || !ishuman(user) || !ishuman(target) || QDELETED(user) || QDELETED(target))
		return FALSE
	if(loc != user || user == target || IS_UNCONSCIOUS_OR_CRIT(user) || user.incapacitated || target.stat == DEAD || (target in escape_helpers))
		return FALSE
	return isturf(user.loc) && isturf(target.loc) && user.Adjacent(target)

/// Only an enabled, opted-in character can begin or resume a stay.
/datum/preferences/proc/tums_prey_mode()
	if(!tums_enabled())
		return
	var/mode = read_preference(/datum/preference/choiced/erp_vore_prey_pref)
	if(mode == "Always" || mode == "Query")
		return mode

/// Shared by the interaction menu and both sides of each prompt. Null means unavailable.
/obj/item/belly_function/proc/guest_consent_mode(mob/living/carbon/human/target, mob/living/carbon/human/user)
	if(lastuser != user || (pred_mode != "Always" && pred_mode != "Query") || !can_reach_guest(target, user))
		return
	var/datum/client_interface/host_client = GET_CLIENT(user)
	var/datum/client_interface/guest_client = GET_CLIENT(target)
	if(host_client?.mob != user || guest_client?.mob != target || !host_client.prefs?.belly_quirk_enabled())
		return
	var/datum/quirk/belly/quirk = user.get_quirk(/datum/quirk/belly)
	if(quirk?.the_bwelly == src)
		return guest_client.prefs?.tums_prey_mode()

/// Ask the host first, then the prospective guest. Closing either prompt declines.
/obj/item/belly_function/proc/ask_nom(mob/participant, question)
	return tgui_alert(participant, question, "Nomnom?", list("No", "Yes"))

/// Each prompt can sleep. The same players, choices, helper and proximity must still be valid on return.
/obj/item/belly_function/proc/try_nom(mob/living/carbon/human/target, mob/living/carbon/human/user)
	var/prey_mode = guest_consent_mode(target, user)
	if(!prey_mode)
		return FALSE
	var/host_mode = pred_mode
	var/datum/client_interface/host_client = GET_CLIENT(user)
	var/datum/client_interface/guest_client = GET_CLIENT(target)
	var/host_slot = host_client.prefs.default_slot
	var/guest_slot = guest_client.prefs.default_slot
	for(var/mob/participant as anything in list(user, target))
		if((participant == user ? host_mode : prey_mode) == "Always")
			continue
		var/question = participant == user ? "Try to vore [target]?" : "Allow [user] to vore you?"
		var/answer = ask_nom(participant, question)
		if(QDELETED(src) || QDELETED(user) || QDELETED(target) || host_client != GET_CLIENT(user) || guest_client != GET_CLIENT(target))
			return FALSE
		if(host_client?.prefs?.default_slot != host_slot || guest_client?.prefs?.default_slot != guest_slot)
			return FALSE
		if(host_mode != pred_mode || prey_mode != guest_consent_mode(target, user))
			return FALSE
		if(answer != "Yes")
			if(participant == target && answer == "No")
				to_chat(user, span_danger("[target] doesn't want you to do that."))
			return FALSE

	return do_nom(target, user)

/// Called only after mutual consent, or directly in isolated mechanics tests.
/obj/item/belly_function/proc/do_nom(mob/living/carbon/human/target, mob/living/carbon/human/user)
	if(!can_reach_guest(target, user))
		return FALSE
	var/turf/entry = target.loc
	if(!target.forceMove(src) || QDELETED(target) || target.loc != src)
		return FALSE

	if(!length(escape_helpers))
		var/datum/client_interface/host_client = GET_CLIENT(user)
		host_ckey = host_client?.ckey

	var/datum/action/item_action/belly_menu/escape/helper = new(src)
	var/datum/client_interface/guest_client = GET_CLIENT(target)
	helper.guest_size = endo_size
	helper.breath_template = guest_air(target.get_organ_slot(ORGAN_SLOT_LUNGS))
	helper.guest_ckey = guest_client?.ckey
	helper.entry_turf = entry
	RegisterSignal(target, COMSIG_MOB_LOGIN, PROC_REF(on_guest_login))
	LAZYSET(escape_helpers, target, helper)
	total_endo_size += helper.guest_size
	helper.Grant(target)
	to_chat(target, span_danger("[user] gulps you down!"))
	to_chat(user, span_danger("You gulp down [target]!"))
	return TRUE

/// Prepare one breath to copy per request. Lung callbacks use kPa, while gas mixtures store moles.
/obj/item/belly_function/proc/guest_air(obj/item/organ/lungs/lungs)
	if(!lungs)
		return SSair.parse_gas_string("o2=5;n2=10;TEMP=293.15")
	var/datum/gas_mixture/breath = new
	breath.temperature = (lungs.heat_level_1_threshold + lungs.cold_level_1_threshold) / 2
	for(var/gas_type in lungs.breathe_always)
		// Adaptations can keep a callback with a zero minimum for a gas that is now poisonous.
		var/minimum = 0
		var/maximum = 0
		switch(gas_type)
			if(/datum/gas/oxygen)
				minimum = lungs.safe_oxygen_min
				maximum = lungs.safe_oxygen_max
			if(/datum/gas/nitrogen)
				minimum = lungs.safe_nitro_min
			if(/datum/gas/plasma)
				minimum = lungs.safe_plasma_min
				maximum = lungs.safe_plasma_max
			if(/datum/gas/water_vapor)
				minimum = lungs.safe_water_level
		if(minimum <= 0)
			continue
		// Allow the same 5 kPa margin as a normal human breath, respecting toxic upper limits.
		var/pressure = maximum ? min(minimum + 5, (minimum + maximum) / 2) : minimum + 5
		breath.set_gas(gas_type, pressure * BREATH_VOLUME / (R_IDEAL_GAS_EQUATION * breath.temperature))
	return breath
// APHELION EDIT CHANGE END
