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

/**
 * Registers a sprite that was cut for a bulge, and returns its icon. Players who hide penises or bulges get the whole sprite
 * back by it, so each cut gets an icon of its own, even if two leave the same pixels.
 *
 * Arguments:
 * - cut: The cut sprite, in state "".
 * - icon: The whole sprite's icon.
 * - icon_state: The whole sprite's icon state.
 */
/datum/controller/subsystem/character_visibility/proc/register_cut(icon/cut, icon, icon_state)
	cut.Insert(icon('icons/blanks/32x32.dmi', "nothing"), "cut [length(whole_sprites)]")
	. = bulge_register_icon(cut)
	whole_sprites[.] = list(icon, icon_state)

/// Returns sprites with the ones cut for a bulge whole again, if these choices hide it: list(list(icon, icon state, ...), ...).
/datum/controller/subsystem/character_visibility/proc/without_cuts(list/sprites, hidden)
	RETURN_TYPE(/list)
	if(!(hidden & HIDES_CUTS))
		return sprites
	. = list()
	for(var/list/sprite as anything in sprites)
		var/list/whole = whole_sprites[sprite[1]]
		. += list(whole ? whole.Copy(1, 3) + sprite.Copy(3) : sprite)

/**
 * Returns the icon of testicles behind a cut garment, or of what lies on them, kept to what shows of them, or FALSE for
 * nothing. Players who hide the penis get the garment whole, with these over it.
 *
 * Arguments:
 * - icon: The icon they're drawn in.
 * - icon_state: Its icon state.
 * - cut: The garment's cut icon.
 */
/datum/controller/subsystem/character_visibility/proc/through_cut(icon, icon_state, cut)
	var/list/whole = whole_sprites[cut]
	var/key = "[ref(icon)]|[icon_state]"
	if(isnull(whole[key]))
		var/icon/open = icon(cut, "")
		open.MapColors(0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,-1, 1,1,1,1)
		var/icon/shown = bulge_four_way(icon, icon_state, open)
		// Kept with its icon. Paint and stains are made while the game runs, and another could get the ref of one that's gone.
		whole[key] = list(icon, shown ? bulge_register_icon(shown) : FALSE)
	return whole[key][2]

/**
 * Returns the choices that change an overlay, or anything drawn in it, as HIDE_DRAWN_* bits, and the parts it draws in the
 * open (IN_THE_OPEN()).
 *
 * Arguments:
 * - overlay: The overlay.
 * - stains: The stain icons a choice changes: list(icon = HIDE_DRAWN_* bits) (drawn_stains()), or null.
 */
/datum/controller/subsystem/character_visibility/proc/parts_in(image/overlay, list/stains)
	. = NONE
	var/list/drawn = list(overlay)
	for(var/index = 1; index <= length(drawn); index++) // what's drawn in them is added as it goes
		var/image/part = drawn[index]
		var/name = part.name
		var/hidden_by = name && part_names[name]
		if(hidden_by)
			. |= hidden_by
			if(!(hidden_by & HIDE_DRAWN_BULGES))
				. |= IN_THE_OPEN(hidden_by)
		var/icon = part.icon
		if(icon)
			if(whole_sprites[icon])
				. |= HIDES_CUTS
			. |= stains?[icon]
		drawn += part.overlays
		drawn += part.underlays

/**
 * Returns an overlay without what some choices hide. A sprite cut for a hidden penis or bulge is whole again, and a stain
 * with other dirt in it keeps that dirt.
 *
 * Arguments:
 * - overlay: The overlay.
 * - hidden: The choices, as HIDE_DRAWN_* bits.
 * - clean_stains: Replacement icons, cloth masks with their colours, or FALSE for nothing (drawn_stains()).
 * - cut: The cut icon of the garment it shows through, if it's drawn in testicles behind one (through_cut()).
 *
 * Returns:
 * - The same overlay: They change nothing in it.
 * - null: Nothing is left of it.
 */
/datum/controller/subsystem/character_visibility/proc/strip_overlay(image/overlay, hidden, list/clean_stains, cut)
	var/name = overlay.name
	if(name && (part_names[name] & hidden))
		return null
	var/mutable_appearance/stripped
	var/icon = overlay.icon
	var/list/whole = icon && (hidden & HIDES_CUTS) && whole_sprites[icon]
	if(whole)
		stripped = new(overlay)
		icon = whole[1]
		stripped.icon = icon
		stripped.icon_state = whole[2]
	if(icon)
		var/clean = clean_stains?[icon]
		if(islist(clean))
			var/mutable_appearance/cloth = mutable_appearance(layer = overlay.layer)
			for(var/mask, tint in clean)
				var/mutable_appearance/shade = new(overlay)
				shade.icon = mask
				shade.color = tint
				cloth.overlays += shade
			return cloth.appearance
		if(clean)
			stripped ||= new(overlay)
			stripped.icon = clean
		else if(!isnull(clean))
			return null
	if(name == BULGE_TESTICLES_NAME)
		cut = clean_stains?[name]
		if(cut)
			stripped ||= new(overlay)
			stripped.layer += 2 * BULGE_BEHIND_COVER
	if(cut && icon)
		stripped ||= new(overlay)
		stripped.icon = through_cut(stripped.icon, stripped.icon_state, cut)
		stripped.icon_state = ""
	var/list/overlays = length(overlay.overlays) ? strip_overlays(overlay.overlays, hidden, clean_stains, cut) : null
	if(overlays)
		stripped ||= new(overlay)
		stripped.overlays = overlays
		var/image/first = length(overlays) ? overlays[1] : null
		if(first?.name == BULGE_TESTICLES_NAME) // sprites on one layer share a holder, which draws there
			stripped.layer = first.layer
	var/list/underlays = length(overlay.underlays) ? strip_overlays(overlay.underlays, hidden, clean_stains, cut) : null
	if(underlays)
		stripped ||= new(overlay)
		stripped.underlays = underlays
	if(!stripped)
		return overlay
	if(!stripped.icon && !stripped.maptext && !stripped.render_source && !length(stripped.overlays) && !length(stripped.underlays))
		return null
	return stripped.appearance

/// Returns a list of overlays without what some choices hide (strip_overlay()), or null if they change none of them.
/datum/controller/subsystem/character_visibility/proc/strip_overlays(list/overlays, hidden, list/clean_stains, cut)
	var/list/stripped
	for(var/index in length(overlays) to 1 step -1)
		var/overlay = overlays[index]
		var/left = strip_overlay(overlay, hidden, clean_stains, cut)
		if(left == overlay)
			continue
		stripped ||= overlays.Copy()
		if(left)
			stripped[index] = left
		else
			stripped.Cut(index, index + 1)
	return stripped
