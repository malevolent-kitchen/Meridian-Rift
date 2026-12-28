#define MAX_IMBUE_STORAGE 250
#define REAGENT_CLOTHING_INJECT_AMOUNT 0.5
#define REAGENT_WEAPON_INJECT_AMOUNT 1
#define REAGENT_WEAPON_DAMAGE_MULTIPLIER 2

/// A forged item stores the reagent types it applies independently of its refillable contents.
/datum/component/imbuable
	/// Reagent types to apply on a hit or to the wearer.
	var/list/imbued_reagents

/datum/component/imbuable/Initialize()
	if(!isitem(parent))
		return COMPONENT_INCOMPATIBLE
	var/obj/item/item = parent
	item.create_reagents(MAX_IMBUE_STORAGE, INJECTABLE | REFILLABLE)

/datum/component/imbuable/RegisterWithParent()
	RegisterSignal(parent, COMSIG_ITEM_REAGENT_FORGE, PROC_REF(offer_imbue))
	RegisterSignal(parent, COMSIG_ATOM_EXAMINE, PROC_REF(on_examine))

/datum/component/imbuable/UnregisterFromParent()
	UnregisterSignal(parent, list(COMSIG_ITEM_REAGENT_FORGE, COMSIG_ATOM_EXAMINE))

/datum/component/imbuable/proc/offer_imbue(obj/item/source, list/actions)
	SIGNAL_HANDLER
	// A weapon takes precedence if an item can also be worn.
	if(length(actions) && !istype(src, /datum/component/imbuable/weapon))
		return
	actions.Insert(1, CALLBACK(src, PROC_REF(try_imbue), source))

/// The forge checks eligibility before and after the delay, then supplies only the accepted types.
/datum/component/imbuable/proc/try_imbue(obj/item/source, list/accepted_types)
	if(parent != source || length(imbued_reagents))
		return FALSE
	if(accepted_types)
		imbued_reagents = accepted_types
	return TRUE

/datum/component/imbuable/proc/on_examine(obj/item/source, mob/user, list/examine_list)
	SIGNAL_HANDLER
	examine_list += span_notice("[source] is able to be imbued with a chemical at a reagent forge!")

/datum/component/imbuable/clothing
	/// The slot the item must occupy to apply its reagents.
	var/checking_slot
	/// The human currently wearing or holding the item.
	var/mob/living/carbon/human/cloth_wearer
	/// Temporary container for each dose transferred to the wearer.
	var/obj/item/reagent_containers/applying_container
	/// Time between doses.
	COOLDOWN_DECLARE(imbue_cooldown)

/datum/component/imbuable/clothing/Initialize(set_slot)
	. = ..()
	if(. == COMPONENT_INCOMPATIBLE)
		return
	checking_slot = set_slot
	applying_container = new /obj/item/reagent_containers(src)

/datum/component/imbuable/clothing/RegisterWithParent()
	..()
	RegisterSignal(parent, COMSIG_ITEM_EQUIPPED, PROC_REF(set_wearer))
	RegisterSignal(parent, COMSIG_ITEM_PRE_UNEQUIP, PROC_REF(remove_wearer))
	START_PROCESSING(SSdcs, src)

/datum/component/imbuable/clothing/UnregisterFromParent()
	STOP_PROCESSING(SSdcs, src)
	UnregisterSignal(parent, list(COMSIG_ITEM_EQUIPPED, COMSIG_ITEM_PRE_UNEQUIP))
	cloth_wearer = null
	return ..()

/datum/component/imbuable/clothing/Destroy(force)
	QDEL_NULL(applying_container)
	return ..()

/datum/component/imbuable/clothing/proc/set_wearer(obj/item/source)
	SIGNAL_HANDLER
	if(ishuman(source.loc))
		cloth_wearer = source.loc

/datum/component/imbuable/clothing/proc/remove_wearer()
	SIGNAL_HANDLER
	cloth_wearer = null

/datum/component/imbuable/clothing/process(seconds_per_tick)
	if(!parent || !cloth_wearer || !length(imbued_reagents))
		return

	if(parent != cloth_wearer.get_item_by_slot(checking_slot))
		return

	if(!COOLDOWN_FINISHED(src, imbue_cooldown))
		return

	COOLDOWN_START(src, imbue_cooldown, 3 SECONDS)

	for(var/create_reagent in imbued_reagents)
		applying_container.reagents.add_reagent(create_reagent, REAGENT_CLOTHING_INJECT_AMOUNT)
		applying_container.reagents.trans_to(target = cloth_wearer, amount = REAGENT_CLOTHING_INJECT_AMOUNT, methods = INJECT)

/datum/component/imbuable/weapon/RegisterWithParent()
	..()
	RegisterSignal(parent, COMSIG_ITEM_ATTACK, PROC_REF(inject_attacked))

/datum/component/imbuable/weapon/UnregisterFromParent()
	UnregisterSignal(parent, COMSIG_ITEM_ATTACK)
	return ..()

/datum/component/imbuable/weapon/proc/inject_attacked(obj/item/source, mob/living/target, mob/living/user, params)
	SIGNAL_HANDLER
	if(parent != source || !length(imbued_reagents))
		return

	for(var/create_reagent in imbued_reagents)
		target.reagents.add_reagent(create_reagent, REAGENT_WEAPON_INJECT_AMOUNT)

	// A two-reagent weapon wears out twice as fast as a single-reagent weapon.
	source.take_damage(length(imbued_reagents) * REAGENT_WEAPON_DAMAGE_MULTIPLIER)

#undef MAX_IMBUE_STORAGE
#undef REAGENT_CLOTHING_INJECT_AMOUNT
#undef REAGENT_WEAPON_INJECT_AMOUNT
#undef REAGENT_WEAPON_DAMAGE_MULTIPLIER
