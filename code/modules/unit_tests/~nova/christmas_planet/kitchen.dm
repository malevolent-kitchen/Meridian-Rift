/// Check the pizza supplies and make French toast in the Baking Lodge.
/datum/unit_test/christmas_kitchen/Run()
	var/datum/turf_reservation/reservation = SSmapping.lazy_load_template(/datum/lazy_template/christmas_planet::key)
	var/turf/start = reservation.bottom_left_turfs[1]
	var/turf/counter = locate(start.x + 6, start.y + 28, start.z)
	var/obj/item/food/bread/plain/loaf = locate() in counter
	var/obj/item/knife/kitchen/knife = locate() in get_step(counter, NORTH)
	TEST_ASSERT(loaf && knife && (locate(/obj/structure/table) in counter), "The kitchen needs bread, a knife and a cutting surface.")
	var/obj/machinery/griddle/stone/griddle = locate() in locate(start.x + 13, start.y + 36, start.z)
	TEST_ASSERT_NOTNULL(griddle, "Missing the stone griddle.")
	TEST_ASSERT(locate(/obj/machinery/cauldron) in get_step(counter, SOUTH), "Missing the stone cauldron by the bread counter.")
	var/obj/machinery/oven/primitive/oven = locate() in get_step(griddle, WEST)
	var/obj/structure/sink/kitchen/sink = locate() in locate(start.x + 10, start.y + 36, start.z)
	TEST_ASSERT(oven?.used_tray && sink?.reagents.has_reagent(/datum/reagent/water), "The oven needs a tray and the sink needs water.")
	var/obj/structure/table/wood/baking_lodge/cabinet = locate() in get_turf(sink)
	TEST_ASSERT_NOTNULL(cabinet, "The sink needs a cabinet.")

	var/turf/dairy = locate(start.x + 6, start.y + 34, start.z)
	var/obj/structure/closet/secure_closet/freezer/fridge/fridge = locate() in dairy
	var/mob/living/carbon/human/cook = allocate(/mob/living/carbon/human/consistent, get_step(dairy, EAST))
	TEST_ASSERT(fridge?.open(cook, special_effects = FALSE), "A guest could not open the fridge.")
	var/obj/item/reagent_containers/condiment/milk/milk = locate() in dairy
	var/obj/item/storage/fancy/egg_box/carton = locate() in dairy
	fridge.close(cook)
	TEST_ASSERT(milk?.reagents.has_reagent(/datum/reagent/consumable/milk, 5) && length(carton?.contents) >= 2, "Missing milk or eggs for French toast.")
	var/obj/structure/closet/secure_closet/freezer/meat/meat_fridge = locate() in get_step(dairy, SOUTH)
	TEST_ASSERT(meat_fridge && count_by_type(meat_fridge.contents, /obj/item/food/pizzaslice/margherita) == 4, "The meat fridge needs four slices of pizza.")

	cook.forceMove(get_step(sink, SOUTH))
	var/obj/item/kitchen/spoon/spoon = allocate(/obj/item/kitchen/spoon)
	cook.put_in_hands(spoon)
	spoon.melee_attack_chain(cook, cabinet)
	TEST_ASSERT_EQUAL(spoon.loc, get_turf(cabinet), "The worktop should still accept items.")
	cook.put_in_hands(spoon)
	spoon.melee_attack_chain(cook, cabinet, list(RIGHT_CLICK = "1"))
	TEST_ASSERT_EQUAL(spoon.loc, cabinet, "Right-click should store items in the cabinet.")

	cook.forceMove(get_step(counter, NORTHEAST))
	var/datum/component/personal_crafting/crafting = cook.GetComponent(__IMPLIED_TYPE__)
	var/datum/crafting_recipe/food/pizza/margherita/pizza = locate() in GLOB.cooking_recipes
	TEST_ASSERT(pizza && crafting.check_contents(cook, pizza, crafting.get_surroundings(cook, pizza.blacklist)), "A guest by the knife should have everything in reach for a Margherita pizza.")

	// The lazy template is shared. Take test portions matching the stock so another run still has breakfast.
	var/obj/item/food/bread/plain/portion = allocate(loaf.type, counter)
	knife.melee_attack_chain(cook, portion)
	for(var/obj/item/food/breadslice/plain/slice in counter)
		allocated += slice
	TEST_ASSERT(locate(/obj/item/food/breadslice/plain) in counter, "The kitchen knife could not slice the loaf.")
	allocate(milk.type, counter)
	for(var/i in 1 to 2)
		var/obj/item/food/egg/egg = carton.contents[i]
		TEST_ASSERT(istype(egg), "The carton did not contain eggs.")
		allocate(egg.type, counter)
	var/datum/crafting_recipe/food/frenchtoast/recipe = locate() in GLOB.cooking_recipes
	var/obj/item/food/raw_frenchtoast/raw = crafting.construct_item(cook, recipe)
	TEST_ASSERT(istype(raw), "Could not prepare raw French toast from the kitchen supplies.")
	allocated += raw

	cook.put_in_hands(raw)
	cook.forceMove(get_step(griddle, SOUTH))
	griddle.attack_hand(cook)
	TEST_ASSERT(griddle.on, "A guest could not turn on the griddle.")
	raw.melee_attack_chain(cook, griddle, list(ICON_X = "16", ICON_Y = "16"))
	griddle.process(30)
	griddle.attack_hand(cook)
	var/obj/item/food/frenchtoast/toast = locate() in griddle
	TEST_ASSERT_NOTNULL(toast, "The griddle failed to cook French toast.")
	allocated += toast

