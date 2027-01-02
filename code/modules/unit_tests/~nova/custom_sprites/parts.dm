/// A drawing painted solid in one color over a marking zone's whole canvas, in every view.
/proc/custom_sprite_test_solid_drawing(zone, color)
	var/width = custom_marking_zone_width(zone)
	var/height = custom_marking_zone_height(zone)
	var/list/directions = list()
	var/grid = custom_sprite_encode_grid(repeat_string(width * height, "1"), 1, width * height)
	for(var/direction in GLOB.custom_style_directions)
		directions[direction] = grid
	return list("version" = custom_sprite_version(width, 1, height), "palette" = list(color), "tint" = height > 32 ? "#ffffff" : null, "dirs" = directions, "emissive" = custom_sprite_emissive_settings(FALSE))

/// Grows body parts from DNA, as a real character's are. `styles` is feature key -> style name.
/proc/custom_sprite_test_parts(mob/living/carbon/human/body, list/styles)
	for(var/feature, style in styles)
		body.dna.mutant_bodyparts[feature] = build_mutant_part(style, list("#654321", "#321654", "#213456"))
	body.dna.species.regenerate_organs(body, visual_only = TRUE)
	body.update_body(is_creating = TRUE)

/// How many pixels of a color a body shows in one view, on a canvas of its markings' size.
/proc/custom_sprite_test_color_shown(mob/living/carbon/human/body, color, direction = SOUTH)
	. = 0
	var/list/size = custom_sprite_markings_canvas(body)
	var/icon/flat = custom_sprite_flat_icon(new /mutable_appearance(body.appearance), direction, size[1], size[2])
	for(var/y in 1 to size[2])
		for(var/x in 1 to size[1])
			if(LOWER_TEXT(flat.GetPixel(x, y)) == color)
				.++

/// Takes one of a body's parts off and puts it on again, so it's drawn after everything else on its limb.
/proc/custom_sprite_test_draw_last(mob/living/carbon/human/body, slot)
	var/obj/item/organ/organ = body.get_organ_slot(slot)
	var/obj/item/bodypart/limb = organ.bodypart_owner
	limb.remove_bodypart_overlay(organ.bodypart_overlay, FALSE)
	limb.add_bodypart_overlay(organ.bodypart_overlay)

/// What a look shows in one view, as text that differs wherever a pixel does.
/proc/custom_sprite_test_pixels(mutable_appearance/look, direction, width, height)
	var/icon/flat = custom_sprite_flat_icon(look, direction, width, height)
	var/list/pixels = list()
	for(var/y in 1 to height)
		for(var/x in 1 to width)
			pixels += flat.GetPixel(x, y) || "clear"
	return pixels.Join(" ")

/// A whole-body editor on a body with a snout and four more parts to paint.
/datum/custom_sprite_editor/markings/unified_test/parts
	/// Feature key -> the style of each part the body grows.
	var/list/styles = list(
		FEATURE_FRILLS = /datum/sprite_accessory/frills/neckfrills::name,
		FEATURE_SPINES = /datum/sprite_accessory/spines/long::name,
		FEATURE_HORNS = /datum/sprite_accessory/horns/ram::name,
		FEATURE_EARS = /datum/sprite_accessory/ears/external/fennec::name,
		FEATURE_SNOUT = /datum/sprite_accessory/snouts/mammal/bigbeak::name,
	)
	/// Whether previews are drawn from the painted body, never composed.
	var/draws_painted_body = FALSE

/datum/custom_sprite_editor/markings/unified_test/parts/create_preview_body()
	var/mob/living/carbon/human/dummy/body = ..()
	custom_sprite_test_parts(body, styles)
	return body

/datum/custom_sprite_editor/markings/unified_test/parts/can_compose_previews()
	return !draws_painted_body && ..()

/// One with ears that need a tall canvas.
/datum/custom_sprite_editor/markings/unified_test/parts/tall
	styles = list(FEATURE_EARS = /datum/sprite_accessory/ears/external/big/bunny_large::name)

/// One with see-through wings, which need a wide canvas, a tail that was put on after them, and horns, which the body draws last. All three have art on one layer.
/datum/custom_sprite_editor/markings/unified_test/parts/late_tail
	styles = list(FEATURE_WINGS = /datum/sprite_accessory/wings/mammal/feathery::name, FEATURE_TAIL = /datum/sprite_accessory/tails/mammal/wagging/vulpkanin/fox::name, FEATURE_HORNS = /datum/sprite_accessory/horns/oni::name)

/datum/custom_sprite_editor/markings/unified_test/parts/late_tail/create_preview_body()
	var/mob/living/carbon/human/dummy/body = ..()
	custom_sprite_test_draw_last(body, ORGAN_SLOT_EXTERNAL_TAIL)
	return body

/// A whole-body editor on a taur with a snout.
/datum/custom_sprite_editor/markings/unified_test/taur_snout/create_preview_body()
	var/mob/living/carbon/human/dummy/body = ..()
	custom_sprite_test_parts(body, list(FEATURE_TAUR = "Cow (Spotted)", FEATURE_SNOUT = /datum/sprite_accessory/snouts/mammal/bigbeak::name))
	return body

/// Shared setup for the body part paint tests.
/datum/unit_test/custom_sprite_parts
	abstract_type = /datum/unit_test/custom_sprite_parts
	priority = TEST_LONGER

/// Does an editor's deferred work until none waits.
/proc/custom_sprite_test_finish_work(datum/custom_sprite_editor/editor)
	COOLDOWN_RESET(editor.preferences.custom_sprite_pace, spacing)
	for(var/attempt in 1 to 200)
		if(editor.run_deferred_work())
			return TRUE
		sleep(world.tick_lag)
	return FALSE

