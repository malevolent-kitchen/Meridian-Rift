/**
 * Custom paint on body parts: snouts, ears, horns, wings, genitals and the like.
 *
 * A part is drawn by its organ's /datum/bodypart_overlay/mutant, and that overlay holds its paint too. So the paint is
 * cut to the part's own art, hides whenever the part does, sits in the same limb image, and goes where the organ goes.
 */

/**
 * The part overlays that take paint, subtypes included, each to its marking zone, or null for one that takes none.
 * Tails move too much to paint, a synth screen is a picture already, and spread functional wings don't fit a canvas.
 */
/proc/custom_marking_part_types()
	RETURN_TYPE(/list)
	var/static/list/part_types = zebra_typecacheof(list(
		/datum/bodypart_overlay/mutant/snout = ORGAN_SLOT_EXTERNAL_SNOUT,
		/datum/bodypart_overlay/mutant/cat_ears = ORGAN_SLOT_EARS,
		/datum/bodypart_overlay/mutant/ears = ORGAN_SLOT_EARS,
		/datum/bodypart_overlay/mutant/horns = ORGAN_SLOT_EXTERNAL_HORNS,
		/datum/bodypart_overlay/mutant/frills = ORGAN_SLOT_EXTERNAL_FRILLS,
		/datum/bodypart_overlay/mutant/spines = ORGAN_SLOT_EXTERNAL_SPINES,
		/datum/bodypart_overlay/mutant/antennae = ORGAN_SLOT_EXTERNAL_ANTENNAE,
		/datum/bodypart_overlay/mutant/fluff = ORGAN_SLOT_EXTERNAL_FLUFF,
		/datum/bodypart_overlay/mutant/head_accessory = ORGAN_SLOT_EXTERNAL_HEAD_ACCESSORY,
		/datum/bodypart_overlay/mutant/neck_accessory = ORGAN_SLOT_EXTERNAL_NECK_ACCESSORY,
		/datum/bodypart_overlay/mutant/pod_hair = ORGAN_SLOT_EXTERNAL_POD_HAIR,
		/datum/bodypart_overlay/mutant/skrell_hair = ORGAN_SLOT_EXTERNAL_SKRELL_HAIR,
		/datum/bodypart_overlay/mutant/mushroom_cap = ORGAN_SLOT_EXTERNAL_CAP,
		/datum/bodypart_overlay/mutant/synth_antenna = ORGAN_SLOT_EXTERNAL_SYNTH_ANTENNA,
		/datum/bodypart_overlay/mutant/xenodorsal = ORGAN_SLOT_EXTERNAL_XENODORSAL,
		/datum/bodypart_overlay/mutant/xenohead = ORGAN_SLOT_EXTERNAL_XENOHEAD,
		/datum/bodypart_overlay/mutant/wings = ORGAN_SLOT_EXTERNAL_WINGS,
		/datum/bodypart_overlay/mutant/wings/functional = null,
		/datum/bodypart_overlay/mutant/genital/breasts = ORGAN_SLOT_BREASTS,
		/datum/bodypart_overlay/mutant/genital/penis = ORGAN_SLOT_PENIS,
		/datum/bodypart_overlay/mutant/genital/testicles = ORGAN_SLOT_TESTICLES,
		/datum/bodypart_overlay/mutant/genital/vagina = ORGAN_SLOT_VAGINA,
		/datum/bodypart_overlay/mutant/genital/butt = ORGAN_SLOT_BUTT,
	))
	return part_types

/// One drawing on a body part, and the icons of it cut to the part's art.
/datum/custom_part_paint
	/// Private copy of the drawing.
	var/list/drawing
	/// Full drawing identity, for skipping unchanged updates and for render keys.
	var/drawing_hash
	/// Pixel identity, shared by drawings that differ only in tint or glow.
	var/pixel_hash

/datum/custom_part_paint/New(list/drawing, drawing_hash)
	src.drawing = deep_copy_list(drawing)
	src.drawing_hash = drawing_hash
	pixel_hash = custom_sprite_pixel_hash(drawing)

/// What cut() makes of the paint over these images of the part, as text.
/datum/custom_part_paint/proc/cut_key(list/images)
	var/mutable_appearance/base = images[1]
	var/list/key = list("part-paint", pixel_hash, base.pixel_x + base.pixel_w, base.pixel_y + base.pixel_z)
	for(var/mutable_appearance/image as anything in images)
		if(image.icon)
			key += list(custom_sprite_icon_key(image.icon), image.icon_state)
	return jointext(key, "|")

