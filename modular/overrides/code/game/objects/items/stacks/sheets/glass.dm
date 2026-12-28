// Titanium Glass

GLOBAL_LIST_INIT(nova_titaniumglass_recipes, list(
	new/datum/stack_recipe("spaceship glass", /obj/item/stack/sheet/spaceshipglass, 1, 1, max_res_amount = 50, category = CAT_MISC),
))

/obj/item/stack/sheet/titaniumglass/get_main_recipes()
	. = ..()
	. += GLOB.nova_titaniumglass_recipes
