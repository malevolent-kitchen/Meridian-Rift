/// Crafting and cooking reuse numeric IDs. An icon size override must belong to the same menu as its recipe.
/datum/unit_test/crafting_icons/Run()
	check_catalog(/datum/asset/json/crafting_recipes, /datum/asset/spritesheet_batched/crafting)
	check_catalog(/datum/asset/json/crafting_recipes/cooking, /datum/asset/spritesheet_batched/crafting/cooking)

/datum/unit_test/crafting_icons/proc/check_catalog(catalog_type, sheet_type)
	var/datum/asset/json/crafting_recipes/catalog = get_asset_datum(catalog_type)
	var/datum/asset/spritesheet_batched/crafting/sheet = get_asset_datum(sheet_type)
	var/datum/asset_cache_item/asset = SSassets.cache["[catalog.name].json"]
	var/list/data = json_decode(file2text(asset.resource))
	var/list/overrides = data["icon_data"]
	var/list/components = catalog.get_component_list()
	for(var/id in 1 to length(components))
		// PersonalCrafting defaults to the current menu's 32x32 sheet.
		var/icon_class = overrides["[id]"] || "[sheet.name]32x32 a[id]"
		TEST_ASSERT_EQUAL(icon_class, sheet.icon_class_name("a[id]"), "Wrong [sheet.name] icon for [components[id]].")

/// The same drink can appear both as a reagent and as a bottled product.
/datum/unit_test/crafting_drinks/Run()
	var/datum/asset/spritesheet_batched/crafting/cooking/sheet = get_asset_datum(/datum/asset/spritesheet_batched/crafting/cooking)
	for(var/datum/reagent/drink as anything in list(
		/datum/reagent/consumable/ethanol/moonshine,
		/datum/reagent/consumable/ethanol/christmas/snowbell_nog,
		/datum/reagent/consumable/ethanol/christmas/cranberry_martini,
		/datum/reagent/consumable/ethanol/christmas/sleigh_bell_punch,
		/datum/reagent/consumable/ethanol/christmas/gingerbread_snap,
	))
		var/id = CRAFTING_COMPONENT_ID(GLOB.cooking_recipes_datums, drink)
		var/list/entry = sheet.entries["a[id]"]
		var/datum/glass_style/style = GLOB.glass_style_singletons[/obj/item/reagent_containers/cup/glass/drinkingglass][drink]
		TEST_ASSERT_EQUAL(entry["icon_file"], "[style.icon]", "Wrong file for [drink].")
		TEST_ASSERT_EQUAL(entry["icon_state"], style.icon_state, "Wrong glass for [drink].")

	var/bottle_id = CRAFTING_COMPONENT_ID(GLOB.cooking_recipes_datums, /obj/item/reagent_containers/cup/glass/bottle/moonshine)
	var/list/bottle = sheet.entries["a[bottle_id]"]
	TEST_ASSERT_EQUAL(bottle["icon_state"], /obj/item/reagent_containers/cup/glass/bottle/moonshine::icon_state, "The bottled product should keep its own sprite.")

	// Fuel also has a drinking glass style, but its crafting recipes need the reagent bottle.
	var/datum/asset/spritesheet_batched/crafting/crafting = get_asset_datum(/datum/asset/spritesheet_batched/crafting)
	var/fuel_id = CRAFTING_COMPONENT_ID(GLOB.crafting_recipes_datums, /datum/reagent/fuel)
	var/list/fuel = crafting.entries["a[fuel_id]"]
	TEST_ASSERT_EQUAL(fuel["icon_state"], /obj/item/reagent_containers/cup/bottle::icon_state, "Fuel should keep its reagent bottle.")
