/// Every loadout category and its items, for the loadout page. Sent the first time someone opens the page.
/datum/asset/json/loadout_catalogue
	name = "loadout_catalogue"
	/// The build the page expects in the file. It is only made once a round.
	var/version = 3

/datum/asset/json/loadout_catalogue/generate()
	var/list/loadout_tabs = list()
	// Nearly all items share one of a few lists of buttons. Each goes once, and an item has its number.
	var/list/button_lists = list()
	var/list/icon_ids = list()
	var/list/info_ids = list()
	var/list/info_lists = list()
	for(var/datum/loadout_category/category as anything in GLOB.all_loadout_categories)
		var/list/contents = category.items_to_ui_data()
		for(var/list/item as anything in contents)
			var/key = json_encode(item["buttons"])
			button_lists[key] = item["buttons"]
			item["buttons"] = button_lists.Find(key) - 1
			var/icon_file = item["icon"]
			if(icon_file)
				icon_ids[icon_file] ||= length(icon_ids) + 1
				item["icon"] = icon_ids[icon_file] - 1
			if(item["information"])
				var/info_key = json_encode(item["information"])
				if(!info_ids[info_key])
					UNTYPED_LIST_ADD(info_lists, item["information"])
					info_ids[info_key] = length(info_lists)
				item["information"] = info_ids[info_key] - 1
		UNTYPED_LIST_ADD(loadout_tabs, list(
			"name" = category.category_name,
			"category_icon" = category.category_ui_icon,
			"category_info" = category.category_info,
			"contents" = contents,
			"erp_category" = category.erp_category,
		))
	return list(
		"version" = version,
		"loadout_tabs" = loadout_tabs,
		"button_lists" = assoc_to_values(button_lists),
		"icons" = assoc_to_keys(icon_ids),
		"info_lists" = info_lists,
	)

/datum/loadout_item
	/// Items with the same stack share one tile on the loadout page. This is the item path of the one the tile shows.
	var/obj/item/stack

/datum/loadout_item/to_ui_data()
	. = ..()
	if(stack)
		.["stack"] = stack
	if(has_worn_sprite())
		.["worn"] = TRUE
	// Most items have neither.
	for(var/key in list("information", "reskins"))
		if(!length(.[key]))
			. -= key
