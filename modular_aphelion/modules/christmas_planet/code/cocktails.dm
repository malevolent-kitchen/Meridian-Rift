/datum/mood_event/holiday_spirit
	description = "That put me in the holiday spirit. Here's to good company!"
	mood_change = 3
	timeout = 5 MINUTES

/datum/reagent/consumable/ethanol/christmas
	abstract_type = /datum/reagent/consumable/ethanol/christmas
	quality = DRINK_GOOD
	chemical_flags = NONE
	/// An unfinished mix needs one of these per glass before it grants Holiday Spirit.
	var/obj/item/food/garnish_type
	/// Finished drink made by adding the garnish.
	var/result_type

/datum/reagent/consumable/ethanol/christmas/expose_mob(mob/living/drinker, methods, reac_volume)
	. = ..()
	if(!garnish_type && (methods & INGEST))
		drinker.add_mood_event("holiday_spirit", /datum/mood_event/holiday_spirit)

// The glass receives this signal before a cookie's dunkable element can soak up the drink.
/datum/reagent/consumable/ethanol/christmas/on_new(data)
	. = ..()
	if(garnish_type && istype(holder.my_atom, /obj/item/reagent_containers/cup/glass/drinkingglass))
		RegisterSignal(holder.my_atom, COMSIG_ATOM_ITEM_INTERACTION, PROC_REF(garnish))

/datum/reagent/consumable/ethanol/christmas/proc/garnish(obj/item/glass, mob/living/user, obj/item/food)
	SIGNAL_HANDLER
	if(QDELETED(food) || !glass.is_open_container() || holder.get_master_reagent() != src)
		return NONE
	if(!istype(food, garnish_type))
		if(istype(food, /obj/item/food/cookie) || istype(food, /obj/item/food/cookie_cutout) || istype(food, /obj/item/food/cranberries))
			glass.balloon_alert(user, "needs [initial(garnish_type.name)]!")
			return ITEM_INTERACT_BLOCKING
		return NONE
	holder.convert_reagent(type, result_type)
	glass.balloon_alert(user, "garnished!")
	qdel(food)
	return ITEM_INTERACT_SUCCESS

/datum/glass_style/has_foodtype/drinking_glass/christmas
	icon = 'modular_aphelion/modules/christmas_planet/icons/cocktails.dmi'

/datum/reagent/consumable/ethanol/christmas/snowbell_nog
	name = "Snowbell Nog"
	description = "Eggnog, coffee liqueur, cream and a few cranberries bobbing about on top."
	taste_description = "coffee, custard and nutmeg"
	color = "#D9B484"
	boozepwr = 12
	nutriment_factor = 2

/datum/reagent/consumable/ethanol/christmas/snowbell_nog/mix
	name = "Snowbell Nog Mix"
	description = "Top a glass of this creamy eggnog with a handful of cranberries."
	garnish_type = /obj/item/food/cranberries
	result_type = /datum/reagent/consumable/ethanol/christmas/snowbell_nog

/datum/chemical_reaction/drink/snowbell_nog
	results = list(/datum/reagent/consumable/ethanol/christmas/snowbell_nog/mix = 4)
	required_reagents = list(
		/datum/reagent/consumable/ethanol/eggnog = 2,
		/datum/reagent/consumable/ethanol/kahlua = 1,
		/datum/reagent/consumable/cream = 1,
	)
	mob_react = FALSE

/datum/glass_style/has_foodtype/drinking_glass/christmas/snowbell_nog
	required_drink_type = /datum/reagent/consumable/ethanol/christmas/snowbell_nog
	name = /datum/reagent/consumable/ethanol/christmas/snowbell_nog::name
	desc = /datum/reagent/consumable/ethanol/christmas/snowbell_nog::description
	icon_state = "snowbell_nog"
	drink_type = ALCOHOL | DAIRY | EGG | FRUIT

/datum/crafting_recipe/food/reaction/christmas/snowbell_nog
	reaction = /datum/chemical_reaction/drink/snowbell_nog
	steps = list("Mix the liquids in a drinking glass, then use a handful of fresh cranberries on it.")

