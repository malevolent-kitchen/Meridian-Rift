/// Matching HUDs should see the final deck change exactly once.
/datum/atom_hud/alternate_appearance/basic/plane_test
	/// Number of published stacks
	var/copies = 0

/datum/atom_hud/alternate_appearance/basic/plane_test/copy_overlays(atom/other, cut_old)
	copies++
	return ..()

/// The roots share a layer. A floating root may still have descendants on explicit planes.
/datum/unit_test/plane_standing_overlays/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	wearer.overlays_standing = new /list(TOTAL_LAYERS)
	wearer.cut_overlays()

	var/mutable_appearance/outer = mutable_appearance('icons/blanks/32x32.dmi', "nothing", layer = 10)
	var/mutable_appearance/inner = new()
	inner.plane = FLOAT_PLANE
	var/mutable_appearance/glow = new()
	glow.plane = EMISSIVE_PLANE
	inner.underlays += glow
	var/mutable_appearance/marker = new()
	marker.plane = GAME_PLANE
	inner.overlays += marker
	outer.overlays = list("nothing", inner, 'icons/blanks/32x32.dmi')
	var/mutable_appearance/fixed = new()
	fixed.plane = HUD_PLANE
	fixed.overlays += marker
	outer.underlays += fixed

	var/mutable_appearance/plain = mutable_appearance('icons/blanks/32x32.dmi', "nothing", layer = 10)
	plain.pixel_w = 1
	var/mutable_appearance/outside = mutable_appearance('icons/blanks/32x32.dmi', "nothing", layer = 10)
	outside.pixel_w = 2
	wearer.overlays_standing[1] = outer
	wearer.overlays_standing[2] = list(plain, null)
	wearer.overlays_standing[3] = plain.appearance
	wearer.add_overlay(list(plain, outer, outside, plain))
	var/image/mirror = image(null, wearer)
	var/datum/atom_hud/alternate_appearance/basic/plane_test/listener = wearer.add_alt_appearance(
		/datum/atom_hud/alternate_appearance/basic/plane_test, "plane_test", mirror, AA_MATCH_TARGET_OVERLAYS,
	)

	wearer.update_z_overlays(1, TRUE)
	TEST_ASSERT_EQUAL(listener.copies, 1, "The HUD should only receive the finished stack.")
	TEST_ASSERT_EQUAL(length(wearer.overlays), 4, "Lost a duplicate or left a stale overlay.")
	TEST_ASSERT_EQUAL(length(mirror.overlays), 4, "The mirror lost a root.")
	for(var/index in 1 to 4)
		TEST_ASSERT_EQUAL(mirror.overlays[index], wearer.overlays[index], "The HUD disagrees with the wearer at index [index].")
	TEST_ASSERT_EQUAL(wearer.overlays[1], outside.appearance, "The unrelated overlay must precede the rebuilt slots.")
	TEST_ASSERT_EQUAL(wearer.overlays[3], plain.appearance, "The first duplicate changed.")
	TEST_ASSERT_EQUAL(wearer.overlays[4], plain.appearance, "The second duplicate changed.")
	var/mutable_appearance/root = wearer.overlays[2]
	TEST_ASSERT_EQUAL(root.plane, FLOAT_PLANE, "The outer root should still inherit its plane.")
	TEST_ASSERT_EQUAL(length(root.overlays), 3, "Lost an overlay shorthand.")
	var/mutable_appearance/middle = root.overlays[2]
	var/mutable_appearance/light = middle.underlays[1]
	var/mutable_appearance/child = middle.overlays[1]
	TEST_ASSERT_EQUAL(light.plane, GET_NEW_PLANE(EMISSIVE_PLANE, 1), "The emissive underlay stayed on the previous deck.")
	TEST_ASSERT_EQUAL(child.plane, GET_NEW_PLANE(GAME_PLANE, 1), "The fixed-plane child did not move.")
	var/mutable_appearance/hud = root.underlays[1]
	TEST_ASSERT_EQUAL(hud.plane, HUD_PLANE, "The HUD plane cannot be offset.")
	child = hud.overlays[1]
	TEST_ASSERT_EQUAL(child.plane, GET_NEW_PLANE(GAME_PLANE, 1), "The HUD plane hid a movable child.")
	TEST_ASSERT_EQUAL(glow.plane, EMISSIVE_PLANE, "The shared source was changed.")
	TEST_ASSERT_EQUAL(marker.plane, GAME_PLANE, "The shared source was changed.")
	wearer.remove_overlay(1)
	wearer.remove_overlay(2)
	wearer.remove_overlay(3)
	listener.copies = 0
	wearer.update_z_overlays(0)
	TEST_ASSERT_EQUAL(listener.copies, 0, "Empty standing slots should not publish another stack.")
	TEST_ASSERT_EQUAL(length(wearer.overlays), 1, "Cached appearances no longer match their applied versions.")
	TEST_ASSERT_EQUAL(wearer.overlays[1], outside.appearance, "Removing cached slots removed an unrelated root.")
	wearer.remove_alt_appearance("plane_test")

