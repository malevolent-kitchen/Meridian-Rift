/// How many cut sprites can be made whole again. The oldest are forgotten first.
#define WHOLE_SPRITES_KEPT 1024

/// Each cut sprite as it was before: list(its icon, its icon state, its name).
/datum/bulge_bounded_cache/whole_sprites
	limit = WHOLE_SPRITES_KEPT

/// Returns the name an organ's overlays carry (DRAWN_*_NAME), so a player can hide them. Null if no player can.
/proc/drawn_part_name(organ_slot)
	var/static/alist/names = alist(
		ORGAN_SLOT_PENIS = DRAWN_PENIS_NAME,
		ORGAN_SLOT_SHEATH = DRAWN_PENIS_NAME,
		ORGAN_SLOT_TESTICLES = DRAWN_TESTICLES_NAME,
		ORGAN_SLOT_VAGINA = DRAWN_VAGINA_NAME,
		ORGAN_SLOT_BREASTS = DRAWN_BREASTS_NAME,
		ORGAN_SLOT_BUTT = DRAWN_BUTT_NAME,
		ORGAN_SLOT_ANUS = DRAWN_ANUS_NAME,
	)
	return names[organ_slot]

/// Returns the name for a sprite about to be cut for a bulge. Players who hide the bulge get the whole sprite back by it.
/datum/controller/subsystem/character_visibility/proc/cut_name(image/sprite)
	. = "cut from [ref(sprite.icon)]|[sprite.icon_state]|[sprite.name]"
	whole_sprites.store_value(., list(sprite.icon, sprite.icon_state, sprite.name))

/**
 * Returns the choices that change an overlay, or anything drawn in it, as HIDE_DRAWN_* bits.
 *
 * Arguments:
 * - overlay: The overlay.
 * - residue: The icons that hold climax residue (climax_icons()), or null.
 */
/datum/controller/subsystem/character_visibility/proc/parts_in(image/overlay, list/residue)
	. = NONE
	var/name = overlay.name
	if(name)
		. |= part_names[name] || (whole_sprites.fetch(name) ? HIDES_BULGE : NONE)
	var/icon = residue && overlay.icon
	if(icon && !isnull(residue[icon]))
		. |= HIDE_DRAWN_CLIMAX
	for(var/child in overlay.overlays)
		. |= parts_in(child, residue)
	for(var/child in overlay.underlays)
		. |= parts_in(child, residue)

/**
 * Returns an overlay without what some choices hide. A sprite cut for a hidden bulge is whole again, and a stain with
 * other dirt in it keeps that dirt.
 *
 * Arguments:
 * - overlay: The overlay.
 * - hidden: The choices, as HIDE_DRAWN_* bits.
 * - residue: The icons that hold climax residue (climax_icons()), or null.
 *
 * Returns:
 * - The same overlay: They change nothing in it.
 * - null: Nothing is left of it.
 */
/datum/controller/subsystem/character_visibility/proc/strip_overlay(image/overlay, hidden, list/residue)
	var/name = overlay.name
	if(name && (part_names[name] & hidden))
		return null
	var/mutable_appearance/stripped
	var/icon = overlay.icon
	var/list/whole = name && (hidden & HIDES_BULGE) && whole_sprites.fetch(name)
	if(whole)
		stripped = new(overlay)
		stripped.name = whole[3]
		// a glow's mask is named after its sprite, but draws none itself
		if(icon)
			icon = whole[1]
			stripped.icon = icon
			stripped.icon_state = whole[2]
	if(icon && (hidden & HIDE_DRAWN_CLIMAX))
		var/clean = residue?[icon]
		if(clean)
			stripped ||= new(overlay)
			stripped.icon = clean
		else if(!isnull(clean))
			return null
	var/list/overlays = strip_overlays(overlay.overlays, hidden, residue)
	if(overlays)
		stripped ||= new(overlay)
		stripped.overlays.Cut()
		stripped.overlays += overlays
	var/list/underlays = strip_overlays(overlay.underlays, hidden, residue)
	if(underlays)
		stripped ||= new(overlay)
		stripped.underlays.Cut()
		stripped.underlays += underlays
	if(!stripped)
		return overlay
	if(!stripped.icon && !stripped.maptext && !stripped.render_source && !length(stripped.overlays) && !length(stripped.underlays))
		return null
	return stripped.appearance

/// Returns a list of overlays without what some choices hide (strip_overlay()), or null if they change none of them.
/datum/controller/subsystem/character_visibility/proc/strip_overlays(list/overlays, hidden, list/residue)
	var/list/stripped
	for(var/index in length(overlays) to 1 step -1)
		var/overlay = overlays[index]
		var/left = strip_overlay(overlay, hidden, residue)
		if(left == overlay)
			continue
		stripped ||= overlays.Copy()
		if(left)
			stripped[index] = left
		else
			stripped.Cut(index, index + 1)
	return stripped

#undef WHOLE_SPRITES_KEPT
