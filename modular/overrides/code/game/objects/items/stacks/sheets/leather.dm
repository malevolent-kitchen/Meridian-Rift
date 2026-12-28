// Leather

GLOBAL_LIST_INIT(nova_leather_recipes, list(
	new/datum/stack_recipe("bag of dice", /obj/item/storage/dice/empty, 2, category = CAT_CONTAINERS),
))

GLOBAL_LIST_INIT(nova_leather_belt_recipes, list(
	new/datum/stack_recipe("xenoarch belt", /obj/item/storage/belt/utility/xenoarch, 4, crafting_flags = CRAFT_SKIP_MATERIALS_PARITY, category = CAT_CONTAINERS),
	new/datum/stack_recipe("medical bandolier", /obj/item/storage/belt/medbandolier, 5, category = CAT_CONTAINERS),
	new/datum/stack_recipe("gear harness", /obj/item/clothing/under/misc/nova/gear_harness, 6, category = CAT_CLOTHING),
	new/datum/stack_recipe("ammo pouch", /obj/item/storage/pouch/ammo, 4, category = CAT_CONTAINERS),
	new/datum/stack_recipe("thigh holster (cowboy belt)", /obj/item/storage/belt/holster/thigh, 3, crafting_flags = NONE, category = CAT_CONTAINERS),
	new/datum/stack_recipe("thigh satchel (black belt)", /obj/item/storage/belt/thigh_satchel, 3, crafting_flags = NONE, category = CAT_CONTAINERS),
	new/datum/stack_recipe_list("saddles", list(
		new/datum/stack_recipe("riding saddle (normal)", /obj/item/riding_saddle/leather, 5, category = CAT_CLOTHING),
		new/datum/stack_recipe("riding saddle (blue)", /obj/item/riding_saddle/leather/blue, 5, category = CAT_CLOTHING),
	)),
))

/obj/item/stack/sheet/leather/get_main_recipes()
	. = ..()
	. += GLOB.nova_leather_recipes
	add_recipes_to_sublist(., "belts", GLOB.nova_leather_belt_recipes)
