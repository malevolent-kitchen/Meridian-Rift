/// Reverse lookup: the label whose define matches the current value, or null.
/proc/genital_option_label(list/options, value)
	for(var/label in options)
		if(options[label] == value)
			return label
	return null

/obj/item/organ/genital
	color = "#fcccb3"
	organ_flags = parent_type::organ_flags | ORGAN_UNREMOVABLE | ORGAN_EXTERNAL | ORGAN_HIDDEN
	/// The fluid count of the genital.
	var/internal_fluid_count = 0
	/// The maximum amount of fluid that can be stored in the genital.
	var/internal_fluid_maximum = 0
	/// The datum to be used for the tracked fluid, should it need to be added to a fluid container.
	var/internal_fluid_datum
	/// The currently inserted sex toy.
	var/obj/item/inserted_item
	/// A worn device closing this genital off, like a chastity cage. Interactions that need it are refused meanwhile.
	var/obj/item/blocked_by
	///Size value of the genital, needs to be translated to proper lengths/diameters/cups
	var/genital_size = 1
	///The maximum sprite affix for this type
	var/max_sprite_size_affix
	///Type of the genital. For penises tapered/horse/human etc. for breasts quadruple/sixtuple etc...
	var/genital_type = SPECIES_HUMAN
	///Used for determining what sprite is being used, derives from size and type
	var/sprite_suffix
	///Used for input from the user whether to show a genital through clothing or not, always or never etc.
	var/visibility_preference = GENITAL_HIDDEN_BY_CLOTHES
	///Whether the organ is aroused, matters for sprites, use AROUSAL_CANT, AROUSAL_NONE, AROUSAL_PARTIAL or AROUSAL_FULL
	var/aroused = AROUSAL_NONE
	///Whether the organ is supposed to use a skintoned variant of the sprite
	var/uses_skintones = FALSE
	///Whether the organ is supposed to use the color of the holder's skin tone.
	var/uses_skin_color = FALSE
	/// Where the genital is actually located, for clothing checks.
	var/genital_location = GROIN
	/// The visibility options, by menu label.
	var/static/list/visibility_options = list(
		"Never show" = GENITAL_NEVER_SHOW,
		"Hidden by clothes" = GENITAL_HIDDEN_BY_CLOTHES,
		"Custom" = GENITAL_CUSTOM,
	)
	/// The layering options, by menu label.
	var/static/list/layering_options = list(
		"Below underwear" = GENITAL_LAYER_BELOW_UNDIES,
		"Normal" = GENITAL_LAYER_NORMAL,
		"Above underwear" = GENITAL_LAYER_ABOVE_UNDIES,
		"Above all clothing" = GENITAL_LAYER_ABOVE_ALL,
	)
	/// The arousal options, by menu label.
	var/static/list/arousal_options = list(
		"Not aroused" = AROUSAL_NONE,
		"Partly aroused" = AROUSAL_PARTIAL,
		"Very aroused" = AROUSAL_FULL,
	)

/// Helper proc for checking if internal fluids are full or not.
/obj/item/organ/genital/proc/internal_fluid_full()
	return internal_fluid_count >= internal_fluid_maximum

/// Adds the given amount to the internal fluid count, clamping it between 0 and internal_fluid_maximum.
/obj/item/organ/genital/proc/adjust_internal_fluid(amount)
	internal_fluid_count = clamp(internal_fluid_count + amount, 0, internal_fluid_maximum)

/// Tries to add the specified amount to the target reagent container, or removes it if none are available. Keeps in mind internal_fluid_count.
/obj/item/organ/genital/proc/transfer_internal_fluid(datum/reagents/reagent_container = null, attempt_amount)
	if(!internal_fluid_datum || !internal_fluid_count || !internal_fluid_maximum)
		return FALSE

	attempt_amount = clamp(attempt_amount, 0, internal_fluid_count)
	if(reagent_container)
		reagent_container.add_reagent(internal_fluid_datum, attempt_amount)
	internal_fluid_count -= attempt_amount

