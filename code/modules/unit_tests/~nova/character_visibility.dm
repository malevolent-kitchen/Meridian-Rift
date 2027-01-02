/// Returns the image this player is shown in place of a body once this tick is done, or null while they see the body.
/datum/character_viewer/proc/look_of(atom/body)
	RETURN_TYPE(/image)
	SScharacter_visibility.flush()
	for(var/image/shown as anything in images)
		if(shown.override && shown.loc == body)
			return shown

/// A second bake can depend on the first, as when wet cloth uses the finished stain.
/datum/character_viewer/proc/look_after_bakes(atom/body)
	for(var/step in 1 to 2)
		SScharacter_visibility.flush()
		SSdirt.finish_all()
	return look_of(body)

/// Returns the images of a body's belly this player is shown once this tick is done: its front, back and side. Empty for none.
/datum/character_viewer/proc/belly_on(atom/body)
	RETURN_TYPE(/list)
	SScharacter_visibility.flush()
	. = list()
	for(var/image/shown as anything in images)
		if(!shown.override && shown.loc == body)
			. += shown

/// The censor bar states in a single view of a body, in draw order.
/datum/unit_test/proc/bars_in(image/shown)
	RETURN_TYPE(/list)
	. = list()
	for(var/image/overlay as anything in shown?.overlays)
		if(overlay.icon == 'modular/modules/character_visibility/icons/censor_bars.dmi')
			. += overlay.icon_state

/// Returns whether any of these overlays draws a part these choices hide (HIDE_DRAWN_* bits).
/datum/unit_test/proc/draws_hidden_part(list/overlays, hidden, list/stains)
	for(var/overlay in overlays)
		if(SScharacter_visibility.parts_in(overlay, stains) & hidden)
			return TRUE
	return FALSE

/// Returns how many times these overlays, and anything drawn in them, draw each icon: list(icon = times).
/datum/unit_test/proc/drawn_icons(list/overlays, list/times = list())
	RETURN_TYPE(/list)
	for(var/image/overlay as anything in overlays)
		if(overlay.icon)
			times[overlay.icon]++
		drawn_icons(overlay.overlays, times)
		drawn_icons(overlay.underlays, times)
	return times

/// Gives a test human bare testicles, built from DNA as a real character's.
/datum/unit_test/dirt_test/proc/make_testicles(mob/living/carbon/human/owner)
	RETURN_TYPE(/obj/item/organ/genital/testicles)
	return make_genital(owner, /obj/item/organ/genital/testicles, ORGAN_SLOT_TESTICLES, /datum/sprite_accessory/genital/testicles/pair::name, list("balls_size" = 3, "testicles_uses_skincolor" = FALSE, "testicles_uses_skintones" = FALSE))

/// Drawing a limb again can put it after clothes on another layer, so only overlays on one layer have to keep their order.
/datum/unit_test/dirt_test/proc/same_draw_order(list/filtered, list/control)
	if(length(filtered) != length(control))
		return FALSE
	var/list/left = control.Copy()
	for(var/image/root as anything in filtered)
		var/index = left.Find(root)
		// sprites on one layer share a holder, which adds nothing to the last one left in it (prepare_bodypart_overlays())
		if(!index && !root.icon && root.plane == FLOAT_PLANE && !length(root.underlays) && length(root.overlays) == 1)
			root = root.overlays[1]
			index = left.Find(root)
		if(!index)
			return FALSE
		for(var/before in 1 to index - 1)
			var/image/earlier = left[before]
			if(earlier.layer == root.layer && earlier.plane == root.plane)
				return FALSE
		left.Cut(index, index + 1)
	return TRUE

/**
 * What players see of a skirt cut for the penis under it. Players who hide the bulge get the whole skirt back, and share
 * a look while they hide the same of what's drawn. The body, and everyone else's view, stays as it was.
 */
/datum/unit_test/portal_test/bulge_renderer/character_visibility/check()
	var/mob/living/carbon/human/owner = dressed_wearer(12, /obj/item/clothing/under/dress/skirt/plaid, null)
	TEST_ASSERT_NOTNULL(owner, "Could not dress a wearer.")
	var/obj/item/organ/genital/penis/organ = owner.get_organ_slot(ORGAN_SLOT_PENIS)
	var/image/skirt = bulge_drawn_root(owner.overlays_standing[UNIFORM_LAYER])
	var/uncut = skirt.appearance
	TEST_ASSERT(organ.apply_arousal_label("Very aroused") && drawn_cut(owner, UNIFORM_LAYER), "The skirt wasn't cut.")
	var/list/drawn = owner.overlays.Copy()
	var/datum/character_viewer/first = allocate(/datum/character_viewer, HIDE_DRAWN_BULGES, list(image(loc = owner)))
	var/datum/character_viewer/second = allocate(/datum/character_viewer, HIDE_DRAWN_BULGES | HIDE_DRAWN_ANUS, list())
	var/datum/character_viewer/third = allocate(/datum/character_viewer, HIDE_DRAWN_CLIMAX, list())
	for(var/datum/character_viewer/viewer as anything in list(first, second, third))
		viewer.set_eye(owner)
	var/image/shown = first.look_of(owner)
	TEST_ASSERT_NOTNULL(shown, "A player who hides bulges sees one.")
	TEST_ASSERT_EQUAL(second.look_of(owner), shown, "Two players who hide the same of what's drawn didn't share a look.")
	TEST_ASSERT_NULL(third.look_of(owner), "A player who hides nothing that's drawn was given a look.")
	TEST_ASSERT(shown.overlays.Find(uncut), "The skirt wasn't whole again.")
	TEST_ASSERT(!draws_hidden_part(shown.overlays, HIDE_DRAWN_BULGES), "The look still draws some of the bulge.")
	TEST_ASSERT(drawn ~= owner.overlays, "Hiding the bulge changed the body itself.")

	var/image/marker = image('icons/testing/greyscale_error.dmi')
	owner.add_overlay(marker)
	var/turf/home = get_turf(owner)
	owner.update_z_overlays(GET_TURF_PLANE_OFFSET(home), TRUE)
	SScharacter_visibility.fire()
	TEST_ASSERT_EQUAL(first.look_of(owner), shown, "Drawing something new gave the player another image.")
	TEST_ASSERT(shown.overlays.Find(uncut) && shown.overlays.Find(marker.appearance), "The look lost the skirt or the new overlay.")
	qdel(first)
	TEST_ASSERT(second.look_of(owner) == shown && length(first.images) == 1, "One player leaving took the look from the other, or kept it.")
	qdel(second)
	SScharacter_visibility.flush()
	var/datum/component/character_visibility/character = owner.GetComponent(/datum/component/character_visibility)
	TEST_ASSERT(!length(character.looks) && !length(second.images), "A look was kept with nobody left to see it.")

	for(var/mode in list("Above underwear", "Below underwear"))
		var/mob/living/carbon/human/layered = dressed_wearer(49, null, /datum/sprite_accessory/clothing/underwear/male_boxers)
		var/obj/item/organ/genital/penis/part = layered.get_organ_slot(ORGAN_SLOT_PENIS)
		TEST_ASSERT(part.apply_visibility_label("Custom") && part.apply_layering_label(mode) && part.apply_arousal_label("Very aroused"), "[mode]: could not set the layer.")
		var/datum/character_viewer/without_bulges = allocate(/datum/character_viewer, HIDE_DRAWN_BULGES, list())
		var/datum/character_viewer/without_penises = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS, list())
		without_bulges.set_eye(layered)
		without_penises.set_eye(layered)
		var/image/filtered = without_penises.look_of(layered)
		TEST_ASSERT(filtered && !draws_hidden_part(filtered.overlays, HIDE_DRAWN_PENIS), "[mode]: hiding penises left some of one.")
		TEST_ASSERT_EQUAL(!!without_bulges.look_of(layered), mode == "Below underwear", "[mode]: hiding bulges doesn't hide a bare penis, and does hide one under underwear.")

/**
 * Who gets a look, by where they look from: players near the body on its deck, farther ones with a wide view, everyone on
 * the deck once either is inside something, and players with a second map open. It's taken back as either leaves.
 */
