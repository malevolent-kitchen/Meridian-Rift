/// Runs the hair editor's actions without a connected client.
/datum/custom_sprite_editor/tall_hair_test/can_edit(mob/user)
	return !closing

/// A 32 by 48 hair drawing with one pixel painted, in every view. Rows count down from the top.
/proc/custom_sprite_tall_hair_test_drawing(x, y, color = "#123456")
	var/grid = "[repeat_string(y * 32 + x, "0")]1[repeat_string(32 * 48 - (y * 32 + x) - 1, "0")]"
	var/list/dirs = list()
	for(var/direction in GLOB.custom_style_directions)
		dirs[direction] = custom_sprite_encode_grid(grid, 1, 32 * 48)
	return list("version" = 4, "palette" = list(color), "tint" = "#ffffff", "dirs" = dirs, "emissive" = custom_sprite_emissive_settings(FALSE))

/// DNA encodes positions in the combined hairstyle list. Keep the pre-consolidation boundary.
/datum/unit_test/custom_sprite_tall_hair_dna_order/Run()
	var/tall_index = SSaccessories.hairstyles_list.Find(CUSTOM_SPRITE_TALL_HAIRSTYLE)
	TEST_ASSERT(tall_index, "Tall Canvas should be registered as a hairstyle")
	TEST_ASSERT_EQUAL(SSaccessories.hairstyles_list.Find(/datum/sprite_accessory/hair/vox_primalis::name), tall_index + 1, "Tall Canvas should immediately precede the Vox hairstyles")

/// Custom hair over Bald (Tall Canvas) gets 48 rows; paint in the extra rows saves tall, paint below them saves as before.
/datum/unit_test/custom_sprite_tall_hair_editor/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	var/datum/preference/hairstyle = GLOB.preference_entries[/datum/preference/choiced/hairstyle]
	TEST_ASSERT(preferences.write_preference(hairstyle, "Bald (Tall Canvas)"), "The tall slot should be a hairstyle to pick")
	var/datum/custom_sprite_editor/tall_hair_test/editor = allocate(/datum/custom_sprite_editor/tall_hair_test, preferences, "hair")
	TEST_ASSERT_EQUAL(editor.workspace.height, 48, "The tall slot should open a 48-row canvas")
	var/brush = "[editor.workspace.palette[1]]ff"
	TEST_ASSERT(editor.workspace.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = brush, "points" = list(list(5, 47)))), "The bottom row should be paintable")
	TEST_ASSERT_EQUAL(editor.workspace.serialize_drawing()["version"], 1, "Paint below the extra rows should save as a normal drawing")
	TEST_ASSERT(editor.workspace.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = brush, "points" = list(list(5, 0)))), "The top row should be paintable")
	TEST_ASSERT_EQUAL(editor.workspace.serialize_drawing()["version"], 4, "Paint in the extra rows should save as a tall drawing")
	// Choosing a normal base style for drawing keeps the usual canvas.
	TEST_ASSERT(preferences.write_preference(hairstyle, "Bald"), "Bald should be a hairstyle to pick")
	var/datum/custom_sprite_editor/tall_hair_test/normal = allocate(/datum/custom_sprite_editor/tall_hair_test, preferences, "hair")
	TEST_ASSERT_EQUAL(normal.workspace.height, 32, "A normal base style should keep the 32-row canvas")
	// Picking the tall slot in the editor grows the canvas upward, keeping the paint where it sits on the head.
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, normal, "CustomHairEditor")
	TEST_ASSERT(normal.workspace.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "[normal.workspace.palette[1]]ff", "points" = list(list(5, 31)))), "The normal canvas should take paint")
	TEST_ASSERT(normal.ui_act("setHairStyle", list("style" = "Bald (Tall Canvas)"), ui, null), "The editor should switch to the tall slot")
	TEST_ASSERT_EQUAL(normal.workspace.height, 48, "Switching to the tall slot should grow the canvas")
	var/list/grown = normal.workspace.get_first_layer_pixel_data()
	TEST_ASSERT(!endswith(grown[48][6], "00"), "The paint should keep its place above the body")
	// As if the moment hairstyle picks wait out after a change had passed.
	COOLDOWN_RESET(preferences.custom_sprite_pace, hairstyle_window)
	TEST_ASSERT(normal.ui_act("setHairStyle", list("style" = "Bald"), ui, null), "The editor should switch back")
	TEST_ASSERT_EQUAL(normal.workspace.height, 32, "Paint that fits should go back to the normal canvas")

