#define DEFAULT_NAME "None"

/datum/preference_middleware/limbs_and_markings
	action_delegations = list(
		"set_bodypart_aug" = PROC_REF(act_set_bodypart_aug),
		"set_bodypart_aug_style" = PROC_REF(act_set_bodypart_aug_style),
		"add_marking"  = PROC_REF(act_add_marking),
		"change_marking" = PROC_REF(act_change_marking),
		"color_marking" = PROC_REF(act_color_marking),
		"reset_marking_color" = PROC_REF(act_reset_marking_color),
		"remove_marking" = PROC_REF(act_remove_marking),
		"set_internal_implant_aug" = PROC_REF(act_set_internal_implant_aug),
		"set_preset" = PROC_REF(act_set_preset),
		"change_emissive" = PROC_REF(act_change_emissive_marking),
	)

/datum/preference_middleware/limbs_and_markings/apply_to_human(mob/living/carbon/human/target, datum/preferences/preferences, visuals_only = FALSE)
	// The body gets entries of its own, so recolouring it (fur dyer, slime colour reset) never reaches the saved character,
	// and none of them glow while the character's allow_emissives preference is off, as custom sprites are dressed.
	target.dna.body_markings = preferences.body_markings.copy(allow_emissives = preferences.read_preference(/datum/preference/toggle/allow_emissives))

	var/list/visited_body_zones = list()
	// The organ types the chosen augments fit, which a preview body keeps.
	var/list/chosen_organs
	for(var/key, augment_path in preferences.augments)
		var/visited_body_zone
		if(is_aug_valid_for_prefs(GLOB.augment_items[augment_path], key, target, preferences))
			var/datum/augment_item/aug = GLOB.augment_items[augment_path]
			visited_body_zone = aug.apply(target, visuals_only, prefs = preferences)
			if(visuals_only)
				LAZYSET(chosen_organs, aug.path, TRUE)
		if(visited_body_zone)
			visited_body_zones += visited_body_zone

	// A preview body is redrawn for every change and keeps the organs it had - take out the ones augments fitted that no
	// chosen augment fits now, so an implant swapped for a hidden one or for none goes too.
	if(visuals_only)
		remove_unchosen_augment_organs(target, chosen_organs)

	target.synchronize_bodytypes()
	target.synchronize_bodyshapes()

	if(!visuals_only)
		return

	var/should_greyscale_limbs
	if(!preferences.read_preference(/datum/preference/toggle/skin_tone_toggle))
		var/datum/preference/toggle/skin_tone_toggle/skin_tone_toggle = GLOB.preference_entries[/datum/preference/toggle/skin_tone_toggle]
		if(skin_tone_toggle.is_applicable(preferences))
			should_greyscale_limbs = TRUE

	var/limbs_changed = FALSE
	for(var/body_zone in GLOB.all_body_zones)
		if(body_zone in visited_body_zones)
			continue
		var/obj/item/bodypart/target_bodypart = target.get_bodypart(body_zone, include_stumps = TRUE)
		if(isnull(target_bodypart)) // Not every body configuration has a bodypart in every zone, even as a stump
			continue
		limbs_changed = TRUE
		// A stump took the limb's place, so we need a new limb when we select 'None'
		if(IS_STUMP(target_bodypart) && target.regenerate_limb(body_zone))
			target_bodypart = target.get_bodypart(body_zone)
		target_bodypart.bodypart_flags = initial(target_bodypart.bodypart_flags)
		target_bodypart.bodyshape      = initial(target_bodypart.bodyshape)
		target_bodypart.limb_id        = initial(target_bodypart.limb_id)
		target_bodypart.is_dimorphic   = initial(target_bodypart.is_dimorphic)
		target_bodypart.current_style  = null
		if(body_zone == BODY_ZONE_HEAD)
			var/obj/item/bodypart/head/head = target_bodypart
			head.eyes_icon = initial(head.eyes_icon)
		// Taur legs get their specific shape in on_adding(). A reused preview also needs the current choice.
		if(target_bodypart.bodyshape & BODYSHAPE_TAUR_GENERIC)
			target_bodypart.bodyshape = (target_bodypart.bodyshape & ~BODYSHAPE_TAUR_GENERIC) | target.get_taur_mode()
		target_bodypart.clear_augment_finish()
		if(should_greyscale_limbs)
			target_bodypart.change_appearance(icon = BODYPART_ICON_HUMANOID, id = SPECIES_HUMANOID, greyscale = TRUE, update_owner = FALSE)
		else
			target_bodypart.reset_appearance(update_owner = FALSE)

	// The loop gave limbs their own shapes and sizes back after the body's shape and garment fit were taken from them.
	if(limbs_changed)
		target.synchronize_bodyshapes()
	if(limbs_changed && !(target.living_flags & STOP_OVERLAY_UPDATE_BODY_PARTS))
		target.update_body_parts()

