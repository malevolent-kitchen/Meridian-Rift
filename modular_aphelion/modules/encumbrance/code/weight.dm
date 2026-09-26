/// Carry weight by weight class, Tiny through Gigantic.
GLOBAL_LIST_INIT(carry_weight_by_class, list(0.5, 1, 2, 4, 6, 10))

/obj/item
	/// Carry weight for encumbrance. Null uses the weight class table; see get_carry_weight().
	var/carry_weight

/**
 * Returns this item's carry weight, plus everything stored inside it at full weight.
 */
/obj/item/proc/get_carry_weight()
	return (isnull(carry_weight) ? GLOB.carry_weight_by_class[clamp(w_class, WEIGHT_CLASS_TINY, WEIGHT_CLASS_GIGANTIC)] : carry_weight) + get_stored_carry_weight()

/**
 * Returns the carry weight of everything stored inside this item, recursively.
 */
/obj/item/proc/get_stored_carry_weight()
	. = 0
	if(!atom_storage)
		return
	for(var/obj/item/stored in atom_storage.real_location)
		. += stored.get_carry_weight()

/**
 * Returns the total carry weight this mob holds: hands, pockets, suit storage, belt and back with their contents.
 * Worn clothing and accessories count only for what they store.
 */
/mob/living/proc/get_carried_weight()
	. = 0
	// Typed iteration skips the nulls that empty hands leave in the list.
	for(var/obj/item/item in get_equipped_items(INCLUDE_POCKETS | INCLUDE_ACCESSORIES | INCLUDE_HELD))
		if(istype(item, /obj/item/clothing/accessory) || (get_slot_by_item(item) & ENCUMBRANCE_CLOTHING_SLOTS))
			. += item.get_stored_carry_weight()
		else
			. += item.get_carry_weight()

// Sub-cell items: a pocketful should weigh next to nothing.
/obj/item/reagent_containers/applicator
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/cigarette
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/rollingpaper
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/match
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/paper
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/photo
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/tcgcard
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/sticker
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/toy/crayon
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/toy/crayon/spraycan
	carry_weight = null

/obj/item/dice
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/stack/spacecash
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/coin
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/holochip
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/toy/balloon
	carry_weight = CARRY_WEIGHT_NEGLIGIBLE

/obj/item/ammo_casing
	carry_weight = CARRY_WEIGHT_TRACE

/obj/item/light
	carry_weight = CARRY_WEIGHT_TRACE

/obj/item/seeds
	carry_weight = CARRY_WEIGHT_TRACE

// Stacks grow a weight class as they fill; a full ore or sheet stack should not weigh like a toolbox.
/obj/item/stack/ore
	carry_weight = 1

/obj/item/stack/sheet
	carry_weight = 1
