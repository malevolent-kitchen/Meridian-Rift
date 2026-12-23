/datum/dirt_masks
	/// The choices that change them, as HIDE_DRAWN_* bits: climax residue, the parts it lay on, a bulge clothing was cut for.
	var/shaped_by = NONE

/datum/dirt_drawing
	/// The last masks drawn that held no climax residue. A version without it draws them until its own are made.
	var/datum/dirt_masks/free_of_climax
	/// The same dirt without what players near hide: HIDE_DRAWN_* bits -> its /datum/dirt_drawing.
	var/alist/versions

/// Returns the choices that hide this part, as HIDE_DRAWN_* bits.
/datum/dirt_part_source/proc/hidden_by()
	return organ_slot ? SScharacter_visibility.part_names[drawn_part_name(organ_slot)] : NONE

/// Returns the parts that some choices leave (HIDE_DRAWN_* bits).
/proc/dirt_parts_without(list/parts, hidden)
	RETURN_TYPE(/list)
	. = list()
	for(var/datum/dirt_part_source/part as anything in parts)
		if(!(part.hidden_by() & hidden))
			. += part

/// Notes the choices that change them.
/datum/dirt_masks/proc/note_shape(datum/dirt_mask_request/request)
	for(var/datum/dirt_splat/splat as anything in request.splats)
		if(splat.material == DIRT_MATERIAL_MESS)
			shaped_by |= HIDE_DRAWN_CLIMAX
			break
	for(var/datum/dirt_part_source/part as anything in request.parts)
		shaped_by |= part.hidden_by()
	for(var/list/sprite as anything in request.read_sprites())
		if(SScharacter_visibility.whole_sprites[sprite[1]])
			shaped_by |= HIDES_CUTS
			break

/// Returns every icon these draw, each with the one other masks draw in its place, or null: list(icon = other icon).
/datum/dirt_masks/proc/icons(datum/dirt_masks/other)
	RETURN_TYPE(/list)
	. = list()
	if(baked)
		.[baked] = other?.baked
	for(var/zone, limb_icon in baked_by_limb)
		if(limb_icon)
			.[limb_icon] = other?.baked_by_limb[zone]
	for(var/layer_index, layer_icon in baked_by_layer)
		if(layer_icon)
			.[layer_icon] = other?.baked_by_layer[layer_index]
	// residue only leaves holes in these
	for(var/part_key, part_icon in baked_by_part)
		.[part_icon] = other?.baked_by_part?[part_key] || part_icon

/// Returns the same request without what some choices hide (HIDE_DRAWN_* bits), as if the body had none of it.
/datum/dirt_mask_request/proc/without(hidden)
	RETURN_TYPE(/datum/dirt_mask_request)
	var/list/datum/dirt_splat/kept = list()
	for(var/datum/dirt_splat/splat as anything in splats)
		if(!(hidden & HIDE_DRAWN_CLIMAX) || splat.material != DIRT_MATERIAL_MESS)
			kept += splat
	var/list/kept_parts = dirt_parts_without(dirt_surface_parts(parts, kept), hidden)
	var/list/kept_deposit_parts = dirt_parts_without(deposit_parts, hidden)
	var/list/whole_cover = SScharacter_visibility.without_cuts(cover, hidden)
	var/list/whole_clip = SScharacter_visibility.without_cuts(clip, hidden)
	var/list/whole_cut = SScharacter_visibility.without_cuts(cut, hidden)
	return new /datum/dirt_mask_request(kind, zone_sources, surface_kind, kept, kept_parts, part_source, shape_source, whole_cover, whole_clip, whole_cut, surface_layer, facings, side, painted, deposit_surface, kept_deposit_parts, blood, rows)

/**
 * Adds the icons drawn from this that some choices change to a list.
 *
 * Arguments:
 * - body: The person they're drawn on. SSdirt tells it when a bake it asked for here is done (DIRT_REDRAW_VIEWS).
 * - icons: list(icon = what's drawn instead, or FALSE for nothing or for one still being made), added to.
 * - hidden: The choices, as HIDE_DRAWN_* bits. If null, the list gets each icon with the choices that change it instead.
 */