/// The first canvas pixel, as list(x, y), that one zone owns on one map and another owns on a second map of the same body.
/datum/unit_test/custom_sprite_parts/proc/pixel_between(datum/custom_sprite_body_map/map, zone, datum/custom_sprite_body_map/other_map, other_zone, direction = "2")
	var/list/rows = map.regions[direction]
	for(var/y in 0 to length(rows) - 1)
		for(var/x in 0 to length(rows[1]) - 1)
			if(custom_sprite_region_owner(rows, map.zones, x, y) == zone && custom_sprite_region_owner(other_map.regions[direction], other_map.zones, x, y) == other_zone)
				return list(x, y)
	return null

/// On canvases of each width and height, each region's paint shows exactly where the body map says that region is on top and nothing is marked as covering it.
/datum/unit_test/custom_sprite_parts/paint_matches_map
	/// What didn't match.
	var/list/problems = list()

/datum/unit_test/custom_sprite_parts/paint_matches_map/Run()
	var/list/bodies = list(
		"32x32" = list(
			FEATURE_SNOUT = /datum/sprite_accessory/snouts/mammal/bigbeak::name,
			FEATURE_FRILLS = /datum/sprite_accessory/frills/neckfrills::name,
			FEATURE_SPINES = /datum/sprite_accessory/spines/long::name,
			FEATURE_HORNS = /datum/sprite_accessory/horns/ram::name,
			FEATURE_EARS = /datum/sprite_accessory/ears/external/fennec::name,
		),
		"64x32" = list(FEATURE_WINGS = /datum/sprite_accessory/wings/mammal/feathery::name, FEATURE_TAIL = /datum/sprite_accessory/tails/mammal/wagging/vulpkanin/fox::name),
		"64x48" = list(
			FEATURE_TAUR = "Cow (Spotted)",
			FEATURE_EARS = /datum/sprite_accessory/ears/external/big/bunny_large::name,
		),
	)
	for(var/canvas, styles in bodies)
		var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human/consistent)
		// Eyes draw over the head's paint.
		var/obj/item/bodypart/head/head = human.get_bodypart(BODY_ZONE_HEAD)
		head.head_flags &= ~HEAD_EYESPRITES
		custom_sprite_test_parts(human, styles)
		var/list/size = custom_sprite_markings_canvas(human)
		TEST_ASSERT_EQUAL("[size[1]]x[size[2]]", canvas, "The fixture's canvas has another size.")
		var/list/zones = custom_sprite_present_regions(human, parts = TRUE)
		// The zone painted in each color.
		var/list/painted = list()
		human.dna.custom_limb_markings = list()
		for(var/index in 1 to length(zones))
			var/zone = zones[index]
			var/color = custom_sprite_region_color(index)
			painted[color] = zone
			human.dna.custom_limb_markings[zone] = custom_sprite_test_solid_drawing(zone, color)
		human.sync_custom_sprite_appearance(refresh_body = TRUE)
		for(var/feature in styles)
			var/zone = feature == FEATURE_TAUR ? CUSTOM_MARKING_ZONE_TAUR : (feature == FEATURE_EARS ? ORGAN_SLOT_EARS : (feature == FEATURE_WINGS ? ORGAN_SLOT_EXTERNAL_WINGS : null))
			TEST_ASSERT(!zone || (zone in zones), "[canvas]: the fixture has no [zone] region.")
		if(!styles[FEATURE_TAIL])
			compare_pixels(human, zones, painted, canvas)
			continue
		var/list/covered = list()
		for(var/slot in list(ORGAN_SLOT_EXTERNAL_WINGS, ORGAN_SLOT_EXTERNAL_TAIL))
			custom_sprite_test_draw_last(human, slot)
			covered += compare_pixels(human, zones, painted, "[canvas] with the [slot] put on last")
		TEST_ASSERT(covered[2] > covered[1], "A tail put on after the wings must cover some of their paint: [json_encode(covered)]")
	TEST_ASSERT(!length(problems), jointext(problems, " "))

/// Compares what a painted body shows with its map and its covers, and notes what's wrong in `problems`. Returns how many pixels are covered.
/datum/unit_test/custom_sprite_parts/paint_matches_map/proc/compare_pixels(mob/living/carbon/human/human, list/zones, list/painted, fixture)
	. = 0
	var/list/size = custom_sprite_markings_canvas(human)
	var/datum/custom_sprite_body_map/map = custom_sprite_body_map(human, zones, size[1], size[2])
	var/list/looks = custom_sprite_cover_looks(human, list(), parts = TRUE)
	var/mutable_appearance/look = new(human.appearance)
	for(var/direction in GLOB.custom_style_directions)
		var/icon/flat = custom_sprite_flat_icon(look, text2num(direction), size[1], size[2])
		var/list/covers = custom_sprite_cover_rows(looks, direction, map)
		var/list/sheer = map.sheer[direction]
		var/list/wrong = list()
		var/list/rows = map.regions[direction]
		for(var/y in 0 to size[2] - 1)
			for(var/x in 0 to size[1] - 1)
				var/shown = painted[LOWER_TEXT(flat.GetPixel(x + 1, size[2] - y))]
				if(covers && copytext(covers[y + 1], x + 1, x + 2) != "0")
					.++
					if(shown)
						wrong += "[x],[y] is covered and shows [shown]'s paint"
					continue
				var/owner = custom_sprite_region_owner(rows, zones, x, y)
				// An arm and its hand share a limb, so either's paint may show on the other's pixels.
				if(shown == owner || (shown && shown == custom_marking_partner(owner)))
					continue
				if(owner && ((y * size[1] + x + 1) in sheer))
					continue
				wrong += "[x],[y] is [owner || "nobody"]'s and shows [shown || "no"] paint"
		if(length(wrong))
			problems += "[fixture], view [direction]: [length(wrong)] pixels don't match the map. [jointext(wrong.Copy(1, min(6, length(wrong) + 1)), "; ")]"