/// Exercise both doughs and every cutter through the same interactions used in the kitchen.
/datum/unit_test/christmas_cookies/Run()
	var/turf/counter = run_loc_floor_bottom_left
	allocate(/obj/structure/table, counter)
	var/mob/living/carbon/human/cook = allocate(/mob/living/carbon/human/consistent, get_step(counter, NORTH))
	var/obj/item/kitchen/rollingpin/pin = allocate(/obj/item/kitchen/rollingpin, counter)
	pin.toolspeed = 0
	var/obj/machinery/oven/oven = allocate(/obj/machinery/oven, get_step(counter, EAST))
	var/obj/item/plate/oven_tray/tray = allocate(/obj/item/plate/oven_tray, oven)
	oven.add_tray_to_oven(tray)
	var/obj/item/storage/box/cookie_cutters/kit = allocate(/obj/item/storage/box/cookie_cutters, counter)
	var/obj/item/reagent_containers/cup/icing_bag/bag = locate() in kit
	TEST_ASSERT_NOTNULL(bag, "Missing icing bag.")
	bag.forceMove(counter)
	allocated += bag
	var/obj/item/reagent_containers/cup/mixing_bowl/bowl = allocate(/obj/item/reagent_containers/cup/mixing_bowl, counter)
	TEST_ASSERT_EQUAL(length(kit.contents), 13, "Missing cookie cutters.")
	var/list/states = icon_states('modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi')
	var/list/seen = list()
	var/obj/item/kitchen/cookie_cutter/star/star = locate() in kit
	star.toolspeed = 0
	for(var/food_type in typesof(/obj/item/food/cookie_dough))
		for(var/obj/item/kitchen/cookie_cutter/cutter in kit)
			TEST_ASSERT(length(cutter.GetComponents(/datum/component/clickbox)), "The open center of [cutter] is hard to click.")
			var/obj/item/food/cookie_dough/dough = allocate(food_type, counter)
			TEST_ASSERT(IS_EDIBLE(dough) && (dough.icon_state in states), "Invalid [dough].")
			pin.melee_attack_chain(cook, dough)
			var/obj/item/food/rolled_cookie_dough/sheet = locate() in counter
			TEST_ASSERT(sheet && IS_EDIBLE(sheet) && (sheet.icon_state in states), "Could not roll [food_type].")
			var/sheet_volume = sheet.reagents.total_volume
			cutter.toolspeed = 0
			var/obj/item/food/cookie_cutout/raw
			for(var/i in 1 to 6)
				var/obj/item/kitchen/cookie_cutter/tool = i == 1 ? cutter : star
				tool.melee_attack_chain(cook, sheet)
				var/obj/item/food/cookie_cutout/cutout = locate() in counter
				TEST_ASSERT(cutout && IS_EDIBLE(cutout) && (cutout.icon_state in states), "Invalid cutout for [tool].")
				TEST_ASSERT_EQUAL("cookie_cutter_[cutout.shape]", tool.icon_state, "The dough kept the previous cutter's shape.")
				TEST_ASSERT_EQUAL(cutout.reagents.total_volume, 3, "The size of a single cookie changed.")
				if(i == 1)
					raw = cutout
					raw.forceMove(cook)
				else
					TEST_ASSERT_EQUAL(cutout.reagents.maximum_volume, raw.reagents.maximum_volume, "Later cutouts held more than the first.")
					qdel(cutout)
				TEST_ASSERT_NULL(locate(/obj/item/food/cookie_cutout) in counter, "A single press produced extra cookies.")
				if(i < 6)
					TEST_ASSERT(!QDELETED(sheet) && sheet.reagents.total_volume == sheet_volume - 3 * i, "Incorrect remaining dough after [i] cuts.")
			TEST_ASSERT(QDELETED(sheet), "An empty sheet survived the sixth cut.")
			raw.forceMove(counter)
			var/portion = raw.reagents.total_volume
			oven.attack_hand(cook)
			raw.melee_attack_chain(cook, tray, list(ICON_X = "16", ICON_Y = "16"))
			oven.attack_hand(cook)
			oven.process(20)
			var/obj/item/food/cookie/christmas/cookie = locate() in tray
			TEST_ASSERT(cookie && IS_EDIBLE(cookie) && (cookie.icon_state in states), "Could not bake [food_type] with [cutter].")
			TEST_ASSERT_EQUAL(cookie.reagents.total_volume, portion + 3, "Baking should enrich each cookie without losing the dough.")
			cookie.forceMove(counter)
			var/plain = cookie.icon_state
			if(length(seen) == 0 || length(seen) == 20)
				TEST_ASSERT_EQUAL(bag.reagents.total_volume, 0, "A full bag should cover twenty cookies.")
				bag.melee_attack_chain(cook, cookie)
				TEST_ASSERT_EQUAL(cookie.icon_state, plain, "An empty bag decorated a cookie.")
				for(var/i in 1 to 4)
					bowl.reagents.clear_reagents()
					bowl.reagents.add_reagent(/datum/reagent/consumable/sugar, 10)
					var/obj/item/food/egg/egg = allocate(/obj/item/food/egg, counter)
					egg.melee_attack_chain(cook, bowl)
					bowl.reagents.add_reagent(/datum/reagent/consumable/lemonjuice, 1)
					TEST_ASSERT(bowl.reagents.has_reagent(/datum/reagent/consumable/icing, 12), "One egg should ice at least one sheet.")
					bag.melee_attack_chain(cook, bowl, list(RIGHT_CLICK = TRUE))
					TEST_ASSERT(bowl.reagents.has_reagent(/datum/reagent/consumable/eggyolk, 2), "Filling the bag transferred the yolk.")
				TEST_ASSERT_EQUAL(bag.reagents.total_volume, 40, "Could not fill the icing bag.")
			var/amount = bag.reagents.total_volume
			bag.melee_attack_chain(cook, cookie)
			TEST_ASSERT(cookie.icon_state != plain && (cookie.icon_state in states), "Missing decoration on [cookie].")
			TEST_ASSERT_EQUAL(round(cookie.reagents.get_reagent_amount(/datum/reagent/consumable/icing), CHEMICAL_VOLUME_ROUNDING), 2, "No icing on [cookie].")
			TEST_ASSERT_EQUAL(cookie.shape, replacetext(cutter.icon_state, "cookie_cutter_", ""), "Icing changed the cutter shape.")
			seen |= cookie.icon_state
			bag.melee_attack_chain(cook, cookie)
			TEST_ASSERT_EQUAL(bag.reagents.total_volume, amount - 2, "Double icing consumed more than one portion.")
			qdel(cookie)
	TEST_ASSERT_EQUAL(length(seen), 26, "Two shapes or flavours share a decoration.")

