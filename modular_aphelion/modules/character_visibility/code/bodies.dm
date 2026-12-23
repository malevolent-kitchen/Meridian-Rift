/**
 * Shows a body without the parts players hide, to those players alone. Every person has it, and so does whatever draws a
 * copy of one: a portal relay, a portal device, the examine panel. Adding it again asks for an update.
 */
/datum/component/character_visibility
	dupe_mode = COMPONENT_DUPE_UNIQUE_PASSARGS
	/// Whose climax residue it draws: its own, or that of the person it draws a copy of.
	var/mob/living/carbon/human/person
	/// The cell it's in, or null while it's nowhere.
	var/datum/character_cell/cell
	/// Whether a player who hides something could see it, so it's kept up to date.
	var/watched = FALSE
	/// Whether it waits for SScharacter_visibility.flush().
	var/queued = FALSE
	/// Whether the players who need a look may have changed.
	var/regroup = FALSE
	/// Its appearance at the last update.
	var/seen
	/// Its invisibility at the last update.
	var/invisibility = 0
	/// Its overlays at the last update.
	var/list/drawn = list()
	/// Those of them a choice changes: overlay -> HIDE_DRAWN_* bits.
	var/list/hideable = list()
	/// Every choice that changes one of them, as HIDE_DRAWN_* bits.
	var/drawn_parts = NONE
	/// What's left of those overlays, once it was needed: HIDE_DRAWN_* bits -> list(overlay = what's left, or FALSE).
	var/alist/leftovers = alist()
	/// Its looks: HIDE_DRAWN_* bits -> /datum/character_look.
	var/alist/looks = alist()
	/// The icons that hold climax residue -> each without it, or FALSE (climax_icons()). Null if there are none, or while
	/// nobody near hides it.
	var/list/residue
	/// Whether `residue` was read for the overlays drawn now.
	var/residue_read = FALSE

/datum/component/character_visibility/Initialize(mob/living/carbon/human/person)
	if(!ismovable(parent))
		return COMPONENT_INCOMPATIBLE
	set_person(person || parent)

/datum/component/character_visibility/InheritComponent(datum/component/added, original, mob/living/carbon/human/person)
	if(person)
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
	return ..()

/// Sets whose climax residue it draws. Only people have any.
/datum/component/character_visibility/proc/set_person(mob/living/carbon/human/new_person)
	if(person == new_person)
		return
	if(person && person != parent)
		UnregisterSignal(person, COMSIG_QDELETING)
	person = ishuman(new_person) ? new_person : null
	if(person && person != parent)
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

/// Starts or stops keeping the body up to date, by whether a player who hides something could see its cell now.
/datum/component/character_visibility/proc/on_viewers_changed()
	if(!cell?.hidden)
		stop_watching()
		return
	if(!watched)
		watched = TRUE
		SScharacter_visibility.watched += src
		RegisterSignals(parent, list(COMSIG_CARBON_APPLY_OVERLAY, COMSIG_CARBON_REMOVE_OVERLAY, COMSIG_ATOM_RECALCULATE_INVISIBILITY), PROC_REF(queue_update))
	regroup = TRUE
	queue_update()

/// Takes every look back, and lets go of what they were made from.
/datum/component/character_visibility/proc/stop_watching()
	if(!watched)
		return
	watched = FALSE
	queued = FALSE
	SScharacter_visibility.watched -= src
	UnregisterSignal(parent, list(COMSIG_CARBON_APPLY_OVERLAY, COMSIG_CARBON_REMOVE_OVERLAY, COMSIG_ATOM_RECALCULATE_INVISIBILITY))
	for(var/hidden, value in looks)
		var/datum/character_look/look = value
		look.show_only_to(list())
	looks = alist()
	forget_overlays()
	seen = null
	residue = null
	residue_read = FALSE

/// Lets go of what its overlays were read as, so the next update reads them all.
/datum/component/character_visibility/proc/forget_overlays()
	drawn = list()
	hideable = list()
	drawn_parts = NONE
	leftovers = alist()

/// Asks for an update before this tick ends.
/datum/component/character_visibility/proc/queue_update()
	SIGNAL_HANDLER
	if(queued || !watched)
		return
	queued = TRUE
	SScharacter_visibility.queue_body(src)

/// The bake of the person's dirt without their climax residue is done, or was dropped.
/datum/component/character_visibility/proc/on_residue_changed()
	residue_read = FALSE
	queue_update()

/// Reads the body again, and brings its looks and who sees them up to date.
/datum/component/character_visibility/proc/update()
	if(!queued)
		return
	queued = FALSE
	var/atom/movable/body = parent
	seen = body.appearance
	var/redrawn = read_overlays(body)
	if(regroup || invisibility != body.invisibility)
		hand_out_looks(body)
	for(var/hidden, value in looks)
		var/datum/character_look/look = value
		if(redrawn || !look.drawn)
			look.image.overlays = overlays_without(hidden)
			look.drawn = TRUE
		look.match(body)
	if(redrawn && body.alternate_appearances)
		redraw_bellies(body)