/datum/unit_test/portal_test/bulge_renderer/visibility_lifecycle/check()
	var/mob/living/carbon/human/owner = make_wearer()
	TEST_ASSERT_NOTNULL(owner, "Could not make a wearer.")
	var/turf/home = get_turf(owner)
	var/turf/far = locate(home.x < world.maxx / 2 ? world.maxx - 16 : 16, home.y, home.z)
	TEST_ASSERT(abs(CHARACTER_CELL(far.x) - CHARACTER_CELL(home.x)) > 1, "The test needs two distant cells.")
	var/obj/item/eye = allocate(/obj/item, home)
	var/image/hud = image(loc = owner)
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS, list(hud))
	viewer.set_eye(eye)
	var/image/shown = viewer.look_of(owner)
	TEST_ASSERT_NOTNULL(shown, "A player beside the body wasn't given a look.")
	eye.forceMove(far)
	TEST_ASSERT(!viewer.look_of(owner) && (hud in viewer.images), "A player who went far away kept the look, or lost another image.")
	viewer.sees_deck = TRUE
	viewer.find_place()
	TEST_ASSERT_NOTNULL(viewer.look_of(owner), "A player with a wide view wasn't given a look.")
	viewer.sees_deck = FALSE
	viewer.find_place()

	var/obj/item/container = allocate(/obj/item, far)
	eye.forceMove(container)
	TEST_ASSERT_NOTNULL(viewer.look_of(owner), "A player looking out of something wasn't given a look.")
	eye.forceMove(far)
	TEST_ASSERT_NULL(viewer.look_of(owner), "A player who came back out kept the look.")
	container.forceMove(home)
	owner.forceMove(container)
	TEST_ASSERT_NOTNULL(viewer.look_of(owner), "A body inside something wasn't given a look for its whole deck.")
	// a normal camera looks its cells up by key, any other asks each of them
	for(var/turf/place as anything in list(locate(1, 1, home.z), home, locate(world.maxx, world.maxy, home.z)))
		viewer.set_eye(place)
		var/list/sees_into = list()
		for(var/key, value in SScharacter_visibility.cells)
			var/datum/character_cell/cell = value
			if(cell.seen_by(viewer))
				sees_into += cell
		TEST_ASSERT(length(sees_into) == length(viewer.cells) && !length(sees_into - viewer.cells), "A player looking at [place.x],[place.y] is in other cells than they see into.")
	viewer.set_eye(eye)
	owner.forceMove(home)
	TEST_ASSERT_NULL(viewer.look_of(owner), "A body that came back out kept the look.")

	viewer.sees_all = TRUE
	viewer.find_place()
	TEST_ASSERT_NOTNULL(viewer.look_of(owner), "A player with a second map open wasn't given a look.")
	viewer.sees_all = FALSE
	viewer.find_place()
	for(var/z in 1 to world.maxz)
		var/turf/away = locate(home.x, home.y, z)
		if(!away || SScharacter_visibility.deck_of(away) == SScharacter_visibility.deck_of(home))
			continue
		eye.forceMove(away)
		TEST_ASSERT_NULL(viewer.look_of(owner), "A player on another deck was given a look.")
		owner.forceMove(away)
		TEST_ASSERT_NOTNULL(viewer.look_of(owner), "A body that came to the player's deck wasn't given a look.")
		owner.forceMove(home)
		TEST_ASSERT_NULL(viewer.look_of(owner), "A body that left the player's deck kept the look.")
		break
	eye.forceMove(home)
	TEST_ASSERT_NOTNULL(viewer.look_of(owner), "A player who came back wasn't given a look.")
	qdel(eye)
	TEST_ASSERT_NULL(viewer.look_of(owner), "A player who looks through nothing kept the look.")
	viewer.set_eye(owner)
	shown = viewer.look_of(owner)
	qdel(owner)
	TEST_ASSERT(length(viewer.images) == 1 && (hud in viewer.images) && !shown.loc, "A deleted body left its look behind.")

/// A look draws the body's overlays in the body's order, also when the same one is drawn twice.
/datum/unit_test/portal_test/character_look_order/Run()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT_NOTNULL(configure_test_penis(body), "Could not give the body a penis.")
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS, list())
	viewer.set_eye(body)
	var/image/shown = viewer.look_of(body)
	var/list/drawn = body.overlays.Copy()
	var/list/kept = shown.overlays.Copy()
	var/list/marks = list()
	for(var/opacity in 101 to 103)
		var/mutable_appearance/mark = mutable_appearance('icons/testing/greyscale_error.dmi', alpha = opacity)
		marks += mark.appearance
	var/mutable_appearance/hidden = mutable_appearance('icons/testing/greyscale_error.dmi', layer = -BODYPARTS_LAYER) // below the bar, so that stays where it is
	hidden.name = DRAWN_PENIS_NAME
	for(var/part in list(hidden.appearance, null))
		for(var/list/order as anything in list(list(1, 2, 1), list(2, 1, 2), list(3, 1, 3), list(1, 1, 2), list(1, 1, 2, 3), list(1, 2, 3)))
			var/list/added = list()
			var/list/left = list()
			for(var/index in order)
				added += marks[index]
				if(part)
					added += part
				left += marks[index]
			body.overlays = drawn + added
			SScharacter_visibility.fire()
			TEST_ASSERT(shown.overlays ~= (kept + left), "Drawing [json_encode(order)] put the look out of order.")

/**
 * A look follows what a body changes as a whole. It's taken back at once from a player who can't see the body, and other
 * images drawn in place of the body stay on top of it.
 */
/datum/unit_test/portal_test/character_look_follows/Run()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT_NOTNULL(configure_test_penis(body), "Could not give the body a penis.")
	var/datum/stripped_images_client/player = allocate(/datum/stripped_images_client, HIDE_DRAWN_PENIS, image(loc = body))
	player.character_viewer.set_eye(body)
	var/mutable_appearance/pictured = SScharacter_visibility.as_seen_by(player, body)
	TEST_ASSERT(pictured != body && !draws_hidden_part(pictured.overlays, HIDE_DRAWN_PENIS), "A picture taken before the first flush shows a hidden part.")
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS, list())
	viewer.set_eye(body)
	var/image/shown = viewer.look_of(body)
	TEST_ASSERT_NOTNULL(shown, "A player who hides penises sees one.")
	TEST_ASSERT(pictured.overlays ~= shown.overlays, "A picture taken before the first flush doesn't show what the player sees.")
	body.layer = ABOVE_ALL_MOB_LAYER
	body.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	body.maptext = "text"
	body.add_filter("character_visibility", 1, outline_filter(1, COLOR_RED))
	SScharacter_visibility.fire()
	TEST_ASSERT_EQUAL(shown.layer, body.layer, "The look isn't on the body's layer.")
	TEST_ASSERT_EQUAL(shown.mouse_opacity, body.mouse_opacity, "The look is clicked differently.")
	TEST_ASSERT_EQUAL(shown.maptext, body.maptext, "The look lost the body's text.")
	TEST_ASSERT_EQUAL(length(shown.filters), length(body.filters), "The look lost the body's filters.")
	TEST_ASSERT(shown.appearance_flags & KEEP_APART, "The body doesn't hand its colour and size on to the look.")

	pictured = SScharacter_visibility.as_seen_by(player, body)
	TEST_ASSERT(pictured != body && pictured.overlays ~= shown.overlays, "A picture of the body doesn't show what the player sees.")
	TEST_ASSERT_EQUAL(SScharacter_visibility.as_seen_by(player, body.loc), body.loc, "A picture of something without parts isn't of the thing itself.")
	player.character_viewer.set_eye(null)
	viewer.set_eye(null)
	SScharacter_visibility.flush()
	pictured = SScharacter_visibility.as_seen_by(player, body)
	TEST_ASSERT(pictured != body && !draws_hidden_part(pictured.overlays, HIDE_DRAWN_PENIS), "A delayed picture showed a hidden part after the player looked away.")
	viewer.set_eye(body)
	QDEL_NULL(player.character_viewer)
	TEST_ASSERT_EQUAL(SScharacter_visibility.as_seen_by(player, body), body, "A picture for a player who hides nothing isn't of the body itself.")

	body.color = COLOR_RED
	body.alpha = 128
	body.transform = body.transform.Scale(1.5)
	ADD_TRAIT(body, TRAIT_FLOATING_HELD, TRAIT_SOURCE_UNIT_TESTS)
	var/obj/item/right = allocate(/obj/item/crowbar)
	var/obj/item/left = allocate(/obj/item/wrench)
	TEST_ASSERT(body.put_in_r_hand(right) && (body.held_right in body.vis_contents) && !body.held_left, "The right hand alone needs a hover effect.")
	TEST_ASSERT(body.put_in_l_hand(left) && (body.held_left in body.vis_contents) && (body.held_right in body.vis_contents), "The second hand displaced the first.")
	var/list/hands = body.overlays_standing[HANDS_LAYER]
	var/image/left_hand = hands[1]
	var/image/right_hand = hands[2]
	TEST_ASSERT_EQUAL(left_hand.render_source, body.held_left.render_target, "The floating left item uses the wrong hand.")
	TEST_ASSERT_EQUAL(right_hand.render_source, body.held_right.render_target, "The floating right item uses the wrong hand.")
	TEST_ASSERT(left_hand.render_source != right_hand.render_source, "The floating items share one source.")
	TEST_ASSERT(body.dropItemToGround(right) && !(body.held_right in body.vis_contents) && (body.held_left in body.vis_contents), "Dropping one item detached the wrong hand.")
	body.dropItemToGround(left)
	for(var/atom/movable/attached as anything in body.vis_contents)
		TEST_ASSERT(attached.appearance_flags & KEEP_APART, "[attached.type] keeps a cryo tube's window from cutting the look.")

	var/mob/living/carbon/human/consistent/moth = allocate(/mob/living/carbon/human/consistent)
	moth.dna.features[FEATURE_MOTH_TWO_ARMS] = FALSE
	moth.set_species(/datum/species/moth)
	ADD_TRAIT(moth, TRAIT_FLOATING_HELD, TRAIT_SOURCE_UNIT_TESTS)
	for(var/index in 1 to 4)
		TEST_ASSERT(moth.put_in_hand(allocate(/obj/item/crowbar), index), "Could not put an item in hand [index].")
	hands = moth.get_held_overlays()
	TEST_ASSERT_EQUAL(length(hands), 4, "A floating item displaced a chest-arm item.")
	for(var/index in 1 to 4)
		var/image/hand = hands[index]
		TEST_ASSERT_EQUAL(!!hand.render_source, index <= 2, "Hand [index] used the wrong kind of overlay.")
	qdel(moth)

	var/obj/machinery/cryo_cell/tube = allocate(/obj/machinery/cryo_cell)
	tube.open_machine()
	tube.close_machine(body)
	shown = viewer.look_of(body)
	TEST_ASSERT(shown && !(shown.appearance_flags & KEEP_APART), "A cryo tube's window doesn't cut the look.")
	TEST_ASSERT(shown.color == body.color && shown.alpha == body.alpha && shown.transform ~= body.transform, "The look lost the body's colour, opacity or size in a cryo tube.")
	tube.open_machine()
	shown = viewer.look_of(body)
	TEST_ASSERT(shown && (shown.appearance_flags & KEEP_APART) && !shown.color && shown.alpha == 255 && shown.transform ~= matrix(), "The look has the body's colour, opacity and size twice, out of the cryo tube.")

	// this cloak leaves its user seeing themself
	var/obj/item/cursed_katana/katana = allocate(/obj/item/cursed_katana)
	var/datum/stripped_images_client/user = allocate(/datum/stripped_images_client, HIDE_DRAWN_PENIS, image(loc = body))
	user.mob = body
	user.character_viewer.client = user
	user.character_viewer.set_eye(body)
	katana.cloak(body, body)
	SEND_SIGNAL(body, COMSIG_MOB_UPDATE_SIGHT) // update_sight() does nothing without a client
	TEST_ASSERT_NULL(viewer.look_of(body), "A player sees a look of a body they can't see.")
	TEST_ASSERT_NOTNULL(user.character_viewer.look_of(body), "Someone cloaked sees the parts they hide on themself.")
	body.clear_sight(SEE_SELF)
	TEST_ASSERT_NULL(user.character_viewer.look_of(body), "A cloak left a look on someone who cannot see themself.")
	body.add_sight(SEE_SELF)
	TEST_ASSERT_NOTNULL(user.character_viewer.look_of(body), "Restoring self sight did not restore the cloaked look.")
	katana.uncloak(body)
	QDEL_NULL(user.character_viewer)
	viewer.see_invisible = SEE_INVISIBLE_OBSERVER
	body.SetInvisibility(INVISIBILITY_MAXIMUM, type)
	TEST_ASSERT_NULL(viewer.look_of(body), "A ghost sees a look of a body that nobody can see.")
	body.SetInvisibility(INVISIBILITY_OBSERVER, type)
	TEST_ASSERT_NOTNULL(viewer.look_of(body), "A ghost doesn't see the look of a body they can see.")
	body.RemoveInvisibility(type)

	var/image/disguise = image('icons/testing/greyscale_error.dmi', body)
	disguise.override = TRUE
	viewer.images.Insert(1, disguise)
	var/turf/home = body.loc
	body.moveToNullspace()
	SScharacter_visibility.flush()
	body.forceMove(home)
	SScharacter_visibility.flush()
	TEST_ASSERT(length(viewer.images) == 2 && viewer.images[2] == disguise, "A new look was drawn over a disguise.")

