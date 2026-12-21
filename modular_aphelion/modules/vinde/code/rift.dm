/// A paired portal with a view onto its actual exit. For mapped pairs give both ends the same rift_id.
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
	/// Two rifts on the map use the same ID to form a pair.
	var/rift_id
	/// The window shows local copies of visible objects at the exit.
	var/obj/effect/abstract/rift_view/window
	/// The outer edge takes its tint from the light of this rift.
	var/obj/effect/abstract/rift_strand/edge
	/// The inner edge stays bright when the outer edge changes color.
	var/obj/effect/abstract/rift_strand/core
	/// If this flag is true, this end draws air into the rift.
	var/inward = FALSE
	/// A narrow rift blocks travel but keeps the exit view.
	var/narrow = FALSE
	/// The rift blocks travel until the animation for the width change ends.
	var/transitioning = FALSE
	/// This timer starts the gust or gas transfer as the rift opens.
	var/vent_timer
	/// This timer ends the width change and sets the density of the rift.
	var/transition_timer
	/// Both ends share this mode. The exhaust controls the automatic pulses.
	var/rift_mode = "normal"
	/// The exhaust uses this time in deciseconds to start the next pulse or width change.
	var/next_pulse = 0
	/// Automatic gas transfer stops at this time in deciseconds.
	var/flow_until = 0
	/// This flag lets a rift on the map continue its visual cycle after gas transfer stops.
	var/ambient = FALSE
	/// A passive seam controls its own width, without manual controls or an opening blast.
	var/passive = FALSE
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
	if(rift_id && !linked && !hard_target)
		return INITIALIZE_HINT_LATELOAD

/// The grayscale crack and rim take the same tint as the light they cast.
/obj/effect/portal/wind_rift/proc/set_rift_tint(tint)
	set_light(l_color = tint)
	edge.color = light_color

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

/obj/effect/portal/wind_rift/examine(mob/user)
	. = ..()
	. += span_notice("The current flows [inward ? "into" : "out of"] the seam.")
	if(!passive && istype(linked, /obj/effect/portal/wind_rift))
		switch(rift_mode)
			if("leak")
				. += span_notice("A hairline crack leaks air but is too narrow for travel.")
			if("unstable")
				. += span_notice("The seam is unstable. Cross while the rim is fully open.")
			if("steady")
				. += span_notice("A steady current runs between the two mouths.")
		. += span_notice("Alt-click to [narrow ? "widen" : "narrow"] both ends[rift_mode != "normal" ? " and return to manual control" : ""].")
	if(user.client)
		var/image/reading = image(icon, loc, "reading", ABOVE_MOB_LAYER)
		reading.pixel_x = -48
		reading.pixel_y = -22
		reading.color = light_color
		reading.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
		flick_overlay_global(reading, list(user.client), 4 SECONDS)
		animate(reading, transform = turn(matrix(), -69), time = 4 SECONDS)

/obj/effect/portal/wind_rift/click_alt(mob/user)
	var/obj/effect/portal/wind_rift/other = linked
	if(!can_interact(user) || transitioning || !istype(other) || other.transitioning || !set_rift_mode("normal"))
		return CLICK_ACTION_BLOCKING
	other.change_width(!narrow)
	change_width(!narrow)
	return CLICK_ACTION_SUCCESS

/// An episode starts once, even if both mouths receive the same command.
/// Returning to manual control holds the current width without a fresh gust.
/obj/effect/portal/wind_rift/proc/set_rift_mode(mode)
	var/obj/effect/portal/wind_rift/other = linked
	if(passive || !istype(other) || other.passive || other.linked != src || other.inward == inward || !window || !other.window)
		return FALSE
	if(inward)
		return other.set_rift_mode(mode)
	if(!(mode in list("normal", "leak", "unstable", "steady")))
		return FALSE
	if(rift_mode == mode)
		return TRUE
	rift_mode = mode
	other.rift_mode = mode
	ambient = FALSE
	// A mode can be assigned immediately after create_portal_pair(), before
	// the intake's original local opening callback has fired.
	deltimer(other.vent_timer)
	other.vent_timer = null
	if(mode == "normal")
		next_pulse = 0
		flow_until = 0
		deltimer(vent_timer)
		vent_timer = null
		return TRUE
	flow_until = world.time + 24 SECONDS
	next_pulse = world.time + 1.2 SECONDS
	var/close = mode != "steady"
	if(narrow != close)
		other.change_width(close)
		change_width(close)
	return TRUE

