/datum/unit_test/christmas_cabinet/Run()
	var/obj/structure/table/wood/baking_lodge/cabinet = allocate(__IMPLIED_TYPE__)
	var/mob/living/carbon/human/cook = allocate(/mob/living/carbon/human/consistent, get_step(cabinet, NORTH))
	var/obj/item/kitchen/spoon/spoon = allocate(/obj/item/kitchen/spoon)
	cook.put_in_hands(spoon)
	spoon.melee_attack_chain(cook, cabinet)
	TEST_ASSERT_EQUAL(spoon.loc, get_turf(cabinet), "The worktop should still accept items.")
	cook.put_in_hands(spoon)
	spoon.melee_attack_chain(cook, cabinet, list(RIGHT_CLICK = "1"))
	TEST_ASSERT_EQUAL(spoon.loc, cabinet, "Right-click should store items in the cabinet.")

/datum/unit_test/christmas_dispensers/Run()
	var/mob/living/carbon/human/bartender = allocate(/mob/living/carbon/human/consistent, get_step(run_loc_floor_bottom_left, EAST))
	for(var/machine_type, drink_type in list(
		/obj/machinery/chem_dispenser/drinks/baking_lodge = /datum/reagent/consumable/space_cola,
		/obj/machinery/chem_dispenser/drinks/beer/baking_lodge = /datum/reagent/consumable/ethanol/beer,
	))
		var/obj/machinery/chem_dispenser/drinks/dispenser = allocate(machine_type)
		TEST_ASSERT(!length(dispenser.dispensable_reagents & dispenser.emagged_reagents), "[dispenser] offers restricted reagents.")
		var/obj/item/reagent_containers/cup/glass/drinkingglass/glass = allocate(__IMPLIED_TYPE__)
		bartender.put_in_hands(glass)
		TEST_ASSERT(dispenser.replace_beaker(bartender, glass), "Could not insert a glass into [dispenser].")
		var/datum/tgui/ui = allocate(/datum/tgui, bartender, dispenser, "ChemDispenser")
		var/datum/reagent/drink = GLOB.chemical_reagents_list[drink_type]
		dispenser.ui_act("dispense", list("reagent" = drink.name), ui)
		TEST_ASSERT(glass.reagents.has_reagent(drink_type), "Could not pour [drink.name] from [dispenser].")
		TEST_ASSERT_EQUAL(dispenser.cell.charge, dispenser.cell.maxcharge, "A pour drained [dispenser].")
		qdel(dispenser)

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
	allocate(/obj/item/stack/sheet/cardboard, counter)
	allocate(/obj/item/stack/sheet/iron, counter)
	allocate(/obj/item/stack/sheet/plastic, counter)
	var/datum/component/personal_crafting/crafting = cook.GetComponent(__IMPLIED_TYPE__)
	var/datum/crafting_recipe/cookie_cutters/recipe = locate() in GLOB.crafting_recipes
	var/obj/item/storage/box/cookie_cutters/kit = crafting.construct_item(cook, recipe)
	TEST_ASSERT(istype(kit), "Could not craft the cookie decorating kit.")
	allocated += kit
	var/obj/item/reagent_containers/cup/icing_bag/bag = locate() in kit
	TEST_ASSERT_NOTNULL(bag, "Missing icing bag.")
	bag.forceMove(counter)
	allocated += bag
	var/obj/item/reagent_containers/cup/mixing_bowl/bowl = allocate(/obj/item/reagent_containers/cup/mixing_bowl, counter)
	var/list/cutters = subtypesof(/obj/item/kitchen/cookie_cutter)
	var/list/states = icon_states('modular_aphelion/modules/christmas_planet/icons/christmas_food.dmi')
	var/list/seen = list()
	var/obj/item/kitchen/cookie_cutter/star/star = locate() in kit
	TEST_ASSERT_NOTNULL(star, "Missing star cutter for the second press.")
	star.toolspeed = 0
	for(var/food_type in typesof(/obj/item/food/cookie_dough))
		for(var/cutter_type in cutters)
			var/obj/item/kitchen/cookie_cutter/cutter = locate(cutter_type) in kit
			TEST_ASSERT_NOTNULL(cutter, "The crafted kit is missing [cutter_type].")
			var/obj/item/food/cookie_dough/dough = allocate(food_type, counter)
			TEST_ASSERT(IS_EDIBLE(dough) && (dough.icon_state in states), "Invalid [dough].")
			pin.melee_attack_chain(cook, dough)
			var/obj/item/food/rolled_cookie_dough/sheet = locate() in counter
			TEST_ASSERT(sheet && IS_EDIBLE(sheet) && (sheet.icon_state in states), "Could not roll [food_type].")
			var/portions = sheet.cuts_left
			var/portion = sheet.reagents.total_volume / portions
			cutter.toolspeed = 0
			var/obj/item/food/cookie_cutout/raw
			for(var/i in 1 to portions)
				var/obj/item/kitchen/cookie_cutter/tool = i == 1 ? cutter : star
				tool.melee_attack_chain(cook, sheet)
				var/obj/item/food/cookie_cutout/cutout = locate() in counter
				TEST_ASSERT(cutout && IS_EDIBLE(cutout) && (cutout.icon_state in states), "Invalid cutout for [tool].")
				TEST_ASSERT_EQUAL("cookie_cutter_[cutout.shape]", tool.icon_state, "The dough kept the previous cutter's shape.")
				TEST_ASSERT_EQUAL(cutout.reagents.total_volume, portion, "The dough was divided unevenly.")
				if(i == 1)
					raw = cutout
					raw.forceMove(cook)
				else
					TEST_ASSERT_EQUAL(cutout.reagents.maximum_volume, raw.reagents.maximum_volume, "Later cutouts held more than the first.")
					qdel(cutout)
				TEST_ASSERT_NULL(locate(/obj/item/food/cookie_cutout) in counter, "A single press produced extra cookies.")
				if(i < portions)
					TEST_ASSERT(!QDELETED(sheet) && sheet.reagents.total_volume == portion * (portions - i), "Incorrect remaining dough after [i] cuts.")
			TEST_ASSERT(QDELETED(sheet), "An empty sheet survived the last cut.")
			raw.forceMove(counter)
			oven.attack_hand(cook)
			raw.melee_attack_chain(cook, tray, list(ICON_X = "16", ICON_Y = "16"))
			oven.attack_hand(cook)
			oven.process(20)
			var/obj/item/food/cookie/christmas/cookie = locate() in tray
			TEST_ASSERT(cookie && IS_EDIBLE(cookie) && (cookie.icon_state in states), "Could not bake [food_type] with [cutter].")
			TEST_ASSERT_EQUAL(cookie.reagents.total_volume, portion + 3, "Baking should enrich each cookie without losing the dough.")
			cookie.forceMove(counter)
			var/plain = cookie.icon_state
			if(round(bag.reagents.total_volume, CHEMICAL_VOLUME_ROUNDING) < 2)
				bag.melee_attack_chain(cook, cookie)
				TEST_ASSERT_EQUAL(cookie.icon_state, plain, "A partial portion decorated a cookie.")
				bowl.reagents.clear_reagents()
				bowl.reagents.add_reagent(/datum/reagent/consumable/sugar, 10)
				var/obj/item/food/egg/egg = allocate(/obj/item/food/egg, counter)
				egg.melee_attack_chain(cook, bowl)
				bowl.reagents.add_reagent(/datum/reagent/consumable/lemonjuice, 1)
				TEST_ASSERT(bowl.reagents.has_reagent(/datum/reagent/consumable/icing, 12), "One egg should ice at least one sheet.")
				bag.melee_attack_chain(cook, bowl, list(RIGHT_CLICK = TRUE))
				TEST_ASSERT(bowl.reagents.has_reagent(/datum/reagent/consumable/eggyolk, 2), "Filling the bag transferred the yolk.")
			var/amount = bag.reagents.total_volume
			bag.melee_attack_chain(cook, cookie)
			TEST_ASSERT(cookie.icon_state != plain && (cookie.icon_state in states), "Missing decoration on [cookie].")
			TEST_ASSERT_EQUAL(round(cookie.reagents.get_reagent_amount(/datum/reagent/consumable/icing), CHEMICAL_VOLUME_ROUNDING), 2, "No icing on [cookie].")
			TEST_ASSERT_EQUAL(cookie.shape, replacetext(cutter.icon_state, "cookie_cutter_", ""), "Icing changed the cutter shape.")
			TEST_ASSERT(!(cookie.icon_state in seen), "Two shapes or flavours share [cookie.icon_state].")
			seen += cookie.icon_state
			bag.melee_attack_chain(cook, cookie)
			TEST_ASSERT_EQUAL(round(amount - bag.reagents.total_volume, CHEMICAL_VOLUME_ROUNDING), 2, "Double icing consumed more than one portion.")
			qdel(cookie)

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