/// Every choice is saved on its own, and only hiding penises hides another part, bulges. Everything is hidden while the player or the server has ERP turned off.
/datum/unit_test/character_visibility_preferences/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	TEST_ASSERT_EQUAL(preferences.hidden_character_parts(), NONE, "A new player hides something.")
	var/list/bits = list()
	for(var/datum/preference/toggle/character_overlay/shown as anything in subtypesof(/datum/preference/toggle/character_overlay))
		var/datum/preference/entry = GLOB.preference_entries[shown]
		TEST_ASSERT(preferences.write_preference(entry, FALSE), "Could not write [shown].")
		preferences.value_cache -= shown
		var/expected = shown::hides == HIDE_DRAWN_PENIS ? HIDE_DRAWN_PENIS | HIDE_DRAWN_BULGES : shown::hides
		TEST_ASSERT_EQUAL(preferences.hidden_character_parts(), expected, "[shown] hides the wrong parts.")
		TEST_ASSERT(preferences.write_preference(entry, TRUE), "Could not write [shown] back.")
		bits |= shown::hides
	TEST_ASSERT_EQUAL(length(bits), 7, "The choices share a part or miss one.")
	var/configured = CONFIG_GET(flag/disable_erp_preferences)
	CONFIG_SET(flag/disable_erp_preferences, TRUE)
	var/hidden_by_server = preferences.hidden_character_parts()
	CONFIG_SET(flag/disable_erp_preferences, configured)
	TEST_ASSERT_EQUAL(hidden_by_server, HIDE_DRAWN_ALL, "The server turning ERP off left something shown.")
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/master_erp_preferences], FALSE)
	TEST_ASSERT_EQUAL(preferences.hidden_character_parts(), HIDE_DRAWN_ALL, "Turning ERP off left something shown.")

/// A player who hides penises sees a loincloth that one lifts drawn closed. That follows a length that changes nothing for
/// everyone else, and a harness over it changes nothing when it's drawn again.
/datum/unit_test/dirt_test/loincloth_visibility/Run()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/organ/genital/penis/penis = configure_test_penis(body)
	TEST_ASSERT(penis && make_testicles(body), "Could not give the body its parts.")
	penis.set_size(4)
	body.underwear = /datum/sprite_accessory/clothing/underwear/loincloth::name
	TEST_ASSERT(penis.apply_arousal_label("Very aroused"), "Could not lift the loincloth.")
	var/list/drawn = body.overlays.Copy()
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS, list())
	viewer.set_eye(body)
	var/image/shown = viewer.look_of(body)
	var/list/shorter = shown.overlays.Copy()
	penis.set_size(5)
	TEST_ASSERT(drawn ~= body.overlays, "The longer penis changed what everyone sees, so the test needs two other lengths.")
	shown = viewer.look_of(body)
	var/list/kept = shown.overlays.Copy()
	qdel(viewer)
	var/list/closed = seen_anew(body)
	TEST_ASSERT(!(closed ~= shorter), "The closed loincloth has one shape for both lengths, so the test needs two others.")
	TEST_ASSERT(kept ~= closed, "The closed loincloth kept its shape when the penis grew.")
	TEST_ASSERT(body.equip_to_slot_if_possible(allocate(/obj/item/clothing/under/misc/nova/gear_harness), ITEM_SLOT_ICLOTHING), "Could not put on the harness.")
	body.update_worn_undersuit()
	var/list/icons = drawn_icons(seen_anew(body))
	for(var/icon, times in drawn_icons(closed))
		TEST_ASSERT_EQUAL(icons[icon], times, "A harness drawn again changed the closed loincloth under it.")

/// Returns what a player who hides penises sees of a body once they come near.
/datum/unit_test/dirt_test/loincloth_visibility/proc/seen_anew(mob/living/carbon/human/body)
	RETURN_TYPE(/list)
	SScharacter_visibility.flush()
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS, list())
	viewer.set_eye(body)
	var/image/shown = viewer.look_of(body)
	. = shown.overlays.Copy()
	qdel(viewer)

/// Take the same snapshot as the examine panel, before a viewer opens its second map.
/datum/unit_test/dirt_test/proc/visibility_panel(mob/living/carbon/human/body)
	RETURN_TYPE(/atom/movable/screen/map_view/examine_panel_screen)
	var/atom/movable/screen/map_view/examine_panel_screen/panel = allocate(/atom/movable/screen/map_view/examine_panel_screen)
	panel.moveToNullspace()
	panel.draw_holder(body)
	return panel

/**
 * Hiding climax residue leaves other dirt. Residue on its own is left out. What's baked together with mud is baked again
 * without it, and the look draws that once it's done.
 */