/**
 * The paint cut to the art one layer of the part draws, in that art's own size. Art that moves keeps its frames, so the
 * paint's edge follows it.
 *
 * Arguments:
 * - images: The layer's images, all at the same offsets, as get_images() returns them. The first has an icon.
 * - key: Their cut_key().
 *
 * Returns an icon in the resource cache, or FALSE when none of the paint shows on this layer.
 */
/datum/custom_part_paint/proc/cut(list/images, key)
	// Bounded cache of cut paint, shared by every part that wears the same drawing on the same art.
	var/static/list/cuts = list()
	. = cuts[key]
	if(!isnull(.))
		return
	var/icon/shape
	for(var/mutable_appearance/image as anything in images)
		if(!image.icon)
			continue
		var/icon/art = icon(image.icon, image.icon_state)
		if(shape)
			shape.Blend(art, ICON_OVERLAY)
		else
			shape = art
	shape.MapColors(0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,1, 1,1,1,0)
	// Where the art's lower left pixel is on the drawing.
	var/mutable_appearance/base = images[1]
	var/left = 1 + base.pixel_x + base.pixel_w + (custom_sprite_width(drawing) - 32) / 2
	var/bottom = 1 + base.pixel_y + base.pixel_z
	var/icon/paint = icon(custom_sprite_paint_icon(drawing))
	paint.Crop(left, bottom, left + shape.Width() - 1, bottom + shape.Height() - 1)
	shape.Blend(paint, ICON_MULTIPLY)
	return custom_sprite_cache_put(cuts, key, shows_in(shape, left, bottom) ? fcopy_rsc(shape) : FALSE, 1024)

/// Whether a cut shows any of the paint in any frame. Only painted pixels are read, up to the first that shows.
/datum/custom_part_paint/proc/shows_in(icon/shape, left, bottom)
	var/width = custom_sprite_width(drawing)
	var/height = custom_sprite_height(drawing)
	var/shape_width = shape.Width()
	var/shape_height = shape.Height()
	var/frames = garment_frame_count(shape)
	for(var/direction, encoded in drawing["dirs"])
		var/grid = custom_sprite_decode_grid(encoded, length(drawing["palette"]), width * height)
		if(!grid)
			continue
		var/facing = text2num(direction)
		for(var/position = 1 + spantext(grid, "0"); position <= width * height; position += 1 + spantext(grid, "0", position + 1))
			var/x = (position - 1) % width + 2 - left
			var/y = height - round((position - 1) / width) + 1 - bottom
			if(x >= 1 && x <= shape_width && y >= 1 && y <= shape_height)
				for(var/frame in 1 to frames)
					if(shape.GetPixel(x, y, "", facing, frame))
						return TRUE
	return FALSE

/datum/bodypart_overlay/mutant
	/// Marking zone -> /datum/custom_part_paint, or null while the part carries no paint.
	var/list/custom_paint

/// The marking zone the part is painted as while it looks as it does now, or null when it takes no paint.
/datum/bodypart_overlay/mutant/proc/custom_marking_zone()
	return custom_marking_part_types()[type]

/// Every marking zone the part carries paint for, whichever of them shows now.
/datum/bodypart_overlay/mutant/proc/custom_marking_zones()
	var/zone = custom_marking_zone()
	return zone ? list(zone) : null

/// The paint the part shows as it looks now, or null.
/datum/bodypart_overlay/mutant/proc/shown_custom_paint()
	RETURN_TYPE(/datum/custom_part_paint)
	return custom_paint?[custom_marking_zone()]

/// What the part's paint adds to its render key, or null while it carries none.
/datum/bodypart_overlay/mutant/proc/custom_paint_key(obj/item/bodypart/limb)
	return custom_paint ? "paint=[shown_custom_paint()?.drawing_hash]|[limb?.markings_alpha]" : null

/**
 * Gives the part the paint of its own zones, and takes it off those without any.
 *
 * Arguments:
 * - drawings: Marking zone -> drawing.
 * - zones: The only zones to change, or null for all of the part's.
 *
 * Returns:
 * - TRUE/FALSE: TRUE when the paint changed. The caller redraws the body.
 */