/**
 * Reads the body's overlays, and the climax residue on them if someone near hides it. Only new overlays are looked
 * through, as most redraws draw the same ones again.
 *
 * Returns:
 * - TRUE/FALSE: Whether what the looks draw may have changed.
 */
/datum/component/character_visibility/proc/read_overlays(atom/movable/body)
	. = !(drawn ~= body.overlays)
	var/old_parts = drawn_parts
	if(!(cell.hidden & HIDE_DRAWN_CLIMAX))
		residue_read = residue_read && !.
	else if(. || !residue_read)
		residue_read = TRUE
		var/list/now_residue = person?.climax_icons()
		// a copy that wasn't drawn again still draws the icons its person had then
		if(person != parent && !.)
			for(var/icon, clean in residue)
				LAZYINITLIST(now_residue)
				now_residue[icon] ||= clean
		if(!(now_residue ~= residue))
			residue = now_residue
			forget_overlays()
			. = TRUE
	if(!.)
		return
	var/list/now_drawn = body.overlays.Copy()
	for(var/overlay in drawn - now_drawn)
		// one of two alike may be left
		if(!hideable[overlay] || now_drawn.Find(overlay))
			continue
		hideable -= overlay
		for(var/hidden, value in leftovers)
			var/list/kept = value
			kept -= overlay
	for(var/overlay in now_drawn - drawn)
		var/parts = SScharacter_visibility.parts_in(overlay, residue)
		if(parts)
			hideable[overlay] = parts
	drawn = now_drawn
	drawn_parts = NONE
	for(var/overlay, parts in hideable)
		drawn_parts |= parts
	if(drawn_parts != old_parts)
		regroup = TRUE

/// Returns the body's overlays, in order, without what these choices hide (HIDE_DRAWN_* bits).
/datum/component/character_visibility/proc/overlays_without(hidden)
	RETURN_TYPE(/list)
	var/list/kept = drawn.Copy()
	var/list/known = leftovers[hidden]
	if(!known)
		known = list()
		leftovers[hidden] = known
	for(var/overlay, parts in hideable)
		if(!(parts & hidden))
			continue
		var/left = known[overlay]
		if(isnull(left))
			left = SScharacter_visibility.strip_overlay(overlay, hidden, residue) || FALSE
			known[overlay] = left
		var/index = kept.Find(overlay)
		while(index)
			if(left)
				kept[index] = left
				index++
			else
				kept.Cut(index, index + 1)
			index = kept.Find(overlay, index)
	return kept

/// Gives each player who can see the body the look their choices need, and takes back the ones they don't need any more.
/datum/component/character_visibility/proc/hand_out_looks(atom/movable/body)
	regroup = FALSE
	invisibility = body.invisibility
	var/alist/wanted = alist()
	for(var/hidden, value in cell.viewers)
		var/parts = hidden & drawn_parts
		if(!parts)
			continue
		var/list/alike = value
		// an image shows whether or not its body can be seen
		if(invisibility)
			alike = list()
			for(var/datum/character_viewer/viewer as anything in value)
				if(viewer.see_invisible >= invisibility)
					alike += viewer
		wanted[parts] = (wanted[parts] || list()) + alike
	var/alist/kept = alist()
	for(var/parts, value in looks)
		var/datum/character_look/look = value
		look.show_only_to(wanted[parts] || list())
		wanted -= parts
		if(length(look.viewers))
			kept[parts] = look
		else
			leftovers -= parts
	for(var/parts, value in wanted)
		if(!length(value))
			continue
		var/datum/character_look/look = new(body)
		look.show_only_to(value)
		kept[parts] = look
	looks = kept

/**
 * What some players see in place of a body: an override image without the parts they all hide. The body hands its
 * colour, opacity, size, turn, place and animations on to it. match() copies the rest.
 */
/datum/character_look
	/// The image.
	var/image/image
	/// Whether its overlays were drawn yet.
	var/drawn = FALSE
	/// The players who see it.
	var/list/datum/character_viewer/viewers = list()

/datum/character_look/New(atom/movable/body)
	image = image(loc = body)
	image.override = TRUE
	image.mouse_drag_pointer = body.mouse_drag_pointer
	image.mouse_drop_zone = body.mouse_drop_zone

/// Shows it to these players, and to nobody else.
/datum/character_look/proc/show_only_to(list/datum/character_viewer/new_viewers)
	for(var/datum/character_viewer/viewer as anything in viewers - new_viewers)
		viewer.images -= image
	for(var/datum/character_viewer/viewer as anything in new_viewers - viewers)
		viewer.images += image
		LAZYSET(viewer.new_looks, image.loc, image)
	viewers = new_viewers
	if(!length(viewers))
		image.loc = null

/// Copies what a body doesn't hand on to an image. It only hands anything on to one with KEEP_APART.
/datum/character_look/proc/match(atom/movable/body)
	image.appearance_flags = body.appearance_flags | KEEP_APART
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
