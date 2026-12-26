/obj/item/kitchen/cookie_cutter
	abstract_type = /obj/item/kitchen/cookie_cutter
	desc = "Press into rolled sugar cookie or gingerbread dough to cut out one cookie."
	icon = 'modular_aphelion/modules/christmas_planet/icons/baking_tools.dmi'
	w_class = WEIGHT_CLASS_TINY

/obj/item/kitchen/cookie_cutter/Initialize(mapload)
	. = ..()
	AddComponent(/datum/component/clickbox)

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

/obj/item/reagent_containers/cup/mixing_bowl
	name = "mixing bowl"
	desc = "A wide bowl for mixing ingredients. Holds up to 50 units."
	icon = 'modular_aphelion/modules/christmas_planet/icons/baking_tools.dmi'
	icon_state = "mixing_bowl"
	fill_icon = 'modular_aphelion/modules/christmas_planet/icons/baking_tools.dmi'
	fill_icon_thresholds = list(0, 20, 45, 70, 95)
	w_class = WEIGHT_CLASS_NORMAL
	pickup_sound = /datum/sound_effect/bowl_pickup
	drop_sound = /datum/sound_effect/bowl_drop

/obj/item/reagent_containers/cup/icing_bag
	name = "icing bag"
	desc = "Hold it steady now..."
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
	desc = "Thirteen steel cookie cutters and a reusable icing bag. Good luck getting them all back in the box!"
	/// Cutter types already on the worktop beside a mapped kit.
	var/list/laid_out

/obj/item/storage/box/cookie_cutters/Initialize(mapload)
	. = ..()
	atom_storage.max_slots = 14
	atom_storage.max_total_storage = 14
	atom_storage.set_holdable(list(/obj/item/kitchen/cookie_cutter, /obj/item/reagent_containers/cup/icing_bag))

/obj/item/storage/box/cookie_cutters/PopulateContents()
	for(var/tool_type in subtypesof(/obj/item/kitchen/cookie_cutter))
		if(tool_type in laid_out)
			continue
		new tool_type(src)
	new /obj/item/reagent_containers/cup/icing_bag(src)

/obj/item/food/cookie_dough
	name = "sugar cookie dough"
	desc = "Roll it out on a table. Try to leave enough for a cookie."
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
	/// Every press can use a different cutter.
	var/cuts_left = 6

/obj/item/food/rolled_cookie_dough/gingerbread
	name = "rolled gingerbread dough"
	icon_state = "gingerbread_dough"
	tastes = /obj/item/food/cookie_dough/gingerbread::tastes
	result_type = /obj/item/food/cookie_cutout/gingerbread

/obj/item/food/rolled_cookie_dough/examine(mob/user)
	. = ..()
	. += span_notice("There's enough dough for [cuts_left] more cookie[cuts_left == 1 ? "" : "s"].")

/obj/item/food/rolled_cookie_dough/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/kitchen/cookie_cutter))
		return ..()
	if(!tool.use_tool(src, user, 1 SECONDS, volume = 50))
		return ITEM_INTERACT_BLOCKING

	// Edible processing copies a proportional share. Debit that share only after a successful press.
	var/obj/item/food/cookie_cutout/cutout = new result_type(drop_location())
	cutout.OnCreatedFromProcessing(user, tool, list(TOOL_PROCESSING_AMOUNT = cuts_left), src)
	cutout.set_custom_materials(custom_materials, 1 / cuts_left)
	cutout.pixel_x = pixel_x + rand(-8, 8)
	cutout.pixel_y = pixel_y + rand(-8, 8)
	SEND_SIGNAL(src, COMSIG_ATOM_PROCESSED, user, tool, list(cutout))
	reagents.remove_all(reagents.total_volume / cuts_left)
	reagents.maximum_volume -= reagents.maximum_volume / cuts_left
	cuts_left--
	if(!cuts_left)
		qdel(src)
	else
		if(custom_materials)
			set_custom_materials(custom_materials, cuts_left / (cuts_left + 1))
		balloon_alert(user, "[cuts_left] left!")
	return ITEM_INTERACT_SUCCESS

