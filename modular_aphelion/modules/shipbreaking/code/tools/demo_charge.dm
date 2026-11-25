/**
 * Returns every planted demolition charge.
 */
/proc/get_planted_demo_charges()
	RETURN_TYPE(/list)
	var/static/list/planted_charges = list()
	return planted_charges

/obj/item/demo_charge_detonator
	name = "demolition vac-charge clacker"
	desc = "A big scary remote controller that makes a satisfying click when the lever on the side is pressed. \
		As a safety measure, the remote needs to be used multiple times in order to detonate any charges."
	icon = 'modular_aphelion/modules/shipbreaking/icons/tools.dmi'
	icon_state = "detonator"
	inhand_icon_state = "signaler"
	lefthand_file = 'icons/mob/inhands/items/devices_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/items/devices_righthand.dmi'
	w_class = WEIGHT_CLASS_SMALL
	custom_materials = list(/datum/material/iron = SHEET_MATERIAL_AMOUNT * 4.75, /datum/material/glass = SHEET_MATERIAL_AMOUNT * 1.8, /datum/material/nanocarbon = HALF_SHEET_MATERIAL_AMOUNT)

/obj/item/demo_charge_detonator/examine(mob/user)
	. = ..()
	. += span_danger("This uses a broadband frequency which can detonate any demolition charge!")

/obj/item/demo_charge_detonator/attack_self(mob/user)
	user.balloon_alert_to_viewers("clack")
	playsound(src, 'sound/items/pen_click.ogg', 40, TRUE)
	var/list/planted_charges = get_planted_demo_charges()
	if(!length(planted_charges))
		return
	for(var/obj/item/grenade/c4/demo_charge/charge as anything in planted_charges)
		charge.clack()
	user.log_message("Used a demo charge detonator while active charges existed.", LOG_ATTACK)

/obj/item/grenade/c4/demo_charge
	name = "low-pyrotechnic shaped demolition vac-charge"
	desc = "A special demolition charge for the rapid deconstruction of salvaged ships. Uses a special process to make use of minimal explosive mass \
		vaporizing a precision formed strip of material, which then reflects off of the sturdy casing of the explosive to direct the full force into \
		whatever surface the charge is attached to. Involves minimal risk to any operators standing near the charge.\
		It uses a broad band frequency to read detonation signals. "
	icon = 'modular_aphelion/modules/shipbreaking/icons/tools.dmi'
	icon_state = "charge0"
	base_icon_state = "charge"
	inhand_icon_state = "ninja-explosive"
	worn_icon_state = "electronic"

	lefthand_file = 'icons/mob/inhands/weapons/bombs_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/weapons/bombs_righthand.dmi'
	directional = TRUE
	directional_arc = 90
	boom_sizes = list(0, 3, 5)
	full_damage_on_mobs = FALSE
	custom_materials = list(/datum/material/titanium = HALF_SHEET_MATERIAL_AMOUNT, /datum/material/aluminum = SMALL_MATERIAL_AMOUNT * 2.5, /datum/material/plasma = SMALL_MATERIAL_AMOUNT)
	/// How many times the detonator has pulsed on this demo charge
	var/clacks = 0
	/// How many times the detonator needs to be pulsed to detonate the charge
	var/clacks_needed = 3
	/// If the charge has more explosive than normal
	var/more_explosive = FALSE

/obj/item/grenade/c4/demo_charge/Initialize(mapload)
	. = ..()
	randomize_explosives()
	plastic_overlay = mutable_appearance(icon, "[base_icon_state]2", HIGH_OBJ_LAYER)
	if(prob(20))
		clacks_needed += rand(1, 3)

/obj/item/grenade/c4/demo_charge/examine(mob/user)
	. = ..()
	. += span_danger("This uses a broadband frequency and can be detonated by any demolition charge clacker!")
	if(more_explosive)
		. += span_notice("It feels heavier than it should. This one probably has more explosives in it than usual.")
	if(!directional)
		. += span_notice("The casing feels pretty thin. It seems like a good idea to be nowhere in line of sight of this when it goes off.")
	if(obj_flags & EMAGGED)
		. += span_notice("It keeps trying to stick to everything around it, looks like the safety is fried.")

/obj/item/grenade/c4/demo_charge/emag_act(mob/user, obj/item/card/emag/emag_card)
	if(obj_flags & EMAGGED)
		return FALSE
	playsound(src, /datum/sound_effect/sparks, 100, vary = TRUE, extrarange = SHORT_RANGE_SOUND_EXTRARANGE)
	do_sparks(3, cardinal_only = FALSE, source = src)
	obj_flags |= EMAGGED
	return TRUE

/obj/item/grenade/c4/demo_charge/emp_act(severity)
	. = ..()
	if(prob(5))
		detonate()

/**
 * Rolls the charge's blast size, with a small chance of a bigger blast or of no shaping at all.
 */
/obj/item/grenade/c4/demo_charge/proc/randomize_explosives()
	if(prob(5))
		directional = FALSE
	var/random_explosive_mass = rand(1,10)
	switch(random_explosive_mass)
		if(1)
			boom_sizes = list(1, 4, 6)
			directional_arc = 60
		if(2)
			boom_sizes = list(1, 3, 5)
			directional_arc = 200
		if(3)
			boom_sizes = list(0, 5, 7)
			directional_arc = 160
		else
			return
	more_explosive = TRUE