/datum/unit_test/dirt_test/character_visibility/Run()
	SSdirt.finish_all()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT_NOTNULL(configure_test_penis(body), "Could not give the body a penis.")
	right_sided(body)
	dirt_mess_place_variant(body, DIRT_ZONE_CHEST, 1, 0)
	SSdirt.finish_all()
	var/datum/component/dirtiness/carrier = body.GetComponent(/datum/component/dirtiness)
	TEST_ASSERT(length(body.drawn_stains()) && !carrier.skin.versions, "Residue was baked a second time with nobody to see it.")
	TEST_ASSERT(dirt_land_variant(body, DIRT_CAUSE_WALK, DIRT_MATERIAL_MUD, 3, 0), "Could not land mud.")
	SSdirt.finish_all()
	// an earlier test may have baked the same mud
	var/datum/dirt_mask_request/mud = carrier.skin.request.without(HIDE_DRAWN_CLIMAX)
	SSdirt.masks.forget(mud.mask_key())
	var/list/drawn = body.overlays.Copy()
	var/datum/character_viewer/other = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS, list())
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_CLIMAX, list())
	other.set_eye(body)
	viewer.set_eye(body)
	var/image/shown = viewer.look_of(body)
	TEST_ASSERT_NOTNULL(shown, "A player who hides climax residue sees some.")
	var/list/waiting = shown.overlays.Copy()
	SSdirt.finish_all()
	TEST_ASSERT_EQUAL(viewer.look_of(body), shown, "A finished bake gave the player another image.")
	TEST_ASSERT(!(waiting ~= shown.overlays) && !(shown.overlays ~= drawn), "The look didn't draw the mud without the residue.")
	TEST_ASSERT(drawn ~= body.overlays, "Hiding the residue changed the body itself.")
	var/datum/dirt_drawing/clean = carrier.skin.versions[HIDE_DRAWN_CLIMAX]
	TEST_ASSERT(length(clean?.masks?.baked_by_limb) && !clean.masks.shaped_by, "The mud was lost.")
	TEST_ASSERT_EQUAL(length(clean.request.splats), 1, "The wrong number of deposits was kept.")
	var/datum/dirt_splat/kept = clean.request.splats[1]
	TEST_ASSERT_EQUAL(kept.material, DIRT_MATERIAL_MUD, "The wrong deposit was kept.")
	var/atom/movable/screen/map_view/examine_panel_screen/panel = visibility_panel(body)
	var/datum/component/character_visibility/copy = panel.GetComponent(/datum/component/character_visibility)
	var/datum/copied_stains/original = copy.snapshot
	panel.draw_holder(body)
	TEST_ASSERT_EQUAL(copy.snapshot, original, "An idle panel discarded the same picture's masks.")
	var/list/expected = drawn_icons(shown.overlays)
	qdel(viewer)
	TEST_ASSERT(other.look_of(body) && !length(viewer.images), "The look without residue was kept with nobody left to see it.")
	body.wash(CLEAN_WASH)
	SSdirt.finish_all()
	SSdirt.masks.forget(mud.mask_key())
	var/datum/character_viewer/late = allocate(/datum/character_viewer, HIDE_DRAWN_CLIMAX, list())
	late.sees_all = TRUE
	late.find_place()
	TEST_ASSERT_NOTNULL(late.look_of(panel), "The panel lost the stain when the wearer washed.")
	// The live body can stop waiting for the same bake while the panel still needs it.
	SSdirt.masks_for(mud, body, DIRT_REDRAW_VIEWS)
	SSdirt.drop_mask_job(mud.mask_key(), body, DIRT_REDRAW_VIEWS)
	TEST_ASSERT(SSdirt.mask_jobs[mud.mask_key()], "A superseded live stain cancelled the panel's bake.")
	SSdirt.masks_for(mud, body, DIRT_REDRAW_BODY)
	SSdirt.drop_mask_job(mud.mask_key(), body)
	TEST_ASSERT(SSdirt.mask_jobs[mud.mask_key()], "Washing cancelled the panel's bake.")
	SSdirt.finish_all()
	var/image/picture = late.look_of(panel)
	var/image/captured = picture.overlays[1]
	TEST_ASSERT(drawn_icons(captured.overlays) ~= expected, "The panel lost the mud that shared an icon with residue.")
	panel.draw_holder(body)
	TEST_ASSERT(copy.snapshot != original && (copy.snapshot.icons ~= body.drawn_stains()), "The panel kept the old masks after showing the washed body.")
	qdel(late)
	check_other_dirt(DIRT_CAUSE_PLUNGE, DIRT_MATERIAL_MUD, /obj/item/clothing/suit/armor/vest)
	check_other_dirt(DIRT_CAUSE_SWEAT, DIRT_MATERIAL_SWEAT, /obj/item/clothing/under/color/grey)
	check_boxers()
	check_garment(/obj/item/clothing/under/costume/seifuku, ITEM_SLOT_ICLOTHING)
	check_garment(/obj/item/clothing/suit/apron/overalls, ITEM_SLOT_OCLOTHING)
	check_part_over_clothes()
	check_cut_underwear()

/// Hiding penises, testicles or bulges leaves the other two. Both parts are behind a skirt a bulge lifts, and a tip is over jeans.
/datum/unit_test/dirt_test/bulge_visibility/Run()
	check_garment(/obj/item/clothing/under/dress/skirt/plaid, 12)
	check_garment(/obj/item/clothing/under/dress/skirt/nova/swept, 6)
	check_garment(/obj/item/clothing/under/dress/skirt/nova/swept, 12, tinted = TRUE, digitigrade = TRUE)
	check_garment(/obj/item/clothing/under/pants/jeans, 49)
	check_mess()

/datum/unit_test/dirt_test/bulge_visibility/proc/check_garment(garment, length, tinted = FALSE, digitigrade = FALSE)
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	if(digitigrade)
		TEST_ASSERT(set_legs(body, DIGITIGRADE_LEGS), "Could not give the wearer digitigrade legs.")
	var/obj/item/organ/genital/penis/penis = configure_test_penis(body)
	var/obj/item/organ/genital/testicles/testicles = make_testicles(body)
	TEST_ASSERT(penis && testicles, "Could not give the body its parts.")
	penis.set_size(length)
	penis.bodypart_overlay.set_dye_color("#112233", penis)
	testicles.bodypart_overlay.set_dye_color("#445566", testicles)
	var/obj/item/clothing/under/uniform = allocate(garment)
	if(tinted)
		uniform.add_atom_colour(list(0.7,0.1,0.1, 0.1,0.8,0.1, 0.2,0.1,0.6, 0,0,0), FIXED_COLOUR_PRIORITY)
	TEST_ASSERT(body.equip_to_slot_if_possible(uniform, ITEM_SLOT_ICLOTHING) && penis.apply_arousal_label("Very aroused"), "Could not draw a bulge in [garment].")
	uniform.add_blood_DNA(list("Test DNA" = get_blood_type(/datum/blood_type/human/o_minus)))

	// briefs hold the penis in, so over them the skirt tents closed
	body.underwear = /datum/sprite_accessory/clothing/underwear/male_briefs::name
	body.update_body()
	var/list/closed_cloth = cloth_icons(body)
	var/list/closed = drawn_icons(body.overlays) - drawn_icons(standing_images(body.overlays_standing[BODY_LAYER]))
	body.underwear = "Nude"
	body.update_body()

	var/list/drawn = drawn_icons(body.overlays)
	var/list/cloth = cloth_icons(body)
	var/list/penis_icons = list()
	var/list/testicle_icons = list()
	var/image/behind
	for(var/image/part as anything in body.drawn_limb_icons(BODY_ZONE_CHEST))
		if(part.color == "#112233")
			penis_icons |= part.icon
		else if(part.color == "#445566")
			testicle_icons |= part.icon
			behind = part
	TEST_ASSERT(length(penis_icons), "The bulge in [garment] shows no penis.")
	var/datum/bodypart_overlay/mutant/genital/penis/look = penis.bodypart_overlay
	var/cut = look.bulge_cut_icon
	TEST_ASSERT_EQUAL(!!cut, garment != /obj/item/clothing/under/pants/jeans, "Unexpected cut on [garment].")
	TEST_ASSERT(length(cut ? closed_cloth : cloth), "No cloth to check on [garment].")
	if(tinted)
		TEST_ASSERT(look.bulge_palette, "The tinted skirt needs to draw its cloth in separate shades.")
		garment = "tinted [garment]"
	var/list/without_penis = cut ? closed : drawn - penis_icons
	check_look(body, HIDE_DRAWN_PENIS, without_penis, "[garment] without penises", behind, cut)
	check_look(body, HIDE_DRAWN_TESTICLES, drawn - testicle_icons, "[garment] without testicles")
	check_look(body, HIDE_DRAWN_PENIS | HIDE_DRAWN_TESTICLES, without_penis - testicle_icons, "[garment] without penises and testicles")
	check_look(body, HIDE_DRAWN_BULGES, without_penis - (cut ? closed_cloth : cloth), "[garment] without bulges")
	if(tinted)
		var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS, list())
		viewer.set_eye(body)
		var/list/expected = viewer.look_of(body).overlays.Copy()
		var/atom/movable/screen/map_view/panel = visibility_panel(body)
		TEST_ASSERT(body.dropItemToGround(uniform), "Could not remove [garment].")
		viewer.sees_all = TRUE
		viewer.find_place()
		var/image/picture = viewer.look_of(panel)
		var/image/captured = picture.overlays[1]
		TEST_ASSERT(captured.overlays ~= expected, "The copied [garment] changed after the wearer undressed.")

/// Returns the icons of a bulge's cloth (drawn_icons()).
/datum/unit_test/dirt_test/bulge_visibility/proc/cloth_icons(mob/living/carbon/human/body)
	RETURN_TYPE(/list)
	var/list/cloth = list()
	for(var/image/part as anything in body.drawn_limb_icons(BODY_ZONE_CHEST))
		if(part.name == BULGE_CLOTH_NAME)
			cloth += part
	return drawn_icons(cloth)

/// Fails unless a player who hides these parts sees these icons, as many times each.
/datum/unit_test/dirt_test/bulge_visibility/proc/check_look(mob/living/carbon/human/body, hidden, list/expected, what, image/behind, cut)
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, hidden, list())
	viewer.set_eye(body)
	var/image/shown = viewer.look_of(body)
	var/list/seen = drawn_icons(shown ? shown.overlays : body.overlays)
	if(cut)
		// The closed skirt keeps only the pixels the cut left uncovered, on a new sprite and its blocker.
		TEST_ASSERT(behind && shown, "[what] needs testicles behind the skirt and a separate look.")
		var/image/kept
		for(var/image/part as anything in drawn_appearances(shown.overlays))
			if(part.color == behind.color)
				kept = part
				break
		TEST_ASSERT(kept && kept.layer > -UNIFORM_LAYER && kept.layer < -UNIFORM_LAYER + BULGE_ABOVE_COVER, "[what] lost or misplaced the testicles.")
		var/icon/original = icon(behind.icon, behind.icon_state)
		for(var/facing in GLOB.cardinals)
			var/list/open = mask_pixels(original, facing) - mask_pixels(cut, facing)
			TEST_ASSERT(mask_pixels(kept.icon, facing) ~= open, "[what] shows the wrong pixels facing [dir2text(facing)].")
		TEST_ASSERT_EQUAL(seen[kept.icon], drawn_icons(body.overlays)[behind.icon], "[what] lost the blocker.")
		seen -= kept.icon
	qdel(viewer)
	TEST_ASSERT_EQUAL(length(seen), length(expected), "[what] draws the wrong number of icons.")
	for(var/icon, times in expected)
		TEST_ASSERT_EQUAL(seen[icon], times, "[what] draws the wrong icons.")