/// Right-click starts a draft. Only a finished decoration should spend icing.
/datum/unit_test/christmas_icing/Run()
	var/turf/counter = run_loc_floor_bottom_left
	var/mob/living/carbon/human/cook = allocate(/mob/living/carbon/human/consistent, get_step(counter, NORTH))
	ADD_TRAIT(cook, TRAIT_PRESERVE_UI_WITHOUT_CLIENT, TRAIT_SOURCE_UNIT_TESTS)
	var/obj/item/food/cookie/christmas/cookie = allocate(/obj/item/food/cookie/christmas, counter)
	var/obj/item/reagent_containers/cup/icing_bag/bag = allocate(/obj/item/reagent_containers/cup/icing_bag)
	cook.put_in_hands(bag)
	bag.reagents.add_reagent(/datum/reagent/consumable/icing, 4)
	bag.melee_attack_chain(cook, cookie, list(RIGHT_CLICK = TRUE))
	TEST_ASSERT_EQUAL(bag.reagents.total_volume, 4, "Opening the editor used icing.")
	TEST_ASSERT_NULL(cookie.icing_editor, "A failed window open left the cookie locked.")

	// The test cook has no client. Drive the same draft and UI actions as an open window.
	var/datum/tgui/ui = allocate(/datum/tgui, cook, cookie, "CookieIcing")
	cookie.icing_editor = new(cookie, bag)
	var/list/frame = cookie.icing_editor.get_first_layer_pixel_data()
	var/list/stroke = list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "#ffffffff", "points" = list(list(15, 15), list(0, 0)))
	cookie.ui_act("spriteEditorCommand", list("command" = "transaction", "transaction" = stroke), ui)
	TEST_ASSERT_EQUAL(frame[16][16], "#ffffffff", "A stroke missed the tree.")
	TEST_ASSERT_EQUAL(frame[1][1], "#00000000", "A stroke escaped the cookie.")
	var/list/erase = list("type" = "eraser", "layer" = 1, "dir" = "2", "points" = list(list(15, 15)))
	cookie.ui_act("spriteEditorCommand", list("command" = "transaction", "transaction" = erase.Copy()), ui)
	TEST_ASSERT_EQUAL(frame[16][16], "#00000000", "The eraser left icing behind.")
	cookie.ui_act("spriteEditorCommand", list("command" = "undo"), ui)
	TEST_ASSERT_EQUAL(frame[16][16], "#ffffffff", "Undo didn't restore the icing.")
	cookie.ui_act("spriteEditorCommand", list("command" = "redo"), ui)
	TEST_ASSERT_EQUAL(frame[16][16], "#00000000", "Redo didn't erase the icing.")
	cookie.ui_act("finish", list(), ui)
	TEST_ASSERT_EQUAL(bag.reagents.total_volume, 4, "An empty drawing cost icing.")

	// Compact strokes use a separate path. Try to cover the entire tile with one.
	var/full = "[repeat_string(170, copytext(CUSTOM_SPRITE_INDEX_ALPHABET, 64, 65))][copytext(CUSTOM_SPRITE_INDEX_ALPHABET, 16, 17)]"
	var/list/paint = list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "#e63946ff", "mask" = full)
	cookie.ui_act("spriteEditorCommand", list("command" = "transaction", "transaction" = paint), ui)
	TEST_ASSERT_EQUAL(frame[16][16], "#e63946ff", "Compact strokes didn't reach the tree.")
	TEST_ASSERT_EQUAL(frame[1][1], "#00000000", "A compact stroke painted outside the cookie.")
	cookie.ui_act("spriteEditorCommand", list("command" = "undo"), ui)

	var/plain = cookie.icon_state
	var/list/fill = list("type" = "bucket", "layer" = 1, "dir" = "2", "color" = "#ffffffff", "point" = list(15, 15))
	cookie.ui_act("spriteEditorCommand", list("command" = "transaction", "transaction" = fill), ui)
	bag.melee_attack_chain(cook, cookie)
	TEST_ASSERT_EQUAL(cookie.icon_state, plain, "Preset icing overwrote an open draft.")
	cookie.ui_act("finish", list(), ui)
	TEST_ASSERT_EQUAL(bag.reagents.total_volume, 2, "Finishing didn't charge exactly one portion.")
	TEST_ASSERT_EQUAL(cookie.reagents.get_reagent_amount(/datum/reagent/consumable/icing), 2, "Icing didn't reach the cookie.")
	TEST_ASSERT_EQUAL(cookie.icon_state, plain, "Custom icing replaced the plain sprite.")
	var/icon/base = icon(cookie.icon, plain)
	for(var/y in 1 to 32)
		for(var/x in 1 to 32)
			TEST_ASSERT_EQUAL(!!cookie.icing_overlay.GetPixel(x, y), !!base.GetPixel(x, y), "Fill missed the tree or crossed its edge at [x], [y].")

	cookie.ui_close(cook)
	ui = allocate(/datum/tgui, cook, cookie, "CookieIcing")
	cookie.icing_editor = new(cookie, bag)
	frame = cookie.icing_editor.get_first_layer_pixel_data()
	TEST_ASSERT_EQUAL(frame[16][16], "#ffffffff", "Reopening lost the design.")
	cookie.ui_act("spriteEditorCommand", list("command" = "transaction", "transaction" = erase.Copy()), ui)
	cookie.ui_act("finish", list(), ui)
	TEST_ASSERT_NULL(cookie.icing_overlay.GetPixel(16, 17), "A touch-up didn't remove the original icing.")
	TEST_ASSERT_EQUAL(bag.reagents.total_volume, 2, "A touch-up used a second portion.")
	cookie.ui_close(cook)

	ui = allocate(/datum/tgui, cook, cookie, "CookieIcing")
	cookie.icing_editor = new(cookie, bag)
	cookie.ui_act("spriteEditorCommand", list("command" = "transaction", "transaction" = paint), ui)
	cook.dropItemToGround(bag)
	cookie.ui_act("finish", list(), ui)
	TEST_ASSERT_NULL(cookie.icing_overlay.GetPixel(16, 17), "A queued Finish painted after the cook dropped the bag.")
	cookie.ui_close(cook)