/**
 * Takes the organs augments fitted out of a body when no chosen augment fits them now, leaving its species' own.
 *
 * Arguments:
 * - target - The preview body.
 * - chosen_organs - The organ types the chosen augments fit, as a set, or null for none.
 */
/datum/preference_middleware/limbs_and_markings/proc/remove_unchosen_augment_organs(mob/living/carbon/human/target, list/chosen_organs)
	// Every organ type an augment fits, built once.
	var/static/list/augment_organs
	if(isnull(augment_organs))
		augment_organs = list()
		for(var/augment_path, augment_instance in GLOB.augment_items)
			var/datum/augment_item/augment = augment_instance
			if(ispath(augment.path, /obj/item/organ))
				augment_organs[augment.path] = TRUE
	var/datum/species/species = target.dna.species
	var/list/unchosen
	for(var/obj/item/organ/organ as anything in target.organs)
		if(augment_organs[organ.type] && !chosen_organs?[organ.type] && species.get_mutant_organ_type_for_slot(organ.slot) != organ.type)
			LAZYADD(unchosen, organ)
	for(var/obj/item/organ/organ as anything in unchosen)
		organ.Remove(target, special = TRUE)
		qdel(organ)

/// Builds the unified augment_items list in render order and returns it
/datum/preference_middleware/limbs_and_markings/proc/build_augment_choices()
	// First pass — catalogue augments by category and slot
	var/list/limb_catalogue         = list()
	var/list/internal_implant_slots = list()
	var/list/limb_implant_catalogue = list()

	for(var/augment_path, augment_instance in GLOB.augment_items)
		var/datum/augment_item/augment = augment_instance
		if(!augment.path)
			continue

		var/slot = augment.slot
		var/datum/augment_item/limb/limb_augment = astype(augment_instance, /datum/augment_item/limb)
		var/list/entry = list(
			"path"               = augment.type,
			"name"               = augment.name,
			"cost"               = augment.cost,
			"extra_info"         = augment.extra_info,
			"has_digi"           = limb_augment?.supports_digitigrade,
			"allows_styles"      = limb_augment?.uses_robotic_styles,
			"allows_implants"    = limb_augment?.allows_implants,
			"species_blacklist"  = LAZYLISTDUPLICATE(augment.species_blacklist),
			"species_whitelist"  = LAZYLISTDUPLICATE(augment.species_whitelist),
			"ckey_whitelist"     = LAZYLISTDUPLICATE(augment.ckey_whitelist),
		)
		// Most of these don't apply to most items, so they're only there where they do.
		for(var/key, value in entry.Copy())
			if(isnull(value))
				entry -= key
		// The augments editor tints a brand finish's try-on with the skin when a styled augment draws greyscale.
		if(limb_augment?.uses_robotic_styles && limb_augment.uses_greyscale)
			entry["uses_greyscale"] = TRUE
		// The brand style it tries on for "None": one drawing this augment's own plantigrade look, apply()'s icon and state.
		if(limb_augment?.uses_robotic_styles)
			var/obj/item/bodypart/new_limb_path = augment.path
			var/icon_file = "[limb_augment.uses_greyscale ? UNLINT(new_limb_path::icon_greyscale) : new_limb_path::icon]"
			for(var/style_name, style in GLOB.robotic_styles_list)
				var/datum/robotic_style/brand = style
				var/list/zones = "[brand.icon]" == icon_file ? brand.augment_brand_states() : null
				if(zones?[new_limb_path::body_zone] == "[new_limb_path::limb_id]_[new_limb_path::body_zone]")
					entry["default_style"] = style_name
					break
		switch(augment.category)
			if(AUGMENT_CATEGORY_LIMBS)
				if(!limb_catalogue[slot])
					limb_catalogue[slot] = list()
				limb_catalogue[slot] += list(entry)
			if(AUGMENT_CATEGORY_INTERNAL_IMPLANTS)
				if(!internal_implant_slots[slot])
					internal_implant_slots[slot] = list(
						"icon"    = astype(augment_instance, /datum/augment_item/organ)?.icon,
						"options" = list(),
					)
				internal_implant_slots[slot]["options"] += list(entry)
			if(AUGMENT_CATEGORY_IMPLANTS)
				if(!limb_implant_catalogue[slot])
					limb_implant_catalogue[slot] = list()
				limb_implant_catalogue[slot] += list(entry)

	return build_unified_augments_list(limb_catalogue, internal_implant_slots, limb_implant_catalogue)