/// A circuit's pixel offsets belong to the image while a regular HUD follows the wearer.
/datum/unit_test/plane_hud_offsets/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/image/fixed = image('icons/hud/screen_bci.dmi', wearer, "hud_numbers")
	var/datum/atom_hud/alternate_appearance/basic/one_person/circuit = wearer.add_alt_appearance(
		/datum/atom_hud/alternate_appearance/basic/one_person, "plane_counter", fixed, NONE, wearer,
	)
	circuit.reposition_with_holder = FALSE
	fixed.pixel_w = 9
	fixed.pixel_z = 23
	var/image/regular = image('icons/blanks/32x32.dmi', wearer)
	wearer.add_alt_appearance(/datum/atom_hud/alternate_appearance/basic, "plane_regular", regular, NONE)
	regular.pixel_z = 90
	wearer.readjust_atom_huds()
	TEST_ASSERT_EQUAL(regular.pixel_z, wearer.get_hud_y_offset(), "The regular HUD stopped following its holder.")
	TEST_ASSERT_EQUAL(fixed.pixel_w, 9, "The circuit's column was reset.")
	TEST_ASSERT_EQUAL(fixed.pixel_z, 23, "The circuit's height was reset.")
	wearer.remove_alt_appearance("plane_counter")
	wearer.remove_alt_appearance("plane_regular")

/// Mock clients have no image list. Observe the actual removal requests instead.
/datum/atom_hud/alternate_appearance/basic/plane_viewer_test
	/// Whether viewers should see it
	var/shown = TRUE
	/// Requests to remove the target image
	var/removals = 0

/datum/atom_hud/alternate_appearance/basic/plane_viewer_test/mobShouldSee(mob/viewer)
	return shown

/datum/atom_hud/alternate_appearance/basic/plane_viewer_test/remove_atom_from_single_hud(mob/client_mob, atom/atom_to_remove)
	if(atom_to_remove == target)
		removals++
	return ..()

/// A viewer can be registered on one deck by their body and on another by looking there. Opting out has to leave both.
/datum/unit_test/plane_remote_viewer/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/consistent/viewer = allocate(/mob/living/carbon/human/consistent)
	// The viewer has a HUD of their own under the same key
	var/datum/atom_hud/alternate_appearance/basic/plane_viewer_test/remote = wearer.add_alt_appearance(
		/datum/atom_hud/alternate_appearance/basic/plane_viewer_test, "plane_viewer", image('icons/blanks/32x32.dmi', wearer), NONE,
	)
	var/datum/atom_hud/alternate_appearance/basic/plane_viewer_test/own = viewer.add_alt_appearance(
		/datum/atom_hud/alternate_appearance/basic/plane_viewer_test, "plane_viewer", image('icons/blanks/32x32.dmi', viewer), NONE,
	)
	remote.check_hud(viewer)
	own.check_hud(viewer)
	TEST_ASSERT_EQUAL(remote.hud_users_all_z_levels[viewer], 1, "The viewer isn't registered exactly once.")

	if(world.maxz > 1)
		var/turf/body_turf = get_turf(viewer)
		var/turf/eye_turf = locate(body_turf.x, body_turf.y, body_turf.z == 1 ? 2 : 1)
		remote.on_atom_or_user_z_level_changed(wearer, body_turf, eye_turf)
		viewer.on_looking_z_level_change(body_turf, eye_turf)
		TEST_ASSERT(remote.hud_users[eye_turf.z][viewer] && own.hud_users[eye_turf.z][viewer], "Looking did not register the viewer on the other deck.")
		remote.on_atom_or_user_z_level_changed(viewer, null, body_turf)
		remote.removals = 0
		remote.shown = FALSE
		own.shown = FALSE
		remote.check_hud(viewer)
		own.check_hud(viewer)
		TEST_ASSERT(!remote.hud_users[body_turf.z][viewer] && !remote.hud_users[eye_turf.z][viewer], "Opting out left the viewer registered on another deck.")
		TEST_ASSERT(!own.hud_users[eye_turf.z][viewer], "Opting out left the viewer subscribed to their own remote HUD.")
		TEST_ASSERT(remote.removals, "Opting out failed to remove the remote image.")
		remote.on_atom_or_user_z_level_changed(wearer, eye_turf, body_turf)
		remote.shown = TRUE
		remote.check_hud(viewer)

	remote.unregister_atom(viewer)
	TEST_ASSERT_NOTNULL(viewer.hud_list?["plane_viewer"], "Leaving someone else's HUD removed the viewer's own.")
	qdel(own)
	TEST_ASSERT_NULL(viewer.hud_list?["plane_viewer"], "Deleting a HUD left its image behind.")
	TEST_ASSERT_NULL(viewer.active_hud_list?["plane_viewer"], "Deleting a HUD left its image active.")
	wearer.remove_alt_appearance("plane_viewer")