/// Mess on testicles behind a lifted skirt shows only where they do, for a player who hides penises.
/datum/unit_test/dirt_test/bulge_visibility/proc/check_mess()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/organ/genital/penis/penis = configure_test_penis(body)
	TEST_ASSERT(penis && make_testicles(body), "Could not give the body its parts.")
	penis.set_size(12)
	TEST_ASSERT(body.equip_to_slot_if_possible(allocate(/obj/item/clothing/under/dress/skirt/plaid), ITEM_SLOT_ICLOTHING) && penis.apply_arousal_label("Very aroused"), "Could not lift the skirt.")
	var/datum/component/dirtiness/carrier = body.LoadComponent(/datum/component/dirtiness)
	add_mess_variant(carrier, DIRT_ZONE_GROIN, ORGAN_SLOT_TESTICLES, 2, 0)
	carrier.mess_changed(ORGAN_SLOT_TESTICLES)
	SSdirt.finish_all()
	var/datum/dirt_drawing/share = carrier.part_drawings[ORGAN_SLOT_TESTICLES]
	var/stain = share.masks.baked
	TEST_ASSERT(drawn_icons(body.overlays)[stain], "The testicles behind the skirt don't draw their mess.")
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS, list())
	viewer.set_eye(body)
	var/image/shown = viewer.look_of(body)
	var/image/mess
	for(var/image/part as anything in drawn_appearances(shown.overlays))
		if(part.name == BULGE_TESTICLES_NAME && !part.icon)
			mess = part.overlays[1]
	TEST_ASSERT(mess, "A player who hides penises sees the testicles without their mess.")
	var/datum/bodypart_overlay/mutant/genital/penis/look = penis.bodypart_overlay
	var/covered = 0
	for(var/facing in GLOB.cardinals)
		var/list/whole = mask_pixels(stain, facing)
		var/list/open = whole - mask_pixels(look.bulge_cut_icon, facing)
		covered += length(whole) - length(open)
		TEST_ASSERT(mask_pixels(mess.icon, facing) ~= open, "Mess on testicles shows over a closed skirt facing [dir2text(facing)].")
	TEST_ASSERT(covered, "The skirt covers none of the mess, so nothing was checked.")

/// Residue on a garment has a hole where breasts lie over it.
/datum/unit_test/dirt_test/character_visibility/proc/check_part_over_clothes()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/organ/genital/breasts/breasts = make_breasts(body, 7)
	var/obj/item/clothing/jumpsuit = allocate(/obj/item/clothing/under/color/grey)
	TEST_ASSERT(body.equip_to_slot_if_possible(jumpsuit, ITEM_SLOT_ICLOTHING), "Could not dress the body.")
	TEST_ASSERT(breasts?.apply_visibility_label("Custom") && breasts.apply_layering_label("Above all clothing"), "Could not draw the breasts over the jumpsuit.")
	dirt_mess_place_variant(body, DIRT_ZONE_CHEST, 2, 0)
	dirt_mess_place_variant(body, DIRT_ZONE_GROIN, 2, 0)
	SSdirt.finish_all()
	var/datum/component/dirtiness/carrier = jumpsuit.GetComponent(/datum/component/dirtiness)
	var/list/seen = hide_for_one_and_all(body, breasts, HIDE_DRAWN_BREASTS)
	check_reshaped(seen, carrier.cloth.masks.baked, "Residue around breasts over a jumpsuit")

/// Dirt on underwear keeps to its sprite, which is cut for a bulge.
/datum/unit_test/dirt_test/character_visibility/proc/check_cut_underwear()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/organ/genital/penis/organ = configure_test_penis(body)
	TEST_ASSERT_NOTNULL(organ, "Could not give the body a penis.")
	organ.set_size(12)
	body.underwear = /datum/sprite_accessory/clothing/underwear/loincloth::name
	body.update_body()
	TEST_ASSERT(organ.apply_arousal_label("Very aroused"), "Could not arouse the wearer.")
	right_sided(body)
	dirt_land_variant(body, DIRT_CAUSE_PLUNGE, DIRT_MATERIAL_MUD, 1, 0)
	SSdirt.finish_all()
	var/datum/component/dirtiness/carrier = body.GetComponent(/datum/component/dirtiness)
	var/list/seen = hide_for_one_and_all(body, organ, HIDE_DRAWN_BULGES)
	var/datum/dirt_drawing/loincloth = carrier.underclothes_drawings[dirt_underclothes_key(DIRT_UNDERCLOTHES_UNDERWEAR, body.underwear)]
	check_reshaped(seen, loincloth.masks.baked, "Mud on a cut loincloth")

/**
 * Hides a part for one player, then sets it to "Never show".
 *
 * Returns:
 * - list(what the body drew before, what the player saw then)
 */
/datum/unit_test/dirt_test/character_visibility/proc/hide_for_one_and_all(mob/living/carbon/human/body, obj/item/organ/genital/part, hidden)
	var/list/drawn = body.overlays.Copy()
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, hidden, list())
	viewer.set_eye(body)
	var/image/shown = viewer.look_after_bakes(body)
	var/list/visible = shown?.overlays.Copy()
	qdel(viewer)
	TEST_ASSERT(part.apply_visibility_label("Never show"), "Could not hide [part] for everyone.")
	SSdirt.finish_all()
	return list(drawn, visible)

/// Checks that only the player saw a stain that's drawn now that everyone's view lacks the part (hide_for_one_and_all()).
/datum/unit_test/dirt_test/character_visibility/proc/check_reshaped(list/seen, stain, what)
	TEST_ASSERT(stain && !drawn_icons(seen[1])[stain], "[what] doesn't take the shape of the part.")
	TEST_ASSERT(drawn_icons(seen[2])[stain], "[what] keeps the shape of a hidden part.")

/// A player who hides residue sees no trace of it in other dirt: no holes in mud on a part or in sweat on a garment, and
/// nothing that's gone while the dirt is baked again.
/datum/unit_test/dirt_test/character_visibility/proc/check_other_dirt(cause, material, garment)
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT(configure_test_penis(body) && make_breasts(body, 7) && make_butt(body), "Could not give the body its parts.")
	TEST_ASSERT(body.equip_to_appropriate_slot(allocate(garment)), "Could not dress the body.")
	right_sided(body)
	TEST_ASSERT(dirt_land_variant(body, cause, material, 3, 0), "Could not land [material].")
	SSdirt.finish_all()
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_CLIMAX, list())
	viewer.set_eye(body)
	TEST_ASSERT_NULL(viewer.look_of(body), "A player was given a look of a body without residue.")
	var/list/before = body.overlays.Copy()
	for(var/zone in dirt_mess_zones())
		dirt_mess_place_variant(body, zone, 2, 0)
	for(var/rounds in list(1, INFINITY))
		SSdirt.finish_all(rounds)
		var/image/shown = viewer.look_of(body)
		TEST_ASSERT(shown && same_draw_order(shown.overlays, before), "Residue on [material] [rounds == 1 ? "changed it while it was baked again" : "left a trace"].")

/// Residue on boxers draws a second time over the cloth of the bulge in them, and on its blocker.
/datum/unit_test/dirt_test/character_visibility/proc/check_boxers()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/organ/genital/penis/organ = configure_test_penis(body)
	TEST_ASSERT_NOTNULL(organ, "Could not give the body a penis.")
	organ.set_size(12)
	body.underwear = /datum/sprite_accessory/clothing/underwear/male_boxers::name
	body.update_body()
	TEST_ASSERT(organ.apply_arousal_label("Very aroused"), "Could not arouse the wearer.")
	dirt_mess_place_variant(body, DIRT_ZONE_GROIN, 2, 0)
	SSdirt.finish_all()
	var/datum/component/dirtiness/carrier = body.GetComponent(/datum/component/dirtiness)
	var/datum/dirt_drawing/boxers = carrier.underclothes_drawings?[dirt_underclothes_key(DIRT_UNDERCLOTHES_UNDERWEAR, body.underwear)]
	var/datum/bodypart_overlay/mutant/genital/penis/look = organ.bodypart_overlay
	var/stamp = boxers?.masks?.baked
	var/clipped = bulge_clipped_icon(stamp, "", look.bulge_template)
	TEST_ASSERT(clipped && clipped != stamp && drawn_icons(body.overlays)[clipped] >= 2, "The residue wasn't drawn over the bulge.")
	var/datum/character_viewer/without_climax = allocate(/datum/character_viewer, HIDE_DRAWN_CLIMAX, list())
	without_climax.set_eye(body)
	var/image/shown = without_climax.look_of(body)
	var/list/seen = drawn_icons(shown?.overlays)
	TEST_ASSERT(shown && !seen[stamp] && !seen[clipped], "Some of the residue was left.")
	var/datum/character_viewer/without_bulges = allocate(/datum/character_viewer, HIDE_DRAWN_BULGES, list())
	without_bulges.set_eye(body)
	shown = without_bulges.look_of(body)
	seen = drawn_icons(shown?.overlays)
	TEST_ASSERT(shown && seen[stamp] && !seen[clipped], "Hiding the bulge hid the residue on the boxers, or left it hanging.")
	var/datum/character_viewer/without_penises = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS, list())
	without_penises.set_eye(body)
	TEST_ASSERT_NULL(without_penises.look_of(body), "Hiding penises changed a bulge that shows none.")

