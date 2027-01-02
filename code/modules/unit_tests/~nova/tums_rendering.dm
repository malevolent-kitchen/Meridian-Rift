/// Every size has an origin and a final sprite of its own. Replacing an overlay at the same depth changes the insets of them
/// all, on the images players already have.
/datum/unit_test/tums_overlay_replacement/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	wearer.cut_overlays()
	var/mutable_appearance/marker = mutable_appearance('icons/blanks/32x32.dmi', "nothing", layer = 10)
	marker.pixel_w = 5
	marker.pixel_z = 8
	wearer.add_overlay(marker)
	belly.update_belly_sprite(wearer, 12)
	var/list/datum/character_viewer/viewers = list()
	var/list/given = list()
	for(var/size in 1 to 12)
		var/datum/character_viewer/viewer = allocate(/datum/character_viewer, BELLY_CHOICE(size), list())
		viewer.set_eye(wearer)
		viewers += viewer
	for(var/datum/character_viewer/viewer as anything in viewers)
		given += list(viewer.belly_on(wearer))
	var/obj/item/other = allocate(/obj/item)
	other.cut_overlays()
	marker.pixel_w = 9
	other.add_overlay(marker)
	wearer.copy_overlays(other, TRUE)
	TEST_ASSERT_EQUAL(length(wearer.overlays), 1, "Replacement must have the same number of overlays")
	SScharacter_visibility.fire()
	var/list/facings = list("FRONT", "BACK", "HORIZONTAL")
	for(var/size in 1 to 12)
		var/datum/character_viewer/viewer = viewers[size]
		var/list/shown = viewer.belly_on(wearer)
		TEST_ASSERT_EQUAL(length(shown), 3, "Expected three facings of size [size]")
		for(var/index in 1 to 3)
			var/suffix = facings[index]
			var/image/facing = shown[index]
			TEST_ASSERT_EQUAL(facing, given[size][index], "Updating the wearer replaced the viewer's image of [size] [suffix]")
			TEST_ASSERT_EQUAL(length(facing.overlays), 2, "Expected the marker and the final sprite on [size] [suffix]")
			var/mutable_appearance/inset = facing.overlays[1]
			TEST_ASSERT_EQUAL(inset.pixel_w, 9 - facing.pixel_w, "The old marker survived a same-length replacement on [size] [suffix]")
			TEST_ASSERT_EQUAL(inset.pixel_z, 8 - facing.pixel_z, "Wrong vertical inset on [size] [suffix]")
			TEST_ASSERT_EQUAL(inset.blend_mode, BLEND_INSET_OVERLAY, "Missing inset blend mode on [size] [suffix]")
			var/mutable_appearance/sprite = facing.overlays[2]
			TEST_ASSERT_EQUAL(sprite.icon_state, "[belly.base_icon_state]-[size]_[suffix]", "Unexpected sprite on [size] [suffix]")
			TEST_ASSERT_EQUAL(sprite.icon, size > 10 ? belly.worn_icon_64x : belly.worn_icon, "Unexpected sheet on [size] [suffix]")
			TEST_ASSERT_EQUAL(sprite.pixel_w, 0, "The final sprite has a horizontal offset on [size] [suffix]")
			TEST_ASSERT_EQUAL(sprite.pixel_z, 0, "The final sprite has a vertical offset on [size] [suffix]")
	belly.remove_from_user(wearer)
	for(var/datum/character_viewer/viewer as anything in viewers)
		TEST_ASSERT(!length(viewer.belly_on(wearer)), "A removed belly is still shown")