/// Previews composed from slices show what the painted body does: on each size of canvas that composes them, with glowing paint, and with a tail drawn over the paint of see-through wings. Switching between the two ways always shows the draft as it is.
/datum/unit_test/custom_sprite_parts/composed_previews/Run()
	for(var/editor_type in typesof(/datum/custom_sprite_editor/markings/unified_test/parts))
		var/datum/client_interface/mock_client = allocate(/datum/client_interface)
		var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
		preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
		// New characters get a random hairstyle, and some reach above the canvas.
		preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/hairstyle], /datum/sprite_accessory/hair/bedhead::name)
		preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/allow_emissives], TRUE)
		preferences.preview_pref = PREVIEW_PREF_NAKED
		var/datum/custom_sprite_editor/markings/unified_test/parts/editor = new editor_type(preferences, BODY_ZONE_CHEST)
		LAZYSET(preferences.custom_sprite_editors, "markings", editor)
		var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = editor.workspace
		var/list/pixels = list()
		var/list/glowing = canvas.emissive.Copy()
		for(var/index in 1 to length(editor.region_zones))
			var/zone = editor.region_zones[index]
			pixels[zone] = custom_sprite_zone_pixels(zone, custom_sprite_test_solid_drawing(zone, custom_sprite_region_color(index)))
			// A hand's paint also covers its arm's, so they glow together.
			glowing[zone] = custom_sprite_emissive_settings(!!(editor.region_zones.Find(GLOB.custom_marking_hand_arms[zone] || zone) % 2))
		canvas.replace_zones(pixels, "Paint", canvas.markings_context, glowing)
		editor.lights_off = TRUE
		editor.refresh_preview(push = FALSE)
		TEST_ASSERT(editor.preview_composed, "[editor_type]: the fixture's previews must be composed.")
		if(editor.styles[FEATURE_WINGS])
			TEST_ASSERT(length(canvas.body_map.sheer["1"]), "The fixture's wings must be see-through.")
		if(editor.styles[FEATURE_TAIL])
			TEST_ASSERT(covers_on_one_layer(editor), "The fixture's tail must cover some of the wings' paint on its own layer.")
		// The first preview is drawn from the body's own sprites, later ones from the slices' files. The game keeps files it has read, so each time's pictures need names of their own.
		var/picture_name = editor.picture_name
		var/list/composed = list()
		if(editor.styles[FEATURE_TAIL])
			editor.draw_previews(GLOB.custom_style_directions)
			composed["sprites"] = read_pictures(editor, canvas.width, canvas.height)
		editor.draw_waiting_views()
		TEST_ASSERT_EQUAL(length(editor.slice_files), 2, "[editor_type]: the slices and their glow must have a file each.")
		editor.picture_name += "_filed"
		editor.composed_frames = list()
		editor.refresh_preview(push = FALSE)
		TEST_ASSERT(!editor.stale_previews["2"] && length(editor.stale_previews) == 3, "[editor_type]: the view shown must be drawn at once, and only that one.")
		editor.draw_waiting_views()
		TEST_ASSERT(!length(editor.stale_previews), "[editor_type]: the background work must draw the other views.")
		composed["files"] = read_pictures(editor, canvas.width, canvas.height)
		editor.picture_name += "_drawn"
		editor.draws_painted_body = TRUE
		editor.refresh_preview(push = FALSE)
		editor.draw_previews(GLOB.custom_style_directions)
		TEST_ASSERT(!editor.preview_composed, "[editor_type]: the other previews must be drawn from the painted body.")
		TEST_ASSERT_EQUAL("[editor.preview_width]x[editor.preview_height]", "[canvas.width]x[canvas.height]", "[editor_type]: the fixture's pictures must be of one size.")
		var/list/drawn = read_pictures(editor, canvas.width, canvas.height)
		for(var/source, views in composed)
			for(var/view, pictures in views)
				var/list/wrong = differences(pictures[1], drawn[view][1])
				TEST_ASSERT(!length(wrong), "[editor_type], view [view], from the [source]: [length(wrong)] composed pixels aren't the painted body's. [jointext(wrong.Copy(1, min(6, length(wrong) + 1)), "; ")]")
				var/list/lit = pictures[2]
				TEST_ASSERT(length(lit), "[editor_type], view [view], from the [source]: some of the paint must glow.")
				lit ^= drawn[view][2]
				TEST_ASSERT(!length(lit), "[editor_type], view [view], from the [source]: [length(lit)] pixels don't glow as the painted body's do: [jointext(lit.Copy(1, min(6, length(lit) + 1)), "; ")]")
		// As on a canvas that undo takes back under the colour limit and redo over it.
		var/painted = editor.preview_urls["2"]
		canvas.undo(1)
		editor.draws_painted_body = FALSE
		editor.refresh_preview(push = FALSE)
		TEST_ASSERT(editor.preview_composed && editor.preview_urls["2"] != painted, "[editor_type]: undone paint must leave the preview.")
		canvas.redo(1)
		editor.draws_painted_body = TRUE
		editor.refresh_preview(push = FALSE)
		TEST_ASSERT_EQUAL(editor.preview_urls["2"], painted, "[editor_type]: redone paint must show again.")
		// Closing deletes the pictures of every name that begins with this one.
		editor.picture_name = picture_name
		editor.finish(FALSE)

/// Whether anything covers a part's paint in the part's own slice in an editor's right view.
/datum/unit_test/custom_sprite_parts/composed_previews/proc/covers_on_one_layer(datum/custom_sprite_editor/markings/editor)
	var/list/covers = editor.cover_rows_for("4")
	var/datum/custom_sprite_body_map/map = editor.slices_map
	for(var/y in 1 to length(covers))
		for(var/x in 1 to map.width)
			if(editor.covered_paint["[copytext(covers[y], x, x + 1)][copytext(map.regions["4"][y], x, x + 1)][copytext(map.depths["4"][y], x, x + 1)]"])
				return TRUE
	return FALSE