/// Takes the catalogued augment data and outputs a unified augment_items list in render order, so tsx has to do as little as possible
/datum/preference_middleware/limbs_and_markings/proc/build_unified_augments_list(list/limb_catalogue, list/internal_implant_slots, list/limb_implant_catalogue)
	var/list/augment_slots_with_items = list()

	// The augments that appear in the Bodyparts tab - in the order they should be rendered. keyed to their corresponding augment types.
	var/list/bodypart_augment_categories = list(
		AUGMENT_SLOT_L_ARM = /datum/augment_item/limb/l_arm,
		AUGMENT_SLOT_L_HAND = /datum/augment_item/limb/l_hand,
		AUGMENT_SLOT_L_LEG = /datum/augment_item/limb/l_leg,
		AUGMENT_SLOT_R_ARM = /datum/augment_item/limb/r_arm,
		AUGMENT_SLOT_R_HAND = /datum/augment_item/limb/r_hand,
		AUGMENT_SLOT_R_LEG = /datum/augment_item/limb/r_leg,
		AUGMENT_SLOT_HEAD = /datum/augment_item/limb/head,
		AUGMENT_SLOT_CHEST = /datum/augment_item/limb/chest,
	)

	// The augments that appear in the Internal Implants tab - in the order they should be remdered
	var/list/internal_augments_categories = list(
		AUGMENT_SLOT_BRAIN,
		AUGMENT_SLOT_HEART,
		AUGMENT_SLOT_LUNGS,
		AUGMENT_SLOT_LIVER,
		AUGMENT_SLOT_STOMACH,
		AUGMENT_SLOT_EARS,
		AUGMENT_SLOT_EYES,
		AUGMENT_SLOT_TONGUE,
		AUGMENT_SLOT_MOUTH_IMPLANT,
	)

	// Bodypart augment slots
	for(var/augment_slot, base_aug_type_path in bodypart_augment_categories)
		var/datum/augment_item/limb/limb_aug_path = base_aug_type_path
		var/list/aug_options = null
		var/list/implant_options = null
		// Build the limb options for this bodypart augment slot
		if(limb_catalogue[augment_slot])
			var/list/options = list(list(
				"path"       = null,
				"name"       = DEFAULT_NAME,
				"cost"       = 0,
				"extra_info" = "",
				"has_digi"   = TRUE,
			))
			options += limb_catalogue[augment_slot]
			aug_options = options
			// Build the limb implant options for this bodypart augment slot
			if(limb_implant_catalogue[augment_slot])
				implant_options = list(list(
					"path"       = null,
					"name"       = DEFAULT_NAME,
					"cost"       = 0,
					"extra_info" = "",
				))
				implant_options += limb_implant_catalogue[augment_slot]
		// Now build the category entry for this bodypart augment slot
		augment_slots_with_items += list(list(
			"slot"            = limb_aug_path::slot,
			"body_zone"       = limb_aug_path::body_zone,
			"slot_flag"       = limb_aug_path::slot_flag,
			"is_bodypart"     = TRUE,
			"aug_options"     = aug_options,
			"has_implant"     = !isnull(implant_options),
			"implant_options" = implant_options,
		))

	// Internal implant slots
	for(var/slot in internal_augments_categories)
		// Build the implant options for this internal implants slot
		var/list/internal_implants = internal_implant_slots[slot]
		var/list/options = list(list(
			"path"       = null,
			"name"       = DEFAULT_NAME,
			"cost"       = 0,
			"extra_info" = "",
		))
		if(internal_implants)
			options += internal_implants["options"]
		// Now build the category entry for this internal implants slot
		augment_slots_with_items += list(list(
			"slot"        = slot,
			"is_bodypart" = FALSE,
			"icon"        = internal_implants?["icon"],
			"aug_options" = options,
		))

	return augment_slots_with_items

/**
 * Builds what character setup knows of every marking, once, by name: the zones' choices name markings and TSX looks each up here.
 * A marking a save holds on a zone that no longer offers it is here too, so its row can still be shown.
 *
 * Returns:
 * - list: marking name -> its color_mode, exclusion_group, recommended_species (comma-separated species ids, or null for any
 *   species) and, only for a marking with some, recommended_colors.
 */
/datum/preference_middleware/limbs_and_markings/proc/build_marking_info()
	. = list()
	for(var/marking_name, marking_datum in GLOB.body_markings)
		var/datum/body_marking/marking = marking_datum
		var/list/info = list(
			"color_mode"          = marking.color_mode,
			"exclusion_group"     = marking.exclusion_group,
			"recommended_species" = marking.recommended_species ? jointext(marking.recommended_species, ",") : null,
		)
		// Only a marking with suggested colours sends them.
		if(marking.recommended_colors)
			info["recommended_colors"] = marking.recommended_colors
		.[marking_name] = info

