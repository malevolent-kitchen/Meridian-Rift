/**
 * A style changes the sprites and colors of a garment. The item keeps its type, protection, and storage.
 *
 * Use an abstract subtype for each family. Set greyscale_item_path to the default garment for that family.
 * Each preset can select a different garment or supply fixed sprites.
 */
/datum/atom_skin/garment
	abstract_type = /datum/atom_skin/garment
	change_base_icon_state = TRUE
	/// Keep custom colors when only the design changes.
	var/preserve_palette = FALSE

/// Loadout names and descriptions are independent. A pen rename owns both fields.
/datum/atom_skin/proc/set_skin_text(atom/target, skin_name = new_name, skin_desc = new_desc, clearing = FALSE)
	if(HAS_TRAIT_NOT_FROM(target, TRAIT_WAS_RENAMED, "Loadout"))
		return
	if((skin_name || (reset_missing && !clearing)) && !HAS_TRAIT(target, TRAIT_WAS_RENAMED))
		var/obj/item/clothing/clothes = astype(target, /obj/item/clothing)
		target.name = clearing ? initial(target.name) : (skin_name || initial(target.name))
		if(clothes?.damage_prefix)
			target.name = "[clothes.damage_prefix][target.name]"
		if(HAS_TRAIT(target, TRAIT_HAS_LABEL))
			for(var/datum/component/sticker/sticker as anything in target.GetComponents(/datum/component/sticker))
				astype(sticker.our_sticker, /obj/item/label)?.apply_label()
	if((skin_desc || (reset_missing && !clearing)) && !HAS_TRAIT(target, TRAIT_CUSTOM_DESCRIPTION))
		target.desc = clearing ? initial(target.desc) : (skin_desc || initial(target.desc))

// The inventory sprite shows the default colors of the preset.
/datum/atom_skin/garment/get_preview_icon_state()
	if(!greyscale_item_path)
		return ..()
	return greyscale_item_path::icon_state

/datum/atom_skin/garment/get_preview_icon(atom/for_atom)
	if(!greyscale_item_path)
		return ..()
	return image(icon = greyscale_item_path::icon, icon_state = greyscale_item_path::icon_state)

/datum/atom_skin/garment/apply(obj/item/apply_to, mob/user)
	if(!greyscale_item_path)
		// The base procedure can change sprites only after we remove the GAGS configs.
		apply_to.flags_1 &= ~IS_PLAYER_COLORABLE_1
		apply_to.greyscale_config = null
		apply_to.greyscale_config_worn = null
		apply_to.greyscale_config_worn_digi = null
		apply_to.greyscale_config_worn_vox = null
		apply_to.greyscale_config_worn_better_vox = null
		apply_to.greyscale_config_worn_teshari = null
		apply_to.greyscale_config_inhand_left = null
		apply_to.greyscale_config_inhand_right = null
		apply_to.greyscale_colors = null
	. = ..()
	if(greyscale_item_path)
		apply_garment_style(apply_to, greyscale_item_path, preserve_palette ? apply_to.greyscale_colors : null)

/datum/atom_skin/garment/clear_skin(obj/item/clear_from, mob/user)
	. = ..()
	apply_garment_style(clear_from, clear_from.type, preserve_palette ? clear_from.greyscale_colors : null)

/**
 * Give a garment the appearance of another garment in the same family.
 * Keep the state of the buttons and the hood.
 *
 * Arguments:
 * * garment - The item that receives the style.
 * * style_type - The item type that supplies the sprites, GAGS configs, and default colors.
 * * kept_colors - The colors to keep on shared channels. Use null for the default colors.
 */
