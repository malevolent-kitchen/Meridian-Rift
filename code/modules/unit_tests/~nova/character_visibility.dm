/// Returns the image this player is shown in place of a body once this tick is done, or null while they see the body.
/datum/character_viewer/proc/look_of(atom/body)
	RETURN_TYPE(/image)
	SScharacter_visibility.flush()
	for(var/image/shown as anything in images)
		if(shown.override && shown.loc == body)
			return shown

/// Returns whether any of these overlays draws a part these choices hide (HIDE_DRAWN_* bits).
/datum/unit_test/proc/draws_hidden_part(list/overlays, hidden, list/residue)
	for(var/overlay in overlays)
		if(SScharacter_visibility.parts_in(overlay, residue) & hidden)
			return TRUE
	return FALSE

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
	var/mutable_appearance/hidden = mutable_appearance('icons/testing/greyscale_error.dmi')
	hidden.name = DRAWN_PENIS_NAME
	for(var/list/order as anything in list(list(1, 2, 1), list(2, 1, 2), list(3, 1, 3), list(1, 1, 2)))
		var/list/added = list()
		var/list/left = list()
		for(var/index in order)
			added += marks[index]
			added += hidden.appearance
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
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_PENIS, list())
	viewer.set_eye(body)
	var/image/shown = viewer.look_of(body)
	TEST_ASSERT_NOTNULL(shown, "A player who hides penises sees one.")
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

	body.SetInvisibility(INVISIBILITY_OBSERVER, type)
	TEST_ASSERT_NULL(viewer.look_of(body), "A player sees a look of a body they can't see.")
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

/// Every choice is saved on its own. Everything is hidden while the player or the server has ERP turned off.
/datum/unit_test/character_visibility_preferences/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences/preferences_import_test, mock_client)
	TEST_ASSERT_EQUAL(preferences.hidden_character_parts(), NONE, "A new player hides something.")
	var/list/bits = list()
	for(var/datum/preference/toggle/character_overlay/shown as anything in subtypesof(/datum/preference/toggle/character_overlay))
		var/datum/preference/entry = GLOB.preference_entries[shown]
		TEST_ASSERT(preferences.write_preference(entry, FALSE), "Could not write [shown].")
		preferences.value_cache -= shown
		TEST_ASSERT_EQUAL(preferences.hidden_character_parts(), shown::hides, "[shown] didn't hide its own part alone.")
		TEST_ASSERT(preferences.write_preference(entry, TRUE), "Could not write [shown] back.")
		bits |= shown::hides
	TEST_ASSERT_EQUAL(length(bits), 8, "The choices share a part or miss one.")
	var/configured = CONFIG_GET(flag/disable_erp_preferences)
	CONFIG_SET(flag/disable_erp_preferences, TRUE)
	var/hidden_by_server = preferences.hidden_character_parts()
	CONFIG_SET(flag/disable_erp_preferences, configured)
	TEST_ASSERT_EQUAL(hidden_by_server, HIDE_DRAWN_ALL, "The server turning ERP off left something shown.")
	preferences.write_preference(GLOB.preference_entries[/datum/preference/toggle/master_erp_preferences], FALSE)
	TEST_ASSERT_EQUAL(preferences.hidden_character_parts(), HIDE_DRAWN_ALL, "Turning ERP off left something shown.")

/**
 * Hiding climax residue leaves other dirt. Residue on its own is left out. What's baked together with mud is baked again
 * without it, and the look draws that once it's done.
 */