/**
 * Counts one press of a detonator, and sets the charge off once it has had enough.
 */
/obj/item/grenade/c4/demo_charge/proc/clack()
	clacks++
	if(prob(25))
		do_sparks(3, FALSE, target)
	if(clacks >= clacks_needed)
		detonate()

/**
 * Checks whether the charge may plant on, or go off at, an atom.
 *
 * Emagged charges work anywhere. Otherwise salvaged ships are fair game, and so is anywhere
 * away from the station, CentCom and transit levels that is not aboard another shuttle.
 *
 * Arguments:
 * - checked: the atom the charge is stuck to, or would be planted on
 *
 * Returns:
 * - TRUE if the charge may go off there
 */
/obj/item/grenade/c4/demo_charge/proc/can_go_off_at(atom/checked)
	var/turf/checked_turf = get_turf(checked)
	if(!checked_turf)
		return FALSE
	var/area/checked_area = checked_turf.loc
	if((obj_flags & EMAGGED) || istype(checked_area, /area/shuttle/salvaged_shuttle))
		return TRUE
	return !istype(checked_area, /area/shuttle) && !is_station_level(checked_turf.z) && !is_centcom_level(checked_turf.z) && !is_reserved_level(checked_turf.z)

/**
 * Goes off only where the charge is allowed to, and fizzles anywhere else.
 *
 * Arguments:
 * - lanced_by: the mob that set the charge off, if any
 *
 * Returns:
 * - FALSE if the charge fizzled, otherwise the c4 detonation result
 */
/obj/item/grenade/c4/demo_charge/detonate(mob/living/lanced_by)
	var/atom/blast_site = target || src
	if(!can_go_off_at(blast_site))
		blast_site.balloon_alert_to_viewers("fizzles uselessly...")
		return FALSE
	if(target)
		UnregisterSignal(target, COMSIG_QDELETING)
	return ..()

/**
 * Deletes the charge along with whatever it is stuck to.
 *
 * Arguments:
 * - source: the deleted target
 */
/obj/item/grenade/c4/demo_charge/proc/on_target_qdeleting(datum/source)
	SIGNAL_HANDLER
	qdel(src)

/obj/item/grenade/c4/demo_charge/Destroy()
	var/list/planted_charges = get_planted_demo_charges()
	planted_charges -= src
	return ..()

/obj/item/grenade/c4/demo_charge/attack_self(mob/user)
	return

/obj/item/grenade/c4/demo_charge/plant_c4(atom/bomb_target, mob/living/user)
	if(!(obj_flags & EMAGGED) && (isliving(bomb_target) || isitem(bomb_target)))
		to_chat(user, span_warning("The demolition charge only latches onto hulls and structures!"))
		return FALSE
	if(!can_go_off_at(bomb_target))
		to_chat(user, span_warning("The charge only latches on aboard salvaged ships, or away from the station, CentCom and other shuttles!"))
		return FALSE
	if(bomb_target != user && HAS_TRAIT(user, TRAIT_PACIFISM) && isliving(bomb_target))
		to_chat(user, span_warning("You don't want to harm other living beings!"))
		return FALSE
	balloon_alert(user, "planting...")
	if(!do_after(user, 3 SECONDS, target = bomb_target))
		return FALSE
	if(!user.temporarilyRemoveItemFromInventory(src))
		return FALSE
	target = bomb_target
	RegisterSignal(target, COMSIG_QDELETING, PROC_REF(on_target_qdeleting))
	active = TRUE

	if(obj_flags & EMAGGED)
		message_admins("[ADMIN_LOOKUPFLW(user)] planted a hacked demolition charge on [target.name] at [ADMIN_VERBOSEJMP(target)]")
		var/icon/target_icon = icon(bomb_target.icon, bomb_target.icon_state)
		target_icon.Blend(icon(icon, icon_state), ICON_OVERLAY)
		var/mutable_appearance/bomb_target_image = mutable_appearance(target_icon)
		notify_ghosts(
			"[user.real_name] has planted a hacked demolition charge on [target]!",
			source = bomb_target,
			header = "Explosive Planted",
			alert_overlay = bomb_target_image,
			notify_flags = NOTIFY_CATEGORY_NOFLASH,
		)
	else if(!istype(get_area(target), /area/shuttle/salvaged_shuttle))
		message_admins("[ADMIN_LOOKUPFLW(user)] planted a demolition charge off a salvage ship, on [target.name] at [ADMIN_VERBOSEJMP(target)]")
	user.log_message("planted [name] on [target.name].", LOG_ATTACK)

	moveToNullspace()
	if(isitem(bomb_target))
		var/obj/item/thrown_weapon = bomb_target
		thrown_weapon.throw_speed = max(1, (thrown_weapon.throw_speed - 3))
		thrown_weapon.throw_range = max(1, (thrown_weapon.throw_range - 3))
		thrown_weapon.get_embed()?.embed_chance = 0
	else if(isliving(bomb_target))
		plastic_overlay.layer = FLOAT_LAYER
	else if(isopenturf(bomb_target))
		plastic_overlay.layer = ABOVE_OPEN_TURF_LAYER
	target.add_overlay(plastic_overlay)
	to_chat(user, span_notice("You plant the charge, red light on the shell blinking ominously."))
	var/list/planted_charges = get_planted_demo_charges()
	planted_charges += src
	return TRUE
