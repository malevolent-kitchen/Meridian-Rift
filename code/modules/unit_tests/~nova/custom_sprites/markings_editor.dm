/// Exercises the whole-body editor's real actions without a connected client.
/datum/custom_sprite_editor/markings/unified_test/can_edit(mob/user)
	return !closing

/// The first canvas pixel a region owns in one view, as list(x, y), or null.
/proc/custom_sprite_test_region_pixel(datum/custom_sprite_editor/markings/editor, zone, direction = "2")
	if(!(zone in editor.region_zones))
		return null
	var/index = custom_sprite_index_char(editor.region_zones.Find(zone))
	var/list/rows = editor.region_map[direction]
	for(var/y in 1 to length(rows))
		var/x = findtext(rows[y], index)
		if(x)
			return list(x - 1, y - 1)

/// A whole-body editor on a body with a real taur organ.
/datum/custom_sprite_editor/markings/unified_test/taur/create_preview_body()
	var/mob/living/carbon/human/dummy/body = ..()
	body.dna.mutant_bodyparts[FEATURE_TAUR] = build_mutant_part("Cow (Spotted)", list("#654321", "#321654", "#213456"))
	body.dna.species.regenerate_organs(body, visual_only = TRUE)
	body.update_body(is_creating = TRUE)
	return body

/// A whole-body editor whose saves always fail, as a full disk would make them.
/datum/custom_sprite_editor/markings/unified_test/failing/save_drawing()
	save_error = "The disk is full."
	return FALSE

/// A drawing with one painted pixel, in the Front view only.
/proc/custom_sprite_test_front_drawing(list/point, color)
	var/list/drawing = custom_sprite_test_region_drawing(list(list(point[1], point[2], color)))
	drawing["dirs"] = list("2" = drawing["dirs"]["2"])
	return drawing

/// Paints one pixel a region owns with the first color the canvas offers.
/proc/custom_sprite_test_paint_region(datum/custom_sprite_editor/markings/editor, zone, direction = "2")
	var/list/point = custom_sprite_test_region_pixel(editor, zone, direction)
	return point && editor.workspace.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = direction, "color" = "[editor.workspace.palette[1]]ff", "points" = list(point)))

/// Saves up to `count` distinct colors across the body's regions in the Front view, a few per region, and returns how many it placed.
/proc/custom_sprite_test_pool_colors(datum/preferences/preferences, count)
	// A first editor maps the body, so each color lands on a pixel its region owns.
	var/datum/custom_sprite_editor/markings/unified_test/probe = new(preferences, BODY_ZONE_CHEST)
	var/list/owned = list()
	for(var/zone in probe.region_zones)
		var/index = "[probe.region_zones.Find(zone)]"
		var/list/rows = probe.region_map["2"]
		var/list/points = list()
		for(var/y in 1 to 32)
			for(var/x in 1 to 32)
				if(copytext(rows[y], x, x + 1) == index && length(points) < 20)
					points += list(list(x - 1, y - 1))
		owned[zone] = points
	probe.finish(FALSE)
	var/placed = 0
	for(var/zone, owned_points in owned)
		var/list/points = list()
		for(var/list/point as anything in owned_points)
			if(placed >= count)
				break
			placed++
			points += list(list(point[1], point[2], LOWER_TEXT(rgb(placed, 17, 99))))
		if(length(points))
			var/list/drawing = custom_sprite_test_region_drawing(points)
			drawing["dirs"] = list("2" = drawing["dirs"]["2"])
			LAZYSET(preferences.custom_limb_markings, zone, drawing)
	return placed

/// A pixel a region's own mask covers but a different limb owns on the canvas, as list(direction, x, y), or null.
/proc/custom_sprite_test_hidden_pixel(datum/custom_sprite_editor/markings/editor, zone)
	var/index = custom_sprite_index_char(editor.region_zones.Find(zone))
	var/list/masks = custom_sprite_body_draw_mask(editor.preview_body, zone, custom_marking_zone_width(zone))
	for(var/direction in list("4", "8", "1", "2"))
		var/list/rows = editor.region_map[direction]
		for(var/y in 1 to 32)
			for(var/x in 1 to 32)
				var/owner = copytext(rows[y], x, x + 1)
				if(owner == "0" || owner == index || copytext(masks[direction][y], x, x + 1) != "1")
					continue
				if(custom_sprite_region_owner(rows, editor.region_zones, x - 1, y - 1) != custom_marking_partner(zone))
					return list(direction, x - 1, y - 1)

/// The whole-body editor saves only changed regions, in one write, leaving other regions' saves byte for byte, and a cleared region saves as unmarked.
/datum/unit_test/custom_sprite_markings_editor_save/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	var/test_path = "tmp/custom_sprite_markings_editor_[REF(src)].json"
	allocate(/datum/custom_sprite_test_files, test_path)
	var/datum/json_savefile/custom_sprites/counting_test/store = new(test_path)
	QDEL_NULL(preferences.custom_sprite_savefile)
	preferences.custom_sprite_savefile = store
	preferences.custom_sprite_slot = null
	preferences.load_and_save = TRUE
	TEST_ASSERT(!preferences.commit_custom_style(custom_style_package("markings", BODY_ZONE_R_LEG, custom_sprite_test_drawing(), null), preferences.default_slot), "The fixture leg must save.")
	var/leg_json = json_encode(preferences.custom_limb_markings[BODY_ZONE_R_LEG])
	var/writes = store.writes
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_L_ARM)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	var/list/leg_point = custom_sprite_test_region_pixel(editor, BODY_ZONE_R_LEG)
	TEST_ASSERT(editor.workspace.layers[1]["data"]["2"][leg_point[2] + 1][leg_point[1] + 1] != "#00000000", "The canvas must show saved per-limb paint on its region.")
	TEST_ASSERT(editor.save_drawing(), "Saving an untouched draft must succeed.")
	TEST_ASSERT(store.writes == writes, "Saving an untouched draft must not write anything.")
	TEST_ASSERT(custom_sprite_test_paint_region(editor, BODY_ZONE_L_ARM), "The fixture must paint the left arm.")
	TEST_ASSERT(editor.save_drawing(), "Saving one painted region must succeed: [editor.save_error]")
	TEST_ASSERT(store.writes == writes + 1, "Saving must write once.")
	TEST_ASSERT(preferences.custom_limb_markings?[BODY_ZONE_L_ARM], "The painted region must be saved as its own limb drawing.")
	TEST_ASSERT(json_encode(preferences.custom_limb_markings[BODY_ZONE_R_LEG]) == leg_json, "Regions nobody edited must be left exactly as saved.")
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, editor, "CustomMarkingsEditor")
	TEST_ASSERT(editor.ui_act("clear", list("dir" = "2", "zone" = BODY_ZONE_L_ARM), ui, null), "Clearing the painted region must succeed.")
	TEST_ASSERT(!(editor.save_drawing() != TRUE || preferences.custom_limb_markings?[BODY_ZONE_L_ARM]), "Erasing a region's paint saves it as unmarked.")
	TEST_ASSERT(json_encode(preferences.custom_limb_markings[BODY_ZONE_R_LEG]) == leg_json, "Clearing one region must not touch another.")
	editor.finish(FALSE)
	store.path = null
	preferences.load_and_save = FALSE

