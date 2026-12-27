/obj/item/paper/guides/christmas_recipes
	name = "Holiday recipes"
	desc = "A sheet of some grandma's holiday recipes."
	color = "#FFF9EB"
	can_become_message_in_bottle = FALSE
	default_raw_text = {"<div>
	<center><font color="#92263A" size="4"><b>Holiday recipes</b></font></center>
	<center><font color="#21583E"><b>Christmas cookies</b></font></center>
	<p><b>Sugar cookies</b> &middot; Mix 15u flour and 10u water for dough. In the food menu, combine it with a slice of butter, an egg and 5u sugar. For <b>gingerbread cookies</b>, add 1u gingerbread spice.</p>
	<p>Roll the dough on a table. Cut six cookies one at a time, mixing shapes as you like, then bake them for 20 seconds. Save one gingerbread cookie for the bartender!</p>
	<p><b>White icing</b> &middot; Crack an egg into a bowl with 10u sugar and 1u lemon juice. Right-click the bowl with the icing bag to draw up the icing and leave the yolk behind. A full bag covers 20 cookies.</p>
	<p>Click a baked cookie with the bag for a ready-made design, or right-click to draw your own. Right-click again to touch up your work for free.</p>
	<center><font color="#21583E"><b>From the kitchen</b></font></center>
	<p><b>Roast chestnuts</b> &middot; Combine a handful of chestnuts with a slice of butter. Roast for 45 seconds.</p>
	<p><b>Panettone</b> &middot; Dough, an egg, a slice of butter, a box of raisins and an orange. Bake for 45 seconds.</p>
	<p><b>Cranberry orange Bundt cake</b> &middot; Cake batter, a handful of cranberries, an orange, a slice of butter and 5u sugar. Bake for 45 seconds.</p>
	<p><b>Yule log</b> &middot; Combine a plain cake, two chocolate bars, a handful of cranberries and 10u cream.</p>
	<p><b>Figgy pudding</b> &middot; Two slices of plain bread, a handful of cranberries, a box of raisins, a slice of butter and 5u white icing.</p>
	<p><i>For cake batter, mix 15u flour, 5u sugar and three cracked eggs. Bake it for 70 to 90 seconds for a plain cake.</i></p>
	</div>"}

/obj/item/paper/guides/christmas_cocktails
	name = "Holiday cocktails"
	desc = "A sheet of festive drink recipes. Looks like someone used it as a cupholder... the ink's a bit runny."
	color = "#FFF9EB"
	can_become_message_in_bottle = FALSE
	default_raw_text = {"<div>
	<center><font color="#92263A" size="4"><b>Holiday cocktails</b></font></center>
	<p><b>Snowbell Nog</b> &middot; 10u eggnog, 5u Kahlua and 5u cream. Top with a handful of cranberries.</p>
	<p><b>Sleigh Bell Punch</b> &middot; 10u wine and 5u each of orange juice, cranberry juice and Sol Dry. Serve as is.</p>
	<p><b>Cranberry Martini</b> &middot; Mix 10u vodka with 5u vermouth, then add 5u cranberry juice. Finish with a fresh handful of cranberries.</p>
	<p><b>Gingerbread Snap</b> &middot; Shake 15u vodka with 10u Kahlua to make a Black Russian. Pour 15u of it into a glass. Add 10u Irish cream, 10u vanilla shake and 5u gingerbread syrup. Finish with one baked gingerbread cookie, plain or iced.</p>
	<center><font color="#21583E"><b>Bar prep</b></font></center>
	<p><b>Cranberry juice</b> &middot; Put a handful of berries in the mortar and choose <i>Juice</i> with the pestle for 5u.</p>
	<p><b>Gingerbread syrup</b> &middot; Mix 1u gingerbread spice, 2u sugar and 2u water for 5u.</p>
	</div>"}

/datum/reagent/consumable/icing
	name = "White Icing"
	description = "Royal icing. Dries quickly and makes for a satisfying snap."
	color = "#FFFFFF"
	taste_description = "sweet icing"
	nutriment_factor = 2
	chemical_flags = REAGENT_CAN_BE_SYNTHESIZED

/datum/chemical_reaction/food/icing
	// Standard egg and lemon juice purity should still yield 12u for six cookies.
	results = list(/datum/reagent/consumable/icing = 16)
	required_reagents = list(
		/datum/reagent/consumable/sugar = 10,
		/datum/reagent/consumable/eggwhite = 4,
		/datum/reagent/consumable/lemonjuice = 1,
	)
	reaction_flags = REACTION_INSTANT
	mob_react = FALSE
	mix_message = "The mixture thickens into glossy white icing."

/datum/crafting_recipe/food/reaction/icing
	reaction = /datum/chemical_reaction/food/icing
	dish_category = DISH_COOKIE

/datum/crafting_recipe/food/sol_dry
	reqs = list(/obj/item/reagent_containers/cup/soda_cans/sol_dry = 1)
	result = /datum/reagent/consumable/sol_dry
	result_amount = 30
	steps = list("Open a can of Sol Dry or ginger beer for its sweet ginger spice.")
	non_craftable = TRUE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/cookie_cutters
	name = "Cookie decorating kit"
	reqs = list(
		/obj/item/stack/sheet/cardboard = 1,
		/obj/item/stack/sheet/iron = 1,
		/obj/item/stack/sheet/plastic = 1,
	)
	// Only the cardboard belongs to the box. The rest goes into the tools.
	requirements_mats_blacklist = list(/obj/item/stack/sheet/iron, /obj/item/stack/sheet/plastic)
	result = /obj/item/storage/box/cookie_cutters
	delete_contents = FALSE
	category = CAT_EQUIPMENT

/datum/crafting_recipe/food/cookie_dough
	name = "Sugar cookie dough"
	reqs = list(
		/obj/item/food/dough = 1,
		/obj/item/food/butterslice = 1,
		/obj/item/food/egg = 1,
		/datum/reagent/consumable/sugar = 5,
	)
	result = /obj/item/food/cookie_dough
	added_foodtypes = SUGAR
	removed_foodtypes = MEAT
	dish_category = DISH_COOKIE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/cookie_dough/gingerbread
	name = "Gingerbread dough"
	reqs = list(
		/obj/item/food/dough = 1,
		/obj/item/food/butterslice = 1,
		/obj/item/food/egg = 1,
		/datum/reagent/consumable/sugar = 5,
		/datum/reagent/consumable/gingerbread_spice = 1,
	)
	result = /obj/item/food/cookie_dough/gingerbread

/datum/crafting_recipe/food/oven/christmas_cookie
	name = "Christmas sugar cookies"
	reqs = list(/obj/item/food/cookie_dough = 1)
	result = /obj/item/food/cookie/christmas
	result_amount = 6
	steps = list(
		"Roll the dough flat with a rolling pin on a table.",
		"Cut six cookies one at a time. You can change cutters between presses.",
		"Bake the cutouts in the oven for 20 seconds.",
		"Fill an icing bag with white icing. Click a baked cookie for a preset or right-click to draw your own design (2 units each).",
	)
	dish_category = DISH_COOKIE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/oven/christmas_cookie/gingerbread
	name = "Gingerbread cookies"
	reqs = list(/obj/item/food/cookie_dough/gingerbread = 1)
	result = /obj/item/food/cookie/christmas/gingerbread

/datum/crafting_recipe/food/yule_log
	name = "Yule log"
	reqs = list(
		/obj/item/food/cake/plain = 1,
		/obj/item/food/chocolatebar = 2,
		/obj/item/food/cranberries = 1,
		/datum/reagent/consumable/cream = 10,
	)
	result = /obj/item/food/cake/yule_log
	removed_foodtypes = JUNKFOOD
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/christmas_pudding
	name = "Figgy pudding"
	reqs = list(
		/obj/item/food/breadslice/plain = 2,
		/obj/item/food/cranberries = 1,
		/obj/item/food/no_raisin = 1,
		/obj/item/food/butterslice = 1,
		/datum/reagent/consumable/icing = 5,
	)
	result = /obj/item/food/christmas_pudding
	removed_foodtypes = JUNKFOOD
	added_foodtypes = EGG
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/bundt
	name = "Cranberry orange Bundt batter"
	reqs = list(
		/obj/item/food/cakebatter = 1,
		/obj/item/food/cranberries = 1,
		/obj/item/food/grown/citrus/orange = 1,
		/obj/item/food/butterslice = 1,
		/datum/reagent/consumable/sugar = 5,
	)
	result = /obj/item/food/christmas_bake/bundt
	added_foodtypes = RAW | SUGAR
	dish_category = DISH_CAKE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/bundt
	reqs = list(/obj/item/food/christmas_bake/bundt = 1)
	result = /obj/item/food/cake/bundt
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/panettone
	name = "Panettone dough"
	reqs = list(
		/obj/item/food/dough = 1,
		/obj/item/food/egg = 1,
		/obj/item/food/butterslice = 1,
		/obj/item/food/no_raisin = 1,
		/obj/item/food/grown/citrus/orange = 1,
	)
	result = /obj/item/food/christmas_bake/panettone
	removed_foodtypes = MEAT | JUNKFOOD
	dish_category = DISH_BREAD
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/panettone
	reqs = list(/obj/item/food/christmas_bake/panettone = 1)
	result = /obj/item/food/bread/panettone
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/chestnuts
	name = "Buttered chestnuts"
	reqs = list(
		/obj/item/food/chestnuts = 1,
		/obj/item/food/butterslice = 1,
	)
	result = /obj/item/food/christmas_bake/chestnuts
	added_foodtypes = RAW
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/chestnuts
	reqs = list(/obj/item/food/christmas_bake/chestnuts = 1)
	result = /obj/item/food/roast_chestnuts
	dish_category = DISH_UNCATEGORIZED
	meal_category = MEAL_SNACK

/datum/crafting_recipe/food/forage_chestnuts
	result = /obj/item/food/chestnuts
	steps = list("Search snowy chestnut burrs along the paths on Christmas Planet with an empty hand.")
	non_craftable = TRUE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/forage_cranberries
	result = /obj/item/food/cranberries
	result_amount = 3
	steps = list("Find the frosted cranberry vines outside by the lake. Search them with an empty hand.")
	non_craftable = TRUE
	meal_category = MEAL_COMPONENT