//This translates the float size into a sprite string
/obj/item/organ/genital/proc/get_sprite_size_string()
	return 0

//This translates the float size into a sprite string
/obj/item/organ/genital/proc/update_sprite_suffix()
	var/old_sprite_suffix = sprite_suffix
	sprite_suffix = "[get_sprite_size_string()]"

	var/datum/bodypart_overlay/mutant/genital/our_overlay = bodypart_overlay

	our_overlay.sprite_suffix = sprite_suffix
	our_overlay.organ_slot = src.slot
	// A genital hidden by clothing never redraws the body, so anything drawing it elsewhere needs telling directly.
	if(sprite_suffix != old_sprite_suffix && ishuman(owner))
		SEND_SIGNAL(owner, COMSIG_HUMAN_GENITAL_UPDATED, src)

/obj/item/organ/genital/proc/get_description_string(datum/sprite_accessory/genital/genital)
	return "You see genitals."

/obj/item/organ/genital/proc/update_genital_icon_state()
	return

/obj/item/organ/genital/proc/set_size(size)
	genital_size = size
	update_sprite_suffix()

/obj/item/organ/genital/Initialize(mapload)
	. = ..()
	update_sprite_suffix()
	if(CONFIG_GET(flag/disable_lewd_items))
		return INITIALIZE_HINT_QDEL

//Removes ERP organs depending on config
/obj/item/organ/genital/Insert(mob/living/carbon/M, special, movement_flags)
	if(CONFIG_GET(flag/disable_erp_preferences))
		return
	. = ..()

/obj/item/organ/genital/Remove(mob/living/carbon/M, special = FALSE, movement_flags)
	. = ..()
	update_genital_icon_state()

/obj/item/organ/genital/build_from_dna(datum/dna/DNA, associated_key)
	. = ..()
	var/datum/mutant_bodypart/bodypart = DNA.mutant_bodyparts[associated_key]
	if(isnull(bodypart))
		return

	var/datum/sprite_accessory/genital/accessory = SSaccessories.sprite_accessories[associated_key][bodypart.name]
	genital_type = accessory.icon_state
	aroused = initial(aroused)
	build_from_accessory(accessory, DNA)
	update_sprite_suffix()

	var/datum/bodypart_overlay/mutant/genital/our_overlay = bodypart_overlay

	our_overlay.color_source = uses_skin_color ? ORGAN_COLOR_INHERIT : ORGAN_COLOR_OVERRIDE
	our_overlay.organ_slot = src.slot

/obj/item/organ/genital/proc/get_genital_descriptor(datum/sprite_accessory/genital/genital)
	var/display_name = genital.display_name
	if(!isnull(display_name))
		return display_name

	return genital.name

/// for specific build_from_dna behavior that also checks the genital accessory.
/obj/item/organ/genital/proc/build_from_accessory(datum/sprite_accessory/genital/accessory, datum/dna/DNA)
	if(uses_skintones)
		max_sprite_size_affix = accessory.skintone_max_sprite_size_affix || accessory.max_sprite_size_affix
	else
		max_sprite_size_affix = accessory.max_sprite_size_affix
	return

/// Whether the mob's worn clothing covers this genital where it is drawn: underclothes do not cover a genital layered above them.
/obj/item/organ/genital/proc/covered_by_clothing(mob/living/carbon/human/human)
	return covered_by_outer_clothing(human) || covered_by_underclothes(human)

/**
 * Whether the mob's uniform, suit or hospital gown covers this genital.
 *
 * Arguments:
 * - human: The genital's owner.
 */
/obj/item/organ/genital/proc/covered_by_outer_clothing(mob/living/carbon/human/human)
	return (human.w_uniform?.body_parts_covered & genital_location) || covered_by_suit(human.wear_suit)

/// Whether a suit worn over this genital covers it. The bulge asks too, so a suit that leaves it bare hides no bulge.
/obj/item/organ/genital/proc/covered_by_suit(obj/item/worn_suit)
	if(worn_suit?.body_parts_covered & genital_location)
		return TRUE
	//Do they have a Hospital Gown covering them? (The gown has no body_parts_covered so needs its own check)
	return istype(worn_suit, /obj/item/clothing/suit/toggle/labcoat/nova/surgical_gown)

