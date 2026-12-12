GLOBAL_LIST_EMPTY(taur_clothing_icons)

/obj/item/clothing
	blocks_emissive = EMISSIVE_BLOCK_UNIQUE
	/// For clothing that does not have body_parts_covered = CHEST /etc but that we would still like to be able to attach an accessory to
	var/attachment_slot_override = NONE

/obj/item/clothing/take_damage(damage_amount, damage_type = BRUTE, damage_flag = "", sound_effect = TRUE, attack_dir, armour_penetration = 0)
	if(atom_integrity <= 0 && damage_flag == FIRE) // Our clothes don't get destroyed by fire, shut up stack trace >:(
		return

	return ..()

/obj/item/clothing/dropped(mob/living/user)
	worn_effect_offset = null
	return ..()

/**
 * Lines up blood or rips, drawn for a human body, with this item's worn sprite.
 * A taur-fitted sprite is 64 px wide and moved 16 px left as a whole, which would take the effect with it, and a sprite
 * shaped to its wearer's species sits where that body is, not a human's. On a taur, a uniform's or suit's effect stops
 * at the waist if its sprite is cropped there or taur-fitted (cuts_effects_at_taur_waist()). That way it doesn't hang
 * human legs over the body.
 */
/obj/item/clothing/proc/fit_worn_effect(mutable_appearance/effect)
	effect.pixel_w -= worn_x_offset // as fit_rider_overlay(), inlined: this runs for every stain on every redraw
	if(worn_effect_offset)
		effect.pixel_w += worn_effect_offset["x"]
		effect.pixel_z += worn_effect_offset["y"]
	var/mob/living/carbon/human/wearer = loc
	if(ishuman(wearer) && (wearer.bodyshape & BODYSHAPE_TAUR) && cuts_effects_at_taur_waist(wearer))
		var/static/list/waist_crop = alpha_mask_filter(icon = taur_waist_crop())
		effect.add_filter("taur_waist", 1, waist_crop)
		dirt_note_taur_stain(wearer, effect)
	return effect

/**
 * Returns whether this item's blood and rips stop at its taur wearer's waist. They do on a uniform or suit whose sprite
 * is cut at the waist (generate_taur_clothing()) or taur-fitted, unless it's LARGE_WORN_ICON. A taur with Big Legs
 * wears human legs, and a skirt or robe that isn't cropped hangs whole. So neither is cut.
 *
 * Arguments:
 * - wearer: Who wears it.
 */
/obj/item/clothing/proc/cuts_effects_at_taur_waist(mob/living/carbon/human/wearer)
	return (wearer.bodyshape & BODYSHAPE_TAUR) && !(wearer.bodyshape & BODYSHAPE_TAUR_BIG_LEGS_ALL) && (gets_cropped_on_taurs || worn_x_offset) && !(clothing_flags & LARGE_WORN_ICON) && (src == wearer.w_uniform || src == wearer.wear_suit)

/// Returns the mask that cuts a taur's uniform or suit effects at the waist, the one generate_taur_clothing() crops with
/proc/taur_waist_crop()
	RETURN_TYPE(/icon)
	return icon('modular_nova/master_files/icons/mob/clothing/taur_masking_helpers.dmi', "taur")

/// Keeps an overlay drawn for a taur's rider, such as an accessory, on the rider when this item's sprite is taur-fitted
/obj/item/clothing/proc/fit_rider_overlay(mutable_appearance/overlay)
	overlay.pixel_w -= worn_x_offset
	return overlay

/// Keeps a list of overlays drawn for a taur's rider on the rider, as fit_rider_overlay() does for one
/obj/item/clothing/proc/fit_rider_overlays(list/rider_overlays)
	if(!worn_x_offset)
		return rider_overlays
	for(var/mutable_appearance/overlay as anything in rider_overlays)
		overlay.pixel_w -= worn_x_offset
	return rider_overlays

/// The code which handles generating a greyscale icon for `worn_item` on big leg (taur) legs, for human_update_icons.dm
/proc/generate_big_legs_icons(obj/item/worn_item, icon/base_icon, greyscale_colors, bodyshape)
	var/greyscale_config = /datum/greyscale_config/digitigrade/big_leg
	if(bodyshape & BODYSHAPE_TAUR_BIG_LEGS_STANCED)
		greyscale_config = /datum/greyscale_config/digitigrade/big_leg_stanced
	var/skirt = FALSE
	if(istype(worn_item, /obj/item/clothing/under))
		var/obj/item/clothing/under/clothing_item = worn_item
		// An assumption being made, that this combination of flags will basically always be a skirt
		if((clothing_item.female_sprite_flags & FEMALE_UNIFORM_TOP_ONLY) && (worn_item.supports_variations_flags & CLOTHING_DIGITIGRADE_VARIATION_NO_NEW_ICON) && (worn_item.supports_variations_flags & CLOTHING_BIG_LEGS_MASK) && !(worn_item.supports_variations_flags & CLOTHING_BIG_LEGS_VARIATION))
			skirt = TRUE

	var/icon/legs = icon(SSgreyscale.GetColoredIconByType(greyscale_config, greyscale_colors), skirt ? "skirt_worn" : "jumpsuit_worn")
	return replace_icon_legs(base_icon, legs)

/**
 * Cuts the legs (y 1-11) off a worn icon and staples new_legs on.
 *
 * Upstream replaced this with apply_icon_mask(LEGS_MASK), which only cuts y 1-9.
 * The big legs and vox leg templates are drawn to replace all 11 rows, so the
 * upstream cut leaves stray human thigh pixels around them.
 */
/proc/replace_icon_legs(icon/base_icon, icon/new_legs)
	base_icon.DrawBox(null, 1, 1, base_icon.Width(), 11)
	base_icon.Blend(new_legs, ICON_OVERLAY)
	return base_icon

/**
 * Proc to generate a taur variation of clothes, with the intent of caching them.
 * It is meant for suits and uniforms at the moment, to cut out the bottom half so that
 * it doesn't look too out of place.
 *
 * Arguments:
 * * index - The index at which the icon will be stored. Overwrites existing icons if there was one,
 * do your checks before calling this proc.
 * * icon_to_process (/icon) - The icon we want to run through the process of masking off the bottom part of.
 * * icon_state - The icon_state of the icon we're being given, to obtain a proper icon object.
 *
 * Add a `taur_type` here if you ever want to add different cropping options, for whatever reason.
 */
/proc/generate_taur_clothing(index, icon/icon_to_process, icon_state)
	var/icon/taur_clothing_icon = icon("icon" = icon_to_process, "icon_state" = icon_state)
	taur_clothing_icon.Blend(taur_waist_crop(), ICON_MULTIPLY)
	taur_clothing_icon = fcopy_rsc(taur_clothing_icon)
	GLOB.taur_clothing_icons[index] = taur_clothing_icon
	return taur_clothing_icon
