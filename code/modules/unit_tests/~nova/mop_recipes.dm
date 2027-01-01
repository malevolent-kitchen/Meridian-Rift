/// The full crafting test can only exercise recipes that reached the registry.
/datum/unit_test/mop_recipes/Run()
	var/list/results = list()
	for(var/datum/crafting_recipe/recipe as anything in GLOB.crafting_recipes_default)
		if(recipe.result == /obj/item/mop || recipe.result == /obj/item/mop/tribal)
			TEST_ASSERT_NULL(results[recipe.result], "Duplicate recipe for [recipe.result].")
			TEST_ASSERT_EQUAL(recipe.category, CAT_TOOLS, "[recipe.name] should be in Tools.")
			results[recipe.result] = recipe.name
	TEST_ASSERT_EQUAL(results[/obj/item/mop], "Mop", "The regular mop recipe is missing.")
	TEST_ASSERT_EQUAL(results[/obj/item/mop/tribal], "Tribal Mop", "The tribal mop recipe is missing.")