/// Builds unfiltered marking presets — TSX filters by species/mismatched parts
/datum/preference_middleware/limbs_and_markings/proc/build_marking_presets()
	var/list/presets = list()
	for(var/preset_name, set_datum in GLOB.body_marking_sets)
		var/datum/body_marking_set/marking_set = set_datum
		// The names of the markings the set puts on, in order, or null for none.
		var/list/marking_names
		for(var/marking_type in marking_set.body_marking_list)
			var/datum/body_marking/marking = GLOB.body_markings_by_type[marking_type]
			if(marking)
				LAZYADD(marking_names, marking.name)
		presets += list(list(
			"name"                = preset_name,
			"recommended_species" = marking_set.recommended_species ? jointext(marking_set.recommended_species, ",") : null,
			"markings"            = marking_names,
			"keep_together"       = marking_set.keep_together,
		))
	return presets

// data that never changes - the marking choices, should be cached and only built once per round
/datum/preference_middleware/limbs_and_markings/get_constant_data()
	var/list/data = list()

	var/list/robotic_styles = list(list(
			"name"            = DEFAULT_NAME,
			"icon"            = 'icons/mob/augmentation/augments.dmi',
			"supported_slots" = ALL,
			"has_digi"        = TRUE,
		))
	for(var/style_name, style_instance in GLOB.robotic_styles_list)
		var/datum/robotic_style/style = style_instance
		if(!style.supported_slots) // 0 = not for augments (e.g. dimorphic)
			continue
		if(!BULKY_FINISHES_OFFERED && istype(style, /datum/robotic_style/recolorable))
			continue
		robotic_styles += list(list(
			"name"            = style_name,
			"supported_slots" = style.supported_slots,
			"has_digi"        = style.has_digi,
		))
	data["robotic_styles"] = robotic_styles

	data["augment_items"]    = build_augment_choices()
	// Each zone's choices by name, unfiltered, in the zone's order: the shared list itself, which nothing here edits. TSX filters
	// them by species/mismatched parts with the details marking_info sends once per marking.
	data["marking_choices"]  = GLOB.body_markings_per_limb
	data["marking_info"]     = build_marking_info()
	// The client already knows the zones and choices. Send the shared suffix only once per name.
	data["marking_icon_ids"] = custom_sprite_marking_icon_ids()
	data["marking_presets"]  = build_marking_presets()
	data["max_markings"]     = MAXIMUM_MARKINGS_PER_LIMB

	return data

// data that can change goes here, these need to be resent every time there is an update
/datum/preference_middleware/limbs_and_markings/get_ui_data(mob/user)
	var/list/data = list()

	data["taur_legs"] = has_taur_legs()
	data["digi_legs"] = preferences.read_preference(/datum/preference/choiced/digitigrade_legs) == DIGITIGRADE_LEGS
	data["allow_mismatched_parts"] = preferences.read_preference(/datum/preference/toggle/allow_mismatched_parts)

	data["markings"]        = fix_colors_on_markings_to_tgui()
	data["augments"]        = preferences.augments.Copy()
	data["augment_styles"]  = preferences.augment_limb_styles.Copy()

	// Quirk points
	data["quirk_points_enabled"] = SSquirks.points_enabled

	return data

/// Keep existing markings when changing species; enable mismatched parts if the new species needs it.
/datum/preference_middleware/limbs_and_markings/post_set_preference(mob/user, preference, value)
	if(preference != "species")
		return
	var/datum/species/current_species = edited_species()
	if(preferences.body_markings.validate_for_species(current_species.id, preferences.read_preference(/datum/preference/toggle/allow_mismatched_parts)))
		preferences.update_preference(GLOB.preference_entries[/datum/preference/toggle/allow_mismatched_parts], TRUE)

/// Returns the species prototype of the character being edited.
/datum/preference_middleware/limbs_and_markings/proc/edited_species()
	RETURN_TYPE(/datum/species)
	return GLOB.species_prototypes[preferences.read_preference(/datum/preference/choiced/species)]

/// Returns whether a taur body takes the place of this character's legs.
/datum/preference_middleware/limbs_and_markings/proc/has_taur_legs()
	var/datum/preference/choiced/mutant_choice/taur/taur_choice = GLOB.preference_entries[/datum/preference/choiced/mutant_choice/taur]
	return taur_choice.is_accessible(preferences) && preferences.read_preference(/datum/preference/choiced/mutant_choice/taur) != SPRITE_ACCESSORY_NONE