/// Direction -> list(an editor's preview picture, the pixels its glow lights).
/datum/unit_test/custom_sprite_parts/composed_previews/proc/read_pictures(datum/custom_sprite_editor/markings/editor, width, height)
	. = list()
	for(var/view in GLOB.custom_style_directions)
		var/list/lit = editor.glow_urls[view] ? custom_sprite_test_lit_pixels(custom_sprite_picture_icon(custom_sprite_picture_path("[editor.picture_name]_glow", view, "[width]x[height]"))) : list()
		.[view] = list(custom_sprite_picture_icon(custom_sprite_picture_path("[editor.picture_name]_preview", view, "[width]x[height]")), lit)

/// Where two pictures of one size differ, with both colors. A see-through pixel may be rounded another way.
/datum/unit_test/custom_sprite_parts/composed_previews/proc/differences(icon/first, icon/second)
	. = list()
	for(var/x in 1 to first.Width())
		for(var/y in 1 to first.Height())
			var/color = first.GetPixel(x, y)
			var/other = second.GetPixel(x, y)
			if(color == other)
				continue
			var/list/channels = rgb2num(color || "#00000000")
			var/list/other_channels = rgb2num(other || "#00000000")
			for(var/channel in 1 to 4)
				if(abs((length(channels) < channel ? 255 : channels[channel]) - (length(other_channels) < channel ? 255 : other_channels[channel])) > 3)
					. += "[x],[y] is [color || "clear"], not [other || "clear"]"
					break

/// Hiding the parts gives their pixels to the body behind, and showing them again keeps both paints. Undo and redo go back to how the canvas showed the body at each step. Saving and reopening keep it all.
/datum/unit_test/custom_sprite_parts/hide_and_show/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/custom_sprite_palette], list("#ff0000", "#00ff00"))
	preferences.preview_pref = PREVIEW_PREF_NAKED
	var/datum/custom_sprite_editor/markings/unified_test/parts/editor = new(preferences, ORGAN_SLOT_EXTERNAL_SNOUT)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	var/datum/tgui/ui = allocate(/datum/tgui, mock_client.mob, editor, "CustomMarkingsEditor")
	TEST_ASSERT_EQUAL(editor.selected_zone, ORGAN_SLOT_EXTERNAL_SNOUT, "The editor must open on the region asked for.")
	TEST_ASSERT(editor.region_zones.Find(ORGAN_SLOT_EXTERNAL_SNOUT) > 9, "The fixture's snout needs a region past the ninth: [json_encode(editor.region_zones)]")
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = editor.workspace
	var/datum/custom_sprite_body_map/with_parts = canvas.body_map
	var/datum/custom_sprite_body_map/without = custom_sprite_body_map(editor.preview_body, custom_sprite_present_regions(editor.preview_body), canvas.width, canvas.height)
	var/list/point = pixel_between(with_parts, ORGAN_SLOT_EXTERNAL_SNOUT, without, BODY_ZONE_HEAD)
	TEST_ASSERT(point, "The fixture's snout must have a pixel in front of the head.")
	var/shown = editor.ui_data(mock_client.mob)["exposure"]
	TEST_ASSERT(canvas.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "#ff0000ff", "points" = list(point), "exposure" = shown)), "Painting the snout must work.")
	editor.draft_edited()

	TEST_ASSERT(editor.ui_act("toggleParts", list(), ui, null), "Hiding the parts must update the window.")
	TEST_ASSERT(editor.ui_data(mock_client.mob)["bodyChanging"], "The window must hear that the canvas still shows the parts.")
	TEST_ASSERT(custom_sprite_test_finish_work(editor), "Hiding the parts must finish.")
	TEST_ASSERT(!editor.ui_data(mock_client.mob)["bodyChanging"], "The window must hear that the canvas has caught up.")
	TEST_ASSERT(!(ORGAN_SLOT_EXTERNAL_SNOUT in editor.region_zones), "Hidden parts must leave the canvas.")
	TEST_ASSERT_EQUAL(editor.selected_zone, BODY_ZONE_HEAD, "The selection must move to the limb behind the hidden part.")
	TEST_ASSERT_EQUAL(custom_sprite_region_owner(canvas.region_map["2"], canvas.region_zones, point[1], point[2]), BODY_ZONE_HEAD, "The pixel behind a hidden part must be the limb's.")
	TEST_ASSERT_EQUAL(canvas.layers[1]["data"]["2"][point[2] + 1][point[1] + 1], "#00000000", "A hidden part's paint must leave the canvas.")
	TEST_ASSERT(!canvas.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "#00ff00ff", "points" = list(point), "exposure" = shown)), "A stroke drawn while the parts still showed must be refused.")
	TEST_ASSERT(canvas.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "#00ff00ff", "points" = list(point), "exposure" = editor.ui_data(mock_client.mob)["exposure"])), "Painting behind a hidden part must work.")
	editor.draft_edited()

	TEST_ASSERT(editor.ui_act("toggleParts", list(), ui, null), "Showing the parts must update the window.")
	TEST_ASSERT(custom_sprite_test_finish_work(editor), "Showing the parts must finish.")
	TEST_ASSERT_EQUAL(canvas.layers[1]["data"]["2"][point[2] + 1][point[1] + 1], "#ff0000ff", "The part must show its own paint again.")
	check_drafts(editor, point, "#ff0000", "#00ff00", "with both painted")

	editor.ui_act("spriteEditorCommand", list("command" = "undo", "count" = 1), ui, null)
	TEST_ASSERT(editor.hide_parts, "Undoing a stroke made behind hidden parts must hide them again.")
	TEST_ASSERT(!editor.ui_data(mock_client.mob)["bodyChanging"], "Undo must leave the canvas free for the next one.")
	TEST_ASSERT_EQUAL(canvas.layers[1]["data"]["2"][point[2] + 1][point[1] + 1], "#00000000", "The undone stroke must leave the canvas.")
	check_drafts(editor, point, "#ff0000", null, "after one undo")
	editor.ui_act("spriteEditorCommand", list("command" = "undo", "count" = 1), ui, null)
	TEST_ASSERT(!editor.hide_parts, "Undoing a stroke on a part must show the parts again.")
	check_drafts(editor, point, null, null, "after two undos")
	editor.ui_act("spriteEditorCommand", list("command" = "redo", "count" = 2), ui, null)
	TEST_ASSERT(editor.hide_parts, "Redoing a stroke made behind hidden parts must hide them again.")
	check_drafts(editor, point, "#ff0000", "#00ff00", "after redoing both")
	TEST_ASSERT(custom_sprite_test_finish_work(editor), "The guides must follow undo and redo.")

	TEST_ASSERT(editor.save_drawing(), "Saving must succeed: [editor.save_error]")
	editor.finish(FALSE)
	TEST_ASSERT_EQUAL(json_encode(assoc_to_keys(preferences.custom_limb_markings)), json_encode(list(BODY_ZONE_HEAD, ORGAN_SLOT_EXTERNAL_SNOUT)), "Only the painted regions must be saved.")
	editor = new(preferences, BODY_ZONE_CHEST)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	TEST_ASSERT_EQUAL(editor.workspace.layers[1]["data"]["2"][point[2] + 1][point[1] + 1], "#ff0000ff", "A reopened canvas must show the part's paint.")
	check_drafts(editor, point, "#ff0000", "#00ff00", "after reopening")
	editor.finish(FALSE)

