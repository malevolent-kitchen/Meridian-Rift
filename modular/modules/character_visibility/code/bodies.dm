/**
 * Shows a body without the parts players hide, to those players alone. Every person has it, and so does whatever draws a
 * copy of one: a portal relay, a portal device, the examine panel. Adding it again asks for an update.
 */
/datum/component/character_visibility
	dupe_mode = COMPONENT_DUPE_UNIQUE_PASSARGS
	/// Whose stains it draws: its own, or those of the person it draws a copy of.
	var/mob/living/carbon/human/person
	/// The cell it's in, or null while it's nowhere.
	var/datum/character_cell/cell
	/// Whether a player it might be shown to another way could see it, so it's kept up to date.
	var/watched = FALSE
	/// Whether it waits for SScharacter_visibility.flush().
	var/queued = FALSE
	/// Whether the players who need a look may have changed.
	var/regroup = FALSE
	/// Its appearance at the last update.
	var/seen
	/// The same without its overlays and direction. The looks only copy the rest again once this changed (match()).
	var/frame
	/// Whether something draws it in itself, at the last update: a cryo tube, or a closet seen from inside.
	var/held = FALSE
	/// Its invisibility at the last update.
	var/invisibility = 0
	/// Its overlays at the last update.
	var/list/drawn = list()
	/// Those of them a choice changes: overlay -> HIDE_DRAWN_* bits, and the parts it draws in the open (IN_THE_OPEN()).
	var/list/hideable = list()
	/// Every choice that changes one of them, as HIDE_DRAWN_* bits.
	var/drawn_parts = NONE
	/// What's left of those overlays, once it was needed: HIDE_DRAWN_* bits -> list(overlay = what's left, or FALSE).
	var/alist/leftovers = alist()
	/// Its looks: HIDE_DRAWN_* bits -> /datum/character_look.
	var/alist/looks = alist()
	/// The belly drawn on it. Null for none.
	var/obj/item/belly_function/belly
	/// That belly as players see it: what they hide of the body, and its size for them (BELLY_CHOICE()) -> /datum/character_look/belly.
	var/alist/bellies = alist()
	/// The stain icons a choice changes -> HIDE_DRAWN_* bits (drawn_stains()). Null if there are none.
	var/list/stains
	/// A panel or portal can outlive the stains its picture was taken with.
	var/datum/copied_stains/snapshot
	/// Whether `stains` and `clean_stains` are up to date.
	var/stains_read = FALSE
	/// What choices leave of them, once it was needed: HIDE_DRAWN_* bits -> list(icon = another, or FALSE for nothing).
	var/alist/clean_stains = alist()

/datum/component/character_visibility/Initialize(mob/living/carbon/human/person)
	if(!ismovable(parent))
		return COMPONENT_INCOMPATIBLE
	set_person(person || parent)

/datum/component/character_visibility/InheritComponent(datum/component/added, original, mob/living/carbon/human/person)
	if(person || snapshot)
		snapshot = null
		stains_read = FALSE
		set_person(person)
	queue_update()

/datum/component/character_visibility/RegisterWithParent()
	RegisterSignals(parent, list(COMSIG_MOVABLE_MOVED, COMSIG_MOVABLE_Z_CHANGED), PROC_REF(on_moved))
	set_cell(SScharacter_visibility.cell_of(parent))

/datum/component/character_visibility/UnregisterFromParent()
	UnregisterSignal(parent, list(COMSIG_MOVABLE_MOVED, COMSIG_MOVABLE_Z_CHANGED))
	set_cell(null)

/datum/component/character_visibility/Destroy(force)
	set_person(null)
	belly = null
	return ..()

/// Sets whose stains it draws. Only people have any that a choice changes.
/datum/component/character_visibility/proc/set_person(mob/living/carbon/human/new_person)
	if(ishuman(new_person) && new_person != parent)
		snapshot = new(new_person)
	if(person == new_person)
		return
	if(person)
		if(watched)
			UnregisterSignal(person, COMSIG_HUMAN_DRAWN_STAINS_CHANGED)
		if(person != parent)
			UnregisterSignal(person, COMSIG_QDELETING)
	person = ishuman(new_person) ? new_person : null
	if(person)
		if(watched)
			RegisterSignal(person, COMSIG_HUMAN_DRAWN_STAINS_CHANGED, PROC_REF(on_stains_changed))
		if(person != parent)
			RegisterSignal(person, COMSIG_QDELETING, PROC_REF(on_person_deleted))

/datum/component/character_visibility/proc/on_person_deleted()
	SIGNAL_HANDLER
	set_person(null)