/// Tall drawings belong to hair on the tall canvas: facial hair and a normal hair canvas refuse them.
/datum/unit_test/custom_sprite_tall_hair_import/Run()
	var/list/beard = list("style" = "Shaved", "color" = "#000000", "gradient_style" = SPRITE_ACCESSORY_NONE, "gradient_color" = "#000000", "opacity" = null, "emissive" = FALSE)
	var/list/facial_result = custom_style_validate_package(list("format" = "aphelion-custom-style", "version" = 1, "target" = "facial_hair", "zone" = null, "drawing" = custom_sprite_tall_hair_test_drawing(3, 2), "hair" = beard))
	TEST_ASSERT(facial_result["error"], "A tall facial hair drawing should be refused")
	var/list/hair = list("style" = "Bald (Tall Canvas)", "color" = "#000000", "gradient_style" = SPRITE_ACCESSORY_NONE, "gradient_color" = "#000000", "opacity" = null, "emissive" = FALSE)
	var/list/result = custom_style_validate_package(list("format" = "aphelion-custom-style", "version" = 1, "target" = "hair", "zone" = null, "drawing" = custom_sprite_tall_hair_test_drawing(3, 2), "hair" = hair))
	TEST_ASSERT(result["package"], "A tall hair style should validate: [result["error"]]")
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/hairstyle], "Bald")
	var/datum/custom_sprite_editor/tall_hair_test/editor = allocate(/datum/custom_sprite_editor/tall_hair_test, preferences, "hair")
	TEST_ASSERT(editor.candidate_problem(result["package"]), "A normal canvas should refuse tall paint")

/// Tall paint draws every painted pixel once, where the tall canvas has it, and its gradient and emissive blocker cover the extra rows too.
/datum/unit_test/custom_sprite_tall_hair_coverage/Run()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human/consistent)
	human.hairstyle = CUSTOM_SPRITE_TALL_HAIRSTYLE
	human.grad_style = list(GRADIENT_HAIR_KEY = "Full")
	human.grad_color = list(GRADIENT_HAIR_KEY = "#00ff00")
	// The top and bottom rows, and the rows either side of the body's tile edge. Rows count down from the top.
	var/list/painted_rows = list(0, 15, 16, 47)
	var/grid = ""
	var/list/expected = list()
	for(var/row in 0 to 47)
		var/painted = (row in painted_rows)
		grid += repeat_string(32, painted ? "1" : "0")
		if(painted)
			for(var/x in 1 to 32)
				expected += "[x],[48 - row]"
	var/list/drawing = custom_sprite_tall_hair_test_drawing(0, 0)
	drawing["tint"] = "#ff8800"
	for(var/direction in drawing["dirs"])
		drawing["dirs"][direction] = custom_sprite_encode_grid(grid, 1, 32 * 48)
	human.dna.custom_hair = drawing
	var/obj/item/bodypart/head/head = human.get_bodypart(BODY_ZONE_HEAD)
	head.copy_appearance_from(human)
	// Paint and gradient pixels by colour, and blocker pixels, placed where they draw.
	var/list/drawn = list()
	for(var/image/overlay as anything in head.get_hair_overlays())
		if(overlay.layer != -HAIR_LAYER || !overlay.icon)
			continue
		var/icon/drawn_icon = icon(overlay.icon)
		var/kind = PLANE_TO_TRUE(overlay.plane) == EMISSIVE_PLANE ? "blocker" : overlay.color
		for(var/y in 1 to drawn_icon.Height())
			for(var/x in 1 to drawn_icon.Width())
				if(drawn_icon.GetPixel(x, y, "", SOUTH))
					LAZYADDASSOCLIST(drawn, kind, "[x],[y + overlay.pixel_z]")
	TEST_ASSERT_EQUAL(json_encode(sort_list(drawn["#ff8800"])), json_encode(sort_list(expected)), "The paint should draw every painted pixel once, where the tall canvas has it")
	TEST_ASSERT_EQUAL(json_encode(sort_list(drawn["#00ff00"])), json_encode(sort_list(expected)), "The gradient should cover the paint's extra rows too")
	TEST_ASSERT_EQUAL(json_encode(sort_list(drawn["blocker"])), json_encode(sort_list(expected)), "The emissive blocker should cover the paint's extra rows too")

/// A 32 by 32 hair drawing painted in every view, once in its top row and once in its bottom row.
/proc/custom_sprite_tall_hair_test_short_drawing()
	var/grid = "[repeat_string(3, "0")]1[repeat_string(995, "0")]1[repeat_string(24, "0")]"
	var/list/dirs = list()
	for(var/direction in GLOB.custom_style_directions)
		dirs[direction] = custom_sprite_encode_grid(grid, 1)
	return list("version" = 1, "palette" = list("#123456"), "tint" = "#ffffff", "dirs" = dirs, "emissive" = custom_sprite_emissive_settings(FALSE))

