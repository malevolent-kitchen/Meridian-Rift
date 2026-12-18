/obj/item/food/egg/examine(mob/user)
	. = ..()
	. += span_notice("[EXAMINE_HINT("Right-click")] an open container to crack off the top. Pour the yolk first, then the whites.")

/// The usual secondary interaction falls through to the cup's whole-egg pour.
/obj/item/reagent_containers/item_interaction_secondary(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/food/egg))
		return ..()
	if(!is_open_container())
		return ITEM_INTERACT_BLOCKING
	if(!tool.reagents.has_reagent(/datum/reagent/consumable/eggyolk) || !tool.reagents.has_reagent(/datum/reagent/consumable/eggwhite))
		balloon_alert(user, "can't separate this egg!")
		return ITEM_INTERACT_BLOCKING

	var/obj/item/cracked_egg/shell = new(user.drop_location())
	shell.create_reagents(tool.reagents.total_volume)
	tool.reagents.trans_to(shell, tool.reagents.total_volume)
	qdel(tool)
	user.put_in_hands(shell)
	balloon_alert(user, "cracked off the top")
	return ITEM_INTERACT_SUCCESS

/// A half shell can't hatch or count as a whole egg in a recipe.
/obj/item/cracked_egg
	name = "cracked egg"
	desc = "The yolk sits on top of the whites. Click an open container to pour out just the yolk."
	icon = 'modular_aphelion/modules/christmas_planet/icons/cracked_egg.dmi'
	icon_state = "yolk"
	lefthand_file = 'modular_aphelion/modules/christmas_planet/icons/cracked_egg_left.dmi'
	righthand_file = 'modular_aphelion/modules/christmas_planet/icons/cracked_egg_right.dmi'
	w_class = WEIGHT_CLASS_TINY

/obj/item/cracked_egg/interact_with_atom(atom/target, mob/living/user, list/modifiers)
	if(!is_reagent_container(target))
		return NONE
	if(!target.is_open_container() || !reagents)
		return ITEM_INTERACT_BLOCKING

	var/yolk = reagents.get_reagent_amount(/datum/reagent/consumable/eggyolk)
	if(yolk && !do_after(user, 0.25 SECONDS, target, interaction_key = src))
		return ITEM_INTERACT_BLOCKING
	if(!target.is_open_container())
		return ITEM_INTERACT_BLOCKING
	var/amount = yolk || reagents.total_volume
	if(target.reagents.maximum_volume - target.reagents.total_volume < amount)
		target.balloon_alert(user, "not enough room!")
		return ITEM_INTERACT_BLOCKING

	if(!reagents.trans_to(target, amount, target_id = yolk ? /datum/reagent/consumable/eggyolk : null, transferred_by = user))
		return ITEM_INTERACT_BLOCKING
	if(yolk)
		name = "eggshell with egg whites"
		desc = "Click an open container to pour out the remaining egg whites."
		icon_state = "whites"
		user.update_held_items()
		target.balloon_alert(user, "poured yolk")
	else
		if(!reagents.total_volume)
			qdel(src)
		target.balloon_alert(user, "poured whites")
	return ITEM_INTERACT_SUCCESS