/**
 * Whether the mob's undershirt, underwear or bra covers this genital where it is drawn: they do not cover a genital layered
 * above them.
 *
 * Arguments:
 * - human: The genital's owner.
 */
/obj/item/organ/genital/proc/covered_by_underclothes(mob/living/carbon/human/human)
	//Is it layered above their underclothes? (Custom "Above underwear" draws it over them, under the uniform and suit)
	if(visibility_preference == GENITAL_CUSTOM && get_effective_layer_mode() == GENITAL_LAYER_ABOVE_UNDIES)
		return FALSE
	var/hidden_underwear = human.underwear_visibility
	//Are they wearing an Undershirt?
	if(human.undershirt != "Nude" && !(hidden_underwear & UNDERWEAR_HIDE_SHIRT))
		var/datum/sprite_accessory/clothing/undershirt/worn_undershirt = SSaccessories.undershirt_list[human.undershirt]
		if(genital_location == CHEST) //(Undershirt always covers chest)
			return TRUE
		if(genital_location == GROIN && worn_undershirt?.hides_groin)
			return TRUE
	//Are they wearing Underwear?
	if(human.underwear != "Nude" && !(hidden_underwear & UNDERWEAR_HIDE_UNDIES))
		var/datum/sprite_accessory/clothing/underwear/worn_underwear = SSaccessories.underwear_list[human.underwear]
		if(genital_location == GROIN) //(Underwear always covers groin)
			return TRUE
		if(genital_location == CHEST && worn_underwear?.hides_breasts)
			return TRUE
	//Are they wearing a bra?
	if(human.bra != "Nude" && !(hidden_underwear & UNDERWEAR_HIDE_BRA) && genital_location == CHEST)
		return TRUE
	//Nothing they're wearing covers them
	return FALSE

/**
 * Whether this genital is part of the body's shape, like pecs: the underclothes covering it are drawn over it
 * rather than hiding it (hidden_by_clothing()).
 */
/obj/item/organ/genital/proc/shapes_body()
	return FALSE

/**
 * Whether clothing hides this genital: whatever covers it where it is drawn (covered_by_clothing()). A genital that shapes the
 * body (shapes_body()) is the exception while drawn: it draws under the underclothes covering it, and only a uniform, suit or
 * gown hides it. Examine still reads it as covered by them.
 *
 * Arguments:
 * - human: The genital's owner.
 * - drawing: Whether its overlay asks, to draw it.
 */
/obj/item/organ/genital/proc/hidden_by_clothing(mob/living/carbon/human/human, drawing)
	if(drawing && shapes_body())
		return covered_by_outer_clothing(human)
	return covered_by_clothing(human)

/obj/item/organ/genital/proc/is_exposed()
	if(!owner)
		return TRUE

	if(!ishuman(owner))
		return TRUE

	var/mob/living/carbon/human/human = owner

	switch(visibility_preference)
		if(GENITAL_HIDDEN_BY_CLOTHES, GENITAL_CUSTOM)
			if(is_shown_over_clothing())
				return TRUE //Renders over everything, so it's on display regardless of clothing
			//Every other case - including Custom's under-uniform layers and Custom + Normal - comes down to what covers it where it is drawn (underclothes do not cover a genital layered above them).
			return !covered_by_clothing(human)
		else //Never show, and anything unexpected.
			return FALSE

/// Applies a visibility option by its menu label. Returns TRUE and refreshes the body on success.
/obj/item/organ/genital/proc/apply_visibility_label(label)
	var/value = visibility_options[label]
	if(isnull(value))
		return FALSE
	visibility_preference = value
	owner?.update_body()
	return TRUE

/// Applies a layer_mode option option by its menu label. Returns TRUE and refreshes the body on success.
/obj/item/organ/genital/proc/apply_layering_label(label)
	var/value = layering_options[label]
	if(isnull(value))
		return FALSE
	var/datum/bodypart_overlay/mutant/genital/overlay = bodypart_overlay
	overlay.layer_mode = value
	owner?.update_body()
	return TRUE