/// Performs DM-side validation for anything we are reading from prefs
/datum/preference_middleware/limbs_and_markings/proc/is_aug_valid_for_prefs(datum/augment_item/aug, augment_slot, mob/user, datum/preferences/prefs)
	var/species_type = prefs.read_preference(/datum/preference/choiced/species)
	var/datum/species/species = GLOB.species_prototypes[species_type]
	if(aug.species_blacklist && aug.species_blacklist[species.id])
		return FALSE
	if(aug.species_whitelist && !aug.species_whitelist[species.id])
		return FALSE
	for(var/datum/quirk/blacklisted_quirk as anything in aug.quirk_blacklist)
		if(blacklisted_quirk::name in prefs.all_quirks)
			return FALSE
	var/digi_legs = prefs.read_preference(/datum/preference/choiced/digitigrade_legs) == DIGITIGRADE_LEGS
	if(digi_legs)
		var/datum/augment_item/limb/limb_aug = astype(aug, /datum/augment_item/limb)
		if(limb_aug?.slot_flag && (limb_aug.slot_flag & (LEG_LEFT|LEG_RIGHT)) && !limb_aug.supports_digitigrade)
			return FALSE
	if(aug.ckey_whitelist && !LAZYFIND(aug.ckey_whitelist, user?.client?.ckey))
		return FALSE
	var/datum/preference/choiced/mutant_choice/taur/taur_choice = GLOB.preference_entries[/datum/preference/choiced/mutant_choice/taur]
	var/has_taur = taur_choice.is_applicable(prefs) && prefs.read_preference(/datum/preference/choiced/mutant_choice/taur) != SPRITE_ACCESSORY_NONE
	if(has_taur || !species.grows_legs()) // No legs of its own to replace
		var/datum/augment_item/limb/limb_aug = astype(aug, /datum/augment_item/limb)
		if(limb_aug?.slot_flag && (limb_aug.slot_flag & (LEG_LEFT|LEG_RIGHT)))
			return FALSE
	if(SSquirks.points_enabled)
		var/datum/augment_item/replaced_augment = GLOB.augment_items[prefs.augments[augment_slot]]
		if((preferences.GetQuirkBalance() + replaced_augment?.cost - aug.cost) < 0)
			return FALSE
	return TRUE

// Action procs
/datum/preference_middleware/limbs_and_markings/proc/set_bodypart_aug(list/params, mob/user)
	var/augment_path = text2path(params["augment_path"])
	var/augment_slot = params["slot"]
	var/datum/augment_item/old_augment = GLOB.augment_items[preferences.augments[augment_slot]]
	if(!augment_path)
		if(!SSquirks.points_enabled || preferences.GetQuirkBalance() + old_augment?.cost > 0)
			preferences.augments -= augment_slot
	else
		var/datum/augment_item/aug = GLOB.augment_items[augment_path] // This augment path does not exist
		if(!aug)
			return
		if(!is_aug_valid_for_prefs(GLOB.augment_items[augment_path], augment_slot, user, preferences))
			return
		preferences.augments[augment_slot] = augment_path
	filter_quirks_and_refresh(user)
	preferences.character_preview_view.update_body()
	return TRUE

/datum/preference_middleware/limbs_and_markings/proc/set_bodypart_aug_style(list/params, mob/user)
	var/augment_slot = params["slot"]
	var/style_name = params["style_name"]
	if(!style_name || style_name == DEFAULT_NAME)
		preferences.augment_limb_styles -= augment_slot
		preferences.augment_limb_colors -= augment_slot
	else
		var/datum/robotic_style/style = GLOB.robotic_styles_list[style_name]
		if(isnull(style) || (!BULKY_FINISHES_OFFERED && istype(style, /datum/robotic_style/recolorable)))
			return
		// Another finish starts in its own default colours.
		if(preferences.augment_limb_styles[augment_slot] != style_name)
			preferences.augment_limb_colors -= augment_slot
		preferences.augment_limb_styles[augment_slot] = style_name
	preferences.character_preview_view.update_body()
	return TRUE

/datum/preference_middleware/limbs_and_markings/proc/set_internal_implant_aug(list/params, mob/user)
	var/slot = params["internal_implant_slot"]
	var/augment_path = text2path(params["augment_path"])
	var/datum/augment_item/old_augment = GLOB.augment_items[preferences.augments[slot]]
	if(!augment_path)
		if(!SSquirks.points_enabled || preferences.GetQuirkBalance() + old_augment?.cost > 0)
			preferences.augments -= slot
	else
		var/datum/augment_item/aug = GLOB.augment_items[augment_path]
		if(isnull(aug))
			return
		if(!is_aug_valid_for_prefs(GLOB.augment_items[augment_path], slot, user, preferences))
			return
		preferences.augments[slot] = augment_path
	filter_quirks_and_refresh(user)
	preferences.character_preview_view.update_body()
	return TRUE