/// Statues can set their content before it has ever been added to the atom.
/datum/unit_test/plane_detached_overlay/Run()
	var/mutable_appearance/source = new()
	source.plane = GAME_PLANE
	var/mutable_appearance/branch = new()
	branch.plane = FLOOR_PLANE
	branch.render_target = "*plane_test"
	source.underlays += branch
	source.filters += filter(type = "alpha", render_source = branch.render_target)
	var/original = source.appearance
	TEST_ASSERT_NULL(offset_overlay_tree(original, 0), "A visit on the current deck copied an unchanged tree.")
	var/mutable_appearance/result = offset_overlay_tree(original, 1) || source
	TEST_ASSERT_NULL(offset_overlay_tree(result.appearance, 1), "A second visit copied an unchanged tree.")
	TEST_ASSERT_EQUAL(result.plane, GET_NEW_PLANE(GAME_PLANE, 1), "The statue kept its old plane.")
	var/mutable_appearance/underlay = result.underlays[1]
	TEST_ASSERT_EQUAL(underlay.plane, GET_NEW_PLANE(FLOOR_PLANE, 1), "The statue underlay stayed on the previous deck.")
	TEST_ASSERT_EQUAL(branch.plane, FLOOR_PLANE, "The source underlay was changed.")
	TEST_ASSERT_EQUAL(source.plane, GAME_PLANE, "The source root was changed.")
	TEST_ASSERT_EQUAL(underlay.render_target, branch.render_target, "The filter lost its render target.")
	TEST_ASSERT_EQUAL(length(result.filters), 1, "The root lost its filter.")
	if(SSmapping.max_plane_offset)
		var/mutable_appearance/restored = offset_overlay_tree(result.appearance, 0)
		TEST_ASSERT_EQUAL(restored.appearance, original, "A round trip changed the original appearance.")

/// A cached child may already be frozen. Its parent must receive the updated branch at the same index.
/datum/unit_test/plane_nested_overlay/Run()
	var/mutable_appearance/root = new()
	root.plane = FLOAT_PLANE
	var/mutable_appearance/middle = new()
	middle.plane = 30000 // Outside the plane master table
	var/mutable_appearance/leaf = new()
	leaf.plane = GAME_PLANE
	middle.overlays += leaf
	var/mutable_appearance/edge = new()
	edge.plane = FLOAT_PLANE
	root.overlays = list(edge, middle.appearance, edge)
	var/mutable_appearance/applied = offset_overlay_tree(root.appearance, 1) || root
	TEST_ASSERT_EQUAL(length(applied.overlays), 3, "The repeated sibling was lost.")
	TEST_ASSERT_EQUAL(applied.overlays[1], edge.appearance, "The first sibling moved.")
	TEST_ASSERT_EQUAL(applied.overlays[3], edge.appearance, "The last sibling moved.")
	var/mutable_appearance/branch = applied.overlays[2]
	TEST_ASSERT_EQUAL(branch.plane, middle.plane, "A plane with no deck mapping was overwritten.")
	var/mutable_appearance/descendant = branch.overlays[1]
	TEST_ASSERT_EQUAL(descendant.plane, GET_NEW_PLANE(GAME_PLANE, 1), "A fixed grandchild stayed on the previous deck.")