/datum/atom_skin/garment/proc/apply_garment_style(obj/item/garment, obj/item/style_type, kept_colors)
	garment.icon = style_type::icon
	garment.worn_icon = style_type::worn_icon
	garment.worn_icon_state = style_type::worn_icon_state
	garment.supports_variations_flags = style_type::supports_variations_flags
	garment.bodyshapes_with_variations = style_type::bodyshapes_with_variations
	garment.worn_icon_digi = style_type::worn_icon_digi
	garment.worn_icon_vox = style_type::worn_icon_vox
	garment.worn_icon_better_vox = style_type::worn_icon_better_vox
	garment.worn_icon_teshari = style_type::worn_icon_teshari
	garment.inhand_icon_state = style_type::inhand_icon_state
	garment.lefthand_file = style_type::lefthand_file
	garment.righthand_file = style_type::righthand_file
	garment.flags_1 = (garment.flags_1 & ~IS_PLAYER_COLORABLE_1) | (style_type::flags_1 & IS_PLAYER_COLORABLE_1)
	garment.greyscale_config = style_type::greyscale_config
	garment.greyscale_config_worn = style_type::greyscale_config_worn
	garment.greyscale_config_worn_digi = style_type::greyscale_config_worn_digi
	garment.greyscale_config_worn_vox = style_type::greyscale_config_worn_vox
	garment.greyscale_config_worn_better_vox = style_type::greyscale_config_worn_better_vox
	garment.greyscale_config_worn_teshari = style_type::greyscale_config_worn_teshari
	garment.greyscale_config_inhand_left = style_type::greyscale_config_inhand_left
	garment.greyscale_config_inhand_right = style_type::greyscale_config_inhand_right
	garment.greyscale_colors = garment_style_colors(style_type::greyscale_colors, kept_colors)
	// toggle_icon restores the buttons on COMSIG_OBJ_RESKIN. Hoods have a separate deployment state.
	garment.base_icon_state = INITIAL_ICON_STATE(style_type)
	garment.icon_state = garment.base_icon_state
	var/datum/component/toggle_attached_clothing/hood = garment.GetComponent(/datum/component/toggle_attached_clothing)
	if(hood)
		if(hood.currently_deployed)
			garment.icon_state += hood.parent_icon_state_suffix
		garment.worn_icon_state = garment.icon_state
		apply_hood_style(garment, hood, style_type)
	garment.update_greyscale()
	garment.update_adjust_action_name()
	garment.update_appearance()

/obj/item/proc/update_adjust_action_name()
	for(var/datum/action/item_action/adjust/action in actions)
		action.refresh_name(src)

/**
 * Get the hood type for a style. Garments with a different hood mechanism can override this procedure.
 *
 * Arguments:
 * * style_type - The garment type that supplies the hood.
 */
/datum/atom_skin/garment/proc/get_hood_type(obj/item/clothing/suit/hooded/style_type)
	if(ispath(style_type, /obj/item/clothing/suit/hooded))
		return style_type::hoodtype

/**
 * Apply the selected style to the current hood and to each replacement hood.
 *
 * Arguments:
 * * garment - The garment that supplies the colors.
 * * hood - The component that controls the hood.
 * * style_type - The garment type that supplies the hood design.
 */
/datum/atom_skin/garment/proc/apply_hood_style(obj/item/garment, datum/component/toggle_attached_clothing/hood, obj/item/style_type)
	var/obj/item/hood_type = get_hood_type(style_type)
	if(!hood_type)
		return
	hood.deployable_type = hood_type
	var/obj/item/worn_hood = hood.deployable
	if(!worn_hood)
		return
	set_skin_text(worn_hood, hood_type::name, hood_type::desc)
	apply_garment_style(worn_hood, hood_type, garment.greyscale_colors)
	hood.update_deployed_slot()

/**
 * Return the palette for a style. Each family uses the same channel order.
 * A new channel uses its default color. A fixed style has no palette.
 *
 * Arguments:
 * * own_palette - The default GAGS color string for the selected style.
 * * kept_colors - A color list, a GAGS color string, or null for the default palette.
 */
/proc/garment_style_colors(own_palette, kept_colors)
	if(!own_palette || !length(kept_colors))
		return own_palette
	var/list/result = SSgreyscale.ParseColorString(own_palette)
	var/list/kept = islist(kept_colors) ? kept_colors : SSgreyscale.ParseColorString(kept_colors)
	for(var/channel in 1 to min(length(result), length(kept)))
		result[channel] = kept[channel]
	return result.Join("")

/// Return the garment menu, excluding unrelated reskins on other vending products.
/obj/item/proc/get_garment_menu()
	RETURN_TYPE(/datum/component/reskinable_item)
	for(var/datum/component/reskinable_item/menu as anything in GetComponents(/datum/component/reskinable_item))
		if(menu.is_garment_menu())
			return menu

/datum/component/reskinable_item/proc/is_garment_menu()
	return ispath(base_reskin_type, /datum/atom_skin/garment)

// Uniforms already use Alt-right-click to remove the top accessory.
/datum/component/reskinable_item/secondary/adjustable_uniform/on_click_alt_reskin(obj/item/clothing/under/source, mob/user)
	if(length(source.attached_accessories))
		return NONE
	return ..()

/datum/component/reskinable_item/secondary/adjustable_uniform/add_context(obj/item/clothing/under/source, list/context, obj/item/held_item, mob/user)
	if(length(source.attached_accessories))
		return NONE
	return ..()

/datum/component/reskinable_item/secondary/adjustable_uniform/add_tags(obj/item/clothing/under/source, mob/user, list/tags)
	if(length(source.attached_accessories))
		tags["reskinnable"] = "Remove the accessories before using Alt-right-click to change styles."
		return
	return ..()
