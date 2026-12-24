/// A paired portal with a view onto its actual exit. A subtype decides when each mouth opens and closes.
/obj/effect/portal/wind_rift
	name = "wind rift"
	desc = "A seam of cold light. The air along its edge smells of somewhere else."
	icon = 'modular_aphelion/modules/vinde/icons/rift.dmi'
	icon_state = MAP_SWITCH("crack-mask", "crack")
	appearance_flags = KEEP_TOGETHER
	blocks_emissive = EMISSIVE_BLOCK_NONE
	light_color = "#62ff98"
	wibbles = FALSE
	density = FALSE
	/// The window shows local copies of visible objects at the exit.
	var/obj/effect/abstract/rift_view/window
	/// The outer edge takes its tint from the light of this rift.
	var/obj/effect/abstract/rift_strand/edge
	/// The inner edge stays bright when the outer edge changes color.
	var/obj/effect/abstract/rift_strand/core
	/// If this flag is true, the light streaks run into the seam instead of out of it.
	var/inward = FALSE
	/// A narrow rift blocks travel but keeps the exit view.
	var/narrow = FALSE
	/// The rift blocks travel until the animation for the width change ends.
	var/transitioning = FALSE
	/// This timer ends the width change and sets the density of the rift.
	var/transition_timer
	/// An open mouth may narrow again after this time in deciseconds.
	var/next_pulse = 0
	/// The last search counted this many clients within 12 tiles of this end.
	var/viewed = FALSE

/obj/effect/portal/wind_rift/Initialize(mapload, _lifespan, obj/effect/portal/_linked, automatic_link, turf/hard_target_override)
	. = ..()
	if(. == INITIALIZE_HINT_QDEL)
		return
	// The prototype's eye is 26px above the floor. Move the assembled group as one.
	transform = matrix(1, 0, -48, 0, 1, -22)
	if(hard_target)
		show_exit()
	else if(!window)
		sync_rift()

/// The mask and both passes of the contour use the same curve on every frame.
/// The pale core and drifting pinpricks stay bright under any rim tint.
/obj/effect/portal/wind_rift/proc/sync_rift()
	if(!edge)
		edge = new
		core = new
		vis_contents += list(edge, core)
	var/state = window && !narrow ? "rim" : "crack"
	if(transitioning)
		state = narrow ? "closing" : "opening"
	if(window)
		window.icon_state = "[state]-mask"
	edge.icon_state = state
	edge.color = light_color
	core.icon_state = "[state]-light"
	core.overlays = list(current_appearance())

/// The drifting streaks belong to the non-interactive light, outside the portal's click target.
/obj/effect/portal/wind_rift/proc/current_appearance()
	var/mutable_appearance/current = mutable_appearance('modular_aphelion/modules/vinde/icons/seep.dmi', "[inward ? "in" : "out"][window && !narrow ? "-wide" : ""]")
	current.color = inward ? "#ffd5a9" : "#b7ecff"
	current.pixel_x = 60
	current.pixel_y = 16
	return current

/obj/effect/portal/wind_rift/proc/cancel_transition()
	deltimer(transition_timer)
	transition_timer = null
	transitioning = FALSE

/obj/effect/portal/wind_rift/proc/change_width(close)
	cancel_transition()
	narrow = close
	transitioning = TRUE
	set_density(FALSE)
	sync_rift()
	transition_timer = addtimer(CALLBACK(src, PROC_REF(finish_transition)), 0.85 SECONDS, TIMER_STOPPABLE | TIMER_DELETE_ME)

/obj/effect/portal/wind_rift/proc/finish_transition()
	cancel_transition()
	set_density(window && !narrow)
	sync_rift()

/obj/effect/portal/wind_rift/teleport(atom/movable/moving, force = FALSE)
	if(!window || narrow || transitioning)
		return FALSE
	var/obj/effect/portal/wind_rift/other = linked
	if(istype(other) && (!other.window || other.narrow || other.transitioning))
		return FALSE
	. = ..()
	if(!. || !ismob(moving))
		return
	var/mob/traveler = moving
	if(traveler.client)
		var/image/arrival = image('modular_aphelion/modules/vinde/icons/crossing.dmi', get_turf(traveler), "arrival", ABOVE_MOB_LAYER)
		arrival.pixel_x = -160
		arrival.pixel_y = -134
		arrival.color = light_color
		arrival.transform = matrix() * 2
		arrival.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
		flick_overlay_global(arrival, list(traveler.client), 1.15 SECONDS)

/obj/effect/portal/wind_rift/link_portal(obj/effect/portal/newlink)
	. = ..()
	if(newlink)
		show_exit()
	else if(window)
		close_view()

/obj/effect/portal/wind_rift/proc/show_exit()
	var/turf/exit_turf = get_link_target_turf()
	if(!exit_turf || !isturf(loc))
		if(window)
			close_view()
		return
	if(!window)
		window = new
		icon_state = "clear"
		vis_contents += window
		if(narrow)
			sync_rift()
		else
			change_width(FALSE)
		START_PROCESSING(SSfastprocess, src)
	window.display(exit_turf)

/obj/effect/portal/wind_rift/proc/close_view()
	STOP_PROCESSING(SSfastprocess, src)
	cancel_transition()
	vis_contents -= window
	QDEL_NULL(window)
	if(!QDELETED(src))
		icon_state = "crack-mask"
		sync_rift()
	set_density(FALSE)