/// Only present regions can be selected, base-marking and emission changes save per region, and fill stays inside the region clicked.
/datum/unit_test/custom_sprite_markings_editor_regions/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/allow_emissives], TRUE)
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_CHEST)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, editor, "CustomMarkingsEditor")
	editor.ui_act("selectRegion", list("zone" = "tail"), ui, null)
	TEST_ASSERT(editor.selected_zone == BODY_ZONE_CHEST, "Unknown regions can't be selected.")
	editor.ui_act("selectRegion", list("zone" = BODY_ZONE_L_LEG), ui, null)
	TEST_ASSERT(editor.selected_zone == BODY_ZONE_L_LEG, "Selecting a present region must work.")
	editor.ui_act("selectRegion", list("zone" = BODY_ZONE_L_ARM), ui, null)
	TEST_ASSERT(editor.ui_act("addBaseMarking", list("zone" = BODY_ZONE_L_ARM), ui, null), "Adding a base marking to a region must work.")
	TEST_ASSERT(editor.save_drawing(), "Saving a base-marking-only change must succeed: [editor.save_error]")
	TEST_ASSERT(preferences.body_markings.zone_length(BODY_ZONE_L_ARM) == 1, "The region's base markings must be saved.")
	TEST_ASSERT(!preferences.custom_limb_markings?[BODY_ZONE_L_ARM], "A base marking change alone must not create a drawing.")
	custom_sprite_test_paint_region(editor, BODY_ZONE_L_ARM)
	TEST_ASSERT(editor.ui_act("setEmissive", list("zone" = BODY_ZONE_L_ARM, "dir" = "2", "enabled" = TRUE), ui, null), "Turning on a region's emission must work.")
	editor.ui_act("selectRegion", list("zone" = BODY_ZONE_CHEST), ui, null)
	editor.ui_act("setEmissive", list("zone" = BODY_ZONE_CHEST, "dir" = "2", "enabled" = TRUE), ui, null)
	TEST_ASSERT(editor.save_drawing(), "Saving emission must succeed: [editor.save_error]")
	TEST_ASSERT(preferences.custom_limb_markings?[BODY_ZONE_L_ARM]?["emissive"]?["2"], "A painted region saves its emission per view.")
	TEST_ASSERT(!preferences.custom_limb_markings?[BODY_ZONE_CHEST], "An empty region has nothing to glow and saves nothing.")
	// Fill stays inside the clicked region.
	var/list/before = deep_copy_list(editor.workspace.layers[1]["data"]["2"])
	var/list/point = custom_sprite_test_region_pixel(editor, BODY_ZONE_CHEST)
	TEST_ASSERT(editor.ui_act("spriteEditorCommand", list("command" = "transaction", "transaction" = list("type" = "bucket", "layer" = 1, "dir" = "2", "color" = "[editor.workspace.palette[1]]ff", "point" = point)), ui, null), "Filling the torso must succeed.")
	var/chest_index = "[editor.region_zones.Find(BODY_ZONE_CHEST)]"
	var/list/frame = editor.workspace.layers[1]["data"]["2"]
	var/list/rows = editor.region_map["2"]
	var/filled = 0
	for(var/y in 1 to 32)
		for(var/x in 1 to 32)
			if(frame[y][x] == before[y][x])
				continue
			filled++
			TEST_ASSERT(copytext(rows[y], x, x + 1) == chest_index, "Fill must not spill outside the torso ([x],[y]).")
	TEST_ASSERT(filled, "Fill must paint the torso.")
	editor.finish(FALSE)

/// A locked marking keeps its own colour in the whole-body editor, as in character setup: a row renamed to one starts in
/// that colour, not the old row's, and its colour can't be picked.
/datum/unit_test/custom_sprite_markings_editor_locked_colors

/datum/unit_test/custom_sprite_markings_editor_locked_colors/Run()
	// No marking ships locked, so a tattoo is locked until the test ends.
	allocate(/datum/body_marking_test_lock)
	var/datum/body_marking/ink
	var/datum/body_marking/paint
	for(var/name in GLOB.body_markings_per_limb[BODY_ZONE_L_ARM])
		var/datum/body_marking/marking = GLOB.body_markings[name]
		if(marking.color_mode == MARKING_COLOR_LOCKED)
			ink ||= marking
		else
			paint ||= marking
	TEST_ASSERT(ink && paint, "The fixture needs a locked and an unlocked left arm marking.")
	var/ink_color = LOWER_TEXT(ink.default_color)
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/allow_mismatched_parts], TRUE)
	preferences.body_markings = body_marking_collection_from_list(list(BODY_ZONE_L_ARM = list("[paint.name]" = list("#abcdef", 0))))
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_L_ARM)
	// A real mob without a client: the colour picker runtimes on one, so a locked row that opened it would fail the test.
	var/mob/living/carbon/human/consistent/user = allocate(/mob/living/carbon/human/consistent)
	var/datum/tgui/ui = allocate(/datum/tgui, user, editor, "CustomMarkingsEditor")
	var/list/rows = editor.workspace.markings_context[BODY_ZONE_L_ARM]
	TEST_ASSERT(length(rows) == 1 && rows[1]["color"] == "#abcdef", "The fixture's left arm must open with its saved row.")
	TEST_ASSERT(!editor.ui_data(user)["regionMarkings"][BODY_ZONE_L_ARM][1]["locked"], "An unlocked row must be sent as unlocked.")
	TEST_ASSERT(editor.ui_act("setBaseMarking", list("zone" = BODY_ZONE_L_ARM, "index" = 1, "name" = ink.name), ui, null), "Renaming a row to a locked marking must work.")
	var/list/renamed = editor.workspace.markings_context[BODY_ZONE_L_ARM][1]
	TEST_ASSERT(renamed["name"] == ink.name && renamed["color"] == ink_color, "A row renamed to a locked marking must start in that marking's colour, not the old row's.")
	// The window is told, so it can grey the row's colour control.
	TEST_ASSERT(editor.ui_data(user)["regionMarkings"][BODY_ZONE_L_ARM][1]["locked"], "A changed row must be sent with its new lock.")
	TEST_ASSERT(!editor.ui_act("pickBaseMarkingColor", list("zone" = BODY_ZONE_L_ARM, "index" = 1), ui, null), "Picking a locked row's colour must return without doing anything.")
	TEST_ASSERT(editor.workspace.markings_context[BODY_ZONE_L_ARM][1]["color"] == ink_color, "A locked row must keep its colour.")
	editor.finish(FALSE)

/// Two markings of one exclusion group never share a region through the whole-body editor, which saves regions through
/// set_zone_from_list(), where the second would be dropped: renaming a row into a group another row wears and an imported style
/// holding two are refused with the reason, and adding a marking skips the ones a worn marking's group keeps off, refusing with
/// the reason when nothing else is left. A row may still become another marking of its own group.
/datum/unit_test/custom_sprite_markings_editor_exclusion_groups
	/// marking -> the exclusion group it had before the test gave it one, put back in Destroy().
	var/list/original_groups
	/// The left arm's real marking choices, restored after the test narrows them.
	var/list/original_choices

/datum/unit_test/custom_sprite_markings_editor_exclusion_groups/Destroy()
	for(var/datum/body_marking/marking as anything in original_groups)
		marking.exclusion_group = original_groups[marking]
	original_groups = null
	if(original_choices)
		GLOB.body_markings_per_limb[BODY_ZONE_L_ARM] = original_choices
	return ..()

