/// Winter searches use the trash pile's per-player history, but can't hide people or items.
/obj/structure/trash_pile/winter
	abstract_type = /obj/structure/trash_pile/winter
	icon = 'modular_aphelion/modules/christmas_planet/icons/foraging.dmi'
	density = FALSE
	/// What a visitor gathers on a successful search.
	var/loot_type

/obj/structure/trash_pile/winter/attack_hand(mob/user)
	if(!ishuman(user))
		return ..()
	if(!user.can_perform_action(src) || !can_search(user))
		return
	if(do_after(user, 0.5 SECONDS, target = src))
		do_search(user)

/obj/structure/trash_pile/winter/can_search(mob/user)
	var/last_search = searchedby[user.ckey]
	if(!isnull(last_search) && world.time >= last_search + 30 MINUTES)
		return TRUE
	return ..()

/obj/structure/trash_pile/winter/mouse_drop_receive(atom/dropping, mob/user, params)
	return FALSE

/obj/structure/trash_pile/winter/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	return NONE

/obj/structure/trash_pile/winter/produce_alpha_item(mob/user)
	. = forage(user)
	if(istype(src, /obj/structure/trash_pile/winter/nest) || prob(10))
		gather(user, new /obj/item/toy/xmas_cracker(drop_location()))

/obj/structure/trash_pile/winter/proc/forage(mob/user)
	return gather(user, new loot_type(drop_location()))

/obj/structure/trash_pile/winter/proc/gather(mob/user, obj/item/item)
	if(length(user?.get_empty_held_indexes()))
		user.put_in_hands(item)
	return item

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

/obj/structure/trash_pile/winter/cranberries/forage(mob/user)
	for(var/i in 1 to 3)
		. = ..()

/obj/structure/trash_pile/winter/mushrooms
	name = "snow-covered mushrooms"
	desc = "Something covered in snow."
	icon = 'modular_aphelion/modules/christmas_planet/icons/woodland.dmi'
	icon_state = "caps"
	loot_type = /obj/item/food/grown/mushroom

/obj/structure/trash_pile/winter/mushrooms/forage(mob/user)
	var/mushroom_type = pick_weight(list(
		/obj/item/food/grown/mushroom/chanterelle = 50,
		/obj/item/food/grown/mushroom/plumphelmet = 20,
		/obj/item/food/grown/mushroom/reishi = 15,
		/obj/item/food/grown/mushroom/amanita = 8,
		/obj/item/food/grown/mushroom/libertycap = 5,
		/obj/item/food/grown/mushroom/walkingmushroom = 2,
	))
	// A spoon can turn an exceptionally large chanterelle into a hat.
	if(mushroom_type == /obj/item/food/grown/mushroom/chanterelle && prob(5))
		var/obj/item/seeds/chanter/giant = new
		giant.adjust_potency(100 - giant.potency)
		. = gather(user, new mushroom_type(drop_location(), giant))
		qdel(giant)
		return
	return gather(user, new mushroom_type(drop_location()))

/obj/structure/trash_pile/winter/glowshrooms
	name = "glowing snowdrift"
	desc = "Something covered in snow. It's glowing!"
	icon = 'modular_aphelion/modules/christmas_planet/icons/woodland.dmi'
	icon_state = "glowcaps"
	light_range = 2
	light_power = 0.65
	light_color = "#83eaff"
	loot_type = /obj/item/food/grown/mushroom/glowshroom

/obj/structure/trash_pile/winter/nest
	name = "abandoned bird nest"
	desc = "Nobody's home. They've left their eggs behind, though..."
	icon = 'modular_aphelion/modules/christmas_planet/icons/woodland.dmi'
	icon_state = "nest"
	loot_type = /obj/item/food/egg

/obj/structure/trash_pile/winter/nest/forage(mob/user)
	. = ..()
	if(prob(50))
		..()
	if(prob(20))
		var/treasure = pick_weight(list(
			/obj/item/food/bait/worm = 10,
			/obj/item/coin/silver = 6,
			/obj/item/coin/gold = 3,
			/obj/item/clothing/gloves/ring/silver = 1,
		))
		gather(user, new treasure(drop_location()))

/obj/structure/trash_pile/winter/mistletoe
	name = "fallen mistletoe branch"
	desc = "A few sprigs of mistletoe survived the fall."
	icon = 'modular_aphelion/modules/christmas_planet/icons/woodland.dmi'
	icon_state = "branch"
	loot_type = /obj/item/mistletoe

/obj/item/mistletoe
	name = "sprig of mistletoe"
	desc = "Hang it over a door and see who turns up."
	icon = 'modular_aphelion/modules/christmas_planet/icons/woodland.dmi'
	icon_state = "sprig"
	w_class = WEIGHT_CLASS_TINY
	/// The sprig stays above the threshold even when the door opens.
	var/atom/movable/door

/obj/item/mistletoe/Initialize(mapload)
	. = ..()
	// Catch the click before the door tries to open.
	RegisterSignal(src, COMSIG_ITEM_INTERACTING_WITH_ATOM, PROC_REF(hang))

/proc/get_hanging_mistletoe(turf/doorway)
	for(var/obj/item/mistletoe/sprig in doorway)
		if(sprig.door)
			return sprig

/obj/item/mistletoe/proc/hang(datum/source, mob/living/user, atom/movable/target)
	SIGNAL_HANDLER
	if(!istype(target, /obj/structure/mineral_door) && !istype(target, /obj/machinery/door))
		return NONE
	if(get_hanging_mistletoe(target.loc))
		target.balloon_alert(user, "already decorated!")
		return ITEM_INTERACT_BLOCKING
	if(!user.transferItemToLoc(src, target.loc))
		return ITEM_INTERACT_BLOCKING
	hang_on(target)
	return ITEM_INTERACT_SUCCESS

/obj/item/mistletoe/proc/hang_on(atom/movable/target)
	door = target
	RegisterSignals(door, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING), PROC_REF(unhang))
	set_anchored(TRUE)
	pixel_y = 13
	layer = ABOVE_MOB_LAYER

/obj/item/mistletoe/proc/unhang()
	SIGNAL_HANDLER
	UnregisterSignal(door, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING))
	door = null
	set_anchored(FALSE)
	pixel_y = initial(pixel_y)
	layer = initial(layer)

/obj/item/mistletoe/attack_hand(mob/user, list/modifiers)
	if(door && user.can_perform_action(src))
		unhang()
	return ..()

/obj/item/mistletoe/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change)
	. = ..()
	if(door)
		unhang()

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
	desc = "Ooh, nuts! Good for roasting."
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
	description = "Freshly pressed cranberry juice. You can feel your cheeks drawing in just looking at it."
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
