// APHELION EDIT ADDITION START - BEAMS
/// Shared emissives list index for full-length segments. 1 to 31 are for the last segment, one for each length it can be cut to
#define BEAM_FULL_SEGMENT_EMISSIVE_INDEX 32
/// Max visuals setups we keep a pool for
#define BEAM_MAX_SETUPS_WITH_POOLED_VISUALS 64
/// Max visuals we pool per setup
#define BEAM_MAX_POOLED_VISUALS_PER_SETUP 4
/// Covers an eight-tile diagonal. Longer lines keep separate sprites for visibility outside the middle tile's view.
#define BEAM_MAX_STRIP_TILES 12
// APHELION EDIT ADDITION END

/** # Beam Datum and Effect
 * **IF YOU ARE LAZY AND DO NOT WANT TO READ, GO TO THE BOTTOM OF THE FILE AND USE THAT PROC!**
 *
 * This is the beam datum! It's a really neat effect for the game in drawing a line from one atom to another.
 * It has two parts:
 * The datum itself which manages redrawing the beam to constantly keep it pointing from the origin to the target.
 * The effect which is what the beams are made out of. They're placed in a line from the origin to target, rotated towards the target and snipped off at the end.
 * These effects are kept in a list and constantly created and destroyed (hence the proc names draw and reset, reset destroying all effects and draw creating more.)
 *
 * You can add more special effects to the beam itself by changing what the drawn beam effects do. For example you can make a vine that pricks people by making the beam_type
 * include a crossed proc that damages the crosser. Examples in venus_human_trap.dm
*/
/datum/beam
	///where the beam goes from
	var/atom/origin = null
	///where the beam goes to
	var/atom/target = null
	///list of beam objects. These have their visuals set by the visuals var which is created on starting
	var/list/elements = list()
	///icon used by the beam.
	var/icon
	///icon state of the main segments of the beam
	var/icon_state = ""
	// APHELION EDIT ADDITION START - BEAMS
	///Cache of the last segment's icon cut short to fit, "[icon]" -> icon_state -> icon per cut row (1 to 31). See get_terminal_icon_cut_at()
	VAR_PRIVATE/static/list/cached_terminal_icons
	// APHELION EDIT ADDITION END
	///Our beam's alpha
	var/alpha = 255
	///The beam will qdel if it's longer than this many tiles.
	var/max_distance = 0
	///the objects placed in the elements list
	var/beam_type = /obj/effect/ebeam
	///This is used as the visual_contents of beams, so you can apply one effect to this and the whole beam will look like that. never gets deleted on redrawing.
	// APHELION EDIT CHANGE START - BEAMS - ORIGINAL: var/obj/effect/ebeam/visuals
	///Private: they go to the next beam with our setup (see Destroy()), so a holder would end up showing that beam
	VAR_PRIVATE/obj/effect/ebeam/visuals
	///TRUE once a fade or a continuous strip changed our visuals, so they can't be pooled
	VAR_PRIVATE/visuals_changed = FALSE
	///TRUE while relay_clicks() has us registered on our visuals (see Destroy())
	VAR_PRIVATE/relaying_clicks = FALSE
	///Key for our visuals setup: the segment type and the vars set_up_effect() sets. Null if we can't pool
	VAR_PRIVATE/visuals_setup_key
	///Pooled visuals by setup key
	VAR_PRIVATE/static/list/pooled_visuals_by_setup
	// APHELION EDIT CHANGE END
	///The color of the beam we're drawing.
	var/beam_color
	///If we use an emissive appearance, and if so, what type?
	var/emissive = EMISSIVE_NO_BLOOM
	///Alpha (strength) of our emissive
	var/emissive_alpha = 255
	/// If FALSE, redraws snap per update instead of using animate() interpolation.
	var/animate = TRUE
	/// If set will be used instead of origin's pixel_x in offset calculations
	var/override_origin_pixel_x = null
	/// If set will be used instead of origin's pixel_y in offset calculations
	var/override_origin_pixel_y = null
	/// If set will be used instead of targets's pixel_x in offset calculations
	var/override_target_pixel_x = null
	/// If set will be used instead of targets's pixel_y in offset calculations
	var/override_target_pixel_y = null
	///the layer of our beam
	var/beam_layer
	///Whether we have a cached last-drawn geometry from a previous Draw().
	var/last_draw_valid = FALSE
	///Last drawn origin tile/pixel coordinates (used as the "from" frame for animated redraws).
	var/last_origin_x = 0
	var/last_origin_y = 0
	var/last_origin_px = 0
	var/last_origin_py = 0
	///Last drawn target tile/pixel coordinates.
	var/last_target_x = 0
	var/last_target_y = 0
	var/last_target_px = 0
	var/last_target_py = 0
	///Animate time queued for the pending redraw. We take the largest (slowest glide) of any movers that triggered the redraw.
	var/pending_animate_time = 0
	///Last animation's "from" (where segments were seeded at draw time) — origin endpoint.
	var/anim_from_origin_x = 0
	var/anim_from_origin_y = 0
	var/anim_from_origin_px = 0
	var/anim_from_origin_py = 0
	///Last animation's "from" — target endpoint.
	var/anim_from_target_x = 0
	var/anim_from_target_y = 0
	var/anim_from_target_px = 0
	var/anim_from_target_py = 0
	///world.time at which the last animation began. Combined with anim_duration to estimate segments' current visual position mid-animation.
	var/anim_start_time = 0
	///Duration of the last animation, in deciseconds (matches the time= passed to animate()).
	var/anim_duration = 0
	// APHELION EDIT ADDITION START - BEAMS
	///world.time our current Draw() started, null when not drawing. Stored as a time so if Draw() runtimes we're only stuck for the rest of that tick
	VAR_PRIVATE/draw_start_time
	///Something asked for a Draw() while we were already drawing, so we draw again once we're done
	VAR_PRIVATE/redraw_requested_mid_draw = FALSE
	///Emissive overlays shared by every beam with our emissive setup (see BEAM_FULL_SEGMENT_EMISSIVE_INDEX for the layout)
	VAR_PRIVATE/list/shared_emissives
	///Plane offset our shared emissives were made for. Changes with the z-level, so we grab a new list when it does
	VAR_PRIVATE/shared_emissives_plane_offset
	///All the shared emissives lists, by emissive setup "[icon]|[icon_state]|[emissive]|[alpha]|[emissive_alpha]|[plane offset]"
	VAR_PRIVATE/static/list/shared_emissives_by_setup
	///Which BEAM_REUSE_* flags beams of our type can use. Subtypes inherit it, so drop what yours can't take (see the BEAM_REUSE_* defines in [code/__DEFINES/~aphelion_defines/beams.dm])
	var/allowed_reuse_flags = BEAM_REUSE_ALL
	///Which BEAM_REUSE_* flags we use, worked out in Start() from our beam type and segment type
	VAR_PRIVATE/reuse_flags = NONE
	/// Middle segment showing the continuous sprite. All segments still participate in crossing checks.
	VAR_PRIVATE/obj/effect/ebeam/strip_anchor
	// APHELION EDIT ADDITION END

/datum/beam/New(
	origin,
	target,
	icon = 'icons/effects/beam.dmi',
	icon_state = "b_beam",
	time = INFINITY,
	max_distance = INFINITY,
	beam_type = /obj/effect/ebeam,
	beam_color = null,
	emissive = TRUE,
	emissive_alpha = 255,
	animate = TRUE,
	override_origin_pixel_x = null,
	override_origin_pixel_y = null,
	override_target_pixel_x = null,
	override_target_pixel_y = null,
	beam_layer = ABOVE_ALL_MOB_LAYER,
	alpha = 255,
)
	src.origin = origin
	src.target = target
	src.icon = icon
	src.icon_state = icon_state
	src.alpha = alpha
	src.max_distance = max_distance
	src.beam_type = beam_type
	src.beam_color = beam_color
	src.emissive = emissive
	src.emissive_alpha = emissive_alpha
	src.animate = animate
	src.override_origin_pixel_x = override_origin_pixel_x
	src.override_origin_pixel_y = override_origin_pixel_y
	src.override_target_pixel_x = override_target_pixel_x
	src.override_target_pixel_y = override_target_pixel_y
	src.beam_layer = beam_layer
	if(time < INFINITY)
		QDEL_IN(src, time)

/**
 * Proc called by the atom Beam() proc. Sets up signals, and draws the beam for the first time.
 */