/datum/unit_test/custom_sprite_markings_editor_exclusion_groups/Run()
	var/datum/body_marking/bovine = GLOB.body_markings_by_type[/datum/body_marking/secondary/bovine]
	var/datum/body_marking/dalmatian = GLOB.body_markings_by_type[/datum/body_marking/secondary/dalmatian]
	var/datum/body_marking/guilmon = GLOB.body_markings_by_type[/datum/body_marking/tertiary/guilmon]
	for(var/datum/body_marking/grouped as anything in list(bovine, dalmatian))
		LAZYSET(original_groups, grouped, grouped.exclusion_group)
		grouped.exclusion_group = "test_coat"
	var/free
	for(var/name in GLOB.body_markings_per_limb[BODY_ZONE_L_ARM])
		var/datum/body_marking/marking = GLOB.body_markings[name]
		if(!marking.exclusion_group && !(name in list(bovine.name, dalmatian.name, guilmon.name)))
			free = name
			break
	TEST_ASSERT(free, "The fixture needs a left arm marking outside the group.")
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/allow_mismatched_parts], TRUE)
	preferences.body_markings = body_marking_collection_from_list(list(BODY_ZONE_L_ARM = list("[bovine.name]" = list("#111111", 0), "[guilmon.name]" = list("#222222", 0))))
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_L_ARM)
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, editor, "CustomMarkingsEditor")
	var/before = json_encode(editor.workspace.markings_context[BODY_ZONE_L_ARM])
	// Renaming the second row into the group the first row wears.
	TEST_ASSERT(editor.ui_act("setBaseMarking", list("zone" = BODY_ZONE_L_ARM, "index" = 2, "name" = dalmatian.name), ui, null), "A refused rename must update the window with its reason.")
	TEST_ASSERT_EQUAL(json_encode(editor.workspace.markings_context[BODY_ZONE_L_ARM]), before, "A rename into a group another row wears must change nothing.")
	TEST_ASSERT(findtext(editor.transfer_error, bovine.name), "The refusal must name the marking in the way: [editor.transfer_error]")
	// The first row may become another marking of its own group.
	editor.transfer_error = null
	TEST_ASSERT(editor.ui_act("setBaseMarking", list("zone" = BODY_ZONE_L_ARM, "index" = 1, "name" = dalmatian.name), ui, null), "A row may become another marking of its own group.")
	TEST_ASSERT_EQUAL(editor.workspace.markings_context[BODY_ZONE_L_ARM][1]["name"], dalmatian.name, "The row must wear its new marking.")
	TEST_ASSERT_NULL(editor.transfer_error, "An allowed rename must give no reason.")
	// Adding skips the marking the worn one's group keeps off.
	original_choices = GLOB.body_markings_per_limb[BODY_ZONE_L_ARM]
	GLOB.body_markings_per_limb[BODY_ZONE_L_ARM] = list(bovine.name, free)
	TEST_ASSERT(editor.ui_act("addBaseMarking", list("zone" = BODY_ZONE_L_ARM), ui, null), "Adding must work while a marking outside the group is left.")
	TEST_ASSERT_EQUAL(json_encode(assoc_to_keys(custom_style_marking_data(editor.workspace.markings_context[BODY_ZONE_L_ARM]))), json_encode(list(dalmatian.name, guilmon.name, free)), "Adding must skip a marking of the group the region wears.")
	TEST_ASSERT_NULL(editor.transfer_error, "An addition that found a marking must give no reason.")
	// With only that marking left, adding is refused with the reason.
	TEST_ASSERT(editor.ui_act("removeBaseMarking", list("zone" = BODY_ZONE_L_ARM, "index" = 3), ui, null), "Removing a row must work.")
	GLOB.body_markings_per_limb[BODY_ZONE_L_ARM] = list(bovine.name)
	before = json_encode(editor.workspace.markings_context[BODY_ZONE_L_ARM])
	TEST_ASSERT(editor.ui_act("addBaseMarking", list("zone" = BODY_ZONE_L_ARM), ui, null), "A refused addition must update the window with its reason.")
	TEST_ASSERT_EQUAL(json_encode(editor.workspace.markings_context[BODY_ZONE_L_ARM]), before, "An addition only the group's marking could fill must add nothing.")
	TEST_ASSERT(editor.transfer_error, "A refused addition must say why.")
	GLOB.body_markings_per_limb[BODY_ZONE_L_ARM] = original_choices
	original_choices = null
	// An imported style holding two markings of the group.
	editor.transfer_error = null
	var/list/clash = list(
		list("name" = bovine.name, "color" = "#111111", "emissive" = FALSE),
		list("name" = dalmatian.name, "color" = "#222222", "emissive" = FALSE),
	)
	TEST_ASSERT(!editor.show_region_candidate(list(BODY_ZONE_L_ARM = custom_style_package("markings", BODY_ZONE_L_ARM, null, null, clash)), "import"), "An import holding two markings of a group must be refused.")
	TEST_ASSERT(findtext(editor.transfer_error, bovine.name) && findtext(editor.transfer_error, dalmatian.name), "The refusal must name both markings: [editor.transfer_error]")
	TEST_ASSERT_NULL(editor.candidate, "A refused import must preview nothing.")
	editor.finish(FALSE)

/// Saves using more than 63 colours across regions open with every colour kept, refuse new colours, and still take base-marking changes and imports.
/datum/unit_test/custom_sprite_markings_editor_palette_overflow/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	TEST_ASSERT(custom_sprite_test_pool_colors(preferences, 100) > CUSTOM_SPRITE_MAX_COLORS, "The fixture needs more than [CUSTOM_SPRITE_MAX_COLORS] visible colors across its regions.")
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_CHEST)
	TEST_ASSERT(length(editor.workspace.palette) > CUSTOM_SPRITE_MAX_COLORS, "Opening must keep every color the saves already use.")
	TEST_ASSERT(!editor.workspace.is_valid_color("#fedcbaff"), "An over-full canvas must refuse new colors.")
	TEST_ASSERT(editor.save_drawing(), "An over-full but unedited canvas must still save as a no-op.")
	// Base markings add no colors, and imports hold each region to its own limit, as saves do.
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, editor, "CustomMarkingsEditor")
	editor.ui_act("selectRegion", list("zone" = BODY_ZONE_L_ARM), ui, null)
	TEST_ASSERT(editor.ui_act("addBaseMarking", list("zone" = BODY_ZONE_L_ARM), ui, null), "An over-full canvas must still take base marking changes.")
	var/list/point = custom_sprite_test_region_pixel(editor, BODY_ZONE_L_ARM)
	var/list/arm = custom_sprite_test_region_drawing(list(list(point[1], point[2], "#fe12ab")))
	arm["dirs"] = list("2" = arm["dirs"]["2"])
	TEST_ASSERT(editor.show_region_candidate(list(BODY_ZONE_L_ARM = custom_style_package("markings", BODY_ZONE_L_ARM, arm, null)), "import"), "An over-full canvas must preview an import: [editor.transfer_error]")
	TEST_ASSERT(editor.apply_candidate(), "An over-full canvas must take an import: [editor.transfer_error]")
	editor.finish(FALSE)

/// A whole-body import skips regions the body lacks, replaces the rest as one undoable step, and saving it rotates the replaced previous style.
/datum/unit_test/custom_sprite_markings_editor_import/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_L_ARM)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	var/list/point = custom_sprite_test_region_pixel(editor, BODY_ZONE_L_ARM)
	var/list/arm = custom_sprite_test_region_drawing(list(list(point[1], point[2], "#fe12ab")))
	// Front view only: the same pixel may fall outside the arm in the other views.
	arm["dirs"] = list("2" = arm["dirs"]["2"])
	var/list/regions = list(BODY_ZONE_L_ARM = custom_style_package("markings", BODY_ZONE_L_ARM, arm, null), CUSTOM_MARKING_ZONE_TAUR = custom_style_package("markings", CUSTOM_MARKING_ZONE_TAUR, null, null))
	TEST_ASSERT(editor.show_region_candidate(regions, "import"), "A whole-body import must preview: [editor.transfer_error]")
	TEST_ASSERT(length(editor.candidate["regions"]) == 1 && length(editor.candidate["skipped"]) == 1, "Regions this body doesn't have are skipped.")
	TEST_ASSERT(editor.apply_candidate(), "Confirming the import must apply it: [editor.transfer_error]")
	TEST_ASSERT(editor.workspace.layers[1]["data"]["2"][point[2] + 1][point[1] + 1] == "#fe12abff", "The imported region must replace its pixels.")
	TEST_ASSERT((BODY_ZONE_L_ARM in editor.workspace.unsaved_rotations()), "Saving after an import rotates the imported regions' previous styles.")
	TEST_ASSERT(editor.save_drawing(), "Saving the import must succeed: [editor.save_error]")
	TEST_ASSERT(preferences.custom_style_previous_package("markings", BODY_ZONE_L_ARM), "The imported region's previous style is kept.")
	TEST_ASSERT(length(editor.restorable_regions()) == 1, "The imported region can be restored.")
	editor.workspace.undo()
	TEST_ASSERT(editor.workspace.layers[1]["data"]["2"][point[2] + 1][point[1] + 1] == "#00000000", "Undo must revert an import.")
	editor.finish(FALSE)

/// A Markings tab change saves and closes the whole-body editor first, so it can't write stale base markings back later.
/datum/unit_test/custom_sprite_markings_editor_setup_actions/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.create_character_preview_view(mock_client.mob)
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_L_ARM)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	TEST_ASSERT(custom_sprite_test_paint_region(editor, BODY_ZONE_L_ARM), "The fixture must paint the left arm.")
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, preferences, "PreferencesMenu")
	preferences.ui_act("add_marking", list("bodypart_slot" = BODY_ZONE_L_ARM), ui, null)
	TEST_ASSERT(!preferences.custom_sprite_editors?["markings"], "A Markings tab change must save and close the whole-body editor first, so it can't write stale base markings back later.")
	TEST_ASSERT(preferences.custom_limb_markings?[BODY_ZONE_L_ARM], "Closing the editor must save its paint.")
	TEST_ASSERT(preferences.body_markings.zone_length(BODY_ZONE_L_ARM) == 1, "The Markings tab change must still apply.")
	// A colour reset changes the markings too, so it saves and closes an editor opened since the same way.
	editor = new(preferences, BODY_ZONE_L_ARM)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	preferences.ui_act("reset_marking_color", list("bodypart_slot" = BODY_ZONE_L_ARM, "marking_id" = "[BODY_ZONE_L_ARM]_1"), ui, null)
	TEST_ASSERT(!preferences.custom_sprite_editors?["markings"], "A colour reset must save and close the whole-body editor first, as every Markings tab change does.")