/datum/unit_test/dirt_test/character_visibility/Run()
	SSdirt.finish_all()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT_NOTNULL(configure_test_penis(body), "Could not give the body a penis.")
	TEST_ASSERT(dirt_mess_land(body, DIRT_ZONE_CHEST), "Could not land climax residue.")
	SSdirt.finish_all()
	var/datum/component/dirtiness/carrier = body.GetComponent(/datum/component/dirtiness)
	var/datum/dirt_masks/alone = carrier.skin.masks
	TEST_ASSERT(alone.has_climax && length(body.climax_icons()) && !alone.without_climax, "Residue on its own was baked a second time.")
	TEST_ASSERT(dirt_land_variant(body, DIRT_CAUSE_WALK, DIRT_MATERIAL_MUD, 3, 0), "Could not land mud.")
	SSdirt.finish_all()
	var/datum/dirt_masks/mixed = carrier.skin.masks
	// an earlier test may have baked the same mud
	var/datum/dirt_mask_request/mud = carrier.skin.request.without_climax()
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
	var/datum/dirt_masks/clean = mixed.without_climax?.masks
	TEST_ASSERT(clean && length(clean.baked_by_limb) && !clean.has_climax, "The mud was lost.")
	TEST_ASSERT_EQUAL(length(mixed.without_climax.request.splats), 1, "The wrong number of deposits was kept.")
	var/datum/dirt_splat/kept = mixed.without_climax.request.splats[1]
	TEST_ASSERT_EQUAL(kept.material, DIRT_MATERIAL_MUD, "The wrong deposit was kept.")
	qdel(viewer)
	TEST_ASSERT(other.look_of(body) && !length(viewer.images), "The look without residue was kept with nobody left to see it.")
	check_boxers()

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
	TEST_ASSERT(clipped && clipped != stamp && stamp_count(body.overlays, clipped) >= 2, "The residue wasn't drawn over the bulge.")
	var/datum/character_viewer/without_climax = allocate(/datum/character_viewer, HIDE_DRAWN_CLIMAX, list())
	without_climax.set_eye(body)
	var/image/shown = without_climax.look_of(body)
	TEST_ASSERT(shown && !stamp_count(shown.overlays, stamp) && !stamp_count(shown.overlays, clipped), "Some of the residue was left.")
	var/datum/character_viewer/without_bulges = allocate(/datum/character_viewer, HIDE_DRAWN_BULGES, list())
	without_bulges.set_eye(body)
	shown = without_bulges.look_of(body)
	TEST_ASSERT(shown && stamp_count(shown.overlays, stamp) && !stamp_count(shown.overlays, clipped), "Hiding the bulge hid the residue on the boxers, or left it hanging.")

/datum/unit_test/dirt_test/character_visibility/proc/stamp_count(list/roots, stamp)
	. = 0
	for(var/image/root as anything in roots)
		if(root.icon == stamp)
			.++
		. += stamp_count(root.overlays, stamp)
		. += stamp_count(root.underlays, stamp)

/// Hiding a part draws a character as setting it to "Never show" on them does: aroused, and beside something that glows.
/datum/unit_test/dirt_test/individual_visibility/Run()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	var/list/organs = list()
	organs[ORGAN_SLOT_PENIS] = configure_test_penis(body)
	organs[ORGAN_SLOT_BREASTS] = make_breasts(body, 7)
	organs[ORGAN_SLOT_BUTT] = make_butt(body)
	organs[ORGAN_SLOT_VAGINA] = make_genital(body, /obj/item/organ/genital/vagina, ORGAN_SLOT_VAGINA, /datum/sprite_accessory/genital/vagina/human::name, list("vagina_uses_skincolor" = FALSE, "vagina_uses_skintones" = FALSE))
	organs[ORGAN_SLOT_TESTICLES] = make_genital(body, /obj/item/organ/genital/testicles, ORGAN_SLOT_TESTICLES, /datum/sprite_accessory/genital/testicles/pair::name, list("balls_size" = 3, "testicles_uses_skincolor" = FALSE, "testicles_uses_skintones" = FALSE))
	compare_all(body, organs, "bare")
	for(var/slot, part in organs)
		var/obj/item/organ/genital/organ = part
		organ.apply_arousal_label("Very aroused")
	compare_all(body, organs, "aroused")
	var/obj/item/clothing/gloves/ring/diamond/glowing = allocate(/obj/item/clothing/gloves/ring/diamond)
	body.equip_to_slot_if_possible(glowing, ITEM_SLOT_GLOVES)
	body.add_overlay(emissive_appearance('icons/testing/greyscale_error.dmi', "", body))
	compare_all(body, organs, "glowing")

