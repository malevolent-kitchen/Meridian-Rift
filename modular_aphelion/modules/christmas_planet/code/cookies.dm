/obj/item/kitchen/cookie_cutter
	abstract_type = /obj/item/kitchen/cookie_cutter
	desc = "Press into rolled sugar cookie or gingerbread dough to cut out some cookies."
	icon = 'modular_aphelion/modules/christmas_planet/icons/baking_tools.dmi'
	w_class = WEIGHT_CLASS_TINY

/obj/item/kitchen/cookie_cutter/tree
	name = "tree cookie cutter"
	icon_state = "cookie_cutter_tree"

/obj/item/kitchen/cookie_cutter/bear
	name = "bear cookie cutter"
	icon_state = "cookie_cutter_bear"

/obj/item/kitchen/cookie_cutter/santa
	name = "Santa cookie cutter"
	icon_state = "cookie_cutter_santa"

/obj/item/kitchen/cookie_cutter/stocking
	name = "stocking cookie cutter"
	icon_state = "cookie_cutter_stocking"

/obj/item/kitchen/cookie_cutter/present
	name = "present cookie cutter"
	icon_state = "cookie_cutter_present"

/obj/item/kitchen/cookie_cutter/cane
	name = "candy cane cookie cutter"
	icon_state = "cookie_cutter_cane"

/obj/item/kitchen/cookie_cutter/ornament
	name = "ornament cookie cutter"
	icon_state = "cookie_cutter_ornament"

/obj/item/kitchen/cookie_cutter/star
	name = "star cookie cutter"
	icon_state = "cookie_cutter_star"

/obj/item/kitchen/cookie_cutter/snowflake
	name = "snowflake cookie cutter"
	icon_state = "cookie_cutter_snowflake"

/obj/item/kitchen/cookie_cutter/bell
	name = "bell cookie cutter"
	icon_state = "cookie_cutter_bell"

/obj/item/kitchen/cookie_cutter/mitten
	name = "mitten cookie cutter"
	icon_state = "cookie_cutter_mitten"

/obj/item/kitchen/cookie_cutter/snowman
	name = "snowman cookie cutter"
	icon_state = "cookie_cutter_snowman"

/obj/item/kitchen/cookie_cutter/gingerbread_man
	name = "gingerbread man cookie cutter"
	icon_state = "cookie_cutter_gingerbread_man"

/obj/item/reagent_containers/cup/icing_bag
	name = "icing bag"
	desc = "Right-click a mixing bowl to draw up just the icing. A full bag decorates 20 baked cookies at 2 units each."
	icon = 'modular_aphelion/modules/christmas_planet/icons/baking_tools.dmi'
	icon_state = "icing_bag"
	fill_icon = 'modular_aphelion/modules/christmas_planet/icons/baking_tools.dmi'
	fill_icon_thresholds = list(1, 25, 50, 75, 100)
	initial_reagent_flags = OPENCONTAINER
	volume = 40
	amount_per_transfer_from_this = 2
	possible_transfer_amounts = list(1, 2, 5, 10, 20, 40)

/// A cracked egg also supplies yolk. Leave it in the mixing bowl.
/obj/item/reagent_containers/cup/icing_bag/try_drain(atom/target, mob/living/user)
	if(!target.reagents.has_reagent(/datum/reagent/consumable/icing) || reagents.holder_full())
		return ..()
	var/amount = target.reagents.trans_to(src, volume, target_id = /datum/reagent/consumable/icing, transferred_by = user)
	to_chat(user, span_notice("You fill [src] with [round(amount, CHEMICAL_VOLUME_ROUNDING)] units of icing from [target]."))
	SEND_SIGNAL(src, COMSIG_REAGENTS_CUP_TRANSFER_FROM, target)
	return ITEM_INTERACT_SUCCESS

/obj/item/storage/box/cookie_cutters
	name = "cookie decorating kit"
	desc = "Thirteen steel cutters and a reusable icing bag."

/obj/item/storage/box/cookie_cutters/Initialize(mapload)
	. = ..()
	atom_storage.max_slots = 14
	atom_storage.max_total_storage = 14
	atom_storage.set_holdable(list(/obj/item/kitchen/cookie_cutter, /obj/item/reagent_containers/cup/icing_bag))

/obj/item/storage/box/cookie_cutters/PopulateContents()
	for(var/tool_type in subtypesof(/obj/item/kitchen/cookie_cutter))
		new tool_type(src)
	new /obj/item/reagent_containers/cup/icing_bag(src)

/obj/item/food/cookie_dough
	name = "sugar cookie dough"
	desc = "A ball of buttery dough. Roll it out on a table before cutting out cookies."
	icon = 'modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi'
	icon_state = "sugarcookie_ball"
	food_reagents = list(/datum/reagent/consumable/nutriment = 12, /datum/reagent/consumable/sugar = 6)
	foodtypes = GRAIN | DAIRY | SUGAR | EGG | RAW
	tastes = list("raw dough" = 2, "butter" = 1)
	/// The sheet made by flattening this dough.
	var/result_type = /obj/item/food/rolled_cookie_dough

/obj/item/food/cookie_dough/gingerbread
	name = "gingerbread dough"
	icon_state = "gingerbread_ball"
	tastes = list("raw dough" = 2, "ginger" = 1)
	result_type = /obj/item/food/rolled_cookie_dough/gingerbread

/obj/item/food/cookie_dough/make_processable()
	AddElement(/datum/element/processable, TOOL_ROLLINGPIN, result_type, 1, 3 SECONDS, table_required = TRUE, screentip_verb = "Flatten", sound_to_play = /datum/sound_effect/rolling_pin_rolling)