/// Clear and imports replace a region outright, including its saved paint another limb covers.
/datum/unit_test/custom_sprite_markings_editor_hidden_paint/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	var/datum/custom_sprite_editor/markings/unified_test/probe = new(preferences, BODY_ZONE_CHEST)
	var/list/hidden = custom_sprite_test_hidden_pixel(probe, BODY_ZONE_CHEST)
	var/list/owned = custom_sprite_test_region_pixel(probe, BODY_ZONE_CHEST)
	probe.finish(FALSE)
	TEST_ASSERT(hidden, "The fixture needs torso paint that another limb covers in some view.")
	var/direction = hidden[1]
	var/list/drawing = custom_sprite_test_region_drawing(list(list(hidden[2], hidden[3], "#fe12ab")))
	var/list/views = list()
	views[direction] = drawing["dirs"][direction]
	drawing["dirs"] = views
	// Clear reaches the region's paint the canvas can't show.
	LAZYSET(preferences.custom_limb_markings, BODY_ZONE_CHEST, drawing)
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_CHEST)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, editor, "CustomMarkingsEditor")
	TEST_ASSERT(editor.ui_act("clear", list("dir" = direction, "zone" = BODY_ZONE_CHEST), ui, null), "Clearing a region must reach its paint another limb covers.")
	TEST_ASSERT(editor.save_drawing(), "Saving the cleared torso must succeed: [editor.save_error]")
	TEST_ASSERT(!preferences.custom_limb_markings?[BODY_ZONE_CHEST], "A cleared region with no paint left saves as unmarked.")
	editor.finish(FALSE)
	// An import replaces the region outright, covered paint included.
	LAZYSET(preferences.custom_limb_markings, BODY_ZONE_CHEST, drawing)
	editor = new(preferences, BODY_ZONE_CHEST)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	var/list/imported = custom_sprite_test_region_drawing(list(list(owned[1], owned[2], "#12ab34")))
	imported["dirs"] = list("2" = imported["dirs"]["2"])
	TEST_ASSERT(editor.show_region_candidate(list(BODY_ZONE_CHEST = custom_style_package("markings", BODY_ZONE_CHEST, imported, null)), "import"), "The torso import must preview: [editor.transfer_error]")
	TEST_ASSERT(editor.apply_candidate(), "Confirming the import must apply it: [editor.transfer_error]")
	TEST_ASSERT(editor.save_drawing(), "Saving the import must succeed: [editor.save_error]")
	var/list/pixels = custom_sprite_drawing_pixels(preferences.custom_limb_markings?[BODY_ZONE_CHEST])
	TEST_ASSERT(!(pixels[direction][hidden[3] * 32 + hidden[2] + 1] || !pixels["2"][owned[2] * 32 + owned[1] + 1]), "An imported region must replace the old one, paint other limbs cover included.")
	editor.finish(FALSE)

/// A single-region import touches only its region, and a whole-body import replaces only the regions it lists.
/datum/unit_test/custom_sprite_markings_editor_import_scope/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	var/datum/custom_sprite_editor/markings/unified_test/probe = new(preferences, BODY_ZONE_CHEST)
	var/list/arm = custom_sprite_test_region_pixel(probe, BODY_ZONE_L_ARM)
	var/list/leg = custom_sprite_test_region_pixel(probe, BODY_ZONE_R_LEG)
	var/list/head = custom_sprite_test_region_pixel(probe, BODY_ZONE_HEAD)
	probe.finish(FALSE)
	LAZYSET(preferences.custom_limb_markings, BODY_ZONE_L_ARM, custom_sprite_test_front_drawing(arm, "#111111"))
	LAZYSET(preferences.custom_limb_markings, BODY_ZONE_R_LEG, custom_sprite_test_front_drawing(leg, "#222222"))
	var/leg_json = json_encode(preferences.custom_limb_markings[BODY_ZONE_R_LEG])
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_L_ARM)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	// A single-region file replaces only its own region.
	TEST_ASSERT(editor.show_region_candidate(list(BODY_ZONE_L_ARM = custom_style_package("markings", BODY_ZONE_L_ARM, custom_sprite_test_front_drawing(arm, "#333333"), null)), "import"), "The arm import must preview: [editor.transfer_error]")
	TEST_ASSERT(editor.apply_candidate(), "Confirming the arm import must apply it: [editor.transfer_error]")
	TEST_ASSERT(editor.save_drawing(), "Saving the arm import must succeed: [editor.save_error]")
	TEST_ASSERT(json_encode(preferences.custom_limb_markings[BODY_ZONE_R_LEG]) == leg_json, "A single-region import must leave every other region alone.")
	// A whole-body file replaces every region it lists, clearing the ones it has empty.
	TEST_ASSERT(editor.show_region_candidate(list(BODY_ZONE_L_ARM = custom_style_package("markings", BODY_ZONE_L_ARM, null, null), BODY_ZONE_HEAD = custom_style_package("markings", BODY_ZONE_HEAD, custom_sprite_test_front_drawing(head, "#444444"), null)), "import"), "The whole-body import must preview: [editor.transfer_error]")
	TEST_ASSERT(editor.apply_candidate(), "Confirming the whole-body import must apply it: [editor.transfer_error]")
	TEST_ASSERT(editor.save_drawing(), "Saving the whole-body import must succeed: [editor.save_error]")
	TEST_ASSERT(!(preferences.custom_limb_markings?[BODY_ZONE_L_ARM] || !preferences.custom_limb_markings?[BODY_ZONE_HEAD]), "A whole-body import clears the regions it has empty and paints the ones it has painted.")
	TEST_ASSERT(json_encode(preferences.custom_limb_markings[BODY_ZONE_R_LEG]) == leg_json, "Regions a whole-body file doesn't list are left alone.")
	editor.finish(FALSE)

/// Setting and Markings tab changes wait while an open drawing can't be saved, keeping that drawing open.
/datum/unit_test/custom_sprite_markings_editor_failed_close/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.create_character_preview_view(mock_client.mob)
	var/datum/custom_sprite_editor/markings/unified_test/failing/editor = new(preferences, BODY_ZONE_L_ARM)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	var/datum/preference_middleware/custom_sprites/middleware = locate() in preferences.middleware
	TEST_ASSERT(middleware.pre_set_preference(mock_client.mob, "species", SPECIES_LIZARD), "A setting change must wait while an open drawing can't be saved.")
	TEST_ASSERT(preferences.custom_sprite_editors?["markings"] == editor, "The drawing that couldn't be saved stays open.")
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, preferences, "PreferencesMenu")
	preferences.ui_act("add_marking", list("bodypart_slot" = BODY_ZONE_L_ARM), ui, null)
	TEST_ASSERT(!preferences.body_markings.zone_length(BODY_ZONE_L_ARM), "A Markings tab change must wait too.")
	TEST_ASSERT(preferences.custom_sprite_editors?["markings"] == editor, "The drawing that couldn't be saved stays open after a refused tab change.")
	editor.finish(FALSE)