/datum/bodypart_overlay/mutant/proc/set_custom_paint(list/drawings, list/zones)
	. = FALSE
	if(!custom_paint && !length(drawings))
		return
	for(var/zone in custom_marking_zones())
		if(zones && !(zone in zones))
			continue
		var/list/drawing = drawings?[zone]
		var/datum/custom_part_paint/worn = custom_paint?[zone]
		var/hash = custom_sprite_hash(drawing)
		if(drawing ? hash == worn?.drawing_hash : !worn)
			continue
		. = TRUE
		if(drawing)
			LAZYSET(custom_paint, zone, new /datum/custom_part_paint(drawing, hash))
		else
			LAZYREMOVE(custom_paint, zone)

/// A part that takes its look from its new owner's DNA takes its paint from there too. One moved over with its look keeps its own.
/datum/bodypart_overlay/mutant/on_mob_insert(obj/item/organ/parent, mob/living/carbon/receiver)
	var/imprints = imprint_on_next_insertion
	. = ..()
	if(imprints && !imprint_on_next_insertion)
		set_custom_paint(receiver.dna?.custom_limb_markings)

/// Whether any of the part's own art glows on this layer.
/datum/bodypart_overlay/mutant/proc/glows_on(layer_index)
	return (layer_index in sprite_datum.emissive_layers) || (TRUE in emissive_eligibility_by_color_index)

/**
 * Adds the paint one layer of the part shows, straight over that layer's images. A MOD suit's hardlight still covers
 * it. A husked part shows none.
 *
 * Arguments:
 * - output: The layer's overlays to their flags, which start with `images`.
 * - images: The layer's own images, as get_images() returns them.
 * - limb: The limb it's drawn on, or null.
 * - layer_index: The layer's EXTERNAL_* key.
 * - image_flags: The LIMB_OVERLAY_* flags of the part's images.
 */
/datum/bodypart_overlay/mutant/proc/add_custom_paint(list/output, list/images, obj/item/bodypart/limb, layer_index, image_flags)
	var/datum/custom_part_paint/paint = shown_custom_paint()
	var/mutable_appearance/base = length(images) ? images[1] : null
	if(!paint || !base?.icon || limb?.is_husked)
		return
	var/key = paint.cut_key(images)
	var/cut = paint.cut(images, key)
	if(!cut)
		return
	var/mutable_appearance/painted = mutable_appearance(cut, layer = base.layer, alpha = limb ? limb.markings_alpha : 255, appearance_flags = RESET_COLOR)
	painted.color = paint.drawing["tint"]
	painted.pixel_x = base.pixel_x
	painted.pixel_y = base.pixel_y
	painted.pixel_w = base.pixel_w
	painted.pixel_z = base.pixel_z
	// The hardlight comes last and has no icon of its own.
	var/mutable_appearance/top = images[length(images)]
	output.Insert(length(images) + (top.icon ? 1 : 0), painted)
	output[painted] = image_flags
	if(!limb)
		return
	var/list/masks = list()
	custom_sprite_append_mask(masks, cut, key, paint.drawing["emissive"], TRUE, painted, limb)
	// The part's own blocker already covers the paint, unless the part glows there instead.
	if(blocks_emissive != EMISSIVE_BLOCK_NONE && glows_on(layer_index))
		custom_sprite_append_mask(masks, cut, key, paint.drawing["emissive"], FALSE, painted, limb)
	for(var/mask in masks)
		output[mask] = LIMB_OVERLAY_META

/// Whether paint on the part would show now: it's drawn, and draws art of its own.
/datum/bodypart_overlay/mutant/proc/shows_custom_paint(obj/item/bodypart/limb, mob/living/carbon/human/body)
	return sprite_datum && sprite_datum.icon_state != SPRITE_ACCESSORY_NONE && can_draw_on_bodypart(limb, body)

/// get_all_overlays() as the part looks without paint.
/datum/bodypart_overlay/mutant/proc/unpainted_overlays(obj/item/bodypart/limb)
	RETURN_TYPE(/list)
	var/list/worn = custom_paint
	custom_paint = null
	. = get_all_overlays(limb)
	custom_paint = worn

/// The part's own images on a limb, without paint, glow, blockers, hardlight or dirt.
/datum/bodypart_overlay/mutant/proc/unpainted_images(obj/item/bodypart/limb)
	RETURN_TYPE(/list)
	. = list()
	for(var/mutable_appearance/image as anything in unpainted_overlays(limb))
		if(image.icon && PLANE_TO_TRUE(image.plane) != EMISSIVE_PLANE)
			. += image