/obj/item/food/cookie_cutout
	name = "unbaked sugar cookie"
	desc = "Soft and a little floury."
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
	/// Preserve the cutter shape through both kinds of icing.
	var/shape = "tree"
	var/iced = FALSE
	/// The finished layer doubles as the next draft's starting image. It lives only on this cookie.
	var/icon/icing_overlay
	/// Only one cook can decorate this cookie at a time. Closing drops the draft and history.
	var/datum/sprite_editor_workspace/custom_sprite/icing/icing_editor

/obj/item/food/cookie/christmas/gingerbread
	name = "gingerbread cookie"
	base_icon_state = "gingerbreadcookie"
	icon_state = "gingerbreadcookie_plain_tree"
	tastes = list("gingerbread" = 1)

/obj/item/food/cookie/christmas/item_interaction(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/reagent_containers/cup/icing_bag))
		return ..()
	if(icing_editor)
		balloon_alert(user, "being decorated!")
		return ITEM_INTERACT_BLOCKING
	if(!can_ice(user, tool))
		return ITEM_INTERACT_BLOCKING
	icon_state = "[base_icon_state]_[shape]"
	if(icon_state == "gingerbreadcookie_gingerbread_man")
		icon_state = "gingerbread_man"
	apply_icing(user, tool)
	return ITEM_INTERACT_SUCCESS

/// Recheck both containers at Finish. A cook can empty the bag or dunk the cookie while drawing.
/obj/item/food/cookie/christmas/proc/can_ice(mob/living/user, obj/item/reagent_containers/cup/icing_bag/bag)
	if(iced)
		balloon_alert(user, "already iced!")
		return FALSE
	// The holder rounds its free space to hundredths when topping up a partial bag.
	if(round(bag.reagents.get_reagent_amount(/datum/reagent/consumable/icing), CHEMICAL_VOLUME_ROUNDING) < 2)
		balloon_alert(user, "need 2 units of icing!")
		return FALSE
	if(reagents.maximum_volume - reagents.total_volume < 2)
		balloon_alert(user, "cookie is full!")
		return FALSE
	return TRUE

/obj/item/food/cookie/christmas/proc/apply_icing(mob/living/user, obj/item/reagent_containers/cup/icing_bag/bag)
	bag.reagents.trans_to(src, 2, target_id = /datum/reagent/consumable/icing, transferred_by = user)
	iced = TRUE
	name = "iced [name]"
	desc = "Someone's put a lot of work into icing this. You almost feel bad eating it."

/obj/item/food/cookie/christmas/update_overlays()
	. = ..()
	if(icing_overlay)
		. += mutable_appearance(icing_overlay)

/obj/item/food/cookie/christmas/item_interaction_secondary(mob/living/user, obj/item/tool, list/modifiers)
	if(!istype(tool, /obj/item/reagent_containers/cup/icing_bag))
		return ..()
	if(icing_editor)
		balloon_alert(user, "being decorated!")
		return ITEM_INTERACT_BLOCKING
	if(!icing_overlay && !can_ice(user, tool))
		return ITEM_INTERACT_BLOCKING
	icing_editor = new(src, tool)
	var/datum/tgui/ui = new(user, src, "CookieIcing", "Cookie icing")
	ui.set_autoupdate(FALSE)
	if(!ui.open())
		QDEL_NULL(icing_editor)
		qdel(ui)
		return ITEM_INTERACT_BLOCKING
	return ITEM_INTERACT_SUCCESS

/// A single transparent layer over the baked sprite. No graffiti sessions, library or autosave.
/datum/sprite_editor_workspace/custom_sprite/icing
	dirs = 1
	/// The bag used to start the draft must still be in hand to finish it.
	var/obj/item/reagent_containers/cup/icing_bag/bag
	/// The cookie's sprite and mask are immutable, even while icing is erased.
	var/list/look

/datum/sprite_editor_workspace/custom_sprite/icing/New(obj/item/food/cookie/christmas/cookie, obj/item/reagent_containers/cup/icing_bag/bag)
	src.bag = bag
	look = graffiti_sprite_look(cookie.icon, cookie.icon_state)
	..(null, null, look["bounds"], look["mask"])
	tool_flags &= ~SPRITE_EDITOR_TOOL_SELECT
	if(cookie.icing_overlay)
		var/list/frame = get_first_layer_pixel_data()
		fill_grid_from_icon(frame, cookie.icing_overlay)
		for(var/list/row as anything in frame)
			for(var/x in 1 to width)
				row[x] ||= "#00000000"
		update_edited_direction("2")
		pixels_changed()