/// A deck change reaches the insets, and later changes still do. Teshari wear every size lower.
/datum/unit_test/tums_overlay_planes/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	wearer.set_species(/datum/species/teshari)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	belly.update_belly_sprite(wearer, 11)
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, BELLY_CHOICE(11), list())
	var/datum/character_viewer/capped = allocate(/datum/character_viewer, BELLY_CHOICE(10), list())
	viewer.set_eye(wearer)
	capped.set_eye(wearer)
	var/image/large = viewer.belly_on(wearer)[3]
	var/image/small = capped.belly_on(wearer)[3]
	TEST_ASSERT_EQUAL(large.pixel_w, -16, "Large sprite lost its horizontal offset")
	TEST_ASSERT_EQUAL(large.pixel_z, -19, "Large sprite lost its vertical offset")
	TEST_ASSERT_EQUAL(small.pixel_z, -3, "Small sprite lost its vertical offset")

	var/mutable_appearance/marker = mutable_appearance('icons/blanks/32x32.dmi', "nothing", layer = 10)
	marker.pixel_z = 7
	marker.plane = GAME_PLANE
	var/slot = wearer.overlays_standing.Find(null)
	TEST_ASSERT(slot, "Missing a free standing overlay slot")
	wearer.overlays_standing[slot] = list(marker)
	wearer.add_overlay(marker)
	wearer.update_z_overlays(1, TRUE)
	SScharacter_visibility.fire()
	var/found = FALSE
	for(var/mutable_appearance/part as anything in large.overlays)
		if(part.icon_state == "nothing" && part.pixel_z == 26 && part.blend_mode == BLEND_INSET_OVERLAY)
			TEST_ASSERT_EQUAL(part.plane, GET_NEW_PLANE(GAME_PLANE, 1), "The inset still points to the old plane")
			found = TRUE
	TEST_ASSERT(found, "The final stack lost the marker")
	wearer.remove_overlay(slot)
	SScharacter_visibility.flush()
	for(var/mutable_appearance/part as anything in large.overlays)
		TEST_ASSERT(part.icon_state != "nothing" || part.pixel_z != 26, "Updates did not resume after the plane change")
	belly.remove_from_user(wearer)

/// The sprites block glows on a plane of their own, which has to follow a deck change too.
/datum/unit_test/tums_sprite_planes/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	belly.update_belly_sprite(wearer, 3)
	// RuntimeStation has no stacked levels, so make the first sprite look like it was drawn on another deck
	var/turf/home = get_turf(wearer)
	var/list/drawn = belly.get_drawn_facings(3)
	var/mutable_appearance/from_below = offset_overlay_tree(drawn[1], GET_TURF_PLANE_OFFSET(home) + 1)
	drawn[1] = from_below.appearance
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, BELLY_CHOICE(3), list())
	viewer.set_eye(wearer)
	var/image/front = viewer.belly_on(wearer)[1]
	wearer.on_changed_z_level(null, home, FALSE)
	SScharacter_visibility.flush()
	var/mutable_appearance/sprite = front.overlays[length(front.overlays)]
	var/mutable_appearance/blocker = sprite.overlays[1]
	TEST_ASSERT_EQUAL(blocker.plane, MUTATE_PLANE(EMISSIVE_PLANE, home), "The sprite still blocks glows on the old deck")

/// Previews draw only the selected size. Clearing it must leave the rest of the dummy alone.
/datum/unit_test/tums_preview/Run()
	var/mob/living/carbon/human/dummy/preview = allocate(/mob/living/carbon/human/dummy)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, preview)
	var/before = length(preview.overlays)
	belly.refresh_overlays(preview, 11)
	TEST_ASSERT_EQUAL(length(preview.overlays), before + 3, "Preview should show three facings")
	belly.refresh_overlays(preview, 2)
	TEST_ASSERT_EQUAL(length(preview.overlays), before + 3, "Refreshing duplicated preview facings")
	belly.refresh_overlays(preview, 0)
	TEST_ASSERT_EQUAL(length(preview.overlays), before, "A zero-size preview kept the previous sprite")
	TEST_ASSERT_NULL(belly.preview_facings, "The preview retained the three images.")

/// Each player sees a belly up to their own cap, or nothing after opting out.
/datum/unit_test/tums_visibility
	parent_type = /datum/unit_test/mock_player_preferences

/datum/unit_test/tums_visibility/Run()
	if(CONFIG_GET(flag/disable_erp_preferences) || CONFIG_GET(flag/disable_tums_preferences))
		TEST_NOTICE(src, "Tums preferences disabled by configuration.")
		return
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/datum/preferences/prefs = create_preferences(allocate(/mob/living/carbon/human/consistent))
	var/list/switches = list(/datum/preference/toggle/master_erp_preferences, /datum/preference/toggle/erp/belly_master, /datum/preference/toggle/erp/belly)
	for(var/setting in switches)
		prefs.write_preference(GLOB.preference_entries[setting], TRUE)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	belly.update_belly_sprite(wearer, 4)
	for(var/limit in list(0, 1, 3, 4, 16))
		prefs.write_preference(GLOB.preference_entries[/datum/preference/numeric/erp_belly_maxsize], limit)
		check_size(prefs, wearer, min(4, limit), "A viewer cap of [limit]")
	for(var/setting in switches)
		prefs.write_preference(GLOB.preference_entries[setting], FALSE)
		check_size(prefs, wearer, 0, "Opting out via [setting]")
		prefs.write_preference(GLOB.preference_entries[setting], TRUE)
		check_size(prefs, wearer, 4, "Opting in again via [setting]")

