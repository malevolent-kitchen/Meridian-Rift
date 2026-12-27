// Titanium

GLOBAL_LIST_INIT(nova_titanium_recipes, list(
	new/datum/stack_recipe("spaceship plating", /obj/item/stack/sheet/spaceship, 1, 1, max_res_amount = 50, category = CAT_MISC),
))

/obj/item/stack/sheet/mineral/titanium/get_main_recipes()
	. = ..()
	. += GLOB.nova_titanium_recipes

// Snow

GLOBAL_LIST_INIT(nova_snow_recipes, list(
	new/datum/stack_recipe("snow barricade", /obj/structure/deployable_barricade/snow, 2, crafting_flags = CRAFT_CHECK_DENSITY | CRAFT_ON_SOLID_GROUND | CRAFT_CHECK_DIRECTION, category = CAT_STRUCTURE),
))

/obj/item/stack/sheet/mineral/snow/get_main_recipes()
	. = ..()
	. += GLOB.nova_snow_recipes

// Sandstone

GLOBAL_LIST_INIT(nova_sandstone_recipes, list(
	new/datum/stack_recipe("brick well", /obj/structure/water_source/brick_well, 5, crafting_flags = CRAFT_CHECK_DENSITY | CRAFT_ONE_PER_TURF | CRAFT_ON_SOLID_GROUND | CRAFT_SKIP_MATERIALS_PARITY, category = CAT_STRUCTURE),
))

/obj/item/stack/sheet/mineral/sandstone/get_main_recipes()
	. = ..()
	. += GLOB.nova_sandstone_recipes