/// Checks what the snout and the head would save at one canvas pixel in the Front view.
/datum/unit_test/custom_sprite_parts/hide_and_show/proc/check_drafts(datum/custom_sprite_editor/markings/editor, list/point, snout, head, when)
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = editor.workspace
	var/list/results = editor.region_results()
	var/list/expected = list()
	expected[ORGAN_SLOT_EXTERNAL_SNOUT] = snout
	expected[BODY_ZONE_HEAD] = head
	for(var/zone, color in expected)
		var/list/pixels = custom_sprite_drawing_pixels(results[zone]?["drawing"])
		TEST_ASSERT_EQUAL(pixels["2"][custom_sprite_region_position(zone, point[1], point[2], canvas.width, canvas.height)], color, "The [zone] must have the right paint [when].")

/// Paint on a genital stays saved while ERP is off, even if the player paints and saves other markings in the meantime.
/datum/unit_test/custom_sprite_parts/erp_off_keeps_paint
	/// Whether the config had ERP disabled before the test.
	var/configured

/datum/unit_test/custom_sprite_parts/erp_off_keeps_paint/New()
	..()
	configured = CONFIG_GET(flag/disable_erp_preferences)
	CONFIG_SET(flag/disable_erp_preferences, FALSE)

/datum/unit_test/custom_sprite_parts/erp_off_keeps_paint/Destroy()
	CONFIG_SET(flag/disable_erp_preferences, configured)
	return ..()

/datum/unit_test/custom_sprite_parts/erp_off_keeps_paint/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	mock_client.prefs = preferences
	var/test_path = "tmp/custom_sprite_erp_off_[REF(src)].json"
	allocate(/datum/custom_sprite_test_files, test_path)
	QDEL_NULL(preferences.custom_sprite_savefile)
	preferences.custom_sprite_savefile = new(test_path)
	preferences.custom_sprite_slot = null
	preferences.load_and_save = TRUE
	preferences.preview_pref = PREVIEW_PREF_NAKED
	var/datum/preference/erp_switch = GLOB.preference_entries[/datum/preference/toggle/master_erp_preferences]
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/allow_mismatched_parts], TRUE)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/genital/breasts], /datum/sprite_accessory/genital/breasts/pair::name)
	preferences.write_preference(erp_switch, TRUE)
	var/problem = preferences.commit_custom_style(custom_style_package("markings", ORGAN_SLOT_BREASTS, custom_sprite_test_solid_drawing(ORGAN_SLOT_BREASTS, "#12ab34"), null), preferences.default_slot)
	TEST_ASSERT(!problem, "The fixture's paint must save: [problem]")
	var/painted = json_encode(preferences.custom_limb_markings[ORGAN_SLOT_BREASTS])
	var/datum/custom_sprite_editor/markings/unified_test/editor = new(preferences, BODY_ZONE_CHEST)
	TEST_ASSERT(ORGAN_SLOT_BREASTS in editor.region_zones, "With ERP on, the editor must show the breasts: [json_encode(editor.region_zones)]")
	editor.finish(FALSE)

	preferences.update_preference(erp_switch, FALSE)
	editor = new(preferences, BODY_ZONE_CHEST)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	TEST_ASSERT(!(ORGAN_SLOT_BREASTS in editor.region_zones), "With ERP off, the editor must not show the breasts.")
	TEST_ASSERT(custom_sprite_test_paint_region(editor, BODY_ZONE_CHEST), "The chest must take paint.")
	TEST_ASSERT(editor.save_drawing(), "Saving the chest must succeed: [editor.save_error]")
	editor.finish(FALSE)

	// Load it from the file again
	QDEL_NULL(preferences.custom_sprite_savefile)
	preferences.custom_sprite_savefile = new(test_path)
	preferences.custom_sprite_slot = null
	preferences.load_custom_sprites()
	preferences.update_preference(erp_switch, TRUE)
	TEST_ASSERT(preferences.custom_limb_markings?[BODY_ZONE_CHEST], "The chest's paint must be saved.")
	TEST_ASSERT_EQUAL(json_encode(preferences.custom_limb_markings[ORGAN_SLOT_BREASTS]), painted, "Saving other markings with ERP off lost the breasts' paint.")
	preferences.custom_sprite_savefile.path = null
	preferences.load_and_save = FALSE

