/// Replacing an overlay at the same depth must immediately change the matching inset.
/datum/unit_test/tums_overlay_replacement/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	wearer.cut_overlays()
	var/mutable_appearance/marker = mutable_appearance('icons/blanks/32x32.dmi', "nothing", layer = 10)
	marker.pixel_w = 5
	marker.pixel_z = 8
	wearer.add_overlay(marker)
	belly.refresh_overlays(wearer, 12)
	var/datum/atom_hud/alternate_appearance/erp/belly/large = wearer.alternate_appearances["erp_belly_south-12"]
	var/image/display = large.image
	TEST_ASSERT_EQUAL(length(display.overlays), 2, "Expected the marker and the original sprite")
	var/obj/item/other = allocate(/obj/item)
	other.cut_overlays()
	marker.pixel_w = 9
	other.add_overlay(marker)
	TEST_ASSERT_EQUAL(length(other.overlays), 1, "Replacement must have the same number of overlays")
	wearer.copy_overlays(other, TRUE)
	var/mutable_appearance/replacement = wearer.overlays[1]
	TEST_ASSERT_EQUAL(replacement.pixel_w, 9, "The fixture failed to replace the marker")
	TEST_ASSERT_EQUAL(display, large.image, "Updating the wearer replaced the viewer's image")
	var/mutable_appearance/inset = display.overlays[1]
	TEST_ASSERT_EQUAL(inset.pixel_w, 9 - display.pixel_w, "The old marker survived a same-length replacement")
	TEST_ASSERT_EQUAL(inset.pixel_z, 8 - display.pixel_z, "Vertical inset did not follow replacement")
	TEST_ASSERT_EQUAL(inset.blend_mode, BLEND_INSET_OVERLAY, "Missing inset blend mode")
	TEST_ASSERT_EQUAL(marker.pixel_w, 9, "The shared source marker changed")

	var/subscribers = 0
	var/list/states = list("south" = "FRONT", "north" = "BACK", "horizontal" = "HORIZONTAL")
	// Smaller variants must keep their own origin and their own final sprite.
	for(var/size in 1 to 12)
		for(var/facing, suffix in states)
			var/key = "erp_belly_[facing]-[size]"
			var/datum/atom_hud/alternate_appearance/erp/belly/variant = wearer.alternate_appearances[key]
			TEST_ASSERT_NOTNULL(variant, "Missing [key]")
			if(variant.transfer_overlays)
				subscribers++
			var/image/holder = variant.image
			TEST_ASSERT_EQUAL(holder, wearer.hud_list[key], "Wrong HUD registration on [key]")
			TEST_ASSERT_EQUAL(length(holder.overlays), 2, "Missing inset on [key]")
			inset = holder.overlays[1]
			TEST_ASSERT_EQUAL(inset.pixel_w, 9 - holder.pixel_w, "Wrong inset offset on [key]")
			var/mutable_appearance/sprite = holder.overlays[2]
			TEST_ASSERT_EQUAL(sprite.icon_state, "[belly.base_icon_state]-[size]_[suffix]", "Unexpected sprite on [key]")
			TEST_ASSERT_EQUAL(sprite.icon, size > 10 ? belly.worn_icon_64x : belly.worn_icon, "Unexpected sheet on [key]")
			TEST_ASSERT_EQUAL(sprite.pixel_w, 0, "Base sprite has a horizontal offset on [key]")
			TEST_ASSERT_EQUAL(sprite.pixel_z, 0, "Base sprite has a vertical offset on [key]")
	TEST_ASSERT_EQUAL(subscribers, 4, "Expected two layers and two sets of sprite offsets to follow the wearer")
	wearer.remove_alt_appearance("erp_belly_south-12")
	marker.pixel_w = 12
	other.cut_overlays()
	other.add_overlay(marker)
	wearer.copy_overlays(other, TRUE)
	var/datum/atom_hud/alternate_appearance/erp/belly/remaining = wearer.alternate_appearances["erp_belly_horizontal-11"]
	inset = remaining.image.overlays[1]
	TEST_ASSERT_EQUAL(inset.pixel_w, 12 - remaining.image.pixel_w, "Removing a sibling left the other sizes stale")
	belly.remove_from_user(wearer)
	TEST_ASSERT_NULL(wearer.alternate_appearances?["erp_belly_north-1"], "Removed sprite remains registered")
	TEST_ASSERT_NULL(wearer.hud_list?["erp_belly_south-1"], "Removed sprite remains on the HUD")