/// Follows the body into another cell. Most steps stay in one.
/datum/component/character_visibility/proc/on_moved(atom/movable/source, atom/old_loc)
	SIGNAL_HANDLER
	if(same_character_cell(old_loc, source.loc))
		return
	set_cell(SScharacter_visibility.cell_of(source))
	queue_update() // another level draws it on other planes

/datum/component/character_visibility/proc/set_cell(datum/character_cell/new_cell)
	if(cell == new_cell)
		return
	cell?.remove_body(src)
	cell = new_cell
	if(cell)
		cell.bodies += src
	on_viewers_changed()

/// Draws this belly on the body, or none. Players see it up to the largest size they chose.
/datum/component/character_visibility/proc/set_belly(obj/item/belly_function/new_belly)
	belly = new_belly
	on_viewers_changed()

/// Starts or stops keeping the body up to date, by whether it might be shown another way to a player who could see its cell now.
/datum/component/character_visibility/proc/on_viewers_changed()
	if(!(cell?.choices & (belly ? ALL : HIDE_DRAWN_ALL)))
		stop_watching()
		return
	if(!watched)
		watched = TRUE
		SScharacter_visibility.watched += src
		if(person)
			RegisterSignal(person, COMSIG_HUMAN_DRAWN_STAINS_CHANGED, PROC_REF(on_stains_changed))
		if(ishuman(parent))
			RegisterSignal(parent, COMSIG_MOB_SIGHT_CHANGE, PROC_REF(on_sight_changed))
		RegisterSignals(parent, list(COMSIG_CARBON_APPLY_OVERLAY, COMSIG_CARBON_REMOVE_OVERLAY, COMSIG_ATOM_RECALCULATE_INVISIBILITY), PROC_REF(queue_update))
	regroup = TRUE
	queue_update()

/// Takes every image back. What they were made from is kept: most bodies draw the same when a player comes back.
/datum/component/character_visibility/proc/stop_watching()
	if(!watched)
		return
	watched = FALSE
	queued = FALSE
	SScharacter_visibility.watched -= src
	if(person)
		UnregisterSignal(person, COMSIG_HUMAN_DRAWN_STAINS_CHANGED)
	UnregisterSignal(parent, list(COMSIG_CARBON_APPLY_OVERLAY, COMSIG_CARBON_REMOVE_OVERLAY, COMSIG_ATOM_RECALCULATE_INVISIBILITY, COMSIG_MOB_SIGHT_CHANGE))
	looks = hand_out(looks, alist())
	bellies = hand_out(bellies, alist())
	seen = null
	frame = null
	stains_read = FALSE // nothing says when they change now

/// Asks for an update before this tick ends.
/datum/component/character_visibility/proc/queue_update()
	SIGNAL_HANDLER
	if(queued || !watched)
		return
	queued = TRUE
	SScharacter_visibility.queue_body(src)

/// A cloak can change whether the wearer sees themself without changing their invisibility.
/datum/component/character_visibility/proc/on_sight_changed(mob/source, sight, old_sight)
	SIGNAL_HANDLER
	if(source.invisibility && ((sight ^ old_sight) & SEE_SELF))
		on_viewers_changed()

/// What a player sees in place of the person's stains or lifted cloth has changed.
/datum/component/character_visibility/proc/on_stains_changed()
	SIGNAL_HANDLER
	stains_read = FALSE
	queue_update()

/// Returns what some choices leave of the person's stains: list(icon = another, or FALSE for nothing), or null for no stains.
/datum/component/character_visibility/proc/stains_without(hidden)
	RETURN_TYPE(/list)
	if(!stains)
		return null
	if(!clean_stains[hidden])
		clean_stains[hidden] = read_clean_stains(hidden)
	return clean_stains[hidden]

/// Reads the body again, and brings its looks, its belly and who sees them up to date.
/datum/component/character_visibility/proc/update()
	var/static/image/copy = new
	if(!queued)
		return
	queued = FALSE
	var/atom/movable/body = parent
	var/current = body.appearance
	var/changed = seen != current
	seen = current
	var/redrawn = (changed || !stains_read) && read_overlays(body)
	if(regroup || invisibility != body.invisibility)
		hand_out_looks(body)
	if(length(looks))
		var/old_frame = frame
		if(changed || !frame)
			copy.appearance = seen
			copy.overlays.Cut()
			copy.dir = SOUTH
			frame = copy.appearance
		var/was_held = held
		held = length(body.vis_locs) > 0
		var/reframed = frame != old_frame || held != was_held
		for(var/hidden, value in looks)
			var/datum/character_look/look = value
			if(redrawn || !look.overlays)
				look.overlays ||= overlays_without(hidden)
				look.image.overlays = look.overlays
			if(reframed && old_frame) // else they're all new
				look.match(body)
		redrawn ||= reframed
	else
		frame = null
	if(length(bellies))
		belly.draw_bellies(bellies, looks, drawn, redrawn)
	else if(redrawn && belly)
		belly.inset_cache = null

