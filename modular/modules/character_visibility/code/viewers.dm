/// The widest view, in tiles, that the cells around a camera cover.
#define WIDEST_CELL_VIEW 21
/// How far those cells cover a view that's shifted, by peering or a scope, in pixels.
#define FARTHEST_CELL_SHIFT (8 * ICON_SIZE_ALL)
#define CAMERA_PAST_CELLS(player) (abs(player.pixel_x) > FARTHEST_CELL_SHIFT || abs(player.pixel_y) > FARTHEST_CELL_SHIFT)

/client
	/// How this player sees characters, and where they look. Null if they hide nothing and see no bellies.
	var/datum/character_viewer/character_viewer
	/// A lowered scope slides back over 0.2 seconds, even if a preference change replaces the viewer.
	COOLDOWN_DECLARE(character_view_shifted)

/// A player who hides something on characters or sees bellies, and where they look.
/datum/character_viewer
	/// What they hide, as HIDE_DRAWN_* bits, and the largest belly they see (BELLY_CHOICE()).
	var/choices
	/// The images only they see (/client/var/images).
	var/list/images
	/// The player.
	var/client/client
	/// What they look through, as last read.
	var/atom/eye
	/// Their view as last read.
	var/view
	/// Whether that view is wider than the cells around them.
	var/wide_view = FALSE
	/// Whether they see farther than those cells, so they get the whole deck.
	var/sees_deck = FALSE
	/// Whether they have a second map or an AI's camera windows open. Those can show any place, so they get every body.
	var/sees_all = FALSE
	/// How invisible a body they can see, as last read.
	var/see_invisible = 0
	/// The deck they look at (deck_of()). Null while they look at none.
	var/deck
	/// The column of cells they look from, or 0 for the whole deck.
	var/column = 0
	/// The row of cells they look from, or 0 for the whole deck.
	var/row = 0
	/// The cells they can see into.
	var/list/datum/character_cell/cells = list()
	/// The looks they were given since the last flush(): body -> its image.
	var/list/new_looks

/datum/character_viewer/New(choices, list/images, client/client)
	src.choices = choices
	src.images = images
	src.client = client
	SScharacter_visibility.viewers += src
	SScharacter_visibility.can_fire = TRUE
	if(!client)
		return
	RegisterSignals(client, list(COMSIG_CLIENT_SET_EYE, COMSIG_VIEW_SET), PROC_REF(check_camera))
	RegisterSignal(client, COMSIG_QDELETING, PROC_REF(on_client_deleted))
	check_camera()

/// Every look they had is taken back before this tick ends.
/datum/character_viewer/Destroy(force)
	SScharacter_visibility.viewers -= src
	SScharacter_visibility.can_fire = length(SScharacter_visibility.viewers) > 0
	sees_all = FALSE
	set_eye(null)
	client?.character_viewer = null
	client = null
	return ..()

/// Their images went with their client.
/datum/character_viewer/proc/on_client_deleted()
	SIGNAL_HANDLER
	images = list()
	qdel(src)

/// Reads the camera again. Called by what moves it or makes it show more, and from time to time by the subsystem for the rest.
/datum/character_viewer/proc/check_camera()
	SIGNAL_HANDLER
	var/client/player = client
	if(!player)
		return
	if(player.view != view)
		view = player.view
		var/list/size = getviewsize(view)
		wide_view = max(size[1], size[2]) > WIDEST_CELL_VIEW
	if(CAMERA_PAST_CELLS(player))
		COOLDOWN_START(player, character_view_shifted, 0.5 SECONDS)
	var/now_sees_deck = wide_view || !COOLDOWN_FINISHED(player, character_view_shifted)
	var/now_sees_all = length(player.screen_maps) > 0 || istype(player.eye, /obj/effect/landmark/ai_multicam_room)
	if(player.eye != eye || now_sees_deck != sees_deck || now_sees_all != sees_all)
		sees_deck = now_sees_deck
		sees_all = now_sees_all
		set_eye(player.eye)
	var/mob/body = player.mob
	if(!body || body.see_invisible == see_invisible)
		return
	see_invisible = body.see_invisible
	for(var/datum/character_cell/cell as anything in cells)
		for(var/datum/component/character_visibility/character as anything in cell.bodies)
			if(character.invisibility)
				character.on_viewers_changed()

