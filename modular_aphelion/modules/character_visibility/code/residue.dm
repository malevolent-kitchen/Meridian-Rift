/datum/dirt_masks
	/// Whether climax residue is baked into them.
	var/has_climax = FALSE
	/// What they were made from, if other dirt is baked in with it. Null once a bake without the residue was started.
	var/datum/dirt_mask_request/mixed_request
	/// The bake without the residue, once a player who hides it needs one.
	var/datum/dirt_drawing/without_climax

/// Notes whether climax residue is baked in, and what the masks were made from if it isn't alone.
/datum/dirt_masks/proc/note_climax(datum/dirt_mask_request/request)
	for(var/datum/dirt_splat/splat as anything in request.splats)
		if(splat.material != DIRT_MATERIAL_MESS)
			continue
		has_climax = TRUE
		if(request.blood || dirt_holds_deposits(request.splats))
			mixed_request = request
		return

/// Returns the same request without its climax residue.
/datum/dirt_mask_request/proc/without_climax()
	RETURN_TYPE(/datum/dirt_mask_request)
	var/list/datum/dirt_splat/kept = list()
	for(var/datum/dirt_splat/splat as anything in splats)
		if(splat.material != DIRT_MATERIAL_MESS)
			kept += splat
	return new /datum/dirt_mask_request(kind, zone_sources, surface_kind, kept, parts, part_source, shape_source, cover, clip, cut, surface_layer, facings, side, painted, deposit_surface, deposit_parts, blood, rows)

/**
 * Adds the masks' icons that hold climax residue to a list, each with what it draws without it.
 *
 * Arguments:
 * - body: The person they're drawn on. SSdirt tells it when a bake it asked for here is done (DIRT_REDRAW_VIEWS).
 * - icons: list(icon = the icon without the residue, or FALSE for none or one still being made), added to.
 */
/datum/dirt_masks/proc/climax_icons(mob/living/carbon/human/body, list/icons)
	if(!has_climax)
		return
	if(mixed_request)
		without_climax = new
		without_climax.start(mixed_request.without_climax(), null)
		mixed_request = null
	var/datum/dirt_masks/clean = without_climax?.current(body, DIRT_REDRAW_VIEWS)
	if(baked)
		icons[baked] = clean?.baked || FALSE
	for(var/zone, limb_icon in baked_by_limb)
		if(limb_icon)
			icons[limb_icon] = clean?.baked_by_limb[zone] || FALSE
	for(var/layer_index, layer_icon in baked_by_layer)
		if(layer_icon)
			icons[layer_icon] = clean?.baked_by_layer[layer_index] || FALSE

/**
 * Returns the icons drawn on this person that hold climax residue, on their skin, parts and clothes, as list(icon =
 * the icon without the residue, or FALSE for none or one still being made). Null if there are none.
 */
/mob/living/carbon/human/proc/climax_icons()
	RETURN_TYPE(/list)
	var/list/icons = list()
	var/obj/item/organ/genital/penis/penis = organs_slot[ORGAN_SLOT_PENIS]
	var/datum/bodypart_overlay/mutant/genital/penis/bulge = penis?.bodypart_overlay
	if(!istype(bulge) || !bulge.bulge_key)
		bulge = null
	for(var/datum/component/dirtiness/carrier as anything in dirt_carriers(src))
		carrier.skin?.masks?.climax_icons(src, icons)
		carrier.cloth?.masks?.climax_icons(src, icons)
		carrier.taur_cloth?.masks?.climax_icons(src, icons)
		for(var/slot, value in carrier.part_drawings)
			var/datum/dirt_drawing/drawing = value
			drawing.masks?.climax_icons(src, icons)
			drawing.wag?.masks?.climax_icons(src, icons)
		for(var/key, value in carrier.underclothes_drawings)
			var/datum/dirt_drawing/drawing = value
			drawing.masks?.climax_icons(src, icons)
			if(bulge && drawing.masks?.has_climax && carrier.underclothes_overlay?.dirt_bulge_piece(src, bulge) == key)
				add_clipped_climax_icon(icons, drawing.masks.baked, bulge)
		if(!bulge || carrier.parent != w_uniform || !carrier.cloth?.masks?.has_climax)
			continue
		var/stain = carrier.cloth.masks.baked
		var/cut_stain = stain && bulge.bulge_uniform_cut && bulge_cut_sprite(stain, "", bulge.bulge_uniform_cut)
		if(cut_stain)
			icons[cut_stain] = (icons[stain] && bulge_cut_sprite(icons[stain], "", bulge.bulge_uniform_cut)) || FALSE
		if(length(bulge.bulge_over))
			add_clipped_climax_icon(icons, stain, bulge)
	return length(icons) ? icons : null

/// Adds the copy of a garment's stain that a bulge draws over its own cloth.
/mob/living/carbon/human/proc/add_clipped_climax_icon(list/icons, stain, datum/bodypart_overlay/mutant/genital/penis/bulge)
	var/clipped = stain && bulge_clipped_icon(stain, "", bulge.bulge_template)
	if(clipped)
		icons[clipped] = (icons[stain] && bulge_clipped_icon(icons[stain], "", bulge.bulge_template)) || FALSE

/// The bake of a person's dirt without their climax residue is done. Whatever draws them for players who hide it uses it.
/datum/controller/subsystem/character_visibility/proc/on_residue_changed(mob/living/carbon/human/person)
	for(var/datum/component/character_visibility/character as anything in watched)
		if(character.person == person)
			character.on_residue_changed()