/datum/preference_middleware/limbs_and_markings/proc/filter_quirks_and_refresh(mob/user)
	var/list/filtered = SSquirks.filter_invalid_quirks(preferences.all_quirks, preferences.augments)
	if(filtered != preferences.all_quirks)
		preferences.all_quirks = filtered
		preferences.update_static_data(user)

// Marking actions
/datum/preference_middleware/limbs_and_markings/proc/fix_colors_on_markings_to_tgui()
	var/datum/body_marking_collection/all_markings = preferences.body_markings
	if(!all_markings.zone_count())
		return
	var/list/result = list()
	for(var/slot, slot_entries in all_markings.zone_views())
		var/list/slot_markings = slot_entries
		if(!length(slot_markings))
			continue
		var/list/fixed = list()
		var/marking_count = 0
		for(var/datum/body_marking_entry/entry as anything in slot_markings)
			marking_count++
			fixed += list(list(
				"name"       = entry.marking.name,
				"color"      = sanitize_hexcolor(entry.get_color()),
				"marking_id" = "[slot]_[marking_count]",
				"emissive"   = entry.get_emissive(),
				// A locked marking's colour is its own, so the row's colour control needs no lookup to know it can't pick one.
				"locked"     = entry.marking.color_mode == MARKING_COLOR_LOCKED,
			))
		result[slot] = fixed
	return result

/**
 * Returns the entry a LimbsPage row stands for.
 *
 * Arguments:
 * - zone: the row's zone.
 * - marking_id: "[zone]_[n]", n counting that zone's markings in order from 1.
 *
 * Returns:
 * - /datum/body_marking_entry, or null when no row has that id.
 */
/datum/preference_middleware/limbs_and_markings/proc/marking_entry_by_id(zone, marking_id)
	var/marking_count = 0
	for(var/datum/body_marking_entry/entry as anything in preferences.body_markings.entries_for_zone(zone))
		marking_count++
		if(marking_id == "[zone]_[marking_count]")
			return entry

/**
 * Returns the features a new marking's colour is seeded from: the preview body's, which wears the character's mutant colours.
 *
 * Returns:
 * - list: the preview body's own features list. Read it, never edit it.
 */
/datum/preference_middleware/limbs_and_markings/proc/marking_seed_features()
	RETURN_TYPE(/list)
	return preferences.character_preview_view.body.dna.features

/**
 * Adds a marking to a zone: the one params["marking_name"] names, or one picked at random without a name. Either comes from
 * the zone's markings the species may wear (any, with mismatched parts), less the ones the zone wears and the rest of
 * their exclusion groups. A name that isn't among them is refused.
 */
/datum/preference_middleware/limbs_and_markings/proc/add_marking(list/params, mob/user)
	var/bodypart_slot = params["bodypart_slot"]
	if(!(bodypart_slot in GLOB.body_markings_per_limb))
		return
	// Leg markings never show under a taur body.
	if((bodypart_slot in list(BODY_ZONE_L_LEG, BODY_ZONE_R_LEG)) && has_taur_legs())
		return
	var/datum/body_marking_collection/all_markings = preferences.body_markings
	all_markings.add_zone(bodypart_slot)
	if(all_markings.zone_length(bodypart_slot) >= MAXIMUM_MARKINGS_PER_LIMB)
		return
	var/datum/species/current_species = edited_species()
	var/list/choices
	for(var/choice in body_markings_of_zone_for_species(bodypart_slot, current_species.id, preferences.read_preference(/datum/preference/toggle/allow_mismatched_parts)) - all_markings.marking_names(bodypart_slot))
		// A worn marking keeps the rest of its exclusion group off the zone.
		var/datum/body_marking/candidate = GLOB.body_markings[choice]
		if(!candidate.exclusion_group || !all_markings.blocking_entry(bodypart_slot, candidate))
			LAZYADD(choices, choice)
	var/marking_name = params["marking_name"]
	if(isnull(marking_name))
		if(!LAZYLEN(choices))
			return
		marking_name = pick(choices)
	else if(!(marking_name in choices))
		return
	var/datum/body_marking/marking = GLOB.body_markings[marking_name]
	all_markings.add_entry(new /datum/body_marking_entry(marking, bodypart_slot, marking.seed_color(marking_seed_features(), current_species)))
	preferences.character_preview_view.update_body()
	return TRUE