/obj/effect/portal/wind_rift/proc/cancel_transition()
	deltimer(vent_timer)
	vent_timer = null
	deltimer(transition_timer)
	transition_timer = null
	transitioning = FALSE

/obj/effect/portal/wind_rift/proc/change_width(close)
	cancel_transition()
	narrow = close
	transitioning = TRUE
	set_density(FALSE)
	sync_rift()
	if(!passive && !close && (!inward || rift_mode == "normal"))
		vent_timer = addtimer(CALLBACK(src, PROC_REF(vent)), 0.42 SECONDS, TIMER_STOPPABLE | TIMER_DELETE_ME)
	transition_timer = addtimer(CALLBACK(src, PROC_REF(finish_transition)), 0.85 SECONDS, TIMER_STOPPABLE | TIMER_DELETE_ME)

/// Ordinary openings keep their independent local gusts, including a hard
/// destination or a blocked remote mouth. Only the exhaust can transfer gas.
/obj/effect/portal/wind_rift/proc/vent()
	var/turf/open/here = loc
	if(!vent_timer || !istype(here) || !window || !transitioning || narrow)
		return
	deltimer(vent_timer)
	vent_timer = null
	if(rift_mode == "normal")
		here.cast_wind("opening", here, inward)
		var/turf/open/front = get_step(here, EAST)
		if(!inward && here.atmos_adjacent_turfs?[front])
			new /obj/effect/temp_visual/wind_dust(front, EAST)
	if(inward)
		return
	if(rift_mode == "steady")
		next_pulse = world.time + 1 SECONDS
	exchange()

/// Both east-facing lips must still be open. Cap each packet by a fraction of
/// the source and a pressure drop. Automatic flow also respects backpressure
/// and leaves at least 85% of one standard atmosphere at the intake.
/obj/effect/portal/wind_rift/proc/exchange()
	var/obj/effect/portal/wind_rift/other = linked
	if(inward || !window || !istype(other) || !other.window || other.linked != src || narrow != other.narrow || narrow != (rift_mode == "leak"))
		return
	var/turf/open/here = loc
	var/turf/open/there = other.loc
	if(!istype(here) || !istype(there))
		return
	var/turf/open/front = get_step(here, EAST)
	var/turf/open/intake = get_step(there, EAST)
	if(intake == front || !here.atmos_adjacent_turfs?[front] || !there.atmos_adjacent_turfs?[intake])
		return
	if(istype(intake.air, /datum/gas_mixture/immutable) || istype(front.air, /datum/gas_mixture/immutable))
		return
	var/pressure = intake.air.return_pressure()
	if(pressure < 1)
		return
	var/active = rift_mode == "normal" || world.time < flow_until
	if(!active && !viewed && !other.viewed)
		return
	if(active)
		var/limit = 2
		switch(rift_mode)
			if("leak")
				limit = 0.1
			if("steady")
				limit = 0.4
			if("unstable")
				limit = 1
		var/drop = min(limit, pressure * limit / 100)
		if(rift_mode != "normal")
			drop = min(drop, pressure - 0.85 * ONE_ATMOSPHERE, (pressure + 2 - front.air.return_pressure()) / 2)
		if(drop <= 0)
			return
		var/datum/gas_mixture/packet = intake.remove_air(intake.air.total_moles() * drop / pressure)
		if(!packet?.total_moles())
			return
		front.assume_air(packet)

	if(rift_mode == "normal")
		return
	if(rift_mode == "unstable")
		if(active)
			here.cast_wind("opening", here)
			there.cast_wind("opening", there, TRUE)
		if(!(locate(/obj/effect/temp_visual/wind_dust) in front))
			new /obj/effect/temp_visual/wind_dust(front, EAST)
		intake.lift_wind_debris(WEST, 2)
		return

	// A hairline leak only flutters a sheet in place. A steady stream carries
	// fresh material through the next tile, without relaunching active flights.
	var/strength = narrow ? 1 : 2
	for(var/turf/open/lip as anything in list(front, intake))
		var/direction = lip == front ? EAST : WEST
		new /obj/effect/temp_visual/rift_breath(lip, direction, narrow)
		lip.lift_wind_debris(direction, narrow ? 0 : strength)
		if(!active)
			continue
		lip.wind_sound(direction, 1, "breeze")
		lip.apply_draft(direction, strength, motion = "breeze")
		var/turf/open/next = get_step(lip, EAST)
		if(!narrow && lip.atmos_adjacent_turfs?[next])
			next.apply_draft(direction, strength, motion = "breeze")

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