/datum/unit_test/christmas_foraging
	/// Test humans complete timed actions instantly, so observe the start signal.
	var/searches = 0

/datum/unit_test/christmas_foraging/Run()
	var/obj/structure/trash_pile/winter/cranberries/patch = allocate(__IMPLIED_TYPE__)
	var/mob/living/carbon/human/forager = allocate(/mob/living/carbon/human/consistent, get_step(patch, EAST))
	forager.ckey = "christmasforager"
	RegisterSignal(forager, COMSIG_DO_AFTER_BEGAN, PROC_REF(on_timed_search))
	patch.attack_hand(forager)
	TEST_ASSERT_EQUAL(searches, 1, "The first search should start a brief wait.")
	TEST_ASSERT(istype(forager.get_active_held_item(), patch.loot_type) && istype(forager.get_inactive_held_item(), patch.loot_type), "Foraging did not fill both hands.")
	TEST_ASSERT(locate(/obj/item/food/cranberries) in patch.loc, "Extra berries should stay on the patch.")
	patch.attack_hand(forager)
	TEST_ASSERT_EQUAL(searches, 1, "An already searched patch started a second wait.")
	patch.searchedby[forager.ckey] = world.time - 30 MINUTES
	TEST_ASSERT(patch.can_search(forager), "The patch did not refresh.")
	forager.ckey = null

/datum/unit_test/christmas_foraging/proc/on_timed_search()
	SIGNAL_HANDLER
	searches++

/// Food should ignore the tray tint only while it is on the tray.
/datum/unit_test/christmas_baking/Run()
	var/turf/counter = run_loc_floor_bottom_left
	allocate(/obj/structure/table, counter)
	var/mob/living/carbon/human/cook = allocate(/mob/living/carbon/human/consistent, get_step(counter, NORTH))
	var/obj/machinery/oven/primitive/oven = allocate(/obj/machinery/oven/primitive, get_step(counter, EAST))
	var/obj/item/plate/oven_tray/tray = allocate(/obj/item/plate/oven_tray/material/fake_tin, oven)
	oven.add_tray_to_oven(tray)
	oven.attack_hand(cook)
	var/obj/item/food/christmas_bake/chestnuts/raw = allocate(__IMPLIED_TYPE__, counter)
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