/datum/beam/proc/Start()
	/* // APHELION EDIT REMOVAL START - BEAMS
	visuals = new beam_type()
	set_up_effect(visuals, icon_state)
	*/ // APHELION EDIT REMOVAL END
	// APHELION EDIT ADDITION START - BEAMS
	var/obj/effect/ebeam/segment_type = beam_type
	reuse_flags = allowed_reuse_flags & initial(segment_type.allowed_reuse_flags)
	// Take a pooled visuals from a finished beam with our setup (see Destroy()). Runtime icons and color matrices interpolate alike, so beams using them make their own
	if((reuse_flags & BEAM_REUSE_POOLED_VISUALS) && isfile(icon) && istext(icon_state) && (isnull(beam_color) || istext(beam_color)))
		// The segment type is in the key, so visuals only go to beams made of the same one. The layer gets 9 digits because "[beam_layer]" keeps 6, and two close layers can then share a key
		visuals_setup_key = "[beam_type]|[icon]|[icon_state]|[beam_color]|[emissive]|[num2text(beam_layer, 9)]"
		var/list/pool = LAZYACCESS(pooled_visuals_by_setup, visuals_setup_key)
		while(length(pool))
			visuals = pool[length(pool)]
			pool.Cut(length(pool))
			// An admin mass delete (Del-All, SDQL) still reaches it in nullspace
			if(!QDELETED(visuals))
				break
			visuals = null
		if(!pool)
			add_setup_to_visuals_pool()
	if(!visuals)
		visuals = new beam_type()
		set_up_effect(visuals, icon_state)
	// APHELION EDIT ADDITION END
	// Draw() // APHELION EDIT REMOVAL - BEAMS
	RegisterSignals(origin, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING), PROC_REF(redrawing))
	// APHELION EDIT CHANGE START - BEAMS - ORIGINAL: RegisterSignals(target, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING), PROC_REF(redrawing))
	if(target != origin)
		RegisterSignals(target, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING), PROC_REF(redrawing))
	// A tool doesn't send movement signals when its holder moves.
	if(ismovable(origin.loc) || ismovable(target.loc))
		for(var/atom/movable/holder in (get_nested_locs(origin) | get_nested_locs(target)))
			if(holder != origin && holder != target)
				RegisterSignal(holder, COMSIG_MOVABLE_MOVED, PROC_REF(redrawing))
	// Placing a segment can move or delete either end on the first draw.
	Draw()
	// APHELION EDIT CHANGE END

/**
 * Triggered by signals set up when the beam is set up. If it's still sane to create a beam, it removes the old beam, creates a new one. Otherwise it kills the beam.
 *
 * Arguments:
 * mover: either the origin of the beam or the target of the beam that moved.
 * oldloc: from where mover moved.
 * direction: in what direction mover moved from.
 */
/datum/beam/proc/redrawing(atom/movable/mover, atom/oldloc, direction)
	SIGNAL_HANDLER
	if(QDELING(src))
		return
	// APHELION EDIT CHANGE START - BEAMS - ORIGINAL: if(QDELETED(origin) || QDELETED(target) || get_dist(origin, target) >= max_distance || origin.z != target.z)
	var/turf/start = get_turf(origin)
	var/turf/end = get_turf(target)
	if(QDELETED(origin) || QDELETED(target) || ismovable(mover?.loc) || !start || !end || start.z != end.z || get_dist(start, end) >= max_distance)
	// APHELION EDIT CHANGE END
		qdel(src)
		return
	// APHELION EDIT ADDITION START - BEAMS
	// Stop tracking a former holder unless the other end still needs it.
	for(var/atom/holder = oldloc, ismovable(holder), holder = holder.loc)
		if(holder == origin || holder == target || holder.contains(origin) || holder.contains(target))
			break
		UnregisterSignal(holder, COMSIG_MOVABLE_MOVED)
	// APHELION EDIT ADDITION END
	var/queued_time = 0
	if(animate && istype(mover))
		queued_time = ICON_SIZE_ALL / max(mover.glide_size, MIN_GLIDE_SIZE) * world.tick_lag
	if(queued_time > pending_animate_time)
		pending_animate_time = queued_time
	// Synchronous: deferring via INVOKE_ASYNC would start animate() one render frame after the mob's
	// BYOND-managed glide, making the beam trail. Draw() doesn't sleep, so calling it here is safe.
	Draw()

/** Returns the last drawn endpoints for reuse by inherit_glide(), or null if undrawn. */
/datum/beam/proc/get_last_geometry()
	if(!last_draw_valid)
		return null
	return list(
		"origin_x" = last_origin_x,
		"origin_y" = last_origin_y,
		"origin_px" = last_origin_px,
		"origin_py" = last_origin_py,
		"target_x" = last_target_x,
		"target_y" = last_target_y,
		"target_px" = last_target_px,
		"target_py" = last_target_py,
	)

/** Seeds the next Draw() from saved geometry so rebuilt beams glide instead of snapping. */
/datum/beam/proc/inherit_glide(list/geometry, animate_time)
	if(!geometry || animate_time <= 0)
		return
	last_origin_x = geometry["origin_x"]
	last_origin_y = geometry["origin_y"]
	last_origin_px = geometry["origin_px"]
	last_origin_py = geometry["origin_py"]
	last_target_x = geometry["target_x"]
	last_target_y = geometry["target_y"]
	last_target_px = geometry["target_px"]
	last_target_py = geometry["target_py"]
	// Mirror into the anim "from" frame; with anim_duration 0 the next Draw() treats progress as 1 and
	// seeds segments exactly at these endpoints, then animates to the (new) live position.
	anim_from_origin_x = last_origin_x
	anim_from_origin_y = last_origin_y
	anim_from_origin_px = last_origin_px
	anim_from_origin_py = last_origin_py
	anim_from_target_x = last_target_x
	anim_from_target_y = last_target_y
	anim_from_target_px = last_target_px
	anim_from_target_py = last_target_py
	anim_duration = 0
	anim_start_time = world.time
	last_draw_valid = TRUE
	pending_animate_time = animate_time

/datum/beam/Destroy()
	QDEL_LIST(elements)
	// APHELION EDIT CHANGE START - BEAMS - ORIGINAL: QDEL_NULL(visuals)
	strip_anchor = null
	// Our own relay holds them too, and the refcount below has to read 1
	if(relaying_clicks)
		UnregisterSignal(visuals, COMSIG_CLICK)
	var/list/pool = visuals_setup_key ? LAZYACCESS(pooled_visuals_by_setup, visuals_setup_key) : null
	// Read visuals straight from the var: a local copy adds a reference and refcount() never reads 1
	if(pool && length(pool) < BEAM_MAX_POOLED_VISUALS_PER_SETUP && !QDELETED(visuals) && refcount(visuals) == 1 && !visuals_changed && !(visuals.datum_flags & DF_VAR_EDITED))
		pool += visuals
		visuals = null
	else
		QDEL_NULL(visuals)
	// APHELION EDIT CHANGE END
	UnregisterSignal(origin, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING))
	UnregisterSignal(target, list(COMSIG_MOVABLE_MOVED, COMSIG_QDELETING))
	target = null
	origin = null
	return ..()

// APHELION EDIT ADDITION START - BEAMS
/**
 * Relays clicks on our visuals to us as COMSIG_BEAM_CLICKED, so callers never need our visuals
 *
 * Off unless asked for: most beams are never clicked, and a registration per beam isn't free
 */
/datum/beam/proc/relay_clicks()
	if(QDELETED(visuals) || relaying_clicks)
		return
	relaying_clicks = TRUE
	RegisterSignal(visuals, COMSIG_CLICK, PROC_REF(on_visuals_clicked))

/datum/beam/proc/on_visuals_clicked(atom/source, atom/location, control, params, mob/user)
	SIGNAL_HANDLER
	PRIVATE_PROC(TRUE)
	SEND_SIGNAL(src, COMSIG_BEAM_CLICKED, location, control, params, user)

/**
 * Fades our visuals out, for beams that end by disappearing rather than being cut off
 *
 * Arguments:
 * * time - how long the fade takes, in deciseconds
 */
/datum/beam/proc/fade_out(time)
	if(QDELETED(visuals))
		return
	// Pooling needs the visuals we set up, and a faded one isn't (see Destroy())
	visuals_changed = TRUE
	animate(visuals, alpha = 0, time = time)