/// Count actual copies so the test catches a return to one rebuild per intermediate cut and add.
/datum/atom_hud/alternate_appearance/erp/belly/tums_counter
	/// Times this HUD received a published stack
	var/copies = 0
	/// Requests to remove the target image
	var/removals = 0

/// Mock clients have no image list. Observe the actual HUD removal request instead.
/datum/atom_hud/alternate_appearance/erp/belly/tums_counter/remove_atom_from_single_hud(mob/client_mob, atom/atom_to_remove)
	if(atom_to_remove == target)
		removals++
	return ..()

/datum/atom_hud/alternate_appearance/erp/belly/tums_counter/copy_overlays(atom/other, cut_old)
	copies++
	return ..()

/// A deck update must leave both the belly and unrelated alternate appearances synchronized.
/datum/unit_test/tums_overlay_planes/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	wearer.set_species(/datum/species/teshari)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	belly.refresh_overlays(wearer, 11)
	var/datum/atom_hud/alternate_appearance/erp/belly/large = wearer.alternate_appearances["erp_belly_horizontal-11"]
	var/datum/atom_hud/alternate_appearance/erp/belly/small = wearer.alternate_appearances["erp_belly_horizontal-10"]
	TEST_ASSERT_EQUAL(large.image.pixel_w, -16, "Large sprite lost its horizontal offset")
	TEST_ASSERT_EQUAL(large.image.pixel_z, -19, "Large sprite lost its vertical offset")
	TEST_ASSERT_EQUAL(small.image.pixel_z, -3, "Small sprite lost its vertical offset")
	var/image/regular = image('icons/blanks/32x32.dmi', wearer)
	regular.pixel_z = 90
	wearer.hud_list["tums_test_regular"] = regular
	wearer.readjust_atom_huds()
	wearer.hud_list -= "tums_test_regular"
	TEST_ASSERT_EQUAL(regular.pixel_z, wearer.get_hud_y_offset(), "A regular HUD stopped following the wearer")
	TEST_ASSERT_EQUAL(large.image.pixel_z, -19, "Resizing moved the large sprite off the torso")
	TEST_ASSERT_EQUAL(small.image.pixel_z, -3, "Resizing moved the small sprite off the torso")

	var/image/basic = image('icons/blanks/32x32.dmi', wearer)
	wearer.add_alt_appearance(/datum/atom_hud/alternate_appearance/basic, "tums_test_basic", basic, AA_MATCH_TARGET_OVERLAYS)
	var/mutable_appearance/marker = mutable_appearance('icons/blanks/32x32.dmi', "nothing", layer = 10)
	marker.pixel_z = 7
	marker.plane = GAME_PLANE
	var/slot = wearer.overlays_standing.Find(null)
	TEST_ASSERT(slot, "Missing a free standing overlay slot")
	wearer.overlays_standing[slot] = list(marker)
	wearer.add_overlay(marker)
	var/datum/atom_hud/alternate_appearance/erp/belly/tums_counter/counter = wearer.add_alt_appearance(
		/datum/atom_hud/alternate_appearance/erp/belly/tums_counter,
		"tums_counter-1", image('icons/blanks/32x32.dmi', wearer), AA_MATCH_TARGET_OVERLAYS, wearer, "tums_counter-", 1,
	)
	counter.copies = 0
	wearer.update_z_overlays(1, TRUE)
	TEST_ASSERT_EQUAL(counter.copies, 1, "A deck change should copy the final stack once per group")
	wearer.remove_alt_appearance("tums_counter-1")
	qdel(small)
	TEST_ASSERT_NULL(wearer.hud_list?["erp_belly_horizontal-10"], "Deleting a HUD left its image behind.")
	TEST_ASSERT_NULL(wearer.active_hud_list?["erp_belly_horizontal-10"], "Deleting a HUD left its image active.")
	TEST_ASSERT_EQUAL(length(basic.overlays), length(wearer.overlays), "An unrelated matching HUD missed the deck change")
	var/found = FALSE
	for(var/mutable_appearance/part as anything in large.image.overlays)
		if(part.icon_state == "nothing" && part.pixel_z == 26 && part.blend_mode == BLEND_INSET_OVERLAY)
			TEST_ASSERT_EQUAL(part.plane, GET_NEW_PLANE(GAME_PLANE, 1), "The inset still points to the old plane")
			found = TRUE
	TEST_ASSERT(found, "The final stack lost the marker")
	wearer.remove_overlay(slot)
	for(var/mutable_appearance/part as anything in large.image.overlays)
		TEST_ASSERT(part.icon_state != "nothing" || part.pixel_z != 26, "Updates did not resume after the plane change")
	wearer.remove_alt_appearance("tums_test_basic")
	belly.refresh_overlays(wearer, 10)
	TEST_ASSERT_NOTNULL(wearer.alternate_appearances["erp_belly_horizontal-10"], "Shrinking retained a missing facing.")
	belly.remove_from_user(wearer)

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