/// A stroke on a hand takes the arm's paint under it too. Undo brings both back, however the canvas has shown the body since.
/datum/unit_test/custom_sprite_parts/covered_paint/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	var/list/zones = list(BODY_ZONE_L_ARM, BODY_ZONE_PRECISE_L_HAND)
	preferences.load_custom_sprites()
	preferences.custom_limb_markings = list()
	for(var/zone in zones)
		preferences.custom_limb_markings[zone] = custom_sprite_test_solid_drawing(zone, "#12ab34")
	var/datum/custom_sprite_editor/markings/unified_test/parts/editor = new(preferences, BODY_ZONE_PRECISE_L_HAND)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	var/datum/sprite_editor_workspace/custom_sprite/regions/canvas = editor.workspace
	var/list/point = custom_sprite_test_region_pixel(editor, BODY_ZONE_PRECISE_L_HAND)
	TEST_ASSERT(point, "The fixture needs a hand to paint.")
	canvas.update_palette(canvas.palette | "#00ff00")
	var/before = read_paint(canvas, zones, point)
	TEST_ASSERT_EQUAL(before, "#12ab34 #12ab34", "The fixture's arm must have paint under its hand's.")
	for(var/presses in 0 to 1)
		TEST_ASSERT(canvas.new_transaction(list("type" = "pencil", "layer" = 1, "dir" = "2", "color" = "#00ff00ff", "points" = list(point))), "Painting the hand must work.")
		TEST_ASSERT(read_paint(canvas, zones, point) != before, "The stroke must change the draft.")
		for(var/_press in 1 to presses)
			editor.hide_parts = !editor.hide_parts
			editor.rebuild_resources(reuse_body = TRUE)
		canvas.undo(1)
		TEST_ASSERT_EQUAL(read_paint(canvas, zones, point), before, "Undo must bring back all the paint a stroke covered, after [presses] presses of the Parts button.")
		if(editor.hide_parts)
			editor.hide_parts = FALSE
			editor.rebuild_resources(reuse_body = TRUE)
	editor.finish(FALSE)

/// The paint some zones have in the draft at one canvas pixel of the Front view.
/datum/unit_test/custom_sprite_parts/covered_paint/proc/read_paint(datum/sprite_editor_workspace/custom_sprite/regions/canvas, list/zones, list/point)
	var/list/pixels = canvas.draft_pixels()
	var/list/colors = list()
	for(var/zone in zones)
		colors += pixels[zone]["2"][custom_sprite_region_position(zone, point[1], point[2], canvas.width, canvas.height)] || "none"
	return jointext(colors, " ")

/// Height moves a taur's head and stretches its limbs, and pictures leave the stretching out. So the guide keeps the body at average height, where every part is on the pixels it's painted on.
/datum/unit_test/custom_sprite_parts/height/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	var/list/pictures = list()
	for(var/height in list("Average", "Tallest"))
		preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/mob_height], height)
		var/datum/custom_sprite_editor/markings/unified_test/taur_snout/editor = new(preferences, ORGAN_SLOT_EXTERNAL_SNOUT)
		LAZYSET(preferences.custom_sprite_editors, "markings", editor)
		TEST_ASSERT_EQUAL(editor.selected_zone, ORGAN_SLOT_EXTERNAL_SNOUT, "The fixture must have a snout to paint.")
		for(var/direction in list("2", "4"))
			var/picture = custom_sprite_test_pixels(editor.guide_appearance, text2num(direction), editor.workspace.width, editor.workspace.height)
			pictures[direction] ||= picture
			TEST_ASSERT(pictures[direction] == picture, "[height], view [direction]: the guide must show the body where the canvas's regions are.")
		TEST_ASSERT(height == "Average" || editor.preview_body.mob_height == HUMAN_HEIGHT_TALLEST, "The fixture's body must be tall.")
		editor.finish(FALSE)

/// A part's paint goes where the organ goes, comes back from DNA with a new one, and fits itself to another style.
/datum/unit_test/custom_sprite_parts/organ_carries_paint/Run()
	var/color = "#12ab34"
	var/mob/living/carbon/human/owner = allocate(/mob/living/carbon/human/consistent)
	owner.dna.custom_limb_markings = list(ORGAN_SLOT_EXTERNAL_SNOUT = custom_sprite_test_solid_drawing(ORGAN_SLOT_EXTERNAL_SNOUT, color))
	owner.sync_custom_sprite_appearance()
	custom_sprite_test_parts(owner, list(FEATURE_SNOUT = /datum/sprite_accessory/snouts/mammal/bigbeak::name))
	var/obj/item/organ/snout/snout = owner.get_organ_slot(ORGAN_SLOT_EXTERNAL_SNOUT)
	TEST_ASSERT(snout, "The fixture needs a real snout.")
	TEST_ASSERT(custom_sprite_test_color_shown(owner, color), "A grown snout must show the paint in its owner's DNA.")
	snout.Remove(owner)
	TEST_ASSERT(!custom_sprite_test_color_shown(owner, color), "A removed snout must take its paint along.")

	var/mob/living/carbon/human/recipient = allocate(/mob/living/carbon/human/consistent)
	snout.Insert(recipient)
	TEST_ASSERT(custom_sprite_test_color_shown(recipient, color), "A transplanted snout must keep its paint.")
	TEST_ASSERT(!length(recipient.dna.custom_limb_markings), "A transplanted snout's paint must stay out of its new owner's DNA.")
	recipient.update_body(is_creating = TRUE)
	TEST_ASSERT(custom_sprite_test_color_shown(recipient, color), "A transplanted snout must keep its paint when its new owner's body is redrawn.")

	custom_sprite_test_parts(owner, list(FEATURE_SNOUT = /datum/sprite_accessory/snouts/mammal/bigbeak::name))
	var/whole = custom_sprite_test_color_shown(owner, color, EAST)
	TEST_ASSERT(whole, "A regrown snout must get its paint back.")
	custom_sprite_test_parts(owner, list(FEATURE_SNOUT = /datum/sprite_accessory/snouts/mammal/bigbeakshort::name))
	var/shorter = custom_sprite_test_color_shown(owner, color, EAST)
	TEST_ASSERT(shorter && shorter < whole, "A smaller snout must show the paint that fits it: [shorter] pixels against [whole].")