/// Fade the last four visible rows, or fewer for a short tip.
/proc/fade_beam_tip(icon/sprite, cut_row, source_icon, state)
	var/fade_height = min(4, cut_row - 1)
	if(fade_height <= 0)
		return
	var/icon/alpha_mask = new(source_icon, state)
	alpha_mask.DrawBox(rgb(255, 255, 255, 255), 1, 1, ICON_SIZE_X, ICON_SIZE_Y)
	for(var/row in cut_row - fade_height to cut_row - 1)
		var/row_alpha = round(255 * (cut_row - row) / (fade_height + 1), 1)
		alpha_mask.DrawBox(rgb(255, 255, 255, row_alpha), 1, row, ICON_SIZE_X, row)
	if(cut_row <= ICON_SIZE_Y)
		alpha_mask.DrawBox(null, 1, cut_row, ICON_SIZE_X, ICON_SIZE_Y)
	sprite.Blend(alpha_mask, ICON_MULTIPLY)

/// Build each length from the previous one at startup. Fading a whole animated strip during Draw can stall a tick.
/proc/build_beam_strips()
	var/list/strips = list()
	for(var/state in list("medbeam", "b_beam"))
		var/icon/tile = icon('icons/effects/beam.dmi', state)
		var/icon/tip = new(tile)
		fade_beam_tip(tip, ICON_SIZE_Y + 1, 'icons/effects/beam.dmi', state)
		var/icon/strip = new(tile)
		strips["[state]|1|0"] = fcopy_rsc(tile)
		strips["[state]|1|1"] = fcopy_rsc(tip)
		for(var/tiles in 2 to BEAM_MAX_STRIP_TILES)
			var/height = tiles * ICON_SIZE_Y
			strip.Crop(1, 1, ICON_SIZE_X, height)
			var/icon/faded = new(strip)
			faded.Blend(tip, ICON_OVERLAY, 1, height - ICON_SIZE_Y + 1)
			strip.Blend(tile, ICON_OVERLAY, 1, height - ICON_SIZE_Y + 1)
			strips["[state]|[tiles]|0"] = fcopy_rsc(strip)
			strips["[state]|[tiles]|1"] = fcopy_rsc(faded)
	return strips

/// Show the entire strip on the middle segment so its visual and its emissive move together.
/datum/beam/proc/show_strip(obj/effect/ebeam/anchor, tiles, beam_length)
	PRIVATE_PROC(TRUE)
	var/static/list/strips = build_beam_strips()
	if(strip_anchor != anchor)
		if(!QDELETED(strip_anchor))
			strip_anchor.vis_contents -= visuals
		strip_anchor = anchor
		anchor.layer = beam_layer
		anchor.vis_contents += visuals

	var/height = tiles * ICON_SIZE_Y
	var/fade_tip = !!(beam_length % ICON_SIZE_Y)
	var/strip_icon = strips["[icon_state]|[tiles]|[fade_tip]"]
	var/plane_offset = GET_TURF_PLANE_OFFSET(anchor)
	if(visuals.icon != strip_icon || plane_offset != shared_emissives_plane_offset)
		visuals_changed = TRUE
		visuals.icon = strip_icon
		visuals.icon_state = ""
		visuals.pixel_y = (ICON_SIZE_Y - height) / 2
		if(emissive)
			visuals.cut_overlays()
			visuals.add_overlay(emissive_appearance(strip_icon, "", anchor, alpha = alpha * emissive_alpha / 255, effect_type = emissive))
		shared_emissives_plane_offset = plane_offset

	if(anim_duration)
		animate(visuals)
	anchor.alpha = alpha

/// A full tile starts one pixel past the origin. A cropped tip ends one pixel earlier.
/datum/beam/proc/strip_transform(height, beam_length, start_x, start_y, dir_x, dir_y)
	PRIVATE_PROC(TRUE)
	var/span = beam_length - !!(beam_length % ICON_SIZE_Y)
	var/center = 1 + span / 2
	return matrix(
		dir_y, dir_x * span / height, start_x - strip_anchor.x * ICON_SIZE_X + dir_x * center,
		-dir_x, dir_y * span / height, start_y - strip_anchor.y * ICON_SIZE_Y + dir_y * center,
	)

// These are macros instead of procs to save a proc call per segment, since Draw() runs a lot

/// Declares final_x and final_y, the coordinates of the turf the segment lands on, and segment_pixel_x_on_turf and segment_pixel_y_on_turf, its pixel offset on that turf
// No sideways offset for a beam running straight along an axis. Whole tiles of offset move the segment from start_atom's turf to another one (rounded toward start_atom), and the rest stays as pixel offset
#define BEAM_DECLARE_SEGMENT_POSITION(start_atom) \
	var/segment_pixel_x_on_turf = (delta_x == 0) ? 0 : round(sin_angle + sin_angle * (segment_start + 16), 1);\
	var/segment_pixel_y_on_turf = (delta_y == 0) ? 0 : round(cos_angle + cos_angle * (segment_start + 16), 1);\
	var/segment_index = segment_start / 32 + 1;\
	var/final_x = start_atom.x;\
	var/final_y = start_atom.y;\
	if(abs(segment_pixel_x_on_turf) > 32) {\
		final_x += segment_pixel_x_on_turf > 0 ? round(segment_pixel_x_on_turf / 32) : ceil(segment_pixel_x_on_turf / 32);\
		segment_pixel_x_on_turf %= 32;\
	}\
	if(abs(segment_pixel_y_on_turf) > 32) {\
		final_y += segment_pixel_y_on_turf > 0 ? round(segment_pixel_y_on_turf / 32) : ceil(segment_pixel_y_on_turf / 32);\
		segment_pixel_y_on_turf %= 32;\
	}

/// Sets a segment's alpha, layer and pixel offsets in Draw(). When we animate, it slides over from where the old beam had it
// Segments start as far along the old beam (where it is mid-animation) as they end up along the new one, so redraws don't snap. Segments past the old beam's end fade in
#define BEAM_PLACE_AND_ANIMATE_SEGMENT(...) \
	segment.alpha = alpha;\
	segment.layer = beam_layer;\
	var/new_pixel_x = origin_px + segment_pixel_x_on_turf;\
	var/new_pixel_y = origin_py + segment_pixel_y_on_turf;\
	if(animate_time) {\
		var/old_distance = min(segment_start + 16, old_length);\
		segment.pixel_x = round(old_origin_world_x + old_sin * old_distance, 1) - final_x * ICON_SIZE_X;\
		segment.pixel_y = round(old_origin_world_y + old_cos * old_distance, 1) - final_y * ICON_SIZE_Y;\
		if(segment_start >= old_length) {\
			segment.alpha = 0;\
			animate(segment, alpha = alpha, time = animate_time, flags = ANIMATION_PARALLEL);\
		}\
		if(old_rot_matrix) {\
			animate(segment, pixel_x = new_pixel_x, pixel_y = new_pixel_y, transform = rot_matrix, time = animate_time, flags = ANIMATION_PARALLEL);\
		} else {\
			animate(segment, pixel_x = new_pixel_x, pixel_y = new_pixel_y, time = animate_time, flags = ANIMATION_PARALLEL);\
		}\
	} else {\
		segment.pixel_x = new_pixel_x;\
		segment.pixel_y = new_pixel_y;\
	}

/// Gives a segment its own emissive overlay, for when it's not using a shared one
#define BEAM_GIVE_SEGMENT_ITS_OWN_EMISSIVE(...) segment.add_overlay(emissive_appearance(terminal_icon ? terminal_icon : icon, terminal_icon ? "" : icon_state, segment, alpha = segment.alpha * emissive_alpha / 255, effect_type = emissive))

// APHELION EDIT ADDITION END
/**
 * Creates the beam effects and places them in a line from the origin to the target. Sets their rotation to make the beams face the target, too.
 */