/// Residue on a garment draws a second time over the cloth of a bulge in it. A skirt that's cut to the shape under it has
/// its residue cut too.
/datum/unit_test/dirt_test/character_visibility/proc/check_garment(path, slot)
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/organ/genital/penis/organ = configure_test_penis(body, shape_name = "Hemi")
	TEST_ASSERT_NOTNULL(organ, "Could not give the body a penis.")
	organ.set_size(12)
	var/obj/item/clothing/garment = allocate(path)
	TEST_ASSERT(body.equip_to_slot_if_possible(garment, slot), "Could not put on [garment].")
	TEST_ASSERT(organ.apply_arousal_label("Very aroused"), "Could not arouse the wearer.")
	dirt_mess_place_variant(body, DIRT_ZONE_GROIN, 2, 0)
	SSdirt.finish_all()
	var/datum/component/dirtiness/carrier = garment.GetComponent(/datum/component/dirtiness)
	var/stain = carrier?.cloth?.masks?.baked
	var/datum/bodypart_overlay/mutant/genital/penis/look = organ.bodypart_overlay
	var/list/stamps = list(bulge_clipped_icon(stain, "", look.bulge_template))
	if(slot == ITEM_SLOT_ICLOTHING)
		TEST_ASSERT(istype(look.bulge_uniform_cut, /datum/bulge_hem), "[garment] wasn't cut to the shape under it.")
		stamps += bulge_cut_sprite(stain, "", bulge_fitted_cut(look.bulge_uniform_cut, look.bulge_uncut_icon, look.bulge_uncut_state))
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_CLIMAX, list())
	viewer.set_eye(body)
	var/image/shown = viewer.look_of(body)
	var/list/drawn = drawn_icons(body.overlays)
	var/list/seen = drawn_icons(shown?.overlays)
	for(var/stamp in stamps)
		TEST_ASSERT(stamp && drawn[stamp], "Residue on [garment] wasn't drawn with the bulge.")
		TEST_ASSERT(shown && !seen[stamp], "Some residue on [garment] was left.")

/// A player who hides residue sees the same mud whether or not it was being baked again as they came.
/datum/unit_test/dirt_test/late_visibility/Run()
	SSdirt.finish_all()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	right_sided(body)
	TEST_ASSERT(dirt_land_variant(body, DIRT_CAUSE_WALK, DIRT_MATERIAL_MUD, 3, 0), "Could not land mud.")
	dirt_mess_place_variant(body, DIRT_ZONE_CHEST, 2, 0)
	SSdirt.finish_all()
	TEST_ASSERT(body.equip_to_slot_if_possible(allocate(/obj/item/clothing/head/soft), ITEM_SLOT_HEAD), "Could not put on the cap.")
	SSdirt.redraw_next()
	var/datum/component/dirtiness/carrier = body.GetComponent(/datum/component/dirtiness)
	TEST_ASSERT(carrier.skin.key != carrier.skin.masks.key, "The cap didn't have the dirt baked again.")
	var/list/seen = list()
	for(var/turn in 1 to 2)
		var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_CLIMAX, list())
		viewer.set_eye(body)
		var/image/shown = viewer.look_after_bakes(body)
		seen += list(shown.overlays.Copy())
		qdel(viewer)
		SScharacter_visibility.flush()
	TEST_ASSERT(seen[1] ~= seen[2], "A player who hides residue came while mud was baked again, and doesn't see it.")

	var/datum/character_viewer/witness = allocate(/datum/character_viewer, HIDE_DRAWN_CLIMAX, list())
	witness.set_eye(body)
	TEST_ASSERT_NOTNULL(witness.look_of(body), "There was no residue to hide before washing.")
	body.wash(CLEAN_WASH)
	SSdirt.finish_all()
	SScharacter_visibility.fire()
	TEST_ASSERT_NULL(witness.look_of(body), "A clean body kept its look.")
	var/datum/component/character_visibility/character = body.GetComponent(/datum/component/character_visibility)
	TEST_ASSERT_EQUAL(length(character.clean_stains), 0, "A clean body kept baking stains for a look it no longer draws.")

/// Hiding a part draws a character as setting it to "Never show" on them does: aroused, beside something that glows, and with
/// residue that lies on it, thins beside it or has a hole for it.
/datum/unit_test/dirt_test/individual_visibility/Run()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	var/list/organs = list()
	organs[ORGAN_SLOT_PENIS] = configure_test_penis(body)
	organs[ORGAN_SLOT_BREASTS] = make_breasts(body, 7)
	organs[ORGAN_SLOT_BUTT] = make_butt(body)
	organs[ORGAN_SLOT_VAGINA] = make_genital(body, /obj/item/organ/genital/vagina, ORGAN_SLOT_VAGINA, /datum/sprite_accessory/genital/vagina/human::name, list("vagina_uses_skincolor" = FALSE, "vagina_uses_skintones" = FALSE))
	organs[ORGAN_SLOT_TESTICLES] = make_testicles(body)
	compare_all(body, organs, "bare")
	for(var/slot, part in organs)
		var/obj/item/organ/genital/organ = part
		organ.apply_arousal_label("Very aroused")
	var/obj/item/clothing/gloves/ring/diamond/glowing = allocate(/obj/item/clothing/gloves/ring/diamond)
	body.equip_to_slot_if_possible(glowing, ITEM_SLOT_GLOVES)
	body.add_overlay(emissive_appearance('icons/testing/greyscale_error.dmi', "", body))
	for(var/zone in dirt_mess_zones())
		dirt_mess_place_variant(body, zone, 2, 0)
	SSdirt.finish_all()
	compare_all(body, organs, "messy")

/datum/unit_test/dirt_test/individual_visibility/proc/compare_all(mob/living/carbon/human/body, list/organs, state)
	for(var/slot, part in organs)
		var/obj/item/organ/genital/organ = part
		TEST_ASSERT_NOTNULL(organ, "Could not give the body \a [slot].")
		var/datum/character_viewer/viewer = allocate(/datum/character_viewer, SScharacter_visibility.part_names[drawn_part_name(slot)], list())
		viewer.set_eye(body)
		SScharacter_visibility.flush()
		SSdirt.finish_all()
		var/image/shown = viewer.look_of(body)
		var/list/visible = shown?.overlays.Copy() || list()
		visible.Cut(1, length(bars_in(shown)) + 1) // the bar comes first
		TEST_ASSERT(shown && !(visible ~= body.overlays), "[state]: hiding the [slot] changed nothing.")
		qdel(viewer)
		TEST_ASSERT(organ.apply_visibility_label("Never show"), "[state]: could not hide the [slot].")
		SSdirt.finish_all()
		TEST_ASSERT(same_draw_order(visible, body.overlays), "[state]: hiding the [slot] didn't match its own \"Never show\".")
		TEST_ASSERT(organ.apply_visibility_label("Hidden by clothes"), "[state]: could not show the [slot] again.")
		SSdirt.finish_all()

/// Switching a part off and on again leaves what a player who hides another one sees as it was. The body may draw the same
/// stain all along, while what that player sees in its place changes with the part.
/datum/unit_test/dirt_test/switched_part_visibility/Run()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/organ/genital/testicles/testicles = make_testicles(body)
	TEST_ASSERT(testicles && configure_test_penis(body), "Could not give the body its parts.")
	dirt_mess_place_variant(body, DIRT_ZONE_GROIN, 3, 6)
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS, list())
	viewer.set_eye(body)
	var/list/seen = list()
	var/list/stains = list()
	for(var/label in list("Hidden by clothes", "Never show", "Hidden by clothes"))
		TEST_ASSERT(testicles.apply_visibility_label(label), "Could not set the testicles to \"[label]\".")
		var/image/shown = viewer.look_after_bakes(body)
		seen += list(shown.overlays.Copy())
		stains += list(body.drawn_stains(HIDE_DRAWN_PENIS))
	var/same_stain = FALSE
	for(var/icon, other in stains[1])
		if(stains[2][icon] && stains[2][icon] != other)
			same_stain = TRUE
	TEST_ASSERT(same_stain, "Every stain changed on the body itself, so the test needs another one.")
	TEST_ASSERT(same_draw_order(seen[1], seen[3]), "The testicles went and came back, and a player who hides penises sees another stain.")