/// Each viewer sees exactly their own capped size, or nothing after opting out.
/datum/unit_test/tums_visibility
	parent_type = /datum/unit_test/mock_player_preferences

/datum/unit_test/tums_visibility/Run()
	if(CONFIG_GET(flag/disable_erp_preferences) || CONFIG_GET(flag/disable_tums_preferences))
		TEST_NOTICE(src, "Tums preferences disabled by configuration.")
		return
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/consistent/viewer = allocate(/mob/living/carbon/human/consistent)
	var/datum/preferences/prefs = create_preferences(viewer)
	prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/master_erp_preferences], TRUE)
	prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp/belly_master], TRUE)
	prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp/belly], TRUE)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	belly.refresh_overlays(wearer, 4)
	for(var/limit in list(0, 1, 3, 4, 16))
		prefs.write_preference(GLOB.preference_entries[/datum/preference/numeric/erp_belly_maxsize], limit)
		prefs.refresh_belly_visibility()
		var/visible = 0
		for(var/key, appearance_datum in wearer.alternate_appearances)
			var/datum/atom_hud/alternate_appearance/erp/belly/variant = appearance_datum
			if(istype(variant) && variant.hud_users_all_z_levels[viewer])
				TEST_ASSERT_EQUAL(variant.size, min(4, limit), "Viewer cap [limit] selected [key]")
				visible++
		TEST_ASSERT_EQUAL(visible, limit ? 3 : 0, "One visible size needs exactly three facings")
	var/datum/atom_hud/alternate_appearance/erp/belly/largest = wearer.alternate_appearances["erp_belly_south-4"]
	for(var/setting in list(/datum/preference/toggle/erp/belly, /datum/preference/toggle/erp/belly_master, /datum/preference/toggle/master_erp_preferences))
		prefs.write_preference(GLOB.preference_entries[setting], FALSE)
		prefs.refresh_belly_visibility()
		TEST_ASSERT(!largest.hud_users_all_z_levels[viewer], "Opting out via [setting] still exposed a sprite")
		prefs.write_preference(GLOB.preference_entries[setting], TRUE)
		prefs.refresh_belly_visibility()
		TEST_ASSERT_EQUAL(largest.hud_users_all_z_levels[viewer], 1, "Re-enabling [setting] did not restore the viewer exactly once")

	var/obj/item/belly_function/second = allocate(/obj/item/belly_function, viewer)
	second.apply_to_user(viewer)
	second.refresh_overlays(viewer, 4)
	var/datum/atom_hud/alternate_appearance/erp/belly/retained = viewer.alternate_appearances["erp_belly_south-4"]
	second.refresh_overlays(viewer, 5)
	TEST_ASSERT_EQUAL(viewer.alternate_appearances["erp_belly_south-4"], retained, "Growth rebuilt a smaller sprite.")
	TEST_ASSERT(!retained.hud_users_all_z_levels[viewer], "Growth left two visible sizes.")
	second.refresh_overlays(viewer, 4)
	TEST_ASSERT_EQUAL(viewer.alternate_appearances["erp_belly_south-4"], retained, "Shrink rebuilt a retained sprite.")
	for(var/facing in list("south", "north", "horizontal"))
		var/datum/atom_hud/alternate_appearance/erp/belly/own = viewer.alternate_appearances["erp_belly_[facing]-4"]
		TEST_ASSERT_EQUAL(own.hud_users_all_z_levels[viewer], 1, "The wearer needs one subscription for [facing]")

	// Switch the view to another deck, then register the body again while the eye is still there.
	if(world.maxz > 1)
		var/turf/body_turf = get_turf(viewer)
		var/turf/eye_turf = locate(body_turf.x, body_turf.y, body_turf.z == 1 ? 2 : 1)
		var/datum/atom_hud/alternate_appearance/erp/belly/own_front = viewer.alternate_appearances["erp_belly_south-4"]
		var/datum/atom_hud/alternate_appearance/erp/belly/tums_counter/remote = wearer.add_alt_appearance(
			/datum/atom_hud/alternate_appearance/erp/belly/tums_counter,
			"tums_remote-1", image('icons/blanks/32x32.dmi', wearer), AA_MATCH_TARGET_OVERLAYS, wearer, "tums_remote-", 1,
		)
		remote.check_hud(viewer)
		remote.on_atom_or_user_z_level_changed(wearer, body_turf, eye_turf)
		viewer.on_looking_z_level_change(body_turf, eye_turf)
		TEST_ASSERT(remote.hud_users[eye_turf.z][viewer] && own_front.hud_users[eye_turf.z][viewer], "Looking did not register the viewer on the other deck")
		remote.on_atom_or_user_z_level_changed(viewer, null, body_turf)
		remote.removals = 0
		prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp/belly], FALSE)
		prefs.refresh_belly_visibility()
		TEST_ASSERT(!remote.hud_users[body_turf.z][viewer] && !remote.hud_users[eye_turf.z][viewer], "Opt-out left a viewer registered on another deck")
		TEST_ASSERT(!own_front.hud_users[eye_turf.z][viewer], "Opt-out left the wearer subscribed to their own remote HUD")
		TEST_ASSERT(remote.removals, "Opt-out failed to remove the remote image")
		remote.on_atom_or_user_z_level_changed(wearer, eye_turf, body_turf)
		wearer.remove_alt_appearance("tums_remote-1")
		prefs.write_preference(GLOB.preference_entries[/datum/preference/toggle/erp/belly], TRUE)

	largest.check_hud(viewer)
	largest.unregister_atom(viewer)
	TEST_ASSERT_NOTNULL(viewer.hud_list?["erp_belly_south-4"], "Leaving someone else's HUD removed the viewer's own sprite")
	second.remove_from_user(viewer)
	belly.remove_from_user(wearer)