/datum/beam/proc/Draw(atom/movable/mover = null, atom/oldloc = null)
	/* // APHELION EDIT REMOVAL START - BEAMS
	if(SEND_SIGNAL(src, COMSIG_BEAM_BEFORE_DRAW) & BEAM_CANCEL_DRAW)
		return
	*/ // APHELION EDIT REMOVAL END
	// APHELION EDIT ADDITION START - BEAMS
	// Placing a segment can move an endpoint. Finish this draw before handling that move.
	if(draw_start_time == world.time)
		redraw_requested_mid_draw = TRUE
		return
	if((SEND_SIGNAL(src, COMSIG_BEAM_BEFORE_DRAW) & BEAM_CANCEL_DRAW) || QDELETED(src))
		return
	// Draw at visible holders. Keep the actual endpoints for deletion, drops and callers.
	var/atom/origin = ismovable(src.origin?.loc) ? get_atom_on_turf(src.origin) : src.origin
	var/atom/target = ismovable(src.target?.loc) ? get_atom_on_turf(src.target) : src.target
	if(!origin?.z || origin.z != target?.z)
		return
	// If draw_start_time is still set from an earlier tick, that Draw() runtimed and never finished, so we go ahead anyway
	draw_start_time = world.time
	redraw_requested_mid_draw = FALSE
	// APHELION EDIT ADDITION END
	var/animate_time = pending_animate_time
	pending_animate_time = 0
	if(!animate)
		animate_time = 0
	var/origin_px = (isnull(override_origin_pixel_x) ? origin.pixel_x : override_origin_pixel_x) + origin.pixel_w
	var/origin_py = (isnull(override_origin_pixel_y) ? origin.pixel_y : override_origin_pixel_y) + origin.pixel_z
	var/target_px = (isnull(override_target_pixel_x) ? target.pixel_x : override_target_pixel_x) + target.pixel_w
	var/target_py = (isnull(override_target_pixel_y) ? target.pixel_y : override_target_pixel_y) + target.pixel_z

	// Seed from where segments visually are *now*, not where the last Draw asked them to end up.
	// If the previous animation is still in flight (e.g. consecutive-tick or mid-diagonal moves),
	// using the cached destination teleports segments forward then animates back — the diagonal jump.
	// Lerp last from→to by elapsed time to get the real current frame.
	var/progress = 1
	if(last_draw_valid && anim_duration > 0)
		progress = clamp((world.time - anim_start_time) / anim_duration, 0, 1)
	var/old_origin_x_f = last_draw_valid ? (anim_from_origin_x + (last_origin_x - anim_from_origin_x) * progress) : origin.x
	var/old_origin_y_f = last_draw_valid ? (anim_from_origin_y + (last_origin_y - anim_from_origin_y) * progress) : origin.y
	var/old_origin_px_f = last_draw_valid ? (anim_from_origin_px + (last_origin_px - anim_from_origin_px) * progress) : origin_px
	var/old_origin_py_f = last_draw_valid ? (anim_from_origin_py + (last_origin_py - anim_from_origin_py) * progress) : origin_py
	var/old_target_x_f = last_draw_valid ? (anim_from_target_x + (last_target_x - anim_from_target_x) * progress) : target.x
	var/old_target_y_f = last_draw_valid ? (anim_from_target_y + (last_target_y - anim_from_target_y) * progress) : target.y
	var/old_target_px_f = last_draw_valid ? (anim_from_target_px + (last_target_px - anim_from_target_px) * progress) : target_px
	var/old_target_py_f = last_draw_valid ? (anim_from_target_py + (last_target_py - anim_from_target_py) * progress) : target_py
	if(!last_draw_valid)
		animate_time = 0

	// Endpoints in absolute world-pixel coordinates.
	var/vector/origin_world = vector(origin.x * ICON_SIZE_X + origin_px, origin.y * ICON_SIZE_Y + origin_py)
	var/vector/target_world = vector(target.x * ICON_SIZE_X + target_px, target.y * ICON_SIZE_Y + target_py)
	/* // APHELION EDIT REMOVAL START - BEAMS
	var/vector/old_origin_world = vector(old_origin_x_f * ICON_SIZE_X + old_origin_px_f, old_origin_y_f * ICON_SIZE_Y + old_origin_py_f)
	var/vector/old_target_world = vector(old_target_x_f * ICON_SIZE_X + old_target_px_f, old_target_y_f * ICON_SIZE_Y + old_target_py_f)

	var/Angle = get_angle_raw(origin.x, origin.y, origin_px, origin_py, target.x, target.y, target_px, target_py)
	var/vector/beam_direction = vector(sin(Angle), cos(Angle))
	// Old angle from the interpolated endpoints.
	var/vector/old_beam_delta = old_target_world - old_origin_world
	var/OLD_DX_F = old_beam_delta.x
	var/OLD_DY_F = old_beam_delta.y
	var/old_angle
	if(!OLD_DY_F)
		old_angle = (OLD_DX_F >= 0) ? 90 : 270
	else
		old_angle = arctan(OLD_DX_F / OLD_DY_F)
		if(OLD_DY_F < 0)
			old_angle += 180
		else if(OLD_DX_F < 0)
			old_angle += 360
	var/matrix/rot_matrix = matrix()
	var/matrix/old_rot_matrix = matrix()
	var/turf/origin_turf = get_turf(origin)
	rot_matrix.Turn(Angle)
	old_rot_matrix.Turn(old_angle)
	var/raw_angle_delta = abs(Angle - old_angle)
	if(raw_angle_delta > 180) // Normalize to shortest-path angle across the 0/360 seam.
		raw_angle_delta = 360 - raw_angle_delta
	// Byond doesn't handle 180 degree rotations well
	var/animate_rotation = animate_time && raw_angle_delta < 90

	var/vector/beam_delta = target_world - origin_world
	var/DX = beam_delta.x
	var/DY = beam_delta.y
	var/N = 0
	var/length = round(beam_delta.size)
	var/old_length = round(old_beam_delta.size)
	var/vector/old_beam_direction = vector(sin(old_angle), cos(old_angle))
	*/ // APHELION EDIT REMOVAL END
	// APHELION EDIT ADDITION START - BEAMS
	var/vector/beam_delta = target_world - origin_world
	var/delta_x = beam_delta.x
	var/delta_y = beam_delta.y
	var/beam_length = round(beam_delta.size)
	var/angle = delta_to_angle(delta_x, delta_y)
	var/sin_angle = sin(angle)
	var/cos_angle = cos(angle)
	var/strip_tiles = 0
	if(beam_length > ICON_SIZE_Y && beam_length <= BEAM_MAX_STRIP_TILES * ICON_SIZE_Y && type == /datum/beam && icon == 'icons/effects/beam.dmi')
		if((icon_state == "medbeam" && beam_type == /obj/effect/ebeam/medical) || (icon_state == "b_beam" && beam_type == /obj/effect/ebeam))
			strip_tiles = round(beam_length / ICON_SIZE_Y, 1)
	var/was_strip = !isnull(strip_anchor)
	var/matrix/rot_matrix
	if(!strip_tiles)
		rot_matrix = matrix()
		rot_matrix.Turn(angle)
		if(was_strip)
			if(!QDELETED(strip_anchor))
				strip_anchor.vis_contents -= visuals
			animate(visuals)
			visuals.cut_overlays()
			visuals.transform = null
			visuals.pixel_y = 0
			set_up_effect(visuals, icon_state)
			strip_anchor = null
			shared_emissives = null
	var/turf/origin_turf = get_turf(origin)

	var/old_origin_world_x
	var/old_origin_world_y
	var/old_sin
	var/old_cos
	var/old_length
	var/matrix/old_rot_matrix
	if(animate_time)
		old_origin_world_x = old_origin_x_f * ICON_SIZE_X + old_origin_px_f
		old_origin_world_y = old_origin_y_f * ICON_SIZE_Y + old_origin_py_f
		var/vector/old_beam_delta = vector(old_target_x_f * ICON_SIZE_X + old_target_px_f - old_origin_world_x, old_target_y_f * ICON_SIZE_Y + old_target_py_f - old_origin_world_y)
		old_length = round(old_beam_delta.size)
		var/old_angle = delta_to_angle(old_beam_delta.x, old_beam_delta.y)
		old_sin = sin(old_angle)
		old_cos = cos(old_angle)
		// Snap sharp turns instead of interpolating through a collapsed matrix.
		var/angle_delta = abs(angle - old_angle)
		if(min(angle_delta, 360 - angle_delta) < 90)
			if(!strip_tiles)
				old_rot_matrix = matrix()
				old_rot_matrix.Turn(old_angle)
		else if(strip_tiles)
			animate_time = 0
	// APHELION EDIT ADDITION END

	var/list/old_elements = elements
	var/list/new_elements = list()
	/* // APHELION EDIT REMOVAL START - BEAMS

	for(N in 0 to length-1 step 32)
		if(QDELETED(src))
			break
		// Map each new segment to the same offset on the interpolated old beam.
		var/old_pos = clamp(N + 16, 0, old_length)
		var/obj/effect/ebeam/segment = new beam_type(origin_turf, src)
		new_elements += segment

		var/icon/terminal_icon = null
		if(N+32>length)
			terminal_icon = new(icon, icon_state)
			var/cut_row = length - N
			terminal_icon.DrawBox(null, 1, cut_row, 32, 32)
			// Soft alpha falloff so the tip isn't a hard line.
			var/fade_height = min(4, cut_row - 1)
			if(fade_height > 0)
				var/icon/alpha_mask = new(icon, icon_state)
				alpha_mask.DrawBox(rgb(255, 255, 255, 255), 1, 1, 32, 32)
				var/band_start = cut_row - fade_height
				for(var/y in band_start to cut_row - 1)
					var/from_tip = (cut_row - 1) - y // 0 at the tip row, fade_height-1 furthest back
					var/a = round(255 * (from_tip + 1) / (fade_height + 1), 1)
					alpha_mask.DrawBox(rgb(255, 255, 255, a), 1, y, 32, y)
				alpha_mask.DrawBox(null, 1, cut_row, 32, 32)
				terminal_icon.Blend(alpha_mask, ICON_MULTIPLY)
			segment.icon = terminal_icon
			segment.color = beam_color
		else
			set_subsegment_appearance(segment)
		if(animate_rotation)
			segment.transform = old_rot_matrix
		else
			segment.transform = rot_matrix

		var/Pixel_x = (DX == 0) ? 0 : round(sin(Angle) + 32 * sin(Angle) * (N + 16) / 32, 1)
		var/Pixel_y = (DY == 0) ? 0 : round(cos(Angle) + 32 * cos(Angle) * (N + 16) / 32, 1)

		var/final_x = segment.x
		var/final_y = segment.y
		if(abs(Pixel_x)>32)
			final_x += Pixel_x > 0 ? round(Pixel_x/32) : ceil(Pixel_x/32)
			Pixel_x %= 32
		if(abs(Pixel_y)>32)
			final_y += Pixel_y > 0 ? round(Pixel_y/32) : ceil(Pixel_y/32)
			Pixel_y %= 32
		segment.forceMove(locate(final_x, final_y, segment.z))
		segment.alpha = alpha
		segment.layer = beam_layer
		var/new_pixel_x = origin_px + Pixel_x
		var/new_pixel_y = origin_py + Pixel_y
		if(animate_time)
			// Seed from interpolated old endpoints so consecutive redraws don't snap.
			var/vector/old_visual = old_origin_world + old_beam_direction * old_pos
			var/new_visual_x = final_x * ICON_SIZE_X + new_pixel_x
			var/new_visual_y = final_y * ICON_SIZE_Y + new_pixel_y
			segment.pixel_x = new_pixel_x + round(old_visual.x - new_visual_x, 1)
			segment.pixel_y = new_pixel_y + round(old_visual.y - new_visual_y, 1)
			// Segments past the old beam's end fade in instead of popping.
			if(N >= old_length)
				segment.alpha = 0
				animate(segment, alpha = alpha, time = animate_time, flags = ANIMATION_PARALLEL)
			if(animate_rotation)
				animate(segment, pixel_x = new_pixel_x, pixel_y = new_pixel_y, transform = rot_matrix, time = animate_time, flags = ANIMATION_PARALLEL)
			else
				animate(segment, pixel_x = new_pixel_x, pixel_y = new_pixel_y, time = animate_time, flags = ANIMATION_PARALLEL)
		else
			segment.pixel_x = new_pixel_x
			segment.pixel_y = new_pixel_y
		if(emissive)
			segment.add_overlay(emissive_appearance(terminal_icon ? terminal_icon : icon, terminal_icon ? "" : icon_state, segment, alpha = segment.alpha * emissive_alpha / 255, effect_type = emissive))

	*/ // APHELION EDIT REMOVAL END
	// APHELION EDIT ADDITION START - BEAMS
	// Use the shared emissives for our emissive setup if our types allow it, instead of building an emissive overlay for every segment every Draw()
	if(!strip_tiles && emissive && (reuse_flags & BEAM_REUSE_SHARED_EMISSIVES))
		var/origin_plane_offset = GET_TURF_PLANE_OFFSET(origin_turf)
		if(isnull(shared_emissives) || origin_plane_offset != shared_emissives_plane_offset)
			shared_emissives_plane_offset = origin_plane_offset
			shared_emissives = get_shared_emissives_for_setup()
	var/old_count = length(old_elements)
	var/reused_prefix = 0
	var/list/reused_old_segment_indexes
	// If our types allow it, reuse an old segment when a new one lands on its turf
	if(old_count && (reuse_flags & BEAM_REUSE_OLD_SEGMENTS))
		var/reusable_old_segment_count = old_count
		// If the beam got shorter, its old tail fades out further down. Only reuse segments the new beam still covers, so the tail is left to fade
		if(!strip_tiles && animate_time && progress >= 1)
			reusable_old_segment_count = min(old_count, ceil(beam_length / 32))
		var/list/old_segment_index_by_turf

		for(var/segment_start in 0 to beam_length - 1 step 32)
			if(QDELETED(src))
				break
			BEAM_DECLARE_SEGMENT_POSITION(origin_turf)
			var/turf/destination_turf = locate(final_x, final_y, origin_turf.z)

			var/obj/effect/ebeam/segment
			var/matching_old_segment_index
			// Most small moves leave the first few segments on the same turfs, in order.
			if(!old_segment_index_by_turf && segment_index <= reusable_old_segment_count)
				segment = old_elements[segment_index]
				if(destination_turf && !QDELETED(segment) && segment.loc == destination_turf)
					matching_old_segment_index = segment_index
					reused_prefix = segment_index
				else
					segment = null
					// From the first mismatch on, match the remaining segments by turf.
					old_segment_index_by_turf = list()
					reused_old_segment_indexes = new /list(reusable_old_segment_count)
					for(var/old_index in reusable_old_segment_count to segment_index step -1)
						var/obj/effect/ebeam/old_segment = old_elements[old_index]
						if(!QDELETED(old_segment) && old_segment.loc)
							old_segment_index_by_turf[old_segment.loc] = old_index
			if(old_segment_index_by_turf && destination_turf)
				matching_old_segment_index = old_segment_index_by_turf[destination_turf]
				if(matching_old_segment_index)
					segment = old_elements[matching_old_segment_index]
					// Two consecutive diagonal segments can share a turf.
					var/obj/effect/ebeam/next_old_segment = matching_old_segment_index < reusable_old_segment_count ? old_elements[matching_old_segment_index + 1] : null
					old_segment_index_by_turf[destination_turf] = (next_old_segment?.loc == destination_turf) ? matching_old_segment_index + 1 : null
					if(QDELETED(segment) || segment.loc != destination_turf || reused_old_segment_indexes[matching_old_segment_index])
						segment = null
					else
						reused_old_segment_indexes[matching_old_segment_index] = TRUE
			// TRUE if this is an old segment we're reusing. Reused segments never leave their turf
			var/is_reused_old_segment = !isnull(segment)
			// TRUE if it still shows our visuals from the last Draw()
			var/is_showing_our_visuals = FALSE
			if(!is_reused_old_segment)
				segment = new beam_type(origin_turf, src)
			else if(!was_strip)
				// Undo what the last Draw() did to a reused segment so it ends up exactly like a new one
				if(anim_duration)
					animate(segment)
				// A strip has a single emissive on its visual. Individual segments only keep shared emissives.
				if(segment.shared_emissive && strip_tiles)
					segment.cut_overlays()
					segment.shared_emissive = null
				else if(!segment.shared_emissive && length(segment.overlays))
					segment.cut_overlays()
				// If it was the last segment in the last Draw(), it has a cut-short icon and our color, so reset those
				if(matching_old_segment_index == old_count && segment.icon != initial(segment.icon))
					segment.icon = initial(segment.icon)
					segment.color = initial(segment.color)
				else
					is_showing_our_visuals = TRUE
			new_elements += segment
			if(strip_tiles)
				if(!is_reused_old_segment)
					segment.forceMove(destination_turf)
				else if(!was_strip)
					// The strip positions itself relative to its anchor's turf.
					if(is_showing_our_visuals)
						segment.vis_contents -= visuals
					segment.transform = null
					segment.pixel_x = 0
					segment.pixel_y = 0
				continue

			var/terminal_icon = null
			if(segment_start + 32 > beam_length)
				terminal_icon = get_terminal_icon_cut_at(beam_length - segment_start)
				if(is_showing_our_visuals)
					segment.vis_contents -= visuals
				segment.icon = terminal_icon
				segment.color = beam_color
			else if(!is_showing_our_visuals)
				set_subsegment_appearance(segment)
			segment.transform = old_rot_matrix || rot_matrix

			if(!is_reused_old_segment)
				segment.forceMove(destination_turf)
			BEAM_PLACE_AND_ANIMATE_SEGMENT()
			// Shared emissives are made for our z-level's plane offset. If placing the segment knocked it into nullspace, it builds its own emissive overlay below instead
			if(shared_emissives && segment.loc)
				var/emissive_index = terminal_icon ? beam_length - segment_start : BEAM_FULL_SEGMENT_EMISSIVE_INDEX
				var/mutable_appearance/shared_emissive = shared_emissives[emissive_index] || build_shared_emissive(segment, emissive_index, terminal_icon)
				// A reused segment already has the right shared emissive, unless it went from last segment to full one (or back), or the last segment's length changed
				if(segment.shared_emissive != shared_emissive)
					if(segment.shared_emissive)
						segment.cut_overlays()
					segment.shared_emissive = shared_emissive
					segment.add_overlay(shared_emissive)
			else if(emissive)
				BEAM_GIVE_SEGMENT_ITS_OWN_EMISSIVE()
	else
		// Nothing to reuse (first Draw(), or a beam that doesn't reuse segments), so every segment is new
		for(var/segment_start in 0 to beam_length - 1 step 32)
			if(QDELETED(src))
				break
			var/obj/effect/ebeam/segment = new beam_type(origin_turf, src)
			new_elements += segment
			if(strip_tiles)
				BEAM_DECLARE_SEGMENT_POSITION(origin_turf)
				segment.forceMove(locate(final_x, final_y, origin_turf.z))
				continue

			var/terminal_icon = null
			if(segment_start + 32 > beam_length)
				terminal_icon = get_terminal_icon_cut_at(beam_length - segment_start)
				segment.icon = terminal_icon
				segment.color = beam_color
			else
				set_subsegment_appearance(segment)
			BEAM_DECLARE_SEGMENT_POSITION(segment)
			segment.transform = old_rot_matrix || rot_matrix

			segment.forceMove(locate(final_x, final_y, segment.z))
			BEAM_PLACE_AND_ANIMATE_SEGMENT()
			if(shared_emissives && segment.loc)
				var/emissive_index = terminal_icon ? beam_length - segment_start : BEAM_FULL_SEGMENT_EMISSIVE_INDEX
				segment.shared_emissive = shared_emissives[emissive_index] || build_shared_emissive(segment, emissive_index, terminal_icon)
				segment.add_overlay(segment.shared_emissive)
			else if(emissive)
				BEAM_GIVE_SEGMENT_ITS_OWN_EMISSIVE()

	// Something our segments set off deleted the beam. Destroy() already deleted the old segments, so we delete the new ones
	if(QDELETED(src))
		QDEL_LIST(new_elements)
		draw_start_time = null
		return
	// APHELION EDIT ADDITION END
	elements = new_elements
	// Fade out extra segments before deleting them so shrinking the beam does not pop the tail.
	// var/old_count = length(old_elements) // APHELION EDIT REMOVAL - BEAMS
	var/new_count = length(new_elements)
	// APHELION EDIT ADDITION START - BEAMS
	if(strip_tiles)
		show_strip(new_elements[ceil(new_count / 2)], strip_tiles, beam_length)
		var/height = strip_tiles * ICON_SIZE_Y
		var/matrix/destination = strip_transform(height, beam_length, origin_world.x, origin_world.y, sin_angle, cos_angle)
		if(animate_time && old_length)
			visuals.transform = strip_transform(height, old_length, old_origin_world_x, old_origin_world_y, old_sin, old_cos)
			animate(visuals, transform = destination, time = animate_time, flags = ANIMATION_LINEAR_TRANSFORM)
		else
			visuals.transform = destination
	// APHELION EDIT ADDITION END
	if(!strip_tiles && !was_strip && animate_time && old_count > new_count && progress >= 1) // APHELION EDIT CHANGE - BEAMS - ORIGINAL: if(animate_time && old_count > new_count && progress >= 1)
		/* // APHELION EDIT REMOVAL START - BEAMS
		for(var/i in 1 to new_count)
			qdel(old_elements[i])
		for(var/i in new_count + 1 to old_count)
			var/obj/effect/ebeam/dying = old_elements[i]
		*/ // APHELION EDIT REMOVAL END
		// APHELION EDIT ADDITION START - BEAMS
		// Old segments we reused are part of the new beam now, so don't delete them
		for(var/old_index in reused_prefix + 1 to new_count)
			if(!reused_old_segment_indexes?[old_index])
				qdel(old_elements[old_index])
		var/list/fading_segments_to_delete = new /list(old_count - new_count)
		// Every segment past the new end slides to the same tip.
		var/vector/proj_world = origin_world + vector(sin_angle, cos_angle) * beam_length
		for(var/old_index in new_count + 1 to old_count)
			var/obj/effect/ebeam/dying = old_elements[old_index]
		// APHELION EDIT ADDITION END
			/* // APHELION EDIT REMOVAL START - BEAMS
			// Project the dying segment onto the new beam and clamp it to the tip.
			var/proj_pos = clamp((i - 1) * ICON_SIZE_ALL + 16, 0, length)
			var/vector/proj_world = origin_world + beam_direction * proj_pos
			*/ // APHELION EDIT REMOVAL END
			var/dying_world_x = dying.x * ICON_SIZE_X
			var/dying_world_y = dying.y * ICON_SIZE_Y
			var/target_px_anim = round(proj_world.x - dying_world_x, 1)
			var/target_py_anim = round(proj_world.y - dying_world_y, 1)
			dying.cut_overlays() // Remove emissive overlay so it doesn't glow while the segment fades out.
			if(old_rot_matrix) // APHELION EDIT CHANGE - BEAMS - ORIGINAL: if(animate_rotation)
				animate(dying, pixel_x = target_px_anim, pixel_y = target_py_anim, transform = rot_matrix, alpha = 0, time = animate_time, flags = ANIMATION_PARALLEL)
			else
				animate(dying, pixel_x = target_px_anim, pixel_y = target_py_anim, alpha = 0, time = animate_time, flags = ANIMATION_PARALLEL)
			// QDEL_IN(dying, animate_time) // APHELION EDIT REMOVAL - BEAMS
	// APHELION EDIT ADDITION START - BEAMS
			fading_segments_to_delete[old_count - old_index + 1] = dying
		QDEL_LIST_IN(fading_segments_to_delete, animate_time)
	else if(reused_prefix || reused_old_segment_indexes)
		for(var/old_index in reused_prefix + 1 to old_count)
			if(!reused_old_segment_indexes?[old_index])
				qdel(old_elements[old_index])
		old_elements.Cut()
	// APHELION EDIT ADDITION END
	else
		QDEL_LIST(old_elements)
	// APHELION EDIT ADDITION START - BEAMS
	// Deleting old segments can set off something that deletes the beam too, and then Destroy() already deleted the new ones
	if(QDELETED(src))
		draw_start_time = null
		return
	// APHELION EDIT ADDITION END

	// Cache this draw's seed and destination so the next Draw() can lerp mid-animation.
	anim_from_origin_x = old_origin_x_f
	anim_from_origin_y = old_origin_y_f
	anim_from_origin_px = old_origin_px_f
	anim_from_origin_py = old_origin_py_f
	anim_from_target_x = old_target_x_f
	anim_from_target_y = old_target_y_f
	anim_from_target_px = old_target_px_f
	anim_from_target_py = old_target_py_f
	last_origin_x = origin.x
	last_origin_y = origin.y
	last_origin_px = origin_px
	last_origin_py = origin_py
	last_target_x = target.x
	last_target_y = target.y
	last_target_px = target_px
	last_target_py = target_py
	anim_start_time = world.time
	anim_duration = animate_time
	last_draw_valid = TRUE
	// APHELION EDIT ADDITION START - BEAMS
	draw_start_time = null
	// Something asked for a Draw() while we were drawing, so draw again from where the ends are now
	if(redraw_requested_mid_draw)
		redraw_requested_mid_draw = FALSE
		Draw()
	// APHELION EDIT ADDITION END