/datum/preference_middleware/limbs_and_markings/proc/change_marking(list/params, mob/user)
	var/bodypart_slot = params["bodypart_slot"]
	var/marking_id = params["marking_id"]
	var/marking_name = params["marking_name"]
	var/datum/body_marking_collection/all_markings = preferences.body_markings
	// A limb wears each marking once, so another row's marking is refused.
	if(!(marking_name in GLOB.body_markings_per_limb[bodypart_slot]) || all_markings.find_entry(bodypart_slot, marking_name))
		return
	var/datum/body_marking/replacement = GLOB.body_markings[marking_name]
	// Without mismatched parts a marking meant for other species is refused, as add_marking never offers one.
	if(!preferences.read_preference(/datum/preference/toggle/allow_mismatched_parts))
		var/datum/species/current_species = edited_species()
		if(!replacement.allows_species(current_species.id))
			return
	// Acting on a zone keeps it, even emptied, as the rebuilt nested map did.
	all_markings.add_zone(bodypart_slot)
	var/datum/body_marking_entry/renamed = marking_entry_by_id(bodypart_slot, marking_id)
	if(renamed)
		// The row keeps its colour, unless its new marking is locked: that starts in its own colour, never the replaced row's.
		var/color = renamed.get_color()
		if(replacement.color_mode == MARKING_COLOR_LOCKED)
			color = replacement.seed_color(marking_seed_features(), edited_species())
		// Another row wearing a marking of the replacement's exclusion group refuses it.
		if(!all_markings.replace_entry(renamed, new /datum/body_marking_entry(replacement, bodypart_slot, color, renamed.get_emissive())))
			return
	preferences.character_preview_view.update_body()
	return TRUE

/**
 * Recolours a row's marking to params["color"], the "#rrggbb" character setup's own colour picker sends. A row that isn't
 * there, anything else sent as the colour and a locked marking, whose colour is its own, are refused.
 */
/datum/preference_middleware/limbs_and_markings/proc/color_marking(list/params, mob/user)
	var/bodypart_slot = params["bodypart_slot"]
	var/marking_id = params["marking_id"]
	var/new_color = params["color"]
	var/datum/body_marking_entry/recoloured = marking_entry_by_id(bodypart_slot, marking_id)
	// set_color() refuses a locked marking.
	if(!recoloured || !istext(new_color) || !findtext(new_color, GLOB.is_color) || !recoloured.set_color(new_color))
		return
	preferences.character_preview_view.update_body()
	return TRUE

/**
 * Gives a row's marking the colour it starts in again, by its colour mode: the preview's mutant colour it follows, or its own.
 * A locked marking gets its own colour back too, which a recolour can't give it.
 */
/datum/preference_middleware/limbs_and_markings/proc/reset_marking_color(list/params, mob/user)
	var/datum/body_marking_entry/reset = marking_entry_by_id(params["bodypart_slot"], params["marking_id"])
	if(!reset)
		return
	reset.reseed_color(marking_seed_features(), edited_species())
	preferences.character_preview_view.update_body()
	return TRUE

/datum/preference_middleware/limbs_and_markings/proc/change_emissive_marking(list/params, mob/user)
	var/bodypart_slot = params["bodypart_slot"]
	var/marking_id = params["marking_id"]
	var/emissive = !params["emissive"]
	var/datum/body_marking_entry/toggled = marking_entry_by_id(bodypart_slot, marking_id)
	if(!toggled)
		return
	// A glow waits on the character's allow_emissives preference, as custom sprite glow does.
	if(!toggled.set_emissive(sanitize_integer(emissive), preferences.read_preference(/datum/preference/toggle/allow_emissives)))
		return
	preferences.character_preview_view.update_body()
	return TRUE

/datum/preference_middleware/limbs_and_markings/proc/remove_marking(list/params, mob/user)
	var/bodypart_slot = params["bodypart_slot"]
	var/marking_id = params["marking_id"]
	var/datum/body_marking_collection/all_markings = preferences.body_markings
	// Acting on a zone keeps it, even emptied, as the rebuilt nested map did.
	all_markings.add_zone(bodypart_slot)
	var/datum/body_marking_entry/removed = marking_entry_by_id(bodypart_slot, marking_id)
	if(removed)
		all_markings.remove_entry(removed)
	preferences.character_preview_view.update_body()
	return TRUE