/obj/effect/portal/wind_rift/Destroy(force)
	QDEL_NULL(edge)
	QDEL_NULL(core)
	if(window)
		close_view()
	return ..()

/obj/effect/portal/wind_rift/process(seconds_per_tick)
	if(!isturf(loc))
		close_view()
		return
	viewed = length(SSspatial_grid.orthogonal_range_search(src, SPATIAL_GRID_CONTENTS_TYPE_CLIENTS, 12))
	if(viewed)
		show_exit()

/// Mutable overlays can already be on their last frame when attached. These
/// local layers restart their own playback whenever the aperture changes.
/obj/effect/abstract/rift_strand
	icon = 'modular_aphelion/modules/vinde/icons/rift.dmi'
	icon_state = "clear"
	// Inheriting the portal's ID would make the faint outer glow intercept clicks.
	vis_flags = VIS_INHERIT_PLANE | VIS_INHERIT_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	blocks_emissive = EMISSIVE_BLOCK_NONE

/// Like an openspace z_holder, the window carries a view of another location.
/// The exit may share a plane with the viewer or belong to a different z stack.
/// Project the visible appearances onto one local plane so the mask clips the whole scene.
/obj/effect/abstract/rift_view
	icon = 'modular_aphelion/modules/vinde/icons/rift.dmi'
	icon_state = "clear"
	appearance_flags = KEEP_TOGETHER
	vis_flags = VIS_INHERIT_PLANE | VIS_INHERIT_LAYER | VIS_INHERIT_ID | VIS_UNDERLAY
	// Route a click inside the opening to the local portal, even over a bare floor.
	mouse_opacity = MOUSE_OPACITY_ICON
	blocks_emissive = EMISSIVE_BLOCK_NONE
	/// The window compares positions and appearances with this frame to skip unnecessary updates.
	var/list/last_frame

/obj/effect/abstract/rift_view/Destroy(force)
	last_frame = null
	return ..()

/obj/effect/abstract/rift_view/proc/display(turf/center)
	var/list/scene = list()
	var/list/frame = list()
	for(var/atom/subject in view(1, center))
		if(subject.invisibility || !subject.alpha || subject.render_source || HAS_TRAIT(subject, TRAIT_INVISIBLE_TO_CAMERA))
			continue
		if(ismovable(subject))
			var/atom/movable/movable = subject
			if((movable.vis_flags & VIS_HIDE) || istype(movable, /obj/effect/portal) || istype(movable, /obj/effect/abstract))
				continue
		if(!subject.icon && !length(subject.overlays))
			continue
		scene += subject
		frame += list(subject.x - center.x, subject.y - center.y, subject.appearance)
	if(frame ~= last_frame)
		return FALSE
	last_frame = frame

	sortTim(scene, GLOBAL_PROC_REF(cmp_atom_layer_asc))
	var/list/layers = list()
	for(var/atom/subject as anything in scene)
		var/mutable_appearance/display = local_copy(subject.appearance, sort_worn = ismob(subject))
		if(!display)
			continue
		display.pixel_w += (subject.x - center.x) * ICON_SIZE_X + 48
		display.pixel_z += (subject.y - center.y) * ICON_SIZE_Y + 48
		layers += make_mutable_appearance_directional(display, subject.dir)
	// Composite first, then inset the scene into the animated silhouette.
	// A static alpha filter would let the floor stick out through a moving edge.
	var/mutable_appearance/picture = mutable_appearance(icon, "clear")
	picture.appearance_flags = KEEP_TOGETHER
	picture.blend_mode = BLEND_INSET_OVERLAY
	picture.transform = matrix() * (2 / 3)
	picture.overlays = layers
	overlays = list(picture)
	return TRUE

/// Remove lighting, HUD and render relays at every depth. A single KEEP_APART child
/// would otherwise draw outside the rim. Never modify the source's appearance.
/obj/effect/abstract/rift_view/proc/local_copy(source, sort_worn = FALSE)
	var/mutable_appearance/copy = new(source)
	switch(PLANE_TO_TRUE(copy.plane))
		if(FLOAT_PLANE, PLANE_SPACE, FLOOR_PLANE, WALL_PLANE, GAME_PLANE, ABOVE_GAME_PLANE, SEETHROUGH_PLANE)
			copy.plane = FLOAT_PLANE
		else
			return
	if(copy.render_source)
		return
	// Mobs can equip clothes before their body is rebuilt. Preserve the resulting draw order
	// before flattening their negative layers into the window's single masked scene.
	if(sort_worn && length(copy.overlays) > 1)
		copy.overlays = sortTim(copy.overlays.Copy(), GLOBAL_PROC_REF(cmp_atom_layer_asc))
	copy.layer = FLOAT_LAYER
	copy.appearance_flags &= ~KEEP_APART
	copy.render_target = null
	copy.vis_contents = null
	copy.filters = null
	for(var/list/parts as anything in list(copy.underlays, copy.overlays))
		for(var/i in length(parts) to 1 step -1)
			var/mutable_appearance/part = local_copy(parts[i])
			if(part)
				parts[i] = part
			else
				parts.Cut(i, i + 1)
	return copy