// APHELION EDIT ADDITION START - BEAMS
#undef BEAM_DECLARE_SEGMENT_POSITION
#undef BEAM_PLACE_AND_ANIMATE_SEGMENT
#undef BEAM_GIVE_SEGMENT_ITS_OWN_EMISSIVE

/**
 * Returns the icon for the beam's last segment, cut short so the beam ends right at its target
 *
 * We draw beams in 32 pixel segments. If a beam's length isn't a multiple of 32, its last segment pokes out past the target.
 * To stop that, we copy our sprite and clear every pixel row from cut_row up. Then we fade out the few rows just below the cut, so the end isn't a hard line.
 *
 * That's a fair bit of icon work, so for sprites loaded from a file we only build each cut once and keep it in cached_terminal_icons.
 * Keeping them costs nothing extra: BYOND holds every icon in the resource cache for the rest of the round anyway, and stores identical ones once.
 * Icons made at runtime all read as "" when turned into text. We can't tell them apart in the cache, so we build their cuts every time.
 *
 * Arguments:
 * * cut_row - the first pixel row to clear, 1 to 31. Everything below it stays
 */
/datum/beam/proc/get_terminal_icon_cut_at(cut_row)
	PRIVATE_PROC(TRUE)
	var/icon_file_key = (isfile(icon) && istext(icon_state)) ? "[icon]" : null
	var/list/terminal_icons_for_state = null
	if(icon_file_key)
		terminal_icons_for_state = cached_terminal_icons?[icon_file_key]?[icon_state]
		if(terminal_icons_for_state?[cut_row])
			return terminal_icons_for_state[cut_row]
	var/icon/terminal_icon = new(icon, icon_state)
	terminal_icon.DrawBox(null, 1, cut_row, 32, 32)
	fade_beam_tip(terminal_icon, cut_row, icon, icon_state)
	var/cropped_icon = fcopy_rsc(terminal_icon)
	if(!icon_file_key)
		return cropped_icon
	if(!terminal_icons_for_state)
		terminal_icons_for_state = new /list(31)
		LAZYINITLIST(cached_terminal_icons)
		LAZYSET(cached_terminal_icons[icon_file_key], icon_state, terminal_icons_for_state)
	terminal_icons_for_state[cut_row] = cropped_icon
	return cropped_icon