/// Imports and restorations give the canvas the height their base style asks for at once, placing short paint as picking that style does.
/datum/unit_test/custom_sprite_tall_hair_candidates/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	var/datum/preference/hairstyle = GLOB.preference_entries[/datum/preference/choiced/hairstyle]
	preferences.write_preference(hairstyle, "Bald")
	var/list/short = custom_sprite_tall_hair_test_short_drawing()
	// A short drawing under a normal style keeps the normal canvas.
	var/datum/custom_sprite_editor/tall_hair_test/normal = allocate(/datum/custom_sprite_editor/tall_hair_test, preferences, "hair")
	var/datum/tgui/normal_ui = allocate(/datum/tgui, mock_client.mob, normal, "CustomHairEditor")
	var/list/bald = normal.workspace.hair_context.Copy()
	TEST_ASSERT(confirm(normal, normal_ui, custom_style_package("hair", null, short, bald), "import"), "A short style should import: [normal.transfer_error]")
	TEST_ASSERT_EQUAL(normal.workspace.height, 32, "A short drawing under a normal style should keep the normal canvas")
	var/normal_frames = json_encode(normal.workspace.layers[1]["data"])
	var/normal_save = json_encode(normal.workspace.serialize_drawing())
	// Picking the tall slot shows where the short paint belongs on the tall canvas.
	TEST_ASSERT(normal.ui_act("setHairStyle", list("style" = CUSTOM_SPRITE_TALL_HAIRSTYLE), normal_ui, null), "The editor should switch to the tall slot")
	var/picked_frames = json_encode(normal.workspace.layers[1]["data"])
	var/list/tall = normal.workspace.hair_context.Copy()
	for(var/source in list("import", "restore"))
		var/datum/custom_sprite_editor/tall_hair_test/editor = allocate(/datum/custom_sprite_editor/tall_hair_test, preferences, "hair")
		var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, editor, "CustomHairEditor")
		TEST_ASSERT(confirm(editor, ui, custom_style_package("hair", null, short, tall), source), "A short style over the tall slot should [source]: [editor.transfer_error]")
		TEST_ASSERT_EQUAL(editor.workspace.height, 48, "The [source] should grow the canvas without the style being picked again")
		TEST_ASSERT(json_encode(editor.workspace.layers[1]["data"]) == picked_frames, "The [source] should place the short paint where picking the tall slot does")
		TEST_ASSERT(json_encode(editor.workspace.serialize_drawing()) == normal_save, "Short paint on the grown canvas should save exactly as it does on a normal one")
		TEST_ASSERT(length(editor.workspace.unsaved_rotations()), "Saving after the [source] should still keep the replaced style as the previous one")
	// Under a normal style again, short paint shrinks a tall canvas back, as picking that style does.
	preferences.write_preference(hairstyle, CUSTOM_SPRITE_TALL_HAIRSTYLE)
	var/datum/custom_sprite_editor/tall_hair_test/shrinking = allocate(/datum/custom_sprite_editor/tall_hair_test, preferences, "hair")
	var/datum/tgui/shrinking_ui = allocate(/datum/tgui, mock_client.mob, shrinking, "CustomHairEditor")
	TEST_ASSERT_EQUAL(shrinking.workspace.height, 48, "The tall slot should open a 48-row canvas")
	TEST_ASSERT(confirm(shrinking, shrinking_ui, custom_style_package("hair", null, short, bald), "import"), "A short style under a normal style should import: [shrinking.transfer_error]")
	TEST_ASSERT_EQUAL(shrinking.workspace.height, 32, "A short drawing under a normal style should shrink a tall canvas")
	TEST_ASSERT(json_encode(shrinking.workspace.layers[1]["data"]) == normal_frames, "The short paint should sit where it does on a normal canvas")

/// Shows a package as an import or a restoration of the previous saved style does, then confirms it. Returns whether it applied.
/datum/unit_test/custom_sprite_tall_hair_candidates/proc/confirm(datum/custom_sprite_editor/editor, datum/tgui/ui, list/package, source)
	if(source == "restore")
		editor.preferences.custom_style_previous = list("hair" = package)
		editor.ui_act("restorePrevious", list(), ui, null)
	else
		editor.show_candidate(package, "import")
	return editor.candidate && editor.ui_act("confirmCandidate", list(), ui, null) && !editor.transfer_error
