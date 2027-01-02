/**
 * The loadout's clothes as they look on a body, facing south. Every sprite is 32x32, class loadout_worn32x32 and the
 * item's path with dashes for slashes.
 *
 * Nothing is drawn during init: SSasset_loading makes the sheet in the background, or the first player who asks for it.
 */
/datum/asset/spritesheet_batched/loadout_worn
	name = "loadout_worn"

/datum/asset/spritesheet_batched/loadout_worn/create_spritesheets()
	return

/datum/asset/spritesheet_batched/loadout_worn/realize_spritesheets(yield)
	if(!fully_generated && !length(entries))
		// Filled in one go at the end, as someone can ask for the sheet while this waits.
		var/list/worn = list()
		for(var/item_path, item_datum in GLOB.all_loadout_datums)
			var/datum/loadout_item/item = item_datum
			var/datum/universal_icon/sprite = item.get_worn_sprite()
			if(sprite)
				worn[replacetext("[item_path]", "/", "-")] = sprite.to_list()
			if(yield)
				CHECK_TICK
		entries = worn
	return ..()

/datum/loadout_category
	/// The slot this category's items are worn in. Without one they keep their item picture.
	var/worn_slot

/datum/loadout_category/head
	worn_slot = ITEM_SLOT_HEAD

/datum/loadout_category/glasses
	worn_slot = ITEM_SLOT_EYES

/datum/loadout_category/face
	worn_slot = ITEM_SLOT_MASK

/datum/loadout_category/ears
	worn_slot = ITEM_SLOT_EARS

/datum/loadout_category/neck
	worn_slot = ITEM_SLOT_NECK

/datum/loadout_category/suits
	worn_slot = ITEM_SLOT_OCLOTHING

/datum/loadout_category/undersuit
	worn_slot = ITEM_SLOT_ICLOTHING

/datum/loadout_category/accessories
	worn_slot = ITEM_SLOT_ICLOTHING

/datum/loadout_category/belt
	worn_slot = ITEM_SLOT_BELT

/datum/loadout_category/hands
	worn_slot = ITEM_SLOT_GLOVES

/datum/loadout_category/shoes
	worn_slot = ITEM_SLOT_FEET

/datum/loadout_item/proc/get_worn_state()
	return item_path::worn_icon_state || item_path::post_init_icon_state || item_path::icon_state

/datum/loadout_item/accessory/get_worn_state()
	var/obj/item/clothing/accessory/accessory_path = item_path
	return accessory_path::icon_state_is_worn ? (accessory_path::post_init_icon_state || accessory_path::icon_state) : accessory_path::worn_icon_state

/// The item's recolourable worn config, or null if its worn sprite is a plain one.
/datum/loadout_item/proc/get_worn_config()
	if(item_path::greyscale_config_worn && item_path::greyscale_colors)
		return SSgreyscale.configurations["[item_path::greyscale_config_worn]"]

/datum/loadout_item/proc/get_worn_file()
	return item_path::worn_icon || get_default_icon_by_slot(category.worn_slot)

/datum/loadout_item/proc/has_worn_sprite()
	if(!category.worn_slot)
		return FALSE
	var/datum/greyscale_config/config = get_worn_config()
	if(config)
		return (get_worn_state() in config.icon_states) && length(SSgreyscale.ParseColorString(item_path::greyscale_colors)) == config.expected_colors
	return icon_exists(get_worn_file(), get_worn_state())

/// The item on a body, facing south, without the body. Null if it can't be worn or its sprite doesn't exist.
/datum/loadout_item/proc/get_worn_sprite()
	if(!has_worn_sprite())
		return null
	var/datum/universal_icon/sprite
	if(get_worn_config())
		sprite = SSgreyscale.GetColoredIconByTypeUniversalIcon(item_path::greyscale_config_worn, item_path::greyscale_colors, get_worn_state())
	else
		sprite = uni_icon(get_worn_file(), get_worn_state(), SOUTH, color = item_path::color)
	// Larger sprites are centred on the body, so the tile the body stands on is their middle.
	var/left = (item_path::worn_x_dimension - ICON_SIZE_X) / 2
	var/bottom = (item_path::worn_y_dimension - ICON_SIZE_Y) / 2
	sprite?.crop(left + 1, bottom + 1, left + ICON_SIZE_X, bottom + ICON_SIZE_Y)
	var/raised = item_path::worn_y_offset
	if(raised)
		sprite?.shift(raised > 0 ? NORTH : SOUTH, abs(raised))
	return sprite
