/area/christmas_planet/lodge/guesthouse
	name = "Snowbell Lodge"

/area/christmas_planet/lodge/guesthouse/bedroom
	name = "Snowbell Lodge Guest Room"
	base_lighting_alpha = 145

/// Map with dir pointing into the bedroom. Each door has its own inside latch.
/obj/structure/mineral_door/wood/christmas_planet
	name = "guest room door"
	desc = "A heavy pine door with a brass privacy latch."
	interaction_flags_click = FORBID_TELEKINESIS_REACH
	/// Opening the door releases the latch for the next guest.
	var/latched = FALSE

/obj/structure/mineral_door/wood/christmas_planet/Initialize(mapload)
	. = ..()
	register_context()

/obj/structure/mineral_door/wood/christmas_planet/examine(mob/user)
	. = ..()
	. += span_notice("The door is [latched ? "locked" : "unlocked"]. <b>Alt-click</b> the closed door from inside to toggle the latch. Opening it from inside releases the latch.")

/obj/structure/mineral_door/wood/christmas_planet/update_overlays()
	. = ..()
	if(latched)
		var/mutable_appearance/padlock = mutable_appearance('icons/mob/actions/actions_revenant.dmi', "locked")
		// Recolor the red outline to brass.
		padlock.color = list(1, 0.8, 0.4, 0, 0, 0, 0, 0, 0)
		padlock.transform = matrix().Scale(0.5)
		. += padlock

/obj/structure/mineral_door/wood/christmas_planet/proc/room_side(atom/user)
	return IN_GIVEN_RANGE(src, user, 1) && (get_dir(src, user) & dir)

/obj/structure/mineral_door/wood/christmas_planet/add_context(atom/source, list/context, obj/item/held_item, mob/user)
	. = ..()
	if(anchored && !door_opened && !isSwitchingStates && room_side(user))
		context[SCREENTIP_CONTEXT_ALT_LMB] = latched ? "Unlock" : "Lock"
		return CONTEXTUAL_SCREENTIP_SET

/obj/structure/mineral_door/wood/christmas_planet/click_alt(mob/user)
	if(!isliving(user) || !anchored || isSwitchingStates)
		return NONE
	if(!room_side(user))
		to_chat(user, span_notice("The latch is on the inside."))
		return CLICK_ACTION_BLOCKING
	if(door_opened)
		to_chat(user, span_notice("Close the door before setting the latch."))
		return CLICK_ACTION_BLOCKING
	latched = !latched
	playsound(src, 'sound/machines/locktoggle.ogg', 35, TRUE)
	update_appearance(UPDATE_OVERLAYS)
	return CLICK_ACTION_SUCCESS

// Hand, item, silicon and bump interactions all go through this check.
/obj/structure/mineral_door/wood/christmas_planet/TryToSwitchState(atom/user)
	if(latched && !room_side(user))
		return
	return ..()

// Only release the latch once the parent has accepted an actual opening.
/obj/structure/mineral_door/wood/christmas_planet/Open()
	if(latched)
		latched = FALSE
		update_appearance(UPDATE_OVERLAYS)
	return ..()

/obj/effect/decal/christmas_picnic
	name = "tartan picnic blanket"
	icon = 'modular_aphelion/modules/christmas_planet/icons/picnic.dmi'
	icon_state = "blanket"
	pixel_x = -32
	pixel_y = -32
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/// The lodge has no vendors or hydroponics. Keep the extra baking supplies here.
/obj/structure/closet/secure_closet/freezer/kitchen/all_access/baking_lodge
	storage_capacity = 45 // Leave room for the kitchen's seasonal ingredients.

/obj/structure/closet/secure_closet/freezer/kitchen/all_access/baking_lodge/PopulateContents()
	..()
	new /obj/item/storage/box/cookie_cutters(src)
	new /obj/item/reagent_containers/cup/glass/shaker(src)
	new /obj/item/reagent_containers/cup/mortar(src)
	new /obj/item/pestle(src)
	new /obj/item/reagent_containers/condiment/gingerbread_spice(src)
	new /obj/item/reagent_containers/cup/glass/bottle/vodka(src)
	new /obj/item/reagent_containers/cup/glass/bottle/vermouth(src)
	new /obj/item/reagent_containers/cup/glass/drinkingglass/filled/irish_cream(src)
	new /obj/item/reagent_containers/cup/glass/drinkingglass/filled/vanilla_shake(src)
	new /obj/item/reagent_containers/cup/glass/bottle/wine(src)
	new /obj/item/reagent_containers/cup/glass/bottle/kahlua(src)
	new /obj/item/reagent_containers/cup/glass/bottle/juice/eggnog(src)
	new /obj/item/reagent_containers/cup/glass/bottle/juice/orangejuice(src)
	new /obj/item/reagent_containers/cup/glass/bottle/juice/lemonjuice(src)
	new /obj/item/reagent_containers/cup/glass/bottle/juice/cream(src)
	new /obj/item/reagent_containers/cup/beaker(src)
	new /obj/item/reagent_containers/dropper(src)
	new /obj/item/reagent_containers/condiment/sugar(src)
	new /obj/item/reagent_containers/condiment/flour(src)
	new /obj/item/reagent_containers/cup/glass/drinkingglass(src)
	for(var/i in 1 to 3)
		new /obj/item/food/butter(src)
		new /obj/item/reagent_containers/cup/glass/drinkingglass(src)
		new /obj/item/reagent_containers/cup/soda_cans/sol_dry(src)
	for(var/i in 1 to 2)
		new /obj/item/food/chocolatebar(src)
		new /obj/item/food/no_raisin(src)
		new /obj/item/food/grown/citrus/orange(src)

/obj/item/snowman_decorations
	name = "snowman dressing kit"
	desc = "Do you want to build a snowman? Use this!"
	icon = 'modular_aphelion/modules/christmas_planet/icons/garden.dmi'
	icon_state = "basket"
	w_class = WEIGHT_CLASS_SMALL

/obj/item/snowman_decorations/interact_with_atom(atom/interacting_with, mob/living/user, list/modifiers)
	// Leave special snowmen like the village flight instructor alone.
	if(interacting_with.type != /obj/structure/statue/snow/snowman)
		return ..()
	var/obj/structure/statue/snow/snowman/figure = interacting_with
	var/list/outfits = list("caroler", "reindeer", "cat", "king")
	var/current = outfits.Find(figure.icon_state)
	if(current == length(outfits))
		figure.icon = initial(figure.icon)
		figure.icon_state = initial(figure.icon_state)
	else
		figure.icon = icon
		figure.icon_state = outfits[current + 1]
	return ITEM_INTERACT_SUCCESS