/// Allow every RGB colour. Require the brush's explicit alpha byte so e.g. red never ends in a false "00" alpha.
/datum/sprite_editor_workspace/custom_sprite/icing/validate_palette_color(datum/source, color)
	if(length(color) != 9)
		return COLOR_IS_INVALID

/// Keep room for every cookie pixel and transparency. Rebuild only after at least 64 colours are unused.
/datum/sprite_editor_workspace/custom_sprite/icing/canvas_ui_data()
	var/paintable = width * height - length(look["outside"])
	if(length(canvas_palette) > paintable + 64)
		canvas_palette = null
	return ..()

/// Paint straight onto a transparent icon, without the saved sprite format's 63-colour limit.
/datum/sprite_editor_workspace/custom_sprite/icing/proc/icing_icon()
	var/icon/paint = graffiti_blank_icon(width)
	var/list/frame = get_first_layer_pixel_data()
	for(var/y in 1 to height)
		var/list/row = frame[y]
		var/icon_y = height + 1 - y
		for(var/x in 1 to width)
			if(row[x] != "#00000000")
				paint.DrawBox(row[x], x, icon_y, x, icon_y)
	return paint

/datum/sprite_editor_workspace/custom_sprite/icing/stroke_mask_slots()
	return look["mask_bits"]

/// Compact strokes were clipped while decoding. Point lists still need the usual bounds check.
/datum/sprite_editor_workspace/custom_sprite/icing/all_points_allowed(direction)
	return mask_stroke && stroke_mask_slots()

/obj/item/food/cookie/christmas/ui_status(mob/user, datum/ui_state/state)
	if(QDELETED(icing_editor?.bag) || !user.is_holding(icing_editor.bag) || !user.Adjacent(src))
		return UI_CLOSE
	return ..() == UI_INTERACTIVE ? UI_INTERACTIVE : UI_CLOSE

/obj/item/food/cookie/christmas/ui_interact(mob/user, datum/tgui/ui)
	SStgui.try_update_ui(user, src, ui)

/obj/item/food/cookie/christmas/ui_static_data(mob/user)
	return list(
		"cookie" = icing_editor.look["art"],
		"drawMask" = icing_editor.draw_mask["2"],
		"toolFlags" = icing_editor.tool_flags,
		"sprite" = list(
			"width" = icing_editor.width,
			"height" = icing_editor.height,
			"dirs" = icing_editor.dirs,
			"backdrop" = icing_editor.backdrop,
			"compactStrokes" = TRUE,
		),
	)

/obj/item/food/cookie/christmas/ui_data(mob/user)
	// The buttons display only the next undo and redo. The workspace keeps the full history.
	var/list/undo = icing_editor.undo_names
	var/list/redo = icing_editor.redo_names
	return list(
		"undoStack" = undo.Copy(max(1, length(undo))),
		"redoStack" = redo.Copy(max(1, length(redo))),
		"canvas" = icing_editor.canvas_ui_data(),
	)

/obj/item/food/cookie/christmas/ui_close(mob/user)
	QDEL_NULL(icing_editor)
	return ..()

/obj/item/food/cookie/christmas/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || !icing_editor)
		return
	var/mob/living/user = ui.user
	switch(action)
		if("spriteEditorCommand")
			switch(params["command"])
				if("transaction")
					return icing_editor.new_transaction(params["transaction"])
				if("undo")
					icing_editor.undo()
				if("redo")
					icing_editor.redo()
			return TRUE
		if("cancel")
			ui.close()
		if("finish")
			// The action can wait in the verb queue after tgui checked the cook's reach.
			if(ui_status(user, ui.state) != UI_INTERACTIVE)
				ui.close()
				return
			// A touch-up can erase the last dot. Keep the clear layer so the portion stays paid for.
			if(!icing_overlay)
				if(!icing_editor.layer_painted(1))
					balloon_alert(user, "add some icing first!")
					return
				if(!can_ice(user, icing_editor.bag))
					return
				apply_icing(user, icing_editor.bag)
			icing_overlay = icing_editor.icing_icon()
			update_appearance(UPDATE_OVERLAYS)
			ui.close()