/// Fails unless a player with these preferences sees a wearer's belly at this size.
/datum/unit_test/tums_visibility/proc/check_size(datum/preferences/prefs, mob/living/carbon/human/wearer, size, what)
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, prefs.character_choices(), list())
	viewer.set_eye(wearer)
	var/list/shown = viewer.belly_on(wearer)
	TEST_ASSERT_EQUAL(length(shown), size ? 3 : 0, "[what] shows a wrong number of facings")
	for(var/image/facing as anything in shown)
		var/mutable_appearance/sprite = facing.overlays[length(facing.overlays)]
		TEST_ASSERT(findtext(sprite.icon_state, "belly-[size]_"), "[what] shows [sprite.icon_state] instead of size [size]")
	qdel(viewer)
	TEST_ASSERT(!length(viewer.belly_on(wearer)), "[what] left a player who quit with a belly")

/// Players who see a belly at the same size share its images. Only a wearer near someone who sees bellies is kept up to date.
/datum/unit_test/tums_sharing/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/datum/component/character_visibility/character = wearer.GetComponent(/datum/component/character_visibility)
	var/datum/character_viewer/first = allocate(/datum/character_viewer, BELLY_CHOICE(4), list())
	var/datum/character_viewer/second = allocate(/datum/character_viewer, BELLY_CHOICE(16), list())
	first.set_eye(wearer)
	second.set_eye(wearer)
	TEST_ASSERT(!character.watched, "Someone without a belly is watched for players who hide nothing")
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	belly.update_belly_sprite(wearer, 4)
	var/list/shown = first.belly_on(wearer)
	TEST_ASSERT(length(shown) == 3 && second.belly_on(wearer) ~= shown, "Two players who see the same size don't share its images")
	belly.update_belly_sprite(wearer, 5)
	TEST_ASSERT(first.belly_on(wearer) ~= shown, "Growing past a player's cap replaced their images")
	TEST_ASSERT(length(second.belly_on(wearer)) == 3 && !(shown[1] in second.images), "Growing didn't show the new size, or left the old one")
	wearer.SetInvisibility(INVISIBILITY_OBSERVER, type)
	TEST_ASSERT(!length(first.belly_on(wearer)), "A player sees the belly of someone they can't see")
	wearer.RemoveInvisibility(type)
	TEST_ASSERT_EQUAL(length(first.belly_on(wearer)), 3, "The belly didn't come back with its wearer")
	belly.update_belly_sprite(wearer, 0)
	TEST_ASSERT(!length(first.belly_on(wearer)) && !character.watched, "A belly of no size is still shown, or its wearer still watched")
	belly.update_belly_sprite(wearer, 4)
	qdel(wearer)
	TEST_ASSERT(!length(first.images) && !length(second.images), "A deleted wearer left images behind")

/// Recoloring a generated sheet must replace the masked pixels immediately.
/datum/unit_test/tums_masks/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	wearer.cut_overlays()
	belly.update_belly_sprite(wearer, 3)
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, BELLY_CHOICE(3), list())
	viewer.set_eye(wearer)
	var/icon/canvas = icon('icons/blanks/32x32.dmi', "nothing")
	canvas.DrawBox("#ff0000", 1, 1, 32, 32)
	var/mutable_appearance/item = mutable_appearance(canvas, layer = -HANDS_LAYER)
	wearer.add_overlay(item)
	SScharacter_visibility.fire()
	var/image/front = viewer.belly_on(wearer)[1]
	var/mutable_appearance/inset = front.overlays[1]
	var/icon/red = icon(inset.icon)
	var/original = front.overlays[2]
	belly.color = "#123456"
	belly.update_belly_sprite(wearer, 3)
	SScharacter_visibility.flush()
	TEST_ASSERT(front.overlays[2] != original, "The belly kept its old color.")
	wearer.cut_overlay(item)
	canvas.DrawBox("#00ff00", 1, 1, 32, 32)
	item.icon = canvas
	wearer.add_overlay(item)
	SScharacter_visibility.fire()
	inset = front.overlays[1]
	var/icon/green = icon(inset.icon)
	var/different = FALSE
	for(var/column in 1 to 32)
		for(var/row in 1 to 32)
			if(red.GetPixel(column, row) != green.GetPixel(column, row))
				different = TRUE
				break
		if(different)
			break
	TEST_ASSERT(different, "The new color reused the previous mask")

	wearer.set_species(/datum/species/teshari)
	wearer.cut_overlays()
	wearer.add_overlay(item)
	belly.update_belly_sprite(wearer, 3)
	SScharacter_visibility.flush()
	inset = front.overlays[1]
	TEST_ASSERT_EQUAL(inset.pixel_z, 3, "The hand mask kept the previous species' offset.")
	belly.remove_from_user(wearer)

