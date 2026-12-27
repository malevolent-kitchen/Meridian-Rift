/datum/antagonist
	/// Should this antagonist be allowed to view exploitable information?
	var/view_exploitables = FALSE
	/// the list of recipes that an antag will learn/unlearn on gain/loss
	var/list/antag_recipes = list()

/datum/antagonist/on_gain()
	. = ..()
	for(var/recipe_datum in antag_recipes)
		owner.teach_crafting_recipe(recipe_datum)

/datum/antagonist/on_removal()
	. = ..()
	for(var/recipe_datum in antag_recipes)
		owner.forget_crafting_recipe(recipe_datum)

/*/datum/antagonist/cortical_borer // come back to borer when it's not as new
	view_exploitables = TRUE */

/*/datum/antagonist/abductor // maybe?
	view_exploitables = TRUE */