/// Looks through something else, or through nothing.
/datum/character_viewer/proc/set_eye(atom/new_eye)
	if(ismovable(eye))
		UnregisterSignal(eye, list(COMSIG_MOVABLE_MOVED, COMSIG_MOVABLE_Z_CHANGED, COMSIG_QDELETING))
	eye = new_eye
	if(ismovable(eye))
		RegisterSignals(eye, list(COMSIG_MOVABLE_MOVED, COMSIG_MOVABLE_Z_CHANGED), PROC_REF(on_eye_moved))
		RegisterSignal(eye, COMSIG_QDELETING, PROC_REF(on_eye_deleted))
	find_place()

/// Follows the camera. Most steps stay in one cell.
/datum/character_viewer/proc/on_eye_moved(atom/movable/source, atom/old_loc)
	SIGNAL_HANDLER
	if(!same_character_cell(old_loc, source.loc))
		find_place()

/datum/character_viewer/proc/on_eye_deleted()
	SIGNAL_HANDLER
	set_eye(null)

/// Works out which cells they can see into, and goes in or out of the ones that changed.
/datum/character_viewer/proc/find_place()
	var/turf/place = get_turf(eye)
	var/in_open = place && !sees_deck && !sees_all && (eye == place || eye.loc == place)
	var/new_deck = sees_all ? CHARACTER_DECK_ANY : (place && SScharacter_visibility.deck_of(place))
	var/new_column = in_open ? CHARACTER_CELL(place.x) : 0
	var/new_row = in_open ? CHARACTER_CELL(place.y) : 0
	if(deck == new_deck && column == new_column && row == new_row)
		return
	deck = new_deck
	column = new_column
	row = new_row
	var/list/datum/character_cell/reached = list()
	if(column) // the cells around it, and the one for what's inside something
		reached += SScharacter_visibility.cells[CHARACTER_CELL_KEY(deck, 0, 0)]
		for(var/near_column in max(column - 1, 1) to column + 1)
			for(var/near_row in max(row - 1, 1) to row + 1)
				reached += SScharacter_visibility.cells[CHARACTER_CELL_KEY(deck, near_column, near_row)]
		list_clear_nulls(reached)
	else
		for(var/key, value in SScharacter_visibility.cells)
			var/datum/character_cell/cell = value
			if(cell.seen_by(src))
				reached += cell
	for(var/datum/character_cell/cell as anything in cells - reached)
		cell.remove_viewer(src)
	for(var/datum/character_cell/cell as anything in reached - cells)
		cell.add_viewer(src)
	cells = reached

/**
 * Puts other override images on the bodies they were just given looks for back on top: a disguise, a hallucination. BYOND
 * draws the one that was added last.
 */
/datum/character_viewer/proc/raise_disguises()
	var/list/disguises = list()
	for(var/image/other as anything in images)
		if(!other.override || !other.loc)
			continue
		var/image/look = new_looks[other.loc]
		if(look && look != other)
			disguises += other
	new_looks = null
	images -= disguises
	images += disguises

/// Returns whether a body isn't too invisible for them. Someone who's cloaked may still see themself.
/datum/character_viewer/proc/can_see(atom/movable/body)
	if(see_invisible >= body.invisibility)
		return TRUE
	var/mob/player = client?.mob
	return player == body && (player.sight & SEE_SELF)

/// A second map can show any place.
/client/register_map_obj(atom/movable/screen/screen_obj)
	. = ..()
	character_viewer?.check_camera()