/datum/reagent/consumable/ethanol/christmas/sleigh_bell_punch
	name = "Sleigh Bell Punch"
	description = "Red wine, cranberry juice, ginger ale and a slice of orange."
	taste_description = "red wine, tart cranberry, sweet orange and a tickle of ginger"
	color = "#A82B48"
	boozepwr = 18

/datum/chemical_reaction/drink/sleigh_bell_punch
	results = list(/datum/reagent/consumable/ethanol/christmas/sleigh_bell_punch = 5)
	required_reagents = list(
		/datum/reagent/consumable/ethanol/wine = 2,
		/datum/reagent/consumable/orangejuice = 1,
		/datum/reagent/consumable/cranberry_juice = 1,
		/datum/reagent/consumable/sol_dry = 1,
	)
	mob_react = FALSE

/datum/glass_style/has_foodtype/drinking_glass/christmas/sleigh_bell_punch
	required_drink_type = /datum/reagent/consumable/ethanol/christmas/sleigh_bell_punch
	name = /datum/reagent/consumable/ethanol/christmas/sleigh_bell_punch::name
	desc = /datum/reagent/consumable/ethanol/christmas/sleigh_bell_punch::description
	icon_state = "sleigh_bell_punch"
	drink_type = ALCOHOL | FRUIT

/datum/crafting_recipe/food/reaction/sleigh_bell_punch
	reaction = /datum/chemical_reaction/drink/sleigh_bell_punch

/datum/reagent/consumable/ethanol/christmas/cranberry_martini
	name = "Cranberry Martini"
	description = "Vodka and cranberry juice with a few fresh berries."
	taste_description = "tart cranberry and dry vermouth"
	color = "#C32147"
	boozepwr = 45

/datum/reagent/consumable/ethanol/christmas/cranberry_martini/mix
	name = "Cranberry Martini Mix"
	description = "Finish a glass of this ruby martini with a handful of cranberries."
	garnish_type = /obj/item/food/cranberries
	result_type = /datum/reagent/consumable/ethanol/christmas/cranberry_martini

/datum/chemical_reaction/drink/cranberry_martini
	results = list(/datum/reagent/consumable/ethanol/christmas/cranberry_martini/mix = 4)
	required_reagents = list(
		/datum/reagent/consumable/ethanol/vodkamartini = 3,
		/datum/reagent/consumable/cranberry_juice = 1,
	)
	mob_react = FALSE

/datum/glass_style/has_foodtype/drinking_glass/christmas/cranberry_martini
	required_drink_type = /datum/reagent/consumable/ethanol/christmas/cranberry_martini
	name = /datum/reagent/consumable/ethanol/christmas/cranberry_martini::name
	desc = /datum/reagent/consumable/ethanol/christmas/cranberry_martini::description
	icon_state = "cranberry_martini"
	drink_type = ALCOHOL | FRUIT

/datum/crafting_recipe/food/reaction/christmas/cranberry_martini
	reaction = /datum/chemical_reaction/drink/cranberry_martini
	steps = list("Mix vodka and vermouth first, then add cranberry juice. Use a fresh handful of cranberries on the glass.")

/obj/item/reagent_containers/cup/glass/drinkingglass/filled/vanilla_shake
	name = "Vanilla Shake"
	list_reagents = list(/datum/reagent/consumable/vanillashake = 50)

/obj/item/reagent_containers/condiment/gingerbread_spice
	name = "gingerbread spice shaker"
	desc = "Ground ginger, cinnamon and cloves."
	icon = 'modular_aphelion/modules/christmas_planet/icons/spice_shaker.dmi'
	icon_state = "gingerbread_spice"
	icon_empty = "emptyshaker"
	inhand_icon_state = ""
	possible_transfer_amounts = list(1, 5)
	amount_per_transfer_from_this = 1
	volume = 20
	list_reagents = list(/datum/reagent/consumable/gingerbread_spice = 20)
	fill_icon_thresholds = null

/datum/reagent/consumable/gingerbread_spice
	name = "Gingerbread Spice"
	description = "A fragrant blend of ground ginger, cinnamon and cloves."
	taste_description = "ginger, cinnamon and cloves"
	color = "#995129"
	default_container = /obj/item/reagent_containers/condiment/gingerbread_spice

