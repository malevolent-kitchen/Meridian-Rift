/obj/item/food/cake/yule_log
	name = "Yule log"
	desc = "Chocolate sponge rolled around a spiral of cream, with chocolate bark and a sprig of cranberries."
	icon = 'modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi'
	icon_state = "yule_log"
	foodtypes = GRAIN | DAIRY | SUGAR | FRUIT
	tastes = list("chocolate sponge" = 3, "cream" = 2)
	slice_type = /obj/item/food/cakeslice/yule_log

// Crafting starts from the ingredients. Give the finished roll the same extra
// nutriment and vitamins per slice as the oven-baked loaf and Bundt cake.
/obj/item/food/cake/yule_log/on_craft_completion(list/components, datum/crafting_recipe/current_recipe, atom/crafter)
	. = ..()
	reagents.add_reagent(/datum/reagent/consumable/nutriment, yield)
	reagents.add_reagent(/datum/reagent/consumable/nutriment/vitamin, yield)

/obj/item/food/cakeslice/yule_log
	name = "slice of Yule log"
	desc = "A cross section of a very sweet tree."
	icon = 'modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi'
	icon_state = "yule_log_slice"
	foodtypes = /obj/item/food/cake/yule_log::foodtypes
	tastes = /obj/item/food/cake/yule_log::tastes

/obj/item/food/cake/bundt
	name = "cranberry orange Bundt cake"
	desc = "A ring of buttery citrus cake with tart cranberries tucked beneath the fluted crust."
	icon = 'modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi'
	icon_state = "bundt_cake"
	foodtypes = GRAIN | DAIRY | SUGAR | FRUIT | ORANGES
	tastes = list("butter cake" = 3, "orange zest" = 1, "cranberries" = 1)
	slice_type = /obj/item/food/cakeslice/bundt

/obj/item/food/cakeslice/bundt
	name = "slice of cranberry orange Bundt cake"
	desc = "A soft wedge with a crisp golden ridge."
	icon = 'modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi'
	icon_state = "bundt_slice"
	foodtypes = /obj/item/food/cake/bundt::foodtypes
	tastes = /obj/item/food/cake/bundt::tastes

/obj/item/food/bread/panettone
	name = "panettone"
	desc = "A tall Milanese Christmas loaf studded with raisins and orange peel."
	icon = 'modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi'
	icon_state = "panettone"
	food_reagents = list(/datum/reagent/consumable/nutriment = 20, /datum/reagent/consumable/nutriment/vitamin = 5, /datum/reagent/consumable/sugar = 5)
	foodtypes = GRAIN | DAIRY | SUGAR | FRUIT | ORANGES | EGG
	tastes = list("sweet bread" = 3, "raisins" = 1, "orange peel" = 1)
	slice_type = /obj/item/food/breadslice/panettone

/obj/item/food/breadslice/panettone
	name = "slice of panettone"
	desc = "A fluffy slice of Christmas bread flecked with sweet fruit."
	icon = 'modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi'
	icon_state = "panettone_slice"
	food_reagents = list(/datum/reagent/consumable/nutriment = 4, /datum/reagent/consumable/nutriment/vitamin = 1, /datum/reagent/consumable/sugar = 1)
	foodtypes = /obj/item/food/bread/panettone::foodtypes
	tastes = /obj/item/food/bread/panettone::tastes

/obj/item/food/christmas_pudding
	name = "Christmas pudding"
	desc = "A rich, dark fruit pudding with a snowy cap of royal icing."
	icon = 'modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi'
	icon_state = "christmas_pudding"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/icing = 5)
	foodtypes = GRAIN | DAIRY | SUGAR | FRUIT | EGG
	tastes = list("raisins" = 3, "buttered crumbs" = 2, "cranberries" = 1, "icing" = 1)
	crafting_complexity = FOOD_COMPLEXITY_3

/obj/item/food/roast_chestnuts
	name = "roast chestnuts"
	desc = "A paper cone of piping hot chestnuts, their glossy shells split to reveal the golden flesh."
	icon = 'modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi'
	icon_state = "roast_chestnuts"
	food_reagents = list(/datum/reagent/consumable/nutriment = 7, /datum/reagent/consumable/nutriment/vitamin = 1)
	foodtypes = NUTS | DAIRY
	tastes = list("toasted nuts" = 3, "butter" = 1)
	food_flags = FOOD_FINGER_FOOD
	crafting_complexity = FOOD_COMPLEXITY_2