/// The cookie stores its own pixels, so a cook can mix more colours than a saved sprite supports.
/datum/unit_test/christmas_icing_colors/Run()
	var/turf/counter = run_loc_floor_bottom_left
	var/mob/living/carbon/human/cook = allocate(/mob/living/carbon/human/consistent, get_step(counter, NORTH))
	ADD_TRAIT(cook, TRAIT_PRESERVE_UI_WITHOUT_CLIENT, TRAIT_SOURCE_UNIT_TESTS)
	var/obj/item/food/cookie/christmas/cookie = allocate(/obj/item/food/cookie/christmas, counter)
	var/obj/item/reagent_containers/cup/icing_bag/bag = allocate(/obj/item/reagent_containers/cup/icing_bag)
	cook.put_in_hands(bag)
	bag.reagents.add_reagent(/datum/reagent/consumable/icing, 2)
	var/datum/tgui/ui = allocate(/datum/tgui, cook, cookie, "CookieIcing")
	cookie.icing_editor = new(cookie, bag)
	var/icon/base = icon(cookie.icon, cookie.icon_state)
	var/list/painted = list()
	for(var/y in 1 to 32)
		for(var/x in 1 to 32)
			if(!base.GetPixel(x, y))
				continue
			var/color = rgb(x, y, 123)
			var/list/point = list(x - 1, 32 - y)
			TEST_ASSERT(cookie.icing_editor.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "[color]ff", "points" = list(point))), "Custom colour [color] was refused.")
			painted[color] = point
	TEST_ASSERT(length(painted) > CUSTOM_SPRITE_MAX_COLORS, "This cookie no longer exercises the saved sprite colour limit.")
	var/list/opening = cookie.ui_static_data(cook)
	TEST_ASSERT_EQUAL(opening["toolFlags"], cookie.icing_editor.tool_flags, "Missing icing tools on open.")
	TEST_ASSERT_EQUAL(opening["sprite"]["width"], base.Width(), "The cookie's canvas dimensions changed.")
	cookie.icing_editor.undo(2)
	var/list/reply = cookie.ui_data(cook)
	TEST_ASSERT_EQUAL(length(reply["undoStack"]), 1, "Sent older undo labels.")
	TEST_ASSERT_EQUAL(length(reply["redoStack"]), 1, "Sent older redo labels.")
	TEST_ASSERT_NULL(reply["sprite"], "An edit resent the sprite settings.")
	TEST_ASSERT_NULL(reply["toolFlags"], "An edit resent the tools.")
	cookie.icing_editor.redo(2)
	reply = cookie.ui_data(cook)
	TEST_ASSERT_EQUAL(length(reply["redoStack"]), 0, "A stale redo label survived.")
	var/list/canvas = reply["canvas"]
	TEST_ASSERT_EQUAL(length(canvas["palette"]), length(painted) + 1, "The canvas lost custom colours or transparency.")
	// Simulate a long session. Reclaim old colours well before an entire tile's worth accumulates.
	cookie.icing_editor.canvas_palette.len = length(painted) + 128
	canvas = cookie.icing_editor.canvas_ui_data()
	TEST_ASSERT_EQUAL(length(canvas["palette"]), length(painted) + 1, "Unused colours accumulated in the canvas payload.")
	cookie.ui_act("finish", list(), ui)
	cookie.ui_close(cook)
	TEST_ASSERT_NOTNULL(cookie.icing_overlay, "Failed to finish a multicoloured cookie.")
	cookie.icing_editor = new(cookie, bag)
	var/list/frame = cookie.icing_editor.get_first_layer_pixel_data()
	var/list/points = list()
	for(var/color, point in painted)
		points += list(point)
		TEST_ASSERT_EQUAL(LOWER_TEXT(frame[point[2] + 1][point[1] + 1]), LOWER_TEXT("[color]ff"), "Reopening changed [color].")
	TEST_ASSERT_EQUAL(frame[1][1], "#00000000", "A clear pixel lost its transparency.")
	TEST_ASSERT(!cookie.icing_editor.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "#abcdef55", "points" = list(list(15, 15)))), "A translucent custom colour bypassed the opaque brush.")
	TEST_ASSERT(!cookie.icing_editor.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "#ff0000", "points" = list(list(15, 15)))), "A missing alpha byte could be mistaken for transparency.")
	cookie.icing_editor.new_transaction(list("type" = "eraser", "layer" = 1, "dir" = "2", "points" = points))
	ui = allocate(/datum/tgui, cook, cookie, "CookieIcing")
	cookie.ui_act("finish", list(), ui)
	TEST_ASSERT_NULL(cookie.icing_overlay.GetPixel(16, 17), "A touch-up couldn't erase the last of the icing.")
	cookie.ui_close(cook)