/// The body renderer may place arms and hands directly on the mob or in shared holders.
/datum/unit_test/tums_limb_insets/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	wearer.cut_overlays()
	belly.update_belly_sprite(wearer, 3)
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, BELLY_CHOICE(3), list())
	viewer.set_eye(wearer)
	var/list/shown = viewer.belly_on(wearer)
	var/image/front = shown[1]
	var/image/back = shown[2]
	var/mutable_appearance/arm = mutable_appearance('modular/modules/bodyparts/icons/human_parts_greyscale.dmi', "human_l_arm", layer = -BODYPARTS_LAYER)
	var/mutable_appearance/background = mutable_appearance('icons/blanks/32x32.dmi', "below", layer = front.layer - 1)
	wearer.add_overlay(list(background, arm))
	SScharacter_visibility.fire()
	TEST_ASSERT_EQUAL(length(front.overlays), 2, "Only the arm should reach the inset")
	var/mutable_appearance/inset = front.overlays[1]
	TEST_ASSERT_EQUAL(inset.layer, -BODYPARTS_HIGH_LAYER, "The arm lost its raised layer")
	TEST_ASSERT_EQUAL(arm.layer, -BODYPARTS_LAYER, "Masking changed the source arm")

	// The chest belongs behind the front sprite. The raised arm stays visible from either side.
	wearer.cut_overlays()
	var/mutable_appearance/chest = mutable_appearance(arm.icon, "human_chest_m", -BODYPARTS_LAYER)
	var/mutable_appearance/left = mutable_appearance(arm.icon, "human_l_hand", -BODYPARTS_HIGH_LAYER)
	var/mutable_appearance/right = mutable_appearance(arm.icon, "human_r_hand", -BODYPARTS_HIGH_LAYER)
	var/list/grouped = prepare_bodypart_overlays(list(arm, chest, left, right))
	TEST_ASSERT_EQUAL(length(grouped), 2, "Fixture must group low and high bodyparts")
	wearer.add_overlay(grouped)
	SScharacter_visibility.fire()
	for(var/image/facing as anything in list(front, back))
		var/list/expected = facing == back ? list(arm, chest, left, right) : list(arm, left, right)
		TEST_ASSERT_EQUAL(length(facing.overlays), length(expected) + 1, "Grouped bodypart visibility changed")
		for(var/index in 1 to length(expected))
			var/mutable_appearance/source = expected[index]
			inset = facing.overlays[index]
			TEST_ASSERT_EQUAL(inset.icon_state, source.icon_state, "Grouped bodyparts changed order")
			TEST_ASSERT_EQUAL(inset.blend_mode, BLEND_INSET_OVERLAY, "Missing grouped inset blend")
			if(source != chest)
				TEST_ASSERT_EQUAL(inset.layer, -BODYPARTS_HIGH_LAYER, "Grouped arm or hand stayed behind the sprite")
				TEST_ASSERT(inset.icon != source.icon, "Grouped arm or hand did not receive a mask")
	var/mutable_appearance/low_holder = grouped[1]
	TEST_ASSERT_EQUAL(length(low_holder.overlays), 2, "Processing mutated the wearer's bodypart holder")

	// A shifted root must keep its transform and its children together.
	wearer.cut_overlays()
	var/mutable_appearance/shifted = grouped[2]
	shifted.pixel_w = 4
	wearer.add_overlay(shifted)
	SScharacter_visibility.fire()
	TEST_ASSERT_EQUAL(length(front.overlays), 2, "A shifted holder was flattened")
	inset = front.overlays[1]
	TEST_ASSERT_EQUAL(inset.pixel_w, 4, "A shifted holder lost its offset")
	TEST_ASSERT_EQUAL(length(inset.overlays), 2, "A shifted holder lost its children")
	belly.remove_from_user(wearer)