/// A new region map drops results worked out on the old one, and a region that appears later gets emission settings and base markings.
/datum/unit_test/custom_sprite_markings_editor_rebuild/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/allow_emissives], TRUE)
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_L_ARM)
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = editor.workspace
	editor.region_results()
	TEST_ASSERT(editor.results_cache, "The fixture must have cached results.")
	// As if the arm appeared after the draft opened.
	var/list/emissive = canvas.emissive.Copy()
	emissive -= BODY_ZONE_L_ARM
	canvas.emissive = emissive
	var/list/markings = canvas.markings_context.Copy()
	markings -= BODY_ZONE_L_ARM
	canvas.markings_context = markings
	var/obj/item/bodypart/leg = editor.preview_body.get_bodypart(BODY_ZONE_R_LEG)
	leg.drop_limb(special = TRUE)
	qdel(leg)
	editor.update_draw_area()
	TEST_ASSERT(!(BODY_ZONE_R_LEG in editor.region_zones), "The fixture must change the body's regions.")
	TEST_ASSERT(isnull(editor.results_cache), "A new region map must drop results worked out on the old one.")
	TEST_ASSERT(!(!canvas.emissive[BODY_ZONE_L_ARM] || !(BODY_ZONE_L_ARM in canvas.markings_context)), "Every present region needs emissive settings and base markings, including one that appeared later.")
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, editor, "CustomMarkingsEditor")
	TEST_ASSERT(editor.ui_act("setEmissive", list("zone" = BODY_ZONE_L_ARM, "dir" = "2", "enabled" = TRUE), ui, null), "A region that appeared later must take emissive changes.")
	editor.finish(FALSE)

/// Region actions act on the server's selection, so a window naming another region changes nothing.
/datum/unit_test/custom_sprite_markings_editor_selection_authority/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_CHEST)
	TEST_ASSERT(custom_sprite_test_paint_region(editor, BODY_ZONE_L_ARM), "The fixture must paint the left arm.")
	var/list/point = custom_sprite_test_region_pixel(editor, BODY_ZONE_L_ARM)
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, editor, "CustomMarkingsEditor")
	editor.ui_act("clear", list("dir" = "2", "zone" = BODY_ZONE_L_ARM), ui, null)
	TEST_ASSERT(editor.workspace.layers[1]["data"]["2"][point[2] + 1][point[1] + 1] != "#00000000", "Region actions act on the server's selection; a different zone from the window is refused.")
	editor.finish(FALSE)

/// Undoing an import leaves later emission changes on other regions alone and doesn't rotate the replaced previous style.
/datum/unit_test/custom_sprite_markings_editor_undo_side_effects/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/allow_emissives], TRUE)
	var/datum/custom_sprite_editor/markings/unified_test/probe = new(preferences, BODY_ZONE_CHEST)
	var/list/arm = custom_sprite_test_region_pixel(probe, BODY_ZONE_L_ARM)
	probe.finish(FALSE)
	LAZYSET(preferences.custom_limb_markings, BODY_ZONE_L_ARM, custom_sprite_test_front_drawing(arm, "#111111"))
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_CHEST)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = editor.workspace
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, editor, "CustomMarkingsEditor")
	TEST_ASSERT(editor.show_region_candidate(list(BODY_ZONE_L_ARM = custom_style_package("markings", BODY_ZONE_L_ARM, custom_sprite_test_front_drawing(arm, "#333333"), null)), "import"), "The arm import must preview: [editor.transfer_error]")
	TEST_ASSERT(editor.apply_candidate(), "Confirming the arm import must apply it: [editor.transfer_error]")
	TEST_ASSERT(editor.ui_act("setEmissive", list("zone" = BODY_ZONE_CHEST, "dir" = "2", "enabled" = TRUE), ui, null), "Turning on the torso's emission must work.")
	canvas.undo()
	TEST_ASSERT(canvas.emissive[BODY_ZONE_CHEST]["2"], "Undoing an import must not undo a later emission change on another region.")
	// The undone import must not rotate the arm's saved style away either.
	editor.ui_act("selectRegion", list("zone" = BODY_ZONE_L_ARM), ui, null)
	TEST_ASSERT(editor.ui_act("clear", list("dir" = "2", "zone" = BODY_ZONE_L_ARM), ui, null), "Clearing the arm must work.")
	TEST_ASSERT(editor.save_drawing(), "Saving must succeed: [editor.save_error]")
	TEST_ASSERT(!preferences.custom_style_previous_package("markings", BODY_ZONE_L_ARM), "An undone import must not make the next save keep the replaced style as previous.")
	editor.finish(FALSE)

/// A region over its own colour limit reports an error instead of a drawing, and exporting it is refused.
/datum/unit_test/custom_sprite_markings_editor_region_color_limit/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	TEST_ASSERT(custom_sprite_test_pool_colors(preferences, 100) > CUSTOM_SPRITE_MAX_COLORS, "The fixture needs more than [CUSTOM_SPRITE_MAX_COLORS] colors across its regions.")
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_CHEST)
	// Move 64 of the canvas's colors into the torso: more than one region can save.
	var/index = "[editor.region_zones.Find(BODY_ZONE_CHEST)]"
	var/list/rows = editor.region_map["2"]
	var/list/colors = editor.workspace.palette.Copy()
	var/painted = 0
	for(var/y in 1 to 32)
		for(var/x in 1 to 32)
			if(painted >= CUSTOM_SPRITE_MAX_COLORS + 1 || copytext(rows[y], x, x + 1) != index)
				continue
			painted++
			editor.workspace.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "[colors[painted]]ff", "points" = list(list(x - 1, y - 1))))
	TEST_ASSERT(painted == CUSTOM_SPRITE_MAX_COLORS + 1, "The fixture needs [CUSTOM_SPRITE_MAX_COLORS + 1] torso pixels.")
	TEST_ASSERT(editor.region_results()[BODY_ZONE_CHEST]["error"], "The fixture's torso must be over the limit.")
	TEST_ASSERT(editor.export_problem(list(BODY_ZONE_CHEST)), "Exporting a region that can't be saved must be refused.")
	editor.finish(FALSE)

/// A drawing-only file goes into the selected region only, and the taur region centres an old 32-wide file where its old editor put it.
/datum/unit_test/custom_sprite_markings_editor_legacy_import/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	// A drawing-only file goes into the selected region.
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_L_ARM)
	var/list/arm = custom_sprite_test_region_pixel(editor, BODY_ZONE_L_ARM)
	var/list/legacy = custom_style_parse(json_encode(custom_style_export_drawing(custom_sprite_test_front_drawing(arm, "#fe12ab"))))
	TEST_ASSERT(legacy["legacy"], "The fixture must be a drawing-only file: [legacy["error"]]")
	TEST_ASSERT(editor.preview_received(legacy), "A drawing-only file must preview in the selected region: [editor.transfer_error]")
	TEST_ASSERT(!(length(editor.candidate["regions"]) != 1 || !editor.candidate["regions"][BODY_ZONE_L_ARM]), "A drawing-only file goes into the selected region only.")
	editor.finish(FALSE)
	// The taur region centres an old 32-wide file, as the single-zone taur editor did.
	var/datum/custom_sprite_editor/markings/unified_test/taur/wide = new(preferences, CUSTOM_MARKING_ZONE_TAUR)
	TEST_ASSERT(wide.selected_zone == CUSTOM_MARKING_ZONE_TAUR, "The fixture needs a taur body with its region selected.")
	var/index = "[wide.region_zones.Find(CUSTOM_MARKING_ZONE_TAUR)]"
	var/list/rows = wide.region_map["2"]
	var/list/centre
	for(var/y in 1 to 32)
		for(var/x in 17 to 48)
			if(!centre && copytext(rows[y], x, x + 1) == index)
				centre = list(x - 1, y - 1)
	TEST_ASSERT(centre, "The fixture needs a taur pixel in the central 32 columns.")
	legacy = custom_style_parse(json_encode(custom_style_export_drawing(custom_sprite_test_front_drawing(list(centre[1] - 16, centre[2]), "#fe12ab"))))
	TEST_ASSERT(wide.preview_received(legacy), "An old 32-wide file must preview in the taur region: [wide.transfer_error]")
	var/list/drawing = wide.candidate["regions"][CUSTOM_MARKING_ZONE_TAUR]["drawing"]
	TEST_ASSERT(custom_sprite_width(drawing) == CUSTOM_SPRITE_TAUR_WIDTH, "The taur region must centre the old file on its wide canvas.")
	TEST_ASSERT(custom_sprite_drawing_pixels(drawing, CUSTOM_SPRITE_TAUR_WIDTH)["2"][centre[2] * CUSTOM_SPRITE_TAUR_WIDTH + centre[1] + 1], "The centred paint must land where the old taur editor put it.")
	wide.finish(FALSE)