/// Applies an arousal option by its menu label. Returns TRUE and refreshes the body on success.
/obj/item/organ/genital/proc/apply_arousal_label(label)
	var/value = arousal_options[label]
	if(isnull(value))
		return FALSE
	if(aroused == AROUSAL_CANT)
		return FALSE
	aroused = value
	update_sprite_suffix() // suffix has to be rebuilt before the update because the sprite changes
	owner?.update_body()
	return TRUE

/obj/item/organ/genital/proc/get_effective_layer_mode()
	if(visibility_preference != GENITAL_CUSTOM)
		return GENITAL_LAYER_NORMAL
	var/datum/bodypart_overlay/mutant/genital/overlay = bodypart_overlay
	return overlay?.layer_mode || GENITAL_LAYER_NORMAL

/// Whether this genital is set to draw above all clothing, so clothing neither hides nor blocks it.
/obj/item/organ/genital/proc/is_shown_over_clothing()
	return get_effective_layer_mode() == GENITAL_LAYER_ABOVE_ALL

/// The per-genital config entry every configuring UI sends to tgui.
/obj/item/organ/genital/proc/get_layering_ui_entry()
	var/datum/bodypart_overlay/mutant/genital/overlay = bodypart_overlay
	return list(
		"name" = capitalize(name),
		"ref" = REF(src),
		"visibility" = genital_option_label(visibility_options, visibility_preference),
		"layering" = genital_option_label(layering_options, overlay.layer_mode),
		"custom" = (visibility_preference == GENITAL_CUSTOM),
		"arousal" = genital_option_label(arousal_options, aroused),
		"can_arouse" = (aroused != AROUSAL_CANT),
	)

/// Every genital that should appear in configuration menus.
/mob/living/carbon/human/proc/get_configurable_genitals()
	var/list/result = list()
	for(var/obj/item/organ/genital/genital in organs)
		if(genital.visibility_preference != GENITAL_SKIP_VISIBILITY)
			result += genital
	return result

/datum/bodypart_overlay/mutant/genital
	layers = list(
		EXTERNAL_FRONT_UNDER_CLOTHES = UNDER_UNIFORM_LAYER,
	)
	color_source = ORGAN_COLOR_OVERRIDE
	offset_location = LOWER_BODY
	draw_on_husks = HUSK_OVERLAY_NONE
	/// The suffix appended to the feature_key for the overlays.
	var/sprite_suffix
	/// Organ slot, used to get reference to the actual organ this is attached to without angering the CI gods.
	var/organ_slot
	/// Layering mode, determines if it tries to render above clothing or not.
	var/layer_mode = GENITAL_LAYER_NORMAL
	/// Stacking rank among genitals in the same layer mode. LOWER = rendered on top.
	var/genital_stack_rank = 1
	/// Icon file of a worn device drawn in this genital's place, like a chastity cage.
	var/device_icon
	/// That device's worn state, without the body's "_m" or "_f". Null while nothing is worn over it.
	var/device_state
	/// Whether a device worn over a neighbouring genital covers this one too.
	var/hidden_by_device = FALSE
	/// Whether that device's lights glow, from its "_e" emissive state.
	var/device_glows = FALSE

/datum/bodypart_overlay/mutant/genital/override_color(rgb_value)
	return draw_color

/datum/bodypart_overlay/mutant/genital/get_base_icon_state()
	return sprite_suffix

/// Whether the owning organ is set to Custom visibility, i.e. manual layer control.
/datum/bodypart_overlay/mutant/genital/proc/is_custom_layered(layer_index, obj/item/bodypart/limb)
	if(layer_index && !(layer_index == EXTERNAL_FRONT_UNDER_CLOTHES))
		return FALSE
	if(layer_mode == GENITAL_LAYER_NORMAL)
		return FALSE
	if(!istype(limb?.owner))
		return FALSE
	var/obj/item/organ/genital/organ = limb.owner.get_organ_slot(organ_slot)
	return organ?.visibility_preference == GENITAL_CUSTOM