/datum/reagent/consumable/gingerbread_syrup
	name = "Gingerbread Syrup"
	description = "A thick amber syrup infused with gingerbread spices."
	taste_description = "sweet ginger and cinnamon"
	color = "#C57030"

/datum/chemical_reaction/drink/gingerbread_syrup
	results = list(/datum/reagent/consumable/gingerbread_syrup = 5)
	required_reagents = list(
		/datum/reagent/consumable/gingerbread_spice = 1,
		/datum/reagent/consumable/sugar = 2,
		/datum/reagent/water = 2,
	)
	mob_react = FALSE

/datum/crafting_recipe/food/reaction/gingerbread_syrup
	reaction = /datum/chemical_reaction/drink/gingerbread_syrup
	steps = list("Find the gingerbread spice beside the cocktail shaker on the bar at Pinewood Lodge. Combine the spice with sugar and water.")

/datum/reagent/consumable/ethanol/christmas/gingerbread_snap
	name = "Gingerbread Snap"
	description = "A creamy coffee and vodka martini. There's a little gingerbread cookie clinging to the rim for dear life!"
	taste_description = "gingerbread, coffee and vanilla cream"
	color = "#D7A675"
	boozepwr = 30

/datum/reagent/consumable/ethanol/christmas/gingerbread_snap/mix
	name = "Gingerbread Snap Mix"
	description = "Perch a baked gingerbread cookie on the rim of the glass. He'll be fine."
	garnish_type = /obj/item/food/cookie/christmas/gingerbread
	result_type = /datum/reagent/consumable/ethanol/christmas/gingerbread_snap

/datum/chemical_reaction/drink/gingerbread_snap
	results = list(/datum/reagent/consumable/ethanol/christmas/gingerbread_snap/mix = 8)
	required_reagents = list(
		/datum/reagent/consumable/ethanol/black_russian = 3,
		/datum/reagent/consumable/ethanol/irish_cream = 2,
		/datum/reagent/consumable/vanillashake = 2,
		/datum/reagent/consumable/gingerbread_syrup = 1,
	)
	mob_react = FALSE

/datum/glass_style/has_foodtype/drinking_glass/christmas/gingerbread_snap
	required_drink_type = /datum/reagent/consumable/ethanol/christmas/gingerbread_snap
	name = /datum/reagent/consumable/ethanol/christmas/gingerbread_snap::name
	desc = /datum/reagent/consumable/ethanol/christmas/gingerbread_snap::description
	icon_state = "gingerbread_snap"
	drink_type = ALCOHOL | DAIRY | SUGAR | GRAIN | EGG

/datum/crafting_recipe/food/reaction/christmas/gingerbread_snap
	reaction = /datum/chemical_reaction/drink/gingerbread_snap
	steps = list("Mix vodka and Kahlua first, then add Irish cream, vanilla shake and gingerbread syrup. Use a baked gingerbread cookie of any shape on the glass.")

// Show a whole serving in the cooking guide, including the item used to finish it.
/datum/crafting_recipe/food/reaction/christmas/setup_chemical_reaction_details(datum/chemical_reaction/chemical_reaction)
	..()
	var/datum/reagent/consumable/ethanol/christmas/mix = result
	for(var/ingredient in reqs)
		reqs[ingredient] *= 5
	reqs[initial(mix.garnish_type)] = 1
	result = initial(mix.result_type)
	result_amount *= 5

/datum/crafting_recipe/food/reaction/black_russian
	reaction = /datum/chemical_reaction/drink/black_russian

/datum/crafting_recipe/food/reaction/vodkamartini
	reaction = /datum/chemical_reaction/drink/vodkamartini

/datum/crafting_recipe/food/reaction/irish_cream
	reaction = /datum/chemical_reaction/drink/irish_cream

/datum/crafting_recipe/food/reaction/vanillashake
	reaction = /datum/chemical_reaction/drink/vanillashake

/datum/crafting_recipe/food/reaction/eggnog
	reaction = /datum/chemical_reaction/drink/eggnog
