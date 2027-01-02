/// An update carries what the window doesn't have yet, and everything when the window starts over.
/datum/unit_test/tgui_known_data

/datum/unit_test/tgui_known_data/Run()
	var/datum/tgui/ui = allocate(/datum/tgui, null, src, "Test")
	ui.skip_known_data(in_parts = list("settings"))
	var/list/data = list(
		"name" = "Ann",
		"rare" = list("a" = 1),
		"settings" = list("looks" = list("hair" = "red"), "texts" = list("about" = "Long")),
	)
	TEST_ASSERT_EQUAL(sent(ui, data, starts_over = TRUE), json_encode(list("data" = data)), "The window opened without some of its data.")
	TEST_ASSERT_EQUAL(sent(ui, data), @'{"data":[]}', "An update repeated what the window has.")

	// The same lists, changed in place.
	data["rare"]["a"] = 2
	TEST_ASSERT_EQUAL(sent(ui, data), @'{"data":{"rare":{"a":2}}}', "An update left out a change.")
	data["settings"]["looks"]["hair"] = "blue"
	TEST_ASSERT_EQUAL(sent(ui, data), @'{"data":[],"data_parts":{"settings":{"looks":{"hair":"blue"}}}}', "An update carried more than the part that changed.")

	var/list/texts = data["settings"]["texts"]
	data["settings"] -= "texts"
	TEST_ASSERT_EQUAL(sent(ui, data), @'{"data":[],"data_parts":{"settings":{"texts":null}}}', "The window wasn't told a part is gone.")
	TEST_ASSERT_EQUAL(sent(ui, data), @'{"data":[]}', "It was told twice.")
	data["settings"]["texts"] = texts
	TEST_ASSERT_EQUAL(sent(ui, data), @'{"data":[],"data_parts":{"settings":{"texts":{"about":"Long"}}}}', "A part didn't come back.")

	var/list/custom = list("rare" = list("a" = 3))
	TEST_ASSERT_EQUAL(sent(ui, custom, is_custom = TRUE), json_encode(list("data" = custom)), "Custom data was held back.")
	TEST_ASSERT_EQUAL(sent(ui, data), @'{"data":{"rare":{"a":2}}}', "An update left out what custom data had replaced.")

	TEST_ASSERT_EQUAL(sent(ui, data, starts_over = TRUE), json_encode(list("data" = data)), "A reloaded window didn't get everything.")

/datum/unit_test/tgui_known_data/proc/sent(datum/tgui/ui, list/data, is_custom, starts_over)
	var/list/payload = list("data" = data)
	ui.drop_known_data(payload, is_custom, starts_over)
	return json_encode(payload)
