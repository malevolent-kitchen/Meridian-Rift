/**
 * Shows characters to each player without the parts they hide (/datum/preference/toggle/character_overlay), and with bellies
 * no larger than they want to see (/datum/preference/numeric/erp_belly_maxsize).
 *
 * A body with parts that someone near it hides gets a look (/datum/character_look): an image drawn in its place, for
 * those players alone. Players who hide the same of its parts share one. Everyone else sees the body itself. A belly is
 * drawn beside the body (/datum/character_look/belly), for the players near it who see any.
 *
 * What draws a part is found by its name (part_names). An overlay's name is part of its appearance, so it's kept through
 * every copy, group and plane change.
 *
 * A body's component (/datum/component/character_visibility) queues it when it draws something new, and the queue is
 * done before the tick's changes are sent (flush()), so a hidden part never shows for a moment. Anything else that
 * changes how a body looks is noticed here, by comparing its appearance every tick. A camera that moves or shows more says so
 * (/datum/character_viewer). One that shows less may not, so they're also read here: every tick for a player who hides
 * something, and twice a second for one who only sees bellies.
 */
SUBSYSTEM_DEF(character_visibility)
	name = "Character Visibility"
	// in ticks
	wait = 1
	ss_flags = SS_TICKER | SS_NO_INIT
	runlevels = RUNLEVEL_LOBBY | RUNLEVELS_DEFAULT
	can_fire = FALSE
	/// Every player who hides something or sees bellies.
	var/list/datum/character_viewer/viewers = list()
	/// The cells holding a body, by key (cell_of()).
	var/alist/cells = alist()
	/// The bodies that such a player could see and might be shown another way.
	var/list/datum/component/character_visibility/watched = list()
	/// The bodies to bring up to date before this tick ends.
	var/list/datum/component/character_visibility/queue = list()
	/// Whether flush() is about to run.
	var/flush_due = FALSE
	/// What hides an overlay, by its name: HIDE_DRAWN_* bits, any one of which is enough.
	var/alist/part_names = alist(
		DRAWN_PENIS_NAME = HIDE_DRAWN_PENIS,
		DRAWN_TESTICLES_NAME = HIDE_DRAWN_TESTICLES,
		DRAWN_VAGINA_NAME = HIDE_DRAWN_VAGINA,
		DRAWN_BREASTS_NAME = HIDE_DRAWN_BREASTS,
		DRAWN_BUTT_NAME = HIDE_DRAWN_BUTT,
		DRAWN_ANUS_NAME = HIDE_DRAWN_ANUS,
		BULGE_CLOTH_NAME = HIDE_DRAWN_BULGES,
		BULGE_PENIS_NAME = HIDE_DRAWN_PENIS | HIDE_DRAWN_BULGES,
		BULGE_TESTICLES_NAME = HIDE_DRAWN_TESTICLES | HIDE_DRAWN_BULGES,
	)
	/// The sprites cut for a bulge: cut icon -> list(its icon before, its icon state before) (register_cut()).
	var/list/whole_sprites = list()

/// Takes everything over from the subsystem it replaces.
/datum/controller/subsystem/character_visibility/Recover()
	viewers = SScharacter_visibility.viewers
	cells = SScharacter_visibility.cells
	watched = SScharacter_visibility.watched
	queue = SScharacter_visibility.queue
	whole_sprites = SScharacter_visibility.whole_sprites
	can_fire = length(viewers) > 0

/// Refuses admin edits of what the looks are kept by. A list replaced would leave images on players' screens for good.
/datum/controller/subsystem/character_visibility/vv_edit_var(var_name, var_value)
	var/static/list/banned_edits = list(
		NAMEOF_STATIC(src, viewers),
		NAMEOF_STATIC(src, cells),
		NAMEOF_STATIC(src, watched),
		NAMEOF_STATIC(src, queue),
		NAMEOF_STATIC(src, part_names),
		NAMEOF_STATIC(src, whole_sprites),
	)
	if(var_name in banned_edits)
		return FALSE
	return ..()

/datum/controller/subsystem/character_visibility/stat_entry(msg)
	msg = "V:[length(viewers)]|C:[length(cells)]|B:[length(watched)]"
	return ..()