/// Returns the shared emissives list for our emissive setup, or null if our icon can't be a text key (runtime icons all turn into "")
/datum/beam/proc/get_shared_emissives_for_setup()
	PRIVATE_PROC(TRUE)
	var/icon_file_key = (isfile(icon) && istext(icon_state)) ? "[icon]" : null
	if(!icon_file_key)
		return null
	var/emissives_setup_key = "[icon_file_key]|[icon_state]|[emissive]|[alpha]|[emissive_alpha]|[shared_emissives_plane_offset]"
	var/list/emissives_for_setup = LAZYACCESS(shared_emissives_by_setup, emissives_setup_key)
	if(!emissives_for_setup)
		emissives_for_setup = new /list(BEAM_FULL_SEGMENT_EMISSIVE_INDEX)
		LAZYSET(shared_emissives_by_setup, emissives_setup_key, emissives_for_setup)
	return emissives_for_setup

/// Reserve space for this setup, evicting the oldest if needed.
/datum/beam/proc/add_setup_to_visuals_pool()
	PRIVATE_PROC(TRUE)
	if(length(pooled_visuals_by_setup) >= BEAM_MAX_SETUPS_WITH_POOLED_VISUALS)
		// Player-picked and random colors can make endless setups, so the oldest setup and its pool get dropped
		var/list/oldest_pool = pooled_visuals_by_setup[pooled_visuals_by_setup[1]]
		QDEL_LIST(oldest_pool)
		pooled_visuals_by_setup.Cut(1, 2)
	LAZYSET(pooled_visuals_by_setup, visuals_setup_key, list())