/// Paint moved across a region edge saves in the region it lands in and leaves the region it came from.
/datum/unit_test/custom_sprite_markings_editor_move_between_regions/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_CHEST)
	// A torso pixel with a different region straight to its right.
	var/chest = "[editor.region_zones.Find(BODY_ZONE_CHEST)]"
	var/list/rows = editor.region_map["2"]
	var/list/from
	var/landing_zone
	for(var/y in 1 to 32)
		for(var/x in 1 to 31)
			var/next = copytext(rows[y], x + 1, x + 2)
			if(!from && copytext(rows[y], x, x + 1) == chest && next != "0" && next != chest)
				from = list(x - 1, y - 1)
				landing_zone = editor.region_zones[text2num(next)]
	TEST_ASSERT(from, "The fixture needs a torso pixel next to another region.")
	TEST_ASSERT(editor.workspace.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "[editor.workspace.palette[1]]ff", "points" = list(from))), "The fixture must paint the torso pixel.")
	TEST_ASSERT(editor.workspace.new_transaction(list("type" = "move", "layer" = 1, "dir" = "2", "rect" = list(from[1], from[2], from[1], from[2]), "offset" = list(1, 0))), "Moving paint across a region edge must work.")
	TEST_ASSERT(editor.save_drawing(), "Saving the move must succeed: [editor.save_error]")
	var/list/landed = custom_sprite_drawing_pixels(preferences.custom_limb_markings?[landing_zone])
	TEST_ASSERT(landed["2"][from[2] * 32 + from[1] + 2], "Moved paint belongs to the region it lands in ([landing_zone]).")
	TEST_ASSERT(!preferences.custom_limb_markings?[BODY_ZONE_CHEST], "The region the paint left no longer has it.")
	editor.finish(FALSE)

/// An emission-only change rewrites its painted region and leaves every other region alone.
/datum/unit_test/custom_sprite_markings_editor_emissive_only/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/allow_emissives], TRUE)
	var/datum/custom_sprite_editor/markings/unified_test/probe = new(preferences, BODY_ZONE_CHEST)
	var/list/arm = custom_sprite_test_region_pixel(probe, BODY_ZONE_L_ARM)
	var/list/leg = custom_sprite_test_region_pixel(probe, BODY_ZONE_R_LEG)
	probe.finish(FALSE)
	LAZYSET(preferences.custom_limb_markings, BODY_ZONE_L_ARM, custom_sprite_test_front_drawing(arm, "#111111"))
	LAZYSET(preferences.custom_limb_markings, BODY_ZONE_R_LEG, custom_sprite_test_front_drawing(leg, "#222222"))
	var/leg_json = json_encode(preferences.custom_limb_markings[BODY_ZONE_R_LEG])
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_L_ARM)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, editor, "CustomMarkingsEditor")
	TEST_ASSERT(editor.ui_act("setEmissive", list("zone" = BODY_ZONE_L_ARM, "dir" = "2", "enabled" = TRUE), ui, null), "Turning on the arm's emission must work.")
	TEST_ASSERT(editor.save_drawing(), "Saving an emission-only change must succeed: [editor.save_error]")
	TEST_ASSERT(preferences.custom_limb_markings?[BODY_ZONE_L_ARM]?["emissive"]?["2"], "An emission change alone must rewrite the painted region.")
	TEST_ASSERT(json_encode(preferences.custom_limb_markings[BODY_ZONE_R_LEG]) == leg_json, "An emission change must leave other regions alone.")
	editor.finish(FALSE)

/// A whole-body editor that locks the left arm, as the salon does with a covered region.
/datum/custom_sprite_editor/markings/unified_test/locking
	/// Whether the left arm is locked right now.
	var/arm_locked = TRUE

/// Locks the left arm while arm_locked is set.
/datum/custom_sprite_editor/markings/unified_test/locking/locked_regions()
	. = list()
	if(arm_locked)
		.[BODY_ZONE_L_ARM] = "The left arm is covered."

/// A locked region can't be selected, painted, erased, filled, moved out of, cleared, given emission or base markings, or imported into, yet keeps its paint.
/datum/unit_test/custom_sprite_markings_editor_locked_regions/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/allow_emissives], TRUE)
	// A first editor maps the body, so the saved arm paint lands on a pixel the arm owns.
	var/datum/custom_sprite_editor/markings/unified_test/probe = new(preferences, BODY_ZONE_CHEST)
	var/list/arm_point = custom_sprite_test_region_pixel(probe, BODY_ZONE_L_ARM)
	var/list/chest_point = custom_sprite_test_region_pixel(probe, BODY_ZONE_CHEST)
	probe.finish(FALSE)
	LAZYSET(preferences.custom_limb_markings, BODY_ZONE_L_ARM, custom_sprite_test_front_drawing(arm_point, "#fe12ab"))
	var/datum/custom_sprite_editor/markings/unified_test/locking/editor = new(preferences, BODY_ZONE_L_ARM)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, editor, "CustomMarkingsEditor")
	TEST_ASSERT(editor.selected_zone == BODY_ZONE_CHEST, "Opening on a locked region must select the torso instead: [editor.selected_zone]")
	var/list/mask = editor.workspace.draw_mask["2"]
	TEST_ASSERT(copytext(mask[arm_point[2] + 1], arm_point[1] + 1, arm_point[1] + 2) == "0", "A locked region's pixels must leave the paintable mask, so the canvas shades them.")
	TEST_ASSERT(!editor.workspace.is_point_allowed(arm_point[1], arm_point[2], "2"), "No tool may paint a locked region.")
	TEST_ASSERT(editor.workspace.is_point_allowed(chest_point[1], chest_point[2], "2"), "Other regions stay paintable.")
	var/list/frame = editor.workspace.layers[1]["data"]["2"]
	TEST_ASSERT(frame[arm_point[2] + 1][arm_point[1] + 1] == "#fe12abff", "A locked region keeps showing its paint.")
	TEST_ASSERT(!editor.workspace.new_transaction(list("type" = "eraser", "layer" = 1, "dir" = "2", "points" = list(arm_point))), "The eraser must not reach a locked region.")
	TEST_ASSERT(!editor.workspace.new_transaction(list("type" = "bucket", "layer" = 1, "dir" = "2", "color" = "#ffffffff", "point" = arm_point)), "Fill must not start in a locked region.")
	var/list/move = list("type" = "move", "layer" = 1, "dir" = "2", "rect" = list(arm_point[1], arm_point[2], arm_point[1], arm_point[2]), "offset" = list(chest_point[1] - arm_point[1], chest_point[2] - arm_point[2]))
	TEST_ASSERT(!editor.workspace.new_transaction(move), "A move must not carry paint out of a locked region.")
	var/revision = editor.draft_revision
	editor.ui_act("spriteEditorCommand", list("command" = "transaction", "transaction" = list("type" = "eraser", "layer" = 1, "dir" = "2", "points" = list(arm_point))), ui, null)
	TEST_ASSERT(editor.draft_revision == revision, "A refused stroke must not count as an edit.")
	editor.ui_act("selectRegion", list("zone" = BODY_ZONE_L_ARM), ui, null)
	TEST_ASSERT(editor.selected_zone != BODY_ZONE_L_ARM, "A locked region can't be selected.")
	// A region can lock while it's selected; its actions are refused until it unlocks.
	editor.selected_zone = BODY_ZONE_L_ARM
	TEST_ASSERT(!editor.ui_act("clear", list("dir" = "2", "zone" = BODY_ZONE_L_ARM), ui, null), "Clear must refuse a locked region.")
	TEST_ASSERT(!editor.ui_act("setEmissive", list("zone" = BODY_ZONE_L_ARM, "dir" = "2", "enabled" = TRUE), ui, null), "Emission can't change on a locked region.")
	TEST_ASSERT(!editor.ui_act("addBaseMarking", list("zone" = BODY_ZONE_L_ARM), ui, null), "Base markings can't change on a locked region.")
	var/list/results = editor.region_results()
	var/list/arm_result = results[BODY_ZONE_L_ARM]
	TEST_ASSERT(!arm_result["changed"], "Nothing may have changed the locked region.")
	var/list/arm_package = custom_style_package("markings", BODY_ZONE_L_ARM, custom_sprite_test_front_drawing(arm_point, "#123456"), null)
	var/list/chest_package = custom_style_package("markings", BODY_ZONE_CHEST, custom_sprite_test_front_drawing(chest_point, "#123456"), null)
	TEST_ASSERT(editor.show_region_candidate(list(BODY_ZONE_L_ARM = arm_package, BODY_ZONE_CHEST = chest_package), "import"), "An import that also covers a locked region must still preview: [editor.transfer_error]")
	var/list/candidate_regions = editor.candidate["regions"]
	TEST_ASSERT(!((BODY_ZONE_L_ARM in candidate_regions) || !(BODY_ZONE_CHEST in candidate_regions)), "An import must skip locked regions and keep the rest.")
	TEST_ASSERT(length(editor.candidate["skipped"]) == 1, "The preview must list the skipped locked region.")
	editor.candidate = null
	TEST_ASSERT(!editor.show_region_candidate(list(BODY_ZONE_L_ARM = arm_package), "import"), "An import of only locked regions has nothing to preview.")
	TEST_ASSERT(editor.transfer_error, "It must say why.")
	TEST_ASSERT(editor.region_candidate_problem(list(BODY_ZONE_L_ARM = arm_package)), "A region that locks after its preview must be refused when confirmed.")
	// Unlocking frees the region at once.
	editor.arm_locked = FALSE
	editor.sync_locked_views(push = FALSE)
	TEST_ASSERT(editor.workspace.is_point_allowed(arm_point[1], arm_point[2], "2"), "An unlocked region must be paintable again.")
	TEST_ASSERT(editor.ui_act("clear", list("dir" = "2", "zone" = BODY_ZONE_L_ARM), ui, null), "An unlocked region's actions must work again.")
	editor.finish(FALSE)