/datum/unit_test/christmas_pantry
	/// Test humans complete timed actions instantly, so observe the start signal.
	var/searches = 0

/// Check the counters and harvest from copies so the shared village stays stocked.
/datum/unit_test/christmas_pantry/Run()
	var/datum/turf_reservation/reservation = SSmapping.lazy_load_template(/datum/lazy_template/christmas_planet::key)
	var/turf/start = reservation.bottom_left_turfs[1]
	var/list/supplies = list()
	var/free_tables = 0
	for(var/turf/tile as anything in reservation.reserved_turfs)
		if(tile.loc.type != /area/christmas_planet/lodge || !(locate(/obj/structure/table) in tile))
			continue
		if(!(locate(/obj/item) in tile))
			free_tables++
		for(var/obj/item/supply in tile)
			supplies[supply.type]++
	TEST_ASSERT(free_tables >= 4, "Leave space for rolling dough and mixing drinks.")
	var/obj/item/storage/box/cookie_cutters/kit = locate() in locate(start.x + 9, start.y + 34, start.z)
	TEST_ASSERT(length(kit?.contents) == 12 && (locate(/obj/item/reagent_containers/cup/icing_bag) in kit), "The open kit needs eleven cutters and the icing bag.")
	var/turf/pastry_counter = get_step(kit, SOUTH)
	var/turf/cutters = get_step(pastry_counter, EAST)
	TEST_ASSERT(locate(/obj/item/reagent_containers/cup/mixing_bowl) in cutters, "Missing the mixing bowl behind the cookie cutters.")
	TEST_ASSERT(locate(/obj/item/kitchen/rollingpin) in pastry_counter, "Missing the rolling pin beside the cutter kit.")
	for(var/shape in list(/obj/item/kitchen/cookie_cutter/star, /obj/item/kitchen/cookie_cutter/gingerbread_man))
		TEST_ASSERT((locate(shape) in cutters) && !(locate(shape) in kit), "[shape] should be unpacked beside the rolling pin.")
	for(var/item_type in list(
		/obj/item/paper/guides/christmas_recipes,
		/obj/item/reagent_containers/cup/icing_bag,
		/obj/item/paper/guides/christmas_cocktails,
		/obj/item/storage/box/cookie_cutters,
		/obj/item/storage/box/drinkingglasses,
		/obj/item/storage/bag/tray,
		/obj/item/reagent_containers/cup/glass/shaker,
		/obj/item/reagent_containers/cup/glass/drinkingglass,
		/obj/item/reagent_containers/cup/mortar,
		/obj/item/pestle,
		/obj/item/reagent_containers/condiment/gingerbread_spice,
		/obj/item/reagent_containers/cup/glass/bottle/vodka,
		/obj/item/reagent_containers/cup/glass/bottle/vermouth,
		/obj/item/reagent_containers/cup/glass/drinkingglass/filled/irish_cream,
		/obj/item/reagent_containers/cup/glass/drinkingglass/filled/vanilla_shake,
		/obj/item/reagent_containers/cup/glass/bottle/wine,
		/obj/item/reagent_containers/cup/glass/bottle/kahlua,
		/obj/item/reagent_containers/cup/glass/bottle/juice/eggnog,
		/obj/item/reagent_containers/cup/glass/bottle/juice/orangejuice,
		/obj/item/reagent_containers/cup/soda_cans/sol_dry,
		/obj/item/reagent_containers/cup/glass/bottle/juice/lemonjuice,
		/obj/item/reagent_containers/cup/glass/bottle/juice/cream,
		/obj/item/reagent_containers/cup/beaker,
		/obj/item/reagent_containers/dropper,
		/obj/item/reagent_containers/condiment/sugar,
		/obj/item/reagent_containers/condiment/flour,
		/obj/item/reagent_containers/condiment/rice,
		/obj/item/food/butter,
		/obj/item/food/chocolatebar,
		/obj/item/food/no_raisin,
		/obj/item/food/grown/citrus/orange,
	))
		TEST_ASSERT(supplies[item_type], "The Baking Lodge is missing [item_type] on its counters.")
	TEST_ASSERT_EQUAL(supplies[/obj/item/reagent_containers/cup/glass/drinkingglass], 4, "Missing empty bar glasses.")
	TEST_ASSERT_EQUAL(supplies[/obj/item/food/butter], 3, "Missing butter.")
	var/turf/counter = run_loc_floor_bottom_left
	var/mob/living/carbon/human/cook = allocate(/mob/living/carbon/human/consistent, get_step(counter, EAST))
	var/list/harvest = list()
	var/found_mushrooms = FALSE
	var/obj/item/reagent_containers/cup/mortar/mortar = allocate(/obj/item/reagent_containers/cup/mortar, counter)
	for(var/turf/tile as anything in block(start, reservation.top_right_turfs[1]))
		var/obj/structure/trash_pile/winter/patch = locate() in tile
		if(!patch)
			continue
		if(istype(patch, /obj/structure/trash_pile/winter/mushrooms))
			found_mushrooms = TRUE
		var/obj/structure/trash_pile/winter/sample = allocate(patch.type, counter)
		searches = 0
		cook.ckey = "christmasforager"
		RegisterSignal(cook, COMSIG_DO_AFTER_BEGAN, PROC_REF(on_timed_search))
		sample.attack_hand(cook)
		var/first_searches = searches
		sample.attack_hand(cook)
		UnregisterSignal(cook, COMSIG_DO_AFTER_BEGAN)
		sample.searchedby[cook.ckey] = world.time - 30 MINUTES + 1
		TEST_ASSERT(!sample.can_search(cook), "[patch] refreshed too early.")
		sample.searchedby[cook.ckey]--
		TEST_ASSERT(sample.can_search(cook), "[patch] did not refresh after 30 minutes.")
		cook.ckey = null
		TEST_ASSERT_EQUAL(first_searches, 1, "The first search of [patch] should start a brief wait.")
		TEST_ASSERT_EQUAL(searches, 1, "An already searched patch started a second wait.")
		TEST_ASSERT(istype(cook.get_active_held_item(), patch.loot_type), "Searching [patch] should fill the active hand first.")
		if(istype(patch, /obj/structure/trash_pile/winter/cranberries))
			TEST_ASSERT(istype(cook.get_inactive_held_item(), patch.loot_type), "The second handful should go in the other hand.")
			TEST_ASSERT(locate(/obj/item/food/cranberries) in counter, "The extra berries should stay on the patch.")
		for(var/obj/item/pickup as anything in cook.get_held_items())
			cook.transferItemToLoc(pickup, counter)
		var/crackers = 0
		for(var/obj/item/toy/xmas_cracker/cracker in counter)
			crackers++
			qdel(cracker)
		TEST_ASSERT(crackers <= 1, "Searching [patch] yielded multiple crackers.")
		var/count = 0
		for(var/obj/item/ingredient in counter)
			if(!istype(ingredient, patch.loot_type))
				continue
			if(istype(ingredient, /obj/item/food))
				TEST_ASSERT(IS_EDIBLE(ingredient), "Searching [patch] yielded inedible food.")
			count++
			harvest[ingredient.type]++
			if(istype(ingredient, /obj/item/food/cranberries) && !mortar.reagents.total_volume)
				cook.put_in_hands(ingredient)
				ingredient.melee_attack_chain(cook, mortar)
				TEST_ASSERT_EQUAL(mortar.grinded, ingredient, "The mortar did not accept the berries.")
				mortar.juice_item(ingredient, cook)
				TEST_ASSERT(mortar.reagents.has_reagent(/datum/reagent/consumable/cranberry_juice, 5), "One handful should make five units of juice.")
			else
				qdel(ingredient)
		if(istype(patch, /obj/structure/trash_pile/winter/nest))
			TEST_ASSERT(count == 1 || count == 2, "A nest should yield one or two eggs.")
			TEST_ASSERT_EQUAL(crackers, 1, "A nest should always yield a Christmas cracker.")
		else
			TEST_ASSERT_EQUAL(count, istype(patch, /obj/structure/trash_pile/winter/cranberries) ? 3 : 1, "Wrong yield from [patch].")
		qdel(sample)
	TEST_ASSERT(harvest[/obj/item/mistletoe] && harvest[/obj/item/food/egg], "Missing mistletoe or nests.")
	TEST_ASSERT(found_mushrooms && harvest[/obj/item/food/grown/mushroom/glowshroom], "Missing mushroom patches or glowing drifts.")
	TEST_ASSERT_EQUAL(harvest[/obj/item/gift], 1, "The overturned sleigh should yield one present.")
	TEST_ASSERT(harvest[/obj/item/food/chestnuts] >= 1 && harvest[/obj/item/food/cranberries] >= 7, "Not enough forage to make every recipe.")