/**
 * Builds one of our shared emissives, the emissive overlay every segment with our emissive setup shares
 *
 * Arguments:
 * * segment - a segment from this Draw() on our z-level. Its location picks the emissive's layer and plane offset, its alpha picks how strong it is
 * * emissive_index - the last segment's cut row, or BEAM_FULL_SEGMENT_EMISSIVE_INDEX for full ones
 * * terminal_icon - the last segment's cut-short icon, null for full ones
 */
/datum/beam/proc/build_shared_emissive(obj/effect/ebeam/segment, emissive_index, terminal_icon)
	PRIVATE_PROC(TRUE)
	var/mutable_appearance/shared_emissive = emissive_appearance(terminal_icon ? terminal_icon : icon, terminal_icon ? "" : icon_state, segment, alpha = segment.alpha * emissive_alpha / 255, effect_type = emissive)
	shared_emissives[emissive_index] = shared_emissive
	return shared_emissive

// APHELION EDIT ADDITION END
/datum/beam/proc/set_up_effect(obj/effect/ebeam/beam_effect, effect_icon_state)
	beam_effect.icon = icon
	beam_effect.icon_state = effect_icon_state
	beam_effect.color = beam_color
	beam_effect.vis_flags = VIS_INHERIT_PLANE|VIS_INHERIT_LAYER
	beam_effect.emissive = emissive
	beam_effect.layer = beam_layer
	beam_effect.update_appearance()

///sets the sprite of the segment, using the more performant viscontents by default
/datum/beam/proc/set_subsegment_appearance(obj/effect/ebeam/segment)
	//Assign our single visual ebeam to each ebeam's vis_contents
	segment.vis_contents += visuals

//for when you don't want each segment to look identital
/datum/beam/varied
	// APHELION EDIT ADDITION START - BEAMS
	// Every segment rolls its own icon state, so we don't reuse old ones
	allowed_reuse_flags = BEAM_REUSE_SHARED_EMISSIVES | BEAM_REUSE_POOLED_VISUALS
	// APHELION EDIT ADDITION END
	//how many variants do we have in addition to the unnumbered state we use as a base icon state and terminal segment
	var/icon_state_variants = 1

// APHELION EDIT ADDITION START - BEAMS
/// Beam() passes these by position, so they have to stay in the same order as /datum/beam/New()'s, with icon_state_variants at the end
// APHELION EDIT ADDITION END
/datum/beam/varied/New(
	origin,
	target,
	icon = 'icons/effects/beam.dmi',
	icon_state = "b_beam",
	time = INFINITY,
	max_distance = INFINITY,
	beam_type = /obj/effect/ebeam,
	beam_color = null,
	emissive = TRUE,
	emissive_alpha = 255, // APHELION EDIT ADDITION - BEAMS
	animate = TRUE,
	override_origin_pixel_x = null,
	override_origin_pixel_y = null,
	override_target_pixel_x = null,
	override_target_pixel_y = null,
	beam_layer = ABOVE_ALL_MOB_LAYER,
	alpha = 255,
	icon_state_variants = 1
	)
	. = ..()

	src.icon_state_variants = icon_state_variants

/datum/beam/varied/set_subsegment_appearance(obj/effect/ebeam/segment)
	//we use reall ass icon states here.
	set_up_effect(segment, "[icon_state][rand(1, icon_state_variants)]")

/obj/effect/ebeam
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	layer = ABOVE_ALL_MOB_LAYER
	anchored = TRUE
	blocks_emissive = EMISSIVE_BLOCK_NONE
	var/emissive = TRUE
	var/datum/beam/owner
	// APHELION EDIT ADDITION START - BEAMS
	///The shared emissive we're showing, if our beam uses shared emissives (see /datum/beam/var/shared_emissives)
	var/mutable_appearance/shared_emissive
	///Which BEAM_REUSE_* flags beams made of us can use. Subtypes inherit it, so drop what yours can't take (see the BEAM_REUSE_* defines in [code/__DEFINES/~aphelion_defines/beams.dm])
	var/allowed_reuse_flags = BEAM_REUSE_ALL
	// APHELION EDIT ADDITION END

/obj/effect/ebeam/Initialize(mapload, beam_owner)
	owner = beam_owner
	return ..()

/obj/effect/ebeam/Destroy()
	owner = null
	return ..()

/obj/effect/ebeam/singularity_pull(atom/singularity, current_size)
	return

/obj/effect/ebeam/singularity_act()
	return

/obj/effect/ebeam/Process_Spacemove(movement_dir, continuous_move)
	return TRUE