/datum/dirt_drawing/proc/add_stains(mob/living/carbon/human/body, list/icons, hidden)
	if(!masks)
		return
	if(!(masks.shaped_by & HIDE_DRAWN_CLIMAX))
		free_of_climax = masks
	if(isnull(hidden))
		if(!masks.shaped_by)
			return
		for(var/icon in masks.icons())
			icons[icon] = masks.shaped_by
		if(wet)
			icons[wet] = masks.shaped_by
		return
	hidden &= masks.shaped_by
	if(!hidden)
		return
	if(hidden & HIDE_DRAWN_CLIMAX) // the parts only shape residue
		hidden &= HIDE_DRAWN_CLIMAX | HIDES_CUTS
	versions ||= alist()
	var/datum/dirt_drawing/version = versions[hidden]
	if(!version || ((hidden & HIDE_DRAWN_CLIMAX) && version.free_of_climax != free_of_climax))
		version = new
		if(hidden & HIDE_DRAWN_CLIMAX)
			version.masks = free_of_climax
			version.free_of_climax = free_of_climax
		versions[hidden] = version
	if(masks.key != version.parts_key)
		var/datum/dirt_mask_request/left = masks_request.without(hidden)
		var/empty = !length(left.splats) && !left.blood
		version.forget(empty)
		if(!empty)
			version.start(left)
		version.parts_key = masks.key
	var/datum/dirt_masks/clean = version.current(body, DIRT_REDRAW_VIEWS)
	if(!clean && !(hidden & HIDE_DRAWN_CLIMAX))
		return // a stain in the shape of a hidden part stays until its new one is made
	for(var/icon, other in masks.icons(clean))
		icons[icon] = other || FALSE
	if(wet)
		icons[wet] = version.current_wet(body, DIRT_REDRAW_VIEWS, wet_read[3]) || wet

/**
 * Returns the icons drawn on this person that some choices change, on their skin, parts and clothes, as
 * /datum/dirt_drawing/proc/add_stains() lists them. Null if there are none.
 *
 * Arguments:
 * - hidden: The choices, as HIDE_DRAWN_* bits, or null to get the choices that change each icon.
 */
/mob/living/carbon/human/proc/drawn_stains(hidden)
	RETURN_TYPE(/list)
	var/list/icons = list()
	var/obj/item/organ/genital/penis/penis = organs_slot[ORGAN_SLOT_PENIS]
	var/datum/bodypart_overlay/mutant/genital/penis/bulge = penis?.bodypart_overlay
	if(!istype(bulge) || !bulge.bulge_key || (hidden & HIDE_DRAWN_BULGES)) // without the bulge, nothing is cut for it
		bulge = null
	bulge?.add_closed_cover(icons, hidden)
	for(var/datum/component/dirtiness/carrier as anything in dirt_carriers(src))
		carrier.skin?.add_stains(src, icons, hidden)
		carrier.cloth?.add_stains(src, icons, hidden)
		carrier.taur_cloth?.add_stains(src, icons, hidden)
		for(var/slot, value in carrier.part_drawings)
			var/datum/dirt_drawing/drawing = value
			drawing.add_stains(src, icons, hidden)
			drawing.wag?.add_stains(src, icons, hidden)
		for(var/key, value in carrier.underclothes_drawings)
			var/datum/dirt_drawing/drawing = value
			drawing.add_stains(src, icons, hidden)
			if(bulge && drawing.masks?.shaped_by && carrier.underclothes_overlay?.dirt_bulge_piece(src, bulge) == key)
				bulge.add_stain_copy(icons, drawing.masks.baked, hidden)
		if(!bulge || !carrier.cloth?.masks?.shaped_by)
			continue
		var/datum/cut = carrier.parent == w_uniform ? bulge_fitted_cut(bulge.bulge_uniform_cut, bulge.bulge_uncut_icon, bulge.bulge_uncut_state) : null
		var/drawn_over = length(bulge.bulge_over) && carrier.parent.type == bulge.bulge_cover_type
		for(var/stain in list(carrier.cloth.masks.baked, carrier.cloth.wet))
			if(cut)
				bulge.add_stain_copy(icons, stain, hidden, cut)
			if(drawn_over)
				bulge.add_stain_copy(icons, stain, hidden)
	return length(icons) ? icons : null

