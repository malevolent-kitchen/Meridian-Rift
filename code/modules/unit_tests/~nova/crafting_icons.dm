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