/**
 * Reads the body's overlays, and the stains on them. Only new overlays are looked through, as most redraws draw the same
 * ones again. The looks follow what came and went, unless a choice changes some of it: then their overlays are dropped, to
 * be worked out again.
 *
 * Returns:
 * - TRUE/FALSE: Whether what the looks draw may have changed.
 */
/datum/component/character_visibility/proc/read_overlays(atom/movable/body)
	var/list/now_drawn = body.overlays.Copy()
	. = !(drawn ~= now_drawn)
	var/old_parts = drawn_parts
	var/list/gone
	var/list/added
	var/can_follow = FALSE
	if(.)
		gone = drawn - now_drawn
		var/list/stayed = drawn - gone
		added = now_drawn.Copy(length(stayed) + 1)
		can_follow = (stayed + added) ~= now_drawn
		if(!can_follow) // the new ones aren't the last ones
			added = now_drawn - drawn
	if(!stains_read || may_hold_stains(added))
		var/list/now_stains = snapshot ? snapshot.icons : person?.drawn_stains()
		if(!(now_stains ~= stains)) // any overlay may draw one of them
			stains = now_stains
			clean_stains = alist()
			hideable = list()
			leftovers = alist()
			gone = null
			added = now_drawn
			can_follow = FALSE
			. = TRUE
		else if(!stains_read)
			for(var/hidden, value in clean_stains)
				var/list/now_clean = read_clean_stains(hidden)
				if(now_clean ~= value)
					continue
				clean_stains[hidden] = now_clean
				leftovers -= hidden
				can_follow = FALSE
				. = TRUE
		stains_read = TRUE
	if(!.)
		return
	for(var/overlay in gone)
		if(!hideable[overlay])
			continue
		can_follow = FALSE
		// one of two alike may be left
		if(now_drawn.Find(overlay))
			continue
		hideable -= overlay
		for(var/hidden, value in leftovers)
			var/list/kept = value
			kept -= overlay
	for(var/overlay in added)
		var/parts = SScharacter_visibility.parts_in(overlay, stains)
		if(parts)
			can_follow = FALSE
			hideable[overlay] = parts
	drawn = now_drawn
	for(var/hidden, value in looks)
		var/datum/character_look/look = value
		if(!can_follow)
			look.overlays = null
			continue
		look.overlays -= gone
		look.overlays += added
		for(var/overlay in gone)
			// if one alike is left, it's not known which of them went
			if(look.overlays.Find(overlay))
				look.overlays = null
				break
	if(can_follow)
		return
	drawn_parts = NONE
	for(var/overlay, parts in hideable)
		drawn_parts |= parts & HIDE_DRAWN_ALL
	if(drawn_parts != old_parts)
		regroup = TRUE

/// A copy uses the same mask requests even after the person changes or washes.
/datum/component/character_visibility/proc/read_clean_stains(hidden)
	RETURN_TYPE(/list)
	if(snapshot)
		return snapshot.without(person, hidden)
	return person?.drawn_stains(hidden) || list()

/// Returns whether some of these overlays may hold stains that weren't read yet. A stain's icon is made while the game runs, so
/// it's in no file.
/datum/component/character_visibility/proc/may_hold_stains(list/overlays)
	for(var/image/overlay as anything in overlays)
		var/icon = overlay.icon
		if(icon && !"[icon]" && isnull(stains?[icon]))
			return TRUE
		if((length(overlay.overlays) && may_hold_stains(overlay.overlays)) || (length(overlay.underlays) && may_hold_stains(overlay.underlays)))
			return TRUE
	return FALSE

/// Returns the body's overlays, in order, without what these choices hide (HIDE_DRAWN_* bits). The bars that stand in for it
/// come first.
/datum/component/character_visibility/proc/overlays_without(hidden)
	RETURN_TYPE(/list)
	var/list/kept = drawn.Copy()
	var/list/clean = stains_without(hidden)
	var/list/known = leftovers[hidden]
	if(!known)
		known = list()
		leftovers[hidden] = known
	for(var/overlay, parts in hideable)
		if(!(parts & hidden))
			continue
		var/left = known[overlay]
		if(isnull(left))
			left = SScharacter_visibility.strip_overlay(overlay, hidden, clean) || FALSE
			known[overlay] = left
		var/index = kept.Find(overlay)
		while(index)
			if(left)
				kept[index] = left
				index++
			else
				kept.Cut(index, index + 1)
			index = kept.Find(overlay, index)
	return censor_bars(hidden) + kept