/// The body's parts that take paint, each to its limb, in the order the body draws them, whether or not they show now.
/proc/custom_sprite_body_parts(mob/living/carbon/human/body)
	RETURN_TYPE(/list)
	. = list()
	for(var/zone in body.get_all_limbs())
		var/obj/item/bodypart/limb = body.get_bodypart(zone)
		for(var/datum/bodypart_overlay/mutant/part in limb?.bodypart_overlays)
			if(part.custom_marking_zone())
				.[part] = limb

/**
 * The images the body's paintable parts draw, each to the zone it's painted as, in the order the body draws those that
 * share a layer.
 *
 * Arguments:
 * - body: The body.
 * - zones: The marking zones to look for. A part shown as another zone, hidden or without art gives nothing.
 */
/proc/custom_sprite_part_images(mob/living/carbon/human/body, list/zones)
	RETURN_TYPE(/list)
	. = list()
	for(var/datum/bodypart_overlay/mutant/part, limb in custom_sprite_body_parts(body))
		var/zone = part.custom_marking_zone()
		if(!(zone in zones) || !part.shows_custom_paint(limb, body))
			continue
		for(var/image in part.unpainted_images(limb))
			.[image] = zone

/// What custom_sprite_part_images() draws, as text: every image's zone, art and place.
/proc/custom_sprite_part_images_key(list/images)
	var/list/key = list()
	for(var/image, zone in images)
		key += list(zone, custom_sprite_image_key(image))
	return jointext(key, "|")

/// Every part takes its paint from DNA, or only that of some zones. The caller redraws the body.
/mob/living/carbon/human/proc/sync_custom_part_paint(list/zones)
	for(var/datum/bodypart_overlay/mutant/part, _limb in custom_sprite_body_parts(src))
		part.set_custom_paint(dna.custom_limb_markings, zones)

/// Every marking zone the body has, shown now or not: its limbs, its taur body and all the zones of its parts.
/proc/custom_sprite_body_zones(mob/living/carbon/human/body)
	RETURN_TYPE(/list)
	. = custom_sprite_present_regions(body)
	for(var/datum/bodypart_overlay/mutant/part, _limb in custom_sprite_body_parts(body))
		. |= part.custom_marking_zones()

/// The organ slot a body part's zone is named after. Only a penis has two zones.
/proc/custom_marking_zone_slot(zone)
	return zone == CUSTOM_MARKING_ZONE_PENIS_ERECT ? ORGAN_SLOT_PENIS : zone

/// The organ a zone's paint is on: the taur body, or the body part painted as that zone. Null for a limb, and for what the body lacks.
/proc/custom_sprite_zone_organ(mob/living/carbon/human/body, zone)
	RETURN_TYPE(/obj/item/organ)
	if(zone == CUSTOM_MARKING_ZONE_TAUR)
		return body.get_organ_slot(ORGAN_SLOT_EXTERNAL_TAUR)
	if(!custom_marking_part_zone(zone))
		return null
	var/obj/item/organ/organ = body.get_organ_slot(custom_marking_zone_slot(zone))
	if(zone in organ?.bodypart_overlay?.custom_marking_zones())
		return organ
	// Most species' ears sit in a slot of their own, beside the pair that hears.
	return zone == ORGAN_SLOT_EARS ? body.get_organ_slot(ORGAN_SLOT_EXTERNAL_EARS) : null

/**
 * Makes a preview body's visible organs look as those of the body it stands for do now, paint included. Surgery, burns or
 * growth may have changed them since its DNA. Tails keep what DNA gives them.
 *
 * Arguments:
 * - source: The body to follow.
 * - body: The preview body, which has its DNA.
 * - unseen: Genitals of `source` to leave undrawn, as HIDE_DRAWN_* bits. Those it doesn't show itself now always are.
 */
/proc/custom_sprite_copy_parts(mob/living/carbon/human/source, mob/living/carbon/human/body, unseen)
	var/list/slots = list()
	for(var/obj/item/organ/organ as anything in source.organs + body.organs)
		if(organ.bodypart_overlay && !istype(organ.bodypart_overlay, /datum/bodypart_overlay/mutant/tail))
			slots |= organ.slot
	for(var/slot in slots)
		var/obj/item/organ/original = source.get_organ_slot(slot)
		var/obj/item/organ/copy = body.get_organ_slot(slot)
		if(copy && copy.type != original?.type)
			copy.Remove(body, special = TRUE)
			qdel(copy)
			copy = null
		if(!original)
			continue
		copy ||= new original.type
		copy.copy_look(original)
		if(!copy.owner && !copy.Insert(body, special = TRUE)) // No genital goes in once the server has ERP off.
			qdel(copy)
			continue
		var/obj/item/organ/genital/genital = astype(copy, /obj/item/organ/genital)
		var/datum/bodypart_overlay/mutant/genital/shown = genital && original.bodypart_overlay
		if(shown && (custom_sprite_zone_unseen(slot, unseen) || !original.bodypart_owner || !shown.can_draw_on_bodypart(original.bodypart_owner, source) || !shown.dirt_draws_itself()))
			genital.visibility_preference = GENITAL_NEVER_SHOW