/**
 * Adds the copy of a stain that's drawn for a bulge to a list of drawn_stains().
 *
 * Arguments:
 * - cut: What cuts the stain with its garment. Without one, it's the copy drawn over the bulge's own cloth.
 */
/datum/bodypart_overlay/mutant/genital/penis/proc/add_stain_copy(list/icons, stain, hidden, datum/cut)
	var/clean = stain && icons[stain]
	if(isnull(clean))
		return
	var/copy = cut ? bulge_cut_sprite(stain, "", cut) : bulge_clipped_icon(stain, "", bulge_template)
	if(!copy)
		return
	if(isnull(hidden))
		icons[copy] |= clean
		return
	if(clean)
		var/datum/bulge_print_template/closed = (hidden & HIDE_DRAWN_PENIS) && bulge_closed_shape()
		clean = (cut ? bulge_cut_sprite(clean, "", cut) : bulge_clipped_icon(clean, "", closed || bulge_template)) || FALSE
	icons[copy] = clean

/**
 * Adds what a cover lifted by the penis draws to a list of drawn_stains(). Players who hide penises see its cloth closed
 * (bulge_closed_shape()). The list also gets its cut icon, by the name of the testicles that show through it (through_cut()).
 */
/datum/bodypart_overlay/mutant/genital/penis/proc/add_closed_cover(list/icons, hidden)
	if(!isnull(hidden) && !(hidden & HIDE_DRAWN_PENIS))
		return
	var/datum/bulge_print_template/closed = bulge_closed_shape()
	if(!closed || !bulge_template_masks(closed))
		return
	icons[BULGE_TESTICLES_NAME] = bulge_cut_icon
	var/list/cloth = list()
	if(bulge_patch)
		cloth[bulge_patch] = hidden && bulge_print_patch(bulge_uncut_icon, bulge_uncut_state, closed, bulge_cover_tint)
	else if(bulge_template)
		// The closed cloth can use shades the lifted hem didn't have. Replace the first shade with the whole set.
		var/first
		var/list/shades = list()
		for(var/kind in BULGE_KIND_CLOTH to BULGE_KIND_DEEP_SHADE)
			var/mask = bulge_template.masks[kind]
			if(mask)
				first ||= mask
				cloth[mask] = FALSE
			if(hidden && closed.masks[kind])
				shades[closed.masks[kind]] = bulge_palette[kind]
		if(hidden)
			cloth[first] = shades
		else
			icons[BULGE_CLOTH_NAME] = bulge_palette // the icons stay the same in another colour, but the list has to change
		cloth[bulge_template.mask_union] = closed.mask_union
	for(var/index in 2 to length(bulge_uncut_over))
		var/image/over = bulge_uncut_over[index]
		var/clipped = bulge_clipped_icon(over.icon, over.icon_state, bulge_template)
		if(clipped)
			cloth[clipped] = hidden && bulge_clipped_icon(over.icon, over.icon_state, closed)
	for(var/icon, other in cloth)
		icons[icon] = isnull(hidden) ? HIDE_DRAWN_PENIS : (other || FALSE)

/// What some player sees in place of a person's stains or lifted cloth has changed: its bake is done, or it has another
/// shape. Whatever draws the person for that player uses it.
/datum/controller/subsystem/character_visibility/proc/on_stains_changed(mob/living/carbon/human/person)
	for(var/datum/component/character_visibility/character as anything in watched)
		if(character.person == person)
			character.on_stains_changed()