/// Prepared dishes use existing ingredient art until they come out of the oven.
/obj/item/food/christmas_bake
	abstract_type = /obj/item/food/christmas_bake
	icon = 'icons/obj/food/food_ingredients.dmi'
	icon_state = "cakebatter"
	food_reagents = list(/datum/reagent/consumable/nutriment = 9)
	tastes = list("uncooked batter" = 1)
	max_volume = 80
	/// Finished dish produced by the oven.
	var/bake_result

/obj/item/food/christmas_bake/make_bakeable()
	AddComponent(/datum/component/bakeable, bake_result, 45 SECONDS, TRUE, added_reagents = list(
		/datum/reagent/consumable/nutriment = 5,
		/datum/reagent/consumable/nutriment/vitamin = 5,
	))

/obj/item/food/christmas_bake/bundt
	name = "cranberry orange Bundt batter"
	desc = "Orange cake batter folded through with cranberries, ready to bake."
	bake_result = /obj/item/food/cake/bundt
	foodtypes = /obj/item/food/cake/bundt::foodtypes | RAW

/obj/item/food/christmas_bake/panettone
	name = "panettone dough"
	desc = "An enriched bread dough full of raisins and citrus peel."
	icon_state = "dough"
	bake_result = /obj/item/food/bread/panettone
	foodtypes = /obj/item/food/bread/panettone::foodtypes | RAW
	tastes = list("raw dough" = 2, "raisins" = 1)

/obj/item/food/christmas_bake/chestnuts
	name = "buttered chestnuts"
	desc = "Chestnuts scored and buttered for roasting."
	icon = 'modular_aphelion/modules/christmas_planet/icons/foraging.dmi'
	icon_state = "scored"
	bake_result = /obj/item/food/roast_chestnuts
	foodtypes = /obj/item/food/roast_chestnuts::foodtypes | RAW
	tastes = list("raw nuts" = 1)

/obj/item/food/christmas_bake/chestnuts/make_bakeable()
	AddComponent(/datum/component/bakeable, bake_result, 45 SECONDS, TRUE, added_reagents = list(/datum/reagent/consumable/nutriment/vitamin = 1))

/datum/mood_event/christmas_food
	description = "That tasted like Christmas. I hope there's enough to share!"
	mood_change = 3
	timeout = 5 MINUTES
	event_flags = MOOD_EVENT_FOOD

/obj/item/food/proc/christmas_bite(datum/source, mob/living/eater)
	SIGNAL_HANDLER
	eater.add_mood_event("christmas_food", /datum/mood_event/christmas_food)

// Keep the ordinary cake, bread and cookie parents, including their slicing and dunking.
#define CHRISTMAS_FOOD(food_path) \
food_path/make_edible() { \
	. = ..(); \
	RegisterSignal(src, COMSIG_FOOD_EATEN, PROC_REF(christmas_bite)); \
}

CHRISTMAS_FOOD(/obj/item/food/cake/yule_log)
CHRISTMAS_FOOD(/obj/item/food/cakeslice/yule_log)
CHRISTMAS_FOOD(/obj/item/food/cake/bundt)
CHRISTMAS_FOOD(/obj/item/food/cakeslice/bundt)
CHRISTMAS_FOOD(/obj/item/food/bread/panettone)
CHRISTMAS_FOOD(/obj/item/food/breadslice/panettone)
CHRISTMAS_FOOD(/obj/item/food/christmas_pudding)
CHRISTMAS_FOOD(/obj/item/food/roast_chestnuts)
CHRISTMAS_FOOD(/obj/item/food/christmas_bake)
CHRISTMAS_FOOD(/obj/item/food/chestnuts)
CHRISTMAS_FOOD(/obj/item/food/cranberries)
CHRISTMAS_FOOD(/obj/item/food/cookie_dough)
CHRISTMAS_FOOD(/obj/item/food/rolled_cookie_dough)
CHRISTMAS_FOOD(/obj/item/food/cookie_cutout)
CHRISTMAS_FOOD(/obj/item/food/cookie/christmas)

#undef CHRISTMAS_FOOD