/// Gives each player who can see the body the look and the belly their choices need, and takes back what they don't need any more.
/datum/component/character_visibility/proc/hand_out_looks(atom/movable/body)
	regroup = FALSE
	invisibility = body.invisibility
	var/alist/wanted = alist()
	var/alist/wanted_bellies = alist()
	for(var/choices, value in cell.viewers)
		var/parts = choices & drawn_parts
		var/size = belly ? min(CHOSEN_BELLY(choices), belly.last_size) : 0
		if(!parts && !size)
			continue
		var/list/alike = value
		// an image shows whether or not its body can be seen
		if(invisibility)
			alike = list()
			for(var/datum/character_viewer/viewer as anything in value)
				if(viewer.can_see(body))
					alike += viewer
		if(parts)
			wanted[parts] ||= list()
			wanted[parts] += alike
		if(size)
			var/key = parts | BELLY_CHOICE(size)
			wanted_bellies[key] ||= list()
			wanted_bellies[key] += alike
	looks = hand_out(looks, wanted, /datum/character_look)
	bellies = hand_out(bellies, wanted_bellies, /datum/character_look/belly)
	for(var/parts, value in leftovers)
		if(!looks[parts])
			leftovers -= parts
	for(var/parts, value in clean_stains)
		if(!looks[parts])
			clean_stains -= parts

/**
 * Gives players images of the body, and takes back the ones nobody wants any more.
 *
 * Arguments:
 * - given: What they have: a key -> /datum/character_look.
 * - wanted: What they should have: a key -> a list of /datum/character_viewer.
 * - look_type: The type to make for a key that's new.
 *
 * Returns:
 * - What they have now, as in given.
 */
/datum/component/character_visibility/proc/hand_out(alist/given, alist/wanted, look_type)
	RETURN_TYPE(/alist)
	var/alist/kept = alist()
	for(var/key, value in given)
		var/datum/character_look/look = value
		look.show_only_to(wanted[key] || list())
		wanted -= key
		if(length(look.viewers))
			kept[key] = look
	for(var/key, value in wanted)
		if(!length(value))
			continue
		var/datum/character_look/look = new look_type(parent)
		look.show_only_to(value)
		kept[key] = look
	return kept

/**
 * What some players see in place of a body: an override image without the parts they all hide. The body hands its place
 * on to it, and if it's kept apart, its colour, opacity, size, turn and animations. match() copies the rest.
 */
/datum/character_look
	/// The image drawn in the body's place. A belly has none.
	var/image/image
	/// What it draws, or null while that has to be worked out.
	var/list/overlays
	/// Every image these players get.
	var/list/image/images
	/// The players who see it.
	var/list/datum/character_viewer/viewers = list()

/datum/character_look/New(atom/movable/body)
	image = image(loc = body)
	image.override = TRUE
	image.mouse_drag_pointer = body.mouse_drag_pointer
	image.mouse_drop_zone = body.mouse_drop_zone
	match(body)
	images = list(image)

/// Shows it to these players, and to nobody else.
/datum/character_look/proc/show_only_to(list/datum/character_viewer/new_viewers)
	for(var/datum/character_viewer/viewer as anything in viewers - new_viewers)
		viewer.images -= images
	for(var/datum/character_viewer/viewer as anything in new_viewers - viewers)
		viewer.images += images
		if(image)
			LAZYSET(viewer.new_looks, image.loc, image)
	viewers = new_viewers
	if(!length(viewers))
		for(var/image/shown as anything in images)
			shown.loc = null

/// Copies what a body doesn't hand on to an image. What holds a body masks it, and that doesn't reach an image kept apart.
/datum/character_look/proc/match(atom/movable/body)
	var/held = length(body.vis_locs)
	image.appearance_flags = held ? body.appearance_flags : body.appearance_flags | KEEP_APART
	image.color = held ? body.color : null
	image.alpha = held ? body.alpha : 255
	image.transform = held ? body.transform : null
	image.layer = body.layer
	image.icon = body.icon
	image.icon_state = body.icon_state
	image.underlays = body.underlays
	image.filters = body.filters
	image.blend_mode = body.blend_mode
	image.mouse_opacity = body.mouse_opacity
	image.render_source = body.render_source
	image.render_target = body.render_target
	image.maptext = body.maptext
	image.maptext_x = body.maptext_x
	image.maptext_y = body.maptext_y
	image.maptext_width = body.maptext_width
	image.maptext_height = body.maptext_height