/// Makes this organ look on a body as another of its type does now, and keep that look when it's inserted.
/obj/item/organ/proc/copy_look(obj/item/organ/source)
	bodypart_overlay?.copy_look(source.bodypart_overlay)

/obj/item/organ/taur_body/copy_look(obj/item/organ/taur_body/source)
	..()
	hide_self = source.hide_self

/obj/item/organ/genital/copy_look(obj/item/organ/genital/source)
	..()
	genital_type = source.genital_type
	genital_size = source.genital_size
	max_sprite_size_affix = source.max_sprite_size_affix
	uses_skintones = source.uses_skintones
	uses_skin_color = source.uses_skin_color
	visibility_preference = source.visibility_preference
	aroused = source.aroused
	update_sprite_suffix()

/obj/item/organ/genital/breasts/copy_look(obj/item/organ/genital/breasts/source)
	..()
	pecs = source.pecs
	nippleless = source.nippleless

/// Makes the part look as another of its type does now, paint included, and keep that look when it's inserted.
/datum/bodypart_overlay/mutant/proc/copy_look(datum/bodypart_overlay/mutant/source)
	sprite_datum = source.sprite_datum
	set_layers(source.layers) // A restyled snout's can differ from its type's.
	feature_key = source.feature_key
	color_source = source.color_source
	draw_color = deep_copy_list(source.draw_color)
	dye_color = source.dye_color
	emissive_eligibility_by_color_index = LAZYCOPY(source.emissive_eligibility_by_color_index)
	custom_paint = LAZYCOPY(source.custom_paint)
	imprint_on_next_insertion = FALSE

/datum/bodypart_overlay/mutant/taur_body/copy_look(datum/bodypart_overlay/mutant/taur_body/source)
	..()
	can_lay_down = source.can_lay_down
	laying_down = source.laying_down
	laydown_offset = source.laydown_offset

/datum/bodypart_overlay/mutant/antennae/copy_look(datum/bodypart_overlay/mutant/antennae/source)
	..()
	burnt = source.burnt

/datum/bodypart_overlay/mutant/wings/moth/copy_look(datum/bodypart_overlay/mutant/wings/moth/source)
	..()
	burnt = source.burnt

/datum/bodypart_overlay/mutant/genital/copy_look(datum/bodypart_overlay/mutant/genital/source)
	..()
	layer_mode = source.layer_mode
	device_icon = source.device_icon
	device_state = source.device_state
	device_glows = source.device_glows
	hidden_by_device = source.hidden_by_device

/datum/bodypart_overlay/mutant/genital/penis/copy_look(datum/bodypart_overlay/mutant/genital/penis/source)
	..()
	shaft_datum = source.shaft_datum
	sheath_datum = source.sheath_datum

/// A worn device or a bulge's cloth draws in a genital's place, and neither takes its paint.
/datum/bodypart_overlay/mutant/genital/shows_custom_paint(obj/item/bodypart/limb, mob/living/carbon/human/body)
	return ..() && !device_state && dirt_draws_itself()

/// Dirt reads the bare anatomy through get_overlay(), and paint is no part of its shape.
/datum/bodypart_overlay/mutant/genital/add_custom_paint(list/output, list/images, obj/item/bodypart/limb, layer_index, image_flags)
	if(!dirt_bare)
		..()

/datum/bodypart_overlay/mutant/genital/penis
	/// Whether it draws its erect art, which has a drawing of its own.
	var/erect = FALSE

/datum/bodypart_overlay/mutant/genital/penis/custom_marking_zone()
	return erect ? CUSTOM_MARKING_ZONE_PENIS_ERECT : ..()

/datum/bodypart_overlay/mutant/genital/penis/custom_marking_zones()
	return list(ORGAN_SLOT_PENIS, CUSTOM_MARKING_ZONE_PENIS_ERECT)