/datum/bodypart_overlay/mutant/genital/icon_render_key(obj/item/bodypart/limb)
	. = ..()
	. += is_custom_layered(limb = limb) ? "[layer_mode]" : "default"
	if(device_state)
		. += "device=[device_state][device_glows ? "_e" : ""]"

/datum/bodypart_overlay/mutant/genital/can_draw_on_bodypart(obj/item/bodypart/bodypart_owner, mob/living/carbon/owner)
	return !hidden_by_device && ..()

/// The name everything it draws carries, so a player can hide it. Null if no player can.
/datum/bodypart_overlay/mutant/genital/proc/part_name()
	return drawn_part_name(organ_slot)

/datum/bodypart_overlay/mutant/genital/get_all_overlays(obj/item/bodypart/limb)
	. = ..()
	var/part_name = part_name()
	if(!part_name)
		return
	for(var/mutable_appearance/drawn as anything in .)
		if(!SScharacter_visibility.part_names[drawn.name])
			drawn.name = part_name

/datum/bodypart_overlay/mutant/genital/get_overlay(obj/item/bodypart/limb, layer_index, layer_real)
	if(is_custom_layered(layer_index, limb))
		switch(layer_mode)
			if(GENITAL_LAYER_BELOW_UNDIES)
				layer_real = -(UNDER_UNIFORM_SOCKS_LAYER + genital_stack_rank * GENITAL_STACK_STEP)
			if(GENITAL_LAYER_ABOVE_UNDIES)
				layer_real = -(UNDER_UNIFORM_LAYER - 0.1 + genital_stack_rank * GENITAL_STACK_STEP)
			if(GENITAL_LAYER_ABOVE_ALL)
				layer_real = -(BODY_FRONT_LAYER - 0.1 + genital_stack_rank * GENITAL_STACK_STEP)
	// A worn device draws in the genital's place, so it shows and hides and layers exactly as the genital would.
	if(device_state)
		var/state = "[device_state]_[limb?.limb_gender || "m"]"
		. = list()
		.[mutable_appearance(device_icon, state, layer = layer_real)] = NONE // A worn item, not skin: no limb texture.
		if(device_glows)
			.[emissive_appearance(device_icon, "[state]_e", limb, layer = layer_real)] = LIMB_OVERLAY_META
		return .
	return ..()

/// Per-organ menu for genital visibility + render layering.
/// Options live in static lists on /obj/item/organ/genital, and apply logic in its procs above.
/datum/genital_layering_panel
	/// The mob whose genitals we're editing.
	var/mob/living/carbon/human/owner
	/// The organ the tabs currently have selected.
	var/obj/item/organ/genital/selected_organ

/datum/genital_layering_panel/New(mob/living/carbon/human/owner)
	src.owner = owner
	var/list/eligible = eligible_genitals()
	if(length(eligible))
		selected_organ = eligible[1]

/datum/genital_layering_panel/Destroy()
	if(owner?.genital_layering_panel == src)
		owner.genital_layering_panel = null
	owner = null
	selected_organ = null
	return ..()

/// Every genital that should appear in the menu.
/datum/genital_layering_panel/proc/eligible_genitals()
	return owner?.get_configurable_genitals() || list()

/datum/genital_layering_panel/ui_interact(mob/user, datum/tgui/ui)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "GenitalLayering", "Expose/Hide genitals")
		ui.open()

/datum/genital_layering_panel/ui_status(mob/user, datum/ui_state/state)
	// Self-service only, conscious only, and close if every genital vanished.
	if(QDELETED(owner) || user != owner || IS_UNCONSCIOUS_OR_CRIT(user) || !length(eligible_genitals()))
		return UI_CLOSE
	return UI_INTERACTIVE

/datum/genital_layering_panel/ui_close(mob/user)
	qdel(src)