/// A snout restyled in the round can draw on other layers than its type does, and the salon's preview body draws it there too.
/datum/unit_test/custom_sprite_parts/restyled_snout/Run()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human/consistent)
	custom_sprite_test_parts(human, list(FEATURE_SNOUT = /datum/sprite_accessory/snouts/mammal/bigbeak::name))
	var/obj/item/organ/snout/snout = human.get_organ_slot(ORGAN_SLOT_EXTERNAL_SNOUT)
	snout.simple_change_sprite(/datum/sprite_accessory/snouts/mammal/top/fbigbeak)
	var/list/zones = list(ORGAN_SLOT_EXTERNAL_SNOUT)
	var/drawn = custom_sprite_part_images_key(custom_sprite_part_images(human, zones))
	TEST_ASSERT(drawn, "The fixture's restyled snout must draw something.")
	var/mob/living/carbon/human/dummy/preview = custom_sprite_salon_dummy(human)
	allocated += preview
	TEST_ASSERT_EQUAL(custom_sprite_part_images_key(custom_sprite_part_images(preview, zones)), drawn, "The preview body must draw the snout as its owner does.")

/// Paint on a part that moves keeps to its art in every frame.
/datum/unit_test/custom_sprite_parts/moving_part/Run()
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human/consistent)
	custom_sprite_test_parts(human, list(FEATURE_HEAD_ACCESSORY = /datum/sprite_accessory/head_accessory/halo/halo_double::name))
	var/obj/item/organ/halo = human.get_organ_slot(ORGAN_SLOT_EXTERNAL_HEAD_ACCESSORY)
	TEST_ASSERT(halo, "The fixture needs a real halo.")
	var/list/drawing = custom_sprite_test_solid_drawing(ORGAN_SLOT_EXTERNAL_HEAD_ACCESSORY, "#12ab34")
	var/datum/custom_part_paint/paint = new(drawing, custom_sprite_hash(drawing))
	var/moves = FALSE
	var/datum/bodypart_overlay/mutant/halo_overlay = halo.bodypart_overlay
	for(var/mutable_appearance/image as anything in halo_overlay.unpainted_images(halo.bodypart_owner))
		var/list/images = list(image)
		var/cut = paint.cut(images, paint.cut_key(images))
		if(!cut)
			continue
		var/icon/previous
		for(var/frame in 1 to 2)
			var/icon/art = icon(image.icon, image.icon_state, SOUTH, frame)
			var/icon/painted = icon(cut, "", SOUTH, frame)
			for(var/x in 1 to art.Width())
				for(var/y in 1 to art.Height())
					var/drawn = !!art.GetPixel(x, y)
					TEST_ASSERT_EQUAL(!!painted.GetPixel(x, y), drawn, "[image.icon_state], frame [frame]: the paint left the art at [x],[y].")
					if(!moves && previous && drawn != !!previous.GetPixel(x, y))
						moves = TRUE
			previous = art
	TEST_ASSERT(moves, "The fixture's halo must move.")

	// The half behind the head only reaches this pixel in its second frame.
	drawing = custom_sprite_test_region_drawing(list(list(10, 1, "#12ab34")))
	drawing["dirs"] = list("2" = drawing["dirs"]["2"])
	paint = new(drawing, custom_sprite_hash(drawing))
	for(var/mutable_appearance/image as anything in halo_overlay.unpainted_images(halo.bodypart_owner))
		var/list/images = list(image)
		TEST_ASSERT(paint.cut(images, paint.cut_key(images)), "[image.icon_state]: the paint is gone, though one of its frames shows it.")