/obj/item/food/rolled_cookie_dough
	name = "rolled sugar cookie dough"
	desc = "A sheet of dough ready for a cookie cutter."
	icon = 'modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi'
	icon_state = "sugarcookie_dough"
	food_reagents = /obj/item/food/cookie_dough::food_reagents
	foodtypes = /obj/item/food/cookie_dough::foodtypes
	tastes = /obj/item/food/cookie_dough::tastes
	/// The cutter supplies the shape, the dough supplies the flavour.
	var/result_type = /obj/item/food/cookie_cutout

/obj/item/food/rolled_cookie_dough/gingerbread
	name = "rolled gingerbread dough"
	icon_state = "gingerbread_dough"
	tastes = /obj/item/food/cookie_dough/gingerbread::tastes
	result_type = /obj/item/food/cookie_cutout/gingerbread

/obj/item/food/rolled_cookie_dough/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/kitchen/cookie_cutter))
		return ..()
	StartProcessingAtom(user, tool, list(
		TOOL_PROCESSING_RESULT = result_type,
		TOOL_PROCESSING_AMOUNT = 6,
		TOOL_PROCESSING_TIME = 1 SECONDS,
	))
	return ITEM_INTERACT_SUCCESS

/obj/item/food/cookie_cutout
	name = "unbaked sugar cookie"
	desc = "Soft and a little floury. Give it twenty seconds in the oven."
	icon = 'modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi'
	icon_state = "sugarcookie_raw_tree"
	food_reagents = list(/datum/reagent/consumable/nutriment = 2, /datum/reagent/consumable/sugar = 1)
	foodtypes = /obj/item/food/cookie_dough::foodtypes
	tastes = /obj/item/food/cookie_dough::tastes
	/// Shape selected by the cutter, retained through baking.
	var/shape = "tree"
	/// Baked cookie type for this dough.
	var/bake_result = /obj/item/food/cookie/christmas

/obj/item/food/cookie_cutout/gingerbread
	name = "unbaked gingerbread cookie"
	icon_state = "gingerbreadcookie_raw_tree"
	tastes = /obj/item/food/cookie_dough/gingerbread::tastes
	bake_result = /obj/item/food/cookie/christmas/gingerbread

/obj/item/food/cookie_cutout/OnCreatedFromProcessing(mob/living/user, obj/item/work_tool, list/chosen_option, atom/original_atom)
	. = ..()
	shape = replacetext(initial(work_tool.icon_state), "cookie_cutter_", "")
	var/obj/item/food/cookie/christmas/cookie = bake_result
	icon_state = "[initial(cookie.base_icon_state)]_raw_[shape]"
	if(icon_state == "gingerbreadcookie_raw_gingerbread_man")
		icon_state = "gingerbread_man_raw"
	name = "[initial(name)] ([replacetext(shape, "_", " ")])"

/obj/item/food/cookie_cutout/make_bakeable()
	AddComponent(/datum/component/bakeable, bake_result, 20 SECONDS, TRUE, added_reagents = list(
		/datum/reagent/consumable/nutriment = 2,
		/datum/reagent/consumable/nutriment/vitamin = 1,
	))

/obj/item/food/cookie_cutout/food_baked(datum/source, obj/item/food/cookie/christmas/baked_result)
	. = ..()
	baked_result.shape = shape
	baked_result.icon_state = "[baked_result.base_icon_state]_plain_[shape]"
	baked_result.name = "[initial(baked_result.name)] ([replacetext(shape, "_", " ")])"

/obj/item/food/cookie/christmas
	name = "sugar cookie"
	desc = "Golden around the edges and ready for an icing bag."
	icon = 'modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi'
	base_icon_state = "sugarcookie"
	icon_state = "sugarcookie_plain_tree"
	food_reagents = list(/datum/reagent/consumable/nutriment = 4, /datum/reagent/consumable/nutriment/vitamin = 1, /datum/reagent/consumable/sugar = 1)
	foodtypes = GRAIN | DAIRY | SUGAR | EGG
	tastes = list("buttery sugar cookie" = 1)
	/// The matching decoration to pipe on, cleared once iced.
	var/shape = "tree"

/obj/item/food/cookie/christmas/gingerbread
	name = "gingerbread cookie"
	base_icon_state = "gingerbreadcookie"
	icon_state = "gingerbreadcookie_plain_tree"
	tastes = list("gingerbread" = 1)

/obj/item/food/cookie/christmas/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/reagent_containers/cup/icing_bag))
		return ..()
	if(!shape)
		balloon_alert(user, "already iced!")
		return ITEM_INTERACT_BLOCKING
	// The holder rounds its free space to hundredths when topping up a partial bag.
	if(round(tool.reagents.get_reagent_amount(/datum/reagent/consumable/icing), CHEMICAL_VOLUME_ROUNDING) < 2)
		balloon_alert(user, "need 2 units of icing!")
		return ITEM_INTERACT_BLOCKING
	if(reagents.maximum_volume - reagents.total_volume < 2)
		balloon_alert(user, "cookie is full!")
		return ITEM_INTERACT_BLOCKING
	tool.reagents.trans_to(src, 2, target_id = /datum/reagent/consumable/icing, transferred_by = user)
	icon_state = "[base_icon_state]_[shape]"
	if(icon_state == "gingerbreadcookie_gingerbread_man")
		icon_state = "gingerbread_man"
	shape = null
	name = "iced [name]"
	desc = "A crisp Christmas cookie decorated with royal icing."
	return ITEM_INTERACT_SUCCESS