/// A beam subtype used for advanced beams, to react to atoms entering the beam
/obj/effect/ebeam/reacting
	// APHELION EDIT ADDITION START - BEAMS
	// A reused segment doesn't react to being placed again, and connect_loc holds on to our visuals so they can't be pooled. Subtypes can opt back in where it's safe for them
	allowed_reuse_flags = NONE
	// APHELION EDIT ADDITION END
	/// If TRUE, atoms that exist in the beam's loc when inited count as "entering" the beam
	var/react_on_init = FALSE

/obj/effect/ebeam/reacting/Initialize(mapload, beam_owner)
	. = ..()
	var/static/list/loc_connections = list(
		COMSIG_ATOM_ENTERED = PROC_REF(on_entered),
		COMSIG_ATOM_EXITED = PROC_REF(on_exited),
		COMSIG_TURF_CHANGE = PROC_REF(on_turf_change),
	)
	AddElement(/datum/element/connect_loc, loc_connections)

	if(!isturf(loc) || isnull(owner) || mapload || !react_on_init)
		return

	for(var/atom/movable/existing as anything in loc)
		beam_entered(existing)

/obj/effect/ebeam/reacting/proc/on_entered(datum/source, atom/movable/entered)
	SIGNAL_HANDLER

	if(isnull(owner))
		return

	beam_entered(entered)

/obj/effect/ebeam/reacting/proc/on_exited(datum/source, atom/movable/exited)
	SIGNAL_HANDLER

	if(isnull(owner))
		return

	beam_exited(exited)

/obj/effect/ebeam/reacting/proc/on_turf_change(datum/source, path, new_baseturfs, flags, list/datum/callback/post_change_callbacks)
	SIGNAL_HANDLER

	if(isnull(owner))
		return

	beam_turfs_changed(post_change_callbacks)

/// Some atom entered the beam's line
/obj/effect/ebeam/reacting/proc/beam_entered(atom/movable/entered)
	SHOULD_CALL_PARENT(TRUE)
	SEND_SIGNAL(owner, COMSIG_BEAM_ENTERED, src, entered)

/// Some atom exited the beam's line
/obj/effect/ebeam/reacting/proc/beam_exited(atom/movable/exited)
	SHOULD_CALL_PARENT(TRUE)
	SEND_SIGNAL(owner, COMSIG_BEAM_EXITED, src, exited)

/// Some turf the beam covers has changed to a new turf type
/obj/effect/ebeam/reacting/proc/beam_turfs_changed(list/datum/callback/post_change_callbacks)
	SHOULD_CALL_PARENT(TRUE)
	SEND_SIGNAL(owner, COMSIG_BEAM_TURFS_CHANGED, post_change_callbacks)

/// For beams that might be from a held item.
/datum/beam/held
	allowed_reuse_flags = BEAM_REUSE_OLD_SEGMENTS | BEAM_REUSE_POOLED_VISUALS // APHELION EDIT ADDITION - BEAMS
	// Is the fishing rod held in left side hand
	var/lefthand = FALSE

	// Make these inline with final sprites
	var/righthand_s_px = 13
	var/righthand_s_py = 16

	var/righthand_e_px = 18
	var/righthand_e_py = 16

	var/righthand_w_px = -20
	var/righthand_w_py = 18

	var/righthand_n_px = -14
	var/righthand_n_py = 16

	var/lefthand_s_px = -13
	var/lefthand_s_py = 15

	var/lefthand_e_px = 24
	var/lefthand_e_py = 18

	var/lefthand_w_px = -17
	var/lefthand_w_py = 16

	var/lefthand_n_px = 13
	var/lefthand_n_py = 15

/datum/beam/held/Start()
	update_offsets(origin.dir)
	. = ..()
	// APHELION EDIT ADDITION START - BEAMS
	if(QDELETED(src))
		return
	// APHELION EDIT ADDITION END
	RegisterSignal(origin, COMSIG_ATOM_DIR_CHANGE, PROC_REF(handle_dir_change))

/datum/beam/held/Destroy()
	UnregisterSignal(origin, COMSIG_ATOM_DIR_CHANGE)
	. = ..()

/datum/beam/held/proc/handle_dir_change(atom/movable/source, olddir, newdir)
	SIGNAL_HANDLER
	update_offsets(newdir)
	INVOKE_ASYNC(src, TYPE_PROC_REF(/datum/beam, redrawing))

/datum/beam/held/proc/update_offsets(user_dir)
	switch(user_dir)
		if(SOUTH)
			override_origin_pixel_x = lefthand ? lefthand_s_px : righthand_s_px
			override_origin_pixel_y = lefthand ? lefthand_s_py : righthand_s_py
		if(EAST)
			override_origin_pixel_x = lefthand ? lefthand_e_px : righthand_e_px
			override_origin_pixel_y = lefthand ? lefthand_e_py : righthand_e_py
		if(WEST)
			override_origin_pixel_x = lefthand ? lefthand_w_px : righthand_w_px
			override_origin_pixel_y = lefthand ? lefthand_w_py : righthand_w_py
		if(NORTH)
			override_origin_pixel_x = lefthand ? lefthand_n_px : righthand_n_px
			override_origin_pixel_y = lefthand ? lefthand_n_py : righthand_n_py

	override_origin_pixel_x += origin.pixel_x
	override_origin_pixel_y += origin.pixel_y

/**
 * This is what you use to start a beam. Example: origin.Beam(target, args). **Store the return of this proc if you don't set maxdist or time, you need it to delete the beam.**
 *
 * Unless you're making a custom beam effect (see the beam_type argument), you won't actually have to mess with any other procs. Make sure you store the return of this Proc, you'll need it
 * to kill the beam.
 * **Arguments:**
 * BeamTarget: Where you're beaming from. Where do you get origin? You didn't read the docs, fuck you.
 * icon_state: What the beam's icon_state is. The datum effect isn't the ebeam object, it doesn't hold any icon and isn't type dependent.
 * icon: What the beam's icon file is. Don't change this, man. All beam icons should be in beam.dmi anyways.
 * maxdistance: how far the beam will go before stopping itself. Used mainly for two things: preventing lag if the beam may go in that direction and setting a range to abilities that use beams.
 * beam_type: The type of your custom beam. This is for adding other wacky stuff for your beam only. Most likely, you won't (and shouldn't) change it.
 */
/atom/proc/Beam(atom/BeamTarget,
	icon_state="b_beam",
	icon='icons/effects/beam.dmi',
	time=INFINITY,maxdistance=INFINITY,
	beam_type=/obj/effect/ebeam,
	beam_color = null, emissive = TRUE,
	animate = TRUE,
	override_origin_pixel_x = null,
	override_origin_pixel_y = null,
	override_target_pixel_x = null,
	override_target_pixel_y = null,
	layer = ABOVE_ALL_MOB_LAYER,
	icon_state_variants = 0,
	glide_seed = null,
	glide_time = 0,
	alpha = 255,
	emissive_alpha = 255,
)
	var/datum/beam/newbeam

	if(icon_state_variants <= 0)
		newbeam = new(src,BeamTarget,icon,icon_state,time,maxdistance,beam_type, beam_color, emissive, emissive_alpha, animate, override_origin_pixel_x, override_origin_pixel_y, override_target_pixel_x, override_target_pixel_y, layer, alpha)
	else
		newbeam = new /datum/beam/varied(src,BeamTarget,icon,icon_state,time,maxdistance,beam_type, beam_color, emissive, emissive_alpha, animate, override_origin_pixel_x, override_origin_pixel_y, override_target_pixel_x, override_target_pixel_y, layer, alpha, icon_state_variants)
	// Seed the glide before Start()'s first Draw() runs (INVOKE_ASYNC runs it synchronously here since
	// Draw() never sleeps), so a rebuilt beam animates from its predecessor instead of snapping.
	newbeam.inherit_glide(glide_seed, glide_time)
	INVOKE_ASYNC(newbeam, TYPE_PROC_REF(/datum/beam/, Start))
	return newbeam
// APHELION EDIT ADDITION START - BEAMS

#undef BEAM_FULL_SEGMENT_EMISSIVE_INDEX
#undef BEAM_MAX_SETUPS_WITH_POOLED_VISUALS
#undef BEAM_MAX_POOLED_VISUALS_PER_SETUP
#undef BEAM_MAX_STRIP_TILES
// APHELION EDIT ADDITION END