/// Whatever draws a copy of a person hides the same parts: a portal device, a wall portal's relay, and the examine panel on
/// its second map.
/datum/unit_test/dirt_test/portal_visibility/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT_NOTNULL(make_genital(wearer, /obj/item/organ/genital/anus, ORGAN_SLOT_ANUS, /datum/sprite_accessory/genital/anus/donut::name, list()), "Could not give the wearer an anus.")
	TEST_ASSERT_NOTNULL(make_butt(wearer), "Could not give the wearer a butt.")
	var/obj/item/clothing/sextoy/portal_fleshlight/device = make_device(wearer, ORGAN_SLOT_ANUS)
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_ANUS | HIDE_DRAWN_BUTT, list())
	viewer.set_eye(wearer)
	var/image/shown = viewer.look_of(device)
	TEST_ASSERT(shown && length(shown.overlays) < length(device.overlays), "The portal device still shows the anus.")
	device.clear_link()
	SScharacter_visibility.fire()
	TEST_ASSERT_NULL(viewer.look_of(device), "A device with nothing to hide kept its look.")
	TEST_ASSERT_NULL(device.GetComponent(/datum/component/character_visibility), "An unlinked device kept watching the wearer.")
	check_loot_icons(wearer, device)

	var/list/portals = make_portal_pair()
	var/obj/structure/lewd_portal/receiving_portal = portals[2]
	var/obj/effect/lewd_portal_relay/relay = allocate(/obj/effect/lewd_portal_relay, receiving_portal.loc, wearer, receiving_portal)
	TEST_ASSERT(draws_hidden_part(relay.overlays, HIDE_DRAWN_BUTT), "The relay doesn't draw the butt.")
	shown = viewer.look_of(relay)
	TEST_ASSERT(shown && !draws_hidden_part(shown.overlays, HIDE_DRAWN_BUTT), "The relay still shows the butt.")

	var/atom/movable/screen/map_view/panel = visibility_panel(wearer)
	TEST_ASSERT_NULL(viewer.look_of(panel), "A player without the panel open was given its look.")
	viewer.sees_all = TRUE
	viewer.find_place()
	shown = viewer.look_of(panel)
	TEST_ASSERT(shown && length(shown.overlays) && !draws_hidden_part(shown.overlays, HIDE_DRAWN_BUTT), "The panel still shows the butt.")

	TEST_ASSERT_NOTNULL(configure_test_penis(wearer), "Could not give the wearer a penis.")
	device = make_device(wearer, ORGAN_SLOT_PENIS)
	dirt_mess_place_variant(wearer, DIRT_ZONE_COCK, 3, 0)
	SSdirt.finish_all()
	device.update_appearance()
	var/list/stains = wearer.drawn_stains()
	TEST_ASSERT(draws_hidden_part(device.overlays, HIDE_DRAWN_CLIMAX, stains), "The portal device doesn't draw the residue.")
	var/datum/character_viewer/without_climax = allocate(/datum/character_viewer, HIDE_DRAWN_CLIMAX, list())
	without_climax.set_eye(wearer)
	shown = without_climax.look_of(device)
	TEST_ASSERT(shown && length(shown.overlays) && !draws_hidden_part(shown.overlays, HIDE_DRAWN_CLIMAX, stains), "The portal device still shows the residue.")

	// The panel keeps its picture after the person washes. Its first viewer may arrive later.
	viewer.sees_all = FALSE
	viewer.find_place()
	var/atom/movable/screen/map_view/snapshot = visibility_panel(wearer)
	TEST_ASSERT(draws_hidden_part(snapshot.overlays, HIDE_DRAWN_CLIMAX, stains), "The copy has no residue to hide.")
	wearer.wash(CLEAN_WASH)
	SSdirt.finish_all()
	TEST_ASSERT(!draws_hidden_part(wearer.overlays, HIDE_DRAWN_CLIMAX, wearer.drawn_stains()), "The wearer still has residue after washing.")
	without_climax.sees_all = TRUE
	without_climax.find_place()
	shown = without_climax.look_of(snapshot)
	TEST_ASSERT(shown && !draws_hidden_part(shown.overlays, HIDE_DRAWN_CLIMAX, stains), "The panel shows old residue to a late viewer.")

/// Only a generated picture can contain the old overlays. DMI icons must keep their icon state.
/datum/unit_test/dirt_test/portal_visibility/proc/check_loot_icons(mob/living/carbon/human/wearer, obj/item/device)
	var/datum/client_interface/player = allocate(/datum/client_interface)
	player.mob = wearer
	var/datum/lootpanel/loot = allocate(/datum/lootpanel, player)
	var/datum/search_object/entry = new(player, device)
	entry.icon = "[device.icon]"
	entry.icon_state = "paired"
	loot.add_to_index(entry)
	loot.refresh_character_icons()
	TEST_ASSERT(!length(loot.to_image) && entry.icon, "Refreshing a simple icon queued a PNG with a DMI state.")
	entry.icon_state = null
	entry.icon = "old picture"
	loot.refresh_character_icons()
	loot.refresh_character_icons()
	TEST_ASSERT(!entry.icon && length(loot.to_image) == 1 && loot.to_image[1] == entry, "An unlinked device's picture wasn't queued exactly once.")
	qdel(loot)
	player.mob = null

/// Returns a portal device linked to a receiver worn in this slot.
/datum/unit_test/dirt_test/portal_visibility/proc/make_device(mob/living/carbon/human/wearer, slot)
	RETURN_TYPE(/obj/item/clothing/sextoy/portal_fleshlight)
	var/obj/item/clothing/sextoy/portal_fleshlight/device = allocate(/obj/item/clothing/sextoy/portal_fleshlight)
	var/obj/item/clothing/sextoy/portal_panties/receiver = allocate(/obj/item/clothing/sextoy/portal_panties)
	receiver.forceMove(wearer)
	wearer.set_lewd_slot_item(slot, receiver)
	receiver.update_target(wearer, slot)
	receiver.linked_fleshlight = device
	device.linked_panties = receiver
	device.update_appearance()
	return device

/// Stands in for a client.
/datum/stripped_images_client
	/// The images it's shown.
	var/list/images = list()
	/// How it sees characters.
	var/datum/character_viewer/character_viewer
	/// Whom it plays.
	var/mob/mob

/datum/stripped_images_client/New(choices, image/original)
	images += original
	character_viewer = new(choices, images)

/datum/stripped_images_client/Destroy(force)
	QDEL_NULL(character_viewer)
	return ..()

/// A cyborg's parts lose the hidden ones and keep the rest as they are, also once it turns.
/datum/unit_test/cyborg_character_visibility/Run()
	var/mob/living/silicon/robot/robot = EASY_ALLOCATE()
	var/model_id = cyborg_appearance_model_id(/obj/item/robot_model/engineering, "Drake")
	var/list/descriptor = cyborg_model_catalog()[model_id]
	QDEL_NULL(robot.model)
	robot.model = new /obj/item/robot_model/engineering(robot)
	robot.model.cyborg_customization_skin = "Drake"
	robot.model.cyborg_base_icon = descriptor["icon_state"]
	robot.icon = descriptor["icon"]
	robot.icon_state = descriptor["icon_state"]
	robot.cyborg_appearance_model = model_id
	robot.cyborg_appearance_allowed = TRUE
	robot.cyborg_appearance_layout = cyborg_layout_default()["active"]
	robot.cyborg_appearance_choices = list("penis" = "Dogborg Knotted", "testicles" = "Dogborg Pair")
	robot.cyborg_appearance_active = list("penis" = TRUE)
	robot.cyborg_customization_update_render()
	var/obj/effect/client_image_holder/cyborg_customization/holder = robot.cyborg_appearance_holder
	var/image/original = holder.shown_image
	var/datum/stripped_images_client/player = allocate(/datum/stripped_images_client, HIDE_DRAWN_TESTICLES, original)
	holder.swap_in_copy(player)
	var/image/copy = player.images[1]
	TEST_ASSERT(length(player.images) == 1 && copy != original, "The player wasn't given a copy in place of the parts.")
	var/other_choices = HIDE_DRAWN_BULGES | HIDE_DRAWN_BUTT | HIDE_DRAWN_CLIMAX | BELLY_CHOICE(3)
	var/datum/stripped_images_client/other = allocate(/datum/stripped_images_client, HIDE_DRAWN_TESTICLES | other_choices, original)
	holder.swap_in_copy(other)
	TEST_ASSERT(length(other.images) == 1 && other.images[1] == copy, "Players who hide the same cyborg parts didn't share a copy.")
	robot.cyborg_appearance_active["testicles"] = TRUE
	robot.cyborg_appearance_revision++
	robot.cyborg_customization_update_render()
	for(var/direction in GLOB.cardinals)
		robot.setDir(direction)
		var/list/shown = list()
		for(var/mutable_appearance/part as anything in original.overlays)
			if(part.name != DRAWN_TESTICLES_NAME)
				shown += part
		TEST_ASSERT_EQUAL(length(shown), length(original.overlays) - 1, "The cyborg doesn't draw both parts facing [dir2text(direction)].")
		TEST_ASSERT(copy.overlays ~= shown, "The copy doesn't draw the other parts as they are facing [dir2text(direction)].")
		TEST_ASSERT_EQUAL(length(copy.filters), length(original.filters), "The copy moves differently facing [dir2text(direction)].")
	holder.stripped_images.swap_out(player)
	TEST_ASSERT(player.images ~= list(original), "The player wasn't given the parts back.")
	other.character_viewer.choices = other_choices
	SScharacter_visibility.refresh_stripped_images(other)
	TEST_ASSERT(length(other.images) == 1 && other.images[1] == original, "A player who stopped hiding cyborg parts kept a copy.")