/// Recoloring a generated sheet must replace the masked pixels immediately.
/datum/unit_test/tums_masks/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	wearer.cut_overlays()
	belly.refresh_overlays(wearer, 3)
	var/datum/atom_hud/alternate_appearance/erp/belly/variant = wearer.alternate_appearances["erp_belly_south-3"]
	var/icon/canvas = icon('icons/blanks/32x32.dmi', "nothing")
	canvas.DrawBox("#ff0000", 1, 1, 32, 32)
	var/mutable_appearance/item = mutable_appearance(canvas, layer = -HANDS_LAYER)
	wearer.add_overlay(item)
	var/mutable_appearance/inset = variant.image.overlays[1]
	var/icon/red = icon(inset.icon)
	wearer.cut_overlay(item)
	canvas.DrawBox("#00ff00", 1, 1, 32, 32)
	item.icon = canvas
	wearer.add_overlay(item)
	inset = variant.image.overlays[1]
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

	belly.remove_from_user(wearer)

/// The body renderer may place arms and hands directly on the mob or in shared holders.
/datum/unit_test/tums_limb_insets/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	wearer.cut_overlays()
	belly.refresh_overlays(wearer, 3)
	var/datum/atom_hud/alternate_appearance/erp/belly/variant = wearer.alternate_appearances["erp_belly_south-3"]
	var/mutable_appearance/arm = mutable_appearance('modular_nova/modules/bodyparts/icons/human_parts_greyscale.dmi', "human_l_arm", layer = -BODYPARTS_LAYER)
	var/mutable_appearance/background = mutable_appearance('icons/blanks/32x32.dmi', "below", layer = variant.image.layer - 1)
	wearer.add_overlay(list(background, arm))
	TEST_ASSERT_EQUAL(length(variant.image.overlays), 2, "Only the arm should reach the inset")
	var/mutable_appearance/inset = variant.image.overlays[1]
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
	var/datum/atom_hud/alternate_appearance/erp/belly/back = wearer.alternate_appearances["erp_belly_north-3"]
	for(var/datum/atom_hud/alternate_appearance/erp/belly/facing as anything in list(variant, back))
		var/list/expected = facing == back ? list(arm, chest, left, right) : list(arm, left, right)
		TEST_ASSERT_EQUAL(length(facing.image.overlays), length(expected) + 1, "Grouped bodypart visibility changed")
		for(var/index in 1 to length(expected))
			var/mutable_appearance/source = expected[index]
			inset = facing.image.overlays[index]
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
	TEST_ASSERT_EQUAL(length(variant.image.overlays), 2, "A shifted holder was flattened")
	inset = variant.image.overlays[1]
	TEST_ASSERT_EQUAL(inset.pixel_w, 4, "A shifted holder lost its offset")
	TEST_ASSERT_EQUAL(length(inset.overlays), 2, "A shifted holder lost its children")
	belly.remove_from_user(wearer)
