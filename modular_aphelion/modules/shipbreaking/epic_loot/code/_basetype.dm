/obj/structure/maintenance_loot_structure
	abstract_type = /obj/structure/maintenance_loot_structure
	name = "abandoned crate"
	icon = 'modular_aphelion/modules/shipbreaking/epic_loot/icons/loot_structures.dmi'
	density = TRUE
	anchored = TRUE
	layer = BELOW_OBJ_LAYER
	obj_flags = CAN_BE_HIT
	pass_flags_self = LETPASSTHROW|LETPASSCLICKS
	max_integrity = 150
	/// What storage datum we use
	var/storage_datum_to_use = /datum/storage/maintenance_loot_structure
	/// Weighted list of the loot that can spawn in this
	var/list/loot_weighted_list = list(
		/obj/effect/spawner/random/maintenance = 1,
	)
	/// Dice rolled for how many loot picks a fill spawns
	var/loot_spawn_dice_string = "2d4+1"
	/// How long this takes to remove
	var/removal_time = 3 SECONDS
	/// The world.time after which an empty structure may fill again
	var/next_refill_time = 0
	/// Icon states to pick one from on Initialize, if any
	var/list/random_icon_states

/obj/structure/maintenance_loot_structure/Initialize(mapload)
	. = ..()
	if(length(random_icon_states))
		icon_state = pick(random_icon_states)
	create_storage(storage_type = storage_datum_to_use)
	register_context()

/obj/structure/maintenance_loot_structure/add_context(atom/source, list/context, obj/item/held_item, mob/user)
	. = ..()
	if(isnull(held_item))
		return NONE
	if(held_item.tool_behaviour == TOOL_WELDER)
		context[SCREENTIP_CONTEXT_LMB] = "Remove"
		return CONTEXTUAL_SCREENTIP_SET
	if(held_item.tool_behaviour == TOOL_WRENCH)
		context[SCREENTIP_CONTEXT_LMB] = "Remove"
		return CONTEXTUAL_SCREENTIP_SET

/obj/structure/maintenance_loot_structure/examine(mob/user)
	. = ..()
	. += span_engradio("It might have other things you're looking for <b>if you look again later</b>?")
	. += span_notice("It can be removed with either a [EXAMINE_HINT("welder or wrench")].")
	return .

/**
 * Removes the structure after a short wrench use, dropping what it holds.
 *
 * Arguments:
 * - user: the mob using the wrench.
 * - tool: the wrench.
 *
 * Returns:
 * - ITEM_INTERACT_SUCCESS once removed, ITEM_INTERACT_BLOCKING if the use was interrupted.
 */
/obj/structure/maintenance_loot_structure/wrench_act(mob/living/user, obj/item/tool)
	balloon_alert(user, "removing...")
	if(!tool.use_tool(src, user, removal_time))
		return ITEM_INTERACT_BLOCKING
	deconstruct()
	return ITEM_INTERACT_SUCCESS

/obj/structure/maintenance_loot_structure/welder_act(mob/living/user, obj/item/tool)
	balloon_alert(user, "removing...")
	if(!tool.use_tool(src, user, removal_time, amount = 1, volume = 50))
		return ITEM_INTERACT_BLOCKING
	deconstruct()
	return ITEM_INTERACT_SUCCESS

/**
 * Opens the storage on a plain click, which tg storage only does for a parent in the user's inventory.
 *
 * Arguments:
 * - user: the mob clicking the structure.
 */
/obj/structure/maintenance_loot_structure/attack_hand(mob/living/user)
	if(!user.can_perform_action(src, NEED_HANDS))
		return ..()
	atom_storage.open_storage(user)
	return TRUE

/**
 * Fills the structure with fresh loot when it is empty and its refill time has passed.
 *
 * Runs when a living mob opens it, so loot only exists once someone looks inside
 * and nothing a player stored is ever replaced.
 *
 * Returns:
 * - boolean: TRUE when it spawned loot.
 */
/obj/structure/maintenance_loot_structure/proc/try_refill()
	if(length(contents) || world.time < next_refill_time)
		return FALSE
	next_refill_time = world.time + rand(15 MINUTES, 30 MINUTES)
	var/random_loot_amount = roll(loot_spawn_dice_string)
	for(var/loot_spawn in 1 to random_loot_amount)
		var/obj/new_loot = pick_weight(loot_weighted_list)
		new new_loot(src)
	return TRUE

/datum/storage/maintenance_loot_structure
	max_slots = 9
	max_specific_storage = WEIGHT_CLASS_GIGANTIC
	max_total_storage = WEIGHT_CLASS_BULKY * 6
	numerical_stacking = FALSE
	rustle_sound = FALSE
	open_sound = 'modular_aphelion/modules/shipbreaking/epic_loot/sound/plastic.mp3'
	screen_max_columns = 3
	insert_on_attack = FALSE

/**
 * Rolls loot into the structure once a living mob has opened it, then shows the new loot.
 *
 * The parent refuses observers and anyone out of reach, so a refused open never fills it.
 * Loot made with new() inside storage doesn't refresh open views, so this refreshes them.
 *
 * Arguments:
 * - to_show: the mob opening the storage.
 */
/datum/storage/maintenance_loot_structure/open_storage(mob/living/to_show)
	. = ..()
	if(!.)
		return
	var/obj/structure/maintenance_loot_structure/loot_structure = parent
	if(loot_structure.try_refill())
		refresh_views()

/// Base type for the sellable loot items
/obj/item/epic_loot
	abstract_type = /obj/item/epic_loot
	name = "epic loot!!!!!"
	desc = "Unknown purpose, unknown maker, unknown value. The only thing I know for real: There will be loot."
	icon = 'modular_aphelion/modules/shipbreaking/epic_loot/icons/epic_loot.dmi'
	lefthand_file = 'icons/mob/inhands/items_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/items_righthand.dmi'
	inhand_icon_state = "binoculars"
	w_class = WEIGHT_CLASS_SMALL

/obj/item/epic_loot/examine(mob/user)
	. = ..()
	. += span_engradio("You should probably <b>sell</b> or <b>recycle</b> this.")
	return .