/datum/genital_layering_panel/ui_static_data(mob/user)
	var/list/data = list()
	data["visibility_options"] = assoc_to_keys(/obj/item/organ/genital::visibility_options)
	data["layering_options"] = assoc_to_keys(/obj/item/organ/genital::layering_options)
	return data

/datum/genital_layering_panel/ui_data(mob/user)
	var/list/eligible = eligible_genitals()
	// Selected organ can be removed (surgery, config qdel) while the window is open.
	if(!(selected_organ in eligible))
		selected_organ = length(eligible) ? eligible[1] : null

	var/list/data = list()
	data["genitals"] = list()
	for(var/obj/item/organ/genital/genital as anything in eligible)
		data["genitals"] += list(genital.get_layering_ui_entry())
	data["selected"] = selected_organ ? REF(selected_organ) : null

	if(selected_organ)
		var/datum/bodypart_overlay/mutant/genital/overlay = selected_organ.bodypart_overlay
		data["visibility"] = genital_option_label(selected_organ.visibility_options, selected_organ.visibility_preference)
		data["layering"] = genital_option_label(selected_organ.layering_options, overlay.layer_mode)
		data["custom"] = (selected_organ.visibility_preference == GENITAL_CUSTOM)
	return data

/datum/genital_layering_panel/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return

	if(action == "select_organ")
		var/obj/item/organ/genital/organ = locate(params["ref"]) in eligible_genitals()
		if(!organ)
			return
		selected_organ = organ
		return TRUE // Pushes fresh ui_data; no body update needed for a tab switch.

	if(isnull(selected_organ))
		return

	switch(action)
		if("set_visibility")
			if(!selected_organ.apply_visibility_label(params["option"]))
				return
			ui.user.balloon_alert(ui.user, "[selected_organ.name] set to [LOWER_TEXT(params["option"])]")
			return TRUE
		if("set_layering")
			if(!selected_organ.apply_layering_label(params["option"]))
				return
			ui.user.balloon_alert(ui.user, "[selected_organ.name] layering set to [LOWER_TEXT(params["option"])]")
			return TRUE

GAME_VERB_DESC(/mob/living/carbon/human, toggle_genitals, "Expose/Hide genitals", "Change which genitals show through clothes and how they layer.", "IC")
	if(IS_UNCONSCIOUS_OR_CRIT(src))
		to_chat(usr, span_warning("You can't toggle genitals visibility right now..."))
		return

	if(isnull(genital_layering_panel))
		genital_layering_panel = new(src)

	if(isnull(genital_layering_panel.selected_organ)) //There is nothing to expose
		QDEL_NULL(genital_layering_panel)
		return

	genital_layering_panel.ui_interact(src)

GAME_VERB_DESC(/mob/living/carbon/human, toggle_arousal, "Toggle Arousal", "Allows you to toggle how aroused your private parts are.", "IC")
	if(IS_UNCONSCIOUS_OR_CRIT(src))
		to_chat(usr, span_warning("You can't toggle arousal right now..."))
		return

	var/list/genital_list = list()
	for(var/obj/item/organ/genital/genital in organs)
		if(genital.aroused != AROUSAL_CANT)
			genital_list += genital

	if(!length(genital_list)) //There is nothing to modify.
		return

	var/obj/item/organ/genital/picked_organ = tgui_input_list(src, "Choose which genitalia to the change arousal of", "Expose/Hide genitals", genital_list)

	if(!picked_organ || !(picked_organ in organs))
		return

	var/list/gen_arous_trans = list(
		"Not aroused" = AROUSAL_NONE,
		"Partly aroused" = AROUSAL_PARTIAL,
		"Very aroused" = AROUSAL_FULL,
	)

	var/picked_arousal = tgui_input_list(src, "Choose arousal", "Toggle Arousal", gen_arous_trans)

	if(!picked_arousal || !picked_organ || !(picked_organ in organs))
		return

	picked_organ.aroused = gen_arous_trans[picked_arousal]
	picked_organ.update_sprite_suffix()
	balloon_alert(src, "set to [LOWER_TEXT(picked_arousal)]")
	update_body()