/obj/effect/portal/wind_rift/LateInitialize()
	if(!rift_id || linked)
		return
	for(var/obj/effect/portal/wind_rift/other in GLOB.portals)
		if(other == src || other.rift_id != rift_id || other.linked || other.hard_target)
			continue
		// Resolve both roles before either end builds its opening. Honor the
		// sole explicit intake, breaking ties by map position, not load order.
		if(inward == other.inward)
			inward = z != other.z ? z > other.z : (y != other.y ? y > other.y : x > other.x)
			other.inward = !inward
		var/obj/effect/portal/wind_rift/exhaust = inward ? other : src
		var/obj/effect/portal/wind_rift/intake = inward ? src : other
		var/mode = exhaust.rift_mode != "normal" ? exhaust.rift_mode : intake.rift_mode
		rift_mode = "normal"
		other.rift_mode = "normal"
		if(mode == "leak" || mode == "unstable")
			narrow = TRUE
			other.narrow = TRUE
		link_portal(other)
		other.link_portal(src)
		hardlinked = TRUE
		other.hardlinked = TRUE
		if(mode != "normal" && exhaust.set_rift_mode(mode))
			exhaust.ambient = TRUE
		break

/obj/effect/portal/wind_rift/link_portal(obj/effect/portal/newlink)
	. = ..()
	if(newlink)
		if(istype(newlink, /obj/effect/portal/wind_rift))
			var/obj/effect/portal/wind_rift/other = newlink
			if(inward == other.inward)
				inward = !other.inward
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
	if(inward || rift_mode == "normal" || !window)
		return
	if(!ambient && world.time >= flow_until)
		set_rift_mode("normal")
		return
	var/obj/effect/portal/wind_rift/other = linked
	if(world.time < next_pulse || transitioning || !istype(other) || other.linked != src || !other.window || other.transitioning)
		return
	// No catch-up burst after a busy tick. An unstable pair has one short
	// travel window per cycle, with the gust tied to the actual opening.
	if(rift_mode == "unstable")
		var/close = !narrow
		next_pulse = world.time + (close ? 2.2 : 3.2) SECONDS
		other.change_width(close)
		change_width(close)
	else
		next_pulse = world.time + (narrow ? 2.8 : 1) SECONDS
		exchange()

/// One short second pass of the existing streaks follows a pressure beat.
/// Its center starts 44 pixels east and ten above the base of the seam.
/obj/effect/temp_visual/rift_breath
	icon = 'modular_aphelion/modules/vinde/icons/seep.dmi'
	icon_state = "out"
	pixel_x = -20
	pixel_y = -6
	duration = 0.9 SECONDS
	randomdir = FALSE
	blocks_emissive = EMISSIVE_BLOCK_NONE

/obj/effect/temp_visual/rift_breath/Initialize(mapload, direction, narrow)
	. = ..()
	var/inward = direction == WEST
	icon_state = "[inward ? "in" : "out"][narrow ? "" : "-wide"]"
	color = inward ? "#ffd5a9" : "#b7ecff"
	alpha = 0
	pixel_w = inward ? 12 : -8
	animate(src, pixel_w = 0, pixel_z = 4, alpha = 195, time = 0.25 SECONDS, easing = SINE_EASING)
	animate(pixel_w = inward ? -8 : 12, pixel_z = 8, alpha = 0, time = 0.65 SECONDS, easing = SINE_EASING)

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
