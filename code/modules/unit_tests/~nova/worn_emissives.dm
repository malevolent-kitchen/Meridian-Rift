/// Worn appearances keep BYOND overlay shorthands until they are applied to an atom or image.
/datum/unit_test/worn_emissives
	abstract_type = /datum/unit_test/worn_emissives

/// Count rendered states, including children that inherit their icon from a parent.
/datum/unit_test/worn_emissives/proc/count_state(list/branches, target_icon, target_state, inherited_icon)
	. = 0
	for(var/image/branch as anything in branches)
		var/branch_icon = branch.icon || inherited_icon
		if(branch_icon == target_icon && branch.icon_state == target_state)
			.++
		. += count_state(branch.underlays, target_icon, target_state, branch_icon)
		. += count_state(branch.overlays, target_icon, target_state, branch_icon)

/// Shorthands on either side of an extracted mask must keep their order and original values.
/datum/unit_test/worn_emissives/shorthands

/datum/unit_test/worn_emissives/shorthands/Run()
	var/icon/dynamic_icon = icon('icons/blanks/32x32.dmi', "nothing")
	var/mutable_appearance/plain_leaf = mutable_appearance('icons/blanks/32x32.dmi', "nothing")
	var/mutable_appearance/blocker = mutable_appearance('icons/blanks/32x32.dmi', "nothing", plane = EMISSIVE_PLANE, offset_const = 0, appearance_flags = EMISSIVE_APPEARANCE_FLAGS)
	var/list/shorthands = list("nothing", 'icons/blanks/32x32.dmi', dynamic_icon, plain_leaf)
	var/list/visible_result = list(null)
	for(var/use_underlays in list(FALSE, TRUE))
		var/mutable_appearance/source = mutable_appearance('icons/blanks/32x32.dmi', "nothing")
		if(use_underlays)
			source.underlays = shorthands.Copy()
		else
			source.overlays = shorthands.Copy()
		TEST_ASSERT_NULL(split_worn_emissive_branches(source, visible_result), "Shorthand leaves without masks do not require a split")
		TEST_ASSERT_EQUAL(visible_result[1], source, "An unchanged visible tree retains its identity")

		var/list/children = use_underlays ? source.underlays : source.overlays
		children.Insert(2, blocker)
		var/mutable_appearance/masks = split_worn_emissive_branches(source, visible_result)
		TEST_ASSERT_NOTNULL(masks, "A shorthand sibling must not prevent the emissive mask from being extracted")
		var/mutable_appearance/visible = visible_result[1]
		var/list/visible_children = use_underlays ? visible.underlays : visible.overlays
		var/list/mask_children = use_underlays ? masks.underlays : masks.overlays
		TEST_ASSERT_EQUAL(length(visible_children), length(shorthands), "Only the mask leaves the visible tree")
		for(var/index in 1 to length(shorthands))
			TEST_ASSERT_EQUAL(visible_children[index], shorthands[index], "Visible leaf [index] keeps its order and raw value")
		TEST_ASSERT_EQUAL(length(mask_children), 1, "Exactly one emissive branch is extracted")
		var/mutable_appearance/moved_mask = mask_children[1]
		TEST_ASSERT_EQUAL(moved_mask.plane, FLOAT_PLANE, "The moved mask inherits its new emissive boundary")
		TEST_ASSERT_EQUAL(blocker.plane, EMISSIVE_PLANE, "The shared original mask is not modified")
		TEST_ASSERT_EQUAL(length(children), length(shorthands) + 1, "The source list is not modified")
		TEST_ASSERT_EQUAL(children[2], blocker, "The source mask remains in its original position")
		TEST_ASSERT_NULL(split_worn_emissive_branches(visible, visible_result), "Repeating preparation does not create another split")
		TEST_ASSERT_EQUAL(visible_result[1], visible, "Repeated preparation reuses the visible tree")

/// A body is as big as what it draws, in shared holders too, whenever something asks.
/datum/unit_test/worn_emissives/body_size

/datum/unit_test/worn_emissives/body_size/Run()
	var/mob/living/carbon/human/consistent/body = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT_EQUAL(body.get_cached_width(), ICON_SIZE_X, "A human on two legs must be one tile wide")
	var/obj/item/organ/taur_body/taur_body = give_feline_taur(body)
	body.update_body_parts()
	TEST_ASSERT_EQUAL(body.get_cached_width(), ICON_SIZE_X * 2, "A taur must be as wide as its body's sprite")
	TEST_ASSERT_EQUAL(body.cached_body_min_x_offset, -ICON_SIZE_X / 2, "A taur must start where its body's sprite does")
	taur_body.Remove(body, special = TRUE)
	qdel(taur_body)
	body.update_body_parts()
	TEST_ASSERT_EQUAL(body.get_cached_width(), ICON_SIZE_X, "A body without its taur half must be one tile wide again")
	TEST_ASSERT_EQUAL(body.cached_body_min_x_offset, 0, "The removed taur half still offsets the body")

	// The same sprite can sit in two holders at different offsets.
	var/mutable_appearance/inner = mutable_appearance('icons/blanks/32x32.dmi', "nothing")
	inner.pixel_x = -3
	inner.pixel_y = -5
	var/mutable_appearance/left = new
	left.pixel_w = -8
	left.overlays += inner
	var/mutable_appearance/lower = new
	lower.pixel_z = -12
	lower.overlays += inner
	body.icon_render_keys.Cut()
	body.update_body_parts()
	body.overlays_standing[BODYPARTS_LAYER] = list(left.appearance, lower.appearance)
	body.get_cached_height()
	TEST_ASSERT_EQUAL(body.cached_body_min_x_offset, -11, "The overlay lost its first holder's horizontal offset")
	TEST_ASSERT_EQUAL(body.cached_body_min_y_offset, -17, "The overlay lost its second holder's vertical offset")

/// Exercise the reported pickup path and the charge indicator's real worn overlay producer.
/datum/unit_test/worn_emissives/hierophant

/datum/unit_test/worn_emissives/hierophant/Run()
	var/mob/living/carbon/human/wearer = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/hierophant_club/club = allocate(/obj/item/hierophant_club)
	for(var/hand_index in 1 to 2)
		club.blink.current_charges = 1
		TEST_ASSERT(wearer.put_in_hand(club, hand_index), "The charged Hierophant club can be picked up in hand [hand_index]")
		var/inhand_file = hand_index == 1 ? club.lefthand_file : club.righthand_file
		var/image/rendered = image(null)
		rendered.overlays = wearer.overlays_standing[HANDS_LAYER]
		TEST_ASSERT_EQUAL(count_state(rendered.overlays, inhand_file, "hierophant_ready"), 1, "The held club keeps exactly one ready indicator from its in-hand sheet")

		club.blink.current_charges = 0
		SEND_SIGNAL(club.blink, COMSIG_DASH_ACTION_DASHED)
		rendered.overlays = wearer.overlays_standing[HANDS_LAYER]
		TEST_ASSERT_EQUAL(count_state(rendered.overlays, inhand_file, "hierophant_ready"), 0, "The ready indicator disappears while the dash is uncharged")

		club.blink.current_charges = 1
		SEND_SIGNAL(club.blink, COMSIG_DASH_ACTION_CHARGED)
		rendered.overlays = wearer.overlays_standing[HANDS_LAYER]
		TEST_ASSERT_EQUAL(count_state(rendered.overlays, inhand_file, "hierophant_ready"), 1, "Recharging restores exactly one ready indicator")
		TEST_ASSERT(wearer.dropItemToGround(club), "The club can be dropped before changing hands")