/// The compact placement the selection tool sends for a temporary picture or a final drop.
/proc/custom_sprite_test_selection_placement(list/changes, width = 32)
	var/list/palette = list("#00000000", "#fe12abff", "#12ab34ff")
	var/list/codes = new /list(width * 32)
	for(var/index in 1 to length(codes))
		codes[index] = "."
	for(var/list/point as anything in changes)
		codes[point[2] * width + point[1] + 1] = "[palette.Find(point[3]) - 1]"
	return list("layer" = 1, "dir" = "2", "area" = list(0, 0, width - 1, 31), "palette" = palette, "digits" = 1, "codes" = jointext(codes, ""))

/// Mutable locks emulate clothing or mirror access changing during the debounce.
/datum/custom_sprite_editor/markings/unified_test/selection_locks
	/// Locked regions, zone to reason.
	var/list/test_region_locks = list()
	/// Locked views.
	var/list/test_view_locks = list()

/// The regions the test has locked.
/datum/custom_sprite_editor/markings/unified_test/selection_locks/locked_regions()
	return test_region_locks

/// The views the test has locked.
/datum/custom_sprite_editor/markings/unified_test/selection_locks/locked_directions()
	return test_view_locks

/// Hostile preview messages can't bypass placement validation, region or view locks, draft isolation or the one-request bound.
/datum/unit_test/custom_sprite_markings_selection_preview_hostile/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	var/datum/custom_sprite_editor/markings/unified_test/selection_locks/editor = new(preferences, BODY_ZONE_CHEST)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	editor.workspace.update_palette(list("#fe12ab", "#12ab34"))
	var/list/point = custom_sprite_test_region_pixel(editor, BODY_ZONE_CHEST)
	var/list/first = custom_sprite_test_selection_placement(list(list(point[1], point[2], "#fe12abff")))
	var/list/last = custom_sprite_test_selection_placement(list(list(point[1], point[2], "#12ab34ff")))
	var/original_frame = json_encode(editor.workspace.layers[1]["data"])
	for(var/index in 1 to 100)
		TEST_ASSERT(editor.queue_selection_preview(index == 100 ? last : first), "Valid preview requests must coalesce.")
	TEST_ASSERT_EQUAL(editor.selection_request["codes"], last["codes"], "A burst retains exactly its latest request.")
	TEST_ASSERT(!editor.selection_frames, "A hostile action burst must not decode or compose inline.")
	editor.refresh_preview(push = FALSE)
	TEST_ASSERT_EQUAL(editor.selection_frames["2"][point[2] + 1][point[1] + 1], "#12ab34ff", "The deferred preview must use only the latest bounded request.")
	TEST_ASSERT_EQUAL(json_encode(editor.workspace.layers[1]["data"]), original_frame, "Even a hostile burst must not modify the draft.")
	for(var/invalid in list("dir", "area", "palette", "digits", "codes"))
		var/list/bad = first.Copy()
		switch(invalid)
			if("dir")
				bad[invalid] = "bogus"
			if("area")
				bad[invalid] = list(0, 0, 31)
			if("palette")
				bad[invalid] = new /list(1025)
			if("digits")
				bad[invalid] = 3
			if("codes")
				bad[invalid] = repeat_string(2049, "0")
		TEST_ASSERT(!editor.queue_selection_preview(bad), "Oversized or malformed [invalid] must be refused before queueing.")
	var/list/bad_color = first.Copy()
	bad_color["palette"] = list("#00000000", "not a color", "#12ab34ff")
	TEST_ASSERT(editor.queue_selection_preview(bad_color), "Color validation is deferred.")
	editor.refresh_preview(push = FALSE)
	TEST_ASSERT(!editor.selection_frames, "Malformed colors must never reach a preview frame.")
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = editor.workspace
	// Erasing locked paint must fail too, not just painting a locked destination.
	canvas.layers[1]["data"]["2"][point[2] + 1][point[1] + 1] = "#fe12abff"
	var/list/erase = custom_sprite_test_selection_placement(list(list(point[1], point[2], "#00000000")))
	TEST_ASSERT(editor.queue_selection_preview(erase), "Lock checks are deferred.")
	editor.test_region_locks = list(BODY_ZONE_CHEST = "Covered")
	editor.refresh_preview(push = FALSE)
	TEST_ASSERT(!editor.selection_frames, "A region locking during the debounce must discard its pending preview.")
	TEST_ASSERT(editor.queue_selection_preview(erase), "A stable lock still passes the cheap envelope check.")
	editor.refresh_preview(push = FALSE)
	TEST_ASSERT(!editor.selection_frames, "Selections must never erase or move paint out of locked regions.")
	editor.test_region_locks = list()
	editor.sync_locked_views(push = FALSE)
	editor.queue_selection_preview(erase)
	editor.test_view_locks = list("2")
	editor.refresh_preview(push = FALSE)
	TEST_ASSERT(!editor.selection_frames, "A view locking during the debounce must discard its pending preview.")
	editor.queue_selection_preview(erase)
	editor.refresh_preview(push = FALSE)
	TEST_ASSERT(!editor.selection_frames, "Even transparent erasure must not preview changes to a locked view.")
	editor.queue_selection_preview(last)
	editor.draft_changed()
	TEST_ASSERT(!editor.selection_request && !editor.selection_frames, "A real draft change must invalidate pending and rendered temporary paint.")
	editor.finish(FALSE)

/// Synthetic native marking art, registered only for these tests and removed by the test allocator.
/datum/custom_sprite_base_marking_fixture
	/// Names of the registered test markings, in order.
	var/list/names = list()
	/// Each zone's marking choices before the fixture, restored when it goes.
	var/list/previous_choices = list()

/// Registers four test markings on the torso, left arm and left hand: opaque, opaque, translucent and one with no art.
/datum/custom_sprite_base_marking_fixture/New()
	var/list/zones = list(BODY_ZONE_CHEST, BODY_ZONE_L_ARM, BODY_ZONE_PRECISE_L_HAND)
	for(var/zone in zones)
		previous_choices[zone] = GLOB.body_markings_per_limb[zone]
		var/list/choices = GLOB.body_markings_per_limb[zone]
		GLOB.body_markings_per_limb[zone] = choices.Copy()
	for(var/index in 1 to 4)
		var/datum/body_marking/marking = new
		marking.name = "Copy test [REF(src)] [index]"
		marking.icon_state = index == 4 ? "missing" : "copy"
		marking.gendered = FALSE
		var/icon/tile = icon('icons/blanks/32x32.dmi', "nothing")
		tile.DrawBox(index == 3 ? "#ffffff80" : "#ffffff", 1, 1, 32, 32)
		var/icon/art = icon(tile)
		for(var/direction in GLOB.cardinals)
			art.Insert(tile, "", direction)
			for(var/zone in zones)
				art.Insert(tile, "copy_[zone]", direction)
				art.Insert(tile, "copy_digitigrade_[zone]", direction)
		marking.icon = art
		names += marking.name
		GLOB.body_markings[marking.name] = marking
		for(var/zone in zones)
			GLOB.body_markings_per_limb[zone] += marking.name