/// A part's drawing goes through style files whole, and only at a size its zone has. An import keeps the paint outside the part it's put on.
/datum/unit_test/custom_sprite_parts/transfer/Run()
	var/list/other_sizes = list(
		ORGAN_SLOT_EXTERNAL_SNOUT = ORGAN_SLOT_EXTERNAL_WINGS,
		ORGAN_SLOT_EXTERNAL_WINGS = ORGAN_SLOT_EARS,
		ORGAN_SLOT_EARS = ORGAN_SLOT_EXTERNAL_SNOUT,
	)
	for(var/zone, other_zone in other_sizes)
		var/list/drawing = custom_sprite_test_solid_drawing(zone, "#12ab34")
		drawing["emissive"] = custom_sprite_emissive_settings(TRUE)
		var/list/package = custom_style_package("markings", zone, drawing, null)
		var/list/result = custom_style_parse(custom_style_export_text(package))
		TEST_ASSERT(!result["error"], "A [zone] export must import: [result["error"]]")
		TEST_ASSERT_EQUAL(custom_style_package_hash(result["package"]), custom_style_package_hash(package), "A [zone] drawing must come back unchanged.")
		TEST_ASSERT(custom_style_parse(custom_style_export_text(custom_style_package("markings", other_zone, drawing, null)))["error"], "A [zone] drawing must not import as [other_zone].")

	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/allow_emissives], TRUE)
	var/datum/custom_sprite_editor/markings/unified_test/parts/editor = new(preferences, BODY_ZONE_HEAD)
	LAZYSET(preferences.custom_sprite_editors, "markings", editor)
	var/list/imported = list()
	for(var/zone in list(ORGAN_SLOT_EXTERNAL_SNOUT, ORGAN_SLOT_EARS))
		imported[zone] = custom_style_package("markings", zone, custom_sprite_test_solid_drawing(zone, "#12ab34"), null)
	TEST_ASSERT(editor.show_region_candidate(imported, "import"), "Paint outside a part must not refuse an import: [editor.transfer_error]")
	TEST_ASSERT(editor.apply_candidate(), "The import must apply: [editor.transfer_error]")
	editor.draft_changed()
	for(var/zone, package in imported)
		TEST_ASSERT_EQUAL(custom_style_package_hash(editor.region_package(zone, editor.region_results())), custom_style_package_hash(package), "The [zone] must keep all of the imported paint.")
	editor.workspace.undo(1)
	editor.draft_changed()
	for(var/zone in imported)
		TEST_ASSERT(!editor.region_results()[zone]["drawing"], "Undoing the import must take the [zone]'s paint off again.")

	// The character still wears the parts that are hidden on the canvas, so an import that only makes their paint glow shows on it.
	editor.hide_parts = TRUE
	editor.rebuild_resources(reuse_body = TRUE)
	for(var/glows in list(FALSE, TRUE))
		var/list/drawing = custom_sprite_test_solid_drawing(ORGAN_SLOT_EXTERNAL_SNOUT, "#12ab34")
		drawing["emissive"] = custom_sprite_emissive_settings(glows)
		TEST_ASSERT(editor.show_region_candidate(list(ORGAN_SLOT_EXTERNAL_SNOUT = custom_style_package("markings", ORGAN_SLOT_EXTERNAL_SNOUT, drawing, null)), "import") && editor.apply_candidate(), "A hidden part must take an import: [editor.transfer_error]")
		editor.draft_changed()
		editor.view_glow_slice_recipes()
		TEST_ASSERT_EQUAL(!!editor.glow_slices_lit, glows, "The preview must follow whether a hidden part's imported paint glows.")
	editor.finish(FALSE)

/// Shared setup for the tests of paint on genitals.
/datum/unit_test/dirt_test/part_paint
	abstract_type = /datum/unit_test/dirt_test/part_paint
	priority = TEST_LONGER

/// Gives a body one of each genital that takes paint, all bare. Returns whether it has them all.
/datum/unit_test/dirt_test/part_paint/proc/make_genitals(mob/living/carbon/human/body)
	return make_breasts(body, 5) && configure_test_penis(body) && make_testicles(body) && make_butt(body) \
		&& make_genital(body, /obj/item/organ/genital/vagina, ORGAN_SLOT_VAGINA, /datum/sprite_accessory/genital/vagina/human::name, list("vagina_uses_skincolor" = FALSE, "vagina_uses_skintones" = FALSE))

/// Paints zones of a body solid, each in its own color and glowing, and redraws it.
/datum/unit_test/dirt_test/part_paint/proc/paint_zones(mob/living/carbon/human/body, list/zones)
	body.dna.custom_limb_markings = list()
	for(var/index in 1 to length(zones))
		var/list/drawing = custom_sprite_test_solid_drawing(zones[index], custom_sprite_region_color(index))
		drawing["emissive"] = custom_sprite_emissive_settings(TRUE)
		body.dna.custom_limb_markings[zones[index]] = drawing
	body.sync_custom_sprite_appearance(refresh_body = TRUE)

/// A player who hides a genital sees neither its paint nor the paint's glow. The body keeps both, for everyone else.
/datum/unit_test/dirt_test/part_paint/hidden_genitals/Run()
	var/list/slots = list(ORGAN_SLOT_BREASTS, ORGAN_SLOT_PENIS, ORGAN_SLOT_TESTICLES, ORGAN_SLOT_VAGINA, ORGAN_SLOT_BUTT)
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT(make_genitals(body), "The fixture needs every genital.")
	paint_zones(body, slots)
	// Slot -> the icons only its paint draws, each to how often: once for the paint and once for its glow.
	var/list/paint_icons = list()
	for(var/slot in slots)
		var/obj/item/organ/genital/part = body.get_organ_slot(slot)
		var/datum/bodypart_overlay/mutant/look = part.bodypart_overlay
		var/list/icons = drawn_icons(look.get_all_overlays(part.bodypart_owner))
		icons -= drawn_icons(look.unpainted_overlays(part.bodypart_owner))
		TEST_ASSERT(length(icons), "The [slot] must draw its paint.")
		paint_icons[slot] = icons
	var/list/drawn = drawn_icons(body.overlays)
	for(var/slot, icons in paint_icons)
		for(var/picture, times in icons)
			TEST_ASSERT_EQUAL(times, 2, "The [slot]'s paint must draw itself and its glow.")
			TEST_ASSERT_EQUAL(drawn[picture], times, "The body must draw all of the [slot]'s paint.")
	for(var/slot in slots)
		var/datum/character_viewer/viewer = allocate(/datum/character_viewer, SScharacter_visibility.part_names[drawn_part_name(slot)], list())
		viewer.set_eye(body)
		var/image/shown = viewer.look_of(body)
		TEST_ASSERT(shown, "A player who hides the [slot] must be shown another look.")
		drawn = drawn_icons(shown.overlays)
		qdel(viewer)
		for(var/other, icons in paint_icons)
			for(var/picture, times in icons)
				TEST_ASSERT_EQUAL(drawn[picture] || 0, other == slot ? 0 : times, "What a player who hides the [slot] sees of the [other]'s paint is wrong.")
