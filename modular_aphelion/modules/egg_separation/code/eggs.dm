/obj/item/food/egg/examine(mob/user)
	. = ..()
	. += span_notice("[EXAMINE_HINT("Right-click")] an open container to crack the top off a fresh egg. Pour the yolk first, then the whites.")

/// The default right-click would run the cup's whole-egg pour before the egg gets a turn.
/obj/item/reagent_containers/cup/item_interaction_secondary(mob/living/user, obj/item/tool, list/modifiers)
	if(istype(tool, /obj/item/food/egg))
		return NONE
	return ..()

/proc/is_egg_container(atom/target)
	return is_reagent_container(target) || istype(target, /obj/structure/large_mortar)

/obj/item/food/egg/proc/crack_top(atom/target, mob/living/user)
	if(!user.is_holding(src) || !target.is_open_container())
		return ITEM_INTERACT_BLOCKING
	if(!reagents.has_reagent(/datum/reagent/consumable/eggyolk) || !reagents.has_reagent(/datum/reagent/consumable/eggwhite))
		balloon_alert(user, "can't separate this egg!")
		return ITEM_INTERACT_BLOCKING

	var/obj/item/cracked_egg/shell = new(drop_location())
	shell.create_reagents(reagents.total_volume)
	reagents.trans_to(shell, reagents.total_volume, no_react = TRUE)
	qdel(src)
	user.put_in_hands(shell)
	target.balloon_alert(user, "cracked off the top")
	return ITEM_INTERACT_SUCCESS

/// A half shell can't hatch or count as a whole egg in a recipe.
/obj/item/cracked_egg
	name = "cracked egg"
	desc = "The yolk's still in one piece! Find an open container to pour out just the yolk."
	icon = 'modular_aphelion/modules/egg_separation/icons/cracked_egg.dmi'
	icon_state = "yolk"
	lefthand_file = 'modular_aphelion/modules/egg_separation/icons/cracked_egg_left.dmi'
	righthand_file = 'modular_aphelion/modules/egg_separation/icons/cracked_egg_right.dmi'
	w_class = WEIGHT_CLASS_TINY

/obj/item/cracked_egg/interact_with_atom(atom/target, mob/living/user, list/modifiers)
	if(!is_egg_container(target))
		return NONE
	if(!user.is_holding(src) || !target.is_open_container() || !reagents)
		return ITEM_INTERACT_BLOCKING

	var/yolk = reagents.get_reagent_amount(/datum/reagent/consumable/eggyolk)
	if(yolk)
		if(!do_after(user, 0.25 SECONDS, target, interaction_key = src) || !target.is_open_container())
			return ITEM_INTERACT_BLOCKING

	// Anything added to the egg stays with the whites.
	var/amount = yolk || reagents.total_volume
	if(target.reagents.maximum_volume - target.reagents.total_volume < amount)
		target.balloon_alert(user, "not enough room!")
		return ITEM_INTERACT_BLOCKING
	if(!reagents.trans_to(target, amount, target_id = yolk ? /datum/reagent/consumable/eggyolk : null, transferred_by = user))
		return ITEM_INTERACT_BLOCKING

	if(yolk)
		name = "eggshell with egg whites"
		desc = "The egg whites are still in here, successfully separated from the yolk."
		icon_state = "whites"
		user.update_held_items()
		target.balloon_alert(user, "poured yolk")
	else
		if(!reagents.total_volume)
			qdel(src)
		target.balloon_alert(user, "poured whites")
	return ITEM_INTERACT_SUCCESS
