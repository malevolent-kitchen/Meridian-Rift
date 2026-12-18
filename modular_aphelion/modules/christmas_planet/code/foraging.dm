/// Winter searches use the trash pile's per-player history, but can't hide people or items.
/obj/structure/trash_pile/winter
	abstract_type = /obj/structure/trash_pile/winter
	icon = 'modular_aphelion/modules/christmas_planet/icons/foraging.dmi'
	density = FALSE
	/// What a visitor gathers on a successful search.
	var/loot_type

/obj/structure/trash_pile/winter/Initialize(mapload)
	. = ..()
	icon_state = initial(icon_state)

/obj/structure/trash_pile/winter/attack_hand(mob/user)
	if(!ishuman(user))
		return ..()
	if(!user.can_perform_action(src) || !can_search(user))
		return
	if(do_after(user, 0.5 SECONDS, target = src))
		do_search(user)

/obj/structure/trash_pile/winter/mouse_drop_receive(atom/dropping, mob/user, params)
	return FALSE

/obj/structure/trash_pile/winter/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	return NONE

/obj/structure/trash_pile/winter/produce_alpha_item()
	return new loot_type(drop_location())

/obj/structure/trash_pile/winter/chestnuts
	name = "snowy chestnut burrs"
	desc = "Look, nuts! And someone's already cracked them open..."
	icon_state = "burrs"
	loot_type = /obj/item/food/chestnuts

/obj/structure/trash_pile/winter/cranberries
	name = "frosted cranberry vines"
	desc = "Looks like there might be some berries growing here."
	icon_state = "vines"
	loot_type = /obj/item/food/cranberries

/obj/structure/trash_pile/winter/cranberries/produce_alpha_item()
	for(var/i in 1 to 3)
		. = ..()

/obj/structure/trash_pile/winter/sleigh
	name = "overturned delivery sleigh"
	desc = "Looks like someone might not get their presents this year..."
	icon = 'modular_aphelion/modules/christmas_planet/icons/trail.dmi'
	icon_state = "wreck"
	pixel_x = -16
	pixel_y = -16
	density = TRUE
	layer = BELOW_OBJ_LAYER
	max_integrity = /obj/structure::max_integrity
	pass_flags = NONE
	loot_type = /obj/item/gift

/obj/structure/trash_pile/winter/sleigh/Initialize(mapload)
	. = ..()
	// Only the artwork belongs here. A real snowbank would register the wreck as a landing site.
	var/mutable_appearance/drift = mutable_appearance(/obj/structure/powder_bank::icon, "drift_tracks")
	drift.pixel_x = 4
	drift.pixel_y = -7
	add_overlay(drift)

/obj/item/food/chestnuts
	name = "handful of chestnuts"
	desc = "They smell pre-roasted too! Strange."
	icon = 'modular_aphelion/modules/christmas_planet/icons/foraging.dmi'
	icon_state = "chestnuts"
	food_reagents = list(/datum/reagent/consumable/nutriment = 5)
	foodtypes = NUTS
	tastes = list("starchy chestnuts" = 1)
	food_flags = FOOD_FINGER_FOOD

/obj/item/food/cranberries
	name = "handful of cranberries"
	desc = "Tart red berries for baking or garnishing a cocktail. Juice them with a mortar and pestle."
	icon = 'modular_aphelion/modules/christmas_planet/icons/foraging.dmi'
	icon_state = "cranberries"
	food_reagents = list(/datum/reagent/consumable/nutriment = 3, /datum/reagent/consumable/nutriment/vitamin = 2)
	foodtypes = FRUIT
	tastes = list("tart cranberries" = 1)
	food_flags = FOOD_FINGER_FOOD

/obj/item/food/cranberries/juice_typepath()
	return /datum/reagent/consumable/cranberry_juice

/datum/reagent/consumable/cranberry_juice
	name = "Cranberry Juice"
	description = "Bright, tart juice pressed from winter cranberries."
	taste_description = "tart cranberries"
	color = "#B51F44"
	nutriment_factor = 2

/datum/crafting_recipe/food/cranberry_juice
	name = "Fresh cranberry juice"
	non_craftable = TRUE
	meal_category = MEAL_COMPONENT
	reqs = list(/obj/item/food/cranberries = 1)
	result = /datum/reagent/consumable/cranberry_juice
	result_amount = 5
	steps = list("Place a handful of cranberries in a mortar and choose Juice with the pestle, or juice them in a grinder.")
