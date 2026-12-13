/datum/unit_test/reskin_validation

/datum/unit_test/reskin_validation/Run()
	var/list/known_names = list()
	for(var/atom_skin_path, atom_skin in get_atom_skins())
		var/datum/atom_skin/skin = atom_skin

		if(isnull(skin::preview_name))
			TEST_FAIL("Reskin [skin] is missing a preview_name.")
		// preview names are bundled by abstract types
		else if(known_names["[skin.preview_name]-[skin.abstract_type]"])
			TEST_FAIL("Reskin [skin] has a duplicate preview_name [skin.preview_name].")
		else
			known_names["[skin.preview_name]-[skin.abstract_type]"] = TRUE

		if(skin.new_icon && skin.new_icon_state && !icon_exists(skin.new_icon, skin.new_icon_state))
			TEST_FAIL("Reskin [skin] has a new_icon_state [skin.new_icon_state] that does not exist in file [skin.new_icon].")

		var/atom/greyscale_item_path = skin.greyscale_item_path
		var/datum/greyscale_config/greyscale_config = skin.greyscale_config
		var/greyscale_colors = skin.greyscale_colors
		var/field_count = 0
		if(greyscale_item_path) // If any of these are set, they should all be set
			field_count++
		if(greyscale_config)
			field_count++
		if(greyscale_colors)
			field_count++
		if(!field_count)
			continue
		if(field_count != 3)
			TEST_FAIL("[skin]: incomplete greyscale definition: item_path: [greyscale_item_path], \
			config: [greyscale_config], \
			colors: [greyscale_colors]")

		if(isnull(greyscale_item_path::greyscale_config) || isnull(greyscale_item_path::greyscale_colors))
			TEST_FAIL("[skin]: greyscale_item_path is set to an item that does not have a greyscale config or greyscale_colors set! \
				Either set those up for the item, or set all the greyscale fields on the skin to null.")

// APHELION EDIT ADDITION START - Toggleable reskins
/datum/unit_test/toggle_reskin/Run()
	var/mob/living/carbon/human/owner = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/clothing/suit/toggle/jacket/croptop_bomber_jacket/jacket = allocate(/obj/item/clothing/suit/toggle/jacket/croptop_bomber_jacket)
	var/list/components = jacket.GetComponents(/datum/component/reskinable_item)
	TEST_ASSERT_EQUAL(length(components), 1, "Expected one reskin menu.")
	var/datum/component/reskinable_item/reskin = components[1]
	var/list/context = list()
	SEND_SIGNAL(jacket, COMSIG_ATOM_REQUESTING_CONTEXT_FROM_ITEM, context, null, owner)
	TEST_ASSERT_EQUAL(context[SCREENTIP_CONTEXT_ALT_RMB], "Reskin", "Alt-right-click should offer the skin menu.")
	TEST_ASSERT(SEND_SIGNAL(jacket, COMSIG_CLICK_ALT_SECONDARY, owner) & COMPONENT_CANCEL_CLICK_ALT_SECONDARY, "The reskin menu did not handle Alt-right-click.")
	TEST_ASSERT_EQUAL(jacket.icon_state, "croptop_bomber_base", "Opening the skin menu toggled the jacket.")

	var/list/skins = get_atom_skins()
	var/datum/atom_skin/stripe = skins[/datum/atom_skin/croptop_bomber_jacket/stripe]
	var/image/preview = stripe.get_preview_icon(jacket)
	TEST_ASSERT_EQUAL(preview.icon_state, "croptop_bomber_stripe", "The radial should preview the selected skin.")
	TEST_ASSERT_EQUAL(stripe.get_preview_icon_state(), "[stripe.greyscale_item_path]", "The loadout should reuse the existing map icon.")

	owner.base_click_alt(jacket)
	TEST_ASSERT_EQUAL(jacket.icon_state, "croptop_bomber_base_t", "Alt-click should open the jacket.")
	reskin.set_skin_by_name(stripe.preview_name, owner)
	TEST_ASSERT_EQUAL(jacket.icon_state, "croptop_bomber_stripe_t", "Reskinning closed the jacket.")
	TEST_ASSERT_NULL(jacket.worn_icon_state, "The worn sprite should follow the toggle.")
	owner.base_click_alt(jacket)
	TEST_ASSERT_EQUAL(jacket.icon_state, "croptop_bomber_stripe", "Closing lost the chosen skin.")
	reskin.set_skin_by_name(null, owner)
	TEST_ASSERT_EQUAL(jacket.icon_state, "croptop_bomber_base", "Clearing the skin should restore the original jacket.")

	TEST_ASSERT(owner.equip_to_slot_if_possible(jacket, ITEM_SLOT_OCLOTHING), "Could not equip the jacket.")
	var/datum/loadout_item/loadout = GLOB.all_loadout_datums[jacket.type]
	loadout.on_equip_item(jacket, list(INFO_RESKIN = stripe.preview_name), owner)
	owner.base_click_alt(jacket)
	TEST_ASSERT_EQUAL(jacket.icon_state, "croptop_bomber_stripe_t", "Toggling lost the loadout skin.")
// APHELION EDIT ADDITION END