/datum/controller/subsystem/character_visibility/fire(resumed)
	flush_due = TRUE
	var/read_all = !(times_fired % 10)
	for(var/datum/character_viewer/viewer as anything in viewers)
		if(read_all || (viewer.choices & HIDE_DRAWN_ALL))
			viewer.check_camera()
	for(var/datum/component/character_visibility/character as anything in watched)
		var/atom/movable/body = character.parent
		if(!character.queued && character.seen != body.appearance)
			character.queued = TRUE
			queue += character
	flush()

/// Brings every queued body up to date, then puts back on top the disguises their new looks were drawn over.
/datum/controller/subsystem/character_visibility/proc/flush()
	flush_due = FALSE
	var/list/datum/component/character_visibility/bodies = queue
	if(!length(bodies))
		return
	queue = list()
	for(var/datum/component/character_visibility/character as anything in bodies)
		character.update()
	for(var/datum/character_viewer/viewer as anything in viewers)
		if(viewer.new_looks)
			viewer.raise_disguises()

/**
 * Queues a body for flush(). That runs once everything running now is done, before the tick's changes are sent.
 *
 * Arguments:
 * - character: The body's component, which only queues itself once (queue_update()).
 */
/datum/controller/subsystem/character_visibility/proc/queue_body(datum/component/character_visibility/character)
	queue += character
	if(flush_due)
		return
	flush_due = TRUE
	spawn(0)
		flush()

/**
 * Reads again how a player sees characters, and shows them that way. A new mob needs it too, as Login() clears the client's
 * images.
 */
/datum/controller/subsystem/character_visibility/proc/refresh_viewer(client/client)
	if(!istype(client))
		return
	var/previous = client.character_viewer?.choices
	QDEL_NULL(client.character_viewer)
	var/choices = client.prefs?.character_choices()
	if(choices)
		client.character_viewer = new(choices, client.images, client)
	refresh_stripped_images(client)
	if(client.loot_panel?.source_turf && ((previous ^ choices) & HIDE_DRAWN_ALL))
		client.loot_panel.refresh_character_icons()

/// Pending pictures already use the new choices. Keep the panel's other icons and search objects intact.
/datum/lootpanel/proc/refresh_character_icons()
	var/changed = FALSE
	for(var/datum/search_object/entry as anything in contents)
		if(!entry.icon || entry.icon_state)
			continue
		// A portal device can unlink and lose its component while the panel still has its old picture.
		if(!entry.item?.GetComponent(/datum/component/character_visibility) && !istype(entry.item, /obj/item/clothing/sextoy/portal_fleshlight))
			continue
		entry.icon = null
		to_image |= entry
		changed = TRUE
	if(changed)
		queue_update()

/// Returns something as a player sees it, to make a picture of: a copy with the overlays of its look, or the thing itself.
/datum/controller/subsystem/character_visibility/proc/as_seen_by(client/client, atom/thing)
	var/hidden = client.character_viewer?.choices & HIDE_DRAWN_ALL
	var/datum/component/character_visibility/character = hidden && thing.GetComponent(/datum/component/character_visibility)
	if(!character)
		return thing
	// Icon generation can run before the next flush, or after the camera has moved away and took the look with it.
	character.queue_update()
	flush()
	var/datum/character_look/look = character.looks[hidden & character.drawn_parts]
	var/list/overlays = look ? look.overlays : strip_overlays(thing.overlays, hidden, character.read_clean_stains(hidden))
	if(!overlays)
		return thing
	var/mutable_appearance/seen = new(thing)
	seen.overlays = overlays
	return seen

/// Returns the z-level that stands for every level stacked with this turf's: the bottom one.
/datum/controller/subsystem/character_visibility/proc/deck_of(turf/place)
	var/list/stack = SSmapping.get_connected_levels(place)
	return length(stack) ? stack[length(stack)] : place.z

/**
 * Returns the cell something is in, which it makes if there's none. What's inside something else is in a cell of its
 * own, for the whole deck. A screen object is on no deck. Anything else that's nowhere has no cell.
 */
/datum/controller/subsystem/character_visibility/proc/cell_of(atom/movable/body)
	RETURN_TYPE(/datum/character_cell)
	var/turf/place = get_turf(body)
	if(!place && !istype(body, /atom/movable/screen))
		return null
	var/deck = place ? deck_of(place) : CHARACTER_DECK_NONE
	var/in_open = place && body.loc == place
	var/column = in_open ? CHARACTER_CELL(place.x) : 0
	var/row = in_open ? CHARACTER_CELL(place.y) : 0
	var/key = CHARACTER_CELL_KEY(deck, column, row)
	return cells[key] || new /datum/character_cell(key, deck, column, row)