/// A scope shifts the view farther than anything else.
/datum/component/scope/process(seconds_per_tick)
	. = ..()
	var/client/player = tracker?.owner.client
	if(player?.character_viewer)
		player.character_viewer.check_camera()
	else if(player && CAMERA_PAST_CELLS(player))
		COOLDOWN_START(player, character_view_shifted, 0.5 SECONDS)

/// An invisible body's look and belly come and go with this.
/mob/set_invis_see(new_sight)
	. = ..()
	client?.character_viewer?.check_camera()

/**
 * A square of the map, on every level of a deck, with the bodies in it and the players (/datum/character_viewer) who could
 * see them. A normal camera sees into its own cell and the ones around it.
 */
/datum/character_cell
	/// Its key in SScharacter_visibility.cells.
	var/key
	/// Its deck (deck_of()).
	var/deck
	/// Its column, or 0 for bodies inside something, which every camera on the deck may show.
	var/column
	/// Its row, or 0 for those.
	var/row
	/// The bodies in it.
	var/list/datum/component/character_visibility/bodies = list()
	/// The players: their choices -> a list of /datum/character_viewer.
	var/alist/viewers = alist()
	/// The choices of all of them, bit by bit. The bits of the bellies only say whether anyone sees any.
	var/choices = NONE

/datum/character_cell/New(key, deck, column, row)
	src.key = key
	src.deck = deck
	src.column = column
	src.row = row
	SScharacter_visibility.cells[key] = src
	for(var/datum/character_viewer/viewer as anything in SScharacter_visibility.viewers)
		if(!seen_by(viewer))
			continue
		viewer.cells += src
		add_viewer(viewer)

/// Returns whether a player's camera may show what's in here.
/datum/character_cell/proc/seen_by(datum/character_viewer/viewer)
	if(viewer.deck == CHARACTER_DECK_ANY)
		return TRUE
	if(isnull(viewer.deck) || viewer.deck != deck)
		return FALSE
	return !column || !viewer.column || (abs(column - viewer.column) <= 1 && abs(row - viewer.row) <= 1)

/datum/character_cell/proc/add_viewer(datum/character_viewer/viewer)
	var/list/alike = viewers[viewer.choices]
	if(alike)
		alike += viewer
	else
		viewers[viewer.choices] = list(viewer)
		choices |= viewer.choices
	tell_bodies(viewer)

/datum/character_cell/proc/remove_viewer(datum/character_viewer/viewer)
	var/list/alike = viewers[viewer.choices]
	alike -= viewer
	if(!length(alike))
		viewers -= viewer.choices
		choices = NONE
		for(var/their_choices, others in viewers)
			choices |= their_choices
	tell_bodies(viewer)

/// Tells the bodies that a player came or went. One who hides nothing only matters to a body with a belly.
/datum/character_cell/proc/tell_bodies(datum/character_viewer/viewer)
	var/hides = viewer.choices & HIDE_DRAWN_ALL
	for(var/datum/component/character_visibility/character as anything in bodies)
		if(hides || character.belly)
			character.on_viewers_changed()

/// Takes a body out. An empty cell is dropped.
/datum/character_cell/proc/remove_body(datum/component/character_visibility/character)
	bodies -= character
	if(length(bodies))
		return
	SScharacter_visibility.cells -= key
	for(var/choices, alike in viewers)
		for(var/datum/character_viewer/viewer as anything in alike)
			viewer.cells -= src

/// Returns whether two places are turfs in the same cell of the same level.
/proc/same_character_cell(turf/first, turf/second)
	return isturf(first) && isturf(second) && first.z == second.z && CHARACTER_CELL(first.x) == CHARACTER_CELL(second.x) && CHARACTER_CELL(first.y) == CHARACTER_CELL(second.y)

#undef WIDEST_CELL_VIEW
#undef FARTHEST_CELL_SHIFT
#undef CAMERA_PAST_CELLS