/datum/unit_test/dirt_test/individual_visibility/proc/compare_all(mob/living/carbon/human/body, list/organs, state)
	for(var/slot, part in organs)
		var/obj/item/organ/genital/organ = part
		TEST_ASSERT_NOTNULL(organ, "Could not give the body \a [slot].")
		var/datum/character_viewer/viewer = allocate(/datum/character_viewer, SScharacter_visibility.part_names[drawn_part_name(slot)], list())
		viewer.set_eye(body)
		var/image/shown = viewer.look_of(body)
		TEST_ASSERT(shown && !(shown.overlays ~= body.overlays), "[state]: hiding the [slot] changed nothing.")
		var/list/visible = shown.overlays.Copy()
		qdel(viewer)
		TEST_ASSERT(organ.apply_visibility_label("Never show"), "[state]: could not hide the [slot].")
		TEST_ASSERT(same_draw_order(visible, body.overlays), "[state]: hiding the [slot] didn't match its own \"Never show\".")
		TEST_ASSERT(organ.apply_visibility_label("Hidden by clothes"), "[state]: could not show the [slot] again.")

/// Drawing a limb again can put it after clothes on another layer, so only overlays on one layer have to keep their order.
/datum/unit_test/dirt_test/individual_visibility/proc/same_draw_order(list/filtered, list/control)
	if(length(filtered) != length(control))
		return FALSE
	var/list/left = control.Copy()
	for(var/image/root as anything in unwrapped(filtered))
		var/index = left.Find(root)
		if(!index)
			return FALSE
		for(var/before in 1 to index - 1)
			var/image/earlier = left[before]
			if(earlier.layer == root.layer && earlier.plane == root.plane)
				return FALSE
		left.Cut(index, index + 1)
	return TRUE

/// Returns the overlays with what's alone in a holder in its place. Sprites on one layer share a holder, which adds nothing
/// to them (prepare_bodypart_overlays()).
/datum/unit_test/dirt_test/individual_visibility/proc/unwrapped(list/overlays)
	. = list()
	for(var/image/root as anything in overlays)
		var/is_holder = !root.icon && root.plane == FLOAT_PLANE && !length(root.underlays) && length(root.overlays) == 1
		. += is_holder ? root.overlays[1] : root

/// Whatever draws a copy of a person hides the same parts: a portal device, a wall portal's relay, and the examine panel on
/// its second map.
/datum/unit_test/dirt_test/portal_visibility/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT_NOTNULL(make_genital(wearer, /obj/item/organ/genital/anus, ORGAN_SLOT_ANUS, /datum/sprite_accessory/genital/anus/donut::name, list()), "Could not give the wearer an anus.")
	TEST_ASSERT_NOTNULL(make_butt(wearer), "Could not give the wearer a butt.")
	var/obj/item/clothing/sextoy/portal_fleshlight/device = allocate(/obj/item/clothing/sextoy/portal_fleshlight)
	var/obj/item/clothing/sextoy/portal_panties/receiver = allocate(/obj/item/clothing/sextoy/portal_panties)
	receiver.forceMove(wearer)
	TEST_ASSERT(wearer.set_lewd_slot_item(ORGAN_SLOT_ANUS, receiver), "Could not wear the receiver.")
	receiver.update_target(wearer, ORGAN_SLOT_ANUS)
	receiver.linked_fleshlight = device
	device.linked_panties = receiver
	device.update_appearance()
	var/datum/character_viewer/viewer = allocate(/datum/character_viewer, HIDE_DRAWN_ANUS | HIDE_DRAWN_BUTT, list())
	viewer.set_eye(wearer)
	var/image/shown = viewer.look_of(device)
	TEST_ASSERT(shown && length(shown.overlays) < length(device.overlays), "The portal device still shows the anus.")
	device.clear_link()
	SScharacter_visibility.fire()
	TEST_ASSERT_NULL(viewer.look_of(device), "A device with nothing to hide kept its look.")

	var/list/portals = make_portal_pair()
	var/obj/structure/lewd_portal/receiving_portal = portals[2]
	var/obj/effect/lewd_portal_relay/relay = allocate(/obj/effect/lewd_portal_relay, receiving_portal.loc, wearer, receiving_portal)
	TEST_ASSERT(draws_hidden_part(relay.overlays, HIDE_DRAWN_BUTT), "The relay doesn't draw the butt.")
	shown = viewer.look_of(relay)
	TEST_ASSERT(shown && !draws_hidden_part(shown.overlays, HIDE_DRAWN_BUTT), "The relay still shows the butt.")

	var/atom/movable/screen/map_view/panel = allocate(/atom/movable/screen/map_view)
	panel.moveToNullspace()
	panel.add_overlay(new /mutable_appearance(wearer))
	panel.AddComponent(/datum/component/character_visibility, wearer)
	TEST_ASSERT_NULL(viewer.look_of(panel), "A player without the panel open was given its look.")
	viewer.sees_all = TRUE
	viewer.find_place()
	shown = viewer.look_of(panel)
	TEST_ASSERT(shown && length(shown.overlays) && !draws_hidden_part(shown.overlays, HIDE_DRAWN_BUTT), "The panel still shows the butt.")