/datum/unit_test/christmas_pantry/proc/on_timed_search()
	SIGNAL_HANDLER
	searches++

/// Bake the three oven dishes and check that the Christmas cakes and loaf serve five.
/datum/unit_test/christmas_baking/Run()
	var/turf/counter = run_loc_floor_bottom_left
	allocate(/obj/structure/table, counter)
	var/mob/living/carbon/human/cook = allocate(/mob/living/carbon/human/consistent, get_step(counter, NORTH))
	var/obj/item/knife/kitchen/knife = allocate(/obj/item/knife/kitchen, counter)
	knife.toolspeed = 0
	var/obj/machinery/oven/primitive/oven = allocate(/obj/machinery/oven/primitive, get_step(counter, EAST))
	var/obj/item/plate/oven_tray/tray = allocate(/obj/item/plate/oven_tray/material/fake_tin, oven)
	oven.add_tray_to_oven(tray)
	oven.attack_hand(cook)
	for(var/food_type in subtypesof(/obj/item/food/christmas_bake))
		var/obj/item/food/raw = allocate(food_type, counter)
		raw.melee_attack_chain(cook, tray, list(ICON_X = "16", ICON_Y = "16"))
		TEST_ASSERT(raw.appearance_flags & RESET_COLOR, "Raw [raw] inherited the tray's tint.")
	oven.attack_hand(cook)
	oven.process(45)
	var/obj/item/food/roast_chestnuts/nuts = locate() in tray
	TEST_ASSERT(nuts, "Chestnuts did not roast.")
	oven.attack_hand(cook)
	tray.forceMove(counter)
	TEST_ASSERT(nuts.appearance_flags & RESET_COLOR, "Baked chestnuts inherited the loose tray's tint.")
	nuts.forceMove(counter)
	TEST_ASSERT_EQUAL(nuts.appearance_flags, initial(nuts.appearance_flags), "The tray left its flags on the food.")
	allocate(/obj/item/food/cake/yule_log, counter)
	for(var/food_type, slice_type in list(
		/obj/item/food/cake/yule_log = /obj/item/food/cakeslice/yule_log,
		/obj/item/food/cake/bundt = /obj/item/food/cakeslice/bundt,
		/obj/item/food/bread/panettone = /obj/item/food/breadslice/panettone,
	))
		var/obj/item/food/whole = locate(food_type) in tray
		if(!whole)
			whole = locate(food_type) in counter
		TEST_ASSERT_NOTNULL(whole, "Missing [food_type].")
		whole.forceMove(counter)
		knife.melee_attack_chain(cook, whole)
		var/count = 0
		for(var/obj/item/food/slice in counter)
			if(slice.type == slice_type)
				count++
				allocated += slice
		TEST_ASSERT_EQUAL(count, 5, "Wrong yield for [food_type].")