/// A belly draws what's worn over it again. Players who hide some of that see one without it, drawn as their look of its
/// wearer is.
/datum/unit_test/dirt_test/belly_visibility/Run()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/organ/genital/breasts/breasts = make_breasts(body, 7)
	TEST_ASSERT_NOTNULL(breasts, "Could not give the body breasts.")
	var/obj/item/belly_function/belly = allocate(/obj/item/belly_function, body)
	belly.apply_to_user(body)
	belly.update_belly_sprite(body, 3)
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, BELLY_CHOICE(3), list())
	var/datum/character_viewer/without_breasts = allocate(/datum/character_viewer, HIDE_DRAWN_BREASTS | BELLY_CHOICE(3), list())
	viewer.set_eye(body)
	without_breasts.set_eye(body)
	var/image/whole = viewer.belly_on(body)[2]
	TEST_ASSERT(draws_hidden_part(whole.overlays, HIDE_DRAWN_BREASTS), "The belly doesn't draw the breasts over it.")
	var/image/shown = without_breasts.belly_on(body)[2]
	TEST_ASSERT(shown != whole && !draws_hidden_part(shown.overlays, HIDE_DRAWN_BREASTS), "The belly still shows the breasts.")
	body.transform = body.transform.Scale(1.5)
	body.alpha = 128
	SScharacter_visibility.fire()
	TEST_ASSERT(shown.appearance_flags & KEEP_APART, "The belly doesn't turn with the look.")
	TEST_ASSERT(shown.alpha == 255 && !(whole.appearance_flags & KEEP_APART), "The belly has its wearer's opacity twice, or is apart from a wearer who's shown.")
	var/drawn_before = length(shown.overlays)
	body.add_overlay(image('icons/testing/greyscale_error.dmi', layer = -HANDS_LAYER + 0.1))
	SScharacter_visibility.fire()
	TEST_ASSERT_EQUAL(length(shown.overlays), drawn_before + 1, "The belly didn't follow what's worn.")
	TEST_ASSERT(breasts.apply_visibility_label("Never show"), "Could not hide the breasts.")
	SScharacter_visibility.fire()
	TEST_ASSERT(without_breasts.belly_on(body) ~= viewer.belly_on(body), "Players who see the same don't share the belly.")

/// A player sees a bar just where they hide a part that's in the open, with the look its owner picked. Someone with both kinds
/// of groin parts has the bar of what that player hides. Pecs, and parts under clothes, have none.
/datum/unit_test/dirt_test/censor_bars/Run()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT(configure_test_penis(body) && make_testicles(body) && make_breasts(body, 7) && make_butt(body), "Could not give the body its parts.")
	var/list/drawn = body.overlays.Copy()
	var/datum/character_viewer/hides_nothing = allocate(/datum/character_viewer, NONE, list())
	var/datum/character_viewer/hides_breasts = allocate(/datum/character_viewer, HIDE_DRAWN_BREASTS, list())
	var/datum/character_viewer/hides_penises = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS | HIDE_DRAWN_BULGES, list())
	var/datum/character_viewer/hides_vaginas = allocate(/datum/character_viewer, HIDE_DRAWN_VAGINA, list())
	var/datum/character_viewer/hides_all = allocate(/datum/character_viewer, HIDE_DRAWN_ALL, list())
	for(var/datum/character_viewer/viewer as anything in list(hides_nothing, hides_breasts, hides_penises, hides_vaginas, hides_all))
		viewer.set_eye(body)
	var/image/filtered = hides_all.look_of(body)
	TEST_ASSERT(filtered && !draws_hidden_part(filtered.overlays, HIDE_DRAWN_ALL), "A player who hides everything can still see a hidden part.")
	TEST_ASSERT_EQUAL(jointext(bars_in(filtered), " "), "bar_chest bar_tall bar_behind", "A player who hides everything should see every bar.")
	TEST_ASSERT_EQUAL(jointext(bars_in(hides_breasts.look_of(body)), " "), "bar_chest", "A player who hides breasts should only see that bar.")
	TEST_ASSERT_EQUAL(jointext(bars_in(hides_penises.look_of(body)), " "), "bar_tall", "A player who hides penises should only see that bar.")
	TEST_ASSERT(!length(hides_vaginas.images) && !length(hides_nothing.images), "A player who hides nothing of this body was given an image of it.")
	TEST_ASSERT(body.overlays ~= drawn, "The bars changed the body itself.")

	var/mob/living/carbon/human/consistent/other = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT(make_genital(other, /obj/item/organ/genital/vagina, ORGAN_SLOT_VAGINA, /datum/sprite_accessory/genital/vagina/human::name, list("vagina_uses_skincolor" = FALSE, "vagina_uses_skintones" = FALSE)), "Could not give the other body a vagina.")
	TEST_ASSERT_EQUAL(jointext(bars_in(hides_all.look_of(other)), " "), "bar_flat", "A vagina should have the flat bar.")
	TEST_ASSERT(configure_test_penis(other), "Could not give the other body a penis too.")
	TEST_ASSERT_EQUAL(jointext(bars_in(hides_all.look_of(other)), " "), "bar_tall", "A player who hides both should see one tall bar.")
	TEST_ASSERT_EQUAL(jointext(bars_in(hides_vaginas.look_of(other)), " "), "bar_flat", "A player who only hides vaginas should see the flat bar.")

	var/mob/living/carbon/human/consistent/brawny = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT(make_genital(brawny, /obj/item/organ/genital/breasts, ORGAN_SLOT_BREASTS, /datum/sprite_accessory/genital/breasts/pecs::name, list("breasts_size" = 0, "breasts_uses_skincolor" = FALSE, "breasts_uses_skintones" = FALSE, "breasts_lactation" = FALSE)), "Could not give a body pecs.")
	TEST_ASSERT(!length(bars_in(hides_all.look_of(brawny))), "Pecs have a bar.")

	var/obj/item/uniform = allocate(/obj/item/clothing/under/color/grey)
	TEST_ASSERT(body.equip_to_slot_if_possible(uniform, ITEM_SLOT_ICLOTHING), "Could not dress the body.")
	TEST_ASSERT(!length(bars_in(hides_all.look_of(body))), "Someone who's dressed has a bar.")
	var/datum/preference/choiced/censor_look/setting = GLOB.preference_entries[/datum/preference/choiced/censor_look]
	setting.apply_to_human(body, "mosaic")
	body.dropItemToGround(uniform)
	var/image/shown = hides_all.look_of(body)
	TEST_ASSERT_EQUAL(jointext(bars_in(shown), " "), "mosaic_chest mosaic_tall mosaic_behind", "Someone who undressed should have the bars they picked.")
	var/image/mosaic = shown.overlays[1]
	TEST_ASSERT(islist(mosaic.color), "A mosaic's blocks aren't tinted.")
	var/skin = body.bare_chest_color()
	TEST_ASSERT(skin != COLOR_GRAY && skin == other.bare_chest_color(), "The mosaic's colour, [skin], isn't that of the chest under the breasts.")
	for(var/look in setting.get_choices())
		for(var/shape in list("chest", "tall", "flat", "behind"))
			TEST_ASSERT(icon_exists('modular/modules/character_visibility/icons/censor_bars.dmi', "[look]_[shape]"), "There's no [look]_[shape] bar.")

/// The character on the bars' setting has nothing on, whatever the preview and the character wear.
/datum/unit_test/censor_bars_preview/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	mock_client.prefs = preferences
	var/datum/preference/choiced/underwear = GLOB.preference_entries[/datum/preference/choiced/underwear]
	preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/species], SPECIES_HUMAN)
	preferences.write_preference(underwear, (underwear.get_choices() - "Nude")[1])
	preferences.preview_pref = PREVIEW_PREF_JOB
	var/datum/preference_middleware/censor_bars/bars = locate() in preferences.middleware
	var/mob/living/carbon/human/dummy/body = bars.undressed_body()
	TEST_ASSERT(body.underwear != "Nude" && !length(body.overlays_standing[BODY_LAYER]), "The character's underwear is drawn.")
	TEST_ASSERT(!length(body.get_equipped_items()), "The character has something on.")
	TEST_ASSERT_NOTEQUAL(body.bare_chest_color(), COLOR_GRAY, "The character's chest has no colour.")

	// A strip for the previous character can finish after the current one, in the same window.
	var/datum/preference_middleware/character_preview/runtime_lifetimes/preview = allocate(/datum/preference_middleware/character_preview/runtime_lifetimes, preferences)
	preview.test_window = allocate(/datum/tgui, null, preferences, "PreferencesMenu")
	preview.preview = list("id" = 2)
	bars.finish_character(preview, 1, preview.window_generation, list(), COLOR_GRAY)
	TEST_ASSERT_EQUAL(preview.updates_sent, 0, "A late strip replaced the current character.")
	bars.finish_character(preview, 2, preview.window_generation, null, COLOR_GRAY)
	TEST_ASSERT_EQUAL(preview.updates_sent, 0, "A failed strip was sent.")
	bars.finish_character(preview, 2, preview.window_generation - 1, list(), COLOR_GRAY)
	TEST_ASSERT_EQUAL(preview.updates_sent, 0, "A previous window's strip reached the new one.")

	// A page that reloads has lost its strip, and asks again for the same drawing.
	preferences.preview_drawing = preview
	bars.send_character()
	bars.send_character()
	TEST_ASSERT_EQUAL(preview.updates_sent, 2, "A page that reloaded didn't get the character again.")