/datum/preference_middleware/limbs_and_markings/proc/set_preset(list/params, mob/user)
	var/preset = params["preset"]
	// A name no set has returns quietly, where it used to runtime assembling a null set.
	var/datum/body_marking_set/marking_set = istext(preset) ? GLOB.body_marking_sets[preset] : null
	if(!marking_set)
		return
	var/datum/species/current_species = edited_species()
	// Without mismatched parts a set meant for other species is refused, as the presets list never offers one.
	if(!preferences.read_preference(/datum/preference/toggle/allow_mismatched_parts) && !marking_set.allows_species(current_species.id))
		return
	if(!length(marking_set.body_marking_list))
		// A set without markings, "None", clears every zone: the whole collection is replaced, as it always was.
		preferences.body_markings = new /datum/body_marking_collection
	else if(marking_set.keep_together)
		// A set kept together is worn as a unit: it replaces every marking, on the zones it leaves bare as well.
		preferences.body_markings = assemble_body_markings_from_set(marking_set, marking_seed_features(), current_species)
	else
		// A set with markings merges: each zone it covers is replaced by its markings in the set's order, and
		// every other zone keeps what it wears.
		preferences.body_markings.overwrite_zones_from(assemble_body_markings_from_set(marking_set, marking_seed_features(), current_species))
	preferences.character_preview_view.update_body()
	return TRUE

/*
 * The window's side of each action. An action changes one thing the window shows (the markings, the augments and the
 * quirk balance they cost, or the augments' finishes), so the open window is sent just that (ui.send_update()) rather
 * than all of its data again, and the action asks for no full update. The actions themselves return whether they did
 * anything, as before.
 */

/// Sends the open character setup window the markings. Returns FALSE: nothing else needs sending.
/datum/preference_middleware/limbs_and_markings/proc/send_markings(mob/user)
	var/datum/tgui/ui = SStgui.get_open_ui(user, preferences)
	ui?.send_update(list("markings" = fix_colors_on_markings_to_tgui()))
	return FALSE

/// Sends the open character setup window the augments and the quirk balance, which they cost. Returns FALSE.
/datum/preference_middleware/limbs_and_markings/proc/send_augments(mob/user)
	var/datum/tgui/ui = SStgui.get_open_ui(user, preferences)
	ui?.send_update(list(
		"augments" = preferences.augments.Copy(),
		"quirks_balance" = preferences.GetQuirkBalance(),
	))
	return FALSE

/// Sends the open character setup window the augments' finishes, and their colours, which a new finish clears. Returns FALSE.
/datum/preference_middleware/limbs_and_markings/proc/send_augment_styles(mob/user)
	var/datum/tgui/ui = SStgui.get_open_ui(user, preferences)
	ui?.send_update(list(
		"augment_styles" = preferences.augment_limb_styles.Copy(),
		"augment_colors" = preferences.augment_limb_colors.Copy(),
	))
	return FALSE

/datum/preference_middleware/limbs_and_markings/proc/act_set_bodypart_aug(list/params, mob/user)
	var/list/quirks = preferences.all_quirks
	// Quirks the augment ruled out went with it, and the window is being sent all of its data again.
	return set_bodypart_aug(params, user) && (quirks != preferences.all_quirks || send_augments(user))

/datum/preference_middleware/limbs_and_markings/proc/act_set_bodypart_aug_style(list/params, mob/user)
	return set_bodypart_aug_style(params, user) && send_augment_styles(user)

/datum/preference_middleware/limbs_and_markings/proc/act_set_internal_implant_aug(list/params, mob/user)
	var/list/quirks = preferences.all_quirks
	return set_internal_implant_aug(params, user) && (quirks != preferences.all_quirks || send_augments(user))

/datum/preference_middleware/limbs_and_markings/proc/act_add_marking(list/params, mob/user)
	return add_marking(params, user) && send_markings(user)

/datum/preference_middleware/limbs_and_markings/proc/act_change_marking(list/params, mob/user)
	return change_marking(params, user) && send_markings(user)

/datum/preference_middleware/limbs_and_markings/proc/act_color_marking(list/params, mob/user)
	return color_marking(params, user) && send_markings(user)

/datum/preference_middleware/limbs_and_markings/proc/act_reset_marking_color(list/params, mob/user)
	return reset_marking_color(params, user) && send_markings(user)

/datum/preference_middleware/limbs_and_markings/proc/act_change_emissive_marking(list/params, mob/user)
	return change_emissive_marking(params, user) && send_markings(user)

/datum/preference_middleware/limbs_and_markings/proc/act_remove_marking(list/params, mob/user)
	return remove_marking(params, user) && send_markings(user)

/datum/preference_middleware/limbs_and_markings/proc/act_set_preset(list/params, mob/user)
	return set_preset(params, user) && send_markings(user)

#undef DEFAULT_NAME