/// The visibility of a cached slot is independent of its plane.
/datum/unit_test/plane_hidden_slot/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	wearer.overlays_standing = new /list(TOTAL_LAYERS)
	wearer.cut_overlays()
	var/mutable_appearance/hidden = mutable_appearance('icons/blanks/32x32.dmi', "nothing", layer = -BACK_LAYER, plane = GAME_PLANE, offset_const = 0)
	wearer.overlays_standing[BACK_LAYER] = hidden
	wearer.add_overlay(hidden)
	wearer.cut_overlay(wearer.overlays_standing[BACK_LAYER])
	wearer.update_z_overlays(1, TRUE)
	TEST_ASSERT_EQUAL(length(wearer.overlays), 0, "A deliberately hidden accessory reappeared on a deck change.")
	wearer.add_overlay(wearer.overlays_standing[BACK_LAYER])
	var/mutable_appearance/restored = wearer.overlays[1]
	TEST_ASSERT_EQUAL(restored.plane, GET_NEW_PLANE(GAME_PLANE, 1), "Restoring the accessory used its old plane.")

/// The normal statue appearance update is responsible for adding the model.
/datum/unit_test/plane_statue_content/Run()
	var/obj/structure/statue/custom/statue = allocate(/obj/structure/statue/custom)
	var/mutable_appearance/model = mutable_appearance('icons/blanks/32x32.dmi', "nothing", plane = GAME_PLANE, offset_const = 0)
	var/count_before = length(statue.overlays)
	statue.set_visuals(model.appearance)
	TEST_ASSERT_EQUAL(length(statue.overlays), count_before + 1, "The statue added its model more than once.")
	model.pixel_w = 7
	statue.set_visuals(model.appearance)
	TEST_ASSERT_EQUAL(length(statue.overlays), count_before + 1, "Replacing the model left stale statue content.")
	TEST_ASSERT(statue.content_ma.appearance in statue.overlays, "The statue lost its current model.")

	var/turf/start = get_turf(statue)
	var/turf/destination = GET_TURF_ABOVE(start) || GET_TURF_BELOW(start)
	if(destination && GET_TURF_PLANE_OFFSET(start) != GET_TURF_PLANE_OFFSET(destination))
		statue.forceMove(destination)
		TEST_ASSERT_EQUAL(statue.plane, GET_NEW_PLANE(PLANE_TO_TRUE(initial(statue.plane)), GET_TURF_PLANE_OFFSET(destination)), "The statue stayed on the previous deck.")
		TEST_ASSERT_EQUAL(statue.content_ma.plane, GET_NEW_PLANE(GAME_PLANE, GET_TURF_PLANE_OFFSET(destination)), "The model stayed on the previous deck.")
		TEST_ASSERT_EQUAL(length(statue.overlays), count_before + 1, "The deck change duplicated the model.")
		TEST_ASSERT(statue.content_ma.appearance in statue.overlays, "The installed model stayed on the old deck.")

/// The number of roots can stay the same even though the plane of the copied inset has changed.
/datum/unit_test/plane_matching_inset/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	wearer.overlays_standing = new /list(TOTAL_LAYERS)
	wearer.cut_overlays()
	var/mutable_appearance/marker = mutable_appearance('icons/blanks/32x32.dmi', "nothing", layer = 10, plane = GAME_PLANE, offset_const = 0)
	wearer.overlays_standing[BACK_LAYER] = marker
	wearer.add_overlay(marker)
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, wearer)
	belly.apply_to_user(wearer)
	belly.update_belly_sprite(wearer, 1)
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, BELLY_CHOICE(1), list())
	viewer.set_eye(wearer)
	var/image/north = viewer.belly_on(wearer)[2]
	TEST_ASSERT_EQUAL(length(north.overlays), 2, "Expected the marker and the base sprite.")
	wearer.update_z_overlays(1, TRUE)
	SScharacter_visibility.fire()
	var/mutable_appearance/inset = north.overlays[1]
	TEST_ASSERT_EQUAL(inset.plane, GET_NEW_PLANE(GAME_PLANE, 1), "An unchanged root count hid the plane change from the inset.")
	belly.remove_from_user(wearer)
