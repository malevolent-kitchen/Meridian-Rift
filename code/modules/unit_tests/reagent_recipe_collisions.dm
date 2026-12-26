/datum/unit_test/reagent_recipe_collisions

/datum/unit_test/reagent_recipe_collisions/Run()
	build_chemical_reactions_lists()

	// Exclude soup from this test, they all have the same "reagents" just about
	var/list/reactions_sans_soup = GLOB.chemical_reactions_list - subtypesof(/datum/chemical_reaction/food/soup)

	/* // APHELION EDIT REMOVAL START - Avoid comparing every recipe with every other recipe
	for(var/reaction_type_a in reactions_sans_soup)
		for(var/reaction_type_b in reactions_sans_soup)
			if(reaction_type_a == reaction_type_b)
				continue
			var/datum/chemical_reaction/reaction_a = reactions_sans_soup[reaction_type_a]
			var/datum/chemical_reaction/reaction_b = reactions_sans_soup[reaction_type_b]
			if(chem_recipes_do_conflict(reaction_a, reaction_b))
				TEST_FAIL("Chemical recipe conflict between [reaction_type_a] and [reaction_type_b]")
	*/ // APHELION EDIT REMOVAL END
	// APHELION EDIT ADDITION START - Only compare recipes that could overlap
	// A conflict requires the shorter ingredient list to be a subset of the longer.
	// Index every ingredient so a match can be found even if the recipes list them in different orders.
	var/list/by_reagent = list()
	for(var/reaction_type, reaction in reactions_sans_soup)
		var/datum/chemical_reaction/recipe = reaction
		for(var/ingredient in recipe.required_reagents)
			LAZYADD(by_reagent[ingredient], recipe)

	for(var/reaction_type, reaction in reactions_sans_soup)
		var/datum/chemical_reaction/recipe = reaction
		// build_chemical_reactions_lists() excludes recipes without ingredients.
		var/list/candidates = by_reagent[recipe.required_reagents[1]]
		for(var/datum/chemical_reaction/other as anything in candidates)
			// Keep both orders on ties. The container and temperature checks can be directional.
			if(recipe == other || length(recipe.required_reagents) > length(other.required_reagents))
				continue
			if(chem_recipes_do_conflict(recipe, other))
				TEST_FAIL("Chemical recipe conflict between [reaction_type] and [other.type]")
	// APHELION EDIT ADDITION END
