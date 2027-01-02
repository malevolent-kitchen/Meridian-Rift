/// Items in a stack share one tile on the loadout page, so they have to be in the same place and have names that tell them apart.
/datum/unit_test/loadout_stacks/Run()
	var/list/stacks = list()
	for(var/datum/loadout_item/item as anything in assoc_to_values(GLOB.all_loadout_datums))
		if(!item.stack)
			continue
		var/datum/loadout_item/first = GLOB.all_loadout_datums[item.stack]
		TEST_ASSERT_NOTNULL(first, "The stack of [item.type] is [item.stack], which isn't in the loadout.")
		TEST_ASSERT_EQUAL(first.stack, item.stack, "[item.type] is in the stack of [first.type], which isn't in that stack itself.")
		TEST_ASSERT(item.category == first.category, "[item.type] isn't in the same category as the rest of its stack, [item.stack].")
		var/default_group = item.category.category_name
		TEST_ASSERT_EQUAL(item.group || default_group, first.group || default_group, "[item.type] isn't in the same group as the rest of its stack, [item.stack].")
		LAZYINITLIST(stacks[item.stack])
		var/same_name = stacks[item.stack][item.name]
		TEST_ASSERT_NULL(same_name, "[item.type] and [same_name] are in the same stack with the same name, \"[item.name]\".")
		stacks[item.stack][item.name] = item.type
	TEST_ASSERT(length(stacks), "No loadout item is in a stack.")
	for(var/stack, names in stacks)
		TEST_ASSERT(length(names) > 1, "[stack] is the only item in its stack.")

/// Undo must bring back the item that a pick replaced. Paste must add the copied item and remove nothing else. Undo and Paste must keep the details of the item.
/datum/unit_test/loadout_undo_and_copy/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	mock_client.prefs = preferences
	var/datum/preference_middleware/loadout/menu = locate() in preferences.middleware
	var/datum/loadout_category/toys/category = locate() in GLOB.all_loadout_categories
	var/list/toys = list()
	for(var/datum/loadout_item/toy as anything in category.associated_items)
		if(!toy.is_disabled())
			toys += toy.item_path
	var/list/changed = list(INFO_NAMED = "Nan's hat", INFO_DESCRIBED = "Knitted & mended.", INFO_GREYSCALE = "#AA3322")
	// Each loadout has the maximum number of toys.
	preferences.write_preference(GLOB.preference_entries[/datum/preference/loadout], list(
		"Default" = list(/obj/item/clothing/head/beanie = changed, (toys[1]) = list(), (toys[2]) = changed, (toys[3]) = list()),
		"Second" = list((toys[1]) = list(), (toys[2]) = list(), (toys[3]) = list()),
	))
	var/before = json_encode(preferences.read_preference(/datum/preference/loadout))

	for(var/item_path in list(/obj/item/clothing/head/beret, toys[4]))
		TEST_ASSERT(click(menu, "select_item", list("path" = "[item_path]")) != before, "Could not pick [item_path].")
		TEST_ASSERT_EQUAL(click(menu, "undo_loadout_change"), before, "Undo didn't bring back what [item_path] replaced.")

	click(menu, "copy_loadout_item", list("path" = "[toys[2]]"))
	click(menu, "set_loadout_preset", list("name" = "Second"))
	var/list/expected = json_decode(before)
	expected["Second"]["[toys[2]]"] = expected["Default"]["[toys[2]]"]
	TEST_ASSERT_EQUAL(click(menu, "paste_loadout_item"), json_encode(expected), "Pasting changed something else, or lost what was changed about the item.")
	TEST_ASSERT_EQUAL(click(menu, "undo_loadout_change"), before, "Undo didn't take back what was pasted.")

/// Does an action of the loadout page. Returns all the loadouts as JSON text.
/datum/unit_test/loadout_undo_and_copy/proc/click(datum/preference_middleware/loadout/menu, action, list/params = list())
	call(menu, menu.action_delegations[action])(params, null)
	return json_encode(menu.preferences.read_preference(/datum/preference/loadout))