/// A bite and a sip grant separate mood events. A splash should grant neither.
/datum/unit_test/christmas_holiday_spirit/Run()
	var/mob/living/carbon/human/guest = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	var/obj/item/food/cookie/christmas/cookie = allocate(/obj/item/food/cookie/christmas)
	var/datum/component/edible/edible = cookie.GetComponent(/datum/component/edible)
	edible.TakeBite(guest, guest)
	TEST_ASSERT(guest.mob_mood.has_mood_of_category("christmas_food"), "The cookie gave no Christmas food mood.")

	var/obj/item/reagent_containers/cup/glass/drinkingglass/glass = allocate(/obj/item/reagent_containers/cup/glass/drinkingglass, guest.loc)
	for(var/recipe_type in list(
		/datum/crafting_recipe/food/reaction/christmas/snowbell_nog,
		/datum/crafting_recipe/food/reaction/sleigh_bell_punch,
		/datum/crafting_recipe/food/reaction/christmas/cranberry_martini,
		/datum/crafting_recipe/food/reaction/christmas/gingerbread_snap,
	))
		var/datum/crafting_recipe/food/guide = locate(recipe_type) in GLOB.cooking_recipes
		TEST_ASSERT_NOTNULL(guide, "Missing [recipe_type] in the cooking guide.")
		var/datum/chemical_reaction/recipe = GLOB.chemical_reactions_list[guide.reaction]
		for(var/ingredient in guide.reqs)
			if(ispath(ingredient, /datum/reagent))
				glass.reagents.add_reagent(ingredient, guide.reqs[ingredient])
		for(var/i in 1 to 10)
			if(!glass.reagents.is_reacting)
				break
			glass.reagents.process(1)
		var/datum/reagent/consumable/ethanol/christmas/drink = glass.reagents.has_reagent(recipe.results[1])
		TEST_ASSERT(istype(drink), "Could not mix [recipe_type].")
		if(drink.garnish_type)
			drink.expose_mob(guest, INGEST, 5)
			TEST_ASSERT(!guest.mob_mood.has_mood_of_category("holiday_spirit"), "Unfinished [drink] gave holiday spirit.")
			TEST_ASSERT_EQUAL(guide.reqs[drink.garnish_type], 1, "The guide should call for one garnish.")
			var/amount = drink.volume
			if(guide.reaction == /datum/chemical_reaction/drink/gingerbread_snap)
				TEST_ASSERT_EQUAL(drink.garnish_type, /obj/item/food/cookie/christmas/gingerbread, "The Snap needs a baked gingerbread cookie.")
				for(var/food_type in list(/obj/item/food/cookie/christmas, /obj/item/food/cookie_cutout/gingerbread, /obj/item/food/cranberries))
					var/obj/item/food/wrong = allocate(food_type, guest.loc)
					wrong.melee_attack_chain(guest, glass)
					TEST_ASSERT(!QDELETED(wrong) && glass.reagents.has_reagent(drink.type, amount), "[food_type] changed the Snap.")
			var/obj/item/food/garnish = allocate(drink.garnish_type, guest.loc)
			garnish.melee_attack_chain(guest, glass)
			drink = glass.reagents.has_reagent(guide.result, amount)
			TEST_ASSERT(QDELETED(garnish) && drink, "Could not garnish [recipe_type].")
		TEST_ASSERT_EQUAL(glass.name, drink.name, "Wrong glass for [recipe_type].")
		drink.expose_mob(guest, TOUCH, 5)
		TEST_ASSERT(!guest.mob_mood.has_mood_of_category("holiday_spirit"), "A splash of [drink] granted holiday spirit.")
		glass.reagents.trans_to(guest, 5, methods = INGEST)
		TEST_ASSERT(guest.mob_mood.has_mood_of_category("holiday_spirit") && guest.mob_mood.has_mood_of_category("christmas_food"), "A sip of [drink] should complement the food mood.")
		guest.clear_mood_event("holiday_spirit")
		glass.reagents.clear_reagents()

	glass.reagents.add_reagent(/datum/reagent/consumable/ethanol/christmas/snowbell_nog/mix, 5)
	glass.reagents.add_reagent(/datum/reagent/consumable/ethanol/christmas/cranberry_martini/mix, 5)
	var/obj/item/food/cranberries/berries = allocate(/obj/item/food/cranberries, guest.loc)
	berries.melee_attack_chain(guest, glass)
	TEST_ASSERT(QDELETED(berries) && glass.reagents.has_reagent(/datum/reagent/consumable/ethanol/christmas/snowbell_nog, 5), "The dominant mix missed its garnish.")
	TEST_ASSERT(glass.reagents.has_reagent(/datum/reagent/consumable/ethanol/christmas/cranberry_martini/mix, 5), "One garnish finished two drinks.")