/// Unregisters the test markings and restores the zones' choices.
/datum/custom_sprite_base_marking_fixture/Destroy()
	for(var/name in names)
		qdel(GLOB.body_markings[name])
		GLOB.body_markings -= name
	for(var/zone, choices in previous_choices)
		GLOB.body_markings_per_limb[zone] = choices
	return ..()

/// Put one native record on a draft without producing a paint transaction.
/datum/custom_sprite_base_marking_fixture/proc/put(datum/custom_sprite_editor/markings/editor, zone, index = 1, color = "#ff0000", emissive = FALSE)
	editor.workspace.markings_context[zone] = list(list("name" = names[index], "color" = color, "emissive" = emissive))

/// Wide canvases keep humanoid coordinates centered, and locked source regions are refused.
/datum/unit_test/custom_sprite_markings_base_copy_bounds/Run()
	var/datum/custom_sprite_base_marking_fixture/art = allocate(/datum/custom_sprite_base_marking_fixture)
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	var/datum/custom_sprite_editor/markings/unified_test/taur/wide = new(preferences, BODY_ZONE_CHEST)
	art.put(wide, BODY_ZONE_CHEST)
	wide.rebuild_resources()
	var/list/copied = wide.build_base_copy(list("request" = 1, "dir" = "2", "rect" = list(0, 0, 63, 31)))
	TEST_ASSERT(copied && copied["width"] == 64 && length(copied["codes"]) == 2048, "A taur body must use the supported wide copy envelope: [wide.transfer_error]")
	TEST_ASSERT(findtext(copied["codes"], "1"), "A wide body still copies its ordinary native chest markings.")
	for(var/y in 0 to 31)
		for(var/x in 0 to 63)
			var/zone = custom_sprite_region_owner(wide.region_map["2"], wide.region_zones, x, y)
			var/code = copytext(copied["codes"], y * 64 + x + 1, y * 64 + x + 2)
			TEST_ASSERT((zone == BODY_ZONE_CHEST) == (code != "0"), "The wide origin must agree with region ownership; taur organ art must stay out of the copy.")
	wide.finish(FALSE)
	var/datum/custom_sprite_editor/markings/unified_test/selection_locks/editor = new(preferences, BODY_ZONE_CHEST)
	art.put(editor, BODY_ZONE_CHEST)
	editor.rebuild_resources()
	var/list/point = custom_sprite_test_region_pixel(editor, BODY_ZONE_CHEST)
	var/list/request = list("request" = 2, "dir" = "2", "rect" = list(point[1], point[2], point[1], point[2]), "mask" = list("1"))
	editor.test_region_locks = list(BODY_ZONE_CHEST = "Covered")
	TEST_ASSERT(!editor.build_base_copy(request) && editor.transfer_error, "A region covered since the request must not be sampled into the clipboard.")
	editor.test_region_locks = list()
	request["mask"] = list("0")
	copied = editor.build_base_copy(request)
	TEST_ASSERT(copied && copied["codes"] == repeat_string(1024, "0"), "Selection holes must stay empty across region boundaries.")
	art.put(editor, BODY_ZONE_CHEST, 1, "#0000ff")
	TEST_ASSERT(!editor.build_base_copy(request), "A base record changed before its resource rebuild must not use stale sampled pixels.")
	editor.finish(FALSE)

/// Translucent base pixels copy solid, since drawings have no partial alpha, and palette limits fail closed.
/datum/unit_test/custom_sprite_markings_base_copy_limits/Run()
	var/datum/custom_sprite_base_marking_fixture/art = allocate(/datum/custom_sprite_base_marking_fixture)
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_CHEST)
	var/list/point = custom_sprite_test_region_pixel(editor, BODY_ZONE_CHEST)
	var/list/request = list("request" = 1, "dir" = "2", "rect" = list(point[1], point[2], point[1], point[2]))
	art.put(editor, BODY_ZONE_CHEST, 3)
	editor.rebuild_resources()
	var/list/solid = editor.build_base_copy(request)
	TEST_ASSERT(solid && solid["palette"] ~= list("#00000000", "#ff0000ff"), "Intrinsic partial alpha must be copied solid in its own colour: [editor.transfer_error]")
	art.put(editor, BODY_ZONE_CHEST, 1)
	editor.workspace.markings_context[BODY_ZONE_CHEST] += list(list("name" = art.names[2], "color" = "#0000ff", "emissive" = FALSE))
	editor.rebuild_resources()
	var/obj/item/bodypart/limb = editor.preview_body.get_bodypart(BODY_ZONE_CHEST)
	limb.markings_alpha = 128
	var/list/topmost = editor.build_base_copy(request)
	TEST_ASSERT(topmost && topmost["palette"] ~= list("#00000000", "#0000ffff"), "Overlapping translucent base marks must copy the topmost mark's pixel: [editor.transfer_error]")
	art.put(editor, BODY_ZONE_CHEST, 4)
	editor.rebuild_resources()
	var/list/blank = editor.build_base_copy(request)
	TEST_ASSERT(blank && blank["codes"] == repeat_string(1024, "0"), "Missing native states must not fall back to an unrelated opaque default state.")
	editor.finish(FALSE)
	TEST_ASSERT(custom_sprite_test_pool_colors(preferences, 70) == 70, "The palette fixture must retain more than 63 colors across valid individual regions.")
	editor = new(preferences, BODY_ZONE_CHEST)
	var/list/kept = editor.workspace.kept_colors()
	TEST_ASSERT(length(kept) == 70 && editor.base_copy_colors_fit(list(kept[1])), "Existing colors remain copyable when the combined regional pool exceeds 63.")
	TEST_ASSERT(!editor.base_copy_colors_fit(list("#abcdef")), "A full existing regional pool must not admit a new copy color.")
	var/list/empty_copy = editor.build_base_copy(list("request" = 2, "dir" = "2", "rect" = list(0, 0, 31, 31)))
	TEST_ASSERT(empty_copy, "An empty native layer remains copyable on an existing large regional palette.")
	var/list/colors = list()
	for(var/color in kept)
		colors += "[color]ff"
	var/list/codes = new /list(1024)
	for(var/index in 1 to length(codes))
		codes[index] = ".."
	var/placed = 0
	for(var/y in 0 to 31)
		for(var/x in 0 to 31)
			if(placed >= length(kept) || custom_sprite_region_owner(editor.region_map["2"], editor.region_zones, x, y) != BODY_ZONE_CHEST)
				continue
			codes[y * 32 + x + 1] = copytext(CUSTOM_SPRITE_INDEX_ALPHABET, round(placed / 64) + 1, round(placed / 64) + 2) + copytext(CUSTOM_SPRITE_INDEX_ALPHABET, (placed % 64) + 1, (placed % 64) + 2)
			placed++
	TEST_ASSERT(placed == 70, "The chest fixture needs enough owned pixels to test its independent save palette.")
	var/list/placement = list("type" = "move", "layer" = 1, "dir" = "2", "area" = list(0, 0, 31, 31), "palette" = colors, "digits" = 2, "codes" = jointext(codes, ""), "baseCopy" = empty_copy["request"], "baseCopySource" = empty_copy["source"])
	var/before = json_encode(editor.workspace.layers[1]["data"])
	var/palette_before = json_encode(editor.workspace.palette)
	TEST_ASSERT(!editor.prepare_base_copy_paste(placement) && editor.transfer_error, "Existing shared colors must still respect each destination region's 63-color save limit.")
	TEST_ASSERT(json_encode(editor.workspace.layers[1]["data"]) == before && json_encode(editor.workspace.palette) == palette_before, "A rejected regional placement must leave pixels and palette unchanged.")
	editor.finish(FALSE)