/// Stands in for a client.
/datum/stripped_images_client
	/// The images it's shown.
	var/list/images = list()
	/// What it hides.
	var/datum/character_viewer/character_viewer

/datum/stripped_images_client/New(hidden, image/original)
	images += original
	character_viewer = new(hidden, images)

/datum/stripped_images_client/Destroy(force)
	QDEL_NULL(character_viewer)
	return ..()

/// A cyborg's parts lose the hidden ones and keep the rest where they were, also when they're drawn again.
/datum/unit_test/cyborg_character_visibility/Run()
	var/mob/living/silicon/robot/robot = EASY_ALLOCATE()
	var/obj/effect/client_image_holder/cyborg_customization/holder = allocate(/obj/effect/client_image_holder/cyborg_customization, robot, list())
	var/icon/art = icon('icons/testing/greyscale_error.dmi')
	holder.render_layers = list()
	for(var/slot in list(ORGAN_SLOT_TESTICLES, ORGAN_SLOT_PENIS))
		holder.render_layers += list(list("slot" = slot, "resource" = art, "priority" = length(holder.render_layers), "rotation" = 0, "scale" = 1, "x" = 0, "y" = 0))
	holder.regenerate_image()
	var/image/original = holder.shown_image
	TEST_ASSERT_EQUAL(length(original.overlays), 2, "The cyborg doesn't draw both parts.")
	var/datum/stripped_images_client/player = allocate(/datum/stripped_images_client, HIDE_DRAWN_TESTICLES, original)
	holder.swap_in_copy(player)
	var/image/copy = player.images[1]
	TEST_ASSERT(length(player.images) == 1 && copy != original, "The player wasn't given a copy in place of the parts.")
	TEST_ASSERT(copy.overlays ~= list(original.overlays[2]), "The copy hid the wrong part or moved the other.")
	holder.render_layers.Cut(1, 2)
	holder.regenerate_image()
	TEST_ASSERT(copy.overlays ~= original.overlays, "The copy didn't follow the parts.")
	holder.stripped_images.swap_out(player)
	TEST_ASSERT(player.images ~= list(original), "The player wasn't given the parts back.")

/// A belly draws what's worn over it again, so players who hide some of that get a copy without it.
/datum/unit_test/dirt_test/belly_visibility/Run()
	var/mob/living/carbon/human/consistent/body = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT_NOTNULL(make_breasts(body, 7), "Could not give the body breasts.")
	var/image/sprite = image('icons/testing/greyscale_error.dmi', body, layer = -BODYPARTS_LAYER)
	var/datum/atom_hud/alternate_appearance/erp/belly = body.add_alt_appearance(/datum/atom_hud/alternate_appearance/erp, "erp_test-1", sprite, AA_MATCH_TARGET_OVERLAYS, body, "erp_test-", 1, SPECIES_HUMAN)
	TEST_ASSERT(draws_hidden_part(belly.image.overlays, HIDE_DRAWN_BREASTS), "The belly doesn't draw the breasts over it.")
	var/datum/stripped_images_client/player = allocate(/datum/stripped_images_client, HIDE_DRAWN_BREASTS, belly.image)
	player.character_viewer.set_eye(body)
	belly.swap_in_copy(player)
	var/image/copy
	for(var/image/shown as anything in player.images)
		if(!shown.override)
			copy = shown
	TEST_ASSERT(copy && copy != belly.image && !draws_hidden_part(copy.overlays, HIDE_DRAWN_BREASTS), "The belly still shows the breasts.")
	SScharacter_visibility.flush()
	var/drawn_before = length(copy.overlays)
	body.add_overlay(image('icons/testing/greyscale_error.dmi', layer = -HANDS_LAYER + 0.1))
	SScharacter_visibility.fire()
	TEST_ASSERT_EQUAL(length(copy.overlays), drawn_before + 1, "The copy didn't follow what's worn.")
